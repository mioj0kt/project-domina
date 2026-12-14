class_name DuelTurnController
extends Node

# Fluxo de turno do duelo (coin flip, turno do jogador, turno da IA, fim de
# turno, vitória/derrota, morte súbita) + processamento de clique no tabuleiro,
# extraídos de main.gd — a parte mais entrelaçada do "god object" original.
#
# Segue o mesmo padrão das outras extrações (DebugRuleConsole, ActionCardController):
# o HOST (hoje, main.gd) continua sendo o dono de todo o estado (board, current_duel,
# current_turn, selected_tile, human_team, etc.) — este controller só implementa o
# COMPORTAMENTO, lendo/escrevendo esse estado via `host.<campo>`. Isso evita ter que
# tocar em BoardRenderer/ActionCardController/DebugRuleConsole, que já leem esse
# mesmo estado diretamente do host.
#
# Host precisa expor (tudo já existia em main.gd antes desta extração):
#   board, board_offset, cell_size, current_duel, human_team, ai_team,
#   current_turn, is_ai_thinking, is_starting_match, is_game_over, multi_jump_tile,
#   selected_tile, valid_moves_for_selected, moving_piece_tile, animating_coronation_tile,
#   piece_spawn_scales, extra_turns_by_team, show_enemy_threats, lost_piece_last_enemy_turn,
#   _ai_starting_cards,
#   coin_flip_view, king_animation_view, piece_movement_view, frog_animation_view,
#   sudden_death_mgr, rule_banner_view, game_over_modal, hud_bar,
#   action_cards, update_gold_display()

var _host: Node2D
# Capturas reais do jogador na cadeia (multissalto) do turno atual: o COMBO
# termina quando a cadeia acaba (ver _end_combo).
var _combo_captures: int = 0
var ai_deck_mgr: CardDeckManager

func setup(host: Node2D) -> void:
	_host = host

# ==========================================
# INÍCIO DE PARTIDA / COIN FLIP
# ==========================================

func start_match_flow() -> void:
	_host.is_starting_match = true
	_host.is_game_over = false
	_host.multi_jump_tile = Vector2i(-1, -1)
	_host.extra_turns_by_team = {}
	_host.predicted_ai_move = {}
	_host.show_enemy_threats = false
	_host.lost_piece_last_enemy_turn = false
	_host.action_cards.cancel_selection()
	_host.sudden_death_mgr.reset()
	_host.game_over_modal.visible = false
	_host.update_gold_display()
	_host.board.clear_bonus_moves()
	CoinFlipView.rigged_team = 0

	# VERSUS: os dois baralhos embaralham com a semente da partida (pela cor do
	# dono), então as mãos e as compras saem iguais nos dois PCs.
	if _host.versus:
		var ns: NetSession = NetSession.get_inst()
		ns.rows = _host.board.rows
		ns.cols = _host.board.cols
		ns.reset_actions()
		_remote_turns = 0
		var me: String = "w" if VersusMatch.i_am_white() else "b"
		ns.seed_key("deck_" + me)
		_host.action_cards.card_deck_mgr.setup_duel(VersusMatch.build_deck(VersusMatch.my_card_ids))
		ns.seed_key("deck_" + ("b" if me == "w" else "w"))
	ai_deck_mgr = CardDeckManager.new()
	ai_deck_mgr.setup_duel(_host._ai_starting_cards)
	if _host.enemy_hand_ui != null:
		ai_deck_mgr.hand_updated.connect(func(): _host.enemy_hand_ui.refresh(ai_deck_mgr.hand))
		_host.enemy_hand_ui.refresh(ai_deck_mgr.hand)
	if _host.enemy_hud_bar != null:
		_host.enemy_hud_bar.setup_deck_manager(ai_deck_mgr)

	if _host.board.rule_pipeline != null:
		_combo_captures = 0
		_host.board.rule_pipeline.emit_event(&"duel_started", {}, _host.board)

	var coin_center = _host.board_offset + Vector2((_host.board.cols * _host.cell_size) / 2.0, (_host.board.rows * _host.cell_size) / 2.0)
	# Moeda de abertura: um lado é a cor do jogador, o outro a do adversário.
	# Quem cair, começa (na lógica, quem começa é o time Board.WHITE).
	PieceSkin.human_team = Board.WHITE
	# Emboscada armada pelo jogador (evento "?"): a moeda cai pro lado dele, ele começa.
	if RunManager.ambush_kind == "setup" and not TutorialManager.is_active:
		_host.coin_flip_view.forced_result = 1
	if _host.versus:
		# a cor de cada um já foi decidida no draft: a moeda só mostra
		_host.coin_flip_view.forced_result = 1 if VersusMatch.i_am_white() else 0
	_host.coin_flip_view.play_toss(coin_center, _host.cell_size)

func on_coin_flip_completed(player_won_white: bool) -> void:
	if _host.versus:
		_host.coin_flip_view.forced_result = -1
	if RunManager.ambush_kind == "setup" and not TutorialManager.is_active:
		_host.coin_flip_view.forced_result = -1   # só a moeda de abertura é garantida
	_host.human_team = Board.WHITE if player_won_white else Board.BLACK
	_host.ai_team = Board.BLACK if player_won_white else Board.WHITE
	PieceSkin.human_team = _host.human_team

	_host.board.setup_match(_host.human_team, _host.ai_team)
	_apply_tutorial_position()

	_host.current_duel.setup(_host.board, _host.human_team, _host.ai_team, _host.sudden_death_mgr)
	_host.current_duel.apply_board_modifiers()
	if _host.irmao != null:
		_host.irmao.setup_second(_host)   # o Irmão começa com duas Leis

	# Leis que mexem no tabuleiro inicial (Guarda Real) e a Moeda Fiel —
	# só depois que as cores foram sorteadas e as peças posicionadas.
	if _host.board.rule_pipeline != null:
		_host.board.rule_pipeline.emit_event(&"board_ready", {}, _host.board)
		if _host.board.rule_pipeline.has_rule("faithful_coin"):
			CoinFlipView.rigged_team = _host.human_team

	# Damas que já existem no começo (Realeza, Guarda Real) nunca contam como
	# "Dama nova" — o relógio da Morte Súbita não pode nem piscar por causa delas.
	_host.sudden_death_mgr.snapshot_initial_kings(_host.board)
	_host.board.sync_crowns(false)   # Damas iniciais não são "coroadas" (Espelho de Almas)
	_host.board.sync_losses(false)   # registra as peças do começo
	_host.apply_sudden_death_duel_rules()

	var frog_duel = _host.law_duel_with(DuelBoss.LAW_FROG)
	for ld in _host.law_duels():
		if ld is DuelBoss:
			(ld as DuelBoss).should_spawn_new_flies = false
	if frog_duel != null:
		_host.frog_animation_view.spawn_new_flies(frog_duel.hazard_tiles)

	_host.piece_spawn_scales.clear()
	var spawn_tween = create_tween().set_parallel(true)
	var delay = 0.0

	for r in range(_host.board.rows):
		for c in range(_host.board.cols):
			var pos = Vector2i(c, r)
			if _host.board.grid[r][c] != Board.EMPTY:
				_host.piece_spawn_scales[pos] = 0.0
				spawn_tween.tween_method(func(v): _host.piece_spawn_scales[pos] = v, 0.0, 1.0, 0.35)\
					.set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				delay += 0.02

	await spawn_tween.finished
	_host.is_tutorial_intro_playing = TutorialManager.is_active
	_host.is_starting_match = false

	_on_battle_started()

func _on_battle_started() -> void:
	if _host.boss_banter != null and is_instance_valid(_host.boss_banter):
		await _host.boss_banter.play_intro()
		_host.boss_banter.react("start", true)
	if RunManager.is_ambush_pending() and not TutorialManager.is_active:
		var ambush_center = _host.board_offset + Vector2(_host.board.cols * _host.cell_size / 2.0, _host.board.rows * _host.cell_size / 2.0)
		if RunManager.ambush_kind == "setup":
			_host.rule_banner_view.pop_rule_trigger(ambush_center, "VOCE ATACA DE SURPRESA!", Color(0.5, 0.9, 0.5))
		else:
			_host.rule_banner_view.pop_rule_trigger(ambush_center, "EMBOSCADA!", Color(0.95, 0.35, 0.3))
		await get_tree().create_timer(1.2).timeout
	await _maybe_show_tutorial_duel_intro()
	_host.is_tutorial_intro_playing = false
	_host.current_turn = Board.WHITE
	if _host.ai_team == Board.WHITE:
		play_ai_turn()

# Mostra a fala de introdução deste duelo (se o tutorial estiver ativo e
# esse passo tiver uma) ANTES do primeiro turno começar — assim o jogo já
# "abre" com o Guia falando, em vez de uma conversa solta no mapa antes
# de trocar de cena.
func _maybe_show_tutorial_duel_intro() -> void:
	if not TutorialManager.is_active or _host.tutorial_guide_view == null:
		return
	var guide = _host.tutorial_guide_view
	var lines: Array = []
	match TutorialManager.current_step:
		TutorialManager.Step.DUEL_1_BASICS:
			lines = TutorialManager.get_duel1_intro_lines()
		TutorialManager.Step.DUEL_3_CARDS_AND_LAWS:
			lines = TutorialManager.get_duel3_intro_lines()
	if lines.is_empty():
		return
	await guide.play_title_card(
		"LIÇÃO %d de %d" % [TutorialManager.get_lesson_number(TutorialManager.current_step), TutorialManager.LESSON_COUNT],
		TutorialManager.get_lesson_title(TutorialManager.current_step),
		TutorialManager.get_lesson_goal(TutorialManager.current_step))
	await guide.play_sequence(lines)
	# Depois da introdução, o Guia passa os objetivos do duelo (aprender fazendo).
	TutorialManager.begin_objectives()

# Tutorial (Duelo 1): troca as peças iniciais pela posição didática — uma
# captura obrigatória logo de cara e uma peça perto da coroação.
func _apply_tutorial_position() -> void:
	if not TutorialManager.is_active or TutorialManager.current_step != TutorialManager.Step.DUEL_1_BASICS:
		return
	var board = _host.board
	board.clear_board()
	for p in TutorialManager.get_duel1_human_pieces():
		board.grid[p.y][p.x] = BoardPiece.new(_host.human_team, false)
	for p in TutorialManager.get_duel1_enemy_pieces():
		board.grid[p.y][p.x] = BoardPiece.new(_host.ai_team, false)

# Tutorial: reseta o tabuleiro pro estado inicial (mesmos times, sem
# sortear de novo) e força a Morte Súbita na hora, em vez de terminar o
# duelo normalmente — usado pelo Guia pra demonstrar a mecânica sem
# precisar de um nó de mapa separado.
func tutorial_force_sudden_death() -> void:
	var host = _host

	if host.tutorial_guide_view != null:
		await host.tutorial_guide_view.play_sequence(TutorialManager.get_sudden_death_forced_lines())

	host.is_starting_match = true
	host.selected_tile = Vector2i(-1, -1)
	host.valid_moves_for_selected = []
	host.action_cards.cancel_selection()

	host.board.setup_match(host.human_team, host.ai_team)
	_apply_tutorial_position()
	host.current_duel.setup(host.board, host.human_team, host.ai_team, host.sudden_death_mgr)
	host.current_duel.apply_board_modifiers()

	host.piece_spawn_scales.clear()
	var spawn_tween = create_tween().set_parallel(true)
	var delay = 0.0
	for r in range(host.board.rows):
		for c in range(host.board.cols):
			var pos = Vector2i(c, r)
			if host.board.grid[r][c] != Board.EMPTY:
				host.piece_spawn_scales[pos] = 0.0
				spawn_tween.tween_method(func(v): host.piece_spawn_scales[pos] = v, 0.0, 1.0, 0.35)\
					.set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				delay += 0.02
	await spawn_tween.finished
	host.is_starting_match = false

	host.sudden_death_mgr.reset()
	host.sudden_death_mgr.start_immediately()

	host.current_turn = Board.WHITE
	if host.ai_team == Board.WHITE:
		play_ai_turn()

# ==========================================
# CLIQUE NO TABULEIRO
# ==========================================

func handle_cell_click(pos: Vector2i) -> void:
	var host = _host
	var board = host.board

	# 1. Se uma Carta de Ação estiver aguardando um alvo no tabuleiro
	if host.action_cards.try_play_at_target(pos):
		return

	# 2. Execução de Movimento de Peça Comum ou Captura
	for m in host.valid_moves_for_selected:
		if m["to"] == pos:
			var from_pos: Vector2i = m["from"]
			var moving_piece: BoardPiece = board.grid[from_pos.y][from_pos.x]
			var was_capture: bool = m["is_capture"]
			host.extra_skip_kind = ""   # jogou: a jogada de bônus (se havia) foi usada
			if host.versus:
				var ns_m: NetSession = NetSession.get_inst()
				versus_send({"t": "move", "from": ns_m.flip(from_pos), "to": ns_m.flip(pos)})

			host.moving_piece_tile = from_pos
			host.selected_tile = Vector2i(-1, -1)
			host.valid_moves_for_selected = []

			var from_center = host.board_offset + Vector2(from_pos.x * host.cell_size + host.cell_size / 2.0, from_pos.y * host.cell_size + host.cell_size / 2.0)
			var to_center = host.board_offset + Vector2(pos.x * host.cell_size + host.cell_size / 2.0, pos.y * host.cell_size + host.cell_size / 2.0)

			await _animate_move(from_center, to_center, moving_piece, m, was_capture)
			host.moving_piece_tile = Vector2i(-1, -1)

			_show_rule_move_banner(moving_piece, from_pos, pos, was_capture, to_center)

			var captured_p: BoardPiece = null
			if was_capture:
				var cap_pos = m["captured"]
				captured_p = board.grid[cap_pos.y][cap_pos.x]

			# make_move() vem ANTES dos pulos de mosca de propósito: assim a
			# grade do tabuleiro já reflete a posição nova enquanto os pulos
			# tocam, evitando que a peça "pisque" de volta pra posição
			# antiga (moving_piece_tile já foi resetado acima, então o
			# desenho normal do tabuleiro volta a mostrá-la — precisa que a
			# grade já esteja atualizada nesse momento).
			if host.versus:
				NetSession.get_inst().seed_action()
			var promoted = board.make_move(m)
			# Leis da Mina: vagoneta (a peça pode ter ido parar em outra casa) e pepitas.
			pos = await _play_mine_move_events(pos, true)

			# Só conta pro ouro do duelo se a peça realmente morreu (o Escudo
			# pode ter impedido a captura).
			if was_capture and not board.last_capture_prevented and not captured_p.is_tree:
				host.current_duel.on_piece_captured(captured_p)
				TutorialManager.report_event("capture")
				_combo_captures += 1
			elif not was_capture:
				_combo_captures = 0

			if host.law_duel_with(DuelBoss.LAW_FROG) != null:
				await host.frog_animation_view.hop_fly_at(m["from"])
				await host.frog_animation_view.hop_fly_at(m["to"])

			for ld in host.law_duels():
				ld.on_turn_end(board)

			if was_capture and host.hud_bar != null:
				host.hud_bar.update_gold()

			if promoted:
				host.boss_say("promote_player")
				var promo_piece: BoardPiece = board.grid[pos.y][pos.x]
				if promo_piece != Board.EMPTY:
					var center = host.board_offset + Vector2(pos.x * host.cell_size + host.cell_size / 2.0, pos.y * host.cell_size + host.cell_size / 2.0)
					var board_center = host.board_offset + Vector2(board.cols * host.cell_size / 2.0, board.rows * host.cell_size / 2.0)
					var should_promote = await _maybe_resolve_ascension_law(host, promo_piece, board_center)
					if should_promote:
						_show_rule_promotion_banner(pos, center)
						host.animating_coronation_tile = pos
						await host.king_animation_view.play_coronation(center, host.cell_size, promo_piece)
						host.animating_coronation_tile = Vector2i(-1, -1)
						await host.tutorial_maybe_show_tip("first_promotion")
						TutorialManager.report_event("promotion")

			# Multissalto em cadeia — só CAPTURAS DE VERDADE continuam a
			# cadeia obrigatoriamente; um salto camarada que sobrar na
			# lista não conta (ele não é uma captura de verdade).
			if was_capture and not promoted:
				var follow_up_all = board.get_piece_captures(pos.y, pos.x)
				var follow_up_captures = follow_up_all.filter(func(mv): return mv.get("is_capture", false) and not mv.get("optional", false) and not mv.get("chess", false))
				if not follow_up_captures.is_empty():
					host.multi_jump_tile = pos
					host.selected_tile = pos
					host.valid_moves_for_selected = follow_up_captures
					host.rule_banner_view.pop_rule_trigger(to_center, "+COMBO!", Color(1.0, 0.4, 0.2))
					return

			host.multi_jump_tile = Vector2i(-1, -1)
			_end_combo(pos, moving_piece)

			# Jogadas de bônus que se somam (Dama Voadora, Segundo Movimento...).
			if await _offer_bonus_move(pos, moving_piece, was_capture):
				return

			await _process_boss_turn_events()
			await end_turn()
			return

	if host.multi_jump_tile != Vector2i(-1, -1):
		return

	# 3. Seleção de Peça no Tabuleiro
	var piece: BoardPiece = board.grid[pos.y][pos.x]
	if piece != Board.EMPTY and piece.owner_team == host.human_team:
		host.selected_tile = pos
		host.valid_moves_for_selected = board.get_all_valid_moves(host.human_team).filter(func(m): return m["from"] == pos)
		if not host.valid_moves_for_selected.is_empty():
			TutorialManager.report_event("piece_selected")

# Fim da cadeia de capturas do jogador. Com 2+ capturas seguidas é um COMBO:
# avisa as Leis (evento "combo_ended") e atualiza o ouro.
func _end_combo(pos: Vector2i, piece: BoardPiece) -> void:
	var n: int = _combo_captures
	_combo_captures = 0
	if _host.duel_challenge() != null:
		_host.duel_challenge().on_combo(n)
	if n < 2 or _host.board.rule_pipeline == null:
		return
	_host.board.rule_pipeline.emit_event(&"combo_ended", {"count": n, "pos": pos, "piece": piece, "main": _host}, _host.board)
	_host.update_gold_display()

# Pergunta a cada RuleCard ativa se ela quer exibir um banner de trigger para
# este movimento simples. A regra decide sozinha (get_move_trigger_banner).
func _show_rule_move_banner(piece: BoardPiece, from_pos: Vector2i, to_pos: Vector2i, was_capture: bool, screen_pos: Vector2) -> void:
	if _host.board.rule_pipeline == null:
		return
	# TODAS as Leis que agiram neste movimento acendem (antes só a primeira da
	# lista: com Movimento Reverso junto, o Salto Camarada nunca brilhava).
	# Os banners empilham para cima, um acima do outro.
	var shown: int = 0
	for r in _host.board.rule_pipeline.active_rules:
		# Só Leis que valem para o dono da peça acendem (antes, Leis do jogador
		# acendiam também nos movimentos do inimigo).
		if not r.applies_to_team(piece.owner_team, _host.board.human_team_color):
			continue
		# Salto Camarada: só acende se realmente passou por cima de uma aliada.
		if r.id == "ally_hop":
			var mid := Vector2i(int((from_pos.x + to_pos.x) / 2.0), int((from_pos.y + to_pos.y) / 2.0))
			var mp = null
			if abs(to_pos.x - from_pos.x) == 2 and abs(to_pos.y - from_pos.y) == 2 and _host.board.is_valid_pos(mid.y, mid.x):
				mp = _host.board.grid[mid.y][mid.x]
			if mp == null or mp.owner_team != piece.owner_team:
				continue
		var banner = r.get_move_trigger_banner(piece, from_pos, to_pos, was_capture)
		if not banner.is_empty():
			_host.rule_banner_view.pop_rule_trigger(screen_pos - Vector2(0.0, 34.0 * shown), banner["text"], banner["color"], r.id, piece.owner_team)
			shown += 1

# Mesma ideia, para o momento de promoção a Dama.
func _show_rule_promotion_banner(to_pos: Vector2i, screen_pos: Vector2) -> void:
	if _host.board.rule_pipeline == null:
		return
	# Coroação pelo Garimpo não é obra de lei nenhuma.
	if to_pos == _nugget_crowned_at:
		return
	var piece: BoardPiece = _host.board.grid[to_pos.y][to_pos.x]
	for r in _host.board.rule_pipeline.active_rules:
		# lei do outro lado (ex.: Promoção Relâmpago do inimigo) não acende na sua coroação
		if piece != null and not r.applies_to_team(piece.owner_team, _host.board.human_team_color):
			continue
		var banner = r.get_promotion_trigger_banner(to_pos, piece, _host.board)
		if not banner.is_empty():
			_host.rule_banner_view.pop_rule_trigger(screen_pos, banner["text"], banner["color"], r.id, piece.owner_team if piece != null else -1)
			return

# Lei da Ascensão: só mira peças INIMIGAS (owner_team diferente do
# human_team_color do tabuleiro) — se a lei estiver ativa e a peça
# promovida for do inimigo, vira uma moeda antes de confirmar a
# promoção. A peça SEMPRE vira Dama agora (devolve sempre true): se a moeda cair na
# cor dela, é uma coroação normal; se cair na outra cor, a coroação é "barrada" e a
# nova Dama fica PRESA (injogável) por ASCENSION_FREEZE_TURNS turnos do dono dela.
# Turnos do dono em que a Dama barrada pela Lei da Ascensão fica sem poder jogar. O
# efeito usa rooted_turns (mesma trava da Emboscada); +1 porque o fim do turno em que
# ela é coroada já desconta um (tick_piece_effects).
const ASCENSION_FREEZE_TURNS: int = 4

# Última Chance também vale para Dama do jogador morta por perigo de chefe (lava,
# caldeirão): o modelo já tirou a peça; se a moeda salvar, ela volta para a casa
# (como peça comum, ou Dama na fileira de coroação) e sai da lista de mortas.
func _last_chance_boss_kills(killed: Array) -> void:
	var host = _host
	var board: Board = host.board
	for kv in killed.duplicate():
		var pos: Vector2i = kv[0]
		var p: BoardPiece = kv[1]
		if p == null or p.owner_team != host.human_team or not p.is_king or board.grid[pos.y][pos.x] != Board.EMPTY:
			continue
		board.grid[pos.y][pos.x] = p
		if await RuleLastChance.try_save(host, pos, p):
			killed.erase(kv)
		else:
			board.grid[pos.y][pos.x] = Board.EMPTY

# Costa (Tempestade): a casa pisca, o raio desce, clarão e trovão.
func _storm_strike(ev: Dictionary) -> void:
	var host = _host
	var pos: Vector2i = ev["pos"]
	var costa = host.law_duel_of(DuelBossCosta)
	if pos.x < 0:
		return
	if costa != null:
		costa.set_meta("storm_anim", {"pos": pos, "t0": Time.get_ticks_msec()})
	Sfx.play("raio_carga")
	await get_tree().create_timer(CostaFx.STRIKE_WARN_MS / 1000.0).timeout
	Sfx.play("raio")
	Juice.shake(host, 7.0, 0.3)
	if ev.get("hit", false):
		host.rule_banner_view.pop_rule_trigger(_cell_center(pos), "RAIO! ATORDOADA POR 3 RODADAS", Color(1.0, 0.95, 0.6), "storm")
	else:
		host.rule_banner_view.pop_rule_trigger(_cell_center(pos), "O RAIO CAIU NA AREIA", Color(0.8, 0.85, 0.95), "storm")
	Juice.burst(host, _cell_center(pos), Color(1.0, 0.95, 0.7), 10, 180.0, 0.4, maxf(2.0, host.cell_size / 22.0), -60.0, 160.0, Vector2.UP)
	await get_tree().create_timer(0.5).timeout

# Costa: a âncora cai do alto e crava ao lado da peça.
func _anchor_drop(pos: Vector2i) -> void:
	var host = _host
	var costa = host.law_duel_of(DuelBossCosta)
	if costa != null:
		costa.set_meta("anchor_anim", {"pos": pos, "t0": Time.get_ticks_msec()})
	await get_tree().create_timer(0.35).timeout
	Sfx.play("ancora_cai")
	Juice.shake(host, 5.0, 0.2)
	host.rule_banner_view.pop_rule_trigger(_cell_center(pos), "ÂNCORA AO MAR!", Color(0.7, 0.8, 0.95), "anchor")
	await get_tree().create_timer(0.35).timeout

# Peças empurradas pelo ambiente ([[de, para], ...]) que pararam na fileira de
# coroação viram Dama (o aviso às Leis/Ascensão vem em resolve_new_crowns).
func _crown_relocated(moves: Array) -> void:
	var any: bool = false
	for mv in moves:
		if _host.board.crown_if_reached_end(mv[1]):
			any = true
	if any:
		Sfx.play("coroar", -6.0)
		_host.queue_redraw()

# Damas que surgiram FORA da promoção normal (cartas como Retaliação/Coroação,
# Leis, chefes...): avisa as Leis (Board.sync_crowns -> Espelho de Almas) e roda
# a moeda da Lei da Ascensão em cada uma, igual numa promoção comum.
func resolve_new_crowns() -> void:
	var host = _host
	var board = host.board
	if board == null:
		return
	# peças perdidas por fora da captura (cartas, Leis, chefes, fogo...)
	var lost: Array = board.sync_losses()
	for l in lost:
		# Retaliação: "perdeu uma peça no último turno" vale para qualquer perda
		# do jogador durante o turno do inimigo, não só captura
		if int(l[1]) == host.human_team and host.current_turn == host.ai_team:
			host.lost_piece_last_enemy_turn = true
	var fresh: Array = board.sync_crowns()
	if fresh.is_empty():
		return
	var board_center = host.board_offset + Vector2(board.cols * host.cell_size / 2.0, board.rows * host.cell_size / 2.0)
	for f in fresh:
		var piece: BoardPiece = f[0]
		var pos: Vector2i = f[1]
		if host.is_game_over or board.grid[pos.y][pos.x] != piece:
			continue
		await _maybe_resolve_ascension_law(host, piece, board_center)
		host.queue_redraw()

func _maybe_resolve_ascension_law(host: Node2D, piece: BoardPiece, center: Vector2) -> bool:
	var board = host.board
	if board.rule_pipeline == null:
		return true

	var ascension_rule: RuleCard = null
	for r in board.rule_pipeline.active_rules:
		if r.id == "ascension_law":
			ascension_rule = r
			break
	if ascension_rule == null or host.card_coin_flip_view == null:
		return true

	# Invertido de propósito — ver comentário em rule_ascension.gd. Essa
	# Lei é contra quem NÃO a possui, então "aplica" exatamente quando
	# applies_to_team() diz que a peça NÃO é do dono da Lei.
	if ascension_rule.applies_to_team(piece.owner_team, board.human_team_color):
		return true

	host.is_resolving_card_effect = true
	board.rule_fired.emit("ascension_law")

	var coin_view: CoinFlipView = host.card_coin_flip_view
	# Favorável = a moeda cair na cor da peça que está sendo promovida.
	coin_view.play_toss_for_team(center, host.cell_size, piece.owner_team, "COROACAO CONFIRMADA!", "DAMA PRESA POR 4 TURNOS!")
	var confirmed: bool = await coin_view.flip_completed

	host.is_resolving_card_effect = false

	if not confirmed:
		piece.is_king = true
		piece.rooted_turns = ASCENSION_FREEZE_TURNS + 1

	return true

# ==========================================
# TURNO DA IA / FIM DE TURNO
# ==========================================

func play_ai_turn() -> void:
	var host = _host
	if host.is_game_over:
		return
	if host.versus:
		await _play_remote_turn()   # VERSUS: no lugar da IA, o outro jogador
		return

	host.predicted_ai_move = {}

	if host.frog_animation_view and (host.frog_animation_view.is_attacking or host.frog_animation_view.is_spawning_flies):
		await get_tree().create_timer(0.2).timeout
		if host.frog_animation_view.is_attacking:
			await host.frog_animation_view.attack_sequence_finished
		if host.frog_animation_view.is_spawning_flies:
			await host.frog_animation_view.flies_spawn_finished

	host.is_ai_thinking = true
	host.lost_piece_last_enemy_turn = false
	CardRewind.snapshot(host, host.board)   # Rebobinar: foto do começo do turno do inimigo
	await get_tree().create_timer(0.3).timeout
	await get_tree().process_frame

	var layer: int = RunManager.current_node.id.x if RunManager.current_node != null else 0
	var profile: Dictionary = AiDifficulty.for_duel(RunManager.current_node_type, RunManager.map_biome, layer, TutorialManager.is_active)
	if host.ele_mode:
		profile = DuelEle.ai_profile()   # "ele": a busca mais funda do jogo, sem cartas
	_ai_pending_move = {}
	if ai_deck_mgr != null:
		ai_deck_mgr.on_turn_started()
		if profile["cards"]:
			await _maybe_play_ai_card()
		# Carta da IA que eliminou o último do jogador (ou o dela): fim de duelo já.
		if await check_elimination():
			host.is_ai_thinking = false
			return

	var board = host.board
	var search_depth: int = profile["depth"]
	if max(board.rows, board.cols) >= 10 and not host.ele_mode:
		search_depth = maxi(2, search_depth - 1)
	var ai_move: Dictionary = await _search_ai_move(board, search_depth, host.ai_team, Vector2i(-1, -1), profile)
	# Carta que prepara uma jogada (Recuar, Investida): executa essa jogada, se ainda for válida.
	if not _ai_pending_move.is_empty():
		for vm in board.get_all_valid_moves(host.ai_team):
			if vm["from"] == _ai_pending_move["from"] and vm["to"] == _ai_pending_move["to"]:
				ai_move = vm
				break
		_ai_pending_move = {}
	host.current_duel.note_ai_turn(not ai_move.is_empty())

	var last_pos: Vector2i = await _ai_execute_move_chain(ai_move)
	if board.extra_move_piece != null:
		last_pos = await _ai_flying_queen_followup(last_pos)

	await _process_boss_turn_events()
	host.is_ai_thinking = false

	await _conclude_turn(host.ai_team)

# Busca da jogada da IA FORA da thread principal: o minimax pode levar algumas
# centenas de ms em tabuleiro cheio (ou com damas), e rodando aqui ele congelava
# a tela a cada turno da IA. A busca roda numa cópia do tabuleiro (as regras só
# são consultadas, nunca alteradas, na simulação) e o jogo segue desenhando
# enquanto espera. A jogada volta casada com a lista de jogadas do tabuleiro real.
func _search_ai_move(board: Board, depth: int, team: int, exclude_from: Vector2i, profile: Dictionary) -> Dictionary:
	var snapshot: Board = board.clone()
	var opts: Dictionary = profile.duplicate()
	opts["board_id"] = board.get_instance_id()
	var result: Array = [{}]
	var task_id: int = WorkerThreadPool.add_task(func():
		result[0] = CheckersAI.get_best_move(snapshot, depth, team, exclude_from, opts), true, "domina_ai_search")
	while not WorkerThreadPool.is_task_completed(task_id):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task_id)
	var m: Dictionary = result[0]
	if m.is_empty():
		return {}
	for vm in board.get_all_valid_moves(team):
		if vm["from"] == m["from"] and vm["to"] == m["to"] and vm.get("is_capture", false) == m.get("is_capture", false):
			return vm
	return m

# Executa UM movimento da IA (com a cadeia de capturas obrigatórias que se
# seguir) e devolve a casa onde a peça terminou — (-1,-1) se não havia movimento.
func _ai_execute_move_chain(ai_move: Dictionary, follow: bool = true) -> Vector2i:
	var host = _host
	var final_pos := Vector2i(-1, -1)
	var board = host.board
	while ai_move.size() > 0:
		var from_pos = ai_move["from"]
		var target_pos = ai_move["to"]
		final_pos = target_pos
		var moving_piece: BoardPiece = board.grid[from_pos.y][from_pos.x]
		var was_capture: bool = ai_move.get("is_capture", false)
		var cap_was_tree: bool = false
		if was_capture:
			var cp: Vector2i = ai_move["captured"]
			cap_was_tree = board.grid[cp.y][cp.x] != Board.EMPTY and board.grid[cp.y][cp.x].is_tree

		host.moving_piece_tile = from_pos

		var from_center = host.board_offset + Vector2(from_pos.x * host.cell_size + host.cell_size / 2.0, from_pos.y * host.cell_size + host.cell_size / 2.0)
		var to_center = host.board_offset + Vector2(target_pos.x * host.cell_size + host.cell_size / 2.0, target_pos.y * host.cell_size + host.cell_size / 2.0)

		await _animate_move(from_center, to_center, moving_piece, ai_move, was_capture)
		host.moving_piece_tile = Vector2i(-1, -1)
		# Leis da IA que agiram neste movimento também acendem (Ponte de Recuo,
		# Movimento Reverso, Salto Camarada...). Antes só o jogador tinha banner.
		_show_rule_move_banner(moving_piece, from_pos, target_pos, was_capture, to_center)

		# Última Chance: se a vítima é uma Dama do jogador, a moeda gira ANTES do
		# golpe; salva = a captura falha (como no Escudo) e a Dama é rebaixada/coroada.
		if was_capture:
			var vp: Vector2i = ai_move["captured"]
			var victim: BoardPiece = board.grid[vp.y][vp.x]
			if victim != Board.EMPTY and victim.is_king and not victim.is_tree and not RuleLastChance.capture_already_covered(board, victim):
				if await RuleLastChance.try_save(host, vp, victim):
					board.last_chance_piece = victim

		if host.versus:
			NetSession.get_inst().seed_action()
		var promoted = board.make_move(ai_move)
		board.last_chance_piece = null
		target_pos = await _play_mine_move_events(target_pos, false)
		final_pos = target_pos

		# Capturas da IA não rendem ouro (DuelBase.on_piece_captured é só do
		# jogador); só marcam que o jogador perdeu uma peça (Retaliação) — e
		# só se ela realmente morreu, não se o Escudo a salvou.
		if was_capture and not board.last_capture_prevented and not cap_was_tree:
			host.lost_piece_last_enemy_turn = true

		if host.law_duel_with(DuelBoss.LAW_FROG) != null:
			await host.frog_animation_view.hop_fly_at(ai_move["from"])
			await host.frog_animation_view.hop_fly_at(ai_move["to"])

		for ld in host.law_duels():
			ld.on_turn_end(board)

		if promoted:
			host.boss_say("promote_boss")
			var piece: BoardPiece = board.grid[target_pos.y][target_pos.x]
			if piece != Board.EMPTY:
				var center = host.board_offset + Vector2(target_pos.x * host.cell_size + host.cell_size / 2.0, target_pos.y * host.cell_size + host.cell_size / 2.0)
				var board_center = host.board_offset + Vector2(board.cols * host.cell_size / 2.0, board.rows * host.cell_size / 2.0)
				var should_promote = await _maybe_resolve_ascension_law(host, piece, board_center)
				if should_promote:
					host.animating_coronation_tile = target_pos
					await host.king_animation_view.play_coronation(center, host.cell_size, piece)
					host.animating_coronation_tile = Vector2i(-1, -1)

		if was_capture and not promoted and follow:
			var follow_ups_all = board.get_piece_captures(target_pos.y, target_pos.x)
			var follow_ups = follow_ups_all.filter(func(m): return m.get("is_capture", false) and not m.get("optional", false) and not m.get("chess", false))
			if not follow_ups.is_empty():
				await get_tree().create_timer(0.25).timeout
				ai_move = follow_ups[0]
				continue

		break
	return final_pos

# ==========================================
# VERSUS: O TURNO DO OUTRO JOGADOR
# ==========================================
# O adversário remoto entra no lugar da IA: as ações dele chegam pela rede
# (carta, passo de movimento, fim de turno) e rodam pelos mesmos caminhos da IA
# (carta revelada, movimento animado). Ver NetSession para a sincronia.
var _remote_turns: int = 0

# Manda uma ação minha com o retrato do tabuleiro de ANTES dela.
func versus_send(msg: Dictionary) -> void:
	var ns: NetSession = NetSession.get_inst()
	if ns == null or not ns.is_online:
		return
	var snap: Dictionary = NetSync.snapshot(_host.board)
	msg["snap"] = snap
	msg["h"] = NetSync.digest(snap)
	ns.send(msg)

# Antes de aplicar a ação do outro: se o meu tabuleiro divergiu, copio o dele.
func _versus_check_sync(msg: Dictionary) -> void:
	if not msg.has("snap"):
		return
	var my_snap: Dictionary = NetSync.snapshot(_host.board)
	if NetSync.digest(my_snap) != int(msg.get("h", 0)):
		push_warning("[versus] tabuleiro divergiu (%s); copiando o do adversário: %s" % [String(msg.get("t", "")), NetSync.diff(my_snap, msg["snap"])])
		NetSync.apply(_host.board, msg["snap"])
		_host.queue_redraw()

func _play_remote_turn() -> void:
	var host = _host
	var ns: NetSession = NetSession.get_inst()
	host.is_ai_thinking = true
	host.lost_piece_last_enemy_turn = false
	CardRewind.snapshot(host, host.board)
	# o 1º turno do duelo não compra carta (igual ao jogador do outro lado)
	if ai_deck_mgr != null and not (_remote_turns == 0 and host.ai_team == Board.WHITE):
		ai_deck_mgr.on_turn_started()
	_remote_turns += 1
	while true:
		var msg: Dictionary = await ns.wait_message()
		if msg.is_empty() or host.is_game_over:
			host.is_ai_thinking = false
			return   # conexão caiu (main mostra o aviso) ou o duelo já acabou
		_versus_check_sync(msg)
		match String(msg.get("t", "")):
			"card":
				await _remote_play_card(msg)
				if await check_elimination():
					host.is_ai_thinking = false
					return
			"move":
				var from: Vector2i = ns.flip(msg.get("from", Vector2i(-1, -1)))
				var to: Vector2i = ns.flip(msg.get("to", Vector2i(-1, -1)))
				var mv: Dictionary = {}
				for vm in host.board.get_all_valid_moves(host.ai_team):
					if vm["from"] == from and vm["to"] == to:
						mv = vm
						break
				if mv.is_empty() and host.board.is_valid_pos(from.y, from.x):
					for vm in host.board.get_piece_captures(from.y, from.x):
						if vm["to"] == to:
							mv = vm
							break
				if mv.is_empty():
					push_warning("[versus] jogada do adversário não bate com o meu tabuleiro (%s -> %s)" % [from, to])
					continue   # o retrato da próxima ação corrige
				await _ai_execute_move_chain(mv, false)
			"end":
				break
	await _process_boss_turn_events()
	host.is_ai_thinking = false
	await _conclude_turn(host.ai_team)

func _remote_play_card(msg: Dictionary) -> void:
	var host = _host
	var ns: NetSession = NetSession.get_inst()
	var id: String = String(msg.get("id", ""))
	var target: Vector2i = ns.flip(msg.get("target", Vector2i.ZERO))
	var second: Vector2i = ns.flip(msg.get("second", Vector2i(-1, -1)))
	var card: ActionCard = null
	for c in ai_deck_mgr.hand:
		if c.id == id:
			card = c
			break
	var from_hand: bool = card != null
	if card == null:
		card = VersusMatch.make_card(id)
	if card == null:
		return
	var context = {"main": host, "deck_mgr": ai_deck_mgr,
		"opp_deck_mgr": host.action_cards.card_deck_mgr if host.action_cards != null else null, "second": second}
	Sfx.play("carta_jogar")
	if host.ai_card_reveal_view != null:
		var from_pos = Vector2(get_viewport().get_visible_rect().size.x / 2.0, 75.0)
		var to_pos = from_pos
		if host.enemy_hud_bar != null:
			to_pos = host.enemy_hud_bar.get_discard_pile_global_position()
		host.ai_card_reveal_view.show_card(card, from_pos, to_pos)
		await host.ai_card_reveal_view.sequence_finished
	ns.seed_action()
	@warning_ignore("redundant_await")
	await card.execute(host.board, target, host.ai_team, context)
	await resolve_new_crowns()
	# igual ao jogador do outro lado: descarta depois do efeito (pela identidade)
	if from_hand:
		var i: int = ai_deck_mgr.hand.find(card)
		if i >= 0:
			ai_deck_mgr.play_card_at(i)

# ==========================================
# CARTAS DE AÇÃO DA IA (heurística simples — não integrada ao minimax)
# ==========================================
# A IA não "pensa fundo" sobre cartas: no máximo 1 por turno, escolhida por
# uma regra de bolso simples pra cada tipo (ver _find_ai_card_target). Isso
# é intencional — ver a conversa sobre o custo de integrar cartas na busca
# do CheckersAI de verdade.

func _maybe_play_ai_card() -> void:
	var host = _host
	if ai_deck_mgr == null or ai_deck_mgr.hand.is_empty():
		return
	if host.board.silenced_turns.get(host.ai_team, 0) > 0:
		return   # Silêncio do jogador: a IA não usa cartas neste turno

	var board = host.board
	var context = {"main": host, "deck_mgr": ai_deck_mgr, "opp_deck_mgr": host.action_cards.card_deck_mgr if host.action_cards != null else null,
		"steal_filter": LootTables.AI_ELIGIBLE_CARD_IDS.filter(func(cid): return LootTables.card_fits_biome(cid, LootTables.current_biome()))}

	for i in range(ai_deck_mgr.hand.size()):
		var card: ActionCard = ai_deck_mgr.hand[i]
		if not card.can_play(board, host.ai_team, context):
			continue

		var target = _find_ai_card_target(card, board, host)
		if target == null:
			continue
		# Cartas de dois alvos: a IA escolhe o segundo com a regra de bolso da carta.
		var second := Vector2i(-1, -1)
		var opts: Array = card.get_second_targets(board, target, host.ai_team, context)
		if not opts.is_empty():
			second = _ai_pick_second(card, board, target, opts, host)
		context["second"] = second

		# Primeiro a carta aparece/é lançada, SÓ DEPOIS o efeito resolve (assim
		# cara ou coroa, animações etc. acontecem depois de mostrar a carta).
		ai_deck_mgr.play_card_at(i)
		Sfx.play("carta_jogar")
		if host.ai_card_reveal_view != null:
			var from_pos = Vector2(get_viewport().get_visible_rect().size.x / 2.0, 75.0)
			var to_pos = from_pos
			if host.enemy_hud_bar != null:
				to_pos = host.enemy_hud_bar.get_discard_pile_global_position()
			host.ai_card_reveal_view.show_card(card, from_pos, to_pos)
			# Espera o sinal de conclusão (não um tempo fixo) — clicar pra
			# pular a animação também libera o turno na hora, em vez de só
			# acelerar visualmente enquanto o código continua esperando o
			# tempo cheio por baixo dos panos.
			await host.ai_card_reveal_view.sequence_finished
		@warning_ignore("redundant_await")
		await card.execute(board, target, host.ai_team, context)
		await resolve_new_crowns()   # carta que coroou (Coroação, Herdeiro...) avisa as Leis
		return

# Devolve a posição-alvo (Vector2i) escolhida pra essa carta, ou null se a
# IA não encontrar um alvo que valha a pena agora.
func _find_ai_card_target(card: ActionCard, board: Board, host: Node2D) -> Variant:
	match card.id:
		"fortify":
			return _ai_find_fortify_target(board, host)
		"grand_reinforcement":
			return _ai_find_empty_row_target(board, host.ai_team)
		"corrupt":
			return _ai_find_isolated_enemy_target(board, host.ai_team)
		"recruit", "rebuild":
			return _ai_find_deployment_target(card, board, host.ai_team)
		"extra_turn":
			@warning_ignore("incompatible_ternary")
			return Vector2i.ZERO if _ai_should_play_extra_turn(board, host) else null
		"retreat":
			return _ai_find_retreat_target(board, host)
		"heroic_advance":
			return _ai_find_heroic_advance_target(board, host.ai_team)
		"coin_of_destiny":
			return _ai_find_any_own_common_piece(board, host.ai_team)
		"lucky_duel":
			return _ai_find_isolated_enemy_target(board, host.ai_team)
		"second_chance":
			return Vector2i.ZERO
		"rebellion":
			return _ai_find_isolated_enemy_target(board, host.ai_team)
		"demote", "guillotine":
			return _ai_find_enemy_king_target(card, board, host)
		"heir":
			return _ai_find_any_own_common_piece(board, host.ai_team)
		"collapse":
			return _ai_find_advanced_enemy(card, board, host)
		"mirror_crystal", "swap", "push", "wave":
			return _ai_find_by_simulation(card, board, host)
		"message_bottle":
			@warning_ignore("incompatible_ternary")
			return Vector2i.ZERO if ai_deck_mgr.hand.size() <= 3 else null
		"footnote":
			return Vector2i.ZERO
		"freeze":
			# Congela quem ameaça capturar agora; senão a peça do jogador mais avançada.
			for m in board.get_all_valid_moves(host.human_team):
				if m.get("is_capture", false):
					var fp: Vector2i = m.get("from", Vector2i(-1, -1))
					if card.is_valid_target(board, fp, host.ai_team, {}):
						return fp
			return _ai_find_advanced_enemy(card, board, host)
		"hammer_blow":
			# Dama sozinha primeiro, depois a peça sozinha mais avançada.
			for r in range(board.rows):
				for c in range(board.cols):
					var hp := Vector2i(c, r)
					if card.is_valid_target(board, hp, host.ai_team, {}) and board.grid[r][c].is_king:
						return hp
			return _ai_find_advanced_enemy(card, board, host)
		"breathless":
			# chama pela própria carta (não depende do nome global da classe)
			if card.has_method("_invaders") and card.call("_invaders", board, host.ai_team).size() >= 2:
				return Vector2i.ZERO
			return null
		"temper":
			# Só tempera a peça mais avançada (e se ela já passou da metade).
			var tp = _ai_find_any_own_common_piece(board, host.ai_team)
			if tp == null or not card.is_valid_target(board, tp, host.ai_team, {}):
				return null
			var prog: int = tp.y if host.ai_team != board.human_team_color else board.rows - 1 - tp.y
			return tp if prog * 2 >= board.rows else null
		"forced_march":
			return _ai_find_forced_march_target(card, board, host)
		"counterstrike":
			# Arma os espinhos quando o jogador já tem uma captura na mão.
			for m in board.get_all_valid_moves(host.human_team):
				if m.get("is_capture", false) and not m.get("optional", false):
					return Vector2i.ZERO
			return null
		"all_or_nothing":
			return _ai_find_all_or_nothing_target(board, host)
		"steal":
			# Só rouba se a mão do jogador tem uma carta que a IA sabe usar e sobra espaço.
			if ai_deck_mgr.hand.size() >= CardDeckManager.MAX_HAND_SIZE or host.action_cards == null:
				return null
			for c in host.action_cards.card_deck_mgr.hand:
				if LootTables.AI_ELIGIBLE_CARD_IDS.has(c.id) and LootTables.card_fits_biome(c.id, LootTables.current_biome()):
					return Vector2i.ZERO
			return null
		"silence":
			var opp_hand: int = host.action_cards.card_deck_mgr.hand.size() if host.action_cards != null else 0
			@warning_ignore("incompatible_ternary")
			return Vector2i.ZERO if opp_hand >= 2 or (opp_hand >= 1 and _ai_material(board, host.ai_team) <= _ai_material(board, host.human_team)) else null
		"ambush":
			return _ai_find_ambush_target(card, board, host)
		"coronation":
			return _ai_find_any_own_common_piece(board, host.ai_team)
		"plant_tree", "plant_cactus":
			return _ai_find_tree_target(card, board, host)
		"ember", "scorched_earth", "shadow_hand":
			return _ai_find_human_destination_target(card, board, host)
		"squire":
			return _ai_find_deployment_target(card, board, host.ai_team)
		"fuse":
			return _ai_find_fuse_target(card, board, host)
		"light_up":
			return _ai_find_light_target(card, board, host)
		"restock":
			# Só troca quando sobra carta na mão (3+), senão gasta uma boa.
			@warning_ignore("incompatible_ternary")
			return Vector2i.ZERO if ai_deck_mgr.hand.size() >= 3 else null
		"triple_toss":
			# Aposta só quando está perdendo em material.
			@warning_ignore("incompatible_ternary")
			return Vector2i.ZERO if _ai_material(board, host.ai_team) < _ai_material(board, host.human_team) else null
		"ashes":
			return _ai_find_ashes_target(card, board, host)
		"flame_wall":
			return _ai_find_flame_wall_target(card, board, host)
		"place_sarcophagus":
			return _ai_find_tree_target(card, board, host)
		# Morte Súbita (no fim conta as peças): quem está na frente quer o relógio
		# curto, quem está atrás quer mais tempo.
		"clock_cut":
			@warning_ignore("incompatible_ternary")
			return Vector2i.ZERO if _ai_material(board, host.ai_team) > _ai_material(board, host.human_team) else null
		"extension", "pause":
			@warning_ignore("incompatible_ternary")
			return Vector2i.ZERO if _ai_material(board, host.ai_team) < _ai_material(board, host.human_team) else null
		"sudden_start":
			@warning_ignore("incompatible_ternary")
			return Vector2i.ZERO if _ai_material(board, host.ai_team) >= _ai_material(board, host.human_team) + 2 else null
		"buoy":
			return _ai_find_buoy_target(card, board, host)
		"low_tide":
			# Recolhe a água quando ela atrapalha mais a IA do que o jogador.
			@warning_ignore("incompatible_ternary")
			return Vector2i.ZERO if _ai_soaked(board, host.ai_team) > _ai_soaked(board, host.human_team) else null
		"bookmark":
			return _ai_find_threatened_own(card, board, host)
		"climbing_rope":
			return _ai_find_threatened_own(card, board, host)
		"wind_up":
			# Os dois ganham um turno: só vale quando a IA captura agora e o jogador não.
			@warning_ignore("incompatible_ternary")
			return Vector2i.ZERO if _ai_has_capture(board, host.ai_team) and not _ai_has_capture(board, host.human_team) else null
		"cool_down":
			return _ai_find_cool_down_target(card, board, host)
		"loaded_coin":
			# Vicia a moeda quando tem uma carta de moeda na mão para usar depois.
			for c in ai_deck_mgr.hand:
				if c.id in ["coin_of_destiny", "lucky_duel", "triple_toss"]:
					return Vector2i.ZERO
			return null
		"flying_queen":
			# Uma Dama da IA com captura agora: captura e ainda joga de novo.
			for m in board.get_all_valid_moves(host.ai_team):
				if m.get("is_capture", false) and card.is_valid_target(board, m["from"], host.ai_team, {}):
					return m["from"]
			return null
		"recycle":
			# Só recicla uma carta de verdade (não outra Reciclar), com espaço na mão,
			# e só se a carta que voltaria tiver uso AGORA — senão ela volta, fica
			# parada na mão e a Reciclar foi gasta à toa.
			if ai_deck_mgr == null or ai_deck_mgr.hand.size() > 4:
				return null
			var back_card: ActionCard = CardRecycle.pick_target(ai_deck_mgr)
			if back_card == null:
				return null
			if not back_card.can_play(board, host.ai_team, {"main": host, "deck_mgr": ai_deck_mgr}):
				return null
			@warning_ignore("incompatible_ternary")
			return Vector2i.ZERO if _find_ai_card_target(back_card, board, host) != null else null
	return null

func _ai_has_capture(board: Board, team: int) -> bool:
	for m in board.get_all_valid_moves(team):
		if m.get("is_capture", false):
			return true
	return false

# Peças comuns de um time paradas na água da maré (lá elas não capturam).
func _ai_soaked(board: Board, team: int) -> int:
	var n := 0
	for pos in board.tide_water.keys():
		var p: BoardPiece = board.grid[pos.y][pos.x]
		if p != Board.EMPTY and p.owner_team == team and not p.is_king and not p.is_tree:
			n += 1
	return n

# Bóia: peça comum da IA na água; a mais avançada primeiro.
func _ai_find_buoy_target(card: ActionCard, board: Board, host: Node2D) -> Variant:
	var best: Variant = null
	var best_prog := -1
	for pos in board.tide_water.keys():
		if not card.is_valid_target(board, pos, host.ai_team, {}):
			continue
		var p: BoardPiece = board.grid[pos.y][pos.x]
		if p.is_king:
			continue
		var prog: int = pos.y if host.ai_team != board.human_team_color else board.rows - 1 - pos.y
		if prog > best_prog:
			best_prog = prog
			best = pos
	return best

# Marcador / Corda: uma peça da IA que o jogador captura agora (Dama primeiro).
func _ai_find_threatened_own(card: ActionCard, board: Board, host: Node2D) -> Variant:
	var fallback: Variant = null
	for m in board.get_all_valid_moves(host.human_team):
		if not m.get("is_capture", false):
			continue
		var cp: Vector2i = m["captured"]
		if not card.is_valid_target(board, cp, host.ai_team, {}):
			continue
		if board.grid[cp.y][cp.x].is_king:
			return cp
		if fallback == null:
			fallback = cp
	return fallback

# Esfriar: a área 3x3 com mais casas quentes coladas (na diagonal) às peças da IA (2+).
func _ai_find_cool_down_target(card: ActionCard, board: Board, host: Node2D) -> Variant:
	var best: Variant = null
	var best_n := 1
	for r in range(board.rows):
		for c in range(board.cols):
			var pos := Vector2i(c, r)
			if not card.is_valid_target(board, pos, host.ai_team, {}):
				continue
			var n := 0
			for hp in CardCoolDown._hot_cells(board, pos):
				for d in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
					var q: Vector2i = hp + d
					if board.is_valid_pos(q.y, q.x):
						var p: BoardPiece = board.grid[q.y][q.x]
						if p != Board.EMPTY and p.owner_team == host.ai_team and not p.is_tree:
							n += 1
							break
			if n > best_n:
				best_n = n
				best = pos
	return best

# Dama Voadora da IA: depois da jogada, a Dama marcada joga mais uma vez.
# Captura se puder; senão vai para uma casa onde o jogador não a captura.
func _ai_flying_queen_followup(last_pos: Vector2i) -> Vector2i:
	var host = _host
	var board = host.board
	var fly: BoardPiece = board.extra_move_piece
	board.extra_move_piece = null
	if fly == null or last_pos.x < 0 or host.is_game_over:
		return last_pos
	if board.grid[last_pos.y][last_pos.x] != fly or not fly.is_king or fly.owner_team != host.ai_team:
		return last_pos
	var moves: Array = board.get_all_valid_moves(host.ai_team).filter(func(mv): return mv["from"] == last_pos)
	if moves.is_empty():
		return last_pos
	var pick: Dictionary = {}
	for mv in moves:
		if mv.get("is_capture", false):
			pick = mv
			break
	if pick.is_empty():
		for mv in moves:
			var sim: Board = board.clone()
			sim.grid[mv["to"].y][mv["to"].x] = sim.grid[last_pos.y][last_pos.x]
			sim.grid[last_pos.y][last_pos.x] = Board.EMPTY
			var safe := true
			for hm in sim.get_all_valid_moves(host.human_team):
				if hm.get("is_capture", false) and hm["captured"] == mv["to"]:
					safe = false
					break
			if safe:
				pick = mv
				break
	if pick.is_empty():
		return last_pos
	if host.rule_banner_view != null:
		var c: Vector2 = host.board_offset + Vector2(last_pos.x * host.cell_size + host.cell_size / 2.0, last_pos.y * host.cell_size + host.cell_size / 2.0)
		host.rule_banner_view.pop_rule_trigger(c, "DAMA VOADORA!", Color(0.5, 0.85, 1.0))
	await get_tree().create_timer(0.35).timeout
	return await _ai_execute_move_chain(pick)

# Cinzas: casa em chamas colada (na diagonal) a uma peça da IA, que a impede de andar.
func _ai_find_ashes_target(card: ActionCard, board: Board, host: Node2D) -> Variant:
	for pos in board.fire_tiles.keys():
		if not card.is_valid_target(board, pos, host.ai_team, {}):
			continue
		for d in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var q: Vector2i = pos + d
			if board.is_valid_pos(q.y, q.x):
				var p: BoardPiece = board.grid[q.y][q.x]
				if p != Board.EMPTY and p.owner_team == host.ai_team:
					return pos
	return null

# Muro de Chamas: a fileira onde o jogador tem mais casas para andar (pelo menos 2).
func _ai_find_flame_wall_target(card: ActionCard, board: Board, host: Node2D) -> Variant:
	var by_row: Dictionary = {}
	for m in board.get_all_valid_moves(host.human_team):
		if m.get("is_capture", false):
			continue
		var pos: Vector2i = m["to"]
		if board.grid[pos.y][pos.x] == Board.EMPTY and card.is_valid_target(board, pos, host.ai_team, {}):
			if not by_row.has(pos.y):
				by_row[pos.y] = []
			if not by_row[pos.y].has(pos):
				by_row[pos.y].append(pos)
	var best: Variant = null
	var best_n: int = 1
	for row in by_row:
		if by_row[row].size() > best_n:
			best_n = by_row[row].size()
			best = by_row[row][0]
	return best

# Brasa / Terra Queimada / Mão Sombria: casa livre para onde o jogador iria andar.
func _ai_find_human_destination_target(card: ActionCard, board: Board, host: Node2D) -> Variant:
	for m in board.get_all_valid_moves(host.human_team):
		var pos: Vector2i = m["to"]
		if board.grid[pos.y][pos.x] == Board.EMPTY and card.is_valid_target(board, pos, host.ai_team, {}):
			return pos
	return null

# Estopim: uma peça da IA que o jogador consegue capturar agora (a captura queima o capturador).
func _ai_find_fuse_target(card: ActionCard, board: Board, host: Node2D) -> Variant:
	for m in board.get_all_valid_moves(host.human_team):
		if not m.get("is_capture", false):
			continue
		var victim: Vector2i = m["captured"]
		if card.is_valid_target(board, victim, host.ai_team, {}):
			return victim
	return null

# Acender Casa: casa clara cercada por 2 ou mais peças da IA nas 4 casas escuras ao redor.
func _ai_find_light_target(card: ActionCard, board: Board, host: Node2D) -> Variant:
	var best: Variant = null
	var best_n := 1
	for r in range(board.rows):
		for c in range(board.cols):
			var pos := Vector2i(c, r)
			if not card.is_valid_target(board, pos, host.ai_team, {}):
				continue
			var n := 0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = pos + d
				if board.is_valid_pos(q.y, q.x):
					var p: BoardPiece = board.grid[q.y][q.x]
					if p != Board.EMPTY and p.owner_team == host.ai_team and not p.is_tree:
						n += 1
			if n > best_n:
				best_n = n
				best = pos
	return best

func _ai_material(board: Board, team: int) -> int:
	var total := 0
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and p.owner_team == team and not p.is_tree:
				total += 5 if p.is_king else 1
	return total

# Desmoronar: a peça comum do jogador mais avançada (a mais perto de virar Dama).
func _ai_find_advanced_enemy(card: ActionCard, board: Board, host: Node2D) -> Variant:
	var best = null
	var best_row: int = 999
	for r in range(board.rows):
		for c in range(board.cols):
			var pos := Vector2i(c, r)
			if not card.is_valid_target(board, pos, host.ai_team, {}):
				continue
			# o jogador avança para a fileira 0 quando é o human_team_color
			var dist: int = r if board.grid[r][c].owner_team == board.human_team_color else board.rows - 1 - r
			if dist < best_row:
				best_row = dist
				best = pos
	# só vale a carta quando a peça já passou da metade
	if best != null and best_row <= (board.rows >> 1):
		return best
	return null

# Marcha Forçada: puxa uma peça do jogador para uma casa onde a IA a captura.
func _ai_find_forced_march_target(card: ActionCard, board: Board, host: Node2D) -> Variant:
	for r in range(board.rows):
		for c in range(board.cols):
			var pos := Vector2i(c, r)
			if not card.is_valid_target(board, pos, host.ai_team, {}):
				continue
			for to in CardForcedMarch.landings(board, pos):
				if _ai_captures_at(board, pos, to, host.ai_team):
					return pos
	return null

# Depois de mover a peça em `from` para `to` (sem regras), a IA consegue capturá-la?
func _ai_captures_at(board: Board, from: Vector2i, to: Vector2i, ai_team: int) -> bool:
	var sim: Board = board.clone()
	sim.grid[to.y][to.x] = sim.grid[from.y][from.x]
	sim.grid[from.y][from.x] = Board.EMPTY
	for m in sim.get_all_valid_moves(ai_team):
		if m.get("is_capture", false) and m["captured"] == to:
			return true
	return false

# Tudo ou Nada: quando a IA está atrás (ou empatada), a peça dela com mais peças do
# jogador coladas (pelo menos 2, ou 1 se for uma Dama do jogador).
func _ai_find_all_or_nothing_target(board: Board, host: Node2D) -> Variant:
	if _ai_material(board, host.ai_team) > _ai_material(board, host.human_team):
		return null
	var best = null
	var best_score: int = 1
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p == Board.EMPTY or p.is_tree or p.owner_team != host.ai_team:
				continue
			var score: int = 0
			for n in CardAllOrNothing.adjacent_enemies(board, Vector2i(c, r), host.ai_team):
				score += 3 if board.grid[n.y][n.x].is_king else 1
			if score > best_score:
				best_score = score
				best = Vector2i(c, r)
	return best

# Placar rápido de uma posição para a IA: capturas que ela tem agora menos as que
# o jogador teria (peso maior para ameaças contra Damas).
func _ai_tactical_score(b: Board, host: Node2D) -> int:
	var score: int = 0
	for m in b.get_all_valid_moves(host.ai_team):
		if m.get("is_capture", false) and not m.get("optional", false):
			var v: BoardPiece = b.grid[m["captured"].y][m["captured"].x]
			score += 3 if (v != Board.EMPTY and v.is_king) else 2
	for m in b.get_all_valid_moves(host.human_team):
		if m.get("is_capture", false) and not m.get("optional", false):
			var v2: BoardPiece = b.grid[m["captured"].y][m["captured"].x]
			score -= 3 if (v2 != Board.EMPTY and v2.is_king) else 2
	return score

# Cristal Espelho / Troca de Lugar / Empurrão: testa cada jogada possível da carta
# num tabuleiro de mentira e fica com a que mais melhora o placar tático (ganhar
# uma captura, tirar uma peça da mira). Só joga se melhorar de verdade.
var _ai_second_hint: Dictionary = {}

func _ai_find_by_simulation(card: ActionCard, board: Board, host: Node2D) -> Variant:
	var base: int = _ai_tactical_score(board, host)
	var best = null
	var best_second := Vector2i(-1, -1)
	var best_gain: int = 0   # precisa ganhar pelo menos uma captura (ou tirar uma do jogador)
	for r in range(board.rows):
		for c in range(board.cols):
			var pos := Vector2i(c, r)
			if not card.is_valid_target(board, pos, host.ai_team, {}):
				continue
			var seconds: Array = card.get_second_targets(board, pos, host.ai_team, {})
			if seconds.is_empty():
				seconds = [Vector2i(-1, -1)]
			for sec in seconds:
				var sim: Board = board.clone()
				match card.id:
					"mirror_crystal":
						sim.scorched_tiles[pos] = 6
						sim.crystal_tiles[pos] = true
					"swap":
						var a: BoardPiece = sim.grid[pos.y][pos.x]
						sim.grid[pos.y][pos.x] = sim.grid[sec.y][sec.x]
						sim.grid[sec.y][sec.x] = a
					"push":
						sim.grid[sec.y][sec.x] = sim.grid[pos.y][pos.x]
						sim.grid[pos.y][pos.x] = Board.EMPTY
				var gain: int = _ai_tactical_score(sim, host) - base
				if gain > best_gain or (gain == best_gain and best != null and randf() < 0.3):
					best_gain = gain
					best = pos
					best_second = sec
	if best != null:
		_ai_second_hint[card.id] = best_second
	return best

# Segundo alvo das cartas de dois cliques, para a IA.
func _ai_pick_second(card: ActionCard, board: Board, first: Vector2i, opts: Array, host: Node2D) -> Vector2i:
	var hint: Vector2i = _ai_second_hint.get(card.id, Vector2i(-1, -1))
	if opts.has(hint):
		return hint
	if card.id == "forced_march":
		for to in opts:
			if _ai_captures_at(board, first, to, host.ai_team):
				return to
	return opts[0]

# Plantar Árvore: casa escura vazia onde o jogador iria andar (bloqueia avanço).
func _ai_find_tree_target(card: ActionCard, board: Board, host: Node2D) -> Variant:
	for m in board.get_all_valid_moves(host.human_team):
		if m.get("is_capture", false):
			continue
		var pos: Vector2i = m["to"]
		if card.is_valid_target(board, pos, host.ai_team, {}):
			return pos
	return null

# Rebaixar/Guilhotina: uma Dama inimiga (do jogador), qualquer uma.
func _ai_find_enemy_king_target(card: ActionCard, board: Board, host: Node2D) -> Variant:
	for r in range(board.rows):
		for c in range(board.cols):
			if card.is_valid_target(board, Vector2i(c, r), host.ai_team, {}):
				return Vector2i(c, r)
	return null

# Emboscada: imobiliza uma peça do jogador que teria uma captura agora.
func _ai_find_ambush_target(card: ActionCard, board: Board, host: Node2D) -> Variant:
	for m in board.get_all_valid_moves(host.human_team):
		if m.get("is_capture", false) and card.is_valid_target(board, m["from"], host.ai_team, {}):
			return m["from"]
	return null

# Fortificar: bloqueia uma casa que o jogador poderia usar no próximo turno.
func _ai_find_fortify_target(board: Board, host: Node2D) -> Variant:
	var human_moves = board.get_all_valid_moves(host.human_team)
	for m in human_moves:
		var pos: Vector2i = m["to"]
		if board.grid[pos.y][pos.x] == Board.EMPTY and (pos.y + pos.x) % 2 == 1 and not board.scorched_tiles.has(pos):
			return pos
	return null

# Grande Reforço: joga se alguma fileira da IA estiver totalmente vazia dela.
func _ai_find_empty_row_target(board: Board, _ai_team: int) -> Variant:
	# A IA sempre joga do lado oposto ao human_team_color, então as
	# fileiras de trás dela são sempre as primeiras (0 até
	# BACK_ROWS-1) — mesma restrição que a própria carta já aplica em
	# is_valid_target (valor direto aqui, não referenciado da classe da
	# carta, pra não depender de uma referência entre arquivos frágil).
	const BACK_ROWS = 3
	for row in range(BACK_ROWS):
		# Mesma regra da carta: a fileira precisa estar TOTALMENTE vazia.
		var empty_of_team = true
		for c in range(board.cols):
			if board.grid[row][c] != Board.EMPTY:
				empty_of_team = false
				break
		if empty_of_team:
			for c in range(board.cols):
				if (row + c) % 2 == 1 and board.grid[row][c] == Board.EMPTY and not board.scorched_tiles.has(Vector2i(c, row)):
					return Vector2i(c, row)
	return null

# Corromper: procura uma peça comum inimiga (do jogador) isolada.
func _ai_find_isolated_enemy_target(board: Board, ai_team: int) -> Variant:
	var dirs = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and p.owner_team != ai_team and not p.is_king and not p.is_tree:
				var isolated = true
				for d in dirs:
					var nr = r + d.y
					var nc = c + d.x
					if board.is_valid_pos(nr, nc):
						var np: BoardPiece = board.grid[nr][nc]
						if np != Board.EMPTY and np.owner_team == p.owner_team:
							isolated = false
							break
				if isolated:
					return Vector2i(c, r)
	return null

# Moeda do Destino: qualquer peça comum própria serve — prioriza uma peça
# já avançada (mais perto da promoção), já que arriscar uma peça atrasada
# desperdiça o potencial ganho de virar Dama.
func _ai_find_any_own_common_piece(board: Board, ai_team: int) -> Variant:
	var best_pos: Variant = null
	var best_progress = -1
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and p.owner_team == ai_team and not p.is_king:
				var progress = (board.rows - 1 - r) if ai_team == board.human_team_color else r
				if progress > best_progress:
					best_progress = progress
					best_pos = Vector2i(c, r)
	return best_pos

# Recrutamento/Reconstrução: usa a própria validação da carta (já simétrica
# por time) pra achar uma casa de implantação válida.
func _ai_find_deployment_target(card: ActionCard, board: Board, ai_team: int) -> Variant:
	var rows_to_check = [0] if card.id == "rebuild" else [0, 1]
	for row in rows_to_check:
		for c in range(board.cols):
			var pos = Vector2i(c, row)
			if card.is_valid_target(board, pos, ai_team, {}):
				return pos
	return null

# Segundo Turno: só vale a pena se a IA já tem uma captura disponível agora.
func _ai_should_play_extra_turn(board: Board, host: Node2D) -> bool:
	for m in board.get_all_valid_moves(host.ai_team):
		if m.get("is_capture", false):
			return true
	return false

# Jogada que a carta acabou de preparar (Recuar, Investida Heroica): o turno da
# IA a executa direto em vez de deixar o minimax escolher e, às vezes, ignorar
# a carta (que ficava gasta sem fazer nada).
var _ai_pending_move: Dictionary = {}

# Quantas peças comuns da IA o jogador consegue capturar agora.
func _ai_threatened_count(b: Board, ai_team: int, human_team: int) -> int:
	var seen: Dictionary = {}
	for m in b.get_all_valid_moves(human_team):
		if m.get("is_capture", false):
			var cp: Vector2i = m["captured"]
			var p: BoardPiece = b.grid[cp.y][cp.x]
			if p != Board.EMPTY and p.owner_team == ai_team and not p.is_king and not p.is_tree:
				seen[cp] = true
	return seen.size()

# Recuar: só vale quando RECUAR de fato salva material: a peça ameaçada tem uma
# casa livre atrás e, depois de recuar, há menos peças da IA sob ataque (e ela
# não fica capturável no novo lugar). Com captura disponível o recuo seria
# ilegal (captura é obrigatória), então a carta nem é jogada.
func _ai_find_retreat_target(board: Board, host: Node2D) -> Variant:
	var ai_team: int = host.ai_team
	var human_team: int = host.human_team
	for m in board.get_all_valid_moves(ai_team):
		if m.get("is_capture", false):
			return null
	var before: int = _ai_threatened_count(board, ai_team, human_team)
	if before == 0:
		return null
	var back: int = -1 if ai_team != board.human_team_color else 1
	var best_pos: Variant = null
	var best_dest := Vector2i.ZERO
	var best_after: int = before
	for m in board.get_all_valid_moves(human_team):
		if not m.get("is_capture", false):
			continue
		var from_p: Vector2i = m["captured"]
		var piece: BoardPiece = board.grid[from_p.y][from_p.x]
		if piece == Board.EMPTY or piece.owner_team != ai_team or piece.is_king or piece.is_tree:
			continue
		for dx in [-1, 1]:
			var dest := Vector2i(from_p.x + dx, from_p.y + back)
			if not board.is_valid_pos(dest.y, dest.x) or board.grid[dest.y][dest.x] != Board.EMPTY or board.scorched_tiles.has(dest):
				continue
			var sim: Board = board.clone()
			sim.make_move({"from": from_p, "to": dest, "is_capture": false, "captured": Vector2i(-1, -1)})
			var after: int = _ai_threatened_count(sim, ai_team, human_team)
			if after < best_after:
				best_after = after
				best_pos = from_p
				best_dest = dest
	if best_pos == null:
		return null
	_ai_pending_move = {"from": best_pos, "to": best_dest, "is_capture": false, "captured": Vector2i(-1, -1)}
	return best_pos

# Investida Heroica: só vale a pena quando os 2 passos levam uma peça comum à
# fileira de promoção (virar Dama um turno antes) e a Dama não é capturada na
# hora. Antes qualquer peça servia e a IA gastava a carta andando 1 casa.
func _ai_find_heroic_advance_target(board: Board, ai_team: int) -> Variant:
	var promo_row: int = board.rows - 1 if ai_team != board.human_team_color else 0
	var step: int = 1 if ai_team != board.human_team_color else -1
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p == Board.EMPTY or p.owner_team != ai_team or p.is_king:
				continue
			if r + 2 * step != promo_row:
				continue
			for dx in [-1, 1]:
				var r1: int = r + step
				var c1: int = c + dx
				var r2: int = r + 2 * step
				var c2: int = c + 2 * dx
				if not board.is_valid_pos(r1, c1) or not board.is_valid_pos(r2, c2):
					continue
				if board.grid[r1][c1] != Board.EMPTY or board.grid[r2][c2] != Board.EMPTY:
					continue
				if _ai_landing_is_safe(board, Vector2i(c, r), Vector2i(c2, r2), ai_team):
					_ai_pending_move = {"from": Vector2i(c, r), "to": Vector2i(c2, r2), "is_capture": false, "captured": Vector2i(-1, -1)}
					return Vector2i(c, r)
	return null

# Simula a peça indo para `to` e vê se o jogador consegue capturá-la em seguida.
func _ai_landing_is_safe(board: Board, from: Vector2i, to: Vector2i, ai_team: int) -> bool:
	var sim: Board = board.clone()
	sim.make_move({"from": from, "to": to, "is_capture": false, "captured": Vector2i(-1, -1)})
	var enemy: int = Board.BLACK if ai_team == Board.WHITE else Board.WHITE
	for m in sim.get_all_valid_moves(enemy):
		if m.get("is_capture", false) and m["captured"] == to:
			return false
	return true

func _process_boss_turn_events() -> void:
	var host = _host
	if host.current_duel != null and host.current_duel.sandstorm != null:
		await _process_sandstorm_events(host.current_duel.sandstorm)
	if host.current_duel != null and host.current_duel.bridge != null:
		await _process_bridge_events(host.current_duel.bridge)
	if host.current_duel != null and host.current_duel.tide != null:
		await _process_tide_events(host.current_duel.tide, host.current_turn)
	if host.current_duel != null and host.current_duel.refuge and host.current_duel.advance_refuge():
		Sfx.play("farol_gira")
		host.rule_banner_view.pop_rule_trigger(_cell_center(Vector2i(host.board.refuge_col, 0)), "O FAROL GIRA", Color(0.85, 0.95, 1.0))
	if host.current_duel != null and host.current_duel.gears != null:
		await _process_gear_events(host.current_duel.gears)
	# Irmão: a segunda Lei pode trazer a maré (Costa) ou o mecanismo (Arquivo)
	var second = host.irmao.second if host.irmao != null else null
	if second != null and second.tide != null:
		await _process_tide_events(second.tide, host.current_turn)
	if second != null and second.gears != null:
		await _process_gear_events(second.gears)
	if not (host.current_duel is DuelBoss):
		return
	await _process_one_boss(host.current_duel as DuelBoss)
	if second != null and not host.is_game_over:
		await _process_one_boss(second)
	# Irmão: a cada 6 rodadas ele troca as duas Leis copiadas (IrmaoRotation)
	if host.irmao != null:
		await host.irmao.after_ply(host)

func _process_one_boss(boss_duel: DuelBoss) -> void:
	var host = _host
	if boss_duel is DuelBossMine:
		(boss_duel as DuelBossMine).mover_team = host.current_turn
	elif boss_duel is DuelBossCume:
		(boss_duel as DuelBossCume).mover_team = host.current_turn
	elif boss_duel is DuelBossCaldeira:
		(boss_duel as DuelBossCaldeira).mover_team = host.current_turn
	elif boss_duel is DuelBossCosta:
		(boss_duel as DuelBossCosta).mover_team = host.current_turn
	elif boss_duel is DuelBossArquivo:
		(boss_duel as DuelBossArquivo).mover_team = host.current_turn
	await _process_boss_law_events(boss_duel)
	if boss_duel.should_trigger_devour:
		boss_duel.should_trigger_devour = false
		# Pequena pausa antes do ataque — sem ela, a língua disparava
		# imediatamente colada no movimento anterior, sem nenhum respiro
		# pro jogador perceber o que está acontecendo.
		await get_tree().create_timer(0.4).timeout
		await host.frog_animation_view.play_tongue_attack(host.board, boss_duel.pending_devour_tiles)

		if boss_duel.should_spawn_new_flies:
			boss_duel.should_spawn_new_flies = false
			boss_duel.roll_next_hazard_tiles()
			await host.frog_animation_view.spawn_new_flies(boss_duel.hazard_tiles)
	elif boss_duel.should_spawn_new_flies:
		boss_duel.should_spawn_new_flies = false
		boss_duel.roll_next_hazard_tiles()
		await host.frog_animation_view.spawn_new_flies(boss_duel.hazard_tiles)

# Ponte de corda (Cume): a ponte balança e as peças das colunas marcadas deslizam
# uma casa na diagonal, para dentro.
func _process_bridge_events(br: BridgeMod) -> void:
	var host = _host
	for ev in br.advance():
		if ev["type"] != "sway":
			continue
		var center = host.board_offset + Vector2(host.board.cols * host.cell_size / 2.0, host.board.rows * host.cell_size / 2.0)
		host.rule_banner_view.pop_rule_trigger(center, "A PONTE BALANÇA!", Color(0.95, 0.8, 0.55), "bridge")
		Sfx.play("lei")
		Juice.shake(host, 7.0, 0.35)
		var moves: Array = ev["moves"]
		if moves.is_empty():
			await get_tree().create_timer(0.5).timeout
			continue
		await CardFx.slide(host, moves, 0.5)
		_crown_relocated(moves)

# Costa do Farol: cartas na garrafa, correnteza e a maré subindo/descendo.
func _process_tide_events(tm: TideMod, mover: int) -> void:
	var host = _host
	for ev in tm.advance(mover):
		match String(ev["type"]):
			"pool":
				await _bottle_pickup(ev["pos"], int(ev["team"]))
			"current":
				var moves: Array = ev["moves"]
				host.rule_banner_view.pop_rule_trigger(_cell_center(moves[0][0]), "CORRENTEZA!", Color(0.55, 0.85, 0.9), "tide")
				if host.current_duel is DuelBoss:
					host.boss_say("law_current")
				Sfx.play("correnteza")
				await CardFx.slide(host, moves, 0.45)
				_crown_relocated(moves)
			"tide":
				var center = host.board_offset + Vector2(host.board.cols * host.cell_size / 2.0, host.board.rows * host.cell_size / 2.0)
				host.rule_banner_view.pop_rule_trigger(center, "A MARÉ SOBE!" if ev["rising"] else "A MARÉ BAIXA", Color(0.55, 0.85, 0.9), "tide")
				if host.current_duel is DuelBoss and ev["rising"]:
					host.boss_say("law_tide")
				Sfx.play("mare_sobe" if ev["rising"] else "correnteza")
				await get_tree().create_timer(0.45).timeout
	host.queue_redraw()

# Carta na garrafa (Costa): quem pousou na casa ganha uma carta aleatória. Vai
# para a mão; com a mão cheia, fica no topo da pilha (é a próxima compra).
# Vale só para este duelo (como uma carta comprada).
func _bottle_pickup(pos: Vector2i, team: int) -> void:
	var host = _host
	var mine: bool = team == host.human_team
	var card: ActionCard = null
	if mine:
		var biome: String = LootTables.current_biome()
		var pool: Array[ActionCard] = LootTables.get_player_action_cards().filter(func(c: ActionCard): return LootTables.card_fits_biome(c.id, biome))
		var pick: Array[ActionCard] = LootTables.pick_weighted_actions(pool, 1)
		if not pick.is_empty():
			card = pick[0]
	else:
		var ai_pick: Array[ActionCard] = LootTables.get_ai_starting_deck(1, 4)
		if not ai_pick.is_empty():
			card = ai_pick[0]
	var mgr: CardDeckManager = host.action_cards.card_deck_mgr if mine else ai_deck_mgr
	Sfx.play("agua_respingo")
	if card == null or mgr == null:
		host.rule_banner_view.pop_rule_trigger(_cell_center(pos), "GARRAFA VAZIA", Color(0.75, 0.92, 0.88), "tide")
		await get_tree().create_timer(0.3).timeout
		return
	if mgr.hand.size() < CardDeckManager.MAX_HAND_SIZE:
		mgr.hand.append(card)
	else:
		mgr.draw_pile.append(card)   # topo da pilha: a próxima compra
	mgr.hand_updated.emit()
	if mine:
		Sfx.play("carta")
		host.rule_banner_view.pop_rule_trigger(_cell_center(pos), "CARTA NA GARRAFA: %s!" % card.name.to_upper(), Color(0.75, 0.92, 0.88), "tide")
	else:
		host.rule_banner_view.pop_rule_trigger(_cell_center(pos), "O INIMIGO PEGOU A GARRAFA", Color(0.75, 0.92, 0.88), "tide")
	await get_tree().create_timer(0.45).timeout

# Arquivo das Horas: ampulheta, estantes deslizando e a engrenagem dando meia-volta.
func _process_gear_events(gm: GearMod) -> void:
	var host = _host
	for ev in gm.advance():
		match String(ev["type"]):
			"hourglass":
				host.rule_banner_view.pop_rule_trigger(_cell_center(ev["pos"]), "AMPULHETA! O TEMPO PARA", Color(0.96, 0.82, 0.44), "hourglass")
				host.sudden_death_mgr.apply_pause(4)
				Sfx.play("ampulheta")
				await get_tree().create_timer(0.4).timeout
			"shelves":
				Sfx.play("estante_rodinhas")
				await CardFx.slide(host, ev["moves"], 0.4)
			"gear":
				var b: Vector2i = ev["block"]
				var center: Vector2 = host.board_offset + (Vector2(b) + Vector2(1, 1)) * host.cell_size
				host.rule_banner_view.pop_rule_trigger(center, "A ENGRENAGEM GIRA!", Color(0.96, 0.78, 0.35), "gear")
				if host.current_duel is DuelBoss:
					host.boss_say("law_gear")
				Sfx.play("engrenagem")
				Juice.shake(host, 4.0, 0.25)
				var moves: Array = ev["moves"]
				if moves.is_empty():
					await get_tree().create_timer(0.4).timeout
					continue
				await CardFx.slide(host, moves, 0.5)
				_crown_relocated(moves)
	host.queue_redraw()

# Tempestade de areia: a rajada passa pela fileira marcada e as peças ali deslizam uma
# casa na diagonal (somem num redemoinho de areia e reaparecem na casa nova).
func _process_sandstorm_events(st: SandstormMod) -> void:
	var host = _host
	for ev in st.advance():
		if ev["type"] != "gust":
			continue
		var center = host.board_offset + Vector2(host.board.cols * host.cell_size / 2.0, (float(ev["row"]) + 0.5) * host.cell_size)
		host.rule_banner_view.pop_rule_trigger(center, "RAJADA DE AREIA!", Color(0.95, 0.78, 0.45), "sandstorm")
		Sfx.play("lei")
		var moves: Array = ev["moves"]
		if moves.is_empty():
			await get_tree().create_timer(0.5).timeout
			continue
		# As peças DESLIZAM da casa de origem até a de destino (o renderer desenha o
		# deslize com rastro de areia); a peça "de verdade" no destino fica escondida.
		for mv in moves:
			host.piece_spawn_scales[mv[1]] = 0.0
		host.gust_anim = {"moves": moves, "k": 0.0, "dir": int(ev.get("dir", st.dir)), "sand": true}
		var slide = create_tween()
		slide.tween_method(func(v): host.gust_anim["k"] = v, 0.0, 1.0, 0.6)
		await slide.finished
		host.gust_anim = {}
		_crown_relocated(moves)
		var tw = create_tween().set_parallel(true)
		for mv in moves:
			var to: Vector2i = mv[1]
			tw.tween_method(func(v): host.piece_spawn_scales[to] = v, 1.18, 1.0, 0.18)
		await tw.finished
		for mv2 in moves:
			host.piece_spawn_scales.erase(mv2[1])

# Eventos das Leis do chefe que não são do Sapo (Noite da Coruja / Floresta
# Fecha): a lógica vive em DuelBoss.advance_turn(); aqui só se mostra.
# Casa de um evento de Lei (para o balão do chefe apontar), se ele tiver uma.
func _ev_cell(ev: Dictionary) -> Vector2i:
	for k in ["pos", "cell", "at", "target", "to", "center"]:
		var v = ev.get(k, null)
		if v is Vector2i:
			return v
	for k in ["cells", "area", "positions"]:
		var arr = ev.get(k, null)
		if arr is Array and not arr.is_empty() and arr[0] is Vector2i:
			return arr[arr.size() / 2]
	return Vector2i(-1, -1)

func _process_boss_law_events(boss_duel: DuelBoss) -> void:
	var host = _host
	var center = host.board_offset + Vector2(host.board.cols * host.cell_size / 2.0, host.board.rows * host.cell_size / 2.0)
	for ev in boss_duel.advance_turn():
		if ev["type"] != "fireflies" and not (ev["type"] in ["lava_flow", "foundry_fill", "cauldron_fill", "crabs", "debris", "errata_end", "page_warn", "clock", "sand_drop", "shadow_move"]):
			host.boss_say("law_" + str(ev["type"]), false, _ev_cell(ev))
		match ev["type"]:
			# ---------------- Costa (o Faroleiro) ----------------
			"debris":
				# a correnteza leva os destroços; os que saem do tabuleiro somem num respingo
				if not ev["moves"].is_empty():
					Sfx.play("correnteza")
					await CardFx.slide(host, ev["moves"], 0.45)
				for gp in ev["gone"]:
					Juice.burst(host, _cell_center(gp), Color(0.8, 0.93, 1.0), 8, 140.0, 0.5, maxf(2.0, host.cell_size / 22.0), -80.0, 120.0, Vector2.UP)
				for sp in ev["spawned"]:
					Sfx.play("agua_respingo")
					Juice.ring(host, _cell_center(sp), host.cell_size * 0.6, Color(0.8, 0.93, 1.0), 4.0, 0.35)
					host.rule_banner_view.pop_rule_trigger(_cell_center(sp), "DESTROÇO À DERIVA!", Color(0.85, 0.75, 0.55), "debris", host.ai_team)
				if not ev["spawned"].is_empty():
					host.boss_say("law_debris")
					await get_tree().create_timer(0.3).timeout
			"anchor":
				await _anchor_drop(ev["pos"])
			"anchor_free":
				Sfx.play("ancora_solta")
				host.rule_banner_view.pop_rule_trigger(_cell_center(ev["pos"]), "ÂNCORA SOLTA!", Color(0.6, 0.95, 0.75), "anchor")
				await get_tree().create_timer(0.3).timeout
			"crabs":
				Sfx.play("caranguejo")
				await CardFx.slide(host, ev["moves"], 0.4)
			"storm_cloud":
				Sfx.play("trovao_longe")
				host.rule_banner_view.pop_rule_trigger(_cell_center(ev["center"]), "O RAIO VAI CAIR AQUI!", Color(0.7, 0.78, 0.95), "storm")
				await get_tree().create_timer(0.4).timeout
			"storm_strike":
				await _storm_strike(ev)
			"beam_pull":
				Sfx.play("farol_gira")
				var rowc: Vector2 = host.board_offset + Vector2(host.board.cols * host.cell_size / 2.0, (float(ev["row"]) + 0.5) * host.cell_size)
				host.rule_banner_view.pop_rule_trigger(rowc, "O FACHO VEIO ATRÁS DE VOCÊ!", Color(1.0, 0.92, 0.6), "fog_beam")
				await get_tree().create_timer(0.3).timeout
			"crab_pinch":
				Sfx.play("caranguejo_belisca")
				host.rule_banner_view.pop_rule_trigger(_cell_center(ev["pos"]), "BELISCADA! PERDE A VEZ", Color(1.0, 0.55, 0.4), "crabs")
				Juice.shake(host, 3.0, 0.15)
				await get_tree().create_timer(0.35).timeout
			# ---------------- Arquivo (o Cronista) ----------------
			"sand_drop":
				var arq_s = host.law_duel_of(DuelBossArquivo)
				if arq_s != null:
					arq_s.set_meta("sand_anim", {"t0": Time.get_ticks_msec()})
				Sfx.play("areia_escorre")
				await get_tree().create_timer(0.35).timeout
			"sand_full":
				var arq_f = host.law_duel_of(DuelBossArquivo)
				if arq_f != null:
					arq_f.set_meta("sand_anim", {"t0": Time.get_ticks_msec(), "full": true})
				host.extra_turns_by_team[host.ai_team] = int(host.extra_turns_by_team.get(host.ai_team, 0)) + 1
				Sfx.play("areia_escorre_fim")
				host.rule_banner_view.pop_rule_trigger(center, "O TEMPO ESCORREU! TURNO EXTRA DO CRONISTA", Color(0.96, 0.82, 0.44), "time_drain", host.ai_team)
				Juice.shake(host, 3.0, 0.2)
				await get_tree().create_timer(0.5).timeout
			"sand_reset":
				var arq_r = host.law_duel_of(DuelBossArquivo)
				if arq_r != null:
					arq_r.set_meta("sand_anim", {"t0": Time.get_ticks_msec(), "flip": true, "from": int(ev.get("from", 2))})
				Sfx.play("areia_vira")
				host.rule_banner_view.pop_rule_trigger(center, "AMPULHETA VIRADA!", Color(0.6, 0.95, 0.75), "time_drain")
				await get_tree().create_timer(0.35).timeout
			"silence":
				var arq_q = host.law_duel_of(DuelBossArquivo)
				if arq_q != null:
					arq_q.set_meta("shh_anim", {"t0": Time.get_ticks_msec()})
				Sfx.play("shh")
				host.rule_banner_view.pop_rule_trigger(center, "SILÊNCIO NA BIBLIOTECA: NINGUÉM JOGA CARTAS", Color(0.8, 0.85, 1.0), "library_silence")
				await get_tree().create_timer(0.9).timeout
			"errata":
				Sfx.play("errata")
				host.rule_banner_view.pop_rule_trigger(center, "ERRATA: %s RISCADA!" % str(ev["name"]).to_upper(), Color(0.55, 0.65, 0.95), "errata")
				await get_tree().create_timer(0.55).timeout
			"errata_end":
				host.rule_banner_view.pop_rule_trigger(center, "%s VOLTOU" % str(ev["name"]).to_upper(), Color(0.75, 0.9, 0.7), "errata")
				await get_tree().create_timer(0.35).timeout
			"page_warn":
				host.boss_say("law_page_warn")
				Sfx.play("pagina_vira", -6.0)
				host.rule_banner_view.pop_rule_trigger(center, "AS PÁGINAS VÃO VIRAR!", Color(0.95, 0.85, 0.6), "page_turn")
				await get_tree().create_timer(0.45).timeout
			"page_turn":
				Sfx.play("pagina_vira")
				host.rule_banner_view.pop_rule_trigger(center, "PÁGINA VIRADA!", Color(0.95, 0.85, 0.6), "page_turn")
				if boss_duel is DuelBossArquivo:
					boss_duel.set_meta("page_anim", {"rows": ev["rows"], "t0": Time.get_ticks_msec()})
				var pmoves: Array = ev["moves"]
				if pmoves.is_empty():
					await get_tree().create_timer(0.5).timeout
				else:
					await CardFx.slide(host, pmoves, 0.55)
					_crown_relocated(pmoves)
			"rewind_page":
				Sfx.play("pagina_vira", 0.0, 0.7)
				host.rule_banner_view.pop_rule_trigger(_cell_center(ev["pos"]), "DESESCRITO! A PEÇA VOLTOU", Color(0.95, 0.5, 0.45), "rewind_page")
				var rp: Vector2i = ev["pos"]
				host.piece_spawn_scales[rp] = 0.0
				var twr = create_tween()
				twr.tween_method(func(v): host.piece_spawn_scales[rp] = v, 0.0, 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				await twr.finished
				host.piece_spawn_scales.erase(rp)
			"clock":
				Sfx.play("relogio_tic")
				var hits: Array = ev["hit"]
				if not hits.is_empty():
					host.boss_say("law_clock_hit")
					for hp in hits:
						host.rule_banner_view.pop_rule_trigger(_cell_center(hp), "PERDEU A HORA!", Color(0.96, 0.82, 0.44), "clock_hands")
					await get_tree().create_timer(0.45).timeout
			# ---------------- Caldeira (a Ferreira) ----------------
			"anvil_crown":
				var mine: bool = int(ev["team"]) == host.human_team
				host.rule_banner_view.pop_rule_trigger(center, "MARTELADA NA BIGORNA!", Color(1.0, 0.7, 0.3), "anvil")
				for ap in ev["tiles"]:
					await _anvil_strike(ap)
					host.boss_say("promote_player" if mine else "promote_boss")
					host.animating_coronation_tile = ap
					await host.king_animation_view.play_coronation(_cell_center(ap), host.cell_size, host.board.grid[ap.y][ap.x])
					host.animating_coronation_tile = Vector2i(-1, -1)
			"foundry_fill":
				host.board.rule_fired.emit("foundry")
				Sfx.play("moeda_conta", -4.0, 0.7 + 0.15 * float(ev["count"]))
			"foundry_pour":
				host.rule_banner_view.pop_rule_trigger(center, "A FERREIRA DERRAMA UMA PEÇA NOVA!", Color(1.0, 0.62, 0.3), "foundry")
				Sfx.play("brotar")
				var twf = create_tween().set_parallel(true)
				for fp2 in ev["tiles"]:
					host.piece_spawn_scales[fp2] = 0.0
					Juice.burst(host, _cell_center(fp2), Color(1.0, 0.6, 0.2), 16, 220.0, 0.5, maxf(3.0, host.cell_size / 18.0), 200.0, 70.0)
					twf.tween_method(func(v): host.piece_spawn_scales[fp2] = v, 0.0, 1.0, 0.5)\
						.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				await twf.finished
				for fp3 in ev["tiles"]:
					host.piece_spawn_scales.erase(fp3)
			"lava_warn":
				host.rule_banner_view.pop_rule_trigger(center, "A LAVA VAI ESCORRER!", Color(1.0, 0.55, 0.25), "lava_flow")
				await get_tree().create_timer(0.55).timeout
			"lava_flow":
				Sfx.play("lava_mare", -10.0, 1.2)
				for hp2 in ev["tiles"]:
					Juice.burst(host, _cell_center(hp2), Color(1.0, 0.55, 0.2), 6, 120.0, 0.35, maxf(2.0, host.cell_size / 24.0), 220.0, 80.0)
				await _last_chance_boss_kills(ev["killed"])
				if not ev["killed"].is_empty():
					host.rule_banner_view.pop_rule_trigger(_cell_center(ev["killed"][0][0]), "ENGOLIDA PELA LAVA!", Color(1.0, 0.5, 0.2), "lava_flow")
					for kv2 in ev["killed"]:
						host.board.piece_destroyed.emit(kv2[0], kv2[1])
					await get_tree().create_timer(0.35).timeout
			"hammer_warn", "hammer_mark":
				var tdama: bool = ev["type"] == "hammer_warn"
				host.rule_banner_view.pop_rule_trigger(center, "A FERREIRA MIRA SUA DAMA!" if tdama else "A FERREIRA MIRA SUA PEÇA!", Color(1.0, 0.45, 0.35), "hammer")
				await get_tree().create_timer(0.6).timeout
			"hammer":
				var hpos: Vector2i = ev["tiles"][0]
				await _anvil_strike(hpos, 9.0 if ev["hit"] else 5.0)
				# Última Chance: a Dama ia ser descoroada pelo martelo (rebaixada).
				# Salva = continua Dama e a coroa NÃO vai para o chefe.
				if ev["hit"] and not ev.get("smashed", false) and ev["piece"] != null:
					var hp: BoardPiece = ev["piece"]
					hp.is_king = true
					if await RuleLastChance.try_save(host, hpos, hp, true):
						var cp0: Vector2i = ev["crown"]
						if cp0.x >= 0 and host.board.grid[cp0.y][cp0.x] != Board.EMPTY:
							host.board.grid[cp0.y][cp0.x].is_king = false
						ev["hit"] = false
						ev["saved"] = true
					else:
						hp.is_king = false
				if ev["hit"] and ev.get("smashed", false):
					host.rule_banner_view.pop_rule_trigger(_cell_center(hpos), "ESMAGADA!", Color(1.0, 0.45, 0.35), "hammer")
					host.board.piece_destroyed.emit(hpos, ev["piece"])
					await get_tree().create_timer(0.45).timeout
				elif ev["hit"]:
					host.rule_banner_view.pop_rule_trigger(_cell_center(hpos), "DESCOROADA!", Color(1.0, 0.45, 0.35), "hammer")
					await get_tree().create_timer(0.5).timeout
					var cpos: Vector2i = ev["crown"]
					if cpos.x >= 0 and host.board.grid[cpos.y][cpos.x] != Board.EMPTY:
						host.boss_say("promote_boss")
						host.animating_coronation_tile = cpos
						await host.king_animation_view.play_coronation(_cell_center(cpos), host.cell_size, host.board.grid[cpos.y][cpos.x])
						host.animating_coronation_tile = Vector2i(-1, -1)
				elif ev["saved"]:
					host.rule_banner_view.pop_rule_trigger(_cell_center(hpos), "PROTEGIDA!", Color(0.6, 0.95, 0.65), "hammer")
					await get_tree().create_timer(0.5).timeout
				else:
					host.rule_banner_view.pop_rule_trigger(_cell_center(hpos), "ERROU!", Color(0.9, 0.85, 0.75), "hammer")
					await get_tree().create_timer(0.45).timeout
			"cauldron_fill":
				host.board.rule_fired.emit("boiling_cauldron")
			"cauldron_warn":
				host.rule_banner_view.pop_rule_trigger(center, "O CALDEIRÃO VAI TRANSBORDAR!", Color(1.0, 0.55, 0.25), "boiling_cauldron")
				Sfx.play("vulcao_ronco", -6.0)
				await get_tree().create_timer(0.6).timeout
			"cauldron":
				host.rule_banner_view.pop_rule_trigger(center, "O CALDEIRÃO TRANSBORDOU!", Color(1.0, 0.5, 0.2), "boiling_cauldron")
				Sfx.play("bomba_impacto", -4.0)
				Juice.shake(host, 10.0, 0.35)
				for cp3 in ev["tiles"]:
					Juice.burst(host, _cell_center(cp3), Color(1.0, 0.55, 0.15), 12, 260.0, 0.5, maxf(3.0, host.cell_size / 18.0), 380.0, 90.0)
				await _last_chance_boss_kills(ev["killed"])
				for kv3 in ev["killed"]:
					host.board.piece_destroyed.emit(kv3[0], kv3[1])
				await get_tree().create_timer(0.45).timeout
			"night":
				host.rule_banner_view.pop_rule_trigger(center, "A NOITE CAI!", Color(0.65, 0.55, 1.0), "owl_night")
				await get_tree().create_timer(0.7).timeout
			"dawn":
				host.rule_banner_view.pop_rule_trigger(center, "AMANHECE!", Color(1.0, 0.85, 0.35), "owl_night")
				await get_tree().create_timer(0.7).timeout
			"vines":
				host.rule_banner_view.pop_rule_trigger(center, "OS CIPÓS SE MOVEM!", Color(0.45, 0.9, 0.4), "vines")
				await get_tree().create_timer(0.5).timeout
			"fireflies":
				# Sem banner (acontece toda rodada): o renderer desliza as luzes.
				host.board.rule_fired.emit("fireflies")
			"sun":
				host.rule_banner_view.pop_rule_trigger(center, "O SOL ESCALDA!", Color(1.0, 0.6, 0.2), "scorching_sun")
				await get_tree().create_timer(0.7).timeout
			"storm":
				host.rule_banner_view.pop_rule_trigger(center, "TEMPESTADE DE AREIA!", Color(0.9, 0.75, 0.45), "sandstorm")
				await get_tree().create_timer(0.7).timeout
			"quicksand":
				host.rule_banner_view.pop_rule_trigger(center, "A AREIA SE MOVE!", Color(0.85, 0.65, 0.35), "quicksand")
				await get_tree().create_timer(0.5).timeout
			"hourglass":
				host.rule_banner_view.pop_rule_trigger(center, "A AREIA FECHA!", Color(0.9, 0.75, 0.45), "hourglass")
				await get_tree().create_timer(0.7).timeout
			"cactus":
				host.rule_banner_view.pop_rule_trigger(center, "UM CACTO BROTA!", Color(0.5, 0.85, 0.4), "cacti")
				Sfx.play("brotar")
				var tw3 = create_tween().set_parallel(true)
				for pos in ev["tiles"]:
					host.piece_spawn_scales[pos] = 0.0
					tw3.tween_method(func(v): host.piece_spawn_scales[pos] = v, 0.0, 1.0, 0.45)\
						.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				await tw3.finished
			"sarcophagus", "mummy":
				var is_mummy: bool = ev["type"] == "mummy"
				host.rule_banner_view.pop_rule_trigger(center, "A MÚMIA DESPERTA!" if is_mummy else "UM SARCÓFAGO SURGE!", Color(0.8, 0.7, 0.4), "sarcophagi")
				Sfx.play("brotar")
				var tw2 = create_tween().set_parallel(true)
				for pos in ev["tiles"]:
					host.piece_spawn_scales[pos] = 0.0
					tw2.tween_method(func(v): host.piece_spawn_scales[pos] = v, 0.0, 1.0, 0.45)\
						.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				await tw2.finished
			"lantern":
				host.rule_banner_view.pop_rule_trigger(center, "O LAMPIÃO ACENDE!", Color(1.0, 0.88, 0.5), "lantern")
				Sfx.play("lei")
				for hp in ev["hit"]:
					var hc = host.board_offset + Vector2(hp.x * host.cell_size + host.cell_size / 2.0, hp.y * host.cell_size + host.cell_size / 2.0)
					host.rule_banner_view.pop_rule_trigger(hc, "OFUSCADA!", Color(1.0, 0.95, 0.65))
				await get_tree().create_timer(0.8).timeout
			"crystal":
				host.rule_banner_view.pop_rule_trigger(center, "UM CRISTAL BROTA!", Color(0.72, 0.6, 1.0), "ricochet")
				Sfx.play("brotar")
				await get_tree().create_timer(0.5).timeout
			"cave_warn":
				host.rule_banner_view.pop_rule_trigger(center, "O TETO ESTÁ RACHANDO!", Color(1.0, 0.55, 0.45), "cave_in")
				await get_tree().create_timer(0.6).timeout
			"cave_in":
				host.rule_banner_view.pop_rule_trigger(center, "DESABAMENTO!", Color(1.0, 0.55, 0.45), "cave_in")
				if host.mine_overlay != null:
					await host.mine_overlay.play_cave_in(ev["rocks"], ev["killed"])
				else:
					for kv in ev["killed"]:
						host.board.piece_destroyed.emit(kv[0], kv[1])
				await get_tree().create_timer(0.3).timeout
			"nugget_spawn":
				Sfx.play("brotar")
				var tw4 = create_tween()
				host.board.rule_fired.emit("nuggets")
				tw4.tween_interval(0.25)
				await tw4.finished
			"freeze":
				host.rule_banner_view.pop_rule_trigger(center, "GEADA!", Color(0.7, 0.9, 1.0), "frost")
				Sfx.play("bloqueio")
				for fp in ev["tiles"]:
					var fc = _cell_center(fp)
					host.rule_banner_view.pop_rule_trigger(fc, "CONGELOU!", Color(0.78, 0.94, 1.0))
					Juice.ring(host, fc, host.cell_size * 0.6, Color(0.75, 0.92, 1.0), 4.0, 0.3)
					Juice.burst(host, fc, Color(0.85, 0.95, 1.0), 10, 180.0, 0.4, maxf(3.0, host.cell_size / 20.0), 120.0, 60.0)
				await get_tree().create_timer(0.6).timeout
			"thaw":
				for tp in ev["tiles"]:
					var tc = _cell_center(tp)
					host.rule_banner_view.pop_rule_trigger(tc, "DEGELOU!", Color(0.6, 0.85, 1.0))
					CumeBossFx.play_shatter(host, tc, host.cell_size)
					Juice.burst(host, tc, Color(0.6, 0.85, 1.0), 8, 140.0, 0.35, maxf(2.0, host.cell_size / 24.0), 260.0, 90.0)
				await get_tree().create_timer(0.35).timeout
			"avalanche_warn":
				var wn: int = int(ev.get("count", 1))
				host.rule_banner_view.pop_rule_trigger(center, "A NEVE ESTÁ ESTALANDO!" if wn <= 1 else "%d ENCOSTAS ESTALANDO!" % wn, Color(0.8, 0.92, 1.0), "avalanche")
				await get_tree().create_timer(0.6).timeout
			"avalanche":
				var an: int = int(ev.get("count", 1))
				host.rule_banner_view.pop_rule_trigger(center, "AVALANCHE!" if an <= 1 else "AVALANCHE x%d!" % an, Color(0.85, 0.95, 1.0), "avalanche")
				Sfx.play("lei")
				var amoves: Array = ev["moves"]
				for t in ev["tiles"]:
					Juice.burst(host, _cell_center(t), Color(0.92, 0.97, 1.0), 6, 160.0, 0.5, maxf(3.0, host.cell_size / 16.0), 300.0, 90.0)
				if not amoves.is_empty():
					await CardFx.slide(host, amoves, 0.45)
					_crown_relocated(amoves)
				for sp in ev["snow"]:
					Juice.dust(host, _cell_center(sp), host.cell_size)
				if not ev["snow"].is_empty():
					Sfx.play("bloqueio")
				await get_tree().create_timer(0.25).timeout
			"rope_tie":
				# Cordada: as cordas mudaram de dupla (sem faixa, só um estalo nas peças novas).
				for rp in ev["tiles"]:
					Juice.burst(host, _cell_center(rp), Color(0.85, 0.7, 0.45), 6, 120.0, 0.3, maxf(2.0, host.cell_size / 26.0), 200.0, 80.0)
				await get_tree().create_timer(0.2).timeout
			"rope_break":
				var tiles: Array = ev["tiles"]
				var mid: Vector2 = (_cell_center(tiles[0]) + _cell_center(tiles[1])) / 2.0
				host.rule_banner_view.pop_rule_trigger(mid, "A CORDA ARREBENTOU!", Color(0.95, 0.8, 0.55), "rope")
				Juice.burst(host, mid, Color(0.85, 0.7, 0.45), 8, 160.0, 0.4, maxf(2.0, host.cell_size / 24.0), 260.0, 90.0)
				await get_tree().create_timer(0.5).timeout
			"winded":
				for wp in ev["tiles"]:
					host.rule_banner_view.pop_rule_trigger(_cell_center(wp), "SEM FÔLEGO!", Color(0.8, 0.92, 1.0), "thin_air")
				await get_tree().create_timer(0.5).timeout
			"polar":
				host.rule_banner_view.pop_rule_trigger(center, "A AURORA ACENDE!", Color(0.55, 1.0, 0.8), "polar")
				for lp in ev["tiles"]:
					Juice.ring(host, _cell_center(lp), host.cell_size * 0.55, Color(0.55, 1.0, 0.8), 4.0, 0.35)
				await get_tree().create_timer(0.55).timeout
			"trees":
				host.rule_banner_view.pop_rule_trigger(center, "A FLORESTA SE FECHA!", Color(0.45, 0.9, 0.4), "closing_forest")
				var tw = create_tween().set_parallel(true)
				for pos in ev["tiles"]:
					host.piece_spawn_scales[pos] = 0.0
					tw.tween_method(func(v): host.piece_spawn_scales[pos] = v, 0.0, 1.0, 0.45)\
						.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				await tw.finished

func end_turn() -> void:
	await _conclude_turn(_host.human_team)

# Leis da Mina: anima o que o último make_move fez (vagoneta, pepita coletada) e
# devolve a casa onde a peça terminou. Se a 3ª pepita coroou OUTRA peça (quem
# coletou já era Dama), a coroação dela toca aqui.
var _nugget_crowned_at := Vector2i(-1, -1)

func _play_mine_move_events(pos: Vector2i, by_player: bool) -> Vector2i:
	var host = _host
	var board: Board = host.board
	_nugget_crowned_at = Vector2i(-1, -1)
	if board.mine_events.is_empty():
		return pos
	var evs: Array = board.mine_events.duplicate()
	board.mine_events.clear()
	for ev in evs:
		match ev["type"]:
			"ice_crack":
				# Gelo Fino: a casa de onde a peça saiu trincou.
				Juice.burst(host, _cell_center(ev["pos"]), Color(0.9, 0.97, 1.0), 5, 110.0, 0.25, maxf(2.0, host.cell_size / 28.0), 200.0, 70.0)
			"ice_break":
				# Gelo Fino: segunda saída, a casa afunda.
				var bc = _cell_center(ev["pos"])
				host.rule_banner_view.pop_rule_trigger(bc, "O GELO CEDEU!", Color(0.7, 0.9, 1.0), "thin_ice")
				Sfx.play("bloqueio")
				Juice.ring(host, bc, host.cell_size * 0.6, Color(0.75, 0.92, 1.0), 4.0, 0.3)
				Juice.burst(host, bc, Color(0.85, 0.95, 1.0), 14, 220.0, 0.45, maxf(3.0, host.cell_size / 18.0), 320.0, 80.0)
				Juice.burst(host, bc, Color(0.2, 0.35, 0.55), 8, 140.0, 0.4, maxf(3.0, host.cell_size / 20.0), 300.0, 80.0)
				await get_tree().create_timer(0.3).timeout
			"crown_price":
				# Preço da Coroa: coroou, e a peça mais atrasada derrete na forja.
				var vc = _cell_center(ev["pos"])
				host.boss_say("law_crown_price")
				Sfx.play("lava_mare", -6.0, 1.3)
				host.board.piece_destroyed.emit(ev["pos"], ev["piece"])
				Juice.ring(host, vc, host.cell_size * 0.6, Color(1.0, 0.55, 0.2), 4.0, 0.3)
				Juice.burst(host, vc, Color(1.0, 0.55, 0.2), 14, 160.0, 0.5, maxf(3.0, host.cell_size / 20.0), -120.0, 80.0)
				Juice.burst(host, vc, Color(1.0, 0.85, 0.4), 8, 120.0, 0.4, maxf(2.0, host.cell_size / 26.0), -80.0, 60.0)
				host.rule_banner_view.pop_rule_trigger(vc, "DERRETEU NA FORJA!", Color(1.0, 0.55, 0.25), "crown_price")
				await get_tree().create_timer(0.45).timeout
			"slide":
				# Gelo Escorregadio: a peça desliza mais uma casa.
				pos = ev["to"]
				Sfx.play("salto")
				host.rule_banner_view.pop_rule_trigger(_cell_center(ev["from"]), "ESCORREGOU!", Color(0.7, 0.9, 1.0), "ice")
				await CardFx.slide(host, [[ev["from"], ev["to"]]], 0.22)
			"rope":
				# Cordada: a parceira é puxada para a casa da vítima.
				host.rule_banner_view.pop_rule_trigger(_cell_center(ev["to"]), "PUXADA PELA CORDA!", Color(0.95, 0.8, 0.55), "rope")
				Sfx.play("salto")
				await CardFx.slide(host, [[ev["from"], ev["to"]]], 0.3)
			"rail":
				pos = ev["to"]
				if host.mine_overlay != null:
					await host.mine_overlay.play_rail_ride(ev)
			"nugget":
				if host.mine_overlay != null:
					await host.mine_overlay.play_nugget(ev)
				var cp: Vector2i = ev["crown"]
				if cp == ev["pos"]:
					_nugget_crowned_at = cp
				if cp != Vector2i(-1, -1) and cp != ev["pos"] and board.grid[cp.y][cp.x] != Board.EMPTY:
					host.boss_say("promote_player" if by_player else "promote_boss")
					var cc = host.board_offset + Vector2(cp.x * host.cell_size + host.cell_size / 2.0, cp.y * host.cell_size + host.cell_size / 2.0)
					host.animating_coronation_tile = cp
					await host.king_animation_view.play_coronation(cc, host.cell_size, board.grid[cp.y][cp.x])
					host.animating_coronation_tile = Vector2i(-1, -1)
	return pos

# Salto da peça. No RICOCHETE ela não voa direto: pula por cima da vítima até o
# cristal, bate nele (clarão + estilhaços + "RICOCHETE!") e quica para a casa
# espelhada — assim dá para ver de onde veio o desvio.
func _animate_move(from_center: Vector2, to_center: Vector2, piece: BoardPiece, m: Dictionary, was_capture: bool) -> void:
	var host = _host
	if not m.has("ricochet"):
		await host.piece_movement_view.play_move_jump(from_center, to_center, piece, host.cell_size, was_capture)
		return
	var crystal: Vector2i = m["ricochet"]
	var cc: Vector2 = host.board_offset + Vector2(crystal.x * host.cell_size + host.cell_size / 2.0, crystal.y * host.cell_size + host.cell_size / 2.0)
	# para um pouco antes do cristal (a peça "bate" na face dele)
	var hit: Vector2 = cc.lerp(from_center, 0.18)
	await host.piece_movement_view.play_move_jump(from_center, hit, piece, host.cell_size, true)
	Sfx.play("bloqueio")
	Juice.ring(host, cc, host.cell_size * 0.75, Color(0.85, 0.75, 1.0), 5.0, 0.28)
	Juice.burst(host, cc, Color(0.85, 0.8, 1.0), 12, 260.0, 0.45, maxf(3.0, host.cell_size / 18.0), 200.0, 180.0)
	Juice.flash_square(host, cc, host.cell_size, Color(0.8, 0.7, 1.0, 0.6), 0.16)
	_pop_ricochet(crystal)
	await host.piece_movement_view.play_move_jump(hit, to_center, piece, host.cell_size, false)

func _pop_ricochet(mirror: Vector2i) -> void:
	var host = _host
	var c = host.board_offset + Vector2(mirror.x * host.cell_size + host.cell_size / 2.0, mirror.y * host.cell_size + host.cell_size / 2.0)
	host.rule_banner_view.pop_rule_trigger(c, "RICOCHETE!", Color(0.72, 0.6, 1.0), "ricochet")

# ==========================================
# JOGADAS DE BÔNUS DO JOGADOR NO MESMO TURNO
# ==========================================
# Fontes que dão mais uma jogada dentro do MESMO turno, e como se somam:
#   - Combo (captura em cadeia): obrigatório, resolvido antes de chegar aqui.
#   - Dama Voadora (board.extra_move_piece): a Dama marcada joga de novo logo
#     depois de se mover. Fica armada o turno todo (se outra peça mexer antes,
#     por exemplo no passo do Segundo Movimento, a Dama ainda pode usar).
#   - Segundo Movimento (Lei, try_consume_extra_step): depois de um passo SEM
#     captura, mais uma jogada com qualquer peça. Uma vez por turno.
#   - Avanço Heroico / Recuar (board.bonus_moves): direções extras para UMA peça;
#     valem até essa peça se mover ou o turno acabar (não somem se outra peça
#     jogar antes).
#   - Turno Extra (carta Segundo Turno, Moeda da Segunda Chance, Lei Frenesi):
#     um turno novo inteiro, resolvido em _conclude_turn; o Segundo Movimento
#     volta a valer nele.
# Ordem quando várias valem ao mesmo tempo: Dama Voadora primeiro (não gasta o
# passo da Lei), depois o Segundo Movimento. Ignorar a Dama Voadora ainda deixa
# o passo da Lei, se ele couber. Devolve true se ofereceu uma jogada de bônus.
var _bonus_last_was_capture: bool = false
var _bonus_last_pos: Vector2i = Vector2i(-1, -1)

func _offer_bonus_move(pos: Vector2i, moving_piece: BoardPiece, was_capture: bool) -> bool:
	var host = _host
	var board = host.board
	_bonus_last_was_capture = was_capture
	_bonus_last_pos = pos
	var fly_piece: BoardPiece = board.extra_move_piece
	if fly_piece != null and fly_piece == moving_piece:
		board.extra_move_piece = null   # a Dama usou a jogada dela agora
		if fly_piece.is_king and board.grid[pos.y][pos.x] == fly_piece:
			var second_moves = board.get_all_valid_moves(host.human_team).filter(func(mv): return mv["from"] == pos)
			if not second_moves.is_empty():
				host.multi_jump_tile = pos
				host.selected_tile = pos
				host.valid_moves_for_selected = second_moves
				host.extra_skip_kind = "fly"
				return true
	return await _offer_extra_step(pos, was_capture)

func _offer_extra_step(pos: Vector2i, was_capture: bool) -> bool:
	var host = _host
	var board = host.board
	if was_capture or board.rule_pipeline == null:
		return false
	for r in board.rule_pipeline.active_rules:
		if r.try_consume_extra_step():
			var center: Vector2 = host.board_offset + Vector2(pos.x * host.cell_size + host.cell_size / 2.0, pos.y * host.cell_size + host.cell_size / 2.0)
			host.rule_banner_view.pop_rule_trigger(center, "PASSO EXTRA!", Color(0.4, 0.9, 0.5), r.id)
			host.extra_skip_kind = "step"
			# Sem essa checagem, se o jogador não tiver NENHUM movimento
			# disponível pro passo extra, o jogo ficaria esperando pra
			# sempre um clique que nunca poderia acontecer (softlock).
			await check_game_over(false)   # o passo extra não conta turno da Morte Súbita
			return true
	return false


# Botão "IGNORAR ... EXTRA": o jogador abre mão do passo extra, da 2ª jogada da
# Dama Voadora ou do turno extra e passa a vez. O turno (e os eventos do chefe)
# contam normalmente, como se ele tivesse jogado. Se sobrar outro turno extra
# acumulado, _conclude_turn o concede em seguida.
func skip_extra() -> void:
	var host = _host
	if host.extra_skip_kind == "" or host.is_game_over or host.is_ai_thinking \
			or host.current_turn != host.human_team or host.is_resolving_card_effect:
		return
	var kind: String = host.extra_skip_kind
	host.extra_skip_kind = ""
	host.multi_jump_tile = Vector2i(-1, -1)
	host.selected_tile = Vector2i(-1, -1)
	host.valid_moves_for_selected = []
	host.action_cards.cancel_selection()
	# Abriu mão da 2ª jogada da Dama Voadora: o passo do Segundo Movimento
	# (se o passo da Dama foi simples) continua valendo.
	if kind == "fly" and await _offer_extra_step(_bonus_last_pos, _bonus_last_was_capture):
		return
	await _process_boss_turn_events()
	if kind == "turn":
		await _conclude_turn(host.human_team)
	else:
		await end_turn()

# Ponto único de conclusão de turno — usado tanto depois do jogador mover
# (end_turn) quanto depois da IA mover (fim de play_ai_turn). Generalizado
# por time: "Segundo Turno" agora funciona pra quem quer que tenha jogado a
# carta, jogador ou IA, em vez de só existir pro caminho do jogador.
func _conclude_turn(team_that_moved: int) -> void:
	var host = _host
	if host.versus and NetSession.active():
		if team_that_moved == host.human_team:
			versus_send({"t": "end"})
		NetSession.get_inst().seed_action()
	host.board.extra_move_piece = null
	host.extra_skip_kind = ""
	# Desafio do Duelo Forte: turnos do jogador e Damas promovidas.
	var dch: DuelChallenge = host.duel_challenge() if not host.versus else null
	if dch != null:
		dch.on_board_checked(host.board, host.human_team)
		if team_that_moved == host.human_team:
			dch.on_player_turn_done()
	host.board.clear_bonus_moves()   # Avanço Heroico/Recuar valem só no turno em que foram usados
	if team_that_moved == host.human_team:
		CardRewind.clear(host)   # o jogador já jogou: não dá mais para rebobinar o turno do inimigo

	# Silêncio / Contragolpe (cartas com efeito por time).
	for tev in host.board.tick_team_card_effects(team_that_moved):
		if host.rule_banner_view == null:
			continue
		var mid: Vector2 = host.board_offset + Vector2(host.board.cols * host.cell_size / 2.0, host.board.rows * host.cell_size / 2.0)
		if tev["type"] == "silence_end":
			host.rule_banner_view.pop_rule_trigger(mid, "CARTAS LIBERADAS", Color(0.7, 0.8, 1.0))
		elif tev["type"] == "counterstrike_end":
			host.rule_banner_view.pop_rule_trigger(mid, "CONTRAGOLPE ACABOU", Color(0.8, 0.65, 0.9))

	# Efeitos temporários das peças de quem acabou de jogar (Emboscada, Herdeiro).
	for ev in host.board.tick_piece_effects(team_that_moved):
		if ev["type"] == "heir_expired" and host.rule_banner_view != null:
			var hp: Vector2i = ev["pos"]
			host.rule_banner_view.pop_rule_trigger(
				host.board_offset + Vector2(hp.x * host.cell_size + host.cell_size / 2.0, hp.y * host.cell_size + host.cell_size / 2.0),
				"COROA PERDIDA", Color(0.8, 0.7, 0.9))
		elif ev["type"] == "thaw" and host.rule_banner_view != null:
			var tp: Vector2i = ev["pos"]
			CumeBossFx.play_shatter(host, _cell_center(tp), host.cell_size)
			Juice.burst(host, _cell_center(tp), Color(0.6, 0.85, 1.0), 8, 140.0, 0.35, maxf(2.0, host.cell_size / 24.0), 260.0, 90.0)
			host.rule_banner_view.pop_rule_trigger(_cell_center(tp), "DEGELOU!", Color(0.6, 0.85, 1.0))

	# Raízes Famintas (lei de chefe): quem capturou fica enraizado no próximo turno.
	var root_spots: Array = host.board.apply_hungry_roots(team_that_moved)
	if not root_spots.is_empty() and host.rule_banner_view != null:
		var rp: Vector2i = root_spots[0]
		host.rule_banner_view.pop_rule_trigger(
			host.board_offset + Vector2(rp.x * host.cell_size + host.cell_size / 2.0, rp.y * host.cell_size + host.cell_size / 2.0),
			"ENRAIZADA!", Color(0.45, 0.85, 0.35), "hungry_roots")

	await _process_card_hazards()
	# Marca-Página: peça marcada que foi capturada volta para a casa dela
	for bp in CardBookmark.restore(host, host.board):
		Sfx.play("pagina_vira")
		Juice.ring(host, _cell_center(bp), host.cell_size * 0.6, Color(0.9, 0.4, 0.4), 4.0, 0.35)
		if host.rule_banner_view != null:
			host.rule_banner_view.pop_rule_trigger(_cell_center(bp), "VOLTOU À PÁGINA!", Color(0.9, 0.45, 0.4))
	# Nota de Rodapé: Lei riscada volta quando o prazo acaba
	for fr in CardFootnote.tick(host, host.board):
		if host.rule_banner_view != null:
			host.rule_banner_view.pop_rule_trigger(
				host.board_offset + Vector2(host.board.cols * host.cell_size / 2.0, host.board.rows * host.cell_size / 2.0),
				"%s VOLTOU" % (fr as RuleCard).name.to_upper(), Color(0.95, 0.85, 0.55))
	# perdas e coroações fora da jogada normal (cartas, Leis, chefes, ambiente)
	await resolve_new_crowns()

	# Turno extra (Segundo Turno, Segunda Chance, Frenesi): o relógio da Morte
	# Súbita só conta o turno quando a sequência do time acaba (o turno + os
	# extras valem como UM turno), senão o bônus encurtava o duelo.
	var extra = host.extra_turns_by_team.get(team_that_moved, 0)
	if await check_game_over(extra <= 0):
		return

	if extra > 0:
		host.extra_turns_by_team[team_that_moved] = extra - 1
		host.rule_banner_view.pop_rule_trigger(
			host.board_offset + Vector2(host.board.cols * host.cell_size / 2.0, host.board.rows * host.cell_size / 2.0),
			"TURNO EXTRA!",
			Color(1.0, 0.85, 0.2)
		)
		if team_that_moved == host.human_team:
			host.action_cards.on_turn_started()
			host.extra_skip_kind = "turn"
			# turno novo de verdade para as Leis: Segundo Movimento volta a valer,
			# Usura cobra, Sangue confere se houve captura (igual a um turno comum)
			if host.board.rule_pipeline != null:
				host.board.rule_pipeline.emit_event(&"turn_started", {}, host.board)
		else:
			play_ai_turn()
		return

	if team_that_moved == host.human_team:
		host.current_turn = host.ai_team
		# VERSUS: as casas temporárias contam uma vez por rodada, no mesmo
		# momento nos dois PCs (quando a vez volta para as brancas).
		if host.versus and host.ai_team == Board.WHITE:
			host.board.tick_scorched_tiles()
		play_ai_turn()
	else:
		host.current_turn = host.human_team
		host.action_cards.on_turn_started()
		host.show_enemy_threats = false
		if not host.versus or host.human_team == Board.WHITE:
			host.board.tick_scorched_tiles()
		if host.board.rule_pipeline != null:
			host.board.rule_pipeline.emit_event(&"turn_started", {}, host.board)

# Efeitos de CARTAS que atuam depois das jogadas: múmias de sarcófagos de carta
# nascendo e a língua da Isca do Sapo. Chamado a cada fim de jogada, antes de
# checar o fim do duelo (a língua pode devorar a última peça de alguém).
func _process_card_hazards() -> void:
	var host = _host
	var board: Board = host.board

	# 1) Múmias dos sarcófagos de carta: nascem para quem jogou a carta.
	var born: Array = []
	for pos in board.released_mummies.duplicate():
		if not board.released_mummy_owner.has(pos):
			continue
		var team: int = board.released_mummy_owner[pos]
		board.released_mummy_owner.erase(pos)
		board.released_mummies.erase(pos)
		if board.grid[pos.y][pos.x] == Board.EMPTY and not board.scorched_tiles.has(pos):
			var mummy := BoardPiece.new(team, false)
			mummy.is_mummy = true
			board.grid[pos.y][pos.x] = mummy
			born.append(pos)
	if not born.is_empty():
		var c0: Vector2i = born[0]
		host.rule_banner_view.pop_rule_trigger(
			host.board_offset + Vector2(c0.x * host.cell_size + host.cell_size / 2.0, c0.y * host.cell_size + host.cell_size / 2.0),
			"A MÚMIA DESPERTA!", Color(0.8, 0.7, 0.4), "sarcophagi")
		var tw = create_tween().set_parallel(true)
		for bp in born:
			host.piece_spawn_scales[bp] = 0.0
			tw.tween_method(func(v): host.piece_spawn_scales[bp] = v, 0.0, 1.0, 0.45)\
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await tw.finished

	# 2) Isca do Sapo: conta as jogadas; quando zera, a língua desce.
	if board.bait_flies.is_empty():
		return
	var due: Array = []
	for b in board.bait_flies:
		b["turns"] = int(b["turns"]) - 1
		if int(b["turns"]) <= 0:
			due.append(b["pos"])
	var pending: Array = []
	for b in board.bait_flies:
		if int(b["turns"]) > 0:
			pending.append(b["pos"])
	if host.frog_animation_view != null:
		host.frog_animation_view.ensure_static_flies(pending + due)
	if due.is_empty():
		return
	board.bait_flies = board.bait_flies.filter(func(b): return int(b["turns"]) > 0)
	await get_tree().create_timer(0.3).timeout
	await host.frog_animation_view.play_tongue_attack(board, due)
	host.frog_animation_view.ensure_static_flies(pending)
	host.queue_redraw()

# ==========================================
# FIM DE DUELO
# ==========================================

func trigger_game_over(won: bool, rewards: Dictionary = {}, custom_title: String = "", defeat_message: String = "") -> void:
	var host = _host
	if host.versus:
		if host.is_game_over:
			return
		host.is_game_over = true
		CoinFlipView.rigged_team = 0
		host.selected_tile = Vector2i(-1, -1)
		host.valid_moves_for_selected = []
		host.action_cards.cancel_selection()
		host.show_versus_result(won, defeat_message if not won else custom_title)
		return
	# O Irmão caiu e o Grimório está completo: em vez do fim do duelo, "ele" entra.
	if won and host.irmao != null and not host.ele_mode and not TutorialManager.is_active and MetaProgress.grimorio_complete():
		host.start_ele_transition()
		return
	if host.ele_mode:
		custom_title = "A ESCOLHA É SUA" if won else "ELE FICOU COM A DECISÃO"
		if not won:
			defeat_message = "O receptáculo se desfez. A decisão ficou com ele."
	host.is_game_over = true
	CoinFlipView.rigged_team = 0
	host.selected_tile = Vector2i(-1, -1)
	host.valid_moves_for_selected = []
	host.action_cards.cancel_selection()
	host.update_gold_display()
	if won:
		TutorialManager.report_event("duel_won")
	# Meta-progressão: conta a vitória (as Coroas são pagas no fim da run).
	if not TutorialManager.is_active and won:
		MetaProgress.register_duel_win(RunManager.current_node_type)
		# Bônus de descoberta: 1ª vitória com cada Lei ativa / Carta jogada.
		var played: Array = []
		if host.action_cards != null and host.action_cards.card_deck_mgr != null:
			played = host.action_cards.card_deck_mgr.discard_pile
		var player_rules: Array = RunManager.active_rules.filter(func(r): return r.scope != RuleCard.Scope.AI_ONLY)
		var found: Array = MetaProgress.register_discoveries(player_rules, played)
		# 1ª vitória sobre o Chefe deste bioma: libera Leis e Cartas (a cena mostra depois).
		if RunManager.current_node_type == MapNode.NodeType.Chefe:
			MetaProgress.pending_boss_unlock = MetaProgress.claim_boss_first_win(RunManager.map_biome)
		if not found.is_empty():
			rewards = rewards.duplicate()
			rewards["discoveries"] = found
	# "Ele" derrotado: sem modal de vitória; a Lei do ritual aparece na hora.
	if host.ele_mode and won:
		host._on_game_over_action(true)
		return
	# O Irmão caiu com o Grimório incompleto: ele mesmo lembra o objetivo (e mostra
	# o anel do Grimório com buracos) antes do painel de vitória.
	if won and host.irmao != null and not TutorialManager.is_active and not MetaProgress.grimorio_complete():
		IrmaoFalta.played = true
		await IrmaoFalta.new().run(host)
	else:
		host.boss_say("win" if won else "lose")
	# Fim do duelo: a trilha do duelo some em fade. Na vitória entra a calma do mapa
	# (continua direto no mapa, sem reiniciar); na derrota fica em silêncio.
	if not TutorialManager.is_active:
		Music.play(RunManager.map_biome if (won and Music.TRACKS.has(RunManager.map_biome)) else "", 2.0)
	host.game_over_modal.show_game_over(won, rewards, custom_title, defeat_message)

# Cartas (e outros efeitos fora de jogada) podem tirar a ÚLTIMA peça de um lado.
# Sem checar na hora, o duelo ficava parado com o tabuleiro vazio até o próximo
# fim de turno que nunca vinha. Só age se algum lado ficou sem peças.
func check_elimination() -> bool:
	var host = _host
	if host.is_game_over:
		return true
	if host.board.count_pieces(host.human_team) > 0 and host.board.count_pieces(host.ai_team) > 0:
		await _check_sudden_death_after_effect()
		return false
	return await check_game_over()

# Uma carta/efeito pode deixar um lado com 1 peça (ou criar uma Dama nova): a
# Morte Súbita liga NA HORA, em vez de só no fim da próxima jogada. Só checa a
# condição (não desconta turno do relógio). O Chefe (stall_only) não usa isso.
func _check_sudden_death_after_effect() -> void:
	var host = _host
	if host.is_game_over or not host.current_duel.uses_sudden_death():
		return
	var sd = host.sudden_death_mgr
	if sd.is_active or sd.stall_only:
		return
	sd.check_conditions(host.board, host.human_team, host.ai_team, false)
	if sd.just_triggered:
		sd.just_triggered = false
		await host._on_sudden_death_triggered()

# count_turn=false: jogada de bônus no meio do turno (passo do Segundo
# Movimento, turno extra ainda por vir): checa vitória/derrota e se a Morte
# Súbita deve ligar, mas NÃO desconta o relógio nem a contagem de impasse.
func check_game_over(count_turn: bool = true) -> bool:
	var host = _host
	var custom_res = host.current_duel.check_custom_victory()
	if custom_res.ended:
		var kind: String = String(custom_res.get("kind", "")) if custom_res.won else ""
		if kind == "blockade":
			await _show_blockade()
		var reward = host.current_duel.calculate_reward_gold(kind) if custom_res.won else {}
		trigger_game_over(custom_res.won, reward, custom_res.title)
		return true

	if host.current_duel.uses_sudden_death():
		var match_ended_by_points = await host.sudden_death_mgr.process_turn_end(host.board, host.human_team, host.ai_team, count_turn)

		# A Morte Súbita acabou de ser ativada NESTA chamada — aguarda de
		# verdade a resolução de qualquer Lei associada (ex: Empate
		# Impossível, que gira 3 moedas) antes de deixar o resto do turno
		# continuar. Sem isso, a IA podia jogar em cima da animação ainda
		# rodando, já que sinais não fazem quem emite esperar handlers
		# assíncronos terminarem.
		if host.sudden_death_mgr.just_triggered:
			host.sudden_death_mgr.just_triggered = false
			await host._on_sudden_death_triggered()

		if match_ended_by_points:
			return true

	if host.board.get_all_valid_moves(host.ai_team).is_empty() and not host.current_duel.requires_full_elimination():
		# Tutorial: na primeira vitória do Duelo 1, o Guia interrompe o
		# fim de jogo normal e força uma demonstração de Morte Súbita
		# ali mesmo, em vez de ir direto pra recompensa.
		if TutorialManager.is_active and TutorialManager.current_step == TutorialManager.Step.DUEL_1_BASICS and not TutorialManager.duel1_sudden_death_done:
			TutorialManager.duel1_sudden_death_done = true
			await tutorial_force_sudden_death()
			return false
		# Sem peças = eliminação; com peças mas sem jogada = bloqueio total. O bloqueio
		# ganha uma cena própria antes do painel (antes a vitória vinha do nada).
		var kind: String = "elimination" if host.board.count_pieces(host.ai_team) == 0 else "blockade"
		if kind == "blockade":
			await _show_blockade()
		var reward = host.current_duel.calculate_reward_gold(kind)
		trigger_game_over(true, reward, "BLOQUEIO TOTAL!" if kind == "blockade" else "VITORIA NO DUELO!")
		return true
	elif host.board.get_all_valid_moves(host.human_team).is_empty():
		trigger_game_over(false, {}, "", "Seu exercito ficou sem movimentos possiveis — bloqueio total do inimigo!")
		return true

	return false

# Martelo da Ferreira descendo numa casa (Bigorna / Martelada): espera até a
# batida, aí estalo de metal, tremor, faíscas; devolve logo depois do impacto.
func _anvil_strike(pos: Vector2i, shake: float = 7.0) -> void:
	var host = _host
	CaldeiraBossFx.strike(pos)
	await get_tree().create_timer(CaldeiraBossFx.STRIKE_IMPACT).timeout
	var c = _cell_center(pos)
	Sfx.play("martelo_bigorna")
	Juice.shake(host, shake, 0.25)
	Juice.ring(host, c, host.cell_size * 0.7, Color(1.0, 0.75, 0.4), 5.0, 0.3)
	Juice.burst(host, c, Color(1.0, 0.82, 0.4), 18, 320.0, 0.45, maxf(3.0, host.cell_size / 18.0), 380.0, 90.0)
	Juice.burst(host, c, Color(1.0, 0.5, 0.15), 8, 200.0, 0.35, maxf(2.0, host.cell_size / 24.0), 300.0, 60.0)
	await get_tree().create_timer(0.22).timeout

# Bloqueio total: marca cada peça inimiga travada e mostra a faixa explicando.
func _show_blockade() -> void:
	var host = _host
	host.selected_tile = Vector2i(-1, -1)
	host.valid_moves_for_selected = []
	host.queue_redraw()
	var cells: Array = []
	var b = host.board
	for r in range(b.rows):
		for c in range(b.cols):
			var p = b.grid[r][c]
			if p != Board.EMPTY and p.owner_team == host.ai_team:
				cells.append(Vector2i(c, r))
	await BlockadeView.play(host, cells, host)

func on_sudden_death_ended(won: bool, _base_msg: String) -> void:
	if won and _host.duel_challenge() != null:
		_host.duel_challenge().won_on_points = true
	if won:
		var reward = _host.current_duel.calculate_reward_gold()
		trigger_game_over(true, reward, "VITORIA NO DUELO!")
	else:
		trigger_game_over(false, {}, "", "A morte subita chegou ao fim e o inimigo somou mais pontos no tabuleiro.")

func _cell_center(p: Vector2i) -> Vector2:
	var host = _host
	return host.board_offset + Vector2(p.x * host.cell_size + host.cell_size / 2.0, p.y * host.cell_size + host.cell_size / 2.0)

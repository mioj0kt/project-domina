extends Node2D

# Cena do duelo. Este script é o HOST: dono de todo o estado do duelo e
# responsável só por MONTAR os módulos e ligar os sinais entre eles. O
# comportamento vive nos módulos, que leem/escrevem este estado via `host.<campo>`:
#   - DuelTurnController  : coin flip, cliques, turno do jogador/IA, fim de duelo
#   - ActionCardController: mão, seleção e execução das Cartas de Ação
#   - BoardRenderer       : desenho do tabuleiro
#   - DebugRuleConsole    : atalhos de debug (só em builds de debug)
#
# Contrato completo de campos/métodos que os módulos esperam deste host:
# ver os cabeçalhos de duel_turn_controller.gd, action_card_controller.gd,
# board_renderer.gd e debug_rule_console.gd, além dos campos lidos por
# duck typing pelas cartas (context["main"]) em cards/catalog/.

const MAP_SCENE_PATH: String = "res://scenes/map_view.tscn"
const TUTORIAL_MAP_SCENE_PATH: String = "res://scenes/tutorial_map_view.tscn"
const RUN_OVER_SCENE_PATH: String = "res://scenes/run_over_view.tscn"
const EMPTY_TILE: Vector2i = Vector2i(-1, -1)

# ---------- Tabuleiro e duelo ----------
# Foco por Lei (mouse em cima de uma carta de Lei): id da Lei e cor do contorno.
var focus_rule_id: String = ""
var focus_rule_color: Color = Color(1.0, 0.85, 0.4)
var cell_size: float = 64.0
var board_offset: Vector2 = Vector2.ZERO
var board: Board
var current_duel: DuelBase

var human_team: int = Board.WHITE
var ai_team: int = Board.BLACK
var current_turn: int = Board.WHITE

# ---------- Estado de turno ----------
var selected_tile: Vector2i = EMPTY_TILE
var valid_moves_for_selected: Array = []
var multi_jump_tile: Vector2i = EMPTY_TILE
var is_ai_thinking: bool = false
var is_starting_match: bool = true
# Tutorial: verdadeiro da hora que as peças pousam até a introdução do Guia
# (cartão de título + falas) terminar — nesse intervalo nada é jogável.
var is_tutorial_intro_playing: bool = false
var is_game_over: bool = false

# true enquanto uma carta/lei com efeito assíncrono (moeda) está resolvendo —
# bloqueia jogar outra carta ou peça até a animação terminar.
var is_resolving_card_effect: bool = false

# ---------- Estado lido/escrito pelas Cartas de Ação ----------
var extra_turns_by_team: Dictionary = {}
# O que o jogador está jogando "de bônus" agora (e pode ignorar com o botão):
# "" = nada | "step" = passo extra (Segundo Movimento) | "fly" = 2ª jogada da
# Dama Voadora | "turn" = turno extra inteiro. Quem escreve é o DuelTurnController.
var extra_skip_kind: String = ""
var skip_extra_btn: Button
var skip_extra_title: Label
var skip_extra_sub: Label
var _skip_extra_was_shown: bool = false
var _skip_extra_t: float = 0.0
var skip_extra_glow: Control      # brilho pulsando em volta do botão (desenhado atrás dele)
const SKIP_EXTRA_GOLD := Color(1.0, 0.74, 0.3)
const SKIP_EXTRA_W: float = 330.0
const SKIP_EXTRA_H: float = 84.0
var show_enemy_threats: bool = false
var lost_piece_last_enemy_turn: bool = false
var predicted_ai_move: Dictionary = {}

# ---------- Estado visual (lido pelo BoardRenderer) ----------
var piece_spawn_scales: Dictionary = {}
var animating_coronation_tile: Vector2i = EMPTY_TILE
var moving_piece_tile: Vector2i = EMPTY_TILE
var selection_pulse: float = 1.0
var _pulse_tween: Tween

# ---------- Lado inimigo (definido pela dificuldade do duelo) ----------
var _enemy_rules: Array[RuleCard] = []
var _ai_starting_cards: Array[ActionCard] = []

# ---------- Módulos de comportamento ----------
var turn_controller: DuelTurnController
var action_cards: ActionCardController
var board_renderer: BoardRenderer
var _debug_console: DebugRuleConsole

# ---------- Views de animação ----------
var turn_indicator_view: TurnIndicatorView  # peça que vai para o lado de quem joga
var mine_overlay: MineBossOverlay = null
# Chefe do Lado de Baixo: o rodízio de Leis de chefe do Irmão (null nos outros duelos).
var irmao: IrmaoRotation = null
var floating_games: FloatingGames = null
# Depois do Irmão, com o Grimório completo: o duelo secreto contra "ele" (DuelEle).
var ele_mode: bool = false
var versus: bool = false          # VERSUS online: o "lado da IA" é o outro jogador
var _ele_lines: Array = []        # RuleCard (falas dele) no quadro do jogador
var _ele_react_ms: int = -100000
var _ele_next_slot: int = 0
# Rajada de areia passando: {"moves": [[de, para]...], "k": 0..1}. O
# BoardRenderer desliza as peças de "de" até "para" enquanto isso está preenchido.
var gust_anim: Dictionary = {}     # chefe da Mina: pepitas, vagoneta, desabamento
var coin_flip_view: CoinFlipView            # sorteio de início de partida
var card_coin_flip_view: CoinFlipView       # efeitos de carta/lei (separada de propósito)
var multi_coin_flip_view: MultiCoinFlipView # Empate Impossível (3 moedas)
var king_animation_view: KingAnimationView
var piece_movement_view: PieceMovementAnimationView
var frog_animation_view: FrogBossAnimationView
var piece_shatter_view: PieceShatterView
var sudden_death_mgr: SuddenDeathManager
var sudden_death_view: SuddenDeathView
var score_tally_view: ScoreTallyView
var rule_banner_view: RuleTriggerBannerView

# ---------- Interface ----------
var hud_bar: HUDBar
var enemy_hud_bar: EnemyHudBar
var boss_banter: BossBanterView = null
var enemy_hand_ui: EnemyHandUI
var ai_card_reveal_view: AICardRevealView
var inventory_ui: InventoryUI
var game_over_modal: GameOverModal
var rule_reward_modal: RuleRewardModal
var action_card_reward_modal: ActionCardRewardModal
var tile_hover_view: BoardTileHoverView
var tutorial_guide_view: TutorialGuideView

# Impede um segundo clique de entrar enquanto o primeiro ainda está
# resolvendo (animações encadeadas dentro de handle_cell_click).
var _click_busy: bool = false

# ==========================================
# MONTAGEM
# ==========================================

# Duelo dentro de uma tempestade de areia (nodo coberto no mapa do Deserto).
# O EFEITO AINDA NÃO FOI DEFINIDO: é aqui que ele entra (regra, visual, o que for).
func _apply_sandstorm() -> void:
	# Visual: rajadas de areia no fundo do duelo. (O efeito de REGRA ainda entra aqui.)
	add_child(DuelSandstorm.new())

func _ready() -> void:
	PieceSkin.human_team = Board.WHITE
	versus = VersusMatch.active and NetSession.active()
	# Visual do adversário deste duelo: clássico na maioria, temático do bioma às vezes.
	if versus:
		VersusMatch.apply_enemy_skin()   # a peça que o adversário escolheu
	elif TutorialManager.is_active:
		PieceSkin.reset_enemy()
	else:
		PieceSkin.roll_enemy(RunManager.map_biome)
	var node_type: int = RunManager.current_node_type
	# Trilha do duelo: só a floresta tem por enquanto (a do mapa some em fade nos outros).
	if not TutorialManager.is_active and node_type == MapNode.NodeType.Chefe:
		# cada chefe tem as suas seções de jazz (6 + tensão + 2 de morte súbita), encadeadas ao acaso
		var boss_key := Music.duel_key("boss_" + RunManager.map_biome)
		Music.play_duel(boss_key if boss_key != "" else "boss_floresta")
		Music.set_tension(0.45)
	elif not TutorialManager.is_active and Music.duel_key(RunManager.map_biome) != "":
		Music.play_duel(Music.duel_key(RunManager.map_biome))
	else:
		Music.play("")
	var active_size: Vector2i = RunManager.current_board_size

	if TutorialManager.is_active:
		# Duelos do tutorial nunca dependem do nó/tamanho da run real.
		node_type = MapNode.NodeType.Duelo
		active_size = TutorialManager.get_duel_board_size(TutorialManager.current_step)

	add_child(BiomeBackground.new())
	if RunManager.current_node_storm and not TutorialManager.is_active:
		_apply_sandstorm()
	current_duel = _create_duel(node_type)
	# Duelo Forte: o desafio deste nó (mostrado no mapa).
	if current_duel is DuelHard and not TutorialManager.is_active and RunManager.current_node_challenge != "":
		var ch := DuelChallenge.new()
		ch.setup(RunManager.current_node_challenge, active_size)
		(current_duel as DuelHard).challenge = ch
	_setup_board(active_size, node_type)
	_setup_enemy_side()
	_rebuild_duel_pipeline()

	_setup_modules(max(active_size.x, active_size.y))
	_setup_ui()
	_setup_controllers()

	if not TutorialManager.is_active and not versus:
		RunManager.rules_updated.connect(_on_run_rules_updated)
	if versus:
		NetSession.get_inst().disconnected.connect(_on_versus_disconnected)

	_start_selection_pulse_loop()
	turn_controller.start_match_flow()
	if RunManager.current_node_rasurado and not TutorialManager.is_active and not versus and not (current_duel is DuelBoss):
		_apply_rasurado()
	if MetaProgress.debug_ele_start != "" and irmao != null:
		_debug_go_to_ele(MetaProgress.debug_ele_start)
	MetaProgress.debug_ele_start = ""

func _exit_tree() -> void:
	if versus:
		var ns: NetSession = NetSession.get_inst()
		if ns.disconnected.is_connected(_on_versus_disconnected):
			ns.disconnected.disconnect(_on_versus_disconnected)
		ns.close()            # saiu do duelo (pelo menu de pausa, por ex.): encerra a conexão
		VersusMatch.finish()
	# Errata do Cronista no meio do duelo: a Lei não pode ficar riscada fora dele
	if current_duel is DuelBossArquivo:
		(current_duel as DuelBossArquivo).restore_errata()
	CardFootnote.restore_all(self)   # Nota de Rodapé no meio do duelo: a Lei volta inteira
	PieceSkin.human_team = Board.WHITE   # fora do duelo, a peça do jogador é a "branca" da lógica
	PieceSkin.reset_enemy()
	if RunManager.rules_updated.is_connected(_on_run_rules_updated):
		RunManager.rules_updated.disconnect(_on_run_rules_updated)

# Desafio do Duelo Forte (null nos outros duelos).
func duel_challenge() -> DuelChallenge:
	if current_duel is DuelHard:
		return (current_duel as DuelHard).challenge
	return null

func _create_duel(node_type: int) -> DuelBase:
	if versus:
		return DuelVersus.new()
	match node_type:
		MapNode.NodeType.Chefe:
			# Cada bioma tem o seu chefe (e o seu conjunto de leis).
			if RunManager.map_biome == "deserto":
				return DuelBossDesert.new()
			if RunManager.map_biome == "mina":
				return DuelBossMine.new()
			if RunManager.map_biome == "cume":
				return DuelBossCume.new()
			if RunManager.map_biome == "caldeira":
				return DuelBossCaldeira.new()
			if RunManager.map_biome == "costa":
				return DuelBossCosta.new()
			if RunManager.map_biome == "arquivo":
				return DuelBossArquivo.new()
			if RunManager.map_biome == "irmao":
				irmao = IrmaoRotation.new()
				# fundo: vários jogos de damas acontecendo ao mesmo tempo, flutuando
				floating_games = FloatingGames.new()
				add_child(floating_games)
				return irmao.first_phase()
			return DuelBoss.new()
		MapNode.NodeType.DueloForte:
			return DuelHard.new()
	return DuelStandard.new()

# Convenção do projeto: board_size = Vector2i(linhas, colunas).
func _setup_board(size: Vector2i, node_type: int) -> void:
	var b_rows: int = size.x
	var b_cols: int = size.y
	var max_dim: int = max(b_rows, b_cols)

	if max_dim >= 12:
		cell_size = 64.0
	elif max_dim == 9:
		cell_size = 80.0
	elif max_dim >= 10:
		cell_size = 74.0
	elif max_dim <= 6:
		cell_size = 104.0
	else:
		cell_size = 88.0

	var viewport_size = get_viewport_rect().size
	var total_width = b_cols * cell_size
	var total_height = b_rows * cell_size

	# Centraliza pela área de casinhas. A moldura de madeira (quando existe o
	# sprite) só cresce PRA FORA disso como acabamento visual — reservar
	# espaço pra ela aqui bagunçava o clamp do eixo Y e tudo que depende de
	# board_offset (indicador de captura obrigatória, overlay da carta Visão,
	# centro do sorteio de cor da moeda).
	var center_x = (viewport_size.x - total_width) / 2.0
	# Faixa de cima reservada pra mão do inimigo (cartas de costas penduradas
	# no topo) e faixa de baixo pra mão do jogador recolhida: o tabuleiro fica
	# entre as duas, sem cartas por cima dele.
	# A moldura de madeira cresce ~53 px pra fora das casas; parte dela pode
	# ficar sob a mão, mas as casas nunca.
	var top_reserved: float = EnemyHandUI.RESERVED_HEIGHT + 36.0
	var bottom_reserved: float = 150.0
	var free_h = viewport_size.y - top_reserved - bottom_reserved
	var center_y = top_reserved + maxf(0.0, (free_h - total_height) / 2.0)
	board_offset = Vector2(center_x, center_y)

	board = Board.new(b_rows, b_cols)
	# Disposição sorteada no mapa (só duelos comuns/fortes; tutorial/chefe/emboscada = clássica).
	if not TutorialManager.is_active and (node_type == MapNode.NodeType.Duelo or node_type == MapNode.NodeType.DueloForte) \
			and RunManager.ambush_kind == "" and Board.LAYOUT_IDS.has(RunManager.current_board_layout):
		board.layout_id = RunManager.current_board_layout
	if TutorialManager.is_active:
		board.skin_id = BoardSkin.SKIN_TUTORIAL
	elif RunManager.map_biome == "deserto":
		board.skin_id = BoardSkin.SKIN_DESERT
	elif RunManager.map_biome == "mina":
		board.skin_id = BoardSkin.SKIN_MINE
	elif RunManager.map_biome == "cume":
		board.skin_id = BoardSkin.SKIN_CUME
	elif RunManager.map_biome == "caldeira":
		board.skin_id = BoardSkin.SKIN_CALDEIRA
	elif RunManager.map_biome == "costa":
		board.skin_id = BoardSkin.SKIN_COSTA
	elif RunManager.map_biome == "arquivo":
		board.skin_id = BoardSkin.SKIN_ARQUIVO
	elif RunManager.map_biome == "irmao":
		board.skin_id = BoardSkin.SKIN_TUTORIAL   # O Lado de Baixo: o tabuleiro de plástico do Guia
	else:
		board.skin_id = BoardSkin.SKIN_WOOD
	board.set_theme_for_duel(node_type == MapNode.NodeType.DueloForte or node_type == MapNode.NodeType.Chefe)
	board.piece_destroyed.connect(_on_board_piece_destroyed)
	board.capture_prevented.connect(_on_board_capture_prevented)
	board.counterstrike_hit.connect(_on_counterstrike_hit)
	board.rule_fired.connect(_on_rule_fired)
	board.rule_fired_for_team.connect(_on_rule_fired_for_team)
	board.trap_sprung.connect(_on_trap_sprung)

# Leis e baralho da IA, conforme a dificuldade do duelo (ver DuelBase.get_enemy_*).
# No tutorial o inimigo não recebe nada — só o que o roteiro pede.
func _setup_enemy_side() -> void:
	_enemy_rules.clear()
	_ai_starting_cards.clear()
	if TutorialManager.is_active:
		return
	if versus:
		_enemy_rules = VersusMatch.build_rules(VersusMatch.opp_rule_ids, false)
		_ai_starting_cards = VersusMatch.build_deck(VersusMatch.opp_card_ids)
		return

	var fixed: Array = current_duel.get_enemy_fixed_rules()
	if irmao != null:
		fixed = irmao.all_fixed_rules(current_duel)   # as duas Leis copiadas
		irmao.fixed_rules = fixed
	for fr in fixed:
		_enemy_rules.append(fr)

	var random_count = current_duel.get_enemy_random_rule_count()
	if random_count > 0:
		# Pede mais do que precisa e filtra: a IA não deve sortear uma Lei
		# que o jogador já tem nem repetir uma das fixas (ids duplicados
		# confundem has_rule/remove_rule).
		var taken_ids: Array[String] = []
		for r in RunManager.active_rules:
			taken_ids.append(r.id)
		for r in _enemy_rules:
			taken_ids.append(r.id)
		for candidate in LootTables.get_random_ai_rules(LootTables.AI_ELIGIBLE_RULE_IDS.size()):
			if random_count <= 0:
				break
			if taken_ids.has(candidate.id):
				continue
			_enemy_rules.append(candidate)
			random_count -= 1

	var card_count: int = current_duel.get_enemy_card_count()
	# Emboscada: quem foi pego de surpresa enfrenta um inimigo mais preparado
	# (1 carta a mais). Quem armou a emboscada começa jogando (ver a moeda em
	# DuelTurnController.start).
	if RunManager.ambush_kind == "ambushed":
		card_count += 1
	_ai_starting_cards = LootTables.get_ai_starting_deck(card_count, _enemy_card_depth())

# Profundidade do duelo na run, para a raridade das cartas da IA (EnemyScaling).
# (Antes lia id.y, que é a posição do nó DENTRO da camada, não a camada.)
func _enemy_card_depth() -> int:
	if TutorialManager.is_active or RunManager.current_node == null:
		return 0
	if current_duel is DuelBoss:
		return EnemyScaling.card_depth("boss")
	if current_duel is DuelHard:
		return EnemyScaling.card_depth("hard")
	return EnemyScaling.card_depth("standard")

# Monta o RulePipeline "ao vivo" do duelo. A fonte da verdade das Leis do
# jogador é o RunManager (ver comentário lá): este método é chamado de novo
# sempre que `rules_updated` dispara, em vez de manter uma lista paralela.
func _rebuild_duel_pipeline() -> void:
	var pipeline = RulePipeline.new()
	if ele_mode:
		# contra "ele" ninguém tem Lei: só a captura obrigatória (que é do tabuleiro)
		board.set_rule_pipeline(pipeline)
		return

	if versus:
		for rule in RunManager.active_rules:   # VersusMatch.begin() pôs as Leis do draft aqui
			pipeline.add_rule_unchecked(rule)
	elif TutorialManager.is_active:
		# Lição 1: sem Leis. Lição 3: as Leis COMPRADAS na Loja (RunManager),
		# com o kit do roteiro como reserva se a lista estiver vazia.
		if TutorialManager.current_step == TutorialManager.Step.DUEL_3_CARDS_AND_LAWS:
			var rules: Array = RunManager.active_rules.duplicate()
			if rules.is_empty():
				for rule in LootTables.get_all_rules():
					if TutorialManager.SHOP_LAW_IDS.has(rule.id):
						rules.append(rule)
			for rule in rules:
				pipeline.add_rule(rule)
	else:
		for rule in RunManager.active_rules:
			pipeline.add_rule(rule)

	for rule in _enemy_rules:
		pipeline.add_rule_unchecked(rule)

	board.set_rule_pipeline(pipeline)

# ---------------------------------------------------------------------------
# O duelo secreto contra "ele" (depois do Irmão, com o Grimório completo)
# ---------------------------------------------------------------------------
func start_ele_transition() -> void:
	ele_mode = true
	is_starting_match = true
	selected_tile = Vector2i(-1, -1)
	valid_moves_for_selected = []
	multi_jump_tile = Vector2i(-1, -1)
	if action_cards != null:
		action_cards.cancel_selection()
	# Meta: a vitória sobre o Irmão conta (Coroas do chefe e o 1º desbloqueio dele),
	# mesmo que a run se perca contra "ele".
	MetaProgress.register_duel_win(RunManager.current_node_type)
	MetaProgress.claim_boss_first_win(RunManager.map_biome)
	await EleTransition.new().run(self)
	is_starting_match = false
	Music.play_duel(Music.duel_key("boss_ele") if Music.duel_key("boss_ele") != "" else "boss_irmao")
	# ele começa
	current_turn = ai_team
	turn_controller.play_ai_turn()

# Duelo rasurado (Arquivo, Capítulo Reescrito): quando o duelo começa, uma Lei do
# jogador e uma do inimigo estão riscadas (fora do pipeline) por 3 turnos de cada.
# Usa o mesmo mecanismo da Nota de Rodapé (CardFootnote: risco, contagem e volta).
const RASURADO_PLIES: int = 6
func _apply_rasurado() -> void:
	while is_starting_match:
		await get_tree().process_frame
		if is_game_over:
			return
	if board == null or board.rule_pipeline == null:
		return
	var mine: Array = []
	var theirs: Array = []
	for r in board.rule_pipeline.active_rules:
		if r.boss_law or r.erratum:
			continue
		if RunManager.active_rules.has(r):
			mine.append(r)
		else:
			theirs.append(r)
	var struck: Array = []
	for pool in [mine, theirs]:
		if pool.is_empty():
			continue
		var pick: RuleCard = pool[randi() % pool.size()]
		board.rule_pipeline.active_rules.erase(pick)
		pick.erratum = true
		var list: Array = get_meta(CardFootnote.META, [])
		list.append([pick, RASURADO_PLIES])
		set_meta(CardFootnote.META, list)
		struck.append(pick.name.to_upper())
	if struck.is_empty():
		return
	Sfx.play("errata")
	if hud_bar != null:
		hud_bar.refresh_deck()
	if enemy_hud_bar != null:
		enemy_hud_bar.refresh(_enemy_rules)
	if rule_banner_view != null:
		var at: Vector2 = board_offset + Vector2(board.cols, board.rows) * cell_size / 2.0
		rule_banner_view.pop_rule_trigger(at, "DUELO RASURADO: " + " E ".join(struck) + " RISCADA" + ("S" if struck.size() > 1 else ""), Color(0.55, 0.65, 0.95), "errata")

# Debug (TESTAR CHEFE > IRMÃO): espera o duelo do Irmão começar e vai para "ele".
# "pass" = a passagem inteira na hora; "duel" = pula a passagem (EleTransition.run_quick).
func _debug_go_to_ele(mode: String) -> void:
	while is_starting_match or is_ai_thinking or current_turn != human_team:
		await get_tree().process_frame
		if is_game_over:
			return
	await get_tree().create_timer(0.6).timeout
	if mode == "pass":
		start_ele_transition()
		return
	ele_mode = true
	is_starting_match = true
	selected_tile = Vector2i(-1, -1)
	valid_moves_for_selected = []
	multi_jump_tile = Vector2i(-1, -1)
	if action_cards != null:
		action_cards.cancel_selection()
	await EleTransition.new().run_quick(self)
	is_starting_match = false
	Music.play_duel(Music.duel_key("boss_ele") if Music.duel_key("boss_ele") != "" else "boss_irmao")
	current_turn = ai_team
	turn_controller.play_ai_turn()

# O fim do duelo contra "ele": a última peça dele cai e tudo para.
# 1) SILÊNCIO abrupto por 2 s (música e sons cortam na hora; nada se mexe).
# 2) A Lei "O RITUAL" aparece grande no meio ("Você é digno. Terminaremos o ritual
#    agora."), com o resto escurecendo atrás.
# 3) O ritual (EleRitual): todas as Leis e Cartas do jogo saem da Lei e se espalham,
#    falham (tremem aos saltos, cópias de cor trocada, trocam de cara, blocos de dado
#    corrompido, a tela rasga e inverte), são sugadas de volta, a Lei se desfaz em
#    pixels, clarão, preto. Depois vem o epílogo.
func _play_ele_ending() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 140
	add_child(layer)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(black)
	# 1) silêncio abrupto
	Music.play("", 0.01)
	var master_bus: int = AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master_bus, true)
	await get_tree().create_timer(2.0).timeout
	AudioServer.set_bus_mute(master_bus, false)
	# 2) a Lei do ritual
	var vp: Vector2 = get_viewport_rect().size
	var rule: RuleCard = DuelEle.line_rule(DuelEle.REACT["win"][0], 999)
	var big := RuleCardVisual.new(rule, null, false, 1.25)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big.position = vp / 2.0 - Vector2(RuleCardVisual.CARD_SIZE, RuleCardVisual.CARD_SIZE) * 1.25 / 2.0
	layer.add_child(big)
	Sfx.play("carta_virar")
	big.play_flip_reveal(0.0)
	var tw := create_tween()
	tw.tween_property(black, "color:a", 0.82, 1.6)
	await get_tree().create_timer(3.4).timeout
	# 3) o ritual
	var rit := EleRitual.new()
	layer.add_child(rit)
	rit.setup(vp / 2.0, vp, big)
	await rit.play()
	# (a camada fica: a tela continua preta até a troca de cena para o epílogo)

# Tabuleiro limpo, sem Lei de ninguém, as peças de volta à disposição clássica; as
# dele em preto puro. As Damas que o jogador fez contra o Irmão continuam Damas.
func reset_board_for_ele(kept_kings: int) -> void:
	irmao = null
	board.clear_law_state()
	board.scorched_tiles.clear()
	board.fire_tiles.clear()
	board.trap_tiles.clear()
	board.bridge_tiles.clear()
	board.lit_tiles.clear()
	board.bait_flies.clear()
	board.released_mummies.clear()
	board.released_mummy_owner.clear()
	board.silenced_turns.clear()
	board.counterstrike_turns.clear()
	board.refuge_col = -1
	if frog_animation_view != null:
		frog_animation_view.active_flies.clear()
		frog_animation_view.hazard_tiles = []
		frog_animation_view.queue_redraw()
	board.layout_id = Board.LAYOUT_CLASSIC
	board.setup_match(human_team, ai_team)
	# Damas guardadas: as peças da fileira de trás do jogador viram Damas
	var mine: Array = []
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and p.owner_team == human_team:
				mine.append(p)
	mine.reverse()   # de baixo (fileira de trás do jogador) para cima
	for i in range(mini(kept_kings, mine.size())):
		mine[i].is_king = true
		mine[i].sd_exempt = true
	PieceSkin.set_enemy_override(PieceSkin.ELE_IDX, 1)
	current_duel = DuelEle.new()
	current_duel.setup(board, human_team, ai_team, sudden_death_mgr)
	sudden_death_mgr.reset()
	_enemy_rules.clear()
	_rebuild_duel_pipeline()
	if enemy_hud_bar != null:
		enemy_hud_bar.refresh(_enemy_rules)
		enemy_hud_bar.hide_piles()
	if hud_bar != null:
		hud_bar.hide_piles()
	if enemy_hand_ui != null:
		enemy_hand_ui.visible = false
	if action_cards != null and action_cards.card_hand_ui != null:
		action_cards.card_hand_ui.visible = false
	extra_turns_by_team.clear()
	sudden_death_mgr.snapshot_initial_kings(board)
	board.sync_crowns(false)
	board.sync_losses(false)
	queue_redraw()

# As Leis do jogador viram, uma a uma, e o texto de cada uma vira uma fala dele.
# Pelo menos 3 falas (quem chegou aqui com poucas Leis ouve o começo e o fim).
func flip_laws_to_ele_lines() -> void:
	var n: int = clampi(RunManager.active_rules.size(), 3, DuelEle.OPENING.size())
	var pairs: Array = []
	for i in range(n - 1):
		pairs.append(DuelEle.OPENING[i])
	pairs.append(DuelEle.OPENING[DuelEle.OPENING.size() - 1])   # "Primeiro eu." sempre fecha
	_ele_lines.clear()
	var vp: Vector2 = get_viewport_rect().size
	var layer := CanvasLayer.new()
	layer.layer = 110   # acima do quadro de Leis (HUD = 80)
	add_child(layer)
	for i in range(pairs.size()):
		var rule: RuleCard = DuelEle.line_rule(pairs[i], i)
		var big := RuleCardVisual.new(rule, null, false, 1.25)
		big.mouse_filter = Control.MOUSE_FILTER_IGNORE
		big.position = vp / 2.0 - Vector2(RuleCardVisual.CARD_SIZE, RuleCardVisual.CARD_SIZE) * 1.25 / 2.0
		layer.add_child(big)
		Sfx.play("carta_virar")
		big.play_flip_reveal(0.15)
		await get_tree().create_timer(2.9 if i < pairs.size() - 1 else 3.3).timeout
		# a carta vai para o lugar da Lei do jogador
		var target: Vector2 = Vector2(vp.x * 0.1, vp.y * 0.5)
		if hud_bar != null and i < hud_bar.slot_containers.size():
			target = hud_bar.slot_containers[i].get_global_rect().get_center()
		var tw := create_tween().set_parallel(true)
		tw.tween_property(big, "position", target - Vector2(RuleCardVisual.CARD_SIZE, RuleCardVisual.CARD_SIZE) * 0.25 / 2.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(big, "scale", Vector2(0.2, 0.2), 0.45)
		tw.tween_property(big, "modulate:a", 0.0, 0.45).set_delay(0.2)
		await tw.finished
		big.queue_free()
		_ele_lines.append(rule)
		if hud_bar != null:
			hud_bar.override_rules = _ele_lines.duplicate()
			hud_bar.refresh_deck()
			hud_bar.law_board.flash_slot(i, Color(0.82, 0.82, 0.88))
	layer.queue_free()
	_ele_next_slot = 0

# Ele reage pelas Leis: reescreve uma das cartas do quadro do jogador e mostra a
# carta grande por um instante. Sem rosto, sem balão.
func ele_say(event: String, force: bool = false) -> void:
	if not DuelEle.REACT.has(event) or _ele_lines.is_empty() or hud_bar == null:
		return
	var now: int = Time.get_ticks_msec()
	if not force and now - _ele_react_ms < 15000:   # reage com calma (uma Lei a cada 15 s no máximo)
		return
	var opts: Array = DuelEle.REACT[event]
	ele_write(opts[randi() % opts.size()])

# Escreve uma fala dele no quadro de Leis do jogador e mostra a carta grande perto
# de uma borda do tabuleiro (lugar sorteado). Com `grow`, ocupa primeiro os espaços
# vazios do quadro (quanto mais o duelo avança, mais Leis dele aparecem).
var ele_grow: bool = false
func ele_write(pair: Array, popup: bool = true, hold: float = 3.2) -> void:
	if hud_bar == null:
		return
	var now: int = Time.get_ticks_msec()
	_ele_react_ms = now
	var rule: RuleCard = DuelEle.line_rule(pair, 100 + (now + _ele_next_slot) % 100000)
	var slot: int
	if ele_grow and _ele_lines.size() < hud_bar.slot_containers.size():
		slot = _ele_lines.size()
		_ele_lines.append(rule)
	else:
		slot = _ele_next_slot % maxi(1, _ele_lines.size())
		_ele_next_slot += 1
		if _ele_lines.is_empty():
			_ele_lines.append(rule)
		else:
			_ele_lines[slot] = rule
	hud_bar.override_rules = _ele_lines.duplicate()
	hud_bar.refresh_deck()
	hud_bar.law_board.flash_slot(slot, Color(0.82, 0.82, 0.88))
	Sfx.play("carta_virar")
	if popup:
		ele_popup_card(rule, hold)

# A carta grande aparece encostada numa borda do tabuleiro (lado e ponto sorteados,
# um pouco torta), por cima dele, para dar para ler sem tirar o olho do jogo.
func ele_popup_card(rule: RuleCard, hold: float = 3.2) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 110   # acima do quadro de Leis (HUD = 80)
	add_child(layer)
	var sc: float = 0.62
	var big := RuleCardVisual.new(rule, null, true, sc)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sz: Vector2 = Vector2(RuleCardVisual.CARD_SIZE, RuleCardVisual.CARD_SIZE) * sc
	big.pivot_offset = sz / 2.0
	big.position = ele_edge_spot(sz) - sz / 2.0
	big.rotation = deg_to_rad(randf_range(-6.0, 6.0))
	big.modulate.a = 0.0
	big.scale = Vector2(0.85, 0.85)
	layer.add_child(big)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(big, "modulate:a", 1.0, 0.25)
	tw.tween_property(big, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.set_parallel(false)
	tw.tween_interval(hold)
	tw.tween_property(big, "modulate:a", 0.0, 0.5)
	tw.tween_callback(layer.queue_free)

# Um ponto na borda do tabuleiro (centro de algo de tamanho `sz`): sorteia o lado e
# a posição ao longo dele; o objeto fica meio para dentro, meio para fora, sempre
# inteiro na tela. Evita repetir o mesmo lado duas vezes seguidas.
var _ele_last_side: int = -1
func ele_edge_spot(sz: Vector2) -> Vector2:
	var br := Rect2(board_offset, Vector2(board.cols, board.rows) * cell_size)
	var vp: Vector2 = get_viewport_rect().size
	var side: int = randi() % 4
	if side == _ele_last_side:
		side = (side + 1 + randi() % 3) % 4
	_ele_last_side = side
	var t: float = randf_range(0.15, 0.85)
	var p: Vector2
	match side:
		0: p = Vector2(br.position.x + br.size.x * t, br.position.y + sz.y * 0.15)      # em cima
		1: p = Vector2(br.end.x - sz.x * 0.15, br.position.y + br.size.y * t)            # direita
		2: p = Vector2(br.position.x + br.size.x * t, br.end.y - sz.y * 0.15)            # embaixo
		_: p = Vector2(br.position.x + sz.x * 0.15, br.position.y + br.size.y * t)       # esquerda
	p.x = clampf(p.x, sz.x / 2.0 + 8.0, vp.x - sz.x / 2.0 - 8.0)
	p.y = clampf(p.y, sz.y / 2.0 + 8.0, vp.y - sz.y / 2.0 - 8.0)
	return p

# Modos de Lei de chefe ativos: o do duelo e, no Irmão, a segunda Lei copiada.
func law_duels() -> Array:
	var out: Array = []
	if current_duel != null:
		out.append(current_duel)
	if irmao != null and irmao.second != null:
		out.append(irmao.second)
	return out

# O modo ativo daquele chefe (classe exata: DuelBoss é a Floresta), ou null.
func law_duel_of(cls) -> DuelBase:
	for d in law_duels():
		if d.get_script() == cls:
			return d
	return null

# Quem decide escuridão/névoa: a Noite da Coruja se ela estiver ativa (pode ser a
# 2ª Lei do Irmão), senão o modo do duelo (tempestade de areia etc.).
func fog_duel() -> DuelBase:
	var owl = law_duel_with(DuelBoss.LAW_OWL)
	if owl != null:
		return owl
	var fog = law_duel_with(DuelBossCosta.LAW_FOG)   # Vultos na Neblina, do Faroleiro (pode ser a 2ª Lei do Irmão)
	return fog if fog != null else current_duel

# O modo ativo que tem aquela Lei (ids de Lei são únicos entre os chefes), ou null.
func law_duel_with(law: String) -> DuelBase:
	for d in law_duels():
		if d is DuelBoss and (d as DuelBoss).law_id == law:
			return d
	return null

# Irmão: tira do quadro inimigo a Lei de chefe que ele estava copiando e põe a nova.
func replace_enemy_fixed_rules(old_rules: Array, new_rules: Array) -> void:
	var old_ids: Array = old_rules.map(func(r): return r.id)
	var kept: Array[RuleCard] = []
	for r in _enemy_rules:
		if not old_ids.has(r.id):
			kept.append(r)
	for r in new_rules:
		kept.append(r)
	_enemy_rules = kept
	_rebuild_duel_pipeline()
	if enemy_hud_bar != null:
		enemy_hud_bar.refresh(_enemy_rules)

# O contador de pepitas da Mina só existe quando a Lei é da Mina; o Irmão pode
# copiar ela no meio do duelo.
func ensure_mine_overlay() -> void:
	if mine_overlay == null and law_duel_of(DuelBossMine) != null:
		mine_overlay = MineBossOverlay.new()
		add_child(mine_overlay)
		mine_overlay.setup(self)

func _on_run_rules_updated() -> void:
	_rebuild_duel_pipeline()
	clear_board_selection()

func _setup_modules(max_dim: int) -> void:
	# O renderer vem primeiro: nós irmãos desenham na ordem da árvore, e as
	# views de animação precisam ficar POR CIMA do tabuleiro.
	board_renderer = BoardRenderer.new()
	add_child(board_renderer)
	board_renderer.setup(self)

	turn_indicator_view = TurnIndicatorView.new()
	add_child(turn_indicator_view)
	turn_indicator_view.setup(self)

	if law_duel_of(DuelBossMine) != null:
		mine_overlay = MineBossOverlay.new()
		add_child(mine_overlay)
		mine_overlay.setup(self)

	coin_flip_view = CoinFlipView.new()
	add_child(coin_flip_view)
	# Tutorial: a Lição 1 é sempre com as BRANCAS (posição didática pronta).
	if TutorialManager.is_active and TutorialManager.current_step == TutorialManager.Step.DUEL_1_BASICS:
		coin_flip_view.forced_result = 1

	card_coin_flip_view = CoinFlipView.new()
	add_child(card_coin_flip_view)

	multi_coin_flip_view = MultiCoinFlipView.new()
	add_child(multi_coin_flip_view)

	king_animation_view = KingAnimationView.new()
	add_child(king_animation_view)

	piece_movement_view = PieceMovementAnimationView.new()
	add_child(piece_movement_view)
	piece_movement_view.landed.connect(_on_piece_landed)

	frog_animation_view = FrogBossAnimationView.new()
	add_child(frog_animation_view)
	frog_animation_view.configure(board_offset, cell_size)

	piece_shatter_view = PieceShatterView.new()
	add_child(piece_shatter_view)

	sudden_death_mgr = SuddenDeathManager.new()
	sudden_death_mgr.sudden_death_triggered.connect(func():
		Music.sudden_death()
		boss_say("sudden_death", true))
	add_child(sudden_death_mgr)
	sudden_death_mgr.configure(max_dim)
	sudden_death_view = SuddenDeathView.new()
	add_child(sudden_death_view)
	sudden_death_mgr.view = sudden_death_view
	score_tally_view = ScoreTallyView.new()
	add_child(score_tally_view)
	sudden_death_mgr.tally_view = score_tally_view
	sudden_death_mgr.tally_board_offset = board_offset
	sudden_death_mgr.tally_cell_size = cell_size

	rule_banner_view = RuleTriggerBannerView.new()
	add_child(rule_banner_view)
	rule_banner_view.rule_fired.connect(_on_rule_fired)
	rule_banner_view.rule_fired_for_team.connect(_on_rule_fired_for_team)

func _setup_ui() -> void:
	var ui_layer = CanvasLayer.new()
	ui_layer.name = "MainUILayer"
	add_child(ui_layer)

	hud_bar = HUDBar.new()
	ui_layer.add_child(hud_bar)
	hud_bar.open_laws_requested.connect(toggle_inventory)
	hud_bar.open_cards_requested.connect(func(): inventory_ui.open_on_tab(InventoryUI.Tab.CARDS))

	enemy_hud_bar = EnemyHudBar.new()
	ui_layer.add_child(enemy_hud_bar)
	if duel_challenge() != null and enemy_hud_bar.side_container != null:
		# plaquinha do desafio: topo da coluna do inimigo, espelhando o contador da Morte
		# Súbita (topo da coluna do jogador), para um nunca cobrir o outro
		var chip = preload("res://scripts/duel/ui/challenge_chip.gd").new()
		enemy_hud_bar.side_container.add_child(chip)
		enemy_hud_bar.side_container.move_child(chip, 0)
		chip.setup(duel_challenge(), RunManager.current_board_size)
	enemy_hud_bar.refresh(_enemy_rules)
	enemy_hud_bar.align_board_with(hud_bar.law_board)

	enemy_hand_ui = EnemyHandUI.new()
	ui_layer.add_child(enemy_hand_ui)

	ai_card_reveal_view = AICardRevealView.new()
	ui_layer.add_child(ai_card_reveal_view)

	inventory_ui = InventoryUI.new()
	ui_layer.add_child(inventory_ui)
	inventory_ui.setup()

	# Personalidade do Chefe: rostinho no canto + balão de fala durante o duelo.
	if current_duel is DuelBoss and not TutorialManager.is_active:
		boss_banter = BossBanterView.new()
		add_child(boss_banter)
		boss_banter.setup(RunManager.map_biome, (current_duel as DuelBoss).law_id)
		if irmao != null:
			boss_banter.start_followup = "copy_" + String(irmao.current_biomes()[0])
			boss_banter.start_followup2 = "copy_" + String(irmao.current_biomes()[1])
		boss_banter.place_near.call_deferred(enemy_hud_bar.law_board)
		boss_banter.anchor_default = banter_default_anchor

	tile_hover_view = BoardTileHoverView.new()
	ui_layer.add_child(tile_hover_view)
	tile_hover_view.setup(self)

	game_over_modal = GameOverModal.new()
	game_over_modal.action_confirmed.connect(_on_game_over_action)
	ui_layer.add_child(game_over_modal)

	rule_reward_modal = RuleRewardModal.new()
	rule_reward_modal.reward_completed.connect(_on_rule_reward_done)
	ui_layer.add_child(rule_reward_modal)

	action_card_reward_modal = ActionCardRewardModal.new()
	action_card_reward_modal.card_chosen.connect(func(_c): _leave_duel())
	action_card_reward_modal.skipped.connect(_leave_duel)
	ui_layer.add_child(action_card_reward_modal)

	# Botão "IGNORAR ... EXTRA": aparece embaixo, do lado do jogador (à esquerda
	# da mão de cartas, longe das pilhas e do descarte do inimigo) enquanto o
	# jogador tem uma jogada/turno de bônus, para poder abrir mão dela. Dourado,
	# com brilho pulsando e um selo "!", para o jogador novo não deixar passar.
	skip_extra_glow = Control.new()
	skip_extra_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip_extra_glow.visible = false
	skip_extra_glow.draw.connect(_draw_skip_extra_glow)
	ui_layer.add_child(skip_extra_glow)
	skip_extra_btn = Button.new()
	skip_extra_btn.custom_minimum_size = Vector2(SKIP_EXTRA_W, SKIP_EXTRA_H)
	skip_extra_btn.focus_mode = Control.FOCUS_NONE
	skip_extra_btn.visible = false
	PixelUI.skin_button(skip_extra_btn, SKIP_EXTRA_GOLD)
	skip_extra_btn.pressed.connect(func(): turn_controller.skip_extra())
	var skip_box := VBoxContainer.new()
	skip_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	skip_box.alignment = BoxContainer.ALIGNMENT_CENTER
	skip_box.add_theme_constant_override("separation", 2)
	skip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip_extra_btn.add_child(skip_box)
	skip_extra_title = Label.new()
	skip_extra_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skip_extra_title.add_theme_font_size_override("font_size", 28)
	skip_extra_title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.75))
	skip_extra_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	skip_extra_title.add_theme_constant_override("shadow_offset_x", 2)
	skip_extra_title.add_theme_constant_override("shadow_offset_y", 2)
	skip_extra_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip_box.add_child(skip_extra_title)
	skip_extra_sub = Label.new()
	skip_extra_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skip_extra_sub.add_theme_font_size_override("font_size", 18)
	skip_extra_sub.add_theme_color_override("font_color", Color(1.0, 0.86, 0.6))
	skip_extra_sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	skip_extra_sub.add_theme_constant_override("shadow_offset_x", 1)
	skip_extra_sub.add_theme_constant_override("shadow_offset_y", 1)
	skip_extra_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip_box.add_child(skip_extra_sub)
	# a pele padrão sai marrom; o self_modulate esquenta só a placa (o texto não muda)
	skip_extra_btn.self_modulate = Color(1.45, 1.1, 0.55)
	ui_layer.add_child(skip_extra_btn)
	AlertBadge.attach(skip_extra_btn, Vector2(-6, -18))

	# Tutorial, Duelo 1: tela enxuta — só o tabuleiro. Leis, ouro, cartas e o
	# quadro do inimigo ainda não existem para o jogador (aparecem nas lições
	# seguintes, uma coisa de cada vez).
	if _is_tutorial_bare_duel():
		hud_bar.visible = false
		enemy_hud_bar.visible = false
		enemy_hand_ui.visible = false

	if TutorialManager.is_active:
		tutorial_guide_view = TutorialGuideView.new()
		tutorial_guide_view.spot_resolver = _tutorial_spot_rect
		add_child(tutorial_guide_view)
		TutorialManager.objective_done.connect(_on_tutorial_objective_done)
		TutorialManager.law_first_applied.connect(_on_tutorial_law_first_applied)

func _setup_controllers() -> void:
	action_cards = ActionCardController.new()
	add_child(action_cards)
	action_cards.setup(self, hud_bar)
	if duel_challenge() != null and action_cards.card_deck_mgr != null:
		action_cards.card_deck_mgr.card_played.connect(func(_c): duel_challenge().on_card_played())

	turn_controller = DuelTurnController.new()
	add_child(turn_controller)
	turn_controller.setup(self)

	coin_flip_view.play_result_sound = false   # a moeda que decide as cores não toca som de ganhar/perder
	coin_flip_view.flip_completed.connect(turn_controller.on_coin_flip_completed)
	sudden_death_mgr.match_finished_by_points.connect(turn_controller.on_sudden_death_ended)

	_debug_console = DebugRuleConsole.new(self)

# ==========================================
# API PARA OS MÓDULOS (contrato do host)
# ==========================================

func update_gold_display() -> void:
	if hud_bar != null:
		hud_bar.update_gold()

# Limpa a peça selecionada no tabuleiro. No meio de um combo (multissalto) a
# seleção é obrigatória — limpá-la travaria o jogo, então nesse caso não faz nada.
func clear_board_selection() -> void:
	if multi_jump_tile != EMPTY_TILE:
		return
	selected_tile = EMPTY_TILE
	valid_moves_for_selected = []

func handle_cell_click(pos: Vector2i) -> void:
	await turn_controller.handle_cell_click(pos)

# Duelo 1 do tutorial: HUD reduzida ao tabuleiro.
func _is_tutorial_bare_duel() -> bool:
	return TutorialManager.is_active and TutorialManager.current_step == TutorialManager.Step.DUEL_1_BASICS

func toggle_inventory() -> void:
	if _is_tutorial_bare_duel():
		return
	if inventory_ui:
		inventory_ui.toggle_visibility()

const TUTORIAL_IDLE_SECONDS: float = 20.0
var _tutorial_idle_time: float = 0.0

# Dica do tutorial disparada por evento de jogo — uma vez por duelo, sem
# bloquear o turno (a dica some sozinha).
func tutorial_maybe_show_tip(tip_id: String) -> void:
	if not TutorialManager.is_active or tutorial_guide_view == null:
		return
	if TutorialManager.has_shown_tip(tip_id):
		return
	# Nada de dica solta antes/durante a introdução do Guia.
	if not TutorialManager.objectives_begun or tutorial_guide_view.is_showing_sequence:
		return
	var text = TutorialManager.get_in_duel_tip(TutorialManager.current_step, tip_id)
	if text == "":
		return
	TutorialManager.mark_tip_shown(tip_id)
	tutorial_guide_view.show_tip(text)
	_tutorial_pulse_for(tip_id)

# Primeira vez que uma Lei age: o Guia interrompe e explica (depois do
# letreiro da Lei terminar de aparecer).
func _on_tutorial_law_first_applied() -> void:
	if tutorial_guide_view == null:
		return
	await get_tree().create_timer(1.0).timeout
	# Se o duelo acabou, ou o jogador já está vendo outra fala, não interrompe.
	if is_game_over or tutorial_guide_view.is_showing_sequence:
		return
	await tutorial_guide_view.play_sequence(TutorialManager.get_law_applied_lines())

# Objetivo cumprido: destaca a parte da interface relacionada, se houver.
func _on_tutorial_objective_done(event_id: String) -> void:
	if tutorial_guide_view == null:
		return
	_tutorial_pulse_for(event_id)

# Pulsa o trecho da interface ligado a uma dica/objetivo. A moldura SEGUE o
# trecho (pulse_spot), então cresce junto com a mão de cartas ao passar o mouse.
func _tutorial_pulse_for(tip_id: String) -> void:
	var spot := ""
	match tip_id:
		"card_available", "card_selected", "card_used":
			spot = "hand"
		"law_triggered":
			spot = "law_board"
	if spot != "" and _tutorial_spot_rect(spot).size != Vector2.ZERO:
		tutorial_guide_view.pulse_spot(spot)

# Tip/objetivo → trecho da interface (moldura pulsante do Guia).
func _tutorial_highlight_rect_for(tip_id: String) -> Rect2:
	match tip_id:
		"card_available", "card_selected", "card_used":
			return _tutorial_spot_rect("hand")
		"law_triggered":
			return _tutorial_spot_rect("law_board")
	return Rect2()

# Resolve ids de "spot" do roteiro em retângulos de tela.
func _tutorial_spot_rect(id: String) -> Rect2:
	var vp = get_viewport().get_visible_rect().size
	var cs: float = cell_size
	if id == "board":
		return Rect2(board_offset, Vector2(board.cols * cs, board.rows * cs))
	if id.begins_with("cell:"):
		var xy = id.substr(5).split(",")
		return Rect2(board_offset + Vector2(int(xy[0]) * cs, int(xy[1]) * cs), Vector2(cs, cs))
	if id.begins_with("row:"):
		var rr: int = int(id.substr(4))
		return Rect2(board_offset + Vector2(0, rr * cs), Vector2(board.cols * cs, cs))
	match id:
		"sd_clock":
			if sudden_death_view != null:
				return sudden_death_view.get_counter_rect()
			return Rect2(40.0, 10.0, 440.0, 100.0)
		"hand":
			if action_cards != null and action_cards.card_hand_ui != null:
				var hr: Rect2 = action_cards.card_hand_ui.get_hand_rect()
				if hr.size != Vector2.ZERO:
					return hr
			var n: int = 1
			if action_cards != null and action_cards.card_deck_mgr != null:
				n = maxi(1, action_cards.card_deck_mgr.hand.size())
			var w: float = 120.0 + n * 56.0
			return Rect2(vp.x * 0.5 - w * 0.5, vp.y - 175.0, w, 165.0)
		"law_board":
			if hud_bar != null and hud_bar.law_board != null:
				return Rect2(hud_bar.law_board.global_position, hud_bar.law_board.size * hud_bar.law_board.get_global_transform().get_scale())
		"enemy_law_board":
			if enemy_hud_bar != null and enemy_hud_bar.law_board != null:
				return Rect2(enemy_hud_bar.law_board.global_position, enemy_hud_bar.law_board.size * enemy_hud_bar.law_board.get_global_transform().get_scale())
	return Rect2()

# Chamado (e aguardado) pelo DuelTurnController quando a Morte Súbita
# acaba de começar. NÃO é ligado ao sinal sudden_death_triggered de propósito:
# sinais não fazem quem emite esperar, e a IA jogaria em cima das moedas.
func _on_sudden_death_triggered() -> void:
	_apply_sudden_death_start_laws()
	if TutorialManager.is_active and tutorial_guide_view != null \
			and TutorialManager.current_step == TutorialManager.Step.DUEL_1_BASICS \
			and not TutorialManager.duel1_sudden_death_done:
		TutorialManager.duel1_sudden_death_done = true
		await tutorial_guide_view.play_sequence(TutorialManager.get_sudden_death_started_lines())
	await sudden_death_view.play_intro(sudden_death_mgr.turns_left, sudden_death_mgr.triggered_by_stall, self)
	await _resolve_impossible_tie()
	if _has_player_law("adrenaline") and action_cards != null and action_cards.card_deck_mgr != null:
		board.rule_fired.emit("adrenaline")
		action_cards.card_deck_mgr.draw_cards(2)

# ---- Leis que mexem na Morte Súbita (só do jogador) ----
func _has_player_law(rule_id: String) -> bool:
	if board == null or board.rule_pipeline == null:
		return false
	for r in board.rule_pipeline.active_rules:
		if r.id == rule_id and r.applies_to_team(human_team, board.human_team_color):
			return true
	return false

# No começo do duelo: Pavio Curto muda o gatilho por nº de peças.
func apply_sudden_death_duel_rules() -> void:
	if _has_player_law("short_fuse"):
		sudden_death_mgr.trigger_threshold = 3

# Quando a Morte Súbita liga (antes da abertura, para o relógio já sair certo).
func _apply_sudden_death_start_laws() -> void:
	if _has_player_law("borrowed_time"):
		sudden_death_mgr.extend(3)
		board.rule_fired.emit("borrowed_time")
	if _has_player_law("golden_queen"):
		sudden_death_mgr.human_king_value = 5

# Lei Empate Impossível: ao começar a Morte Súbita, cada time ao qual a Lei
# se aplica joga 3 moedas; cada moeda que cair na cor do time promove uma peça comum aleatória sua.
func _resolve_impossible_tie() -> void:
	if board.rule_pipeline == null:
		return

	var affected_teams: Array[int] = []
	for rule in board.rule_pipeline.active_rules:
		if rule.id != "impossible_tie_law":
			continue
		for team in [human_team, ai_team]:
			if rule.applies_to_team(team, board.human_team_color) and not affected_teams.has(team):
				affected_teams.append(team)

	for team in affected_teams:
		await _play_impossible_tie_for_team(team)

func _play_impossible_tie_for_team(team: int) -> void:
	if _get_common_piece_positions(team).is_empty():
		return
	board.rule_fired.emit("impossible_tie_law")

	is_resolving_card_effect = true

	var is_white = team == Board.WHITE
	multi_coin_flip_view.white_sprite_path = BoardPiece.TEXTURE_WHITE_PATH
	multi_coin_flip_view.black_sprite_path = BoardPiece.TEXTURE_BLACK_PATH
	multi_coin_flip_view.favorable_is_white = is_white
	multi_coin_flip_view.win_text = "%s! PROMOVIDA!" % CoinFlipView.color_word(is_white)
	multi_coin_flip_view.lose_text = "%s..." % CoinFlipView.color_word(not is_white)

	var center = board_offset + Vector2(board.cols * cell_size / 2.0, board.rows * cell_size / 2.0)
	var results: Array = await multi_coin_flip_view.play_sequence(center, 3, cell_size)
	multi_coin_flip_view.clear()

	for favorable in results:
		if not favorable:
			continue
		var candidates = _get_common_piece_positions(team)
		if candidates.is_empty():
			break
		var pos: Vector2i = candidates[randi() % candidates.size()]
		var piece: BoardPiece = board.grid[pos.y][pos.x]
		piece.is_king = true

		var piece_center = board_offset + Vector2(pos.x * cell_size + cell_size / 2.0, pos.y * cell_size + cell_size / 2.0)
		animating_coronation_tile = pos
		await king_animation_view.play_coronation(piece_center, cell_size, piece)
		animating_coronation_tile = EMPTY_TILE

	is_resolving_card_effect = false

func _get_common_piece_positions(team: int) -> Array[Vector2i]:
	var positions: Array[Vector2i] = []
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and p.owner_team == team and not p.is_king:
				positions.append(Vector2i(c, r))
	return positions

# O Chefe comenta (se este duelo for de Chefe). Sem efeito nos outros duelos.
# `at` = casa de onde a fala sai (o balão aponta para ela). Sem casa: promoções
# usam a peça que acabou de mexer; o resto sai da borda de cima do tabuleiro.
func boss_say(event: String, force: bool = false, at: Vector2i = Vector2i(-1, -1)) -> void:
	if ele_mode:
		ele_say(event, force)
		return
	if boss_banter != null and is_instance_valid(boss_banter):
		if at.x < 0 and event.begins_with("promote_") and board != null and board.last_moved_piece != null:
			at = board.find_piece(board.last_moved_piece)
		boss_banter.react(event, force, cell_screen_rect(at))

# Retângulo da casa na tela (Rect2() se a casa não existir).
func cell_screen_rect(cell: Vector2i) -> Rect2:
	if board == null or cell.x < 0 or cell.y < 0 or cell.x >= board.cols or cell.y >= board.rows:
		return Rect2()
	return Rect2(board_offset + Vector2(cell) * cell_size, Vector2(cell_size, cell_size))

# De onde sai a fala que não tem casa: o meio da borda de cima do tabuleiro.
func banter_default_anchor() -> Rect2:
	if board == null:
		return Rect2(Vector2(get_viewport().get_visible_rect().size.x / 2.0, 160.0), Vector2(1, 1))
	return Rect2(board_offset + Vector2(board.cols * cell_size / 2.0 - 1.0, 0.0), Vector2(2.0, 2.0))

# Falas de virada: o chefe ou o jogador ficou com 3 peças ou menos (uma vez cada).
var _said_low: Dictionary = {}
func _check_low_pieces() -> void:
	if boss_banter == null or is_game_over or board == null:
		return
	var counts := {human_team: 0, ai_team: 0}
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and not p.is_tree and counts.has(p.owner_team):
				counts[p.owner_team] += 1
	for team in [ai_team, human_team]:
		var key: String = "boss_low" if team == ai_team else "player_low"
		if int(counts[team]) <= 3 and int(counts[team]) > 0 and not _said_low.has(key):
			_said_low[key] = true
			boss_say(key, true)
			return

# O jogador está pensando há muito tempo na vez dele: o chefe comenta (no máximo
# de 40 em 40 s).
var _idle_t: float = 0.0
func _tick_boss_idle(delta: float) -> void:
	if boss_banter == null or is_game_over or is_starting_match:
		_idle_t = 0.0
		return
	if current_turn != human_team or _is_board_input_blocked():
		_idle_t = 0.0
		return
	_idle_t += delta
	if _idle_t >= 22.0:
		_idle_t = -18.0
		boss_say("idle", true)

func _on_board_piece_destroyed(grid_pos: Vector2i, destroyed_piece: BoardPiece) -> void:
	if duel_challenge() != null and destroyed_piece != null and not destroyed_piece.is_tree:
		duel_challenge().on_piece_lost(destroyed_piece.owner_team == human_team, destroyed_piece.is_king)
	# Perdeu uma peça por QUALQUER causa (captura, carta como Duelo de Sorte,
	# Cara ou Coroa Triplo...): libera cartas de "perdeu uma peça" (Retaliação).
	if destroyed_piece != null and not destroyed_piece.is_tree and destroyed_piece.owner_team == human_team:
		lost_piece_last_enemy_turn = true
	if destroyed_piece != null and not is_game_over:
		boss_say("piece_lost" if destroyed_piece.owner_team == ai_team else "capture_boss", false, grid_pos)
		_check_low_pieces.call_deferred()
	var piece_center = board_offset + Vector2(grid_pos.x * cell_size + cell_size / 2.0, grid_pos.y * cell_size + cell_size / 2.0)
	piece_shatter_view.shatter_piece(piece_center, destroyed_piece, cell_size)
	board_renderer.life.shake_around(grid_pos)

func _on_board_capture_prevented(grid_pos: Vector2i, _piece: BoardPiece) -> void:
	Sfx.play("bloqueio")
	var tile_center = board_offset + Vector2(grid_pos.x * cell_size + cell_size / 2.0, grid_pos.y * cell_size + cell_size / 2.0)
	var preventer_id: String = board.rule_pipeline.last_preventer_id if board.rule_pipeline != null else ""
	rule_banner_view.pop_rule_trigger(tile_center, "CAPTURA BLOQUEADA!", Color(0.45, 0.75, 1.0), preventer_id)

# Contragolpe: quem capturou uma peça protegida é destruído no pouso.
func _on_counterstrike_hit(grid_pos: Vector2i, _attacker: BoardPiece) -> void:
	Sfx.play("bloqueio")
	var c = board_offset + Vector2(grid_pos.x * cell_size + cell_size / 2.0, grid_pos.y * cell_size + cell_size / 2.0)
	Juice.ring(self, to_global(c), cell_size * 0.9, Color(1.0, 0.35, 0.4), 6.0, 0.35)
	Juice.burst(self, to_global(c), Color(0.72, 0.55, 0.95), 16, 300.0, 0.5, 4.0, 300.0)
	Juice.shake(self, 5.0, 0.2)
	rule_banner_view.pop_rule_trigger(c, "CONTRAGOLPE!", Color(1.0, 0.45, 0.45))

func _on_trap_sprung(grid_pos: Vector2i) -> void:
	Sfx.play("bloqueio")
	var tile_center = board_offset + Vector2(grid_pos.x * cell_size + cell_size / 2.0, grid_pos.y * cell_size + cell_size / 2.0)
	rule_banner_view.pop_rule_trigger(tile_center, "AGARRADA!", Color(0.75, 0.55, 0.95))

# Game juice: a Lei agiu -> o slot dela (no quadro do jogador ou do inimigo) treme e brilha.
func _on_rule_fired(rule_id: String) -> void:
	if rule_id == "":
		return
	Sfx.play("lei")
	if hud_bar != null and hud_bar.flash_rule(rule_id):
		return
	if enemy_hud_bar != null:
		enemy_hud_bar.flash_rule(rule_id)

# Mesma coisa, mas a Lei tem dono: brilha só no quadro de quem a usou (com
# Movimento Reverso dos dois lados, a jogada do inimigo não acende a sua).
func _on_rule_fired_for_team(rule_id: String, team: int) -> void:
	if rule_id == "":
		return
	Sfx.play("lei")
	if team == human_team:
		if hud_bar != null:
			hud_bar.flash_rule(rule_id)
	elif enemy_hud_bar != null:
		enemy_hud_bar.flash_rule(rule_id)

# ==========================================
# FIM DE DUELO → PRÓXIMA CENA
# ==========================================

func _on_game_over_action(won: bool) -> void:
	game_over_modal.visible = false

	# Mini Run do VERSUS: derrota ou o último chefe encerram a run (vai pra espera).
	if VersusRun.active and not versus and VersusRun.on_duel_over(won):
		return

	if TutorialManager.is_active:
		TutorialManager.last_duel_won = won
		# Só a primeira vitória do tutorial mostra o sorteio de Carta (ilustrativo:
		# a carta nunca entra no inventário real — ver ActionCardRewardModal).
		if won and tutorial_guide_view != null and not TutorialManager.all_objectives_done():
			await tutorial_guide_view.play_sequence(TutorialManager.get_missed_objectives_lines())
		if won and TutorialManager.current_step == TutorialManager.Step.DUEL_1_BASICS:
			if tutorial_guide_view != null:
				await tutorial_guide_view.play_sequence(TutorialManager.get_card_reward_explanation_lines())
			action_card_reward_modal.prompt_reward()
			return
		_leave_duel()
		return

	# 1ª vitória sobre o Chefe deste bioma: mostra o que foi liberado antes de seguir.
	if won and not MetaProgress.pending_boss_unlock.is_empty():
		var unlock: Dictionary = MetaProgress.pending_boss_unlock
		MetaProgress.pending_boss_unlock = {}
		var modal := BossUnlockModal.new(unlock)
		add_child(modal)
		await modal.closed

	# "Ele" derrotado: o final (provisório: a escolha ainda não foi decidida).
	if ele_mode and won:
		await _play_ele_ending()
		MetaProgress.mark_ele_defeated()
		MetaProgress.ele_won_this_run = true
		MetaProgress.settle_run(true)
		RunManager.start_new_run()
		# o epílogo "lá": o vislumbre do mundo depois do ritual; ao acabar, o resumo da run
		EpilogueScene.next_scene = RUN_OVER_SCENE_PATH
		EpilogueScene.thanks_pending = true   # ao voltar pro menu: "obrigado por jogar"
		SceneTransition.go(EpilogueScene.SCENE_PATH, "fade")
		return

	# Fim de run (derrota ou Chefe derrotado): paga os Coroas e abre a tela de resumo.
	if not won:
		MetaProgress.settle_run(false)
		RunManager.start_new_run()
		_go_run_over()
		return

	if RunManager.current_node_type == MapNode.NodeType.Chefe and RunManager.has_next_biome():
		# Chefe do bioma derrotado e ainda há outro mapa (floresta -> deserto): a run
		# continua com tudo que ganhou; escolhe uma Lei de recompensa e volta ao mapa, que
		# toca a travessia até a ilha nova e só então troca de bioma (BiomeCrossing).
		RunManager.biome_crossing_pending = true
		rule_reward_modal.open_reward_draft()
		return

	if RunManager.current_node_type == MapNode.NodeType.Chefe:
		MetaProgress.settle_run(true)
		RunManager.start_new_run()
		_go_run_over()
		return

	# Tempestade de areia: duelo comum dá a escolha de LEI.
	# Duelo Forte: sempre dá a Carta; cumprir o DESAFIO (ou a tempestade) dá também a
	# escolha de Lei, antes da Carta.
	var storm: bool = current_duel != null and current_duel.is_hazard()
	if RunManager.current_node_type == MapNode.NodeType.DueloForte:
		var hard_ok: bool = current_duel is DuelHard and (current_duel as DuelHard).challenge_ok
		if hard_ok or storm:
			_storm_card_after_law = true
			rule_reward_modal.open_reward_draft()
		else:
			action_card_reward_modal.prompt_reward()
	elif storm:
		rule_reward_modal.open_reward_draft()
	else:
		action_card_reward_modal.prompt_reward()

var _storm_card_after_law: bool = false

func _on_rule_reward_done() -> void:
	if _storm_card_after_law:
		_storm_card_after_law = false
		action_card_reward_modal.prompt_reward()
		return
	_leave_duel()

func _go_run_over() -> void:
	SceneTransition.go(RUN_OVER_SCENE_PATH)

func _leave_duel() -> void:
	var target = TUTORIAL_MAP_SCENE_PATH if TutorialManager.is_active else MAP_SCENE_PATH
	SceneTransition.go(target)

# ==========================================
# INPUT
# ==========================================

func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed):
		_tutorial_idle_time = 0.0
	if event is InputEventKey and event.pressed and not event.echo:
		if _can_use_debug_keys() and _debug_console.handle_key(event.keycode):
			return
		if event.keycode == KEY_TAB:
			toggle_inventory()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_ESCAPE:
			if action_cards.has_selected_card():
				action_cards.cancel_selection()
				get_viewport().set_input_as_handled()
				return
			if inventory_ui and inventory_ui.visible:
				inventory_ui.visible = false
				get_viewport().set_input_as_handled()
				return

	var is_left_click = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if action_cards.has_selected_card():
			action_cards.cancel_selection()
			return

	# Clique pula a animação de moeda que estiver girando.
	if is_left_click:
		if is_starting_match and coin_flip_view.is_animating:
			coin_flip_view.skip_spin()
			return
		if multi_coin_flip_view.is_active():
			multi_coin_flip_view.skip_current()
			return
		if is_resolving_card_effect and card_coin_flip_view.is_animating:
			card_coin_flip_view.skip_spin()
			return

	if is_game_over or is_starting_match or (inventory_ui and inventory_ui.visible):
		return

	if _is_board_input_blocked():
		return

	if is_left_click:
		var grid_pos = Vector2i((event.position - board_offset) / cell_size)
		if board.is_valid_pos(grid_pos.y, grid_pos.x):
			_click_busy = true
			await turn_controller.handle_cell_click(grid_pos)
			_click_busy = false

func _is_board_input_blocked() -> bool:
	return is_ai_thinking \
		or is_tutorial_intro_playing \
		or is_resolving_card_effect \
		or _click_busy \
		or current_turn != human_team \
		or (tutorial_guide_view != null and tutorial_guide_view.is_showing_sequence) \
		or king_animation_view.is_animating \
		or (score_tally_view != null and score_tally_view.is_animating) \
		or frog_animation_view.is_attacking \
		or piece_movement_view.is_animating

# Atalhos de debug só existem em builds de debug e nunca no tutorial.
func _can_use_debug_keys() -> bool:
	return DebugFlags.SHORTCUTS and OS.is_debug_build() and not TutorialManager.is_active and not is_starting_match and not is_game_over

func _process(delta: float) -> void:
	_update_skip_extra_button(delta)
	_tick_boss_idle(delta)
	_poll_tutorial_tips(delta)

func _update_skip_extra_button(delta: float = 0.0) -> void:
	if skip_extra_btn == null:
		return
	var should_show: bool = extra_skip_kind != "" and not is_game_over and not is_starting_match \
		and current_turn == human_team and not _is_board_input_blocked()
	skip_extra_btn.visible = should_show
	skip_extra_glow.visible = should_show
	if not should_show:
		_skip_extra_was_shown = false
		return
	var texts: Dictionary = {
		"step": ["IGNORAR PASSO EXTRA", "Abre mão do passo e passa a vez"],
		"fly": ["IGNORAR 2ª JOGADA", "Abre mão da jogada e passa a vez"],
		"turn": ["IGNORAR TURNO EXTRA", "Abre mão do bônus e passa a vez"],
	}
	var tx: Array = texts.get(extra_skip_kind, ["IGNORAR EXTRA", "Passa a vez"])
	skip_extra_title.text = "» " + String(tx[0])
	skip_extra_sub.text = String(tx[1])
	skip_extra_btn.size = Vector2(SKIP_EXTRA_W, SKIP_EXTRA_H)
	# Embaixo, do lado do jogador: colado à esquerda da mão de cartas (que cresce
	# no hover, então a conta é refeita a cada quadro), sem passar por cima da
	# pilha de compra do jogador. Sem cartas na mão, fica no meio, embaixo.
	var vp: Vector2 = get_viewport_rect().size
	var by: float = vp.y - SKIP_EXTRA_H - 24.0
	var bx: float = vp.x * 0.5 - SKIP_EXTRA_W * 0.5
	var hr: Rect2 = action_cards.card_hand_ui.get_hand_rect(0.0) if action_cards != null and action_cards.card_hand_ui != null else Rect2()
	if hr.size.x > 0.0:
		bx = hr.position.x - 18.0 - SKIP_EXTRA_W
		var min_x: float = 24.0
		if hud_bar != null and hud_bar.draw_pile_widget != null and hud_bar.draw_pile_widget.is_visible_in_tree():
			min_x = hud_bar.draw_pile_widget.get_global_rect().end.x + 18.0
		bx = maxf(bx, min_x)
	if not _skip_extra_was_shown:
		_skip_extra_was_shown = true
		_skip_extra_t = 0.0
		Sfx.play("salto")
	_skip_extra_t += delta
	# Entra subindo e depois fica pulsando (brilho em volta + título), chamando o olhar.
	var slide: float = (1.0 - ease_out_cubic(clampf(_skip_extra_t / 0.3, 0.0, 1.0))) * 50.0
	skip_extra_btn.position = Vector2(bx, by + slide).round()
	skip_extra_btn.modulate.a = clampf(_skip_extra_t / 0.2, 0.0, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(_skip_extra_t * 4.0)
	skip_extra_title.add_theme_color_override("font_color", Color(1.0, 0.97, 0.82).lerp(Color(1.0, 1.0, 1.0), pulse * 0.7))
	skip_extra_glow.position = skip_extra_btn.position - Vector2(14, 14)
	skip_extra_glow.size = skip_extra_btn.size + Vector2(28, 28)
	skip_extra_glow.modulate.a = skip_extra_btn.modulate.a
	skip_extra_glow.queue_redraw()

# Brilho em pixel art em volta do botão de ignorar o extra: três aros dourados que
# pulsam (o de fora some e reaparece), mais um clarão que corre pela borda.
func _draw_skip_extra_glow() -> void:
	var r := Rect2(Vector2.ZERO, skip_extra_glow.size)
	var pulse: float = 0.5 + 0.5 * sin(_skip_extra_t * 4.0)
	var u: float = 3.0
	for i in range(3):
		var g: float = float(i) * u * 1.5
		var a: float = (0.8 - 0.22 * float(i)) * (0.4 + 0.6 * pulse)
		_skip_glow_ring(r.grow(-g - (1.0 - pulse) * u), u, Color(1.0, 0.85, 0.35, a))
	# clarão correndo pela borda (perímetro de fora)
	var per: float = 2.0 * (r.size.x + r.size.y)
	var p: float = fmod(_skip_extra_t * 420.0, per)
	for k in range(6):
		var q: float = fposmod(p - float(k) * u * 2.0, per)
		var pt: Vector2
		if q < r.size.x: pt = Vector2(q, 0)
		elif q < r.size.x + r.size.y: pt = Vector2(r.size.x - u, q - r.size.x)
		elif q < 2.0 * r.size.x + r.size.y: pt = Vector2(r.size.x - (q - r.size.x - r.size.y) - u, r.size.y - u)
		else: pt = Vector2(0, r.size.y - (q - 2.0 * r.size.x - r.size.y) - u)
		skip_extra_glow.draw_rect(Rect2(pt.round(), Vector2(u, u)), Color(1.0, 0.97, 0.8, 0.9 - 0.14 * float(k)))

func _skip_glow_ring(r: Rect2, u: float, c: Color) -> void:
	skip_extra_glow.draw_rect(Rect2(r.position + Vector2(u, 0), Vector2(r.size.x - 2.0 * u, u)), c)
	skip_extra_glow.draw_rect(Rect2(r.position + Vector2(u, r.size.y - u), Vector2(r.size.x - 2.0 * u, u)), c)
	skip_extra_glow.draw_rect(Rect2(r.position + Vector2(0, u), Vector2(u, r.size.y - 2.0 * u)), c)
	skip_extra_glow.draw_rect(Rect2(r.position + Vector2(r.size.x - u, u), Vector2(u, r.size.y - 2.0 * u)), c)

static func ease_out_cubic(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)

# Dicas do tutorial que dependem de um estado do tabuleiro (não de um evento
# pontual). Só roda enquanto o tutorial está ativo e a dica ainda não saiu.
func _poll_tutorial_tips(delta: float) -> void:
	if not TutorialManager.is_active or tutorial_guide_view == null:
		return
	if is_game_over or is_starting_match or is_ai_thinking or current_turn != human_team:
		return
	if tutorial_guide_view.is_showing_sequence:
		return

	# Jogador parado há um bom tempo na própria vez: o Guia dá uma ajuda.
	_tutorial_idle_time += delta
	if _tutorial_idle_time >= TUTORIAL_IDLE_SECONDS:
		_tutorial_idle_time = 0.0
		tutorial_maybe_show_tip("idle_hint")

	match TutorialManager.current_step:
		TutorialManager.Step.DUEL_1_BASICS:
			pass # Lição 1 é guiada por objetivos; sem dicas extras.
		TutorialManager.Step.DUEL_3_CARDS_AND_LAWS:
			if not action_cards.card_deck_mgr.hand.is_empty():
				tutorial_maybe_show_tip("card_available")

func _start_selection_pulse_loop() -> void:
	if _pulse_tween and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_property(self, "selection_pulse", 1.2, 0.4).set_trans(Tween.TRANS_SINE)
	_pulse_tween.tween_property(self, "selection_pulse", 1.0, 0.4).set_trans(Tween.TRANS_SINE)

# ==========================================
# DEBUG (API chamada pelo DebugRuleConsole)
# ==========================================

func debug_force_win() -> void:
	var reward = current_duel.calculate_reward_gold()
	turn_controller.trigger_game_over(true, reward, "VITORIA NO DUELO!")

func debug_force_loss() -> void:
	turn_controller.trigger_game_over(false)

func debug_force_sudden_death() -> void:
	if current_duel.uses_sudden_death():
		sudden_death_mgr.start_immediately()

func debug_restart_run() -> void:
	RunManager.start_new_run()
	SceneTransition.go(MAP_SCENE_PATH)

# Liga/desliga uma Lei da run. Quem reage é o RunManager.rules_updated →
# _on_run_rules_updated (reconstrói o pipeline do duelo).
func debug_toggle_rule(rule_id: String, make_rule: Callable) -> void:
	if RunManager.rule_pipeline.has_rule(rule_id):
		RunManager.remove_rule(rule_id)
	else:
		RunManager.add_rule(make_rule.call())

# Juice do duelo. Movimento: só o "tum" da peça, sem partículas. Captura: só o
# impacto aqui (poeira, tremor curto e hit-stop); a explosão em si vem da peça
# se despedaçando, sem clarão nem anéis.
func _on_piece_landed(center: Vector2, is_capture: bool) -> void:
	Sfx.play("captura" if is_capture else "mover")
	# "tum" do pouso (a peça encolhe e volta), sem partículas
	var lp := Vector2i(floori((center.x - board_offset.x) / cell_size), floori((center.y - board_offset.y) / cell_size))
	board_renderer.life.landed(lp)
	# Movimento comum: sem partículas, anel, clarão ou tremor.
	if not is_capture:
		return
	var g: Vector2 = to_global(center)
	Juice.dust(self, g, cell_size)
	# Captura: o impacto da primeira versão (faíscas quentes em leque, tremor
	# curto e hit-stop), sem clarão nem anéis.
	Juice.burst(self, g, Color(0.96, 0.55, 0.18), 24, cell_size * 4.6, 0.55, maxf(5.0, cell_size / 9.0), 520.0, 360.0)
	Juice.burst(self, g, Color(1.0, 0.92, 0.6), 14, cell_size * 3.2, 0.45, maxf(4.0, cell_size / 12.0), 420.0, 360.0)
	Juice.shake(self, 2.5, 0.14)
	Juice.hit_stop(get_tree(), 0.045)


# ---------------------------------------------------------------------------
# VERSUS: fim do duelo e queda de conexão
# ---------------------------------------------------------------------------
func _on_versus_disconnected(reason: String) -> void:
	if is_game_over:
		return
	is_game_over = true
	show_versus_result(true, reason + " Vitória por desistência.")

func show_versus_result(won: bool, detail: String = "") -> void:
	Music.play("", 1.5)
	Sfx.play("vitoria" if won else "derrota")
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.modulate.a = 0.0
	layer.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.04, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var gold := Color("#f2c14e")
	var red := Color(0.95, 0.35, 0.38)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	panel.add_theme_stylebox_override("panel", PixelUI.make_pixel_panel(Color(0.12, 0.08, 0.15, 0.98), gold if won else red, 30))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	panel.add_child(v)
	var title := Label.new()
	title.text = "VITÓRIA!" if won else "DERROTA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", gold if won else red)
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.07))
	title.add_theme_constant_override("outline_size", 10)
	v.add_child(title)
	var sub := Label.new()
	sub.text = detail if detail != "" else ("Você venceu %s." % VersusMatch.opp_name if won else "%s venceu o duelo." % VersusMatch.opp_name)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 24)
	sub.add_theme_color_override("font_color", Color("#efe6cf"))
	v.add_child(sub)
	var btn := Button.new()
	btn.text = "VOLTAR AO MENU"
	btn.custom_minimum_size = Vector2(320, 64)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	PixelUI.skin_button(btn, gold)
	btn.pressed.connect(func():
		btn.disabled = true
		await NetSession.get_inst().leave()
		VersusMatch.finish()
		SceneTransition.go(VersusMatch.MENU_SCENE, "fade"))
	v.add_child(btn)
	create_tween().tween_property(root, "modulate:a", 1.0, 0.5)

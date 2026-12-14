class_name Board
extends RefCounted

signal piece_destroyed(grid_pos: Vector2i, piece: BoardPiece)
# Uma Lei (ex: Escudo) impediu a captura desta peça — a peça continua no tabuleiro.
signal capture_prevented(grid_pos: Vector2i, piece: BoardPiece)
# Uma Lei acabou de agir (id da Lei): a HUD faz o slot dela tremer/brilhar (game juice).
@warning_ignore("unused_signal")   # emitido pelas Leis (rules/catalog/*)
signal rule_fired(rule_id: String)
signal rule_fired_for_team(rule_id: String, team: int)
# Mão Sombria acionada: a UI mostra o aviso na casa.
@warning_ignore("unused_signal")
signal trap_sprung(grid_pos: Vector2i)

const EMPTY: BoardPiece = null
const NEUTRAL: int = 0
const WHITE: int = 1
const BLACK: int = 2

var rows: int = 8
var cols: int = 8
var grid: Array = []

var human_team_color: int = WHITE
var ai_team_color: int = BLACK
var rule_pipeline: RulePipeline = null

# true nos tabuleiros clonados pra simulação (IA / Profecia). Simulações NÃO
# disparam eventos nem consomem efeitos das Leis: elas compartilham o mesmo
# RulePipeline do jogo real, e Leis têm estado (cargas, escudo usado) e
# efeitos externos (ouro) que não podem vazar de uma jogada hipotética.
var is_simulation: bool = false

# true se o ÚLTIMO make_move foi uma captura que uma Lei (Escudo) impediu.
var last_capture_prevented: bool = false

# Peça que acabou de ser salva por uma Lei (Escudo): o time atacante não pode
# encadear uma nova captura nela no resto do turno (uma Dama que pousou além
# dela a recapturaria na hora). Expira quando o outro time se move.
var _protected_piece: BoardPiece = null
var _protected_attacker_team: int = 0

# Casas bloqueadas (Fortificar): Vector2i(col, row) -> turnos restantes.
var scorched_tiles: Dictionary = {}

# Casas em chamas (Terra Queimada): Vector2i(col, row) -> turnos restantes.
# Diferente de scorched_tiles (que BLOQUEIA a casa), aqui a casa é livre para
# andar, mas qualquer peça que POUSE nela é destruída.
var fire_tiles: Dictionary = {}

# Mãos Sombrias (carta Mão Sombria): Vector2i(col, row) -> {"turns": restantes, "team": dono}.
# Peça do time ADVERSÁRIO que pousa ali fica presa e perde a próxima jogada; o
# alçapão some. A IA não os enxerga (não vão para o clone da simulação).
var trap_tiles: Dictionary = {}

# Acende uma casa. `by_player`: chama gerada pelo jogador (cartas/leis) — a Lei
# do Incêndio soma turnos a todas elas. Nunca encurta uma chama já acesa.
func ignite(pos: Vector2i, turns: int, by_player: bool = false) -> void:
	if by_player and rule_pipeline != null:
		var inferno = rule_pipeline.get_rule("inferno")
		if inferno != null:
			turns += inferno.EXTRA_TURNS
	fire_tiles[pos] = maxi(int(fire_tiles.get(pos, 0)), turns)

# O Irmão (chefe do Lado de Baixo) troca de Lei de chefe no meio do duelo: antes da
# próxima, o tabuleiro esquece tudo que a anterior deixou (casas marcadas, obstáculos
# neutros, marcas nas peças). O que veio de CARTAS fica (Fortificar, chamas comuns,
# Isca do Sapo, pontes, alçapões). As peças dos dois lados ficam onde estão.
func clear_law_state() -> void:
	# bloqueios que vieram das Leis de chefe (os de Fortificar ficam)
	for d in [sand_tiles, crystal_tiles, snow_tiles, flow_tiles, crust_tiles, lava_tiles, water_tiles]:
		for pos in (d as Dictionary).keys():
			scorched_tiles.erase(pos)
	for sp in sun_tiles.keys():
		fire_tiles.erase(sp)
	for d in [vine_tiles, firefly_tiles, sand_tiles, sun_tiles, quicksand_tiles, crystal_tiles, ice_tiles,
			cracked_tiles, water_tiles, snow_tiles, lava_tiles, tide_water, tide_pools, hourglass_tiles,
			anvil_tiles, flow_tiles, crust_tiles, nugget_tiles, nugget_counts]:
		(d as Dictionary).clear()
	night_boost_team = 0
	hungry_roots_team = 0
	mummy_team = 0
	crown_price_team = 0
	beacon_col = -1
	rope_pairs.clear()
	rail_lines.clear()
	mine_events.clear()
	released_mummies = released_mummies.filter(func(p): return released_mummy_owner.has(p))
	for r in range(rows):
		for c in range(cols):
			var p: BoardPiece = grid[r][c]
			if p == EMPTY:
				continue
			if p.owner_team == NEUTRAL:
				grid[r][c] = EMPTY   # árvores, cactos, sarcófagos, pedras, estantes, caranguejos, destroços
				continue
			p.frost = 0
			p.frozen = false
			p.freeze_turns = 0
			p.winded = false
			p.polar_shield = false
			p.anchored = false
			p.pinched = false
			p.stunned = false
			p.clocked = false
			p.dazzled = false
			p.rooted_turns = 0

# Casas claras acesas (carta Acender Casa): Vector2i(col, row) ->
# {"turns": turnos restantes, "team": time protegido}. As peças DESSE time nas
# 4 casas escuras de lado ficam protegidas contra captura (mesma proteção do
# vaga-lume do chefe, mas só para quem acendeu).
var lit_tiles: Dictionary = {}

# Disposição inicial das peças (ver layout_cells) e quantas cada lado começa tendo.
var layout_id: String = LAYOUT_CLASSIC
var initial_piece_count: int = 0

# Última Chance: peça que o jogador já salvou (moeda) antes de make_move; a
# captura dela falha uma vez, como no Escudo (o atacante pousa, ela fica).
var last_chance_piece: BoardPiece = null

# Dama Voadora: peça que ainda pode fazer um 2º movimento neste turno.
var extra_move_piece: BoardPiece = null

# Time que, ENQUANTO durar, pode andar 2 casas (caminho livre) além do passo
# normal — usado pela Noite da Coruja. 0 = ninguém.
var night_boost_team: int = 0

# Movimentos bônus concedidos por cartas (Investida Heroica, Recuar), válidos
# só até o próximo movimento: Vector2i(col, row) da peça -> {"dirs", "distance"}.
var bonus_moves: Dictionary = {}

# --- Leis do Chefe da Floresta que usam as casas CLARAS ((r+c) par) ---
# Cipós: Vector2i(col, row) -> true. Uma peça ao lado de um cipó pode atravessá-lo
# (2 casas em linha reta) até a casa escura do outro lado, se estiver livre.
var vine_tiles: Dictionary = {}
# Pontes das cartas Ponte Vertical/Lateral: Vector2i(col, row) da casa CLARA ->
# {"team": time que construiu, "vertical": bool, "turns": rodadas restantes}. As peças
# dos DOIS lados atravessam (2 casas em linha reta, no eixo da ponte), como no cipó.
var bridge_tiles: Dictionary = {}
# Vaga-lumes: Vector2i(col, row) -> true. Peças nas 4 casas vizinhas (lados) de
# um vaga-lume não podem ser capturadas.
var firefly_tiles: Dictionary = {}
# Raízes Famintas: time cujas peças ficam enraizadas (sem mover no próximo turno)
# depois de capturar. 0 = lei inativa. _capturers guarda quem capturou no turno.
var hungry_roots_team: int = 0
# --- Leis do Chefe do Deserto ---
# Areia (Tempestade/Ampulheta): marca VISUAL das casas em scorched_tiles que são
# areia soterrada (o bloqueio em si vive em scorched_tiles).
# Valor = tipo: 1 duna isolada (Tempestade), 2 duna contínua (Ampulheta).
var sand_tiles: Dictionary = {}
# Sol Escaldante: marca VISUAL das casas de fire_tiles que são chão escaldante.
var sun_tiles: Dictionary = {}
# Areia Movediça: Vector2i(col, row) -> true. Quem POUSA numa casa dessas fica
# preso (rooted_turns) e perde a próxima jogada.
var quicksand_tiles: Dictionary = {}
# Sarcófagos: time do chefe (recebe as múmias) e casas de sarcófagos derrubados
# esperando a múmia nascer (DuelBossDesert.advance_turn consome a lista).
var mummy_team: int = 0
var released_mummies: Array = []
# Casa -> time dono da múmia (só sarcófagos de CARTA; os do chefe não entram aqui).
var released_mummy_owner: Dictionary = {}
# Isca do Sapo (carta): [{"pos": Vector2i, "turns": int}] — a língua do sapo
# devora o que estiver na casa quando "turns" (jogadas) chega a 0.
var bait_flies: Array = []
# --- Leis do Chefe da Mina ---
# Ricochete: casas de cristal (também ficam em scorched_tiles, que é o bloqueio).
# Uma captura que pousaria num cristal ricocheteia para a diagonal espelhada.
var crystal_tiles: Dictionary = {}
# --- Cartas com efeito por time ---
# Silêncio: time -> turnos dele em que não pode usar cartas.
var silenced_turns: Dictionary = {}

# Damas já vistas (instance_id -> true). sync_crowns() compara com o tabuleiro e
# avisa as Leis (evento on_promotion com "unconventional": true) sobre Damas que
# surgiram FORA da promoção normal: cartas (Coroação, Herdeiro, Moeda do
# Destino, Têmpera...), Leis (Vingança, Guarda Real...), chefes, pepitas etc.
var _known_kings: Dictionary = {}

func _note_king(piece: BoardPiece) -> void:
	if piece != null:
		_known_kings[piece.get_instance_id()] = true

# notify=false só registra (começo do duelo: Damas iniciais não contam).
# Devolve as Damas novas ([piece, pos]) — inclusive as que uma Lei coroou em
# resposta (Espelho de Almas) — para quem precisa animar algo depois (a moeda
# da Lei da Ascensão, em DuelTurnController.resolve_new_crowns).
func sync_crowns(notify: bool = true) -> Array:
	var all_fresh: Array = []
	for _guard in range(8):   # cada rodada só pega Damas inéditas: termina rápido
		var now: Dictionary = {}
		var fresh: Array = []
		for r in range(rows):
			for c in range(cols):
				var p: BoardPiece = grid[r][c]
				if p == EMPTY or not p.is_king or p.owner_team == NEUTRAL:
					continue
				var pid: int = p.get_instance_id()
				now[pid] = true
				if not _known_kings.has(pid):
					fresh.append([p, Vector2i(c, r)])
		_known_kings = now
		if fresh.is_empty() or not notify or is_simulation:
			break
		all_fresh.append_array(fresh)
		if rule_pipeline == null:
			break
		for f in fresh:
			rule_pipeline.emit_event(&"on_promotion", {"piece": f[0], "pos": f[1], "unconventional": true}, self)
	return all_fresh

# Peças vistas (instance_id -> [peça, time, última casa]). sync_losses() acha as
# que SUMIRAM (ou trocaram de time: Corromper/Rebelião) por fora da captura
# normal — cartas (Guilhotina, Desabamento, Sacrifício...), Leis (Dominó, Onda de
# Choque), chefes (lava, martelo, desabamento), fogo, sapo — e avisa as Leis com
# piece_lost + "unconventional": true (Vingança, Fúria Vingativa, Contra-Ataque).
var _known_pieces: Dictionary = {}

func _forget_piece(piece: BoardPiece) -> void:
	if piece != null:
		_known_pieces.erase(piece.get_instance_id())

func sync_losses(notify: bool = true) -> Array:
	var now: Dictionary = {}
	for r in range(rows):
		for c in range(cols):
			var p: BoardPiece = grid[r][c]
			if p == EMPTY or p.is_tree or p.owner_team == NEUTRAL:
				continue
			now[p.get_instance_id()] = [p, p.owner_team, Vector2i(c, r)]
	var lost: Array = []
	for pid in _known_pieces:
		var old: Array = _known_pieces[pid]
		if not now.has(pid) or int(now[pid][1]) != int(old[1]):
			lost.append(old)
	_known_pieces = now
	if notify and not is_simulation and rule_pipeline != null:
		for l in lost:
			# a vítima "como era" (time antigo), mesmo que tenha sido convertida
			var victim: BoardPiece = l[0]
			var was_team: int = victim.owner_team
			victim.owner_team = int(l[1])
			rule_pipeline.emit_event(&"piece_lost", {"piece": victim, "pos": l[2], "unconventional": true}, self)
			victim.owner_team = was_team
	return lost

# Peça COMUM levada até a fileira de coroação por um efeito que não é jogada
# (Troca de Lugar, corda do Cume, rajada de areia, ponte, avalanche) também é
# coroada, como se tivesse chegado andando. (Rebaixar NÃO passa por aqui: a Dama
# rebaixada na última fileira continua comum, de propósito.)
func crown_if_reached_end(pos: Vector2i) -> bool:
	if not is_valid_pos(pos.y, pos.x):
		return false
	var p: BoardPiece = grid[pos.y][pos.x]
	if p == EMPTY or p.is_tree or p.is_king or p.owner_team == NEUTRAL:
		return false
	var end_row: int = 0 if p.owner_team == human_team_color else rows - 1
	var custom: bool = rule_pipeline != null and rule_pipeline.should_promote_to_king(p, pos, human_team_color, self)
	if pos.y != end_row and not custom:
		return false
	p.is_king = true
	if p.chess_form != "":
		p.chess_form = "rainha"
	if crown_price_team != 0 and p.owner_team == crown_price_team:
		_pay_crown_price(p, pos)
	return true
# Contragolpe: time protegido -> turnos do ADVERSÁRIO que ainda faltam. Quem
# capturar uma peça desse time é destruído no pouso.
var counterstrike_turns: Dictionary = {}
# --- Leis do Chefe do Cume ---
# Gelo Escorregadio: casas de gelo (Vector2i -> true). Quem PARA numa (movimento
# simples) escorrega mais uma casa na mesma direção, se estiver livre.
var ice_tiles: Dictionary = {}
# --- Glaciar de Gelo Fino (duelo num nodo de glaciar, mapa do Cume) ---
# Cada casa do miolo aguenta UMA saída: a primeira peça que sai dela deixa o gelo
# trincado (cracked_tiles); a segunda saída afunda a casa (water_tiles + bloqueio em
# scorched_tiles até o fim do duelo). Vale na simulação: a IA enxerga.
var thin_ice: bool = false
var cracked_tiles: Dictionary = {}
var water_tiles: Dictionary = {}
const WATER_ROUNDS: int = 99999
# Avalanche: montes de neve (Vector2i -> true); o bloqueio fica em scorched_tiles.
var snow_tiles: Dictionary = {}
# --- Obstáculos do mapa da Caldeira ---
# Duelo chamuscado (erupção): casas em brasa (Vector2i -> true), marca VISUAL das casas de
# scorched_tiles que esfriam sozinhas. Duelo na ilha (maré): casas de lava nos cantos
# (Vector2i -> true), bloqueadas em scorched_tiles até o fim do duelo.
var ember_tiles: Dictionary = {}
var lava_tiles: Dictionary = {}
# Costa do Farol (TideMod): casas alagadas pela maré (peça comum ali não captura)
# e cartas na garrafa (tide_pools: quem pisa ganha uma carta). Arquivo das Horas (GearMod): a ampulheta.
var tide_water: Dictionary = {}
var tide_pools: Dictionary = {}
var hourglass_tiles: Dictionary = {}
# Costa (chefe, Facho do Farol): só peças nesta coluna podem ser capturadas (-1 = sem farol).
var beacon_col: int = -1
# Refúgio do Farol (duelo iluminado pelo farol do mapa): nesta coluna ninguém é capturado.
var refuge_col: int = -1
# --- Leis do Chefe da Caldeira ---
# Bigorna: casas-bigorna (Vector2i -> jogadas de resfriamento; 0 = quente, pronta).
# Peça que começa a vez do dono numa bigorna pronta vira Dama.
var anvil_tiles: Dictionary = {}
# Escorrida: casas de lava da escorrida (Vector2i -> true; também em lava_tiles para o
# desenho e em scorched_tiles para o bloqueio) e basalto esfriando (Vector2i -> true).
var flow_tiles: Dictionary = {}
var crust_tiles: Dictionary = {}
# Coroa Torta: time cujas Damas saem tortas da coroação (0 = lei inativa).
var crown_price_team: int = 0   # Preço da Coroa (chefe da Caldeira): coroar derrete a peça mais atrasada
# Cordada: pares de peças do chefe amarradas [[BoardPiece, BoardPiece], ...].
var rope_pairs: Array = []
const ROPE_REACH: int = 3
# Última peça que se mexeu (jogada de verdade), para Geada / Ar Rarefeito.
var last_moved_piece: BoardPiece = null
signal counterstrike_hit(pos: Vector2i, attacker: BoardPiece)
# Trilhos: [{"a": Vector2i, "b": Vector2i, "cells": [Vector2i...]}]. Quem PARA numa
# ponta (movimento simples) é levado pela vagoneta até a outra, se estiver livre.
var rail_lines: Array = []
# Garimpo: pepitas nas casas (Vector2i -> true) e quantas cada time juntou (0..2).
# A 3ª pepita coroa quem coletou e o contador volta a zero.
var nugget_tiles: Dictionary = {}
var nugget_counts: Dictionary = {}
const NUGGETS_FOR_CROWN: int = 3
# Fora da simulação: o que o último make_move fez nas leis da mina, para a view
# animar (passeio de vagoneta, pepita coletada). O controlador consome e limpa.
var mine_events: Array = []

# Quantos turnos (do próprio time) a peça fica enraizada depois de capturar.
const HUNGRY_ROOTS_TURNS: int = 2
var _capturers: Array = []

var light_tile_color: Color = Color(0.92, 0.92, 0.94)
var dark_tile_color: Color = Color(0.18, 0.20, 0.26)
var grid_border_color: Color = Color(0.12, 0.14, 0.18, 0.4)

# Tingimento multiplicado sobre o sprite de madeira (BoardSkin), branco =
# sem alteração. Usado só quando existe assets/sprites/tabuleiro/board_frame_8x8.png;
# quando não existe, o desenho cai de volta pras cores acima (retângulos
# lisos) e esses tints são ignorados.
# Estilo visual do tabuleiro (ver BoardSkin): madeira nos duelos da Floresta,
# "tutorial" nos duelos do tutorial.
var skin_id: String = BoardSkin.SKIN_WOOD
var light_tile_tint: Color = Color(1, 1, 1)
var dark_tile_tint: Color = Color(1, 1, 1)
var frame_tint: Color = Color(1, 1, 1)

func _init(p_rows: int = 8, p_cols: int = 8) -> void:
	rows = p_rows
	cols = p_cols
	grid = []
	for r in range(rows):
		var row_arr = []
		for c in range(cols):
			row_arr.append(EMPTY)
		grid.append(row_arr)

func set_rule_pipeline(pipeline: RulePipeline) -> void:
	rule_pipeline = pipeline

func set_theme_for_duel(is_hard_or_boss: bool) -> void:
	if is_hard_or_boss:
		light_tile_color = Color(0.24, 0.16, 0.18)
		dark_tile_color = Color(0.12, 0.08, 0.09)
		grid_border_color = Color(0.35, 0.10, 0.12, 0.6)
		# Escurece e puxa pro vermelho sobre o sprite de madeira, sem
		# apagar a textura (tint multiplicativo, não substitui a cor).
		light_tile_tint = Color(0.85, 0.55, 0.55)
		dark_tile_tint = Color(0.55, 0.30, 0.32)
		frame_tint = Color(0.9, 0.65, 0.65)
		if skin_id == BoardSkin.SKIN_DESERT or skin_id == BoardSkin.SKIN_MINE or skin_id == BoardSkin.SKIN_CUME or skin_id == BoardSkin.SKIN_CALDEIRA or skin_id == BoardSkin.SKIN_COSTA or skin_id == BoardSkin.SKIN_ARQUIVO:
			# A areia clara tingida de vermelho vira rosa: no deserto o tom é
			# só um leve escurecimento quente, sem lavar as casas de rosa.
			light_tile_tint = Color(0.92, 0.80, 0.70)
			dark_tile_tint = Color(0.72, 0.58, 0.58)
			frame_tint = Color(0.95, 0.82, 0.78)
	else:
		light_tile_color = Color(0.90, 0.91, 0.94)
		dark_tile_color = Color(0.16, 0.18, 0.24)
		grid_border_color = Color(0.08, 0.10, 0.14, 0.4)
		light_tile_tint = Color(1, 1, 1)
		dark_tile_tint = Color(1, 1, 1)
		frame_tint = Color(1, 1, 1)

func clear_board() -> void:
	for r in range(rows):
		for c in range(cols):
			grid[r][c] = EMPTY
	scorched_tiles.clear()
	fire_tiles.clear()
	trap_tiles.clear()
	lit_tiles.clear()
	last_chance_piece = null
	extra_move_piece = null
	bonus_moves.clear()
	night_boost_team = 0
	vine_tiles.clear()
	bridge_tiles.clear()
	firefly_tiles.clear()
	tide_water.clear()
	tide_pools.clear()
	hourglass_tiles.clear()
	beacon_col = -1
	refuge_col = -1
	hungry_roots_team = 0
	sand_tiles.clear()
	sun_tiles.clear()
	quicksand_tiles.clear()
	mummy_team = 0
	released_mummies.clear()
	released_mummy_owner.clear()
	bait_flies.clear()
	_capturers.clear()
	crystal_tiles.clear()
	silenced_turns.clear()
	counterstrike_turns.clear()
	ice_tiles.clear()
	thin_ice = false
	cracked_tiles.clear()
	water_tiles.clear()
	snow_tiles.clear()
	ember_tiles.clear()
	lava_tiles.clear()
	rope_pairs.clear()
	last_moved_piece = null
	rail_lines.clear()
	nugget_tiles.clear()
	nugget_counts.clear()
	mine_events.clear()

# Concede à peça em `pos` a possibilidade de andar `distance` casas (caminho
# livre) nas direções `dirs` neste turno, além dos movimentos normais.
func grant_bonus_move(pos: Vector2i, dirs: Array[Vector2i], distance: int = 1) -> void:
	bonus_moves[pos] = {"dirs": dirs.duplicate(), "distance": distance}

func clear_bonus_moves() -> void:
	bonus_moves.clear()

# Chamado uma vez por rodada completa: desconta 1 turno de cada casa
# bloqueada e libera as que chegaram a zero.
func tick_scorched_tiles() -> void:
	for pos in scorched_tiles.keys():
		scorched_tiles[pos] -= 1
		if scorched_tiles[pos] <= 0:
			scorched_tiles.erase(pos)
			ember_tiles.erase(pos)
			snow_tiles.erase(pos)   # Avalanche: o monte de neve derrete junto
	# Lei das Cinzas: toda chama some 1 turno mais cedo.
	var fire_decay: int = 2 if (rule_pipeline != null and rule_pipeline.has_rule("cinders")) else 1
	for pos in fire_tiles.keys():
		fire_tiles[pos] -= fire_decay
		if fire_tiles[pos] <= 0:
			fire_tiles.erase(pos)
	for pos in trap_tiles.keys():
		trap_tiles[pos]["turns"] -= 1
		if trap_tiles[pos]["turns"] <= 0:
			trap_tiles.erase(pos)
	for pos in lit_tiles.keys():
		lit_tiles[pos]["turns"] -= 1
		if lit_tiles[pos]["turns"] <= 0:
			lit_tiles.erase(pos)
	for pos in bridge_tiles.keys():
		bridge_tiles[pos]["turns"] -= 1
		if bridge_tiles[pos]["turns"] <= 0:
			bridge_tiles.erase(pos)

# Constrói uma ponte na casa clara `pos` para o time `team`.
func build_bridge(pos: Vector2i, team: int, vertical: bool, turns: int) -> void:
	bridge_tiles[pos] = {"team": team, "vertical": vertical, "turns": turns}

# Chamado ao fim do turno de `team`: desconta Silêncio (de quem jogou) e
# Contragolpe (de quem estava protegido contra quem jogou). Devolve eventos
# [{"type": "silence_end"|"counterstrike_end", "team"}].
func tick_team_card_effects(team: int) -> Array:
	var events: Array = []
	if silenced_turns.get(team, 0) > 0:
		silenced_turns[team] -= 1
		if silenced_turns[team] <= 0:
			silenced_turns.erase(team)
			events.append({"type": "silence_end", "team": team})
	for prot in counterstrike_turns.keys():
		if prot == team:
			continue
		counterstrike_turns[prot] -= 1
		if counterstrike_turns[prot] <= 0:
			counterstrike_turns.erase(prot)
			events.append({"type": "counterstrike_end", "team": prot})
	# Cristais de carta (Cristal Espelho) somem junto com o bloqueio da casa.
	for cpos in crystal_tiles.keys():
		if not scorched_tiles.has(cpos):
			crystal_tiles.erase(cpos)
	return events

# Chamado ao fim do turno de `team`: desconta os efeitos temporários DAS PEÇAS
# DELE (Emboscada, Herdeiro). Devolve eventos [{"type", "pos"}] pra a UI avisar.
func tick_piece_effects(team: int) -> Array:
	var events: Array = []
	for r in range(rows):
		for c in range(cols):
			var p: BoardPiece = grid[r][c]
			if p == EMPTY or p.owner_team != team:
				continue
			if p.rooted_turns > 0:
				p.rooted_turns -= 1
			if p.rooted_turns == 0:
				p.winded = false
				p.pinched = false
				p.stunned = false
				p.clocked = false
			if p.buoy_turns > 0:
				p.buoy_turns -= 1
			if p.bookmark_turns > 0:
				p.bookmark_turns -= 1
			if p.shield_turns > 0:
				p.shield_turns -= 1
			if p.temp_king_turns > 0:
				p.temp_king_turns -= 1
				if p.temp_king_turns == 0:
					p.is_king = false
					p.sd_exempt = false
					events.append({"type": "heir_expired", "pos": Vector2i(c, r)})
			# Congelar (carta): descongela depois dos turnos do dono.
			if p.freeze_turns > 0:
				p.freeze_turns -= 1
				if p.freeze_turns == 0 and p.frozen:
					p.frozen = false
					events.append({"type": "thaw", "pos": Vector2i(c, r)})
	return events

# Fileiras de cada lado na formação clássica. Tamanhos ímpares deixam sempre 3
# fileiras livres no meio (7x7 -> 2, 9x9 -> 3).
static func deploy_rows_for(total_rows: int) -> int:
	if total_rows % 2 == 1:
		@warning_ignore("integer_division")
		return maxi(1, (total_rows - 3) / 2)
	if total_rows <= 6:
		return 1
	elif total_rows <= 8:
		return 3
	elif total_rows <= 10:
		return 4
	return 5

func get_max_deployment_rows() -> int:
	return deploy_rows_for(rows)

# ---------------------------------------------------------------------
# Disposições iniciais (layouts). Cada uma descreve só o lado do INIMIGO (topo);
# o jogador é a rotação de 180° dela, então os dois lados sempre começam iguais.
# ---------------------------------------------------------------------
const LAYOUT_CLASSIC := "classic"
const LAYOUT_SKIRMISH := "skirmish"
const LAYOUT_FLANKS := "flanks"
const LAYOUT_PYRAMID := "pyramid"
const LAYOUT_SPARSE := "sparse"
const LAYOUT_ROYAL := "royal"
const LAYOUT_DOUBLE := "double"
const LAYOUT_IDS: Array[String] = [LAYOUT_CLASSIC, LAYOUT_SKIRMISH, LAYOUT_FLANKS, LAYOUT_PYRAMID, LAYOUT_SPARSE, LAYOUT_ROYAL, LAYOUT_DOUBLE]
const LAYOUT_MIN_PIECES: int = 4

static func layout_name(id: String) -> String:
	match id:
		LAYOUT_SKIRMISH: return "Escaramuça"
		LAYOUT_FLANKS: return "Flancos"
		LAYOUT_PYRAMID: return "Pirâmide"
		LAYOUT_SPARSE: return "Esparso"
		LAYOUT_ROYAL: return "Realeza"
		LAYOUT_DOUBLE: return "Duas Fileiras"
	return "Clássico"

static func layout_description(id: String) -> String:
	match id:
		LAYOUT_SKIRMISH: return "Cada lado começa com uma fileira a menos: mais espaço no meio."
		LAYOUT_FLANKS: return "As peças ficam só nas laterais; o centro começa vazio."
		LAYOUT_PYRAMID: return "Fundo cheio e frente estreita, em forma de pirâmide."
		LAYOUT_SPARSE: return "Metade das peças, espalhadas em xadrez."
		LAYOUT_ROYAL: return "Cada lado começa com uma Dama no fundo."
		LAYOUT_DOUBLE: return "Cada lado começa com duas fileiras de peças."
	return "Formação padrão."

# Casas do lado do inimigo: {"pieces": Array[Vector2i(col,row)], "kings": Array[Vector2i]}.
static func layout_cells(id: String, total_rows: int, total_cols: int) -> Dictionary:
	var d: int = deploy_rows_for(total_rows)
	var rows_used: int = d
	if id == LAYOUT_SKIRMISH and d >= 2:
		rows_used = d - 1
	# Duas Fileiras: só onde a clássica tem 1 fileira e ainda sobram 2 livres no meio.
	if id == LAYOUT_DOUBLE:
		rows_used = d + 1 if (d == 1 and total_rows >= 6) else 0
	var pieces: Array[Vector2i] = []
	var kings: Array[Vector2i] = []
	@warning_ignore("integer_division")
	var flank_w: int = maxi(2, total_cols / 4)
	for r in range(rows_used):
		for c in range(total_cols):
			if (r + c) % 2 != 1:
				continue
			match id:
				LAYOUT_FLANKS:
					if c >= flank_w and c < total_cols - flank_w:
						continue
				LAYOUT_PYRAMID:
					if c < r or c > total_cols - 1 - r:
						continue
				LAYOUT_SPARSE:
					@warning_ignore("integer_division")
					if (c / 2 + r) % 2 != 0:
						continue
			pieces.append(Vector2i(c, r))
	if id == LAYOUT_ROYAL and not pieces.is_empty():
		var back: Array[Vector2i] = []
		for v in pieces:
			if v.y == 0:
				back.append(v)
		if not back.is_empty():
			@warning_ignore("integer_division")
			kings.append(back[back.size() / 2])
	return {"pieces": pieces, "kings": kings}

# Disposições que servem para um tamanho (peças suficientes e diferentes da clássica).
static func layouts_for_size(total_rows: int, total_cols: int) -> Array[String]:
	var out: Array[String] = []
	var classic_n: int = layout_cells(LAYOUT_CLASSIC, total_rows, total_cols)["pieces"].size()
	for id in LAYOUT_IDS:
		if id == LAYOUT_CLASSIC:
			continue
		var n: int = layout_cells(id, total_rows, total_cols)["pieces"].size()
		# Precisa ter peças demais pra jogar e ser de fato diferente da clássica.
		if n < LAYOUT_MIN_PIECES:
			continue
		if id != LAYOUT_ROYAL and id != LAYOUT_DOUBLE and n >= classic_n:
			continue
		if id == LAYOUT_DOUBLE and n <= classic_n:
			continue
		out.append(id)
	return out

func setup_match(human_team: int, ai_team: int) -> void:
	clear_board()
	human_team_color = human_team
	ai_team_color = ai_team

	var cells: Dictionary = layout_cells(layout_id, rows, cols)
	for pos in cells["pieces"]:
		var is_royal: bool = cells["kings"].has(pos)
		var ai_piece := BoardPiece.new(ai_team, is_royal)
		var human_piece := BoardPiece.new(human_team, is_royal)
		if is_royal:
			# Dama inicial não ativa a Morte Súbita (igual à Guarda Real).
			ai_piece.sd_exempt = true
			human_piece.sd_exempt = true
		grid[pos.y][pos.x] = ai_piece
		# Lado do jogador = rotação de 180° (mantém a paridade das casas escuras).
		grid[rows - 1 - pos.y][cols - 1 - pos.x] = human_piece
	initial_piece_count = cells["pieces"].size()

func is_valid_pos(r: int, c: int) -> bool:
	return r >= 0 and r < rows and c >= 0 and c < cols

func is_center_tile(r: int, c: int) -> bool:
	@warning_ignore("integer_division")
	var mid_r = rows / 2
	@warning_ignore("integer_division")
	var mid_c = cols / 2
	# Tamanho ímpar: o meio exato é uma casa clara; o "centro" vira as 4 casas
	# escuras coladas nela (losango), simétrico para os dois lados.
	if rows % 2 == 1 and cols % 2 == 1:
		return absi(r - mid_r) + absi(c - mid_c) == 1
	return (r == mid_r or r == mid_r - 1) and (c == mid_c or c == mid_c - 1)

func get_all_valid_moves(team: int) -> Array:
	var moves: Array = []
	var captures: Array = []

	for r in range(rows):
		for c in range(cols):
			var piece: BoardPiece = grid[r][c]
			if piece != EMPTY and piece.owner_team == team:
				# get_piece_captures também devolve "saltos camarada" (Lei Salto
				# Camarada), que NÃO são capturas: não podem tornar a captura
				# obrigatória, valem como movimentos comuns.
				for m in get_piece_captures(r, c):
					# Capturar árvore é opcional: nunca torna a captura obrigatória.
					if m["is_capture"] and not m.get("optional", false):
						captures.append(m)
					else:
						moves.append(m)
				moves.append_array(get_piece_moves(r, c))

	var capture_mandatory = true
	if rule_pipeline != null:
		capture_mandatory = rule_pipeline.is_capture_mandatory(team, human_team_color)

	if capture_mandatory and not captures.is_empty():
		return captures

	return captures + moves

# Vaga-lume ao lado (nos 4 lados) = peça protegida contra captura.
func is_firefly_protected(pos: Vector2i) -> bool:
	# Facho do Farol: fora da coluna iluminada ninguém é capturado.
	if beacon_col >= 0 and pos.x != beacon_col:
		return true
	# Refúgio do Farol: na coluna acesa ninguém é capturado.
	if refuge_col >= 0 and pos.x == refuge_col:
		return true
	if firefly_tiles.is_empty() and lit_tiles.is_empty():
		return false
	var occupant: BoardPiece = grid[pos.y][pos.x] if is_valid_pos(pos.y, pos.x) else EMPTY
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if firefly_tiles.has(pos + d):
			return true
		if lit_tiles.has(pos + d) and occupant != EMPTY and occupant.owner_team == lit_tiles[pos + d]["team"]:
			return true
	return false

# Raízes Famintas: ao fim do turno de `team`, enraíza (HUNGRY_ROOTS_TURNS) as peças dele que
# capturaram. Devolve as casas enraizadas. Nunca deixa o time sem nenhuma jogada
# por causa disso (senão a captura final viraria derrota por bloqueio).
func apply_hungry_roots(team: int) -> Array:
	var rooted: Array = []
	if _capturers.is_empty():
		return rooted
	var mine: Array = _capturers.filter(func(p): return p.owner_team == team)
	_capturers = _capturers.filter(func(p): return p.owner_team != team)
	for r in range(rows):
		for c in range(cols):
			var p: BoardPiece = grid[r][c]
			if p != EMPTY and mine.has(p):
				p.rooted_turns = HUNGRY_ROOTS_TURNS
				rooted.append(Vector2i(c, r))
	if not rooted.is_empty() and get_all_valid_moves(team).is_empty():
		for pos in rooted:
			grid[pos.y][pos.x].rooted_turns = 0
		return []
	return rooted

func get_piece_captures(r: int, c: int) -> Array:
	var captures: Array = []
	var piece_obj: BoardPiece = grid[r][c]
	if piece_obj == EMPTY:
		return captures
	if piece_obj.chess_form != "":
		return chess_moves(r, c, true)

	if piece_obj.rooted_turns > 0 or piece_obj.frozen or piece_obj.anchored:
		return captures
	# Costa: peça comum nadando na maré não captura (a Dama nada; a Bóia também).
	if not piece_obj.is_king and piece_obj.buoy_turns <= 0 and tide_water.has(Vector2i(c, r)):
		return captures

	var is_king: bool = piece_obj.is_king
	var moves_up: bool = (piece_obj.owner_team == human_team_color)

	var capture_dirs: Array[Vector2i] = []
	var can_capture_backwards = is_king

	if rule_pipeline != null and rule_pipeline.can_capture_backwards(piece_obj, human_team_color):
		can_capture_backwards = true

	if can_capture_backwards:
		capture_dirs.append_array([Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)])
	else:
		if moves_up:
			capture_dirs.append_array([Vector2i(-1, -1), Vector2i(1, -1)])
		else:
			capture_dirs.append_array([Vector2i(-1, 1), Vector2i(1, 1)])

	if is_king:
		var lands_before: bool = rule_pipeline != null and rule_pipeline.king_lands_before_victim(piece_obj, human_team_color)
		# Dama voadora: captura uma peça inimiga a qualquer distância na
		# diagonal (desde que o caminho até ela esteja livre) e pode pousar
		# em qualquer casa vazia logo depois dela, não só na adjacente.
		for d in capture_dirs:
			var dist = 1
			while true:
				var cr = r + d.y * dist
				var cc = c + d.x * dist
				if not is_valid_pos(cr, cc) or scorched_tiles.has(Vector2i(cc, cr)):
					break
				var occupant: BoardPiece = grid[cr][cc]
				if occupant == EMPTY:
					dist += 1
					continue
				if occupant.owner_team == piece_obj.owner_team:
					break
				if occupant == _protected_piece and piece_obj.owner_team == _protected_attacker_team:
					break
				if not occupant.is_tree and is_firefly_protected(Vector2i(cc, cr)):
					break
				var captured_pos = Vector2i(cc, cr)
				var landing_dist = dist + 1
				# Ricochete: a primeira casa depois da vítima é um cristal -> a Dama
				# quica e segue pela diagonal espelhada a partir da vítima.
				var first_land := Vector2i(c + d.x * landing_dist, r + d.y * landing_dist)
				if crystal_tiles.has(first_land):
					var d2 := Vector2i(-d.x, d.y)
					var k2: int = 1
					while true:
						var bp: Vector2i = captured_pos + d2 * k2
						if not is_valid_pos(bp.y, bp.x) or scorched_tiles.has(bp) or grid[bp.y][bp.x] != EMPTY:
							break
						captures.append({"from": Vector2i(c, r), "to": bp, "is_capture": true, "captured": captured_pos,
							"optional": occupant.is_tree, "ricochet": first_land})
						k2 += 1
					break
				while true:
					var lr = r + d.y * landing_dist
					var lc = c + d.x * landing_dist
					if not is_valid_pos(lr, lc) or scorched_tiles.has(Vector2i(lc, lr)) or grid[lr][lc] != EMPTY:
						break
					captures.append({
						"from": Vector2i(c, r),
						"to": Vector2i(lc, lr),
						"is_capture": true,
						"captured": captured_pos,
						"optional": occupant.is_tree
					})
					landing_dist += 1
				# Lei do Peso: também pode pousar na casa logo ANTES da vítima
				# (precisa ter andado pelo menos 1 casa livre).
				if lands_before and dist >= 2:
					captures.append({
						"from": Vector2i(c, r),
						"to": Vector2i(c + d.x * (dist - 1), r + d.y * (dist - 1)),
						"is_capture": true,
						"captured": captured_pos,
						"optional": occupant.is_tree
					})
				break
		return captures

	var can_hop_allies: bool = (rule_pipeline != null and rule_pipeline.can_hop_allies(piece_obj, human_team_color))
	var has_power_center = rule_pipeline != null and rule_pipeline.has_rule("power_center")

	# Alcance de salto (1 = peça adjacente). Leis como Sangue e Fúria Vingativa
	# aumentam: o inimigo pode estar a até `reach` casas na diagonal, com o
	# caminho até ele livre, e a peça pousa na casa logo depois dele.
	var reach: int = 1
	if rule_pipeline != null:
		reach = max(1, rule_pipeline.filter_capture_reach(piece_obj, 1, human_team_color, self))

	for d in capture_dirs:
		for dist in range(1, reach + 1):
			var cap_r: int = r + d.y * dist
			var cap_c: int = c + d.x * dist
			var landing_r: int = r + d.y * (dist + 1)
			var landing_c: int = c + d.x * (dist + 1)

			if not is_valid_pos(cap_r, cap_c) or scorched_tiles.has(Vector2i(cap_c, cap_r)):
				break

			var target: BoardPiece = grid[cap_r][cap_c]
			if target == EMPTY:
				continue # casa livre: o alcance estendido continua pra frente

			# Primeira peça no caminho: ou é capturável aqui, ou bloqueia a linha.
			# Ricochete: se a casa do pouso é um cristal, a peça quica na vítima e
			# pousa na casa espelhada (mesma fileira do pouso, do outro lado).
			var mirror := Vector2i(-1, -1)
			if crystal_tiles.has(Vector2i(landing_c, landing_r)):
				var bounce := Vector2i(cap_c - d.x, cap_r + d.y)
				if not is_valid_pos(bounce.y, bounce.x) or grid[bounce.y][bounce.x] != EMPTY or scorched_tiles.has(bounce):
					break
				mirror = Vector2i(landing_c, landing_r)
				landing_c = bounce.x
				landing_r = bounce.y
			elif not is_valid_pos(landing_r, landing_c) or grid[landing_r][landing_c] != EMPTY or scorched_tiles.has(Vector2i(landing_c, landing_r)):
				break

			if target == _protected_piece and piece_obj.owner_team == _protected_attacker_team:
				break

			if target.owner_team != piece_obj.owner_team:
				# Vaga-lume ao lado: a peça não pode ser capturada (árvores não contam).
				if not target.is_tree and is_firefly_protected(Vector2i(cap_c, cap_r)):
					break
				# Validação RulePowerCenter: Alvo aliado no centro imune a peças inimigas comuns
				if has_power_center and target.owner_team == human_team_color and is_center_tile(cap_r, cap_c) and not is_king:
					break

				var cap_move := {
					"from": Vector2i(c, r),
					"to": Vector2i(landing_c, landing_r),
					"is_capture": true,
					"captured": Vector2i(cap_c, cap_r),
					"optional": target.is_tree
				}
				if mirror != Vector2i(-1, -1):
					cap_move["ricochet"] = mirror
				captures.append(cap_move)
			elif can_hop_allies and dist == 1 and mirror == Vector2i(-1, -1):
				captures.append({
					"from": Vector2i(c, r),
					"to": Vector2i(landing_c, landing_r),
					"is_capture": false,
					"captured": Vector2i(-1, -1)
				})
			break

	return captures

func get_piece_moves(r: int, c: int) -> Array:
	var moves: Array = []
	var piece_obj: BoardPiece = grid[r][c]
	if piece_obj == EMPTY:
		return moves
	if piece_obj.chess_form != "":
		return chess_moves(r, c, false)

	if piece_obj.rooted_turns > 0 or piece_obj.frozen or piece_obj.anchored:
		return moves

	var is_king: bool = piece_obj.is_king
	var moves_up: bool = (piece_obj.owner_team == human_team_color)

	var directions: Array[Vector2i] = []
	if is_king:
		directions.append_array([Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)])
	else:
		if moves_up:
			directions.append_array([Vector2i(-1, -1), Vector2i(1, -1)])
		else:
			directions.append_array([Vector2i(-1, 1), Vector2i(1, 1)])

	if rule_pipeline != null:
		var filtered = rule_pipeline.filter_move_directions(piece_obj, directions, human_team_color, self)
		directions = Array(filtered, TYPE_VECTOR2I, "", null)

	if is_king:
		# Dama voadora: anda quantas casas quiser em linha reta na diagonal,
		# parando na primeira casa ocupada (ou "queimada") no caminho.
		# Lei do Peso limita o alcance (max_range > 0).
		var max_range: int = 0
		if rule_pipeline != null:
			max_range = rule_pipeline.filter_king_range(piece_obj, human_team_color)
		for d in directions:
			var dist = 1
			while true:
				if max_range > 0 and dist > max_range:
					break
				var nr: int = r + (d.y * dist)
				var nc: int = c + (d.x * dist)
				if not is_valid_pos(nr, nc) or scorched_tiles.has(Vector2i(nc, nr)) or grid[nr][nc] != EMPTY:
					break
				moves.append({
					"from": Vector2i(c, r),
					"to": Vector2i(nc, nr),
					"is_capture": false,
					"captured": Vector2i(-1, -1)
				})
				dist += 1
		_append_vine_moves(r, c, piece_obj, directions, moves)
		_append_bridge_moves(r, c, piece_obj, directions, moves)
		return moves

	var step_dist: int = 1
	if rule_pipeline != null:
		step_dist = rule_pipeline.filter_step_distance(piece_obj, step_dist, human_team_color, self)

	# Alcance maior (Investida): todas as distâncias de 1 até step_dist, parando na
	# primeira casa ocupada/bloqueada do caminho (antes só a casa exata do alcance
	# entrava, e sem conferir se o caminho estava livre).
	for d in directions:
		for dist in range(1, step_dist + 1):
			var nr: int = r + (d.y * dist)
			var nc: int = c + (d.x * dist)
			if not is_valid_pos(nr, nc) or grid[nr][nc] != EMPTY or scorched_tiles.has(Vector2i(nc, nr)):
				break
			moves.append({
				"from": Vector2i(c, r),
				"to": Vector2i(nc, nr),
				"is_capture": false,
				"captured": Vector2i(-1, -1)
			})

	if night_boost_team != 0 and piece_obj.owner_team == night_boost_team:
		_append_double_steps(r, c, directions, moves)

	_append_bonus_moves(r, c, moves)
	_append_vine_moves(r, c, piece_obj, directions, moves)
	_append_bridge_moves(r, c, piece_obj, directions, moves)
	_append_retreat_hops(r, c, piece_obj, moves)
	_append_side_steps(r, c, piece_obj, moves)
	return moves

# Lei da Ponte de Recuo: peça comum recua UMA vez em linha reta, 2 casas para
# trás (por cima da casa clara, como numa ponte). Uma vez por peça.
func _append_retreat_hops(r: int, c: int, piece_obj: BoardPiece, moves: Array) -> void:
	if piece_obj.is_king or piece_obj.back_hop_used or rule_pipeline == null:
		return
	if not rule_pipeline.can_retreat_hop(piece_obj, human_team_color):
		return
	var back_dy: int = 1 if piece_obj.owner_team == human_team_color else -1
	var dest := Vector2i(c, r + back_dy * 2)
	if not is_valid_pos(dest.y, dest.x) or grid[dest.y][dest.x] != EMPTY or scorched_tiles.has(dest):
		return
	for m in moves:
		if m["to"] == dest:
			return
	moves.append({"from": Vector2i(c, r), "to": dest, "is_capture": false, "captured": Vector2i(-1, -1), "via_bridge": true, "retreat_hop": true})

# Lei do Desvio: peça comum anda UMA vez 2 casas para o lado, na mesma fileira
# (por cima da casa clara do meio). Uma vez por peça.
func _append_side_steps(r: int, c: int, piece_obj: BoardPiece, moves: Array) -> void:
	if piece_obj.is_king or piece_obj.side_step_used or rule_pipeline == null:
		return
	if not rule_pipeline.can_side_step(piece_obj, human_team_color):
		return
	for dx in [-2, 2]:
		var dest := Vector2i(c + dx, r)
		if not is_valid_pos(dest.y, dest.x) or grid[dest.y][dest.x] != EMPTY or scorched_tiles.has(dest):
			continue
		if moves.any(func(m): return m["to"] == dest):
			continue
		moves.append({"from": Vector2i(c, r), "to": dest, "is_capture": false, "captured": Vector2i(-1, -1), "side_step": true})

# Cipós: a peça ao lado de um cipó (casa clara) atravessa em linha reta até a casa
# escura do outro lado. Na horizontal vale sempre; na vertical, ir "para trás"
# só vale para quem pode andar para trás (Dama, ou uma Lei/efeito que dê a
# direção de recuo).
func _append_vine_moves(r: int, c: int, piece_obj: BoardPiece, dirs: Array, moves: Array) -> void:
	if vine_tiles.is_empty():
		return
	var forward_dy: int = -1 if piece_obj.owner_team == human_team_color else 1
	var can_go_back: bool = piece_obj.is_king
	if not can_go_back:
		for d in dirs:
			if d.y == -forward_dy:
				can_go_back = true
				break
	for od in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if not vine_tiles.has(Vector2i(c + od.x, r + od.y)):
			continue
		if od.y == -forward_dy and not can_go_back:
			continue
		var dest := Vector2i(c + od.x * 2, r + od.y * 2)
		if not is_valid_pos(dest.y, dest.x) or grid[dest.y][dest.x] != EMPTY or scorched_tiles.has(dest):
			continue
		var listed := false
		for m in moves:
			if m["to"] == dest:
				listed = true
				break
		if listed:
			continue
		moves.append({"from": Vector2i(c, r), "to": dest, "is_capture": false, "captured": Vector2i(-1, -1), "via_vine": true})

# Pontes (cartas): qualquer peça (dos dois lados) ao lado de uma ponte atravessa em linha reta,
# no eixo dela (vertical = cima/baixo, lateral = esquerda/direita), até a casa escura
# do outro lado, se estiver livre. Recuar numa ponte vertical segue a regra do cipó
# (só quem pode andar para trás).
func _append_bridge_moves(r: int, c: int, piece_obj: BoardPiece, dirs: Array, moves: Array) -> void:
	if bridge_tiles.is_empty():
		return
	var forward_dy: int = -1 if piece_obj.owner_team == human_team_color else 1
	var can_go_back: bool = piece_obj.is_king
	if not can_go_back:
		for d in dirs:
			if d.y == -forward_dy:
				can_go_back = true
				break
	for od in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var br = bridge_tiles.get(Vector2i(c + od.x, r + od.y))
		if br == null:
			continue
		if br["vertical"] != (od.x == 0):
			continue
		if od.y == -forward_dy and not can_go_back:
			continue
		var dest := Vector2i(c + od.x * 2, r + od.y * 2)
		if not is_valid_pos(dest.y, dest.x) or grid[dest.y][dest.x] != EMPTY or scorched_tiles.has(dest):
			continue
		var listed := false
		for m in moves:
			if m["to"] == dest:
				listed = true
				break
		if listed:
			continue
		moves.append({"from": Vector2i(c, r), "to": dest, "is_capture": false, "captured": Vector2i(-1, -1), "via_bridge": true})

# Passo duplo (Noite da Coruja): 2 casas na diagonal com as duas livres.
func _append_double_steps(r: int, c: int, dirs: Array[Vector2i], moves: Array) -> void:
	for d in dirs:
		var mid = Vector2i(c + d.x, r + d.y)
		var dest = Vector2i(c + d.x * 2, r + d.y * 2)
		if not is_valid_pos(dest.y, dest.x) or not is_valid_pos(mid.y, mid.x):
			continue
		if grid[mid.y][mid.x] != EMPTY or grid[dest.y][dest.x] != EMPTY:
			continue
		if scorched_tiles.has(mid) or scorched_tiles.has(dest):
			continue
		var listed = false
		for m in moves:
			if m["to"] == dest:
				listed = true
				break
		if listed:
			continue
		moves.append({"from": Vector2i(c, r), "to": dest, "is_capture": false, "captured": Vector2i(-1, -1)})

# Movimentos extras de cartas (ver grant_bonus_move). Só vale se todas as
# casas do caminho estiverem livres; ignora destinos que já existem na lista.
func _append_bonus_moves(r: int, c: int, moves: Array) -> void:
	var bonus = bonus_moves.get(Vector2i(c, r))
	if bonus == null:
		return

	var distance: int = bonus["distance"]
	for d in bonus["dirs"]:
		var path_clear = true
		for step in range(1, distance + 1):
			var pr: int = r + d.y * step
			var pc: int = c + d.x * step
			if not is_valid_pos(pr, pc) or grid[pr][pc] != EMPTY or scorched_tiles.has(Vector2i(pc, pr)):
				path_clear = false
				break
		if not path_clear:
			continue

		var dest = Vector2i(c + d.x * distance, r + d.y * distance)
		var already_listed = false
		for m in moves:
			if m["to"] == dest:
				already_listed = true
				break
		if already_listed:
			continue

		moves.append({
			"from": Vector2i(c, r),
			"to": dest,
			"is_capture": false,
			"captured": Vector2i(-1, -1)
		})

# --- Formas do outro tabuleiro (duelo contra "ele") ---------------------------------
# Durante a transição as peças andam como as formas que ele viu, em QUALQUER casa
# (clara ou escura). Capturar é pousar em cima da peça inimiga, não é obrigatório e não
# encadeia. captures_only: só as capturas; senão, só os movimentos sem captura.
const CHESS_ORTHO: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const CHESS_DIAG: Array[Vector2i] = [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const CHESS_KNIGHT: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(-2, 1), Vector2i(1, -2), Vector2i(2, -1), Vector2i(-1, -2), Vector2i(-2, -1)]

func chess_moves(r: int, c: int, captures_only: bool) -> Array:
	var out: Array = []
	var p: BoardPiece = grid[r][c]
	if p == EMPTY or p.chess_form == "":
		return out
	var from := Vector2i(c, r)
	var fwd: int = -1 if p.owner_team == human_team_color else 1
	match p.chess_form:
		"peao":
			if not captures_only:
				var f := from + Vector2i(0, fwd)
				if is_valid_pos(f.y, f.x) and grid[f.y][f.x] == EMPTY:
					out.append({"from": from, "to": f, "is_capture": false, "chess": true})
			else:
				for dx in [-1, 1]:
					_chess_try(from, from + Vector2i(dx, fwd), p, true, out)
		"cavalo":
			for d in CHESS_KNIGHT:
				_chess_try(from, from + d, p, captures_only, out)
		"rei":
			for d in CHESS_ORTHO + CHESS_DIAG:
				_chess_try(from, from + d, p, captures_only, out)
		_:
			var dirs: Array = []
			if p.chess_form == "torre" or p.chess_form == "rainha":
				dirs.append_array(CHESS_ORTHO)
			if p.chess_form == "bispo" or p.chess_form == "rainha":
				dirs.append_array(CHESS_DIAG)
			for d in dirs:
				var t: Vector2i = from + d
				while is_valid_pos(t.y, t.x):
					if grid[t.y][t.x] == EMPTY:
						if not captures_only:
							out.append({"from": from, "to": t, "is_capture": false, "chess": true})
					else:
						_chess_try(from, t, p, captures_only, out)
						break
					t += d
	return out

func _chess_try(from: Vector2i, t: Vector2i, p: BoardPiece, captures_only: bool, out: Array) -> void:
	if not is_valid_pos(t.y, t.x):
		return
	var q: BoardPiece = grid[t.y][t.x]
	if q == EMPTY:
		if not captures_only:
			out.append({"from": from, "to": t, "is_capture": false, "chess": true})
	elif captures_only and q.owner_team != p.owner_team and q.owner_team != NEUTRAL:
		# "optional": captura de forma nunca é obrigatória (como lá)
		out.append({"from": from, "to": t, "is_capture": true, "captured": t, "optional": true, "chess": true})

# Jogada de forma: tira a vítima da casa de destino e pousa (sem Leis: neste duelo não há).
func _make_chess_move(move_dict: Dictionary) -> bool:
	var from_pos: Vector2i = move_dict["from"]
	var to_pos: Vector2i = move_dict["to"]
	var piece: BoardPiece = grid[from_pos.y][from_pos.x]
	if move_dict.get("is_capture", false):
		var victim: BoardPiece = grid[to_pos.y][to_pos.x]
		if victim != EMPTY:
			grid[to_pos.y][to_pos.x] = EMPTY
			piece_destroyed.emit(to_pos, victim)
			if not is_simulation and rule_pipeline != null:
				_forget_piece(victim)
				rule_pipeline.emit_event(&"piece_captured", {"attacker": piece, "victim": victim, "attacker_pos": to_pos, "attacker_from": from_pos, "victim_pos": to_pos}, self)
				rule_pipeline.emit_event(&"piece_lost", {"piece": victim, "pos": to_pos}, self)
	grid[from_pos.y][from_pos.x] = EMPTY
	grid[to_pos.y][to_pos.x] = piece
	if not is_simulation:
		last_moved_piece = piece
	return true

func make_move(move_dict: Dictionary) -> bool:
	if move_dict.get("chess", false):
		return _make_chess_move(move_dict)
	var from_pos: Vector2i = move_dict["from"]
	var to_pos: Vector2i = move_dict["to"]
	var is_cap: bool = move_dict.get("is_capture", false)

	# Bônus de cartas (Avanço Heroico/Recuar) valem até ESSA peça se mover; se
	# outra peça jogar antes (passo do Segundo Movimento), o bônus continua.
	# O resto é limpo no fim do turno (DuelTurnController._conclude_turn).
	bonus_moves.erase(from_pos)
	last_capture_prevented = false

	var piece: BoardPiece = grid[from_pos.y][from_pos.x]
	grid[from_pos.y][from_pos.x] = EMPTY
	grid[to_pos.y][to_pos.x] = piece
	if not is_simulation:
		last_moved_piece = piece
	if move_dict.get("retreat_hop", false):
		piece.back_hop_used = true
	if move_dict.get("side_step", false):
		piece.side_step_used = true

	if _protected_piece != null and piece.owner_team != _protected_attacker_team:
		_protected_piece = null

	# Em simulação nenhuma Lei é consultada nem notificada (ver is_simulation).
	var pipeline: RulePipeline = null if is_simulation else rule_pipeline

	if is_cap:
		var cap_pos: Vector2i = move_dict["captured"]
		var cap_piece: BoardPiece = grid[cap_pos.y][cap_pos.x]

		# Lei Escudo (ou qualquer Lei com try_prevent_capture): a peça sobrevive
		# e o salto acontece mesmo assim — o atacante pousa, a vítima fica.
		if cap_piece.is_tree:
			# Árvore: cai sem Leis, sem eventos de captura e sem ouro.
			grid[cap_pos.y][cap_pos.x] = EMPTY
			piece_destroyed.emit(cap_pos, cap_piece)
			if cap_piece.is_sarcophagus and not is_simulation and (mummy_team != 0 or cap_piece.mummy_owner != 0):
				released_mummies.append(cap_pos)
				if cap_piece.mummy_owner != 0:
					released_mummy_owner[cap_pos] = cap_piece.mummy_owner
			if cap_piece.is_cactus:
				# Espinhos: quem derruba o cacto morre no pouso (mesmo caminho da
				# Terra Queimada: a peça some e o movimento não segue para promoção).
				grid[to_pos.y][to_pos.x] = EMPTY
				piece_destroyed.emit(to_pos, piece)
				return false
		elif pipeline != null and pipeline.try_prevent_capture(cap_piece, human_team_color, self):
			last_capture_prevented = true
			_protected_piece = cap_piece
			_protected_attacker_team = piece.owner_team
			capture_prevented.emit(cap_pos, cap_piece)
		elif cap_piece == last_chance_piece:
			# Última Chance (moeda já girada pelo controlador): a Dama fica.
			last_chance_piece = null
			last_capture_prevented = true
			_protected_piece = cap_piece
			_protected_attacker_team = piece.owner_team
		else:
			grid[cap_pos.y][cap_pos.x] = EMPTY
			piece_destroyed.emit(cap_pos, cap_piece)
			# Estopim: a peça marcada explode em chamas (ela e as 4 diagonais).
			if cap_piece.fuse:
				var fuse_by_player: bool = cap_piece.owner_team == human_team_color
				ignite(cap_pos, 2, fuse_by_player)
				for d in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
					var fp: Vector2i = cap_pos + d
					if is_valid_pos(fp.y, fp.x):
						ignite(fp, 2, fuse_by_player)
			if not is_simulation and hungry_roots_team != 0 and piece.owner_team == hungry_roots_team and not _capturers.has(piece):
				_capturers.append(piece)

			if pipeline != null:
				# Dispara evento de captura
				pipeline.emit_event(&"piece_captured", {
					"attacker": piece,
					"victim": cap_piece,
					"attacker_pos": to_pos,
					"attacker_from": from_pos,
					"victim_pos": cap_pos
				}, self)
				# Dispara evento de peça perdida
				_forget_piece(cap_piece)
				pipeline.emit_event(&"piece_lost", {
					"piece": cap_piece,
					"pos": cap_pos
				}, self)
			# Cordada (chefe do Cume): a parceira amarrada à vítima é puxada para a casa dela.
			if not is_simulation and not rope_pairs.is_empty():
				_rope_pull(cap_piece, cap_pos)
			# Contragolpe: a vítima estava protegida -> quem capturou morre no pouso
			# (vale também em simulação, para a IA evitar a armadilha).
			if counterstrike_turns.get(cap_piece.owner_team, 0) > 0 and piece.owner_team != cap_piece.owner_team:
				grid[to_pos.y][to_pos.x] = EMPTY
				piece_destroyed.emit(to_pos, piece)
				if not is_simulation:
					counterstrike_hit.emit(to_pos, piece)
				_forget_piece(piece)
				if pipeline != null:
					pipeline.emit_event(&"piece_lost", {"piece": piece, "pos": to_pos}, self)
				return false
	else:
		if pipeline != null:
			pipeline.emit_event(&"step_moved", {
				"piece": piece,
				"from": from_pos,
				"to": to_pos
			}, self)
		# Gelo Escorregadio: parou no gelo -> escorrega mais uma casa (vale na simulação: a IA enxerga).
		var slide_to: Vector2i = ice_slide_dest(from_pos, to_pos)
		if slide_to.x >= 0:
			grid[to_pos.y][to_pos.x] = EMPTY
			grid[slide_to.y][slide_to.x] = piece
			if not is_simulation:
				mine_events.append({"type": "slide", "from": to_pos, "to": slide_to, "piece": piece})
			to_pos = slide_to
		# Trilhos: parou na ponta de um trilho -> a vagoneta leva até a outra ponta.
		var rail_dest: Dictionary = rail_ride_from(to_pos)
		if not rail_dest.is_empty():
			grid[to_pos.y][to_pos.x] = EMPTY
			grid[rail_dest["to"].y][rail_dest["to"].x] = piece
			if not is_simulation:
				mine_events.append({"type": "rail", "from": to_pos, "to": rail_dest["to"], "cells": rail_dest["cells"], "piece": piece})
			to_pos = rail_dest["to"]

	# Terra Queimada: quem POUSA numa casa em chamas é destruído.
	if fire_tiles.has(to_pos):
		if pipeline != null:
			pipeline.emit_event(&"landed_on_fire", {"piece": piece, "pos": to_pos}, self)
		grid[to_pos.y][to_pos.x] = EMPTY
		piece_destroyed.emit(to_pos, piece)
		return false

	# Mão Sombria: peça do time adversário que pousa fica presa e perde a próxima jogada.
	if trap_tiles.has(to_pos) and grid[to_pos.y][to_pos.x] == piece and int(trap_tiles[to_pos]["team"]) != piece.owner_team:
		trap_tiles.erase(to_pos)
		piece.rooted_turns = HUNGRY_ROOTS_TURNS
		if not is_simulation and get_all_valid_moves(piece.owner_team).is_empty():
			piece.rooted_turns = 0
		else:
			trap_sprung.emit(to_pos)

	# Areia Movediça: quem POUSA nela fica preso e perde a próxima jogada (nunca
	# deixa o time sem nenhuma jogada, como as Raízes Famintas).
	if quicksand_tiles.has(to_pos) and grid[to_pos.y][to_pos.x] == piece:
		piece.rooted_turns = HUNGRY_ROOTS_TURNS
		if not is_simulation and get_all_valid_moves(piece.owner_team).is_empty():
			piece.rooted_turns = 0

	# Garimpo: pousou numa pepita -> coleta. A 3ª coroa (quem coletou, ou a peça
	# comum mais adiantada do time, se quem coletou já é Dama).
	var nugget_crowned: bool = false
	if nugget_tiles.has(to_pos) and grid[to_pos.y][to_pos.x] == piece and piece.owner_team != NEUTRAL:
		nugget_tiles.erase(to_pos)
		var n: int = int(nugget_counts.get(piece.owner_team, 0)) + 1
		var crown_pos := Vector2i(-1, -1)
		if n >= NUGGETS_FOR_CROWN:
			if not piece.is_king:
				piece.is_king = true
				nugget_crowned = true
				crown_pos = to_pos
			else:
				crown_pos = _crown_most_advanced(piece.owner_team)
			if pipeline != null and crown_pos != Vector2i(-1, -1):
				_note_king(grid[crown_pos.y][crown_pos.x])
				pipeline.emit_event(&"on_promotion", {"piece": grid[crown_pos.y][crown_pos.x], "pos": crown_pos}, self)
		nugget_counts[piece.owner_team] = 0 if n >= NUGGETS_FOR_CROWN else n
		if not is_simulation:
			mine_events.append({"type": "nugget", "pos": to_pos, "team": piece.owner_team, "count": n, "crown": crown_pos})

	# Herdeiro que chega ao fim do tabuleiro vira Dama de verdade.
	if piece.is_king and piece.temp_king_turns > 0:
		var end_row = 0 if piece.owner_team == human_team_color else rows - 1
		if to_pos.y == end_row:
			piece.temp_king_turns = 0
			piece.sd_exempt = false   # agora é Dama de verdade: passa a contar

	var promoted = false
	if not piece.is_king:
		var target_promotion_row = 0 if (piece.owner_team == human_team_color) else (rows - 1)
		var reached_end = (to_pos.y == target_promotion_row)
		var custom_promo = false

		if pipeline != null:
			custom_promo = pipeline.should_promote_to_king(piece, to_pos, human_team_color, self)

		if reached_end or custom_promo:
			piece.is_king = true
			promoted = true
			if crown_price_team != 0 and piece.owner_team == crown_price_team:
				_pay_crown_price(piece, to_pos)
			_note_king(piece)
			if pipeline != null:
				pipeline.emit_event(&"on_promotion", {
					"piece": piece,
					"pos": to_pos
				}, self)

	if thin_ice:
		_thin_ice_leave(move_dict["from"])
	return promoted or nugget_crowned

# Preço da Coroa: a peça COMUM mais atrasada do time (a mais longe da fileira onde
# ele coroa; empate = a mais perto do meio) — é ela que derrete quando o time coroa.
func crown_price_victim(team: int, exclude: BoardPiece = null) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_k: float = -INF
	var promo_row: int = 0 if team == human_team_color else rows - 1
	for r in range(rows):
		for c in range(cols):
			var p: BoardPiece = grid[r][c]
			if p == EMPTY or p == exclude or p.is_tree or p.is_king or p.owner_team != team:
				continue
			var k: float = float(absi(r - promo_row)) * 100.0 - absf(float(c) - float(cols - 1) * 0.5)
			if k > best_k:
				best_k = k
				best = Vector2i(c, r)
	return best

func _pay_crown_price(crowned: BoardPiece, at: Vector2i) -> void:
	var v: Vector2i = crown_price_victim(crowned.owner_team, crowned)
	if v.x < 0:
		return   # só sobrou Dama: a coroa sai de graça
	var victim: BoardPiece = grid[v.y][v.x]
	grid[v.y][v.x] = EMPTY
	if not is_simulation:
		mine_events.append({"type": "crown_price", "pos": v, "piece": victim, "crown": at})

# Gelo Fino: quantas casas podem afundar no duelo (o tabuleiro nunca vira só água).
func thin_ice_hole_cap() -> int:
	return maxi(3, int(float((rows - 2) * cols) * 0.5 * 0.3))

# Uma peça acabou de sair de `pos`.
func _thin_ice_leave(pos: Vector2i) -> void:
	if pos.y < 1 or pos.y > rows - 2 or grid[pos.y][pos.x] != EMPTY:
		return   # as fileiras das pontas são margem firme
	if scorched_tiles.has(pos) or fire_tiles.has(pos):
		return
	if not cracked_tiles.has(pos):
		cracked_tiles[pos] = true
		if not is_simulation:
			mine_events.append({"type": "ice_crack", "pos": pos})
		return
	if water_tiles.size() >= thin_ice_hole_cap():
		return
	water_tiles[pos] = true
	scorched_tiles[pos] = WATER_ROUNDS
	if not is_simulation:
		# nunca deixa um lado sem jogada por causa de um buraco
		if get_all_valid_moves(WHITE).is_empty() or get_all_valid_moves(BLACK).is_empty():
			water_tiles.erase(pos)
			scorched_tiles.erase(pos)
			return
		mine_events.append({"type": "ice_break", "pos": pos})

# Gelo Escorregadio: peça que foi de `from` para `to` (movimento simples) e parou
# no gelo escorrega mais uma casa na mesma direção, se a casa estiver livre e não
# for a fileira de coroação de uma peça comum. Devolve a casa final ou (-1, -1).
func ice_slide_dest(from_pos: Vector2i, to_pos: Vector2i) -> Vector2i:
	if not ice_tiles.has(to_pos):
		return Vector2i(-1, -1)
	var d := Vector2i(signi(to_pos.x - from_pos.x), signi(to_pos.y - from_pos.y))
	if d.x == 0 or d.y == 0:
		return Vector2i(-1, -1)
	var nxt: Vector2i = to_pos + d
	if not is_valid_pos(nxt.y, nxt.x) or grid[nxt.y][nxt.x] != EMPTY or scorched_tiles.has(nxt) or fire_tiles.has(nxt):
		return Vector2i(-1, -1)
	var p: BoardPiece = grid[to_pos.y][to_pos.x]
	if p != EMPTY and not p.is_king:
		var promo: int = 0 if p.owner_team == human_team_color else rows - 1
		if nxt.y == promo:
			return Vector2i(-1, -1)
	return nxt

func find_piece(p: BoardPiece) -> Vector2i:
	for r in range(rows):
		for c in range(cols):
			if grid[r][c] == p:
				return Vector2i(c, r)
	return Vector2i(-1, -1)

# Cordada: a vítima tinha parceira amarrada e a corda está esticada o bastante?
# A parceira é puxada para a casa onde a vítima estava (que acabou de vagar).
func _rope_pull(victim: BoardPiece, at: Vector2i) -> void:
	for i in range(rope_pairs.size()):
		var pair: Array = rope_pairs[i]
		if not pair.has(victim):
			continue
		rope_pairs.remove_at(i)
		var partner: BoardPiece = pair[1] if pair[0] == victim else pair[0]
		var ppos: Vector2i = find_piece(partner)
		if ppos.x < 0 or grid[at.y][at.x] != EMPTY:
			return
		if maxi(absi(ppos.x - at.x), absi(ppos.y - at.y)) > ROPE_REACH:
			return
		grid[ppos.y][ppos.x] = EMPTY
		grid[at.y][at.x] = partner
		mine_events.append({"type": "rope", "from": ppos, "to": at, "piece": partner})
		crown_if_reached_end(at)
		return

# Trilhos: se `pos` é a ponta de um trilho e a outra ponta está livre, devolve
# {"to": outra ponta, "cells": casas do trilho de pos até lá}; senão {}.
func rail_ride_from(pos: Vector2i) -> Dictionary:
	for line in rail_lines:
		var cells: Array = line["cells"]
		var dest := Vector2i(-1, -1)
		var path: Array = []
		if pos == line["a"]:
			dest = line["b"]
			path = cells.duplicate()
		elif pos == line["b"]:
			dest = line["a"]
			path = cells.duplicate()
			path.reverse()
		else:
			continue
		if grid[dest.y][dest.x] == EMPTY and not scorched_tiles.has(dest):
			return {"to": dest, "cells": path}
	return {}

# Garimpo: coroa a peça comum mais adiantada do time (a mais perto da coroação).
func _crown_most_advanced(team: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d: int = 999
	for r in range(rows):
		for c in range(cols):
			var p: BoardPiece = grid[r][c]
			if p == EMPTY or p.owner_team != team or p.is_king or p.is_tree:
				continue
			var d: int = r if team == human_team_color else rows - 1 - r
			if d < best_d:
				best_d = d
				best = Vector2i(c, r)
	if best != Vector2i(-1, -1):
		grid[best.y][best.x].is_king = true
	return best

func count_pieces(team: int, kings_only: bool = false) -> int:
	var count = 0
	for r in range(rows):
		for c in range(cols):
			var p: BoardPiece = grid[r][c]
			if p != EMPTY and p.owner_team == team:
				if not kings_only or p.is_king:
					count += 1
	return count

func evaluate_for_team(team: int) -> int:
	var score = 0
	var enemy_team = BLACK if team == WHITE else WHITE

	for r in range(rows):
		for c in range(cols):
			var p: BoardPiece = grid[r][c]
			if p != EMPTY:
				var val = 50 if p.is_king else 10
				if p.owner_team == team:
					score += val
				elif p.owner_team == enemy_team:
					score -= val

	return score

func clone() -> Board:
	var new_b = Board.new(rows, cols)
	new_b.human_team_color = human_team_color
	new_b.layout_id = layout_id
	new_b.initial_piece_count = initial_piece_count
	new_b.ai_team_color = ai_team_color
	new_b.rule_pipeline = rule_pipeline
	new_b.is_simulation = true
	new_b.scorched_tiles = scorched_tiles.duplicate()
	new_b.fire_tiles = fire_tiles.duplicate()
	new_b.bonus_moves = bonus_moves.duplicate(true)
	new_b.night_boost_team = night_boost_team
	new_b.vine_tiles = vine_tiles.duplicate()
	new_b.bridge_tiles = bridge_tiles.duplicate(true)
	new_b.firefly_tiles = firefly_tiles.duplicate()
	new_b.sand_tiles = sand_tiles.duplicate()
	new_b.sun_tiles = sun_tiles.duplicate()
	new_b.quicksand_tiles = quicksand_tiles.duplicate()
	new_b.lit_tiles = lit_tiles.duplicate(true)
	new_b.crystal_tiles = crystal_tiles.duplicate()
	new_b.counterstrike_turns = counterstrike_turns.duplicate()
	new_b.ice_tiles = ice_tiles.duplicate()
	new_b.thin_ice = thin_ice
	new_b.cracked_tiles = cracked_tiles.duplicate()
	new_b.water_tiles = water_tiles.duplicate()
	new_b.ember_tiles = ember_tiles.duplicate()
	new_b.lava_tiles = lava_tiles.duplicate()
	new_b.tide_water = tide_water.duplicate()
	new_b.beacon_col = beacon_col
	new_b.refuge_col = refuge_col
	new_b.silenced_turns = silenced_turns.duplicate()
	new_b.rail_lines = rail_lines
	new_b.nugget_tiles = nugget_tiles.duplicate()
	new_b.nugget_counts = nugget_counts.duplicate()
	new_b.anvil_tiles = anvil_tiles.duplicate()
	new_b.flow_tiles = flow_tiles.duplicate()
	new_b.crust_tiles = crust_tiles.duplicate()
	new_b.crown_price_team = crown_price_team

	for r in range(rows):
		for c in range(cols):
			var p: BoardPiece = grid[r][c]
			if p != EMPTY:
				new_b.grid[r][c] = p.clone()

	return new_b

# Uma Lei agiu: avisa a HUD dizendo de quem ela é (pela abrangência), para
# brilhar só no quadro do dono quando os dois lados têm a mesma Lei.
func fire_rule(rule) -> void:
	if rule == null:
		return
	match rule.scope:
		RuleCard.Scope.PLAYER_ONLY:
			rule_fired_for_team.emit(rule.id, human_team_color)
		RuleCard.Scope.AI_ONLY:
			rule_fired_for_team.emit(rule.id, ai_team_color)
		_:
			rule_fired.emit(rule.id)

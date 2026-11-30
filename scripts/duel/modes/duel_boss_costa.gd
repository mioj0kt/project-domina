class_name DuelBossCosta
extends DuelBoss

# Chefe da Costa do Farol (O Velho Faroleiro): cada run sorteia UMA destas leis
# (RunManager.get_costa_boss_law_id). A maré do bioma (TideMod, pendurada no
# DuelBase) continua valendo no duelo do chefe. O topo do tabuleiro (fileira 0) é
# o lado do chefe.
#
#  - Maré Viva: a maré sobe até 3 colunas e a correnteza puxa depois de 1 jogada
#    na água (TideMod em modo forte, via _strong_tide).
#  - Facho do Farol: o farol ilumina UMA coluna por rodada (Board.beacon_col) e só
#    peças nessa coluna podem ser capturadas (dos dois lados). A próxima coluna
#    aparece marcada. O facho varre o tabuleiro indo e voltando.
#  - Âncora: a cada ANCHOR_INTERVAL jogadas, uma âncora cai numa peça sua (de
#    preferência comum e sem aliada encostada): ela fica presa (não anda nem
#    captura) até uma peça aliada parar colada nela na diagonal. Até 2 de uma vez.
#  - Caranguejos: 3 caranguejos neutros andam DE LADO (2 casas, mesma cor) a cada
#    rodada, bloqueando as casas; o que parar colado na diagonal numa peça comum
#    sua belisca: ela perde a próxima jogada.

const LAW_SPRING_TIDE := "spring_tide"
const LAW_BEACON := "beacon"
const LAW_ANCHOR := "anchor"
const LAW_CRABS := "crabs"
const COSTA_LAWS: Array = [LAW_SPRING_TIDE, LAW_BEACON, LAW_ANCHOR, LAW_CRABS]

const BEACON_INTERVAL_PLIES := 2
const ANCHOR_INTERVAL_PLIES := 6
const ANCHOR_FIRST_PLY := 3
const ANCHOR_MAX := 2
const CRAB_COUNT := 3
const CRAB_INTERVAL_PLIES := 2

var mover_team: int = 0
var _ply: int = 0
# Facho
var beacon_next: int = -1
var _beacon_dir: int = 1
# Caranguejos: instance_id -> direção (+1 direita / -1 esquerda)
var crab_dirs: Dictionary = {}
# Última jogada dos caranguejos ([[de, para], ...]) para a animação
var crab_moves: Array = []

func _init() -> void:
	law_id = LAW_BEACON
	if RunManager != null:
		law_id = RunManager.get_costa_boss_law_id(COSTA_LAWS)

func _strong_tide() -> bool:
	return law_id == LAW_SPRING_TIDE

func setup(p_board: Board, p_human_team: int, p_ai_team: int, p_sudden_death_mgr: SuddenDeathManager) -> void:
	super.setup(p_board, p_human_team, p_ai_team, p_sudden_death_mgr)
	_ply = 0
	beacon_next = -1
	_beacon_dir = 1
	crab_dirs = {}
	crab_moves = []

func apply_board_modifiers() -> void:
	board.night_boost_team = 0
	board.beacon_col = -1
	match law_id:
		LAW_BEACON:
			_beacon_dir = 1 if randf() < 0.5 else -1
			board.beacon_col = int(board.cols / 2.0) - (1 if _beacon_dir > 0 else 0)
			beacon_next = _next_beacon_col(board.beacon_col)
		LAW_CRABS:
			_place_crabs()

func get_enemy_fixed_rules() -> Array[RuleCard]:
	var rules: Array[RuleCard] = []
	match law_id:
		LAW_SPRING_TIDE:
			rules.append(RuleSpringTide.new())
		LAW_ANCHOR:
			rules.append(RuleAnchor.new())
		LAW_CRABS:
			rules.append(RuleCrabs.new())
		_:
			rules.append(RuleBeacon.new())
	return rules

func advance_turn() -> Array:
	var events: Array = []
	_ply += 1
	match law_id:
		LAW_BEACON:
			if _ply % BEACON_INTERVAL_PLIES == 0:
				board.beacon_col = beacon_next
				beacon_next = _next_beacon_col(board.beacon_col)
				events.append({"type": "beacon", "col": board.beacon_col})
		LAW_ANCHOR:
			events.append_array(_tick_anchors())
		LAW_CRABS:
			# só no fim do turno do chefe: o beliscão vale para a PRÓXIMA jogada sua
			if mover_team == ai_team:
				events.append_array(_tick_crabs())
	return events

func get_status_text() -> String:
	if board == null:
		return ""
	match law_id:
		LAW_BEACON:
			if board.beacon_col >= 0:
				return "FAROL: SÓ A COLUNA ILUMINADA PODE SER CAPTURADA"
		LAW_ANCHOR:
			return "ÂNCORA EM %d RODADA(S)" % _rounds_to_anchor()
	return tide.get_status_text() if tide != null else ""

func _rounds_to_anchor() -> int:
	var next: int = ANCHOR_FIRST_PLY
	while next <= _ply:
		next += ANCHOR_INTERVAL_PLIES
	return maxi(1, int(ceil((next - _ply) / 2.0)))

# --- Ajudantes ------------------------------------------------------------

func _is_real_piece(p: BoardPiece) -> bool:
	return p != Board.EMPTY and not p.is_tree and p.owner_team != Board.NEUTRAL

func _both_can_move() -> bool:
	return not board.get_all_valid_moves(human_team).is_empty() and not board.get_all_valid_moves(ai_team).is_empty()

func _has_ally_touching(pos: Vector2i, team: int, except: BoardPiece = null) -> bool:
	for d in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var q: Vector2i = pos + d
		if board.is_valid_pos(q.y, q.x):
			var p: BoardPiece = board.grid[q.y][q.x]
			if _is_real_piece(p) and p.owner_team == team and p != except:
				return true
	return false

# --- Facho do Farol ---------------------------------------------------------

func _next_beacon_col(cur: int) -> int:
	var nxt: int = cur + _beacon_dir
	if nxt < 0 or nxt >= board.cols:
		_beacon_dir = -_beacon_dir
		nxt = cur + _beacon_dir
	return clampi(nxt, 0, board.cols - 1)

# --- Âncora -----------------------------------------------------------------

func anchored_positions() -> Array:
	var out: Array = []
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if _is_real_piece(p) and p.anchored:
				out.append(Vector2i(c, r))
	return out

func _tick_anchors() -> Array:
	var events: Array = []
	# soltura: uma aliada parada colada na diagonal iça a âncora
	for pos in anchored_positions():
		var p: BoardPiece = board.grid[pos.y][pos.x]
		if _has_ally_touching(pos, p.owner_team, p):
			p.anchored = false
			events.append({"type": "anchor_free", "pos": pos})
	if _ply < ANCHOR_FIRST_PLY or (_ply - ANCHOR_FIRST_PLY) % ANCHOR_INTERVAL_PLIES != 0:
		return events
	if anchored_positions().size() >= ANCHOR_MAX:
		return events
	var best := Vector2i(-1, -1)
	var best_score: float = -999.0
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if not _is_real_piece(p) or p.owner_team != human_team or p.anchored:
				continue
			var pos := Vector2i(c, r)
			var score: float = randf() * 1.5
			if not _has_ally_touching(pos, human_team):
				score += 3.0
			if p.is_king:
				score += 1.0
			# mais adiantada = mais perigosa para o chefe
			score += float(board.rows - 1 - r) * 0.3
			if score > best_score:
				best_score = score
				best = pos
	if best.x < 0:
		return events
	var target: BoardPiece = board.grid[best.y][best.x]
	target.anchored = true
	if board.get_all_valid_moves(human_team).is_empty():
		target.anchored = false   # nunca trava o jogador
		return events
	events.append({"type": "anchor", "pos": best})
	return events

# --- Caranguejos ------------------------------------------------------------

func crab_positions() -> Array:
	var out: Array = []
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and p.is_crab:
				out.append(Vector2i(c, r))
	return out

func _place_crabs() -> void:
	var cand: Array = []
	var mid: int = int(board.rows / 2.0)
	for r in range(mid - 1, mid + 1):
		for c in range(board.cols):
			if (r + c) % 2 == 1 and board.grid[r][c] == Board.EMPTY:
				cand.append(Vector2i(c, r))
	cand.shuffle()
	var placed: Array = []
	for pos in cand:
		if placed.size() >= CRAB_COUNT:
			break
		if placed.any(func(q): return absi(q.x - pos.x) < 2 and q.y == pos.y):
			continue
		var crab := BoardPiece.make_crab()
		board.grid[pos.y][pos.x] = crab
		crab_dirs[crab.get_instance_id()] = 1 if randf() < 0.5 else -1
		placed.append(pos)

func _crab_free(pos: Vector2i) -> bool:
	return board.is_valid_pos(pos.y, pos.x) and board.grid[pos.y][pos.x] == Board.EMPTY \
		and not board.scorched_tiles.has(pos) and not board.fire_tiles.has(pos)

func _tick_crabs() -> Array:
	var events: Array = []
	crab_moves = []
	for pos in crab_positions():
		var crab: BoardPiece = board.grid[pos.y][pos.x]
		var id: int = crab.get_instance_id()
		var dir: int = int(crab_dirs.get(id, 1))
		var to := Vector2i(pos.x + 2 * dir, pos.y)
		if not _crab_free(to):
			dir = -dir
			to = Vector2i(pos.x + 2 * dir, pos.y)
		crab_dirs[id] = dir
		if not _crab_free(to):
			continue
		board.grid[pos.y][pos.x] = Board.EMPTY
		board.grid[to.y][to.x] = crab
		if not _both_can_move():
			board.grid[to.y][to.x] = Board.EMPTY
			board.grid[pos.y][pos.x] = crab
			continue
		crab_moves.append([pos, to])
	if not crab_moves.is_empty():
		events.append({"type": "crabs", "moves": crab_moves.duplicate()})
	# beliscão: no máximo uma peça comum do jogador por caranguejo
	for cpos in crab_positions():
		for d in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var q: Vector2i = cpos + d
			if not board.is_valid_pos(q.y, q.x):
				continue
			var p: BoardPiece = board.grid[q.y][q.x]
			if _is_real_piece(p) and p.owner_team == human_team and not p.is_king and p.rooted_turns <= 0:
				p.rooted_turns = 1
				p.pinched = true
				if board.get_all_valid_moves(human_team).is_empty():
					p.rooted_turns = 0
					p.pinched = false
					continue
				events.append({"type": "crab_pinch", "pos": q, "crab": cpos})
				break
	return events

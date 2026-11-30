class_name GearMod
extends RefCounted

# Arquivo das Horas: o MECANISMO. Fica pendurado no DuelBase (`gears`) em todo duelo
# comum e forte do Arquivo, e vale para os dois lados:
#
#  - ENGRENAGEM: um bloco 2x2 do tabuleiro fica marcado; algumas jogadas depois ele
#    dá MEIA-VOLTA e as peças das suas duas casas escuras trocam de lugar (a meia
#    volta mantém cada peça numa casa escura). Quem parar na fileira de coroação
#    vira Dama. Depois marca outro bloco. Nunca deixa um lado sem jogada.
#  - ESTANTES: duas estantes com rodinhas (obstáculos, BoardPiece.is_shelf) deslizam
#    2 casas pela coluna a cada ESTANTE_INTERVAL jogadas, indo e voltando; se o
#    caminho estiver ocupado, esperam e depois trocam de sentido.
#  - AMPULHETA (Board.hourglass_tiles): a primeira peça que pousa nela vira a
#    ampulheta: a Morte Súbita fica congelada por 2 rodadas (uma vez por duelo).

const GEAR_INTERVAL_PLIES: int = 7
const SHELF_INTERVAL_PLIES: int = 4
const SHELVES: int = 2

var board: Board
var human_team: int = Board.WHITE
var ai_team: int = Board.BLACK
var block: Vector2i = Vector2i(-1, -1)   # casa de cima à esquerda do bloco marcado
var shelf_dirs: Dictionary = {}           # instance_id -> +1 / -1
var hourglass_used: bool = false
var _ply: int = 0

func setup(p_board: Board, p_human: int, p_ai: int) -> void:
	board = p_board
	human_team = p_human
	ai_team = p_ai
	_ply = 0
	hourglass_used = false
	_place_shelves()
	_place_hourglass()
	_pick_block()

func plies_to_turn() -> int:
	return GEAR_INTERVAL_PLIES - (_ply % GEAR_INTERVAL_PLIES)

func get_status_text() -> String:
	return "ENGRENAGEM: GIRA EM %d RODADA(S)" % int(ceil(plies_to_turn() / 2.0))

func _is_team_piece(p: BoardPiece) -> bool:
	return p != Board.EMPTY and not p.is_tree and (p.owner_team == Board.WHITE or p.owner_team == Board.BLACK)

func dark_cells(origin: Vector2i) -> Array:
	var out: Array = []
	for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var p: Vector2i = origin + d
		if (p.x + p.y) % 2 == 1:
			out.append(p)
	return out

# [[de, para], ...] da próxima meia-volta (só peças de verdade).
func preview() -> Array:
	if block.x < 0:
		return []
	var cells: Array = dark_cells(block)
	if cells.size() != 2:
		return []
	var a: Vector2i = cells[0]
	var b: Vector2i = cells[1]
	var pa: BoardPiece = board.grid[a.y][a.x]
	var pb: BoardPiece = board.grid[b.y][b.x]
	if (pa != Board.EMPTY and not _is_team_piece(pa)) or (pb != Board.EMPTY and not _is_team_piece(pb)):
		return []   # estante/obstáculo trava a engrenagem
	var out: Array = []
	if pa != Board.EMPTY:
		out.append([a, b])
	if pb != Board.EMPTY:
		out.append([b, a])
	return out

func _pick_block() -> void:
	var best := Vector2i(-1, -1)
	var best_score: float = -1.0
	for r in range(1, board.rows - 2):
		for c in range(0, board.cols - 1):
			var o := Vector2i(c, r)
			if o == block:
				continue
			var cells: Array = dark_cells(o)
			var score: float = randf() * 2.0
			var real: int = 0
			var blocked := false
			for cp in cells:
				var p: BoardPiece = board.grid[cp.y][cp.x]
				if p != Board.EMPTY:
					if _is_team_piece(p):
						real += 1
					else:
						blocked = true
			if blocked:
				continue
			score += float(real) * 3.0
			if real == 2:
				var p0: BoardPiece = board.grid[cells[0].y][cells[0].x]
				var p1: BoardPiece = board.grid[cells[1].y][cells[1].x]
				if p0.owner_team == p1.owner_team:
					score -= 4.0   # trocar duas peças do mesmo time não muda nada
			if score > best_score:
				best_score = score
				best = o
	block = best

func _place_shelves() -> void:
	shelf_dirs.clear()
	var cand: Array = []
	for r in range(3, board.rows - 3):
		for c in range(board.cols):
			if (r + c) % 2 == 1 and board.grid[r][c] == Board.EMPTY:
				cand.append(Vector2i(c, r))
	cand.shuffle()
	var placed: Array = []
	for pos in cand:
		if placed.size() >= SHELVES:
			break
		if placed.any(func(q): return absi(q.x - pos.x) < 3):
			continue
		var s := BoardPiece.make_shelf()
		board.grid[pos.y][pos.x] = s
		shelf_dirs[s.get_instance_id()] = 1 if randf() < 0.5 else -1
		placed.append(pos)

func _place_hourglass() -> void:
	board.hourglass_tiles.clear()
	var cand: Array = []
	for r in range(int(board.rows / 2.0) - 1, int(board.rows / 2.0) + 1):
		for c in range(1, board.cols - 1):
			if (r + c) % 2 == 1 and board.grid[r][c] == Board.EMPTY:
				cand.append(Vector2i(c, r))
	if not cand.is_empty():
		board.hourglass_tiles[cand[randi() % cand.size()]] = true

func _free(pos: Vector2i) -> bool:
	return board.is_valid_pos(pos.y, pos.x) and board.grid[pos.y][pos.x] == Board.EMPTY and not board.scorched_tiles.has(pos)

# Chamado UMA vez por jogada. Eventos: {"type": "hourglass", "pos"},
# {"type": "shelves", "moves"}, {"type": "gear", "block", "moves"}.
func advance() -> Array:
	var events: Array = []
	if not hourglass_used:
		for pos in board.hourglass_tiles.keys():
			if _is_team_piece(board.grid[pos.y][pos.x]):
				hourglass_used = true
				board.hourglass_tiles.erase(pos)
				events.append({"type": "hourglass", "pos": pos})
	_ply += 1
	if _ply % SHELF_INTERVAL_PLIES == 0:
		var smoves: Array = _slide_shelves()
		if not smoves.is_empty():
			events.append({"type": "shelves", "moves": smoves})
	if _ply % GEAR_INTERVAL_PLIES == 0:
		var b: Vector2i = block
		var moves: Array = _turn()
		events.append({"type": "gear", "block": b, "moves": moves})
		_pick_block()
	return events

func _slide_shelves() -> Array:
	var moves: Array = []
	var shelves: Array = []
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and p.is_shelf:
				shelves.append([p, Vector2i(c, r)])
	for sp in shelves:
		var s: BoardPiece = sp[0]
		var pos: Vector2i = sp[1]
		var id: int = s.get_instance_id()
		var dir: int = int(shelf_dirs.get(id, 1))
		var to := Vector2i(pos.x, pos.y + 2 * dir)
		if to.y < 1 or to.y > board.rows - 2 or not _free(to):
			shelf_dirs[id] = -dir
			continue
		board.grid[pos.y][pos.x] = Board.EMPTY
		board.grid[to.y][to.x] = s
		if board.get_all_valid_moves(human_team).is_empty() or board.get_all_valid_moves(ai_team).is_empty():
			board.grid[to.y][to.x] = Board.EMPTY
			board.grid[pos.y][pos.x] = s
			shelf_dirs[id] = -dir
			continue
		moves.append([pos, to])
	return moves

func _turn() -> Array:
	var moves: Array = preview()
	if moves.is_empty():
		return []
	var cells: Array = dark_cells(block)
	var a: Vector2i = cells[0]
	var b: Vector2i = cells[1]
	var pa: BoardPiece = board.grid[a.y][a.x]
	var pb: BoardPiece = board.grid[b.y][b.x]
	board.grid[a.y][a.x] = pb
	board.grid[b.y][b.x] = pa
	if board.get_all_valid_moves(human_team).is_empty() or board.get_all_valid_moves(ai_team).is_empty():
		board.grid[a.y][a.x] = pa
		board.grid[b.y][b.x] = pb
		return []
	return moves

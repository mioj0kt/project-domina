class_name CardWave
extends ActionCard

# Onda (Costa do Farol): uma onda varre a fileira de uma peça inimiga. As peças
# COMUNS do inimigo nessa fileira recuam uma casa na diagonal, para trás (rumo à
# casa delas), se houver casa livre. Damas e obstáculos não se mexem.

func _init() -> void:
	id = "wave"
	icon_path = "res://assets/sprites/cards/icons/wave.png"
	name = "Onda"
	description = "Escolha uma peça inimiga: as peças comuns do inimigo na fileira dela recuam uma casa na diagonal, se houver espaço."
	rarity = Rarity.RARE
	target_type = TargetType.ENEMY_PIECE

func can_play(board: Board, team: int, context: Dictionary = {}) -> bool:
	return has_any_target(board, team, context)

func is_valid_target(board: Board, target_pos: Vector2i, team: int, context: Dictionary = {}) -> bool:
	if not super.is_valid_target(board, target_pos, team, context):
		return false
	return not retreats(board, target_pos.y, team).is_empty()

static func _opponent(board: Board, team: int) -> int:
	return board.ai_team_color if team == board.human_team_color else board.human_team_color

# Lista de [de, para] das peças que recuam na fileira `row`.
static func retreats(board: Board, row: int, team: int) -> Array:
	var opp: int = _opponent(board, team)
	var back_dy: int = 1 if opp == board.human_team_color else -1   # para trás de quem recua
	var out: Array = []
	var taken: Array = []
	for c in range(board.cols):
		var p: BoardPiece = board.grid[row][c]
		if p == Board.EMPTY or p.is_tree or p.owner_team != opp or p.is_king or p.anchored:
			continue
		var opts: Array = []
		for dx in [-1, 1]:
			var to := Vector2i(c + dx, row + back_dy)
			if CardPush.free_tile(board, to) and not taken.has(to):
				opts.append(to)
		if opts.is_empty():
			continue
		var pick: Vector2i = opts[0] if opts.size() == 1 else opts[(c + row) % 2]
		taken.append(pick)
		out.append([Vector2i(c, row), pick])
	return out

func execute(board: Board, target_pos: Vector2i, team: int, context: Dictionary = {}) -> void:
	var moves: Array = retreats(board, target_pos.y, team)
	if moves.is_empty():
		return
	var pieces: Array = []
	for mv in moves:
		pieces.append(board.grid[mv[0].y][mv[0].x])
		board.grid[mv[0].y][mv[0].x] = Board.EMPTY
	for i in range(moves.size()):
		board.grid[moves[i][1].y][moves[i][1].x] = pieces[i]
	var main = context.get("main")
	if CardFx._ok(main):
		Sfx.play("agua_respingo")
		for c in range(board.cols):
			var at := CardFx.center_of(main, Vector2i(c, target_pos.y))
			Juice.burst(main, at, Color(0.75, 0.9, 1.0), 4, 110.0, 0.5, maxf(2.0, main.cell_size / 22.0), -60.0, 80.0, Vector2.UP)
	_pop_banner(context, "ONDA! (%d)" % moves.size(), Color(0.55, 0.85, 1.0), target_pos)
	await CardFx.slide(main, moves, 0.28)

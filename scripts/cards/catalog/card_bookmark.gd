class_name CardBookmark
extends ActionCard

# Marca-Página (Arquivo das Horas): marca uma peça sua e a casa onde ela está.
# Se ela for capturada nos próximos 4 turnos, volta para essa casa (se estiver
# livre) no fim do turno.
#
# As peças marcadas ficam numa lista no host (META), porque a peça capturada sai
# do tabuleiro. O controlador chama restore() no fim de cada jogada.

const DURATION_TURNS: int = 4
const META := "bookmarks"

func _init() -> void:
	id = "bookmark"
	icon_path = "res://assets/sprites/cards/icons/bookmark.png"
	name = "Marca-Página"
	description = "Marca uma peça sua. Se ela for capturada nos próximos 4 turnos, volta para a casa marcada, se estiver livre."
	rarity = Rarity.RARE
	target_type = TargetType.ALLY_PIECE

func can_play(board: Board, team: int, context: Dictionary = {}) -> bool:
	return has_any_target(board, team, context)

func is_valid_target(board: Board, target_pos: Vector2i, team: int, context: Dictionary = {}) -> bool:
	if not super.is_valid_target(board, target_pos, team, context):
		return false
	var p: BoardPiece = board.grid[target_pos.y][target_pos.x]
	return not p.is_tree and p.bookmark_turns <= 0

func execute(board: Board, target_pos: Vector2i, _team: int, context: Dictionary = {}) -> void:
	var p: BoardPiece = board.grid[target_pos.y][target_pos.x]
	if p == Board.EMPTY:
		return
	p.bookmark_turns = DURATION_TURNS
	p.bookmark_pos = target_pos
	var main = context.get("main")
	if main != null:
		var list: Array = main.get_meta(META, [])
		list.append(p)
		main.set_meta(META, list)
	if CardFx._ok(main):
		Sfx.play("pagina_vira")
		Juice.ring(main, CardFx.center_of(main, target_pos), main.cell_size * 0.55, Color(0.85, 0.3, 0.3), 4.0, 0.3)
	_pop_banner(context, "MARCADA!", Color(0.9, 0.4, 0.4), target_pos)

# Fim de jogada: quem foi capturado volta para a casa marcada (se livre); quem
# já perdeu a marca sai da lista. Devolve as casas onde alguém voltou.
static func restore(host: Node, board: Board) -> Array:
	var back: Array = []
	if host == null or board == null or not host.has_meta(META):
		return back
	var on_board: Dictionary = {}
	for r in range(board.rows):
		for c in range(board.cols):
			var q: BoardPiece = board.grid[r][c]
			if q != Board.EMPTY:
				on_board[q.get_instance_id()] = true
	var keep: Array = []
	for p in host.get_meta(META):
		var piece: BoardPiece = p
		if on_board.has(piece.get_instance_id()):
			if piece.bookmark_turns > 0:
				keep.append(piece)
			continue
		if piece.bookmark_turns <= 0:
			continue
		var pos: Vector2i = piece.bookmark_pos
		if board.is_valid_pos(pos.y, pos.x) and board.grid[pos.y][pos.x] == Board.EMPTY:
			piece.bookmark_turns = 0
			piece.rooted_turns = 0
			board.grid[pos.y][pos.x] = piece
			back.append(pos)
		else:
			keep.append(piece)   # casa ocupada: espera ela vagar enquanto a marca durar
	host.set_meta(META, keep)
	return back

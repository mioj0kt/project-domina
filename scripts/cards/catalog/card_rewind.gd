class_name CardRewind
extends ActionCard

# Rebobinar (Arquivo das Horas): as peças voltam para onde estavam antes do
# último turno do inimigo (o que ele capturou volta; o que ele coroou deixa de
# ser Dama). Só mexe nas peças: o resto do tabuleiro fica como está.
#
# O controlador tira a "foto" no começo do turno da IA (snapshot) e a apaga
# quando o jogador termina uma jogada (clear).

const META := "rewind_snap"

func _init() -> void:
	id = "rewind"
	icon_path = "res://assets/sprites/cards/icons/rewind.png"
	name = "Rebobinar"
	description = "Desfaz o último turno do inimigo: as peças voltam para onde estavam antes dele jogar."
	rarity = Rarity.EPIC
	target_type = TargetType.NONE

static func snapshot(host: Node, board: Board) -> void:
	if host == null or board == null or host.has_meta(META):
		return   # turno extra da IA: vale a foto do começo da sequência
	var snap: Array = []
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY:
				snap.append([p, Vector2i(c, r), p.is_king])
	host.set_meta(META, snap)

static func clear(host: Node) -> void:
	if host != null and host.has_meta(META):
		host.remove_meta(META)

func can_play(board: Board, team: int, context: Dictionary = {}) -> bool:
	var main = context.get("main")
	if main == null or not main.has_meta(META) or team != board.human_team_color:
		return false
	# só se algo mudou de fato
	for e in main.get_meta(META):
		var pos: Vector2i = e[1]
		if board.grid[pos.y][pos.x] != e[0] or (e[0] as BoardPiece).is_king != bool(e[2]):
			return true
	return false

func execute(board: Board, _target_pos: Vector2i, _team: int, context: Dictionary = {}) -> void:
	var main = context.get("main")
	if main == null or not main.has_meta(META):
		return
	var snap: Array = main.get_meta(META)
	clear(main)
	# quem estava onde (para animar quem só andou)
	var now_pos: Dictionary = {}
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY:
				now_pos[p.get_instance_id()] = Vector2i(c, r)
			board.grid[r][c] = Board.EMPTY
	var slides: Array = []
	var revived: Array = []
	for e in snap:
		var p: BoardPiece = e[0]
		var pos: Vector2i = e[1]
		p.is_king = bool(e[2])
		board.grid[pos.y][pos.x] = p
		var pid: int = p.get_instance_id()
		if now_pos.has(pid):
			if now_pos[pid] != pos:
				slides.append([now_pos[pid], pos])
		else:
			revived.append(pos)
	# resincroniza sem avisar as Leis (não é perda nem coroação nova)
	board.sync_losses(false)
	board.sync_crowns(false)
	if CardFx._ok(main):
		Sfx.play("relogio_tic")
		for pos in revived:
			Juice.ring(main, CardFx.center_of(main, pos), main.cell_size * 0.6, Color(0.95, 0.85, 0.55), 4.0, 0.35)
	_pop_banner(context, "REBOBINOU!", Color(0.95, 0.85, 0.55))
	if not slides.is_empty():
		await CardFx.slide(main, slides, 0.3)

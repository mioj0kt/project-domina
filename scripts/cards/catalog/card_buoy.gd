class_name CardBuoy
extends ActionCard

# Bóia (Costa do Farol): por 3 turnos a peça boia. A correnteza não a arrasta e
# a água não a impede de capturar.

const DURATION_TURNS: int = 3

func _init() -> void:
	id = "buoy"
	icon_path = "res://assets/sprites/cards/icons/buoy.png"
	name = "Bóia"
	description = "Uma peça sua boia por 3 turnos: a correnteza não a arrasta e ela captura mesmo dentro da água."
	rarity = Rarity.COMMON
	target_type = TargetType.ALLY_PIECE

func can_play(board: Board, team: int, context: Dictionary = {}) -> bool:
	return has_any_target(board, team, context)

func is_valid_target(board: Board, target_pos: Vector2i, team: int, context: Dictionary = {}) -> bool:
	if not super.is_valid_target(board, target_pos, team, context):
		return false
	var p: BoardPiece = board.grid[target_pos.y][target_pos.x]
	return not p.is_tree and p.buoy_turns <= 0

func execute(board: Board, target_pos: Vector2i, _team: int, context: Dictionary = {}) -> void:
	var p: BoardPiece = board.grid[target_pos.y][target_pos.x]
	if p == Board.EMPTY:
		return
	p.buoy_turns = DURATION_TURNS
	var main = context.get("main")
	if CardFx._ok(main):
		Sfx.play("agua_respingo")
		Juice.ring(main, CardFx.center_of(main, target_pos), main.cell_size * 0.55, Color(1.0, 0.55, 0.45), 4.0, 0.3)
	_pop_banner(context, "BÓIA!", Color(1.0, 0.6, 0.5), target_pos)

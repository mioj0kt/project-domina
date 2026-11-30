class_name CardAshes
extends ActionCard

func _init() -> void:
	id = "ashes"
	icon_path = "res://assets/sprites/cards/icons/ashes.png"
	name = "Cinzas"
	description = "Apaga o fogo de uma casa em chamas."
	rarity = Rarity.COMMON
	target_type = TargetType.EMPTY_TILE

# Vale para QUALQUER casa em chamas sem peça em cima, mesmo que ela tenha outro
# efeito por baixo (Casas de Poder/Zona Sagrada, água, neve, cristal, Fortificar,
# casa clara...). A checagem padrão de EMPTY_TILE recusava casas com efeito.
func is_valid_target(board: Board, target_pos: Vector2i, _human_team: int, _context: Dictionary = {}) -> bool:
	if not board.is_valid_pos(target_pos.y, target_pos.x):
		return false
	if not board.fire_tiles.has(target_pos):
		return false
	return board.grid[target_pos.y][target_pos.x] == Board.EMPTY

func can_play(board: Board, human_team: int, context: Dictionary = {}) -> bool:
	for pos in board.fire_tiles.keys():
		if is_valid_target(board, pos, human_team, context):
			return true
	return false

func execute(board: Board, target_pos: Vector2i, _human_team: int, context: Dictionary = {}) -> void:
	board.fire_tiles.erase(target_pos)
	board.sun_tiles.erase(target_pos)
	_pop_banner(context, "CINZAS!", Color(0.7, 0.7, 0.75), target_pos)

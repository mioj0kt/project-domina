class_name RuleSideStep
extends RuleCard

# Cada peça comum pode, UMA vez, andar 2 casas para o lado na mesma fileira
# (pula a casa clara do meio e cai na casa escura seguinte). Não avança: serve
# para sair de uma ameaça ou fechar um buraco. O movimento vive em
# Board._append_side_steps (marca BoardPiece.side_step_used).

func _init() -> void:
	id = "side_step"
	name = "Lei do Desvio"
	description = "Cada peça comum sua pode, uma vez, andar 2 casas para o lado, na mesma fileira."
	category = Category.MOVEMENT
	scope = Scope.PLAYER_ONLY
	rarity = Rarity.COMMON
	priority = 11

func get_move_trigger_banner(piece: BoardPiece, from_pos: Vector2i, to_pos: Vector2i, _was_capture: bool) -> Dictionary:
	if not piece.is_king and to_pos.y == from_pos.y and absi(to_pos.x - from_pos.x) == 2:
		return {"text": "DESVIO!", "color": Color(0.45, 0.85, 0.75)}
	return {}

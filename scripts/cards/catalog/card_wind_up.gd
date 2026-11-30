class_name CardWindUp
extends ActionCard

# Dar Corda (Arquivo das Horas): o relógio dá duas voltas. Você joga duas vezes
# seguidas; depois o inimigo também joga duas vezes seguidas.

func _init() -> void:
	id = "wind_up"
	icon_path = "res://assets/sprites/cards/icons/wind_up.png"
	name = "Dar Corda"
	description = "Você ganha um turno extra agora. Depois, o inimigo também ganha um."
	rarity = Rarity.RARE
	target_type = TargetType.NONE

func execute(board: Board, _target_pos: Vector2i, team: int, context: Dictionary = {}) -> void:
	var main_node = context.get("main")
	if main_node == null or not ("extra_turns_by_team" in main_node):
		return
	var opp: int = board.ai_team_color if team == board.human_team_color else board.human_team_color
	main_node.extra_turns_by_team[team] = main_node.extra_turns_by_team.get(team, 0) + 1
	main_node.extra_turns_by_team[opp] = main_node.extra_turns_by_team.get(opp, 0) + 1
	Sfx.play("relogio_tic")
	_pop_banner(context, "CORDA DADA!", Color(0.95, 0.8, 0.4))

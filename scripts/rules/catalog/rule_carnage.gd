class_name RuleCarnage
extends RuleCard

const GOLD_PER_CAPTURE: int = 3   # era 1 (dez/2026)

func _init() -> void:
	id = "carnage"
	name = "Carnificina"
	description = "Ganha +3 de ouro a cada captura."
	category = Category.CAPTURE
	scope = Scope.PLAYER_ONLY
	priority = 35

func on_game_event(event_name: StringName, context: Dictionary, board: RefCounted) -> void:
	if event_name == &"piece_captured":
		var attacker: BoardPiece = context.get("attacker")
		if attacker and attacker.owner_team == board.human_team_color:
			if RunManager != null:
				RunManager.add_effect_gold(GOLD_PER_CAPTURE)
			board.fire_rule(self)

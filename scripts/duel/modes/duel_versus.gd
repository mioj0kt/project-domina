class_name DuelVersus
extends DuelBase

# Duelo VERSUS (online): sem ouro, sem modificador de bioma. As Leis e Cartas
# dos dois lados vêm do draft (VersusMatch), não da dificuldade.

func get_enemy_fixed_rules() -> Array[RuleCard]:
	return []

func get_enemy_random_rule_count() -> int:
	return 0

func get_enemy_card_count() -> int:
	return 0

func get_status_text() -> String:
	return "VERSUS"

func calculate_reward_gold(_win_kind: String = "") -> Dictionary:
	return {}

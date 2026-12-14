class_name RuleStorm
extends RuleCard

# Puramente descritiva: a mecânica vive em DuelBossCosta (LAW_STORM).

func _init() -> void:
	id = "storm"
	boss_law = true
	name = "Tempestade"
	description = "A cada 2 rodadas cai um raio. Uma rodada antes, a área (3x3) onde ele vai cair fica marcada. Peça sua atingida fica atordoada por 3 rodadas."
	category = Category.BOSS
	scope = Scope.BOTH
	priority = 1
	cost = 0

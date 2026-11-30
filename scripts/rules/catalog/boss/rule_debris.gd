class_name RuleDebris
extends RuleCard

# Puramente descritiva — a mecânica vive no modo do chefe (DuelBossCosta).
# Existe pra dar o slot visual + tooltip.

func _init() -> void:
	id = "debris"
	boss_law = true
	name = "Destroços à Deriva"
	description = "A maré vai até 4 casas. Destroços boiam na água e seguem a maré; pule por cima para quebrar."
	category = Category.BOSS
	scope = Scope.BOTH
	priority = 1
	cost = 0

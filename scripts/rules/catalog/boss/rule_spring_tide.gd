class_name RuleSpringTide
extends RuleCard

# Puramente descritiva — a mecânica vive no modo do chefe (DuelBossCosta /
# DuelBossArquivo). Existe pra dar o slot visual + tooltip.

func _init() -> void:
	id = "spring_tide"
	boss_law = true
	name = "Maré Viva"
	description = "A maré sobe até 3 colunas de cada lado e a correnteza puxa depois de 1 jogada na água."
	category = Category.BOSS
	scope = Scope.BOTH
	priority = 1
	cost = 0

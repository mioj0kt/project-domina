class_name RuleCrabs
extends RuleCard

# Puramente descritiva — a mecânica vive no modo do chefe (DuelBossCosta /
# DuelBossArquivo). Existe pra dar o slot visual + tooltip.

func _init() -> void:
	id = "crabs"
	boss_law = true
	name = "Caranguejos"
	description = "Caranguejos andam de lado e bloqueiam casas. Colado numa peça comum sua, belisca: ela perde a vez."
	category = Category.BOSS
	scope = Scope.BOTH
	priority = 1
	cost = 0

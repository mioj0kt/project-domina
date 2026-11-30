class_name RuleAnchor
extends RuleCard

# Puramente descritiva — a mecânica vive no modo do chefe (DuelBossCosta /
# DuelBossArquivo). Existe pra dar o slot visual + tooltip.

func _init() -> void:
	id = "anchor"
	boss_law = true
	name = "Âncora"
	description = "A cada 3 rodadas, uma âncora prende uma peça sua até uma aliada parar colada nela."
	category = Category.BOSS
	scope = Scope.BOTH
	priority = 1
	cost = 0

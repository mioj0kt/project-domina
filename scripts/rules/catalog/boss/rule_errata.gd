class_name RuleErrata
extends RuleCard

# Puramente descritiva — a mecânica vive no modo do chefe (DuelBossCosta /
# DuelBossArquivo). Existe pra dar o slot visual + tooltip.

func _init() -> void:
	id = "errata"
	boss_law = true
	name = "Errata"
	description = "A cada 3 rodadas, o Cronista risca uma Lei sua por 2 rodadas."
	category = Category.BOSS
	scope = Scope.BOTH
	priority = 1
	cost = 0

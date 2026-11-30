class_name RulePageTurn
extends RuleCard

# Puramente descritiva — a mecânica vive no modo do chefe (DuelBossCosta /
# DuelBossArquivo). Existe pra dar o slot visual + tooltip.

func _init() -> void:
	id = "page_turn"
	boss_law = true
	name = "Página Virada"
	description = "A cada 4 rodadas, duas fileiras do meio trocam de lugar com as peças em cima."
	category = Category.BOSS
	scope = Scope.BOTH
	priority = 1
	cost = 0

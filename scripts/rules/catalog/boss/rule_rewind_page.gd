class_name RuleRewindPage
extends RuleCard

# Puramente descritiva — a mecânica vive no modo do chefe (DuelBossCosta /
# DuelBossArquivo). Existe pra dar o slot visual + tooltip.

func _init() -> void:
	id = "rewind_page"
	boss_law = true
	name = "Voltar Uma Página"
	description = "A última peça do chefe que você capturou volta para a casa dela a cada 3 rodadas."
	category = Category.BOSS
	scope = Scope.BOTH
	priority = 1
	cost = 0

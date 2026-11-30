class_name RuleBeacon
extends RuleCard

# Puramente descritiva — a mecânica vive no modo do chefe (DuelBossCosta /
# DuelBossArquivo). Existe pra dar o slot visual + tooltip.

func _init() -> void:
	id = "beacon"
	boss_law = true
	name = "Facho do Farol"
	description = "O farol ilumina uma coluna por rodada. Só peças na coluna iluminada podem ser capturadas."
	category = Category.BOSS
	scope = Scope.BOTH
	priority = 1
	cost = 0

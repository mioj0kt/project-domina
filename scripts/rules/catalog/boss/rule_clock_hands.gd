class_name RuleClockHands
extends RuleCard

# Puramente descritiva — a mecânica vive no modo do chefe (DuelBossCosta /
# DuelBossArquivo). Existe pra dar o slot visual + tooltip.

func _init() -> void:
	id = "clock_hands"
	boss_law = true
	name = "Ponteiros"
	description = "Dois ponteiros giram no tabuleiro. Peça sua embaixo de um ponteiro perde a próxima jogada."
	category = Category.BOSS
	scope = Scope.BOTH
	priority = 1
	cost = 0

class_name RuleTimeDrain
extends RuleCard

# Puramente descritiva: a mecânica vive em DuelBossArquivo (LAW_TIME_DRAIN).

func _init() -> void:
	id = "time_drain"
	boss_law = true
	name = "O Tempo Escorre"
	description = "A cada turno seu sem captura, 1/4 da ampulheta do Cronista escorre. Cheia, ele ganha um turno extra. Capturar vira a ampulheta de volta."
	category = Category.BOSS
	scope = Scope.BOTH
	priority = 1
	cost = 0

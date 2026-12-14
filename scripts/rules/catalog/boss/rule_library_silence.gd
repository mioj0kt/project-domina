class_name RuleLibrarySilence
extends RuleCard

# Puramente descritiva: a mecânica vive em DuelBossArquivo (LAW_SILENCE).

func _init() -> void:
	id = "library_silence"
	boss_law = true
	name = "Silêncio na Biblioteca"
	description = "A cada 3 rodadas o Cronista pede silêncio: por 1 rodada ninguém joga cartas, nem você nem ele."
	category = Category.BOSS
	scope = Scope.BOTH
	priority = 1
	cost = 0

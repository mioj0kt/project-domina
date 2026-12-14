class_name RuleFogBeam
extends RuleCard

# Puramente descritiva: a mecânica vive em DuelBossCosta (LAW_FOG).

func _init() -> void:
	id = "fog_beam"
	boss_law = true
	name = "Vultos na Neblina"
	description = "Neblina esconde as peças do chefe. O facho do farol ilumina 3 fileiras e anda 1 por rodada (sua captura puxa o facho para onde você pousou). No fim da rodada, uma peça do chefe escondida anda 1 casa no escuro."
	category = Category.BOSS
	scope = Scope.BOTH
	priority = 1
	cost = 0

class_name CardLowTide
extends ActionCard

# Maré Baixa (Costa do Farol): a água recua na hora e não volta por 4 rodadas.

const PLIES: int = 8

func _init() -> void:
	id = "low_tide"
	icon_path = "res://assets/sprites/cards/icons/low_tide.png"
	name = "Maré Baixa"
	description = "A água do tabuleiro recua na hora e não volta por 4 rodadas. Só funciona onde há maré."
	rarity = Rarity.EPIC
	target_type = TargetType.NONE

static func _tide(context: Dictionary) -> TideMod:
	var main = context.get("main")
	if main == null or not ("current_duel" in main) or main.current_duel == null:
		return null
	return main.current_duel.tide

func can_play(_board: Board, _team: int, context: Dictionary = {}) -> bool:
	var t: TideMod = _tide(context)
	return t != null and t.low_tide_plies <= 0

func execute(_board: Board, _target_pos: Vector2i, _team: int, context: Dictionary = {}) -> void:
	var t: TideMod = _tide(context)
	if t == null:
		return
	t.force_low_tide(PLIES)
	var main = context.get("main")
	if CardFx._ok(main):
		Sfx.play("agua_respingo")
		main.queue_redraw()
	_pop_banner(context, "MARÉ BAIXA!", Color(0.85, 0.8, 0.55))

class_name ErrataOverlay
extends Control

# Risco de tinta + carimbo de "anulado" por cima da Lei que o Cronista riscou
# (RuleCard.erratum). Some sozinho quando a Lei volta.

const RISCO := "res://assets/sprites/biomas/arquivo/perigos/errata/errata_risco.png"
const CARIMBO := "res://assets/sprites/biomas/arquivo/perigos/errata/errata_carimbo.png"

var rule: RuleCard
var _shown: bool = false

func _init(p_rule: RuleCard, p_size: Vector2) -> void:
	rule = p_rule
	size = p_size
	custom_minimum_size = p_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 5   # por cima do texto da carta

func _process(_d: float) -> void:
	var on: bool = rule != null and rule.erratum
	if on != _shown:
		_shown = on
		queue_redraw()

func _draw() -> void:
	if not _shown:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.06, 0.12, 0.5))
	# dois traços de tinta vermelha atravessando o texto (lê bem em qualquer moldura)
	var w: float = maxf(2.0, size.x * 0.035)
	draw_line(Vector2(size.x * 0.12, size.y * 0.36), Vector2(size.x * 0.88, size.y * 0.30), Color(0.78, 0.16, 0.14, 0.9), w)
	draw_line(Vector2(size.x * 0.14, size.y * 0.62), Vector2(size.x * 0.86, size.y * 0.55), Color(0.78, 0.16, 0.14, 0.85), w * 0.8)
	var risco: Texture2D = MineBossFx.tex(RISCO)
	var carimbo: Texture2D = MineBossFx.tex(CARIMBO)
	if risco != null:
		var k: float = maxf(1.0, floorf(size.x * 0.9 / risco.get_width()))
		var sz: Vector2 = risco.get_size() * k
		draw_set_transform(size / 2.0, -0.12, Vector2.ONE)
		draw_texture_rect(risco, Rect2(-sz / 2.0, sz), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if carimbo != null:
		var k2: float = maxf(1.0, floorf(size.x * 0.42 / carimbo.get_width()))
		var sz2: Vector2 = carimbo.get_size() * k2
		draw_texture_rect(carimbo, Rect2(Vector2(size.x - sz2.x - size.x * 0.08, size.y * 0.08), sz2), false)

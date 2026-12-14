class_name CompletionSeal
extends Control

# Selo de "zerado" no canto do menu (só aparece depois de derrotar "ele"):
# o emblema do THE END do epílogo (o trio de losangos de casas do logo), com "ZERADO"
# embaixo. Flutua de leve e solta umas faíscas em pixel de vez em quando.
# Passando o mouse: "UM SÓ TABULEIRO".

const EMBLEM_PATH := "res://assets/sprites/epilogo/the_end.png"
const EMBLEM_REGION := Rect2(227, 0, 130, 62)   # o trio de losangos de casas, no topo do THE END
const SCALE: float = 1.0
const GOLD := Color("#f2c14e")

var _t: float = 0.0
var _emblem: TextureRect
var _sparks: Array = []   # {p: Vector2, t: float}
var _next_spark: float = 1.2

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "UM SÓ TABULEIRO\nVocê concluiu o ritual."
	var at := AtlasTexture.new()
	at.atlas = load(EMBLEM_PATH)
	at.region = EMBLEM_REGION
	var sz: Vector2 = EMBLEM_REGION.size * SCALE
	_emblem = TextureRect.new()
	_emblem.texture = at
	_emblem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_emblem.stretch_mode = TextureRect.STRETCH_SCALE
	_emblem.size = sz
	_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_emblem)
	var lbl := Label.new()
	lbl.text = "ZERADO"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(0, sz.y + 4)
	lbl.size = Vector2(sz.x, 34)
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_color", GOLD)
	lbl.add_theme_color_override("font_outline_color", Color(0.09, 0.05, 0.1))
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl)
	custom_minimum_size = Vector2(sz.x, sz.y + 40)
	size = custom_minimum_size

func _process(delta: float) -> void:
	_t += delta
	# flutua 2 px, em degraus (pixel)
	_emblem.position.y = round(sin(_t * 1.6) * 2.0)
	_next_spark -= delta
	if _next_spark <= 0.0:
		_next_spark = randf_range(0.6, 1.6)
		# em volta dos losangos (metade de cima do emblema)
		_sparks.append({"p": Vector2(randf_range(30.0, 80.0), randf_range(-2.0, 30.0)).round(), "t": 0.0})
	for s in _sparks:
		s["t"] = float(s["t"]) + delta
	_sparks = _sparks.filter(func(s): return float(s["t"]) < 0.7)
	queue_redraw()

func _draw() -> void:
	# faísca em cruz de pixel: cresce e some
	for s in _sparks:
		var k: float = float(s["t"]) / 0.7
		var a: float = 1.0 - k
		var r: int = 1 if k < 0.3 or k > 0.75 else 2
		var p: Vector2 = s["p"] + Vector2(0, _emblem.position.y)
		var col := Color(1.0, 0.96, 0.8, a)
		draw_rect(Rect2(p, Vector2(2, 2)), col)
		for i in range(1, r + 1):
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				draw_rect(Rect2(p + d * float(i) * 2.0, Vector2(2, 2)), Color(col.r, col.g, col.b, a * 0.7))

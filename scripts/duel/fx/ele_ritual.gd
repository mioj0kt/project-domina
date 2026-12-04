class_name EleRitual
extends Node2D

# O RITUAL (fim do duelo contra "ele", depois da Lei "O RITUAL" aparecer).
# Todas as Leis e Cartas do jogo saem de dentro da Lei e se espalham pela tela; aí o
# mundo começa a falhar: elas tremem aos saltos, se desdobram em cópias de cor
# trocada, trocam de cara umas com as outras, fatias delas escorregam, blocos de "dado
# corrompido" aparecem por cima e a tela rasga em faixas (o mesmo shader de rasgo do
# duelo). No fim tudo é sugado em espiral de volta para a Lei, que racha e estoura em
# pixels; clarão e a tela fica preta (dali o jogo vai para o epílogo).
#
# Menos piscante (fotossensibilidade): as falhas trocam de estado GLITCH_HZ vezes por
# segundo (não a cada quadro), a tela nunca inverte, as cartas não somem e voltam
# quadro a quadro, os blocos são poucos e o clarão do fim entra em fade.
#
# Sons no jeito do Oráculo do Grimório (os sons da máquina): a carga sobe durante a
# falha, o redemoinho na sucção, o estalo quando a Lei racha e o estouro no fim.
#
# Uso: var r := EleRitual.new(); layer.add_child(r); r.setup(centro, vp, carta)
#      await r.play()

const DUR_BURST: float = 1.4
const DUR_STORM: float = 3.0
const CHARGE_AT: float = 1.1              # a carga (1,9 s) termina junto com a falha
const DUR_SUCK: float = 1.3               # o tempo do maquina_vortex
const DUR_CRACK: float = 0.35
const BLOCK: float = 6.0                  # grade dos pixels dos efeitos
const GLITCH_HZ: float = 14.0
const GLITCH_COLS := [Color(0, 0, 0), Color("#c43a3a"), Color("#7a7480"), Color("#2a2430"), Color("#c9c3cf")]

var center: Vector2
var vp: Vector2
var card: Control = null
var items: Array = []        # {frame, icon, size, home, ang, delay, swap, jit, ghost, ...}
var phase: String = "idle"
var t: float = 0.0
var storm: float = 0.0       # 0..1, força das falhas
var suck: float = 0.0        # 0..1, tudo voltando para a Lei
var flash: float = 0.0
var black: float = 0.0
var _blocks: Array = []
var _tear_layer: CanvasLayer
var _tear: ColorRect
var _tear_mat: ShaderMaterial
var _gl_t: float = 0.0
var _tear_left: float = 0.0
var _card_base: Vector2
var _pixels: Array = []      # pedaços da Lei se desfazendo no fim
var _cracks: Array = []
var _charged: bool = false


func setup(p_center: Vector2, p_vp: Vector2, p_card: Control) -> void:
	center = p_center
	vp = p_vp
	card = p_card
	if card != null:
		_card_base = card.position
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var list: Array = []
	for r in LootTables.get_all_rules():
		var fp: String = "res://assets/sprites/rules/front_%s.png" % RuleCard.get_category_slug(r.category)
		list.append([load(fp) if ResourceLoader.exists(fp) else null, null, Vector2(1.0, 1.0)])
	for c in LootTables.get_all_action_cards():
		var slug: String = ["common", "rare", "epic", "legendary"][clampi(int(c.rarity), 0, 3)]
		var fp2: String = "res://assets/sprites/cards/faces/front_%s.png" % slug
		var ic = load(c.icon_path) if c.icon_path != "" and ResourceLoader.exists(c.icon_path) else null
		list.append([load(fp2) if ResourceLoader.exists(fp2) else null, ic, Vector2(0.7, 1.0)])
	list.shuffle()
	var n: int = list.size()
	var base: float = 64.0
	# casas espalhadas pela tela inteira (grade torta)
	var cols: int = maxi(4, int(ceil(sqrt(float(n) * vp.x / vp.y))))
	var rows: int = maxi(3, int(ceil(float(n) / float(cols))))
	var cell := Vector2(vp.x / cols, vp.y / rows)
	var spots: Array = []
	for r in range(rows):
		for c in range(cols):
			spots.append(Vector2((c + 0.5) * cell.x, (r + 0.5) * cell.y) + Vector2(randf_range(-0.3, 0.3) * cell.x, randf_range(-0.3, 0.3) * cell.y))
	spots.shuffle()
	for i in range(n):
		var home: Vector2 = spots[i % spots.size()]
		items.append({
			"frame": list[i][0], "icon": list[i][1], "size": list[i][2] * base,
			"home": home, "ang": (home - center).angle(), "delay": randf() * 0.35,
			"swap": -1, "jit": Vector2.ZERO, "ghost": 0.0, "dim": false,
			"slice": false, "slice_y": 0.0, "slice_h": 0.0, "slice_dx": 0.0,
		})
	_tear_layer = CanvasLayer.new()
	_tear_layer.layer = 160
	add_child(_tear_layer)
	_tear = ColorRect.new()
	_tear.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tear_mat = ShaderMaterial.new()
	_tear_mat.shader = Shader.new()
	_tear_mat.shader.code = ElePresence.TEAR_SHADER
	_tear.material = _tear_mat
	_tear.visible = false
	_tear_layer.add_child(_tear)


func play() -> void:
	phase = "burst"
	t = 0.0
	Sfx.play("carta_virar")
	await get_tree().create_timer(DUR_BURST).timeout
	phase = "storm"
	t = 0.0
	Sfx.play("errata", -4.0)
	var tw := create_tween()
	tw.tween_property(self, "storm", 1.0, DUR_STORM).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	phase = "suck"
	t = 0.0
	Sfx.stop("maquina_carga")
	Sfx.play("maquina_vortex")
	var tw2 := create_tween()
	tw2.tween_property(self, "suck", 1.0, DUR_SUCK).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw2.finished
	# a Lei racha...
	phase = "crack"
	t = 0.0
	Sfx.play("maquina_crack")
	_make_cracks()
	await get_tree().create_timer(DUR_CRACK).timeout
	# ...e estoura em pixels; clarão macio e preto
	phase = "end"
	_shatter_card()
	Sfx.play_variant("maquina_boom", 3)
	_tear.visible = false
	var tw3 := create_tween()
	tw3.tween_property(self, "flash", 0.8, 0.25).set_trans(Tween.TRANS_SINE)
	tw3.tween_property(self, "flash", 0.0, 1.0)
	tw3.parallel().tween_property(self, "black", 1.0, 1.4)
	await tw3.finished
	await get_tree().create_timer(0.8).timeout


func _make_cracks() -> void:
	_cracks.clear()
	if card == null or not is_instance_valid(card):
		return
	var r: Rect2 = card.get_global_rect()
	for i in range(9):
		var pts := PackedVector2Array([center])
		var p: Vector2 = center
		var ang: float = TAU * i / 9.0 + randf_range(-0.2, 0.2)
		for s in range(6):
			ang += randf_range(-0.5, 0.5)
			p += Vector2.from_angle(ang) * randf_range(14.0, 30.0)
			p = Vector2(clampf(p.x, r.position.x + 6, r.end.x - 6), clampf(p.y, r.position.y + 6, r.end.y - 6))
			pts.append(p)
		_cracks.append(pts)


func _shatter_card() -> void:
	if card == null or not is_instance_valid(card):
		return
	var r: Rect2 = card.get_global_rect()
	var step: float = BLOCK * 2.0
	var y: float = r.position.y
	while y < r.end.y:
		var x: float = r.position.x
		while x < r.end.x:
			var col: Color = Color("#5a5560") if randf() < 0.5 else Color("#c9c3cf")
			if randf() < 0.08:
				col = Color("#c43a3a")
			_pixels.append({"p": Vector2(x, y), "v": (Vector2(x, y) - center).normalized() * randf_range(200, 900) + Vector2(randf_range(-80, 80), randf_range(-80, 80)), "c": col, "life": randf_range(0.5, 1.2)})
			x += step
		y += step
	card.visible = false


func _process(delta: float) -> void:
	t += delta
	var s: float = storm if phase == "storm" else (1.0 if phase in ["suck", "crack"] else 0.0)
	# a carga da máquina sobe na segunda metade da falha
	if phase == "storm" and not _charged and t >= CHARGE_AT:
		_charged = true
		Sfx.play("maquina_carga")
	_gl_t -= delta
	if _gl_t <= 0.0 and phase != "idle" and phase != "end":
		_gl_t = 1.0 / GLITCH_HZ
		_glitch_step(s)
	# rasgo de tela: dura alguns passos e some
	_tear_left -= delta
	if phase == "crack":
		_tear_left = 0.1
		_tear_mat.set_shader_parameter("amount", 0.75)
	_tear.visible = _tear_left > 0.0 and phase != "end"
	# a Lei treme junto
	if card != null and is_instance_valid(card) and card.visible:
		var cj: float = 2.0 + 14.0 * s + (10.0 if phase == "crack" else 0.0)
		if _gl_t >= 1.0 / GLITCH_HZ - delta:
			card.position = _card_base + (Vector2(randf_range(-1, 1), randf_range(-1, 1)) * cj / 3.0).round() * 3.0
	for px in _pixels:
		px["p"] += px["v"] * delta
		px["v"] *= 1.0 - 2.0 * delta
		px["life"] -= delta
	_pixels = _pixels.filter(func(q): return q["life"] > 0.0)
	queue_redraw()


# Um passo das falhas (GLITCH_HZ por segundo).
func _glitch_step(s: float) -> void:
	for it in items:
		if randf() < 0.06 + 0.4 * s:
			it["jit"] = (Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (4.0 + 34.0 * s) / BLOCK).round() * BLOCK
		elif randf() < 0.3:
			it["jit"] = Vector2.ZERO
		if randf() < 0.02 + 0.12 * s:
			it["swap"] = randi() % items.size() if randf() < 0.7 else -1
		it["ghost"] = 1.0 if randf() < 0.04 + 0.3 * s else 0.0
		it["dim"] = randf() < 0.02 + 0.08 * s
		it["slice"] = randf() < 0.08 + 0.35 * s
		it["slice_y"] = randf_range(0.1, 0.8)
		it["slice_h"] = randf_range(0.06, 0.2)
		it["slice_dx"] = (randf_range(-1, 1) * (8.0 + 26.0 * s) / BLOCK) * BLOCK
	_blocks.clear()
	var nb: int = 0 if phase == "burst" else int(4.0 + 30.0 * s)
	for i in range(nb):
		var w: float = BLOCK * randi_range(1, 2 + int(10 * s))
		var h: float = BLOCK * randi_range(1, 3)
		var p := (Vector2(randf() * vp.x, randf() * vp.y) / BLOCK).floor() * BLOCK
		_blocks.append([Rect2(p, Vector2(w, h)), GLITCH_COLS[randi() % GLITCH_COLS.size()], randf_range(0.35, 0.8)])
	if (phase == "storm" or phase == "suck") and _tear_left <= 0.0 and randf() < 0.1 + 0.3 * s:
		_tear_left = randf_range(0.07, 0.2)
		_tear_mat.set_shader_parameter("amount", 0.15 + 0.5 * s)
		_tear_mat.set_shader_parameter("seed", randf() * 100.0)
		_tear_mat.set_shader_parameter("invert", 0.0)


func _item_pos(it: Dictionary) -> Vector2:
	var k: float = 1.0
	if phase == "burst":
		k = clampf((t - float(it["delay"])) / (DUR_BURST - 0.35), 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)
	var p: Vector2 = center.lerp(it["home"], k)
	if phase == "suck":
		var rad: float = (Vector2(it["home"]) - center).length() * pow(1.0 - suck, 1.4)
		var ang: float = float(it["ang"]) + suck * suck * 6.0
		p = center + Vector2.from_angle(ang) * rad
	return p + it["jit"]


func _draw() -> void:
	var vr := Rect2(Vector2.ZERO, vp)
	if phase in ["burst", "storm", "suck"]:
		for it in items:
			var src: Dictionary = it if int(it["swap"]) < 0 else items[int(it["swap"])]
			var p: Vector2 = _item_pos(it)
			var sc: float = 1.0
			if phase == "burst":
				sc = clampf((t - float(it["delay"])) / 0.4, 0.0, 1.0)
			elif phase == "suck":
				sc = 1.0 - 0.85 * suck
			var sz: Vector2 = (src["size"] as Vector2) * sc
			if sz.x < 1.0:
				continue
			var rect := Rect2((p - sz / 2.0).round(), sz.round())
			if float(it["ghost"]) > 0.0:
				var off: float = BLOCK * (1.0 + 1.5 * storm)
				_draw_card(src, Rect2(rect.position + Vector2(-off, 0), rect.size), Color(1, 0.2, 0.25, 0.45))
				_draw_card(src, Rect2(rect.position + Vector2(off, 0), rect.size), Color(0.2, 0.9, 1.0, 0.45))
			var a: float = 0.55 if bool(it["dim"]) else 1.0
			_draw_card(src, rect, Color(1, 1, 1, a))
			if bool(it["slice"]) and src["frame"] != null:
				var tex: Texture2D = src["frame"]
				var ts: Vector2 = tex.get_size()
				var fy: float = float(it["slice_y"])
				var fh: float = float(it["slice_h"])
				draw_texture_rect_region(tex, Rect2(rect.position + Vector2(float(it["slice_dx"]), rect.size.y * fy), Vector2(rect.size.x, rect.size.y * fh)),
					Rect2(0, ts.y * fy, ts.x, ts.y * fh), Color(1, 1, 1, a))
	if phase != "end":
		for b in _blocks:
			draw_rect(b[0], Color(b[1], b[2]))
	# rachaduras da Lei
	if phase == "crack":
		for pts in _cracks:
			var reach: int = int(clampf(t / DUR_CRACK, 0.0, 1.0) * (pts.size() - 1)) + 1
			for i in range(mini(reach, pts.size() - 1)):
				PixelBeam.line(self, pts[i], pts[i + 1], Color(0.06, 0.04, 0.08, 0.95), 3.0, 2)
	for px in _pixels:
		draw_rect(Rect2(px["p"].round(), Vector2(BLOCK * 2.0, BLOCK * 2.0)), Color(px["c"], clampf(float(px["life"]), 0.0, 1.0)))
	# linhas de varredura fracas na falha
	if storm > 0.2 and phase != "end":
		var y: float = fmod(t * 60.0, BLOCK * 4.0)
		while y < vp.y:
			draw_rect(Rect2(0, y, vp.x, 2), Color(0, 0, 0, 0.1 * storm))
			y += BLOCK * 4.0
	if flash > 0.0:
		draw_rect(vr, Color(1, 1, 1, flash))
	if black > 0.0:
		draw_rect(vr, Color(0, 0, 0, black))


func _draw_card(src: Dictionary, rect: Rect2, col: Color) -> void:
	if src["frame"] != null:
		draw_texture_rect(src["frame"], rect, false, col)
	else:
		draw_rect(rect, Color(0.3, 0.25, 0.35, col.a))
	if src["icon"] != null:
		var isz: Vector2 = Vector2(rect.size.x, rect.size.x) * 0.6
		var c: Vector2 = rect.get_center()
		draw_texture_rect(src["icon"], Rect2((c - isz / 2.0 - Vector2(0, rect.size.y * 0.12)).round(), isz.round()), false, col)

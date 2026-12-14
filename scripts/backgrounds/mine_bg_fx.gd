class_name MineBgFx
extends Node2D

# Fundo único dos duelos da Mina (por cima da vinheta do BiomeBackground, que já
# desenha as estalactites e estalagmites):
#  - um grande aglomerado de cristais no canto de baixo à esquerda, pulsando, com
#    uma picareta fincada do lado;
#  - escoramento de madeira (dois esteios e uma viga) no canto de baixo à direita;
#  - trilhos no chão por onde passa um vagonete cheio de cristais, de tempos em tempos;
#  - lampiões pendurados no alto balançando, com halo quente;
#  - gotas pingando do teto e respingando no chão.

const ROCK := [Color("07131a"), Color("12262d"), Color("1d3a42")]
const CRYSTAL := [Color("3f8fa8"), Color("7fd1e0"), Color("d8f6fb"), Color("23566a")]   # corpo, luz, brilho, sombra
const WOOD := [Color("1e1611"), Color("33261b"), Color("4a3826")]
const IRON := [Color("1c2329"), Color("39454d"), Color("5b6a72")]
const LAMP := Color("ffcf6a")
const DROP := Color("8fd6e8")

var _t: float = 0.0
var _cart_x: float = -0.2
var _cart_wait: float = 3.0
var _drops: Array = []
var _lamps: Array = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in range(5):
		var d := {}
		_respawn_drop(d, true)
		_drops.append(d)
	_lamps = [{"x": 0.27, "len": 9, "ph": 0.0}, {"x": 0.73, "len": 12, "ph": 1.7}, {"x": 0.035, "len": 7, "ph": 3.1}, {"x": 0.965, "len": 10, "ph": 4.4}]

func _process(delta: float) -> void:
	_t += delta
	if _cart_wait > 0.0:
		_cart_wait -= delta
	else:
		_cart_x += delta * 0.07
		if _cart_x > 1.15:
			_cart_x = -0.15
			_cart_wait = randf_range(6.0, 14.0)
	for d in _drops:
		if float(d["wait"]) > 0.0:
			d["wait"] = float(d["wait"]) - delta
			continue
		d["v"] = float(d["v"]) + delta * 1.6
		d["y"] = float(d["y"]) + float(d["v"]) * delta
		if float(d["y"]) >= _floor_frac():
			if float(d["splash"]) < 0.0:
				d["splash"] = _t
			if _t - float(d["splash"]) > 0.35:
				_respawn_drop(d, false)
	queue_redraw()

func _respawn_drop(d: Dictionary, first: bool) -> void:
	d["x"] = [randf_range(0.0, 0.25), randf_range(0.75, 1.0), randf_range(0.29, 0.71)][randi() % 3]
	d["y"] = randf_range(0.05, 0.12)
	d["v"] = 0.0
	d["splash"] = -1.0
	d["wait"] = randf_range(0.0, 3.0) if first else randf_range(1.5, 6.0)

static func _floor_frac() -> float:
	return 0.915

static func _unit(vp: Vector2) -> float:
	return maxf(3.0, round(vp.y / 270.0))

func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(floorf(x), floorf(y), w, h), c)

# Halo redondo em degraus (anéis de 2u), mais forte no meio.
func _halo(c: Vector2, rx: float, ry: float, u: float, col: Color, a: float) -> void:
	for k in range(4, 0, -1):
		var fx: float = rx * float(k) / 4.0
		var fy: float = ry * float(k) / 4.0
		var rows: int = int(fy / 2.0)
		for j in range(-rows, rows + 1):
			var hw: float = floorf(fx * sqrt(maxf(0.0, 1.0 - pow(float(j) / (float(rows) + 0.5), 2.0))))
			_px(c.x - hw * u, c.y + float(j) * u * 2.0, hw * 2.0 * u, u * 2.0, Color(col, a))

func _draw() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var u: float = _unit(vp)
	var fy: float = roundf(vp.y * _floor_frac() / u) * u
	_draw_floor(vp, u, fy)
	_draw_timber(vp, u, fy)
	_draw_crystals(vp, u, fy)
	_draw_rails(vp, u, fy)
	_draw_cart(vp, u, fy)
	for d in _drops:
		_draw_drop(d, vp, u, fy)
	for l in _lamps:
		_draw_lamp(l, vp, u)

func _draw_floor(vp: Vector2, u: float, fy: float) -> void:
	# montes de cascalho encostados no chão (atrás dos trilhos)
	var n_m: int = int(vp.x / (u * 26.0)) + 1
	for i in range(n_m):
		var mx: float = float(i) * u * 26.0 + float((i * 11) % 9) * u
		var mh: int = 3 + (i * 7) % 5
		for r in range(mh):
			var hw: float = float(mh - r) * 2.0 + 2.0
			_px(mx - hw * u, fy - float(r + 1) * u, hw * 2.0 * u, u, ROCK[1])
			_px(mx - hw * u, fy - float(r + 1) * u, u * 2.0, u, ROCK[2])
		# lasca de cristal brilhando em alguns montes
		if i % 3 == 1:
			var tw: float = pow(maxf(0.0, sin(_t * 1.3 + float(i) * 2.1)), 4.0)
			_px(mx + u, fy - float(mh) * u, u, u * 2.0, Color(CRYSTAL[1], 0.5 + 0.5 * tw))
			if tw > 0.6:
				_px(mx, fy - float(mh) * u, u, u, Color(CRYSTAL[2], tw * 0.6))
				_px(mx + u * 2.0, fy - float(mh) * u, u, u, Color(CRYSTAL[2], tw * 0.6))
	_px(0, fy, vp.x, vp.y - fy, ROCK[0])
	_px(0, fy, vp.x, u, ROCK[2])
	var n: int = int(vp.x / (u * 11.0))
	for i in range(n):
		var x: float = float(i) * u * 11.0 + float((i * 7) % 5) * u
		_px(x, fy + u * float(7 + (i * 3) % 6), u * float(2 + i % 3), u, ROCK[1])

# Escoramento: dois esteios, uma viga com cunhas e um lampião apagado pendurado.
func _draw_timber(vp: Vector2, u: float, fy: float) -> void:
	var x0: float = roundf(vp.x * 0.82 / u) * u
	var x1: float = roundf(vp.x * 0.95 / u) * u
	var top: float = fy - u * 34.0
	for x in [x0, x1]:
		_px(x, top, u * 3.0, fy - top, WOOD[1])
		_px(x, top, u, fy - top, WOOD[2])
		_px(x + u * 2.0, top, u, fy - top, WOOD[0])
		for k in range(4):
			_px(x, top + u * float(6 + k * 8), u * 3.0, u, WOOD[0])   # veios
	_px(x0 - u * 3.0, top - u * 3.0, x1 - x0 + u * 9.0, u * 3.0, WOOD[1])
	_px(x0 - u * 3.0, top - u * 3.0, x1 - x0 + u * 9.0, u, WOOD[2])
	_px(x0 - u * 3.0, top - u, x1 - x0 + u * 9.0, u, WOOD[0])
	# cunhas de apoio
	for x in [x0 + u * 3.0, x1 - u * 2.0]:
		_px(x, top, u * 2.0, u, WOOD[1])
		_px(x + (0.0 if x < x1 else u), top + u, u, u, WOOD[1])
	# picareta e pá encostadas
	var px: float = x1 + u * 5.0
	_px(px, fy - u * 13.0, u, u * 13.0, WOOD[2])
	_px(px - u * 3.0, fy - u * 14.0, u * 7.0, u, IRON[2])
	_px(px - u * 4.0, fy - u * 13.0, u, u, IRON[1])
	_px(px + u * 4.0, fy - u * 13.0, u, u, IRON[1])

# Aglomerado de cristais: prismas de alturas diferentes, um lado na luz, pulsando.
func _draw_crystals(vp: Vector2, u: float, fy: float) -> void:
	var cx: float = roundf(vp.x * 0.115 / u) * u
	var glow: float = 0.5 + 0.5 * sin(_t * 0.9)
	# halo em degraus
	_halo(Vector2(cx, fy - u * 12.0), 30.0, 26.0, u, CRYSTAL[1], 0.025 + 0.02 * glow)
	var specs: Array = [[-8, 14, 2, -1], [-3, 26, 3, 0], [3, 20, 3, 1], [8, 11, 2, 1], [-12, 7, 2, -1], [12, 6, 1, 1]]
	for sp in specs:
		var x: float = cx + float(sp[0]) * u
		var hgt: int = int(sp[1])
		var hw2: int = int(sp[2])
		var lean: int = int(sp[3])
		for r in range(hgt):
			var y: float = fy - float(r + 1) * u
			var off: float = roundf(float(r) * float(lean) * 0.18) * u
			var tip: int = hgt - r
			var w: int = hw2 if tip > hw2 else tip
			_px(x + off - float(w) * u, y, float(w) * u, u, CRYSTAL[1])
			_px(x + off, y, float(w) * u, u, CRYSTAL[0])
			_px(x + off + float(w - 1) * u, y, u, u, CRYSTAL[3])
		# brilho no alto, piscando defasado
		var tw: float = pow(maxf(0.0, sin(_t * 1.7 + float(sp[0]))), 6.0)
		var tip_p := Vector2(x + roundf(float(hgt) * float(lean) * 0.18) * u, fy - float(hgt) * u)
		_px(tip_p.x - u * 0.5, tip_p.y - u, u, u, Color(CRYSTAL[2], 0.4 + 0.6 * tw))
		if tw > 0.5:
			_px(tip_p.x - u * 1.5, tip_p.y - u, u, u, Color(CRYSTAL[2], tw * 0.6))
			_px(tip_p.x + u * 0.5, tip_p.y - u, u, u, Color(CRYSTAL[2], tw * 0.6))
			_px(tip_p.x - u * 0.5, tip_p.y - u * 2.0, u, u, Color(CRYSTAL[2], tw * 0.6))
	# base de pedra
	_px(cx - u * 15.0, fy - u * 2.0, u * 30.0, u * 2.0, ROCK[1])
	_px(cx - u * 13.0, fy - u * 3.0, u * 8.0, u, ROCK[1])
	_px(cx + u * 6.0, fy - u * 3.0, u * 6.0, u, ROCK[1])
	# picareta fincada
	var pk := Vector2(cx + u * 19.0, fy - u * 2.0)
	for k in range(10):
		_px(pk.x + roundf(float(k) * 0.4) * u, pk.y - float(k) * u, u, u, WOOD[2])
	var head := pk + Vector2(roundf(9.0 * 0.4) * u, -u * 10.0)
	_px(head.x - u * 4.0, head.y, u * 9.0, u, IRON[1])
	_px(head.x - u * 4.0, head.y, u * 2.0, u, IRON[2])
	_px(head.x - u * 5.0, head.y + u, u, u, IRON[1])
	_px(head.x + u * 5.0, head.y + u, u, u, IRON[1])

func _draw_rails(vp: Vector2, u: float, fy: float) -> void:
	var y: float = fy + u * 3.0
	var n: int = int(vp.x / (u * 6.0)) + 1
	for i in range(n):
		_px(float(i) * u * 6.0, y, u * 3.0, u * 3.0, WOOD[1])   # dormentes
		_px(float(i) * u * 6.0, y, u * 3.0, u, WOOD[2])
	_px(0, y, vp.x, u, IRON[1])
	_px(0, y + u * 2.0, vp.x, u, IRON[1])
	_px(0, y, vp.x, u * 0.5, IRON[2])

# Vagonete cheio de cristais andando nos trilhos.
func _draw_cart(vp: Vector2, u: float, fy: float) -> void:
	if _cart_wait > 0.0:
		return
	var x: float = roundf(_cart_x * vp.x / u) * u
	var y: float = fy + u * 2.0
	var bob: float = (u if int(_t * 8.0) % 2 == 0 else 0.0)
	var body := Rect2(x - u * 8.0, y - u * 9.0 - bob, u * 16.0, u * 7.0)
	# carga de cristais
	for k in range(5):
		var cx: float = body.position.x + u * float(2 + k * 3)
		var hgt: float = float([3, 5, 4, 6, 3][k])
		_px(cx, body.position.y - hgt * u, u * 2.0, hgt * u, CRYSTAL[0])
		_px(cx, body.position.y - hgt * u, u, hgt * u, CRYSTAL[1])
		_px(cx, body.position.y - hgt * u - u, u, u, Color(CRYSTAL[2], 0.5 + 0.5 * sin(_t * 3.0 + float(k))))
	_px(body.position.x, body.position.y, body.size.x, body.size.y, IRON[1])
	_px(body.position.x, body.position.y, body.size.x, u, IRON[2])
	_px(body.position.x + u, body.position.y + u * 2.0, body.size.x - u * 2.0, u, IRON[0])
	_px(body.position.x + u, body.position.y + u * 5.0, body.size.x - u * 2.0, u, IRON[0])
	for rx in [body.position.x + u, body.position.x + body.size.x - u * 2.0]:
		for ry in [body.position.y + u * 2.0, body.position.y + u * 5.0]:
			_px(rx, ry, u, u, IRON[2])   # rebites
	# rodas girando (raio alterna)
	var spin: int = int(_t * 10.0) % 2
	for wx in [x - u * 5.0, x + u * 3.0]:
		_px(wx, y - u * 2.0, u * 3.0, u * 3.0, IRON[0])
		_px(wx + u, y - u * (2.0 - float(spin)), u, u, IRON[2])

func _draw_drop(d: Dictionary, vp: Vector2, u: float, fy: float) -> void:
	if float(d["wait"]) > 0.0:
		return
	var x: float = roundf(float(d["x"]) * vp.x / u) * u
	if float(d["splash"]) >= 0.0:
		var k: float = (_t - float(d["splash"])) / 0.35
		var a: float = 0.7 * (1.0 - k)
		var spread: float = roundf(1.0 + k * 3.0) * u
		_px(x - spread, fy - u * (1.0 + roundf(sin(k * PI) * 2.0)), u, u, Color(DROP, a))
		_px(x + spread, fy - u * (1.0 + roundf(sin(k * PI) * 2.0)), u, u, Color(DROP, a))
		_px(x - u, fy, u * 3.0, u, Color(DROP, a * 0.6))
		return
	var y: float = roundf(float(d["y"]) * vp.y / u) * u
	_px(x, y, u, u * 2.0, Color(DROP, 0.75))
	_px(x, y - u, u, u, Color(DROP, 0.3))

# Lampião pendurado: corrente, armação de ferro, chama piscando e halo quente.
func _draw_lamp(l: Dictionary, vp: Vector2, u: float) -> void:
	var x0: float = roundf(float(l["x"]) * vp.x / u) * u
	var n: int = int(l["len"])
	var ang: float = sin(_t * 1.1 + float(l["ph"])) * 0.12
	var end := Vector2(x0, 0)
	for k in range(n):
		end = Vector2(x0 + roundf(sin(ang) * float(k)) * u, float(k) * u)
		_px(end.x, end.y, u, u, IRON[1] if k % 2 == 0 else IRON[0])
	var c := end + Vector2(0, u * 6.0)
	var flick: float = 0.8 + 0.2 * sin(_t * 9.0 + float(l["ph"])) * sin(_t * 5.3)
	_halo(c, 18.0, 16.0, u, LAMP, 0.03 * flick)
	_px(c.x - u, c.y - u * 6.0, u * 3.0, u, IRON[1])            # argola
	_px(c.x - u * 3.0, c.y - u * 5.0, u * 7.0, u, IRON[2])      # tampa
	_px(c.x - u * 2.0, c.y - u * 4.0, u * 5.0, u, IRON[1])
	_px(c.x - u * 3.0, c.y - u * 3.0, u, u * 6.0, IRON[1])      # armação
	_px(c.x + u * 3.0, c.y - u * 3.0, u, u * 6.0, IRON[1])
	_px(c.x - u * 2.0, c.y - u * 3.0, u * 5.0, u * 6.0, Color(LAMP, 0.5 * flick))   # vidro aceso
	_px(c.x - u * 2.0, c.y - u * 3.0, u, u * 6.0, Color(LAMP, 0.3 * flick))
	_px(c.x, c.y - u * 1.0, u, u * 3.0, Color(1.0, 0.95, 0.8, flick))               # chama
	_px(c.x - u, c.y, u * 3.0, u * 2.0, Color(1.0, 0.85, 0.5, 0.8 * flick))
	_px(c.x - u * 3.0, c.y + u * 3.0, u * 7.0, u, IRON[2])      # base
	_px(c.x - u * 2.0, c.y + u * 4.0, u * 5.0, u, IRON[1])

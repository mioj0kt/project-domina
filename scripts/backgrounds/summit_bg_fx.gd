class_name SummitBgFx
extends Node2D

# Fundo único dos duelos do Cume Congelado (por cima da vinheta do BiomeBackground,
# que já põe a aurora, a neve caindo e o vento):
#  - cordilheira ao longe, azulada e enevoada, com os topos nevados;
#  - o PICO do Último Montanhista no canto de baixo à esquerda (o marco do bioma,
#    como o farol na Costa), com a bandeira dele tremulando lá em cima e neve
#    soprando do cume nas rajadas;
#  - encostas com pinheiros cobertos de neve no meio;
#  - chão de neve na frente com pegadas até o acampamento: barraca com lampião
#    aceso (luz quente no meio do frio) e um varal de bandeirinhas ao vento.
# Luz vindo da esquerda, como nos outros biomas. As camadas fixas são pré-desenhadas
# em imagens na escala da arte (1 pixel = u).

const FAR := [Color("1a283c"), Color("24364e"), Color("4f6680"), Color("6f88a3")]     # corpo, luz, neve na sombra, neve no sol
const MID := [Color("142236"), Color("1d2f47"), Color("7f95ad"), Color("b9c9d8")]
const PINE := [Color("0f1b2b"), Color("17283d"), Color("8ea6bf")]
const SNOW := [Color("4f6680"), Color("6a819c"), Color("8ea6bf"), Color("c3d2de")]    # sombra, meio, sol, brilho
const ROCK := [Color("2a3346"), Color("3b4760")]
const TENT := [Color("8e3a2a"), Color("c4553a"), Color("e07a52")]
const LAMP := Color("ffcf6a")
const FLAG := [Color("a8343a"), Color("d14b4b")]
const PENNANTS := [Color("d14b4b"), Color("e0b84a"), Color("4fa36a"), Color("4a7fd1"), Color("e8e2d0")]
const POLE := Color("4a3a30")

var _t: float = 0.0
var _tex: Array = []
var _tex_key: Vector2 = Vector2.ZERO
var _peak_top: Vector2 = Vector2.ZERO      # cume do pico grande (pixels da arte)
var _tent_base: Vector2 = Vector2.ZERO
var _pole_top: Vector2 = Vector2.ZERO

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

static func _unit(vp: Vector2) -> float:
	return maxf(3.0, round(vp.y / 270.0))

func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(floorf(x), floorf(y), w, h), c)

func _gust() -> float:
	var p = get_parent()
	if p != null and "_gust" in p:
		return float(p._gust)
	return 0.0

func _draw() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var u: float = _unit(vp)
	_ensure_layers(vp, u)
	var sz: Vector2 = Vector2(_tex[0].get_width(), _tex[0].get_height()) * u
	draw_texture_rect(_tex[0], Rect2(Vector2.ZERO, sz), false)
	_draw_haze(vp, u)
	draw_texture_rect(_tex[1], Rect2(Vector2.ZERO, sz), false)
	_draw_spindrift(u)
	_draw_summit_flag(u)
	draw_texture_rect(_tex[2], Rect2(Vector2.ZERO, sz), false)
	_draw_camp(u)

# ------------------------------------------------------------------ camadas fixas
func _ensure_layers(vp: Vector2, u: float) -> void:
	if not _tex.is_empty() and _tex_key == vp:
		return
	_tex_key = vp
	var w: int = int(ceil(vp.x / u)) + 1
	var h: int = int(ceil(vp.y / u)) + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 4410
	_tex = [
		ImageTexture.create_from_image(_far_layer(w, h, rng)),
		ImageTexture.create_from_image(_mid_layer(w, h, rng)),
		ImageTexture.create_from_image(_front_layer(w, h, rng)),
	]

# Montanha feita de picos triangulares: para cada coluna, o pico mais alto manda.
# Neve no topo de cada pico (mais clara do lado esquerdo, que pega a luz).
func _range(img: Image, w: int, h: int, peaks: Array, cols: Array, snow_k: float) -> void:
	for x in range(w):
		var best_y: float = INF
		var best: Vector3 = Vector3.ZERO
		for p in peaks:
			var pk: Vector3 = p   # (x, y do topo, inclinação)
			var y: float = pk.y + absf(float(x) - pk.x) * pk.z
			if y < best_y:
				best_y = y
				best = pk
		var top: int = int(round(best_y))
		if top >= h:
			continue
		var lit: bool = float(x) <= best.x
		var height: float = float(h) - best.y
		var snow_line: float = best.y + height * snow_k + 2.0 * sin(float(x) * 0.7) + 1.5 * sin(float(x) * 0.23)
		for y in range(maxi(0, top), h):
			var c: Color
			if float(y) < snow_line:
				c = cols[3] if lit else cols[2]
				# franjas de neve escorrendo nas ravinas
				if float(y) > snow_line - 3.0 and (x * 7 + y) % 5 == 0:
					c = cols[1] if lit else cols[0]
			else:
				c = cols[1] if lit else cols[0]
				# veios de neve descendo das pontas da neve (curtos, só em algumas colunas)
				if x % 11 == 0 and float(y) < snow_line + 3.0 + float(x % 3):
					c = cols[2]
			img.set_pixel(x, y, c)

func _far_layer(w: int, h: int, rng: RandomNumberGenerator) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var peaks: Array = []
	var x: float = -20.0
	while x < float(w) + 20.0:
		peaks.append(Vector3(x, float(h) * rng.randf_range(0.81, 0.86), rng.randf_range(0.55, 0.9)))
		x += rng.randf_range(28.0, 52.0)
	_range(img, w, h, peaks, FAR, 0.12)
	return img

func _mid_layer(w: int, h: int, rng: RandomNumberGenerator) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	# o pico grande (marco) à esquerda: topo logo abaixo do painel de Leis
	_peak_top = Vector2(roundf(float(w) * 0.135), roundf(float(h) * 0.8))   # a bandeira fica abaixo do painel de Leis
	var peaks: Array = [Vector3(_peak_top.x, _peak_top.y, 0.62), Vector3(_peak_top.x + 34.0, _peak_top.y + 14.0, 0.8)]
	var x: float = float(w) * 0.3
	while x < float(w) + 20.0:
		peaks.append(Vector3(x, float(h) * rng.randf_range(0.84, 0.88), rng.randf_range(0.35, 0.55)))
		x += rng.randf_range(40.0, 70.0)
	peaks.append(Vector3(-30.0, float(h) * 0.86, 0.4))
	_range(img, w, h, peaks, MID, 0.2)
	# rochas aparecendo na neve do pico (pontos escuros no lado da sombra)
	for i in range(14):
		var rx: int = int(_peak_top.x) + rng.randi_range(-18, 24)
		var ry: int = int(_peak_top.y) + rng.randi_range(8, 30)
		if ry < h and img.get_pixel(rx, ry).a > 0.0:
			img.fill_rect(Rect2i(rx, ry, rng.randi_range(1, 3), 1), ROCK[0] if rx > int(_peak_top.x) else ROCK[1])
	# pinheiros nevados na parte de baixo das encostas
	for i in range(int(w / 7)):
		var px: int = rng.randi_range(0, w - 1)
		var top_y: int = -1
		for y in range(h):
			if img.get_pixel(px, y).a > 0.0:
				top_y = y
				break
		if top_y < 0 or top_y < int(float(h) * 0.83):
			continue
		_pine(img, px, top_y + rng.randi_range(4, 12), rng.randi_range(7, 13))
	return img

func _pine(img: Image, x: int, base: int, hgt: int) -> void:
	img.fill_rect(Rect2i(x, base - 2, 1, 2), PINE[0])
	for k in range(hgt):
		var y: int = base - 2 - k
		var hw: int = int(round(float(hgt - k) * 0.42))
		for dx in range(-hw, hw + 1):
			var c: Color = PINE[1] if dx < 0 else PINE[0]
			# neve em cima de cada camada de galhos
			if k % 3 == 2 and dx <= 0:
				c = PINE[2]
			img.set_pixel(clampi(x + dx, 0, img.get_width() - 1), clampi(y, 0, img.get_height() - 1), c)
	img.set_pixel(x, clampi(base - 2 - hgt, 0, img.get_height() - 1), PINE[2])

func _front_layer(w: int, h: int, rng: RandomNumberGenerator) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var gy: float = float(h) * 0.93
	for x in range(w):
		var top: int = int(round(gy - 2.0 * sin(float(x) * 0.03 + 0.5) - 1.0 * sin(float(x) * 0.11)))
		for y in range(top, h):
			var c: Color = SNOW[2] if y == top else (SNOW[1] if y < top + 3 else SNOW[0])
			img.set_pixel(x, y, c)
		if x % 17 == 3:
			img.set_pixel(x, top, SNOW[3])    # cristais de neve brilhando
	# montinhos de neve soprada
	for i in range(9):
		var mx: int = rng.randi_range(0, w - 1)
		var mw: int = rng.randi_range(6, 14)
		var top2: int = int(round(gy - 2.0 * sin(float(mx) * 0.03 + 0.5) - 1.0 * sin(float(mx) * 0.11)))
		for k in range(mw):
			var hh: int = int(round(sin(float(k) / float(mw) * PI) * 2.5))
			for y in range(top2 - hh, top2):
				img.set_pixel(clampi(mx + k, 0, w - 1), y, SNOW[2] if k < mw / 2 else SNOW[1])
	# acampamento à direita: base da barraca e pegadas vindo da esquerda até ela
	_tent_base = Vector2(roundf(float(w) * 0.885), roundf(gy))
	_pole_top = Vector2(roundf(float(w) * 0.965), roundf(gy) - 22.0)
	var x0: int = int(float(w) * 0.36)
	var x1: int = int(_tent_base.x) - 10
	var i2: int = 0
	for fx in range(x0, x1, 5):
		var ft: int = int(round(gy - 2.0 * sin(float(fx) * 0.03 + 0.5) - 1.0 * sin(float(fx) * 0.11)))
		var fy: int = ft + 2 + (1 if i2 % 2 == 0 else 0)
		img.fill_rect(Rect2i(fx, fy, 2, 1), SNOW[0])
		i2 += 1
	return img

# ------------------------------------------------------------------ névoa entre as camadas
func _draw_haze(vp: Vector2, u: float) -> void:
	var y0: float = roundf(vp.y * 0.84 / u) * u
	for k in range(4):
		_px(0, y0 + float(k) * u * 3.0, vp.x, u * 3.0, Color(0.62, 0.72, 0.84, 0.05 + 0.015 * float(k)))
	# fiapos de nuvem baixa andando
	for k in range(8):
		var w: float = float(22 + (k * 9) % 18) * u
		var x: float = fposmod(float(k) * vp.x / 8.0 + _t * (5.0 + float(k % 3) * 2.0), vp.x + w * 2.0) - w
		var y: float = y0 + float((k * 5) % 7) * u
		_px(x, y, w, u * 2.0, Color(0.85, 0.9, 0.96, 0.07))
		_px(x + u * 4.0, y - u, w - u * 8.0, u, Color(0.85, 0.9, 0.96, 0.05))

# ------------------------------------------------------------------ cume: bandeira e neve soprada
func _draw_summit_flag(u: float) -> void:
	var top := _peak_top * u
	# mastro fincado no cume
	_px(top.x, top.y - u * 11.0, u, u * 11.0, POLE)
	_px(top.x - u, top.y - u, u * 3.0, u, POLE)
	# bandeira tremulando (3 quadros de ondulação)
	var ph: int = int(_t * 6.0) % 3
	for col in range(9):
		var wave: int = [0, 1, 0, -1][(col + ph) % 4]
		var x: float = top.x + u * float(1 + col)
		var y: float = top.y - u * float(11 - wave)
		var h: float = 5.0 - float(col) * 0.22
		_px(x, y, u, u * roundf(h), FLAG[1] if col < 5 else FLAG[0])
		if col == 3:
			_px(x, y + u * 2.0, u, u, Color("f4f7fa"))   # o emblema (pontinho branco)
	# picareta/estrela do montanhista: um pontinho dourado na ponta do mastro
	_px(top.x, top.y - u * 12.0, u, u, LAMP)

func _draw_spindrift(u: float) -> void:
	# neve soprada do cume: sempre um pouco, bem mais nas rajadas
	var g: float = 0.25 + _gust()
	for i in range(26):
		var life: float = fmod(_t * (0.5 + 0.15 * float(i % 4)) + float(i) * 0.173, 1.0)
		var x: float = _peak_top.x + 1.0 + life * (30.0 + 10.0 * float(i % 3)) * g
		var y: float = _peak_top.y + 1.0 - sin(life * PI) * (3.0 + float(i % 3)) + life * 6.0 + float(i % 4)
		var a: float = (1.0 - life) * clampf(g, 0.0, 1.0) * 0.7
		_px(roundf(x) * u, roundf(y) * u, u, u, Color(SNOW[3], a))

# ------------------------------------------------------------------ acampamento
func _draw_camp(u: float) -> void:
	var b := _tent_base * u
	var flick: float = 0.8 + 0.2 * sin(_t * 9.0) * sin(_t * 5.3)
	# halo quente em degraus
	for k in range(4, 0, -1):
		var r: float = float(6 + k * 5)
		var rows: int = int(r / 2.0)
		for j in range(-rows, rows + 1):
			var hw: float = floorf(r * sqrt(maxf(0.0, 1.0 - pow(float(j) / (float(rows) + 0.5), 2.0))))
			_px(b.x - hw * u, b.y - u * 6.0 + float(j) * u * 2.0, hw * 2.0 * u, u * 2.0, Color(LAMP, 0.028 * flick))
	# barraca: triângulo de lona, lado esquerdo no sol, porta aberta com luz dentro
	var th: int = 12
	for k in range(th):
		var y: float = b.y - float(k + 1) * u
		var hw: int = int(round(float(th - k) * 0.95))
		_px(b.x - float(hw) * u, y, float(hw) * u, u, TENT[2] if k < th - 2 else TENT[1])
		_px(b.x, y, float(hw) * u, u, TENT[0])
		# neve no topo da lona
		if k >= th - 3:
			_px(b.x - float(hw) * u, y, float(hw) * u, u, SNOW[2])
	# porta (triângulo de luz)
	for k in range(6):
		var hw2: int = int(round(float(6 - k) * 0.5))
		_px(b.x - float(hw2) * u, b.y - float(k + 1) * u, float(hw2 * 2 + 1) * u, u, Color(LAMP, 0.85 * flick) if k < 5 else TENT[0])
	# estacas e corda
	_px(b.x - u * 14.0, b.y - u, u, u * 2.0, POLE)
	_px(b.x + u * 13.0, b.y - u, u, u * 2.0, POLE)
	# lampião pendurado na frente
	var lx: float = b.x - u * 16.0
	_px(lx, b.y - u * 9.0, u, u * 9.0, POLE)
	_px(lx - u, b.y - u * 9.0, u * 3.0, u, POLE)
	_px(lx + u, b.y - u * 8.0, u, u * 2.0, Color(LAMP, flick))
	_px(lx + u, b.y - u * 6.0, u, u, Color(1.0, 0.95, 0.8, flick))
	# varal de bandeirinhas da barraca até o mastro, balançando ao vento
	var pt := _pole_top * u
	_px(pt.x, pt.y, u, b.y - pt.y, POLE)
	var a := b + Vector2(0, -u * float(th))
	var n: int = 9
	var g: float = _gust()
	for i in range(n + 1):
		var k2: float = float(i) / float(n)
		var p: Vector2 = a.lerp(pt, k2)
		p.y += sin(k2 * PI) * u * 4.0      # a corda faz barriga
		_px(roundf(p.x / u) * u, roundf(p.y / u) * u, u, u, Color(0.3, 0.26, 0.24))
		if i > 0 and i < n:
			var sway: float = roundf(sin(_t * 3.0 + float(i)) * (0.6 + g)) * u
			var c: Color = PENNANTS[i % PENNANTS.size()]
			var q := Vector2(roundf(p.x / u) * u, roundf(p.y / u) * u + u)
			_px(q.x - u, q.y, u * 3.0, u, c)
			_px(q.x + sway * 0.5, q.y + u, u * 2.0 - absf(sway) * 0.0, u, c)
			_px(q.x + sway, q.y + u * 2.0, u, u, c)

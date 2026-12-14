class_name DesertBgFx
extends Node2D

# Fundo único dos duelos do Deserto (por cima da vinheta do BiomeBackground):
#  - céu de noite com estrelas piscando no alto e, às vezes, uma estrela cadente;
#  - a pirâmide do Faraó (a do mapa, na versão de longe) atrás da duna do fundo, sombreada
#    pelo luar (a face virada para a lua clara, a outra no escuro), e a lua crescente;
#  - três camadas de dunas, com a crista clareada pelo luar;
#  - torres enterradas e monólitos (os mesmos sprites do tabuleiro/mapa do Deserto)
#    nas dunas do fundo e do meio, escurecidos pelo luar conforme a distância;
#  - cactos, uma coluna meio enterrada e ossos na duna da frente;
#  - areia soprando das cristas quando vem a rajada (o mesmo vento do BiomeBackground).
# As dunas são pré-desenhadas em imagens na escala da arte (1 pixel = u).

const STAR := Color("f2e6c4")
const MOON := Color("efe2b8")
const DUNES := [
	[Color("3e2e22"), Color("54402d")],    # fundo: corpo, crista
	[Color("33251b"), Color("6e5636")],    # meio
	[Color("261b14"), Color("8a6d44")],    # frente
]
const PYR := [Color("2e231a"), Color("4d3b2a"), Color("1f1812")]   # face clara, face no luar, sombra
const CACTUS := [Color("1c2418"), Color("2c3a24")]
const STONE := [Color("4a3d30"), Color("6b5a44"), Color("2a221a")]
const BONE := Color("bfb39a")
const SAND_FLY := Color("ecd49a")

var _t: float = 0.0
var _tex: Array = []
var _tex_key: Vector2 = Vector2.ZERO
var _stars: Array = []
var _shoot: Dictionary = {}
var _shoot_next: float = 4.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	for i in range(70):
		# só onde o céu aparece: faixa do alto e os vãos entre os painéis e o tabuleiro
		var x: float = rng.randf()
		var y: float = rng.randf_range(0.0, 0.16) if i < 50 else rng.randf_range(0.16, 0.7)
		if i >= 50:
			x = [rng.randf_range(0.25, 0.29), rng.randf_range(0.71, 0.75)][i % 2]
		_stars.append({"x": x, "y": y, "ph": rng.randf() * TAU, "big": i % 9 == 0})

func _process(delta: float) -> void:
	_t += delta
	if _t >= _shoot_next:
		_shoot = {"t0": _t, "x": randf_range(0.1, 0.8), "y": randf_range(0.01, 0.08), "dir": 1.0 if randf() < 0.5 else -1.0}
		_shoot_next = _t + randf_range(7.0, 16.0)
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

# Superfície da duna `lyr` na coluna x (pixels da arte) -> y (pixels da arte).
static func _dune_y(lyr: int, x: float, h: int) -> float:
	var base: float = float(h) * [0.835, 0.885, 0.935][lyr]
	var a1: float = [5.0, 6.0, 4.0][lyr]
	var w1: float = [0.021, 0.016, 0.026][lyr]
	var p1: float = [0.4, 2.2, 4.1][lyr]
	return roundf(base - a1 * sin(x * w1 + p1) - 2.0 * sin(x * w1 * 2.7 + p1 * 1.9))

func _draw() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var u: float = _unit(vp)
	_ensure_layers(vp, u)
	var h: int = int(ceil(vp.y / u)) + 1
	_draw_stars(vp, u)
	_draw_shooting_star(vp, u)
	_draw_moon(vp, u)
	var sz: Vector2 = Vector2(_tex[0].get_width(), _tex[0].get_height()) * u
	_draw_pyramids(vp, u, h)                 # atrás de todas as dunas
	draw_texture_rect(_tex[0], Rect2(Vector2.ZERO, sz), false)
	_draw_ruins(vp, u, h, 0)                 # torres e monólitos na duna do fundo
	draw_texture_rect(_tex[1], Rect2(Vector2.ZERO, sz), false)
	_draw_ruins(vp, u, h, 1)                 # e na do meio
	draw_texture_rect(_tex[2], Rect2(Vector2.ZERO, sz), false)
	_draw_sand_blow(vp, u, h)

# ------------------------------------------------------------------ dunas
func _ensure_layers(vp: Vector2, u: float) -> void:
	if not _tex.is_empty() and _tex_key == vp:
		return
	_tex_key = vp
	var w: int = int(ceil(vp.x / u)) + 1
	var h: int = int(ceil(vp.y / u)) + 1
	_tex = []
	for lyr in range(3):
		_tex.append(ImageTexture.create_from_image(_dune_layer(w, h, lyr)))

func _dune_layer(w: int, h: int, lyr: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var body: Color = DUNES[lyr][0]
	var rim: Color = DUNES[lyr][1]
	for x in range(w):
		var y: int = int(_dune_y(lyr, float(x), h))
		var prev: int = int(_dune_y(lyr, float(x - 1), h))
		img.fill_rect(Rect2i(x, y, 1, h - y), body)
		# crista no luar: a encosta que sobe para a esquerda fica clara
		img.set_pixel(x, y, rim)
		if y < prev:
			img.set_pixel(x, mini(h - 1, y + 1), rim.lerp(body, 0.5))
	# marcas do vento (riscos claros) nas dunas do meio e da frente
	if lyr >= 1:
		var rng := RandomNumberGenerator.new()
		rng.seed = 300 + lyr
		for i in range(int(w / 9)):
			var rx: int = rng.randi_range(0, w)
			var top: int = int(_dune_y(lyr, float(rx), h))
			var ry: int = top + rng.randi_range(3, maxi(4, h - top - 2))
			if ry < h:
				img.fill_rect(Rect2i(rx, ry, rng.randi_range(3, 7), 1), body.lerp(rim, 0.35))
	if lyr == 1:
		for cx in [0.3, 0.69, 0.96]:
			_cactus(img, int(w * cx), int(_dune_y(1, float(int(w * cx)), h)) + 1, int(cx * 100.0))
	if lyr == 2:
		_column(img, int(w * 0.805), int(_dune_y(2, float(int(w * 0.805)), h)) + 2)
		_bones(img, int(w * 0.24), int(_dune_y(2, float(int(w * 0.24)), h)) + 2)
	return img

func _cactus(img: Image, x: int, base: int, seed_k: int) -> void:
	var hgt: int = 16 + seed_k % 7
	img.fill_rect(Rect2i(x, base - hgt, 3, hgt), CACTUS[0])
	img.fill_rect(Rect2i(x, base - hgt, 1, hgt), CACTUS[1])
	# braços
	var ay: int = base - hgt + 6
	img.fill_rect(Rect2i(x - 4, ay, 4, 2), CACTUS[0])
	img.fill_rect(Rect2i(x - 4, ay - 5, 2, 5), CACTUS[0])
	img.fill_rect(Rect2i(x - 4, ay - 5, 1, 5), CACTUS[1])
	var by: int = base - hgt + 9 + seed_k % 3
	img.fill_rect(Rect2i(x + 3, by, 3, 2), CACTUS[0])
	img.fill_rect(Rect2i(x + 4, by - 4, 2, 4), CACTUS[0])

func _column(img: Image, x: int, base: int) -> void:
	# coluna quebrada, inclinada, meio enterrada
	for k in range(14):
		var lx: int = x + k / 5
		img.fill_rect(Rect2i(lx, base - k, 5, 1), STONE[0])
		img.set_pixel(lx, base - k, STONE[1])
		if k % 4 == 1:
			img.set_pixel(lx + 2, base - k, STONE[2])
	img.fill_rect(Rect2i(x + 1, base - 15, 6, 2), STONE[1])   # pedaço do capitel
	img.fill_rect(Rect2i(x + 9, base - 1, 4, 2), STONE[0])     # caco caído

func _bones(img: Image, x: int, base: int) -> void:
	# crânio de boi e dois ossos
	img.fill_rect(Rect2i(x, base - 3, 4, 3), BONE)
	img.set_pixel(x + 1, base - 2, Color("3a2e22"))
	img.set_pixel(x + 3, base - 2, Color("3a2e22"))
	img.fill_rect(Rect2i(x - 2, base - 4, 2, 1), BONE)
	img.fill_rect(Rect2i(x + 4, base - 4, 2, 1), BONE)
	img.set_pixel(x - 3, base - 5, BONE)
	img.set_pixel(x + 6, base - 5, BONE)
	img.fill_rect(Rect2i(x + 8, base - 1, 5, 1), BONE.darkened(0.15))
	img.fill_rect(Rect2i(x + 10, base - 2, 1, 1), BONE.darkened(0.15))

# ------------------------------------------------------------------ céu
func _draw_stars(vp: Vector2, u: float) -> void:
	for s in _stars:
		var k: float = 0.5 + 0.5 * sin(_t * (0.8 + fmod(float(s["ph"]), 1.0)) + float(s["ph"]))
		var x: float = roundf(float(s["x"]) * vp.x / u) * u
		var y: float = roundf(float(s["y"]) * vp.y / u) * u
		var c := Color(STAR, 0.25 + 0.6 * k)
		_px(x, y, u, u, c)
		if bool(s["big"]) and k > 0.6:
			_px(x - u, y, u, u, Color(STAR, 0.3 * k))
			_px(x + u, y, u, u, Color(STAR, 0.3 * k))
			_px(x, y - u, u, u, Color(STAR, 0.3 * k))
			_px(x, y + u, u, u, Color(STAR, 0.3 * k))

func _draw_shooting_star(vp: Vector2, u: float) -> void:
	if _shoot.is_empty():
		return
	var k: float = (_t - float(_shoot["t0"])) / 0.9
	if k > 1.0:
		return
	var head := Vector2(float(_shoot["x"]) * vp.x + float(_shoot["dir"]) * k * vp.x * 0.18, float(_shoot["y"]) * vp.y + k * vp.y * 0.06)
	var fade: float = sin(k * PI)
	for j in range(10):
		var p: Vector2 = head - Vector2(float(_shoot["dir"]) * float(j) * u * 2.0, float(j) * u * 0.6)
		_px(roundf(p.x / u) * u, roundf(p.y / u) * u, u * 2.0, u, Color(STAR, fade * (1.0 - float(j) / 10.0)))

func _moon_center(vp: Vector2, u: float) -> Vector2:
	return Vector2(roundf(vp.x * 0.262 / u) * u, roundf(vp.y * 0.79 / u) * u)

func _draw_moon(vp: Vector2, u: float) -> void:
	var c: Vector2 = _moon_center(vp, u)
	var r: int = 8
	for k in range(3, 0, -1):
		var rr: int = r + k * 3
		for yy in range(-rr, rr + 1, 2):
			var hw: float = floorf(sqrt(float(rr * rr - yy * yy)))
			_px(c.x - hw * u, c.y + float(yy) * u, hw * 2.0 * u, u * 2.0, Color(MOON, 0.03 * (4.0 - float(k))))
	# crescente: disco claro menos um disco deslocado
	for yy in range(-r, r + 1):
		var hw2: float = floorf(sqrt(float(r * r - yy * yy)))
		var cut_y: float = float(yy) + 1.0
		var cut_hw: float = floorf(sqrt(maxf(0.0, float(r * r) - cut_y * cut_y)))
		var x0: float = -hw2
		var x1: float = minf(hw2, 3.0 - cut_hw)   # o disco de corte fica 3 px à direita
		if cut_hw == 0.0:
			x1 = hw2
		if x1 > x0:
			_px(c.x + x0 * u, c.y + float(yy) * u, (x1 - x0) * u, u, MOON)

# A pirâmide do Faraó, na versão de longe do sprite do mapa, atrás da duna do fundo
# (o pé some na areia). O sprite é espelhado para a face clara ficar virada para a
# lua (à direita) e recolorido pela luz de cada pixel numa rampa noturna: face no
# luar ameixa-azulada clara, face na sombra quase preta, ouro do topo um bronze
# apagado; sem portal, placas ou coroa (não se vê de longe). O ouro cintila bem de leve.
const PYRAMID_TEX := "res://assets/sprites/biomas/deserto/fundo/piramide_longe.png"
const PYRAMID_APEX_X := 32.0      # no sprite espelhado (64 de largura, ápice em 31)
# cores no luar: face na sombra (2), face virada para a lua (3), ouro apagado (sombra/luz)
const PYR_SHADOW := [Color("19141d"), Color("221b28")]
const PYR_LIT := [Color("372d3e"), Color("463a4c"), Color("5a4c5c")]
const PYR_GOLD := [Color("3b2e28"), Color("5e4a3a")]
var _pyr: Texture2D = null

# Redesenha a pirâmide de longe só pela silhueta do sprite: de longe e de noite não
# se vê portal, placa nem coroa, só as duas faces e os degraus.
#  - face da esquerda: na sombra; face da direita: virada para a lua;
#  - o topo de cada fiada (onde a silhueta alarga) pega uma quina mais clara;
#  - as fiadas de cima são o ouro apagado.
func _night_pyramid() -> Texture2D:
	var src: Image = (load(PYRAMID_TEX) as Texture2D).get_image()
	src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var w: int = src.get_width()
	var hh: int = src.get_height()
	var out := Image.create(w, hh, false, Image.FORMAT_RGBA8)
	var top: int = -1
	var prev_w: int = 0
	var course_top := {}
	for y in range(hh):
		var x0: int = -1
		var x1: int = -1
		for x in range(w):
			if src.get_pixel(x, y).a >= 0.5:
				if x0 < 0: x0 = x
				x1 = x
		if x0 < 0:
			continue
		if top < 0: top = y
		var ww: int = x1 - x0
		course_top[y] = ww > prev_w + 1    # a fiada alargou: começo de degrau
		prev_w = ww
	var apex_x: float = float(w - 1 - 31)          # ápice do sprite (espelhado)
	for y in range(hh):
		for x in range(w):
			if src.get_pixel(x, y).a < 0.5:
				continue
			var depth: int = y - top
			var ridge: float = apex_x - float(depth) * 0.12
			var lit: bool = float(x) >= ridge
			var edge: bool = course_top.get(y, false)
			var col: Color
			if depth < 9:
				col = PYR_GOLD[1] if lit else PYR_GOLD[0]
			elif lit:
				col = PYR_LIT[1] if edge else PYR_LIT[0]
				if edge and float(x) > ridge + float(depth) * 0.55: col = PYR_LIT[2]   # quina de fora no luar
			else:
				col = PYR_SHADOW[1] if edge else PYR_SHADOW[0]
			out.set_pixel(x, y, col)
	return ImageTexture.create_from_image(out)

func _draw_pyramids(vp: Vector2, u: float, h: int) -> void:
	if _pyr == null:
		if not ResourceLoader.exists(PYRAMID_TEX):
			return
		_pyr = _night_pyramid()
	var sz: Vector2 = _pyr.get_size() * u
	var cx: float = roundf(vp.x * 0.13 / u)
	# bem ao fundo: o topo logo abaixo do painel de Leis e o resto afundado atrás da
	# duna do fundo (nunca acima disso, para o painel não cobrir o ápice)
	var ground: float = _dune_y(0, cx, h) + 7.0
	var top_y: float = maxf(ground - float(_pyr.get_height()), roundf(vp.y * 0.75 / u))
	var pos := Vector2((cx - floorf(_pyr.get_width() / 2.0)) * u, top_y * u)
	draw_texture_rect(_pyr, Rect2(pos, sz), false)
	# cintilar no ápice
	var ph: float = fmod(_t, 9.0)
	if ph < 0.6:
		var a: float = sin(ph / 0.6 * PI) * 0.3
		var ap := pos + Vector2(PYRAMID_APEX_X * u, 0.0)
		_px(ap.x, ap.y, u, u, Color(1.0, 0.94, 0.72, a))
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_px(ap.x + d.x * u, ap.y + d.y * u, u, u, Color(1.0, 0.94, 0.72, a * 0.5))

# Torres enterradas e monólitos: os mesmos sprites das casas do Deserto no mapa e
# no tabuleiro, fincados nas dunas. O pé de areia afunda na duna; quanto mais
# longe, mais escuro e azulado (luar). Ficam fora do miolo da tela (tabuleiro) e
# longe da pirâmide, da lua, dos cactos, da coluna e dos ossos.
const RUIN_DIR := "res://assets/sprites/biomas/deserto/tabuleiro/"
const RUINS := [
	# [duna, x (fração da tela), sprite, afunda (px da arte)]
	[0, 0.04, "torres/torre_enterrada_2_chao_escuro", 6],
	[0, 0.205, "monolitos/monolito_4_chao_escuro", 8],
	[0, 0.835, "torres/torre_enterrada_2_chao_escuro", 7],
	[0, 0.955, "monolitos/monolito_12_chao_escuro", 9],
	[1, 0.085, "monolitos/monolito_5_chao_escuro", 5],
	[1, 0.235, "torres/torre_enterrada_4_chao_escuro", 3],
	[1, 0.775, "monolitos/monolito_2_chao_escuro", 4],
	[1, 0.9, "monolitos/monolito_5_chao_escuro", 5],
]
# pedra no luar: duna do fundo mais escura e azulada que a do meio
const RUIN_TINT := [Color(0.42, 0.39, 0.52), Color(0.6, 0.56, 0.7)]
# tamanho perto do cacto e da pirâmide: os sprites do tabuleiro são grandes para o fundo
const RUIN_SCALE := [0.36, 0.5]
var _ruin_tex := {}

# A areia clara do pé do sprite vira a areia da duna onde ele está (corpo e crista);
# a pedra é escurecida pelo luar.
func _night_ruin(path: String, lyr: int) -> Texture2D:
	var img: Image = (load(path) as Texture2D).get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var k: float = RUIN_SCALE[lyr]
	img.resize(maxi(4, int(round(img.get_width() * k))), maxi(4, int(round(img.get_height() * k))), Image.INTERPOLATE_NEAREST)
	var tint: Color = RUIN_TINT[lyr]
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var sand: bool = c.r > 0.55 and c.g > 0.5 and c.r >= c.b - 0.02
			var above_empty: bool = y == 0 or img.get_pixel(x, y - 1).a < 0.5
			if sand and y > img.get_height() / 2:
				img.set_pixel(x, y, DUNES[lyr][1] if above_empty else DUNES[lyr][0])
			else:
				img.set_pixel(x, y, Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, 1.0))
	return ImageTexture.create_from_image(img)

func _draw_ruins(vp: Vector2, u: float, h: int, lyr: int) -> void:
	var top_min: float = roundf(vp.y * 0.75 / u)   # nada passa por cima da borda dos painéis
	for r in RUINS:
		if int(r[0]) != lyr:
			continue
		var path: String = RUIN_DIR + String(r[2]) + ".png"
		var key: String = path + str(lyr)
		if not _ruin_tex.has(key):
			_ruin_tex[key] = _night_ruin(path, lyr) if ResourceLoader.exists(path) else null
		var tex: Texture2D = _ruin_tex[key]
		if tex == null:
			continue
		var cx: float = roundf(float(r[1]) * vp.x / u)
		var ground: float = _dune_y(lyr, cx, h) + roundf(float(r[3]) * RUIN_SCALE[lyr])
		var top: float = maxf(ground - float(tex.get_height()), top_min)   # afunda mais se precisar
		var pos := Vector2((cx - floorf(tex.get_width() / 2.0)) * u, top * u)
		draw_texture_rect(tex, Rect2(pos, tex.get_size() * u), false)

# Areia soprando das cristas da duna da frente nas rajadas.
func _draw_sand_blow(vp: Vector2, u: float, h: int) -> void:
	var g: float = _gust()
	if g < 0.08:
		return
	var w_art: float = vp.x / u
	for i in range(60):
		var hx: float = fposmod(float(i) * 0.618034 * w_art, w_art)
		var life: float = fmod(_t * (0.9 + 0.3 * float(i % 4)) + float(i) * 0.37, 1.0)
		var cy: float = _dune_y(2, hx, h)
		var x: float = hx + life * (18.0 + 8.0 * float(i % 3)) * (0.5 + g)
		var y: float = cy - 1.0 - sin(life * PI) * 4.0 + life * 2.0
		var a: float = g * 0.55 * (1.0 - life)
		_px(roundf(x) * u, roundf(y) * u, u, u, Color(SAND_FLY, a))

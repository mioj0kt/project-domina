class_name ForestDuelBgFx
extends Node2D

# Fundo único dos duelos da Floresta (por cima da vinheta do BiomeBackground):
#  - a lua cheia no alto (entre o placar e a mão do inimigo) e fachos de luar
#    caindo na diagonal;
#  - bruma rasteira passando entre as árvores do fundo e as do meio;
#  - três camadas de mata embaixo (pinheiros e copas redondas ao fundo, mata mais
#    escura no meio, chão com tufos de capim balançando na frente);
#  - cipós pendurados no alto, balançando;
#  - cogumelos vermelhos de pintas creme no chão (os mesmos das casas do tabuleiro), no luar;
#  - um laguinho com vitórias-régias e o sapo: uma peça de damas verde com olhos de
#    sapo, que pisca e pula de folha em folha.
# Sombreamento das árvores: luz da lua vindo de cima à esquerda. Cada copa é um
# cacho de bolas e cada pinheiro uma pilha de camadas; a borda de cima/esquerda de
# cada parte acende (com uma faixa pontilhada de transição), a de baixo/direita
# escurece, e a parte que fica embaixo de outra leva a sombra dela.
# As camadas de mata são pré-desenhadas em imagens na escala da arte (1 pixel = u)
# e só desenhadas ampliadas, sem filtro.

const MOON := Color("e9e4c8")
const MOON_DK := Color("c9c3a2")
const MOON_GLOW := Color("cfe3c0")
const BACK := [Color("1a2e24"), Color("2c4a36")]     # mata do fundo: corpo, luz da lua na borda
const MID := [Color("0f1d16"), Color("1f3527")]
const FRONT := [Color("0a120e"), Color("142219")]
const GRASS := [Color("1d3324"), Color("2c4a33")]
const VINE := Color("223d2b")
const LEAF := [Color("2f5638"), Color("3f6b3a")]
# cogumelo da Floresta (paleta de biomas/floresta/tabuleiro/cogumelos), já no luar
const SHROOM := [Color("a03c46"), Color("7a2e3a"), Color("561f2c"), Color("ebe6e9"), Color("c8bfc6"), Color("8e8592")]   # chapéu luz/corpo/sombra, pinta, pé, pé sombra
const SHROOM_NIGHT := Color(0.78, 0.76, 0.88)
const WATER := [Color("0f2422"), Color("173633")]
const PAD := [Color("2e5a34"), Color("3f7a45")]
const FROG := [Color("3f7a3c"), Color("5d9d4c"), Color("d9a441"), Color("2a5530"), Color("8cc46a")]   # lado, topo, olho, sombra, brilho

var _t: float = 0.0
var _tex: Array = []            # [fundo, meio, frente] (ImageTexture)
var _tex_key: Vector2 = Vector2.ZERO
var _vines: Array = []          # {x (fração), len, ph}
var _shrooms: Array = []        # {x (fração), n, ph}
var _frog_pad: int = 1
var _frog_from: int = 1
var _frog_t0: float = -10.0
var _frog_next: float = 5.0

const PADS := [Vector2(-9, 0), Vector2(1, 2), Vector2(10, -1)]   # vitórias-régias (pixels da arte, relativas ao lago)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	for x in [0.015, 0.06, 0.11, 0.255, 0.275, 0.725, 0.745, 0.9, 0.95, 0.985]:
		_vines.append({"x": x, "len": rng.randi_range(8, 24), "ph": rng.randf() * TAU})
	for x in [0.035, 0.205, 0.275, 0.735, 0.79]:
		_shrooms.append({"x": x, "n": rng.randi_range(2, 4), "ph": rng.randf() * TAU})

func _process(delta: float) -> void:
	_t += delta
	# o sapo pula de vez em quando para outra folha
	if _t >= _frog_next:
		_frog_from = _frog_pad
		var nxt: int = randi() % PADS.size()
		if nxt == _frog_pad:
			nxt = (nxt + 1) % PADS.size()
		_frog_pad = nxt
		_frog_t0 = _t
		_frog_next = _t + randf_range(5.0, 11.0)
	queue_redraw()

static func _unit(vp: Vector2) -> float:
	return maxf(3.0, round(vp.y / 270.0))

func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(floorf(x), floorf(y), w, h), c)

func _draw() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var u: float = _unit(vp)
	_ensure_layers(vp, u)
	_draw_moon(vp, u)
	_draw_shafts(vp, u)
	var sz: Vector2 = Vector2(_tex[0].get_width(), _tex[0].get_height()) * u
	draw_texture_rect(_tex[0], Rect2(Vector2.ZERO, sz), false)
	_draw_mist(vp, u)
	draw_texture_rect(_tex[1], Rect2(Vector2.ZERO, sz), false)
	draw_texture_rect(_tex[2], Rect2(Vector2.ZERO, sz), false)
	_draw_grass(vp, u)
	for s in _shrooms:
		_draw_shroom_cluster(s, vp, u)
	_draw_pond(vp, u)
	for v in _vines:
		_draw_vine(v, vp, u)

# ------------------------------------------------------------------ camadas de mata
func _ground_y(vp: Vector2, u: float) -> float:
	return roundf(vp.y * 0.915 / u)          # topo do chão da frente (em pixels da arte)

func _ensure_layers(vp: Vector2, u: float) -> void:
	if not _tex.is_empty() and _tex_key == vp:
		return
	_tex_key = vp
	var w: int = int(ceil(vp.x / u)) + 1
	var h: int = int(ceil(vp.y / u)) + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	_tex = [
		ImageTexture.create_from_image(_tree_layer(w, h, rng, int(h * 0.80), 0.72, BACK, 1.0)),
		ImageTexture.create_from_image(_tree_layer(w, h, rng, int(h * 0.86), 0.85, MID, 1.25)),
		ImageTexture.create_from_image(_front_layer(w, h, rng, int(_ground_y(vp, u)))),
	]

# Fileira de árvores: pinheiros (camadas em escadinha) e copas redondas (cacho de
# bolas), todos enraizados em `base`. Primeiro cada parte vira um "id" numa grade (as
# de trás com id menor); depois o sombreamento olha os vizinhos de cada pixel:
#  - em cima/esquerda vazio ou de uma parte de TRÁS: borda acesa pelo luar (e uma
#    faixa pontilhada logo depois);
#  - em cima/esquerda uma parte da FRENTE: sombra que ela joga;
#  - embaixo/direita fora da parte: borda escura.
func _tree_layer(w: int, h: int, rng: RandomNumberGenerator, base: int, density: float, cols: Array, scale: float) -> Image:
	var ids := PackedInt32Array()
	ids.resize(w * h)
	ids.fill(0)
	var trunk := {}          # id -> true (troncos: cor própria)
	var nid: int = 1
	for yy in range(base, h):
		for xx in range(w):
			ids[yy * w + xx] = -1
	var x: int = -6
	while x < w + 6:
		var kind: int = rng.randi() % 3
		var th: int = int(rng.randi_range(14, 30) * scale)
		if kind == 0:
			# copa redonda: tronco + cacho de 3 ou 4 bolas (as de baixo primeiro)
			var r: int = int(rng.randi_range(6, 10) * scale)
			var cy: int = base - th + r
			_fill_rect_id(ids, w, h, x - 1, cy, 3, base - cy, nid)
			trunk[nid] = true
			nid += 1
			var blobs: Array = [
				[x - int(r * 0.55), cy + int(r * 0.35), int(r * 0.62)],
				[x + int(r * 0.6), cy + int(r * 0.3), int(r * 0.58)],
				[x, cy - int(r * 0.1), int(r * 0.78)],
			]
			if rng.randf() < 0.5:
				blobs.append([x - int(r * 0.25), cy - int(r * 0.55), int(r * 0.5)])
			for bl in blobs:
				_fill_blob_id(ids, w, h, bl[0], bl[1], maxi(2, bl[2]), nid, rng)
				nid += 1
			x += int(r * 1.6 * density) + rng.randi_range(1, 4)
		else:
			# pinheiro: 3 ou 4 camadas que afinam para cima (a de baixo primeiro)
			var tiers: int = 3 + rng.randi() % 2
			var hw0: int = int(rng.randi_range(5, 8) * scale)
			var y: int = base
			_fill_rect_id(ids, w, h, x, base - th / 3, 2, th / 3, nid)
			trunk[nid] = true
			nid += 1
			for t in range(tiers):
				var tier_h: int = int(th / float(tiers)) + 2
				var hwt: int = maxi(2, hw0 - t * 2)
				for k in range(tier_h):
					var ww: int = int(round(lerpf(float(hwt), 0.0, float(k) / float(tier_h))))
					var yy2: int = y - int(th * 0.25) - k
					_fill_rect_id(ids, w, h, x - ww, yy2, ww * 2 + 2, 1, nid)
				nid += 1
				y -= int(tier_h * 0.7)
			x += int(hw0 * 1.5 * density) + rng.randi_range(1, 5)
	# sombreamento
	var body: Color = cols[0]
	var rim: Color = cols[1]
	var dark: Color = body.darkened(0.32)
	var bark: Color = body.darkened(0.12).lerp(Color("2b231b"), 0.35)
	var bark_lit: Color = bark.lerp(rim, 0.45)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for yy in range(h):
		for xx in range(w):
			var id: int = ids[yy * w + xx]
			if id == 0:
				continue
			if id < 0:
				img.set_pixel(xx, yy, body)
				continue
			var ul: int = _id_at(ids, w, h, xx - 1, yy - 1)
			var up: int = _id_at(ids, w, h, xx, yy - 1)
			var ul2: int = _id_at(ids, w, h, xx - 2, yy - 2)
			var dr: int = _id_at(ids, w, h, xx + 1, yy + 1)
			var c: Color = body
			if trunk.has(id):
				var lft: int = _id_at(ids, w, h, xx - 1, yy)
				c = bark_lit if (lft != id and lft < id) else bark
				img.set_pixel(xx, yy, c)
				continue
			var front_above: bool = (ul > id or up > id)
			if front_above:
				c = dark                                  # sombra da parte de cima
			elif ul != id and ul >= 0 and ul < id or ul == 0 or up == 0:
				c = rim                                   # borda acesa
			elif ul2 != id and ul2 <= id and (xx + yy) % 2 == 0:
				c = rim                                   # faixa pontilhada
			elif dr != id and dr <= id:
				c = dark                                  # borda de baixo/direita
			img.set_pixel(xx, yy, c)
	return img

func _id_at(ids: PackedInt32Array, w: int, h: int, x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= w or y >= h:
		return 0
	return ids[y * w + x]

func _fill_rect_id(ids: PackedInt32Array, w: int, h: int, x: int, y: int, rw: int, rh: int, id: int) -> void:
	for yy in range(maxi(0, y), mini(h, y + rh)):
		for xx in range(maxi(0, x), mini(w, x + rw)):
			ids[yy * w + xx] = id

# Bola de folhagem com a borda recortada (folhas), sem antisserrilhado.
func _fill_blob_id(ids: PackedInt32Array, w: int, h: int, cx: int, cy: int, r: int, id: int, rng: RandomNumberGenerator) -> void:
	var bumps: Array = []
	for i in range(8):
		bumps.append(rng.randf_range(-0.12, 0.12))
	for yy in range(-r - 1, r + 2):
		for xx in range(-r - 2, r + 3):
			var ang: float = atan2(float(yy), float(xx) / 1.15)
			var k: int = int(floor((ang + PI) / TAU * 8.0)) % 8
			var rr: float = float(r) * (1.0 + bumps[k])
			if (float(xx) / 1.15) * (float(xx) / 1.15) + float(yy * yy) <= rr * rr:
				var px: int = cx + xx
				var py: int = cy + yy
				if px >= 0 and py >= 0 and px < w and py < h:
					ids[py * w + px] = id

# Chão da frente: terra escura com montinhos, raízes e pedras.
func _front_layer(w: int, h: int, rng: RandomNumberGenerator, gy: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for x in range(w):
		var bump: int = int(round(sin(float(x) * 0.045) * 2.0 + sin(float(x) * 0.13 + 1.0)))
		img.fill_rect(Rect2i(x, gy + bump, 1, h - gy - bump), FRONT[0])
		img.set_pixel(x, gy + bump, FRONT[1])
	# pedras e um tronco caído
	for i in range(10):
		var px: int = rng.randi_range(0, w)
		var pw: int = rng.randi_range(3, 6)
		img.fill_rect(Rect2i(px, gy - 1, pw, 3), FRONT[1])
		img.fill_rect(Rect2i(px + 1, gy - 2, pw - 2, 1), FRONT[1])
	var lx: int = int(w * 0.17)
	img.fill_rect(Rect2i(lx, gy - 4, 26, 5), Color("1b1612"))
	img.fill_rect(Rect2i(lx, gy - 4, 26, 1), Color("2b231b"))
	img.fill_rect(Rect2i(lx + 26, gy - 4, 2, 5), Color("3a2f24"))
	img.fill_rect(Rect2i(lx + 6, gy - 6, 2, 2), Color("1b1612"))
	return img

# ------------------------------------------------------------------ lua e luar
func _moon_center(vp: Vector2, u: float) -> Vector2:
	return Vector2(roundf(vp.x * 0.375 / u) * u, roundf(vp.y * 0.07 / u) * u)

func _draw_moon(vp: Vector2, u: float) -> void:
	var c: Vector2 = _moon_center(vp, u)
	var r: int = 13
	# halo em degraus
	for k in range(4, 0, -1):
		var rr: int = r + k * 3
		var a: float = 0.035 * (5.0 - float(k)) * (0.85 + 0.15 * sin(_t * 0.4))
		for yy in range(-rr, rr + 1, 2):
			var hw: float = floorf(sqrt(float(rr * rr - yy * yy)))
			_px(c.x - hw * u, c.y + float(yy) * u, hw * 2.0 * u, u * 2.0, Color(MOON_GLOW, a))
	for yy in range(-r, r + 1):
		var hw2: float = floorf(sqrt(float(r * r - yy * yy)))
		_px(c.x - hw2 * u, c.y + float(yy) * u, hw2 * 2.0 * u, u, MOON)
		_px(c.x + (hw2 - 3.0) * u, c.y + float(yy) * u, u * 3.0, u, MOON_DK)
	# crateras
	for cr in [Vector3(-4, -3, 2), Vector3(3, 2, 3), Vector3(-2, 6, 1), Vector3(5, -6, 1)]:
		_px(c.x + cr.x * u, c.y + cr.y * u, cr.z * u, cr.z * u, MOON_DK)

func _draw_shafts(vp: Vector2, u: float) -> void:
	var step: float = u * 2.0
	var rows: int = int(ceil(vp.y / step))
	for b in range(3):
		var x0: float = vp.x * [0.3, 0.4, 0.55][b]
		var w: float = roundf(vp.x * [0.06, 0.04, 0.07][b] / u) * u
		var breathe: float = 0.5 + 0.5 * sin(_t * 0.3 + float(b) * 1.7)
		var a0: float = 0.022 + 0.022 * breathe
		for r in range(rows):
			var y: float = float(r) * step
			var k: float = y / vp.y
			var x: float = roundf((x0 + y * 0.32) / u) * u
			var a: float = a0 * (1.0 - k * 0.8)
			_px(x, y, w, step, Color(MOON_GLOW, a))
			_px(x + u * 2.0, y, maxf(u, w - u * 4.0), step, Color(MOON_GLOW, a * 0.6))

# Bruma rasteira: faixas de fumacinha em degraus andando devagar para a direita.
func _draw_mist(vp: Vector2, u: float) -> void:
	var y0: float = roundf(vp.y * 0.83 / u) * u
	for k in range(14):
		var w: float = float(18 + (k * 7) % 16) * u
		var x: float = fposmod(float(k) * vp.x / 14.0 * 1.3 + _t * (6.0 + float(k % 3) * 3.0), vp.x + w * 2.0) - w
		var y: float = y0 + float((k * 5) % 9) * u
		var a: float = 0.05 + 0.03 * sin(_t * 0.5 + float(k))
		_px(x, y, w, u * 2.0, Color(MOON_GLOW, a))
		_px(x + u * 3.0, y - u, w - u * 6.0, u, Color(MOON_GLOW, a * 0.7))
		_px(x + u * 2.0, y + u * 2.0, w - u * 4.0, u, Color(MOON_GLOW, a * 0.6))

# ------------------------------------------------------------------ capim, cogumelos, cipós
func _draw_grass(vp: Vector2, u: float) -> void:
	var gy: float = _ground_y(vp, u) * u
	var n: int = int(vp.x / (u * 7.0))
	for i in range(n):
		var x: float = float(i) * u * 7.0 + float((i * 37) % 5) * u
		var hgt: int = 2 + (i * 13) % 4
		var bump: float = roundf(sin(x / u * 0.045) * 2.0 + sin(x / u * 0.13 + 1.0)) * u
		var sway: float = roundf(sin(_t * 1.6 + float(i) * 0.7) * 0.6) * u
		var col: Color = GRASS[i % 2]
		for k in range(hgt):
			var lean: float = sway if k >= hgt - 2 else 0.0
			_px(x + lean, gy + bump - float(k + 1) * u, u, u, col)
			if k == hgt - 1:
				_px(x + lean + u * (1.0 if i % 2 else -1.0), gy + bump - float(k) * u, u, u, col)

# Cogumelos vermelhos de pintas creme, iguais aos das casas da Floresta (não brilham).
func _draw_shroom_cluster(s: Dictionary, vp: Vector2, u: float) -> void:
	var gy: float = _ground_y(vp, u) * u
	var bx: float = roundf(float(s["x"]) * vp.x / u) * u
	var bump: float = roundf(sin(bx / u * 0.045) * 2.0 + sin(bx / u * 0.13 + 1.0)) * u
	for j in range(int(s["n"])):
		var dx: float = float([0, 4, -4, 7][j]) * u
		var hgt: int = [3, 2, 2, 1][j]
		var cap: int = [2, 1, 2, 1][j]
		var x: float = bx + dx
		var top: float = gy + bump - float(hgt) * u
		var n := SHROOM_NIGHT
		# pé (luz à esquerda)
		_px(x, top, u, float(hgt) * u, SHROOM[4] * n)
		_px(x + u, top, u, float(hgt) * u, SHROOM[5] * n)
		# chapéu: aba larga embaixo, domo em cima; luz em cima à esquerda, sombra embaixo à direita
		var w0: float = float(cap * 2 + 2) * u
		var x0: float = x - float(cap) * u
		_px(x0, top - u, w0, u, SHROOM[1] * n)
		_px(x0 + w0 - u * 2.0, top - u, u * 2.0, u, SHROOM[2] * n)
		_px(x0 + u, top - u * 2.0, w0 - u * 2.0, u, SHROOM[1] * n)
		_px(x0 + u, top - u * 2.0, u * 2.0, u, SHROOM[0] * n)
		if cap >= 2:
			_px(x0 + u * 2.0, top - u * 3.0, w0 - u * 4.0, u, SHROOM[0] * n)
		# pintas creme
		_px(x0 + u * 2.0, top - u * 2.0, u, u, SHROOM[3] * n)
		if cap >= 2:
			_px(x0 + w0 - u * 2.0, top - u, u, u, SHROOM[3] * n)

func _draw_vine(v: Dictionary, vp: Vector2, u: float) -> void:
	var x0: float = roundf(float(v["x"]) * vp.x / u) * u
	var n: int = int(v["len"])
	for k in range(n):
		var sway: float = roundf(sin(_t * 0.9 + float(v["ph"]) + float(k) * 0.12) * float(k) / float(n) * 3.0) * u
		var y: float = float(k) * u
		_px(x0 + sway, y, u, u, VINE)
		if k % 3 == 1:
			var side: float = 1.0 if (k / 3) % 2 == 0 else -1.0
			_px(x0 + sway + side * u, y, u, u, LEAF[0])
			_px(x0 + sway + side * u * 2.0, y - u, u, u, LEAF[(k / 3) % 2])
	# folha maior na ponta
	var tip_sway: float = roundf(sin(_t * 0.9 + float(v["ph"]) + float(n) * 0.12) * 3.0) * u
	_px(x0 + tip_sway - u, float(n) * u, u * 3.0, u, LEAF[1])
	_px(x0 + tip_sway, float(n + 1) * u, u, u, LEAF[0])

# ------------------------------------------------------------------ laguinho e sapo
func _pond_center(vp: Vector2, u: float) -> Vector2:
	return Vector2(roundf(vp.x * 0.9 / u) * u, (_ground_y(vp, u) + 9.0) * u)

func _draw_pond(vp: Vector2, u: float) -> void:
	var c: Vector2 = _pond_center(vp, u)
	var rw: int = 22
	var rh: int = 6
	for yy in range(-rh, rh + 1):
		var hw: float = floorf(float(rw) * sqrt(1.0 - pow(float(yy) / float(rh + 0.5), 2.0)))
		_px(c.x - hw * u, c.y + float(yy) * u, hw * 2.0 * u, u, WATER[0])
		if yy == -rh:
			_px(c.x - hw * u, c.y + float(yy) * u, hw * 2.0 * u, u, WATER[1])
	# reflexo da lua tremendo
	for k in range(3):
		var wob: float = roundf(sin(_t * 2.0 + float(k)) * 1.0) * u
		_px(c.x - u * 14.0 + wob, c.y - u * float(2 - k * 2), u * float(5 - k), u, Color(MOON, 0.18 - 0.04 * float(k)))
	# ondinhas
	for k in range(4):
		var ph: float = fmod(_t * 0.4 + float(k) * 0.25, 1.0)
		var rx: float = c.x + float([-16, 6, 15, -4][k]) * u
		var ww: float = (2.0 + ph * 4.0) * u
		_px(rx - ww / 2.0, c.y + float([3, -3, 2, 4][k]) * u, ww, u, Color(WATER[1].lightened(0.15), 0.5 * (1.0 - ph)))
	for i in range(PADS.size()):
		var pp: Vector2 = c + PADS[i] * u
		_px(pp.x - u * 3.0, pp.y, u * 6.0, u, PAD[0])
		_px(pp.x - u * 2.0, pp.y - u, u * 4.0, u, PAD[1])
		_px(pp.x + u, pp.y - u, u, u, WATER[0])   # o cortezinho da folha
		if i == 2:
			_px(pp.x - u, pp.y - u * 3.0, u * 2.0, u * 2.0, Color("d98fb0"))   # flor
			_px(pp.x - u * 0.5, pp.y - u * 3.5, u, u, Color("f2c6d8"))
	_draw_frog(c, u)

# O sapo é uma peça de damas (todo personagem do DOMINA é um disco): disco verde
# visto de lado, com a borda grossa, o anel no topo e dois olhos de sapo saltados.
func _draw_frog(c: Vector2, u: float) -> void:
	var a: Vector2 = c + PADS[_frog_from] * u
	var b: Vector2 = c + PADS[_frog_pad] * u
	var k: float = clampf((_t - _frog_t0) / 0.55, 0.0, 1.0)
	var p: Vector2 = a.lerp(b, k)
	var airborne: bool = k < 1.0
	p.y -= sin(k * PI) * u * 7.0
	p = (p / u).round() * u
	var base: Vector2 = p + Vector2(0, -u * 2.0)
	# um tiquinho achatado ao pousar
	var squash: bool = not airborne and (_t - _frog_t0) < 0.7
	var hw: float = 5.0 if squash else 4.0
	# lateral do disco (2 linhas; a de baixo mais estreita)
	_px(base.x - hw * u, base.y, (hw * 2.0 + 1.0) * u, u, FROG[0])
	_px(base.x - (hw - 1.0) * u, base.y + u, (hw * 2.0 - 1.0) * u, u, FROG[3])
	_px(base.x + (hw - 2.0) * u, base.y, u * 3.0, u, FROG[3])
	# topo (elipse) com o anel da peça
	_px(base.x - (hw - 1.0) * u, base.y - u * 2.0, (hw * 2.0 - 1.0) * u, u, FROG[1])
	_px(base.x - hw * u, base.y - u, (hw * 2.0 + 1.0) * u, u, FROG[1])
	_px(base.x - (hw - 2.0) * u, base.y - u, (hw * 2.0 - 3.0) * u, u, FROG[0])   # anel
	_px(base.x - (hw - 1.0) * u, base.y - u * 2.0, u * 2.0, u, FROG[4])          # brilho do luar
	# olhos saltados em cima da borda de trás
	var blink: bool = fmod(_t + 0.3, 3.7) < 0.15 and not airborne
	for ex in [-3.0, 2.0]:
		_px(base.x + ex * u, base.y - u * 3.0, u * 2.0, u, FROG[1])
		if not blink:
			_px(base.x + ex * u + (u if ex > 0.0 else 0.0), base.y - u * 3.0, u, u, FROG[2])
	# papo inflando (só parado)
	if not airborne and fmod(_t, 4.3) < 0.5:
		_px(base.x - u, base.y, u * 3.0, u, Color("cfe6a8"))

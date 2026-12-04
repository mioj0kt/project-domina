class_name ArchiveBgFx
extends Node2D

# Fundo único dos duelos do Arquivo (por cima da vinheta do BiomeBackground):
#  - estantes de livros enfileiradas embaixo, em duas camadas (como os vulcões da
#    Caldeira), com velas acesas em cima de algumas e uma escada encostada;
#  - duas torres de relógio nos cantos de baixo: os ponteiros andam no tempo da
#    música, um pêndulo balança, e o relógio da direita anda para trás;
#  - engrenagens grandes nos cantos de cima, girando aos trancos a cada tique;
#  - fachos de luz caindo na diagonal, de janelas altas que não se veem.
# As estantes e as engrenagens são pré-desenhadas em imagens na escala da arte
# (1 pixel = u) e só desenhadas ampliadas, sem filtro.

const BOOKS := [Color("3b2a26"), Color("2a3536"), Color("4a3a22"), Color("2b2c42"), Color("43262c"), Color("3a3a2a")]
const SHELF_BACK := Color("141d22")
const SHELF_FRONT := Color("1d272c")
const SHELF_LIT := Color("2c3a40")
const GOLD := Color("e0b84a")
const GOLD_DIM := Color("8a6420")
const BRONZE := [Color("1a1610"), Color("2b2418"), Color("463a22"), Color("6e5428")]
const TOWER := [Color("1e1813"), Color("2e241b"), Color("3e3022")]
const FACE := Color("cbbf9c")
const LIGHT := Color("f1e6c8")

var _t: float = 0.0
var _beat: float = -1.0
var _shelf_tex: Array = []          # [fundo, frente] (ImageTexture), gerados por tamanho de tela
var _shelf_key: Vector2 = Vector2.ZERO
var _candles: Array = []            # posições (em pixels da arte) das velas: Vector2
var _gears: Array = []              # {frames: Array[ImageTexture], c: Vector2 (fração/ancoragem), dir, phase}

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# canto de cima à esquerda: uma grande e uma pequena engrenando; à direita, o mesmo espelhado
	_gears = [
		{"frames": _gear_frames(42, 12, 6), "anchor": Vector2(0.0, 0.0), "off": Vector2(14, -6), "dir": 1.0},
		{"frames": _gear_frames(20, 8, 4), "anchor": Vector2(0.0, 0.0), "off": Vector2(70, 14), "dir": -1.0},
		{"frames": _gear_frames(38, 12, 6), "anchor": Vector2(1.0, 0.0), "off": Vector2(-4, -2), "dir": -1.0},
		{"frames": _gear_frames(18, 8, 4), "anchor": Vector2(1.0, 0.0), "off": Vector2(-56, 16), "dir": 1.0},
	]

func _process(delta: float) -> void:
	_t += delta
	_beat = Music.beat_time()
	queue_redraw()

static func _unit(vp: Vector2) -> float:
	return maxf(3.0, round(vp.y / 270.0))

func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(floorf(x), floorf(y), w, h), c)

# Tique do relógio: segue o tempo da música (1 por batida); sem andamento, 1 por segundo.
func _ticks() -> float:
	return _beat if _beat >= 0.0 else _t

func _draw() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var u: float = _unit(vp)
	_draw_shafts(vp, u)
	_draw_gears(vp, u)
	_ensure_shelves(vp, u)
	var sh: float = float((_shelf_tex[0] as ImageTexture).get_height()) * u
	draw_texture_rect(_shelf_tex[0], Rect2(0, vp.y - sh, float((_shelf_tex[0] as ImageTexture).get_width()) * u, sh), false)
	draw_texture_rect(_shelf_tex[1], Rect2(0, vp.y - sh, float((_shelf_tex[1] as ImageTexture).get_width()) * u, sh), false)
	_draw_candles(vp, u, sh)
	_draw_tower(vp, u, 0.085, false)
	_draw_tower(vp, u, 0.925, true)

# ------------------------------------------------------------------ fachos de luz
func _draw_shafts(vp: Vector2, u: float) -> void:
	var step: float = u * 2.0
	var rows: int = int(ceil(vp.y / step))
	for b in range(3):
		var x0: float = vp.x * [0.18, 0.47, 0.74][b]
		var w: float = roundf(vp.x * [0.05, 0.08, 0.045][b] / u) * u
		var slope: float = 0.42
		var breathe: float = 0.5 + 0.5 * sin(_t * 0.35 + float(b) * 2.1)
		var a0: float = 0.028 + 0.03 * breathe
		for r in range(rows):
			var y: float = float(r) * step
			var k: float = y / vp.y
			var x: float = roundf((x0 + y * slope) / u) * u
			var a: float = a0 * (1.0 - k * 0.75)
			_px(x, y, w, step, Color(LIGHT, a))
			_px(x + u * 2.0, y, maxf(u, w - u * 4.0), step, Color(LIGHT, a * 0.7))

# ------------------------------------------------------------------ engrenagens
# Quadros de uma engrenagem: a cada tique ela anda meio dente; o desenho se repete
# depois de `n_frames` tiques (simetria dos raios), então só esses quadros existem.
static func _gear_frames(radius: int, teeth: int, spokes: int) -> Array:
	var out: Array = []
	var pitch: float = TAU / float(teeth)
	var n_frames: int = int(round((TAU / float(spokes)) / (pitch * 0.5)))
	for f in range(n_frames):
		out.append(ImageTexture.create_from_image(_gear_image(radius, teeth, spokes, float(f) * pitch * 0.5)))
	return out

static func _gear_image(radius: int, teeth: int, spokes: int, rot: float) -> Image:
	var sz: int = radius * 2 + 3
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(sz, sz) * 0.5
	var pitch: float = TAU / float(teeth)
	var depth: float = maxf(2.0, float(radius) * 0.14)
	var rim_in: float = float(radius) - depth - maxf(2.0, float(radius) * 0.16)
	var hub: float = maxf(2.0, float(radius) * 0.22)
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(x + 0.5, y + 0.5) - c
			var r: float = d.length()
			var ang: float = atan2(d.y, d.x) - rot
			var tooth: bool = fposmod(ang, pitch) < pitch * 0.5
			var outer: float = float(radius) if tooth else float(radius) - depth
			if r > outer:
				continue
			var solid: bool = r >= rim_in or r <= hub
			if not solid:
				# raios
				for s in range(spokes):
					var sa: float = rot + float(s) * TAU / float(spokes)
					var along: float = d.x * cos(sa) + d.y * sin(sa)
					var across: float = absf(-d.x * sin(sa) + d.y * cos(sa))
					if along > 0.0 and across <= maxf(1.2, float(radius) * 0.07):
						solid = true
						break
			if not solid:
				continue
			# luz de cima à esquerda; furo do eixo dourado
			var lit: float = (-d.x - d.y) / maxf(1.0, r)
			var col: Color = BRONZE[1]
			if r <= 1.6:
				col = BRONZE[0]
			elif r <= hub:
				col = GOLD_DIM if r > hub - 1.2 else BRONZE[2]
			elif r > outer - 1.0 and lit > 0.3:
				col = BRONZE[3]
			elif r > outer - 1.0 or (r < rim_in + 1.0 and r >= rim_in and lit < -0.3):
				col = BRONZE[0]
			elif lit > 0.55:
				col = BRONZE[2]
			img.set_pixel(x, y, col)
	return img

func _draw_gears(vp: Vector2, u: float) -> void:
	var tick: int = int(floor(_ticks()))
	for g in _gears:
		var frames: Array = g["frames"]
		var n: int = frames.size()
		var idx: int = posmod(tick * int(g["dir"]), n)
		var tex: ImageTexture = frames[idx]
		var size: Vector2 = Vector2(tex.get_width(), tex.get_height()) * u
		var anchor: Vector2 = g["anchor"]
		var center: Vector2 = Vector2(anchor.x * vp.x, anchor.y * vp.y) + Vector2(g["off"]) * u
		var pos: Vector2 = (center - size * 0.5)
		pos = Vector2(roundf(pos.x / u) * u, roundf(pos.y / u) * u)
		draw_texture_rect(tex, Rect2(pos, size), false, Color(1, 1, 1, 0.85))

# ------------------------------------------------------------------ estantes
func _ensure_shelves(vp: Vector2, u: float) -> void:
	var key := Vector2(vp.x, u)
	if key == _shelf_key and not _shelf_tex.is_empty():
		return
	_shelf_key = key
	var w: int = int(ceil(vp.x / u)) + 1
	var h: int = int(ceil(vp.y * 0.30 / u))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1789
	_candles.clear()
	_shelf_tex = [ImageTexture.create_from_image(_shelf_layer(w, h, rng, true)), ImageTexture.create_from_image(_shelf_layer(w, h, rng, false))]

func _shelf_layer(w: int, h: int, rng: RandomNumberGenerator, back: bool) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var x: int = -rng.randi_range(0, 10)
	var body: Color = SHELF_BACK if back else SHELF_FRONT
	var ladder_done: bool = back
	while x < w:
		var sw: int = rng.randi_range(18, 30) if back else rng.randi_range(16, 26)
		var sh: int = int(h * (rng.randf_range(0.62, 1.0) if back else rng.randf_range(0.30, 0.62)))
		var top: int = h - sh
		# corpo, cornija e lateral clara (luz da esquerda)
		_fill(img, x, top, sw, sh, body)
		_fill(img, x - 1, top, sw + 2, 2, body.lightened(0.12))
		_fill(img, x, top + 2, 1, sh, body.lightened(0.18 if not back else 0.08))
		_fill(img, x + sw - 1, top + 2, 1, sh, body.darkened(0.3))
		# prateleiras e livros
		var yy: int = top + 3
		while yy + 7 < h:
			var bx: int = x + 2
			while bx < x + sw - 2:
				var bw: int = rng.randi_range(1, 2)
				var bh: int = rng.randi_range(4, 6)
				if rng.randf() < 0.08:
					bx += 2   # vão na prateleira
					continue
				var bc: Color = BOOKS[rng.randi() % BOOKS.size()]
				if back:
					bc = bc.lerp(body, 0.55)
				if rng.randf() < 0.12 and bx + bw + 3 < x + sw - 2:
					# livro tombado, deitado sobre a prateleira
					_fill(img, bx, yy + 5, 3, 1, bc)
					bx += 3
					continue
				_fill(img, bx, yy + 6 - bh, bw, bh, bc)
				if not back and rng.randf() < 0.25:
					_fill(img, bx, yy + 7 - bh, bw, 1, GOLD_DIM.lerp(bc, 0.4))   # filete dourado na lombada
				bx += bw
			_fill(img, x + 1, yy + 6, sw - 2, 1, body.darkened(0.35))
			yy += 8
		if not back and rng.randf() < 0.45:
			_candles.append(Vector2(x + rng.randi_range(3, sw - 4), top - 1))
		if not ladder_done and x > w * 0.55:
			ladder_done = true
			_ladder(img, x + sw - 3, top + 4, h)
		x += sw + (rng.randi_range(0, 3) if back else rng.randi_range(2, 8))
	return img

func _ladder(img: Image, x: int, top: int, h: int) -> void:
	var col: Color = TOWER[2]
	for y in range(top, h):
		var k: int = floori((y - top) / 4.0)
		_fill(img, x + k, y, 1, 1, col)
		_fill(img, x + k + 5, y, 1, 1, col)
		if (y - top) % 4 == 0:
			_fill(img, x + k, y, 6, 1, col.darkened(0.2))

static func _fill(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var x0: int = maxi(0, x)
	var y0: int = maxi(0, y)
	var x1: int = mini(img.get_width(), x + w)
	var y1: int = mini(img.get_height(), y + h)
	for yy in range(y0, y1):
		for xx in range(x0, x1):
			img.set_pixel(xx, yy, c)

func _draw_candles(vp: Vector2, u: float, sh: float) -> void:
	var oy: float = vp.y - sh
	for i in range(_candles.size()):
		var p: Vector2 = _candles[i]
		var x: float = p.x * u
		var y: float = oy + p.y * u
		var fl: float = 0.75 + 0.25 * sin(_t * (9.0 + float(i % 3)) + float(i) * 1.7) * sin(_t * 3.3 + float(i))
		_px(x, y - u * 2.0, u, u * 2.0, Color("cbbf9c"))
		_px(x, y - u * 3.0, u, u, Color("ffa53a", fl))
		_px(x, y - u * 4.0, u, u, Color("ffe08a", fl * 0.8))
		for d in range(1, 4):
			var a: float = 0.07 * fl * (1.0 - float(d) / 4.0)
			_px(x - u * float(d), y - u * float(3 + d), u * float(1 + d * 2), u * float(1 + d * 2), Color(GOLD, a))

# ------------------------------------------------------------------ torres de relógio
const TW_W := 20          # largura da torre (pixels da arte)

func _draw_tower(vp: Vector2, u: float, fx: float, backwards: bool) -> void:
	var cx: float = roundf(vp.x * fx / u) * u
	var face_c := Vector2(cx, roundf(vp.y * 0.80 / u) * u)
	var face_r: int = 8
	var left: float = cx - float(TW_W) * 0.5 * u
	var top: float = face_c.y - float(face_r + 3) * u
	# corpo até o chão
	_px(left, top, float(TW_W) * u, vp.y - top, TOWER[1])
	_px(left, top, u, vp.y - top, TOWER[2])
	_px(left + float(TW_W - 2) * u, top, u * 2.0, vp.y - top, TOWER[0])
	# telhado em escadinha com sino
	for r in range(7):
		var hw: float = (float(TW_W) * 0.5 + 1.0 - float(r * 2)) if r < 6 else 1.0
		_px(cx - hw * u, top - float(r + 1) * u, hw * 2.0 * u, u, TOWER[0] if r % 2 else TOWER[1])
	_px(cx - u, top - u * 4.0, u * 2.0, u * 2.0, GOLD_DIM)
	_px(cx - u * 0.5, top - u * 10.0, u, u * 3.0, GOLD_DIM)
	# mostrador
	for yy in range(-face_r, face_r + 1):
		var hw2: float = floorf(sqrt(float(face_r * face_r) - float(yy * yy)) + 0.3)
		_px(cx - hw2 * u, face_c.y + float(yy) * u, hw2 * 2.0 * u + u, u, FACE.darkened(0.25))
		_px(cx - (hw2 - 1.0) * u, face_c.y + float(yy) * u, maxf(0.0, (hw2 - 1.0) * 2.0 + 1.0) * u, u, FACE if absi(yy) < face_r else FACE.darkened(0.25))
	# marcas das horas
	for h in range(12):
		var a: float = float(h) / 12.0 * TAU
		var mp: Vector2 = face_c + Vector2(sin(a), -cos(a)) * float(face_r - 1) * u
		_px(roundf(mp.x / u) * u, roundf(mp.y / u) * u, u, u, TOWER[0] if h % 3 else GOLD_DIM)
	# ponteiros: o dos minutos anda um passo por tique; o da direita anda para trás
	var dir: float = -1.0 if backwards else 1.0
	var tick: float = floorf(_ticks())
	var snap: float = fposmod(_ticks(), 1.0)
	var bump: float = (0.25 if snap < 0.08 else 0.0)   # trancozinho no tique
	var m_ang: float = dir * (tick + bump) / 60.0 * TAU + (0.9 if backwards else 0.0)
	var h_ang: float = dir * (tick / 720.0) * TAU + (2.6 if backwards else 1.2)
	_hand(face_c, m_ang, float(face_r - 2), u, TOWER[0])
	_hand(face_c, h_ang, float(face_r - 4), u, Color("43262c"))
	_px(face_c.x, face_c.y, u, u, GOLD)
	# janela do pêndulo
	var win_top: float = face_c.y + float(face_r + 3) * u
	var win := Rect2(cx - u * 5.0, win_top, u * 11.0, u * 14.0)
	_px(win.position.x, win.position.y, win.size.x, win.size.y, Color("0c1114"))
	var sw: float = sin(_ticks() * PI) * 0.45 * dir
	var piv := Vector2(cx, win_top + u)
	for j in range(1, 10):
		var p: Vector2 = piv + Vector2(sin(sw), cos(sw)) * float(j) * u
		_px(roundf(p.x / u) * u, roundf(p.y / u) * u, u, u, GOLD_DIM)
	var bob: Vector2 = piv + Vector2(sin(sw), cos(sw)) * 11.0 * u
	bob = Vector2(roundf(bob.x / u) * u, roundf(bob.y / u) * u)
	_px(bob.x - u, bob.y - u, u * 3.0, u * 3.0, GOLD_DIM)
	_px(bob.x - u, bob.y - u, u, u, GOLD)
	# moldura da janela
	_px(win.position.x - u, win.position.y - u, win.size.x + u * 2.0, u, TOWER[2])
	_px(win.position.x - u, win.position.y, u, win.size.y, TOWER[2])
	_px(win.end.x, win.position.y, u, win.size.y, TOWER[0])

func _hand(c: Vector2, ang: float, length: float, u: float, col: Color) -> void:
	var dv := Vector2(sin(ang), -cos(ang))
	var last := Vector2(INF, INF)
	var steps: int = int(length * 2.0)
	for i in range(steps + 1):
		var p: Vector2 = c + dv * float(i) * 0.5 * u
		var q := Vector2(roundf(p.x / u) * u, roundf(p.y / u) * u)
		if q != last:
			_px(q.x, q.y, u, u, col)
			last = q

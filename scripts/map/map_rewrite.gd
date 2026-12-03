class_name MapRewrite
extends Node2D
# CAPÍTULO REESCRITO (Arquivo das Horas). A cada poucas fileiras o Cronista reescreve
# uma fileira INTEIRA do mapa: todos os nós dela trocam de tipo (a loja vira duelo, o
# duelo vira evento...). De longe, a fileira mostra só uma LINHA DE RASCUNHO pontilhada
# com uma pena na ponta: "vai ser reescrita quando você chegar perto" (o que vai virar
# ainda não aparece). Um passo antes, os nós aparecem RISCADOS a tinta, com o tipo novo
# escrito num pedacinho de pergaminho ao lado. Quando a peça chega, uma pena
# escreve por cima, a tinta espirra e o nó troca. Duelo que nasce da reescrita é um
# "duelo rasurado" (selo de pena).
#
# Este nó fica ACIMA das trilhas e abaixo dos nós (manchas de tinta dos nós já
# reescritos). Riscos, pergaminhos, pena, respingos e selos vão em `_over`, acima dos nós.

const INK := Color("#1e1a2e")
const INK_BLUE := Color("#2f4a7a")
const PAPER := Color("#e0cfa4")
const PAPER_LIGHT := Color("#f1e6c8")
const PAPER_SHADOW := Color("#c4ad7c")
const SEAL_RED := Color("#9a3a3a")
const BRASS := Color("#c8962a")
const WRITE_TIME: float = 1.5      # a pena escrevendo em cada nó
const SWAP_AT: float = 0.62        # fração da escrita em que o nó troca

var px: float = 3.0
var node_r: float = 54.0          # meio tamanho do soquete do nó (px de tela)

# [{ "li": int, "pts": [Vector2], "new_tex": [Texture2D], "to_duel": [bool], "done": bool }]
var _rw: Array = []
var _cur_layer: int = -1
var _t: float = 0.0
var _over: Node2D
var _writing: Dictionary = {}      # índice da reescrita sendo animada -> t0
var _swapped: Dictionary = {}      # "i:j" -> true (o nó já trocou durante a animação)
var _splashes: Array = []          # [{ "p": Vector2, "t0": float, "drops": [[dir, dist, size]] }]
static var _badge_tex: ImageTexture = null

# Selo do duelo rasurado: uma pena de tinta num disco de pergaminho.
static func _badge_texture() -> ImageTexture:
	if _badge_tex == null:
		_badge_tex = MapEruption.make_badge([
			"...#####...",
			"..#ppppp#..",
			".#pppppkk#.",
			"#ppppkkkp.#",
			"#pppkkkpp.#",
			"#ppkkkppp.#",
			"#pkkkpppp.#",
			"#pkkppppp.#",
			".#iippppp#.",
			"..#iippp#..",
			"...#####...",
		], {"#": Color("#3a241a"), "p": PAPER, "k": INK, "i": INK_BLUE})
	return _badge_tex

func setup(rewrites: Array, sprite_scale: float, socket_size: Vector2) -> void:
	px = sprite_scale
	node_r = maxf(socket_size.x, socket_size.y) * 0.5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rw = rewrites
	_over = Node2D.new()
	_over.z_index = 15
	_over.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_over)
	_over.draw.connect(_draw_over)

func set_layer(cur: int) -> void:
	_cur_layer = cur

func index_for_layer(li: int) -> int:
	for i in range(_rw.size()):
		if int(_rw[i]["li"]) == li:
			return i
	return -1

func is_done(i: int) -> bool:
	return bool(_rw[i]["done"])

# A pena escreve em todos os nós da reescrita ao mesmo tempo. `swap_cb(j)` troca o nó j
# (chamado no meio da escrita, junto com o respingo de tinta).
func fire(i: int, swap_cb: Callable) -> void:
	if i < 0 or i >= _rw.size() or bool(_rw[i]["done"]):
		return
	_writing[i] = _t
	Sfx.play("errata")
	var swapped_any := false
	while _t - float(_writing[i]) < WRITE_TIME:
		await get_tree().process_frame
		if not swapped_any and _t - float(_writing[i]) >= WRITE_TIME * SWAP_AT:
			swapped_any = true
			var pts: Array = _rw[i]["pts"]
			for j in range(pts.size()):
				_swapped["%d:%d" % [i, j]] = true
				_splash(pts[j])
				swap_cb.call(j)
			Sfx.play("pagina_vira")
	_writing.erase(i)
	_rw[i]["done"] = true
	await get_tree().create_timer(0.25).timeout

func _splash(p: Vector2) -> void:
	var drops: Array = []
	for k in range(14):
		drops.append([Vector2.from_angle(randf() * TAU), randf_range(0.5, 1.25) * node_r, float(randi_range(1, 3))])
	_splashes.append({"p": p, "t0": _t, "drops": drops})

func _process(delta: float) -> void:
	_t += delta
	_splashes = _splashes.filter(func(s): return _t - float(s["t0"]) < 0.9)
	queue_redraw()
	_over.queue_redraw()

func _snap(v: Vector2) -> Vector2:
	return (v / px).floor() * px

func _blk(ci: CanvasItem, p: Vector2, c: Color, s: float = 1.0) -> void:
	ci.draw_rect(Rect2(_snap(p), Vector2(px, px) * s), c)

# Linha de tinta em blocos de pixel, com um leve tremido (letra à mão).
func _ink_line(ci: CanvasItem, a: Vector2, b: Vector2, c: Color, thick: int = 1, wob: float = 0.0, seed: float = 0.0) -> void:
	var n: int = maxi(1, int(a.distance_to(b) / px))
	var perp: Vector2 = (b - a).orthogonal().normalized()
	for k in range(n + 1):
		var f: float = float(k) / float(n)
		var p: Vector2 = a.lerp(b, f) + perp * sin(f * 9.0 + seed) * wob
		for tk in range(thick):
			_blk(ci, p + perp * float(tk) * px, c)

# --- embaixo dos nós: manchas de tinta dos nós já reescritos -------------------
func _draw() -> void:
	for i in range(_rw.size()):
		var e: Dictionary = _rw[i]
		if not bool(e["done"]) and not _writing.has(i):
			_draw_row_line(e, _cur_layer == int(e["li"]) - 1)
			continue
		var pts: Array = e["pts"]
		for j in range(pts.size()):
			if not bool(e["done"]) and not _swapped.has("%d:%d" % [i, j]):
				continue
			var c: Vector2 = pts[j]
			var seed: int = int(c.x * 0.13 + c.y * 0.07)
			# mancha irregular saindo por baixo do soquete (aparece só a borda)
			for k in range(22):
				var ang: float = TAU * float(k) / 22.0 + float(seed % 7) * 0.3
				var rr: float = node_r * (1.02 + 0.22 * absf(sin(float(k * 3 + seed))))
				var col := INK
				col.a = 0.55
				_blk(self, c + Vector2.from_angle(ang) * rr, col, 2.0)
				if k % 3 == 0:
					_blk(self, c + Vector2.from_angle(ang) * (rr + px * 3.0), col, 1.0)

# Linha de rascunho atravessando a fileira que vai ser reescrita: tracejado de tinta
# (que "corre" devagar, como se alguém estivesse escrevendo) e uma pena parada na ponta
# esquerda. Perto (um passo antes) a linha fica vermelha e firme.
func _draw_row_line(e: Dictionary, near: bool) -> void:
	var y: float = float(e["row_y"])
	var x0: float = float(e["x0"])
	var x1: float = float(e["x1"])
	var dash: float = px * 5.0
	var gap: float = px * 3.0
	var off: float = fmod(_t * px * 6.0, dash + gap)
	var col := Color("#c8483a") if near else INK
	col.a = 0.95 if near else 0.7
	var dark := Color("#2a1418")
	dark.a = 0.6
	var x: float = x0 - off
	while x < x1:
		var a: float = maxf(x, x0)
		var b: float = minf(x + dash, x1)
		if b > a:
			draw_rect(Rect2(_snap(Vector2(a, y - px)), Vector2(b - a, px * 3.0)), dark)
			draw_rect(Rect2(_snap(Vector2(a, y)), Vector2(b - a, px)), col)
		x += dash + gap
	# a pena na ponta esquerda, inclinada, molhando na linha
	var tip := Vector2(x0 - px * 2.0, y)
	var dir := Vector2(-0.55, -1.0).normalized()
	var perp := dir.orthogonal()
	var L: int = 12
	for s2 in range(L):
		var p: Vector2 = tip + dir * float(s2) * px
		draw_rect(Rect2(_snap(p), Vector2(px, px)), Color("#3a241a"))
		if s2 > 2:
			var bw: int = int(clampf(float(s2 - 2) * 0.7, 0.0, 3.0) * (1.0 - float(s2) / float(L)) * 2.0) + 1
			for b2 in range(1, bw + 1):
				draw_rect(Rect2(_snap(p + perp * float(b2) * px), Vector2(px, px)), PAPER_LIGHT if b2 < bw else PAPER_SHADOW)
	draw_rect(Rect2(_snap(tip), Vector2(px, px)), INK)

# --- acima dos nós ---------------------------------------------------------------
func _draw_over() -> void:
	for i in range(_rw.size()):
		var e: Dictionary = _rw[i]
		var pts: Array = e["pts"]
		var warn: bool = not bool(e["done"]) and not _writing.has(i) and _cur_layer == int(e["li"]) - 1
		var writing: bool = _writing.has(i)
		var wt: float = (_t - float(_writing[i])) / WRITE_TIME if writing else 0.0
		for j in range(pts.size()):
			var c: Vector2 = pts[j]
			var swapped: bool = _swapped.has("%d:%d" % [i, j]) or bool(e["done"])
			if warn or (writing and not swapped):
				_draw_strike(c, float(j) * 1.7, 1.0)
				_draw_note(c, 0.55 + 0.25 * sin(_t * 3.0 + float(j)))
			if writing:
				# a pena desenha o risco por cima e depois escreve
				_draw_quill(c, wt, float(j))
			if bool(e["done"]) and bool(e["to_duel"][j]):
				var b: Texture2D = _badge_texture()
				var bs: Vector2 = b.get_size() * px
				_over.draw_texture_rect(b, Rect2(_snap(c + Vector2(node_r * 0.55, -node_r * 0.55) - bs * 0.5), bs), false)
	for s in _splashes:
		var k: float = (_t - float(s["t0"])) / 0.9
		for d in s["drops"]:
			var p: Vector2 = Vector2(s["p"]) + (d[0] as Vector2) * float(d[1]) * minf(1.0, k * 2.5)
			var col := INK if int(d[2]) != 2 else INK_BLUE
			col.a = 1.0 - k
			_over.draw_rect(Rect2(_snap(p), Vector2(px, px) * float(d[2])), col)

# Riscos de tinta vermelha (de revisão) atravessando o nó, com contorno escuro para
# aparecer em cima de qualquer soquete (como uma palavra riscada numa errata).
func _draw_strike(c: Vector2, seed: float, a: float) -> void:
	var red := Color("#c8483a")
	red.a = a
	var dark := Color("#2a1418")
	dark.a = 0.9 * a
	var r: float = node_r * 0.62
	var lines: Array = [
		[c + Vector2(-r, -r * 0.3), c + Vector2(r, -r * 0.05)],
		[c + Vector2(-r, r * 0.12), c + Vector2(r, r * 0.38)],
	]
	for ln in lines:
		_ink_line(_over, ln[0] + Vector2(0, -px), ln[1] + Vector2(0, -px), dark, 4, px * 0.6, seed)
	for k in range(lines.size()):
		_ink_line(_over, lines[k][0], lines[k][1], red, 2, px * 0.6, seed + float(k))

# Pedacinho de pergaminho preso no canto do nó com um "?" a tinta: avisa que o nó vai
# ser reescrito, mas NÃO revela no que ele vira (só se descobre depois que a pena escreve).
const QMARK: Array = [
	".###.",
	"#...#",
	"....#",
	"...#.",
	"..#..",
	".....",
	"..#..",
]
func _draw_note(c: Vector2, a: float) -> void:
	var w: float = node_r * 0.95
	var o: Vector2 = _snap(c + Vector2(node_r * 0.5, -node_r * 1.25))
	var r := Rect2(o, Vector2(w, w))
	_over.draw_rect(r.grow(px), Color(0.23, 0.14, 0.1, a))
	_over.draw_rect(r, Color(PAPER.r, PAPER.g, PAPER.b, a))
	_over.draw_rect(Rect2(o, Vector2(w, px)), Color(PAPER_LIGHT.r, PAPER_LIGHT.g, PAPER_LIGHT.b, a))
	_over.draw_rect(Rect2(o + Vector2(0, w - px), Vector2(w, px)), Color(PAPER_SHADOW.r, PAPER_SHADOW.g, PAPER_SHADOW.b, a))
	# canto dobrado e um alfinete de latão
	_over.draw_rect(Rect2(o + Vector2(w - px * 2.0, 0), Vector2(px * 2.0, px * 2.0)), Color(PAPER_SHADOW.r, PAPER_SHADOW.g, PAPER_SHADOW.b, a))
	_over.draw_rect(Rect2(o + Vector2(w * 0.5 - px, -px), Vector2(px * 2.0, px * 2.0)), Color(BRASS.r, BRASS.g, BRASS.b, a))
	var cell: float = maxf(px, floorf(w / 9.0 / px) * px)
	var q0: Vector2 = _snap(o + Vector2(w, w) * 0.5 - Vector2(5.0, 7.0) * cell * 0.5)
	var ink := Color(INK.r, INK.g, INK.b, a)
	for yy in range(QMARK.size()):
		var row: String = QMARK[yy]
		for xx in range(row.length()):
			if row[xx] == "#":
				_over.draw_rect(Rect2(q0 + Vector2(xx, yy) * cell, Vector2(cell, cell)), ink)

# Pena de escrever em pixel, indo e voltando por cima do nó; pinga tinta.
func _draw_quill(c: Vector2, k: float, seed: float) -> void:
	var r: float = node_r * 0.85
	var f: float = clampf(k, 0.0, 1.0)
	var zig: float = sin(f * PI * 5.0 + seed)
	var tip: Vector2 = c + Vector2(lerpf(-r, r, f), zig * r * 0.35)
	# rastro de tinta que a pena vai deixando (some depois da troca)
	var trail_a: float = 1.0 if f < SWAP_AT else clampf(1.0 - (f - SWAP_AT) / (1.0 - SWAP_AT), 0.0, 1.0)
	var col := INK
	col.a = 0.9 * trail_a
	var steps: int = int(f * 40.0)
	var prev: Vector2 = c + Vector2(-r, sin(seed) * r * 0.35)
	for s in range(1, steps + 1):
		var ff: float = float(s) / 40.0
		var p: Vector2 = c + Vector2(lerpf(-r, r, ff), sin(ff * PI * 5.0 + seed) * r * 0.35)
		_ink_line(_over, prev, p, col, 2)
		prev = p
	# a pena: haste e barba, inclinada
	var dir := Vector2(1.0, -1.6).normalized()
	var perp := dir.orthogonal()
	var L: float = node_r * 0.9
	for s in range(int(L / px)):
		var p: Vector2 = tip + dir * float(s) * px
		_blk(_over, p, Color("#3a241a"))
		if s > 3:
			var bw: int = int(clampf(float(s - 3) * 0.6, 0.0, 4.0) * (1.0 - float(s) / (L / px)) * 2.0) + 1
			for b in range(1, bw + 1):
				_blk(_over, p + perp * float(b) * px, PAPER_LIGHT if b < bw else PAPER_SHADOW)
				_blk(_over, p - perp * float(b) * px * 0.6, PAPER)
	_blk(_over, tip, INK, 1.0)
	_blk(_over, tip + Vector2(0, px), INK_BLUE, 1.0)

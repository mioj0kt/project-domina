class_name CoastBgFx
extends Node2D

# Fundo único dos duelos da Costa (por cima da vinheta do BiomeBackground):
#  - o mar embaixo, em três camadas de onda em escadinha, com espuma nas cristas e
#    brilhos de sol; o nível sobe e desce devagar (a maré);
#  - um farol numa pedra (canto de baixo à esquerda) com o facho girando pelo fundo;
#  - o mastro de um barco afundado (entre o farol e o tabuleiro) com a vela rasgada;
#  - gaivotas cruzando o alto e dois discos antigos boiando à deriva.
# Tudo procedural, em pixels de escala inteira (u = ~4 px a 1080p).

const SEA := [Color("132630"), Color("17343f"), Color("1c434b")]
const FOAM := Color("bfe6e0")
const SUN := Color("f5d070")
const ROCK := [Color("141a24"), Color("1f2733"), Color("2c3644")]
const TOWER_A := Color("6b3a3c")     # faixa vermelha (apagada pela noite)
const TOWER_B := Color("8a8478")     # faixa creme
const TOWER_SH := Color(0, 0, 0, 0.28)
const WOOD := [Color("1c1a1e"), Color("2c2724"), Color("3d342c")]
const SAIL := Color("5d5a5c")
const GULL := Color("c9d4d6")
const DISC := [Color("b3ab96"), Color("d2c9b1"), Color("77705f")]

const TIDE_PERIOD := 22.0
const BEAM_PERIOD := 9.0

var _t: float = 0.0
var _gulls: Array = []
var _discs: Array = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in range(4):
		var g := {}
		_respawn_gull(g, true)
		_gulls.append(g)
	_discs = [{"x": 0.22, "spd": 0.005, "ph": 0.0}, {"x": 0.78, "spd": -0.004, "ph": 2.1}, {"x": 0.5, "spd": 0.003, "ph": 4.0}]

func _process(delta: float) -> void:
	_t += delta
	for g in _gulls:
		if float(g["wait"]) > 0.0:
			g["wait"] = float(g["wait"]) - delta
			continue
		g["x"] = float(g["x"]) + float(g["spd"]) * delta
		if float(g["x"]) > 1.12 or float(g["x"]) < -0.12:
			_respawn_gull(g, false)
	for d in _discs:
		d["x"] = fposmod(float(d["x"]) + float(d["spd"]) * delta + 0.1, 1.2) - 0.1
	queue_redraw()

func _respawn_gull(g: Dictionary, first: bool) -> void:
	var dir: float = 1.0 if randf() < 0.6 else -1.0
	g["spd"] = dir * randf_range(0.025, 0.05)
	g["x"] = randf_range(0.0, 1.0) if first else (-0.1 if dir > 0.0 else 1.1)
	g["y"] = randf_range(0.03, 0.10)
	g["ph"] = randf() * TAU
	g["s"] = 1.0 if randf() < 0.7 else 2.0     # 2 = mais perto (maior)
	g["wait"] = 0.0 if first else randf_range(2.0, 10.0)

static func _unit(vp: Vector2) -> float:
	return maxf(3.0, round(vp.y / 270.0))

func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(floorf(x), floorf(y), w, h), c)

# Nível do mar (topo da camada de trás), com a maré.
func _level(vp: Vector2, u: float) -> float:
	var tide: float = sin(_t * TAU / TIDE_PERIOD) * 3.0
	return roundf(vp.y * 0.855 / u + tide) * u

# Altura (em pixels de tela) da superfície da camada `lyr` na coluna x.
func _surface(lyr: int, x: float, u: float, level: float) -> float:
	var amp: float = [1.6, 2.2, 2.8][lyr]
	var wl: float = [30.0, 40.0, 54.0][lyr] * u
	var spd: float = [0.5, -0.7, 1.0][lyr]
	var off: float = [0.0, 6.0, 13.0][lyr]
	var h: float = sin(x / wl * TAU + _t * spd) + 0.45 * sin(x / (wl * 0.43) * TAU - _t * spd * 1.7 + float(lyr))
	return level + off * u - roundf(h * amp) * u

func _draw() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var u: float = _unit(vp)
	var level: float = _level(vp, u)
	var lamp: Vector2 = _lighthouse_lamp(vp, u, level)
	_draw_beam(vp, u, lamp)
	_draw_sea_layer(0, vp, u, level)
	_draw_glints(vp, u, level)
	_draw_lighthouse(vp, u, level)
	_draw_wreck(vp, u, level)
	_draw_sea_layer(1, vp, u, level)
	_draw_sea_layer(2, vp, u, level)
	for d in _discs:
		_draw_disc(d, vp, u, level)
	_draw_ripples(vp, u, level)
	for g in _gulls:
		_draw_gull(g, vp, u)

func _draw_sea_layer(lyr: int, vp: Vector2, u: float, level: float) -> void:
	var colw: float = u * 2.0
	var col: Color = SEA[lyr]
	var crest: Color = col.lightened(0.22)
	var n: int = int(ceil(vp.x / colw)) + 1
	var prev: float = _surface(lyr, -colw, u, level)
	for i in range(n):
		var x: float = float(i) * colw
		var y: float = _surface(lyr, x, u, level)
		var nxt: float = _surface(lyr, x + colw, u, level)
		_px(x, y, colw, vp.y - y + u, col)
		_px(x, y, colw, u, crest)
		# espuma: nas cristas (ponto mais alto da vizinhança), mais forte na frente
		if y <= prev and y <= nxt:
			var fa: float = [0.35, 0.55, 0.8][lyr]
			_px(x - u, y - u, colw + u * 2.0, u, Color(FOAM, fa * 0.6))
			_px(x, y - u, colw, u, Color(FOAM, fa))
			if lyr == 2:
				_px(x + u, y + u, u, u, Color(FOAM, 0.35))
		prev = y

# Riscos de corrente dentro da água da frente (andam devagar para os lados).
func _draw_ripples(vp: Vector2, u: float, level: float) -> void:
	var base: float = level + 13.0 * u
	for i in range(34):
		var hx: float = fposmod(float(i) * 0.381966 + _t * (0.004 + 0.003 * float(i % 3)) * (1.0 if i % 2 else -1.0), 1.0)
		var row: int = 3 + (i * 5) % 14
		var y: float = base + float(row) * u * 1.5
		if y > vp.y:
			continue
		var x: float = roundf(hx * vp.x / u) * u
		var w: float = float(3 + (i * 3) % 6) * u
		_px(x, y, w, u, Color(SEA[2].lightened(0.12), 0.8))
		if i % 4 == 0:
			_px(x + w * 0.3, y + u, w * 0.4, u, Color(SEA[0], 0.6))

# Brilhos de sol piscando na água de trás.
func _draw_glints(vp: Vector2, u: float, level: float) -> void:
	for i in range(26):
		var hx: float = fposmod(float(i) * 0.6180339 + 0.13, 1.0)
		var k: float = sin(_t * (1.3 + 0.17 * float(i % 5)) + float(i) * 2.7)
		if k < 0.82:
			continue
		var x: float = roundf(hx * vp.x / u) * u
		var y: float = _surface(0, x, u, level) + u * float(2 + (i * 7) % 4)
		var a: float = (k - 0.82) / 0.18
		_px(x, y, u * 2.0, u, Color(SUN, 0.55 * a))
		_px(x + u * 0.5, y - u, u, u, Color(SUN, 0.25 * a))

# ------------------------------------------------------------------ farol
const LH_X := 0.125         # centro do farol (fração da largura)
const LH_H := 18            # altura da torre (pixels da arte)

func _lighthouse_base(vp: Vector2, u: float, _lvl: float) -> Vector2:
	# a pedra é fixa: quem sobe e desce é a água
	return Vector2(roundf(vp.x * LH_X / u) * u, roundf(vp.y * 0.855 / u) * u - u * 6.0)

func _lighthouse_lamp(vp: Vector2, u: float, level: float) -> Vector2:
	var b: Vector2 = _lighthouse_base(vp, u, level)
	return b + Vector2(0.0, -float(LH_H + 4) * u)

func _draw_lighthouse(vp: Vector2, u: float, level: float) -> void:
	var b: Vector2 = _lighthouse_base(vp, u, level)
	# pedra: morrinho em escadinha que entra na água
	for r in range(14):
		var hw: float = float(8 + r * 2)
		var y: float = b.y + float(r) * u
		_px(b.x - hw * u, y, hw * 2.0 * u, u, ROCK[1])
		_px(b.x - hw * u, y, u * 2.0, u, ROCK[2])
		_px(b.x + (hw - 4.0) * u, y, u * 4.0, u, ROCK[0])
	# torre: afina para cima, faixas alternadas, lado direito na sombra
	for r in range(LH_H):
		var hw2: float = roundf(lerpf(5.0, 3.0, float(r) / float(LH_H)))
		var y2: float = b.y - float(r + 1) * u
		var band: bool = (floori(r / 5.0) % 2) == 0
		var c: Color = TOWER_A if band else TOWER_B
		_px(b.x - hw2 * u, y2, hw2 * 2.0 * u, u, c)
		_px(b.x - hw2 * u, y2, u, u, c.lightened(0.15))
		_px(b.x + (hw2 - 2.0) * u, y2, u * 2.0, u, TOWER_SH)
	# janelinhas
	for wy in [6, 12]:
		_px(b.x - u * 0.5, b.y - float(wy) * u, u, u * 2.0, Color("1a1820"))
	# varanda, lanterna e teto
	var top: float = b.y - float(LH_H) * u
	_px(b.x - u * 5.0, top - u, u * 10.0, u, Color("231f26"))
	_px(b.x - u * 4.0, top - u * 2.0, u, u, Color("231f26"))
	_px(b.x + u * 3.0, top - u * 2.0, u, u, Color("231f26"))
	var on: float = 0.75 + 0.25 * sin(_t * 3.1)
	_px(b.x - u * 2.0, top - u * 5.0, u * 4.0, u * 3.0, Color(SUN, on))
	_px(b.x - u, top - u * 4.0, u * 2.0, u, Color("fff4c8", on))
	_px(b.x - u * 3.0, top - u * 6.0, u * 6.0, u, Color("4a2a2c"))
	_px(b.x - u * 2.0, top - u * 7.0, u * 4.0, u, Color("4a2a2c"))
	_px(b.x - u * 0.5, top - u * 8.0, u, u, Color("231f26"))
	# halo da lâmpada em losango
	var lamp: Vector2 = _lighthouse_lamp(vp, u, level)
	for d in range(1, 5):
		var ga: float = 0.10 * on * (1.0 - float(d) / 5.0)
		_px(lamp.x - u * float(2 + d), lamp.y - u * float(d) * 0.5 - u, u * float(4 + d * 2), u * float(2 + d), Color(SUN, ga))

# Facho girando: uma cunha em escadinha que vai até a borda, larga quando aponta
# para os lados e some quando aponta para a gente / para trás (meia-volta).
func _draw_beam(vp: Vector2, u: float, lamp: Vector2) -> void:
	var ang: float = _t * TAU / BEAM_PERIOD
	var dir: float = cos(ang)                 # +1 = direita, -1 = esquerda
	var vis: float = absf(dir)
	if vis < 0.08:
		return
	var front: bool = sin(ang) > 0.0          # na frente: mais forte
	var a0: float = (0.10 if front else 0.05) * smoothstep(0.08, 0.5, vis)
	var reach: float = (vp.x - lamp.x if dir > 0.0 else lamp.x) * minf(1.0, vis * 1.6) + 40.0
	var step: float = u * 2.0
	var n: int = int(reach / step)
	for i in range(n):
		var k: float = float(i) / float(maxi(1, n))
		var half: float = roundf(1.0 + k * 22.0 * (0.4 + 0.6 * vis)) * u
		var x: float = lamp.x + dir * float(i) * step - (step if dir < 0.0 else 0.0)
		var a: float = a0 * (1.0 - k * 0.85)
		_px(x, lamp.y - half, step, half * 2.0, Color(SUN, a))
		_px(x, lamp.y - half * 0.35, step, half * 0.7, Color(SUN, a * 0.8))

# ------------------------------------------------------------------ naufrágio
func _draw_wreck(vp: Vector2, u: float, level: float) -> void:
	var bx: float = roundf(vp.x * 0.222 / u) * u
	var by: float = level + u * 2.0
	# casco virado aparecendo na água
	for r in range(5):
		var hw: float = float(14 - r * 2)
		_px(bx - hw * u, by - float(r) * u, hw * 2.0 * u, u, WOOD[1])
		_px(bx - hw * u, by - float(r) * u, u * 2.0, u, WOOD[2])
	# costelas quebradas
	for k in range(3):
		var rx: float = bx - u * float(8 - k * 6)
		for j in range(4 + k % 2 * 2):
			_px(rx + floorf(j / 2.0) * u, by - u * float(5 + j), u, u, WOOD[0])
	# mastro inclinado
	var mast_h: int = 19
	var lean: float = 0.3
	var foot := Vector2(bx + u * 2.0, by - u * 4.0)
	var tip := foot
	for j in range(mast_h):
		var p := foot + Vector2(roundf(float(j) * lean) * u, -float(j) * u)
		_px(p.x, p.y, u * 2.0, u, WOOD[1])
		_px(p.x, p.y, u, u, WOOD[2])
		tip = p
	# verga e vela rasgada balançando
	var yard: Vector2 = foot + Vector2(roundf(float(mast_h - 4) * lean) * u, -float(mast_h - 4) * u)
	_px(yard.x - u * 7.0, yard.y, u * 14.0, u, WOOD[0])
	var flap: float = sin(_t * 2.3)
	for r in range(8):
		var w: float = float(11 - r) - (0.0 if r % 3 else 3.0)
		var sx: float = yard.x - u * 6.0 + roundf(flap * float(r) * 0.25) * u
		_px(sx, yard.y + float(r + 1) * u, w * u, u, Color(SAIL, 0.85 - float(r) * 0.03))
		if r % 4 == 1:
			_px(sx + u * 3.0, yard.y + float(r + 1) * u, u * 2.0, u, Color(0, 0, 0, 0.35))   # rasgo
	# bandeirola no topo
	var fl: float = roundf(sin(_t * 4.0) * 1.0)
	_px(tip.x + u * 2.0, tip.y, u * 4.0, u, Color("6b3a3c"))
	_px(tip.x + u * 5.0, tip.y + fl * u, u * 3.0, u, Color("6b3a3c"))

# ------------------------------------------------------------------ discos à deriva
func _draw_disc(d: Dictionary, vp: Vector2, u: float, level: float) -> void:
	var x: float = roundf(float(d["x"]) * vp.x / u) * u
	var y: float = _surface(2, x, u, level) + u * 2.0 + roundf(sin(_t * 1.4 + float(d["ph"])) * 1.0) * u
	var tilt: int = int(roundf(sin(_t * 0.9 + float(d["ph"])) * 1.0))
	var rr: Array = [[-4, 4, 1], [-6, 6, 0], [-6, 6, 0], [-6, 6, 2], [-4, 4, 2]]   # [x0, x1, cor]: face, borda clara, lado
	for r in range(rr.size()):
		var e: Array = rr[r]
		var c: Color = DISC[int(e[2])]
		var sh: float = float(tilt * (r - 2)) * 0.5 * u
		_px(x + float(e[0]) * u + sh, y + float(r - 2) * u, float(int(e[1]) - int(e[0])) * u, u, c)
	# losango gravado na face (só o contorno)
	_px(x - u, y - u, u, u, DISC[2])
	_px(x + u, y - u, u, u, DISC[2])
	_px(x, y - u * 2.0, u, u, DISC[2])
	_px(x, y, u, u, DISC[2])
	# linha d'água: a metade de baixo afunda, com espuma batendo na borda
	_px(x - u * 7.0, y + u, u * 15.0, u * 2.0, SEA[2])
	_px(x - u * 7.0, y + u, u * 2.0, u, Color(FOAM, 0.7))
	_px(x + u * 6.0, y + u, u * 2.0, u, Color(FOAM, 0.7))

# ------------------------------------------------------------------ gaivotas
func _draw_gull(g: Dictionary, vp: Vector2, u: float) -> void:
	if float(g["wait"]) > 0.0:
		return
	var s: float = u * float(g["s"]) * 0.5
	s = maxf(2.0, roundf(s))
	var x: float = float(g["x"]) * vp.x
	var y: float = float(g["y"]) * vp.y + sin(_t * 0.8 + float(g["ph"])) * 10.0
	var up: bool = sin(_t * 7.0 + float(g["ph"])) > 0.0
	var c := Color(GULL, 0.8)
	# corpo
	_px(x, y, s * 2.0, s, c)
	if up:
		_px(x - s * 2.0, y - s, s * 2.0, s, c)
		_px(x - s * 3.0, y - s * 2.0, s, s, c)
		_px(x + s * 2.0, y - s, s * 2.0, s, c)
		_px(x + s * 4.0, y - s * 2.0, s, s, c)
	else:
		_px(x - s * 2.0, y, s * 2.0, s, c)
		_px(x - s * 3.0, y + s, s, s, c)
		_px(x + s * 2.0, y, s * 2.0, s, c)
		_px(x + s * 4.0, y + s, s, s, c)

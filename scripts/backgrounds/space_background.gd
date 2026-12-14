class_name SpaceBackground
extends CanvasLayer

# Fundo de "universo": céu ameixa bem escuro, nebulosas em blocos (pixel art),
# estrelas que cintilam em 3 camadas com deriva lenta e uma estrela cadente de
# tempos em tempos. Tudo procedural (nenhum asset), na paleta do jogo.
# Uso: add_child(SpaceBackground.new()) em qualquer cena — fica atrás de tudo.

const NEBULA_SIZE := Vector2i(192, 108)   # textura baixa, ampliada sem filtro
const SKY_TOP := Color("#14101a")
const SKY_BOTTOM := Color("#2a1f33")
const STAR_COLORS: Array[Color] = [
	Color("#efe6cf"), Color("#efe6cf"), Color("#efe6cf"), Color("#cfc3a6"),
	Color("#d9a441"), Color("#7c6489"), Color("#3f7f9a"),
]

# {frac_y: 0..1 de profundidade, count, size(px nativos), speed(px/s), alpha}
const LAYERS: Array[Dictionary] = [
	{"count": 170, "size": 2.0, "speed": 3.0, "alpha": 0.6},
	{"count": 80, "size": 3.0, "speed": 7.0, "alpha": 0.85},
	{"count": 26, "size": 4.0, "speed": 14.0, "alpha": 1.0},
]

static var _island_cache: Dictionary = {}   # caminho -> Texture2D

# Ilhas-tabuleiro flutuantes (sprites em assets/sprites/menu/ilhas); escala de pixel
# e brilho por profundidade (longe = menor, mais escuro e mais lento).
# ilha_<grupo>_1..5.png. "menu" (as do tutorial) aparecem sempre; as de cada
# bioma só depois que o jogador visitou aquele bioma pelo menos uma vez.
const ISLAND_PATTERN := "res://assets/sprites/menu/ilhas/ilha_%s_%d.png"
const ISLAND_GROUPS: Array[String] = ["menu", "floresta", "deserto", "mina", "cume", "caldeira", "costa", "arquivo"]
const ISLAND_VARIANTS: int = 5
const ISLAND_DEPTHS: Array[Dictionary] = [
	{"scale": 0.5, "tint": 0.55, "speed": 4.0, "bob": 4.0},
	{"scale": 0.7, "tint": 0.75, "speed": 8.0, "bob": 6.0},
	{"scale": 0.95, "tint": 0.95, "speed": 13.0, "bob": 8.0},
]
const PIECE_PATHS: Array[String] = [
	"res://assets/sprites/pieces/white.png", "res://assets/sprites/pieces/black.png",
	"res://assets/sprites/pieces/white-king.png", "res://assets/sprites/pieces/black-king.png",
]

var _stars: Array[Dictionary] = []   # {layer, x, y, color, phase, rate, cross}
var _canvas: Node2D
var _t: float = 0.0
# Transparência das ilhas/peças (menor = mais discretas; usado nos mapas, onde há texto por cima).
var floater_alpha: float = 1.0
# Bioma do mapa ("floresta", "deserto", "mina"; vazio = roxo padrão do menu/
# tutorial). Troca o céu, as nebulosas e as estrelas. A mina não tem ilhas
# voando (é uma caverna). Defina ANTES de add_child().
var biome: String = ""
# sky_top, sky_bottom, nebulosa A (3 níveis), nebulosa B (3 níveis), estrelas
const BIOME_SKY: Dictionary = {
	# O Lado de Baixo (Irmão): céu vinho, nebulosa vermelha como o ambiente da cena do Irmão
	"irmao": {
		"top": Color("#170a10"), "bottom": Color("#2a0f16"),
		"a": [Color(0.70, 0.16, 0.18, 0.05), Color(0.75, 0.18, 0.20, 0.09), Color(0.85, 0.24, 0.24, 0.14)],
		"b": [Color(0.55, 0.20, 0.45, 0.03), Color(0.58, 0.22, 0.48, 0.06), Color(0.66, 0.28, 0.55, 0.09)],
		"stars": [Color("#f2e3d0"), Color("#f2e3d0"), Color("#ff9a8a"), Color("#e8857a"), Color("#d9a441"), Color("#efe6cf")],
	},
	"floresta": {
		"top": Color("#0f1a16"), "bottom": Color("#18281f"),
		"a": [Color(0.28, 0.58, 0.36, 0.05), Color(0.30, 0.62, 0.38, 0.09), Color(0.40, 0.72, 0.46, 0.14)],
		"b": [Color(0.60, 0.62, 0.25, 0.03), Color(0.65, 0.66, 0.28, 0.06), Color(0.72, 0.72, 0.34, 0.09)],
		"stars": [Color("#efe6cf"), Color("#efe6cf"), Color("#cfe0b0"), Color("#d9a441"), Color("#7fa874"), Color("#a9c98f")],
	},
	"deserto": {
		"top": Color("#1f1610"), "bottom": Color("#36261a"),
		"a": [Color(0.80, 0.56, 0.26, 0.05), Color(0.82, 0.58, 0.27, 0.09), Color(0.90, 0.66, 0.32, 0.13)],
		"b": [Color(0.72, 0.34, 0.24, 0.03), Color(0.75, 0.37, 0.25, 0.06), Color(0.82, 0.44, 0.30, 0.09)],
		"stars": [Color("#f2e3b0"), Color("#f2e3b0"), Color("#e3c98a"), Color("#d98f4a"), Color("#efe6cf"), Color("#c9a45e")],
	},
	"mina": {
		"top": Color("#0d1c22"), "bottom": Color("#12272b"),
		"a": [Color(0.20, 0.55, 0.55, 0.05), Color(0.22, 0.60, 0.58, 0.09), Color(0.30, 0.70, 0.66, 0.13)],
		"b": [Color(0.40, 0.65, 0.80, 0.03), Color(0.42, 0.70, 0.85, 0.06), Color(0.50, 0.78, 0.90, 0.09)],
		"stars": [Color("#efe6cf"), Color("#a9dcef"), Color("#7fd1c0"), Color("#6fb6d8"), Color("#cfeee6")],
	},
	"cume": {
		"top": Color("#0b1424"), "bottom": Color("#16243a"),
		"a": [Color(0.30, 0.80, 0.66, 0.04), Color(0.34, 0.86, 0.70, 0.07), Color(0.44, 0.92, 0.76, 0.11)],
		"b": [Color(0.55, 0.62, 0.95, 0.03), Color(0.60, 0.66, 0.98, 0.06), Color(0.72, 0.76, 1.00, 0.09)],
		"stars": [Color("#f4f7fa"), Color("#f4f7fa"), Color("#e4f6ff"), Color("#a9dcef"), Color("#6fe0b8"), Color("#b79cf0")],
	},
	"caldeira": {
		"top": Color("#140c10"), "bottom": Color("#2e1414"),
		"a": [Color(0.85, 0.30, 0.15, 0.05), Color(0.90, 0.34, 0.16, 0.09), Color(0.96, 0.45, 0.20, 0.13)],
		"b": [Color(0.40, 0.28, 0.32, 0.04), Color(0.45, 0.32, 0.36, 0.07), Color(0.55, 0.40, 0.42, 0.10)],
		"stars": [Color("#efe6cf"), Color("#ffe08a"), Color("#ffa53a"), Color("#f0662a"), Color("#b8aeab")],
	},
	# Costa do Farol: espaço no alto, fim de tarde no horizonte (mar embaixo).
	"costa": {
		"top": Color("#17162e"), "bottom": Color("#f6b88a"),
		"a": [Color(0.94, 0.55, 0.36, 0.05), Color(0.95, 0.58, 0.38, 0.09), Color(0.98, 0.68, 0.42, 0.13)],
		"b": [Color(0.45, 0.78, 0.78, 0.03), Color(0.48, 0.80, 0.80, 0.06), Color(0.55, 0.86, 0.84, 0.09)],
		"stars": [Color("#efe6cf"), Color("#f5d070"), Color("#f0a060"), Color("#bfe6e0"), Color("#b79cf0")],
	},
	# Arquivo das Horas: penumbra azul-petróleo com poeira dourada.
	"arquivo": {
		"top": Color("#0e1a20"), "bottom": Color("#1f3a44"),
		"a": [Color(0.96, 0.82, 0.44, 0.04), Color(0.96, 0.82, 0.44, 0.07), Color(0.98, 0.86, 0.50, 0.11)],
		"b": [Color(0.17, 0.32, 0.38, 0.05), Color(0.20, 0.36, 0.42, 0.08), Color(0.26, 0.44, 0.50, 0.12)],
		"stars": [Color("#f5d070"), Color("#f5d070"), Color("#e0b84a"), Color("#f1e6c8"), Color("#c4ad7c")],
	},
}
static var _nebula_cache: Dictionary = {}
# Mapa da Mina: dentro de uma gruta o céu vira um brilho de cristais (0..1, suavizado).
var cave_glow: float = 0.0
var _cave_t: float = 0.0
var _cave_fx: Node2D
var _cave_sparks: Array[Dictionary] = []   # {x, y, speed, size, color, phase, rate}
var _cave_blobs: Array[Dictionary] = []    # {x, y, r, color, phase, ax, ay}
var _cave_shards: Array[Dictionary] = []   # {x, y, size, color, phase, spin}
static var _blob_tex: ImageTexture = null
const CAVE_COLORS: Array[Color] = [
	Color(0.62, 0.45, 0.95), Color(0.66, 0.88, 1.0), Color(0.35, 0.85, 0.65), Color(0.85, 0.6, 1.0),
]
var _shoot_timer: float = 6.0
var _shoot: Dictionary = {}          # {pos, dir, life}
var _floaters: Array[Dictionary] = []   # ilhas e peças: {node, x, y, vx, vy, phase, bob, flip}

func _init() -> void:
	layer = -100
	follow_viewport_enabled = false

func _ready() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 90210

	# 1. Céu em degradê (2 ColorRects não precisam de textura: usa shader-free
	# gradiente por GradientTexture2D).
	var grad = Gradient.new()
	grad.set_color(0, BIOME_SKY[biome]["top"] if BIOME_SKY.has(biome) else SKY_TOP)
	grad.set_color(1, BIOME_SKY[biome]["bottom"] if BIOME_SKY.has(biome) else SKY_BOTTOM)
	if biome == "costa":
		# Costa: espaço no alto clareando até um horizonte de praia no fim de tarde
		# (o mar fica lá embaixo, desenhado em _draw_costa_sea)
		for pt in COSTA_SKY:
			grad.add_point(pt[0], pt[1])
	var gtex = GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0, 0)
	gtex.fill_to = Vector2(0, 1)
	gtex.width = 4
	gtex.height = 256
	var sky = TextureRect.new()
	sky.texture = gtex
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)

	# 2. Nebulosas em blocos.
	var neb = TextureRect.new()
	neb.texture = _get_nebula(biome)
	neb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	neb.stretch_mode = TextureRect.STRETCH_SCALE
	neb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	neb.set_anchors_preset(Control.PRESET_FULL_RECT)
	neb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if biome == "costa":
		neb.modulate = Color(1, 1, 1, 0.7)
	add_child(neb)

	# 3. Estrelas.
	var star_cols: Array = BIOME_SKY[biome]["stars"] if BIOME_SKY.has(biome) else STAR_COLORS
	for li in range(LAYERS.size()):
		for i in range(int(LAYERS[li]["count"])):
			_stars.append({
				"layer": li,
				"x": rng.randf(),
				"y": rng.randf(),
				"color": star_cols[rng.randi() % star_cols.size()],
				"phase": rng.randf() * TAU,
				"rate": rng.randf_range(0.6, 2.4),
				"cross": li == 2 and rng.randf() < 0.45,
			})
	if biome == "costa":
		# estrelas só na metade de cima, sumindo conforme o céu clareia
		_stars = _stars.filter(func(st): return float(st["y"]) < 0.5)
		for st in _stars:
			st["fade"] = clampf((0.5 - float(st["y"])) / 0.25, 0.0, 1.0)
	_canvas = Node2D.new()
	_canvas.draw.connect(_draw_stars)
	add_child(_canvas)

	# 3b. Brilho de cristais (só aparece quando cave_glow > 0, na Mina).
	if biome == "mina":
		_build_cave_fx(rng)

	# 3c. Cume Congelado: aurora ondulando no alto e rajadas de neve cruzando a tela.
	if biome == "cume":
		_build_aurora(rng)

	# 3d. Caldeira: fumaça no alto, brilho de lava no horizonte, cinza e brasas.
	if biome == "caldeira":
		_build_caldeira_sky(rng)

	# 3e. Costa: sol baixo, nuvens de fim de tarde e gaivotas. Arquivo: janelas
	# altas, engrenagens girando ao fundo, livros voando e poeira dourada.
	if biome == "costa" or biome == "arquivo":
		_build_drift_sky(rng)

	# 4. Ilhas-tabuleiro e peças voando (da mais longe para a mais perto).
	if biome != "mina":
		_build_floaters(rng)

func _process(delta: float) -> void:
	_t += delta
	_shoot_timer -= delta
	if _shoot.is_empty() and _shoot_timer <= 0.0:
		var vp = get_viewport().get_visible_rect().size
		var dir = Vector2(-1.0, 0.45).normalized()
		_shoot = {
			"pos": Vector2(randf_range(vp.x * 0.45, vp.x * 1.0), randf_range(0.0, vp.y * 0.35)),
			"dir": dir, "life": 0.0,
		}
		_shoot_timer = randf_range(9.0, 16.0)
	if not _shoot.is_empty():
		_shoot["life"] += delta
		_shoot["pos"] += _shoot["dir"] * 900.0 * delta
		if _shoot["life"] > 0.7:
			_shoot = {}
	_canvas.queue_redraw()
	if _cave_fx != null:
		_cave_t = lerpf(_cave_t, cave_glow, minf(1.0, delta * 3.0))
		_cave_fx.visible = _cave_t > 0.01
		# dentro da gruta o próprio céu é tingido pela cor da vez (roxo -> azul -> verde)
		var tint: Color = Color.WHITE.lerp(_cave_cycle(0.0).lightened(0.25), 0.85 * _cave_t)
		_canvas.modulate = Color(tint.r, tint.g, tint.b, 1.0 - 0.2 * _cave_t)
		if _cave_fx.visible:
			_cave_fx.queue_redraw()
	_update_floaters(delta)
	if _aurora_fx != null:
		_aurora_fx.queue_redraw()
	if _smoke_fx != null:
		_smoke_fx.queue_redraw()
	if _glow_fx != null:
		_glow_fx.queue_redraw()
	if _drift_fx != null:
		_drift_fx.queue_redraw()

func _build_cave_fx(rng: RandomNumberGenerator) -> void:
	if _blob_tex == null:
		var n: int = 64
		var bi := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in range(n):
			for x in range(n):
				var d: float = Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() / (n / 2.0)
				var a: float = clampf(1.0 - d, 0.0, 1.0)
				bi.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
		_blob_tex = ImageTexture.create_from_image(bi)
	_cave_fx = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_cave_fx.material = mat
	_cave_fx.visible = false
	_cave_fx.draw.connect(_draw_cave)
	add_child(_cave_fx)
	for i in range(8):
		_cave_blobs.append({
			"x": rng.randf(), "y": rng.randf(), "r": rng.randf_range(0.22, 0.45),
			"color": CAVE_COLORS[i % CAVE_COLORS.size()], "phase": rng.randf() * TAU,
			"ax": rng.randf_range(0.03, 0.09), "ay": rng.randf_range(0.03, 0.09),
		})
	for i in range(90):
		_cave_sparks.append({
			"x": rng.randf(), "y": rng.randf(), "speed": rng.randf_range(0.01, 0.045),
			"size": float(rng.randi_range(1, 3)), "color": CAVE_COLORS[rng.randi() % CAVE_COLORS.size()].lerp(Color.WHITE, rng.randf_range(0.0, 0.5)),
			"phase": rng.randf() * TAU, "rate": rng.randf_range(1.2, 3.6),
		})
	for i in range(14):
		_cave_shards.append({
			"x": rng.randf(), "y": rng.randf(), "size": rng.randf_range(0.015, 0.05),
			"color": CAVE_COLORS[rng.randi() % CAVE_COLORS.size()], "phase": rng.randf() * TAU,
			"spin": rng.randf_range(-0.25, 0.25),
		})

# Cores dos cristais (violeta, gelo, esmeralda) alternando devagar; `offset` (0..1) defasa o ciclo.
const CAVE_CYCLE: Array = [Color(0.55, 0.22, 0.95), Color(0.16, 0.42, 1.0), Color(0.12, 0.80, 0.36)]   # roxo, azul, verde
const CAVE_CYCLE_SECS: float = 6.0   # tempo em cada cor

func _cave_cycle(ofs: float) -> Color:
	var n: int = CAVE_CYCLE.size()
	var f: float = fposmod(_t / CAVE_CYCLE_SECS + ofs * float(n), float(n))
	var i: int = int(f)
	var k: float = f - float(i)
	k = k * k * (3.0 - 2.0 * k)
	var a: Color = CAVE_CYCLE[i]
	var b: Color = CAVE_CYCLE[(i + 1) % n]
	return a.lerp(b, k)

func _draw_cave() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var u: float = _unit(vp)
	var g: float = _cave_t
	# Banho de cor dos cristais.
	var wash: Color = _cave_cycle(0.0)
	wash.a = 0.5 * g
	_cave_fx.draw_rect(Rect2(Vector2.ZERO, vp), wash)
	# Manchas de luz macias que derivam devagar.
	for b in _cave_blobs:
		var bx: float = (float(b["x"]) + float(b["ax"]) * sin(_t * 0.15 + float(b["phase"]))) * vp.x
		var by: float = (float(b["y"]) + float(b["ay"]) * cos(_t * 0.12 + float(b["phase"]))) * vp.y
		var rr: float = float(b["r"]) * vp.x
		var col: Color = _cave_cycle(float(b["phase"]) / TAU * 0.5).lightened(0.15)
		col.a = (0.26 + 0.08 * sin(_t * 0.7 + float(b["phase"]))) * g
		_cave_fx.draw_texture_rect(_blob_tex, Rect2(Vector2(bx - rr, by - rr), Vector2(rr * 2.0, rr * 2.0)), false, col)
	# Cacos de cristal (losangos) girando devagar.
	for sh in _cave_shards:
		var cx: float = float(sh["x"]) * vp.x
		var cy: float = float(sh["y"]) * vp.y + 14.0 * sin(_t * 0.5 + float(sh["phase"]))
		var sz: float = float(sh["size"]) * vp.y
		var wv: float = absf(cos(_t * float(sh["spin"]) + float(sh["phase"])))
		var col2: Color = sh["color"]
		col2.a = (0.16 + 0.12 * sin(_t * 1.3 + float(sh["phase"]))) * g
		var pts := PackedVector2Array([
			Vector2(cx, cy - sz), Vector2(cx + sz * 0.55 * wv, cy), Vector2(cx, cy + sz), Vector2(cx - sz * 0.55 * wv, cy),
		])
		_cave_fx.draw_colored_polygon(pts, col2)
	# Faíscas em cruz que sobem e piscam.
	for sp in _cave_sparks:
		var sx: float = float(sp["x"]) * vp.x
		var sy: float = fposmod(float(sp["y"]) - _t * float(sp["speed"]), 1.0) * vp.y
		var tw: float = 0.5 + 0.5 * sin(_t * float(sp["rate"]) + float(sp["phase"]))
		tw = floor(tw * 3.0) / 3.0
		var col3: Color = sp["color"]
		col3.a = (0.25 + 0.75 * tw) * g
		var sz2: float = float(sp["size"]) * u * 0.5
		var p := Vector2(floor(sx), floor(sy))
		_cave_fx.draw_rect(Rect2(p, Vector2(sz2, sz2)), col3)
		if tw > 0.6:
			var arm: float = sz2 * 2.0
			col3.a *= 0.6
			_cave_fx.draw_rect(Rect2(p + Vector2(-arm, 0), Vector2(arm, sz2)), col3)
			_cave_fx.draw_rect(Rect2(p + Vector2(sz2, 0), Vector2(arm, sz2)), col3)
			_cave_fx.draw_rect(Rect2(p + Vector2(0, -arm), Vector2(sz2, arm)), col3)
			_cave_fx.draw_rect(Rect2(p + Vector2(0, sz2), Vector2(sz2, arm)), col3)

func _unit(vp: Vector2) -> float:
	# Tamanho de "pixel" das estrelas: inteiro, cresce com a resolução.
	return maxf(2.0, round(vp.y / 540.0) * 2.0)

func _draw_stars() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var u: float = _unit(vp)
	for s in _stars:
		var L: Dictionary = LAYERS[s["layer"]]
		var sz: float = float(L["size"]) * u * 0.5
		var drift: float = _t * float(L["speed"])
		var x: float = fposmod(s["x"] * vp.x - drift, vp.x)
		var y: float = s["y"] * vp.y
		var tw: float = 0.5 + 0.5 * sin(_t * s["rate"] + s["phase"])
		# Cintilação em degraus (pixel art): 3 níveis de brilho.
		tw = floor(tw * 3.0) / 3.0
		var a: float = float(L["alpha"]) * (0.35 + 0.65 * tw) * float(s.get("fade", 1.0))
		var c: Color = s["color"]
		c.a = a
		var p = Vector2(floor(x), floor(y))
		_canvas.draw_rect(Rect2(p, Vector2(sz, sz)), c)
		if s["cross"]:
			var arm: float = sz * (1.0 + tw)
			var ca = c
			ca.a = a * 0.6
			_canvas.draw_rect(Rect2(p + Vector2(-arm, 0), Vector2(arm, sz)), ca)
			_canvas.draw_rect(Rect2(p + Vector2(sz, 0), Vector2(arm, sz)), ca)
			_canvas.draw_rect(Rect2(p + Vector2(0, -arm), Vector2(sz, arm)), ca)
			_canvas.draw_rect(Rect2(p + Vector2(0, sz), Vector2(sz, arm)), ca)
	# Estrela cadente: cabeça + rastro em blocos que somem.
	if not _shoot.is_empty():
		var life: float = _shoot["life"]
		var fade: float = clampf(1.0 - life / 0.7, 0.0, 1.0)
		for i in range(10):
			var q: Vector2 = _shoot["pos"] - _shoot["dir"] * (i * u * 3.0)
			var col = Color("#efe6cf") if i == 0 else Color("#d9a441")
			col.a = fade * (1.0 - i / 10.0)
			_canvas.draw_rect(Rect2(Vector2(floor(q.x), floor(q.y)), Vector2(u, u)), col)

# Textura de nebulosa: ruído fractal posterizado em 3 níveis, em 2 cores
# (violeta e azul-petróleo), com transparência — gerada uma vez e reaproveitada.
static func _get_nebula(biome_id: String = "") -> ImageTexture:
	if _nebula_cache.has(biome_id):
		return _nebula_cache[biome_id]
	var img = Image.create(NEBULA_SIZE.x, NEBULA_SIZE.y, false, Image.FORMAT_RGBA8)
	var n1 = FastNoiseLite.new()
	n1.seed = 7
	n1.frequency = 0.012
	n1.fractal_type = FastNoiseLite.FRACTAL_FBM
	n1.fractal_octaves = 4
	var n2 = FastNoiseLite.new()
	n2.seed = 31
	n2.frequency = 0.016
	n2.fractal_type = FastNoiseLite.FRACTAL_FBM
	n2.fractal_octaves = 3
	var violet = [Color(0.54, 0.36, 0.75, 0.05), Color(0.54, 0.36, 0.75, 0.09), Color(0.60, 0.44, 0.80, 0.14)]
	var teal = [Color(0.25, 0.50, 0.60, 0.04), Color(0.25, 0.50, 0.60, 0.07), Color(0.30, 0.58, 0.68, 0.11)]
	if BIOME_SKY.has(biome_id):
		violet = BIOME_SKY[biome_id]["a"]
		teal = BIOME_SKY[biome_id]["b"]
	for y in range(NEBULA_SIZE.y):
		for x in range(NEBULA_SIZE.x):
			var v: float = n1.get_noise_2d(x, y) * 0.5 + 0.5
			var w: float = n2.get_noise_2d(x + 400, y + 90) * 0.5 + 0.5
			var col := Color(0, 0, 0, 0)
			if v > 0.62:
				col = violet[2]
			elif v > 0.55:
				col = violet[1]
			elif v > 0.49:
				col = violet[0]
			if w > 0.64:
				col = col.blend(teal[2]) if col.a > 0.0 else teal[2]
			elif w > 0.57:
				col = col.blend(teal[1]) if col.a > 0.0 else teal[1]
			elif w > 0.52 and col.a == 0.0:
				col = teal[0]
			img.set_pixel(x, y, col)
	var out := ImageTexture.create_from_image(img)
	_nebula_cache[biome_id] = out
	return out


# ---------------------------------------------------------------------
# Ilhas-tabuleiro e peças voando
# ---------------------------------------------------------------------

func _build_floaters(_fixed_rng: RandomNumberGenerator) -> void:
	# Ilhas e peças usam semente aleatória a cada abertura (estrelas seguem fixas).
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var groups: Array = _available_islands()
	var vp = get_viewport().get_visible_rect().size
	# Ilhas: 3 longe, 3 médias, 2 perto — posições espalhadas, sem sorteio puro
	# para não amontoar.
	var plan: Array[Vector3] = [   # (x%, y%, depth)
		Vector3(0.08, 0.20, 0), Vector3(0.50, 0.10, 0), Vector3(0.88, 0.32, 0),
		Vector3(0.22, 0.72, 1), Vector3(0.70, 0.78, 1), Vector3(0.93, 0.08, 1),
		Vector3(0.04, 0.48, 2), Vector3(0.80, 0.55, 2),
	]
	# Garante uma ilha de cada grupo liberado; o resto sai sorteado sem repetir.
	var picks: Array = []
	var rest: Array = []
	for g in groups:
		var gl: Array = (g as Array).duplicate()
		gl.shuffle()
		if not gl.is_empty():
			picks.append(gl.pop_back())
		rest.append_array(gl)
	rest.shuffle()
	while picks.size() < plan.size() and not rest.is_empty():
		picks.append(rest.pop_back())
	if picks.is_empty():
		plan.clear()   # sem arte de ilha: só as peças
	while picks.size() < plan.size():   # poucas ilhas: repete
		picks.append(picks[rng.randi() % picks.size()])
	picks.resize(plan.size())
	picks.shuffle()
	for pi in range(plan.size()):
		var item: Vector3 = plan[pi]
		var d: Dictionary = ISLAND_DEPTHS[int(item.z)]
		var spr = Sprite2D.new()
		spr.texture = picks[pi]
		# Ilhas novas são arte grande: reduzidas por profundidade, com filtro suave.
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		spr.scale = Vector2(d["scale"], d["scale"])
		var t: float = d["tint"]
		spr.modulate = Color(t, t, t, 1.0 * floater_alpha)
		add_child(spr)
		_floaters.append({
			"node": spr, "x": clampf(item.x + rng.randf_range(-0.07, 0.07), 0.02, 0.98) * vp.x, "y": _floater_y(clampf(item.y + rng.randf_range(-0.09, 0.09), 0.04, 0.96)) * vp.y,
			"vx": float(d["speed"]) * (1.0 if rng.randf() < 0.5 else -1.0),
			"vy": 0.0, "phase": rng.randf() * TAU, "bob": float(d["bob"]), "flip": false, "island": true,
		})
	# Peças: reaproveita os sprites reais do jogo (brancas, pretas e damas).
	for i in range(10):
		var path: String = PIECE_PATHS[i % PIECE_PATHS.size()]
		if not ResourceLoader.exists(path):
			continue
		var spr = Sprite2D.new()
		spr.texture = load(path)   # peças do fundo: sempre as padrão (não a cor do jogador)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sc: int = 1 + (i % 2)   # 1x a 2x
		spr.scale = Vector2(sc, sc)
		var t: float = 0.45 + 0.12 * (sc - 2)
		spr.modulate = Color(t, t, t, 0.9 * floater_alpha)
		add_child(spr)
		_floaters.append({
			"node": spr, "x": rng.randf() * vp.x, "y": _floater_y(rng.randf()) * vp.y,
			"vx": rng.randf_range(-22.0, 22.0), "vy": 0.0 if biome == "costa" else rng.randf_range(-10.0, 10.0),
			"phase": rng.randf() * TAU, "bob": rng.randf_range(5.0, 12.0),
			"flip": rng.randf() < 0.4, "island": false, "base_scale": sc,
		})

# Costa: o que flutua fica no alto (entre 3% e 48% da tela), longe do mar.
func _floater_y(f: float) -> float:
	return 0.03 + f * 0.45 if biome == "costa" else f

# Texturas liberadas, separadas por grupo: [[menu...], [floresta...], ...]
func _available_islands() -> Array:
	var out: Array = []
	for g in ISLAND_GROUPS:
		if g != "menu" and not MetaProgress.visited_biomes.has(g):
			continue
		var gl: Array = []
		out.append(gl)
		for i in range(1, ISLAND_VARIANTS + 1):
			var path: String = ISLAND_PATTERN % [g, i]
			if not _island_cache.has(path) and ResourceLoader.exists(path):
				_island_cache[path] = load(path)
			if _island_cache.has(path):
				gl.append(_island_cache[path])
	return out

func _update_floaters(delta: float) -> void:
	var vp = get_viewport().get_visible_rect().size
	for f in _floaters:
		var n: Sprite2D = f["node"]
		f["x"] += f["vx"] * delta
		f["y"] += f["vy"] * delta
		var w: float = n.texture.get_width() * n.scale.x
		var h: float = n.texture.get_height() * n.scale.y
		# Dá a volta pela tela (com folga do tamanho do sprite).
		if f["x"] > vp.x + w:
			f["x"] = -w
		elif f["x"] < -w:
			f["x"] = vp.x + w
		if f["y"] > vp.y + h:
			f["y"] = -h
		elif f["y"] < -h:
			f["y"] = vp.y + h
		var bob: float = sin(_t * 0.7 + f["phase"]) * f["bob"]
		n.position = Vector2(floor(f["x"]), floor(f["y"] + bob))
		if f["flip"]:
			# Peça girando como moeda (achata na horizontal).
			var bs: float = f["base_scale"]
			n.scale.x = maxf(0.2, absf(cos(_t * 0.9 + f["phase"]))) * bs

# (As ilhas agora vêm prontas de assets/sprites/menu/ilhas/.)


# ---------------------------------------------------------------------------
# Cume Congelado: faixas de aurora (assets/sprites/mapa/ceu/cume/aurora_N.png)
# esticadas na largura da tela, ondulando e respirando devagar no alto do céu,
# e rajadas de neve (rajada_N.png) que cruzam a tela com o vento.
# ---------------------------------------------------------------------------
const AURORA_DIR := "res://assets/sprites/mapa/ceu/cume/"
var _aurora_fx: Node2D = null
var _aurora_bands: Array = []   # [Texture2D, y (fração), escala, velocidade, fase]
var _sky_gusts: Array = []      # [Texture2D, y (fração), velocidade, atraso, escala]
var _sky_flakes: Array = []     # [x, y (frações), queda px/s, fase, forma]

func _build_aurora(rng: RandomNumberGenerator) -> void:
	_aurora_fx = Node2D.new()
	_aurora_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_aurora_fx.material = mat
	_aurora_fx.draw.connect(_draw_aurora)
	add_child(_aurora_fx)
	var ys: Array[float] = [0.06, 0.14, 0.24]
	for i in range(3):
		var p: String = AURORA_DIR + "aurora_%d.png" % (i + 1)
		if ResourceLoader.exists(p):
			_aurora_bands.append([load(p), ys[i], 4.0 - float(i) * 0.5, rng.randf_range(6.0, 14.0) * (1.0 if i % 2 == 0 else -1.0), rng.randf() * TAU])
	for i in range(140):
		_sky_flakes.append([rng.randf(), rng.randf(), rng.randf_range(20.0, 60.0), rng.randf() * TAU, 0 if i % 4 != 0 else (1 if i % 12 != 0 else 2)])
	for i in range(10):
		var gp: String = AURORA_DIR + "rajada_%d.png" % (i % 4 + 1)
		if ResourceLoader.exists(gp):
			_sky_gusts.append([load(gp), rng.randf_range(0.08, 0.95), rng.randf_range(0.10, 0.22), rng.randf() * 8.0, float(3 + i % 2)])

func _draw_aurora() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	# cada faixa aparece UMA vez (as pontas da arte já somem sozinhas), larga como a
	# tela, balançando de um lado para o outro e "respirando"
	var sc: float = maxf(2.0, floorf(vp.x / 320.0 * 0.95))
	for b in _aurora_bands:
		var tex: Texture2D = b[0]
		var tw: float = tex.get_width() * sc
		var th: float = tex.get_height() * sc
		var breathe: float = 0.30 + 0.25 * sin(_t * 0.22 + float(b[4]))
		var x0: float = round((vp.x - tw) * 0.5 + sin(_t * 0.05 + float(b[4])) * float(b[3]) * 6.0)
		var col_w: float = 4.0 * sc
		var cols: int = int(tex.get_width() / 4.0)
		for c in range(cols):
			var px: float = x0 + float(c) * col_w
			# ondulação: cada coluna de 4 px sobe e desce um pouco, como cortina
			var wave: float = round(sin(px * 0.005 + _t * 0.45 + float(b[4])) * 3.0) * sc
			_aurora_fx.draw_texture_rect_region(tex, Rect2(px, float(b[1]) * vp.y + wave, col_w, th),
				Rect2(float(c) * 4.0, 0.0, 4.0, tex.get_height()), Color(1, 1, 1, breathe))
	var wind: float = 0.4 + 0.6 * pow(maxf(0.0, sin(_t * 0.33 + 0.7)), 2.0)
	# neve no céu (atrás das ilhas e do tabuleiro), empurrada pelo mesmo vento
	var fu: float = 3.0
	for f in _sky_flakes:
		var fy: float = fposmod(float(f[1]) * vp.y + _t * float(f[2]), vp.y + 20.0) - 10.0
		var fx: float = fposmod(float(f[0]) * vp.x + _t * float(f[2]) * (0.8 + wind) + sin(_t * 0.8 + float(f[3])) * 10.0, vp.x + 20.0) - 10.0
		ForestBackground.draw_flake(_aurora_fx, Vector2(floorf(fx), floorf(fy)), fu, int(f[4]), Color(0.75, 0.82, 0.9, 0.35))
	for g in _sky_gusts:
		var gt: Texture2D = g[0]
		var gs: float = float(g[4])
		var gsz: Vector2 = gt.get_size() * gs
		var travel: float = vp.x + gsz.x * 2.0
		var cycle: float = travel / (vp.x * float(g[2]) * (0.6 + wind))
		var k: float = fposmod(_t + float(g[3]) * cycle, cycle) / cycle
		var a: float = sin(k * PI) * (0.25 + 0.45 * wind)
		_aurora_fx.draw_texture_rect(gt, Rect2(Vector2(-gsz.x + k * travel, float(g[1]) * vp.y).round(), gsz), false, Color(1, 1, 1, a))


# ---------------------------------------------------------------------------
# Caldeira: faixas de fumaça (fumaca_N) passando devagar no alto, brilho de lava
# (brilho_lava_N) pulsando no horizonte (embaixo), nuvens de cinza (nuvem_cinza_N)
# cruzando a tela e brasas subindo. Arte em assets/sprites/mapa/ceu/caldeira/.
# ---------------------------------------------------------------------------
const CALDEIRA_SKY_DIR := "res://assets/sprites/mapa/ceu/caldeira/"
var _smoke_fx: Node2D = null
var _glow_fx: Node2D = null
var _smoke_bands: Array = []    # [Texture2D, y (fração), velocidade, fase]
var _glow_bands: Array = []     # [Texture2D, y (fração do fundo), fase]
var _ash_clouds: Array = []     # [Texture2D, y, velocidade, atraso, escala]
var _embers: Array = []         # [x, y (frações), subida px/s, fase, tamanho]

func _build_caldeira_sky(rng: RandomNumberGenerator) -> void:
	_glow_fx = Node2D.new()
	_glow_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_fx.material = add
	_glow_fx.draw.connect(_draw_caldeira_glow)
	add_child(_glow_fx)
	_smoke_fx = Node2D.new()
	_smoke_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_smoke_fx.draw.connect(_draw_caldeira_smoke)
	add_child(_smoke_fx)
	var ys: Array[float] = [0.04, 0.13, 0.22]
	for i in range(3):
		var p: String = CALDEIRA_SKY_DIR + "fumaca_%d.png" % (i + 1)
		if ResourceLoader.exists(p):
			_smoke_bands.append([load(p), ys[i], rng.randf_range(5.0, 11.0) * (1.0 if i % 2 == 0 else -1.0), rng.randf() * TAU])
	for i in range(2):
		var gp: String = CALDEIRA_SKY_DIR + "brilho_lava_%d.png" % (i + 1)
		if ResourceLoader.exists(gp):
			_glow_bands.append([load(gp), 0.92 - float(i) * 0.06, rng.randf() * TAU])
	for i in range(8):
		var cp: String = CALDEIRA_SKY_DIR + "nuvem_cinza_%d.png" % (i % 4 + 1)
		if ResourceLoader.exists(cp):
			_ash_clouds.append([load(cp), rng.randf_range(0.10, 0.9), rng.randf_range(0.04, 0.09), rng.randf() * 8.0, float(3 + i % 2)])
	for i in range(70):
		_embers.append([rng.randf(), rng.randf(), rng.randf_range(14.0, 46.0), rng.randf() * TAU, 1 if i % 5 != 0 else 2])

func _draw_caldeira_glow() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var sc: float = maxf(2.0, ceilf(vp.x / 320.0))
	for b in _glow_bands:
		var tex: Texture2D = b[0]
		var sz: Vector2 = tex.get_size() * sc
		var a: float = 0.45 + 0.25 * sin(_t * 0.6 + float(b[2]))
		var y: float = round(float(b[1]) * vp.y - sz.y * 0.5)
		_glow_fx.draw_texture_rect(tex, Rect2(Vector2(round((vp.x - sz.x) * 0.5), y), sz), false, Color(1, 1, 1, a))
	# brasas subindo e balançando
	for e in _embers:
		var ey: float = fposmod(float(e[1]) * vp.y - _t * float(e[2]), vp.y + 20.0) - 10.0
		var ex: float = fposmod(float(e[0]) * vp.x + sin(_t * 0.9 + float(e[3])) * 14.0, vp.x)
		var life: float = clampf(ey / vp.y, 0.0, 1.0)   # some ao chegar no alto
		var s: float = 3.0 * float(e[4])
		var col := Color(1.0, 0.45 + 0.4 * life, 0.15, 0.25 + 0.45 * life)
		_glow_fx.draw_rect(Rect2(Vector2(floorf(ex / 3.0) * 3.0, floorf(ey / 3.0) * 3.0), Vector2(s, s)), col)

func _draw_caldeira_smoke() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var sc: float = maxf(2.0, floorf(vp.x / 320.0 * 0.95))
	for b in _smoke_bands:
		var tex: Texture2D = b[0]
		var tw: float = tex.get_width() * sc
		var th: float = tex.get_height() * sc
		var x0: float = round(fposmod(_t * float(b[2]) + float(b[3]) * 100.0, tw))
		var y: float = float(b[1]) * vp.y
		var a: float = 0.55 + 0.15 * sin(_t * 0.2 + float(b[3]))
		var x: float = x0 - tw
		while x < vp.x:
			_smoke_fx.draw_texture_rect(tex, Rect2(Vector2(x, y).round(), Vector2(tw, th)), false, Color(1, 1, 1, a))
			x += tw
	for g in _ash_clouds:
		var gt: Texture2D = g[0]
		var gs: float = float(g[4])
		var gsz: Vector2 = gt.get_size() * gs
		var travel: float = vp.x + gsz.x * 2.0
		var cycle: float = travel / (vp.x * float(g[2]))
		var k: float = fposmod(_t + float(g[3]) * cycle, cycle) / cycle
		var a2: float = sin(k * PI) * 0.6
		_smoke_fx.draw_texture_rect(gt, Rect2(Vector2(-gsz.x + k * travel, float(g[1]) * vp.y + k * 40.0).round(), gsz), false, Color(1, 1, 1, a2))


# ---------------------------------------------------------------------------
# Costa do Farol (assets/sprites/mapa/ceu/costa/) e Arquivo das Horas
# (assets/sprites/mapa/fundo/arquivo/): peças paradas + coisas cruzando a tela.
# ---------------------------------------------------------------------------
const COSTA_SKY_DIR := "res://assets/sprites/mapa/ceu/costa/"
const COSTA_SKY: Array = [[0.30, Color("2c2f58")], [0.50, Color("5a6a9c")], [0.64, Color("b98fa6")]]
const COSTA_HORIZON: float = 0.72    # linha do mar (fração da altura da tela)
const COSTA_SEA: Array = [Color("f0b48c"), Color("c99a94"), Color("8f8aa0"), Color("5f7a92"), Color("3f6680"), Color("2d4f6a"), Color("233e58")]
const ARQUIVO_SKY_DIR := "res://assets/sprites/mapa/fundo/arquivo/"
var _drift_fx: Node2D = null
var _drift_static: Array = []   # [Texture2D, pos (frações), escala, alpha]
var _drift_movers: Array = []   # [[Texture2D...frames], y, velocidade (fração/s), atraso, escala, dir, bob, alpha]
var _drift_gears: Array = []    # [Texture2D, pos (frações), escala, giro rad/s]
var _drift_dust: Array = []     # [x, y, vel, fase]
var _costa_sun: bool = false

func _sky_tex(dir: String, n: String) -> Texture2D:
	var p: String = dir + n + ".png"
	return load(p) if ResourceLoader.exists(p) else null

func _build_drift_sky(rng: RandomNumberGenerator) -> void:
	_drift_fx = Node2D.new()
	_drift_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_drift_fx.draw.connect(_draw_drift_sky)
	add_child(_drift_fx)
	if biome == "costa":
		# sol inteiro e redondo, longe (não há horizonte entre as ilhas): na lateral
		# direita, fora do tabuleiro; as ilhas e as nuvens passam na frente dele
		_costa_sun = true
		for i in range(6):
			var c := _sky_tex(COSTA_SKY_DIR, "nuvem_%d" % (i % 3 + 1))
			if c != null:
				_drift_movers.append([[c], rng.randf_range(0.06, 0.55), rng.randf_range(0.006, 0.014), rng.randf() * 60.0, float(3 + i % 2), 1.0, 0.0, 0.75])
		for i in range(5):
			var k: int = i % 2 + 1
			var a := _sky_tex(COSTA_SKY_DIR, "gaivota_%d_a" % k)
			var b := _sky_tex(COSTA_SKY_DIR, "gaivota_%d_b" % k)
			if a != null and b != null:
				# rente ao mar: um pouco acima da linha d'água e algumas já sobre ela
				_drift_movers.append([[a, b], rng.randf_range(COSTA_HORIZON - 0.10, COSTA_HORIZON + 0.08), rng.randf_range(0.03, 0.06), rng.randf() * 30.0, 3.0, -1.0 if i % 2 == 0 else 1.0, 8.0, 0.9])
	else:
		for i in range(2):
			var w := _sky_tex(ARQUIVO_SKY_DIR, "janela_%d" % (i + 1))
			if w != null:
				_drift_static.append([w, Vector2(0.12 if i == 0 else 0.88, 0.2), 4.0, 0.55])
		for i in range(5):
			var g := _sky_tex(ARQUIVO_SKY_DIR, "engrenagem_fundo_%d" % (i % 3 + 1))
			if g != null:
				_drift_gears.append([g, Vector2(rng.randf_range(0.05, 0.95), rng.randf_range(0.45, 0.95)), float(3 + i % 2), rng.randf_range(0.08, 0.2) * (1.0 if i % 2 == 0 else -1.0)])
		for i in range(6):
			var bk := _sky_tex(ARQUIVO_SKY_DIR, "livro_voando_%d" % (i % 4 + 1))
			if bk != null:
				_drift_movers.append([[bk], rng.randf_range(0.08, 0.8), rng.randf_range(0.015, 0.035), rng.randf() * 40.0, 3.0, -1.0 if i % 2 == 0 else 1.0, 14.0, 0.85])
		for i in range(60):
			_drift_dust.append([rng.randf(), rng.randf(), rng.randf_range(4.0, 12.0), rng.randf() * TAU])

# Mar da Costa lá embaixo: faixas cada vez mais altas (perspectiva), cristas de
# espuma andando, a linha do horizonte dourada e o reflexo do sol tremendo.
func _draw_costa_sea(vp: Vector2) -> void:
	var u: float = 4.0
	var H: float = round(vp.y * COSTA_HORIZON / u) * u
	var cols: Array = COSTA_SEA
	var y: float = H
	var hgt: float = u
	var i: int = 0
	while y < vp.y:
		var c: Color = cols[mini(i, cols.size() - 1)]
		_drift_fx.draw_rect(Rect2(0, y, vp.x, hgt + 1), c)
		# cristas: tracinhos de espuma andando devagar
		var n: int = 14 + i * 3
		for k in range(n):
			var sp: float = 6.0 + i * 3.0
			var x: float = fposmod(k * 137.0 * (1.0 + i * 0.13) + _t * sp * (1.0 if k % 2 == 0 else -0.6), vp.x + 60.0) - 30.0
			var w: float = round((8.0 + (k * 7 % 5) * 4.0 + i * 3.0) / u) * u
			var a: float = 0.35 + 0.25 * sin(_t * 1.3 + k)
			var fc: Color = Color(1.0, 0.86, 0.72, a) if i < 3 else Color(0.95, 0.7, 0.62, a * 0.8)
			_drift_fx.draw_rect(Rect2(round(x / u) * u, y + round(hgt * 0.3 / u) * u, w, u), fc)
		y += hgt
		hgt = round((u + i * i * 0.9) / u) * u
		i += 1
	# linha do horizonte
	_drift_fx.draw_rect(Rect2(0, H, vp.x, u), Color("ffd8a8"))
	# reflexo do sol: tracos ondulando na coluna embaixo dele
	var sx: float = round(vp.x * 0.905 / u) * u
	var yy: float = H + u
	var j: int = 0
	while yy < vp.y:
		var ww: float = round((60.0 + j * 10.0 + sin(_t * 2.0 + j) * 14.0) / u) * u
		var off: float = round(sin(_t * 1.6 + j * 1.7) * 10.0 / u) * u
		_drift_fx.draw_rect(Rect2(sx - ww * 0.5 + off, yy, ww, u), Color(1.0, 0.78, 0.42, 0.75 - j * 0.04))
		_drift_fx.draw_rect(Rect2(sx - ww * 0.25 + off, yy, ww * 0.5, u), Color(1.0, 0.93, 0.66, 0.7 - j * 0.04))
		yy += u * (3 + j)
		j += 1

# Sol da Costa (redondo, longe): halo pontilhado respirando, raios curtos piscando,
# corpo em faixas do amarelo ao coral com pontilhado na troca, borda iluminada no
# alto à esquerda (a luz das peças) e um brilho.
func _draw_costa_sun(vp: Vector2) -> void:
	var u: float = 6.0
	var c := Vector2(round(vp.x * 0.905 / u) * u, round(vp.y * 0.6 / u) * u)
	var r: int = 12
	var br: float = 0.5 + 0.5 * sin(_t * 0.6)
	# halo pontilhado (xadrez de pixels): denso perto, ralo longe; respira devagar
	for yy in range(-r - 7, r + 8):
		for xx in range(-r - 7, r + 8):
			var d: float = sqrt(float(xx * xx + yy * yy))
			if d <= r + 0.5 or d > r + 7.5:
				continue
			var ring: float = d - r
			var on: bool = (xx + yy) % 2 == 0 if ring < 3.5 else ((xx % 2 == 0) and (yy % 2 == 0))
			if not on:
				continue
			var al: float = (0.30 if ring < 2.0 else (0.18 if ring < 3.5 else 0.10)) * (0.8 + 0.4 * br)
			_drift_fx.draw_rect(Rect2(c + Vector2(xx, yy) * u, Vector2(u, u)), Color(0.98, 0.62, 0.36, al))
	# raios curtos piscando em volta (8 direções)
	for k in range(8):
		var ang: float = k * PI / 4.0 + PI / 8.0
		var ln: int = 2 + int(2.0 * (0.5 + 0.5 * sin(_t * 1.4 + k * 1.9)))
		for j in range(ln):
			var q: Vector2 = Vector2(cos(ang), sin(ang)) * (r + 3 + j)
			_drift_fx.draw_rect(Rect2(c + q.round() * u, Vector2(u, u)), Color(1.0, 0.85, 0.5, 0.45 - j * 0.1))
	# corpo: faixas de cor de cima (amarelo claro) para baixo (coral), com dither na troca
	var BANDS := [Color("fff0b8"), Color("fbe08a"), Color("f5c460"), Color("f2a24e"), Color("e8804a")]
	for yy in range(-r, r + 1):
		var hw: int = int(floor(sqrt(float(r * r - yy * yy)) + 0.5))
		var f: float = float(yy + r) / float(2 * r + 1) * BANDS.size()
		var bi: int = mini(int(f), BANDS.size() - 1)
		var frac: float = f - bi
		for xx in range(-hw, hw + 1):
			var col: Color = BANDS[bi]
			if frac > 0.72 and bi + 1 < BANDS.size() and (xx + yy) % 2 == 0:
				col = BANDS[bi + 1]
			var edge: bool = absi(xx) == hw or sqrt(float(xx * xx + yy * yy)) > r - 0.6
			if edge:
				col = Color("fff6d0") if (xx + yy) < 0 else Color("d8663e")
			_drift_fx.draw_rect(Rect2(c + Vector2(xx, yy) * u, Vector2(u, u)), col)
	# brilho no alto à esquerda (a luz das peças)
	for p2 in [Vector2(-6, -7), Vector2(-5, -8), Vector2(-4, -8), Vector2(-7, -6), Vector2(-7, -5), Vector2(-3, -9)]:
		_drift_fx.draw_rect(Rect2(c + p2 * u, Vector2(u, u)), Color("fffbe8"))

func _draw_drift_sky() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if _costa_sun:
		_draw_costa_sun(vp)
		_draw_costa_sea(vp)
	for g in _drift_gears:
		var tex: Texture2D = g[0]
		var sz: Vector2 = tex.get_size() * float(g[2])
		var c: Vector2 = Vector2(g[1]) * vp
		_drift_fx.draw_set_transform(c, _t * float(g[3]), Vector2.ONE)
		_drift_fx.draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, Color(1, 1, 1, 0.5))
	_drift_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for st in _drift_static:
		var t2: Texture2D = st[0]
		var sz2: Vector2 = t2.get_size() * float(st[2])
		var c2: Vector2 = Vector2(st[1]) * vp
		_drift_fx.draw_texture_rect(t2, Rect2((c2 - sz2 * 0.5).round(), sz2), false, Color(1, 1, 1, float(st[3])))
	for m in _drift_movers:
		var frames: Array = m[0]
		var t3: Texture2D = frames[int(_t * 4.0) % frames.size()]
		var sc: float = float(m[4])
		var sz3: Vector2 = t3.get_size() * sc
		var travel: float = vp.x + sz3.x * 2.0
		var cycle: float = 1.0 / float(m[2])
		var k: float = fposmod(_t + float(m[3]), cycle) / cycle
		var x: float = -sz3.x + k * travel
		if float(m[5]) < 0.0:
			x = vp.x - k * travel + sz3.x * 0.0
		var y: float = float(m[1]) * vp.y + sin(_t * 1.3 + float(m[3])) * float(m[6])
		var a: float = sin(k * PI) * float(m[7])
		_drift_fx.draw_texture_rect(t3, Rect2(Vector2(x, y).round(), sz3 * Vector2(-1.0 if float(m[5]) < 0.0 else 1.0, 1.0)), false, Color(1, 1, 1, a))
	for d in _drift_dust:
		var dy: float = fposmod(float(d[1]) * vp.y - _t * float(d[2]), vp.y)
		var dx: float = fposmod(float(d[0]) * vp.x + sin(_t * 0.5 + float(d[3])) * 18.0, vp.x)
		var a2: float = 0.25 + 0.35 * (0.5 + 0.5 * sin(_t * 1.7 + float(d[3])))
		_drift_fx.draw_rect(Rect2(Vector2(floorf(dx / 3.0) * 3.0, floorf(dy / 3.0) * 3.0), Vector2(3, 3)), Color(0.96, 0.82, 0.44, a2))

class_name EpilogueScene
extends Node2D
# Epílogo "lá": o vislumbre do mundo depois do ritual, bioma por bioma.
#
# Para cada capítulo (EpilogueData.CHAPTERS): monta um tabuleiro vertical do
# bioma, visto de cima como o mapa, sem borda; mostra o título do bioma; a câmera
# sobe devagar de baixo para cima passando pelos personagens de eventos (já em
# forma de peça, fazendo o dia a dia e andando como a forma deles); no topo, o
# chefe pula e diz uma fala, com o balão e a voz dele. Clareia e vem o próximo.
#
# A luz é a do "suspiro" da transição de formas: morna, poeira dourada, música
# mais leve (Music.set_airy).

signal finished

const SCENE_PATH := "res://scenes/epilogue.tscn"
# Para onde ir quando acaba (rodando como cena própria). O duelo contra "ele" põe
# o resumo da run; o botão de teste deixa o menu.
static var next_scene: String = "res://scenes/main_menu.tscn"
# Liga no fim de verdade (vitória sobre "ele"): o menu mostra o agradecimento.
static var thanks_pending: bool = false

const S := 3.0          # escala do pixel (casa de 26 px -> 78 px)
const T := 26
const TITLE_COLORS := {
	"floresta": ["#b9e28a", "#10301a"], "deserto": ["#f6d98a", "#5a2a10"], "mina": ["#d9c9ff", "#2a1a4a"],
	"cume": ["#e4f6ff", "#1c3550"], "caldeira": ["#ffd08a", "#5a1a10"], "costa": ["#bfeee6", "#0f3a40"],
	"arquivo": ["#f3e2b8", "#3a2414"], "irmao": ["#ff8a72", "#3a0710"],
}

var chapters: Array = EpilogueData.CHAPTERS
var autoplay: bool = true
var play_prologue: bool = true

var _vp: Vector2
var _cam: Camera2D
var _world: Node2D
var _things: Node2D
var _decals: Node2D
var _cols: int = 0
var _rng := RandomNumberGenerator.new()
var _actors: Array = []          # {node, form, home, cell, act}
var _occ := {}                   # casas ocupadas (objetos e personagens): ninguém pisa em cima
var _life: _Life
var _ui: CanvasLayer
var _calm: _Calm
var _white: ColorRect
var _bubble: PanelContainer
var _bubble_label: Label
var _bubble_name: Label
var _typing := false
var _type_pos := 0.0
var _type_pause := 0.0
var _type_biome := "floresta"


# Luz do suspiro: véu morno em cima e embaixo, halo central e poeira subindo.
class _Calm extends Control:
	var motes: Array = []
	var t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		for i in range(70):
			motes.append({"p": Vector2(randf(), randf()), "v": randf_range(0.01, 0.03), "ph": randf() * TAU, "s": 2.0 + float(randi() % 3) * 2.0})

	func _process(delta: float) -> void:
		t += delta
		for m in motes:
			m["p"].y -= m["v"] * delta
			if m["p"].y < -0.02:
				m["p"] = Vector2(randf(), 1.02)
		queue_redraw()

	func _draw() -> void:
		var vp: Vector2 = get_viewport_rect().size
		# faixas mornas em degraus (sem degradê liso), mais fortes nas bordas
		for i in range(6):
			var a: float = 0.05 * float(6 - i) / 6.0
			var h: float = vp.y * 0.05
			draw_rect(Rect2(0, float(i) * h, vp.x, h), Color(1.0, 0.93, 0.78, a))
			draw_rect(Rect2(0, vp.y - float(i + 1) * h, vp.x, h), Color(1.0, 0.93, 0.78, a * 0.8))
		draw_rect(Rect2(Vector2.ZERO, vp), Color(1.0, 0.9, 0.72, 0.06))
		for m in motes:
			var p := Vector2(m["p"].x * vp.x + sin(t * 0.8 + m["ph"]) * 12.0, m["p"].y * vp.y)
			var s: float = m["s"]
			var a2: float = 0.45 + 0.35 * sin(t * 2.0 + m["ph"])
			draw_rect(Rect2(p.snapped(Vector2(3, 3)), Vector2(s, s)), Color(1.0, 0.94, 0.7, a2))


# Vida miúda no tabuleiro (no espaço da arte, escala 1): borboletas batendo asa,
# folhas caindo e passarinhos cruzando com a sombra no chão.
class _Life extends Node2D:
	var w: float = 0.0
	var h: float = 0.0
	var t: float = 0.0
	var flies: Array = []
	var leaves: Array = []
	var birds: Array = []
	const FLY_COLS := [Color("#f2d24a"), Color("#f4f0e4"), Color("#e88ab0"), Color("#8ac4f0")]
	const LEAF_COLS := [Color("#6aa84a"), Color("#8cc458"), Color("#d8b44a"), Color("#b8d870")]

	var mode: String = "floresta"
	var bird_col := Color("#5a4a5a")

	# Cada bioma tem a sua vida miúda: "flies" são pontinhos que circulam (borboleta,
	# brilho de cristal), "leaves" caem/sobem/derivam (folha, areia, neve, brasa,
	# página) e "birds" cruzam com sombra (passarinho, gaivota, morcego).
	func setup(pw: float, ph: float, p_mode: String) -> void:
		w = pw
		h = ph
		mode = p_mode
		var n_fly: int = {"floresta": 34, "mina": 50, "costa": 10, "arquivo": 26}.get(mode, 0)
		var n_leaf: int = {"floresta": 60, "deserto": 90, "cume": 140, "caldeira": 80, "arquivo": 40, "costa": 30, "irmao": 30}.get(mode, 0)
		var n_bird: int = {"floresta": 5, "deserto": 2, "mina": 4, "cume": 2, "costa": 7, "caldeira": 0}.get(mode, 0)
		var fly_cols: Array = FLY_COLS
		match mode:
			"mina": fly_cols = [Color("#c8a8ff"), Color("#a8e0f0"), Color("#8af0c0"), Color("#ffffff")]
			"costa": fly_cols = [Color("#ffffff"), Color("#bfeee6")]
			"arquivo": fly_cols = [Color("#fff0c0"), Color("#ffe08a")]
		var leaf_cols: Array = LEAF_COLS
		match mode:
			"deserto": leaf_cols = [Color("#e8c890"), Color("#d8b070"), Color("#f4dcaa")]
			"cume": leaf_cols = [Color("#ffffff"), Color("#e8f4ff"), Color("#d0e8f8")]
			"caldeira": leaf_cols = [Color("#ff9a30"), Color("#ffd060"), Color("#ff6a2a"), Color("#8a7a7a")]
			"arquivo": leaf_cols = [Color("#f4ecd8"), Color("#e8dcc0")]
			"costa": leaf_cols = [Color("#e8f8f4")]
			"irmao": leaf_cols = [Color("#ff8a72"), Color("#c85a4a")]
		match mode:
			"costa": bird_col = Color("#f4f4f0")
			"mina": bird_col = Color("#2a2232")
			"deserto": bird_col = Color("#4a3a30")
		for i in range(n_fly):
			flies.append({"c": Vector2(randf() * w, randf() * h), "r": randf_range(6, 18), "sp": randf_range(0.6, 1.4), "ph": randf() * TAU, "col": fly_cols[randi() % fly_cols.size()]})
		for i in range(n_leaf):
			var v := Vector2(randf_range(4, 9), randf_range(6, 12))
			match mode:
				"deserto": v = Vector2(randf_range(24, 40), randf_range(-2, 3))
				"cume": v = Vector2(randf_range(-3, 3), randf_range(10, 18))
				"caldeira", "irmao": v = Vector2(randf_range(-3, 3), randf_range(-14, -6))
				"arquivo": v = Vector2(randf_range(2, 6), randf_range(2, 6))
				"costa": v = Vector2(randf_range(6, 12), randf_range(-1, 1))
			leaves.append({"p": Vector2(randf() * w, randf() * h), "v": v, "ph": randf() * TAU, "col": leaf_cols[randi() % leaf_cols.size()]})
		for i in range(n_bird):
			birds.append({"p": Vector2(randf() * w, randf() * h), "v": Vector2(randf_range(22, 34), randf_range(-14, -6)), "ph": randf() * TAU})

	func _process(delta: float) -> void:
		t += delta
		for l in leaves:
			l["p"] += Vector2(l["v"].x + sin(t * 1.6 + l["ph"]) * 6.0, l["v"].y) * delta
			if l["p"].y > h + 4 or l["p"].x > w + 4 or l["p"].y < -4 or l["p"].x < -24:
				l["p"] = Vector2(randf() * w - 20.0, randf() * h)
		for b in birds:
			b["p"] += b["v"] * delta
			if b["p"].x > w + 20 or b["p"].y < -20:
				b["p"] = Vector2(-20, randf_range(h * 0.2, h))
		queue_redraw()

	func _draw() -> void:
		var twinkle: bool = mode == "mina" or mode == "costa" or mode == "arquivo"
		for f in flies:
			if twinkle:
				# brilho que pisca no lugar (cristal, água, poeira dourada)
				var k: float = sin(t * f["sp"] * 2.5 + f["ph"])
				if k > 0.6:
					var c2: Color = f["col"]
					draw_rect(Rect2(f["c"].round(), Vector2(1, 1)), c2)
					if k > 0.9:
						draw_rect(Rect2(f["c"].round() + Vector2(-1, 0), Vector2(3, 1)), Color(c2, 0.6))
						draw_rect(Rect2(f["c"].round() + Vector2(0, -1), Vector2(1, 3)), Color(c2, 0.6))
				continue
			var a: float = t * f["sp"] + f["ph"]
			var p: Vector2 = f["c"] + Vector2(cos(a) * f["r"], sin(a * 1.7) * f["r"] * 0.6)
			p = p.round()
			var up: bool = int(t * 8.0 + f["ph"] * 3.0) % 2 == 0
			draw_rect(Rect2(p, Vector2(1, 1)), f["col"].darkened(0.5))
			if up:
				draw_rect(Rect2(p + Vector2(-1, -1), Vector2(1, 1)), f["col"])
				draw_rect(Rect2(p + Vector2(1, -1), Vector2(1, 1)), f["col"])
			else:
				draw_rect(Rect2(p + Vector2(-1, 0), Vector2(1, 1)), f["col"])
				draw_rect(Rect2(p + Vector2(1, 0), Vector2(1, 1)), f["col"])
		for l in leaves:
			var q: Vector2 = l["p"].round()
			if mode == "arquivo":
				var big: bool = sin(t * 2.0 + l["ph"]) > 0.0   # página virando no ar
				draw_rect(Rect2(q, Vector2(3, 2) if big else Vector2(1, 2)), l["col"])
				continue
			var flat: bool = sin(t * 3.0 + l["ph"]) > 0.0
			draw_rect(Rect2(q, Vector2(2, 1) if flat else Vector2(1, 2)), l["col"])
		for b in birds:
			var bp: Vector2 = b["p"].round()
			# sombra no chão, mais abaixo
			draw_rect(Rect2(bp + Vector2(-2, 26), Vector2(5, 1)), Color(0.1, 0.05, 0.1, 0.18))
			var flap: bool = int(t * 6.0 + b["ph"]) % 2 == 0
			var c: Color = bird_col
			draw_rect(Rect2(bp, Vector2(1, 1)), c)
			draw_rect(Rect2(bp + Vector2(-2, -1 if flap else 0), Vector2(2, 1)), c)
			draw_rect(Rect2(bp + Vector2(1, -1 if flap else 0), Vector2(2, 1)), c)


func _unhandled_input(event: InputEvent) -> void:
	# Esc / clique direito pula o epílogo (útil no teste)
	if event.is_action_pressed("ui_cancel"):
		_skip()


var _skipped := false

func _skip() -> void:
	if _skipped:
		return
	_skipped = true
	finished.emit()


func _on_finished() -> void:
	Music.set_airy(false)
	# rodando como cena própria (botão de teste): volta ao menu
	if get_tree().current_scene == self:
		var dest: String = next_scene
		next_scene = "res://scenes/main_menu.tscn"
		SceneTransition.go(dest, "fade")


func _ready() -> void:
	finished.connect(_on_finished)
	_vp = get_viewport_rect().size
	_rng.seed = 4242
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cam = Camera2D.new()
	add_child(_cam)
	_cam.make_current()
	_build_ui()
	if autoplay:
		_play.call_deferred()


func _play() -> void:
	if play_prologue:
		await _prologue()
	for ch in chapters:
		if _skipped:
			return
		await _chapter(ch)
	if not _skipped:
		finished.emit()


# ------------------------------------------------------------------ UI
func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 50
	add_child(_ui)
	_calm = _Calm.new()
	_ui.add_child(_calm)
	_bubble_name = Label.new()
	_bubble_name.add_theme_font_size_override("font_size", 26)
	_bubble_name.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.06))
	_bubble_name.add_theme_constant_override("outline_size", 8)
	_bubble_name.visible = false
	_ui.add_child(_bubble_name)
	_bubble = PanelContainer.new()
	_bubble.custom_minimum_size = Vector2(560, 0)
	_bubble.visible = false
	_ui.add_child(_bubble)
	_bubble_label = Label.new()
	_bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_label.add_theme_font_size_override("font_size", 32)
	_bubble_label.add_theme_color_override("font_color", Color("#efe6cf"))
	_bubble_label.custom_minimum_size = Vector2(532, 0)
	_bubble.add_child(_bubble_label)
	_white = ColorRect.new()
	_white.color = Color(1.0, 0.97, 0.9, 1.0)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_white)


func _show_title(biome: String, text: String = "") -> void:
	var title := Label.new()
	title.text = text if text != "" else String(RunManager.BIOME_TITLES.get(biome, biome.to_upper()))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.add_theme_font_size_override("font_size", 112)
	var cols: Array = TITLE_COLORS.get(biome, ["#efe6cf", "#2a1f33"])
	title.add_theme_color_override("font_color", Color(cols[0]))
	title.add_theme_color_override("font_outline_color", Color(cols[1]))
	title.add_theme_constant_override("outline_size", 24)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	title.add_theme_constant_override("shadow_offset_y", 6)
	title.modulate.a = 0.0
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(title)
	_ui.move_child(title, _ui.get_child_count() - 2)   # abaixo do véu branco
	var tw := create_tween()
	tw.tween_property(title, "modulate:a", 1.0, 0.6)
	tw.tween_interval(2.0)
	tw.tween_property(title, "modulate:a", 0.0, 0.8)
	tw.tween_callback(title.queue_free)


# ------------------------------------------------------------------ montagem
static func _pngs(dir: String, must: String = "") -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		var fname: String = f.trim_suffix(".import")
		if fname.ends_with(".png") and (must == "" or fname.contains(must)) and not out.has(dir + "/" + fname):
			out.append(dir + "/" + fname)
	out.sort()
	return out


func _scenery_groups(biome: String) -> Array:
	var tab := "res://assets/sprites/biomas/%s/tabuleiro/" % biome
	var groups: Array = []
	match biome:
		"floresta":
			var trees: Array = _pngs(tab + "arvores", "arvore_copa")
			groups = [trees, trees, trees, trees, trees, _pngs(tab + "arvores", "arbusto"), _pngs(tab + "arvores", "arbusto"), _pngs(tab + "pedras"), _pngs(tab + "cogumelos")]
		"deserto":
			var mono: Array = _pngs(tab + "monolitos")
			var veg: Array = _pngs(tab + "vegetacao", "arbusto")
			groups = [mono, mono, veg, veg, veg, _pngs(tab + "ruinas")]
		"mina":
			var cr: Array = _pngs(tab + "cristais")
			groups = [cr, cr, cr, _pngs(tab + "props", "prop_")]
		"cume":
			var pin: Array = _pngs(tab + "pinheiros")
			groups = [pin, pin, pin, pin, _pngs(tab + "gelo", "gelo_"), _pngs(tab + "montanhas", "montanha_")]
		"caldeira":
			groups = [_pngs(tab + "chamines"), _pngs(tab + "props", "prop_"), _pngs(tab + "props", "prop_"), _pngs(tab + "forja")]
		"costa":
			var pal: Array = _pngs(tab + "palmeiras")
			groups = [pal, pal, pal, _pngs(tab + "props", "prop_")]
		"arquivo":
			var est: Array = _pngs(tab + "estantes")
			groups = [est, est, est, _pngs(tab + "relogios"), _pngs(tab + "moveis"), _pngs(tab + "props", "prop_")]
	for gi in range(groups.size()):
		# (nada de disco no mundo novo: fora os objetos com disco desenhado, como o
		# disco preso no gelo do Cume e o disco coroado da forja)
		groups[gi] = groups[gi].filter(func(q: String): return not (q.contains("estagios") or q.contains("quebra") or q.contains("/anim") or q.contains("_f2") or q.contains("_f3") or q.contains("disco")))
	return groups


# Peça comum numa das cores de "lá" (ninguém é igual): creme aparece mais.
func _comum(form: String) -> String:
	var k: int = 0 if _rng.randf() < 0.22 else _rng.randi_range(1, 9)
	return "comum_%s_%d" % [form, k]


# Lagos de lava como no mapa da Caldeira (autotile "dual grid"): cada peça de 26x26
# lagos/lago_<NO><NE><SO><SE>.png fica centrada no canto entre 4 casas e mostra
# lava nos quartos cujas casas são lago, então o lago cobre as casas inteiras e
# tem a beira desenhada.
func _draw_lava(parent: Node2D, lava: Dictionary, c0: int, rows: int) -> void:
	if lava.is_empty():
		return
	var dir := "res://assets/sprites/biomas/caldeira/tabuleiro/lagos/"
	var full: Array = ["lago_1111", "lago_1111", "lago_1111_v2", "lago_1111_v3", "lago_1111_v4"]
	for r in range(rows + 1):
		for c in range(_cols + 1):
			var no: bool = lava.has(Vector2i(c - 1 - c0, r - 1))
			var ne: bool = lava.has(Vector2i(c - c0, r - 1))
			var so: bool = lava.has(Vector2i(c - 1 - c0, r))
			var se: bool = lava.has(Vector2i(c - c0, r))
			if not (no or ne or so or se):
				continue
			var key: String = "lago_%d%d%d%d" % [int(no), int(ne), int(so), int(se)]
			if key == "lago_1111":
				key = full[_rng.randi() % full.size()]
			var tex: Texture2D = load(dir + key + ".png")
			if tex == null:
				continue
			var spr := Sprite2D.new()
			spr.texture = tex
			spr.centered = false
			spr.position = Vector2(c * T - T * 0.5, r * T - T * 0.5)
			parent.add_child(spr)


# Objeto com versão para casa clara/escura: usa a da cor da casa onde está.
func _variant(p: String, dark: bool) -> String:
	var q: String = p
	if dark:
		q = p.replace("_clara", "_escura").replace("_chao_claro", "_chao_escuro")
	else:
		q = p.replace("_escura", "_clara").replace("_chao_escuro", "_chao_claro")
	return q if ResourceLoader.exists(q) else p


func _cell_pos(c: int, r: int) -> Vector2:
	# centro da casa, no espaço do tabuleiro (pixels da arte); coluna 0 = meio da tela
	var c0: int = int(_cols / 2.0)
	return Vector2(float(c + c0) * T + T * 0.5, float(r) * T + T * 0.5)


func _sprite(path: String, foot: Vector2) -> Sprite2D:
	var full: String = path if path.begins_with("res://") else "res://assets/sprites/" + path + ".png"
	var tex: Texture2D = load(full) as Texture2D
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	if tex != null:
		s.offset = Vector2(-floorf(tex.get_width() * 0.5), -tex.get_height())
	s.position = foot
	_things.add_child(s)
	return s


func _shadow(parent: Node2D, w: float) -> void:
	var p := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(16):
		var a: float = TAU * float(i) / 16.0
		pts.append(Vector2(cos(a) * w * 0.5, sin(a) * 2.5 - 1.0))
	p.polygon = pts
	p.color = Color(0.12, 0.06, 0.12, 0.32)
	p.show_behind_parent = true
	parent.add_child(p)


func _build_board(ch: Dictionary) -> void:
	var biome: String = ch["biome"]
	_world = Node2D.new()
	_world.scale = Vector2(S, S)
	add_child(_world)
	move_child(_world, 0)
	_occ.clear()
	_cols = int(ceil(_vp.x / (T * S))) + 2
	_world.position.x = floorf((_vp.x - float(_cols) * T * S) * 0.5)
	var rows: int = EpilogueData.ROWS
	var casas := "res://assets/sprites/biomas/%s/tabuleiro/casas" % biome
	var light: Array = _pngs(casas, "casa_clara")
	var dark: Array = _pngs(casas, "casa_escura")
	if light.is_empty():   # o Lado de Baixo (tabuleiro de plástico) usa outros nomes
		light = _pngs(casas, "clara")
		dark = _pngs(casas, "escura")
	var ground := Node2D.new()
	_world.add_child(ground)
	var sea_cells := {}
	var c0b: int = int(_cols / 2.0)
	var lava := {}
	var water_from: int = int(ch.get("water_from", 999))
	for r in range(rows):
		for c in range(_cols):
			var is_dark: bool = (r + c) % 2 == 1
			var lst: Array = dark if is_dark else light
			if lst.is_empty():
				continue
			var p: String = lst[0] if _rng.randf() < 0.45 else lst[_rng.randi() % lst.size()]
			var cell0 := Vector2i(c - c0b, r)
			# mar (costa): da coluna water_from em diante, com a borda ondulando
			if cell0.x >= water_from + int(round(sin(float(r) * 0.6) * 1.2)):
				# o mar é desenhado animado por cima (com a espuma na beira), como no mapa
				sea_cells[Vector2i(c, r)] = true
				_occ[cell0] = true
				continue
			# poças do bioma: lava (caldeira), gelo (cume)
			for pool in ch.get("pools", []):
				var pc: Vector2i = pool[1]
				if Vector2(cell0 - pc).length() + _rng.randf() * 0.6 < float(pool[2]):
					if String(pool[0]) == "lava":
						lava[cell0] = true   # o lago é desenhado por cima (peças de canto, como no mapa)
						_occ[cell0] = true
					else:
						var crack: String = "" if _rng.randf() < 0.6 else "_rachada_%d" % _rng.randi_range(1, 3)
						p = "res://assets/sprites/biomas/cume/tabuleiro/casas/casa_gelo_%s%s.png" % ["escura" if is_dark else "clara", crack]
			var s := Sprite2D.new()
			s.texture = load(p)
			s.centered = false
			s.position = Vector2(c * T, r * T)
			ground.add_child(s)
	if not sea_cells.is_empty():
		var sea := _Sea.new()
		sea.cells = sea_cells
		sea.cols = _cols
		sea.rows = rows
		ground.add_child(sea)
	_draw_lava(ground, lava, c0b, rows)
	_decals = Node2D.new()   # objetos rentes ao chão (tapetes, anel de cogumelos): sempre embaixo das peças
	_world.add_child(_decals)
	_things = Node2D.new()
	_things.y_sort_enabled = true
	_world.add_child(_things)

	# casas reservadas: personagens, objetos deles e o chefe (com folga)
	var reserved := {}
	var all_actors: Array = ch["actors"].duplicate()
	all_actors.append(ch["boss"])
	for a in all_actors:
		var cell: Vector2i = a["cell"]
		var rad: int = int(a.get("clear", 1))
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				reserved[cell + Vector2i(dx, dy)] = true
		for pr in a.get("props", []):
			reserved[cell + Vector2i(pr[1])] = true

	# objetos do bioma espalhados (árvores, pedras...), como no mapa
	var groups: Array = _scenery_groups(biome)
	var c0: int = int(_cols / 2.0)
	for r in range(1, rows - 1):
		for c in range(_cols):
			var cell := Vector2i(c - c0, r)
			if reserved.has(cell) or groups.is_empty() or _occ.has(cell):
				continue
			if absi(cell.x) <= 1:
				continue   # um corredor livre no meio, por onde a câmera sobe
			if _rng.randf() < float(ch.get("density", 0.15)):
				var g: Array = groups[_rng.randi() % groups.size()]
				if g.is_empty():
					continue
				var p: String = _variant(g[_rng.randi() % g.size()], (cell.x + c0 + cell.y) % 2 == 1)
				var fp: Array = _footprint(p, cell)
				if fp.any(func(q: Vector2i): return reserved.has(q) or _occ.has(q) or absi(q.x) <= 1):
					continue
				if _is_flat(p):
					_decal(p, cell)
				else:
					_sprite(p, _cell_pos(cell.x, cell.y) + Vector2(_rng.randi_range(-3, 3), T * 0.5 - 3))
				for q in fp:
					_occ[q] = true

	# personagens e os objetos deles
	_actors.clear()
	for a in ch["actors"]:
		_add_actor(a)
	# vida miúda por cima (borboletas, folhas, passarinhos)
	_life = _Life.new()
	_life.z_index = 5
	_world.add_child(_life)
	_life.setup(float(_cols) * T, float(rows) * T, biome)


# Objetos rentes ao chão: vão para a camada de decalques (sempre embaixo das peças).
const FLAT_PROPS := ["mushrooms", "tapete", "lagoa", "leis_areia", "paginas_soltas", "trilho", "buraco_gelo",
	"flores_papel", "papiro", "geiser_boca", "conchas_monte", "rede_boias", "relics_amuletos", "termas_toalhas",
	"cogumelo", "salamandra", "garrafa_areia", "poca_lava", "escorrida", "cinza_brasa", "monte_neve", "lasca_gelo",
	"macao_algas", "tronco_sal", "fita_marcador", "po_moeda", "pagina", "minerios_juntos"]


static func _is_flat(path: String) -> bool:
	for k in FLAT_PROPS:
		if path.contains(k):
			return true
	return false


static func _tex_size(path: String) -> Vector2:
	var full: String = path if path.begins_with("res://") else "res://assets/sprites/" + path + ".png"
	var tex: Texture2D = load(full) as Texture2D
	return tex.get_size() if tex != null else Vector2(T, T)


# As casas que o desenho de um objeto cobre (para ninguém andar por dentro dele nem
# ficar escondido atrás). Objetos rentes ao chão cobrem o retângulo todo em volta da
# casa; objetos em pé cobrem a largura na linha do pé e, se forem altos, a de cima.
func _footprint(path: String, cell: Vector2i) -> Array:
	var sz: Vector2 = _tex_size(path)
	var nx: int = maxi(0, int(round((sz.x - T) / (2.0 * T))))
	var out: Array = []
	if _is_flat(path):
		var ny: int = maxi(0, int(round((sz.y - T) / (2.0 * T))))
		for dy in range(-ny, ny + 1):
			for dx in range(-nx, nx + 1):
				out.append(cell + Vector2i(dx, dy))
	else:
		var up: int = maxi(0, int(round((sz.y - T) / T * 0.6)))
		for dy in range(-up, 1):
			for dx in range(-nx, nx + 1):
				out.append(cell + Vector2i(dx, dy))
	return out


func _decal(path: String, cell: Vector2i) -> Sprite2D:
	var s := _sprite(path, _cell_pos(cell.x, cell.y))
	s.reparent(_decals, false)
	s.offset = -(s.texture.get_size() * 0.5).floor() if s.texture != null else Vector2.ZERO
	return s


func _place_prop(path: String, cell: Vector2i) -> void:
	if _is_flat(path):
		_decal(path, cell)
	else:
		_sprite(path, _cell_pos(cell.x, cell.y) + Vector2(0, T * 0.5 - 3))
	for q in _footprint(path, cell):
		_occ[q] = true


# O mar da Costa no epílogo, como no mapa (ForestBackground._draw_sea): as casas de
# água trocam de quadro (agua_<clara|escura>_1..3, 5 quadros/s, meio passo por quadro)
# e a espuma (espuma_aviso_1..2) bate na casa de areia que encosta na água, virada
# para o lado do mar.
class _Sea extends Node2D:
	const DIR := "res://assets/sprites/biomas/costa/tabuleiro/agua/"
	var cells := {}          # Vector2i (coluna, linha) -> true
	var cols: int = 0
	var rows: int = 0
	var _t: float = 0.0
	var _tick: int = -1
	var _tex := {}

	func _ready() -> void:
		for k in ["agua_clara_1", "agua_clara_2", "agua_clara_3", "agua_escura_1", "agua_escura_2", "agua_escura_3", "espuma_aviso_1", "espuma_aviso_2"]:
			_tex[k] = load(DIR + k + ".png")

	func _process(delta: float) -> void:
		_t += delta
		var tk: int = int(_t * 5.0)
		if tk != _tick:
			_tick = tk
			queue_redraw()

	func _draw() -> void:
		var T: float = EpilogueScene.T
		for cc in cells:
			var dark: bool = (cc.x + cc.y) % 2 == 1
			var fi: int = (int(_tick * 0.5) + absi(hash(cc)) % 3) % 3
			draw_texture(_tex[("agua_escura_%d" if dark else "agua_clara_%d") % (fi + 1)], Vector2(cc.x * T, cc.y * T))
		var half := Vector2(T, T) * 0.5
		for cc in cells:
			for e in [[Vector2i(1, 0), 0.0], [Vector2i(-1, 0), PI], [Vector2i(0, 1), PI / 2.0], [Vector2i(0, -1), -PI / 2.0]]:
				var nb: Vector2i = cc + e[0]
				if cells.has(nb) or nb.x < 0 or nb.x >= cols or nb.y < 0 or nb.y >= rows:
					continue
				var fi2: int = (int(_tick / 3.0) + absi(hash(nb)) % 2) % 2
				draw_set_transform(Vector2(nb.x * T, nb.y * T) + half, float(e[1]), Vector2.ONE)
				draw_texture_rect(_tex["espuma_aviso_%d" % (fi2 + 1)], Rect2(-half, half * 2.0), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _add_actor(a: Dictionary) -> Sprite2D:
	var cell: Vector2i = a["cell"]
	for pr in a.get("props", []):
		_place_prop(String(pr[0]), cell + Vector2i(pr[1]))
	var spr_name: String = a.get("sprite", "")
	var path: String = "epilogo/" + (spr_name if spr_name != "" else _comum(String(a["form"])))
	var n := _sprite(path, _cell_pos(cell.x, cell.y) + Vector2(0, T * 0.5 - 4))
	_shadow(n, 20.0)
	_occ[cell] = true
	var info := {"node": n, "form": String(a["form"]), "home": cell, "cell": cell, "act": String(a.get("act", "anda"))}
	_actors.append(info)
	_start_act(info)
	return n


# ------------------------------------------------------------------ dia a dia
func _start_act(info: Dictionary) -> void:
	var n: Sprite2D = info["node"]
	match String(info["act"]):
		"trabalha":
			var tw := n.create_tween().set_loops()
			tw.tween_property(n, "rotation_degrees", -7.0, 0.22).set_trans(Tween.TRANS_SINE)
			tw.tween_property(n, "rotation_degrees", 5.0, 0.16).set_trans(Tween.TRANS_BACK)
			tw.tween_interval(0.12)
		"flutua":
			var base_y: float = n.position.y
			var tw2 := n.create_tween().set_loops()
			tw2.tween_property(n, "position:y", base_y - 2.0, 1.4).set_trans(Tween.TRANS_SINE)
			tw2.tween_property(n, "position:y", base_y, 1.4).set_trans(Tween.TRANS_SINE)
		"chama":
			var by: float = n.position.y
			var tw3 := n.create_tween().set_loops()
			tw3.tween_interval(_rng.randf_range(0.4, 0.9))
			tw3.tween_property(n, "position:y", by - 3.0, 0.1)
			tw3.tween_property(n, "position:y", by, 0.12)
			tw3.tween_property(n, "position:y", by - 2.0, 0.08)
			tw3.tween_property(n, "position:y", by, 0.1)
		"conversa":
			# dois vizinhos batendo papo: pulinhos alternados, de vez em quando
			var cy: float = n.position.y
			var tw4 := n.create_tween().set_loops()
			tw4.tween_interval(_rng.randf_range(0.3, 1.0))
			tw4.tween_property(n, "position:y", cy - 2.0, 0.09)
			tw4.tween_property(n, "position:y", cy, 0.1)
			tw4.tween_interval(_rng.randf_range(0.6, 1.4))
		_:
			_walk_loop(info)


# Lances possíveis de cada forma (em casas).
func _moves(form: String) -> Array:
	match form:
		"peao":
			return [Vector2i(0, -1), Vector2i(0, 1)]
		"torre":
			return [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 1), Vector2i(0, -1)]
		"bispo":
			return [Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]
		"cavalo":
			return [Vector2i(1, -2), Vector2i(-1, 2), Vector2i(2, -1), Vector2i(-2, 1), Vector2i(-1, -2), Vector2i(1, 2)]
		"rainha", "rei":
			return [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1)]
	return [Vector2i(0, -1), Vector2i(0, 1)]


func _walk_loop(info: Dictionary) -> void:
	var n: Sprite2D = info["node"]
	while is_instance_valid(n):
		await get_tree().create_timer(_rng.randf_range(0.5, 1.5)).timeout
		if not is_instance_valid(n):
			return
		var opts: Array = []
		for m in _moves(String(info["form"])):
			var dst: Vector2i = Vector2i(info["cell"]) + Vector2i(m)
			var home: Vector2i = info["home"]
			var rng_home: int = int(info.get("range", 2))
			if absi(dst.x - home.x) <= rng_home and absi(dst.y - home.y) <= rng_home and not _occ.has(dst) and dst.y > 0 and dst.y < EpilogueData.ROWS - 1:
				opts.append(dst)
		if opts.is_empty():
			continue
		var dst2: Vector2i = opts[_rng.randi() % opts.size()]
		_occ.erase(Vector2i(info["cell"]))
		_occ[dst2] = true
		await _hop(n, String(info["form"]), Vector2i(info["cell"]), dst2)
		info["cell"] = dst2


# Um lance: desliza (torre, bispo) ou salta em arco (peão, cavalo), com um
# achatadinho ao pousar.
func _hop(n: Sprite2D, form: String, from: Vector2i, to: Vector2i) -> void:
	var a: Vector2 = _cell_pos(from.x, from.y) + Vector2(0, T * 0.5 - 4)
	var b: Vector2 = _cell_pos(to.x, to.y) + Vector2(0, T * 0.5 - 4)
	var jump: float = 10.0 if form == "cavalo" else (4.0 if form == "peao" else 0.0)
	var dur: float = 0.45 if form == "cavalo" else (0.3 if form == "peao" else 0.5)
	if form == "cavalo" and b.x != a.x:
		n.flip_h = b.x > a.x   # o cavalo olha para a esquerda no sprite
	var tw := n.create_tween()
	tw.tween_method(func(k: float):
		n.position = a.lerp(b, k) + Vector2(0, -sin(k * PI) * jump)
		n.position = n.position.round(), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE)
	tw.tween_property(n, "scale", Vector2(1.15, 0.85), 0.06)
	tw.tween_property(n, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK)
	await tw.finished


# ------------------------------------------------------------------ capítulo
func _chapter(ch: Dictionary) -> void:
	if _world != null:
		_world.queue_free()
		_world = null
	_build_board(ch)
	var biome: String = ch["biome"]
	# a música do bioma; no Lado de Baixo ela fica mais calma
	# a mesma canção continua, só troca o arranjo (do prólogo para a floresta ela começa do refrão)
	Music.play("epi_" + biome, 1.2 if biome != "floresta" else 0.6, biome != "floresta")
	Music.set_airy(biome == "irmao", 2.0)
	var rows: int = EpilogueData.ROWS
	var board_h: float = float(rows) * T * S
	var start_y: float = board_h - _vp.y * 0.5
	var end_y: float = _vp.y * 0.5
	_cam.position = Vector2(_vp.x * 0.5, start_y)
	_cam.reset_smoothing()
	# o chefe ainda não aparece até a câmera chegar
	var boss: Dictionary = ch["boss"]
	var boss_node := _add_boss(boss)

	var fade := create_tween()
	fade.tween_property(_white, "color:a", 0.0, 0.8)
	_show_title(biome)
	await get_tree().create_timer(0.7).timeout
	var tw := create_tween()
	tw.tween_property(_cam, "position:y", end_y, float(ch.get("scroll", 14.0))).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished

	await get_tree().create_timer(0.2).timeout
	var cell: Vector2i = boss["cell"]
	var form: String = boss["form"]
	if boss.has("after_sprite"):
		# o Irmão: ainda disco, sozinho. Fala, e aí também ganha forma...
		await _say(biome, String(boss["line"]), boss_node)
		await _transform(boss_node, "epilogo/" + String(boss["after_sprite"]))
		await _say(biome, String(boss["after_line"]), boss_node)
		# ...e o Guia, que dividia o corpo com ele, se desprende e vira uma peça própria
		var guia: Sprite2D = await _split_guia(boss_node, cell, String(boss["guia_sprite"]))
		for ln in boss["dialogue"]:
			var who2: Sprite2D = guia if String(ln[0]) == "guia" else boss_node
			await _say(biome, String(ln[1]), who2, String(ln[0]))
		# os dois saem andando juntos (o Irmão na frente, como ele quis) até sair da tela
		var g_cell: Vector2i = cell + Vector2i(1, 0)
		var steps: int = cell.y + 3
		for step in range(steps):
			_hop(boss_node, "peao", cell + Vector2i(0, -step), cell + Vector2i(0, -step - 1))
			await get_tree().create_timer(0.14).timeout
			await _hop(guia, "peao", g_cell + Vector2i(0, -step), g_cell + Vector2i(0, -step - 1))
			await get_tree().create_timer(0.12).timeout
		await get_tree().create_timer(0.9).timeout
		# quando eles somem, alguém fala perto de onde eles saíram
		var exit_mark := Sprite2D.new()
		exit_mark.position = _cell_pos(cell.x, 0) + Vector2(T * 0.5, 0)
		_things.add_child(exit_mark)
		for ln2 in boss.get("after_exit", []):
			await _say(biome, String(ln2[1]), exit_mark, String(ln2[0]))
	else:
		# o chefe: um lance de alegria e a fala
		var m: Vector2i = Vector2i(1, -2) if form == "cavalo" else Vector2i(0, -1)
		await _hop(boss_node, form, cell, cell + m)
		await _hop(boss_node, form, cell + m, cell)
		await _say(biome, String(boss["line"]), boss_node)
	await get_tree().create_timer(0.5).timeout
	if bool(ch.get("final", false)):
		await _breathe(boss_node)
		await _the_end()
		return
	var out := create_tween()
	out.tween_property(_white, "color:a", 1.0, 0.8)
	await out.finished


# Clarão e troca de sprite (o disco vira forma), com um pulinho de susto.
func _transform(n: Sprite2D, path: String) -> void:
	Sfx.play("coroar", -4.0, 1.1)   # o mesmo som de virar Dama
	var tw := create_tween()
	tw.tween_property(n, "modulate", Color(3, 3, 3, 1), 0.25)
	await tw.finished
	var tex: Texture2D = load("res://assets/sprites/" + path + ".png")
	var was_disc: bool = n.texture != null and n.texture.resource_path.contains("disco")
	n.texture = tex
	n.offset = Vector2(-floorf(tex.get_width() * 0.5), -tex.get_height())
	if was_disc:
		# o disco deitado se levanta: agora fica em pé na casa, com sombra, como as outras peças
		n.position += Vector2(0, T * 0.5 - 4)
		n.scale = Vector2.ONE
		_shadow(n, 20.0)
	var tw2 := create_tween()
	tw2.tween_property(n, "modulate", Color.WHITE, 0.6)
	tw2.parallel().tween_property(n, "scale", Vector2(1.2, 0.8), 0.08)
	tw2.parallel().tween_property(n, "scale", Vector2.ONE, 0.3).set_delay(0.08).set_trans(Tween.TRANS_BACK)
	await tw2.finished
	await get_tree().create_timer(0.6).timeout


# O Guia se desprende do Irmão: um clarão, uma "cópia" sai de dentro dele e pula
# para a casa ao lado, já como peça própria.
func _split_guia(irmao: Sprite2D, cell: Vector2i, sprite: String) -> Sprite2D:
	Sfx.play("coroar", -2.0, 1.25)
	var tw := create_tween()
	tw.tween_property(irmao, "modulate", Color(2.5, 2.5, 2.5, 1), 0.2)
	tw.tween_property(irmao, "modulate", Color.WHITE, 0.4)
	await get_tree().create_timer(0.15).timeout
	var g := _sprite("epilogo/" + sprite, irmao.position)
	_shadow(g, 20.0)
	g.modulate = Color(2.5, 2.5, 2.5, 0.0)
	var tw2 := create_tween()
	tw2.tween_property(g, "modulate", Color(2.0, 2.0, 2.0, 0.85), 0.2)
	await tw2.finished
	await _hop(g, "peao", cell, cell + Vector2i(1, 0))
	var tw3 := create_tween()
	tw3.tween_property(g, "modulate", Color.WHITE, 0.5)
	await tw3.finished
	_occ[cell + Vector2i(1, 0)] = true
	await get_tree().create_timer(0.5).timeout
	return g


# THE END: depois da respiração, a tela branca vira o espaço do menu e aparece o
# "THE END" no acabamento do logo (com a moeda e a coroa).
func _the_end() -> void:
	if _world != null:
		_world.queue_free()
		_world = null
	var space := SpaceBackground.new()
	space.floater_alpha = 0.0
	add_child(space)
	var tex: Texture2D = load("res://assets/sprites/epilogo/the_end.png")
	var rect := TextureRect.new()
	rect.texture = tex
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.size = Vector2(tex.get_width(), tex.get_height()) * 2.0
	rect.position = ((_vp - rect.size) * 0.5).round()
	rect.modulate.a = 0.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(rect)
	_ui.move_child(rect, _ui.get_child_count() - 2)   # abaixo do véu branco
	var tw := create_tween()
	tw.tween_property(_white, "color:a", 0.0, 1.8)
	tw.tween_property(rect, "modulate:a", 1.0, 1.6)
	await tw.finished
	await get_tree().create_timer(5.0).timeout
	var out := create_tween()
	out.tween_property(rect, "modulate:a", 0.0, 1.4)
	await out.finished


# O fim: o tabuleiro inteiro respira uma vez (uma onda de luz sai do centro e
# clareia tudo), e a tela fica branca.
class _Pulse extends Control:
	var k: float = -1.0
	var center: Vector2

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if k < 0.0:
			return
		var vp: Vector2 = get_viewport_rect().size
		var r: float = k * vp.length()
		draw_rect(Rect2(Vector2.ZERO, vp), Color(1.0, 0.95, 0.82, 0.25 * sin(k * PI)))
		for i in range(3):
			var rr: float = r - float(i) * 60.0
			if rr > 0.0:
				draw_arc(center, rr, 0.0, TAU, 128, Color(1.0, 0.96, 0.84, (1.0 - k) * (0.5 - 0.15 * i)), 24.0 - i * 6.0)


func _breathe(who: Sprite2D) -> void:
	var pulse := _Pulse.new()
	_ui.add_child(pulse)
	_ui.move_child(pulse, _ui.get_child_count() - 2)
	# a onda sai de onde o Irmão e o Guia sumiram (no alto da tela), sem zoom nenhum:
	# a câmera fica parada e só a luz cresce até a tela ficar branca
	var sp: Vector2 = _world.position + who.position * S - _cam.position + _vp * 0.5
	pulse.center = Vector2(clampf(sp.x, 0.0, _vp.x), clampf(sp.y, 0.0, _vp.y))
	var tw := create_tween()
	tw.tween_property(pulse, "k", 1.0, 3.2).from(0.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(1.4).timeout
	var out := create_tween()
	out.tween_property(_white, "color:a", 1.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await out.finished
	await get_tree().create_timer(1.5).timeout


func _add_boss(b: Dictionary) -> Sprite2D:
	var cell: Vector2i = b["cell"]
	for pr in b.get("props", []):
		_place_prop(String(pr[0]), cell + Vector2i(pr[1]))
	var n: Sprite2D
	if String(b["sprite"]).contains("disco"):
		# ainda disco: deitado na casa, como as peças de damas (sem sombra, sem flutuar)
		n = _sprite("epilogo/" + String(b["sprite"]), _cell_pos(cell.x, cell.y))
		n.offset = -(n.texture.get_size() * 0.5).floor()
		# o mesmo sprite do Irmão, só encolhido para caber na casa (como as peças do duelo)
		var fit: float = (T - 3.0) / maxf(n.texture.get_width(), n.texture.get_height())
		n.scale = Vector2(fit, fit)
	else:
		n = _sprite("epilogo/" + String(b["sprite"]), _cell_pos(cell.x, cell.y) + Vector2(0, T * 0.5 - 4))
		_shadow(n, 22.0)
	_occ[cell] = true
	_occ[cell + Vector2i(1, -2)] = true   # o lance de alegria dele fica livre
	return n


# ------------------------------------------------------------------ fala
# Quem fala fora dos chefes: o Guia (que se desprende do Irmão no fim).
const SPEAKERS := {
	"guia": {"name": "O GUIA", "voice": "voz_guia", "cps": 34.0, "pause": 1.2, "spread": 0.04, "tint": Color("#e08a70")},
	# quem fala depois que o Irmão e o Guia saem da tela (preto não tão escuro, voz grave e mansa)
	"clarividente": {"name": "O CLARIVIDENTE", "voice": "voz_cronista", "cps": 24.0, "pause": 1.6, "spread": 0.02, "tint": Color("#4a4452"), "pitch": 0.72},
}
var _v_voice := "voz_musgo"
var _v_cps := 30.0
var _v_pause := 1.0
var _v_spread := 0.03
var _v_pitch := 1.0


func _say(biome: String, text: String, who: Sprite2D, speaker: String = "") -> void:
	_type_biome = biome
	var tint: Color = BossDialogue.boss_tint(biome)
	var name_text: String = BossDialogue.boss_name(biome)
	_v_voice = BossDialogue.voice(biome)
	_v_cps = BossDialogue.type_cps(biome)
	_v_pause = BossDialogue.pause_mul(biome)
	_v_spread = BossDialogue.pitch_spread(biome)
	_v_pitch = 1.0
	if SPEAKERS.has(speaker):
		var sp0: Dictionary = SPEAKERS[speaker]
		tint = sp0["tint"]
		name_text = sp0["name"]
		_v_voice = sp0["voice"]
		_v_cps = sp0["cps"]
		_v_pause = sp0["pause"]
		_v_spread = sp0["spread"]
		_v_pitch = float(sp0.get("pitch", 1.0))
	var st: StyleBox = PixelUI.make_pixel_panel(PixelUI.FUNDO_QUADRO, Color.WHITE, 10)
	if st is StyleBoxTexture:
		(st as StyleBoxTexture).modulate_color = Color.WHITE.lerp(tint, 0.85)
	_bubble.add_theme_stylebox_override("panel", st)
	_bubble_name.text = name_text
	_bubble_name.add_theme_color_override("font_color", tint.lightened(0.4))
	_bubble_label.text = text
	_bubble_label.visible_characters = 0
	# posição: acima e ao lado do personagem, na tela
	var wp: Vector2 = _world.position + who.position * S
	var sp: Vector2 = wp - _cam.position + _vp * 0.5
	_bubble.reset_size()
	_bubble.position = (sp + Vector2(70, -260)).round()
	# sempre inteiro na tela (o nome fica em cima do balão)
	var bsz: Vector2 = _bubble.get_combined_minimum_size()
	_bubble.position.x = clampf(_bubble.position.x, 24.0, _vp.x - bsz.x - 24.0)
	_bubble.position.y = clampf(_bubble.position.y, 64.0, _vp.y - bsz.y - 24.0)
	_bubble_name.position = _bubble.position + Vector2(8, -40)
	_bubble.visible = true
	_bubble_name.visible = true
	_bubble.modulate.a = 1.0
	_bubble_name.modulate.a = 1.0
	_bubble.pivot_offset = Vector2(0, 70)
	_bubble.scale = Vector2(0.8, 0.8)
	create_tween().tween_property(_bubble, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_typing = true
	_type_pos = 0.0
	_type_pause = 0.0
	while _typing:
		await get_tree().process_frame
	await get_tree().create_timer(maxf(1.8, 0.9 + 0.04 * float(text.length()))).timeout
	var tw := create_tween().set_parallel()
	tw.tween_property(_bubble, "modulate:a", 0.0, 0.35)
	tw.tween_property(_bubble_name, "modulate:a", 0.0, 0.35)
	await tw.finished
	_bubble.visible = false
	_bubble_name.visible = false


func _process(delta: float) -> void:
	if not _typing:
		return
	if _type_pause > 0.0:
		_type_pause -= delta
		return
	var txt: String = _bubble_label.text
	var before: int = int(_type_pos)
	_type_pos += delta * _v_cps
	var upto: int = mini(int(_type_pos), txt.length())
	var blipped := false
	for i in range(before, upto):
		var c: String = txt[i]
		var nx: String = txt[i + 1] if i + 1 < txt.length() else " "
		if not blipped and not " .,;:!?…-—\n\"".contains(c):
			var up: bool = c == c.to_upper() and c != c.to_lower()   # CAPS = gritando
			Sfx.play(_v_voice, 2.0 if up else 0.0, _v_pitch * (1.0 + _v_spread * float((c.unicode_at(0) % 5) - 2) + (0.08 if up else 0.0)))
			blipped = true
		if ".!?…".contains(c) and not ".!?…".contains(nx):
			_type_pause = 0.22 * _v_pause
			upto = i + 1
			_type_pos = float(upto)
			break
		elif (c == "," or c == ";" or c == ":") and nx == " ":
			_type_pause = 0.09 * _v_pause
			upto = i + 1
			_type_pos = float(upto)
			break
	_bubble_label.visible_characters = upto
	if upto >= txt.length():
		_typing = false


# ------------------------------------------------------------------ prólogo: a reunião
# Antes dos capítulos, no estilo do mapa (tudo visto de cima): as sete ilhas dos
# biomas flutuam soltas no espaço, cada uma com o seu tabuleiro, a moldura e a rocha
# pendurada embaixo. Elas voam e se encaixam lado a lado; a rocha esfarela e cai, a
# moldura some, e o tabuleiro cresce casa a casa a partir delas até cobrir o espaço
# todo. As casas das ilhas SÃO as do tabuleiro final (mesmas texturas), então a
# passagem é sem corte. A câmera se afasta e aparece "UM SÓ TABULEIRO".

const MERGED_COLS := 80
const MERGED_ROWS := 46
const ISLE_W := 9
const ISLE_H := 6
# canto de cima à esquerda de cada ilha no tabuleiro final (em casas): uma grade
# 3x3 com uma casa de folga entre elas (a folga é preenchida quando o tabuleiro cresce)
const ISLES := {
	"deserto": Vector2i(21, 11), "cume": Vector2i(31, 11), "caldeira": Vector2i(41, 11),
	"mina": Vector2i(21, 18), "arquivo": Vector2i(31, 18), "costa": Vector2i(41, 18),
	"floresta": Vector2i(31, 25),
}
const ASSEMBLY_ZOOM := 1.25

var _mg_tiles := {}     # Vector2i -> Sprite2D (casa do tabuleiro final)
var _mg_props := {}     # Vector2i -> Array[Sprite2D]
var _mg_tex := {}       # Vector2i -> String (textura da casa)


class _Glow extends Node2D:
	var g: float = 0.0
	var t: float = 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		if g <= 0.0:
			return
		var pulse: float = 1.0 + 0.08 * sin(t * 3.0)
		for i in range(6):
			var r: float = (10.0 + float(i * i) * 6.0) * g * pulse
			draw_circle(Vector2.ZERO, r, Color(1.0, 0.93, 0.74, 0.08 * g * (1.0 - float(i) / 7.0)))
		draw_circle(Vector2.ZERO, 5.0 * g * pulse, Color(1.0, 0.98, 0.9, 0.9 * g))


class _Debris extends Node2D:
	var bits: Array = []

	# lasca de rocha caindo
	func spawn(p: Vector2, cols: Array) -> void:
		bits.append({"p": p, "v": Vector2(randf_range(-10, 10), randf_range(20, 60)), "g": 140.0, "drag": 0.0, "life": randf_range(1.0, 2.0),
			"s": float(1 + randi() % 3), "c": cols[randi() % cols.size()]})

	# nuvenzinha de poeira saindo da emenda quando uma ilha encaixa
	func puff(p: Vector2, v: Vector2, c: Color) -> void:
		bits.append({"p": p, "v": v, "g": -6.0, "drag": 2.6, "life": randf_range(0.5, 1.0), "s": float(2 + randi() % 3), "c": c})

	func _process(delta: float) -> void:
		for b in bits:
			b["v"].y += float(b["g"]) * delta
			b["v"] *= maxf(0.0, 1.0 - float(b["drag"]) * delta)
			b["p"] += b["v"] * delta
			b["life"] -= delta
		bits = bits.filter(func(b): return b["life"] > 0.0)
		queue_redraw()

	func _draw() -> void:
		for b in bits:
			var a: float = clampf(float(b["life"]), 0.0, 1.0)
			draw_rect(Rect2(b["p"].round(), Vector2(b["s"], b["s"])), Color(b["c"], a * Color(b["c"]).a))


# Uma ilha solta: as casas (cópias das do tabuleiro final), a moldura de pedra e a
# rocha da ilha (base_faixa do mapa) pendurada embaixo.
func _make_isle(biome: String, tl: Vector2i) -> Dictionary:
	var n := Node2D.new()
	var w: float = ISLE_W * T
	var h: float = ISLE_H * T
	# rocha embaixo (atrás das casas)
	var rock := Node2D.new()
	n.add_child(rock)
	var strips: Array = []
	# a rocha tem exatamente a largura do tabuleiro (+ a moldura): a última faixa é cortada
	var x: float = -3.0
	while x < w + 3.0:
		var f := Sprite2D.new()
		f.texture = load("res://assets/sprites/mapa/ilha/%s/base_faixa_%d.png" % [biome, _rng.randi_range(1, 4)])
		f.centered = false
		f.region_enabled = true
		var fw: float = minf(f.texture.get_width(), w + 3.0 - x)
		f.region_rect = Rect2(0, 0, fw, f.texture.get_height())
		f.set_meta("w", fw)
		f.position = Vector2(x, h + 2.0)
		rock.add_child(f)
		strips.append(f)
		x += fw
	# moldura
	var frame := Node2D.new()
	n.add_child(frame)
	for spec in [[Rect2(-3, -3, w + 6, h + 6), Color("#3a2b41")], [Rect2(-2, -2, w + 4, h + 4), Color("#8a7c74")], [Rect2(-1, -1, w + 2, h + 2), Color("#5a4a52")]]:
		var cr := ColorRect.new()
		cr.position = spec[0].position
		cr.size = spec[0].size
		cr.color = spec[1]
		frame.add_child(cr)
	# casas e objetos (os mesmos do tabuleiro final)
	var props := Node2D.new()
	props.y_sort_enabled = true
	for r in range(ISLE_H):
		for c in range(ISLE_W):
			var cell := tl + Vector2i(c, r)
			var s := Sprite2D.new()
			s.texture = load(_mg_tex[cell])
			s.self_modulate = (_mg_tiles[cell] as Sprite2D).self_modulate
			s.centered = false
			s.position = Vector2(c * T, r * T)
			n.add_child(s)
			for o in _mg_props.get(cell, []):
				var cp := Sprite2D.new()
				cp.texture = (o as Sprite2D).texture
				cp.centered = false
				cp.offset = (o as Sprite2D).offset
				cp.position = (o as Sprite2D).position - Vector2(tl.x * T, tl.y * T)
				props.add_child(cp)
	n.add_child(props)
	return {"node": n, "rock": rock, "strips": strips, "frame": frame, "tl": tl, "biome": biome}


# Ida e volta com folga: recua um tiquinho antes de ser puxada (como se algo a
# chamasse) e passa um pouco do lugar antes de assentar.
static func _ease_in_out_back(k: float) -> float:
	var c2: float = 0.6 * 1.525
	if k < 0.5:
		return (pow(2.0 * k, 2.0) * ((c2 + 1.0) * 2.0 * k - c2)) * 0.5
	return (pow(2.0 * k - 2.0, 2.0) * ((c2 + 1.0) * (2.0 * k - 2.0) + c2) + 2.0) * 0.5


func _prologue() -> void:
	Music.play("epi_prologo", 1.5)
	Music.set_airy(false)
	var space := SpaceBackground.new()
	space.floater_alpha = 0.0
	add_child(space)
	_cam.position = _vp * 0.5
	_cam.reset_smoothing()

	# o tabuleiro final já existe, escondido: as ilhas são pedaços dele
	var merged := _build_merged()
	add_child(merged)
	var grid_c := Vector2(36.0, 21.5) * T      # centro da grade das ilhas (no tabuleiro)
	var shake := {"amp": 0.0}
	var view := {"z": ASSEMBLY_ZOOM, "c": grid_c}
	var apply_view := func():
		var z: float = view["z"]
		var jit := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * float(shake["amp"])
		merged.scale = Vector2(z, z)
		merged.position = (_vp * 0.5 - Vector2(view["c"]) * z + jit).round()
	apply_view.call()
	for cell in _mg_tiles:
		_mg_tiles[cell].visible = false
		for o in _mg_props.get(cell, []):
			o.visible = false

	var glow := _Glow.new()
	glow.position = grid_c
	merged.add_child(glow)
	var isles: Array = []
	var debris := _Debris.new()
	debris.z_index = 3
	# cada ilha é puxada uma de cada vez (a floresta, de onde a jornada saiu, por último)
	var order: Array = ["deserto", "caldeira", "mina", "costa", "cume", "arquivo", "floresta"]
	for i in range(order.size()):
		var b: String = order[i]
		var d := _make_isle(b, ISLES[b])
		var target := Vector2(Vector2i(ISLES[b]) * T)
		var dir: Vector2 = (target + Vector2(ISLE_W, ISLE_H) * T * 0.5 - grid_c).normalized()
		d["target"] = target
		# espalhadas, mas todas à vista no começo (mais para os lados do que para cima/baixo)
		d["start"] = target + Vector2(dir.x * _rng.randf_range(330.0, 370.0), dir.y * _rng.randf_range(150.0, 175.0)) \
			+ Vector2(_rng.randf_range(-25, 25), _rng.randf_range(-15, 15))
		d["ph"] = _rng.randf() * TAU
		d["rot"] = _rng.randf_range(-9.0, 9.0)
		d["delay"] = 1.0 + float(i) * 0.42
		d["locked"] = false
		var node: Node2D = d["node"]
		node.position = d["start"]
		merged.add_child(node)
		isles.append(d)
	merged.add_child(debris)
	var rock_cols := [Color("#4a3e48"), Color("#6a5a5e"), Color("#2e2630"), Color("#8a7a6a"), Color("#5a4a3a")]
	var dust := Color(1.0, 0.96, 0.86, 0.85)
	var FLY := 3.0

	_white.color.a = 1.0
	create_tween().tween_property(_white, "color:a", 0.0, 1.0)
	Sfx.play("vento_nascer", -6.0, 0.8)
	var t := 0.0
	var n_locked := 0
	var all_locked_at := -1.0
	while not _skipped and (all_locked_at < 0.0 or t < all_locked_at + 0.45):
		var dt: float = get_process_delta_time()
		t += dt
		glow.g = clampf(0.25 + 0.75 * float(n_locked) / float(isles.size()), 0.0, 1.0) * clampf(t / 1.0, 0.0, 1.0)
		for d in isles:
			var node: Node2D = d["node"]
			var k: float = clampf((t - float(d["delay"])) / FLY, 0.0, 1.0)
			var e: float = _ease_in_out_back(k)
			var bob: float = sin(t * 1.5 + float(d["ph"])) * 5.0 * (1.0 - clampf(k * 1.6, 0.0, 1.0))
			var pivot := Vector2(ISLE_W, ISLE_H) * T * 0.5
			var rot: float = deg_to_rad(float(d["rot"]) * (1.0 - clampf(e, 0.0, 1.0)) + sin(t * 1.1 + float(d["ph"])) * 1.5 * (1.0 - k))
			node.rotation = rot
			var pos: Vector2 = Vector2(d["start"]).lerp(Vector2(d["target"]), e) + Vector2(0, bob)
			node.position = (pos + pivot - pivot.rotated(rot)).round()
			# a rocha esfarela durante o voo
			var crumble: float = clampf((k - 0.2) / 0.7, 0.0, 1.0)
			for f in d["strips"]:
				var full_h: float = (f as Sprite2D).texture.get_height()
				(f as Sprite2D).region_rect = Rect2(0, 0, float(f.get_meta("w")), roundf(full_h * (1.0 - crumble)))
			if crumble > 0.0 and crumble < 1.0 and _rng.randf() < 0.7:
				var bottom_y: float = node.position.y + ISLE_H * T + 2.0 + 96.0 * (1.0 - crumble)
				debris.spawn(Vector2(node.position.x + _rng.randf_range(0, ISLE_W * T), bottom_y), rock_cols)
			# encaixou: tranco, poeira saindo das emendas e a moldura acende e some
			if k >= 1.0 and not bool(d["locked"]):
				d["locked"] = true
				n_locked += 1
				node.rotation = 0.0
				node.position = Vector2(d["target"])
				Sfx.play("ancora_cai", -7.0, _rng.randf_range(0.9, 1.15))
				shake["amp"] = 5.0
				var tl: Vector2 = d["target"]
				var w: float = ISLE_W * T
				var h: float = ISLE_H * T
				for i3 in range(40):
					var side: int = i3 % 4
					var q: Vector2
					var v: Vector2
					match side:
						0: q = tl + Vector2(_rng.randf() * w, 0); v = Vector2(0, -1)
						1: q = tl + Vector2(_rng.randf() * w, h); v = Vector2(0, 1)
						2: q = tl + Vector2(0, _rng.randf() * h); v = Vector2(-1, 0)
						_: q = tl + Vector2(w, _rng.randf() * h); v = Vector2(1, 0)
					debris.puff(q, v * _rng.randf_range(20, 55) + Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-8, 8)), dust)
				var fr: Node2D = d["frame"]
				var tw0 := fr.create_tween()
				tw0.tween_property(fr, "modulate", Color(2.4, 2.2, 1.8, 1.0), 0.06)
				tw0.tween_property(fr, "modulate", Color(1.6, 1.5, 1.3, 0.0), 0.55)
				if n_locked == isles.size():
					all_locked_at = t
		shake["amp"] = maxf(0.0, float(shake["amp"]) - dt * 18.0)
		apply_view.call()
		await get_tree().process_frame
	if _skipped:
		space.queue_free()
		merged.queue_free()
		return

	# todas no lugar: um clarão, e as casas das ilhas passam a ser as do tabuleiro (sem corte)...
	Sfx.play("coroar", -2.0, 0.85)
	shake["amp"] = 7.0
	var flash := create_tween()
	flash.tween_property(_white, "color:a", 0.55, 0.08)
	flash.tween_property(_white, "color:a", 0.0, 0.7)
	for d in isles:
		var tl: Vector2i = d["tl"]
		for r in range(ISLE_H):
			for c in range(ISLE_W):
				var cell := tl + Vector2i(c, r)
				_mg_tiles[cell].visible = true
				for o in _mg_props.get(cell, []):
					o.visible = true
		(d["node"] as Node2D).queue_free()
	# ...e o tabuleiro cresce casa a casa a partir delas, cobrindo o espaço
	var pending: Array = []
	for cell in _mg_tiles:
		if not _mg_tiles[cell].visible:
			var best := 999.0
			for d in isles:
				var tl2: Vector2i = d["tl"]
				var dx: float = maxf(0.0, maxf(float(tl2.x - cell.x), float(cell.x - (tl2.x + ISLE_W - 1))))
				var dy: float = maxf(0.0, maxf(float(tl2.y - cell.y), float(cell.y - (tl2.y + ISLE_H - 1))))
				best = minf(best, maxf(dx, dy))
			pending.append([best + _rng.randf() * 0.8, cell])
	pending.sort_custom(func(a, b): return a[0] < b[0])
	var t2 := 0.0
	var idx := 0
	var zoom_t := 0.0
	var pop_cd := 0.0
	var ZOOM_TIME := 5.0
	# termina com o tabuleiro cobrindo a tela inteira e passando dela: sem borda à vista,
	# o tabuleiro não acaba (não é uma ilha, é o mundo todo)
	var end_z := 1.0
	var end_c := Vector2(MERGED_COLS * T * 0.5, MERGED_ROWS * T * 0.5)
	while idx < pending.size() or zoom_t < ZOOM_TIME:
		if _skipped:
			break
		var dt2: float = get_process_delta_time()
		t2 += dt2
		pop_cd -= dt2
		var radius: float = t2 * 9.0        # casas por segundo
		while idx < pending.size() and float(pending[idx][0]) <= radius:
			var cell2: Vector2i = pending[idx][1]
			var tile: Sprite2D = _mg_tiles[cell2]
			tile.visible = true
			tile.modulate = Color(2.2, 2.0, 1.6, 0.0)   # a frente do crescimento brilha
			tile.position.y -= 5.0
			var tw := tile.create_tween().set_parallel()
			tw.tween_property(tile, "modulate", Color.WHITE, 0.4)
			tw.tween_property(tile, "position:y", tile.position.y + 5.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			for o in _mg_props.get(cell2, []):
				o.visible = true
				o.scale = Vector2(0.3, 0.3)
				o.create_tween().tween_property(o, "scale", Vector2.ONE, 0.35).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				if pop_cd <= 0.0:
					pop_cd = 0.22
					Sfx.play("brotar", -12.0, _rng.randf_range(1.0, 1.3))
			idx += 1
		# a câmera se afasta enquanto cresce, até o tabuleiro tomar a tela toda
		if t2 > 0.6:
			zoom_t += dt2
			var kz: float = clampf(zoom_t / ZOOM_TIME, 0.0, 1.0)
			kz = kz * kz * (3.0 - 2.0 * kz)
			view["z"] = lerpf(ASSEMBLY_ZOOM, end_z, kz)
			view["c"] = grid_c.lerp(end_c, kz)
		shake["amp"] = maxf(0.0, float(shake["amp"]) - dt2 * 14.0)
		apply_view.call()
		await get_tree().process_frame
	if not _skipped:
		await get_tree().create_timer(1.6).timeout
		var out := create_tween()
		out.tween_property(_white, "color:a", 1.0, 1.0)
		await out.finished
	space.queue_free()
	merged.queue_free()
	_mg_tiles.clear()
	_mg_props.clear()
	_mg_tex.clear()


const BIOME_TINT := {"floresta": "#9ad07a", "deserto": "#f0c070", "mina": "#a890d0", "cume": "#b8dcf4",
	"caldeira": "#f08a60", "costa": "#80d8d0", "arquivo": "#d0a070"}
const ISLE_BOSS := {"floresta": "floresta_musgo", "deserto": "deserto_farao", "mina": "mina_garimpeiro",
	"cume": "cume_montanhista", "caldeira": "caldeira_ferreira", "costa": "costa_faroleiro", "arquivo": "arquivo_cronista"}


func _merged_biome(c: int, r: int, noise: FastNoiseLite, seeds: Dictionary) -> String:
	var best: String = "floresta"
	var bd: float = 1e9
	for b in seeds.keys():
		var sd: Vector2 = seeds[b]
		var d: float = Vector2(c - sd.x, (r - sd.y) * 1.3).length() + noise.get_noise_2d(c, r + hash(b) % 97) * 5.0
		if d < bd:
			bd = d
			best = b
	return best


func _merged_obj(parent: Node2D, tex_path: String, cell: Vector2i) -> Sprite2D:
	var o := Sprite2D.new()
	o.texture = load(tex_path)
	o.centered = false
	o.offset = Vector2(-floorf(o.texture.get_width() * 0.5), -o.texture.get_height())
	o.position = Vector2(cell.x * T + T * 0.5, cell.y * T + T - 3)
	parent.add_child(o)
	return o


func _build_merged() -> Node2D:
	var root := Node2D.new()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var ground := Node2D.new()
	root.add_child(ground)
	var things := Node2D.new()
	things.y_sort_enabled = true
	root.add_child(things)
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 0.12
	var lists := {}
	var seeds := {}
	for b in ISLES.keys():
		var casas := "res://assets/sprites/biomas/%s/tabuleiro/casas" % b
		lists[b] = [_pngs(casas, "casa_clara"), _pngs(casas, "casa_escura"), _scenery_groups(b)]
		seeds[b] = Vector2(Vector2i(ISLES[b])) + Vector2(ISLE_W, ISLE_H) * 0.5
	var agua := "res://assets/sprites/biomas/costa/tabuleiro/agua/"
	for r in range(MERGED_ROWS):
		for c in range(MERGED_COLS):
			var cell := Vector2i(c, r)
			var best: String = "floresta"
			var in_isle := false
			for b in ISLES.keys():
				var tl: Vector2i = ISLES[b]
				if c >= tl.x and c < tl.x + ISLE_W and r >= tl.y and r < tl.y + ISLE_H:
					best = b
					in_isle = true
			if not in_isle:
				var bd: float = 1e9
				for b in seeds.keys():
					var sd: Vector2 = seeds[b]
					var d: float = Vector2(c - sd.x, (r - sd.y) * 1.3).length() + noise.get_noise_2d(c, r + hash(b) % 97) * 5.0
					if d < bd:
						bd = d
						best = b
			var dark: bool = (r + c) % 2 == 1
			var lst: Array = lists[best][1 if dark else 0]
			var p: String = lst[0] if _rng.randf() < 0.45 else lst[_rng.randi() % lst.size()]
			var water: bool = best == "costa" and not in_isle and c > 63 + int(noise.get_noise_2d(c * 3, r * 2) * 5.0)
			if water:
				p = agua + ("agua_escura_%d.png" if dark else "agua_clara_%d.png") % _rng.randi_range(1, 3)
			var s := Sprite2D.new()
			s.texture = load(p)
			s.centered = false
			s.position = Vector2(c * T, r * T)
			if not water:
				s.self_modulate = Color.WHITE.lerp(Color(BIOME_TINT[best]), 0.22)   # cada região com a sua cor
			ground.add_child(s)
			_mg_tiles[cell] = s
			_mg_tex[cell] = p
			if water:
				continue
			# objetos em moitas (ruído), não salpicados: bosques, campos de cristal, estantes...
			var clump: float = noise.get_noise_2d(c * 2.3 + 500.0, r * 2.3)
			var chance: float = 0.42 if clump > 0.22 else 0.05
			if in_isle:
				chance = 0.24
			if _rng.randf() > chance:
				continue
			# objetos do bioma e, de vez em quando, uma das formas que moram lá
			var tex_path: String = ""
			if _rng.randf() < (0.08 if clump > 0.22 else 0.45):
				tex_path = "res://assets/sprites/epilogo/%s.png" % _comum(["peao", "peao", "torre", "bispo", "cavalo", "rainha", "rei"][_rng.randi() % 7])
			else:
				var groups: Array = lists[best][2]
				if groups.is_empty():
					continue
				var g: Array = groups[_rng.randi() % groups.size()]
				if g.is_empty():
					continue
				tex_path = _variant(g[_rng.randi() % g.size()], dark)
			_mg_props[cell] = [_merged_obj(things, tex_path, cell)]
	# o chefe de cada ilha no meio dela, já em forma de peça (com espaço em volta)
	for b in ISLES.keys():
		var mid: Vector2i = Vector2i(ISLES[b]) + Vector2i(int(ISLE_W / 2.0), int(ISLE_H / 2.0))
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				for o in _mg_props.get(mid + Vector2i(dx, dy), []):
					(o as Node).queue_free()
				_mg_props.erase(mid + Vector2i(dx, dy))
		_mg_props[mid] = [_merged_obj(things, "res://assets/sprites/epilogo/%s.png" % ISLE_BOSS[b], mid)]
	return root

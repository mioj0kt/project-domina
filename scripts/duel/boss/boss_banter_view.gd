class_name BossBanterView
extends CanvasLayer
# O Chefe "fala" durante o duelo: um rostinho no canto (mesmo formato do Guia e
# do Irmão: tira de 8 quadros 32x32, boca mexendo) com um balão de fala que
# aparece digitando. As falas e a personalidade vivem em BossDialogue.
#
# react(evento) escolhe uma fala do evento respeitando um ritmo: falas
# importantes (início/fim) sempre saem e interrompem; as comuns têm chance e
# tempo mínimo entre si, para o chefe não virar um papagaio.
#
# Sprite próprio do chefe: assets/sprites/retratos/boss_<bioma>_talk.png (tira de
# 8 quadros 32x32). Sem ele, usa o rosto do Irmão tingido com a cor do bioma.

const FACE_PX: float = 96.0
const BUBBLE_W: float = 520.0
const FONT_SIZE: int = 30
const BUBBLE_H: float = 140.0   # altura máxima do balão (até 3 linhas)
const MINI_FACE: float = 84.0    # medalhão do chefe grudado no balão
# Balão da fala (versão C): sai da casa onde a ação aconteceu (a peça capturada,
# a que virou Dama, a casa da Lei...), no painel escuro do jogo com a borda na
# cor do chefe. O rosto do chefe VOA lá de cima até o balão e vira um medalhão
# grudado nele (o retrato de cima apaga), e volta quando a fala acaba. O balão
# é meio transparente e quase some com o mouse por cima (para ver o tabuleiro).
# Falas sem lugar saem do próprio rosto lá em cima.
const BG := Color(0.1, 0.08, 0.13, 0.94)
const TEXT := Color("#efe6cf")
const ALPHA_IDLE: float = 0.9
const ALPHA_HOVER: float = 0.12
const TAIL_H: float = 24.0
const ALWAYS := ["start", "win", "lose", "sudden_death", "multi_capture", "boss_combo", "boss_low", "player_low"]
# (velocidade, pausas e voz de cada chefe: BossDialogue.type_cps / pause_mul / voice)

var biome: String = "floresta"
var law_id: String = ""
var enabled: bool = true
# Fala que entra logo depois da de começo no lugar da "start_<lei>" (o Irmão
# apresenta a primeira Lei que copiou: "copy_<bioma>").
var start_followup: String = ""
var start_followup2: String = ""   # (o Irmão copia duas Leis: a segunda fala vem depois)

var _root: Control
var _face: GuideFaceControl
var _bubble: PanelContainer
var _label: Label
var _name_label: Label
var _hide_tween: Tween
var _type_tween: Tween
var _last_line: String = ""
# digitação própria (em vez de tween): segura nas pontuações, no ritmo de cada chefe
var _typing: bool = false
var _type_pos: float = 0.0
var _type_pause: float = 0.0
var _queued: Array = []          # falas que entram logo depois da atual (ex.: a da lei)
var _cap_times: Dictionary = {}  # evento de captura -> último instante (detecta combo)
var _last_time_ms: int = -100000
var _busy_until_ms: int = 0
var _intro_fx: IntroFx = null
# para onde o balão aponta: retângulo da casa na tela (Rect2() = sem lugar: usa o padrão)
var anchor_default: Callable = Callable()   # () -> Rect2: a borda de cima do tabuleiro
var _anchor: Rect2 = Rect2()
var _anchor_cell: bool = false              # é uma casa (desenha o brilho em volta)?
var _tail: BubbleTail = null
var _ring: CellRing = null
var _mini_face: GuideFaceControl = null
var _tag: Label = null                  # plaquinha com o nome em cima do balão
var _badge_home: Vector2 = Vector2.ZERO # onde o medalhão fica no balão (centro)
var _fade_k: float = 1.0                # 1 = normal, 0 = some (mouse por cima)
var _showing: bool = false
var _big_face: GuideFaceControl = null
var _big_title: Label = null
var intro_playing: bool = false

const BIG_PX: float = 352.0   # 11x o sprite de 32 px (pixels inteiros)

# Camada de efeitos da entrada do chefe (escurecer, clarão, onda de choque, brasas).
class IntroFx extends Control:
	var dim: float = 0.0
	var flash: float = 0.0
	var ring_t: float = -1.0
	var tint: Color = Color.WHITE
	var embers: Array = []
	var center: Vector2 = Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP   # bloqueia cliques durante a entrada
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func burst(n: int) -> void:
		for i in range(n):
			var a: float = randf() * TAU
			embers.append({"p": center + Vector2(randf_range(-60, 60), randf_range(-60, 60)),
				"v": Vector2.from_angle(a) * randf_range(250.0, 1000.0), "life": randf_range(0.8, 1.9),
				"max": 1.9, "sz": randf_range(4.0, 11.0)})

	func _process(delta: float) -> void:
		flash = maxf(0.0, flash - delta * 2.2)
		for e in embers:
			e["p"] += e["v"] * delta
			e["v"] *= (1.0 - 1.8 * delta)
			e["v"].y -= 60.0 * delta
			e["life"] -= delta
		embers = embers.filter(func(e): return e["life"] > 0.0)
		queue_redraw()

	func _draw() -> void:
		var vp: Vector2 = get_viewport_rect().size
		if dim > 0.0:
			draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.0, 0.03, 0.72 * dim))
			draw_rect(Rect2(Vector2.ZERO, vp), Color(tint, 0.10 * dim))
		if ring_t >= 0.0:
			var k: float = clampf(ring_t, 0.0, 1.0)
			draw_arc(center, 60.0 + k * 1100.0, 0.0, TAU, 96, Color(tint.lightened(0.4), (1.0 - k) * 0.9), 26.0 * (1.0 - k) + 3.0)
			draw_arc(center, 30.0 + k * 800.0, 0.0, TAU, 96, Color(1, 1, 1, (1.0 - k) * 0.6), 8.0 * (1.0 - k) + 2.0)
		for e in embers:
			var a: float = clampf(float(e["life"]) / float(e["max"]), 0.0, 1.0)
			var sz: float = float(e["sz"]) * (0.4 + 0.6 * a)
			draw_rect(Rect2(e["p"] - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(tint.lightened(0.35), a))
		if flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, vp), Color(1, 1, 1, flash * 0.75))

# Rabicho do balão: triângulo em degraus (pixel) de `from` (base, na borda do
# balão) até `to` (ponta), com a borda escura.
class BubbleTail extends Control:
	var fill: Color = BG
	var edge: Color = Color.WHITE
	var base_x: float = 0.0
	var tip: Vector2 = Vector2.ZERO
	var down: bool = true          # balão em cima, rabicho descendo
	var base_y: float = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		var steps: int = 5
		var h: float = absf(tip.y - base_y)
		for i in range(steps):
			var k: float = float(i) / float(steps)
			var y: float = base_y + (tip.y - base_y) * k
			var x: float = lerpf(base_x, tip.x, k)
			var hw: float = lerpf(18.0, 3.0, k)
			var row_h: float = h / float(steps) + 1.0
			var ry: float = y if down else y - row_h
			draw_rect(Rect2(Vector2(x - hw - 4.0, ry).round(), Vector2(hw * 2.0 + 8.0, row_h).round()), edge)
			draw_rect(Rect2(Vector2(x - hw, ry - (4.0 if down else -4.0) * (1.0 if i == 0 else 0.0)).round(), Vector2(hw * 2.0, row_h).round()), fill)

# Brilho em volta da casa de onde a fala saiu (pulsando, na cor do chefe).
class CellRing extends Control:
	var rect: Rect2 = Rect2()
	var tint: Color = Color.WHITE
	var t: float = 0.0
	var alpha: float = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
	func _draw() -> void:
		if alpha <= 0.0 or rect.size == Vector2.ZERO:
			return
		var pulse: float = 0.5 + 0.5 * sin(t * 6.0)
		var u: float = maxf(3.0, roundf(rect.size.x / 22.0))
		for k in range(3):
			var r: Rect2 = rect.grow(u * float(k) + u * pulse)
			var c := Color(tint.lightened(0.3), alpha * (0.85 - 0.25 * float(k)))
			draw_rect(Rect2(r.position, Vector2(r.size.x, u)), c)
			draw_rect(Rect2(r.position + Vector2(0, r.size.y - u), Vector2(r.size.x, u)), c)
			draw_rect(Rect2(r.position, Vector2(u, r.size.y)), c)
			draw_rect(Rect2(r.position + Vector2(r.size.x - u, 0), Vector2(u, r.size.y)), c)

func setup(p_biome: String, p_law_id: String = "") -> void:
	biome = p_biome
	law_id = p_law_id
	layer = 105   # acima do modal de fim de duelo (100)
	_build()

func _build() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var frame := PanelContainer.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.modulate.a = 0.0   # só aparece depois da entrada (play_intro)
	# Sem caixa: só o rosto com a aura e o nome (margem para a aura caber).
	var no_box := StyleBoxEmpty.new()
	no_box.set_content_margin_all(16.0)
	frame.add_theme_stylebox_override("panel", no_box)
	_root.add_child(frame)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 6)
	frame.add_child(fv)
	_face = GuideFaceControl.new()
	_face.fallback_tint = BossDialogue.boss_tint(biome)
	_face.aura = true
	_face.aura_color = BossDialogue.boss_tint(biome)
	_face.setup(FACE_PX, "boss_" + biome)
	_face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER   # centralizado no painel
	fv.add_child(_face)
	_name_label = Label.new()
	_name_label.text = BossDialogue.boss_name(biome)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 26)
	_name_label.add_theme_color_override("font_color", BossDialogue.boss_tint(biome).lightened(0.4))
	_name_label.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.06))
	_name_label.add_theme_constant_override("outline_size", 8)
	_name_label.custom_minimum_size = Vector2(FACE_PX + 56.0, 0)
	fv.add_child(_name_label)

	_ring = CellRing.new()
	_ring.tint = BossDialogue.boss_tint(biome)
	_root.add_child(_ring)
	var tint: Color = BossDialogue.boss_tint(biome)
	_tail = BubbleTail.new()
	_tail.edge = tint.darkened(0.15)
	_tail.visible = false
	_root.add_child(_tail)
	_bubble = PanelContainer.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bst := StyleBoxFlat.new()
	bst.bg_color = BG
	bst.border_color = tint.darkened(0.15)
	bst.set_border_width_all(4)
	bst.set_content_margin_all(14.0)
	bst.content_margin_left = MINI_FACE * 0.5 + 18.0   # o medalhão invade a borda esquerda
	bst.content_margin_right = 20.0
	_bubble.add_theme_stylebox_override("panel", bst)
	_bubble.visible = false
	_root.add_child(_bubble)
	_label = Label.new()
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", TEXT)
	_label.custom_minimum_size = Vector2(BUBBLE_W - MINI_FACE * 0.5 - 40.0, 0)
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.add_child(_label)
	_tag = Label.new()
	_tag.text = BossDialogue.boss_name(biome)
	_tag.add_theme_font_size_override("font_size", 24)
	_tag.add_theme_color_override("font_color", tint.lightened(0.35))
	_tag.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.06))
	_tag.add_theme_constant_override("outline_size", 8)
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.visible = false
	_root.add_child(_tag)
	_mini_face = GuideFaceControl.new()
	_mini_face.fallback_tint = tint
	_mini_face.aura = true
	_mini_face.aura_color = tint
	_mini_face.setup(MINI_FACE, "boss_" + biome)
	_mini_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_face.pivot_offset = Vector2(MINI_FACE, MINI_FACE) / 2.0
	_mini_face.visible = false
	_root.add_child(_mini_face)

# Entrada dramática (como a do Irmão do Guia): a tela escurece, o rosto do chefe
# SE CHOCA no centro com clarão, onda de choque, brasas e tremor, o nome aparece
# em letreiro gigante e o rosto encolhe voando até o cantinho. Só depois ele fala.
# Bloqueia cliques enquanto dura (~3,3 s). `await` devolve quando termina.
func play_intro() -> void:
	if _root == null or intro_playing:
		return
	intro_playing = true
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var tint: Color = BossDialogue.boss_tint(biome)
	var frame: Control = _root.get_node("Frame")
	var slot: Vector2 = _face.get_global_rect().get_center()
	var slot_scale: float = FACE_PX / BIG_PX
	frame.modulate.a = 0.0

	_intro_fx = IntroFx.new()
	_intro_fx.tint = tint
	_intro_fx.center = vp / 2.0 + Vector2(0.0, -40.0)
	_root.add_child(_intro_fx)

	_big_face = GuideFaceControl.new()
	_big_face.fallback_tint = tint
	_big_face.aura = true
	_big_face.aura_color = tint
	_big_face.setup(BIG_PX, "boss_" + biome)
	_big_face.pivot_offset = Vector2(BIG_PX, BIG_PX) / 2.0
	_big_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big_face.scale = Vector2(0.05, 0.05)
	var base_pos: Vector2 = _intro_fx.center - Vector2(BIG_PX, BIG_PX) / 2.0
	_big_face.position = base_pos
	_root.add_child(_big_face)

	_big_title = Label.new()
	_big_title.text = BossDialogue.boss_name(biome)
	_big_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big_title.add_theme_font_size_override("font_size", 64)
	_big_title.add_theme_color_override("font_color", tint.lightened(0.15))
	_big_title.add_theme_color_override("font_outline_color", Color(0.05, 0.0, 0.08))
	_big_title.add_theme_constant_override("outline_size", 14)
	_big_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big_title.size = Vector2(vp.x, 80.0)
	_big_title.position = Vector2(0.0, _intro_fx.center.y + BIG_PX / 2.0 + 24.0)
	_big_title.pivot_offset = Vector2(vp.x / 2.0, 40.0)
	_big_title.modulate.a = 0.0
	_root.add_child(_big_title)

	# 1) Escurece com um tremor de pressentimento.
	Sfx.play(BossDialogue.intro_sound(biome))
	var t1 := create_tween()
	t1.tween_property(_intro_fx, "dim", 1.0, 0.35)
	await t1.finished

	# 2) Impacto: o rosto cresce com tranco; clarão, onda de choque, brasas.
	var t2 := create_tween()
	t2.tween_property(_big_face, "scale", Vector2(1.12, 1.12), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t2.tween_property(_big_face, "scale", Vector2.ONE, 0.12)
	await get_tree().create_timer(0.2).timeout
	_intro_fx.flash = 1.0
	_intro_fx.ring_t = 0.0
	_intro_fx.burst(80)
	create_tween().tween_property(_intro_fx, "ring_t", 1.0, 0.8)
	_big_title.scale = Vector2(1.5, 1.5)
	var t3 := create_tween().set_parallel(true)
	t3.tween_property(_big_title, "modulate:a", 1.0, 0.15)
	t3.tween_property(_big_title, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# (rosto parado durante a entrada: sem animação de fala)

	# Tremor que vai acalmando (só o rosto e o letreiro).
	var shake: float = 26.0
	var elapsed: float = 0.0
	var hold: float = 1.5
	while elapsed < hold:
		var dt: float = get_process_delta_time()
		elapsed += dt
		shake = maxf(0.0, shake - 40.0 * dt)
		var off := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).round() * shake
		_big_face.position = base_pos + off
		_big_title.position.x = off.x * 0.6
		await get_tree().process_frame
	_big_face.position = base_pos
	_big_title.position.x = 0.0
	_big_face.talking = false

	# 3) Encolhe voando até o cantinho; o resto da tela volta ao normal.
	Sfx.play("boss_encolhe")
	var t4 := create_tween().set_parallel(true)
	t4.tween_property(_big_face, "scale", Vector2(slot_scale, slot_scale), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t4.tween_property(_big_face, "position", slot - Vector2(BIG_PX, BIG_PX) / 2.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t4.tween_property(_big_title, "modulate:a", 0.0, 0.3)
	t4.tween_property(_intro_fx, "dim", 0.0, 0.45)
	await t4.finished

	# 4) Pousa com tranco; o quadrinho aparece.
	frame.modulate.a = 1.0
	frame.pivot_offset = frame.size / 2.0
	frame.scale = Vector2(1.25, 1.25)
	create_tween().tween_property(frame, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_intro_fx.flash = 0.35
	_big_face.queue_free()
	_big_title.queue_free()
	await get_tree().create_timer(0.3).timeout
	_intro_fx.queue_free()
	intro_playing = false

# Posiciona no TOPO da tela, ao lado da mão do inimigo (centro-direita): perto do
# tabuleiro e do olhar do jogador, em vez de escondido no canto. Rosto à esquerda,
# balão à direita. `ref` não é mais usado (fica só por compatibilidade).
# Chame depois do layout assentar.
func place_near(_ref: Control = null) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var frame: Control = _root.get_node("Frame")
	var y0: float = 4.0
	var x0: float = vp.x * 0.5 + 92.0
	frame.position = Vector2(x0, y0)
	# (o balão não fica mais aqui: sai da casa da ação, ver _place_bubble)

# Pronuncia um evento (com ritmo). `force` ignora chance e tempo mínimo.
func react(event: String, force: bool = false, anchor: Rect2 = Rect2()) -> void:
	if not enabled or _root == null or intro_playing:
		return
	# duas capturas do mesmo lado quase juntas = captura múltipla (fala especial)
	if event == "piece_lost" or event == "capture_boss":
		var t_now: int = Time.get_ticks_msec()
		var prev: int = int(_cap_times.get(event, -100000))
		_cap_times[event] = t_now
		if t_now - prev < 1200:
			_cap_times[event] = -100000   # uma fala por combo
			event = "multi_capture" if event == "piece_lost" else "boss_combo"
	var always: bool = ALWAYS.has(event)
	var now: int = Time.get_ticks_msec()
	if not always and not force:
		if now < _busy_until_ms:
			return
		var chance: float = 0.6 if event.begins_with("law_") else 0.38
		if now - _last_time_ms < (6000 if event.begins_with("law_") else 9000):
			return
		if randf() > chance:
			return
	var line: String = BossDialogue.pick(biome, event, law_id, _last_line)
	if line == "":
		return
	_queued.clear()
	say(line, anchor)
	# no começo: primeiro a personalidade, depois a fala que apresenta a lei
	if event == "start" and (law_id != "" or start_followup != ""):
		var law_line: String = BossDialogue.pick(biome, start_followup if start_followup != "" else "start_" + law_id)
		if law_line != "":
			_queued.append(law_line)
		if start_followup2 != "":
			queue_line(BossDialogue.pick(biome, start_followup2))

# Cala o chefe: esconde a fala atual, esvazia a fila e para de reagir ao jogo
# (só `say()` direto continua funcionando — usado em cenas roteirizadas).
func hush() -> void:
	enabled = false
	_queued.clear()
	_typing = false
	if _face != null:
		_face.talking = false
	if _hide_tween != null and _hide_tween.is_valid():
		_hide_tween.kill()
	if _bubble != null:
		_fade_out(0.25)

# Fala extra que entra depois da atual (sem interromper).
func queue_line(text: String) -> void:
	if text != "":
		_queued.append(text)

# Digitação letra a letra com "blip" de voz (estilo Undertale). Cada chefe tem a
# sua voz, a sua velocidade e o seu jeito de segurar nas pontuações; o tom de cada
# letra varia um pouco (mais "cantado" no Faraó e no Garimpeiro, mais reto no
# Montanhista).
func _process(delta: float) -> void:
	if _label == null:
		return
	# mouse em cima do balão ou da casa: o balão quase some (para ver o tabuleiro)
	if _showing:
		var mp: Vector2 = get_viewport().get_mouse_position()
		var over: bool = _bubble.get_global_rect().grow(8.0).has_point(mp) or (_ring.rect.size != Vector2.ZERO and _ring.rect.has_point(mp))
		_fade_k = move_toward(_fade_k, 0.0 if over else 1.0, delta * 6.0)
		var a: float = lerpf(ALPHA_HOVER, ALPHA_IDLE, _fade_k)
		_bubble.modulate.a = a
		_tail.modulate.a = a
		_tag.modulate.a = a
		_mini_face.modulate.a = lerpf(0.25, 1.0, _fade_k)
	if not _typing:
		return
	if _type_pause > 0.0:
		_type_pause -= delta
		return
	var txt: String = _label.text
	var before: int = int(_type_pos)
	_type_pos += delta * BossDialogue.type_cps(biome)
	var upto: int = mini(int(_type_pos), txt.length())
	var blipped: bool = false
	for i in range(before, upto):
		var ch: String = txt[i]
		var next: String = txt[i + 1] if i + 1 < txt.length() else " "
		if not blipped and not " .,;:!?…-—\n\"".contains(ch):
			var spread: float = BossDialogue.pitch_spread(biome)
			var up: bool = ch == ch.to_upper() and ch != ch.to_lower()   # CAPS = gritando
			Sfx.play(BossDialogue.voice(biome), 2.0 if up else 0.0, 1.0 + spread * float((ch.unicode_at(0) % 5) - 2) + (0.08 if up else 0.0))
			blipped = true
		# segura nas pontuações (só no fim do sinal: "..." pausa uma vez)
		if ".!?…".contains(ch) and not ".!?…".contains(next):
			_type_pause = 0.22 * BossDialogue.pause_mul(biome)
			upto = i + 1
			_type_pos = float(upto)
			break
		elif (ch == "," or ch == ";" or ch == ":") and next == " ":
			_type_pause = 0.09 * BossDialogue.pause_mul(biome)
			upto = i + 1
			_type_pos = float(upto)
			break
	_label.visible_characters = upto
	if upto >= txt.length():
		_typing = false
		_face.talking = false
		_mini_face.talking = false
		_finish_line(txt)

func _finish_line(text: String) -> void:
	var hold: float = maxf(2.6, 1.4 + 0.045 * float(text.length()))
	_busy_until_ms = Time.get_ticks_msec() + int(hold * 1000.0)
	if _hide_tween != null and _hide_tween.is_valid():
		_hide_tween.kill()
	_hide_tween = create_tween()
	_hide_tween.tween_interval(hold)
	if not _queued.is_empty():
		_hide_tween.tween_callback(func():
			if not _queued.is_empty():
				say(String(_queued.pop_front()), _anchor if _anchor_cell else Rect2()))
		return
	_hide_tween.tween_callback(func(): _fade_out(0.3))

func _fade_out(dur: float) -> void:
	_showing = false
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_bubble, "modulate:a", 0.0, dur)
	tw.tween_property(_tail, "modulate:a", 0.0, dur)
	tw.tween_property(_tag, "modulate:a", 0.0, dur)
	tw.tween_property(_ring, "alpha", 0.0, dur)
	# o rosto volta voando para o retrato lá em cima
	var home: Vector2 = _face.get_global_rect().get_center() if _face != null else _mini_face.position
	tw.tween_property(_mini_face, "position", home - Vector2(MINI_FACE, MINI_FACE) / 2.0, dur + 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_mini_face, "modulate:a", 0.0, dur + 0.15)
	var fr: Control = _root.get_node("Frame")
	tw.tween_property(fr, "modulate:a", 1.0, dur + 0.15)
	tw.chain().tween_callback(func():
		_bubble.visible = false
		_tail.visible = false
		_tag.visible = false
		_mini_face.visible = false)

# Posiciona o balão em cima (ou embaixo, se não couber) do retângulo de onde a
# fala sai, centrado nele e sem sair da tela; o rabicho liga os dois.
func _place_bubble() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var a: Rect2 = _anchor
	if a.size == Vector2.ZERO:
		_anchor_cell = false
		# sem casa: aponta para o rosto do chefe lá em cima (é ele falando)
		var face_r: Rect2 = (_root.get_node("Frame") as Control).get_global_rect().grow(-10.0) if _root.get_node("Frame").modulate.a > 0.0 else Rect2()
		if face_r.size != Vector2.ZERO:
			a = face_r
		else:
			a = anchor_default.call() if anchor_default.is_valid() else Rect2(Vector2(vp.x / 2.0, 170.0), Vector2(2, 2))
	_label.custom_minimum_size = Vector2(BUBBLE_W - MINI_FACE * 0.5 - 40.0, 0)
	_bubble.reset_size()
	var bs: Vector2 = _bubble.get_combined_minimum_size()
	_bubble.size = bs
	var cx: float = a.get_center().x
	var top_margin: float = 140.0   # mão do inimigo e placar no alto
	var from_face: bool = not _anchor_cell
	var y_above: float = a.position.y - TAIL_H - bs.y - 4.0
	var down: bool = y_above >= top_margin and not from_face
	var y: float = y_above if down else a.end.y + TAIL_H + 4.0
	var x: float = clampf(cx - bs.x * (0.15 if from_face else 0.35), 16.0, vp.x - bs.x - 16.0)
	_bubble.position = Vector2(x, y).round()
	_tail.down = down
	_tail.base_x = clampf(cx, x + 30.0, x + bs.x - 30.0)
	_tail.base_y = (y + bs.y - 4.0) if down else (y + 4.0)
	_tail.tip = Vector2(cx, a.position.y - 2.0) if down else Vector2(cx, a.end.y + 2.0)
	_tail.visible = true
	_tail.modulate.a = 1.0
	_tail.queue_redraw()
	_ring.rect = a if _anchor_cell else Rect2()
	_ring.alpha = 1.0 if _anchor_cell else 0.0
	_badge_home = _bubble.position + Vector2(0.0, bs.y * 0.5)
	_tag.reset_size()
	_tag.position = (_bubble.position + Vector2(MINI_FACE * 0.5 + 10.0, -_tag.get_combined_minimum_size().y + 6.0)).round()

func say(text: String, anchor: Rect2 = Rect2()) -> void:
	_anchor = anchor
	_anchor_cell = anchor.size != Vector2.ZERO
	var fr0: Control = _root.get_node("Frame")
	if fr0.modulate.a < 1.0 and not intro_playing:
		fr0.modulate.a = 1.0
	_last_line = text
	_last_time_ms = Time.get_ticks_msec()
	if _hide_tween != null and _hide_tween.is_valid():
		_hide_tween.kill()
	if _type_tween != null and _type_tween.is_valid():
		_type_tween.kill()
	_label.text = text
	_label.visible_characters = 0
	_bubble.visible = true
	_bubble.modulate.a = ALPHA_IDLE
	_fade_k = 1.0
	_place_bubble()
	_bubble.pivot_offset = Vector2(_tail.base_x - _bubble.position.x, _bubble.size.y if _tail.down else 0.0)
	_bubble.scale = Vector2(0.6, 0.6)
	var pop := create_tween()
	pop.tween_property(_bubble, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_face.talking = true
	_mini_face.talking = true
	_showing = true
	_tag.visible = true
	_tag.modulate.a = 1.0
	# o rosto sai do retrato lá de cima e voa até o balão (o retrato apaga)
	var fr: Control = _root.get_node("Frame")
	var from_c: Vector2 = _face.get_global_rect().get_center()
	var was_here: bool = _mini_face.visible and _mini_face.modulate.a > 0.5
	_mini_face.visible = true
	_mini_face.modulate.a = 1.0
	if not was_here:
		_mini_face.position = from_c - Vector2(MINI_FACE, MINI_FACE) / 2.0
	var fly := create_tween().set_parallel(true)
	fly.tween_property(_mini_face, "position", _badge_home - Vector2(MINI_FACE, MINI_FACE) / 2.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	fly.tween_property(fr, "modulate:a", 0.3, 0.2)
	_mini_face.scale = Vector2(1.25, 1.25)
	fly.tween_property(_mini_face, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_typing = true
	_type_pos = 0.0
	_type_pause = 0.0
	# enquanto digita, ninguém interrompe (só falas forçadas/importantes)
	_busy_until_ms = Time.get_ticks_msec() + int((float(text.length()) / BossDialogue.type_cps(biome) + 3.0) * 1000.0)

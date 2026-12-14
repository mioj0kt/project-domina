class_name PieceCustomizeView
extends VBoxContainer

## Aba "MINHA PEÇA" do Grimório: o jogador escolhe a cor das suas peças, a cor
## da estrela da sua Dama e a aparência da peça que o representa no MAPA (pode
## usar o rosto de um personagem do jogo). A peça do adversário não se escolhe.
## Tudo vai sendo desbloqueado conforme o jogador avança (PieceUnlocks): o que
## ainda está trancado aparece apagado, com "?" e a dica de como liberar.

const C_GOLD := Color(0.85, 0.64, 0.25)
const C_CREAM := Color(0.94, 0.9, 0.81)
const LOCK_TINT := Color(0.07, 0.06, 0.08, 1.0)

var _piece_prev: TextureRect
var _king_prev: TextureRect
var _map_prev: TextureRect
var _name_label: Label
var _hint_label: Label
var _count_label: Label
var _color_btns: Array[Button] = []
var _star_btns: Array[Button] = []
var _face_btns: Array[Button] = []
var _face_ids: Array[String] = []
var _icon_cache: Dictionary = {}

func _ready() -> void:
	add_theme_constant_override("separation", 16)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := self

	var title := Label.new()
	title.text = "MINHA PEÇA"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", C_GOLD)
	v.add_child(title)

	_count_label = Label.new()
	_count_label.add_theme_font_size_override("font_size", 20)
	_count_label.add_theme_color_override("font_color", Color(C_CREAM, 0.6))
	v.add_child(_count_label)

	# amostra grande: peça comum, Dama e a peça do mapa
	var prev := HBoxContainer.new()
	prev.alignment = BoxContainer.ALIGNMENT_CENTER
	prev.add_theme_constant_override("separation", 46)
	v.add_child(prev)
	_piece_prev = _preview()
	prev.add_child(_piece_prev)
	_king_prev = _preview()
	prev.add_child(_king_prev)
	var map_box := VBoxContainer.new()
	map_box.add_theme_constant_override("separation", 2)
	prev.add_child(map_box)
	_map_prev = _preview()
	map_box.add_child(_map_prev)
	var ml := Label.new()
	ml.text = "NO MAPA"
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ml.add_theme_font_size_override("font_size", 18)
	ml.add_theme_color_override("font_color", Color(C_CREAM, 0.6))
	map_box.add_child(ml)

	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 26)
	_name_label.add_theme_color_override("font_color", C_CREAM)
	v.add_child(_name_label)

	# dica do item sob o mouse (como liberar, se estiver trancado)
	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 20)
	_hint_label.add_theme_color_override("font_color", Color(0.95, 0.72, 0.45))
	_hint_label.custom_minimum_size.y = 26
	v.add_child(_hint_label)

	v.add_child(_section("COR DA PEÇA"))
	var row := _row()
	v.add_child(row)
	for i in range(PieceSkin.SKINS.size()):
		var b := _swatch(PieceSkin.name_of(i))
		b.visible = not PieceUnlocks.color_hidden(i)
		b.pressed.connect(_on_color.bind(i))
		b.mouse_entered.connect(_show_hint.bind("color", i))
		b.mouse_exited.connect(_show_hint.bind("", -1))
		row.add_child(b)
		_color_btns.append(b)

	v.add_child(_section("ESTRELA DA DAMA"))
	var row2 := _row()
	v.add_child(row2)
	for i in range(PieceSkin.STARS.size()):
		var b2 := _swatch(String(PieceSkin.STARS[i]["name"]))
		b2.pressed.connect(_on_star.bind(i))
		b2.mouse_entered.connect(_show_hint.bind("star", i))
		b2.mouse_exited.connect(_show_hint.bind("", -1))
		row2.add_child(b2)
		_star_btns.append(b2)

	v.add_child(_section("PEÇA NO MAPA"))
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(flow)
	_face_ids.append("")
	for f in PieceUnlocks.faces():
		_face_ids.append(String(f["id"]))
	for i in range(_face_ids.size()):
		var fb := _swatch("")
		fb.custom_minimum_size = Vector2(76, 76)
		fb.pressed.connect(_on_face.bind(i))
		fb.mouse_entered.connect(_show_hint.bind("face", i))
		fb.mouse_exited.connect(_show_hint.bind("", -1))
		flow.add_child(fb)
		_face_btns.append(fb)

	_refresh()

func _preview() -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(160, 160)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return t

func _section(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(C_CREAM, 0.75))
	return l

func _row() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 10)
	return r

func _swatch(tip: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(68, 68)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return b

func _box(on: bool, locked: bool = false) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color8(74, 58, 70) if on else (Color8(12, 9, 13) if locked else Color8(20, 14, 20))
	st.border_color = C_GOLD if on else (Color8(46, 36, 44) if locked else Color8(74, 58, 70))
	st.set_border_width_all(4 if on else 2)
	st.set_content_margin_all(6)
	return st

func _style(b: Button, on: bool, locked: bool) -> void:
	var st := _box(on, locked)
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, st)
	# trancado: o desenho vira uma silhueta escura
	var ic: Color = LOCK_TINT if locked else Color.WHITE
	b.add_theme_color_override("icon_normal_color", ic)
	b.add_theme_color_override("icon_hover_color", ic.lightened(0.15) if locked else ic)
	b.add_theme_color_override("icon_pressed_color", ic)
	b.add_theme_color_override("icon_focus_color", ic)

func _show_hint(kind: String, i: int) -> void:
	var t: String = ""
	match kind:
		"color":
			t = PieceSkin.name_of(i)
			if not PieceUnlocks.color_unlocked(i):
				t += "  -  " + PieceUnlocks.color_hint(i)
		"star":
			t = "ESTRELA " + String(PieceSkin.STARS[i]["name"])
			if not PieceUnlocks.star_unlocked(i):
				t += "  -  " + PieceUnlocks.star_hint(i)
		"face":
			var id: String = _face_ids[i]
			if id == "":
				t = "A SUA PRÓPRIA PEÇA"
			elif not PieceUnlocks.face_unlocked(id):
				t = "???  -  " + PieceUnlocks.face_hint(id)
			else:
				t = String(PieceUnlocks.face(id)["name"])
	_hint_label.text = t

func _deny(kind: String, i: int) -> void:
	Sfx.play("negado")
	_show_hint(kind, i)

func _on_color(i: int) -> void:
	if not PieceUnlocks.color_unlocked(i) and i != PieceSkin.player_idx:
		_deny("color", i)
		return
	PieceSkin.set_player(i)
	_changed()

func _on_star(i: int) -> void:
	if not PieceUnlocks.star_unlocked(i) and i != PieceSkin.player_star:
		_deny("star", i)
		return
	PieceSkin.set_star(i)
	_changed()

func _on_face(i: int) -> void:
	var id: String = _face_ids[i]
	if id != "" and not PieceUnlocks.face_unlocked(id):
		_deny("face", i)
		return
	PieceSkin.set_map_face(id)
	_changed()

func _changed() -> void:
	Sfx.play("mover")
	SettingsMenu.save_now()
	_refresh()

func _refresh() -> void:
	_piece_prev.texture = PieceSkin.player_texture(false)
	_king_prev.texture = PieceSkin.player_texture(true)
	_map_prev.texture = PieceSkin.map_texture()
	_name_label.text = "PEÇA %s  -  ESTRELA %s" % [PieceSkin.name_of(PieceSkin.player_idx), String(PieceSkin.STARS[PieceSkin.player_star]["name"])]
	var face_on: String = PieceSkin.map_face if PieceUnlocks.face_unlocked(PieceSkin.map_face) else ""
	var got: int = 0
	var total: int = 0
	for i in range(_color_btns.size()):
		if PieceUnlocks.color_hidden(i):
			continue   # a de "ele" não existe (nem trancada) antes de zerar
		var lk: bool = not PieceUnlocks.color_unlocked(i)
		_color_btns[i].icon = PieceSkin.texture(i, false)
		# a cor que já estava escolhida antes do desbloqueio existir continua liberada
		_style(_color_btns[i], i == PieceSkin.player_idx, lk and i != PieceSkin.player_idx)
		total += 1
		got += 0 if lk else 1
	for i in range(_star_btns.size()):
		var lk2: bool = not PieceUnlocks.star_unlocked(i)
		_star_btns[i].icon = PieceSkin.king_texture(PieceSkin.player_idx, i)
		_style(_star_btns[i], i == PieceSkin.player_star, lk2 and i != PieceSkin.player_star)
		total += 1
		got += 0 if lk2 else 1
	for i in range(_face_btns.size()):
		var id: String = _face_ids[i]
		var lk3: bool = id != "" and not PieceUnlocks.face_unlocked(id)
		_face_btns[i].icon = PieceSkin.marked_texture() if id == "" else _face_icon(id)   # padrão: com o losango
		_style(_face_btns[i], id == face_on, lk3)
		if id != "":
			total += 1
			got += 0 if lk3 else 1
	_count_label.text = "Desbloqueadas: %d/%d  ·  avance no jogo para liberar mais" % [got, total]

# Ícone do rosto: o primeiro quadro (retratos do guia e dos chefes são tiras de quadros).
func _face_icon(id: String) -> Texture2D:
	if _icon_cache.has(id):
		return _icon_cache[id]
	var f: Dictionary = PieceUnlocks.face(id)
	var tex: Texture2D = load(String(f["path"]))
	if tex != null and int(f.get("frame", 0)) > 0 and tex.get_width() > int(f["frame"]):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(0, 0, int(f["frame"]), tex.get_height())
		tex = at
	_icon_cache[id] = tex
	return tex

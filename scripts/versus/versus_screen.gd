class_name VersusScreen
extends CanvasLayer

# Tela do VERSUS aberta pelo menu: perfil (nome e peça), criar/entrar numa sala
# e o draft. O host escolhe o MODO da sala (VersusMatch.MODES):
#   - DRAFT ABERTO: a mesa de sempre (abaixo).
#   - DRAFT DUPLO: aparecem 2 opções por vez; quem escolhe fica com uma e a
#     outra vai para o adversário (_start_double).
#   - MINI RUN: cada um joga uma run curta contra a IA (VersusRun).
# e a ARENA (bioma do tabuleiro/fundo) ou, na Mini Run, o nº de biomas e o tempo.
#
# Draft (os dois PCs geram os mesmos conjuntos a partir da semente da partida):
#   1. LEIS: 8 na mesa, 3 para cada um.
#   2. CARTAS: 16 na mesa, 6 para cada um.
# Ordem "serpente" (A B B A A B ...). Quem joga de pretas escolhe primeiro
# (as brancas começam o duelo).

const GOLD := Color("#f2c14e")
const CREAM := Color("#efe6cf")
const MUTED := Color(0.62, 0.57, 0.68)
const RED := Color(0.95, 0.4, 0.42)
const BG := Color(0.12, 0.08, 0.15, 0.98)

const LAW_TABLE: int = 8
const LAW_PICKS: int = 3
const CARD_TABLE: int = 16
const CARD_PICKS: int = 6
const LAW_SCALE: float = 0.5
const CARD_SCALE: float = 0.78
# Draft Duplo: pares de Leis e de Cartas (cada par dá uma para cada lado).
const DOUBLE_LAW_PAIRS: int = 4
const DOUBLE_CARD_PAIRS: int = 6
const DOUBLE_LAW_SCALE: float = 0.95
const DOUBLE_CARD_SCALE: float = 1.45
const RUN_MINUTES_OPTS: Array = [15, 20, 30, 40]

var _ns: NetSession
var _root: Control
var _panel: PanelContainer
var _body: VBoxContainer
var _status: Label
var _ip_edit: LineEdit
var _room_box: VBoxContainer = null
var _room_sig: String = ""
var _browse_t: float = 0.0
# handshake: cfg (do host) e profile (dos dois)
var _got_cfg: bool = false
var _got_profile: bool = false
var _setup_box: VBoxContainer = null
# Draft Duplo
var _pair: int = 0                 # par atual (global: leis e depois cartas)
var _pair_busy: bool = false
var _pair_row: HBoxContainer = null

# draft
var _phase: String = ""            # "laws" | "cards" | "done"
var _table: Array = []             # ids na mesa da fase
var _taken: Dictionary = {}        # índice -> "me" | "opp"
var _turn: int = 0
var _me_first: bool = false
var _my_laws: Array = []
var _opp_laws: Array = []
var _my_cards: Array = []
var _opp_cards: Array = []
var _grid: GridContainer
var _slots: Array = []
var _header: Label
var _turn_label: Label
var _mine_label: Label
var _opp_label: Label

func _ready() -> void:
	layer = 110
	_ns = NetSession.get_inst()
	_ns.connected.connect(_on_connected)
	_ns.disconnected.connect(_on_disconnected)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.04, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", PixelUI.make_pixel_panel(BG, GOLD, 30))
	center.add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 18)
	_panel.add_child(_body)
	_show_home()

func _exit_tree() -> void:
	if _ns != null:
		if _ns.connected.is_connected(_on_connected):
			_ns.connected.disconnect(_on_connected)
		if _ns.disconnected.is_connected(_on_disconnected):
			_ns.disconnected.disconnect(_on_disconnected)

# ---------------------------------------------------------------- helpers de UI

func _clear() -> void:
	for c in _body.get_children():
		c.queue_free()
	_slots.clear()
	_grid = null

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _title(text: String) -> Label:
	var t := _label(text, 50, GOLD)
	t.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.07))
	t.add_theme_constant_override("outline_size", 10)
	return t

func _button(text: String, cb: Callable, accent: Color = GOLD) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(360, 64)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	PixelUI.skin_button(b, accent)
	b.pressed.connect(func():
		Sfx.play("carta_pegar")
		cb.call())
	return b

# ---------------------------------------------------------------- lobby

func _show_home() -> void:
	_clear()
	_panel.custom_minimum_size = Vector2(820, 0)
	_body.add_child(_title("VERSUS"))
	_body.add_child(_label("Duelo online contra outro jogador.", 22, CREAM))
	_body.add_child(_profile_box())
	_body.add_child(_button("CRIAR SALA", _show_create))
	_body.add_child(_button("PROCURAR SALAS", _show_browse))
	_body.add_child(_button("ENTRAR POR IP", _show_join, MUTED))
	_body.add_child(_button("VOLTAR", _close, MUTED))
	_status = _label("", 20, MUTED)
	_body.add_child(_status)

# ---------------------------------------------------------------- perfil

# Nome (aparece para o outro e no nome da sala) e a peça (cor + estrela da Dama),
# com as mesmas cores liberadas na campanha (MINHA PEÇA).
func _profile_box() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var nl := _label("SEU NOME", 22, GOLD)
	nl.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(nl)
	var name_edit := LineEdit.new()
	name_edit.max_length = 16
	name_edit.placeholder_text = "Jogador"
	name_edit.text = String(SettingsMenu.versus_name)
	name_edit.custom_minimum_size = Vector2(380, 54)
	name_edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_edit.add_theme_font_size_override("font_size", 26)
	name_edit.text_changed.connect(func(t: String):
		SettingsMenu.versus_name = t.strip_edges()
		SettingsMenu.save_now())
	row.add_child(name_edit)
	box.add_child(_piece_picker())
	return box

var _piece_preview: TextureRect = null
var _king_preview: TextureRect = null
var _color_btns: Array = []
var _star_btns: Array = []

func _piece_picker() -> Control:
	var wrap := HBoxContainer.new()
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_theme_constant_override("separation", 22)
	var prev := HBoxContainer.new()
	prev.add_theme_constant_override("separation", 6)
	_piece_preview = TextureRect.new()
	_king_preview = TextureRect.new()
	for tr in [_piece_preview, _king_preview]:
		tr.custom_minimum_size = Vector2(76, 76)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		prev.add_child(tr)
	wrap.add_child(prev)
	var grids := VBoxContainer.new()
	grids.add_theme_constant_override("separation", 6)
	wrap.add_child(grids)
	var colors := HBoxContainer.new()
	colors.add_theme_constant_override("separation", 4)
	grids.add_child(colors)
	var stars := HBoxContainer.new()
	stars.add_theme_constant_override("separation", 4)
	grids.add_child(stars)
	_color_btns.clear()
	_star_btns.clear()
	for i in range(PieceSkin.SKINS.size()):
		if PieceUnlocks.color_hidden(i):
			continue
		var b := _swatch(PieceSkin.texture(i, false), PieceUnlocks.color_unlocked(i), PieceSkin.name_of(i), PieceUnlocks.color_hint(i))
		var ci: int = i
		b.pressed.connect(func():
			if not PieceUnlocks.color_unlocked(ci):
				Sfx.play("negado")
				return
			PieceSkin.set_player(ci)
			SettingsMenu.save_now()
			Sfx.play("carta_pegar")
			_refresh_picker())
		b.set_meta("idx", i)
		colors.add_child(b)
		_color_btns.append(b)
	for i in range(PieceSkin.STARS.size()):
		var b2 := _swatch(PieceSkin.king_texture(PieceSkin.player_idx, i), PieceUnlocks.star_unlocked(i), String(PieceSkin.STARS[i]["name"]), PieceUnlocks.star_hint(i))
		var si: int = i
		b2.pressed.connect(func():
			if not PieceUnlocks.star_unlocked(si):
				Sfx.play("negado")
				return
			PieceSkin.set_star(si)
			SettingsMenu.save_now()
			Sfx.play("carta_pegar")
			_refresh_picker())
		b2.set_meta("idx", i)
		stars.add_child(b2)
		_star_btns.append(b2)
	_refresh_picker()
	return wrap

func _swatch(tex: Texture2D, unlocked: bool, nm: String, hint: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(44, 44)
	b.icon = tex
	b.expand_icon = true
	b.flat = false
	b.add_theme_stylebox_override("pressed", _sel_box(true))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.tooltip_text = nm if unlocked else "%s (bloqueada: %s)" % [nm, hint]
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.modulate = Color.WHITE if unlocked else Color(0.3, 0.28, 0.34, 0.7)
	return b

func _refresh_picker() -> void:
	if _piece_preview == null or not is_instance_valid(_piece_preview):
		return
	_piece_preview.texture = PieceSkin.texture(PieceSkin.player_idx, false)
	_king_preview.texture = PieceSkin.king_texture(PieceSkin.player_idx, PieceSkin.player_star)
	for b in _color_btns:
		var sel: bool = int(b.get_meta("idx")) == PieceSkin.player_idx
		b.add_theme_stylebox_override("normal", _sel_box(sel))
		b.add_theme_stylebox_override("hover", _sel_box(true, 0.5))
	for b in _star_btns:
		var i: int = int(b.get_meta("idx"))
		b.icon = PieceSkin.king_texture(PieceSkin.player_idx, i)
		b.add_theme_stylebox_override("normal", _sel_box(i == PieceSkin.player_star))
		b.add_theme_stylebox_override("hover", _sel_box(true, 0.5))

func _sel_box(on: bool, alpha: float = 1.0) -> StyleBox:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.2, 0.15, 0.25, 0.6 if on else 0.0)
	sb.border_color = Color(GOLD, alpha if on else 0.0)
	sb.set_border_width_all(3)
	return sb

# ---------------------------------------------------------------- criar sala

func _show_create() -> void:
	_clear()
	_panel.custom_minimum_size = Vector2(1180, 0)
	_body.add_child(_title("NOVA SALA"))
	_setup_box = VBoxContainer.new()
	_setup_box.add_theme_constant_override("separation", 14)
	_body.add_child(_setup_box)
	_refresh_create()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	row.add_child(_button("ABRIR SALA", _on_host))
	row.add_child(_button("VOLTAR", _show_home, MUTED))
	_body.add_child(row)
	_status = _label("", 20, MUTED)
	_body.add_child(_status)

func _refresh_create() -> void:
	if _setup_box == null or not is_instance_valid(_setup_box):
		return
	for c in _setup_box.get_children():
		c.queue_free()
	var modes := HBoxContainer.new()
	modes.alignment = BoxContainer.ALIGNMENT_CENTER
	modes.add_theme_constant_override("separation", 16)
	_setup_box.add_child(modes)
	for m in VersusMatch.MODES:
		modes.add_child(_mode_card(String(m)))
	if VersusMatch.mode == VersusMatch.MODE_RUN:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 40)
		_setup_box.add_child(row)
		var bcol := VBoxContainer.new()
		bcol.add_theme_constant_override("separation", 8)
		row.add_child(bcol)
		bcol.add_child(_section("BIOMAS"))
		var br := _choice_row()
		bcol.add_child(br)
		for n in [2, 3]:
			br.add_child(_biomes_tile(n))
		var tcol := VBoxContainer.new()
		tcol.add_theme_constant_override("separation", 8)
		row.add_child(tcol)
		tcol.add_child(_section("TEMPO"))
		var tr := _choice_row()
		tcol.add_child(tr)
		for mins in RUN_MINUTES_OPTS:
			tr.add_child(_clock_tile(mins))
	else:
		_setup_box.add_child(_section("ARENA"))
		var ar := HBoxContainer.new()
		ar.alignment = BoxContainer.ALIGNMENT_CENTER
		ar.add_theme_constant_override("separation", 8)
		_setup_box.add_child(ar)
		var opts: Array = [VersusMatch.ARENA_RANDOM] + VersusMatch.ARENAS
		for a in opts:
			ar.add_child(_arena_tile(String(a)))

# Título de seção pequeno, com um losango de cada lado.
func _section(t: String) -> Control:
	return _label("◆  " + t + "  ◆", 22, GOLD)

# Texturas guardadas aqui: as que são carregadas só dentro de um draw() somem antes
# de a tela desenhar (ficam brancas).
static var _tex_cache: Dictionary = {}
func _tex(p: String) -> Texture2D:
	if not _tex_cache.has(p):
		_tex_cache[p] = load(p) if ResourceLoader.exists(p) else null
	return _tex_cache[p]

# Placa-base dos botões visuais: dourada quando escolhida.
func _vis_button(sz: Vector2, on: bool, cb: Callable, tip: String = "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = sz
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = tip
	var bg := Color(0.24, 0.17, 0.2, 0.98) if on else Color(0.14, 0.1, 0.17, 0.95)
	b.add_theme_stylebox_override("normal", PixelUI.make_pixel_panel(bg, GOLD if on else Color(0.35, 0.3, 0.42), 8))
	b.add_theme_stylebox_override("hover", PixelUI.make_pixel_panel(bg.lightened(0.08), GOLD, 8))
	b.add_theme_stylebox_override("pressed", PixelUI.make_pixel_panel(bg, GOLD, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func():
		Sfx.play("carta_pegar")
		cb.call())
	return b

func _opp_preview_idx() -> int:
	return 1 if PieceSkin.player_idx == 0 else 0

# MODO: placa com um desenho do que acontece + o nome; a explicação fica no tooltip.
func _mode_card(m: String) -> Control:
	var on: bool = VersusMatch.mode == m
	var b := _vis_button(Vector2(370, 230), on, func():
		VersusMatch.mode = m
		_refresh_create(), String(VersusMatch.MODE_DESC[m]).replace("\n", " "))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(330, 140)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER   # largura fixa: desenho e miniaturas no mesmo referencial
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.modulate = Color.WHITE if on else Color(0.62, 0.58, 0.66)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.draw.connect(_draw_mode_pic.bind(pic, m))
	_add_mode_cards(pic, m)
	v.add_child(pic)
	v.add_child(_label(String(VersusMatch.MODE_NAMES[m]), 28, GOLD if on else CREAM))
	return b

# As Leis e Cartas de verdade (as mesmas do draft), em miniatura, no desenho do modo.
func _add_mode_cards(pic: Control, m: String) -> void:
	var laws: Array = VersusMatch.law_pool_ids()
	var cards: Array = VersusMatch.card_pool_ids()
	var W: float = pic.custom_minimum_size.x
	match m:
		VersusMatch.MODE_CLASSIC:
			var x: float = (W - (68 * 2 + 58 * 2 + 18)) * 0.5
			for i in range(2):
				_mini_law(pic, String(laws[i % laws.size()]), 68.0, Vector2(x, 9))
				x += 74
			for i in range(2):
				_mini_card(pic, String(cards[i % cards.size()]), 58.0, Vector2(x, 2))
				x += 64
		VersusMatch.MODE_DOUBLE:
			_mini_card(pic, String(cards[2 % cards.size()]), 64.0, Vector2(W * 0.5 - 70, 0))
			_mini_card(pic, String(cards[3 % cards.size()]), 64.0, Vector2(W * 0.5 + 6, 0))

func _mini_law(parent: Control, id: String, px: float, at: Vector2) -> void:
	var r := VersusMatch.make_rule(id, true)
	if r == null:
		return
	var vis := RuleCardVisual.new(r, null, true, px / RuleCardVisual.CARD_SIZE)
	vis.position = at
	parent.add_child(vis)
	_mouse_off.call_deferred(vis)

func _mini_card(parent: Control, id: String, w: float, at: Vector2) -> void:
	var c := VersusMatch.make_card(id)
	if c == null:
		return
	var vis := ActionCardVisual.new(c, true, w / ActionCardVisual.CARD_WIDTH)
	vis.position = at
	parent.add_child(vis)
	_mouse_off.call_deferred(vis)

# As miniaturas não pegam o mouse (o clique é da placa do modo).
func _mouse_off(n: Node) -> void:
	if not is_instance_valid(n):
		return
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in n.get_children():
		_mouse_off(ch)

func _draw_mode_pic(c: Control, m: String) -> void:
	var me := PieceSkin.texture(PieceSkin.player_idx, false)
	var op := PieceSkin.texture(_opp_preview_idx(), false)
	var W: float = c.size.x
	var line := Color(CREAM, 0.7)
	match m:
		VersusMatch.MODE_CLASSIC:
			# mesa aberta: 4 Leis + 4 Cartas, você de um lado e o outro do outro
			# a ordem da vez: A B B A A B
			var seq := [me, op, op, me, me, op]
			for i in range(seq.size()):
				c.draw_texture_rect(seq[i], Rect2(W * 0.5 - 93 + i * 32, 108, 26, 26), false)
		VersusMatch.MODE_DOUBLE:
			# duas opções: uma vai pra você, a outra pro adversário
			_pix_arrow(c, Vector2(W * 0.5 - 44, 96), Vector2(W * 0.5 - 92, 112), line)
			_pix_arrow(c, Vector2(W * 0.5 + 44, 96), Vector2(W * 0.5 + 92, 112), line)
			c.draw_texture_rect(me, Rect2(W * 0.5 - 136, 98, 42, 42), false)
			c.draw_texture_rect(op, Rect2(W * 0.5 + 94, 98, 42, 42), false)
		VersusMatch.MODE_RUN:
			# cada um faz o seu caminho e os dois se encontram no fim
			var nodes := [_tex("res://assets/sprites/mapa/nodos/nodo_espadas.png"), _tex("res://assets/sprites/mapa/nodos/nodo_evento.png"), _tex("res://assets/sprites/mapa/nodos/nodo_boss.png")]
			for row in range(2):
				var y: float = 16.0 + row * 72.0
				c.draw_texture_rect(me if row == 0 else op, Rect2(8, y, 40, 40), false)
				for k in range(3):
					var x: float = 66.0 + k * 52.0
					for d in range(3):
						c.draw_rect(Rect2(x - 14 + d * 5, y + 19, 3, 3), line)
					c.draw_texture_rect(nodes[k], Rect2(x, y + 2, 36, 36), false)
			_pix_arrow(c, Vector2(232, 36), Vector2(W - 52, 66), line)
			_pix_arrow(c, Vector2(232, 108), Vector2(W - 52, 78), line)
			c.draw_texture_rect(_tex("res://assets/sprites/mapa/nodos/nodo_boss.png"), Rect2(W - 50, 48, 46, 46), false)

# Seta de pixels (linha em blocos de 3 px + ponta).
func _pix_arrow(c: Control, a: Vector2, b: Vector2, col: Color) -> void:
	var n: int = int(a.distance_to(b) / 6.0)
	for i in range(n):
		var p: Vector2 = a.lerp(b, float(i) / max(n, 1))
		c.draw_rect(Rect2(p.round(), Vector2(3, 3)), col)
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x)
	for k in range(4):
		c.draw_rect(Rect2((b - dir * k * 3 + side * k * 3).round(), Vector2(3, 3)), col)
		c.draw_rect(Rect2((b - dir * k * 3 - side * k * 3).round(), Vector2(3, 3)), col)

# ARENA: a ilha do bioma (a mesma do fundo do menu) com o nome embaixo.
func _arena_tile(a: String) -> Control:
	var on: bool = VersusMatch.arena == a
	var rnd: bool = a == VersusMatch.ARENA_RANDOM
	var nm: String = "ALEATÓRIA" if rnd else String(PieceUnlocks.BIOME_NAMES.get(a, a)).to_upper()
	var b := _vis_button(Vector2(128, 150), on, func():
		VersusMatch.arena = a
		_refresh_create(), nm)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var tr := TextureRect.new()
	tr.texture = _tex("res://assets/sprites/menu/ilhas/ilha_%s_1.png" % ("menu" if rnd else a))
	tr.custom_minimum_size = Vector2(112, 100)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.modulate = Color.WHITE if on else Color(0.55, 0.52, 0.6)
	if rnd:
		tr.modulate = Color(0.35, 0.32, 0.4)
		var q := _label("?", 64, GOLD if on else CREAM)
		q.set_anchors_preset(Control.PRESET_FULL_RECT)
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tr.add_child(q)
	v.add_child(tr)
	v.add_child(_label(nm, 15, GOLD if on else MUTED))
	return b

# BIOMAS da Mini Run: as ilhas em sequência, ligadas por pontinhos.
func _biomes_tile(n: int) -> Control:
	var on: bool = VersusMatch.run_biomes == n
	var biomes: Array = RunManager.BIOME_ORDER.slice(0, n)
	var tip: String = " · ".join(biomes.map(func(x): return PieceUnlocks.BIOME_NAMES.get(x, x)))
	var b := _vis_button(Vector2(300, 150), on, func():
		VersusMatch.run_biomes = n
		VersusMatch.run_minutes = 20 if n == 2 else 30
		_refresh_create(), tip)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 2)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(h)
	for i in range(n):
		if i > 0:
			h.add_child(_label("·· ", 22, GOLD if on else MUTED))
		var tr := TextureRect.new()
		tr.texture = _tex("res://assets/sprites/menu/ilhas/ilha_%s_1.png" % biomes[i])
		tr.custom_minimum_size = Vector2(80 if n == 3 else 100, 90)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.modulate = Color.WHITE if on else Color(0.55, 0.52, 0.6)
		h.add_child(tr)
	v.add_child(_label("%d BIOMAS" % n, 20, GOLD if on else CREAM))
	return b

# TEMPO: um relógio com a fatia do tempo pintada.
func _clock_tile(mins: int) -> Control:
	var on: bool = VersusMatch.run_minutes == mins
	var b := _vis_button(Vector2(104, 150), on, func():
		VersusMatch.run_minutes = mins
		_refresh_create(), "%d minutos" % mins)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var c := Control.new()
	c.custom_minimum_size = Vector2(80, 80)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var ctr := Vector2(40, 40)
		var col: Color = GOLD if on else CREAM
		c.draw_circle(ctr, 34, Color(0.08, 0.06, 0.1), true, -1.0, false)
		var pts := PackedVector2Array([ctr])
		var frac: float = mins / 60.0
		for i in range(33):
			var ang: float = -PI / 2 + TAU * frac * i / 32.0
			pts.append(ctr + Vector2(cos(ang), sin(ang)) * 30)
		c.draw_colored_polygon(pts, Color(col, 0.85))
		c.draw_arc(ctr, 34, 0, TAU, 40, col, 4.0, false)
		for k in range(12):
			var a2: float = TAU * k / 12.0
			c.draw_rect(Rect2((ctr + Vector2(cos(a2), sin(a2)) * 27 - Vector2(1.5, 1.5)).round(), Vector2(3, 3)), Color(0.08, 0.06, 0.1)))
	v.add_child(c)
	v.add_child(_label("%d MIN" % mins, 20, GOLD if on else CREAM))
	return b

# Botão-placa com título grande e descrição: dourado quando escolhido.
func _tile(title: String, desc: String, on: bool, cb: Callable, sz: Vector2, title_size: int = 24) -> Button:
	var b := Button.new()
	b.custom_minimum_size = sz
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var bg := Color(0.24, 0.17, 0.2, 0.98) if on else Color(0.14, 0.1, 0.17, 0.95)
	b.add_theme_stylebox_override("normal", PixelUI.make_pixel_panel(bg, GOLD if on else Color(0.45, 0.4, 0.52), 8))
	b.add_theme_stylebox_override("hover", PixelUI.make_pixel_panel(bg.lightened(0.08), GOLD, 8))
	b.add_theme_stylebox_override("pressed", PixelUI.make_pixel_panel(bg, GOLD, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var t := _label(title, title_size, GOLD if on else CREAM)
	v.add_child(t)
	if desc != "":
		var d := _label(desc, 17, CREAM if on else MUTED)
		d.custom_minimum_size = Vector2(sz.x - 30, 0)
		v.add_child(d)
	b.pressed.connect(func():
		Sfx.play("carta_pegar")
		cb.call())
	return b

func _choice_row() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 12)
	return r

func _choice(text: String, on: bool, cb: Callable, sz: Vector2) -> Button:
	var parts: PackedStringArray = text.split("\n")
	return _tile(parts[0], "\n".join(parts.slice(1)) if parts.size() > 1 else "", on, cb, sz, 22)

func _show_join() -> void:
	_clear()
	_body.add_child(_title("ENTRAR"))
	_body.add_child(_label("Endereço do host (IP ou IP:porta):", 22, CREAM))
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "ex: 192.168.0.12"
	_ip_edit.text = "127.0.0.1"
	_ip_edit.custom_minimum_size = Vector2(420, 56)
	_ip_edit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_ip_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ip_edit.add_theme_font_size_override("font_size", 26)
	_ip_edit.text_submitted.connect(func(_t): _on_join())
	_body.add_child(_ip_edit)
	_body.add_child(_button("CONECTAR", _on_join))
	_body.add_child(_button("VOLTAR", _cancel_to_home, MUTED))
	_status = _label("", 20, MUTED)
	_body.add_child(_status)

func _show_browse() -> void:
	_clear()
	_body.add_child(_title("SALAS"))
	var err := _ns.start_browsing()
	_body.add_child(_label("Salas abertas na sua rede:", 22, CREAM))
	_room_box = VBoxContainer.new()
	_room_box.add_theme_constant_override("separation", 12)
	_room_box.custom_minimum_size = Vector2(560, 220)
	_body.add_child(_room_box)
	_room_sig = "?"
	_status = _label("" if err == OK else "Não deu para procurar salas (porta %d ocupada)." % NetSession.DISCOVERY_PORT, 20, MUTED)
	_body.add_child(_status)
	_body.add_child(_button("VOLTAR", _cancel_to_home, MUTED))
	_refresh_rooms()

func _refresh_rooms() -> void:
	if _room_box == null or not is_instance_valid(_room_box):
		return
	var list: Array = _ns.room_list()
	var sig: String = ",".join(list.map(func(r): return "%s|%s:%d" % [r["name"], r["ip"], r["port"]]))
	if sig == _room_sig:
		return
	_room_sig = sig
	for c in _room_box.get_children():
		c.queue_free()
	if list.is_empty():
		_room_box.add_child(_label("procurando...\n(o outro jogador precisa clicar em CRIAR SALA)", 20, MUTED))
		return
	for r in list:
		var room: Dictionary = r
		var extra: Array = []
		if String(room.get("mode", "")) != "":
			extra.append(String(VersusMatch.MODE_NAMES.get(room["mode"], "")))
		var ar: String = String(room.get("arena", ""))
		if ar != "":
			extra.append("ALEATÓRIA" if ar == VersusMatch.ARENA_RANDOM else String(PieceUnlocks.BIOME_NAMES.get(ar, ar)).to_upper())
		var b := _button("%s\n%s" % [room["name"], "   ·   ".join(extra) if not extra.is_empty() else room["ip"]], func(): _join_room(room))
		b.custom_minimum_size = Vector2(620, 84)
		_room_box.add_child(b)

func _join_room(room: Dictionary) -> void:
	_ns.stop_browsing()
	_room_box = null
	var err := _ns.join(String(room["ip"]), int(room["port"]))
	_clear()
	_body.add_child(_title("ENTRANDO"))
	_status = _label("conectando em %s..." % room["name"] if err == OK else "Falha ao conectar (erro %d)." % err, 22, MUTED)
	_body.add_child(_status)
	_body.add_child(_button("VOLTAR", _cancel_to_home, MUTED))

func _on_host() -> void:
	var err := _ns.host(NetSession.DEFAULT_PORT)
	if err != OK:
		_status.text = "Não deu para abrir a porta %d (erro %d)." % [NetSession.DEFAULT_PORT, err]
		return
	var arena_tag: String = "" if VersusMatch.mode == VersusMatch.MODE_RUN else VersusMatch.arena
	_ns.start_advertising(NetSession.default_room_name(), NetSession.DEFAULT_PORT, {"mode": VersusMatch.mode, "arena": arena_tag})
	_clear()
	_body.add_child(_title("SALA CRIADA"))
	_body.add_child(_label(NetSession.default_room_name(), 30, CREAM))
	_body.add_child(_label(_cfg_summary(), 22, GOLD))
	_body.add_child(_label("Ela aparece em PROCURAR SALAS para quem estiver na mesma rede.", 20, MUTED))
	var ips: Array = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			ips.append(a)
	var ip_text: String = "\n".join(ips) if not ips.is_empty() else "(nenhum IP local encontrado)"
	_body.add_child(_label("Fora da rede (ENTRAR POR IP): " + ip_text.replace("\n", "  ·  "), 18, MUTED))
	_body.add_child(_label("Porta %d (UDP). Pela internet: abra a porta no roteador\nou usem uma rede virtual como Radmin VPN / ZeroTier." % NetSession.DEFAULT_PORT, 18, MUTED))
	_status = _label("esperando o adversário...", 22, MUTED)
	_body.add_child(_status)
	_body.add_child(_button("CANCELAR", _cancel_to_home, MUTED))

func _on_join() -> void:
	var txt: String = _ip_edit.text.strip_edges()
	if txt == "":
		return
	var port: int = NetSession.DEFAULT_PORT
	var addr: String = txt
	if txt.count(":") == 1:
		addr = txt.get_slice(":", 0)
		port = int(txt.get_slice(":", 1))
	var err := _ns.join(addr, port)
	if err != OK:
		_status.text = "Endereço inválido (erro %d)." % err
		return
	_status.text = "conectando em %s:%d..." % [addr, port]

func _cancel_to_home() -> void:
	_ns.stop_browsing()
	_room_box = null
	_ns.close()
	_show_home()

func _close() -> void:
	_ns.stop_browsing()
	_ns.close()
	queue_free()

func _on_disconnected(reason: String) -> void:
	if _phase == "done":
		return
	_pair_busy = false
	_phase = ""
	_show_home()
	_status.text = reason
	_status.add_theme_color_override("font_color", RED)

func _on_connected() -> void:
	_ns.stop_browsing()
	_room_box = null
	Sfx.play("lei")
	_phase = "handshake"
	_got_cfg = _ns.is_host
	_got_profile = false
	if _ns.is_host:
		_ns.send(VersusMatch.cfg_dict())
	_ns.send(VersusMatch.profile_dict())
	_clear()
	_body.add_child(_title("CONECTADO"))
	_status = _label("trocando informações...", 22, MUTED)
	_body.add_child(_status)

func _cfg_summary() -> String:
	var txt: String = String(VersusMatch.MODE_NAMES.get(VersusMatch.mode, ""))
	if VersusMatch.mode == VersusMatch.MODE_RUN:
		txt += "   ·   %d BIOMAS   ·   %d MIN" % [VersusMatch.run_biomes, VersusMatch.run_minutes]
	else:
		txt += "   ·   ARENA: " + ("ALEATÓRIA" if VersusMatch.arena == VersusMatch.ARENA_RANDOM else String(PieceUnlocks.BIOME_NAMES.get(VersusMatch.arena, VersusMatch.arena)).to_upper())
	return txt

func _handshake_msg(msg: Dictionary) -> void:
	match String(msg.get("t", "")):
		"cfg":
			VersusMatch.apply_cfg(msg)
			_got_cfg = true
		"profile":
			VersusMatch.apply_profile(msg)
			_got_profile = true
	if _got_cfg and _got_profile and _phase == "handshake":
		_phase = "intro"
		_show_intro()

# Cartaz "VOCÊ x ELE" com as duas peças, e segue para o modo da sala.
func _show_intro() -> void:
	_clear()
	_panel.custom_minimum_size = Vector2(1000, 0)
	_body.add_child(_title(VersusMatch.MODE_NAMES.get(VersusMatch.mode, "VERSUS")))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	row.add_child(_player_badge(VersusMatch.local_name(), PieceSkin.player_idx, PieceSkin.player_star, CREAM))
	var vs := _label("x", 64, GOLD)
	row.add_child(vs)
	var o_idx: int = VersusMatch.opp_skin if VersusMatch.opp_skin >= 0 and VersusMatch.opp_skin != PieceSkin.player_idx else (0 if PieceSkin.player_idx != 0 else 1)
	var o_star: int = VersusMatch.opp_star if VersusMatch.opp_skin >= 0 and VersusMatch.opp_skin != PieceSkin.player_idx else (0 if o_idx == 0 else 1)
	row.add_child(_player_badge(VersusMatch.opp_name, o_idx, o_star, RED))
	_body.add_child(row)
	_body.add_child(_label(_cfg_summary(), 22, MUTED))
	await get_tree().create_timer(2.2).timeout
	if _phase != "intro" or not _ns.is_online:
		return
	match VersusMatch.mode:
		VersusMatch.MODE_DOUBLE:
			_start_double()
		VersusMatch.MODE_RUN:
			_phase = "done"
			VersusRun.start()
		_:
			_start_draft()

func _player_badge(nm: String, idx: int, star: int, col: Color) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var pieces := HBoxContainer.new()
	pieces.alignment = BoxContainer.ALIGNMENT_CENTER
	for tex in [PieceSkin.texture(idx, false), PieceSkin.king_texture(idx, star)]:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(110, 110)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pieces.add_child(tr)
	v.add_child(pieces)
	v.add_child(_label(nm, 34, col))
	return v

# ---------------------------------------------------------------- draft

func _start_draft() -> void:
	_ns.seed_key("color")
	VersusMatch.host_white = randi() % 2 == 0
	_me_first = not VersusMatch.i_am_white()
	_my_laws.clear()
	_opp_laws.clear()
	_my_cards.clear()
	_opp_cards.clear()
	_begin_phase("laws")

func _begin_phase(phase: String) -> void:
	_phase = phase
	_taken.clear()
	_turn = 0
	var pool: Array = VersusMatch.law_pool_ids() if phase == "laws" else VersusMatch.card_pool_ids()
	_ns.seed_key("table_" + phase)
	pool.shuffle()
	_table = pool.slice(0, mini(pool.size(), LAW_TABLE if phase == "laws" else CARD_TABLE))
	_build_draft_ui()

func _picks_total() -> int:
	return mini(_table.size(), (LAW_PICKS if _phase == "laws" else CARD_PICKS) * 2)

# A B B A A B B A ...
func _is_my_turn() -> bool:
	var a_turn: bool = [true, false, false, true][_turn % 4]
	return a_turn == _me_first

func _build_draft_ui() -> void:
	_clear()
	_panel.custom_minimum_size = Vector2(1500, 0)
	_header = _title("DRAFT · LEIS" if _phase == "laws" else "DRAFT · CARTAS")
	_body.add_child(_header)
	var color_txt: String = "Você joga de BRANCAS (começa o duelo)." if VersusMatch.i_am_white() else "Você joga de PRETAS (escolhe primeiro no draft)."
	_body.add_child(_label(color_txt, 20, MUTED))
	_turn_label = _label("", 30, GOLD)
	_body.add_child(_turn_label)
	_grid = GridContainer.new()
	_grid.columns = 4 if _phase == "laws" else 8
	_grid.add_theme_constant_override("h_separation", 18)
	_grid.add_theme_constant_override("v_separation", 18)
	var gc := CenterContainer.new()
	gc.add_child(_grid)
	_body.add_child(gc)
	for i in range(_table.size()):
		var slot := _make_slot(i)
		_grid.add_child(slot)
		_slots.append(slot)
	_mine_label = _label("", 20, CREAM)
	_opp_label = _label("", 20, RED)
	_body.add_child(_mine_label)
	_body.add_child(_opp_label)
	_refresh_draft()

func _make_slot(i: int) -> Control:
	var id: String = String(_table[i])
	var vis: Control
	var sz: Vector2
	if _phase == "laws":
		var r := VersusMatch.make_rule(id, true)
		sz = Vector2.ONE * RuleCardVisual.CARD_SIZE * LAW_SCALE
		vis = RuleCardVisual.new(r, null, true, LAW_SCALE)
	else:
		var c := VersusMatch.make_card(id)
		sz = Vector2(ActionCardVisual.CARD_WIDTH, ActionCardVisual.CARD_HEIGHT) * CARD_SCALE
		vis = ActionCardVisual.new(c, true, CARD_SCALE)
	var box := Control.new()
	box.custom_minimum_size = sz + Vector2(12, 34)
	vis.position = Vector2(6, 6)
	vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(vis)
	var tag := _label("", 16, CREAM)
	tag.position = Vector2(0, sz.y + 10)
	tag.size = Vector2(sz.x + 12, 22)
	box.add_child(tag)
	var hit := Button.new()
	hit.flat = true
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		hit.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	hit.pressed.connect(func(): _on_slot_clicked(i))
	hit.mouse_entered.connect(func():
		if not _taken.has(i) and _is_my_turn():
			box.modulate = Color(1.15, 1.12, 0.95))
	hit.mouse_exited.connect(func(): _refresh_slot(i))
	box.add_child(hit)
	box.set_meta("tag", tag)
	box.set_meta("vis", vis)
	return box

func _refresh_slot(i: int) -> void:
	if i >= _slots.size():
		return
	var box: Control = _slots[i]
	var tag: Label = box.get_meta("tag")
	match String(_taken.get(i, "")):
		"me":
			box.modulate = Color(1, 1, 1, 1)
			tag.text = "SUA"
			tag.add_theme_color_override("font_color", GOLD)
		"opp":
			box.modulate = Color(0.55, 0.45, 0.5, 0.75)
			tag.text = "DO ADVERSÁRIO"
			tag.add_theme_color_override("font_color", RED)
		_:
			box.modulate = Color(1, 1, 1, 1) if _is_my_turn() else Color(0.85, 0.85, 0.9, 1)
			tag.text = ""

func _names(ids: Array, laws: bool) -> String:
	var out: Array = []
	for id in ids:
		var nm: String = String(id)
		if laws:
			var r: RuleCard = VersusMatch.make_rule(String(id), true)
			if r != null:
				nm = r.name
		else:
			var c: ActionCard = VersusMatch.make_card(String(id))
			if c != null:
				nm = c.name
		out.append(nm)
	return ", ".join(out) if not out.is_empty() else "—"

func _refresh_draft() -> void:
	for i in range(_slots.size()):
		_refresh_slot(i)
	var total := _picks_total()
	var n: int = mini(_turn + 1, total)
	if _is_my_turn():
		_turn_label.text = "SUA VEZ DE ESCOLHER  (%d/%d)" % [n, total]
		_turn_label.add_theme_color_override("font_color", GOLD)
	else:
		_turn_label.text = "O ADVERSÁRIO ESTÁ ESCOLHENDO...  (%d/%d)" % [n, total]
		_turn_label.add_theme_color_override("font_color", MUTED)
	_mine_label.text = "Suas Leis: %s\nSuas Cartas: %s" % [_names(_my_laws, true), _names(_my_cards, false)]
	_opp_label.text = "Leis de %s: %s\nCartas de %s: %s" % [VersusMatch.opp_name, _names(_opp_laws, true), VersusMatch.opp_name, _names(_opp_cards, false)]

func _on_slot_clicked(i: int) -> void:
	if _phase != "laws" and _phase != "cards":
		return
	if _turn >= _picks_total() or not _is_my_turn() or _taken.has(i):
		Sfx.play("negado")
		return
	_ns.send({"t": "pick", "phase": _phase, "i": i})
	_apply_pick(i, true)

func _apply_pick(i: int, mine: bool) -> void:
	if i < 0 or i >= _table.size() or _taken.has(i) or _turn >= _picks_total():
		return
	_taken[i] = "me" if mine else "opp"
	var id: String = String(_table[i])
	if _phase == "laws":
		(_my_laws if mine else _opp_laws).append(id)
	else:
		(_my_cards if mine else _opp_cards).append(id)
	Sfx.play("carta_jogar" if mine else "carta")
	_turn += 1
	if _turn >= _picks_total():
		if _phase == "laws":
			await get_tree().create_timer(0.8).timeout
			_begin_phase("cards")
		else:
			_finish_draft()
		return
	_refresh_draft()

func _process(delta: float) -> void:
	if _room_box != null:
		_browse_t -= delta
		if _browse_t <= 0.0:
			_browse_t = 0.5
			_refresh_rooms()
	if _ns == null or not _ns.is_online:
		return
	if _phase == "handshake":
		while _ns.has_message() and _phase == "handshake":
			_handshake_msg(_ns.pop_message())
		return
	if _phase == "dlaws" or _phase == "dcards":
		_poll_double()
		return
	if _phase != "laws" and _phase != "cards":
		return
	while _ns.has_message():
		var msg: Dictionary = _ns.peek_message()
		if String(msg.get("t", "")) != "pick":
			_ns.pop_message()   # nada mais é esperado no draft
			continue
		var mp: String = String(msg.get("phase", ""))
		if String(msg.get("t", "")) == "profile" or String(msg.get("t", "")) == "cfg":
			_ns.pop_message()
			continue
		if mp == "laws" and _phase == "cards":
			_ns.pop_message()   # sobra de uma fase que já acabou
			continue
		# escolha da próxima fase (ou fora de hora): espera a vez dela na fila
		if mp != _phase or _is_my_turn() or _turn >= _picks_total():
			break
		_ns.pop_message()
		_apply_pick(int(msg.get("i", -1)), false)
		if _phase == "done":
			break

func _finish_draft() -> void:
	_phase = "done"
	if _grid != null:
		_refresh_draft()
	_turn_label.text = "QUE COMECE O DUELO!"
	_turn_label.add_theme_color_override("font_color", GOLD)
	VersusMatch.my_rule_ids = _my_laws.duplicate()
	VersusMatch.opp_rule_ids = _opp_laws.duplicate()
	VersusMatch.my_card_ids = _my_cards.duplicate()
	VersusMatch.opp_card_ids = _opp_cards.duplicate()
	VersusMatch.board_size = Vector2i(8, 8)
	VersusMatch.begin()
	await get_tree().create_timer(1.4).timeout
	SceneTransition.go(VersusMatch.DUEL_SCENE, "fade")

# ---------------------------------------------------------------- Draft Duplo

# Estilo "dois baús": aparece um PAR de opções; quem tem a vez escolhe uma para
# si e a outra vai automaticamente para o adversário. Primeiro 4 pares de Leis,
# depois 6 de Cartas. A vez alterna a cada par (as pretas começam), então cada
# um escolhe 5 vezes e os dois terminam com 4 Leis e 6 Cartas.
# Mensagem: {"t": "dpick", "k": nº do par, "side": 0/1 (a opção que quem escolheu pegou)}

func _start_double() -> void:
	_ns.seed_key("color")
	VersusMatch.host_white = randi() % 2 == 0
	_me_first = not VersusMatch.i_am_white()
	_my_laws.clear()
	_opp_laws.clear()
	_my_cards.clear()
	_opp_cards.clear()
	_pair = 0
	_ns.seed_key("double_laws")
	var laws: Array = VersusMatch.law_pool_ids()
	laws.shuffle()
	_ns.seed_key("double_cards")
	var cards: Array = VersusMatch.card_pool_ids()
	cards.shuffle()
	# mesa inteira já sorteada: pares 0..3 = Leis, 4..9 = Cartas
	_table = laws.slice(0, DOUBLE_LAW_PAIRS * 2) + cards.slice(0, DOUBLE_CARD_PAIRS * 2)
	_begin_pair()

func _pairs_total() -> int:
	return DOUBLE_LAW_PAIRS + DOUBLE_CARD_PAIRS

func _pair_is_law(k: int) -> bool:
	return k < DOUBLE_LAW_PAIRS

func _my_pair_turn() -> bool:
	return (_pair % 2 == 0) == _me_first

func _begin_pair() -> void:
	if _pair >= _pairs_total():
		_finish_draft()
		return
	_phase = "dlaws" if _pair_is_law(_pair) else "dcards"
	_pair_busy = false
	_clear()
	_panel.custom_minimum_size = Vector2(1300, 0)
	var law: bool = _pair_is_law(_pair)
	var idx_in_phase: int = _pair if law else _pair - DOUBLE_LAW_PAIRS
	var n_in_phase: int = DOUBLE_LAW_PAIRS if law else DOUBLE_CARD_PAIRS
	_header = _title("DRAFT DUPLO · %s  %d/%d" % ["LEIS" if law else "CARTAS", idx_in_phase + 1, n_in_phase])
	_body.add_child(_header)
	_turn_label = _label("", 30, GOLD)
	_body.add_child(_turn_label)
	if _my_pair_turn():
		_turn_label.text = "SUA VEZ: escolha uma. A outra vai para %s." % VersusMatch.opp_name
	else:
		_turn_label.text = "%s está escolhendo... a que ele não pegar é sua." % VersusMatch.opp_name
		_turn_label.add_theme_color_override("font_color", MUTED)
	_pair_row = HBoxContainer.new()
	_pair_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_pair_row.add_theme_constant_override("separation", 90)
	_pair_row.custom_minimum_size = Vector2(0, 470 if not law else 350)
	_body.add_child(_pair_row)
	_slots.clear()
	for side in range(2):
		var box := _double_slot(side)
		_pair_row.add_child(box)
		_slots.append(box)
	_mine_label = _label("", 22, CREAM)
	_opp_label = _label("", 22, RED)
	_body.add_child(_mine_label)
	_body.add_child(_opp_label)
	_mine_label.text = "Suas Leis: %s\nSuas Cartas: %s" % [_names(_my_laws, true), _names(_my_cards, false)]
	_opp_label.text = "Leis de %s: %s\nCartas de %s: %s" % [VersusMatch.opp_name, _names(_opp_laws, true), VersusMatch.opp_name, _names(_opp_cards, false)]
	# entrada: as duas opções sobem com um pulinho
	for i in range(_slots.size()):
		var b: Control = _slots[i]
		var vis: Control = b.get_meta("vis")
		vis.modulate.a = 0.0
		vis.position.y += 40
		var tw := create_tween()
		tw.tween_interval(0.08 * i)
		tw.tween_property(vis, "modulate:a", 1.0, 0.22)
		tw.parallel().tween_property(vis, "position:y", vis.position.y - 40, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("carta")

func _double_slot(side: int) -> Control:
	var id: String = String(_table[_pair * 2 + side])
	var law: bool = _pair_is_law(_pair)
	var vis: Control
	var sz: Vector2
	if law:
		var r := VersusMatch.make_rule(id, true)
		sz = Vector2.ONE * RuleCardVisual.CARD_SIZE * DOUBLE_LAW_SCALE
		vis = RuleCardVisual.new(r, null, true, DOUBLE_LAW_SCALE)
	else:
		var c := VersusMatch.make_card(id)
		sz = Vector2(ActionCardVisual.CARD_WIDTH, ActionCardVisual.CARD_HEIGHT) * DOUBLE_CARD_SCALE
		vis = ActionCardVisual.new(c, true, DOUBLE_CARD_SCALE)
	var box := Control.new()
	box.custom_minimum_size = sz + Vector2(20, 48)
	vis.position = Vector2(10, 10)
	vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(vis)
	var tag := _label("", 22, CREAM)
	tag.position = Vector2(0, sz.y + 16)
	tag.size = Vector2(sz.x + 20, 28)
	box.add_child(tag)
	var hit := Button.new()
	hit.flat = true
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _my_pair_turn() else Control.CURSOR_ARROW
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		hit.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	hit.pressed.connect(func(): _on_double_clicked(side))
	hit.mouse_entered.connect(func():
		if _my_pair_turn() and not _pair_busy:
			box.modulate = Color(1.15, 1.12, 0.95)
			tag.text = "FICA COM VOCÊ"
			tag.add_theme_color_override("font_color", GOLD)
			var other: Control = _slots[1 - side]
			var otag: Label = other.get_meta("tag")
			otag.text = "VAI PARA %s" % VersusMatch.opp_name.to_upper()
			otag.add_theme_color_override("font_color", RED))
	hit.mouse_exited.connect(func():
		if not _pair_busy:
			box.modulate = Color.WHITE
			for b in _slots:
				(b.get_meta("tag") as Label).text = "")
	box.add_child(hit)
	box.set_meta("tag", tag)
	box.set_meta("vis", vis)
	return box

func _on_double_clicked(side: int) -> void:
	if _pair_busy or not _my_pair_turn() or (_phase != "dlaws" and _phase != "dcards"):
		if not _my_pair_turn():
			Sfx.play("negado")
		return
	_ns.send({"t": "dpick", "k": _pair, "side": side})
	_apply_double(side, true)

func _poll_double() -> void:
	while _ns.has_message() and not _pair_busy:
		var msg: Dictionary = _ns.peek_message()
		var t: String = String(msg.get("t", ""))
		if t != "dpick":
			_ns.pop_message()   # sobras do handshake
			continue
		var k: int = int(msg.get("k", -1))
		if k < _pair:
			_ns.pop_message()
			continue
		if k > _pair or _my_pair_turn():
			break
		_ns.pop_message()
		_apply_double(int(msg.get("side", 0)), false)

# chooser_is_me: quem escolheu fui eu? `side` é a opção que QUEM ESCOLHEU pegou.
func _apply_double(side: int, chooser_is_me: bool) -> void:
	if _pair_busy:
		return
	_pair_busy = true
	side = clampi(side, 0, 1)
	var a: String = String(_table[_pair * 2 + side])
	var b: String = String(_table[_pair * 2 + 1 - side])
	var mine_id: String = a if chooser_is_me else b
	var opp_id: String = b if chooser_is_me else a
	if _pair_is_law(_pair):
		_my_laws.append(mine_id)
		_opp_laws.append(opp_id)
	else:
		_my_cards.append(mine_id)
		_opp_cards.append(opp_id)
	Sfx.play("carta_jogar")
	# a minha desce (pro meu lado), a dele sobe (pro lado dele)
	var my_side: int = side if chooser_is_me else 1 - side
	for i in range(2):
		var box: Control = _slots[i]
		var vis: Control = box.get_meta("vis")
		var tag: Label = box.get_meta("tag")
		var mine: bool = i == my_side
		tag.text = "SUA" if mine else "DE %s" % VersusMatch.opp_name.to_upper()
		tag.add_theme_color_override("font_color", GOLD if mine else RED)
		box.modulate = Color.WHITE if mine else Color(0.75, 0.6, 0.65)
		var tw := create_tween()
		tw.tween_interval(0.55)
		tw.tween_property(vis, "position:y", vis.position.y + (260.0 if mine else -260.0), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(box, "modulate:a", 0.0, 0.35)
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree() or (_phase != "dlaws" and _phase != "dcards"):
		return
	_pair += 1
	_begin_pair()

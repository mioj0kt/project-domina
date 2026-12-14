extends CanvasLayer
# Menu de configurações (autoload "SettingsMenu"): engrenagem fixa no canto
# superior direito de TODAS as cenas. Abre um painel com modo de tela,
# resolução e "sair para o menu". Salva em user://settings.cfg.
# Pausa o jogo enquanto aberto (a camada roda em PROCESS_MODE_ALWAYS).

const SAVE_PATH: String = "user://settings.cfg"
const MAIN_MENU_PATH: String = "res://scenes/main_menu.tscn"
const GEAR_SIZE: float = 48.0
const GEAR_MARGIN: float = 14.0
const CLOSE_X_SIZE: float = 44.0
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160),
]
const MODE_NAMES: Array[String] = ["JANELA", "JANELA TELA CHEIA", "TELA CHEIA"]

const C_GOLD := Color(0.85, 0.64, 0.25)
const C_CREAM := Color(0.94, 0.9, 0.81)

# 0 = janela, 1 = janela em tela cheia (sem borda), 2 = tela cheia (exclusiva)
var display_mode: int = 0
var resolution: Vector2i = Vector2i(1920, 1080)
# Volumes (0..1) por canal de áudio; ver Sfx.ensure_buses().
var volumes: Dictionary = {"Master": 1.0, "SFX": 1.0, "Music": 0.8}
# Nome que aparece para o outro jogador no VERSUS (e no nome da sala).
var versus_name: String = ""
const VOLUME_LABELS: Dictionary = {"Master": "VOLUME GERAL", "SFX": "EFEITOS SONOROS", "Music": "MÚSICA"}
var _vol_sliders: Dictionary = {}

# ---------------------------------------------------------------------
# Texto legível abaixo de 1080p
# A fonte pixel só lê bem quando cada pixel dela vira ~1,5 px de tela ou mais (como no
# menu principal). Abaixo de 1080p tudo encolhe junto com a tela; então as fontes Domina
# crescem na mesma proporção (até TEXT_MULT_MAX), trocando o unitsPerEm do .ttf em
# memória. Assim TODO texto cresce (Label, Button, draw_string) e o código que mede texto
# (get_string_size, ajuste de título de carta) continua certo. Em 1080p ou mais: 1.0.
# ---------------------------------------------------------------------
const FONT_SERIFA := "res://assets/fonts/domina_serifa.ttf"
const FONT_GROSSA := "res://assets/fonts/domina_serifa_grossa.ttf"
const TEXT_MULT_MAX: float = 1.5    # Serifa fina (interface, falas, HUD)
const CARD_MULT_MAX: float = 1.2    # Serifa Grossa (texto das cartas: espaço fixo)
const TEXT_SHADOW := Color(0.12, 0.086, 0.114, 0.9)   # mesma sombra do menu principal (1f161d)
var _font_orig: Dictionary = {}     # caminho -> bytes originais do .ttf
var _font_mult: Dictionary = {}     # caminho -> multiplicador aplicado
var _unscaled: Dictionary = {}      # caminho -> FontFile sem escala (menu principal)

var _vol_values: Dictionary = {}

var _close_x: Button
var _exit_sep: ColorRect
var _gear_btn: Button
var _backdrop: ColorRect
var _panel: PanelContainer
var _mode_btns: Array[Button] = []
var _res_label: Label
var _res_prev: Button
var _res_next: Button
var _exit_btn: Button
var _exit_armed: bool = false
var _res_list: Array[Vector2i] = []
var _apply_token: int = 0

func _ready() -> void:
	MenuPieceCursor.auto(self)   # peça do jogador acompanhando o mouse pelos botões
	layer = 180
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Sliders pixel art em todo o jogo: mescla no tema do projeto (a janela raiz
	# sozinha não sobrepunha o tema customizado).
	var scroll_theme := PixelUI.make_scroll_theme()
	var project_theme := ThemeDB.get_project_theme()
	if project_theme != null:
		project_theme.merge_with(scroll_theme)
	else:
		get_tree().root.theme = scroll_theme
	Sfx.boot()
	_load_settings()
	_setup_text_shadow()
	_apply_text_scale()
	_build_ui()
	_apply_display()
	get_tree().root.size_changed.connect(_apply_text_scale)

# ---------------------------------------------------------------------
# Persistência + aplicação
# ---------------------------------------------------------------------
func _load_settings() -> void:
	resolution = DisplayServer.window_get_size()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		Loc.set_lang("en")   # primeira vez: inglês
		_sync_mode_from_window()
		_apply_volumes()
		return
	for k in volumes.keys():
		volumes[k] = clampf(float(cfg.get_value("audio", String(k), volumes[k])), 0.0, 1.0)
	_apply_volumes()
	display_mode = clampi(int(cfg.get_value("display", "mode", 0)), 0, 2)
	Juice.screen_fx = true   # tremor/impacto sempre ligados (a opção saiu das configurações)
	var pidx: int = int(cfg.get_value("pieces", "player", 0))
	if PieceUnlocks.color_hidden(pidx):
		pidx = 0   # a cor de "ele" só vale para quem zerou (ex.: progresso apagado)
	PieceSkin.set_player(pidx)
	PieceSkin.set_star(int(cfg.get_value("pieces", "player_star", 0)))
	versus_name = String(cfg.get_value("versus", "name", ""))
	PieceSkin.set_map_face(String(cfg.get_value("pieces", "map_face", "")))
	Loc.set_lang(String(cfg.get_value("display", "lang", "en")))
	var r = cfg.get_value("display", "resolution", resolution)
	if r is Vector2i:
		resolution = r

func _apply_volumes() -> void:
	for k in volumes.keys():
		Sfx.set_bus_volume(String(k), float(volumes[k]))

func _sync_mode_from_window() -> void:
	match DisplayServer.window_get_mode():
		DisplayServer.WINDOW_MODE_FULLSCREEN: display_mode = 1
		DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN: display_mode = 2
		_: display_mode = 0

# Usado pela tela "MINHA PEÇA" do menu para gravar a cor escolhida.
func save_now() -> void:
	_save_settings()

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "mode", display_mode)
	cfg.set_value("display", "resolution", resolution)
	cfg.set_value("display", "lang", Loc.lang)
	cfg.set_value("pieces", "player", PieceSkin.player_idx)
	cfg.set_value("pieces", "player_star", PieceSkin.player_star)
	cfg.set_value("pieces", "map_face", PieceSkin.map_face)
	cfg.set_value("versus", "name", versus_name)
	for k in volumes.keys():
		cfg.set_value("audio", String(k), volumes[k])
	cfg.save(SAVE_PATH)

func _apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	# O modo precisa "assentar" antes de mexer no tamanho: espera um frame
	# entre as duas etapas (trocar de tela cheia para janela é assíncrono).
	var token := _apply_token + 1
	_apply_token = token
	# A janela não estica arrastando a borda (nem maximiza): o tamanho vem só
	# da resolução escolhida nas configurações.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_RESIZE_DISABLED, true)
	match display_mode:
		0:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			await get_tree().process_frame
			await get_tree().process_frame
			if token != _apply_token:
				return
			DisplayServer.window_set_size(resolution)
			var screen := DisplayServer.window_get_current_screen()
			var origin := DisplayServer.screen_get_position(screen)
			var ssize := DisplayServer.screen_get_size(screen)
			@warning_ignore("integer_division")
			DisplayServer.window_set_position(origin + (ssize - resolution) / 2)
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			# Em tela cheia exclusiva a resolução vale como o "modo de vídeo".
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			await get_tree().process_frame
			await get_tree().process_frame
			if token != _apply_token:
				return
			DisplayServer.window_set_size(resolution)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

var _lang_drop: Button
var _lang_caret: Control
var _lang_list: PanelContainer

const LANG_ROW_H: float = 58.0

func _on_lang_pressed(l: String) -> void:
	_close_lang_list()
	if l != Loc.lang:
		Loc.set_lang(l)
		_save_settings()
	_refresh_lang_btns()
	Sfx.play("clique")

func _refresh_lang_btns() -> void:
	if _lang_drop == null:
		return
	_lang_drop.text = "   " + String(Loc.LANG_NAMES.get(Loc.lang, Loc.lang))
	if _lang_caret != null:
		_lang_caret.queue_redraw()

func _draw_lang_caret(c: Control) -> void:
	# Triângulo em "degraus" de pixel (sem contorno), 7 px de altura em escala 4.
	var open := _lang_list != null and _lang_list.visible
	var px := 4.0
	var col := C_CREAM
	for row in range(4):
		var w := (7 - row * 2) * px
		var y := (row if not open else 3 - row) * px + 2.0
		c.draw_rect(Rect2((c.size.x - w) * 0.5, y, w, px), col)

func _toggle_lang_list() -> void:
	if _lang_list != null and _lang_list.visible:
		_close_lang_list()
	else:
		_open_lang_list()
	Sfx.play("clique")

func _open_lang_list() -> void:
	if _lang_list == null:
		_lang_list = PanelContainer.new()
		_lang_list.add_theme_stylebox_override("panel", PixelUI.make_pixel_panel(Color(0.11, 0.08, 0.13, 0.99), Color(0.49, 0.39, 0.54), 3))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		_lang_list.add_child(vb)
		for l in Loc.LANGS:
			var ob := Button.new()
			ob.name = String(l)
			ob.text = "   " + String(Loc.LANG_NAMES[l])
			ob.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			ob.alignment = HORIZONTAL_ALIGNMENT_LEFT
			ob.custom_minimum_size = Vector2(0, LANG_ROW_H)
			ob.add_theme_font_size_override("font_size", 24)
			ob.focus_mode = Control.FOCUS_NONE
			ob.pressed.connect(_on_lang_pressed.bind(String(l)))
			vb.add_child(ob)
		_backdrop.add_child(_lang_list)   # por cima do painel, fora dos containers
	for ob in _lang_list.get_child(0).get_children():
		var on: bool = String(ob.name) == Loc.lang
		_color_button(ob, C_GREEN if on else Color.WHITE, on)
	var r := _lang_drop.get_global_rect()
	_lang_list.position = Vector2(r.position.x, r.end.y + 6.0)
	_lang_list.size = Vector2(r.size.x, 0)
	_lang_list.custom_minimum_size = Vector2(r.size.x, 0)
	_lang_list.visible = true
	_lang_caret.queue_redraw()

func _close_lang_list() -> void:
	if _lang_list != null and _lang_list.visible:
		_lang_list.visible = false
		_lang_caret.queue_redraw()

var _last_win := Vector2i.ZERO
func _process(_dt: float) -> void:
	# No Godot 4.8 o size_changed da janela raiz nem sempre dispara ao trocar a
	# resolução: confere o tamanho a cada quadro (barato) e reaplica a escala do texto.
	var w := _win_size()
	if w != _last_win:
		_last_win = w
		_apply_text_scale()

func _win_size() -> Vector2i:
	var w := DisplayServer.window_get_size()   # tamanho real da janela (o root.size pode atrasar)
	if w.x <= 0 or w.y <= 0:
		w = Vector2i(get_tree().root.size)
	return w

func _screen_scale() -> float:
	var ws := Vector2(_win_size())
	return minf(ws.x / 1920.0, ws.y / 1080.0)

# Multiplicador de tamanho atual da fonte (1.0 em 1080p+). Quem calcula altura de
# letra "na mão" (7 px de maiúscula num em de 16) multiplica por isto.
func font_mult(f: Font) -> float:
	if f == null:
		return 1.0
	return float(_font_mult.get(f.resource_path, 1.0))

# Cópia da fonte que NÃO cresce (o menu principal já usa letra grande).
func unscaled_font(path: String) -> Font:
	if _unscaled.has(path):
		return _unscaled[path]
	var src := load(path) as FontFile
	if src == null:
		return null
	var f := FontFile.new()
	f.data = _font_orig.get(path, src.data)
	f.antialiasing = src.antialiasing
	f.hinting = src.hinting
	f.subpixel_positioning = src.subpixel_positioning
	f.generate_mipmaps = src.generate_mipmaps
	f.fallbacks = src.fallbacks
	_unscaled[path] = f
	return f

func _apply_text_scale() -> void:
	var inv := 1.0 / maxf(_screen_scale(), 0.01)
	var changed := false
	for path in [FONT_SERIFA, FONT_GROSSA]:
		var cap: float = TEXT_MULT_MAX if path == FONT_SERIFA else CARD_MULT_MAX
		var m: float = clampf(inv, 1.0, cap)
		m = snappedf(m, 0.05)
		if is_equal_approx(float(_font_mult.get(path, 1.0)), m) and _font_orig.has(path):
			continue
		var f := load(path) as FontFile
		if f == null:
			continue
		if not _font_orig.has(path):
			var raw: PackedByteArray = f.data
			if not _is_ttf(raw) and FileAccess.file_exists(path):
				raw = FileAccess.get_file_as_bytes(path)   # dado importado veio vazio/comprimido: lê o .ttf
			if not _is_ttf(raw):
				print("[texto] não consegui ler o .ttf de ", path, " (", raw.size(), " bytes) - escala desligada")
				continue
			_font_orig[path] = raw
			unscaled_font(path)   # guarda a cópia sem escala antes de mexer
		var patched := _patch_units_per_em(_font_orig[path], roundi(1024.0 / m))
		var tag := "%s_%d" % [path.get_file().get_basename(), roundi(m * 100.0)]
		_swap_font_data(f, patched, tag)
		# Godot 4.5+: a fonte padrão do tema (gui/theme/custom_font) é carregada como outra
		# instância do mesmo .ttf; ela também precisa da troca.
		var fb := ThemeDB.fallback_font as FontFile
		if fb != null and fb != f and fb.resource_path == path:
			_swap_font_data(fb, patched, tag)
		_font_mult[path] = m
		changed = true
		print("[texto] ", path.get_file(), " x", m, " (janela ", _win_size(), ")")
	if changed and is_inside_tree():
		# Labels/botões já montados re-medem o texto; desenhos feitos em código redesenham.
		get_tree().root.propagate_notification(Control.NOTIFICATION_THEME_CHANGED)
		_redraw_all(get_tree().root)

func _redraw_all(n: Node) -> void:
	if n is CanvasItem:
		(n as CanvasItem).queue_redraw()
	for c in n.get_children():
		_redraw_all(c)

# Troca os bytes da fonte já carregada (o mesmo objeto que o tema e os preload usam).
# No Godot 4.5+ atribuir FontFile.data não refaz a face da fonte já importada; o
# load_dynamic_font (a partir de um arquivo em user://) refaz. Ele zera as opções de
# importação, então elas são guardadas e devolvidas.
const _FONT_PROPS := ["antialiasing", "hinting", "subpixel_positioning", "generate_mipmaps", "multichannel_signed_distance_field",
		"allow_system_fallback", "force_autohinter", "keep_rounding_remainders", "fallbacks", "oversampling", "disable_embedded_bitmaps"]
func _swap_font_data(f: FontFile, bytes: PackedByteArray, tag: String) -> void:
	var keep := {}
	for p in _FONT_PROPS:
		if p in f:
			keep[p] = f.get(p)
	DirAccess.make_dir_recursive_absolute("user://font_cache")
	var tmp := "user://font_cache/%s.ttf" % tag
	var fa := FileAccess.open(tmp, FileAccess.WRITE)
	if fa != null:
		fa.store_buffer(bytes)
		fa.close()
		if f.load_dynamic_font(tmp) != OK:
			f.data = bytes
	else:
		f.data = bytes
	for p in keep:
		f.set(p, keep[p])

static func _is_ttf(b: PackedByteArray) -> bool:
	if b.size() < 12:
		return false
	return (b[0] == 0 and b[1] == 1 and b[2] == 0 and b[3] == 0) or (b[0] == 0x74 and b[1] == 0x72 and b[2] == 0x75 and b[3] == 0x65)

# Troca o unitsPerEm da tabela 'head' do .ttf: letra (e métricas) maiores no mesmo tamanho.
static func _patch_units_per_em(src: PackedByteArray, upm: int) -> PackedByteArray:
	var b := src.duplicate()
	if b.size() < 12:
		return b
	var n: int = (b[4] << 8) | b[5]
	for i in range(n):
		var r := 12 + i * 16
		if r + 16 > b.size():
			break
		if b[r] == 0x68 and b[r + 1] == 0x65 and b[r + 2] == 0x61 and b[r + 3] == 0x64:   # "head"
			var off: int = (b[r + 8] << 24) | (b[r + 9] << 16) | (b[r + 10] << 8) | b[r + 11]
			b[off + 18] = (upm >> 8) & 0xff
			b[off + 19] = upm & 0xff
			break
	return b

# Sombra de 1 px embaixo do texto (a mesma do menu principal): separa a letra do fundo.
func _setup_text_shadow() -> void:
	var th := ThemeDB.get_project_theme()
	if th == null:
		return
	for t in ["Label", "RichTextLabel"]:
		th.set_color("font_shadow_color", t, TEXT_SHADOW)
		th.set_constant("shadow_offset_x", t, 0)
		th.set_constant("shadow_offset_y", t, 2)
		th.set_constant("shadow_outline_size", t, 0)

func _available_resolutions() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var screen_size := DisplayServer.screen_get_size()
	for r in RESOLUTIONS:
		if r.x <= screen_size.x and r.y <= screen_size.y:
			out.append(r)
	if not out.has(resolution):
		out.append(resolution)
		out.sort_custom(func(a, b): return a.x < b.x)
	return out

# ---------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------
# A abertura (SplashView) esconde a engrenagem enquanto toca a logo.
func set_gear_visible(v: bool) -> void:
	if _gear_btn != null:
		_gear_btn.visible = v

func _build_ui() -> void:
	_gear_btn = Button.new()
	_gear_btn.custom_minimum_size = Vector2(GEAR_SIZE, GEAR_SIZE)
	_gear_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_gear_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_gear_btn.offset_right = -GEAR_MARGIN
	_gear_btn.offset_top = GEAR_MARGIN
	_gear_btn.offset_left = -GEAR_MARGIN - GEAR_SIZE
	_gear_btn.offset_bottom = GEAR_MARGIN + GEAR_SIZE
	_gear_btn.focus_mode = Control.FOCUS_NONE
	_gear_btn.tooltip_text = "Configurações"
	_gear_btn.add_theme_stylebox_override("normal", PixelUI.make_pixel_panel(Color(0.14, 0.1, 0.17, 0.95), Color(0.49, 0.39, 0.54), 4))
	_gear_btn.add_theme_stylebox_override("hover", PixelUI.make_pixel_panel(Color(0.23, 0.17, 0.25, 0.97), C_GOLD, 4))
	_gear_btn.add_theme_stylebox_override("pressed", PixelUI.make_pixel_panel(Color(0.09, 0.06, 0.11, 0.97), C_GOLD, 4))
	_gear_btn.pressed.connect(toggle)
	add_child(_gear_btn)
	# Ícone do kit do HUD (16x16, ampliado 2x sem filtro).
	var icon := PixelUI.make_hud_icon("icone_configuracoes", 32.0)
	icon.set_anchors_preset(Control.PRESET_CENTER)
	icon.grow_horizontal = Control.GROW_DIRECTION_BOTH
	icon.grow_vertical = Control.GROW_DIRECTION_BOTH
	icon.offset_left = -16.0
	icon.offset_right = 16.0
	icon.offset_top = -18.0
	icon.offset_bottom = 14.0
	_gear_btn.add_child(icon)

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.05, 0.03, 0.07, 0.72)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.add_child(center)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", PixelUI.make_tooltip_panel(3, 18))   # mesmo fundo dos tooltips (tooltip_fundo.png)
	center.add_child(_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 28)
	v.custom_minimum_size = Vector2(900, 0)
	_panel.add_child(v)

	var title := Label.new()
	title.text = "CONFIGURAÇÕES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", BW_WHITE)
	v.add_child(title)

	v.add_child(_section_label("IDIOMA"))
	var lang_row := HBoxContainer.new()
	v.add_child(lang_row)
	_lang_drop = Button.new()
	_lang_drop.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # o nome do idioma fica sempre na própria língua
	_lang_drop.custom_minimum_size = Vector2(430, 64)
	_lang_drop.add_theme_font_size_override("font_size", 26)
	_lang_drop.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_lang_drop.focus_mode = Control.FOCUS_NONE
	_lang_drop.pressed.connect(_toggle_lang_list)
	_color_button(_lang_drop, Color.WHITE)
	lang_row.add_child(_lang_drop)
	var caret := Control.new()   # setinha pixelada (aponta p/ baixo; p/ cima com a lista aberta)
	caret.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caret.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	caret.offset_left = -52.0
	caret.offset_right = -24.0
	caret.offset_top = -10.0
	caret.offset_bottom = 10.0
	caret.draw.connect(_draw_lang_caret.bind(caret))
	_lang_drop.add_child(caret)
	_lang_caret = caret

	v.add_child(_section_label("MODO DE TELA"))
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 14)
	v.add_child(mode_row)
	for i in range(MODE_NAMES.size()):
		var b := Button.new()
		b.text = MODE_NAMES[i]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 26)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_on_mode_pressed.bind(i))
		mode_row.add_child(b)
		_mode_btns.append(b)

	v.add_child(_section_label("RESOLUÇÃO"))
	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 14)
	v.add_child(res_row)
	_res_prev = _small_button("<")
	_res_prev.pressed.connect(_on_res_step.bind(-1))
	res_row.add_child(_res_prev)
	_res_label = Label.new()
	_res_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_res_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_res_label.add_theme_font_size_override("font_size", 36)
	_res_label.add_theme_color_override("font_color", BW_WHITE)
	res_row.add_child(_res_label)
	_res_next = _small_button(">")
	_res_next.pressed.connect(_on_res_step.bind(1))
	res_row.add_child(_res_next)

	v.add_child(_section_label("ÁUDIO"))
	for k in ["Master", "SFX", "Music"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		v.add_child(row)
		var name_l := Label.new()
		name_l.text = String(VOLUME_LABELS[k])
		name_l.custom_minimum_size = Vector2(300, 0)
		name_l.add_theme_font_size_override("font_size", 26)
		name_l.add_theme_color_override("font_color", BW_WHITE)
		row.add_child(name_l)
		var sl := PixelSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = float(volumes[k])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sl.focus_mode = Control.FOCUS_NONE
		row.add_child(sl)
		var val_l := Label.new()
		val_l.custom_minimum_size = Vector2(96, 0)
		val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_l.add_theme_font_size_override("font_size", 26)
		val_l.add_theme_color_override("font_color", BW_WHITE)
		val_l.text = "%d%%" % roundi(float(volumes[k]) * 100.0)
		row.add_child(val_l)
		_vol_sliders[k] = sl
		_vol_values[k] = val_l
		sl.value_changed.connect(_on_volume_changed.bind(k))
		# Solta o slider de efeitos = toca um som de exemplo.
		if k == "SFX":
			sl.drag_ended.connect(func(_c): Sfx.play("mover"))

	var hint := Label.new()
	hint.name = "Hint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 21)
	hint.add_theme_color_override("font_color", BW_GRAY)
	v.add_child(hint)

	_exit_sep = ColorRect.new()
	var sep := _exit_sep
	sep.color = Color(BW_WHITE, 0.35)
	sep.custom_minimum_size = Vector2(0, 2)
	v.add_child(sep)

	_exit_btn = Button.new()
	_exit_btn.custom_minimum_size = Vector2(0, 76)
	_exit_btn.add_theme_font_size_override("font_size", 30)
	_exit_btn.focus_mode = Control.FOCUS_NONE
	_color_button(_exit_btn, C_RED)
	_exit_btn.pressed.connect(_on_exit_pressed)
	v.add_child(_exit_btn)

	# Fechar: "X" no canto superior direito da janela (posicionado depois do layout).
	_close_x = Button.new()
	_close_x.custom_minimum_size = Vector2(CLOSE_X_SIZE, CLOSE_X_SIZE)
	_close_x.size = Vector2(CLOSE_X_SIZE, CLOSE_X_SIZE)
	_close_x.focus_mode = Control.FOCUS_NONE
	_close_x.tooltip_text = "Fechar"
	PixelUI.skin_button(_close_x, C_RED, "", "icone_fechar")
	_close_x.pressed.connect(close)
	_backdrop.add_child(_close_x)
	_panel.item_rect_changed.connect(func(): call_deferred("_place_close_x"))
	_backdrop.visibility_changed.connect(_on_backdrop_visibility)

func _on_backdrop_visibility() -> void:
	if not _backdrop.visible:
		return
	# Espera o layout assentar (o painel só ganha tamanho depois de aparecer).
	await get_tree().process_frame
	await get_tree().process_frame
	_place_close_x()

func _place_close_x() -> void:
	if _close_x == null or _panel == null:
		return
	var r := _panel.get_global_rect()
	var xs: Vector2 = _close_x.get_combined_minimum_size().max(_close_x.size)   # o skin pode ser maior que CLOSE_X_SIZE
	_close_x.position = Vector2(r.end.x - xs.x - 20.0, r.position.y + 20.0) - _backdrop.global_position

# --- Visual preto e branco da janela de configurações ---
# Paleta tirada do ícone de X (icone_fechar.png): quase-preto e creme.
const BW_BLACK := Color8(20, 14, 20)
const BW_WHITE := Color8(247, 241, 226)
const BW_GRAY := Color8(207, 194, 160)
const BW_DIM := Color8(74, 58, 70)

func _bw_box(bg: Color, border: Color, border_w: int = 3, margin: int = 10) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(border_w)
	st.set_content_margin_all(margin)
	return st

# Botões: o mesmo skin (PixelUI.skin_button) do menu inicial, tingido pela cor.
func _color_button(b: Button, accent: Color, _on: bool = false) -> void:
	PixelUI.skin_button(b, accent)

const C_GREEN := Color(0.35, 0.8, 0.45)
const C_RED := Color(0.9, 0.32, 0.36)

func _section_label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 23)
	l.add_theme_color_override("font_color", BW_GRAY)
	return l

func _small_button(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(88, 72)
	b.add_theme_font_size_override("font_size", 34)
	b.focus_mode = Control.FOCUS_NONE
	_color_button(b, C_GOLD)
	return b

func _refresh() -> void:
	_refresh_lang_btns()
	for i in range(_mode_btns.size()):
		var on := i == display_mode
		_mode_btns[i].button_pressed = on
		_color_button(_mode_btns[i], C_GREEN if on else Color.WHITE, on)
	_res_list = _available_resolutions()
	_res_label.text = "%d x %d" % [resolution.x, resolution.y]
	var idx := _res_list.find(resolution)
	var can_res := display_mode != 1  # janela sem borda usa a resolução da tela
	_res_prev.disabled = not can_res or idx <= 0
	_res_next.disabled = not can_res or idx >= _res_list.size() - 1
	_res_label.modulate = Color.WHITE if can_res else Color(1, 1, 1, 0.4)
	var hint: Label = _panel.find_child("Hint", true, false)
	hint.text = "Janela tela cheia usa a resolução do monitor." if display_mode == 1 else ""
	var in_menu := _in_main_menu()
	_exit_btn.visible = not in_menu
	_exit_sep.visible = not in_menu   # separador só existe para o botão de sair
	_exit_armed = false
	var tut: bool = TutorialManager != null and TutorialManager.is_active
	_exit_btn.text = "SAIR PARA O MENU" if tut else "SALVAR E SAIR"
	_exit_btn.tooltip_text = "" if tut else "A run fica salva. No menu, use CONTINUAR para voltar.\nSe sair no meio de um duelo, ele recomeça do zero."

func _in_main_menu() -> bool:
	var s := get_tree().current_scene
	return s != null and s.scene_file_path == MAIN_MENU_PATH

# ---------------------------------------------------------------------
# Ações
# ---------------------------------------------------------------------
# ESC abre/fecha as configurações (telas que usam ESC para fechar algo
# marcam o evento como tratado antes, então não chega aqui).
func _input(event: InputEvent) -> void:
	# Lista de idiomas aberta: clique fora fecha (sem consumir o clique); ESC fecha só a lista.
	if _lang_list == null or not _lang_list.visible:
		return
	if event is InputEventMouseButton and event.pressed:
		var p: Vector2 = event.position
		if not _lang_list.get_global_rect().has_point(p) and not _lang_drop.get_global_rect().has_point(p):
			_close_lang_list()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_close_lang_list()
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		toggle()
		get_viewport().set_input_as_handled()

func toggle() -> void:
	if _backdrop.visible:
		close()
	else:
		open()

func open() -> void:
	_refresh()
	_backdrop.visible = true
	get_tree().paused = true

func close() -> void:
	_close_lang_list()
	_backdrop.visible = false
	get_tree().paused = false

func _on_volume_changed(val: float, k: String) -> void:
	volumes[k] = val
	Sfx.set_bus_volume(k, val)
	(_vol_values[k] as Label).text = "%d%%" % roundi(val * 100.0)
	_save_settings()

func _on_mode_pressed(i: int) -> void:
	display_mode = i
	_apply_display()
	_save_settings()
	_refresh()

func _on_res_step(dir: int) -> void:
	var idx := _res_list.find(resolution)
	idx = clampi(idx + dir, 0, _res_list.size() - 1)
	resolution = _res_list[idx]
	_apply_display()
	_save_settings()
	_refresh()

func _on_exit_pressed() -> void:
	# Mini Run do VERSUS: sair = desistir da partida (a campanha não é tocada).
	if VersusRun.active:
		close()
		VersusRun.abort("Você saiu da partida.")
		return
	# Run normal: a run fica salva (RunSave), então sai direto, sem confirmação.
	if not (TutorialManager != null and TutorialManager.is_active):
		close()
		get_tree().call_deferred("change_scene_to_file", MAIN_MENU_PATH)
		return
	# Tutorial: dois cliques (o primeiro pede confirmação).
	if not _exit_armed:
		_exit_armed = true
		_exit_btn.text = "CONFIRMAR SAÍDA?"
		return
	close()
	if TutorialManager != null and TutorialManager.is_active:
		TutorialManager.end_tutorial()
	else:
		MetaProgress.settle_run(false, false)  # abandonar a run também paga o que ela rendeu
	get_tree().call_deferred("change_scene_to_file", MAIN_MENU_PATH)

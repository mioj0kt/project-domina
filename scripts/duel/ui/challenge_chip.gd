extends PanelContainer

# Plaquinha do desafio do Duelo Forte, no mesmo desenho do contador da Morte Súbita
# (SuddenDeathView._draw_counter): fundo escuro, borda dupla, cantos em pixel, caixa
# quadrada à esquerda e barrinhas embaixo.
#
# Fica no TOPO DA COLUNA DO INIMIGO (EnemyHudBar.side_container), espelhando o contador
# da Morte Súbita, que fica no topo da coluna do jogador: os dois nunca se sobrepõem.
# Dentro da coluna ela empurra o título "LEIS INIMIGAS" para cima, então também não
# cobre o quadro de Leis em nenhuma resolução ou escala de texto.
#
#   ┌────┐ DESAFIO: MÃOS LIMPAS
#   │ ◎  │ Vença sem jogar Cartas.
#   └────┘ ▮▮▮▮▯▯▯  Nenhuma Carta jogada
#
# Cor: dourado pendente, verde cumprido, vermelho falhou.

const C_GOLD := Color(1.0, 0.74, 0.3)
const C_OK := Color(0.5, 0.9, 0.45)
const C_FAIL := Color(1.0, 0.33, 0.35)
const C_TEXT := Color(0.94, 0.9, 0.81)
const C_DIM := Color(0.75, 0.68, 0.8)
const BOX: float = 84.0
const RIGHT_GAP: float = 44.0   # não encosta na engrenagem do canto superior direito

var challenge: DuelChallenge
var _box: Control
var _title: Label
var _rule: Label
var _progress: Label
var _bar: Control
var _state: int = -1
var _time: float = 0.0
var _flash: float = 0.0

func setup(ch: DuelChallenge, board_size: Vector2i) -> void:
	challenge = ch
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(HUDBar.PANEL_W - RIGHT_GAP, 100)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = 8
	sb.content_margin_top = 8
	sb.content_margin_right = 12
	sb.content_margin_bottom = 8
	add_theme_stylebox_override("panel", sb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)

	_box = Control.new()
	_box.custom_minimum_size = Vector2(BOX, BOX)
	_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.draw.connect(_draw_box)
	row.add_child(_box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	_title = _label(v, DuelChallenge.title(ch.id).to_upper(), 30, C_GOLD, 6)
	_rule = _label(v, DuelChallenge.describe(ch.id, board_size), 22, C_TEXT, 0)
	_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var prog := HBoxContainer.new()
	prog.add_theme_constant_override("separation", 10)
	prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(prog)
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.draw.connect(_draw_bar)
	prog.add_child(_bar)
	_progress = _label(prog, "", 22, C_DIM, 0)

	ch.changed.connect(_refresh)
	set_process(true)
	_refresh()

func _label(parent: Control, t: String, fs: int, col: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.0, 0.02))
		l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _accent() -> Color:
	match _state:
		DuelChallenge.State.OK: return C_OK
		DuelChallenge.State.FAILED: return C_FAIL
	return C_GOLD

func _refresh() -> void:
	if challenge == null:
		return
	var st: int = challenge.state()
	var changed_state: bool = st != _state and _state != -1
	_state = st
	var acc := _accent()
	_title.add_theme_color_override("font_color", acc)
	_progress.text = challenge.progress_text()
	_progress.add_theme_color_override("font_color", C_DIM if st == DuelChallenge.State.PENDING else acc)
	var pr: Array = challenge.progress_counts()
	_bar.visible = not pr.is_empty()
	if _bar.visible:
		_bar.custom_minimum_size = Vector2(minf(150.0, int(pr[1]) * 20.0 - 4.0), 14)
	if changed_state and st != DuelChallenge.State.PENDING:
		_flash = 1.0
		Sfx.play("clique")
	queue_redraw(); _box.queue_redraw(); _bar.queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	# Com texto grande (janela < 1080p) a plaquinha cresce e a coluna do inimigo, centrada,
	# poderia subir além do topo da tela: desce a coluna o que faltar.
	var col := get_parent() as Control
	if col != null and is_visible_in_tree() and global_position.y < 8.0:
		col.offset_top += 8.0 - global_position.y
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 1.6)
	queue_redraw()

# Moldura: o mesmo desenho do contador da Morte Súbita, na cor do estado.
func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var acc := _accent()
	var pulse: float = 0.5 + 0.5 * sin(_time * 3.0)
	var bg := Color(0.06, 0.04, 0.08, 0.96).lerp(acc.darkened(0.75), 0.35 + 0.4 * _flash)
	draw_rect(Rect2(rect.position + Vector2(3, 4), rect.size), Color(0, 0, 0, 0.45))
	draw_rect(rect, bg)
	draw_rect(rect, acc.darkened(0.25 + 0.2 * (1.0 - pulse)), false, 3.0)
	draw_rect(rect.grow(-6.0), acc.darkened(0.55), false, 1.0)
	PixelRenderer.draw_pixel_corners(self, rect, acc.lightened(0.25), 10.0, 3.0)

# Caixa quadrada da esquerda com o ícone em pixel (escala 6): alvo, visto ou X.
func _draw_box() -> void:
	var acc := _accent()
	var r := Rect2(Vector2.ZERO, _box.size)
	_box.draw_rect(r, Color(0, 0, 0, 0.45))
	_box.draw_rect(r, acc.darkened(0.3), false, 2.0)
	var glyph: Array
	match _state:
		DuelChallenge.State.OK:
			glyph = ["........", ".......#", "......##", "#....##.", "##..##..", ".####...", "..##....", "........"]
		DuelChallenge.State.FAILED:
			glyph = ["........", "##....##", ".##..##.", "..####..", "..####..", ".##..##.", "##....##", "........"]
		_:
			glyph = ["..####..", ".#....#.", "#..##..#", "#.#..#.#", "#.#..#.#", "#..##..#", ".#....#.", "..####.."]
	var px := 7.0
	var o := ((r.size - Vector2(8, 8) * px) * 0.5).floor()
	for y in glyph.size():
		var line: String = glyph[y]
		for x in line.length():
			if line[x] == "#":
				_box.draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), acc)
				_box.draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, 2)), acc.lightened(0.35))

# Barrinhas (Relâmpago, Coroação, Arsenal), no estilo das da Morte Súbita.
func _draw_bar() -> void:
	var pr: Array = challenge.progress_counts() if challenge != null else []
	if pr.is_empty():
		return
	var cur: int = int(pr[0])
	var mx: int = maxi(1, int(pr[1]))
	var acc := _accent()
	var gap: float = 4.0
	var pw: float = minf(16.0, (_bar.size.x - gap * float(mx - 1)) / float(mx))
	for i in mx:
		var r := Rect2(float(i) * (pw + gap), 0.0, pw, 14.0)
		if i < cur:
			_bar.draw_rect(r, acc)
			_bar.draw_rect(Rect2(r.position, Vector2(r.size.x, 4.0)), acc.lightened(0.35))
		else:
			_bar.draw_rect(r, Color(0.2, 0.12, 0.16, 0.8))
		_bar.draw_rect(r, Color(0.04, 0.0, 0.02), false, 1.0)

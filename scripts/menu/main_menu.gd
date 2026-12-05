class_name MainMenu
extends Control

const MAP_SCENE_PATH: String = "res://scenes/map_view.tscn"
const META_SCENE_PATH: String = "res://scenes/meta_view.tscn"
const TUTORIAL_MAP_SCENE_PATH: String = "res://scenes/tutorial_map_view.tscn"

# A abertura (splash) liga isto antes de trocar de cena: o menu então surge
# do preto em vez de aparecer de uma vez.
static var fade_in_pending: bool = false
const FADE_IN_SEC: float = 0.9

func _ready() -> void:
	Music.play("menu")
	_setup_ui()
	if fade_in_pending:
		fade_in_pending = false
		_play_fade_in()
	if EpilogueScene.thanks_pending:
		EpilogueScene.thanks_pending = false
		_show_thanks()

# Agradecimento depois do epílogo (só no fim de verdade, uma vez).
const C_THANKS_GOLD := Color("#f2c14e")
const C_THANKS_CREAM := Color("#efe6cf")
var _thanks_layer: CanvasLayer = null
var _thanks_closing: bool = false

func _show_thanks() -> void:
	_thanks_layer = CanvasLayer.new()
	_thanks_layer.layer = 150
	add_child(_thanks_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.modulate.a = 0.0
	_thanks_layer.add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.04, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override("panel", PixelUI.make_pixel_panel(Color(0.12, 0.08, 0.15, 0.98), C_THANKS_GOLD, 36))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 22)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)

	var crown := TextureRect.new()
	var tex = load("res://assets/sprites/epilogo/the_end.png")
	if tex != null:
		crown.texture = tex
		crown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		crown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crown.custom_minimum_size = Vector2(218, 126)
		crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(crown)

	var title := _thanks_label("OBRIGADO POR JOGAR!", 52, C_THANKS_GOLD)
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.07))
	title.add_theme_constant_override("outline_size", 10)
	v.add_child(title)

	v.add_child(_thanks_label("Esse foi DOMINA.", 30, C_THANKS_CREAM))
	v.add_child(_thanks_label("Apenas um projeto pessoal, feito com muito carinho.\nQue bom que você chegou até aqui.", 22, Color(0.81, 0.76, 0.65)))

	var hint := _thanks_label("clique para continuar", 18, Color(0.6, 0.55, 0.65))
	v.add_child(hint)

	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(root, "modulate:a", 1.0, 1.2)
	tw.tween_callback(func():
		var blink := hint.create_tween().set_loops()
		blink.tween_property(hint, "modulate:a", 0.35, 0.8)
		blink.tween_property(hint, "modulate:a", 1.0, 0.8)
		root.gui_input.connect(_on_thanks_input))
	Sfx.play("carta_jogar")

func _thanks_label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _on_thanks_input(ev: InputEvent) -> void:
	if _thanks_closing or _thanks_layer == null:
		return
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventKey and ev.pressed):
		_thanks_closing = true
		var root: Control = _thanks_layer.get_child(0)
		var tw := create_tween()
		tw.tween_property(root, "modulate:a", 0.0, 0.6)
		tw.tween_callback(_thanks_layer.queue_free)

func _unhandled_key_input(ev: InputEvent) -> void:
	if _thanks_layer != null and is_instance_valid(_thanks_layer) and ev.is_pressed():
		_on_thanks_input(ev)
		get_viewport().set_input_as_handled()

# VERSUS online: lobby + draft numa tela por cima do menu.
func _on_versus_pressed() -> void:
	if get_node_or_null("VersusScreen") != null:
		return
	var vs := VersusScreen.new()
	vs.name = "VersusScreen"
	add_child(vs)

func _play_fade_in() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 200
	add_child(layer)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(black)
	var tw := create_tween()
	tw.tween_property(black, "color:a", 0.0, FADE_IN_SEC)
	tw.tween_callback(layer.queue_free)

# Quanto o logo + botões sobem em relação ao centro da tela.
const MENU_RAISE_PX: float = 40.0

var _board: MenuBoard = null


func _setup_ui() -> void:
	var canvas = CanvasLayer.new()
	canvas.name = "MenuUILayer"
	add_child(canvas)

	# Fundo: universo com estrelas (procedural, atrás de tudo).
	add_child(SpaceBackground.new())

	var center_box = VBoxContainer.new()
	center_box.set_anchors_preset(Control.PRESET_CENTER)
	center_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center_box.add_theme_constant_override("separation", 14)
	canvas.add_child(center_box)

	center_box.add_child(_make_logo())

	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(10, 4)
	center_box.add_child(spacer)

	# O menu é uma ilha com um tabuleiro: cada linha é uma opção (placa cravada
	# no tabuleiro) e a peça do jogador pula até a opção sob o mouse.
	_board = MenuBoard.new()
	_board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# Run salva (RunSave): CONTINUAR de onde parou ou começar uma NOVA RUN.
	var has_save: bool = RunSave.exists() and not RunSave.read().is_empty()
	if has_save:
		var cont := _board.add_option("CONTINUAR", _on_continue_pressed)
		cont.tooltip_text = RunSave.summary()
		_new_run_btn = _board.add_option("NOVA RUN", _on_new_run_pressed)
		_new_run_btn.tooltip_text = "Começa uma run nova. A run salva é encerrada\n(as Coroas que ela rendeu são pagas)."
	else:
		_board.add_option("JOGAR", _on_play_pressed)
	var grim_idx: int = 2 if has_save else 1
	var meta_btn := _board.add_option("GRIMÓRIO", _on_meta_pressed, not MetaProgress.grimorio_unlocked)
	# Grimório bloqueado até o fim da 1ª run (derrota ou vitória).
	if not MetaProgress.grimorio_unlocked:
		meta_btn.tooltip_text = "Termine sua primeira run para desbloquear o Grimório."
	elif MetaProgress.grimorio_just_unlocked:
		MetaProgress.grimorio_just_unlocked = false
		_board.set_new(grim_idx)
	elif can_spend_coroas():
		_board.set_alert(grim_idx)   # "!" no Grimório: dá para girar o Oráculo
	_board.add_option("VERSUS", _on_versus_pressed)
	_board.add_option("TUTORIAL", _on_tutorial_pressed)
	_board.add_option("SAIR", _on_quit_pressed)
	center_box.add_child(_board)

	# A rocha da ilha fica pendurada abaixo do tabuleiro: reserva o espaço dela.
	var base_space := Control.new()
	# (só uma parte: as pontas da rocha podem passar da borda de baixo da tela)
	base_space.custom_minimum_size = Vector2(1, _board.base_height() - 100.0)
	base_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_box.add_child(base_space)

	_add_version_label(canvas)
	_add_reset_button(canvas)
	# Zerou (derrotou "ele"): selo no canto de cima, à esquerda
	if MetaProgress.ele_defeated:
		var seal := CompletionSeal.new()
		seal.position = Vector2(28, 22)
		canvas.add_child(seal)

	# Espaçador no fim: como a caixa é centralizada, ele empurra o conjunto
	# (logo + botões) pra cima em MENU_RAISE_PX pixels. Ajuste aqui.
	var raise_spacer = Control.new()
	raise_spacer.custom_minimum_size = Vector2(10, MENU_RAISE_PX * 2.0)
	center_box.add_child(raise_spacer)

# Logo em pixel art: escolhe entre a versão grande (640x256) e a pequena (320x128)
# a que der o maior tamanho com ESCALA INTEIRA que caiba na tela (sem borrar).
func _make_logo() -> Control:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var max_w: float = vp.x * 0.7
	var max_h: float = vp.y * 0.36
	var best_tex: Texture2D = null
	var best_scale: int = 1
	var best_w: float = 0.0
	for path in ["res://assets/sprites/ui/logo_domina.png", "res://assets/sprites/ui/logo_domina_pequena.png"]:
		if not ResourceLoader.exists(path):
			continue
		var tex: Texture2D = load(path)
		var k: int = maxi(1, int(minf(max_w / tex.get_width(), max_h / tex.get_height())))
		var w: float = tex.get_width() * k
		if w * k > 0 and w > best_w and tex.get_height() * k <= max_h * 1.05:
			best_tex = tex
			best_scale = k
			best_w = w
	if best_tex == null:
		var fallback = Label.new()
		fallback.text = "DOMINA"
		fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback.add_theme_font_size_override("font_size", 84)
		return fallback
	var logo = TextureRect.new()
	logo.texture = best_tex
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_SCALE
	logo.custom_minimum_size = Vector2(best_tex.get_width() * best_scale, best_tex.get_height() * best_scale)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return logo

# Linha de aviso pequena sob um botão do menu.
func _menu_note(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# Botão com caixa (usado no aviso do tutorial).
func _make_box_button(text: String, border_color: Color) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(330, 64)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 28)
	PixelUI.skin_button(btn, border_color)
	return btn

# Versão do jogo (Project Settings > Application > Config > Version), discreta
# no canto inferior direito.
func _add_version_label(canvas: CanvasLayer) -> void:
	var v: String = str(ProjectSettings.get_setting("application/config/version", ""))
	if v == "":
		return
	var lbl := Label.new()
	lbl.text = "v" + v
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color(0.94, 0.9, 0.81, 0.4))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	lbl.offset_right = -16
	lbl.offset_bottom = -10
	canvas.add_child(lbl)

# Apagar progresso: botão discreto no canto inferior esquerdo. Dois cliques (o
# primeiro pede confirmação e desarma sozinho depois de alguns segundos). Zera
# TUDO do Grimório (coroas, desbloqueios, mochila, guias vistos) e recarrega
# o menu. Mantém as configurações de tela (user://settings.cfg).
var _reset_btn: Button = null
var _reset_armed: bool = false
var _reset_gen: int = 0

func _add_reset_button(canvas: CanvasLayer) -> void:
	_reset_btn = Button.new()
	_reset_btn.text = "APAGAR PROGRESSO"
	_reset_btn.custom_minimum_size = Vector2(330, 44)
	_reset_btn.add_theme_font_size_override("font_size", 21)
	_reset_btn.focus_mode = Control.FOCUS_NONE
	_reset_btn.modulate = Color(1, 1, 1, 0.55)
	PixelUI.skin_button(_reset_btn, Color(0.8, 0.3, 0.35))
	_reset_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_reset_btn.grow_horizontal = Control.GROW_DIRECTION_END
	_reset_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_reset_btn.offset_left = 16
	_reset_btn.offset_bottom = -12
	_reset_btn.pressed.connect(_on_reset_pressed)
	canvas.add_child(_reset_btn)

func _on_reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset_gen += 1
		var gen := _reset_gen
		_reset_btn.text = "CLIQUE DE NOVO PARA APAGAR"
		_reset_btn.modulate = Color(1, 1, 1, 1)
		await get_tree().create_timer(4.0).timeout
		if gen == _reset_gen and is_instance_valid(_reset_btn):
			_reset_armed = false
			_reset_btn.text = "APAGAR PROGRESSO"
			_reset_btn.modulate = Color(1, 1, 1, 0.55)
		return
	_reset_gen += 1
	MetaProgress.reset_all()
	RunManager.start_new_run()  # descarta qualquer run em andamento
	get_tree().call_deferred("change_scene_to_file", "res://scenes/main_menu.tscn")

# Dá para gastar Coroas no Grimório: o Oráculo ainda tem o que liberar e as Coroas
# pagam um giro. (Levar itens na mochila não conta: é gasto de toda run, não novidade.)
static func can_spend_coroas() -> bool:
	return MetaProgress.grimorio_unlocked and MetaProgress.machine_remaining() > 0 \
		and MetaProgress.coroas >= MetaProgress.machine_price()

func _on_play_pressed() -> void:
	# Quem nunca concluiu o tutorial recebe um aviso antes da primeira run.
	if not MetaProgress.tutorial_done and not MetaProgress.tutorial_warned:
		_show_tutorial_warning()
		return
	_start_run()

var _new_run_btn: Button = null
var _new_run_armed: bool = false

func _on_continue_pressed() -> void:
	var scene: String = RunSave.load_into_run()
	if scene == "":
		RunSave.clear()   # arquivo velho/estragado: começa do zero
		_on_play_pressed()
		return
	SceneTransition.go(scene)

func _on_new_run_pressed() -> void:
	# Dois cliques: o primeiro pede confirmação (a run salva é encerrada).
	if not _new_run_armed:
		_new_run_armed = true
		if _new_run_btn != null:
			_new_run_btn.text = "CONFIRMAR?"
		await get_tree().create_timer(4.0).timeout
		if is_instance_valid(_new_run_btn) and _new_run_armed:
			_new_run_armed = false
			_new_run_btn.text = "NOVA RUN"
		return
	_new_run_armed = false
	# encerra a run salva como abandono (paga as Coroas que ela rendeu) e começa outra
	if RunSave.load_into_run() != "":
		MetaProgress.settle_run(false, false)
	RunSave.clear()
	_on_play_pressed()

func _start_run() -> void:
	if RunManager != null:
		RunManager.start_new_run()
		MetaProgress.consume_bag_into_run()
	SceneTransition.go(MAP_SCENE_PATH)

func _on_meta_pressed() -> void:
	if not MetaProgress.grimorio_unlocked:
		return
	SceneTransition.go(META_SCENE_PATH)

func _on_tutorial_pressed() -> void:
	if TutorialManager != null:
		TutorialManager.start_tutorial()
	SceneTransition.go(TUTORIAL_MAP_SCENE_PATH)

func _on_quit_pressed() -> void:
	get_tree().quit()

# ---------------------------------------------------------------------
# Aviso "faça o tutorial antes" (só enquanto MetaProgress.tutorial_done = false)
# ---------------------------------------------------------------------
var _warn_layer: CanvasLayer = null

func _show_tutorial_warning() -> void:
	if _warn_layer != null:
		return
	_warn_layer = CanvasLayer.new()
	_warn_layer.layer = 150
	add_child(_warn_layer)
	MenuPieceCursor.auto(_warn_layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_warn_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warn_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override("panel", PixelUI.make_dialogue_panel(Color(0.85, 0.64, 0.25), 22, 4))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	panel.add_child(v)

	var title := Label.new()
	title.text = "TEM CERTEZA?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.85, 0.64, 0.25))
	v.add_child(title)

	var msg := Label.new()
	msg.text = "Você ainda não concluiu o tutorial.\nRecomendo fortemente que o conclua antes da sua primeira jogatina."
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD
	msg.add_theme_font_size_override("font_size", 28)
	msg.add_theme_color_override("font_color", Color(0.94, 0.9, 0.81))
	v.add_child(msg)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)

	var tut_btn := _make_box_button("FAZER O TUTORIAL", Color(0.35, 0.7, 1.0))
	tut_btn.custom_minimum_size = Vector2(330, 64)
	tut_btn.pressed.connect(func():
		_close_tutorial_warning()
		_on_tutorial_pressed())
	row.add_child(tut_btn)

	var play_btn := _make_box_button("JOGAR MESMO ASSIM", Color(0.3, 0.9, 0.4))
	play_btn.custom_minimum_size = Vector2(330, 64)
	play_btn.pressed.connect(func():
		MetaProgress.mark_tutorial_warned()   # não pergunta de novo
		_close_tutorial_warning()
		_start_run())
	row.add_child(play_btn)

func _close_tutorial_warning() -> void:
	if _warn_layer != null:
		_warn_layer.queue_free()
		_warn_layer = null

func _unhandled_input(event: InputEvent) -> void:
	if _warn_layer != null and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_close_tutorial_warning()
		get_viewport().set_input_as_handled()

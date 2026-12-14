class_name RuleDiscardModal
extends CanvasLayer

signal rule_replaced(discarded_rule: RuleCard, new_rule: RuleCard)
signal replacement_canceled()

# Layout (dez/2026): mais baixo e direto. À esquerda a NOVA Lei, grande; à
# direita as 6 Leis atuais em 3x2. Clicar numa Lei atual troca ela pela nova
# (sem botões "REVOGAR" separados). Embaixo, manter as Leis e recusar a nova.
const CUR_SCALE: float = 0.72     # Leis atuais (230 px)
const NEW_SCALE: float = 0.95     # a nova (304 px)
const GAP: float = 16.0
const RED := Color(0.95, 0.38, 0.38)
const GOLD := Color(1.0, 0.85, 0.3)
const MUTED := Color(0.78, 0.80, 0.86)

var panel: PanelContainer
var current_rules_grid: GridContainer
var incoming_card_container: CenterContainer
var cancel_btn: Button
var tooltip_ref: RuleCardTooltip
var _hint_lbl: Label

var pending_new_rule: RuleCard = null

func _ready() -> void:
	MenuPieceCursor.auto(self)   # peça do jogador acompanhando o mouse pelos botões
	layer = 125
	visible = false
	_build_ui()

func _label(text: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _build_ui() -> void:
	var bg = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.03, 0.05, 0.88)
	add_child(bg)

	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PixelUI.make_pixel_panel(Color(0.08, 0.06, 0.08, 0.98), RED, 28))
	center.add_child(panel)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	vbox.add_child(_label("LIMITE DE LEIS (6/6)", 34, RED))
	_hint_lbl = _label("Clique numa das suas Leis para trocá-la pela nova.", 22, MUTED)
	vbox.add_child(_hint_lbl)

	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	vbox.add_child(row)

	# esquerda: a nova
	var left = VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 10)
	row.add_child(left)
	left.add_child(_label("NOVA LEI", 24, GOLD))
	incoming_card_container = CenterContainer.new()
	left.add_child(incoming_card_container)

	# meio: setas de troca em pixel art
	var arrow := SwapArrows.new()
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(arrow)

	# direita: as atuais
	var right = VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	right.add_child(_label("SUAS LEIS", 24, MUTED))
	current_rules_grid = GridContainer.new()
	current_rules_grid.columns = 3
	current_rules_grid.add_theme_constant_override("h_separation", int(GAP))
	current_rules_grid.add_theme_constant_override("v_separation", int(GAP))
	right.add_child(current_rules_grid)

	cancel_btn = Button.new()
	cancel_btn.text = "MANTER MINHAS LEIS (RECUSAR A NOVA)"
	cancel_btn.custom_minimum_size = Vector2(460, 56)
	cancel_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel_btn.add_theme_font_size_override("font_size", 22)
	PixelUI.skin_button(cancel_btn, Color(0.7, 0.35, 0.4), "", "icone_voltar")
	cancel_btn.pressed.connect(_on_cancel_pressed)
	vbox.add_child(cancel_btn)

	tooltip_ref = RuleCardTooltip.new()
	add_child(tooltip_ref)

func prompt_replace(new_rule: RuleCard) -> void:
	pending_new_rule = new_rule
	for child in current_rules_grid.get_children():
		child.queue_free()
	for child in incoming_card_container.get_children():
		child.queue_free()
	if RunManager != null:
		for rule in RunManager.active_rules:
			current_rules_grid.add_child(_build_discard_card(rule))
	var nv := RuleCardVisual.new(new_rule, null, true, NEW_SCALE)
	nv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	incoming_card_container.add_child(nv)
	_hint_lbl.text = "Clique numa das suas Leis para trocá-la pela nova."
	visible = true

# Uma Lei atual: a carta inteira é o botão. Passando o mouse ela fica
# vermelha, sobe um pouco e mostra "TROCAR".
func _build_discard_card(rule: RuleCard) -> Control:
	var side: float = RuleCardVisual.CARD_SIZE * CUR_SCALE
	var box := Control.new()
	box.custom_minimum_size = Vector2(side, side)
	var vis := RuleCardVisual.new(rule, null, true, CUR_SCALE)
	vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(vis)

	var mark := Control.new()
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.visible = false
	box.add_child(mark)
	var tint := ColorRect.new()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.5, 0.05, 0.08, 0.35)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_child(tint)
	var border := Panel.new()
	border.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = RED
	sb.set_border_width_all(4)
	border.add_theme_stylebox_override("panel", sb)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_child(border)
	var tag := _label("TROCAR", 26, Color(1, 0.92, 0.9))
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.position = Vector2(0, side - 46)
	tag.size = Vector2(side, 36)
	var tag_bg := ColorRect.new()
	tag_bg.color = Color(0.7, 0.12, 0.16, 0.95)
	tag_bg.position = Vector2(side * 0.22, side - 46)
	tag_bg.size = Vector2(side * 0.56, 36)
	tag_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_child(tag_bg)
	mark.add_child(tag)

	var hit := Button.new()
	hit.flat = true
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		hit.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	hit.mouse_entered.connect(func():
		mark.visible = true
		vis.position.y = -6
		_hint_lbl.text = "Trocar \"%s\" por \"%s\"?" % [rule.name, pending_new_rule.name if pending_new_rule != null else ""]
		Sfx.play("carta_pegar"))
	hit.mouse_exited.connect(func():
		mark.visible = false
		vis.position.y = 0
		_hint_lbl.text = "Clique numa das suas Leis para trocá-la pela nova.")
	hit.pressed.connect(func(): _confirm_replacement(rule))
	box.add_child(hit)
	return box

func _confirm_replacement(discarded: RuleCard) -> void:
	if RunManager != null:
		RunManager.remove_rule(discarded.id)
		if not RunManager.add_rule(pending_new_rule):
			# Falha ao adicionar a nova Lei (ex.: incompatibilidade) — desfaz a
			# revogação para não deixar o jogador com uma Lei a menos à toa.
			RunManager.add_rule(discarded)
			visible = false
			tooltip_ref.hide_tooltip()
			replacement_canceled.emit()
			return

	visible = false
	tooltip_ref.hide_tooltip()
	rule_replaced.emit(discarded, pending_new_rule)

func _on_cancel_pressed() -> void:
	visible = false
	tooltip_ref.hide_tooltip()
	replacement_canceled.emit()


# Duas setas em pixel art (→ em cima, ← embaixo), amarelas com sombra escura.
# Balançam 1 pixel para os lados, cada uma no seu sentido.
class SwapArrows extends Control:
	const PX: float = 5.0
	const ARROW: Array = [
		"......X...",
		"......XX..",
		"XXXXXXXXX.",
		"XXXXXXXXXX",
		"XXXXXXXXX.",
		"......XX..",
		"......X...",
	]
	const LIGHT := Color(1.0, 0.92, 0.5)
	const BASE := Color(1.0, 0.82, 0.25)
	const DARK := Color(0.78, 0.52, 0.12)
	const SHADOW := Color(0.08, 0.04, 0.06, 0.85)
	var _t: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(12 * PX, 18 * PX)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var nudge: float = PX if fmod(_t, 1.2) < 0.6 else 0.0
		_arrow(Vector2(PX + nudge, 2 * PX), false)
		_arrow(Vector2(PX - nudge, 10 * PX), true)

	func _arrow(o: Vector2, flip: bool) -> void:
		var w: int = String(ARROW[0]).length()
		for pass_i in range(2):
			for y in range(ARROW.size()):
				var line: String = ARROW[y]
				for x in range(w):
					if line[x] != "X":
						continue
					var xx: int = (w - 1 - x) if flip else x
					var c: Color
					if pass_i == 0:
						c = SHADOW
					elif y <= 2:
						c = LIGHT if y < 2 or x > 5 else BASE
					elif y >= 4:
						c = DARK
					else:
						c = BASE
					var off: Vector2 = Vector2(PX, PX) if pass_i == 0 else Vector2.ZERO
					draw_rect(Rect2(o + Vector2(xx, y) * PX + off, Vector2(PX, PX)), c)

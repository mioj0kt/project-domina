class_name VersusRunWait
extends Control

# Tela de espera da MINI RUN: quem terminou espera o outro. Quem COMPLETOU a run
# primeiro escolhe aqui a Lei bônus (1 de 3) e começa o duelo final. Quando os
# dois estão prontos, começa o duelo VERSUS com o que cada um montou.

const BONUS_OPTIONS: int = 3
const LAW_SCALE: float = 0.5

var _title: Label
var _sub: Label
var _opp_status: Label
var _bonus_box: VBoxContainer
var _bonus_shown: bool = false
var _picked: bool = false
var _starting: bool = false
var _left: bool = false
var _info_built: bool = false
var _info_box: VBoxContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(BiomeBackground.new())
	Music.play(RunManager.map_biome if Music.TRACKS.has(RunManager.map_biome) else "", 1.5)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.04, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PixelUI.make_pixel_panel(VersusScreen.BG, VersusScreen.GOLD, 30))
	panel.custom_minimum_size = Vector2(1100, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var won: bool = VersusRun.my_completed
	_title = _lbl(VersusRun.my_end_reason, 52, VersusScreen.GOLD if won else VersusScreen.RED)
	_title.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.07))
	_title.add_theme_constant_override("outline_size", 10)
	v.add_child(_title)
	var t: int = int(VersusRun.my_elapsed / 1000.0)
	_sub = _lbl("Seu tempo: %d:%02d   ·   %d Leis e %d Cartas para o duelo final" % [t / 60, t % 60, VersusRun.my_rules.size(), VersusRun.my_cards.size()], 22, VersusScreen.CREAM)
	v.add_child(_sub)
	_info_box = VBoxContainer.new()
	_info_box.add_theme_constant_override("separation", 8)
	v.add_child(_info_box)
	_bonus_box = VBoxContainer.new()
	_bonus_box.add_theme_constant_override("separation", 10)
	v.add_child(_bonus_box)
	_opp_status = _lbl("", 26, VersusScreen.MUTED)
	v.add_child(_opp_status)
	_build_my_laws()

func _lbl(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _law_row(ids: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	for id in ids:
		var r := VersusMatch.make_rule(String(id), true)
		if r == null:
			continue
		var holder := Control.new()
		holder.custom_minimum_size = Vector2.ONE * RuleCardVisual.CARD_SIZE * 0.36
		var vis := RuleCardVisual.new(r, null, true, 0.36)
		vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(vis)
		row.add_child(holder)
	return row

func _build_my_laws() -> void:
	if VersusRun.my_rules.is_empty():
		_info_box.add_child(_lbl("Você não leva nenhuma Lei para o duelo.", 20, VersusScreen.MUTED))
		return
	_info_box.add_child(_lbl("SUAS LEIS", 20, VersusScreen.GOLD))
	_info_box.add_child(_law_row(VersusRun.my_rules))

# ---------------------------------------------------------------- bônus

func _bonus_options() -> Array:
	var pool: Array = []
	for r in VersusRun.rule_pool():
		if not VersusRun.my_rules.has(r.id):
			pool.append(r.id)
	pool.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([NetSession.get_inst().match_seed, "bonus", NetSession.get_inst().is_host])
	var out: Array = []
	while not pool.is_empty() and out.size() < BONUS_OPTIONS:
		out.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return out

func _show_bonus() -> void:
	_bonus_shown = true
	for c in _bonus_box.get_children():
		c.queue_free()
	_bonus_box.add_child(_lbl("VOCÊ CHEGOU PRIMEIRO!", 34, VersusScreen.GOLD))
	_bonus_box.add_child(_lbl("Bônus de chegada: escolha uma Lei extra. Você também começa o duelo final.", 20, VersusScreen.CREAM))
	var opts := _bonus_options()
	if opts.is_empty():
		_pick_bonus("")
		return
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	_bonus_box.add_child(row)
	for id in opts:
		var r := VersusMatch.make_rule(String(id), true)
		var sz: Vector2 = Vector2.ONE * RuleCardVisual.CARD_SIZE * LAW_SCALE
		var box := Control.new()
		box.custom_minimum_size = sz
		var vis := RuleCardVisual.new(r, null, true, LAW_SCALE)
		vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(vis)
		var hit := Button.new()
		hit.flat = true
		hit.set_anchors_preset(Control.PRESET_FULL_RECT)
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for k in ["normal", "hover", "pressed", "focus", "disabled"]:
			hit.add_theme_stylebox_override(k, StyleBoxEmpty.new())
		var pid: String = String(id)
		hit.pressed.connect(func(): _pick_bonus(pid))
		hit.mouse_entered.connect(func(): box.modulate = Color(1.15, 1.12, 0.95))
		hit.mouse_exited.connect(func(): box.modulate = Color.WHITE)
		box.add_child(hit)
		row.add_child(box)

func _pick_bonus(id: String) -> void:
	if _picked:
		return
	_picked = true
	VersusRun.my_bonus = id
	NetSession.get_inst().send({"t": "bonus", "id": id})
	Sfx.play("lei")
	for c in _bonus_box.get_children():
		c.queue_free()
	if id != "":
		_bonus_box.add_child(_lbl("LEI BÔNUS", 20, VersusScreen.GOLD))
		_bonus_box.add_child(_law_row([id]))

# ---------------------------------------------------------------- loop

func _process(_delta: float) -> void:
	if _starting or _left:
		return
	VersusRun.poll_net()
	var ns := NetSession.get_inst()
	if VersusRun.opp_left or ns == null or not ns.is_online:
		_left = true
		_opp_status.text = "O outro jogador saiu da partida."
		_opp_status.add_theme_color_override("font_color", VersusScreen.RED)
		var b := Button.new()
		b.text = "VOLTAR AO MENU"
		b.custom_minimum_size = Vector2(320, 64)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		PixelUI.skin_button(b, VersusScreen.GOLD)
		b.pressed.connect(func(): VersusRun.abort())
		_opp_status.get_parent().add_child(b)
		return
	var w: int = VersusRun.bonus_winner()
	if w == 1 and not _bonus_shown and not _picked:
		_show_bonus()
	if not VersusRun.opp_done:
		var sec: int = int(ceil(VersusRun.time_left_ms() / 1000.0))
		_opp_status.text = "%s ainda está jogando: %s (%d/%d)\nTempo da partida: %d:%02d" % [VersusMatch.opp_name, VersusRun.biome_short(VersusRun.opp_biome),
			RunManager.BIOME_ORDER.find(VersusRun.opp_biome) + 1, VersusMatch.run_biomes, sec / 60, sec % 60]
		return
	var ot: int = int(VersusRun.opp_elapsed / 1000.0)
	var opp_what: String = "completou a run" if VersusRun.opp_completed else "terminou a run"
	_opp_status.text = "%s %s em %d:%02d (%d Leis, %d Cartas)." % [VersusMatch.opp_name, opp_what, ot / 60, ot % 60, VersusRun.opp_rules.size(), VersusRun.opp_cards.size()]
	_opp_status.add_theme_color_override("font_color", VersusScreen.CREAM)
	if w == 0 and not VersusRun.opp_bonus_ready:
		_opp_status.text += "\n%s chegou primeiro e está escolhendo a Lei bônus..." % VersusMatch.opp_name
		if _bonus_shown and not _picked:
			for c in _bonus_box.get_children():
				c.queue_free()
			_picked = true   # chegou depois por pouco: o bônus é dele
		return
	if w == 1 and not _picked:
		return   # falta eu escolher
	_start_final(w)

func _start_final(w: int) -> void:
	_starting = true
	var ns := NetSession.get_inst()
	var mine: Array = VersusRun.my_rules.duplicate()
	var theirs: Array = VersusRun.opp_rules.duplicate()
	if w == 1 and VersusRun.my_bonus != "" and not mine.has(VersusRun.my_bonus):
		mine.append(VersusRun.my_bonus)
	if w == 0 and VersusRun.opp_bonus != "" and not theirs.has(VersusRun.opp_bonus):
		theirs.append(VersusRun.opp_bonus)
	ns.seed_key("color")
	VersusMatch.host_white = randi() % 2 == 0
	VersusMatch.my_rule_ids = mine
	VersusMatch.opp_rule_ids = theirs
	VersusMatch.my_card_ids = VersusRun.my_cards.duplicate()
	VersusMatch.opp_card_ids = VersusRun.opp_cards.duplicate()
	VersusMatch.board_size = Vector2i(8, 8)
	VersusMatch.arena = VersusRun.last_biome
	var white_override: int = -1 if w < 0 else (1 if w == 1 else 0)
	_opp_status.text = "QUE COMECE O DUELO FINAL!"
	_opp_status.add_theme_color_override("font_color", VersusScreen.GOLD)
	Sfx.play("lei")
	VersusRun.end()
	VersusMatch.begin()
	VersusMatch.first_white_override = white_override
	await get_tree().create_timer(1.6).timeout
	SceneTransition.go(VersusMatch.DUEL_SCENE, "fade")

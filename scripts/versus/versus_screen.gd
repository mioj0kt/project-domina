class_name VersusScreen
extends CanvasLayer

# Tela do VERSUS aberta pelo menu: criar/entrar numa partida e o draft
# alternado de Leis e Cartas. Ao fim do draft os dois PCs entram no duelo.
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

var _ns: NetSession
var _root: Control
var _panel: PanelContainer
var _body: VBoxContainer
var _status: Label
var _ip_edit: LineEdit
var _room_box: VBoxContainer = null
var _room_sig: String = ""
var _browse_t: float = 0.0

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
	_panel.custom_minimum_size = Vector2(720, 0)
	_body.add_child(_title("VERSUS"))
	_body.add_child(_label("Duelo online contra outro jogador.\nCada um monta seu lado num draft de Leis e Cartas.", 22, CREAM))
	_body.add_child(_button("CRIAR SALA", _on_host))
	_body.add_child(_button("PROCURAR SALAS", _show_browse))
	_body.add_child(_button("ENTRAR POR IP", _show_join, MUTED))
	_body.add_child(_button("VOLTAR", _close, MUTED))
	_status = _label("", 20, MUTED)
	_body.add_child(_status)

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
		var b := _button("%s   ·   %s" % [room["name"], room["ip"]], func(): _join_room(room))
		b.custom_minimum_size = Vector2(560, 64)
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
	_ns.start_advertising(NetSession.default_room_name())
	_clear()
	_body.add_child(_title("SALA CRIADA"))
	_body.add_child(_label(NetSession.default_room_name(), 30, CREAM))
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
	_phase = ""
	_show_home()
	_status.text = reason
	_status.add_theme_color_override("font_color", RED)

func _on_connected() -> void:
	_ns.stop_browsing()
	_room_box = null
	Sfx.play("lei")
	_start_draft()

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
	_opp_label.text = "Leis dele: %s\nCartas dele: %s" % [_names(_opp_laws, true), _names(_opp_cards, false)]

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
	if _ns == null or not _ns.is_online or (_phase != "laws" and _phase != "cards"):
		return
	while _ns.has_message():
		var msg: Dictionary = _ns.peek_message()
		if String(msg.get("t", "")) != "pick":
			_ns.pop_message()   # nada mais é esperado no draft
			continue
		var mp: String = String(msg.get("phase", ""))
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

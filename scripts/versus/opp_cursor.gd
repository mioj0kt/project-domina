class_name OppCursor
extends CanvasLayer

# VERSUS: o mouse do adversário na minha tela. Fica pendurado no NetSession
# enquanto a conexão existe (NetSession._ensure_cursor) e só aparece onde os
# dois estão vendo a mesma coisa:
#   - "draft": a tela do draft (Aberto ou Duplo). As duas telas têm o mesmo
#     layout centralizado, então a posição vai como distância do centro da tela.
#   - "board": o duelo. A posição vai em casas (fracionadas) no referencial do
#     host; quem é cliente gira 180° (cada um vê as próprias peças embaixo).
# Em qualquer outro lugar (Mini Run, menus) não manda nem desenha nada.
#
# Visual: plaquinha com a peça dele dentro e uma ponta embaixo que marca o ponto
# exato do mouse; o nome dele numa fita ao lado. Some sozinha se ele ficar
# parado; quando ele clica, a plaquinha dá um pulinho.

const SEND_HZ: float = 20.0
const IDLE_FADE_SEC: float = 2.5     # parado por esse tempo: some devagar
const LOST_SEC: float = 1.0          # sem notícia (mudou de tela, etc.): some
const U: float = 3.0                 # pixel de arte
const PLATE: int = 15                # placa (em pixels de arte)
const TIP: int = 5                   # altura da ponta
const C_PLATE := Color(0.23, 0.12, 0.16, 0.94)
const C_PLATE_HI := Color(0.36, 0.21, 0.26, 1.0)
const C_PLATE_SH := Color(0.15, 0.07, 0.11, 1.0)
const C_ACCENT := Color(0.95, 0.4, 0.42)      # o vermelho do adversário no Versus
const C_ACCENT_HI := Color(1.0, 0.62, 0.58)
const C_TEXT := Color("#efe6cf")
const FONT := preload("res://assets/fonts/domina_serifa.ttf")

var _ns: NetSession
var _draw_node: Node2D
var _send_t: float = 0.0
var _last_sent: Vector2 = Vector2(INF, INF)
var _last_ctx: String = ""
var _last_down: bool = false
var _screen_ref: Node = null
var _screen_ref_t: float = 0.0

# o que veio do outro lado
var _ctx: String = ""
var _target: Vector2 = Vector2.ZERO     # no referencial da rede
var _pos: Vector2 = Vector2.ZERO        # na minha tela (suavizado)
var _has_pos: bool = false
var _last_rx_ms: int = 0
var _last_move_ms: int = 0
var _alpha: float = 0.0
var _bounce: float = 0.0
var _tex: Texture2D = null
var _last_down_rx: bool = false

func _ready() -> void:
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ns = NetSession.get_inst()
	_draw_node = Node2D.new()
	_draw_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_draw_node.draw.connect(_draw_cursor)
	add_child(_draw_node)

# Chamado pelo NetSession quando chega a posição do outro.
func receive(ctx: String, pos: Vector2, down: bool) -> void:
	var now := Time.get_ticks_msec()
	if ctx != _ctx or not _has_pos:
		_has_pos = false
		_last_move_ms = now      # trocou de tela: aparece já, mesmo parado
	elif pos.distance_squared_to(_target) > 0.0001:
		_last_move_ms = now
	if down and not _last_down_rx:
		_bounce = 1.0
	_last_down_rx = down
	_ctx = ctx
	_target = pos
	_last_rx_ms = now
	if _last_move_ms == 0:
		_last_move_ms = now

func _process(delta: float) -> void:
	if _ns == null or not _ns.is_online:
		_alpha = 0.0
		_draw_node.queue_redraw()
		return
	var ctx: String = _my_context()
	_send(ctx, delta)
	# onde desenhar
	var now := Time.get_ticks_msec()
	var visible_now: bool = ctx != "" and ctx == _ctx and now - _last_rx_ms < LOST_SEC * 1000.0
	if visible_now:
		var p: Vector2 = _from_net(ctx, _target)
		if not _has_pos:
			_pos = p
			_has_pos = true
		else:
			_pos = _pos.lerp(p, minf(1.0, delta * 18.0))
	var idle: bool = now - _last_move_ms > IDLE_FADE_SEC * 1000.0
	var want: float = 1.0 if visible_now and not idle else 0.0
	_alpha = move_toward(_alpha, want, delta * (6.0 if want > _alpha else 2.0))
	_bounce = move_toward(_bounce, 0.0, delta * 5.0)
	_draw_node.queue_redraw()

# --------------------------------------------------------------- envio

func _send(ctx: String, delta: float) -> void:
	_send_t -= delta
	if _send_t > 0.0:
		return
	_send_t = 1.0 / SEND_HZ
	if ctx == "":
		return
	var p: Vector2 = _to_net(ctx, _draw_node.get_viewport().get_mouse_position())
	var down: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if ctx == _last_ctx and down == _last_down and p.distance_squared_to(_last_sent) < 0.00001:
		return
	_last_sent = p
	_last_ctx = ctx
	_last_down = down
	_ns.send_cursor(ctx, p, down)

# --------------------------------------------------------------- contexto

func _my_context() -> String:
	var duel := _duel()
	if duel != null:
		return "board"
	var vs := _versus_screen()
	if vs != null and String(vs.get("_phase")) in ["laws", "cards", "dlaws", "dcards"]:
		return "draft"
	return ""

func _duel() -> Node:
	var sc := get_tree().current_scene
	if sc != null and "versus" in sc and bool(sc.get("versus")) and "board" in sc and sc.get("board") != null:
		return sc
	return null

func _versus_screen() -> Node:
	_screen_ref_t -= get_process_delta_time()
	if _screen_ref_t <= 0.0 or (_screen_ref != null and not is_instance_valid(_screen_ref)):
		_screen_ref_t = 0.5
		_screen_ref = null
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if n is VersusScreen:
				_screen_ref = n
				break
	return _screen_ref

# Minha tela -> rede.
func _to_net(ctx: String, m: Vector2) -> Vector2:
	var vp: Vector2 = _draw_node.get_viewport().get_visible_rect().size
	if ctx == "board":
		var d := _duel()
		var cs: float = float(d.get("cell_size"))
		var off: Vector2 = d.get("board_offset")
		var c: Vector2 = (m - off) / cs        # em casas (x = coluna, y = linha)
		return _flip(d, c)
	return m - vp * 0.5

# Rede -> minha tela.
func _from_net(ctx: String, p: Vector2) -> Vector2:
	var vp: Vector2 = _draw_node.get_viewport().get_visible_rect().size
	if ctx == "board":
		var d := _duel()
		if d == null:
			return _pos
		var c: Vector2 = _flip(d, p)
		return Vector2(d.get("board_offset")) + c * float(d.get("cell_size"))
	return p + vp * 0.5

# Giro de 180° do tabuleiro (o mesmo do NetSession.flip, em casas contínuas).
func _flip(d: Node, c: Vector2) -> Vector2:
	if _ns.is_host:
		return c
	var b = d.get("board")
	return Vector2(float(b.cols) - c.x, float(b.rows) - c.y)

# --------------------------------------------------------------- desenho

func _opp_texture() -> Texture2D:
	if _tex == null:
		var o_idx: int = VersusMatch.opp_skin if VersusMatch.opp_skin >= 0 and VersusMatch.opp_skin != PieceSkin.player_idx else (0 if PieceSkin.player_idx != 0 else 1)
		_tex = PieceSkin.texture(o_idx, false)
	return _tex

func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	_draw_node.draw_rect(Rect2(Vector2(x, y), Vector2(w, h)), c)

func _draw_cursor() -> void:
	if _alpha <= 0.01 or not _has_pos:
		return
	var a: float = _alpha
	var tip := _pos.round()
	# pulinho no clique: a placa sobe e volta (a ponta fica no lugar)
	var hop: float = -round(sin(_bounce * PI) * 3.0) * U
	var pw: float = PLATE * U
	var x0: float = tip.x - pw * 0.5
	var y0: float = tip.y - (PLATE + TIP) * U + hop
	# ponta: triângulo de pixels que termina no ponto do mouse
	for r in range(TIP):
		var half: int = TIP - 1 - r
		_px(tip.x - half * U - U * 0.5, y0 + (PLATE + r) * U, (2 * half + 1) * U, U, Color(C_ACCENT, a))
	# placa
	_px(x0, y0, pw, pw, Color(C_PLATE, C_PLATE.a * a))
	_px(x0, y0, pw, U, Color(C_PLATE_HI, a))                 # luz em cima
	_px(x0 + pw - U, y0 + U, U, pw - 2 * U, Color(C_PLATE_SH, a))   # sombra à direita
	_px(x0, y0 + pw - U, pw, U, Color(C_ACCENT, a))          # fio vermelho embaixo
	_px(x0, y0, U, U, Color(C_ACCENT_HI, a))                  # cantinho aceso
	# a peça dele dentro
	var tex := _opp_texture()
	if tex != null:
		var ps: float = (PLATE - 4) * U
		_draw_node.draw_texture_rect(tex, Rect2(Vector2(x0 + 2 * U, y0 + 1.5 * U).round(), Vector2(ps, ps)), false, Color(1, 1, 1, a))
	# nome numa fita ao lado
	var nm: String = String(VersusMatch.opp_name).strip_edges()
	if nm == "":
		return
	var fs: int = 18
	var tw: float = FONT.get_string_size(Loc.t(nm), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tx: float = x0 + pw + U
	var ty: float = y0 + U * 2
	var th: float = 8 * U
	_px(tx, ty, tw + 4 * U, th, Color(C_PLATE, C_PLATE.a * a))
	_px(tx, ty + th - U, tw + 4 * U, U, Color(C_ACCENT, a))
	_draw_node.draw_string(FONT, Vector2(tx + 2 * U, ty + th - 3 * U).round(), Loc.t(nm), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(C_TEXT, a))

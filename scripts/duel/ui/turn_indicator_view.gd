class_name TurnIndicatorView
extends Node2D

## Indicador de vez em pixel art: uma plaquinha ao lado do tabuleiro com dois
## encaixes, o do adversário em cima e o seu embaixo, ligados por uma corrente.
## O encaixe de quem joga fica aceso e maior: moldura dourada com cantos em
## degrau, halo em degraus respirando, brilhinhos piscando e a peça dentro
## balançando 1 px. Sem texto.
## Na troca de vez: a luz corre pela corrente de um encaixe para o outro, o
## encaixe novo dá um "pulo" (cresce e volta) e solta faíscas em pixel.
## Tudo cabe no vão entre a moldura do tabuleiro e o painel de Leis: o centro e o
## tamanho do encaixe saem da largura desse vão (em alguns tabuleiros o painel
## fica bem perto, e o halo/pulo sumiam atrás dele).
## Parado, um pontinho de luz desce/sobe a corrente de tempos em tempos,
## sempre na direção de quem joga.

const FADE_SPEED: float = 5.0
const SETTLE_SECS: float = 0.18
const U: float = 3.0                         # 1 "pixel" da arte = 3 px de tela

const C_OUTLINE := Color8(31, 22, 29)        # #1f161d
const C_PLATE := Color8(46, 34, 44)          # fundo da placa
const C_PLATE_HI := Color8(74, 58, 70)       # brilho da placa
const C_DIM := Color8(90, 72, 85)            # moldura apagada
const C_GOLD := Color8(217, 162, 58)         # #d9a23a
const C_GOLD_HI := Color8(240, 210, 122)     # #f0d27a
const C_GOLD_LO := Color8(150, 96, 28)

var host
var _alpha: float = 0.0
var _light: float = 1.0                      # 1 = seu encaixe aceso, 0 = do adversário
var _shown_mine: bool = true
var _pending_t: float = 0.0
var _started: bool = false
var _t: float = 0.0
var _switch_t: float = 99.0                  # segundos desde a última troca de vez
var _sparks: Array = []                      # {p: Vector2, v: Vector2, t: float}
const SWITCH_SECS: float = 0.42

func setup(p_host) -> void:
	host = p_host
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _process(delta: float) -> void:
	if host == null or host.board == null:
		return
	_t += delta
	var vis: bool = not host.is_starting_match
	_alpha = move_toward(_alpha, 1.0 if vis else 0.0, delta * 3.0)
	if vis:
		var mine: bool = host.current_turn == host.human_team
		if not _started:
			_started = true
			_shown_mine = mine
			_light = 1.0 if mine else 0.0
		elif mine != _shown_mine:
			_pending_t += delta
			if _pending_t >= SETTLE_SECS:
				_shown_mine = mine
				_pending_t = 0.0
				_switch_t = 0.0
				_spawn_sparks()
		else:
			_pending_t = 0.0
	_light = move_toward(_light, 1.0 if _shown_mine else 0.0, delta * FADE_SPEED)
	_switch_t += delta
	for sp in _sparks:
		sp["t"] = float(sp["t"]) + delta
		sp["p"] = sp["p"] + sp["v"] * delta
		sp["v"] = sp["v"] * (1.0 - delta * 3.0)
	_sparks = _sparks.filter(func(sp): return float(sp["t"]) < 0.55)
	queue_redraw()

# Geometria (a mesma do _draw): centro x e os dois encaixes.
# Vão livre à direita do tabuleiro: da borda de fora da moldura até o painel de Leis.
func _gap() -> Vector2:
	var cs: float = host.cell_size
	var left: float = host.board_offset.x + float(host.board.cols) * cs + cs * 0.5
	var right: float = left + 110.0
	if "enemy_hud_bar" in host and host.enemy_hud_bar != null and host.enemy_hud_bar.visible \
			and host.enemy_hud_bar.law_board != null and host.enemy_hud_bar.law_board.is_visible_in_tree():
		right = host.enemy_hud_bar.law_board.get_global_rect().position.x - U * 2.0
	return Vector2(left, maxf(left + U * 14.0, right))

# Lado do encaixe (par de blocos) que cabe no vão com o halo e o pulo em volta.
func _box_for(gap: Vector2) -> float:
	var room: float = gap.y - gap.x - U * 8.0          # halo (2 anéis) + pulo dos dois lados
	var blocks: int = clampi(int(floor(room / U)), 12, 18)
	if blocks % 2 == 1: blocks -= 1
	return U * float(blocks)

func _geom() -> Dictionary:
	var cs: float = host.cell_size
	var gap: Vector2 = _gap()
	return {
		"x": _r((gap.x + gap.y) * 0.5),
		"top": _r(host.board_offset.y + cs * 0.5),
		"bot": _r(host.board_offset.y + float(host.board.rows) * cs - cs * 0.5),
	}

func _spawn_sparks() -> void:
	if host == null or host.board == null:
		return
	var g: Dictionary = _geom()
	var c := Vector2(g["x"], g["bot"] if _shown_mine else g["top"])
	for i in range(10):
		var a: float = TAU * float(i) / 10.0 + randf_range(-0.2, 0.2)
		_sparks.append({"p": c, "v": Vector2(cos(a), sin(a)) * randf_range(55.0, 85.0), "t": 0.0})

func _r(x: float) -> float:
	return roundf(x / U) * U

func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(_r(x), _r(y), _r(w), _r(h)), c)

# Moldura quadrada com os cantos em degrau (sem curvas: tudo em blocos de U).
func _frame(cx: float, cy: float, size: float, col: Color, hi: Color, lo: Color) -> void:
	var s: float = _r(size)
	var x: float = _r(cx - s / 2.0)
	var y: float = _r(cy - s / 2.0)
	var t: float = U
	# contorno escuro por fora
	_px(x + U * 2, y - U, s - U * 4, U, C_OUTLINE)
	_px(x + U * 2, y + s, s - U * 4, U, C_OUTLINE)
	_px(x - U, y + U * 2, U, s - U * 4, C_OUTLINE)
	_px(x + s, y + U * 2, U, s - U * 4, C_OUTLINE)
	_px(x + U, y, U, U, C_OUTLINE)
	_px(x + s - U * 2, y, U, U, C_OUTLINE)
	_px(x, y + U, U, U, C_OUTLINE)
	_px(x + s - U, y + U, U, U, C_OUTLINE)
	_px(x + U, y + s - U, U, U, C_OUTLINE)
	_px(x + s - U * 2, y + s - U, U, U, C_OUTLINE)
	_px(x, y + s - U * 2, U, U, C_OUTLINE)
	_px(x + s - U, y + s - U * 2, U, U, C_OUTLINE)
	# miolo
	_px(x + U, y + U, s - U * 2, s - U * 2, C_PLATE)
	# moldura: claro em cima/esquerda, escuro embaixo/direita
	_px(x + U * 2, y, s - U * 4, t, hi)
	_px(x, y + U * 2, t, s - U * 4, hi)
	_px(x + U * 2, y + s - t, s - U * 4, t, lo)
	_px(x + s - t, y + U * 2, t, s - U * 4, lo)
	_px(x + U, y + U, U, U, hi)
	_px(x + s - U * 2, y + U, U, U, col)
	_px(x + U, y + s - U * 2, U, U, col)
	_px(x + s - U * 2, y + s - U * 2, U, U, lo)
	# fio interno da cor principal, nos quatro lados (o miolo fica simétrico e
	# a peça, no meio dele, fica centralizada de verdade)
	_px(x + U * 2, y + U, s - U * 4, U, col)
	_px(x + U, y + U * 2, U, s - U * 4, col)
	_px(x + U * 2, y + s - U * 2, s - U * 4, U, col)
	_px(x + s - U * 2, y + U * 2, U, s - U * 4, col)

# Setinha em degraus apontando para a esquerda (para o tabuleiro).
func _arrow(tip_x: float, cy: float, col: Color, hi: Color) -> void:
	for i in range(4):
		var h: float = U * float(1 + i * 2)
		_px(tip_x + U * float(i), cy - h / 2.0, U, h, C_OUTLINE)
	for i in range(3):
		var h2: float = U * float(1 + i * 2)
		_px(tip_x + U * float(i + 1), cy - h2 / 2.0, U, h2, col if i > 0 else hi)

func _draw() -> void:
	if _alpha <= 0.01:
		return
	modulate.a = _alpha
	var cs: float = host.cell_size
	# Peça no tamanho nativo do sprite (32 px, sem ampliar quebrado: os pixels
	# ficam todos iguais) e encaixe com um número PAR de blocos de U, para o
	# meio do encaixe cair exatamente no centro da peça.
	var piece: float = 32.0
	var gap: Vector2 = _gap()
	var box: float = _box_for(gap)
	# no vão entre a moldura do tabuleiro e o painel de Leis
	var x: float = _r((gap.x + gap.y) * 0.5)
	var y_top: float = _r(host.board_offset.y + cs * 0.5)
	var y_bot: float = _r(host.board_offset.y + float(host.board.rows) * cs - cs * 0.5)
	# corrente de elos entre os dois encaixes; na troca, a luz corre de um para o
	# outro; parado, um pontinho de luz anda na direção de quem joga
	var y0: float = y_top + box / 2.0 + U * 3.0
	var y1: float = y_bot - box / 2.0 - U * 3.0
	var span: float = maxf(1.0, y1 - y0)
	var front: float = -1.0                       # posição da luz da troca (0..1, de cima p/ baixo)
	if _switch_t < SWITCH_SECS:
		var q: float = _switch_t / SWITCH_SECS
		front = q if _shown_mine else 1.0 - q
	var idle: float = fmod(_t / 1.6, 1.0)
	var idle_pos: float = idle if _shown_mine else 1.0 - idle
	var yy: float = y0
	var k: int = 0
	while yy < y1:
		var f: float = (yy - y0) / span
		var c_link: Color = C_DIM if k % 2 == 0 else C_PLATE_HI
		if front >= 0.0:
			var behind: bool = (f <= front) if _shown_mine else (f >= front)
			if absf(f - front) < 0.08: c_link = C_GOLD_HI
			elif behind: c_link = C_GOLD if k % 2 == 0 else C_GOLD_LO
		elif absf(f - idle_pos) < 0.05:
			c_link = C_GOLD_HI
		_px(x - U, yy, U * 2.0, U * 2.0, C_OUTLINE)
		_px(x - U, yy, U, U, c_link)
		yy += U * 4.0
		k += 1
	var enemy_team: int = Board.BLACK if host.human_team == Board.WHITE else Board.WHITE
	_slot(x, y_top, box, piece, enemy_team, 1.0 - _light, not _shown_mine)
	_slot(x, y_bot, box, piece, host.human_team, _light, _shown_mine)
	# faíscas da troca
	for sp in _sparks:
		var fade: float = 1.0 - float(sp["t"]) / 0.55
		var sc: Color = C_GOLD_HI if fade > 0.5 else C_GOLD
		_px(sp["p"].x, sp["p"].y, U, U, Color(sc, fade))

func _slot(cx: float, cy: float, box: float, piece: float, team: int, on: float, active: bool) -> void:
	var lit: bool = on > 0.5
	# o encaixe de quem joga cresce; na troca dá um pulo (passa do tamanho e volta)
	var grow: float = U * 2.0 * on
	if active and _switch_t < 0.3:
		grow += U * 2.0 * sin(_switch_t / 0.3 * PI)
	box = _r(box + grow)
	if int(roundf(box / U)) % 2 == 1:   # número par de blocos: a peça fica no centro
		box += U
	# halo em degraus, respirando (só no aceso)
	if lit:
		var breath: int = int(_t * 2.0) % 3
		for ring in range(2):
			var rr: float = box / 2.0 + U * float(2 + ring * 2 + (1 if breath == 2 else 0))
			var a: float = (0.34 - 0.12 * float(ring)) * on
			var cc := Color(C_GOLD, a)
			_px(cx - rr, cy - rr + U * 2, U, rr * 2.0 - U * 4, cc)
			_px(cx + rr - U, cy - rr + U * 2, U, rr * 2.0 - U * 4, cc)
			_px(cx - rr + U * 2, cy - rr, rr * 2.0 - U * 4, U, cc)
			_px(cx - rr + U * 2, cy + rr - U, rr * 2.0 - U * 4, U, cc)
	var col: Color = C_DIM.lerp(C_GOLD, on)
	var hi: Color = C_PLATE_HI.lerp(C_GOLD_HI, on)
	var lo: Color = C_OUTLINE.lerp(C_GOLD_LO, on)
	_frame(cx, cy, box, col, hi, lo)
	var tex: Texture2D = PieceSkin.team_texture(team, false)
	if tex != null:
		var dim: float = lerpf(0.42, 1.0, on)
		var ts: Vector2 = tex.get_size() * (piece / 32.0)
		var bob: float = (-U if int(_t * 2.5) % 2 == 0 else 0.0) if lit else 0.0
		var r := Rect2((Vector2(cx, cy + bob) - ts / 2.0).round(), ts)
		draw_texture_rect(tex, r, false, Color(dim, dim, dim, lerpf(0.6, 1.0, on)))
	# brilhinhos nos cantos do encaixe aceso (piscam em degraus, sem suavizar)
	if lit:
		var blink: bool = int(_t * 2.0) % 2 == 0
		var s: float = box / 2.0 + U * 3.0
		var c2: Color = C_GOLD_HI if blink else C_GOLD
		_px(cx - s, cy - s, U, U, c2)
		_px(cx + s - U, cy + s - U, U, U, c2)
		_px(cx + s - U, cy - s, U, U, C_GOLD if blink else C_GOLD_HI)
		_px(cx - s, cy + s - U, U, U, C_GOLD if blink else C_GOLD_HI)

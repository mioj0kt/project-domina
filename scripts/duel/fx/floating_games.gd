class_name FloatingGames
extends CanvasLayer

# Fundo do duelo contra o Irmão: vários jogos de damas acontecendo ao mesmo tempo,
# em tabuleiros-ilha que flutuam pelo cosmos atrás do tabuleiro principal. Cada um é
# um Board de verdade (sem Leis) jogando sozinho, lance a lance, com a peça pulando
# na diagonal. Quando um jogo acaba (ou arrasta demais), o tabuleiro recomeça.
# Três camadas de profundidade: os do fundo são menores, mais escuros e mais lentos.
#
# freeze(): todos os jogos param no lance em que estão e perdem a cor (a chegada
# "dele": o resto do mundo segura a respiração).

const BOARD_SIZES: Array = [Vector2i(6, 6), Vector2i(8, 8), Vector2i(6, 8), Vector2i(8, 6)]
const MAX_PLIES: int = 70
const HOP_T: float = 0.32

class Game extends RefCounted:
	var board: Board
	var pos: Vector2 = Vector2.ZERO     # centro na tela (px)
	var vel: Vector2 = Vector2.ZERO
	var cell: float = 16.0
	var depth: int = 0                  # 0 = perto ... 2 = longe
	var phase: float = 0.0
	var turn: int = Board.WHITE
	var wait: float = 0.0
	var plies: int = 0
	var anim: Dictionary = {}           # {"from","to","t","piece","captured"}
	var fade: float = 0.0               # 0..1 (aparece ao recomeçar)
	var lane_y: float = -1.0            # faixa fixa (perto/meio); -1 = vaga livre

var _games: Array = []
var _root: Node2D
var _rng := RandomNumberGenerator.new()
var _frozen: bool = false
var _t: float = 0.0
var _tint: Color = Color.WHITE

func _init() -> void:
	layer = -90
	follow_viewport_enabled = false

func _ready() -> void:
	_rng.randomize()   # cada duelo com o Irmão começa com os tabuleiros em outro lugar
	_root = Node2D.new()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.draw.connect(_draw_all)
	add_child(_root)
	var vp: Vector2 = _root.get_viewport_rect().size
	# 14 tabuleiros: 4 perto, 4 no meio, 6 longe, espalhados pela tela inteira
	var plan: Array = [2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 0, 0, 0, 0]
	var _lane_shift: int = _rng.randi() % 4
	var _dir_flip: float = 1.0 if _rng.randf() < 0.5 else -1.0
	for i in range(plan.size()):
		var g := Game.new()
		g.depth = plan[i]
		g.cell = [22.0, 16.0, 11.0][g.depth]
		var sp: float = [22.0, 13.0, 7.0][g.depth]
		if g.depth < 2:
			# os de perto e do meio passam em faixas por cima e por baixo do tabuleiro
			# (o miolo da tela é do duelo e das Leis), uns indo, outros voltando
			var lane: int = (i + _lane_shift) % 4
			var ly: float = [0.07, 0.885, 0.965, 0.885][lane] + _rng.randf_range(-0.015, 0.015)
			g.pos = Vector2(_rng.randf_range(0.0, 1.0) * vp.x, ly * vp.y)
			var dir: float = 1.0 if lane % 2 == 0 else -1.0
			g.vel = Vector2(dir * _dir_flip, 0.0) * sp * _rng.randf_range(0.85, 1.15)
			g.lane_y = g.pos.y
		else:
			g.pos = Vector2(_rng.randf_range(-0.05, 1.05) * vp.x, _rng.randf_range(0.05, 0.95) * vp.y)
			g.vel = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.35, 0.35)).normalized() * sp
		g.phase = _rng.randf() * TAU
		_reset_game(g)
		g.fade = 1.0
		g.wait = _rng.randf_range(0.0, 2.0)
		# adianta alguns lances para os jogos não começarem todos iguais
		for k in range(_rng.randi_range(0, 18)):
			_play_instant(g)
		_games.append(g)
	_games.sort_custom(func(a, b): return a.depth > b.depth)   # os de longe desenham primeiro

func freeze() -> void:
	_frozen = true
	for g in _games:
		if not g.anim.is_empty():
			_finish_anim(g)
	var tw := create_tween()
	tw.tween_method(func(v: Color): _tint = v, _tint, Color(0.42, 0.40, 0.46, 0.75), 1.6)

func _reset_game(g: Game) -> void:
	var s: Vector2i = BOARD_SIZES[_rng.randi() % BOARD_SIZES.size()]
	g.board = Board.new(s.x, s.y)
	g.board.is_simulation = true
	g.board.setup_match(Board.WHITE, Board.BLACK)
	g.turn = Board.WHITE
	g.plies = 0
	g.anim = {}
	g.fade = 0.0

func _pick_move(g: Game) -> Dictionary:
	var moves: Array = g.board.get_all_valid_moves(g.turn)
	if moves.is_empty():
		return {}
	# um pouco de "vontade": captura e coroação primeiro, senão qualquer lance
	var caps: Array = moves.filter(func(m): return m.get("is_capture", false))
	if not caps.is_empty():
		return caps[_rng.randi() % caps.size()]
	return moves[_rng.randi() % moves.size()]

func _play_instant(g: Game) -> void:
	var m: Dictionary = _pick_move(g)
	if m.is_empty():
		return
	g.board.make_move(m)
	g.turn = Board.BLACK if g.turn == Board.WHITE else Board.WHITE
	g.plies += 1

func _start_move(g: Game) -> void:
	var m: Dictionary = _pick_move(g)
	if m.is_empty() or g.plies >= MAX_PLIES:
		_reset_game(g)
		g.wait = 1.2
		return
	var from: Vector2i = m["from"]
	g.anim = {"from": from, "to": m["to"], "t": 0.0, "piece": g.board.grid[from.y][from.x], "move": m}

func _finish_anim(g: Game) -> void:
	var m: Dictionary = g.anim["move"]
	g.anim = {}
	if g.board.grid[m["from"].y][m["from"].x] == null:
		return
	g.board.make_move(m)
	# cadeia de capturas: continua com a mesma peça na mesma vez
	if m.get("is_capture", false):
		var more: Array = g.board.get_piece_captures(m["to"].y, m["to"].x).filter(func(mv): return mv.get("is_capture", false))
		if not more.is_empty() and not _frozen:
			var nx: Dictionary = more[0]
			g.anim = {"from": nx["from"], "to": nx["to"], "t": 0.0, "piece": g.board.grid[nx["from"].y][nx["from"].x], "move": nx}
			return
	g.turn = Board.BLACK if g.turn == Board.WHITE else Board.WHITE
	g.plies += 1
	g.wait = _rng.randf_range(0.5, 1.4) * (1.0 + 0.35 * g.depth)

func _process(delta: float) -> void:
	_t += delta
	var vp: Vector2 = _root.get_viewport_rect().size
	for g in _games:
		g.fade = minf(1.0, g.fade + delta * 0.8)
		var drift: float = 0.25 if _frozen else 1.0
		g.pos += g.vel * delta * drift
		var half: Vector2 = Vector2(g.board.cols, g.board.rows) * g.cell * 0.5 + Vector2(40, 40)
		if g.pos.x < -half.x:
			g.pos.x = vp.x + half.x
		elif g.pos.x > vp.x + half.x:
			g.pos.x = -half.x
		if g.lane_y >= 0.0:
			g.pos.y = g.lane_y
		elif g.pos.y < half.y * 0.5 or g.pos.y > vp.y - half.y * 0.5:
			g.vel.y = -g.vel.y
		if _frozen:
			continue
		if not g.anim.is_empty():
			g.anim["t"] = float(g.anim["t"]) + delta / HOP_T
			if float(g.anim["t"]) >= 1.0:
				_finish_anim(g)
		else:
			g.wait -= delta
			if g.wait <= 0.0:
				_start_move(g)
	_root.queue_redraw()

func _draw_all() -> void:
	for g in _games:
		_draw_game(g)

func _draw_game(g: Game) -> void:
	var b: Board = g.board
	var cell: float = g.cell
	var size: Vector2 = Vector2(b.cols, b.rows) * cell
	var bob: float = round(sin(_t * 0.6 + g.phase) * (3.0 - g.depth))
	var origin: Vector2 = (g.pos - size / 2.0 + Vector2(0, bob)).round()
	var shade: float = [0.9, 0.74, 0.56][g.depth]
	var a: float = g.fade * [1.0, 0.9, 0.75][g.depth]
	var col := Color(shade, shade * 0.95, shade, a) * _tint
	var u: float = maxf(2.0, round(cell / 5.0))   # "pixel" da rocha
	# rocha da ilha embaixo do tabuleiro (pixel, mais funda no meio)
	var w_px: int = int(size.x / u)
	for i in range(w_px):
		var d: float = 1.0 - absf(float(i) - w_px * 0.5 + 0.5) / (w_px * 0.5)
		var h: int = int(round(2.0 + 9.0 * pow(maxf(d, 0.0), 0.8))) + absi(hash(Vector2i(i, int(g.phase * 100.0)))) % 3
		for k in range(h):
			var f: float = float(k) / float(h)
			var rc := Color("5a4561") if f < 0.3 else (Color("3a2b41") if f < 0.7 else Color("241a2b"))
			_root.draw_rect(Rect2(origin + Vector2(i * u, size.y + k * u), Vector2(u, u)), rc * col)
	# moldura e casas (o mesmo plástico do tutorial)
	BoardSkin.draw_frame(_root, origin, b.rows, b.cols, cell, col, BoardSkin.SKIN_TUTORIAL)
	BoardSkin.draw_tiles(_root, origin, b.rows, b.cols, cell, col, col, BoardSkin.SKIN_TUTORIAL)
	# peças
	var moving: BoardPiece = g.anim.get("piece", null)
	for r in range(b.rows):
		for c in range(b.cols):
			var p: BoardPiece = b.grid[r][c]
			if p == null or p == moving or p.owner_team == Board.NEUTRAL:
				continue
			_draw_piece(p, origin + Vector2(c + 0.5, r + 0.5) * cell, cell, col)
	if moving != null:
		var fp: Vector2 = origin + (Vector2(g.anim["from"]) + Vector2(0.5, 0.5)) * cell
		var tp: Vector2 = origin + (Vector2(g.anim["to"]) + Vector2(0.5, 0.5)) * cell
		var t: float = clampf(float(g.anim["t"]), 0.0, 1.0)
		var p2: Vector2 = fp.lerp(tp, t) + Vector2(0, -sin(t * PI) * cell * 0.7)
		_draw_piece(moving, p2.round(), cell, col)

func _draw_piece(p: BoardPiece, center: Vector2, cell: float, col: Color) -> void:
	var tex: Texture2D = PieceSkin.texture(0 if p.owner_team == Board.WHITE else 1, p.is_king)
	if tex == null:
		return
	var s: float = cell * 0.86
	_root.draw_texture_rect(tex, Rect2(center - Vector2(s, s) / 2.0, Vector2(s, s)), false, col)

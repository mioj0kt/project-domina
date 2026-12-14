class_name DuelBossCosta
extends DuelBoss

# Chefe da Costa do Farol (O Velho Faroleiro): cada run sorteia UMA destas leis
# (RunManager.get_costa_boss_law_id). A maré do bioma (TideMod, pendurada no
# DuelBase) continua valendo no duelo do chefe. O topo do tabuleiro (fileira 0) é
# o lado do chefe.
#
#  - Maré Viva: a maré sobe até 3 colunas e a correnteza puxa depois de 1 jogada
#    na água (TideMod em modo forte, via _strong_tide).
#  - Destroços à Deriva: a maré vai até 4 colunas de cada lado (em vez de 2) e os
#    destroços de naufrágio (tronco, baú) boiam NA ÁGUA, acompanhando a maré: chegam
#    na beira da água (casa avisada antes) a cada DEBRIS_SPAWN_ROUNDS rodadas do chefe,
#    quando a maré sobe são levados 1 coluna para dentro (na diagonal, para continuar
#    nas casas escuras), quando ela desce voltam para fora, e somem se a água sumir
#    debaixo deles. Entre uma troca e outra, sobem/descem 2 fileiras ao longo da
#    beira. Bloqueiam a casa; pular por cima quebra o destroço (opcional, como as
#    árvores). Até DEBRIS_MAX de uma vez.
#    (Substituiu o Facho do Farol: a luz agora é do farol do mapa.)
#  - Âncora: a cada ANCHOR_INTERVAL jogadas, uma âncora cai numa peça sua (de
#    preferência comum e sem aliada encostada): ela fica presa (não anda nem
#    captura) até uma peça aliada parar colada nela na diagonal. Até 2 de uma vez.
#  - Caranguejos: 3 caranguejos neutros andam DE LADO (2 casas, mesma cor) a cada
#    rodada, bloqueando as casas; o que parar colado na diagonal numa peça comum
#    sua belisca: ela perde a próxima jogada.
#  - Tempestade: a cada STORM_EVERY rodadas cai um raio. Na rodada antes, uma
#    área 3x3 fica marcada (perto das suas peças); no fim da rodada
#    seguinte o raio cai numa casa dessa área (de preferência numa peça sua; nunca
#    numa do chefe, que sabe onde cai). A peça atingida fica atordoada por
#    STORM_STUN rodadas. Chove no tabuleiro inteiro o duelo todo.
#  - Vultos na Neblina: neblina cobre o tabuleiro e esconde as peças do chefe (como a
#    névoa da Coruja, mas fixa). O facho do farol ilumina 3 FILEIRAS e anda 1
#    fileira por rodada, indo e voltando; colada numa peça sua também enxerga.
#    Quando você captura, o facho pula para a fileira onde sua peça pousou.
#    No fim da rodada, um vulto (peça escondida do chefe) anda 1 casa no escuro.

const LAW_SPRING_TIDE := "spring_tide"
const LAW_DEBRIS := "debris"
const LAW_ANCHOR := "anchor"
const LAW_CRABS := "crabs"
const LAW_STORM := "storm"
const LAW_FOG := "fog_beam"
const COSTA_LAWS: Array = [LAW_SPRING_TIDE, LAW_DEBRIS, LAW_ANCHOR, LAW_CRABS, LAW_STORM, LAW_FOG]

const STORM_EVERY := 2             # rodadas do chefe entre um raio e outro
const STORM_STUN := 3              # rodadas que a peça atingida fica atordoada
const BEAM_HALF := 1               # facho = fileira do meio ± 1 (3 fileiras)
const FOG_STRENGTH := 0.7

const DEBRIS_FIRST_ROUND := 1      # rodadas do chefe (o tick só roda no turno dele)
const DEBRIS_SPAWN_ROUNDS := 2
const DEBRIS_MAX := 4
const DEBRIS_TIDE_MAX := 4
const ANCHOR_INTERVAL_PLIES := 6
const ANCHOR_FIRST_PLY := 3
const ANCHOR_MAX := 2
const CRAB_COUNT := 3
const CRAB_INTERVAL_PLIES := 2

var mover_team: int = 0
var _ply: int = 0
# Destroços: próxima chegada (casa da borda) e de que lado vem a próxima
var debris_next: Vector2i = Vector2i(-1, -1)
var _debris_side: int = 1
var debris_moves: Array = []
var _debris_rounds: int = 0
var _debris_tide_lv: int = 0        # nível da maré no último ajuste dos destroços
var debris_vdir: Dictionary = {}    # instance_id -> +1/-1 (sobe/desce ao longo da beira)
# Caranguejos: instance_id -> direção (+1 direita / -1 esquerda)
var crab_dirs: Dictionary = {}
# Última jogada dos caranguejos ([[de, para], ...]) para a animação
var crab_moves: Array = []
# Tempestade: centro da área marcada (3x3) do próximo raio, ou (-1, -1)
var storm_center: Vector2i = Vector2i(-1, -1)
var _storm_rounds: int = 0
# Vultos na Neblina: fileira do meio do facho e para onde ele anda (+1 desce / -1 sobe)
var beam_row: int = -1
var beam_dir: int = 1
var _pull_beam: bool = false
# Vultos na Neblina: peças do chefe que andaram no escuro [{piece, from, t_seen}].
# Piscam quando a luz chega nelas (CostaFx) e saem da lista.
var shadow_marks: Array = []

func _init() -> void:
	law_id = LAW_DEBRIS
	if RunManager != null:
		law_id = RunManager.get_costa_boss_law_id(COSTA_LAWS)

func _strong_tide() -> bool:
	return law_id == LAW_SPRING_TIDE

func _tide_max_level() -> int:
	return DEBRIS_TIDE_MAX if law_id == LAW_DEBRIS else -1

func setup(p_board: Board, p_human_team: int, p_ai_team: int, p_sudden_death_mgr: SuddenDeathManager) -> void:
	super.setup(p_board, p_human_team, p_ai_team, p_sudden_death_mgr)
	_ply = 0
	debris_next = Vector2i(-1, -1)
	_debris_side = 1 if randf() < 0.5 else -1
	debris_moves = []
	_debris_rounds = 0
	_debris_tide_lv = 0
	debris_vdir = {}
	crab_dirs = {}
	crab_moves = []
	storm_center = Vector2i(-1, -1)
	_storm_rounds = 0
	beam_row = -1
	beam_dir = 1 if randf() < 0.5 else -1
	_pull_beam = false
	shadow_marks.clear()

func apply_board_modifiers() -> void:
	board.night_boost_team = 0
	board.beacon_col = -1
	match law_id:
		LAW_DEBRIS:
			debris_next = _pick_debris_spot()
		LAW_CRABS:
			_place_crabs()
		LAW_FOG:
			beam_row = clampi(int(board.rows / 2.0) + (0 if beam_dir > 0 else -1), BEAM_HALF, board.rows - 1 - BEAM_HALF)

func get_enemy_fixed_rules() -> Array[RuleCard]:
	var rules: Array[RuleCard] = []
	match law_id:
		LAW_SPRING_TIDE:
			rules.append(RuleSpringTide.new())
		LAW_ANCHOR:
			rules.append(RuleAnchor.new())
		LAW_CRABS:
			rules.append(RuleCrabs.new())
		LAW_STORM:
			rules.append(RuleStorm.new())
		LAW_FOG:
			rules.append(RuleFogBeam.new())
		_:
			rules.append(RuleDebris.new())
	return rules

func advance_turn() -> Array:
	var events: Array = []
	_ply += 1
	match law_id:
		LAW_DEBRIS:
			# acompanha a maré a cada jogada; boia/chega só no fim da rodada (turno do chefe)
			events.append_array(_tick_debris(mover_team == ai_team))
		LAW_ANCHOR:
			events.append_array(_tick_anchors())
		LAW_CRABS:
			# só no fim do turno do chefe: o beliscão vale para a PRÓXIMA jogada sua
			if mover_team == ai_team:
				events.append_array(_tick_crabs())
		LAW_STORM:
			if mover_team == ai_team:
				events.append_array(_tick_storm())
		LAW_FOG:
			events.append_array(_tick_beam())
			# fim da rodada: com o facho já no lugar novo, um vulto anda no escuro
			if mover_team == ai_team:
				events.append_array(_tick_shadow())
	return events

func get_status_text() -> String:
	if board == null:
		return ""
	match law_id:
		LAW_DEBRIS:
			if tide != null and tide.level() <= 0:
				return "DESTROÇOS: ESPERANDO A MARÉ · " + tide.get_status_text()
			return "DESTROÇOS EM %d RODADA(S) · %s" % [_rounds_to_debris(), tide.get_status_text() if tide != null else ""]
		LAW_ANCHOR:
			return "ÂNCORA EM %d RODADA(S)" % _rounds_to_anchor()
		LAW_STORM:
			if storm_center.x >= 0:
				return "TEMPESTADE: O RAIO CAI NA ÁREA DA CHUVA NO FIM DA RODADA"
			return "TEMPESTADE: PRÓXIMO RAIO MARCADO EM %d RODADA(S)" % (1 if _storm_rounds % STORM_EVERY == 0 else STORM_EVERY - (_storm_rounds % STORM_EVERY) + 1)
		LAW_FOG:
			return "VULTOS NA NEBLINA: O FACHO ILUMINA AS FILEIRAS %d A %d" % [beam_row - BEAM_HALF + 1, beam_row + BEAM_HALF + 1]
	return tide.get_status_text() if tide != null else ""

func _rounds_to_anchor() -> int:
	var next: int = ANCHOR_FIRST_PLY
	while next <= _ply:
		next += ANCHOR_INTERVAL_PLIES
	return maxi(1, int(ceil((next - _ply) / 2.0)))

# --- Ajudantes ------------------------------------------------------------

func _is_real_piece(p: BoardPiece) -> bool:
	return p != Board.EMPTY and not p.is_tree and p.owner_team != Board.NEUTRAL

func _both_can_move() -> bool:
	return not board.get_all_valid_moves(human_team).is_empty() and not board.get_all_valid_moves(ai_team).is_empty()

func _has_ally_touching(pos: Vector2i, team: int, except: BoardPiece = null) -> bool:
	for d in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var q: Vector2i = pos + d
		if board.is_valid_pos(q.y, q.x):
			var p: BoardPiece = board.grid[q.y][q.x]
			if _is_real_piece(p) and p.owner_team == team and p != except:
				return true
	return false

# --- Destroços à Deriva ----------------------------------------------------

func debris_positions() -> Array:
	var out: Array = []
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and p.is_debris:
				out.append(Vector2i(c, r))
	return out

func _rounds_to_debris() -> int:
	var next: int = DEBRIS_FIRST_ROUND
	while next <= _debris_rounds:
		next += DEBRIS_SPAWN_ROUNDS
	return maxi(1, next - _debris_rounds)

func _debris_free(pos: Vector2i) -> bool:
	return board.is_valid_pos(pos.y, pos.x) and board.grid[pos.y][pos.x] == Board.EMPTY \
		and not board.scorched_tiles.has(pos) and not board.fire_tiles.has(pos)

# Casa na beira da água (lado alternado) onde chega o próximo destroço: casa escura
# livre nas fileiras do meio. (-1,-1) se a maré está seca.
func _pick_debris_spot() -> Vector2i:
	if tide == null:
		return Vector2i(-1, -1)
	for attempt in range(2):
		var side: int = _debris_side if attempt == 0 else -_debris_side
		var col: int = tide.front_col(side)
		if col < 0:
			continue
		var cand: Array = []
		for r in range(1, board.rows - 1):
			if (r + col) % 2 == 1 and _debris_free(Vector2i(col, r)):
				cand.append(Vector2i(col, r))
		if not cand.is_empty():
			_debris_side = side
			return cand[randi() % cand.size()]
	return Vector2i(-1, -1)

# Move a peça de `from` para `to` (se der) e registra para a animação.
func _debris_try(from: Vector2i, to: Vector2i, moves: Array) -> bool:
	if not _debris_free(to) or moves.any(func(m): return m[1] == to):
		return false
	var d: BoardPiece = board.grid[from.y][from.x]
	board.grid[from.y][from.x] = Board.EMPTY
	board.grid[to.y][to.x] = d
	if not _both_can_move():
		board.grid[to.y][to.x] = Board.EMPTY
		board.grid[from.y][from.x] = d
		return false
	moves.append([from, to])
	return true

func _tick_debris(end_of_round: bool) -> Array:
	var events: Array = []
	debris_moves = []
	var gone: Array = []
	var lv: int = tide.level() if tide != null else 0
	# 1) a maré mudou: leva os destroços junto (para dentro ao subir, para fora ao descer)
	if lv != _debris_tide_lv:
		var step: int = signi(lv - _debris_tide_lv)
		for _i in range(absi(lv - _debris_tide_lv)):
			var list: Array = debris_positions()
			# os mais à frente primeiro, para não travar os de trás
			list.sort_custom(func(a, b): return absf(a.x - board.cols / 2.0) * -step < absf(b.x - board.cols / 2.0) * -step)
			for pos in list:
				var inward: int = 1 if pos.x < board.cols / 2.0 else -1
				var dx: int = inward * step
				var moved: bool = false
				for dy in ([1, -1] if randf() < 0.5 else [-1, 1]):
					var to := Vector2i(pos.x + dx, pos.y + dy)
					if to.y < 1 or to.y > board.rows - 2:
						continue
					if not board.is_valid_pos(to.y, to.x):
						break
					if _debris_try(pos, to, debris_moves):
						moved = true
						break
				if not moved and step < 0 and not board.is_valid_pos(pos.y, pos.x + dx):
					board.grid[pos.y][pos.x] = Board.EMPTY   # saiu pela borda com a água
					gone.append(pos)
		_debris_tide_lv = lv
	# 2) destroço que ficou fora da água: a maré levou
	for pos in debris_positions():
		if not board.tide_water.has(pos):
			board.grid[pos.y][pos.x] = Board.EMPTY
			gone.append(pos)
	# 3) fim da rodada: boiam 2 fileiras ao longo da beira e chega um novo
	var spawned: Array = []
	if end_of_round:
		_debris_rounds += 1
		for pos in debris_positions():
			var d: BoardPiece = board.grid[pos.y][pos.x]
			var id: int = d.get_instance_id()
			var vd: int = int(debris_vdir.get(id, 1 if randf() < 0.5 else -1))
			var to := Vector2i(pos.x, pos.y + 2 * vd)
			if to.y < 1 or to.y > board.rows - 2 or not board.tide_water.has(to) or not _debris_free(to):
				vd = -vd
				to = Vector2i(pos.x, pos.y + 2 * vd)
			debris_vdir[id] = vd
			if to.y >= 1 and to.y <= board.rows - 2 and board.tide_water.has(to):
				_debris_try(pos, to, debris_moves)
		if lv > 0 and _debris_rounds >= DEBRIS_FIRST_ROUND and (_debris_rounds - DEBRIS_FIRST_ROUND) % DEBRIS_SPAWN_ROUNDS == 0 and debris_positions().size() < DEBRIS_MAX:
			var at: Vector2i = debris_next
			if at.x < 0 or not _debris_free(at) or not board.tide_water.has(at):
				at = _pick_debris_spot()
			if at.x >= 0:
				var nd := BoardPiece.make_debris(_debris_side)
				board.grid[at.y][at.x] = nd
				if _both_can_move():
					spawned.append(at)
					_debris_side = -_debris_side
				else:
					board.grid[at.y][at.x] = Board.EMPTY
	if spawned.size() > 0 or debris_next.x < 0 or not _debris_free(debris_next) or not board.tide_water.has(debris_next):
		debris_next = _pick_debris_spot()
	if not debris_moves.is_empty() or not spawned.is_empty() or not gone.is_empty():
		events.append({"type": "debris", "moves": debris_moves.duplicate(), "spawned": spawned, "gone": gone})
	return events

# --- Âncora -----------------------------------------------------------------

func anchored_positions() -> Array:
	var out: Array = []
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if _is_real_piece(p) and p.anchored:
				out.append(Vector2i(c, r))
	return out

func _tick_anchors() -> Array:
	var events: Array = []
	# soltura: uma aliada parada colada na diagonal iça a âncora
	for pos in anchored_positions():
		var p: BoardPiece = board.grid[pos.y][pos.x]
		if _has_ally_touching(pos, p.owner_team, p):
			p.anchored = false
			events.append({"type": "anchor_free", "pos": pos})
	if _ply < ANCHOR_FIRST_PLY or (_ply - ANCHOR_FIRST_PLY) % ANCHOR_INTERVAL_PLIES != 0:
		return events
	if anchored_positions().size() >= ANCHOR_MAX:
		return events
	var best := Vector2i(-1, -1)
	var best_score: float = -999.0
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if not _is_real_piece(p) or p.owner_team != human_team or p.anchored:
				continue
			var pos := Vector2i(c, r)
			var score: float = randf() * 1.5
			if not _has_ally_touching(pos, human_team):
				score += 3.0
			if p.is_king:
				score += 1.0
			# mais adiantada = mais perigosa para o chefe
			score += float(board.rows - 1 - r) * 0.3
			if score > best_score:
				best_score = score
				best = pos
	if best.x < 0:
		return events
	var target: BoardPiece = board.grid[best.y][best.x]
	target.anchored = true
	if board.get_all_valid_moves(human_team).is_empty():
		target.anchored = false   # nunca trava o jogador
		return events
	events.append({"type": "anchor", "pos": best})
	return events

# --- Caranguejos ------------------------------------------------------------

func crab_positions() -> Array:
	var out: Array = []
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and p.is_crab:
				out.append(Vector2i(c, r))
	return out

func _place_crabs() -> void:
	var cand: Array = []
	var mid: int = int(board.rows / 2.0)
	for r in range(mid - 1, mid + 1):
		for c in range(board.cols):
			if (r + c) % 2 == 1 and board.grid[r][c] == Board.EMPTY:
				cand.append(Vector2i(c, r))
	cand.shuffle()
	var placed: Array = []
	for pos in cand:
		if placed.size() >= CRAB_COUNT:
			break
		if placed.any(func(q): return absi(q.x - pos.x) < 2 and q.y == pos.y):
			continue
		var crab := BoardPiece.make_crab()
		board.grid[pos.y][pos.x] = crab
		crab_dirs[crab.get_instance_id()] = 1 if randf() < 0.5 else -1
		placed.append(pos)

func _crab_free(pos: Vector2i) -> bool:
	return board.is_valid_pos(pos.y, pos.x) and board.grid[pos.y][pos.x] == Board.EMPTY \
		and not board.scorched_tiles.has(pos) and not board.fire_tiles.has(pos)

func _tick_crabs() -> Array:
	var events: Array = []
	crab_moves = []
	for pos in crab_positions():
		var crab: BoardPiece = board.grid[pos.y][pos.x]
		var id: int = crab.get_instance_id()
		var dir: int = int(crab_dirs.get(id, 1))
		var to := Vector2i(pos.x + 2 * dir, pos.y)
		if not _crab_free(to):
			dir = -dir
			to = Vector2i(pos.x + 2 * dir, pos.y)
		crab_dirs[id] = dir
		if not _crab_free(to):
			continue
		board.grid[pos.y][pos.x] = Board.EMPTY
		board.grid[to.y][to.x] = crab
		if not _both_can_move():
			board.grid[to.y][to.x] = Board.EMPTY
			board.grid[pos.y][pos.x] = crab
			continue
		crab_moves.append([pos, to])
	if not crab_moves.is_empty():
		events.append({"type": "crabs", "moves": crab_moves.duplicate()})
	# beliscão: no máximo uma peça comum do jogador por caranguejo
	for cpos in crab_positions():
		for d in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var q: Vector2i = cpos + d
			if not board.is_valid_pos(q.y, q.x):
				continue
			var p: BoardPiece = board.grid[q.y][q.x]
			if _is_real_piece(p) and p.owner_team == human_team and not p.is_king and p.rooted_turns <= 0:
				p.rooted_turns = 1
				p.pinched = true
				if board.get_all_valid_moves(human_team).is_empty():
					p.rooted_turns = 0
					p.pinched = false
					continue
				events.append({"type": "crab_pinch", "pos": q, "crab": cpos})
				break
	return events


# --- Tempestade -------------------------------------------------------------

# Casas escuras da área 3x3 marcada para o raio.
func storm_area() -> Array:
	var out: Array = []
	if storm_center.x < 0 or board == null:
		return out
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var q := storm_center + Vector2i(dx, dy)
			if board.is_valid_pos(q.y, q.x) and (q.x + q.y) % 2 == 1:
				out.append(q)
	return out

func _tick_storm() -> Array:
	var events: Array = []
	_storm_rounds += 1
	if storm_center.x >= 0:
		# o raio: uma peça sua na área, se houver; senão uma casa vazia; nunca o chefe
		var mine: Array = []
		var empty: Array = []
		for q in storm_area():
			var p: BoardPiece = board.grid[q.y][q.x]
			if p == Board.EMPTY:
				empty.append(q)
			elif _is_real_piece(p) and p.owner_team == human_team:
				mine.append(q)
		var target := Vector2i(-1, -1)
		if not mine.is_empty():
			target = mine[randi() % mine.size()]
		elif not empty.is_empty():
			target = empty[randi() % empty.size()]
		var hit: bool = false
		if target.x >= 0:
			var tp: BoardPiece = board.grid[target.y][target.x]
			if _is_real_piece(tp) and tp.owner_team == human_team:
				tp.rooted_turns = maxi(tp.rooted_turns, STORM_STUN)
				tp.stunned = true
				hit = true
				if board.get_all_valid_moves(human_team).is_empty():
					tp.rooted_turns = 0   # nunca deixa o jogador sem jogada
					tp.stunned = false
					hit = false
		events.append({"type": "storm_strike", "pos": target, "hit": hit, "area": storm_area()})
		storm_center = Vector2i(-1, -1)
		return events
	if _storm_rounds % STORM_EVERY == 1 or STORM_EVERY == 1:
		storm_center = _pick_storm_center()
		if storm_center.x >= 0:
			events.append({"type": "storm_cloud", "center": storm_center, "area": storm_area()})
	return events

# A área marcada fica em cima de uma peça sua (sorteada) e não sai do tabuleiro.
func _pick_storm_center() -> Vector2i:
	var mine: Array = []
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if _is_real_piece(p) and p.owner_team == human_team:
				mine.append(Vector2i(c, r))
	if mine.is_empty():
		return Vector2i(-1, -1)
	var at: Vector2i = mine[randi() % mine.size()]
	return Vector2i(clampi(at.x, 1, board.cols - 2), clampi(at.y, 1, board.rows - 2))

# --- Vultos na Neblina ---------------------------------------------------------------

func beam_rows() -> Array:
	var out: Array = []
	if beam_row < 0 or board == null:
		return out
	for r in range(beam_row - BEAM_HALF, beam_row + BEAM_HALF + 1):
		if r >= 0 and r < board.rows:
			out.append(r)
	return out

func beam_next_row() -> int:
	if beam_row < 0 or board == null:
		return -1
	var nxt: int = beam_row + beam_dir
	if nxt < BEAM_HALF or nxt > board.rows - 1 - BEAM_HALF:
		nxt = beam_row - beam_dir
	return nxt

func on_piece_captured(captured_piece: BoardPiece) -> void:
	super.on_piece_captured(captured_piece)
	if law_id == LAW_FOG:
		_pull_beam = true

func _tick_beam() -> Array:
	var events: Array = []
	if beam_row < 0:
		return events
	# sua captura puxa o facho para a fileira onde a peça pousou
	if mover_team == human_team and _pull_beam:
		_pull_beam = false
		var lm: BoardPiece = board.last_moved_piece
		for r in range(board.rows):
			for c in range(board.cols):
				if lm != null and board.grid[r][c] == lm:
					var to_row: int = clampi(r, BEAM_HALF, board.rows - 1 - BEAM_HALF)
					if to_row != beam_row:
						beam_row = to_row
						events.append({"type": "beam_pull", "row": r})
		return events
	# fim da rodada (turno do chefe): o facho anda uma fileira
	if mover_team == ai_team:
		var nxt: int = beam_row + beam_dir
		if nxt < BEAM_HALF or nxt > board.rows - 1 - BEAM_HALF:
			beam_dir = -beam_dir
			nxt = beam_row + beam_dir
		beam_row = nxt
	return events

# Vultos na Neblina: no fim da rodada, UMA peça escondida do chefe anda uma casa
# na diagonal para a frente, numa casa vazia e também escondida (fora do facho e
# longe das suas peças, então nunca acontece na sua frente). Não captura, não vira
# Dama (nunca pisa na última fileira) e não deixa ninguém sem jogada.
func _tick_shadow() -> Array:
	var fwd: int = 1 if board.human_team_color != ai_team else -1
	var last_row: int = board.rows - 1 if fwd > 0 else 0
	var cands: Array = []
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if not _is_real_piece(p) or p.owner_team != ai_team or p.is_crab:
				continue
			if p.rooted_turns > 0 or p.frozen or p.anchored:
				continue
			var pos := Vector2i(c, r)
			if fog_strength(pos) <= 0.0:
				continue
			for dx in [-1, 1]:
				var to: Vector2i = pos + Vector2i(dx, fwd)
				if to.y == last_row or not _crab_free(to) or fog_strength(to) <= 0.0:
					continue
				cands.append([pos, to])
	cands.shuffle()
	for cand in cands:
		var from: Vector2i = cand[0]
		var to2: Vector2i = cand[1]
		var piece: BoardPiece = board.grid[from.y][from.x]
		board.grid[to2.y][to2.x] = piece
		board.grid[from.y][from.x] = Board.EMPTY
		if _both_can_move():
			shadow_marks.append({"piece": piece, "from": from, "t_seen": -1.0})
			return [{"type": "shadow_move", "from": from, "to": to2}]
		board.grid[from.y][from.x] = piece
		board.grid[to2.y][to2.x] = Board.EMPTY
	return []

func has_fog() -> bool:
	return law_id == LAW_FOG and beam_row >= 0

func fog_strength(pos: Vector2i) -> float:
	if not has_fog():
		return super.fog_strength(pos)
	if abs(pos.y - beam_row) <= BEAM_HALF:
		return 0.0
	# colada numa peça sua também enxerga
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var q: Vector2i = pos + Vector2i(dx, dy)
			if board.is_valid_pos(q.y, q.x):
				var p: BoardPiece = board.grid[q.y][q.x]
				if p != Board.EMPTY and p.owner_team == human_team and not p.is_tree:
					return 0.0
	return FOG_STRENGTH

func fog_color() -> Color:
	if has_fog():
		return Color(0.42, 0.48, 0.66)   # bruma azulada, de noite
	return super.fog_color()

class_name DuelBossArquivo
extends DuelBoss

# Chefe do Arquivo das Horas (O Cronista): cada run sorteia UMA destas leis
# (RunManager.get_arquivo_boss_law_id). O mecanismo do bioma (GearMod: engrenagem,
# estantes e ampulheta, pendurado no DuelBase) continua valendo no duelo do chefe.
#
#  - Errata: a cada ERRATA_INTERVAL jogadas, o Cronista risca UMA Lei sua: ela sai
#    do jogo por ERRATA_PLIES jogadas e volta depois (aparece riscada no painel).
#  - Página Virada: a cada PAGE_INTERVAL jogadas, duas fileiras do meio (com uma
#    entre elas, para cada peça continuar numa casa escura) trocam de lugar com as
#    peças em cima. Avisada 2 jogadas antes.
#  - Voltar Uma Página: a última peça do chefe que você capturou fica marcada; a
#    cada REWIND_INTERVAL jogadas ela volta para a casa onde estava (se estiver
#    livre). Capturar outra troca a marca.
#  - Ponteiros: dois ponteiros giram em volta do centro do tabuleiro (o grande a
#    cada turno do chefe, o pequeno a cada 3). No fim do turno do chefe, as peças
#    suas embaixo de um ponteiro perdem a próxima jogada.
#  - O Tempo Escorre: uma ampulheta do Cronista ao lado do tabuleiro. A cada turno
#    seu SEM captura, 1/4 da areia escorre; com 4/4 ele ganha um turno extra e a
#    ampulheta volta a encher. Capturar vira a ampulheta (zera).
#  - Silêncio na Biblioteca: a cada SILENCE_EVERY rodadas o Cronista faz "shh!":
#    por 1 rodada ninguém joga carta (usa Board.silenced_turns, o mesmo da carta
#    Silêncio). Avisado no status.

const LAW_ERRATA := "errata"
const LAW_PAGE_TURN := "page_turn"
const LAW_REWIND := "rewind_page"
const LAW_CLOCK := "clock_hands"
const LAW_TIME_DRAIN := "time_drain"
const LAW_SILENCE := "library_silence"
const ARQUIVO_LAWS: Array = [LAW_ERRATA, LAW_PAGE_TURN, LAW_REWIND, LAW_CLOCK, LAW_TIME_DRAIN, LAW_SILENCE]
const SAND_STEPS := 4              # quartos da ampulheta até o turno extra
const SILENCE_EVERY := 3           # rodadas do chefe entre um "shh!" e outro

const ERRATA_INTERVAL_PLIES := 6
const ERRATA_FIRST_PLY := 4
const ERRATA_PLIES := 4
const PAGE_INTERVAL_PLIES := 8
const PAGE_WARN_PLIES := 2
const REWIND_INTERVAL_PLIES := 6
const REWIND_WARN_PLIES := 2
const SMALL_HAND_EVERY := 3

var mover_team: int = 0
var _ply: int = 0
# Errata
var errata_rule: RuleCard = null
var errata_left: int = 0
# Página Virada
var page_rows: Array = []        # [a, b] marcadas para trocar
# Voltar Uma Página
var rewind_piece: BoardPiece = null
var rewind_pos: Vector2i = Vector2i(-1, -1)
var _ai_snapshot: Dictionary = {}   # instance_id -> [peça, casa]
# Ponteiros: 8 direções (0 = cima, sentido horário, 45° cada)
var big_hand: int = 0
var small_hand: int = 3
var _ai_turns: int = 0
# O Tempo Escorre: quartos de areia que já escorreram (0..SAND_STEPS)
var sand: int = 0
var _player_captured: bool = false
# Silêncio na Biblioteca: rodadas do chefe contadas
var _silence_rounds: int = 0

func _init() -> void:
	law_id = LAW_PAGE_TURN
	if RunManager != null:
		law_id = RunManager.get_arquivo_boss_law_id(ARQUIVO_LAWS)

func setup(p_board: Board, p_human_team: int, p_ai_team: int, p_sudden_death_mgr: SuddenDeathManager) -> void:
	super.setup(p_board, p_human_team, p_ai_team, p_sudden_death_mgr)
	_ply = 0
	errata_rule = null
	errata_left = 0
	page_rows = []
	rewind_piece = null
	rewind_pos = Vector2i(-1, -1)
	big_hand = randi() % 8
	small_hand = (big_hand + 4) % 8
	_ai_turns = 0
	sand = 0
	_player_captured = false
	_silence_rounds = 0
	# uma Errata que ficou pendurada de um duelo interrompido não pode sobrar
	if RunManager != null:
		for r in RunManager.active_rules:
			r.erratum = false

func apply_board_modifiers() -> void:
	board.night_boost_team = 0
	_ai_snapshot = _snapshot(ai_team)

func get_enemy_fixed_rules() -> Array[RuleCard]:
	var rules: Array[RuleCard] = []
	match law_id:
		LAW_ERRATA:
			rules.append(RuleErrata.new())
		LAW_REWIND:
			rules.append(RuleRewindPage.new())
		LAW_CLOCK:
			rules.append(RuleClockHands.new())
		LAW_TIME_DRAIN:
			rules.append(RuleTimeDrain.new())
		LAW_SILENCE:
			rules.append(RuleLibrarySilence.new())
		_:
			rules.append(RulePageTurn.new())
	return rules

func advance_turn() -> Array:
	var events: Array = []
	_ply += 1
	match law_id:
		LAW_ERRATA:
			events.append_array(_tick_errata())
		LAW_PAGE_TURN:
			events.append_array(_tick_page())
		LAW_REWIND:
			events.append_array(_tick_rewind())
		LAW_CLOCK:
			if mover_team == ai_team:
				events.append_array(_tick_clock())
		LAW_TIME_DRAIN:
			if mover_team == human_team:
				events.append_array(_tick_sand())
		LAW_SILENCE:
			if mover_team == ai_team:
				events.append_array(_tick_silence())
	return events

func get_status_text() -> String:
	if board == null:
		return ""
	match law_id:
		LAW_ERRATA:
			if errata_rule != null:
				return "ERRATA: %s RISCADA (%d RODADA(S))" % [errata_rule.name.to_upper(), int(ceil(errata_left / 2.0))]
			return "ERRATA EM %d RODADA(S)" % _rounds_to_first(ERRATA_FIRST_PLY, ERRATA_INTERVAL_PLIES)
		LAW_PAGE_TURN:
			return "PÁGINA VIRA EM %d RODADA(S)" % _rounds_to(PAGE_INTERVAL_PLIES)
		LAW_REWIND:
			if rewind_piece != null:
				return "VOLTA UMA PÁGINA EM %d RODADA(S)" % _rounds_to(REWIND_INTERVAL_PLIES)
		LAW_CLOCK:
			return "PONTEIROS: FUJA DA LINHA DELES"
		LAW_TIME_DRAIN:
			return "O TEMPO ESCORRE: %d/%d · CAPTURE PARA VIRAR A AMPULHETA" % [sand, SAND_STEPS]
		LAW_SILENCE:
			var left: int = SILENCE_EVERY - (_silence_rounds % SILENCE_EVERY)
			return "SILÊNCIO NA BIBLIOTECA EM %d RODADA(S)" % left
	return gears.get_status_text() if gears != null else ""

func _rounds_to(interval: int) -> int:
	var left: int = interval - (_ply % interval)
	return maxi(1, int(ceil(left / 2.0)))

func _rounds_to_first(first: int, interval: int) -> int:
	var next: int = first
	while next <= _ply:
		next += interval
	return maxi(1, int(ceil((next - _ply) / 2.0)))

func plies_to(interval: int) -> int:
	return interval - (_ply % interval)

# --- Ajudantes ------------------------------------------------------------

func _is_real_piece(p: BoardPiece) -> bool:
	return p != Board.EMPTY and not p.is_tree and p.owner_team != Board.NEUTRAL

func _both_can_move() -> bool:
	return not board.get_all_valid_moves(human_team).is_empty() and not board.get_all_valid_moves(ai_team).is_empty()

func _snapshot(team: int) -> Dictionary:
	var out: Dictionary = {}
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if _is_real_piece(p) and p.owner_team == team:
				out[p.get_instance_id()] = [p, Vector2i(c, r)]
	return out

# --- Errata -----------------------------------------------------------------

func _tick_errata() -> Array:
	var events: Array = []
	if errata_rule != null:
		errata_left -= 1
		if errata_left <= 0:
			var back: RuleCard = errata_rule
			errata_rule = null
			back.erratum = false
			if board.rule_pipeline != null and not board.rule_pipeline.active_rules.has(back):
				board.rule_pipeline.add_rule_unchecked(back)
			events.append({"type": "errata_end", "name": back.name})
		return events
	if _ply < ERRATA_FIRST_PLY or (_ply - ERRATA_FIRST_PLY) % ERRATA_INTERVAL_PLIES != 0:
		return events
	if board.rule_pipeline == null:
		return events
	var cands: Array = []
	for r in board.rule_pipeline.active_rules:
		if r.boss_law or r.scope == RuleCard.Scope.AI_ONLY:
			continue
		if RunManager != null and not RunManager.active_rules.has(r):
			continue   # só as Leis que o jogador trouxe
		cands.append(r)
	if cands.is_empty():
		return events
	var pick: RuleCard = cands[randi() % cands.size()]
	board.rule_pipeline.active_rules.erase(pick)
	pick.erratum = true
	errata_rule = pick
	errata_left = ERRATA_PLIES
	events.append({"type": "errata", "name": pick.name, "id": pick.id})
	return events

# Fim do duelo (vitória/derrota no meio da Errata): a Lei volta inteira.
func restore_errata() -> void:
	if errata_rule != null:
		errata_rule.erratum = false
		errata_rule = null

# --- Página Virada ----------------------------------------------------------

func _pick_page_rows() -> Array:
	var mid: int = int(board.rows / 2.0)
	var options: Array = [[mid - 2, mid], [mid - 1, mid + 1]]
	options.shuffle()
	for o in options:
		if o[0] >= 1 and o[1] <= board.rows - 2:
			return o
	return []

func _tick_page() -> Array:
	var events: Array = []
	var left: int = plies_to(PAGE_INTERVAL_PLIES)
	if left == PAGE_WARN_PLIES and page_rows.is_empty():
		page_rows = _pick_page_rows()
		if not page_rows.is_empty():
			events.append({"type": "page_warn", "rows": page_rows.duplicate()})
	if _ply % PAGE_INTERVAL_PLIES == 0:
		if page_rows.is_empty():
			page_rows = _pick_page_rows()
		if page_rows.is_empty():
			return events
		var a: int = page_rows[0]
		var b: int = page_rows[1]
		var moves: Array = []
		var row_a: Array = []
		var row_b: Array = []
		for c in range(board.cols):
			row_a.append(board.grid[a][c])
			row_b.append(board.grid[b][c])
		for c in range(board.cols):
			board.grid[a][c] = row_b[c]
			board.grid[b][c] = row_a[c]
			if row_a[c] != Board.EMPTY:
				moves.append([Vector2i(c, a), Vector2i(c, b)])
			if row_b[c] != Board.EMPTY:
				moves.append([Vector2i(c, b), Vector2i(c, a)])
		if not _both_can_move():
			for c in range(board.cols):
				board.grid[a][c] = row_a[c]
				board.grid[b][c] = row_b[c]
			moves = []
		events.append({"type": "page_turn", "rows": page_rows.duplicate(), "moves": moves})
		page_rows = []
	return events

# --- Voltar Uma Página ------------------------------------------------------

func _tick_rewind() -> Array:
	var events: Array = []
	# peças do chefe que sumiram na jogada do jogador = capturadas por ele
	var now: Dictionary = _snapshot(ai_team)
	if mover_team == human_team:
		for id in _ai_snapshot:
			if not now.has(id):
				rewind_piece = _ai_snapshot[id][0]
				rewind_pos = _ai_snapshot[id][1]
	_ai_snapshot = now
	if _ply % REWIND_INTERVAL_PLIES == 0 and rewind_piece != null:
		if board.grid[rewind_pos.y][rewind_pos.x] == Board.EMPTY and not board.scorched_tiles.has(rewind_pos):
			rewind_piece.anchored = false
			rewind_piece.rooted_turns = 0
			rewind_piece.frozen = false
			board.grid[rewind_pos.y][rewind_pos.x] = rewind_piece
			events.append({"type": "rewind_page", "pos": rewind_pos})
			_ai_snapshot = _snapshot(ai_team)
		rewind_piece = null
		rewind_pos = Vector2i(-1, -1)
	return events

func rewind_warning() -> bool:
	return rewind_piece != null and plies_to(REWIND_INTERVAL_PLIES) <= REWIND_WARN_PLIES

# --- Ponteiros --------------------------------------------------------------

static func hand_dir(idx: int) -> Vector2:
	var a: float = deg_to_rad(float(idx % 8) * 45.0)
	return Vector2(sin(a), -cos(a))

# Casas que o ponteiro cobre (amostragem ao longo da linha a partir do centro).
func hand_tiles(idx: int, big: bool) -> Array:
	if board == null:
		return []
	var center := Vector2(board.cols / 2.0, board.rows / 2.0)
	var length: float = float(maxi(board.rows, board.cols)) / 2.0 * (1.0 if big else 0.62)
	var d: Vector2 = hand_dir(idx)
	var out: Array = []
	var t: float = 0.35
	while t <= length:
		var p: Vector2 = center + d * t + Vector2(-0.01, -0.01)
		var cell := Vector2i(floori(p.x), floori(p.y))
		if board.is_valid_pos(cell.y, cell.x) and not out.has(cell):
			out.append(cell)
		t += 0.25
	return out

func _tick_clock() -> Array:
	var events: Array = []
	_ai_turns += 1
	big_hand = (big_hand + 1) % 8
	if _ai_turns % SMALL_HAND_EVERY == 0:
		small_hand = (small_hand + 1) % 8
	var hit: Array = []
	for cell in hand_tiles(big_hand, true) + hand_tiles(small_hand, false):
		var p: BoardPiece = board.grid[cell.y][cell.x]
		if _is_real_piece(p) and p.owner_team == human_team and p.rooted_turns <= 0 and not hit.has(cell):
			p.rooted_turns = 1
			p.clocked = true
			hit.append(cell)
	if not hit.is_empty() and board.get_all_valid_moves(human_team).is_empty():
		# nunca trava o jogador: solta a última até sobrar jogada
		while not hit.is_empty() and board.get_all_valid_moves(human_team).is_empty():
			var last: Vector2i = hit.pop_back()
			board.grid[last.y][last.x].rooted_turns = 0
			board.grid[last.y][last.x].clocked = false
	events.append({"type": "clock", "big": big_hand, "small": small_hand, "hit": hit})
	return events


# --- O Tempo Escorre --------------------------------------------------------

func on_piece_captured(captured_piece: BoardPiece) -> void:
	super.on_piece_captured(captured_piece)
	if law_id == LAW_TIME_DRAIN:
		_player_captured = true

func _tick_sand() -> Array:
	var events: Array = []
	if _player_captured:
		_player_captured = false
		if sand > 0:
			events.append({"type": "sand_reset", "from": sand})
			sand = 0
		return events
	sand += 1
	if sand >= SAND_STEPS:
		sand = 0
		events.append({"type": "sand_full"})
	else:
		events.append({"type": "sand_drop", "level": sand})
	return events

# --- Silêncio na Biblioteca -------------------------------------------------

func _tick_silence() -> Array:
	var events: Array = []
	_silence_rounds += 1
	if _silence_rounds % SILENCE_EVERY != 0:
		return events
	# o jogador perde o próximo turno de cartas; o chefe, o dele (o 2 é porque o
	# turno do chefe que acabou agora ainda desconta 1 no fim da rodada)
	board.silenced_turns[human_team] = maxi(int(board.silenced_turns.get(human_team, 0)), 1)
	board.silenced_turns[ai_team] = maxi(int(board.silenced_turns.get(ai_team, 0)), 2)
	events.append({"type": "silence"})
	return events

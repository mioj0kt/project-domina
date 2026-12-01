class_name SuddenDeathManager
extends Node2D

signal sudden_death_triggered()
signal match_finished_by_points(won: bool, message: String)

# true só na chamada de check_conditions()/process_turn_end() que ATIVA a
# Morte Súbita pela primeira vez — quem chama pode conferir isso logo
# depois e aguardar (await) a resolução de qualquer Lei associada, em vez
# de confiar só no sinal (sinais não fazem quem emite esperar handlers
# assíncronos terminarem, o que deixava a IA jogar antes da animação
# de moedas da Lei do Empate Impossível acabar).
var just_triggered: bool = false

# Anti-impasse (SÓ NO CHEFE, quando stall_only = true): sobraram poucas peças (ou só Damas) e ninguém captura há várias
# jogadas — a IA foge e o duelo nunca acabaria. Liga a Morte Súbita (pontos).
# Os limites crescem com o tabuleiro (configure): num tabuleiro maior as peças levam
# mais tempo para se alcançar, então o impasse demora mais para ser declarado.
#   6x6: 10 / 18 rodadas · 8x8: 12 / 21 · 10x10: 14 / 24 · 12x12: 16 / 28
var stall_plies: int = 24            # jogadas seguidas sem mudar o nº de peças
var stall_long_plies: int = 42       # sem captura por tanto tempo = impasse com QUALQUER nº de peças
var stall_max_pieces: int = 6        # só vale com no máximo isso de peças no tabuleiro...
# ...ou quando TODAS as peças restantes são Damas (qualquer quantidade).
# true = as outras condições (1 peça restante, nova Dama) NÃO ligam a Morte
# Súbita; só o impasse liga. Usado pelo Chefe, que pede eliminação total.
var stall_only: bool = false
# true se a Morte Súbita atual foi ligada pelo impasse (main.gd mostra o aviso IMPASSE).
var triggered_by_stall: bool = false
var _stall_plies: int = 0
var _last_piece_total: int = -1

var max_turns: int = 10
var is_active: bool = false
var turns_left: int = 6
var initial_kings_count: int = 0
# Pausa: quantos fechamentos de turno ainda NÃO descontam o relógio.
var pause_ticks: int = 0
# Quantas peças restantes (de UM lado) ligam a Morte Súbita. Padrão 1; a Lei Pavio Curto sobe.
var trigger_threshold: int = 1
# Carta Hora H: pede para a Morte Súbita ligar na próxima checagem (logo após o efeito).
var forced_start: bool = false
# Valor de uma Dama na contagem final, por lado (Lei Dama Dourada sobe o do jogador).
var human_king_value: int = 3
var ai_king_value: int = 3

# Preenchidos pelo main: contagem visual dos pontos no fim da Morte Súbita.
var tally_view: ScoreTallyView = null
var tally_board_offset: Vector2 = Vector2.ZERO
var tally_cell_size: float = 64.0

func reset() -> void:
	is_active = false
	turns_left = max_turns
	initial_kings_count = 0
	pause_ticks = 0
	trigger_threshold = 1
	forced_start = false
	human_king_value = 3
	ai_king_value = 3
	_stall_plies = 0
	_last_piece_total = -1
	triggered_by_stall = false
	_refresh_view()

func configure(max_dim: int = 8) -> void:
	max_turns = max(4, max_dim + 2)
	turns_left = max_turns
	# impasse: (lado do tabuleiro + 4) rodadas com poucas peças; 1,75x isso com qualquer nº
	stall_plies = 2 * (max_dim + 4)
	stall_long_plies = int(round(stall_plies * 1.75))
	stall_max_pieces = maxi(4, max_dim - 2)

# Guarda quantas Damas já existem quando a partida começa (Realeza, Guarda Real...).
# Só Dama ACIMA desse número conta como "nova Dama" e liga a Morte Súbita.
func snapshot_initial_kings(board: Board) -> void:
	initial_kings_count = _count_total_kings(board)

func start_immediately() -> void:
	is_active = true
	turns_left = max_turns
	just_triggered = true
	sudden_death_triggered.emit()
	_refresh_view()

func _count_total_kings(board: Board) -> int:
	# Damas "isentas" (Lei da Guarda Real) não contam: senão a Dama inicial
	# do inimigo ativaria a Morte Súbita logo no começo.
	var total = 0
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and p.is_king and not p.sd_exempt:
				total += 1
	return total

# count_turn=false (jogadas de bônus): não soma jogada na contagem de impasse.
func check_conditions(board: Board, human_team: int, ai_team: int, count_turn: bool = true) -> void:
	if is_active:
		return

	var human_count = board.count_pieces(human_team)
	var ai_count = board.count_pieces(ai_team)
	var current_kings = _count_total_kings(board)

	var new_king_promoted = current_kings > initial_kings_count

	var triggered: bool = false
	if not stall_only:
		triggered = (human_count >= 1 and human_count <= trigger_threshold) or (ai_count >= 1 and ai_count <= trigger_threshold) or new_king_promoted
	if forced_start:
		forced_start = false
		triggered = true
	# O anti-impasse só existe no Chefe (stall_only); duelos normais seguem as
	# regras de sempre (1 peça restante / nova Dama).
	if stall_only and not triggered and count_turn and _update_stall(board, human_count + ai_count - _count_inert_men(board)):
		triggered = true
		triggered_by_stall = true
	if triggered:
		is_active = true
		turns_left = max_turns
		just_triggered = true
		sudden_death_triggered.emit()
		_refresh_view()

# Peças "congeladas": homens (não Damas) parados na última fileira sem nenhum
# movimento ou captura (ex.: encurraladas na borda por peças ou casas bloqueadas).
# Ficam na borda, ninguém consegue capturá-las e elas não jogam mais, então não
# podem contar como "peças em jogo" no anti-impasse (senão o duelo nunca fecha).
func _count_inert_men(board: Board) -> int:
	var n: int = 0
	for r in [0, board.rows - 1]:
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p == Board.EMPTY or p.is_tree or p.is_king:
				continue
			var promo_row: int = 0 if p.owner_team == board.human_team_color else board.rows - 1
			if r != promo_row:
				continue
			if board.get_piece_moves(r, c).is_empty() and board.get_piece_captures(r, c).is_empty():
				n += 1
	return n

# Conta jogadas seguidas sem captura (o total de peças não muda). Devolve true
# quando o impasse justifica ligar a Morte Súbita. Fora do tutorial.
func _update_stall(board: Board, total: int) -> bool:
	if total != _last_piece_total:
		_last_piece_total = total
		_stall_plies = 0
		return false
	_stall_plies += 1
	if TutorialManager != null and TutorialManager.is_active:
		return false
	if _stall_plies < stall_plies:
		return false
	if total <= stall_max_pieces:
		return true
	# Fallback: muitas peças e homens ainda em campo, mas ninguém captura há muito
	# tempo (ex.: poucas Damas inimigas fugindo de um exército que não as alcança).
	if _stall_plies >= stall_long_plies:
		return true
	# Muitas peças, mas só Damas em campo (fora as congeladas): também é impasse.
	var only_kings: bool = true
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and not p.is_tree and not p.is_king:
				var frozen: bool = (r == 0 or r == board.rows - 1) and board.get_piece_moves(r, c).is_empty() and board.get_piece_captures(r, c).is_empty() and r == (0 if p.owner_team == board.human_team_color else board.rows - 1)
				if not frozen:
					only_kings = false
	return only_kings

# Assíncrona: aguarde (await) — a contagem visual roda antes do resultado.
# count_turn=false: jogada de bônus (passo extra, turno extra ainda por vir) —
# pode LIGAR a Morte Súbita, mas não desconta o relógio.
func process_turn_end(board: Board, human_team: int, ai_team: int, count_turn: bool = true) -> bool:
	check_conditions(board, human_team, ai_team, count_turn)

	if not is_active or not count_turn:
		return false

	if pause_ticks > 0:
		pause_ticks -= 1
		_refresh_view()
		return false

	turns_left -= 1
	_refresh_view()

	if turns_left <= 0:
		await _resolve_points(board, human_team, ai_team)
		return true

	return false

# Carta Pausa: congela o relógio pelos próximos `ticks` fechamentos de turno
# (2 = uma rodada: o seu turno e o da IA) e mostra a pausa NA HORA no contador
# e nas bordas, sem esperar o próximo fechamento de turno.
# Carta Hora H.
func request_start() -> void:
	forced_start = true

# Carta Corte no Relógio: tira turnos (sempre sobra pelo menos 1).
func shorten(turns: int) -> void:
	turns_left = maxi(1, turns_left - turns)
	_refresh_view()

# Carta Prorrogação / Lei Tempo Emprestado: soma turnos ao relógio.
func extend(turns: int) -> void:
	turns_left += turns
	max_turns = maxi(max_turns, turns_left)
	_refresh_view()

# Várias Pausas no mesmo turno se SOMAM (2 cartas = 2 rodadas congeladas).
func apply_pause(ticks: int) -> void:
	pause_ticks += ticks
	_refresh_view()

func _resolve_points(board: Board, human_team: int, ai_team: int) -> void:
	var human_score = 0
	var ai_score = 0

	if tally_view != null:
		tally_view.human_king_value = human_king_value
		tally_view.ai_king_value = ai_king_value
		var res: Dictionary = await tally_view.play(board, tally_board_offset, tally_cell_size, human_team, ai_team)
		human_score = res["human"]
		ai_score = res["ai"]
		var won_v = human_score >= ai_score
		var t_v = "MORTE SUBITA ENCERRADA!\n"
		match_finished_by_points.emit(won_v, t_v + ("VITORIA POR PONTOS (%d x %d)" if won_v else "DERROTA POR PONTOS (%d x %d)") % [human_score, ai_score])
		return

	for r in range(board.rows):
		for c in range(board.cols):
			var piece: BoardPiece = board.grid[r][c]
			if piece != Board.EMPTY:
				var val = 1
				if piece.is_king:
					val = human_king_value if piece.owner_team == human_team else ai_king_value
				if piece.owner_team == human_team:
					human_score += val
				elif piece.owner_team == ai_team:
					ai_score += val

	var won = human_score >= ai_score
	var title = "MORTE SUBITA ENCERRADA!\n"
	var msg = title + ("VITORIA POR PONTOS (%d x %d)" if won else "DERROTA POR PONTOS (%d x %d)") % [human_score, ai_score]
	
	match_finished_by_points.emit(won, msg)

# Atualiza o contador na tela (SuddenDeathView, criado pelo main).
var view: SuddenDeathView = null
func _refresh_view() -> void:
	if view != null:
		view.set_state(is_active, turns_left, max_turns, pause_ticks > 0, int(ceil(pause_ticks / 2.0)))

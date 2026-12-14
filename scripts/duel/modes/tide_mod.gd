class_name TideMod
extends RefCounted

# Costa do Farol: A MARÉ. Fica pendurada no DuelBase (`tide`) em todo duelo comum
# e forte da Costa, e vale para os dois lados:
#
#  - A água sobe e desce pelas BORDAS LATERAIS: nível 0 (seco) -> 1 coluna de cada
#    lado -> 2 colunas -> 1 -> 0 ..., trocando a cada TIDE_INTERVAL_PLIES jogadas.
#    Antes de subir, as casas que vão alagar mostram espuma (aviso de 2 jogadas).
#  - Casa alagada (Board.tide_water): peça COMUM ali não captura (está nadando).
#    A Dama nada normalmente.
#  - Correnteza: peça comum que termina DUAS jogadas seguidas do seu time na água é
#    puxada uma casa na diagonal para o meio (se a casa estiver livre; nunca para as
#    fileiras de coroação).
#  - Cartas na garrafa (Board.tide_pools; antes eram poças de ouro): quem pousa
#    na casa pega a garrafa e ganha uma carta aleatória na mão (os dois lados).
#  - Nunca deixa um lado sem jogada (desfaz a correnteza se for o caso).

const TIDE_INTERVAL_PLIES: int = 6
const LEVELS: Array[int] = [0, 1, 2, 1]
const POOLS: int = 2   # garrafas por duelo

var board: Board
var human_team: int = Board.WHITE
var ai_team: int = Board.BLACK
var max_level: int = 2           # Maré Viva (lei do chefe) sobe até 3
var current_after: int = 2       # jogadas do time na água até a correnteza puxar
var _ply: int = 0
var _phase: int = 0
var _soak: Dictionary = {}       # instance_id -> jogadas do time terminadas na água
var low_tide_plies: int = 0       # Maré Baixa (carta): água recolhida por N jogadas

# strong: Maré Viva (sobe até 3 e a correnteza puxa depois de 1 jogada).
# max_lv >= 0 força o nível máximo (Destroços à Deriva: a maré vai até 4 colunas).
func setup(p_board: Board, p_human: int, p_ai: int, strong: bool = false, max_lv: int = -1) -> void:
	board = p_board
	human_team = p_human
	ai_team = p_ai
	_ply = 0
	_phase = 0
	if strong:
		max_level = 3
		current_after = 1
	if max_lv >= 0:
		max_level = max_lv
	_apply_level()
	_place_pools()

func level() -> int:
	if low_tide_plies > 0:
		return 0
	return mini(_levels()[_phase % _levels().size()], max_level)

# Maré Baixa: a água some na hora e não volta por `plies` jogadas.
func force_low_tide(plies: int) -> void:
	low_tide_plies = maxi(low_tide_plies, plies)
	_soak.clear()
	_apply_level()

func next_level() -> int:
	return mini(_levels()[(_phase + 1) % _levels().size()], max_level)

func _levels() -> Array:
	# sobe de 1 em 1 até o máximo e desce de volta (0,1,2,1 / 0,1,2,3,2,1 / 0,1,2,3,4,3,2,1)
	if max_level <= 2:
		return LEVELS
	var out: Array = []
	for i in range(max_level + 1):
		out.append(i)
	for i in range(max_level - 1, 0, -1):
		out.append(i)
	return out

# Coluna da beira da água (a mais para dentro que está alagada) de um lado: -1 = seco.
func front_col(side: int) -> int:
	var lv: int = mini(level(), int(board.cols / 2.0) - 1)
	if lv <= 0:
		return -1
	return lv - 1 if side < 0 else board.cols - lv

func plies_to_change() -> int:
	return TIDE_INTERVAL_PLIES - (_ply % TIDE_INTERVAL_PLIES)

func get_status_text() -> String:
	if low_tide_plies > 0:
		return "MARÉ BAIXA: %d RODADA(S)" % int(ceil(low_tide_plies / 2.0))
	var n: int = int(ceil(plies_to_change() / 2.0))
	if next_level() > level():
		return "MARÉ: SOBE EM %d RODADA(S)" % n
	if next_level() < level():
		return "MARÉ: BAIXA EM %d RODADA(S)" % n
	return "MARÉ"

# Colunas alagadas no nível `lv`.
func columns_for(lv: int) -> Array:
	var out: Array = []
	for i in range(mini(lv, int(board.cols / 2.0) - 1)):
		out.append(i)
		out.append(board.cols - 1 - i)
	return out

# Casas que vão alagar na próxima troca (para a espuma de aviso).
func warning_tiles() -> Array:
	var out: Array = []
	if next_level() <= level() or plies_to_change() > 2:
		return out
	var now: Array = columns_for(level())
	for c in columns_for(next_level()):
		if now.has(c):
			continue
		for r in range(board.rows):
			out.append(Vector2i(c, r))
	return out

# Peças que a correnteza vai puxar na próxima jogada do time delas (para a seta).
func soaked_pieces() -> Dictionary:
	var out: Dictionary = {}
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and int(_soak.get(p.get_instance_id(), 0)) >= current_after - 1 and board.tide_water.has(Vector2i(c, r)) and not p.is_king and p.buoy_turns <= 0 and not p.is_tree:
				out[Vector2i(c, r)] = true
	return out

func _apply_level() -> void:
	board.tide_water.clear()
	for c in columns_for(level()):
		for r in range(board.rows):
			board.tide_water[Vector2i(c, r)] = true

func _place_pools() -> void:
	board.tide_pools.clear()
	var cand: Array = []
	for r in range(2, board.rows - 2):
		for c in range(2, board.cols - 2):
			if (r + c) % 2 == 1 and board.grid[r][c] == Board.EMPTY:
				cand.append(Vector2i(c, r))
	cand.shuffle()
	for i in range(mini(POOLS, cand.size())):
		board.tide_pools[cand[i]] = true

func _is_team_piece(p: BoardPiece) -> bool:
	return p != Board.EMPTY and not p.is_tree and (p.owner_team == Board.WHITE or p.owner_team == Board.BLACK)

func _free(pos: Vector2i) -> bool:
	if pos.x < 0 or pos.x >= board.cols or pos.y < 1 or pos.y > board.rows - 2:
		return false
	return board.grid[pos.y][pos.x] == Board.EMPTY and not board.scorched_tiles.has(pos) and not board.fire_tiles.has(pos)

# Chamado UMA vez por jogada, depois da jogada de `mover`. Devolve eventos:
# {"type": "pool", "pos", "team"} / {"type": "current", "moves"} /
# {"type": "tide", "level", "rising"}.
func advance(mover: int) -> Array:
	var events: Array = []
	# garrafas: quem do time que jogou está em cima de uma
	for pos in board.tide_pools.keys():
		var p: BoardPiece = board.grid[pos.y][pos.x]
		if _is_team_piece(p) and p.owner_team == mover:
			board.tide_pools.erase(pos)
			events.append({"type": "pool", "pos": pos, "team": mover})
	# correnteza: conta as jogadas do time que terminaram na água
	var moves: Array = []
	var seen: Dictionary = {}
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if not _is_team_piece(p) or p.owner_team != mover:
				continue
			var id: int = p.get_instance_id()
			seen[id] = true
			if p.is_king or p.buoy_turns > 0 or not board.tide_water.has(Vector2i(c, r)):
				_soak.erase(id)
				continue
			_soak[id] = int(_soak.get(id, 0)) + 1
			if int(_soak[id]) < current_after or p.rooted_turns > 0 or p.frozen:
				continue
			var dx: int = 1 if c < board.cols / 2.0 else -1
			var back: int = 1 if p.owner_team == human_team else -1   # para trás do dono (seguro)
			for dy in [back, -back]:
				var to := Vector2i(c + dx, r + dy)
				if _free(to) and not moves.any(func(m): return m[1] == to):
					moves.append([Vector2i(c, r), to])
					_soak.erase(id)
					break
	if not moves.is_empty():
		var pieces: Array = []
		for mv in moves:
			pieces.append(board.grid[mv[0].y][mv[0].x])
			board.grid[mv[0].y][mv[0].x] = Board.EMPTY
		for i in range(moves.size()):
			board.grid[moves[i][1].y][moves[i][1].x] = pieces[i]
		if board.get_all_valid_moves(human_team).is_empty() or board.get_all_valid_moves(ai_team).is_empty():
			for mv in moves:
				board.grid[mv[1].y][mv[1].x] = Board.EMPTY
			for i in range(moves.size()):
				board.grid[moves[i][0].y][moves[i][0].x] = pieces[i]
			moves = []
		else:
			events.append({"type": "current", "moves": moves})
	# a maré troca de nível (a Maré Baixa segura a água recolhida)
	if low_tide_plies > 0:
		low_tide_plies -= 1
		_ply += 1
		if low_tide_plies == 0:
			_apply_level()
			if level() > 0:
				events.append({"type": "tide", "level": level(), "rising": true})
		return events
	_ply += 1
	if _ply % TIDE_INTERVAL_PLIES == 0:
		var before: int = level()
		_phase += 1
		_apply_level()
		if level() != before:
			events.append({"type": "tide", "level": level(), "rising": level() > before})
	return events

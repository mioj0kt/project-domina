class_name PieceLife
extends RefCounted

# Vida das peças no tabuleiro (visto de cima). O sprite nunca muda: só a
# escala e um deslocamento de poucos pixels.
#  1. Pegar e pousar: a peça selecionada cresce um pouco (chega perto da
#     câmera); ao pousar, dá um "tum" (encolhe e volta).
#  2. Vizinhos: quando uma peça é destruída, as peças das 8 casas em volta dão
#     um tremidinho para longe dela.
#  3. Ameaçada: peça do jogador que pode ser capturada no próximo lance treme
#     de leve de vez em quando, cada uma no seu tempo.

const SELECT_SCALE := 0.08
const LAND_DUR := 0.26
const LAND_SQUASH := 0.12
const NEIGHBOR_DUR := 0.55
const NEIGHBOR_PUSH := 5.0      # empurrão máximo, em pixels de arte
const NEIGHBOR_SQUASH := 0.08
const THREAT_PERIOD := 2.4
const THREAT_BURST := 0.32
const THREAT_REFRESH := 0.2

var _sel: Dictionary = {}       # pos -> 0..1 (suavizado)
var _land: Dictionary = {}      # pos -> segundos desde o pouso
var _shake: Dictionary = {}     # pos -> {"t": seg, "dir": Vector2}
var _threat: Dictionary = {}    # pos -> true
var _threat_clock: float = 0.0
var _time: float = 0.0

func update(delta: float, host: Node) -> void:
	_time += delta
	# seleção suavizada
	var sel: Vector2i = host.selected_tile
	if sel.x >= 0 and not _sel.has(sel):
		_sel[sel] = 0.0
	for p in _sel.keys():
		var target: float = 1.0 if p == sel else 0.0
		_sel[p] = move_toward(_sel[p], target, delta * 9.0)
		if _sel[p] <= 0.0 and p != sel:
			_sel.erase(p)
	for p in _land.keys():
		_land[p] += delta
		if _land[p] >= LAND_DUR:
			_land.erase(p)
	for p in _shake.keys():
		_shake[p]["t"] += delta
		if _shake[p]["t"] >= NEIGHBOR_DUR:
			_shake.erase(p)
	_threat_clock -= delta
	if _threat_clock <= 0.0:
		_threat_clock = THREAT_REFRESH
		_refresh_threats(host)

func _refresh_threats(host: Node) -> void:
	_threat.clear()
	if host.board == null or host.is_game_over:
		return
	if "moving_piece_tile" in host and host.moving_piece_tile.x >= 0:
		return
	for m in host.board.get_all_valid_moves(host.ai_team):
		if not m.get("is_capture", false):
			continue
		var cp = m.get("captured", null)
		if cp is Vector2i:
			var piece = host.board.grid[cp.y][cp.x]
			if piece != Board.EMPTY and piece.owner_team == host.human_team and not piece.is_tree:
				_threat[cp] = true

func landed(pos: Vector2i) -> void:
	_land[pos] = 0.0

func shake_around(pos: Vector2i) -> void:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			if _land.has(pos + Vector2i(dx, dy)):
				continue   # quem acabou de pousar já tem o próprio "tum"
			_shake[pos + Vector2i(dx, dy)] = {"t": 0.0, "dir": Vector2(dx, dy).normalized()}

func scale_of(pos: Vector2i) -> float:
	var s: float = 1.0
	if _sel.has(pos):
		var k: float = _sel[pos]
		s += SELECT_SCALE * (k * k * (3.0 - 2.0 * k))
	if _land.has(pos):
		var u: float = _land[pos] / LAND_DUR
		# 0.88 no toque -> passa um pouco de 1 -> assenta
		s *= 1.0 - LAND_SQUASH * cos(u * 1.5 * PI) * (1.0 - u)
	if _shake.has(pos):
		var v: float = _shake[pos]["t"] / NEIGHBOR_DUR
		s *= 1.0 - NEIGHBOR_SQUASH * maxf(0.0, 1.0 - v * 3.0)
	return s

func offset_of(pos: Vector2i, cell: float) -> Vector2:
	var px: float = maxf(1.0, roundf(cell / 40.0))
	var off := Vector2.ZERO
	if _shake.has(pos):
		# empurrão para longe da casa destruída e volta quicando uma vez
		var v: float = _shake[pos]["t"] / NEIGHBOR_DUR
		var w: float
		if v < 0.15:
			w = sin(v / 0.15 * PI * 0.5)
		else:
			var q: float = (v - 0.15) / 0.85
			w = cos(q * PI * 2.0) * pow(1.0 - q, 1.5)
		off += _shake[pos]["dir"] * roundf(w * NEIGHBOR_PUSH) * px
	if _threat.has(pos) and not _sel.has(pos):
		var ph: float = fposmod(float(pos.x) * 0.37 + float(pos.y) * 0.61, 1.0)
		var c: float = fposmod(_time / THREAT_PERIOD + ph, 1.0) * THREAT_PERIOD
		if c < THREAT_BURST:
			off.x += (1.0 if int(c * 30.0) % 2 == 0 else -1.0) * px
	return off

class_name TileMarks
extends RefCounted

# Linguagem visual comum dos efeitos do tabuleiro (ver claude/canais-visuais-tabuleiro.md):
#   CHÃO   -> pinta a casa (cada bioma desenha o seu)
#   ZONA   -> só o CONTORNO do grupo de casas + mini-ícone da Lei no canto (outline_group / zone_icon)
#   OBJETO -> sprite em pé (peças-obstáculo)
#   ESTADO -> selo na peça
#   AVISO  -> cantoneiras pulsando (warn)
# E o "foco por Lei": passar o mouse numa Lei acende as casas dela e escurece o resto.

const DANGER := Color(1.0, 0.3, 0.22)

static func now() -> float:
	return Time.get_ticks_msec() / 1000.0

static func _px_w(cell: float) -> float:
	return maxf(2.0, round(cell / 26.0 * 2.0))

# Contorno de um grupo de casas: só as arestas que não encostam em outra casa do grupo.
static func outline_group(ci: CanvasItem, tiles, off: Vector2, cell: float, col: Color, width: float = -1.0) -> void:
	var tile_set: Dictionary = {}
	for p in tiles:
		tile_set[p] = true
	var w: float = _px_w(cell) if width < 0.0 else width
	for p in tile_set.keys():
		var x0: float = off.x + p.x * cell
		var y0: float = off.y + p.y * cell
		var x1: float = x0 + cell
		var y1: float = y0 + cell
		if not tile_set.has(p + Vector2i(0, -1)):
			ci.draw_rect(Rect2(x0, y0, cell, w), col)
		if not tile_set.has(p + Vector2i(0, 1)):
			ci.draw_rect(Rect2(x0, y1 - w, cell, w), col)
		if not tile_set.has(p + Vector2i(-1, 0)):
			ci.draw_rect(Rect2(x0, y0, w, cell), col)
		if not tile_set.has(p + Vector2i(1, 0)):
			ci.draw_rect(Rect2(x1 - w, y0, w, cell), col)

# Aviso: cantoneiras pulsando nos 4 cantos da casa (nunca preenche).
static func warn(ci: CanvasItem, rect: Rect2, col: Color, speed: float = 4.0, arm_k: float = 0.22) -> void:
	var pulse: float = 0.5 + 0.5 * sin(now() * speed)
	var c := col
	c.a = col.a * (0.6 + 0.4 * pulse)
	var w: float = _px_w(rect.size.x)
	var arm: float = rect.size.x * (arm_k + 0.04 * pulse)
	var l: float = rect.position.x + w
	var t: float = rect.position.y + w
	var r: float = rect.end.x - w
	var b: float = rect.end.y - w
	for corner in [[l, t, 1.0, 1.0], [r, t, -1.0, 1.0], [l, b, 1.0, -1.0], [r, b, -1.0, -1.0]]:
		var x: float = corner[0]
		var y: float = corner[1]
		var sx: float = corner[2]
		var sy: float = corner[3]
		ci.draw_rect(Rect2(Vector2(minf(x, x + sx * arm), y - w / 2.0), Vector2(arm, w)), c)
		ci.draw_rect(Rect2(Vector2(x - w / 2.0, minf(y, y + sy * arm)), Vector2(w, arm)), c)

# Mini-ícone da Lei no canto de cima à esquerda da casa (liga a casa à carta).
static func zone_icon(ci: CanvasItem, rule, rect: Rect2, _col: Color) -> void:
	if rule == null:
		return
	# o emblema redondo do canto da carta (front_<categoria>.png), o mesmo que o jogador vê na Lei
	var slug: String = "boss" if rule.boss_law else RuleCard.get_category_slug(rule.category)
	var path: String = "res://assets/sprites/rules/front_%s.png" % slug
	if not ResourceLoader.exists(path):
		return
	var t: Texture2D = load(path)
	var s: float = round(rect.size.x * 0.36)
	var r := Rect2((rect.position + Vector2(rect.size.x * 0.05, rect.size.y * 0.05)).round(), Vector2(s, s))
	ci.draw_texture_rect_region(t, r, Rect2(9, 8, 27, 27))

# ---------------------------------------------------------------------------
# Foco por Lei
# ---------------------------------------------------------------------------
# Casas ligadas a uma Lei (por id). Vazio = a Lei não tem casa própria (aí o foco
# não escurece nada).
static func tiles_for_rule(rule_id: String, board: Board, host) -> Array:
	var out: Array = []
	if board == null:
		return out
	var duel = host.current_duel if host != null and "current_duel" in host else null
	# no Irmão a Lei pode ser a segunda copiada: usa o modo que tem essa Lei
	if host != null and host.has_method("law_duel_with") and host.law_duel_with(rule_id) != null:
		duel = host.law_duel_with(rule_id)
	match rule_id:
		# ---- Leis de jogador/inimigo com casas próprias
		"sacred_zone", "power_center":
			for r in range(board.rows):
				for c in range(board.cols):
					if board.is_center_tile(r, c):
						out.append(Vector2i(c, r))
		"trail", "inferno":
			out.append_array(board.fire_tiles.keys())
		# ---- Leis que mexem em peças: acende as peças afetadas
		"shield", "mourning":
			out = _pieces(board, func(p): return p.shield_turns > 0)
		"short_fuse":
			out = _pieces(board, func(p): return p.fuse)
		"golden_queen", "ascension_law":
			out = _pieces(board, func(p): return p.is_king)
		# ---- Floresta
		"frog_devourer":
			if duel is DuelBoss:
				out.append_array(duel.hazard_tiles)
		"fireflies":
			out.append_array(board.firefly_tiles.keys())
			out.append_array(board.lit_tiles.keys())
		"vines":
			out.append_array(board.vine_tiles.keys())
		"hungry_roots":
			out = _pieces(board, func(p): return p.rooted_turns > 0)
		"closing_forest":
			out = _pieces(board, func(p): return p.is_tree and not p.is_crab and not p.is_shelf)
		# ---- Deserto
		"scorching_sun":
			out.append_array(board.sun_tiles.keys())
		"quicksand":
			out.append_array(board.quicksand_tiles.keys())
		"hourglass":
			out.append_array(board.hourglass_tiles.keys())
		"cacti":
			out = _pieces(board, func(p): return p.is_cactus)
		"sarcophagi":
			out = _pieces(board, func(p): return p.is_sarcophagus or p.is_mummy)
		# ---- Mina
		"ricochet":
			out.append_array(board.crystal_tiles.keys())
		"rails":
			for line in board.rail_lines:
				out.append_array(line.get("cells", []))
		"nuggets":
			out.append_array(board.nugget_tiles.keys())
		# ---- Cume
		"ice":
			out.append_array(board.ice_tiles.keys())
		"avalanche":
			out.append_array(board.snow_tiles.keys())
			if duel != null and "avalanche_lanes" in duel:
				for lane in duel.avalanche_lanes:
					out.append_array(lane)
		"frost":
			out = _pieces(board, func(p): return p.frost > 0 or p.frozen)
		"thin_air":
			out = _pieces(board, func(p): return p.winded)
		"rope":
			for pair in board.rope_pairs:
				for rp in pair:
					var at: Vector2i = _find_piece(board, rp)
					if at != Vector2i(-1, -1):
						out.append(at)
		"polar":
			out = _pieces(board, func(p): return p.polar_shield)
			if duel != null and "polar_row" in duel and int(duel.polar_row) >= 0:
				for c in range(board.cols):
					out.append(Vector2i(c, int(duel.polar_row)))
		# ---- Caldeira
		"anvil", "foundry":
			out.append_array(board.anvil_tiles.keys())
		"lava_flow":
			out.append_array(board.lava_tiles.keys())
			out.append_array(board.flow_tiles.keys())
			if duel is DuelBossCaldeira:
				out.append_array(duel.flow_next_tiles())
		"boiling_cauldron":
			out.append_array(board.ember_tiles.keys())
			if duel is DuelBossCaldeira:
				out.append_array(duel.cauldron_targets)
		"hammer":
			if duel is DuelBossCaldeira and duel.hammer_pos != Vector2i(-1, -1):
				out.append(duel.hammer_pos)
		"crown_price":
			if board.crown_price_team != 0:
				out = _pieces(board, func(p): return p.owner_team == board.crown_price_team and p.is_king)
		# ---- Costa
		"spring_tide":
			out.append_array(board.tide_water.keys())
			out.append_array(board.tide_pools.keys())
		"debris":
			out = _pieces(board, func(p): return p.is_debris)
			if duel is DuelBossCosta and duel.debris_next.x >= 0:
				out.append(duel.debris_next)
		"anchor":
			out = _pieces(board, func(p): return p.anchored)
		"crabs":
			out = _pieces(board, func(p): return p.is_crab or p.pinched)
		"storm":
			out = _pieces(board, func(p): return p.stunned)
			if duel is DuelBossCosta:
				out.append_array(duel.storm_area())
		"fog_beam":
			if duel is DuelBossCosta:
				for row in duel.beam_rows():
					for c in range(board.cols):
						out.append(Vector2i(c, int(row)))
		# ---- Arquivo
		"page_turn":
			if duel is DuelBossArquivo:
				for row in duel.page_rows:
					for c in range(board.cols):
						out.append(Vector2i(c, int(row)))
		"clock_hands":
			if duel is DuelBossArquivo:
				out.append_array(duel.hand_tiles(duel.big_hand, true))
				out.append_array(duel.hand_tiles(duel.small_hand, false))
				out.append_array(_pieces(board, func(p): return p.clocked))
		"rewind_page":
			if duel is DuelBossArquivo and duel.rewind_piece != null and duel.rewind_pos != Vector2i(-1, -1):
				out.append(duel.rewind_pos)
	# Lei de chefe sem regra própria acima (ex.: Lampião, Desabamento, Tempestade de
	# Areia): as casas que o chefe marcou para o próximo efeito.
	if duel != null and "law_id" in duel and String(duel.law_id) == rule_id and "telegraph_tiles" in duel:
		out.append_array(duel.telegraph_tiles)
	if rule_id == "lantern" and duel != null and "lantern_flash_tiles" in duel:
		out.append_array(duel.lantern_flash_tiles)
	if rule_id == "cave_in":
		out.append_array(board.cracked_tiles.keys())
	if rule_id in ["avalanche", "cave_in", "sandstorm"] and "telegraph_tiles" in board:
		out.append_array(board.telegraph_tiles)
	return out

static func _pieces(board: Board, pred: Callable) -> Array:
	var out: Array = []
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and pred.call(p):
				out.append(Vector2i(c, r))
	return out

static func _find_piece(board: Board, piece) -> Vector2i:
	for r in range(board.rows):
		for c in range(board.cols):
			if board.grid[r][c] == piece:
				return Vector2i(c, r)
	return Vector2i(-1, -1)

# Escurece o tabuleiro fora das casas da Lei em foco e contorna as dela.
static func draw_focus(ci: CanvasItem, tiles: Array, board: Board, off: Vector2, cell: float, col: Color) -> void:
	if tiles.is_empty():
		return
	var tile_set: Dictionary = {}
	for p in tiles:
		tile_set[p] = true
	for r in range(board.rows):
		for c in range(board.cols):
			if not tile_set.has(Vector2i(c, r)):
				ci.draw_rect(Rect2(off.x + c * cell, off.y + r * cell, cell, cell), Color(0.02, 0.02, 0.05, 0.42))
	var pulse: float = 0.5 + 0.5 * sin(now() * 5.0)
	var cc := col
	cc.a = 0.75 + 0.25 * pulse
	outline_group(ci, tile_set.keys(), off, cell, cc, _px_w(cell) * 1.5)

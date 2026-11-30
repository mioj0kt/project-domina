class_name ArquivoFx
extends RefCounted

# Desenho do Arquivo das Horas no tabuleiro (chamado pelo BoardRenderer): o
# mecanismo (GearMod: engrenagem, estantes, ampulheta) em todo duelo do bioma e as
# leis do Cronista no duelo do chefe. Sprites de biomas/arquivo (26 px = 1 casa).

const TAB := "res://assets/sprites/biomas/arquivo/tabuleiro/"
const PERIGOS := "res://assets/sprites/biomas/arquivo/perigos/"
const C_BRASS := Color8(200, 150, 42)
const C_BRASS_HI := Color8(224, 184, 74)
const C_BRASS_DK := Color8(138, 100, 32)
const PAGE_ANIM_MS := 600.0

static func tex(path: String) -> Texture2D:
	return MineBossFx.tex(path)

static func now() -> float:
	return Time.get_ticks_msec() / 1000.0

static func cell_rect(off: Vector2, cell: float, pos: Vector2i) -> Rect2:
	return Rect2(off.x + pos.x * cell, off.y + pos.y * cell, cell, cell)

static func _blit(ci: CanvasItem, t: Texture2D, center: Vector2, cell: float, alpha: float = 1.0) -> void:
	if t == null:
		return
	var k: float = cell / 26.0
	var sz: Vector2 = t.get_size() * k
	ci.draw_texture_rect(t, Rect2((center - sz / 2.0).round(), sz.round()), false, Color(1, 1, 1, alpha))

static func _duel(host) -> DuelBossArquivo:
	if host != null and host.current_duel is DuelBossArquivo:
		return host.current_duel
	return null

static func _gears(host) -> GearMod:
	if host != null and host.current_duel != null and "gears" in host.current_duel:
		return host.current_duel.gears
	return null

# ---------------------------------------------------------------------------
# Camada de baixo
# ---------------------------------------------------------------------------
static func draw_under(ci: CanvasItem, host, board: Board, off: Vector2, cell: float) -> void:
	var gm: GearMod = _gears(host)
	if gm != null:
		_draw_rails(ci, board, off, cell)
		_draw_gear_block(ci, gm, off, cell)
	# ampulheta (a areia passando)
	for pos in board.hourglass_tiles.keys():
		var i: int = int(now() * 1.5) % 3
		_blit(ci, tex(TAB + "ampulheta/ampulheta_%d.png" % (i + 1)), cell_rect(off, cell, pos).get_center() + Vector2(0, -cell * 0.04), cell)
	var duel := _duel(host)
	if duel == null:
		return
	match duel.law_id:
		DuelBossArquivo.LAW_PAGE_TURN:
			_draw_page_rows(ci, duel, board, off, cell)
		DuelBossArquivo.LAW_CLOCK:
			_draw_clock_tiles(ci, duel, off, cell)

# Trilho de latão por onde cada estante desliza (a coluna inteira dela).
static func _draw_rails(ci: CanvasItem, board: Board, off: Vector2, cell: float) -> void:
	var u: float = maxf(2.0, floorf(cell / 22.0))
	var cols: Dictionary = {}
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and p.is_shelf:
				cols[c] = true
	for c in cols.keys():
		var x0: float = off.x + c * cell
		for dx in [cell * 0.3, cell * 0.7]:
			var x: float = roundf(x0 + dx - u / 2.0)
			ci.draw_rect(Rect2(x, off.y + cell * 0.15, u, board.rows * cell - cell * 0.3), Color(C_BRASS_DK, 0.55))
			ci.draw_rect(Rect2(x, off.y + cell * 0.15, maxf(1.0, u / 2.0), board.rows * cell - cell * 0.3), Color(C_BRASS_HI, 0.35))

# Engrenagem: o bloco 2x2 marcado aparece de leve; perto de girar, os dentes
# aparecem pelas frestas e o anel gira.
static func _draw_gear_block(ci: CanvasItem, gm: GearMod, off: Vector2, cell: float) -> void:
	if gm.block.x < 0:
		return
	var soon: bool = gm.plies_to_turn() <= 2
	var ring: Texture2D = tex(TAB + "engrenagem/engrenagem_bloco.png")
	var center: Vector2 = off + (Vector2(gm.block) + Vector2(1, 1)) * cell
	if ring != null:
		var sz := Vector2(cell * 2.0, cell * 2.0)
		var ang: float = now() * (1.6 if soon else 0.25)
		ci.draw_set_transform(center, ang, Vector2.ONE)
		ci.draw_texture_rect(ring, Rect2(-sz / 2.0, sz), false, Color(1, 1, 1, 0.95 if soon else 0.4))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if soon:
		for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var pos: Vector2i = gm.block + d
			var i: int = int(now() * 4.0) % 2
			var t: Texture2D = tex(TAB + "engrenagem/engrenagem_aviso_%d.png" % (i + 1))
			if t != null:
				ci.draw_texture_rect(t, cell_rect(off, cell, pos), false)

static func _draw_page_rows(ci: CanvasItem, duel: DuelBossArquivo, board: Board, off: Vector2, cell: float) -> void:
	# AVISO: contorno de cada fileira marcada + cantoneiras nas pontas (sem pintar as casas)
	for row in duel.page_rows:
		var tiles: Array = []
		for c in range(board.cols):
			tiles.append(Vector2i(c, int(row)))
		TileMarks.outline_group(ci, tiles, off, cell, Color(0.95, 0.85, 0.6, 0.6 + 0.3 * sin(now() * 4.0)))
		TileMarks.warn(ci, cell_rect(off, cell, Vector2i(0, int(row))), Color(0.95, 0.85, 0.6, 0.95))
		TileMarks.warn(ci, cell_rect(off, cell, Vector2i(board.cols - 1, int(row))), Color(0.95, 0.85, 0.6, 0.95))

static func _draw_clock_tiles(ci: CanvasItem, duel: DuelBossArquivo, off: Vector2, cell: float) -> void:
	# linha atual dos dois ponteiros (onde vai doer no fim do turno do chefe) e a
	# próxima posição do grande, de leve
	var next_big: int = (duel.big_hand + 1) % 8
	var small_next: int = duel.small_hand
	if (duel._ai_turns + 1) % DuelBossArquivo.SMALL_HAND_EVERY == 0:
		small_next = (duel.small_hand + 1) % 8
	var pulse: float = 0.5 + 0.5 * sin(now() * 5.0)
	for cell_pos in duel.hand_tiles(next_big, true) + duel.hand_tiles(small_next, false):
		var r: Rect2 = cell_rect(off, cell, cell_pos)
		TileMarks.warn(ci, r, Color(0.96, 0.78, 0.3, 0.45 + 0.15 * pulse), 4.0, 0.12)

# ---------------------------------------------------------------------------
# Camada de cima
# ---------------------------------------------------------------------------
static func draw_over(ci: CanvasItem, host, board: Board, off: Vector2, cell: float) -> void:
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p == Board.EMPTY:
				continue
			var center: Vector2 = cell_rect(off, cell, Vector2i(c, r)).get_center()
			if p.clocked and p.rooted_turns > 0:
				_draw_clock_badge(ci, center + Vector2(cell * 0.28, -cell * 0.28), cell)
			if p.bookmark_turns > 0:
				_blit(ci, tex(PERIGOS + "marca_pagina/marca_pagina.png"), center + Vector2(-cell * 0.3, -cell * 0.3), cell)
	var duel := _duel(host)
	if duel == null:
		return
	match duel.law_id:
		DuelBossArquivo.LAW_CLOCK:
			_draw_hands(ci, duel, board, off, cell)
		DuelBossArquivo.LAW_REWIND:
			if duel.rewind_piece != null and duel.rewind_pos.x >= 0:
				var glow: bool = duel.rewind_warning()
				var t: Texture2D = tex(PERIGOS + ("marca_pagina/marca_pagina_brilho.png" if glow else "marca_pagina/marca_pagina.png"))
				var c2: Vector2 = cell_rect(off, cell, duel.rewind_pos).get_center()
				# fantasma da peça que vai voltar
				ci.draw_circle(c2, cell * 0.34, Color(0.95, 0.5, 0.45, 0.12 + (0.12 if glow else 0.0)))
				_blit(ci, t, c2 + Vector2(0, -cell * 0.1), cell * 1.3)
		DuelBossArquivo.LAW_PAGE_TURN:
			if duel.has_meta("page_anim"):
				var a: Dictionary = duel.get_meta("page_anim")
				var k: float = (Time.get_ticks_msec() - int(a["t0"])) / PAGE_ANIM_MS
				if k >= 1.0:
					duel.remove_meta("page_anim")
				else:
					var fi: int = clampi(int(k * 4.0), 0, 3)
					var pt: Texture2D = tex(PERIGOS + "pagina/pagina_vira_%d.png" % (fi + 1))
					var rows: Array = a["rows"]
					if pt != null and rows.size() == 2:
						var y0: float = off.y + float(rows[0]) * cell
						var y1: float = off.y + float(rows[1] + 1) * cell
						ci.draw_texture_rect(pt, Rect2(off.x, y0, board.cols * cell, y1 - y0), false, Color(1, 1, 1, 0.85))

static func _draw_hands(ci: CanvasItem, duel: DuelBossArquivo, board: Board, off: Vector2, cell: float) -> void:
	var center: Vector2 = off + Vector2(board.cols * cell / 2.0, board.rows * cell / 2.0)
	var k: float = cell / 26.0
	var half: float = float(maxi(board.rows, board.cols)) / 2.0 * cell
	for spec in [[duel.small_hand, "ponteiro_pequeno.png", 0.62], [duel.big_hand, "ponteiro_grande.png", 1.0]]:
		var t: Texture2D = tex(PERIGOS + "ponteiros/" + spec[1])
		var ang: float = deg_to_rad(float(int(spec[0]) % 8) * 45.0)
		if t == null:
			var d: Vector2 = DuelBossArquivo.hand_dir(int(spec[0]))
			ci.draw_line(center, center + d * half * float(spec[2]), Color8(30, 26, 46), maxf(2.0, cell / 10.0))
			continue
		var length: float = half * float(spec[2])
		var w: float = t.get_width() * k
		ci.draw_set_transform(center, ang, Vector2.ONE)
		ci.draw_texture_rect(t, Rect2(Vector2(-w / 2.0, -length), Vector2(w, length)), false, Color(1, 1, 1, 0.92))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_blit(ci, tex(PERIGOS + "ponteiros/ponteiro_centro.png"), center, cell)

static func _draw_clock_badge(ci: CanvasItem, c: Vector2, cell: float) -> void:
	var u: float = maxf(2.0, floorf(cell / 22.0))
	var rad: float = u * 3.0
	ci.draw_circle(c, rad + u, Color8(31, 22, 29))
	ci.draw_circle(c, rad, Color8(241, 230, 200))
	ci.draw_line(c, c + Vector2(0, -rad * 0.8), Color8(30, 26, 46), u)
	ci.draw_line(c, c + Vector2(rad * 0.6, 0), Color8(30, 26, 46), u)

# Estante com rodinhas (peça neutra).
static func draw_shelf(ci: CanvasItem, _piece_obj: BoardPiece, center: Vector2, cell: float, scale_factor: float) -> void:
	var t: Texture2D = tex(PERIGOS + "estante_mov/estante_mov_1.png")
	if t == null:
		ci.draw_rect(Rect2(center - Vector2(cell * 0.35, cell * 0.45), Vector2(cell * 0.7, cell * 0.9)), Color8(78, 50, 36))
		return
	var k: float = maxf(1.0, floorf(cell * scale_factor / 26.0 + 0.3))
	var sz: Vector2 = t.get_size() * k
	ci.draw_texture_rect(t, Rect2((center - sz / 2.0 + Vector2(0, -cell * 0.08)).round(), sz), false)

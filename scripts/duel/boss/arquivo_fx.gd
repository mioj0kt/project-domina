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
	return IrmaoRotation.duel_of(host, DuelBossArquivo)

static func _gears(host) -> GearMod:
	return IrmaoRotation.mod_of(host, "gears")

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
		DuelBossArquivo.LAW_TIME_DRAIN:
			_draw_hourglass(ci, duel, board, off, cell)
		DuelBossArquivo.LAW_SILENCE:
			_draw_shh(ci, duel, board, off, cell)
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


# --- O Tempo Escorre: a ampulheta do Cronista -------------------------------
# Em pixel, no vão à direita do tabuleiro (entre a moldura e o quadro de Leis
# do inimigo). A areia de cima desce 1/4 por turno sem captura; embaixo, 4
# marquinhas mostram quantos quartos já foram. Com 3/4 o vidro pulsa em vermelho.
const SAND := Color8(232, 190, 104)
const SAND_DK := Color8(196, 146, 72)
# Sprite 18x32 (ampulheta_tempo_N.png, N = quartos que já escorreram). O fio de
# areia cai pelo gargalo (colunas 8-9) até a superfície da areia de baixo.
const AMP_W := 18
const AMP_H := 32
const AMP_NECK_Y := 13
const AMP_SURF: Array = [27, 25, 24, 23, 21]

static func _draw_hourglass(ci: CanvasItem, duel: DuelBossArquivo, board: Board, off: Vector2, cell: float) -> void:
	var k: float = maxf(2.0, floorf(cell / 22.0))
	var cx: float = round(off.x + board.cols * cell + cell * 1.08)
	var size := Vector2(AMP_W, AMP_H) * k
	# no meio da altura do tabuleiro (as fichas de vez ficam em cima e embaixo)
	var top: float = round(off.y + board.rows * cell / 2.0 - size.y / 2.0 - k * 3.0)
	var o := Vector2(cx - size.x / 2.0, top)
	var anim: Dictionary = duel.get_meta("sand_anim") if duel.has_meta("sand_anim") else {}
	var ams: float = float(Time.get_ticks_msec() - int(anim.get("t0", 0))) if not anim.is_empty() else 99999.0
	if ams > 1200.0 and not anim.is_empty():
		duel.remove_meta("sand_anim")
	var lvl: int = clampi(duel.sand, 0, DuelBossArquivo.SAND_STEPS)
	var danger: bool = lvl >= DuelBossArquivo.SAND_STEPS - 1
	if anim.get("flip", false) and ams < 600.0:
		# virando (captura do jogador): achata e vira de ponta-cabeça (em degraus, sem girar o pixel)
		var fk: float = ams / 600.0
		var sc: float = snappedf(cos(fk * PI), 0.25)
		var fi: int = int(anim.get("from", 2)) if sc >= 0.0 else 0
		var tf: Texture2D = tex(PERIGOS + "ampulheta_tempo/ampulheta_tempo_%d.png" % fi)
		var h: float = maxf(k, round(size.y * absf(sc)))
		if tf != null:
			ci.draw_texture_rect(tf, Rect2(Vector2(o.x, o.y + (size.y - h) / 2.0).round(), Vector2(size.x, h)), false)
	else:
		var shown: int = DuelBossArquivo.SAND_STEPS if anim.get("full", false) and ams < 700.0 else lvl
		var t: Texture2D = tex(PERIGOS + "ampulheta_tempo/ampulheta_tempo_%d.png" % shown)
		var tint := Color.WHITE
		if danger and not anim.get("full", false):
			var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 6.0)
			tint = Color(1.0, 1.0 - 0.35 * pulse, 1.0 - 0.4 * pulse)
		if t != null:
			ci.draw_texture_rect(t, Rect2(o, size), false, tint)
		# fio de areia caindo pelo gargalo logo depois de um quarto escorrer
		if not anim.is_empty() and not anim.get("flip", false) and ams < 900.0:
			var surf: int = int(AMP_SURF[shown])
			var ph: int = int(Time.get_ticks_msec() / 70) % 2
			for yy in range(AMP_NECK_Y + 1, surf):
				var col: Color = SAND if (yy + ph) % 2 == 0 else SAND_DK
				ci.draw_rect(Rect2(o + Vector2(8, yy) * k, Vector2(1, 1) * k), col)
			# respingo na superfície
			if ph == 0:
				ci.draw_rect(Rect2(o + Vector2(7, surf - 1) * k, Vector2(1, 1) * k), SAND)
				ci.draw_rect(Rect2(o + Vector2(10, surf - 1) * k, Vector2(1, 1) * k), SAND)
	# marquinhas dos quartos (4) embaixo
	var pip: float = k * 2.0
	var gap: float = k * 1.5
	var row_w: float = pip * 4.0 + gap * 3.0
	for i in range(DuelBossArquivo.SAND_STEPS):
		var px: float = cx - row_w / 2.0 + float(i) * (pip + gap)
		var col: Color = SAND if i < lvl else Color(0.3, 0.26, 0.3, 0.9)
		if danger and i < lvl and int(Time.get_ticks_msec() / 300) % 2 == 0:
			col = Color8(232, 96, 80)
		ci.draw_rect(Rect2(Vector2(px, top + size.y + k * 2.0).round(), Vector2(pip, pip)), col)
	# cheia: clarão de areia
	if anim.get("full", false) and ams < 600.0:
		var a: float = 1.0 - ams / 600.0
		ci.draw_rect(Rect2(o - Vector2(k, k), size + Vector2(k, k) * 2.0), Color(1.0, 0.85, 0.5, 0.35 * a))

# --- Silêncio na Biblioteca: o "SHH!" gigante -------------------------------
const SHH_MS := 1600.0
const SHH_FONT := preload("res://assets/fonts/domina_serifa.ttf")

static func _draw_shh(ci: CanvasItem, duel: DuelBossArquivo, board: Board, off: Vector2, cell: float) -> void:
	if not duel.has_meta("shh_anim"):
		return
	var ms: float = float(Time.get_ticks_msec() - int(duel.get_meta("shh_anim")["t0"]))
	if ms > SHH_MS:
		duel.remove_meta("shh_anim")
		return
	var k: float = ms / SHH_MS
	var a: float = clampf(k / 0.15, 0.0, 1.0) * clampf((1.0 - k) / 0.3, 0.0, 1.0)
	var area := Rect2(off, Vector2(board.cols, board.rows) * cell)
	ci.draw_rect(area, Color(0.05, 0.05, 0.12, 0.35 * a))
	var fs: int = int(cell * 3.0)
	var txt := "SHH!"
	var sz: Vector2 = SHH_FONT.get_string_size(Loc.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var p: Vector2 = area.get_center() + Vector2(-sz.x / 2.0, sz.y * 0.3 - cell * 1.4)   # acima do banner do meio
	# treme de leve no começo
	if k < 0.25:
		p += Vector2(round(sin(ms * 0.08) * 3.0), 0)
	ci.draw_string(SHH_FONT, p + Vector2(6, 6), Loc.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.05, 0.03, 0.08, 0.8 * a))
	ci.draw_string(SHH_FONT, p, Loc.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.96, 0.9, 0.75, a))

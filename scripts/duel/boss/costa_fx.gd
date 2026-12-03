class_name CostaFx
extends RefCounted

# Desenho da Costa do Farol no tabuleiro (chamado pelo BoardRenderer): a maré
# (TideMod) em todo duelo do bioma e as leis do Velho Faroleiro no duelo do chefe.
# Os sprites são da pasta biomas/costa (26 px = 1 casa), ampliados inteiros.

const AGUA := "res://assets/sprites/biomas/costa/tabuleiro/agua/"
const PERIGOS := "res://assets/sprites/biomas/costa/perigos/"
const WATER_FPS := 3.0
const FOAM_FPS := 4.0
const CRAB_FPS := 6.0
const ANCHOR_FALL_MS := 350.0

static func tex(path: String) -> Texture2D:
	return MineBossFx.tex(path)

static func now() -> float:
	return Time.get_ticks_msec() / 1000.0

static func cell_rect(off: Vector2, cell: float, pos: Vector2i) -> Rect2:
	return Rect2(off.x + pos.x * cell, off.y + pos.y * cell, cell, cell)

static func _frame(base: String, count: int, fps: float, pos: Vector2i) -> Texture2D:
	var i: int = (int(now() * fps) + pos.x * 3 + pos.y * 7) % count
	return tex(base + str(i + 1) + ".png")

# Sprite de arte em pixels (s px de lado = 1 casa de 26) desenhado na escala da casa.
static func _blit(ci: CanvasItem, t: Texture2D, center: Vector2, cell: float, alpha: float = 1.0, flip_h: bool = false) -> void:
	if t == null:
		return
	var k: float = cell / 26.0
	var sz: Vector2 = t.get_size() * k
	var r := Rect2((center - sz / 2.0).round(), sz.round())
	if flip_h:
		_draw_flipped(ci, t, r, Color(1, 1, 1, alpha))
		return
	ci.draw_texture_rect(t, r, false, Color(1, 1, 1, alpha))

# Espelhado na horizontal DENTRO do retângulo (por transformação; um
# retângulo de largura negativa desenhava a arte uma casa para o lado).
static func _draw_flipped(ci: CanvasItem, t: Texture2D, r: Rect2, mod: Color = Color(1, 1, 1, 1)) -> void:
	ci.draw_set_transform(Vector2(r.position.x + r.size.x, r.position.y), 0.0, Vector2(-1, 1))
	ci.draw_texture_rect(t, Rect2(Vector2.ZERO, r.size), false, mod)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func _duel(host) -> DuelBossCosta:
	return IrmaoRotation.duel_of(host, DuelBossCosta)

static func _tide(host) -> TideMod:
	return IrmaoRotation.mod_of(host, "tide")

# ---------------------------------------------------------------------------
# Camada de baixo (depois das casas, antes das peças)
# ---------------------------------------------------------------------------
static func draw_under(ci: CanvasItem, host, board: Board, off: Vector2, cell: float) -> void:
	var tide: TideMod = _tide(host)
	# água rasa nas casas alagadas (a cor da casa continua aparecendo por baixo)
	for pos in board.tide_water.keys():
		var dark: bool = (pos.x + pos.y) % 2 == 1
		var t: Texture2D = _frame(AGUA + ("agua_escura_" if dark else "agua_clara_"), 3, WATER_FPS, pos)
		if t != null:
			ci.draw_texture_rect(t, cell_rect(off, cell, pos), false)
	# espuma avisando onde a água vai chegar
	if tide != null:
		for pos in tide.warning_tiles():
			var f: Texture2D = _frame(AGUA + "espuma_aviso_", 2, FOAM_FPS, pos)
			var r: Rect2 = cell_rect(off, cell, pos)
			if f != null:
				# a espuma entra pela lateral que dá para a borda do tabuleiro
				var from_left: bool = pos.x < board.cols / 2.0
				if from_left:
					ci.draw_texture_rect(f, r, false)
				else:
					_draw_flipped(ci, f, r)

		# AVISO: contorno pulsando em volta das casas que vão alagar (e não cantoneira em cada uma)
		var wt: Array = tide.warning_tiles()
		if not wt.is_empty():
			TileMarks.outline_group(ci, wt, off, cell, Color(0.6, 0.9, 1.0, 0.45 + 0.35 * (0.5 + 0.5 * sin(now() * 4.0))))
	# poças de maré
	for pos in board.tide_pools.keys():
		var c: Vector2 = cell_rect(off, cell, pos).get_center()
		_blit(ci, tex(AGUA + ("poca_mare_1.png" if (pos.x + pos.y) % 4 < 2 else "poca_mare_2.png")), c + Vector2(0, cell * 0.12), cell)
	# Facho do Farol: a coluna iluminada e o aviso da próxima
	var duel := _duel(host)
	# Refúgio do Farol (duelo iluminado no mapa): coluna acesa em branco-azulado
	if host != null and host.current_duel != null and host.current_duel.refuge and board.refuge_col >= 0:
		_draw_beam(ci, board, off, cell, host.current_duel.refuge_next_col(), true, Color(0.85, 0.95, 1.0))
		_draw_beam(ci, board, off, cell, board.refuge_col, false, Color(0.85, 0.95, 1.0))
	# Destroços: aviso na casa da borda onde chega o próximo
	if duel != null and duel.law_id == DuelBossCosta.LAW_DEBRIS and duel.debris_next.x >= 0:
		TileMarks.warn(ci, cell_rect(off, cell, duel.debris_next), Color(0.85, 0.75, 0.55, 0.9))

static func _draw_beam(ci: CanvasItem, board: Board, off: Vector2, cell: float, col: int, warning: bool, beam_col: Color = Color(1.0, 0.86, 0.45)) -> void:
	if col < 0:
		return
	var tiles: Array = []
	for r in range(board.rows):
		tiles.append(Vector2i(col, r))
	if warning:
		# AVISO: cantoneiras só na primeira e na última casa da coluna
		TileMarks.warn(ci, cell_rect(off, cell, Vector2i(col, 0)), Color(beam_col, 0.9))
		TileMarks.warn(ci, cell_rect(off, cell, Vector2i(col, board.rows - 1)), Color(beam_col, 0.9))
		return
	# ZONA: contorno dourado da coluna + o feixe só por cima da moldura (não cobre as casas)
	var pulse: float = 0.5 + 0.5 * sin(now() * 3.0)
	TileMarks.outline_group(ci, tiles, off, cell, Color(beam_col, 0.8 + 0.2 * pulse))
	var t: Texture2D = tex(PERIGOS + "facho/facho_coluna.png")
	var stub := Rect2(off.x + col * cell, off.y - cell * 0.75, cell, cell * 0.75)
	if t != null:
		var k: float = t.get_height() / (board.rows * cell)
		ci.draw_texture_rect_region(t, stub, Rect2(0, 0, t.get_width(), stub.size.y * k), Color(beam_col.r / 1.0, beam_col.g / 0.86, beam_col.b / 0.45, 0.8 + 0.15 * pulse))
	else:
		ci.draw_rect(stub, Color(1.0, 0.85, 0.4, 0.3))

# ---------------------------------------------------------------------------
# Camada de cima (depois das peças)
# ---------------------------------------------------------------------------
static func draw_over(ci: CanvasItem, host, board: Board, off: Vector2, cell: float) -> void:
	var tide: TideMod = _tide(host)
	# setas da correnteza nas peças que vão ser puxadas
	if tide != null:
		for pos in tide.soaked_pieces().keys():
			var f: Texture2D = _frame(PERIGOS + "correnteza/correnteza_", 3, 5.0, pos)
			var r: Rect2 = cell_rect(off, cell, pos)
			var to_right: bool = pos.x < board.cols / 2.0
			if f != null:
				if to_right:
					ci.draw_texture_rect(f, r, false, Color(1, 1, 1, 0.9))
				else:
					_draw_flipped(ci, f, r, Color(1, 1, 1, 0.9))
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p == Board.EMPTY:
				continue
			var pos := Vector2i(c, r)
			var center: Vector2 = cell_rect(off, cell, pos).get_center()
			if p.anchored:
				_draw_anchor(ci, center, cell)
			if p.pinched and p.rooted_turns > 0:
				_blit(ci, tex(PERIGOS + "caranguejo/caranguejo_belisca_%d.png" % (1 + int(now() * 4.0) % 2)), center + Vector2(cell * 0.28, -cell * 0.3), cell * 0.32)
			if p.buoy_turns > 0:
				_draw_buoy(ci, center, cell)
	# âncora caindo
	var duel := _duel(host)
	if duel != null and duel.has_meta("anchor_anim"):
		var a: Dictionary = duel.get_meta("anchor_anim")
		var k: float = (Time.get_ticks_msec() - int(a["t0"])) / ANCHOR_FALL_MS
		if k >= 1.0:
			duel.remove_meta("anchor_anim")
		else:
			var center: Vector2 = cell_rect(off, cell, a["pos"]).get_center()
			var fi: int = clampi(int(k * 3.0), 0, 2)
			var y: float = lerpf(-cell * 3.0, 0.0, k * k)
			_blit(ci, tex(PERIGOS + "ancora/ancora_sombra_%d.png" % (fi + 1)), center + Vector2(cell * 0.3, cell * 0.32), cell)
			_blit(ci, tex(PERIGOS + "ancora/ancora_cai_%d.png" % (fi + 1)), center + Vector2(cell * 0.3, y - cell * 0.05), cell)

static func _draw_anchor(ci: CanvasItem, center: Vector2, cell: float) -> void:
	var t: Texture2D = tex(PERIGOS + "ancora/ancora_presa.png")
	var seg: Texture2D = tex(PERIGOS + "ancora/corrente_seg.png")
	var base: Vector2 = center + Vector2(cell * 0.3, cell * 0.05)
	if seg != null:
		var k: float = cell / 26.0
		for i in range(3):
			var sp: Vector2 = base + Vector2(-cell * 0.12 * float(i + 1), -cell * 0.1 * float(i + 1))
			ci.draw_texture_rect(seg, Rect2((sp - seg.get_size() * k / 2.0).round(), (seg.get_size() * k).round()), false)
	_blit(ci, t, base, cell)

# Bóia: argola listrada creme e coral em volta da peça (desenhada em pixels).
static func _draw_buoy(ci: CanvasItem, center: Vector2, cell: float) -> void:
	var u: float = maxf(2.0, floorf(cell / 22.0))
	var rad: float = cell * 0.44
	var n: int = 16
	for i in range(n):
		var a: float = TAU * float(i) / float(n)
		var p: Vector2 = center + Vector2(cos(a), sin(a) * 0.85) * rad
		var col: Color = Color8(240, 160, 96) if (i >> 1) % 2 == 0 else Color8(239, 230, 207)
		ci.draw_rect(Rect2((p - Vector2(u, u)).round(), Vector2(u * 2, u * 2)), col)

# Caranguejo (peça neutra): anda de lado; parado, mexe as pinças devagar.
# Destroço à deriva: tronco ou baú molhado (props da Costa), balançando na água,
# com um anel de espuma em volta.
static func draw_debris(ci: CanvasItem, piece_obj: BoardPiece, center: Vector2, cell: float, scale_factor: float) -> void:
	var pick: int = posmod(piece_obj.get_instance_id(), 2)
	var t: Texture2D = tex("res://assets/sprites/biomas/costa/tabuleiro/props/%s.png" % ["prop_11_tronco_sal", "prop_4_bau_molhado"][pick])
	# escala inteira (pixel art) que cabe numa casa só
	var k: float = 1.0
	if t != null:
		k = maxf(1.0, floorf(minf(cell * scale_factor * 0.8 / t.get_width(), cell * scale_factor * 0.7 / t.get_height())))
	var bob: float = roundf(sin(now() * 2.2 + float(posmod(piece_obj.get_instance_id(), 7))) * k)
	# espuma (pixels) em volta
	var foam := Color(0.88, 0.96, 1.0, 0.75)
	var rx: float = cell * 0.36 * scale_factor
	var ry: float = cell * 0.12 * scale_factor
	for i in range(14):
		var a: float = TAU * float(i) / 14.0 + now() * 0.6
		var p: Vector2 = center + Vector2(cos(a) * rx, sin(a) * ry + cell * 0.14)
		ci.draw_rect(Rect2(p.round(), Vector2(k, k)), foam)
	if t == null:
		ci.draw_rect(Rect2(center - Vector2(cell * 0.3, cell * 0.12), Vector2(cell * 0.6, cell * 0.24)), Color8(140, 98, 60))
		return
	var sz: Vector2 = t.get_size() * k
	ci.draw_texture_rect(t, Rect2((center - sz / 2.0 + Vector2(0, bob + cell * 0.04)).round(), sz), false)

static func draw_crab(ci: CanvasItem, piece_obj: BoardPiece, center: Vector2, cell: float, scale_factor: float) -> void:
	var i: int = posmod(int(now() * 2.0) + piece_obj.get_instance_id(), 4)
	var t: Texture2D = tex(PERIGOS + "caranguejo/caranguejo_andando_%d.png" % (i + 1))
	if t == null:
		ci.draw_circle(center, cell * 0.3 * scale_factor, Color8(217, 112, 74))
		return
	# Peça comum laranja com garras: o disco (32 px na arte) sai do mesmo tamanho de uma
	# peça normal (82% da casa); garras, olhos e perninhas ficam para fora.
	var k: float = cell * scale_factor * 0.82 / 32.0
	var sz: Vector2 = t.get_size() * k
	# o disco fica em (22, 19) na arte de 44x36; centraliza o disco na casa
	var r := Rect2(center - Vector2(22.0, 19.0) * k, sz)
	ci.draw_texture_rect(t, Rect2(r.position + Vector2(2, 3), sz), false, Color(0, 0, 0, 0.35))
	ci.draw_texture_rect(t, r, false)

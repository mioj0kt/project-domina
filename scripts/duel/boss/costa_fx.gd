class_name CostaFx
extends RefCounted

# Desenho da Costa do Farol no tabuleiro (chamado pelo BoardRenderer): a maré
# (TideMod) em todo duelo do bioma e as leis do Velho Faroleiro no duelo do chefe.
# Os sprites são da pasta biomas/costa (26 px = 1 casa), ampliados inteiros.

const AGUA := "res://assets/sprites/biomas/costa/tabuleiro/agua/"
const BOTTLE := "res://assets/sprites/events/cena/garrafa_areia.png"   # carta na garrafa
const PERIGOS := "res://assets/sprites/biomas/costa/perigos/"
const WATER_FPS := 3.0
const FOAM_FPS := 4.0
const CRAB_FPS := 6.0
const ANCHOR_FALL_MS := 350.0
const STRIKE_WARN_MS := 520.0    # Tempestade: a casa pisca antes do raio
const STRIKE_BOLT_MS := 260.0
const STRIKE_FLASH_MS := 380.0
const RAIN_COL := Color(0.78, 0.86, 1.0)
const BEAM_COL := Color(1.0, 0.93, 0.62)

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
	# cartas na garrafa: a garrafa meio enterrada na areia, balançando de leve,
	# com um brilho que passa de vez em quando
	var bottle: Texture2D = tex(BOTTLE)
	for pos in board.tide_pools.keys():
		if bottle == null:
			break
		var c: Vector2 = cell_rect(off, cell, pos).get_center()
		var k: float = cell * 0.8 / float(bottle.get_width())
		var sz: Vector2 = bottle.get_size() * k
		var ph: float = now() * 2.2 + float(pos.x * 3 + pos.y)
		var bob: float = round(sin(ph) * k)   # sobe e desce 1 pixel da arte
		var r := Rect2((c - sz / 2.0 + Vector2(0, cell * 0.14 + bob)).round(), sz.round())
		ci.draw_texture_rect(bottle, r, false)
		# brilho: cruz de pixel no vidro, a cada ~2,6 s
		var g: float = fmod(now() + float(pos.x + pos.y) * 0.7, 2.6)
		if g < 0.35:
			var a: float = 1.0 - absf(g - 0.175) / 0.175
			var p: Vector2 = (r.position + Vector2(sz.x * 0.38, sz.y * 0.18)).round()
			var u: float = maxf(1.0, round(k))
			var gc := Color(1, 1, 0.92, 0.9 * a)
			ci.draw_rect(Rect2(p, Vector2(u, u)), gc)
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				ci.draw_rect(Rect2(p + d * u, Vector2(u, u)), Color(gc.r, gc.g, gc.b, gc.a * 0.6))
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
# Vultos na Neblina: o facho do farol (3 fileiras) por baixo das peças, e o aviso da
# fileira que entra na próxima rodada. A neblina fora dele é a do renderer.
static func draw_beam(ci: CanvasItem, host, board: Board, off: Vector2, cell: float) -> void:
	var duel := _duel(host)
	if duel == null or not duel.has_fog():
		return
	var w: float = board.cols * cell
	var rows: Array = duel.beam_rows()
	if rows.is_empty():
		return
	var top: float = off.y + float(rows[0]) * cell
	var h: float = float(rows.size()) * cell
	var pulse: float = 0.5 + 0.5 * sin(now() * 1.6)
	ci.draw_rect(Rect2(off.x, top, w, h), Color(BEAM_COL.r, BEAM_COL.g, BEAM_COL.b, 0.10 + 0.04 * pulse))
	# bordas do facho desfiando em degraus de pixel
	var u: float = maxf(2.0, floorf(cell / 22.0))
	for edge in [top, top + h]:
		var x: float = off.x
		var i: int = 0
		while x < off.x + w:
			var k: float = sin(float(i) * 1.7 + now() * 2.0)
			var hh: float = u * (1.0 + float(int(k * 2.0 + 2.0)))
			var y: float = edge - hh / 2.0
			ci.draw_rect(Rect2(Vector2(x, y).round(), Vector2(u * 2.0, hh).round()), Color(BEAM_COL.r, BEAM_COL.g, BEAM_COL.b, 0.22))
			x += u * 2.0
			i += 1
	# aviso: a fileira que entra no facho na próxima rodada
	var nxt: int = duel.beam_next_row()
	if nxt >= 0:
		var enter: int = nxt + DuelBossCosta.BEAM_HALF * (1 if nxt > duel.beam_row else -1)
		if enter >= 0 and enter < board.rows and not rows.has(enter):
			var cells: Array = []
			for c in range(board.cols):
				cells.append(Vector2i(c, enter))
			TileMarks.outline_group(ci, cells, off, cell, Color(BEAM_COL.r, BEAM_COL.g, BEAM_COL.b, 0.25 + 0.3 * pulse))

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
			if p.stunned and p.rooted_turns > 0:
				_draw_stun_stars(ci, center, cell, p.rooted_turns)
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

# --- Tempestade -------------------------------------------------------------

# Chuva no tabuleiro todo; a área do próximo raio escurecida com contorno; a
# casa piscando, o raio e o clarão.
static func draw_storm(ci: CanvasItem, host, board: Board, off: Vector2, cell: float) -> void:
	var duel := _duel(host)
	if duel == null:
		return
	if duel.has_fog():
		_draw_fog_night(ci, duel, board, off, cell)   # Vultos na Neblina: meio de noite fora do facho
		_draw_shadow_marks(ci, duel, board, off, cell)
	if duel.law_id != DuelBossCosta.LAW_STORM:
		return
	var u: float = maxf(2.0, floorf(cell / 22.0))
	var area_rect := Rect2(off, Vector2(board.cols, board.rows) * cell)
	var t: float = now()
	# chuva no tabuleiro inteiro (sem nuvem): duas camadas, uma mais rápida e forte
	ci.draw_rect(area_rect, Color(0.08, 0.1, 0.18, 0.12))   # céu fechado
	_rain(ci, area_rect, u, t, 110, 0.4, 560.0, 1)
	_rain(ci, area_rect, u, t, 90, 0.65, 900.0, 2)
	var area: Array = duel.storm_area()
	if not area.is_empty():
		var c0: Vector2i = duel.storm_center - Vector2i(1, 1)
		var r := Rect2(off + Vector2(c0) * cell, Vector2(3, 3) * cell).intersection(area_rect)
		# a área do próximo raio: casas escurecidas com contorno pulsando
		ci.draw_rect(r, Color(0.1, 0.12, 0.2, 0.28))
		TileMarks.outline_group(ci, area, off, cell, Color(0.75, 0.82, 1.0, 0.45 + 0.3 * (0.5 + 0.5 * sin(t * 4.0))))
		# respingos nas casas
		for i in range(10):
			var ph: float = fmod(t * 2.6 + float(i) * 0.37, 1.0)
			var sx: float = r.position.x + fmod(float(i) * 97.3 + floorf(t * 2.6 + float(i) * 0.37) * 53.1, r.size.x)
			var sy: float = r.position.y + fmod(float(i) * 61.7 + floorf(t * 2.6 + float(i) * 0.37) * 29.3, r.size.y)
			var a: float = 0.6 * (1.0 - ph)
			var spread: float = u * (1.0 + ph * 3.0)
			ci.draw_rect(Rect2(Vector2(sx - spread, sy).round(), Vector2(u, u)), Color(RAIN_COL.r, RAIN_COL.g, RAIN_COL.b, a))
			ci.draw_rect(Rect2(Vector2(sx + spread, sy).round(), Vector2(u, u)), Color(RAIN_COL.r, RAIN_COL.g, RAIN_COL.b, a))
	# o raio
	if duel.has_meta("storm_anim"):
		var a2: Dictionary = duel.get_meta("storm_anim")
		var ms: float = float(Time.get_ticks_msec() - int(a2["t0"]))
		var tr: Rect2 = cell_rect(off, cell, a2["pos"])
		if ms < STRIKE_WARN_MS:
			# a casa pisca em branco (2 pulsos, sem piscar rápido)
			var k: float = 0.5 + 0.5 * sin(ms / STRIKE_WARN_MS * TAU * 2.0 - PI / 2.0)
			ci.draw_rect(tr, Color(1, 1, 0.9, 0.18 + 0.4 * k))
			TileMarks.warn(ci, tr, Color(1.0, 0.95, 0.6, 0.9))
		else:
			var m2: float = ms - STRIKE_WARN_MS
			if m2 < STRIKE_FLASH_MS:
				ci.draw_rect(area_rect, Color(1, 1, 0.95, 0.38 * (1.0 - m2 / STRIKE_FLASH_MS)))
			if m2 < STRIKE_BOLT_MS:
				_bolt(ci, Vector2(tr.get_center().x, off.y - cell * 0.6), tr.get_center(), u, int(a2["t0"]))
			elif m2 > STRIKE_FLASH_MS + 200.0:
				duel.remove_meta("storm_anim")

# Vultos na Neblina com cara de meia-noite: tudo fora do facho fica azul-escuro (a
# neblina azulada do renderer vem por cima); o facho continua claro e quente,
# com um halo vazando em degraus para fora dele.
static func _draw_fog_night(ci: CanvasItem, duel: DuelBossCosta, board: Board, off: Vector2, cell: float) -> void:
	var rows: Array = duel.beam_rows()
	var w: float = board.cols * cell
	for r in range(board.rows):
		if not rows.has(r):
			ci.draw_rect(Rect2(off.x, off.y + r * cell, w, cell), Color(0.03, 0.05, 0.14, 0.4))
	if rows.is_empty():
		return
	var top: float = off.y + float(rows[0]) * cell
	var h: float = float(rows.size()) * cell
	var u: float = maxf(2.0, floorf(cell / 22.0))
	for k in range(3):
		var a: float = 0.13 - 0.04 * k
		ci.draw_rect(Rect2(off.x, top - u * 2.0 * (k + 1), w, u * 2.0), Color(BEAM_COL.r, BEAM_COL.g, BEAM_COL.b, a))
		ci.draw_rect(Rect2(off.x, top + h + u * 2.0 * k, w, u * 2.0), Color(BEAM_COL.r, BEAM_COL.g, BEAM_COL.b, a))

# Vultos na Neblina: quando a luz chega numa peça do chefe que andou no escuro,
# ela fica marcada por um instante (contorno azul pulsando, a bruma se desfazendo
# em volta e um rastro de passos vindo da casa onde estava).
const SHADOW_REVEAL_S := 1.8
const SHADOW_COL := Color(0.72, 0.82, 1.0)

static func _draw_shadow_marks(ci: CanvasItem, duel: DuelBossCosta, board: Board, off: Vector2, cell: float) -> void:
	if duel.shadow_marks.is_empty():
		return
	var u: float = maxf(2.0, floorf(cell / 22.0))
	var t: float = now()
	for i in range(duel.shadow_marks.size() - 1, -1, -1):
		var m: Dictionary = duel.shadow_marks[i]
		var pos: Vector2i = board.find_piece(m["piece"])
		if pos.x < 0:
			duel.shadow_marks.remove_at(i)
			continue
		if duel.fog_strength(pos) > 0.0:
			continue   # ainda no escuro
		if float(m["t_seen"]) < 0.0:
			m["t_seen"] = t
		var k: float = (t - float(m["t_seen"])) / SHADOW_REVEAL_S
		if k >= 1.0:
			duel.shadow_marks.remove_at(i)
			continue
		var fade: float = 1.0 - k
		var rect: Rect2 = cell_rect(off, cell, pos)
		var center: Vector2 = rect.get_center()
		# rastro de passos (3 pares) da casa antiga até a nova
		var from_c: Vector2 = cell_rect(off, cell, m["from"]).get_center()
		for j in range(3):
			var q: Vector2 = from_c.lerp(center, (float(j) + 0.5) / 3.5)
			var side: Vector2 = (center - from_c).normalized().orthogonal() * u * 1.5 * (1.0 if j % 2 == 0 else -1.0)
			ci.draw_rect(Rect2((q + side - Vector2(u, u * 1.5)).round(), Vector2(u * 2.0, u * 3.0)), Color(0.88, 0.93, 1.0, 0.8 * fade * (0.5 + 0.5 * float(j) / 2.0)))
		# bruma se desfazendo: quadradinhos saindo da peça
		for j in range(10):
			var ang: float = TAU * float(j) / 10.0 + float(j) * 0.7
			var rr: float = cell * (0.25 + 0.4 * k)
			var pp: Vector2 = center + Vector2(cos(ang), sin(ang) * 0.8) * rr
			var sz: float = u * (2.0 - k)
			ci.draw_rect(Rect2((pp - Vector2(sz, sz) / 2.0).round(), Vector2(sz, sz).round()), Color(0.85, 0.9, 1.0, 0.5 * fade))
		# contorno pulsando na casa
		var pulse: float = 0.5 + 0.5 * sin(t * 12.0)
		var col := Color(0.85, 0.92, 1.0, (0.55 + 0.45 * pulse) * fade)
		var rr2: Rect2 = rect.grow(-u)
		var th: float = u * 2.0
		ci.draw_rect(rr2, Color(SHADOW_COL.r, SHADOW_COL.g, SHADOW_COL.b, 0.18 * fade))
		ci.draw_rect(Rect2(rr2.position, Vector2(rr2.size.x, th)), col)
		ci.draw_rect(Rect2(rr2.position + Vector2(0, rr2.size.y - th), Vector2(rr2.size.x, th)), col)
		ci.draw_rect(Rect2(rr2.position, Vector2(th, rr2.size.y)), col)
		ci.draw_rect(Rect2(rr2.position + Vector2(rr2.size.x - th, 0), Vector2(th, rr2.size.y)), col)

static func _rain(ci: CanvasItem, r: Rect2, u: float, t: float, count: int, alpha: float, speed: float, seed_k: int) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var col := Color(RAIN_COL.r, RAIN_COL.g, RAIN_COL.b, alpha)
	for i in range(count):
		var hx: float = fmod(float(i * 7919 * seed_k) * 0.618, 1.0)
		var hp: float = fmod(float(i * 104729 + seed_k) * 0.381, 1.0)
		var y: float = fmod(t * speed + hp * r.size.y, r.size.y)
		var x: float = fmod(hx * r.size.x + y * 0.25, r.size.x)
		var p := Vector2(r.position.x + x, r.position.y + y).round()
		ci.draw_rect(Rect2(p, Vector2(u * 0.5 if u > 2.0 else 1.0, u * 2.5)), col)

static func _bolt(ci: CanvasItem, from: Vector2, to: Vector2, u: float, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var pts: Array = [from]
	var segs: int = 7
	for i in range(1, segs):
		var k: float = float(i) / float(segs)
		pts.append(Vector2(lerpf(from.x, to.x, k) + rng.randf_range(-3.0, 3.0) * u * 2.0, lerpf(from.y, to.y, k)))
	pts.append(to)
	for pass_i in range(2):
		var w: float = u * (3.0 if pass_i == 0 else 1.5)
		var col: Color = Color(1.0, 0.92, 0.45) if pass_i == 0 else Color(1, 1, 0.95)
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var n: int = int(maxf(1.0, a.distance_to(b) / u))
			for j in range(n + 1):
				var p: Vector2 = a.lerp(b, float(j) / float(n))
				ci.draw_rect(Rect2((p - Vector2(w, w) / 2.0).round(), Vector2(w, w).round()), col)

# Atordoada: três estrelinhas girando em cima da peça.
const STUN_FONT := preload("res://assets/fonts/domina_serifa.ttf")

static func _draw_stun_stars(ci: CanvasItem, center: Vector2, cell: float, turns: int = 0) -> void:
	var u: float = maxf(2.0, floorf(cell / 22.0))
	# quantas rodadas ainda faltam (selo amarelo embaixo)
	if turns > 0:
		var fs: int = int(u * 6.0)
		var tx := str(turns)
		var w: float = STUN_FONT.get_string_size(Loc.t(tx), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var bc: Vector2 = center + Vector2(0, cell * 0.3)
		var br := Rect2((bc - Vector2(w / 2.0 + u * 1.5, u * 2.5)).round(), Vector2(w + u * 3.0, u * 5.0).round())
		ci.draw_rect(br, Color8(42, 34, 54))
		ci.draw_rect(br.grow(-u * 0.5), Color8(214, 168, 52))
		var by: float = br.position.y + br.size.y / 2.0 + (STUN_FONT.get_ascent(fs) - STUN_FONT.get_descent(fs)) / 2.0
		ci.draw_string(STUN_FONT, Vector2(bc.x - w / 2.0, by).round(), Loc.t(tx), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color8(42, 34, 54))
	for i in range(3):
		var a: float = now() * 3.0 + TAU * float(i) / 3.0
		var p: Vector2 = center + Vector2(cos(a) * cell * 0.28, -cell * 0.38 + sin(a) * cell * 0.08)
		var col := Color(1.0, 0.9, 0.35)
		ci.draw_rect(Rect2((p - Vector2(u, u) / 2.0).round(), Vector2(u, u)), col)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			ci.draw_rect(Rect2((p - Vector2(u, u) / 2.0 + d * u).round(), Vector2(u, u)), Color(col.r, col.g, col.b, 0.7))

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

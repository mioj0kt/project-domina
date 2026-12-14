class_name BoardRenderer
extends Node2D

# Renderização do tabuleiro (peças, seleção, alvos, hazards do boss, highlight
# de cartas de ação), extraída de main.gd.
#
# Em vez de exigir que main.gd chame queue_redraw() no momento exato certo
# (main.gd tinha ~20 pontos de chamada espalhados — fácil esquecer um e gerar
# um bug visual sutil), este nó simplesmente se redesenha a cada frame. Para
# um tabuleiro de damas isso é computacionalmente desprezível, e elimina essa
# classe inteira de bug em troca de um _process trivial.
#
# Lê o estado do host (hoje, main.gd) só para leitura — nunca escreve nele:
# board, board_offset, cell_size, current_duel, selected_tile, selection_pulse,
# valid_moves_for_selected, show_enemy_threats, ai_team, action_cards,
# animating_coronation_tile, moving_piece_tile, piece_spawn_scales.

var host: Node2D
var _mist_tex: GradientTexture2D = null

# Sprites das leis do Chefe da Floresta (assets/sprites/fx). Se um arquivo não
# existir, o desenho procedural antigo continua servindo de reserva.
const FX_DIR: String = "res://assets/sprites/fx/"
const ROOT_GROW_SECS: float = 0.4
var _fx_cache: Dictionary = {}
var _root_t0: Dictionary = {}   # instance_id da peça -> ms em que ficou enraizada (visto pela 1ª vez)
var life := PieceLife.new()     # pegar/pousar, tremidinho dos vizinhos, peça ameaçada

func _fx(tex_name: String) -> Texture2D:
	if not _fx_cache.has(tex_name):
		var path: String = FX_DIR + tex_name + ".png"
		_fx_cache[tex_name] = load(path) if ResourceLoader.exists(path) else null
	return _fx_cache[tex_name]

# Quadrado de 32 px de arte, ampliado em ESCALA INTEIRA (pixel perfeito) e centrado.
func _sprite_rect(center: Vector2, cell: float) -> Rect2:
	var px: float = 32.0 * maxf(1.0, floorf(cell / 32.0))
	return Rect2((center - Vector2(px, px) / 2.0).round(), Vector2(px, px))

func setup(p_host: Node2D) -> void:
	host = p_host
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _process(delta: float) -> void:
	if host != null and host.board != null:
		life.update(delta, host)
	queue_redraw()

func _draw() -> void:
	if host == null or host.board == null:
		return

	var board: Board = host.board
	var board_offset: Vector2 = host.board_offset
	var cell_size: float = host.cell_size

	if BoardSkin.has_sprite(board.skin_id):
		# Sprite único 8x8 fatiado em código (moldura + 2 casinhas) e
		# remontado pro tamanho real deste tabuleiro.
		if BoardSkin.frame_over_tiles(board.skin_id):
			# Deserto: a borda de areia/pedra cobre a beirada das casas (como no mapa).
			BoardSkin.draw_tiles(self, board_offset, board.rows, board.cols, cell_size, board.light_tile_tint, board.dark_tile_tint, board.skin_id)
			BoardSkin.draw_frame(self, board_offset, board.rows, board.cols, cell_size, board.frame_tint, board.skin_id)
		else:
			BoardSkin.draw_frame(self, board_offset, board.rows, board.cols, cell_size, board.frame_tint, board.skin_id)
			BoardSkin.draw_tiles(self, board_offset, board.rows, board.cols, cell_size, board.light_tile_tint, board.dark_tile_tint, board.skin_id)
	else:
		for r in range(board.rows):
			for c in range(board.cols):
				var rect = Rect2(board_offset.x + c * cell_size, board_offset.y + r * cell_size, cell_size, cell_size)
				var base_color = board.light_tile_color if (r + c) % 2 == 0 else board.dark_tile_color
				draw_rect(rect, base_color)
				draw_rect(rect, board.grid_border_color, false, 1.0)

	for pos in board.scorched_tiles.keys():
		if board.crystal_tiles.has(pos) or board.snow_tiles.has(pos) or board.water_tiles.has(pos) or board.crust_tiles.has(pos):
			continue   # cristal do Ricochete (junto com as peças) / neve da Avalanche (CumeBossFx)
		var tile_rect = Rect2(board_offset.x + pos.x * cell_size, board_offset.y + pos.y * cell_size, cell_size, cell_size)
		if board.sand_tiles.has(pos):
			_draw_sand_cover(tile_rect, pos)
			continue
		if board.lava_tiles.has(pos) or board.ember_tiles.has(pos):
			_draw_caldeira_tile(tile_rect, pos, board)
			continue
		draw_rect(tile_rect, Color(1.0, 0.3, 0.05, 0.5))
		PixelRenderer.draw_pixel_corners(self, tile_rect, Color(1.0, 0.75, 0.1, 0.95), 8.0, 2.5)

	_draw_fire_tiles(board, board_offset, cell_size)
	_draw_trap_tiles(board, board_offset, cell_size)
	_draw_quicksand_tiles(board, board_offset, cell_size)
	_draw_desert_boss_telegraph(board_offset, cell_size)
	_draw_sandstorm_telegraph(board_offset, cell_size)
	MineBossFx.draw_under(self, host, board, board_offset, cell_size)
	CumeBossFx.draw_under(self, host, board, board_offset, cell_size)
	CaldeiraBossFx.draw_under(self, host, board, board_offset, cell_size)
	CostaFx.draw_under(self, host, board, board_offset, cell_size)
	CostaFx.draw_beam(self, host, board, board_offset, cell_size)
	ArquivoFx.draw_under(self, host, board, board_offset, cell_size)
	_draw_light_tile_laws(board, board_offset, cell_size)

	# Zona Sagrada / Casas de Poder (canal ZONA): só o contorno do bloco central e o
	# ícone da Lei no canto. Não pinta as casas (a água/gelo/lava embaixo continua à vista).
	if board.rule_pipeline != null and (board.rule_pipeline.has_rule("sacred_zone") or board.rule_pipeline.has_rule("power_center")):
		var center_tiles: Array = []
		for r in range(board.rows):
			for c in range(board.cols):
				if board.is_center_tile(r, c):
					center_tiles.append(Vector2i(c, r))
		var zone_rules: Array = board.rule_pipeline.active_rules.filter(func(rr): return rr.id == "sacred_zone" or rr.id == "power_center")
		var both: bool = board.rule_pipeline.has_rule("sacred_zone") and board.rule_pipeline.has_rule("power_center")
		var zone_col := Color(0.9, 0.6, 1.0, 0.95) if board.rule_pipeline.has_rule("sacred_zone") else Color(1.0, 0.88, 0.4, 0.95)
		TileMarks.outline_group(self, center_tiles, board_offset, cell_size, zone_col)
		if both:
			# as duas Leis no mesmo bloco: contorno de dentro com a outra cor
			var inner := Rect2(board_offset + Vector2(center_tiles[0]) * cell_size, Vector2.ONE * cell_size)
			for ct in center_tiles:
				inner = inner.merge(Rect2(board_offset + Vector2(ct) * cell_size, Vector2.ONE * cell_size))
			draw_rect(inner.grow(-maxf(2.0, round(cell_size / 13.0)) * 2.0), Color(1.0, 0.88, 0.4, 0.9), false, maxf(2.0, round(cell_size / 13.0)))
		if not center_tiles.is_empty():
			var first: Vector2i = center_tiles[0]
			for ct in center_tiles:
				if ct.y < first.y or (ct.y == first.y and ct.x < first.x):
					first = ct
			for i in range(zone_rules.size()):
				var ir := Rect2(board_offset + Vector2(first + Vector2i(i, 0)) * cell_size, Vector2.ONE * cell_size)
				TileMarks.zone_icon(self, zone_rules[i], ir, zone_col if i == 0 else Color(1.0, 0.88, 0.4))

	var frog_duel = host.law_duel_with(DuelBoss.LAW_FROG)
	if frog_duel != null:
		# Só desenha o destaque vermelho DEPOIS que as moscas terminarem de
		# pousar — antes disso, hazard_tiles já está preenchido mas as
		# moscas ainda estão voando pra lá, então mostrar o vermelho antes
		# da hora entrega a casa antes da mosca sequer ter chegado.
		var flies_still_landing = host.frog_animation_view != null and host.frog_animation_view.is_spawning_flies
		if not flies_still_landing:
			for pos in frog_duel.hazard_tiles:
				var hazard_rect = Rect2(board_offset.x + pos.x * cell_size, board_offset.y + pos.y * cell_size, cell_size, cell_size)
				draw_rect(hazard_rect, Color(0.85, 0.1, 0.2, 0.35))
				PixelRenderer.draw_pixel_corners(self, hazard_rect, Color(1.0, 0.2, 0.3, 0.85), 8.0, 2.0)

	if host.selected_tile != Vector2i(-1, -1):
		var selected_rect = Rect2(board_offset.x + host.selected_tile.x * cell_size, board_offset.y + host.selected_tile.y * cell_size, cell_size, cell_size)
		PixelRenderer.draw_pixel_selected_tile(self, selected_rect, host.selection_pulse)

	# Indicador de captura obrigatória: só aparece quando o jogador
	# está REALMENTE sendo forçado a capturar (respeita regras como
	# Captura Opcional, que tornam a captura não-obrigatória mesmo
	# disponível) — marca as peças que podem realizá-la com um contorno
	# grosso e pulsante. Continua visível mesmo depois do jogador
	# selecionar outra peça, pra sempre dar pra ver quem tem a captura
	# disponível.
	if host.current_turn == host.human_team:
		var capture_mandatory = true
		if board.rule_pipeline != null:
			capture_mandatory = board.rule_pipeline.is_capture_mandatory(host.human_team, board.human_team_color)

		if capture_mandatory:
			var all_moves = board.get_all_valid_moves(host.human_team)
			var must_capture_from: Dictionary = {}
			for m in all_moves:
				if m.get("is_capture", false) and not m.get("optional", false):
					must_capture_from[m["from"]] = true
			if not must_capture_from.is_empty():
				var pulse_alpha = 0.6 + 0.4 * host.selection_pulse
				for from_pos in must_capture_from.keys():
					var must_rect = Rect2(board_offset.x + from_pos.x * cell_size, board_offset.y + from_pos.y * cell_size, cell_size, cell_size)
					PixelRenderer.draw_pixel_corners(self, must_rect, Color(1.0, 0.65, 0.05, pulse_alpha), 12.0, 4.0)

	# Casa sob o mouse: só nela o marcador mostra o símbolo (losango / X).
	var mouse_cell: Vector2 = (get_local_mouse_position() - board_offset) / cell_size
	var hover_cell := Vector2i(floori(mouse_cell.x), floori(mouse_cell.y))
	for m in host.valid_moves_for_selected:
		var target_rect = Rect2(board_offset.x + m["to"].x * cell_size, board_offset.y + m["to"].y * cell_size, cell_size, cell_size)
		PixelRenderer.draw_pixel_move_target(self, target_rect, m["is_capture"], host.selection_pulse, m["to"] == hover_cell)

	if host.show_enemy_threats:
		var enemy_moves = board.get_all_valid_moves(host.ai_team)
		for em in enemy_moves:
			var threat_rect = Rect2(board_offset.x + em["to"].x * cell_size, board_offset.y + em["to"].y * cell_size, cell_size, cell_size)
			var threat_col = Color(1.0, 0.2, 0.2, 0.4) if em["is_capture"] else Color(1.0, 0.8, 0.2, 0.25)
			draw_rect(threat_rect, threat_col)
			PixelRenderer.draw_pixel_corners(self, threat_rect, Color(1.0, 0.2, 0.2, 0.9), 6.0, 2.0)

	if not host.predicted_ai_move.is_empty():
		var from_pos: Vector2i = host.predicted_ai_move["from"]
		var to_pos: Vector2i = host.predicted_ai_move["to"]
		var prophecy_color = Color(0.85, 0.4, 1.0, 0.9)
		var from_rect = Rect2(board_offset.x + from_pos.x * cell_size, board_offset.y + from_pos.y * cell_size, cell_size, cell_size)
		var to_rect = Rect2(board_offset.x + to_pos.x * cell_size, board_offset.y + to_pos.y * cell_size, cell_size, cell_size)
		draw_rect(from_rect, Color(prophecy_color.r, prophecy_color.g, prophecy_color.b, 0.3))
		draw_rect(to_rect, Color(prophecy_color.r, prophecy_color.g, prophecy_color.b, 0.3))
		PixelRenderer.draw_pixel_corners(self, from_rect, prophecy_color, 8.0, 2.5)
		PixelRenderer.draw_pixel_corners(self, to_rect, prophecy_color, 8.0, 2.5)
		var line_from = board_offset + Vector2(from_pos.x * cell_size + cell_size / 2.0, from_pos.y * cell_size + cell_size / 2.0)
		var line_to = board_offset + Vector2(to_pos.x * cell_size + cell_size / 2.0, to_pos.y * cell_size + cell_size / 2.0)
		draw_line(line_from, line_to, prophecy_color, 3.0)

	if host.action_cards != null and host.action_cards.has_selected_card():
		# carta de dois alvos: o primeiro já escolhido fica marcado em dourado
		var pf: Vector2i = host.action_cards.pending_first
		if pf.x >= 0:
			var pf_rect = Rect2(board_offset.x + pf.x * cell_size, board_offset.y + pf.y * cell_size, cell_size, cell_size)
			draw_rect(pf_rect, Color(1.0, 0.8, 0.3, 0.22))
			PixelRenderer.draw_pixel_corners(self, pf_rect, Color(1.0, 0.85, 0.35), 10.0, 3.0)
		for r in range(board.rows):
			for c in range(board.cols):
				var pos = Vector2i(c, r)
				if host.action_cards.is_target_valid(pos):
					var tile_rect = Rect2(board_offset.x + c * cell_size, board_offset.y + r * cell_size, cell_size, cell_size)
					draw_rect(tile_rect, Color(0.2, 0.8, 1.0, 0.25 * host.selection_pulse))
					PixelRenderer.draw_pixel_corners(self, tile_rect, Color(0.3, 0.9, 1.0, 0.95), 8.0, 2.0)

	for r in range(board.rows):
		for c in range(board.cols):
			var pos = Vector2i(c, r)
			var piece_obj: BoardPiece = board.grid[r][c]

			if pos == host.animating_coronation_tile or pos == host.moving_piece_tile:
				continue

			if piece_obj == Board.EMPTY and board.crystal_tiles.has(pos):
				MineBossFx.draw_crystal(self, board_offset + Vector2(c * cell_size + cell_size / 2.0, r * cell_size + cell_size / 2.0), cell_size, pos)
			if piece_obj != Board.EMPTY:
				# Peças do chefe somem na névoa; árvores e as suas continuam visíveis.
				if piece_obj.owner_team == host.ai_team and host.current_duel != null and host.fog_duel().is_fogged(pos):
					continue
				var center = board_offset + Vector2(c * cell_size + cell_size / 2.0, r * cell_size + cell_size / 2.0)
				var scale_factor = host.piece_spawn_scales.get(pos, 1.0)
				if not piece_obj.is_tree:
					center += life.offset_of(pos, cell_size)
					scale_factor *= life.scale_of(pos)
				_draw_roots_back(piece_obj, center, cell_size * scale_factor)
				PixelRenderer.draw_piece(self, piece_obj, center, cell_size, scale_factor)
				_draw_piece_status(piece_obj, center, cell_size * scale_factor)

	_draw_ricochet_paths(board_offset, cell_size)
	CumeBossFx.draw_over(self, host, board, board_offset, cell_size)
	CaldeiraBossFx.draw_over(self, host, board, board_offset, cell_size)
	CostaFx.draw_over(self, host, board, board_offset, cell_size)
	CostaFx.draw_storm(self, host, board, board_offset, cell_size)
	ArquivoFx.draw_over(self, host, board, board_offset, cell_size)
	_draw_gust_preview(board_offset, cell_size)
	_draw_gust_slide(board, board_offset, cell_size)
	_draw_silence_badges(board, board_offset, cell_size)
	_draw_night_and_status(board, board_offset, cell_size)
	# Foco por Lei: mouse em cima de uma carta de Lei acende só as casas dela
	if "focus_rule_id" in host and String(host.focus_rule_id) != "":
		TileMarks.draw_focus(self, TileMarks.tiles_for_rule(host.focus_rule_id, board, host), board, board_offset, cell_size, host.focus_rule_color)

# Terra Queimada: chamas animadas (spritesheet 8 frames de 64x64, loop a 8 fps)
# sobre as casas em fogo. Cada casa começa num frame diferente pra não piscarem
# em uníssono.
const FIRE_SHEET: String = "res://assets/sprites/fx/chama_sheet.png"
const FIRE_FRAMES: int = 8
const FIRE_FRAME_PX: int = 64
const FIRE_FPS: float = 8.0
var _fire_tex: Texture2D = null

# Ponte (sprite 26x26) sobre a casa clara de um salto das cartas de ponte.
const BRIDGE_VERTICAL: String = "res://assets/sprites/tabuleiro/ponte/ponte_vertical.png"
const BRIDGE_LATERAL: String = "res://assets/sprites/tabuleiro/ponte/ponte_lateral.png"
var _bridge_cache: Dictionary = {}

func _bridge_tex(vertical: bool) -> Texture2D:
	var p: String = BRIDGE_VERTICAL if vertical else BRIDGE_LATERAL
	if not _bridge_cache.has(p):
		_bridge_cache[p] = load(p) if ResourceLoader.exists(p) else null
	return _bridge_cache[p]

# Sprites dos efeitos do chefe do deserto (se faltar um arquivo, vale o desenho em código).
const BOSS_FX_DIR: String = "res://assets/sprites/biomas/deserto/chefe/"
const BOSS_FX_FPS: float = 5.0
const BOSS_FX_FRAME: int = 26
var _boss_fx_cache: Dictionary = {}

func _boss_fx(rel: String) -> Texture2D:
	if not _boss_fx_cache.has(rel):
		var p: String = BOSS_FX_DIR + rel
		_boss_fx_cache[rel] = load(p) if ResourceLoader.exists(p) else null
	return _boss_fx_cache[rel]

# Desenha um quadro (26x26) de uma folha horizontal de animação.
func _draw_fx_frame(tex: Texture2D, rect: Rect2, pos: Vector2i, fps: float) -> void:
	var frames: int = maxi(1, int(tex.get_width() / float(BOSS_FX_FRAME)))
	var f: int = (int(Time.get_ticks_msec() / 1000.0 * fps) + pos.x * 3 + pos.y * 5) % frames
	draw_texture_rect_region(tex, rect, Rect2(f * BOSS_FX_FRAME, 0, BOSS_FX_FRAME, BOSS_FX_FRAME))

# Areia soterrada (Tempestade de Areia / Ampulheta): casa coberta, bloqueada.
# Tempestade (tipo 1) usa a duna com borda; Ampulheta (tipo 2) a duna contínua.
func _draw_sand_cover(rect: Rect2, pos: Vector2i) -> void:
	var kind: int = int(host.board.sand_tiles.get(pos, 1)) if host != null and host.board != null else 1
	var dune: Texture2D = _boss_fx("duna/duna_%s%s.png" % [["a", "b", "c"][(pos.x * 7 + pos.y * 3) % 3], "_borda" if kind == 1 else ""])
	if dune != null:
		draw_texture_rect(dune, rect, false)
		return
	var t: float = Time.get_ticks_msec() / 1000.0
	draw_rect(rect, Color(0.80, 0.64, 0.38, 0.93))
	var u: float = rect.size.x / 100.0
	for k in range(4):
		var y: float = rect.position.y + rect.size.y * (0.18 + 0.22 * k)
		var pts := PackedVector2Array()
		for i in range(9):
			var x: float = rect.position.x + rect.size.x * (float(i) / 8.0)
			pts.append(Vector2(x, y + sin(t * 1.4 + float(i) * 0.9 + float(k) * 1.7 + pos.x + pos.y) * 3.0 * u))
		draw_polyline(pts, Color(0.62, 0.46, 0.24, 0.8), maxf(2.0, 2.0 * u))
	for k in range(5):
		var gx: float = fposmod(float(k) * 37.0 + float(pos.x * 13 + pos.y * 7) + t * 14.0, 100.0)
		var gy: float = fposmod(float(k) * 53.0 + float(pos.x * 5 + pos.y * 17), 100.0)
		draw_rect(Rect2(rect.position + Vector2(gx, gy) * u, Vector2(3, 3) * u), Color(0.95, 0.85, 0.6, 0.85))
	PixelRenderer.draw_pixel_corners(self, rect, Color(0.95, 0.8, 0.5, 0.95), 8.0, 2.0)

# Areia Movediça: espiral escura que gira.
func _draw_quicksand_tiles(board: Board, board_offset: Vector2, cell_size: float) -> void:
	if board.quicksand_tiles.is_empty():
		return
	var t: float = Time.get_ticks_msec() / 1000.0
	var sheet: Texture2D = _boss_fx("areia_movedica/areia_movedica_sheet.png")
	for pos in board.quicksand_tiles.keys():
		var rect := Rect2(board_offset.x + pos.x * cell_size, board_offset.y + pos.y * cell_size, cell_size, cell_size)
		if sheet != null:
			_draw_fx_frame(sheet, rect, pos, BOSS_FX_FPS)
			continue
		draw_rect(rect, Color(0.36, 0.24, 0.12, 0.78))
		var ctr: Vector2 = rect.get_center()
		for k in range(4):
			var rad: float = cell_size * (0.12 + 0.09 * float(k))
			var a0: float = t * (1.6 - 0.3 * float(k)) + float(k) * 1.3
			draw_arc(ctr, rad, a0, a0 + TAU * 0.72, 18, Color(0.85, 0.65, 0.35, 0.75), maxf(2.0, cell_size * 0.025))
		draw_rect(Rect2(ctr - Vector2(2, 2), Vector2(4, 4)), Color(0.2, 0.12, 0.06, 0.95))
		PixelRenderer.draw_pixel_corners(self, rect, Color(0.8, 0.55, 0.25, 0.9), 8.0, 2.0)

# Tempestade de areia: a fileira por onde a próxima rajada vai passar, com setas de
# pixel correndo no sentido do vento. Fica mais forte quando falta 1 rodada.
func _draw_sandstorm_telegraph(board_offset: Vector2, cell_size: float) -> void:
	if host == null or host.current_duel == null or host.current_duel.sandstorm == null or not host.gust_anim.is_empty():
		return
	var st: SandstormMod = host.current_duel.sandstorm
	if st.gust_row < 0:
		return
	var t: float = Time.get_ticks_msec() / 1000.0
	var soon: bool = st.plies_to_gust() <= 2
	var pulse: float = 0.5 + 0.5 * sin(t * (7.0 if soon else 3.5))
	var r: int = st.gust_row
	var rect := Rect2(board_offset.x, board_offset.y + r * cell_size, host.board.cols * cell_size, cell_size)
	draw_rect(rect, Color(0.92, 0.72, 0.38, (0.10 if not soon else 0.16) + 0.10 * pulse))
	var edge := Color(1.0, 0.86, 0.55, 0.55 + 0.35 * pulse)
	var u: float = maxf(2.0, round(cell_size / 22.0))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, u)), edge)
	draw_rect(Rect2(rect.position + Vector2(0, rect.size.y - u), Vector2(rect.size.x, u)), edge)
	# setas ">" (ou "<") de pixel deslizando pela fileira
	var n: int = host.board.cols
	var spd: float = cell_size * (1.6 if soon else 0.8)
	var col := Color(1.0, 0.93, 0.70, 0.75)
	for k in range(n):
		var fx: float = fposmod(float(k) * cell_size + t * spd * float(st.dir), rect.size.x)
		var cx: float = rect.position.x + fx
		var cy: float = rect.position.y + cell_size * 0.5
		for j in range(4):
			# ponta na frente (no sentido do vento), asas para trás
			var ox: float = -float(j) * u * float(st.dir)
			draw_rect(Rect2(Vector2(cx + ox - u * 0.5, cy - u * float(j) - u * 0.5), Vector2(u, u)), col)
			draw_rect(Rect2(Vector2(cx + ox - u * 0.5, cy + u * float(j) - u * 0.5), Vector2(u, u)), col)

# Ricochete: com uma peça selecionada, cada captura que vai bater num cristal
# mostra o caminho inteiro — tracejado até o cristal (por cima da vítima), um
# "V" de luz no cristal e a seta até a casa espelhada onde a peça vai pousar.
func _draw_ricochet_paths(board_offset: Vector2, cell_size: float) -> void:
	if host == null or host.valid_moves_for_selected.is_empty():
		return
	var t: float = Time.get_ticks_msec() / 1000.0
	var pulse: float = 0.5 + 0.5 * sin(t * 6.0)
	var u: float = maxf(2.0, round(cell_size / 22.0))
	var col := Color(0.86, 0.78, 1.0)
	var dark := Color(0.12, 0.08, 0.2, 0.55)
	for m in host.valid_moves_for_selected:
		if not m.has("ricochet"):
			continue
		var a: Vector2 = board_offset + (Vector2(m["from"]) + Vector2(0.5, 0.5)) * cell_size
		var c: Vector2 = board_offset + (Vector2(m["ricochet"]) + Vector2(0.5, 0.5)) * cell_size
		var l: Vector2 = board_offset + (Vector2(m["to"]) + Vector2(0.5, 0.5)) * cell_size
		# 1) ida: pontinhos andando da peça até o cristal
		var d1: Vector2 = (c - a).normalized()
		var len1: float = a.distance_to(c) - cell_size * 0.3
		var step: float = u * 3.0
		var s: float = fposmod(t * cell_size * 0.9, step) + cell_size * 0.3
		while s < len1:
			var q: Vector2 = (a + d1 * s).round()
			draw_rect(Rect2(q - Vector2(u, u) * 0.5 + Vector2(1, 1), Vector2(u, u)), dark)
			draw_rect(Rect2(q - Vector2(u, u) * 0.5, Vector2(u, u)), Color(col, 0.85))
			s += step
		# 2) o cristal brilha (anel de cantos pulsando)
		var cr := Rect2(c - Vector2(cell_size, cell_size) * 0.5, Vector2(cell_size, cell_size))
		draw_rect(cr, Color(0.7, 0.55, 1.0, 0.10 + 0.12 * pulse))
		PixelRenderer.draw_pixel_corners(self, cr.grow(-u), Color(col, 0.6 + 0.4 * pulse), cell_size * 0.2, u)
		# 3) volta: linha cheia do cristal até o pouso, com ponta de seta
		var hit: Vector2 = c.lerp(a, 0.18)
		var d2: Vector2 = (l - hit).normalized()
		var side := Vector2(-d2.y, d2.x)
		var tip: Vector2 = l - d2 * cell_size * 0.22
		var neck: Vector2 = tip - d2 * cell_size * 0.16
		draw_line(hit + Vector2(1, 1), neck + Vector2(1, 1), dark, u)
		draw_line(hit, neck, Color(col, 0.95), u)
		draw_colored_polygon(PackedVector2Array([tip, neck + side * cell_size * 0.11, neck - side * cell_size * 0.11]), Color(col, 0.95))
		# faísca no ponto do choque
		var sp: float = u * (2.0 + 1.5 * pulse)
		draw_rect(Rect2(hit - Vector2(sp, u * 0.5), Vector2(sp * 2.0, u)), Color(1, 1, 1, 0.9))
		draw_rect(Rect2(hit - Vector2(u * 0.5, sp), Vector2(u, sp * 2.0)), Color(1, 1, 1, 0.9))

# Rajada anunciada: cada peça que vai ser empurrada ganha uma SETA grossa (com
# contorno escuro, legível em casa clara e escura) até a casa onde vai parar, e lá
# aparece um "fantasma" da peça piscando. Peça que não tem para onde ir não ganha
# seta (fica parada). Some enquanto a rajada está passando.
func _draw_gust_preview(board_offset: Vector2, cell_size: float) -> void:
	if host == null or host.current_duel == null or not host.gust_anim.is_empty():
		return
	# tempestade de areia (fileira) ou ponte de corda (colunas): mesma leitura
	var st = host.current_duel.sandstorm if host.current_duel.sandstorm != null else host.current_duel.bridge
	if st == null or st.gust_row < 0:
		return
	var t: float = Time.get_ticks_msec() / 1000.0
	var soon: bool = st.plies_to_gust() <= 2
	var pulse: float = 0.5 + 0.5 * sin(t * (7.0 if soon else 3.5))
	var u: float = maxf(2.0, round(cell_size / 22.0))
	var col := Color(1.0, 0.88, 0.5)
	var dark := Color(0.16, 0.10, 0.06, 0.9)
	for mv in st.preview():
		var from: Vector2i = mv[0]
		var to: Vector2i = mv[1]
		var p: BoardPiece = host.board.grid[from.y][from.x]
		if p == Board.EMPTY:
			continue
		if p.owner_team == host.ai_team and host.fog_duel().is_fogged(from):
			continue
		var a: Vector2 = board_offset + (Vector2(from) + Vector2(0.5, 0.5)) * cell_size
		var b: Vector2 = board_offset + (Vector2(to) + Vector2(0.5, 0.5)) * cell_size
		var d: Vector2 = (b - a).normalized()
		var side := Vector2(-d.y, d.x)
		# casa de destino: fundo quente + cantos + fantasma da peça
		var rect := Rect2(board_offset + Vector2(to) * cell_size, Vector2(cell_size, cell_size))
		draw_rect(rect, Color(0.95, 0.72, 0.35, 0.10 + 0.08 * pulse))
		PixelRenderer.draw_pixel_corners(self, rect.grow(-u), Color(col, 0.45 + 0.25 * pulse), cell_size * 0.16, maxf(2.0, u * 0.5))
		var gtex: Texture2D = PixelRenderer.get_piece_texture(p)
		if gtex != null:
			var gs := Vector2(cell_size, cell_size) * 0.74
			draw_texture_rect(gtex, Rect2((b - gs / 2.0).round(), gs), false, Color(1, 1, 1, 0.28 + 0.27 * pulse))
		# seta: do pé da peça até a borda do fantasma, avançando um pouco no ritmo
		var bob: float = (pulse if soon else pulse * 0.5) * u
		var start: Vector2 = a + d * (cell_size * 0.30 + bob)
		var tip: Vector2 = b - d * (cell_size * 0.22 - bob)
		var head_len: float = cell_size * 0.11
		var neck: Vector2 = tip - d * head_len
		var w: float = 2.0
		var acol := Color(col, 0.45 + 0.25 * pulse)
		var shade := Color(dark, 0.25)
		draw_line(start + Vector2(0, 1), neck + Vector2(0, 1), shade, w)
		draw_line(start, neck + d * u * 0.5, acol, w)
		draw_colored_polygon(PackedVector2Array([tip, neck + side * head_len * 0.6, neck - side * head_len * 0.6]), acol)

# Rajada passando: as peças deslizam da origem ao destino com um rastro de areia.
func _draw_gust_slide(board: Board, board_offset: Vector2, cell_size: float) -> void:
	if host == null or host.gust_anim.is_empty():
		return
	# a animação pode sobrar só com "k" (o tween ainda escreve depois de a rajada
	# acabar e o dicionário ser limpo): sem "moves", não há nada para desenhar
	var gust_moves: Array = host.gust_anim.get("moves", [])
	if gust_moves.is_empty():
		return
	var k: float = clampf(float(host.gust_anim.get("k", 0.0)), 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - k, 3.0)
	var u: float = maxf(2.0, round(cell_size / 22.0))
	# a rajada varrendo a fileira: faixas de areia correndo no sentido do vento
	var sandy: bool = bool(host.gust_anim.get("sand", true))
	if sandy:
		var dir: int = int(host.gust_anim.get("dir", 1))
		var row: int = gust_moves[0][0].y
		var w: float = float(board.cols) * cell_size
		var y0: float = board_offset.y + float(row) * cell_size
		var fade: float = sin(k * PI)
		draw_rect(Rect2(board_offset.x, y0, w, cell_size), Color(0.95, 0.78, 0.45, 0.22 * fade))
		for i in range(14):
			var ly: float = y0 + cell_size * (0.1 + 0.8 * fposmod(float(i) * 0.37, 1.0))
			var ln: float = cell_size * (0.5 + 0.4 * fposmod(float(i) * 0.61, 1.0))
			var x: float = fposmod(float(i) * 97.0 + k * w * 1.6, w + ln) - ln
			if dir < 0:
				x = w - x - ln
			var x1: float = clampf(x, 0.0, w)
			var x2: float = clampf(x + ln, 0.0, w)
			if x2 > x1:
				draw_rect(Rect2(Vector2(board_offset.x + x1, ly).round(), Vector2(x2 - x1, u)), Color(1.0, 0.9, 0.65, 0.75 * fade))
	for mv in gust_moves:
		var from: Vector2i = mv[0]
		var to: Vector2i = mv[1]
		var p: BoardPiece = board.grid[to.y][to.x]
		if p == Board.EMPTY:
			continue
		var a: Vector2 = board_offset + (Vector2(from) + Vector2(0.5, 0.5)) * cell_size
		var b: Vector2 = board_offset + (Vector2(to) + Vector2(0.5, 0.5)) * cell_size
		var pos: Vector2 = a.lerp(b, e)
		# rastro: grãos de areia ficando para trás (só na rajada)
		for i in range(10 if sandy else 0):
			var f: float = float(i) / 10.0
			var q: Vector2 = a.lerp(pos, f) + Vector2(sin(float(i) * 2.3 + k * 9.0), cos(float(i) * 1.7)) * cell_size * 0.12
			draw_rect(Rect2(q.round(), Vector2(u, u)), Color(0.95, 0.82, 0.55, 0.25 + 0.55 * f * (1.0 - k * 0.6)))
		if p.owner_team == host.ai_team and host.current_duel != null and host.fog_duel().is_fogged(to) and host.fog_duel().is_fogged(from):
			continue
		PixelRenderer.draw_piece(self, p, pos, cell_size, 1.0)

# Casas que a lei do chefe do deserto vai afetar no próximo ciclo.
func _draw_desert_boss_telegraph(board_offset: Vector2, cell_size: float) -> void:
	var duel: DuelBossDesert = IrmaoRotation.duel_of(host, DuelBossDesert)
	if duel == null:
		return
	if duel.telegraph_tiles.is_empty():
		return
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 4.0)
	var warn: Texture2D = _boss_fx("alerta/alerta_a_sol.png" if duel.law_id == DuelBossDesert.LAW_SUN else "alerta/alerta_b_ampulheta.png")
	if warn != null:
		for wpos in duel.telegraph_tiles:
			var wrect := Rect2(board_offset.x + wpos.x * cell_size, board_offset.y + wpos.y * cell_size, cell_size, cell_size)
			draw_rect(wrect, Color(1.0, 0.5, 0.15, 0.08 + 0.10 * pulse) if duel.law_id == DuelBossDesert.LAW_SUN else Color(0.9, 0.75, 0.45, 0.08 + 0.10 * pulse))
			draw_texture_rect(warn, wrect, false, Color(1, 1, 1, 0.75 + 0.25 * pulse))
		return
	var fill := Color(1.0, 0.45, 0.1, 0.10 + 0.14 * pulse) if duel.law_id == DuelBossDesert.LAW_SUN else Color(0.9, 0.72, 0.4, 0.10 + 0.14 * pulse)
	var edge := Color(1.0, 0.6, 0.2, 0.9) if duel.law_id == DuelBossDesert.LAW_SUN else Color(0.95, 0.8, 0.5, 0.9)
	for pos in duel.telegraph_tiles:
		var rect := Rect2(board_offset.x + pos.x * cell_size, board_offset.y + pos.y * cell_size, cell_size, cell_size)
		draw_rect(rect, fill)
		PixelRenderer.draw_pixel_corners(self, rect, edge, 8.0, 2.0)

# Mãos Sombrias: uma mão escura de dedos curvados brotando da casa, com brilho
# violeta (visível só para o dono, o jogador).
func _draw_trap_tiles(board: Board, board_offset: Vector2, cell_size: float) -> void:
	if board.trap_tiles.is_empty():
		return
	var t = Time.get_ticks_msec() / 1000.0
	for pos in board.trap_tiles.keys():
		if int(board.trap_tiles[pos]["team"]) != board.human_team_color:
			continue   # armadilha da IA: escondida do jogador
		var rect = Rect2(board_offset.x + pos.x * cell_size, board_offset.y + pos.y * cell_size, cell_size, cell_size)
		var glow = 0.5 + 0.5 * sin(t * 3.0 + pos.x + pos.y)
		draw_rect(rect.grow(-cell_size * 0.1), Color(0.35, 0.18, 0.5, 0.18 + 0.12 * glow))
		var u: float = cell_size / 16.0
		var o: Vector2 = rect.position
		var dark = Color(0.12, 0.07, 0.18, 0.95)
		var mid = Color(0.28, 0.16, 0.4, 0.95)
		var lit = Color(0.62, 0.42, 0.85, 0.9)
		# Pulso e palma
		draw_rect(Rect2(o + Vector2(6, 10) * u, Vector2(4, 5) * u), dark)
		draw_rect(Rect2(o + Vector2(5, 7) * u, Vector2(6, 4) * u), mid)
		# Dedos curvados (balançam de leve)
		var sway: float = sin(t * 2.5 + pos.x) * 0.4
		for i in range(4):
			var fx: float = 5.0 + i * 1.7
			var fh: float = 4.0 - abs(i - 1.5) * 0.7
			draw_rect(Rect2(o + Vector2(fx + sway * (i - 1.5) * 0.3, 7.0 - fh) * u, Vector2(1.2, fh) * u), mid)
			draw_rect(Rect2(o + Vector2(fx + sway * (i - 1.5) * 0.3, 7.0 - fh) * u, Vector2(1.2, 1.0) * u), lit)
		# Polegar
		draw_rect(Rect2(o + Vector2(3.6, 8) * u, Vector2(1.6, 2.2) * u), mid)
		draw_rect(Rect2(o + Vector2(3.6, 8) * u, Vector2(1.6, 0.9) * u), lit)
		PixelRenderer.draw_pixel_corners(self, rect, Color(0.75, 0.55, 0.95, 0.9), 8.0, 2.0)

# Obstáculos do mapa da Caldeira: casa de lava (ilha) / casa em brasa com as rodadas que
# faltam para esfriar (duelo chamuscado). Arte animada das casas da Caldeira.
const _CALDEIRA_CASAS := "res://assets/sprites/biomas/caldeira/tabuleiro/casas/anim/"
static var _cald_tex: Dictionary = {}

static func _cald_frame(kind: String, light: bool, f: int) -> Texture2D:
	var key: String = "%s_%s_f%d" % [kind, "clara" if light else "escura", f % 4 + 1]
	if not _cald_tex.has(key):
		var p: String = _CALDEIRA_CASAS + key + ".png"
		_cald_tex[key] = load(p) if ResourceLoader.exists(p) else null
	return _cald_tex[key]

const _CALDEIRA_LAGO := "res://assets/sprites/biomas/caldeira/tabuleiro/lagos/anim/lago_1111_f%d.png"

static func _lago_frame(f: int) -> Texture2D:
	var key: String = "lago_f%d" % (f % 4 + 1)
	if not _cald_tex.has(key):
		var p: String = _CALDEIRA_LAGO % (f % 4 + 1)
		_cald_tex[key] = load(p) if ResourceLoader.exists(p) else null
	return _cald_tex[key]

func _draw_caldeira_tile(rect: Rect2, pos: Vector2i, board: Board) -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	var light: bool = (pos.x + pos.y) % 2 == 0
	var lava: bool = board.lava_tiles.has(pos)
	if lava:
		# lava de borda a borda (a peça do miolo do lago do mapa, animada); casas de lava
		# vizinhas emendam e só a beira que encosta em casa de pedra ganha a crosta
		var lt: Texture2D = _lago_frame(int(t * 5.0))
		if lt != null:
			draw_texture_rect(lt, rect, false)
		else:
			draw_rect(rect, Color(0.94, 0.4, 0.16))
		var u: float = maxf(1.0, roundf(rect.size.x / 26.0))
		var crust := Color("#7a2420")
		var hot := Color("#c63a22")
		for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var nb: Vector2i = pos + d
			if board.lava_tiles.has(nb) or not board.is_valid_pos(nb.y, nb.x):
				continue
			var outer: Rect2
			var inner: Rect2
			match d:
				Vector2i(0, -1):
					outer = Rect2(rect.position, Vector2(rect.size.x, u))
					inner = Rect2(rect.position + Vector2(0, u), Vector2(rect.size.x, u))
				Vector2i(0, 1):
					outer = Rect2(rect.position + Vector2(0, rect.size.y - u), Vector2(rect.size.x, u))
					inner = Rect2(rect.position + Vector2(0, rect.size.y - u * 2.0), Vector2(rect.size.x, u))
				Vector2i(-1, 0):
					outer = Rect2(rect.position, Vector2(u, rect.size.y))
					inner = Rect2(rect.position + Vector2(u, 0), Vector2(u, rect.size.y))
				_:
					outer = Rect2(rect.position + Vector2(rect.size.x - u, 0), Vector2(u, rect.size.y))
					inner = Rect2(rect.position + Vector2(rect.size.x - u * 2.0, 0), Vector2(u, rect.size.y))
			draw_rect(inner, hot)
			draw_rect(outer, crust)
		return
	var tex: Texture2D = _cald_frame("casa_brasa", light, int(t * 5.0) + pos.x + pos.y)
	if tex != null:
		draw_texture_rect(tex, rect, false)
	else:
		draw_rect(rect, Color(0.9, 0.3, 0.05, 0.8))
	var turns: int = int(board.scorched_tiles.get(pos, 0))
	var fs: int = int(rect.size.y * 0.55)
	var base_y: float = rect.position.y + rect.size.y * 0.5 + fs * 0.32
	var txt: String = str(turns)
	draw_string(_BADGE_FONT, Vector2(rect.position.x + 2.0, base_y + 2.0), Loc.t(txt), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, Color(0.12, 0.05, 0.05))
	draw_string(_BADGE_FONT, Vector2(rect.position.x, base_y), Loc.t(txt), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, Color(1.0, 0.92, 0.6))

func _draw_fire_tiles(board: Board, board_offset: Vector2, cell_size: float) -> void:
	if _fire_tex == null and ResourceLoader.exists(FIRE_SHEET):
		_fire_tex = load(FIRE_SHEET)
	var t = Time.get_ticks_msec() / 1000.0
	var sun_sheet: Texture2D = _boss_fx("chao_escaldante/chao_escaldante_sheet.png") if not board.sun_tiles.is_empty() else null
	for pos in board.fire_tiles.keys():
		var rect = Rect2(board_offset.x + pos.x * cell_size, board_offset.y + pos.y * cell_size, cell_size, cell_size)
		if sun_sheet != null and board.sun_tiles.has(pos):
			# Sol Escaldante: chão rachado em brasa (arte própria) no lugar das chamas.
			_draw_fx_frame(sun_sheet, rect, pos, BOSS_FX_FPS)
			continue
		# Canal ZONA de perigo: chamas baixas só na metade de baixo da casa (o chão
		# continua legível) e contorno vermelho em volta do grupo de casas em fogo.
		draw_rect(Rect2(rect.position + Vector2(0, rect.size.y * 0.6), Vector2(rect.size.x, rect.size.y * 0.4)), Color(0.45, 0.1, 0.08, 0.35 + 0.06 * sin(t * 6.0 + pos.x + pos.y)))
		if _fire_tex != null:
			var f: int = (int(t * FIRE_FPS) + pos.x * 3 + pos.y * 5) % FIRE_FRAMES
			var src := Rect2(f * FIRE_FRAME_PX, FIRE_FRAME_PX * 0.35, FIRE_FRAME_PX, FIRE_FRAME_PX * 0.65)
			draw_texture_rect_region(_fire_tex, Rect2(rect.position + Vector2(rect.size.x * 0.1, rect.size.y * 0.45), Vector2(rect.size.x * 0.8, rect.size.y * 0.55)), src)
	var fire_only: Array = board.fire_tiles.keys().filter(func(fp): return not board.sun_tiles.has(fp))
	if not fire_only.is_empty():
		TileMarks.outline_group(self, fire_only, board_offset, cell_size, Color(TileMarks.DANGER, 0.9))

# Marcas de status na peça: bolha azul = escudo (Lei do Luto); grade violeta = imobilizada (Emboscada);
# selo dourado com número = Dama temporária (Herdeiro, turnos restantes).
func _draw_piece_status(piece: BoardPiece, center: Vector2, size: float) -> void:
	if host.board != null and not piece.is_tree and host.board.counterstrike_turns.get(piece.owner_team, 0) > 0:
		_draw_counterstrike_spikes(center, size)
	CumeBossFx.draw_piece_marks(self, piece, center, size)
	if piece.rooted_turns > 0 and piece.winded:
		CumeBossFx.draw_winded(self, center, size)
	elif piece.rooted_turns > 0 and piece.dazzled:
		MineBossFx.draw_dazzle(self, center, size)
	elif piece.rooted_turns > 0 and (piece.pinched or piece.clocked or piece.stunned):
		pass   # Beliscada / Perdeu a hora / Atordoada: o selo próprio vem do CostaFx / ArquivoFx (sem corrente por cima)
	elif piece.rooted_turns > 0 and host.board != null and host.board.hungry_roots_team != 0:
		_draw_roots_front(piece, center, size)
	elif piece.rooted_turns > 0:
		_draw_chained(center, size, piece.rooted_turns)
	if piece.fuse:
		# Estopim: pavio aceso no canto superior esquerdo.
		var fc = center + Vector2(-size * 0.3, -size * 0.3)
		var fp = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)
		draw_circle(fc, size * 0.13, Color(0.14, 0.08, 0.06))
		draw_arc(fc, size * 0.13, 0, TAU, 16, Color(1.0, 0.55, 0.15), 2.0)
		draw_circle(fc + Vector2(size * 0.04, -size * 0.09), size * (0.05 + 0.03 * fp), Color(1.0, 0.85, 0.3))
	if piece.shield_turns > 0:
		_draw_shielded(center, size, piece.shield_turns)
	if piece.temp_king_turns > 0:
		var badge = center + Vector2(size * 0.3, -size * 0.3)
		draw_circle(badge, size * 0.15, Color(0.14, 0.1, 0.17))
		draw_arc(badge, size * 0.15, 0, TAU, 16, Color(0.85, 0.65, 0.25), 2.0)
		var font = ThemeDB.fallback_font
		# Centraliza de verdade: caixa de largura = diâmetro do círculo, e a
		# linha de base calculada pela altura real da fonte.
		var fs = int(size * 0.2)
		var txt = str(piece.temp_king_turns)
		var r = size * 0.15
		var base_y = badge.y + (font.get_ascent(fs) - font.get_descent(fs)) / 2.0
		draw_string(font, Vector2(badge.x - r, base_y), Loc.t(txt), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(1.0, 0.9, 0.5))

# --- Marcas de status em pixel art (mesmo tamanho de pixel das peças) ---------------
func _pix_unit(size: float) -> float:
	return maxf(2.0, roundf(size / 24.0))

# Desenha um desenho de pixels (linhas de texto) centrado em `c`; cada letra é uma cor
# da paleta, "." é vazio.
func _draw_pix(c: Vector2, u: float, rows: Array, pal: Dictionary, alpha: float = 1.0) -> void:
	var h: int = rows.size()
	var w: int = String(rows[0]).length()
	var o: Vector2 = (c - Vector2(w, h) * u * 0.5).round()
	for y in range(h):
		var row: String = rows[y]
		for x in range(w):
			var ch: String = row[x]
			if ch == "." or not pal.has(ch):
				continue
			var col: Color = pal[ch]
			draw_rect(Rect2(o + Vector2(x, y) * u, Vector2(u, u)), Color(col, col.a * alpha))

const _SHIELD_BADGE: Array = [
	"..OOOOOOO..",
	".OHHHHHHHO.",
	"OHBBBBBBBHO",
	"OHBBBBBBBHO",
	"OHBBBBBBBHO",
	"OHBBBBBBBHO",
	"OHBBBBBBBHO",
	".OHBBBBBHO.",
	".OHBBBBBHO.",
	"..OHBBBHO..",
	"...OHBHO...",
	"....OOO....",
]
const _PADLOCK: Array = [
	"..OOOOO..",
	".OHHHHHO.",
	".OH...HO.",
	".OH...HO.",
	"OOOOOOOOO",
	"OGGGGGGGO",
	"OGGGKGGGO",
	"OGGKKKGGO",
	"OGGGKGGGO",
	"ODDDDDDDO",
	"OOOOOOOOO",
]

# Escudo: anel de pixels azul-claro girando em volta da peça + selo de escudo com os
# turnos que faltam (canto de baixo à esquerda).
func _draw_shielded(center: Vector2, size: float, turns: int) -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	var u: float = _pix_unit(size)
	var rad: float = size * 0.5
	var steps: int = int(TAU * rad / u)
	var rot: int = int(t * 10.0)
	for i in range(steps):
		var seg: int = (i + rot) % 8
		if seg >= 5:
			continue
		var a: float = TAU * float(i) / float(steps)
		var p: Vector2 = (center + Vector2(cos(a), sin(a)) * rad - Vector2(u, u) * 0.5).round()
		var col := Color("#e8f4ff") if seg == 2 else Color("#7fb6ff")
		draw_rect(Rect2(p, Vector2(u, u)), Color(col, 0.9))
	# brilhinhos subindo pelo anel
	for j in range(2):
		var a2: float = t * 2.2 + PI * float(j)
		var q: Vector2 = (center + Vector2(cos(a2), sin(a2)) * (rad - u * 2.0) - Vector2(u, u) * 0.5).round()
		draw_rect(Rect2(q, Vector2(u, u)), Color(1, 1, 1, 0.8))
	var sc: Vector2 = center + Vector2(-size * 0.32, size * 0.26)
	_draw_pix(sc, u, _SHIELD_BADGE, {"O": Color("#1b2340"), "H": Color("#cfe6ff"), "B": Color("#3b6cc4")})
	# número no miolo azul do escudo (a parte larga, um pouco acima do meio do desenho)
	var so: Vector2 = (sc - Vector2(11, 12) * u * 0.5).round()
	_draw_pix_number(so + Vector2(5.5, 5.0) * u, str(turns), maxi(1, int(roundf(u * 0.5))), Color(1, 1, 1), Color("#1b2340"))

# Número em pixel art nítido (fonte Domina Serifa: cada pixel da letra = `k` pixels da tela; o
# tamanho da fonte tem que ser 16*k, senão os pixels da letra saem tortos), com o
# desenho dos algarismos (não a caixa da fonte) centrado em `c` e alinhado à grade.
func _draw_pix_number(c: Vector2, txt: String, k: int, col: Color, shadow: Color) -> void:
	var fs: int = 16 * k
	var ink_w: float = _BADGE_FONT.get_string_size(Loc.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x - float(k)
	var top_left: Vector2 = (c - Vector2(ink_w, 7.0 * k) * 0.5).round()
	var base: Vector2 = top_left + Vector2(0, 7.0 * k)    # a tinta vai de base-7k até base
	draw_string(_BADGE_FONT, base + Vector2(k, k), Loc.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, shadow)
	draw_string(_BADGE_FONT, base, Loc.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

# Presa (Emboscada, Mão Sombria...): duas correntes cruzadas por cima da peça e um
# cadeado embaixo, com os turnos que faltam.
func _draw_chained(center: Vector2, size: float, turns: int) -> void:
	var u: float = _pix_unit(size)
	var reach: float = size * 0.4
	var dark := Color("#2a2236")
	var mid := Color("#6e6083")
	var lite := Color("#b9aed0")
	for sgn in [-1.0, 1.0]:
		var a: Vector2 = center + Vector2(-reach, -reach * sgn)
		var b: Vector2 = center + Vector2(reach, reach * sgn)
		var n: int = int(a.distance_to(b) / (u * 2.5))
		for i in range(n + 1):
			var p: Vector2 = a.lerp(b, float(i) / float(n))
			var o: Vector2 = (p - Vector2(u, u) * 1.5).round()
			# elo: quadradinho vazado 3x3 (alternando claro/escuro para parecer corrente)
			draw_rect(Rect2(o, Vector2(u * 3.0, u)), lite if i % 2 == 0 else mid)
			draw_rect(Rect2(o + Vector2(0, u), Vector2(u, u)), mid)
			draw_rect(Rect2(o + Vector2(u * 2.0, u), Vector2(u, u)), mid)
			draw_rect(Rect2(o + Vector2(0, u * 2.0), Vector2(u * 3.0, u)), dark)
	var lc: Vector2 = center + Vector2(0, size * 0.3)
	_draw_pix(lc, u, _PADLOCK, {"O": dark, "H": lite, "G": Color("#c99a3a"), "K": Color("#3a2410"), "D": Color("#8a5428")})
	var fs: int = int(u * 6.0)
	if turns > 0 and turns < 99:
		var tx := str(turns)
		var by: float = lc.y + u * 1.5 + (_BADGE_FONT.get_ascent(fs) - _BADGE_FONT.get_descent(fs)) / 2.0
		draw_string(_BADGE_FONT, Vector2(lc.x + u * 4.0 + u * 0.5, by + u * 0.5), Loc.t(tx), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, dark)
		draw_string(_BADGE_FONT, Vector2(lc.x + u * 4.0, by), Loc.t(tx), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1))

# Contragolpe: coroa de espinhos em PIXEL ART saindo da BORDA da peça (8 espinhos:
# 4 retos e 4 na diagonal), na mesma grade de pixels da arte da peça (a peça é
# desenhada com 82% da casa, arte de 32 px com o disco de raio 14). Roxos com contorno
# escuro e ponta vermelha; a ponta acende e apaga em degrau (pulso).
const _SPIKE_STRAIGHT: Array = [   # apontando para cima; âncora = meio da linha de baixo (no contorno da peça)
	"..O..",
	".ORO.",
	".OrO.",
	"OLPDO",
	"OLPDO",
	"OPPDO",
]
const _SPIKE_DIAG: Array = [       # apontando para cima-direita; âncora = canto de baixo-esquerdo.
	"....OO",                      # a base larga entra por cima do contorno da peça, então
	"...ORO",                      # o espinho fica grudado na borda (nada de espinho solto)
	"..OrDO",
	".OLPO.",
	"OLPDO.",
	"OPDO..",
]
const _PIECE_ART_PX: float = 32.0
const _PIECE_DISC_R: float = 14.0
const _PIECE_FRAC: float = 0.82

func _draw_counterstrike_spikes(center: Vector2, size: float) -> void:
	var u: float = size * _PIECE_FRAC / _PIECE_ART_PX          # 1 pixel da arte da peça
	var origin: Vector2 = center - Vector2(size, size) * _PIECE_FRAC * 0.5
	var step: bool = int(Time.get_ticks_msec() / 260.0) % 2 == 0
	var pal := {"O": Color("#24162e"), "P": Color("#6a4a8a"), "L": Color("#9a7ac0"), "D": Color("#4a3266"),
		"R": Color("#ff5a5a") if step else Color("#d0303a"), "r": Color("#b02a3a")}
	# âncoras no contorno do disco (pixels da arte; o disco vai de 2 a 29): retos no
	# meio de cada lado, diagonais no último pixel do disco a 45°
	var anchors := [
		[Vector2i(16, 2), 0, false], [Vector2i(23, 8), 0, true],
		[Vector2i(29, 16), 1, false], [Vector2i(23, 23), 1, true],
		[Vector2i(15, 29), 2, false], [Vector2i(8, 23), 2, true],
		[Vector2i(2, 15), 3, false], [Vector2i(8, 8), 3, true],
	]
	for an in anchors:
		_draw_spike(origin, u, an[0], int(an[1]), bool(an[2]), pal)

func _draw_spike(origin: Vector2, u: float, anchor_px: Vector2i, rot: int, diag: bool, pal: Dictionary) -> void:
	var rows: Array = _SPIKE_DIAG if diag else _SPIKE_STRAIGHT
	var h: int = rows.size()
	var w: int = String(rows[0]).length()
	var anchor := Vector2i(0, h - 1) if diag else Vector2i(int(w / 2.0), h - 1)
	for y in range(h):
		var row: String = rows[y]
		for x in range(w):
			var ch: String = row[x]
			if ch == "." or not pal.has(ch):
				continue
			var d := Vector2i(x, y) - anchor
			for k in range(rot):
				d = Vector2i(-d.y, d.x)                         # 90° no sentido horário
			var q: Vector2 = Vector2(anchor_px + d)
			var a: Vector2 = (origin + q * u).round()
			var b: Vector2 = (origin + (q + Vector2.ONE) * u).round()
			draw_rect(Rect2(a, b - a), pal[ch])

const _BADGE_FONT := preload("res://assets/fonts/domina_serifa.ttf")

# Silêncio: plaquinha "CARTAS SILENCIADAS (n)" na borda do tabuleiro do lado do
# time silenciado (embaixo = jogador, em cima = inimigo).
func _draw_silence_badges(board: Board, board_offset: Vector2, cell_size: float) -> void:
	if board == null or board.silenced_turns.is_empty():
		return
	for team in board.silenced_turns.keys():
		var n: int = int(board.silenced_turns[team])
		if n <= 0:
			continue
		var mine: bool = team == host.human_team
		# com cartas na mão, as próprias cartas mostram correntes + cadeado com os
		# turnos (SilenceLockOverlay); a plaquinha só aparece com a mão vazia
		if _hand_size(mine) > 0:
			continue
		var txt: String = ("SUAS CARTAS SILENCIADAS (%d)" if mine else "CARTAS DO INIMIGO SILENCIADAS (%d)") % n
		var fs: int = 32
		var w: float = _BADGE_FONT.get_string_size(Loc.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 28.0
		var h: float = 30.0
		# no quarto direito da borda, para não cobrir a carta da mão no meio
		var cx: float = board_offset.x + board.cols * cell_size * 0.72
		var y: float = (board_offset.y + board.rows * cell_size + 14.0) if mine else (board_offset.y - 14.0 - h)
		var rect := Rect2(Vector2(cx - w / 2.0, y).round(), Vector2(w, h))
		draw_rect(rect.grow(3), Color(0.12, 0.09, 0.15, 0.95))
		draw_rect(rect, Color(0.22, 0.24, 0.36, 0.95))
		PixelRenderer.draw_pixel_corners(self, rect.grow(3), Color(0.7, 0.8, 1.0), 8.0, 3.0)
		draw_string(_BADGE_FONT, Vector2(rect.position.x, rect.position.y + h * 0.5 + 9.0), Loc.t(txt), HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(0.82, 0.88, 1.0))

func _hand_size(mine: bool) -> int:
	if mine:
		var ac = host.get("action_cards")
		if ac != null and ac.card_deck_mgr != null:
			return ac.card_deck_mgr.hand.size()
	else:
		var tc = host.get("turn_controller")
		if tc != null and tc.ai_deck_mgr != null:
			return tc.ai_deck_mgr.hand.size()
	return 0

# Idade (s) das raízes desta peça: começa a contar na 1ª vez que ela é vista
# enraizada; some do registro quando a peça é liberada.
func _roots_age(piece: BoardPiece) -> float:
	var id: int = piece.get_instance_id()
	if piece.rooted_turns <= 0 or host.board == null or host.board.hungry_roots_team == 0:
		_root_t0.erase(id)
		return -1.0
	if not _root_t0.has(id):
		_root_t0[id] = Time.get_ticks_msec()
	return float(Time.get_ticks_msec() - int(_root_t0[id])) / 1000.0

# Camada de TRÁS (desenhada antes da peça): raízes cruzadas na base.
func _draw_roots_back(piece: BoardPiece, center: Vector2, size: float) -> void:
	var age: float = _roots_age(piece)
	if age < ROOT_GROW_SECS:
		return
	var tex: Texture2D = _fx("raizes_tras")
	if tex != null:
		draw_texture_rect(tex, _sprite_rect(center, size), false)

# Camada da FRENTE (depois da peça): crescendo (spritesheet) e depois as garras.
func _draw_roots_front(piece: BoardPiece, center: Vector2, size: float) -> void:
	var age: float = _roots_age(piece)
	var grow: Texture2D = _fx("raizes_sheet")
	var front: Texture2D = _fx("raizes_frente")
	if grow == null or front == null or _fx("raizes_tras") == null:
		_draw_roots(center, size)
		return
	var rect: Rect2 = _sprite_rect(center, size)
	if age < ROOT_GROW_SECS:
		var f: int = clampi(int(age / (ROOT_GROW_SECS / 4.0)), 0, 3)
		draw_texture_rect_region(grow, rect, Rect2(f * 32, 0, 32, 32))
	else:
		draw_texture_rect(front, rect, false)

# Reserva procedural (sem os sprites): raízes saindo da base da peça (peça presa por 1 turno).
func _draw_roots(center: Vector2, size: float) -> void:
	var brown := Color(0.36, 0.22, 0.1, 0.95)
	var green := Color(0.4, 0.8, 0.3, 0.95)
	var base_y: float = center.y + size * 0.26
	for i in range(-2, 3):
		var a := Vector2(center.x + i * size * 0.08, base_y)
		var mid := Vector2(center.x + i * size * 0.15, base_y + size * (0.10 + 0.02 * absi(i)))
		var b := Vector2(center.x + i * size * 0.2 + (size * 0.05 if i % 2 == 0 else -size * 0.04), base_y + size * 0.19)
		draw_polyline(PackedVector2Array([a, mid, b]), brown, 3.0)
		draw_rect(Rect2(b - Vector2(2, 2), Vector2(4, 4)), green)
	draw_arc(center, size * 0.4, PI * 0.15, PI * 0.85, 10, Color(0.4, 0.8, 0.3, 0.55), 2.0)

# Leis do Chefe que vivem nas casas CLARAS: Cipós e Vaga-lumes.
func _draw_light_tile_laws(board: Board, board_offset: Vector2, cell_size: float) -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	for pos in board.vine_tiles.keys():
		_draw_vine(Rect2(board_offset.x + pos.x * cell_size, board_offset.y + pos.y * cell_size, cell_size, cell_size), t, pos)
	# Pontes das cartas (sprite 26x26 sobre a casa clara); na última rodada piscam.
	for pos in board.bridge_tiles.keys():
		var br: Dictionary = board.bridge_tiles[pos]
		var bridge: Texture2D = _bridge_tex(bool(br["vertical"]))
		if bridge == null:
			continue
		var fade: float = 1.0 if int(br["turns"]) > 1 else 0.65 + 0.35 * (0.5 + 0.5 * sin(t * 6.0))
		draw_texture_rect(bridge, Rect2(board_offset.x + pos.x * cell_size, board_offset.y + pos.y * cell_size, cell_size, cell_size), false, Color(1, 1, 1, fade))
	_draw_lit_tiles(board, board_offset, cell_size, t)
	if board.firefly_tiles.is_empty():
		return
	var duel = host.law_duel_with(DuelBoss.LAW_FIREFLIES)
	var now_ms: int = Time.get_ticks_msec()
	# Zona protegida: as 4 casas de lado de cada vaga-lume brilham de leve.
	for pos in board.firefly_tiles.keys():
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = pos + d
			if q.x < 0 or q.y < 0 or q.x >= board.cols or q.y >= board.rows:
				continue
			var qr := Rect2(board_offset.x + q.x * cell_size, board_offset.y + q.y * cell_size, cell_size, cell_size)
			draw_rect(qr, Color(0.95, 1.0, 0.5, 0.10 + 0.04 * sin(t * 3.0 + q.x + q.y)))
			PixelRenderer.draw_pixel_corners(self, qr, Color(0.95, 1.0, 0.55, 0.55), 6.0, 2.0)
	for pos in board.firefly_tiles.keys():
		var center := board_offset + Vector2(pos.x * cell_size + cell_size / 2.0, pos.y * cell_size + cell_size / 2.0)
		# Desliza da casa anterior se acabou de se mover.
		if duel is DuelBoss:
			for fm in duel.firefly_moves:
				if fm["to"] == pos:
					var k: float = clampf(float(now_ms - int(fm["t0"])) / float(DuelBoss.FIREFLY_ANIM_MS), 0.0, 1.0)
					if k < 1.0:
						var from_c := board_offset + Vector2(fm["from"].x * cell_size + cell_size / 2.0, fm["from"].y * cell_size + cell_size / 2.0)
						center = from_c.lerp(center, k * k * (3.0 - 2.0 * k))
		_draw_firefly(center, cell_size, t, pos)
	# Próximo passo (marcado): linha pontilhada + anel na casa de destino.
	if duel is DuelBoss:
		for from_p in duel.firefly_plan.keys():
			var to_p: Vector2i = duel.firefly_plan[from_p]
			if to_p == from_p or not board.firefly_tiles.has(from_p):
				continue
			var a := board_offset + Vector2(from_p.x * cell_size + cell_size / 2.0, from_p.y * cell_size + cell_size / 2.0)
			var b := board_offset + Vector2(to_p.x * cell_size + cell_size / 2.0, to_p.y * cell_size + cell_size / 2.0)
			draw_dashed_line(a, b, Color(0.95, 1.0, 0.5, 0.45), 2.0, 6.0)
			var ptex: Texture2D = _fx("vagalume_proximo")
			if ptex != null:
				draw_texture_rect(ptex, _sprite_rect(b, cell_size), false)
			else:
				draw_arc(b, cell_size * 0.14 + 1.5 * sin(t * 4.0), 0, TAU, 14, Color(0.95, 1.0, 0.5, 0.6), 2.0)

# Casas acesas pela carta Acender Casa: luz quente fixa + brilho nas 4 casas de
# lado (só as do time protegido, que são as que de fato ficam a salvo).
func _draw_lit_tiles(board: Board, board_offset: Vector2, cell_size: float, t: float) -> void:
	for pos in board.lit_tiles.keys():
		var info: Dictionary = board.lit_tiles[pos]
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = pos + d
			if q.x < 0 or q.y < 0 or q.x >= board.cols or q.y >= board.rows:
				continue
			var occ: BoardPiece = board.grid[q.y][q.x]
			if occ == Board.EMPTY or occ.owner_team != info["team"]:
				continue
			var qr := Rect2(board_offset.x + q.x * cell_size, board_offset.y + q.y * cell_size, cell_size, cell_size)
			draw_rect(qr, Color(1.0, 0.88, 0.4, 0.12 + 0.04 * sin(t * 3.0 + q.x + q.y)))
			PixelRenderer.draw_pixel_corners(self, qr, Color(1.0, 0.9, 0.45, 0.6), 6.0, 2.0)
		var center := board_offset + Vector2(pos.x * cell_size + cell_size / 2.0, pos.y * cell_size + cell_size / 2.0)
		draw_circle(center, cell_size * 0.40, Color(1.0, 0.85, 0.35, 0.10 + 0.04 * sin(t * 2.5 + pos.x)))
		_draw_firefly(center, cell_size, t, pos)
		# Pontinhos = turnos restantes.
		var u: float = maxf(2.0, floorf(cell_size / 16.0))
		for i in range(int(info["turns"])):
			draw_rect(Rect2((center + Vector2((i - (int(info["turns"]) - 1) / 2.0) * u * 2.5 - u / 2.0, cell_size * 0.36)).floor(), Vector2(u, u)), Color(1.0, 0.92, 0.5))

func _draw_firefly(center: Vector2, cell: float, t: float, pos: Vector2i) -> void:
	var ftex: Texture2D = _fx("vagalume_sheet")
	if ftex != null:
		var fph: float = t * 2.4 + pos.x * 1.7 + pos.y * 2.3
		var fc := center + Vector2(sin(fph) * 0.05, cos(fph * 1.3) * 0.05) * cell
		var ff: int = (int(t * 8.0) + pos.x * 2) % 6
		draw_texture_rect_region(ftex, _sprite_rect(fc, cell), Rect2(ff * 32, 0, 32, 32))
		return
	var ph: float = t * 2.4 + pos.x * 1.7 + pos.y * 2.3
	var c := center + Vector2(sin(ph) * 0.05, cos(ph * 1.3) * 0.05) * cell
	var pulse: float = 0.5 + 0.5 * sin(t * 4.0 + pos.x * 2.0)
	draw_circle(c, cell * 0.34, Color(0.85, 1.0, 0.4, 0.07 + 0.04 * pulse))
	draw_circle(c, cell * 0.22, Color(0.9, 1.0, 0.45, 0.14 + 0.06 * pulse))
	draw_circle(c, cell * 0.11, Color(1.0, 1.0, 0.65, 0.5 + 0.2 * pulse))
	var u: float = maxf(2.0, floorf(cell / 16.0))
	draw_rect(Rect2((c - Vector2(u, u)).floor(), Vector2(u * 2.0, u * 2.0)), Color(1.0, 1.0, 0.85))
	for i in range(3):
		var a: float = t * 1.6 + i * TAU / 3.0 + pos.x
		var sp := c + Vector2(cos(a), sin(a * 1.2)) * cell * 0.28
		draw_rect(Rect2(sp.floor(), Vector2(u, u)), Color(1.0, 1.0, 0.6, 0.55))

# Cipó: cruz de trepadeira (horizontal + vertical) com folhas e uma florzinha,
# em blocos de pixel pra combinar com o resto do tabuleiro.
func _draw_vine(rect: Rect2, t: float, pos: Vector2i) -> void:
	var vtex: Texture2D = _fx("cipo_sheet")
	if vtex != null:
		var vf: int = (int(t * 4.0) + pos.x * 3 + pos.y) % 4
		draw_texture_rect_region(vtex, _sprite_rect(rect.get_center(), rect.size.x), Rect2(vf * 32, 0, 32, 32))
		return
	var u: float = maxf(2.0, floorf(rect.size.x / 16.0))
	var o: Vector2 = rect.position
	var n: int = int(rect.size.x / u)
	var dark := Color(0.12, 0.38, 0.14)
	var mid := Color(0.24, 0.6, 0.2)
	var leaf := Color(0.5, 0.86, 0.3)
	draw_rect(Rect2(o + Vector2(u, u), rect.size - Vector2(u * 2.0, u * 2.0)), Color(0.05, 0.2, 0.08, 0.18))
	var sway: float = sin(t * 1.8 + pos.x + pos.y * 1.3)
	for i in range(n):
		var wob: float = round(sin(i * 0.9 + t * 1.2) * 0.8 + sway * 0.4)
		var col: Color = dark if i % 2 == 0 else mid
		# horizontal
		draw_rect(Rect2(o + Vector2(i * u, rect.size.y / 2.0 - u + wob * u), Vector2(u, u * 2.0)), col)
		# vertical
		draw_rect(Rect2(o + Vector2(rect.size.x / 2.0 - u + wob * u, i * u), Vector2(u * 2.0, u)), col)
	for k in range(4):
		var f: float = (k + 0.5) / 4.0
		draw_rect(Rect2(o + Vector2(rect.size.x * f, rect.size.y / 2.0 - u * 3.0), Vector2(u * 2.0, u * 2.0)), leaf)
		draw_rect(Rect2(o + Vector2(rect.size.x / 2.0 + u * 1.5, rect.size.y * f), Vector2(u * 2.0, u * 2.0)), leaf)
	var cc: Vector2 = o + rect.size / 2.0
	draw_rect(Rect2(cc - Vector2(u * 2.0, u * 2.0), Vector2(u * 4.0, u * 4.0)), dark)
	draw_rect(Rect2(cc - Vector2(u, u), Vector2(u * 2.0, u * 2.0)), Color(0.96, 0.55, 0.72))

# Escuridão da Noite da Coruja (sobre peças já desenhadas, com as peças do
# chefe encobertas pela névoa) + texto de status acima do tabuleiro.
func _draw_night_and_status(board: Board, board_offset: Vector2, cell_size: float) -> void:
	if host.current_duel == null:
		return
	var fd = host.fog_duel()   # a Noite da Coruja pode ser a 2ª Lei do Irmão
	var dark: float = fd.get_darkness()
	var area = Rect2(board_offset, Vector2(board.cols * cell_size, board.rows * cell_size))
	if dark > 0.0:
		draw_rect(area, Color(0.04, 0.05, 0.16, dark))
	if dark > 0.0 or fd.has_fog():
		var fcol: Color = fd.fog_color()
		# Névoa: cobre TODA casa distante das suas peças por igual (vazia ou
		# não), com bruma que se move — não dá pra deduzir onde há peças.
		var t = Time.get_ticks_msec() / 1000.0
		for r in range(board.rows):
			for c in range(board.cols):
				var f: float = fd.fog_strength(Vector2i(c, r))
				if f <= 0.0:
					continue
				var fr = Rect2(board_offset.x + c * cell_size, board_offset.y + r * cell_size, cell_size, cell_size)
				draw_rect(fr, Color(fcol.r, fcol.g, fcol.b, f * 0.6))
				for k in range(2):
					var ph = t * 0.3 + (c * 1.7 + r * 2.3) + k * 3.1
					var off = Vector2(sin(ph) * 0.25, cos(ph * 0.8) * 0.2) * cell_size
					var sz = Vector2.ONE * cell_size * (1.7 + 0.4 * k)
					var br = Rect2(fr.get_center() + off - sz / 2.0, sz)
					var clipped = br.intersection(area) # a bruma não vaza pra moldura
					if clipped.size.x > 0.0 and clipped.size.y > 0.0:
						var src = Rect2((clipped.position - br.position) / sz * 128.0, clipped.size / sz * 128.0)
						draw_texture_rect_region(_get_mist_tex(), clipped, src, Color(fcol.r, fcol.g, fcol.b, f * 0.55).lightened(0.3))
	var status: String = host.current_duel.get_status_text()
	if host.irmao != null:
		# o Irmão avisa quando vai trocar de Lei (e de quem são as próximas)
		var nb: Array = host.irmao.next_biomes()
		var irs: String = "O IRMÃO TROCA DE LEIS EM %d RODADA(S): %s E %s" % [int(ceil(host.irmao.plies_left() / 2.0)), BossDialogue.boss_name(nb[0]), BossDialogue.boss_name(nb[1])]
		var st2: String = host.irmao.second.get_status_text() if host.irmao.second != null else ""
		if st2 != "" and st2 != status:
			status = st2 if status == "" else status + " · " + st2
		status = irs if status == "" else irs + " · " + status
	if status != "":
		var font = ThemeDB.fallback_font
		var pos = board_offset + Vector2(0, -12)
		draw_string(font, pos + Vector2(2, 2), Loc.t(status), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0, 0, 0, 0.8))
		draw_string(font, pos, Loc.t(status), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.85, 0.82, 1.0) if dark > 0.0 else Color(1.0, 0.9, 0.5))

# Bolha de bruma com borda suave (gradiente radial, criado uma vez).
func _get_mist_tex() -> GradientTexture2D:
	if _mist_tex == null:
		var g = Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 1.0])
		_mist_tex = GradientTexture2D.new()
		_mist_tex.gradient = g
		_mist_tex.fill = GradientTexture2D.FILL_RADIAL
		_mist_tex.fill_from = Vector2(0.5, 0.5)
		_mist_tex.fill_to = Vector2(1.0, 0.5)
		_mist_tex.width = 128
		_mist_tex.height = 128
	return _mist_tex

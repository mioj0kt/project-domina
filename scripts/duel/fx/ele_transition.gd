class_name EleTransition
extends Node2D

# A passagem do duelo do Irmão para o duelo contra "ele" (só com o Grimório completo).
# Acontece DENTRO da cena do duelo, sem mapa e sem tela de recompensa:
#   1. silêncio;
#   2. TODAS as Leis e Cartas do Oráculo (o Grimório completo: é por isso que ele
#      pode aparecer) chegam de todos os lados, giram em volta do tabuleiro e se
#      juntam num ponto só, no centro: o plano dele, tudo num lugar só;
#   3. desse ponto o tabuleiro e toda a HUD racham em preto e se quebram
#      em cacos que caem (EleShatter). O Irmão acha que foi escolhido... e a tela vai
#      escurecendo devagar enquanto ele percebe que quem está sendo levado é o jogador;
#   4. tela preta. A peça do jogador sobe de baixo da tela, pulando como no mapa, até
#      o centro. Clicando nela aparecem as casas verdes de movimento, como num duelo,
#      e ela anda pelo escuro como se houvesse um tabuleiro (a câmera acompanha).
#      Perto dele, o jogador perde o controle e um olho se abre na escuridão (EleWalk);
#   5. a luz volta num tabuleiro sem cor; as peças dele sobem em preto puro (as Damas
#      que o jogador fez contra o Irmão continuam Damas);
#   6. as Leis do jogador viram, uma a uma, e o texto de cada uma vira uma fala dele
#      (ele fala pelas Leis); ele começa.
# Clique/tecla NÃO pula: é a única vez que o jogo segura o jogador assim.

var host: Node2D
var _gather: EleGather = null

func run(p_host: Node2D) -> void:
	host = p_host
	z_index = 60
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.add_child(self)
	var board: Board = host.board
	var center: Vector2 = host.board_offset + Vector2(board.cols * host.cell_size / 2.0, board.rows * host.cell_size / 2.0)
	var vp: Vector2 = get_viewport_rect().size

	# 1) silêncio; os jogos do fundo param onde estão
	Music.play("", 0.4)
	if host.boss_banter != null and is_instance_valid(host.boss_banter) and host.boss_banter.has_method("hush"):
		host.boss_banter.hush()   # some a fala que sobrou do duelo
	if host.floating_games != null and is_instance_valid(host.floating_games):
		host.floating_games.freeze()
	await _wait(1.4)

	# 2) tudo que o Oráculo liberou vem para cá: as Leis e as Cartas giram em volta
	#    do tabuleiro e se juntam num ponto só, no centro
	var gl := CanvasLayer.new()
	gl.layer = 110   # por cima do quadro de Leis e da mão (HUD = 80)
	add_child(gl)
	_gather = EleGather.new()
	_gather.setup(center, host.cell_size, vp)
	gl.add_child(_gather)
	Sfx.play("irmao_pressentimento")
	await _gather.play()
	gl.queue_free()
	_gather = null

	# 3) o tabuleiro e TODA a HUD (quadros de Leis, pilhas, mãos, ouro, botões) racham
	#    em preto e se quebram. Duas fotos: com e sem eles; a diferença entre as duas é
	#    o que vira caco (o fundo fica onde está).
	var hud_nodes: Array = _hud_nodes()
	var rects: Array = []
	rects.append(Rect2(host.board_offset, Vector2(board.cols, board.rows) * host.cell_size))
	await RenderingServer.frame_post_draw
	var img_a: Image = get_viewport().get_texture().get_image()
	for n in hud_nodes:
		n.visible = false
	host.board_renderer.visible = false
	await RenderingServer.frame_post_draw
	var img_b: Image = get_viewport().get_texture().get_image()
	var sl := CanvasLayer.new()
	sl.layer = 85   # acima do HUD (80), abaixo do balão do Irmão (105)
	add_child(sl)
	# a foto original segura a tela enquanto os SubViewports renderizam (1 quadro)
	var cover := TextureRect.new()
	cover.texture = ImageTexture.create_from_image(img_a)
	cover.size = vp
	cover.stretch_mode = TextureRect.STRETCH_SCALE
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sl.add_child(cover)
	var shatter := EleShatter.new()
	shatter.visible = false
	sl.add_child(shatter)
	shatter.setup(img_a, img_b, center, vp, rects)
	await RenderingServer.frame_post_draw
	cover.queue_free()
	shatter.visible = true
	Sfx.play("irmao_impacto")
	Juice.shake(host, 6.0, 0.4)
	await shatter.play()
	sl.queue_free()

	# o Irmão acha que foi escolhido; a tela escurece enquanto ele entende que não
	var fade_l := CanvasLayer.new()
	fade_l.layer = 100   # cobre tudo menos o balão do Irmão (105)
	add_child(fade_l)
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	fade_l.add_child(fade)
	var banter = host.boss_banter
	var lines_a: Array = [
		"Isso está acontecendo?",
		"Finalmente ele me notou???",
		"Ele finalmente percebeu meu verdadeiro valor e que realmente sou digno de concluir seu propósito.",
		"HAAHHAAHAHA nem precisei fazer nada! Você juntou todas as Leis e Cartas pra mim enquanto eu fiquei aqui parado. EU sou o verdadeiro escolhido!",
	]
	var lines_b: Array = [
		"O que está acontecendo com você?",
		"Não... isso não pode ser.",
		"Era pra EU estar sendo levado!",
		"NÃOOOOOOOOOOOOOOOOOOOO",
	]
	for ln in lines_a:
		await _irmao_say(banter, ln)
	# a tela começa a escurecer devagar
	var tf := create_tween()
	tf.tween_property(fade, "color:a", 0.92, 9.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	# o jogador transcende: a peça dele aparece onde era o tabuleiro, uma coluna escura
	# desce do alto, e ela sobe se desfazendo em pixels que são puxados para o plano dele
	var fl_l := CanvasLayer.new()
	fl_l.layer = 101   # acima do escurecimento (100), abaixo do balão do Irmão (105)
	add_child(fl_l)
	var dur_b: float = 0.0
	for ln in lines_b:
		dur_b += float(String(ln).length()) / BossDialogue.type_cps("irmao") + 1.5
	var ascend := EleAscend.new()
	ascend.setup(vp, center, host.cell_size)
	fl_l.add_child(ascend)
	ascend.play(dur_b + 0.6)
	for ln in lines_b:
		await _irmao_say(banter, ln)
	# tudo escuro, o Irmão some junto
	var top := CanvasLayer.new()
	top.layer = 150   # por cima de tudo (HUD, mãos, balão)
	add_child(top)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_STOP   # nada embaixo recebe clique
	top.add_child(black)
	var tb := create_tween()
	tb.tween_property(black, "color:a", 1.0, 1.4)
	await tb.finished
	if banter != null and is_instance_valid(banter):
		banter.queue_free()
	host.boss_banter = null
	fade_l.queue_free()
	fl_l.queue_free()
	# volta só o que o duelo contra ele usa (tabuleiro e quadros de Leis);
	# as mãos de carta e as pilhas continuam fora (reset_board_for_ele)
	host.board_renderer.visible = true
	for hb in [host.hud_bar, host.enemy_hud_bar]:
		if hb != null:
			hb.visible = true

	# embaixo do preto: o tabuleiro já vira o do duelo contra ele (sem cor, fundo apagado)
	var kept_kings: int = 0
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and p.owner_team == host.human_team and p.is_king:
				kept_kings += 1
	host.reset_board_for_ele(kept_kings)
	board.light_tile_tint = Color(0.56, 0.54, 0.58)
	board.dark_tile_tint = Color(1.0, 1.0, 1.0)
	board.frame_tint = Color(0.45, 0.43, 0.47)
	var dark_layer := CanvasLayer.new()
	dark_layer.layer = -80   # acima do fundo do bioma (-100) e dos jogos flutuando (-90)
	dark_layer.name = "EleDarkness"
	host.add_child(dark_layer)
	var dark := ColorRect.new()
	dark.color = Color(0.0, 0.0, 0.01, 0.86)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark_layer.add_child(dark)
	host.piece_spawn_scales.clear()
	for r in range(board.rows):
		for c in range(board.cols):
			if board.grid[r][c] != Board.EMPTY:
				host.piece_spawn_scales[Vector2i(c, r)] = 0.0
	host.queue_redraw()
	await _wait(1.2)

	# 4) a caminhada no escuro até ele; o olho se abre
	var walk := EleWalk.new()
	walk.setup(vp, host.cell_size)
	top.add_child(walk)
	await walk.play()

	# 5) ele puxa a peça para dentro do olho, mostra "lá" por um instante (o outro
	#    tabuleiro, as formas que ninguém aqui conhece), fecha o olho, e o tabuleiro
	#    dele se desenha no escuro, casa por casa, em pixel pontilhado. As peças dele
	#    sobem tentando virar formas que não fecham, e viram discos pretos.
	await walk.swallow()
	var glimpse := EleGlimpse.new()
	glimpse.setup(vp)
	top.add_child(glimpse)
	await glimpse.play()
	await walk.close_eye()
	glimpse.queue_free()
	await _wait(1.0)
	var reveal := ColorRect.new()
	reveal.set_anchors_preset(Control.PRESET_FULL_RECT)
	reveal.mouse_filter = Control.MOUSE_FILTER_STOP
	var rm := ShaderMaterial.new()
	rm.shader = Shader.new()
	rm.shader.code = REVEAL_SHADER
	var brect := Rect2(host.board_offset, Vector2(board.cols, board.rows) * host.cell_size)
	rm.set_shader_parameter("board", Vector4(brect.position.x, brect.position.y, brect.size.x, brect.size.y))
	rm.set_shader_parameter("cell", host.cell_size)
	rm.set_shader_parameter("origin_cell", Vector2((board.cols - 1) / 2.0, (board.rows - 1) / 2.0))
	rm.set_shader_parameter("maxd", float(maxi(board.cols, board.rows)) * 0.75)
	rm.set_shader_parameter("vp", vp)
	rm.set_shader_parameter("prog", 0.0)
	rm.set_shader_parameter("outer", 0.0)
	reveal.material = rm
	top.add_child(reveal)
	top.move_child(reveal, 0)
	black.queue_free()
	walk.queue_free()
	Sfx.play("irmao_impacto", -6.0, 0.55)
	var tw_r := create_tween()
	tw_r.tween_method(func(v): rm.set_shader_parameter("prog", v), 0.0, 1.0, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw_r.tween_method(func(v): rm.set_shader_parameter("outer", v), 0.0, 1.0, 1.2)
	# um tique grave a cada pedaço do tabuleiro que aparece
	for i in range(8):
		get_tree().create_timer(0.25 + i * 0.36).timeout.connect(func(): Sfx.play("carta_virar", -6.0, 0.45 + 0.04 * i))
	await tw_r.finished
	top.queue_free()
	var sl2 := CanvasLayer.new()
	sl2.layer = 85
	add_child(sl2)
	var sil := EleSilhouettes.new()
	sl2.add_child(sil)
	await sil.play(host)
	sl2.queue_free()
	var tw4 := create_tween().set_parallel(true)
	var d: float = 0.0
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY and p.owner_team == host.human_team:
				var pos := Vector2i(c, r)
				tw4.tween_method(func(v): host.piece_spawn_scales[pos] = v, 0.0, 1.0, 0.3)\
					.set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				d += 0.02
	await tw4.finished
	host.piece_spawn_scales.clear()
	await _wait(0.6)

	# 6) as Leis viram falas
	await host.flip_laws_to_ele_lines()
	# daqui em diante: a conversa cresce e ele vai quebrando (ElePresence)
	var pres := ElePresence.new()
	host.add_child(pres)
	pres.setup(host)
	await _wait(0.5)
	queue_free()

# Tudo que é HUD do duelo (camadas de interface). O balão do Irmão fica: ele ainda fala.
func _hud_nodes() -> Array:
	var out: Array = []
	var cands: Array = [host.hud_bar, host.enemy_hud_bar, host.get("enemy_hand_ui"), host.get("skip_extra_glow")]
	var ac = host.get("action_cards")
	if ac != null and ac.get("card_hand_ui") != null:
		cands.append(ac.card_hand_ui)
	for n in cands:
		if n != null and is_instance_valid(n) and (n is CanvasLayer or n is CanvasItem) and n.visible:
			out.append(n)
	return out

# Debug: o mesmo estado do fim da passagem, sem a passagem (tabuleiro sem cor,
# escuro, peças dele em preto, Leis viradas em falas, ElePresence).
func run_quick(p_host: Node2D) -> void:
	host = p_host
	host.add_child(self)
	var board: Board = host.board
	Music.play("", 0.4)
	if host.boss_banter != null and is_instance_valid(host.boss_banter):
		host.boss_banter.queue_free()
		host.boss_banter = null
	if host.floating_games != null and is_instance_valid(host.floating_games):
		host.floating_games.freeze()
	host.reset_board_for_ele(0)
	board.light_tile_tint = Color(0.56, 0.54, 0.58)
	board.dark_tile_tint = Color(1.0, 1.0, 1.0)
	board.frame_tint = Color(0.45, 0.43, 0.47)
	var dark_layer := CanvasLayer.new()
	dark_layer.layer = -80
	dark_layer.name = "EleDarkness"
	host.add_child(dark_layer)
	var dark := ColorRect.new()
	dark.color = Color(0.0, 0.0, 0.01, 0.86)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark_layer.add_child(dark)
	host.piece_spawn_scales.clear()
	host.queue_redraw()
	await host.flip_laws_to_ele_lines()
	var pres := ElePresence.new()
	host.add_child(pres)
	pres.setup(host)
	queue_free()

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

# Fala do Irmão no balão dele, esperando ela ser lida (tempo de digitar + pausa).
func _irmao_say(banter, text: String) -> void:
	if banter != null and is_instance_valid(banter):
		banter.say(text)
	await _wait(float(text.length()) / BossDialogue.type_cps("irmao") + 1.5)


# O tabuleiro e a HUD (uma foto deles) rachando a partir de um ponto e caindo em cacos.
# Tudo pesado é feito UMA vez, na GPU, em dois SubViewports que renderizam um quadro só:
#   - "limpo": a foto só com o que é HUD/tabuleiro (diferença entre a foto com e sem
#     eles; o fundo vira transparente);
#   - "rachado": a mesma coisa com as rachaduras pretas por cima, recortadas pela mesma
#     máscara (nunca passam por fora das coisas).
# Por quadro: um único array de triângulos por textura (RenderingServer), sem shader.
# Primeiro as rachaduras correm a partir do ponto (cada caco troca do limpo para o
# rachado quando a frente chega nele), depois cada caco despenca girando.
class EleShatter extends Node2D:
	const MASK_FN := """
uniform sampler2D tex_a : filter_nearest;
uniform sampler2D tex_b : filter_nearest;
uniform vec4 solid;   // área sempre cheia (o tabuleiro com moldura), em UV
float diff_at(vec2 uv) {
	vec3 d = abs(texture(tex_a, uv).rgb - texture(tex_b, uv).rgb);
	return max(d.r, max(d.g, d.b));
}
float hud_mask(vec2 uv, vec2 px) {
	if (uv.x >= solid.x && uv.y >= solid.y && uv.x <= solid.z && uv.y <= solid.w) return 1.0;
	// um pixel de folga em volta (fecha buracos de 1 px na borda do que é escuro)
	float m = diff_at(uv);
	m = max(m, diff_at(uv + vec2(px.x, 0.0)));
	m = max(m, diff_at(uv - vec2(px.x, 0.0)));
	m = max(m, diff_at(uv + vec2(0.0, px.y)));
	m = max(m, diff_at(uv - vec2(0.0, px.y)));
	return step(0.025, m);
}
"""
	const BAKE := "shader_type canvas_item;\n" + MASK_FN + """
void fragment() {
	COLOR = vec4(texture(tex_a, UV).rgb, hud_mask(UV, TEXTURE_PIXEL_SIZE));
}
"""
	const CRACK := "shader_type canvas_item;\nuniform vec2 px_size;\n" + MASK_FN + """
void fragment() {
	COLOR = vec4(COLOR.rgb, COLOR.a * hud_mask(SCREEN_UV, px_size));
}
"""
	var origin: Vector2
	var vp: Vector2
	var solid: Rect2
	var img_a: Image
	var img_b: Image
	var tex_clean: Texture2D
	var tex_crack: Texture2D
	var shards: Array = []    # {pts: PackedVector2Array (tela), c: centro, d: distância, v, w}
	var edges: Array = []     # segmentos das rachaduras (cada borda uma vez só)
	var crack: float = 0.0    # 0..1 rachaduras aparecendo
	var fall: float = 0.0     # 0..1 tempo da queda
	var max_d: float = 1.0
	var _uvs := PackedVector2Array()
	var _idx := PackedInt32Array()

	func setup(p_a: Image, p_b: Image, p_origin: Vector2, p_vp: Vector2, rects: Array) -> void:
		img_a = p_a
		img_b = p_b
		origin = p_origin
		vp = p_vp
		solid = rects[0] if rects.size() > 0 else Rect2()
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_build(Rect2(Vector2.ZERO, vp))
		var ta := ImageTexture.create_from_image(img_a)
		var tb := ImageTexture.create_from_image(img_b)
		tex_clean = _bake(ta, tb, false)
		tex_crack = _bake(ta, tb, true)
		# UVs e índices não mudam: só as posições mexem a cada quadro
		for i in range(shards.size()):
			for p in (shards[i]["pts"] as PackedVector2Array):
				_uvs.append(p / vp)
			_idx.append_array([i * 3, i * 3 + 1, i * 3 + 2])
		img_a = null
		img_b = null

	# Um SubViewport do tamanho da foto que renderiza um quadro e para.
	func _bake(ta: Texture2D, tb: Texture2D, with_cracks: bool) -> Texture2D:
		var px := Vector2i(ta.get_width(), ta.get_height())
		var sv := SubViewport.new()
		sv.size = px
		sv.transparent_bg = true
		sv.disable_3d = true
		sv.render_target_update_mode = SubViewport.UPDATE_ONCE
		sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		add_child(sv)
		var sr := Vector4(solid.position.x / vp.x, solid.position.y / vp.y, solid.end.x / vp.x, solid.end.y / vp.y)
		var rect := TextureRect.new()
		rect.texture = ta
		rect.size = Vector2(px)
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = BAKE
		m.set_shader_parameter("tex_a", ta)
		m.set_shader_parameter("tex_b", tb)
		m.set_shader_parameter("solid", sr)
		rect.material = m
		sv.add_child(rect)
		if with_cracks:
			var lines := _CrackLines.new()
			lines.origin = origin
			lines.vp = vp
			lines.scale_px = Vector2(px) / vp
			var lm := ShaderMaterial.new()
			lm.shader = Shader.new()
			lm.shader.code = CRACK
			lm.set_shader_parameter("tex_a", ta)
			lm.set_shader_parameter("tex_b", tb)
			lm.set_shader_parameter("solid", sr)
			lm.set_shader_parameter("px_size", Vector2(1.0, 1.0) / Vector2(px))
			lines.material = lm
			sv.add_child(lines)
		return sv.get_texture()

	func _has_content(t: Array) -> bool:
		var lo: Vector2 = t[0].min(t[1]).min(t[2])
		var hi: Vector2 = t[0].max(t[1]).max(t[2])
		if solid.intersects(Rect2(lo, hi - lo)):
			return true
		var ctr: Vector2 = (t[0] + t[1] + t[2]) / 3.0
		var sz := Vector2i(img_a.get_width(), img_a.get_height())
		var sc := Vector2(sz) / vp
		for v in t:
			for k in [0.0, 0.3, 0.6, 0.9]:
				var p: Vector2 = ctr.lerp(v, k) * sc
				var ip := Vector2i(clampi(int(p.x), 0, sz.x - 1), clampi(int(p.y), 0, sz.y - 1))
				var ca: Color = img_a.get_pixelv(ip)
				var cb: Color = img_b.get_pixelv(ip)
				if maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b))) > 0.025:
					return true
		return false

	func _build(area: Rect2) -> void:
		var cols: int = maxi(2, int(round(area.size.x / 95.0)))
		var rows: int = maxi(2, int(round(area.size.y / 95.0)))
		var g: Array = []
		for j in range(rows + 1):
			var row: Array = []
			for i in range(cols + 1):
				var p := area.position + Vector2(area.size.x * i / cols, area.size.y * j / rows)
				if i > 0 and i < cols and j > 0 and j < rows:
					p += Vector2(randf_range(-0.32, 0.32) * area.size.x / cols, randf_range(-0.32, 0.32) * area.size.y / rows)
				row.append(p)
			g.append(row)
		for j in range(rows):
			for i in range(cols):
				var a: Vector2 = g[j][i]
				var b: Vector2 = g[j][i + 1]
				var c: Vector2 = g[j + 1][i + 1]
				var d: Vector2 = g[j + 1][i]
				# cada célula vira dois cacos triangulares (corte numa diagonal sorteada)
				var diag_ac: bool = randf() < 0.5
				var tris: Array = [[a, b, c], [a, c, d]] if diag_ac else [[a, b, d], [b, c, d]]
				# rachaduras: borda de cima, da esquerda e a diagonal (as outras vêm das vizinhas)
				edges.append([a, b])
				edges.append([a, d])
				edges.append([a, c] if diag_ac else [b, d])
				if i == cols - 1:
					edges.append([b, c])
				if j == rows - 1:
					edges.append([d, c])
				for t in tris:
					if not _has_content(t):
						continue
					var ctr: Vector2 = (t[0] + t[1] + t[2]) / 3.0
					var dist: float = ctr.distance_to(origin)
					max_d = maxf(max_d, dist)
					shards.append({"pts": PackedVector2Array(t), "c": ctr, "d": dist,
						"v": (ctr - origin).normalized() * randf_range(40.0, 160.0) + Vector2(0, -randf_range(60.0, 200.0)),
						"w": randf_range(-2.5, 2.5)})

	func play() -> void:
		var tw := create_tween()
		tw.tween_property(self, "crack", 1.0, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.5)
		tw.tween_callback(func(): Sfx.play("irmao_impacto"))
		tw.tween_property(self, "fall", 1.0, 2.6)
		await tw.finished

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var n: int = shards.size()
		if n == 0:
			return
		var pts := PackedVector2Array()
		pts.resize(n * 3)
		var col_clean := PackedColorArray()
		col_clean.resize(n * 3)
		var col_crack := PackedColorArray()
		col_crack.resize(n * 3)
		var any_clean: bool = false
		for i in range(n):
			var s: Dictionary = shards[i]
			# quanto mais longe do ponto, mais tarde o caco solta
			var delay: float = float(s["d"]) / max_d * 0.45
			var t: float = clampf((fall - delay) / (1.0 - delay * 0.9), 0.0, 1.0) * 2.6
			var off: Vector2 = (s["v"] as Vector2) * t + Vector2(0, 900.0) * t * t * 0.5
			var ang: float = float(s["w"]) * t
			var shrink: float = 1.0 - 0.25 * minf(t, 1.0)
			var src: PackedVector2Array = s["pts"]
			var ctr: Vector2 = s["c"]
			var a: float = clampf(1.0 - (t - 1.4) / 1.0, 0.0, 1.0)
			# a rachadura chega no caco: ele troca do limpo para o rachado
			var k: float = clampf((crack * max_d * 1.15 - float(s["d"])) / 120.0, 0.0, 1.0)
			var cc := Color(1, 1, 1, a * (1.0 - k))
			var ck := Color(1, 1, 1, a * k)
			if k < 1.0:
				any_clean = true
			for v in range(3):
				pts[i * 3 + v] = ctr + (src[v] - ctr).rotated(ang) * shrink + off
				col_clean[i * 3 + v] = cc
				col_crack[i * 3 + v] = ck
		var ci := get_canvas_item()
		if any_clean:
			RenderingServer.canvas_item_add_triangle_array(ci, _idx, pts, col_clean, _uvs, PackedInt32Array(), PackedFloat32Array(), tex_clean.get_rid())
		if crack > 0.0:
			RenderingServer.canvas_item_add_triangle_array(ci, _idx, pts, col_crack, _uvs, PackedInt32Array(), PackedFloat32Array(), tex_crack.get_rid())


# As rachaduras desenhadas uma vez dentro do SubViewport "rachado".
class _CrackLines extends Node2D:
	# Rachadura em pixel art, como vidro batido: rachaduras grossas saindo do ponto
	# para todos os lados (serrilhadas em blocos de CELL px, entortando aos poucos e
	# afinando longe do centro), anéis tortos ligando umas às outras e galhinhos em 45°.
	# Núcleo preto, uma sombra mais fraca de um lado e um brilho claro do outro.
	const CELL: float = 3.0
	var origin: Vector2
	var vp: Vector2
	var scale_px: Vector2 = Vector2.ONE
	var _cp: float = 3.0
	var core: Dictionary = {}
	var shade: Dictionary = {}
	var light: Dictionary = {}

	func _cell(v: Vector2) -> Vector2i:
		var q: Vector2 = v * scale_px / _cp
		return Vector2i(int(floor(q.x)), int(floor(q.y)))

	func _put(c: Vector2i, thick: bool) -> void:
		core[c] = true
		if thick:
			core[c + Vector2i(1, 0)] = true
		light[c + Vector2i(1, 1) + (Vector2i(1, 0) if thick else Vector2i.ZERO)] = true
		if randf() < 0.4:
			shade[c + Vector2i(-1, 0)] = true

	# Linha serrilhada entre dois pontos (desvio de até 1 bloco que volta a zero nas pontas)
	func _jag(a: Vector2, b: Vector2, thick: bool) -> void:
		var ca: Vector2 = a * scale_px / _cp
		var cb: Vector2 = b * scale_px / _cp
		var n: int = maxi(1, int(ceil(maxf(absf(cb.x - ca.x), absf(cb.y - ca.y)))))
		var perp: Vector2 = (cb - ca).orthogonal().normalized()
		var off: float = 0.0
		for i in range(n + 1):
			var lim: float = float(mini(i, n - i)) * 0.5
			if i % 3 == 0:
				off = clampf(off + float(randi_range(-1, 1)), -minf(1.0, lim), minf(1.0, lim))
			var q: Vector2 = ca.lerp(cb, float(i) / float(n)) + perp * off
			_put(Vector2i(int(floor(q.x)), int(floor(q.y))), thick)

	func _branch(from: Vector2, base_ang: float) -> void:
		var ang: float = base_ang + (PI / 4.0 if randf() < 0.5 else -PI / 4.0)
		ang = round(ang / (PI / 4.0)) * (PI / 4.0)   # 45° certinho
		var to: Vector2 = from + Vector2.from_angle(ang) * randf_range(12.0, 30.0)
		_jag(from, to, false)

	func _draw() -> void:
		_cp = maxf(2.0, round(CELL * scale_px.x))
		var bounds := Rect2(Vector2.ZERO, vp).grow(20.0)
		var n_rays: int = randi_range(11, 14)
		var rays: Array = []   # pontos de cada rachadura principal, a cada ~24 px
		for i in range(n_rays):
			var ang: float = TAU * (float(i) + randf_range(-0.3, 0.3)) / float(n_rays)
			var p: Vector2 = origin
			var pts: Array = [p]
			var dist: float = 0.0
			while bounds.has_point(p) and dist < 2600.0:
				ang += randf_range(-0.12, 0.12)
				var nxt: Vector2 = p + Vector2.from_angle(ang) * 24.0
				_jag(p, nxt, dist < 220.0)
				if randf() < 0.18 and dist > 40.0:
					_branch(nxt, ang)
				p = nxt
				dist += 24.0
				pts.append(p)
			rays.append(pts)
		# anéis tortos ligando as rachaduras vizinhas
		for ring in [3, 7, 12, 19, 28]:
			for i in range(n_rays):
				if randf() > 0.7:
					continue
				var r1: Array = rays[i]
				var r2: Array = rays[(i + 1) % n_rays]
				var k1: int = mini(r1.size() - 1, ring + randi_range(-1, 1))
				var k2: int = mini(r2.size() - 1, ring + randi_range(-1, 1))
				if k1 < 1 or k2 < 1:
					continue
				var a: Vector2 = r1[k1]
				var b: Vector2 = r2[k2]
				var mid: Vector2 = (a + b) / 2.0 + (a + b - origin * 2.0).normalized() * randf_range(-10.0, 14.0)
				_jag(a, mid, false)
				_jag(mid, b, false)
		var sz := Vector2(_cp, _cp)
		for c in light:
			if not core.has(c):
				draw_rect(Rect2(Vector2(c) * _cp, sz), Color(1.0, 0.97, 0.9, 0.35))
		for c in shade:
			if not core.has(c):
				draw_rect(Rect2(Vector2(c) * _cp, sz), Color(0.0, 0.0, 0.0, 0.45))
		for c in core:
			draw_rect(Rect2(Vector2(c) * _cp, sz), Color(0.02, 0.0, 0.03, 1.0))


# O jogador transcendendo para o plano dele. Tudo em pixel:
#   - a peça do jogador (o receptáculo) surge onde era o tabuleiro, com um contorno
#     que pulsa;
#   - uma coluna escura (núcleo preto, borda em degradê de pixel pontilhado) desce do
#     alto até ela: é por onde ela vai;
#   - riscos verticais passam para baixo cada vez mais rápido (sensação de subir);
#   - a peça sobe pela coluna e se desfaz de cima para baixo: cada pixel dela se solta
#     e é puxado para cima, para o centro da coluna, apagando no caminho;
#   - no fim, a coluna fecha num fio e some (aí a tela fica preta).
class EleAscend extends Node2D:
	const RES: int = 24          # a peça é reamostrada em RES x RES pixels grandes
	var vp: Vector2
	var origin: Vector2
	var px: float = 5.0          # tamanho de cada pixel da peça na tela
	var t: float = 0.0           # 0..1 da transcendência
	var pixels: Array = []       # {o: Vector2 (local, em pixels), c: Color, td: tempo de soltar, vx}
	var streaks: Array = []      # {x, y, len, v}
	var _clock: float = 0.0

	func setup(p_vp: Vector2, p_origin: Vector2, cell: float) -> void:
		vp = p_vp
		origin = p_origin
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		px = maxf(4.0, round(cell * 1.5 / float(RES)))
		var tex: Texture2D = PieceSkin.player_texture(false)
		if tex != null:
			var img: Image = tex.get_image()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(RES, RES, Image.INTERPOLATE_NEAREST)
			for y in range(RES):
				for x in range(RES):
					var c: Color = img.get_pixel(x, y)
					if c.a < 0.5:
						continue
					c.a = 1.0
					# solta de cima para baixo (o topo é puxado primeiro), com um pouco de sorte
					var from_bottom: float = 1.0 - float(y) / float(RES - 1)
					pixels.append({"o": Vector2(x - RES / 2.0, y - RES / 2.0), "c": c,
						"td": 0.3 + 0.55 * (1.0 - from_bottom) * 0.85 + randf() * 0.12,
						"vx": randf_range(-1.0, 1.0)})
		for i in range(40):
			streaks.append({"x": randf() * vp.x, "y": randf() * vp.y,
				"len": randf_range(3.0, 12.0), "v": randf_range(0.6, 1.4)})

	func play(dur: float) -> void:
		var tw := create_tween()
		tw.tween_property(self, "t", 1.0, dur)
		await tw.finished

	# onde a peça está agora: sobe devagar e depois acelera
	func _piece_center() -> Vector2:
		var rise: float = clampf((t - 0.15) / 0.85, 0.0, 1.0)
		var top_y: float = vp.y * 0.16
		return Vector2(origin.x, lerpf(origin.y, top_y, rise * rise * 0.9 + rise * 0.1))

	func _process(delta: float) -> void:
		_clock += delta
		var speed: float = lerpf(80.0, 1400.0, pow(t, 1.6))
		for st in streaks:
			st["y"] = float(st["y"]) + speed * float(st["v"]) * delta
			if float(st["y"]) > vp.y + 80.0:
				st["y"] = -80.0
				st["x"] = randf() * vp.x
		queue_redraw()

	func _snap(v: Vector2) -> Vector2:
		return (v / px).floor() * px

	func _draw() -> void:
		var appear: float = clampf(t / 0.12, 0.0, 1.0)
		var pc: Vector2 = _piece_center()
		var half_w: float = float(RES) * px * 0.62
		# riscos para baixo (a gente está subindo)
		var sa: float = clampf((t - 0.15) / 0.25, 0.0, 1.0) * 0.22
		if sa > 0.0:
			for st in streaks:
				var h: float = float(st["len"]) * px * (1.0 + 2.5 * t)
				var r := Rect2(_snap(Vector2(float(st["x"]), float(st["y"]))), Vector2(px * 0.6, h).round())
				draw_rect(r, Color(0.92, 0.9, 0.86, sa * float(st["v"]) * 0.7))
		# a coluna escura desce do alto até a peça; no fim fecha num fio
		var drop: float = clampf(t / 0.18, 0.0, 1.0)
		var close: float = clampf((t - 0.9) / 0.1, 0.0, 1.0)
		var w: float = half_w * (1.0 - close * 0.92)
		var bottom: float = lerpf(-10.0, pc.y + float(RES) * px * 0.5, 1.0 - pow(1.0 - drop, 3.0))
		if drop > 0.0:
			var x0: float = round((origin.x - w) / px) * px
			var x1: float = round((origin.x + w) / px) * px
			draw_rect(Rect2(x0, 0, x1 - x0, bottom), Color(0.0, 0.0, 0.01, 0.82 * (1.0 - close * 0.5)))
			# borda em degradê de pixel (pontilhado preto cada vez mais ralo para fora),
			# subindo devagar: a coluna "puxa"
			var step: int = int(_clock * 10.0)
			var rows: int = int(bottom / px)
			var core_a: float = 0.82 * (1.0 - close * 0.5)
			for d in range(1, 4):
				for j in range(rows):
					var jj: int = j + step
					var on: bool
					match d:
						1: on = (jj % 4) != 0          # quase cheio
						2: on = (jj % 2) == 0          # meio a meio
						_: on = (jj % 4) == 1          # ralo
					if not on:
						continue
					for side in [-1, 1]:
						var ex: float = (x0 - px * d) if side < 0 else (x1 + px * (d - 1))
						draw_rect(Rect2(ex, j * px, px, px), Color(0.0, 0.0, 0.01, core_a))
		# a peça (e os pixels que já se soltaram subindo)
		if appear <= 0.0:
			return
		var aura: float = (0.5 + 0.5 * sin(_clock * 6.0)) * appear
		for p in pixels:
			var lp: Vector2 = pc + (p["o"] as Vector2) * px
			var td: float = float(p["td"])
			var c: Color = p["c"]
			if t < td:
				c.a = appear
				draw_rect(Rect2(_snap(lp), Vector2(px, px)), c)
			else:
				# solto: sobe acelerando e é puxado para o meio da coluna, apagando
				var k: float = (t - td) / maxf(0.01, 1.0 - td)
				var up: float = vp.y * 0.9 * k * k + 60.0 * k
				var to_mid: float = (origin.x - lp.x) * minf(1.0, k * 1.6)
				var q := lp + Vector2(to_mid + float(p["vx"]) * 24.0 * sin(k * 9.0), -up)
				var a: float = 1.0 - k
				if a <= 0.02:
					continue
				var bright := c.lerp(Color(1.0, 0.98, 0.92), k)
				bright.a = a
				draw_rect(Rect2(_snap(q), Vector2(px, px)), bright)
		# contorno pulsando em volta do que ainda sobrou da peça
		var left: int = 0
		for p in pixels:
			if t < float(p["td"]):
				left += 1
		if left > 0:
			var r: float = float(RES) * px * 0.56
			var n: int = 28
			for i in range(n):
				if (i + int(_clock * 10.0)) % 2 == 0:
					continue
				var ang: float = TAU * float(i) / float(n)
				draw_rect(Rect2(_snap(pc + Vector2.from_angle(ang) * r), Vector2(px, px)),
					Color(1.0, 0.97, 0.88, 0.25 + 0.45 * aura))


# O caminho no escuro até ele. Uma grade invisível (casas de `cell` px): a peça do
# jogador entra por baixo pulando sozinha até o centro; depois o jogador clica nela,
# vê as casas verdes das duas diagonais da frente e escolhe para onde pular. A câmera
# sobe junto. Perto dele o controle acaba e um olho se abre lá em cima.
class EleWalk extends Control:
	const ROWS_TO_HIM: int = 7          # pulos do jogador até perder o controle
	const EYE_ROW: int = -10            # fileira (grade) onde o olho abre
	const MAX_COL: int = 3
	signal _done
	var cell: float = 88.0
	var vp: Vector2
	var grid := Vector2i(0, 6)          # casa da peça (y cresce para baixo; 0 = centro)
	var piece_pos: Vector2 = Vector2.ZERO   # posição da peça no "mundo" (px)
	var cam_y: float = 0.0
	var selected: bool = false
	var control: bool = false
	var hopping: bool = false
	var hinted: bool = false
	var eye: float = 0.0                # 0..1 abertura do olho
	var piece_scale: float = 1.0        # a peça encolhe quando é puxada para o olho
	var stare: bool = false             # o olho para de seguir e encara de frente
	var _t: float = 0.0
	var _tex: Texture2D
	var _eye_tex: Dictionary = {}

	func setup(p_vp: Vector2, board_cell: float) -> void:
		vp = p_vp
		cell = clampf(board_cell * 1.1, 72.0, 104.0)
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_tex = PieceSkin.player_texture(false)
		piece_pos = _cell_pos(grid)
		for f in ["mirror_olho", "mirror_olho_esq", "mirror_olho_dir", "mirror_olho_meio", "mirror_olho_fechado"]:
			if ResourceLoader.exists(EYE_DIR + f + ".png"):
				# a moldura escura do espelho some no preto: só o olho fica
				var img: Image = (load(EYE_DIR + f + ".png") as Texture2D).get_image()
				img.convert(Image.FORMAT_RGBA8)
				for y in range(img.get_height()):
					for x in range(img.get_width()):
						var px: Color = img.get_pixel(x, y)
						px.a *= clampf((px.get_luminance() - 0.07) / 0.12, 0.0, 1.0)
						img.set_pixel(x, y, px)
				_eye_tex[f] = ImageTexture.create_from_image(img)

	func _cell_pos(g: Vector2i) -> Vector2:
		return Vector2(g.x * cell, g.y * cell)

	func _to_screen(p: Vector2) -> Vector2:
		return Vector2(vp.x / 2.0 + p.x, vp.y * 0.62 + p.y - cam_y)

	func play() -> void:
		# entra por baixo: pulos sozinhos em zigue-zague até o centro
		while grid.y > 0:
			var nx: int = 1 if grid.x <= 0 else -1
			await _hop_to(grid + Vector2i(nx, -1))
		await get_tree().create_timer(0.3).timeout
		control = true
		await _done
		# perto dele: o controle acaba, o olho se abre na escuridão
		control = false
		selected = false
		await get_tree().create_timer(0.9).timeout
		Sfx.play("irmao_pressentimento")
		var tw := create_tween()
		tw.tween_property(self, "cam_y", float(EYE_ROW + 3) * cell, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
		Sfx.play("boss_encolhe")
		var tw2 := create_tween()
		tw2.tween_property(self, "eye", 0.18, 0.5).set_trans(Tween.TRANS_SINE)   # uma fresta...
		tw2.tween_interval(0.7)
		tw2.tween_property(self, "eye", 1.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw2.tween_interval(1.6)
		await tw2.finished

	# O olho encara, para de piscar, e puxa a peça para dentro da pupila.
	func swallow() -> void:
		stare = true
		await get_tree().create_timer(0.8).timeout
		var from: Vector2 = piece_pos
		var to: Vector2 = Vector2(0, EYE_ROW * cell + cell * 0.2)
		Sfx.play("irmao_pressentimento", -4.0, 0.6)
		var tw := create_tween()
		tw.tween_method(func(k: float):
			# vem tremendo, devagar, e acelera no fim
			var jit := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 3.0 * (1.0 - k)
			piece_pos = from.lerp(to, k * k * k) + jit
			piece_scale = 1.0 - 0.92 * pow(k, 2.2), 0.0, 1.0, 2.4)
		await tw.finished
		piece_scale = 0.0
		Sfx.play("boss_encolhe", 0.0, 0.5)

	func close_eye() -> void:
		var tw := create_tween()
		tw.tween_property(self, "eye", 0.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await tw.finished

	func _hop_to(g: Vector2i) -> void:
		hopping = true
		var from: Vector2 = piece_pos
		var to: Vector2 = _cell_pos(g)
		var tw := create_tween()
		tw.tween_method(func(k: float):
			piece_pos = from.lerp(to, k) + Vector2(0, -sin(k * PI) * cell * 0.45), 0.0, 1.0, 0.32)
		await tw.finished
		piece_pos = to
		grid = g
		Sfx.play("salto")
		hopping = false
		# a câmera sobe junto quando a peça passa do meio da tela
		var target: float = minf(0.0, to.y)
		if target < cam_y:
			var tc := create_tween()
			tc.tween_property(self, "cam_y", target, 0.35).set_trans(Tween.TRANS_SINE)

	func _moves() -> Array:
		var out: Array = []
		for dx in [-1, 1]:
			var g := grid + Vector2i(dx, -1)
			if absi(g.x) <= MAX_COL:
				out.append(g)
		return out

	func _gui_input(ev: InputEvent) -> void:
		if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
			return
		accept_event()
		if not control or hopping:
			return
		var mp: Vector2 = ev.position
		if _to_screen(piece_pos).distance_to(mp) < cell * 0.5:
			selected = not selected
			hinted = true
			Sfx.play("clique")
			return
		if not selected:
			return
		for g in _moves():
			if Rect2(_to_screen(_cell_pos(g)) - Vector2(cell, cell) / 2.0, Vector2(cell, cell)).has_point(mp):
				selected = false
				_walk_to(g)
				return

	func _walk_to(g: Vector2i) -> void:
		await _hop_to(g)
		if grid.y <= -ROWS_TO_HIM:
			_done.emit()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		# casas verdes (as mesmas do duelo) nas duas diagonais da frente
		if selected and control:
			for g in _moves():
				var r := Rect2(_to_screen(_cell_pos(g)) - Vector2(cell, cell) / 2.0, Vector2(cell, cell))
				draw_rect(r, Color(0.3, 0.85, 0.4, 0.22 + 0.08 * sin(_t * 5.0)))
				PixelRenderer.draw_pixel_corners(self, r, Color(0.45, 1.0, 0.55, 0.9), 10.0, 3.0)
			var pr := Rect2(_to_screen(piece_pos) - Vector2(cell, cell) / 2.0, Vector2(cell, cell))
			PixelRenderer.draw_pixel_corners(self, pr, Color(1.0, 0.95, 0.6, 0.9), 10.0, 3.0)
		# dica: um anel pulsando em volta da peça até o primeiro clique
		if control and not hinted and not selected:
			var hp: Vector2 = _to_screen(piece_pos)
			var rr: float = cell * (0.55 + 0.08 * sin(_t * 4.0))
			draw_arc(hp, rr, 0.0, TAU, 48, Color(1, 1, 1, 0.35 + 0.25 * sin(_t * 4.0)), 3.0)
		# a peça
		if _tex != null and piece_scale > 0.01:
			var s: float = cell * 0.82 * piece_scale
			var sp: Vector2 = _to_screen(piece_pos)
			draw_rect(Rect2(sp + Vector2(-s * 0.35, s * 0.36), Vector2(s * 0.7, s * 0.12)), Color(1, 1, 1, 0.06))
			draw_texture_rect(_tex, Rect2((sp - Vector2(s, s) / 2.0).round(), Vector2(s, s)), false)
		if eye > 0.0:
			_draw_eye(_to_screen(Vector2(0, EYE_ROW * cell)))

	# O olho é o mesmo do Altar de Espelho (a primeira aparição dele): quadros 22x30
	# em assets/sprites/events/cena/mirror_olho*.png. `eye` vai de fechado (fresta)
	# a aberto; aberto, a pupila olha para o lado da peça e ele pisca de vez em quando.
	const EYE_DIR := "res://assets/sprites/events/cena/"
	const EYE_PX: float = 12.0

	func _draw_eye(c: Vector2) -> void:
		var frame: String = "mirror_olho_fechado"
		if eye >= 0.6:
			frame = "mirror_olho"
			var dx: float = _to_screen(piece_pos).x - c.x
			if dx < -cell * 0.5:
				frame = "mirror_olho_esq"
			elif dx > cell * 0.5:
				frame = "mirror_olho_dir"
			if stare:
				frame = "mirror_olho"
			var bt: float = fmod(_t, 4.6)
			if stare:
				bt = 1.0
			if bt < 0.06 or (bt >= 0.18 and bt < 0.24):
				frame = "mirror_olho_meio"
			elif bt < 0.18:
				frame = "mirror_olho_fechado"
		elif eye >= 0.15:
			frame = "mirror_olho_meio"
		var tex: Texture2D = _eye_tex.get(frame, null)
		if tex == null:
			return
		var sz: Vector2 = tex.get_size() * EYE_PX
		var a: float = clampf(eye / 0.12, 0.0, 1.0)
		var breathe: float = 0.92 + 0.08 * sin(_t * 1.4)   # a escuridão respira de leve
		draw_texture_rect(tex, Rect2((c - sz / 2.0).round(), sz.round()), false, Color(breathe, breathe, breathe, a))


# O tabuleiro dele se desenhando no escuro: blocos de 4 px com pontilhado Bayer 4x4.
# Cada casa aparece quando a frente (do centro para fora) chega nela, as escuras um
# pouco antes das claras; por último o escuro de fora do tabuleiro se desfaz.
const REVEAL_SHADER := """
shader_type canvas_item;
uniform vec4 board;
uniform float cell;
uniform vec2 origin_cell;
uniform float maxd;
uniform vec2 vp;
uniform float prog;
uniform float outer;
float bayer4(vec2 b) {
	int x = int(mod(b.x, 4.0));
	int y = int(mod(b.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}
void fragment() {
	vec2 px = UV * vp;
	float th = bayer4(floor(px / 4.0));
	float reveal = outer;
	vec2 rel = px - board.xy;
	if (rel.x >= 0.0 && rel.y >= 0.0 && rel.x < board.z && rel.y < board.w) {
		vec2 tc = floor(rel / cell);
		vec2 dd = abs(tc - origin_cell);
		float d = max(dd.x, dd.y) + 0.35 * min(dd.x, dd.y);
		float light = mod(tc.x + tc.y, 2.0);
		reveal = max(reveal, clamp((prog * (maxd + 3.0) - d - light * 1.2) / 1.3, 0.0, 1.0));
	}
	COLOR = vec4(0.0, 0.0, 0.0, th >= reveal ? 1.0 : 0.0);
}
"""


# Lampejos de "lá": por um quadro ou dois, um tabuleiro 8x8 em negativo com as formas
# que ninguém em Domina conhece (ameias, crina, mitra, coroa). Três lampejos tortos,
# cada um num lugar e num tamanho, um deles invertido. Nada é explicado.
class EleGlimpse extends Node2D:
	var vp: Vector2
	var show_k: int = -1        # qual lampejo está na tela (-1 = nenhum)
	var flashes: Array = []     # {c: centro, s: tamanho da casa, inv, shapes: {Vector2i: idx}}

	func setup(p_vp: Vector2) -> void:
		vp = p_vp
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		for i in range(3):
			var shapes: Dictionary = {}
			for k in range(randi_range(7, 12)):
				shapes[Vector2i(randi() % 8, randi() % 8)] = randi() % EleSilhouettes.SHAPES.size()
			flashes.append({"c": vp / 2.0 + Vector2(randf_range(-0.22, 0.22) * vp.x, randf_range(-0.15, 0.15) * vp.y),
				"s": round(vp.y * randf_range(0.065, 0.1)), "inv": i == 1, "shapes": shapes})

	func play() -> void:
		await get_tree().create_timer(0.5).timeout
		for i in range(flashes.size()):
			show_k = i
			queue_redraw()
			Sfx.play("irmao_impacto", -10.0, 0.4 + 0.15 * i)
			await get_tree().create_timer(0.07 if i != 1 else 0.11).timeout
			show_k = -1
			queue_redraw()
			await get_tree().create_timer([0.35, 0.6, 0.2][i]).timeout
		await get_tree().create_timer(0.4).timeout

	func _draw() -> void:
		if show_k < 0:
			return
		var f: Dictionary = flashes[show_k]
		var s: float = f["s"]
		var inv: bool = f["inv"]
		var o: Vector2 = ((f["c"] as Vector2) - Vector2(s, s) * 4.0).round()
		var fg := Color(0.0, 0.0, 0.0) if inv else Color(0.62, 0.6, 0.57)
		if inv:
			draw_rect(Rect2(Vector2.ZERO, vp), Color(0.42, 0.41, 0.39))   # "negativo" apagado, sem clarão
		for y in range(8):
			for x in range(8):
				if (x + y) % 2 == 1:
					draw_rect(Rect2(o + Vector2(x, y) * s, Vector2(s, s)), Color(fg.r, fg.g, fg.b, 0.18))
		draw_rect(Rect2(o, Vector2(s, s) * 8.0), fg, false, 3.0)
		for cpos in f["shapes"]:
			var idx: int = f["shapes"][cpos]
			EleSilhouettes.draw_shape(self, idx, o + (Vector2(cpos) + Vector2(0.5, 0.5)) * s, s * 0.8, fg, Color(0, 0, 0, 0))


# As peças dele subindo: cada uma aparece como uma silhueta preta que troca de forma
# sem parar (ameias, crina, mitra, coroa: as formas do mundo que ele viu) e, como
# nenhuma fecha, desmancha num disco preto, a peça de verdade.
class EleSilhouettes extends Node2D:
	const SHAPES: Array = [
		# ameias
		["XX.XXX.XX", "XXXXXXXXX", ".XXXXXXX.", "..XXXXX..", "..XXXXX..", "..XXXXX..", "..XXXXX..", "..XXXXX..", ".XXXXXXX.", "XXXXXXXXX", "XXXXXXXXX"],
		# crina
		["...XX....", "..XXXX...", ".XXXXXX..", "XXXXXXXX.", "XX.XXXXX.", "....XXXXX", "...XXXXX.", "..XXXXXX.", "..XXXXXX.", ".XXXXXXXX", "XXXXXXXXX"],
		# mitra
		["....X....", "...XXX...", "..XX.XX..", "..XXX.X..", "..XXXXX..", "...XXX...", "...XXX...", "..XXXXX..", "...XXX...", ".XXXXXXX.", "XXXXXXXXX"],
		# coroa
		["X...X...X", "XX.XXX.XX", "XXXXXXXXX", ".XXXXXXX.", "..XXXXX..", "..XXXXX..", "...XXX...", "..XXXXX..", "...XXX...", ".XXXXXXX.", "XXXXXXXXX"],
	]
	var items: Array = []     # {pos: Vector2i, c: Vector2 (tela), t0, shape}
	var host: Node2D
	var t: float = 0.0
	var cell: float = 64.0

	# Desenha uma forma (9x11) com pixel quadrado, centrada em `c`, com `h` px de altura.
	static func draw_shape(ci: CanvasItem, idx: int, c: Vector2, h: float, col: Color, rim: Color) -> void:
		var rows: Array = SHAPES[idx]
		var p: float = maxf(1.0, floor(h / float(rows.size())))
		var w: int = String(rows[0]).length()
		var o: Vector2 = (c - Vector2(w * p, rows.size() * p) / 2.0).round()
		if rim.a > 0.0:
			for y in range(rows.size()):
				var line: String = rows[y]
				for x in range(w):
					if line[x] == "X":
						ci.draw_rect(Rect2(o + Vector2(x - 1, y - 1) * p, Vector2(p * 3.0, p * 3.0)), rim)
		for y in range(rows.size()):
			var line2: String = rows[y]
			for x in range(w):
				if line2[x] == "X":
					ci.draw_rect(Rect2(o + Vector2(x, y) * p, Vector2(p, p)), col)

	func play(p_host: Node2D) -> void:
		host = p_host
		cell = host.cell_size
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var board: Board = host.board
		var list: Array = []
		for r in range(board.rows):
			for c in range(board.cols):
				var pc: BoardPiece = board.grid[r][c]
				if pc != Board.EMPTY and pc.owner_team == host.ai_team:
					list.append(Vector2i(c, r))
		list.shuffle()
		for i in range(list.size()):
			var pos: Vector2i = list[i]
			items.append({"pos": pos, "c": host.board_offset + (Vector2(pos) + Vector2(0.5, 0.5)) * cell,
				"t0": 0.12 * i, "shape": randi() % SHAPES.size(), "done": false})
		var total: float = 0.12 * list.size() + 1.6
		Sfx.play("boss_encolhe", -2.0, 0.7)
		while t < total:
			await get_tree().process_frame
			t += get_process_delta_time()
			for it in items:
				var k: float = (t - float(it["t0"])) / 1.3
				if k >= 0.75 and not it["done"]:
					it["done"] = true
					# não fechou: vira disco
					var pos: Vector2i = it["pos"]
					var tw := create_tween()
					tw.tween_method(func(v): host.piece_spawn_scales[pos] = v, 0.0, 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
					Sfx.play("salto", -8.0, 0.6)
			queue_redraw()
		for it in items:
			host.piece_spawn_scales[it["pos"]] = 1.0

	func _draw() -> void:
		for it in items:
			var k: float = (t - float(it["t0"])) / 1.3
			if k <= 0.0 or k >= 1.0:
				continue
			# cresce (0–0.25), troca de forma cada vez mais rápido (até 0.75), desmancha
			var grow: float = clampf(k / 0.25, 0.0, 1.0)
			var gone: float = clampf((k - 0.75) / 0.25, 0.0, 1.0)
			var rate: float = lerpf(5.0, 22.0, clampf(k / 0.75, 0.0, 1.0))
			var idx: int = (int(it["shape"]) + int(t * rate)) % SHAPES.size()
			var h: float = cell * 0.9 * grow * (1.0 + 0.15 * gone)
			var c: Vector2 = it["c"] + Vector2(0, -cell * 0.12 * (1.0 - grow))
			var a: float = 1.0 - gone
			if h < 4.0:
				continue
			draw_shape(self, idx, c, h, Color(0, 0, 0, a), Color(0.85, 0.83, 0.8, 0.55 * a))


# Todas as Leis e Cartas do jogo (o Grimório completo) em miniatura: chegam de fora
# da tela, formam um anel em volta do tabuleiro, giram cada vez mais rápido fechando
# o anel e se juntam num ponto só, no centro. Cada uma é a moldura da carta (Lei:
# a da categoria; Carta: a da raridade com o ícone dela), sem texto.
class EleGather extends Node2D:
	const DUR: float = 6.4
	var items: Array = []      # {frame, icon, size, ang, r0, delay, from}
	var center: Vector2 = Vector2.ZERO
	var k: float = 0.0         # 0..1 do ajuntamento
	var flash: float = 0.0
	var _flashed: bool = false   # depois do clarão a tela não volta a escurecer
	var _ticks: int = 0

	func setup(p_center: Vector2, cell: float, vp: Vector2) -> void:
		center = p_center
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var list: Array = []
		for r in LootTables.get_all_rules():
			var fp: String = "res://assets/sprites/rules/front_%s.png" % RuleCard.get_category_slug(r.category)
			list.append([load(fp) if ResourceLoader.exists(fp) else null, null, Vector2(1.0, 1.0)])
		for c in LootTables.get_all_action_cards():
			var slug: String = ["common", "rare", "epic", "legendary"][clampi(int(c.rarity), 0, 3)]
			var fp2: String = "res://assets/sprites/cards/faces/front_%s.png" % slug
			var ic = load(c.icon_path) if c.icon_path != "" and ResourceLoader.exists(c.icon_path) else null
			list.append([load(fp2) if ResourceLoader.exists(fp2) else null, ic, Vector2(0.7, 1.0)])
		list.shuffle()
		var n: int = list.size()
		var base: float = maxf(cell * 0.9, 52.0)
		var ring: float = maxf(vp.x, vp.y) * 0.36
		for i in range(n):
			var ang: float = TAU * float(i) / float(n) + randf_range(-0.05, 0.05)
			var r0: float = ring * randf_range(0.78, 1.18)
			items.append({
				"frame": list[i][0], "icon": list[i][1], "size": list[i][2] * base,
				"ang": ang, "r0": r0, "delay": randf() * 0.22,
				"from": center + Vector2.from_angle(ang) * (maxf(vp.x, vp.y) * 0.9),
			})

	func play() -> void:
		var tw := create_tween()
		tw.tween_property(self, "k", 1.0, DUR).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
		Sfx.play("irmao_impacto")
		flash = 1.0
		_flashed = true
		var tw2 := create_tween()
		tw2.tween_property(self, "flash", 0.0, 0.5)
		await tw2.finished

	func _process(_d: float) -> void:
		# um "tic" de carta a cada pedaço do caminho (fica mais rápido no fim)
		var want: int = int(pow(k, 1.6) * 26.0)
		if want > _ticks and k < 0.97:
			_ticks = want
			Sfx.play("carta_virar")
		queue_redraw()

	func _draw() -> void:
		# o resto da tela escurece enquanto tudo se junta
		var vr: Rect2 = Rect2(Vector2.ZERO, get_viewport_rect().size)
		draw_rect(vr, Color(0, 0, 0.02, 0.55 * clampf(k * 4.0, 0.0, 1.0) * (0.0 if _flashed else 1.0)))
		for it in items:
			# cada uma chega no anel com seu atraso; depois o anel gira e fecha
			var t: float = clampf((k - float(it["delay"])) / (1.0 - float(it["delay"])), 0.0, 1.0)
			# chega (0-30%), gira devagar no anel com tudo à mostra (30-55%), fecha (55-100%)
			var arrive: float = clampf(t / 0.3, 0.0, 1.0)
			var orbit: float = clampf((t - 0.3) / 0.25, 0.0, 1.0)
			var close: float = clampf((t - 0.55) / 0.45, 0.0, 1.0)
			var spin: float = float(it["ang"]) + orbit * 0.6 + close * close * 7.5
			var rad: float = float(it["r0"]) * pow(1.0 - close, 1.25)
			var on_ring: Vector2 = center + Vector2.from_angle(spin) * rad
			var p: Vector2 = (it["from"] as Vector2).lerp(on_ring, 1.0 - pow(1.0 - arrive, 3.0))
			var sc: float = 1.0 - 0.75 * close * close
			var sz: Vector2 = (it["size"] as Vector2) * sc
			var rect := Rect2((p - sz / 2.0).round(), sz.round())
			var a: float = clampf(arrive * 1.5, 0.0, 1.0)
			if it["frame"] != null:
				draw_texture_rect(it["frame"], rect, false, Color(1, 1, 1, a))
			else:
				draw_rect(rect, Color(0.3, 0.25, 0.35, a))
			if it["icon"] != null:
				var isz: Vector2 = Vector2(sz.x, sz.x) * 0.6
				draw_texture_rect(it["icon"], Rect2((p - isz / 2.0 - Vector2(0, sz.y * 0.12)).round(), isz.round()), false, Color(1, 1, 1, a))
		# o ponto onde tudo se junta brilha cada vez mais (em pixel, como o resto do jogo)
		if k > 0.55:
			_draw_pixel_glow((k - 0.55) / 0.45)
		if flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(1, 1, 1, flash * 0.35))

	# Brilho em blocos de GLOW_PX: anéis em degraus (mais forte no meio), uma borda
	# pontilhada em xadrez e quatro raios em cruz que crescem e piscam.
	const GLOW_PX: float = 6.0
	func _draw_pixel_glow(g: float) -> void:
		var px: float = GLOW_PX
		var c0: Vector2 = (center / px).floor() * px
		var radius: float = 10.0 + 46.0 * g
		var n: int = int(ceil(radius / px)) + 1
		var pulse: float = 0.92 + 0.08 * sin(Time.get_ticks_msec() * 0.008)   # pulso lento e leve
		for j in range(-n, n + 1):
			for i in range(-n, n + 1):
				var d: float = Vector2(i, j).length() * px / radius
				if d > 1.0:
					continue
				var a: float
				var col: Color
				if d < 0.3:
					a = 1.0
					col = Color(1.0, 1.0, 0.96)
				elif d < 0.55:
					a = 0.75
					col = Color(1.0, 0.95, 0.82)
				elif d < 0.8:
					a = 0.45
					col = Color(0.98, 0.86, 0.7)
				else:
					if (i + j) % 2 != 0:
						continue   # borda pontilhada
					a = 0.3
					col = Color(0.95, 0.78, 0.65)
				col.a = clampf((a * (0.35 + 0.65 * g) * pulse + 0.1 * flash) * 0.55, 0.0, 1.0)   # brilho contido
				draw_rect(Rect2(c0 + Vector2(i, j) * px - Vector2(px, px) * 0.5, Vector2(px, px)), col)
		# raios em cruz
		var ray: int = int((radius * (1.3 + 0.5 * g)) / px)
		for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			for s2 in range(n, ray + 1):
				var fade: float = 1.0 - float(s2 - n) / float(maxi(1, ray - n + 1))
				if s2 % 2 == 1 and fade < 0.5:
					continue
				draw_rect(Rect2(c0 + dir * float(s2) * px - Vector2(px, px) * 0.5, Vector2(px, px)),
					Color(1, 0.97, 0.88, 0.45 * fade * g * pulse))

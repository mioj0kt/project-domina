class_name ElePresence
extends Node

# O que acontece em volta do duelo contra "ele", depois que ele começa:
#
# 1) A CONVERSA CRESCE. Fase 0: ele só reage (uma Lei por vez, `main.ele_say`).
#    Fase 1: conta a história em várias Leis seguidas, ocupando os espaços vazios do
#    quadro. Fase 2: além disso, soletra frases em Cartas (uma palavra por carta, na
#    ordem da frase) na mão do jogador. Fase 3: frases curtas e
#    quebradas, cada vez mais seguidas.
#    A fase sobe com o tempo (lances) e com o quanto ele já perdeu.
#
# 2) ELE QUEBRA. Quanto mais perto de perder (fração das peças dele que sobrou):
#    - <= 70%: de vez em quando a tela rasga por um instante (faixas deslocadas);
#    - <= 45%: rasgos mais fortes e frequentes; visões do outro mundo (formas que
#      ninguém conhece de pé em casas do tabuleiro, por um piscar); casas começam a
#      rachar e as rachaduras ficam;
#    - <= 25% (ou 2 peças): tela invertendo por um quadro, lampejos do tabuleiro de
#      "lá" por cima de tudo, as peças dele piscam nas formas que não fecham e o olho
#      dele aparece no escuro atrás do tabuleiro, cada vez mais aberto.
#    Nada disso mexe no jogo (só desenho e som); nada segura o clique.
#
# 3) O ROSTO DELE. No canto, onde os outros chefes ficam (rosto com aura e o nome
#    embaixo), ele vai SURGINDO: começa invisível e ganha opacidade conforme o jogador
#    chega perto do fim do duelo (o mesmo `reveal` das quebras). Quanto mais forte,
#    mais ele treme e falha; mexe a boca quando fala (as Leis e as palavras).

var host: Node2D
var stage: int = 0
var danger: int = 0
var _boss_start: int = 1
var _turns: int = 0
var _last_turn: int = -1
var _since_story: int = 0       # vezes do jogador desde a última história em Leis
var _since_words: int = 0       # ... desde a última frase em Cartas
var _story_used: Array = [[], []]
var _words_used: Array = [[], [], [], []]
var _talking: bool = false
var _next_tear: float = 6.0
var _next_vision: float = 9.0
var _t: float = 0.0
var _stopped: bool = false

var _tear_layer: CanvasLayer
var _tear: ColorRect
var _tear_mat: ShaderMaterial
var _fx_layer: CanvasLayer        # visões, rachaduras, silhuetas (acima do tabuleiro, abaixo da HUD)
var _fx: _Fx
var _eye_layer: CanvasLayer       # o olho atrás do tabuleiro
var _eye: _Eye
var _face_layer: CanvasLayer      # o rosto dele no canto, surgindo
var _face_frame: Control
var _face: GuideFaceControl
var _face_a: float = 0.0
var _face_talk: float = 0.0
var _face_base: Vector2
var _last_react: int = -100000
const FACE_PX: float = 96.0
const FACE_TINT := Color(0.66, 0.6, 0.78)

const TEAR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float amount = 0.0;
uniform float seed = 0.0;
uniform float invert = 0.0;
float h(float x) { return fract(sin(x * 91.17 + seed * 13.3) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	float band = floor(uv.y * 40.0);
	float off = 0.0;
	if (h(band) > 1.0 - amount * 0.55) {
		off = floor((h(band + 7.0) - 0.5) * 0.14 * amount * 160.0) / 160.0;
	}
	vec2 blk = floor(uv * vec2(16.0, 9.0));
	vec2 boff = vec2(0.0);
	float rb = h(blk.x * 17.0 + blk.y * 3.0 + 50.0);
	if (rb > 1.0 - amount * 0.22) {
		boff = floor((vec2(h(rb * 9.0), h(rb * 5.0)) - 0.5) * 0.06 * amount * 160.0) / 160.0;
	}
	vec2 u = uv + vec2(off, 0.0) + boff;
	float sp = 0.004 * amount;
	vec3 c = vec3(texture(screen_tex, u + vec2(sp, 0.0)).r, texture(screen_tex, u).g, texture(screen_tex, u - vec2(sp, 0.0)).b);
	c = mix(c, vec3(1.0) - c, invert);
	COLOR = vec4(c, 1.0);
}
"""

func setup(p_host: Node2D) -> void:
	host = p_host
	_boss_start = maxi(1, _count(host.ai_team))
	# ninguém tem carta neste duelo: a mão do jogador só recebe as palavras dele
	var deck := _deck()
	if deck != null:
		deck.draw_pile.clear()
		deck.hand.clear()
		deck.discard_pile.clear()
		deck.hand_updated.emit()
	_last_turn = host.current_turn
	_fx_layer = CanvasLayer.new()
	_fx_layer.layer = 2
	add_child(_fx_layer)
	_fx = _Fx.new()
	_fx.host = host
	_fx_layer.add_child(_fx)
	_calm = _Calm.new()
	_calm.host = host
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_calm.material = add_mat
	_fx_layer.add_child(_calm)
	_eye_layer = CanvasLayer.new()
	_eye_layer.layer = -79   # atrás do tabuleiro, na frente do escuro (-80)
	add_child(_eye_layer)
	_eye = _Eye.new()
	_eye.setup(host)
	_eye_layer.add_child(_eye)
	_tear_layer = CanvasLayer.new()
	_tear_layer.layer = 120   # por cima de tudo do duelo (cartas dele inclusive)
	add_child(_tear_layer)
	_tear = ColorRect.new()
	_tear.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tear_mat = ShaderMaterial.new()
	_tear_mat.shader = Shader.new()
	_tear_mat.shader.code = TEAR_SHADER
	_tear.material = _tear_mat
	_tear.visible = false   # só liga durante o rasgo (não copia a tela à toa)
	_tear_layer.add_child(_tear)
	_build_face()

# O rosto dele no canto da tela, no mesmo lugar e formato dos outros chefes
# (BossBanterView: rosto com aura e o nome embaixo), mas sem balão: ele fala pelas Leis.
func _build_face() -> void:
	_face_layer = CanvasLayer.new()
	_face_layer.layer = 105
	add_child(_face_layer)
	_face_frame = VBoxContainer.new()
	_face_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_frame.add_theme_constant_override("separation", 6)
	_face_layer.add_child(_face_frame)
	_face = GuideFaceControl.new()
	_face.fallback_tint = FACE_TINT
	_face.aura = true
	_face.aura_color = FACE_TINT
	_face.setup(FACE_PX, "boss_ele")
	_face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_face_frame.add_child(_face)
	var name_label := Label.new()
	name_label.text = "???"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 26)
	name_label.add_theme_color_override("font_color", FACE_TINT.lightened(0.35))
	name_label.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.06))
	name_label.add_theme_constant_override("outline_size", 8)
	name_label.custom_minimum_size = Vector2(FACE_PX + 56.0, 0)
	_face_frame.add_child(name_label)
	# mesmo lugar do rosto dos chefes (BossBanterView.place_near + a margem de 16 px)
	var vp: Vector2 = host.get_viewport().get_visible_rect().size
	_face_base = Vector2(vp.x * 0.5 + 92.0 + 16.0, 4.0 + 16.0)
	_face_frame.position = _face_base
	_face_frame.modulate.a = 0.0
	_last_react = int(host.get("_ele_react_ms"))

func _face_tick(delta: float, reveal: float) -> void:
	if _face_frame == null:
		return
	# surge com o fim do duelo; um pouquinho já no começo da 2ª metade
	var target: float = 0.0 if _stopped else clampf(reveal * 1.1, 0.0, 1.0)
	_face_a = move_toward(_face_a, target, delta * (0.35 if target > _face_a else 1.2))
	var a: float = _face_a
	if a > 0.02 and a < 0.98 and randf() < 0.04 * (1.0 + danger):
		a *= randf_range(0.3, 0.8)   # falha, como sinal ruim
	_face_frame.modulate.a = a
	var jit: float = [0.0, 0.0, 1.0, 2.0][danger]
	_face_frame.position = _face_base + (Vector2(randf_range(-1, 1), randf_range(-1, 1)) * jit).round()
	# boca: mexe quando ele fala (uma Lei nova, a história ou as palavras)
	var r: int = int(host.get("_ele_react_ms"))
	if r != _last_react:
		_last_react = r
		_face_talk = 1.8
	if _talking:
		_face_talk = maxf(_face_talk, 0.3)
	_face_talk = maxf(0.0, _face_talk - delta)
	_face.talking = _face_talk > 0.0

func _count(team: int) -> int:
	var n: int = 0
	var b: Board = host.board
	for r in range(b.rows):
		for c in range(b.cols):
			var p: BoardPiece = b.grid[r][c]
			if p != Board.EMPTY and p.owner_team == team:
				n += 1
	return n

func stop() -> void:
	_stopped = true
	if _chess_left > 0:
		_chess_clear_forms()
	_tear.visible = false
	_fx.visions.clear()
	_fx.ghost_pieces = false
	_eye.target = 0.0
	Music.set_break(0.0)
	_discard_hand()

func _process(delta: float) -> void:
	if _stopped and host != null and is_instance_valid(host):
		_face_tick(delta, 0.0)   # o rosto some devagar depois do fim
	if _stopped or host == null or not is_instance_valid(host):
		return
	if host.is_game_over:
		stop()
		return
	_t += delta
	var left: int = _count(host.ai_team)
	var frac: float = float(left) / float(_boss_start)
	danger = 0
	if frac <= 0.7:
		danger = 1
	if frac <= 0.45:
		danger = 2
	if frac <= 0.25 or left <= 2:
		danger = 3
	stage = 0
	if _turns >= 8 or frac <= 0.8:
		stage = 1
	if _turns >= 20 or frac <= 0.55:
		stage = 2
	if danger >= 3:
		stage = 3
	host.ele_grow = stage >= 1
	_eye.target = 0.0 if _chess_left > 0 else [0.0, 0.0, 0.25, 1.0][danger]
	# quanto mais perto o jogador está de vencer, mais ele aparece como é
	var reveal: float = clampf((1.0 - frac) / 0.85, 0.0, 1.0)
	_fx.reveal = reveal
	_eye.reveal = reveal
	_face_tick(delta, reveal)
	# a música dele quebra junto (começa quando ele já perdeu umas peças)
	Music.set_break(clampf((reveal - 0.1) / 0.9, 0.0, 1.0))
	_fx.ghost_pieces = danger >= 3 and _chess_left <= 0
	if _calm != null:
		_calm.a = move_toward(_calm.a, 1.0 if _chess_left > 0 else 0.0, delta * (0.8 if _chess_left > 0 else 1.6))
	# lances: conta quando a vez muda; ele fala quando volta a vez do jogador
	if host.current_turn != _last_turn:
		_last_turn = host.current_turn
		_turns += 1
		if host.current_turn == host.human_team:
			_since_story += 1
			_since_words += 1
			_chess_tick(reveal)
			_maybe_talk()
	if _chess_left <= 0:
		_glitches(delta)

# --- as formas do outro tabuleiro -------------------------------------------------
# De vez em quando o mundo dele cede de verdade: por 2 rodadas, TODAS as peças (dele e
# do jogador) viram formas de "lá", sorteadas (a Dama vira a coroa), e andam como elas,
# em qualquer casa. Quanto mais perto o jogador está de vencer, mais seguido acontece.
# Na volta, peça parada em casa clara escorrega para uma casa escura livre colada nela;
# se não houver, ela se desmancha ("a forma não fechou").
const CHESS_ROUNDS: int = 2
const CHESS_POOL: Array[String] = ["peao", "peao", "torre", "cavalo", "bispo", "rei"]
var _chess_left: int = 0      # vezes do jogador que ainda faltam na transição
var _chess_count: int = 0     # quantas transições já aconteceram neste duelo
var _calm: _Calm = null       # a luz do suspiro
var _chess_cool: int = 3      # vezes do jogador até poder acontecer de novo
var _dark_par: int = 1

func _chess_tick(reveal: float) -> void:
	if _chess_left > 0:
		_chess_left -= 1
		if _chess_left == 0:
			_chess_end()
		return
	if stage < 1:
		return
	_chess_cool -= 1
	if _chess_cool > 0:
		return
	var chance: float = clampf(0.12 + 0.6 * reveal, 0.0, 0.8)
	if randf() < chance:
		_chess_start()

func _cell_center(p: Vector2i) -> Vector2:
	return host.board_offset + Vector2(p.x * host.cell_size + host.cell_size / 2.0, p.y * host.cell_size + host.cell_size / 2.0)

func _chess_start() -> void:
	var b: Board = host.board
	_dark_par = -1
	for r in range(b.rows):
		for c in range(b.cols):
			var p: BoardPiece = b.grid[r][c]
			if p == Board.EMPTY or (p.owner_team != host.human_team and p.owner_team != host.ai_team):
				continue
			if _dark_par < 0:
				_dark_par = (r + c) % 2
			p.chess_form = "rainha" if p.is_king else CHESS_POOL[randi() % CHESS_POOL.size()]
			var col: Color = Color(1.0, 0.95, 0.8) if p.owner_team == host.human_team else Color(0.55, 0.5, 0.65)
			Juice.burst(host, _cell_center(Vector2i(c, r)), col, 6, 120.0, 0.4, maxf(2.0, host.cell_size / 24.0), 200.0, 60.0)
	if _dark_par < 0:
		return
	_chess_left = CHESS_ROUNDS
	_chess_count += 1
	DuelEle.chess_active = true
	host.selected_tile = Vector2i(-1, -1)
	host.valid_moves_for_selected = []
	# um suspiro: o mundo dele para de quebrar, tudo clareia e a música respira
	_tear.visible = false
	_fx.visions.clear()
	Music.set_break(0.0)
	Music.set_airy(true)
	if _calm != null:
		_calm.puff()
	Sfx.play("vento_nascer", -10.0, 1.25)
	Sfx.play("coroar", -8.0, 0.8)
	if host.rule_banner_view != null:
		host.rule_banner_view.pop_rule_trigger(_cell_center(Vector2i(int(b.cols / 2.0), int(b.rows / 2.0))), "O OUTRO TABULEIRO", Color(0.85, 0.8, 1.0))
	host.ele_say("chess_start", true)

# O que ele diz quando o mundo volta ao normal pela primeira vez.
const FIRST_RETURN: Array = [
	["VOCÊ VIU", "Você viu como é lindo?"],
	["PRIMEIRA MÃO", "Pudemos sentir em primeira mão."],
	["LÁ", "É para lá que a gente vai."],
]

func _chess_clear_forms() -> void:
	var b: Board = host.board
	for r in range(b.rows):
		for c in range(b.cols):
			var p: BoardPiece = b.grid[r][c]
			if p != Board.EMPTY:
				p.chess_form = ""
	_chess_left = 0
	DuelEle.chess_active = false
	Music.set_airy(false, 0.3)

func _chess_end() -> void:
	var b: Board = host.board
	var lost: Array = []
	# primeiro tira as formas; depois resolve quem ficou em casa clara
	var stray: Array = []
	for r in range(b.rows):
		for c in range(b.cols):
			var p: BoardPiece = b.grid[r][c]
			if p == Board.EMPTY:
				continue
			p.chess_form = ""
			if (r + c) % 2 != _dark_par:
				stray.append(Vector2i(c, r))
	stray.shuffle()
	for pos in stray:
		var p: BoardPiece = b.grid[pos.y][pos.x]
		var spots: Array = []
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var t: Vector2i = pos + d
			if b.is_valid_pos(t.y, t.x) and b.grid[t.y][t.x] == Board.EMPTY:
				spots.append(t)
		if spots.is_empty():
			# a forma não fechou: a peça se desmancha
			b.grid[pos.y][pos.x] = Board.EMPTY
			b.piece_destroyed.emit(pos, p)
			lost.append(pos)
			continue
		var to: Vector2i = spots[randi() % spots.size()]
		b.grid[pos.y][pos.x] = Board.EMPTY
		b.grid[to.y][to.x] = p
		Juice.ring(host, _cell_center(to), host.cell_size * 0.45, Color(0.85, 0.8, 1.0), 3.0, 0.3)
		# escorregou para a última fileira: coroa
		b.crown_if_reached_end(to)
	DuelEle.chess_active = false
	Music.set_airy(false, 0.8)
	_chess_cool = int(lerpf(6.0, 2.0, clampf(_fx.reveal, 0.0, 1.0)))
	host.selected_tile = Vector2i(-1, -1)
	host.valid_moves_for_selected = []
	_tear_burst()
	if host.rule_banner_view != null:
		host.rule_banner_view.pop_rule_trigger(_cell_center(Vector2i(int(b.cols / 2.0), int(b.rows / 2.0))),
			"A FORMA NÃO FECHOU" if not lost.is_empty() else "DE VOLTA AOS DISCOS", Color(0.7, 0.65, 0.85))
	if _chess_count == 1 and not _talking:
		_story(FIRST_RETURN)
	else:
		host.ele_say("chess_end", true)
	if host.turn_controller != null:
		host.turn_controller.check_elimination()

# --- a conversa ----------------------------------------------------------------

# As Leis (história) vêm de tempos em tempos (a cada 6 vezes do jogador na fase 1,
# 5 na fase 2, 4 na fase 3); as frases em Cartas vêm mais seguido a partir da fase 2
# (a cada 3 vezes, e 2 na fase 3). Uma coisa por vez.
func _maybe_talk() -> void:
	if _talking or stage == 0:
		return
	if Time.get_ticks_msec() - int(host.get("_ele_react_ms")) < 3500:
		return   # acabou de reagir a alguma coisa
	if stage >= 2 and _since_words >= [99, 99, 3, 2][stage]:
		var w: Array = _pick(DuelEle.WORDS[stage], _words_used[stage])
		if not w.is_empty():
			_since_words = 0
			_spell(w)
			return
	if _since_story >= [99, 6, 5, 4][stage]:
		var st: int = mini(stage, 2) - 1
		var seq: Array = _pick(DuelEle.STORY[st], _story_used[st])
		if not seq.is_empty():
			_since_story = 0
			_story(seq)

func _pick(pool: Array, used: Array) -> Array:
	if pool.is_empty():
		return []
	if used.size() >= pool.size():
		used.clear()
	var free: Array = []
	for i in range(pool.size()):
		if not used.has(i):
			free.append(i)
	var k: int = free[randi() % free.size()]
	used.append(k)
	return pool[k]

# Várias Leis seguidas, uma frase cada (cada uma aparece perto de uma borda).
func _story(seq: Array) -> void:
	_talking = true
	for pair in seq:
		if _stopped:
			break
		host.ele_write(pair, true, 2.4)
		await get_tree().create_timer(2.2).timeout
	_talking = false

# Uma palavra por carta, na ordem da frase, NA MÃO DE VERDADE do jogador: cada
# palavra é uma ActionCard sem efeito (id "ele_word…") comprada para a mão (mesma
# animação de compra, mesma mão que abre ao passar o mouse). Não dá para jogar nem
# arrastar (CardHandUI ignora). Ficam lá até a próxima frase: aí vão para o descarte.
func _deck() -> CardDeckManager:
	var ac = host.get("action_cards")
	return ac.card_deck_mgr if ac != null else null

func _hand_ui() -> CardHandUI:
	var ac = host.get("action_cards")
	return ac.card_hand_ui if ac != null else null

func _spell(words: Array) -> void:
	var deck := _deck()
	var hui := _hand_ui()
	if deck == null or hui == null:
		return
	_talking = true
	host.set("_ele_react_ms", Time.get_ticks_msec())
	hui.visible = true
	await _discard_hand()
	for i in range(words.size()):
		if _stopped:
			break
		var c := ActionCard.new()
		c.id = "ele_word_%d" % i
		c.name = String(words[i])
		c.description = ""
		c.rarity = ActionCard.Rarity.LEGENDARY
		deck.hand.append(c)
		Sfx.play("carta", -2.0, 0.85 + randf() * 0.2)
		deck.hand_updated.emit()   # a mão compra a carta com a animação de sempre
		await get_tree().create_timer(0.45).timeout
	# a mão abre sozinha com a frase completa por alguns segundos, depois recolhe
	hui.force_open_until_ms = Time.get_ticks_msec() + 3500
	_talking = false

# As palavras da mão vão para o descarte: as cartas voam até o lugar da pilha de
# descarte (escondida neste duelo), girando e sumindo, e a mão fica vazia.
func _discard_hand() -> void:
	var deck := _deck()
	var hui := _hand_ui()
	if deck == null or hui == null or deck.hand.is_empty():
		return
	var dest: Vector2 = Vector2.ZERO
	var hb = host.get("hud_bar")
	if hb != null:
		dest = hb.get_discard_pile_global_pos()
	var widgets: Array = hui.cards_root.get_children()
	widgets.reverse()   # a última palavra sai primeiro
	hui.set_process(false)   # a mão não reposiciona as cartas enquanto elas voam
	for w in widgets:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(w, "global_position", dest, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(w, "rotation", deg_to_rad(randf_range(-40.0, 40.0)), 0.35)
		tw.tween_property(w, "scale", Vector2(0.25, 0.25), 0.35)
		tw.tween_property(w, "modulate:a", 0.0, 0.2).set_delay(0.18)
		Sfx.play("carta_jogar", -6.0, 0.7)
		await get_tree().create_timer(0.09).timeout
	await get_tree().create_timer(0.4).timeout
	for c in deck.hand:
		deck.discard_pile.append(c)
	deck.hand.clear()
	hui.set_process(true)
	deck.hand_updated.emit()

# --- ele quebrando -------------------------------------------------------------

func _glitches(_delta: float) -> void:
	if danger == 0:
		return
	if _t >= _next_tear:
		_next_tear = _t + [99.0, randf_range(6.0, 10.0), randf_range(3.0, 6.0), randf_range(1.4, 3.0)][danger]
		_tear_burst()
	if danger >= 2 and _t >= _next_vision:
		_next_vision = _t + [99.0, 99.0, randf_range(5.0, 8.0), randf_range(3.0, 5.0)][danger]
		_vision()
		_fx.add_cracks(1 if danger == 2 else 2)

func _tear_burst() -> void:
	var strong: float = [0.0, 0.25, 0.45, 0.65][danger]
	_tear.visible = true
	Music.glitch(strong)
	Sfx.play("irmao_impacto", -14.0 + danger * 3.0, 0.5 + randf() * 0.4)
	var frames: int = randi_range(2, 3 + danger * 2)
	for i in range(frames):
		_tear_mat.set_shader_parameter("seed", randf() * 100.0)
		_tear_mat.set_shader_parameter("amount", strong * randf_range(0.5, 1.0))
		_tear_mat.set_shader_parameter("invert", 0.0)   # sem tela invertida (clarão incomoda)
		await get_tree().create_timer(randf_range(0.03, 0.07)).timeout
	_tear.visible = false

func _vision() -> void:
	# formas de "lá" de pé em casas sorteadas, por um piscar
	var b: Board = host.board
	var list: Array = []
	for i in range(randi_range(3, 4 + danger * 2)):
		list.append({"cell": Vector2i(randi() % b.cols, randi() % b.rows),
			"shape": randi() % EleTransition.EleSilhouettes.SHAPES.size()})
	_fx.visions = list
	_fx.vision_full = danger >= 3 and randf() < 0.5
	Sfx.play("boss_encolhe", -10.0, 0.45)
	await get_tree().create_timer(randf_range(0.12, 0.22)).timeout
	_fx.visions = []
	_fx.vision_full = false


# Desenho das visões, rachaduras que ficam e silhuetas nas peças dele.
class _Fx extends Node2D:
	var host: Node2D
	var visions: Array = []
	var vision_full: bool = false
	var ghost_pieces: bool = false
	var reveal: float = 0.0          # 0..1: o quanto a aparência dele já se mostra
	var cracks: Dictionary = {}     # célula de pixel (Vector2i) -> 0 núcleo / 1 brilho
	const P: float = 3.0
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	# Uma rachadura nova numa casa sorteada: linha serrilhada de pixel saindo de um
	# canto ou de uma borda da casa, às vezes passando para a vizinha.
	func add_cracks(n: int) -> void:
		var b: Board = host.board
		var cs: float = host.cell_size
		for k in range(n):
			var cell := Vector2(randi() % b.cols, randi() % b.rows)
			var a: Vector2 = host.board_offset + (cell + Vector2(randf(), randf())) * cs
			var ang: float = randf() * TAU
			var seg_len: float = cs * randf_range(0.6, 1.6)
			var p: Vector2 = a
			var steps: int = int(seg_len / P)
			for i in range(steps):
				ang += randf_range(-0.35, 0.35)
				p += Vector2.from_angle(ang) * P
				var c := Vector2i(int(floor(p.x / P)), int(floor(p.y / P)))
				cracks[c] = 0
				if not cracks.has(c + Vector2i(1, 1)):
					cracks[c + Vector2i(1, 1)] = 1
				if randf() < 0.06:
					var ba: float = ang + (PI / 4.0 if randf() < 0.5 else -PI / 4.0)
					var bp: Vector2 = p
					for j in range(randi_range(2, 5)):
						bp += Vector2.from_angle(ba) * P
						cracks[Vector2i(int(floor(bp.x / P)), int(floor(bp.y / P)))] = 0

	func _draw() -> void:
		var sz := Vector2(P, P)
		for c in cracks:
			if cracks[c] == 1:
				draw_rect(Rect2(Vector2(c) * P, sz), Color(1.0, 0.97, 0.9, 0.22))
		for c in cracks:
			if cracks[c] == 0:
				draw_rect(Rect2(Vector2(c) * P, sz), Color(0.02, 0.0, 0.03, 0.9))
		var cs: float = host.cell_size
		var b: Board = host.board
		if vision_full:
			# o tabuleiro de "lá" por cima, em negativo, quase transparente
			var vp: Vector2 = get_viewport_rect().size
			var s: float = round(vp.y / 9.0)
			var o: Vector2 = (vp / 2.0 - Vector2(s, s) * 4.0).round()
			for y in range(8):
				for x in range(8):
					if (x + y) % 2 == 1:
						draw_rect(Rect2(o + Vector2(x, y) * s, Vector2(s, s)), Color(0.8, 0.78, 0.74, 0.06))
			draw_rect(Rect2(o, Vector2(s, s) * 8.0), Color(0.8, 0.78, 0.74, 0.2), false, 3.0)
		for v in visions:
			var c: Vector2 = host.board_offset + (Vector2(v["cell"]) + Vector2(0.5, 0.5)) * cs
			EleTransition.EleSilhouettes.draw_shape(self, int(v["shape"]), c, cs * 0.85,
				Color(0.78, 0.76, 0.72, 0.4), Color(0, 0, 0, 0.35))
		if reveal >= 0.2:
			_draw_true_form(b, cs)
			_draw_player_change(b, cs)
		if ghost_pieces:
			# as peças dele piscam nas formas que não fecham
			var on: bool = fmod(_t, 1.7) < 0.14
			if on:
				for r in range(b.rows):
					for col in range(b.cols):
						var p: BoardPiece = b.grid[r][col]
						if p != Board.EMPTY and p.owner_team == host.ai_team:
							var c2: Vector2 = host.board_offset + (Vector2(col, r) + Vector2(0.5, 0.5)) * cs
							var idx: int = (col * 3 + r + int(_t * 7.0)) % EleTransition.EleSilhouettes.SHAPES.size()
							EleTransition.EleSilhouettes.draw_shape(self, idx, c2, cs * 0.9, Color(0, 0, 0, 0.9), Color(0.85, 0.83, 0.8, 0.5))


	# A aparência dele aparecendo nas peças, em degraus (tudo em pixel):
	#  >= 45%: fiapos de escuridão subindo de cada peça;
	#  >= 70%: a forma que ele tenta ser fica por cima da peça, fraca, trocando devagar;
	func _draw_true_form(b: Board, cs: float) -> void:
		var p: float = maxf(2.0, round(cs / 22.0))
		var n_shapes: int = EleTransition.EleSilhouettes.SHAPES.size()
		for r in range(b.rows):
			for col in range(b.cols):
				var pc: BoardPiece = b.grid[r][col]
				if pc == Board.EMPTY or pc.owner_team != host.ai_team:
					continue
				var c: Vector2 = host.board_offset + (Vector2(col, r) + Vector2(0.5, 0.5)) * cs
				var sd: float = float(col * 7 + r * 13)
				if reveal >= 0.7:
					# a forma sai de dentro da peça, preta, e passa da borda dela
					var a7: float = clampf((reveal - 0.7) / 0.2, 0.0, 1.0) * 0.75
					var idx: int = (int(_t * 1.2 + sd) % n_shapes)
					EleTransition.EleSilhouettes.draw_shape(self, idx, c - Vector2(0, cs * 0.22), cs * 0.8,
						Color(0.02, 0.0, 0.03, a7), Color(0, 0, 0, 0))
				if reveal >= 0.45:
					var a4: float = clampf((reveal - 0.45) / 0.2, 0.0, 1.0)
					for k in range(3):
						var ph: float = fmod(_t * 0.6 + sd * 0.37 + k * 0.33, 1.0)
						var wx: float = sin(ph * 6.0 + sd + k) * cs * 0.12 + (k - 1) * cs * 0.12
						var wp: Vector2 = c + Vector2(wx, -cs * 0.25 - ph * cs * 0.55)
						draw_rect(Rect2((wp / p).floor() * p, Vector2(p, p * 2.0)), Color(0, 0, 0, a4 * (1.0 - ph) * 0.9))


	# As peças do JOGADOR também mudam (ele é o receptáculo, está virando o que o
	# outro tabuleiro pede), em degraus, em pixel e em tons claros:
	#  >= 30%: pontinhos de luz se soltam das peças e sobem;
	#  >= 55%: de vez em quando uma peça pisca, por um instante, numa forma clara;
	#  >= 80%: a forma que ela vai ser fica por cima da peça, fraca, trocando devagar,
	#          e a peça treme de leve.
	func _draw_player_change(b: Board, cs: float) -> void:
		var p: float = maxf(2.0, round(cs / 22.0))
		var n_shapes: int = EleTransition.EleSilhouettes.SHAPES.size()
		for r in range(b.rows):
			for col in range(b.cols):
				var pc: BoardPiece = b.grid[r][col]
				if pc == Board.EMPTY or pc.owner_team != host.human_team:
					continue
				var c: Vector2 = host.board_offset + (Vector2(col, r) + Vector2(0.5, 0.5)) * cs
				var sd: float = float(col * 11 + r * 5)
				if reveal >= 0.3:
					var a3: float = clampf((reveal - 0.3) / 0.2, 0.0, 1.0)
					for k in range(3):
						var ph: float = fmod(_t * 0.45 + sd * 0.29 + k * 0.33, 1.0)
						var wx: float = sin(ph * 5.0 + sd + k * 2.0) * cs * 0.18
						var wp: Vector2 = c + Vector2(wx, -cs * 0.15 - ph * cs * 0.7)
						draw_rect(Rect2((wp / p).floor() * p, Vector2(p, p)), Color(1.0, 0.97, 0.88, a3 * (1.0 - ph) * 0.5))
				var shown: bool = false
				if reveal >= 0.8:
					var a8: float = clampf((reveal - 0.8) / 0.15, 0.0, 1.0) * 0.35
					var idx: int = (int(_t * 0.9 + sd) % n_shapes)
					var jit := Vector2(round(sin(_t * 23.0 + sd) * 0.6), 0) * p
					EleTransition.EleSilhouettes.draw_shape(self, idx, c - Vector2(0, cs * 0.22) + jit, cs * 0.8,
						Color(0.97, 0.94, 0.86, a8), Color(0, 0, 0, 0))
					shown = true
				if reveal >= 0.55 and not shown:
					var cyc: float = fmod(_t * 0.5 + sd * 0.43, 3.0 + fmod(sd, 2.0))
					if cyc < 0.12:
						EleTransition.EleSilhouettes.draw_shape(self, int(sd) % n_shapes, c - Vector2(0, cs * 0.1), cs * 0.85,
							Color(0.9, 0.88, 0.82, 0.45), Color(0, 0, 0, 0.3))


# O olho dele (o mesmo do Altar de Espelho), enorme e apagado no escuro atrás do
# tabuleiro; abre conforme ele chega perto de perder.
class _Eye extends Node2D:
	var host: Node2D
	var target: float = 0.0
	var reveal: float = 0.0
	var eyes: Array = []      # olhos pequenos no escuro: {p, px, k, blink}
	var _next_eye: float = 0.0
	var k: float = 0.0
	var _tex: Dictionary = {}
	var _t: float = 0.0
	const DIR := "res://assets/sprites/events/cena/"

	func setup(p_host: Node2D) -> void:
		host = p_host
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		for f in ["mirror_olho", "mirror_olho_meio", "mirror_olho_fechado", "mirror_olho_esq", "mirror_olho_dir"]:
			if ResourceLoader.exists(DIR + f + ".png"):
				var img: Image = (load(DIR + f + ".png") as Texture2D).get_image()
				img.convert(Image.FORMAT_RGBA8)
				for y in range(img.get_height()):
					for x in range(img.get_width()):
						var px: Color = img.get_pixel(x, y)
						px.a *= clampf((px.get_luminance() - 0.07) / 0.12, 0.0, 1.0)
						img.set_pixel(x, y, px)
				_tex[f] = ImageTexture.create_from_image(img)

	func _process(delta: float) -> void:
		_t += delta
		k = move_toward(k, target, delta * 0.15)
		# mais olhos abrindo no escuro conforme ele se revela (até 16), um de cada vez
		var want: int = int(round(reveal * 16.0))
		if eyes.size() < want and _t >= _next_eye:
			_next_eye = _t + randf_range(0.4, 1.2)
			var pos: Vector2 = _free_spot()
			if pos.x >= 0.0:
				eyes.append({"p": pos, "px": float(randi_range(2, 5)), "k": 0.0, "bt": randf() * 4.0})
				Sfx.play("boss_encolhe", -16.0, 0.5 + randf() * 0.3)
		for e in eyes:
			e["k"] = minf(1.0, float(e["k"]) + delta * 0.8)
		if k > 0.001 or target > 0.0 or not eyes.is_empty():
			queue_redraw()

	# Um lugar no escuro longe do tabuleiro, dos quadros de Leis e dos outros olhos.
	func _free_spot() -> Vector2:
		var vp: Vector2 = get_viewport_rect().size
		var block: Array = [Rect2(host.board_offset, Vector2(host.board.cols, host.board.rows) * host.cell_size).grow(30.0)]
		for hb in [host.get("hud_bar"), host.get("enemy_hud_bar")]:
			if hb != null and hb.get("law_board") != null:
				block.append((hb.law_board as Control).get_global_rect().grow(20.0))
		for tries in range(40):
			var p := Vector2(randf_range(40.0, vp.x - 40.0), randf_range(40.0, vp.y - 40.0))
			var ok: bool = true
			for r in block:
				if (r as Rect2).has_point(p):
					ok = false
					break
			for e in eyes:
				if (e["p"] as Vector2).distance_to(p) < 150.0:
					ok = false
			if ok:
				return p
		return Vector2(-1, -1)

	func _draw() -> void:
		# os olhos pequenos: abrem, olham para o mouse e piscam
		var mouse: Vector2 = get_viewport().get_mouse_position()
		for e in eyes:
			var ek: float = e["k"]
			var fr: String = "mirror_olho_fechado"
			if ek > 0.7:
				var dx: float = mouse.x - (e["p"] as Vector2).x
				fr = "mirror_olho_esq" if dx < -60.0 else ("mirror_olho_dir" if dx > 60.0 else "mirror_olho")
				var bt: float = fmod(_t + float(e["bt"]), 4.2)
				if bt < 0.1:
					fr = "mirror_olho_meio"
				elif bt < 0.2:
					fr = "mirror_olho_fechado"
			elif ek > 0.3:
				fr = "mirror_olho_meio"
			var et: Texture2D = _tex.get(fr, null)
			if et == null:
				continue
			var esz: Vector2 = et.get_size() * float(e["px"])
			draw_texture_rect(et, Rect2(((e["p"] as Vector2) - esz / 2.0).round(), esz), false, Color(0.8, 0.8, 0.8, 0.5 * clampf(ek * 3.0, 0.0, 1.0)))
		if k <= 0.01:
			return
		var frame: String = "mirror_olho_fechado"
		if k > 0.6:
			frame = "mirror_olho"
		elif k > 0.2:
			frame = "mirror_olho_meio"
		var tex: Texture2D = _tex.get(frame, null)
		if tex == null:
			return
		var vp: Vector2 = get_viewport_rect().size
		var px: float = floor(vp.y * 0.9 / tex.get_height())
		var sz: Vector2 = tex.get_size() * px
		var a: float = clampf(k, 0.0, 1.0) * (0.10 + 0.03 * sin(_t * 1.3))
		draw_texture_rect(tex, Rect2((vp / 2.0 - sz / 2.0).round(), sz), false, Color(1, 1, 1, a))


# A luz do suspiro: um clarão suave por cima do tabuleiro (modo de soma, então clareia
# sem esconder nada) e partículas de luz subindo devagar, como poeira num raio de sol.
class _Calm extends Node2D:
	var host: Node2D
	var a: float = 0.0
	var _puff: float = 0.0
	var _motes: Array = []
	var _t: float = 0.0

	func _ready() -> void:
		for i in range(70):
			_motes.append([randf(), randf(), randf_range(0.015, 0.05), randf() * TAU, randi() % 3])

	func puff() -> void:
		_puff = 1.0

	func _process(delta: float) -> void:
		_t += delta
		_puff = move_toward(_puff, 0.0, delta * 0.9)
		for m in _motes:
			m[1] = fposmod(float(m[1]) - float(m[2]) * delta, 1.0)
		queue_redraw()

	func _draw() -> void:
		if a <= 0.01 and _puff <= 0.01:
			return
		var vp: Vector2 = get_viewport_rect().size
		var k: float = a * (0.85 + 0.15 * sin(_t * 0.7))
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.16, 0.14, 0.11) * k + Color(0.3, 0.28, 0.24) * _puff)
		if a <= 0.01:
			return
		var u: float = maxf(2.0, roundf(vp.y / 360.0))
		for m in _motes:
			var x: float = float(m[0]) * vp.x + sin(_t * 0.6 + float(m[3])) * 18.0
			var y: float = float(m[1]) * vp.y
			var tw: float = 0.5 + 0.5 * sin(_t * 2.0 + float(m[3]))
			var c: Color = [Color(0.5, 0.46, 0.36), Color(0.36, 0.34, 0.3), Color(0.55, 0.5, 0.42)][int(m[4])] * (a * tw)
			draw_rect(Rect2(Vector2(x, y).snapped(Vector2(u, u)), Vector2(u, u)), c)

class_name IrmaoFalta
extends Node2D

# O Irmão caiu, mas o Grimório ainda não está completo: em vez de ir direto para
# o painel de vitória, uma cena curta dentro do duelo.
#   1. silêncio; os jogos do fundo param; o Irmão estranha a derrota;
#   2. ele lembra o objetivo que o Guia ensinou a todos (juntar TODAS as Leis e
#      Cartas) e chama o que o jogador já tem: as Leis e Cartas desbloqueadas chegam
#      e formam o anel em volta do tabuleiro (o mesmo da passagem para "ele")...
#      mas o anel tem BURACOS (as que faltam: molduras vazias piscando). Ele tenta
#      fechar, engasga, treme e se desfaz para fora;
#   3. o Irmão diz quanto falta e debocha da vitória pela metade.
# A conversa é sempre a mesma: cada run é única (nada de "de novo" nem "te espero
# aqui"). Clique adianta a fala.

const BEFORE: Array = [
	"Ué. Perdi? ...Perdi. Tá. Acontece.",
	"Mas pera aí. Cadê o resto?",
	"O Guia te ensinou o objetivo, né? O mesmo que ensinou pra todo mundo que veio antes de você.",
	"Juntar TODAS as Leis. TODAS as Cartas. Nenhuma pra trás. Olha só o que você trouxe:",
]
const AFTER: Array = [
	"BURACO! Viu? Não fecha. %s",
	"Com buraco não fecha. E se não fecha, ele nem olha pra cá.",
	"Igualzinho aos outros. Chegou longe... mas chegou pela metade.",
	"MUAHAHA! Ganhou de mim e não adiantou NADA!",
]

# A cena tocou nesta run: o fim de run não repete o aviso "AINDA FALTA".
static var played: bool = false

var host: Node2D
var _skip: bool = false

static func remaining_text() -> String:
	var rr: int = MetaProgress.remaining_of(true)
	var rc: int = MetaProgress.remaining_of(false)
	var parts: Array = []
	if rr > 0:
		parts.append("%d %s" % [rr, "Lei" if rr == 1 else "Leis"])
	if rc > 0:
		parts.append("%d %s" % [rc, "Carta" if rc == 1 else "Cartas"])
	if parts.is_empty():
		return ""
	return "%s %s." % ["Falta" if rr + rc == 1 else "Faltam", " e ".join(parts)]

func run(p_host: Node2D) -> void:
	host = p_host
	z_index = 60
	host.add_child(self)
	var board: Board = host.board
	var center: Vector2 = host.board_offset + Vector2(board.cols * host.cell_size / 2.0, board.rows * host.cell_size / 2.0)
	var vp: Vector2 = get_viewport_rect().size

	Music.play("", 1.2)
	if host.floating_games != null and is_instance_valid(host.floating_games):
		host.floating_games.freeze()
	var banter = host.boss_banter
	if banter != null and is_instance_valid(banter):
		banter.enabled = false   # sem reações soltas no meio da conversa
	await _wait(1.0)

	for line in BEFORE:
		await _say(banter, line)

	var gl := CanvasLayer.new()
	gl.layer = 104   # por cima do HUD; o balão do Irmão (105) continua visível
	add_child(gl)
	var ring := FaltaRing.new()
	ring.setup(center, host.cell_size, vp)
	gl.add_child(ring)
	Sfx.play("irmao_pressentimento")
	await ring.play()

	# o anel fica travado, tremendo, com os buracos piscando enquanto ele aponta...
	var rem := remaining_text()
	var after: Array = AFTER
	await _say(banter, String(after[0]) % rem)
	# ...e estoura para fora
	await ring.burst()
	for i in range(1, after.size()):
		await _say(banter, String(after[i]))
	gl.queue_free()
	queue_free()

func _input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventKey and ev.pressed and not ev.echo):
		_skip = true

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

# Fala no balão do Irmão e espera ler (clique adianta).
func _say(banter, text: String) -> void:
	if banter != null and is_instance_valid(banter):
		banter.say(text)
	_skip = false
	var t: float = float(text.length()) / BossDialogue.type_cps("irmao") + 1.6
	var el: float = 0.0
	while el < t:
		await get_tree().process_frame
		el += get_process_delta_time()
		if _skip and el > 0.35:
			break
	_skip = false


# O anel do Grimório, incompleto: as desbloqueadas chegam e giram; as que faltam
# são molduras vazias, escuras, piscando no lugar delas. Ele tenta fechar, trava
# no meio, treme e estoura para fora.
class FaltaRing extends Node2D:
	const ARRIVE: float = 1.6
	const ORBIT: float = 1.6
	const SQUEEZE: float = 1.1
	const STALL: float = 0.9
	const BURST: float = 0.9
	var items: Array = []   # {frame, icon, size, ang, r0, delay, from, have}
	var center: Vector2 = Vector2.ZERO
	var t: float = 0.0
	var _phase_sfx: int = 0
	var _ticks: int = 0
	var _total: float = ARRIVE + ORBIT + SQUEEZE + STALL + BURST

	func setup(p_center: Vector2, cell: float, vp: Vector2) -> void:
		center = p_center
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var list: Array = []
		for r in LootTables.get_all_rules():
			var fp: String = "res://assets/sprites/rules/front_%s.png" % RuleCard.get_category_slug(r.category)
			var have: bool = MetaProgress.is_rule_unlocked(r.id) or MetaProgress.STARTER_RULES.has(r.id)
			list.append([load(fp) if ResourceLoader.exists(fp) else null, null, Vector2(1.0, 1.0), have])
		for c in LootTables.get_all_action_cards():
			var slug: String = ["common", "rare", "epic", "legendary"][clampi(int(c.rarity), 0, 3)]
			var fp2: String = "res://assets/sprites/cards/faces/front_%s.png" % slug
			var ic = load(c.icon_path) if c.icon_path != "" and ResourceLoader.exists(c.icon_path) else null
			var have2: bool = MetaProgress.is_card_unlocked(c.id) or MetaProgress.STARTER_CARDS.has(c.id)
			list.append([load(fp2) if ResourceLoader.exists(fp2) else null, ic, Vector2(0.7, 1.0), have2])
		list.shuffle()
		var n: int = list.size()
		var base: float = maxf(cell * 0.9, 52.0)
		var ring: float = maxf(vp.x, vp.y) * 0.36
		for i in range(n):
			var ang: float = TAU * float(i) / float(n) + randf_range(-0.04, 0.04)
			items.append({
				"frame": list[i][0], "icon": list[i][1], "size": list[i][2] * base, "have": list[i][3],
				"ang": ang, "r0": ring * randf_range(0.82, 1.14), "delay": randf() * 0.35,
				"from": center + Vector2.from_angle(ang) * (maxf(vp.x, vp.y) * 0.9),
				"burst": randf_range(0.8, 1.4),
			})

	# Chega, gira, aperta e trava (fica assim até burst()).
	func play() -> void:
		var tw := create_tween()
		tw.tween_property(self, "t", _total - BURST, _total - BURST)
		await tw.finished

	func burst() -> void:
		var tw := create_tween()
		tw.tween_property(self, "t", _total, BURST)
		await tw.finished

	func _process(_d: float) -> void:
		# tique de carta enquanto chegam e giram; engasgo no aperto; estouro
		if t < ARRIVE + ORBIT:
			var want: int = int(t * 6.0)
			if want > _ticks:
				_ticks = want
				Sfx.play("carta_virar")
		var squeeze_end: float = ARRIVE + ORBIT + SQUEEZE
		if _phase_sfx == 0 and t >= squeeze_end:
			_phase_sfx = 1
			Sfx.play("negado")
		elif _phase_sfx == 1 and t >= squeeze_end + STALL * 0.5:
			_phase_sfx = 2
			Sfx.play("negado")
		elif _phase_sfx == 2 and t > squeeze_end + STALL + 0.02:
			_phase_sfx = 3
			Sfx.play("irmao_impacto")
		queue_redraw()

	func _draw() -> void:
		var vr := Rect2(Vector2.ZERO, get_viewport_rect().size)
		var dark: float = clampf(t / 0.8, 0.0, 1.0) * (1.0 - clampf((t - (_total - BURST)) / BURST, 0.0, 1.0) * 0.6)
		draw_rect(vr, Color(0, 0, 0.02, 0.5 * dark))
		var squeeze_start: float = ARRIVE + ORBIT
		var stall_start: float = squeeze_start + SQUEEZE
		var burst_start: float = stall_start + STALL
		var squeeze: float = clampf((t - squeeze_start) / SQUEEZE, 0.0, 1.0)
		squeeze = 1.0 - pow(1.0 - squeeze, 2.0)
		var stall: float = clampf((t - stall_start) / STALL, 0.0, 1.0)
		var burst: float = clampf((t - burst_start) / BURST, 0.0, 1.0)
		var shake: Vector2 = Vector2.ZERO
		if stall > 0.0 and burst <= 0.0:
			# engasga forte e depois fica tremendo de leve enquanto trava
			var amp: float = 3.0 + 7.0 * stall if stall < 1.0 else 3.0
			shake = Vector2(randf_range(-amp, amp), randf_range(-amp, amp)).round()
		var orbit: float = clampf((t - ARRIVE) / (ORBIT + SQUEEZE + STALL), 0.0, 1.0)
		var blink: bool = int(Time.get_ticks_msec() / 220) % 2 == 0
		for it in items:
			var have: bool = it["have"]
			var arrive: float = clampf((t / ARRIVE - float(it["delay"])) / (1.0 - float(it["delay"])), 0.0, 1.0)
			var spin: float = float(it["ang"]) + orbit * 0.9
			# aperta até 55% do raio e trava ali (não chega no ponto)
			var rad: float = float(it["r0"]) * (1.0 - 0.45 * squeeze)
			rad *= 1.0 + burst * float(it["burst"]) * 1.6
			var on_ring: Vector2 = center + Vector2.from_angle(spin) * rad + shake
			var sz: Vector2 = (it["size"] as Vector2) * (1.0 - 0.25 * squeeze)
			if have:
				var p: Vector2 = (it["from"] as Vector2).lerp(on_ring, 1.0 - pow(1.0 - arrive, 3.0))
				var a: float = clampf(arrive * 1.5, 0.0, 1.0) * (1.0 - burst)
				var rect := Rect2((p - sz / 2.0).round(), sz.round())
				if it["frame"] != null:
					draw_texture_rect(it["frame"], rect, false, Color(1, 1, 1, a))
				else:
					draw_rect(rect, Color(0.3, 0.25, 0.35, a))
				if it["icon"] != null:
					var isz: Vector2 = Vector2(sz.x, sz.x) * 0.6
					draw_texture_rect(it["icon"], Rect2((p - isz / 2.0 - Vector2(0, sz.y * 0.12)).round(), isz.round()), false, Color(1, 1, 1, a))
			else:
				# o buraco: moldura vazia no lugar dela, aparece quando o anel se forma
				var ha: float = clampf((t - ARRIVE * 0.7) / 0.5, 0.0, 1.0) * (1.0 - burst)
				if ha <= 0.0:
					continue
				var hr := Rect2((on_ring - sz / 2.0).round(), sz.round())
				draw_rect(hr, Color(0.04, 0.02, 0.06, 0.55 * ha))
				var edge := Color(0.95, 0.3, 0.3, (0.75 if blink else 0.35) * ha) if stall > 0.0 else Color(0.6, 0.55, 0.68, 0.5 * ha)
				draw_rect(hr, edge, false, 3.0)
				# "?" em pixel no meio
				var q: float = maxf(2.0, floorf(sz.x / 14.0))
				var c0: Vector2 = (on_ring - Vector2(q * 1.5, q * 2.5)).round()
				for cell in [Vector2(0, 0), Vector2(1, 0), Vector2(2, 0), Vector2(2, 1), Vector2(1, 2), Vector2(1, 4)]:
					draw_rect(Rect2(c0 + cell * q, Vector2(q, q)), Color(edge.r, edge.g, edge.b, edge.a))

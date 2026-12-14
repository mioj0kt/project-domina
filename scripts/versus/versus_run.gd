class_name VersusRun
extends CanvasLayer

# Modo MINI RUN do VERSUS. Os dois jogadores jogam, AO MESMO TEMPO, uma run curta
# contra a IA (2 ou 3 biomas, o host escolhe), cada um no seu mapa, com duelos,
# chefes, loja e eventos, dentro de um tempo limite. No fim, os dois se enfrentam
# no duelo VERSUS com as Leis e o baralho que montaram.
#
#   - Termina a run quem vence o chefe do último bioma (completou), perde um duelo
#     (caiu) ou fica sem tempo.
#   - Quem COMPLETA primeiro ganha o bônus de chegada: escolhe 1 Lei extra entre 3
#     e começa o duelo final (joga de brancas).
#   - Só aparecem Leis e Cartas que funcionam dos dois lados do duelo final
#     (LootTables pergunta rule_pool()/card_pool() enquanto o modo está ativo).
#   - A campanha não é tocada: MetaProgress.sandbox segura o disco (meta e run
#     salva) e no fim load_data() desfaz o que mudou na memória.
#
# Este nó (em /root/VersusRunHud) é o relógio no canto da tela e também quem lê
# as mensagens da rede durante a run (progresso e fim do adversário).

const HUD_NAME := "VersusRunHud"
const MAP_SCENE := "res://scenes/map_view.tscn"
const WAIT_SCENE := "res://scenes/versus_run_wait.tscn"
const MENU_SCENE := "res://scenes/main_menu.tscn"

static var active: bool = false
static var start_ms: int = 0
static var deadline_ms: int = 0
static var last_biome: String = "deserto"
# eu
static var done: bool = false
static var my_completed: bool = false
static var my_elapsed: int = 0
static var my_end_reason: String = ""
static var my_rules: Array = []
static var my_cards: Array = []
static var my_bonus: String = ""
# o adversário
static var opp_done: bool = false
static var opp_completed: bool = false
static var opp_elapsed: int = 0
static var opp_biome: String = "floresta"
static var opp_layer: int = 0
static var opp_rules: Array = []
static var opp_cards: Array = []
static var opp_bonus: String = ""
static var opp_bonus_ready: bool = false
static var opp_left: bool = false

static var _rule_pool_cache: Array[RuleCard] = []
static var _card_pool_cache: Array[ActionCard] = []

# ---------------------------------------------------------------- ciclo

static func start() -> void:
	active = true
	done = false
	my_completed = false
	my_elapsed = 0
	my_end_reason = ""
	my_rules = []
	my_cards = []
	my_bonus = ""
	opp_done = false
	opp_completed = false
	opp_elapsed = 0
	opp_biome = "floresta"
	opp_layer = 0
	opp_rules = []
	opp_cards = []
	opp_bonus = ""
	opp_bonus_ready = false
	opp_left = false
	_rule_pool_cache.clear()
	_card_pool_cache.clear()
	last_biome = RunManager.BIOME_ORDER[clampi(VersusMatch.run_biomes, 2, 3) - 1]
	MetaProgress.sandbox = true
	RunManager.start_new_run()
	RunManager.map_biome = "floresta"
	start_ms = Time.get_ticks_msec()
	deadline_ms = start_ms + VersusMatch.run_minutes * 60 * 1000
	var tree := Engine.get_main_loop() as SceneTree
	var old := tree.root.get_node_or_null(HUD_NAME)
	if old != null:
		old.queue_free()
	var hud := VersusRun.new()
	hud.name = HUD_NAME
	tree.root.add_child(hud)
	SceneTransition.go(MAP_SCENE, "fade")

# Fim da Mini Run (o duelo final já tem tudo o que precisa, ou alguém saiu):
# devolve a campanha como estava.
static func end() -> void:
	if not active:
		return
	active = false
	MetaProgress.sandbox = false
	MetaProgress.load_data()      # desfaz o que a run descartável mexeu na memória
	RunManager.start_new_run()    # a run salva da campanha continua no disco (CONTINUAR)
	var tree := Engine.get_main_loop() as SceneTree
	var hud := tree.root.get_node_or_null(HUD_NAME)
	if hud != null:
		hud.queue_free()

# Saiu no meio (menu de pausa, queda de conexão): encerra tudo e volta ao menu.
static func abort(_reason: String = "") -> void:
	var ns := NetSession.get_inst()
	end()
	VersusMatch.finish()
	if ns != null:
		await ns.leave()
	SceneTransition.go(MENU_SCENE, "fade")

# Chamado pelo duelo ao acabar (main._on_game_over_action). true = a Mini Run
# assumiu daqui (o duelo não segue o fluxo normal da campanha).
static func on_duel_over(won: bool) -> bool:
	if not active or done:
		return false
	if not won:
		finish(false, "VOCÊ CAIU")
		return true
	if RunManager.current_node_type == MapNode.NodeType.Chefe and RunManager.map_biome == last_biome:
		finish(true, "RUN COMPLETA!")
		return true
	return false

static func finish(completed: bool, reason: String) -> void:
	if done:
		return
	done = true
	my_completed = completed
	my_end_reason = reason
	my_elapsed = Time.get_ticks_msec() - start_ms
	my_rules = []
	for r in RunManager.active_rules:
		if is_rule_ok(r.id) and not my_rules.has(r.id):
			my_rules.append(r.id)
	my_cards = []
	for c in RunManager.player_deck:
		if is_card_ok(c.id):
			my_cards.append(c.id)
	var ns := NetSession.get_inst()
	ns.send({"t": "run_done", "completed": completed, "elapsed": my_elapsed, "rules": my_rules, "cards": my_cards})
	SceneTransition.go(WAIT_SCENE, "fade")

# Quem ganhou o bônus de chegada: 1 = eu, 0 = o adversário, -1 = ninguém (ainda
# não dá para saber: devolve -2). Os dois PCs chegam à mesma resposta porque
# comparam os mesmos dois tempos.
static func bonus_winner() -> int:
	if not done:
		return -2
	if my_completed and not opp_done:
		return 1          # o outro ainda está jogando: quem completar depois chega depois
	if not opp_done:
		return -2
	if my_completed and opp_completed:
		if my_elapsed == opp_elapsed:
			return 1 if NetSession.get_inst().is_host else 0
		return 1 if my_elapsed < opp_elapsed else 0
	if my_completed:
		return 1
	if opp_completed:
		return 0
	return -1

static func time_left_ms() -> int:
	return maxi(0, deadline_ms - Time.get_ticks_msec())

# ---------------------------------------------------------------- pools

static func is_rule_ok(id: String) -> bool:
	return LootTables.AI_ELIGIBLE_RULE_IDS.has(id)

static func is_card_ok(id: String) -> bool:
	return LootTables.AI_ELIGIBLE_CARD_IDS.has(id)

# Tudo que funciona dos dois lados (não depende do Grimório: os dois jogadores
# têm o mesmo acervo).
static func rule_pool() -> Array[RuleCard]:
	var out: Array[RuleCard] = []
	for r in LootTables.get_all_rules():
		if is_rule_ok(r.id) and r.category != RuleCard.Category.BOSS:
			out.append(r)
	return out

static func card_pool() -> Array[ActionCard]:
	var out: Array[ActionCard] = []
	var seen: Dictionary = {}
	for c in LootTables.get_all_action_cards():
		if is_card_ok(c.id) and not seen.has(c.id):
			seen[c.id] = true
			out.append(c)
	return out

# ---------------------------------------------------------------- rede (durante a run)

# Lê as mensagens da run. O duelo final só começa depois que a tela de espera
# esvaziou a fila, então nada daqui vaza para o lockstep do duelo.
static func poll_net() -> void:
	var ns := NetSession.get_inst()
	if ns == null:
		return
	while ns.has_message():
		var t: String = String(ns.peek_message().get("t", ""))
		if not ["rp", "run_done", "bonus"].has(t):
			break   # já é do duelo final (o outro chegou lá antes): fica na fila
		var msg: Dictionary = ns.pop_message()
		match t:
			"rp":
				opp_biome = String(msg.get("biome", opp_biome))
				opp_layer = int(msg.get("layer", 0))
			"run_done":
				opp_done = true
				opp_completed = bool(msg.get("completed", false))
				opp_elapsed = int(msg.get("elapsed", 0))
				opp_rules = (msg.get("rules", []) as Array).filter(func(x): return is_rule_ok(String(x)))
				opp_cards = (msg.get("cards", []) as Array).filter(func(x): return is_card_ok(String(x)))
			"bonus":
				opp_bonus = String(msg.get("id", ""))
				if opp_bonus != "" and not is_rule_ok(opp_bonus):
					opp_bonus = ""
				opp_bonus_ready = true

# ---------------------------------------------------------------- HUD (relógio)

var _panel: PanelContainer
var _time_label: Label
var _opp_label: Label
var _last_sent: String = ""
var _send_t: float = 0.0

func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", PixelUI.make_pixel_panel(Color(0.1, 0.07, 0.13, 0.92), VersusScreen.GOLD, 10))
	_panel.position = Vector2(18, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(v)
	_time_label = Label.new()
	_time_label.add_theme_font_size_override("font_size", 32)
	_time_label.add_theme_color_override("font_color", VersusScreen.GOLD)
	_time_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_time_label)
	_opp_label = Label.new()
	_opp_label.add_theme_font_size_override("font_size", 22)
	_opp_label.add_theme_color_override("font_color", VersusScreen.CREAM)
	_opp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_opp_label)
	var ns := NetSession.get_inst()
	if not ns.disconnected.is_connected(_on_disconnected):
		ns.disconnected.connect(_on_disconnected)

func _exit_tree() -> void:
	var ns := NetSession.get_inst()
	if ns != null and ns.disconnected.is_connected(_on_disconnected):
		ns.disconnected.disconnect(_on_disconnected)

func _on_disconnected(_reason: String) -> void:
	opp_left = true
	if not active:
		return
	if done:
		return   # a tela de espera mostra e devolve ao menu
	VersusRun.abort("O outro jogador saiu.")

static func biome_short(b: String) -> String:
	return String(RunManager.BIOME_TITLES.get(b, b.to_upper()))

func _process(delta: float) -> void:
	if not active:
		return
	if done:
		visible = false
		return
	poll_net()
	var left: int = time_left_ms()
	var sec: int = int(ceil(left / 1000.0))
	_time_label.text = "MINI RUN  %d:%02d" % [sec / 60, sec % 60]
	_time_label.add_theme_color_override("font_color", Color(0.95, 0.4, 0.42) if sec <= 60 and int(Time.get_ticks_msec() / 400) % 2 == 0 else VersusScreen.GOLD)
	var idx_me: int = RunManager.BIOME_ORDER.find(RunManager.map_biome) + 1
	var opp_txt: String = "TERMINOU" if opp_done else "%s (%d/%d)" % [biome_short(opp_biome), RunManager.BIOME_ORDER.find(opp_biome) + 1, VersusMatch.run_biomes]
	_opp_label.text = "Você: %s (%d/%d)\n%s: %s" % [biome_short(RunManager.map_biome), idx_me, VersusMatch.run_biomes, VersusMatch.opp_name, opp_txt]
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_panel.position = Vector2(18, vp.y - _panel.size.y - 18)
	# progresso para o outro (só quando muda)
	_send_t -= delta
	var layer_now: int = RunManager.current_node.id.x if RunManager.current_node != null else 0
	var sig := "%s|%d" % [RunManager.map_biome, layer_now]
	if sig != _last_sent and _send_t <= 0.0:
		_last_sent = sig
		_send_t = 1.0
		NetSession.get_inst().send({"t": "rp", "biome": RunManager.map_biome, "layer": layer_now})
	if left <= 0:
		VersusRun.finish(false, "O TEMPO ACABOU")

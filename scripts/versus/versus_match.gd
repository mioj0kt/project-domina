class_name VersusMatch
extends RefCounted

# Dados da partida VERSUS em andamento (saem do draft e entram no duelo).
# Tudo por id: cada PC monta as próprias instâncias das Leis e Cartas.

static var active: bool = false
static var my_rule_ids: Array = []
static var opp_rule_ids: Array = []
static var my_card_ids: Array = []
static var opp_card_ids: Array = []
static var host_white: bool = true      # o host joga de brancas (começa)?
static var board_size: Vector2i = Vector2i(8, 8)   # (linhas, colunas)

# Configuração da sala (o host escolhe; o cliente recebe na mensagem "cfg").
const MODE_CLASSIC := "classic"     # draft em serpente (mesa aberta)
const MODE_DOUBLE := "double"       # Draft Duplo: 2 opções, uma pra cada
const MODE_RUN := "minirun"         # Mini Run: cada um joga 2-3 biomas e se enfrentam no fim
const MODES: Array = [MODE_CLASSIC, MODE_DOUBLE, MODE_RUN]
const MODE_NAMES: Dictionary = {MODE_CLASSIC: "DRAFT ABERTO", MODE_DOUBLE: "DRAFT DUPLO", MODE_RUN: "MINI RUN"}
const MODE_DESC: Dictionary = {
	MODE_CLASSIC: "Mesa aberta de Leis e Cartas.\nCada um pega na sua vez (A B B A...).",
	MODE_DOUBLE: "Aparecem duas opções por vez:\nquem escolhe fica com uma, a outra vai pro adversário.",
	MODE_RUN: "Cada um joga uma run curta contra a IA ao mesmo tempo\ne os dois se enfrentam no fim com o que montaram.",
}
# Arenas do duelo (só o visual: tabuleiro, fundo e música do bioma).
const ARENAS: Array = ["floresta", "deserto", "mina", "cume", "caldeira", "costa", "arquivo"]
const ARENA_RANDOM := "aleatorio"
static var mode: String = MODE_CLASSIC
static var arena: String = "floresta"
static var run_biomes: int = 2
static var run_minutes: int = 20

# Perfil dos dois jogadores (mensagem "profile").
static var my_name: String = ""
static var opp_name: String = ""
static var opp_skin: int = -1
static var opp_star: int = 0
# Mini Run: quem chegou primeiro ganha a vez de começar o duelo final.
static var first_white_override: int = -1   # -1 = sorteio; 1 = eu sou brancas; 0 = eu sou pretas

# O que o duelo mexe no RunManager e precisa voltar ao sair do versus.
static var _backup: Dictionary = {}

const DUEL_SCENE := "res://scenes/main.tscn"
const MENU_SCENE := "res://scenes/main_menu.tscn"

static func i_am_white() -> bool:
	if first_white_override >= 0:
		return first_white_override == 1
	var ns := NetSession.get_inst()
	return host_white == (ns != null and ns.is_host)

# Nome que o jogador escreveu (Configurações); sem nome, "Jogador".
static func local_name() -> String:
	var n: String = String(SettingsMenu.versus_name).strip_edges() if SettingsMenu != null else ""
	return n if n != "" else "Jogador"

static func cfg_dict() -> Dictionary:
	return {"t": "cfg", "mode": mode, "arena": arena, "biomes": run_biomes, "minutes": run_minutes}

static func apply_cfg(d: Dictionary) -> void:
	mode = String(d.get("mode", MODE_CLASSIC))
	if not MODES.has(mode):
		mode = MODE_CLASSIC
	arena = String(d.get("arena", "floresta"))
	run_biomes = clampi(int(d.get("biomes", 2)), 2, 3)
	run_minutes = clampi(int(d.get("minutes", 20)), 5, 60)

static func profile_dict() -> Dictionary:
	return {"t": "profile", "name": local_name(), "skin": PieceSkin.player_idx, "star": PieceSkin.player_star}

static func apply_profile(d: Dictionary) -> void:
	opp_name = String(d.get("name", "Adversário")).strip_edges().left(18)
	if opp_name == "":
		opp_name = "Adversário"
	opp_skin = clampi(int(d.get("skin", -1)), -1, PieceSkin.SKINS.size() - 1)
	opp_star = clampi(int(d.get("star", 0)), 0, PieceSkin.STARS.size() - 1)

# Pinta as peças do adversário com a skin dele. Se for igual à minha (ou ilegível
# contra a minha), cai no par clássico.
static func apply_enemy_skin() -> void:
	if opp_skin < 0 or opp_skin == PieceSkin.player_idx:
		PieceSkin.reset_enemy()
		return
	PieceSkin.set_enemy_override(opp_skin, opp_star)

# Arena sorteada pela semente quando o host escolheu "aleatório" (igual nos dois PCs).
static func resolve_arena() -> String:
	if ARENAS.has(arena):
		return arena
	var ns := NetSession.get_inst()
	return String(ARENAS[posmod(hash([ns.match_seed if ns != null else 0, "arena"]), ARENAS.size())])

static func begin() -> void:
	active = true
	_backup = {
		"map_biome": RunManager.map_biome,
		"node_type": RunManager.current_node_type,
		"board_size": RunManager.current_board_size,
		"layout": RunManager.current_board_layout,
		"ambush": RunManager.ambush_kind,
		"storm": RunManager.current_node_storm,
		"rasurado": RunManager.current_node_rasurado,
		"pipeline": RunManager.rule_pipeline,
		"flags": [RunManager.current_node_glacier, RunManager.current_node_bridge, RunManager.current_node_scorched, RunManager.current_node_island, RunManager.current_node_lit],
	}
	# as Leis do draft entram no lugar das da run (a HUD e o duelo leem daqui)
	var pl := RulePipeline.new()
	for r in build_rules(my_rule_ids, true):
		pl.add_rule_unchecked(r)
	RunManager.rule_pipeline = pl
	RunManager.map_biome = resolve_arena()   # só o visual: DuelVersus desliga maré/engrenagens
	RunManager.current_node_type = MapNode.NodeType.Duelo
	RunManager.current_node_glacier = false
	RunManager.current_node_bridge = false
	RunManager.current_node_scorched = false
	RunManager.current_node_island = false
	RunManager.current_node_lit = false
	RunManager.current_board_size = board_size
	RunManager.current_board_layout = Board.LAYOUT_CLASSIC
	RunManager.ambush_kind = ""
	RunManager.current_node_storm = false
	RunManager.current_node_rasurado = false

static func finish() -> void:
	if not active:
		return
	active = false
	if not _backup.is_empty():
		RunManager.map_biome = _backup["map_biome"]
		RunManager.current_node_type = _backup["node_type"]
		RunManager.current_board_size = _backup["board_size"]
		RunManager.current_board_layout = _backup["layout"]
		RunManager.ambush_kind = _backup["ambush"]
		RunManager.current_node_storm = _backup["storm"]
		RunManager.current_node_rasurado = _backup["rasurado"]
		RunManager.rule_pipeline = _backup["pipeline"]
		var fl: Array = _backup["flags"]
		RunManager.current_node_glacier = fl[0]
		RunManager.current_node_bridge = fl[1]
		RunManager.current_node_scorched = fl[2]
		RunManager.current_node_island = fl[3]
		RunManager.current_node_lit = fl[4]
	_backup = {}
	first_white_override = -1

# ---------------------------------------------------------------- pools

# Leis que funcionam dos dois lados (as que a IA já sabe usar).
static func law_pool_ids() -> Array:
	var out: Array = []
	for r in LootTables.get_all_rules():
		if LootTables.AI_ELIGIBLE_RULE_IDS.has(r.id) and r.category != RuleCard.Category.BOSS:
			out.append(r.id)
	out.sort()
	return out

# Cartas que funcionam dos dois lados, sem as de bioma (o versus é neutro).
static func card_pool_ids() -> Array:
	var out: Array = []
	for c in LootTables.get_all_action_cards():
		if LootTables.AI_ELIGIBLE_CARD_IDS.has(c.id) and not LootTables.CARD_BIOME.has(c.id) and not out.has(c.id):
			out.append(c.id)
	out.sort()
	return out

static func make_rule(id: String, mine: bool) -> RuleCard:
	for r in LootTables.get_all_rules():
		if r.id == id:
			r.scope = RuleCard.Scope.PLAYER_ONLY if mine else RuleCard.Scope.AI_ONLY
			return r
	return null

static func make_card(id: String) -> ActionCard:
	for c in LootTables.get_all_action_cards():
		if c.id == id:
			return c
	return null

static func build_rules(ids: Array, mine: bool) -> Array[RuleCard]:
	var out: Array[RuleCard] = []
	for id in ids:
		var r := make_rule(String(id), mine)
		if r != null:
			out.append(r)
	return out

static func build_deck(ids: Array) -> Array[ActionCard]:
	var out: Array[ActionCard] = []
	for id in ids:
		var c := make_card(String(id))
		if c != null:
			out.append(c)
	return out

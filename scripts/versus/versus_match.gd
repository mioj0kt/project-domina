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

# O que o duelo mexe no RunManager e precisa voltar ao sair do versus.
static var _backup: Dictionary = {}

const DUEL_SCENE := "res://scenes/main.tscn"
const MENU_SCENE := "res://scenes/main_menu.tscn"

static func i_am_white() -> bool:
	var ns := NetSession.get_inst()
	return host_white == (ns != null and ns.is_host)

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
	}
	# as Leis do draft entram no lugar das da run (a HUD e o duelo leem daqui)
	var pl := RulePipeline.new()
	for r in build_rules(my_rule_ids, true):
		pl.add_rule_unchecked(r)
	RunManager.rule_pipeline = pl
	RunManager.map_biome = "floresta"
	RunManager.current_node_type = MapNode.NodeType.Duelo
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
	_backup = {}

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

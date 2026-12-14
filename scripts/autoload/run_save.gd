class_name RunSave
extends RefCounted

# Salvamento automático da run.
#
# Quando salva:
#   - toda vez que o MAPA abre (entre um nodo e outro)        -> in_node = false
#   - quando a peça ENTRA num nodo (duelo, loja, evento...)    -> in_node = true
# Quando apaga:
#   - quando a run acaba (MetaProgress.settle_run: derrota, vitória final, abandono)
#
# Ao continuar: com in_node = true o jogo volta direto para dentro daquele nodo (o duelo
# recomeça do zero; não dá para pular o nodo nem escolher outro caminho). Senão, volta
# para o mapa.
#
# Nada é salvo durante o tutorial. O formato é um Dictionary em user://run_save.dat
# (FileAccess.store_var); nodos do mapa viram ids (Vector2i).

const PATH := "user://run_save.dat"
const VERSION := 1

static func exists() -> bool:
	return FileAccess.file_exists(PATH)

static func clear() -> void:
	if _sandbox():
		return   # Mini Run do VERSUS: a run salva da campanha fica intacta
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))

static func _sandbox() -> bool:
	var mp = Engine.get_main_loop().root.get_node_or_null("MetaProgress") if Engine.get_main_loop() != null else null
	return mp != null and mp.sandbox

static func _tutorial() -> bool:
	var tm = Engine.get_main_loop().root.get_node_or_null("TutorialManager") if Engine.get_main_loop() != null else null
	return tm != null and tm.is_active

# ---------------------------------------------------------------------------
# Salvar
# ---------------------------------------------------------------------------
static func save(in_node: bool) -> void:
	if _tutorial() or _sandbox():
		return
	var rm = RunManager
	if rm.map_data.is_empty():
		return
	var d: Dictionary = {
		"version": VERSION,
		"in_node": in_node,
		"gold": rm._gold,
		"shop_purchases": rm.shop_purchases,
		"map_biome": rm.map_biome,
		"biome_intro_pending": rm.biome_intro_pending,
		"biome_crossing_pending": rm.biome_crossing_pending,
		"board_size": rm.current_board_size,
		"board_layout": rm.current_board_layout,
		"node_type": rm.current_node_type,
		"node_flags": {
			"storm": rm.current_node_storm, "glacier": rm.current_node_glacier, "bridge": rm.current_node_bridge,
			"scorched": rm.current_node_scorched, "island": rm.current_node_island, "lit": rm.current_node_lit,
			"rasurado": rm.current_node_rasurado, "challenge": rm.current_node_challenge,
		},
		"costa_lit_node": rm.costa_lit_node,
		"boss_laws": {
			"forest": rm.forest_boss_law_id, "desert": rm.desert_boss_law_id, "mine": rm.mine_boss_law_id,
			"cume": rm.cume_boss_law_id, "caldeira": rm.caldeira_boss_law_id, "costa": rm.costa_boss_law_id,
			"arquivo": rm.arquivo_boss_law_id,
		},
		"seen_event_ids": rm.seen_event_ids.duplicate(),
		"acervo_rules": Array(rm.acervo_rules),
		"acervo_cards": Array(rm.acervo_cards),
		"ambush_kind": rm.ambush_kind,
		"ambush_bonus_gold": rm.ambush_bonus_gold,
		"rules": rm.active_rules.map(func(r): return r.id),
		"deck": rm.player_deck.map(func(c): return c.id),
		"visited_connections": Array(rm.visited_connections),
		"current_node": rm.current_node.id if rm.current_node != null else Vector2i(-999, -999),
		"map": _map_to_data(rm.map_data),
		"caldeira_plan": _strip_nodes(rm.caldeira_plan),
		"arquivo_plan": _strip_nodes(rm.arquivo_plan),
		"meta_run": {
			"duels": MetaProgress.run_duels_won, "strong": MetaProgress.run_strong_won,
			"boss": MetaProgress.run_boss_won, "disc_coroas": MetaProgress.run_discovery_coroas,
			"discoveries": MetaProgress.run_discoveries.duplicate(true),
		},
	}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("RunSave: não deu para gravar %s" % PATH)
		return
	f.store_var(d)
	f.close()

const NODE_FIELDS := ["covered", "revealed", "cave_id", "cave_order", "cave_edge", "storm", "storm_id",
	"glacier", "glacier_id", "bridge", "scorched", "tide", "island", "sunk", "board_layout", "rewritten", "rasurado", "challenge"]

static func _map_to_data(layers: Array) -> Array:
	var out: Array = []
	for layer in layers:
		var lo: Array = []
		for n in layer:
			var nd: Dictionary = {
				"id": n.id, "type": int(n.type), "pos": n.position, "size": n.board_size,
				"children": n.children.map(func(c): return c.id),
			}
			for k in NODE_FIELDS:
				nd[k] = n.get(k)
			lo.append(nd)
		out.append(lo)
	return out

# Troca MapNode por {"__node": id} em qualquer profundidade (plano da Caldeira).
static func _strip_nodes(v):
	if v is MapNode:
		return {"__node": v.id}
	if v is Dictionary:
		var o: Dictionary = {}
		for k in v.keys():
			o[k] = _strip_nodes(v[k])
		return o
	if v is Array:
		var a: Array = []
		for e in v:
			a.append(_strip_nodes(e))
		return a
	return v

static func _relink_nodes(v, by_id: Dictionary):
	if v is Dictionary:
		if v.size() == 1 and v.has("__node"):
			return by_id.get(v["__node"])
		var o: Dictionary = {}
		for k in v.keys():
			o[k] = _relink_nodes(v[k], by_id)
		return o
	if v is Array:
		var a: Array = []
		for e in v:
			a.append(_relink_nodes(e, by_id))
		return a
	return v

# ---------------------------------------------------------------------------
# Carregar
# ---------------------------------------------------------------------------
static func read() -> Dictionary:
	if not exists():
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var d = f.get_var()
	f.close()
	if not (d is Dictionary) or int(d.get("version", 0)) != VERSION:
		return {}
	return d

# Põe a run salva no RunManager. Devolve a cena para abrir ("" = falhou).
static func load_into_run() -> String:
	var d: Dictionary = read()
	if d.is_empty():
		return ""
	var rm = RunManager
	rm.start_new_run()   # zera tudo e depois sobrescreve com o salvo
	rm._gold = int(d["gold"])
	rm.shop_purchases = int(d["shop_purchases"])
	rm.map_biome = String(d["map_biome"])
	rm.biome_intro_pending = bool(d["biome_intro_pending"])
	rm.biome_crossing_pending = bool(d["biome_crossing_pending"])
	rm.current_board_size = d["board_size"]
	rm.current_board_layout = String(d["board_layout"])
	rm.current_node_type = int(d["node_type"])
	var nf: Dictionary = d["node_flags"]
	rm.current_node_storm = bool(nf["storm"])
	rm.current_node_glacier = bool(nf["glacier"])
	rm.current_node_bridge = bool(nf["bridge"])
	rm.current_node_scorched = bool(nf["scorched"])
	rm.current_node_island = bool(nf["island"])
	rm.current_node_lit = bool(nf["lit"])
	rm.current_node_rasurado = bool(nf.get("rasurado", false))
	rm.current_node_challenge = String(nf.get("challenge", ""))
	rm.costa_lit_node = d["costa_lit_node"]
	var bl: Dictionary = d["boss_laws"]
	rm.forest_boss_law_id = bl["forest"]
	rm.desert_boss_law_id = bl["desert"]
	rm.mine_boss_law_id = bl["mine"]
	rm.cume_boss_law_id = bl["cume"]
	rm.caldeira_boss_law_id = bl["caldeira"]
	rm.costa_boss_law_id = bl["costa"]
	rm.arquivo_boss_law_id = bl["arquivo"]
	rm.seen_event_ids = Array(d["seen_event_ids"])
	rm.acervo_rules.assign(d["acervo_rules"])
	rm.acervo_cards.assign(d["acervo_cards"])
	rm.ambush_kind = String(d["ambush_kind"])
	rm.ambush_bonus_gold = int(d["ambush_bonus_gold"])
	# Leis e cartas: instâncias novas pelo id, na mesma ordem
	var LT = load("res://scripts/data/loot_tables.gd")
	var all_rules: Dictionary = {}
	for r in LT.get_all_rules():
		all_rules[r.id] = r
	rm.rule_pipeline.clear_rules()
	for rid in d["rules"]:
		if all_rules.has(rid):
			rm.rule_pipeline.add_rule_unchecked(all_rules[rid])
	var card_by_id: Dictionary = {}
	for c in LT.get_all_action_cards():
		card_by_id[c.id] = c
	rm.player_deck.clear()
	for cid in d["deck"]:
		if card_by_id.has(cid):
			rm.player_deck.append((card_by_id[cid].get_script() as Script).new())   # instância própria (cartas repetidas)
	# mapa
	var by_id: Dictionary = {}
	var layers: Array[Array] = []
	for lo in d["map"]:
		var layer: Array = []
		for nd in lo:
			var n := MapNode.new()
			n.id = nd["id"]
			n.type = int(nd["type"]) as MapNode.NodeType
			n.position = nd["pos"]
			n.board_size = nd["size"]
			for k in NODE_FIELDS:
				if nd.has(k):
					n.set(k, nd[k])
			by_id[n.id] = n
			layer.append(n)
		layers.append(layer)
	for lo in d["map"]:
		for nd in lo:
			var n: MapNode = by_id[nd["id"]]
			for cid in nd["children"]:
				var ch: MapNode = by_id.get(cid)
				if ch != null:
					n.children.append(ch)
					ch.parents.append(n)
	rm.map_data = layers
	rm.current_node = by_id.get(d["current_node"])
	rm.visited_connections.assign(d["visited_connections"])
	rm.caldeira_plan = _relink_nodes(d["caldeira_plan"], by_id)
	rm.arquivo_plan = _relink_nodes(d.get("arquivo_plan", {}), by_id)
	var mr: Dictionary = d["meta_run"]
	MetaProgress.run_duels_won = int(mr["duels"])
	MetaProgress.run_strong_won = int(mr["strong"])
	MetaProgress.run_boss_won = bool(mr["boss"])
	MetaProgress.run_discovery_coroas = int(mr["disc_coroas"])
	MetaProgress.run_discoveries = Array(mr["discoveries"])
	rm.run_intro_pending = not bool(d["in_node"])   # de volta ao mapa: a peça se refaz do preto
	rm.rules_updated.emit()
	if bool(d["in_node"]):
		return scene_for_node_type(rm.current_node_type)
	return "res://scenes/map_view.tscn"

static func scene_for_node_type(t: int) -> String:
	match t:
		MapNode.NodeType.Duelo, MapNode.NodeType.DueloForte, MapNode.NodeType.Chefe:
			return "res://scenes/main.tscn"
		MapNode.NodeType.Loja:
			return "res://scenes/shop_view.tscn"
		MapNode.NodeType.Aposta:
			return "res://scenes/bet_view.tscn"
		MapNode.NodeType.Evento:
			return "res://scenes/event_view.tscn"
		MapNode.NodeType.Altar:
			return "res://scenes/altar_view.tscn"
		MapNode.NodeType.Arcano:
			return "res://scenes/arcano_view.tscn"
	return "res://scenes/map_view.tscn"

# Resumo para o botão CONTINUAR: bioma e ouro.
static func summary() -> String:
	var d: Dictionary = read()
	if d.is_empty():
		return ""
	var title: String = String(RunManager.BIOME_TITLES.get(String(d["map_biome"]), ""))
	return "%s  ·  %d ouro" % [title, int(d["gold"])]

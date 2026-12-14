class_name PieceUnlocks
extends RefCounted

## Desbloqueio das personalizações de peça conforme o jogador avança:
## cores da peça, estrelas da Dama e rostos da peça do mapa. Tudo é calculado a
## partir do progresso permanente (MetaProgress), então nada precisa ser salvo à
## parte e quem já avançou antes desta versão já recebe o que conquistou.

const BIOME_NAMES := {"floresta": "Floresta", "deserto": "Deserto", "mina": "Mina", "cume": "Cume", "caldeira": "Caldeira", "costa": "Costa", "arquivo": "Arquivo", "irmao": "Lado de Baixo"}

# Cor da peça (índice de PieceSkin.SKINS) -> condição.
const COLOR_REQ: Array = [
	{},                                         # BRANCA
	{},                                         # PRETA
	{"tutorial": true},                         # VERMELHA
	{"boss": "deserto"},                        # LARANJA
	{"visit": "deserto"},                       # AMARELA
	{"boss": "floresta"},                       # VERDE
	{"boss": "mina"},                           # CIANO
	{"visit": "cume"},                          # AZUL
	{"visit": "mina"},                          # ROXA
	{"boss": "caldeira"},                       # ROSA
	{"visit": "caldeira"},                      # MARROM
	{"boss": "cume"},                           # CINZA
	{"ele": true},                              # ??? (a de "ele"; escondida até zerar)
]
# Estrela da Dama (índice de PieceSkin.STARS) -> condição.
const STAR_REQ: Array = [
	{},                                         # DOURADA
	{"bosses": 1},                              # VERMELHA
	{"tutorial": true},                         # PRATA
	{"bosses": 2},                              # AZUL
	{"grimorio": 10},                           # VERDE
	{"bosses": 3},                              # ROXA
	{"bosses": 4},                              # ROSA
	{"bosses": 5},                              # PRETA
]

static func _met(req: Dictionary) -> bool:
	if req.is_empty():
		return true
	if req.has("ele") and not MetaProgress.ele_defeated:
		return false
	if req.has("tutorial") and not MetaProgress.tutorial_done:
		return false
	if req.has("visit") and not MetaProgress.visited_biomes.has(String(req["visit"])):
		return false
	if req.has("boss") and not MetaProgress.defeated_bosses.has(String(req["boss"])):
		return false
	if req.has("bosses") and MetaProgress.defeated_bosses.size() < int(req["bosses"]):
		return false
	if req.has("grimorio") and MetaProgress.unlocked_rules.size() + MetaProgress.unlocked_cards.size() < int(req["grimorio"]):
		return false
	if req.has("event") and not MetaProgress.has_seen_event(String(req["event"])):
		return false
	return true

static func _text(req: Dictionary) -> String:
	if req.has("ele"):
		return "Zere o jogo"
	if req.has("tutorial"):
		return "Conclua o tutorial"
	if req.has("visit"):
		return "Chegue ao bioma %s" % BIOME_NAMES.get(String(req["visit"]), String(req["visit"]))
	if req.has("boss"):
		return "Derrote o chefe do bioma %s" % BIOME_NAMES.get(String(req["boss"]), String(req["boss"]))
	if req.has("bosses"):
		var n: int = int(req["bosses"])
		return "Derrote 1 chefe" if n == 1 else "Derrote %d chefes diferentes" % n
	if req.has("grimorio"):
		return "Desbloqueie %d itens no Grimório" % int(req["grimorio"])
	if req.has("event"):
		return "Encontre este personagem num evento (%s)" % _event_title(String(req.get("event", "")))
	return ""

# Itens de "ele": nem aparecem (nem trancados) antes de zerar, para não estragar a surpresa.
static func color_hidden(i: int) -> bool:
	return i >= 0 and i < COLOR_REQ.size() and COLOR_REQ[i].has("ele") and not MetaProgress.ele_defeated

static func color_unlocked(i: int) -> bool:
	return i < 0 or i >= COLOR_REQ.size() or _met(COLOR_REQ[i])

static func color_hint(i: int) -> String:
	return _text(COLOR_REQ[i]) if i >= 0 and i < COLOR_REQ.size() else ""

static func star_unlocked(i: int) -> bool:
	return i < 0 or i >= STAR_REQ.size() or _met(STAR_REQ[i])

static func star_hint(i: int) -> String:
	return _text(STAR_REQ[i]) if i >= 0 and i < STAR_REQ.size() else ""

# ---------------------------------------------------------------------
# Rostos da peça do mapa
# ---------------------------------------------------------------------
const RETRATOS := "res://assets/sprites/retratos/"
const CENA := "res://assets/sprites/events/cena/"
# Personagens cujo sprite da cena vem com cenário junto: a aparência usa só a peça.
# (o id continua o do sprite da cena, para não perder o que já foi desbloqueado)
const FACE_ART := {"salvavidas_cadeira": "salvavidas_peca"}
const BOSS_ORDER: Array = ["floresta", "deserto", "mina", "cume", "caldeira", "costa", "arquivo"]

static var _faces: Array = []

## Todos os rostos: o guia, os personagens dos eventos e os chefes, cada um com
## {id, name, path, frame (largura do quadro, 0 = imagem inteira), req}.
static func faces() -> Array:
	var base: Array = _base_faces()
	if not MetaProgress.ele_defeated:
		return base   # "ele" nem aparece antes de zerar
	return base + [ELE_FACE]

# "Ele" como peça do mapa: o rosto dele (disco escuro, rachado, cheio de olhos).
const ELE_FACE := {"id": "boss:ele", "name": "???", "path": RETRATOS + "boss_ele_talk.png", "frame": 32, "req": {"ele": true}}

static func _base_faces() -> Array:
	if not _faces.is_empty():
		return _faces
	_faces.append({"id": "guide", "name": "O GUIA", "path": RETRATOS + "guide_talk.png", "frame": 32, "req": {"tutorial": true}})
	var seen_sprites: Dictionary = {}
	for eid in EventStage.SCRIPTS.keys():
		var sc: Dictionary = EventStage.SCRIPTS[eid]
		var actors: Dictionary = sc.get("actors", {})
		for key in ["npc", "npc2"]:
			if not actors.has(key):
				continue
			var spr: String = String(actors[key][0])
			if seen_sprites.has(spr) or not ResourceLoader.exists(CENA + spr + ".png"):
				continue
			seen_sprites[spr] = true
			var face_path: String = CENA + String(FACE_ART.get(spr, spr)) + ".png"
			_faces.append({"id": "npc:" + spr, "name": _speaker_name(sc, key), "path": face_path, "frame": 0,
				"req": {"event": eid}})
	for b in BOSS_ORDER:
		var p: String = RETRATOS + "boss_%s_talk.png" % b
		if ResourceLoader.exists(p):
			_faces.append({"id": "boss:" + b, "name": BossDialogue.boss_name(b), "path": p, "frame": 32, "req": {"boss": b}})
	# o Irmão: o mesmo rosto do tutorial, liberado ao derrotá-lo no Lado de Baixo
	_faces.append({"id": "boss:irmao", "name": BossDialogue.boss_name("irmao"), "path": RETRATOS + "evil_talk.png", "frame": 32, "req": {"boss": "irmao"}})
	return _faces

# Nome do evento só quando a dica pede (montar todos os eventos para pegar os títulos
# custava ~0,3 s e travava a tela MINHA PEÇA na primeira abertura).
static var _titles: Dictionary = {}
static func _event_title(eid: String) -> String:
	if _titles.is_empty():
		_titles = _event_titles()
	return String(_titles.get(eid, eid))

static func _event_titles() -> Dictionary:
	var out: Dictionary = {}
	var ev = load("res://scripts/map/nodes/event_view.gd").new()
	for e in ev._build_events():
		out[String(e["id"])] = String(e["title"]).capitalize()
	ev.free()
	return out

# Nome do personagem pelo falante das falas de abertura (ex.: "A BRUXA").
static func _speaker_name(sc: Dictionary, actor_key: String) -> String:
	for l in sc.get("lines", []):
		var who: String = String(l[0])
		if who == "" or not EventStage.SPEAKERS.has(who):
			continue
		var sp: Array = EventStage.SPEAKERS[who]
		var sid: String = String(sp[3]) if sp.size() > 3 else "npc"
		if sid == actor_key:
			return String(sp[0])
	return "PERSONAGEM"

static func face(id: String) -> Dictionary:
	for f in faces():
		if String(f["id"]) == id:
			return f
	return {}

static func face_unlocked(id: String) -> bool:
	var f: Dictionary = face(id)
	return not f.is_empty() and _met(f["req"])

static func face_hint(id: String) -> String:
	var f: Dictionary = face(id)
	return _text(f["req"]) if not f.is_empty() else ""

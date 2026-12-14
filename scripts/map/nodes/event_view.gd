class_name EventView
extends Control

# Nó "?" do mapa: um encontro com 2-3 escolhas e consequências (ouro, cartas,
# Leis). Segue o mesmo padrão visual/estrutural da MESA DE APOSTAS (BetView):
# HUD lateral, fundo de bioma, inventário e tooltips. Alguns desfechos terminam em EMBOSCADA (duelo 6x6). Cada evento sai de
# _build_events() (dados) e é resolvido em _resolve() (efeitos); nenhum evento
# se repete numa mesma run (RunManager.seen_event_ids).

const MAP_SCENE_PATH: String = "res://scenes/map_view.tscn"
const PREVIEW_SCALE: float = 0.95
# Tela de transformação (forja, trocas, Lei reescrita): cartas bem maiores.
const TRANSFORM_CARD_SCALE: float = 2.0
const TRANSFORM_LAW_SCALE: float = 1.2

# --- Balanceamento (um evento rende algo na faixa de um duelo comum: ~7-14 ouro) ---
# Cofre: sucesso / agulha (perde ouro) / o resto é EMBOSCADA.
const CHEST_WIN_CHANCE: float = 0.5
const CHEST_NEEDLE_CHANCE: float = 0.25
const CHEST_AMBUSH_BONUS: int = 14
const CHEST_WIN_GOLD: int = 28
const CHEST_LOSS_GOLD: int = 8
const MERCHANT_BUY_COST: int = 12
const MERCHANT_SELL_GOLD: int = 20
const ALTAR_PRAYER_GOLD: int = 15
# Altares de Lei do Cume, da Costa e do Arquivo (cópias do Altar das Leis da mata)
const ICE_ALTAR_GOLD: int = 15
const TIDE_ALTAR_GOLD: int = 15
const ARCHIVE_ALTAR_GOLD: int = 15
const FORGE_COST: int = 6
const FORGE_HELP_GOLD: int = 10
# Tomo: carta épica / perde ouro / o resto é EMBOSCADA (guardiões).
const TOME_CHANCE: float = 0.6
const TOME_AMBUSH_BONUS: int = 17
const TRAVELER_HELP_COST: int = 5
# Viajante: roubo certo / perde ouro / o resto é EMBOSCADA (era isca).
const TRAVELER_ROB_CHANCE: float = 0.45
const TRAVELER_ROB_LOSS_CHANCE: float = 0.25
const TRAVELER_AMBUSH_BONUS: int = 14
# Acampamento: vasculhar dá carta, senão EMBOSCADA; montar a emboscada é duelo garantido.
const CAMP_SEARCH_CHANCE: float = 0.6
const CAMP_SEARCH_AMBUSH_BONUS: int = 11
const CAMP_SETUP_BONUS: int = 20
const TRAVELER_ROB_GOLD: int = 30
const TRAVELER_ROB_LOSS: int = 10
const MIN_DECK_FOR_SACRIFICE: int = 3
# Fonte Encantada
const FOUNTAIN_DRINK_CARD_CHANCE: float = 0.45
const FOUNTAIN_THIRST_LOSS: int = 10
const FOUNTAIN_WISH_COST: int = 5
const FOUNTAIN_WISH_CHANCE: float = 0.5
const FOUNTAIN_WISH_GOLD: int = 20
# Círculo de Cogumelos
const MUSHROOM_WIN_CHANCE: float = 0.55
const MUSHROOM_WIN_GOLD: int = 25
const MUSHROOM_LOSS_GOLD: int = 15
# Caçador Solitário
const HUNTER_SWAP_COST: int = 0
const HUNTER_DUEL_BONUS: int = 20
# Bruxa da Clareira
const WITCH_CARD_CHANCE: float = 0.45
const WITCH_LOSS_CHANCE: float = 0.30
const WITCH_GOLD: int = 20
const WITCH_HERBS_COST: int = 10
# Monge Ermitão
const MONK_SWAP_COST: int = 0
const MONK_ALMS_GOLD: int = 15

# ---- Deserto das Torres ----
const MIRAGE_OASIS_CHANCE: float = 0.35
const MIRAGE_THIRST_CHANCE: float = 0.40
const MIRAGE_THIRST_LOSS: int = 10
const MIRAGE_RUIN_GOLD: int = 20
const MIRAGE_DIG_GOLD: int = 10

const SARC_CARD_CHANCE: float = 0.40
const SARC_CURSE_CHANCE: float = 0.25
const SARC_CURSE_GOLD: int = 15
const SARC_AMBUSH_BONUS: int = 20

const CARAVAN_BREAD_COST: int = 6
const CARAVAN_RARE_COST: int = 16

const SPHINX_LAW_CHANCE: float = 0.30
const SPHINX_WRONG_LOSS: int = 6
const SPHINX_SHADOW_CARD_CHANCE: float = 0.50
const SPHINX_AMBUSH_BONUS: int = 17
const SPHINX_SILENCE_GOLD: int = 8

const STORM_WIN_CHANCE: float = 0.45
const STORM_LOSS_CHANCE: float = 0.30
const STORM_WIN_GOLD: int = 25
const STORM_LOSS_GOLD: int = 10
const STORM_AMBUSH_BONUS: int = 14
const STORM_SHELTER_GOLD: int = 10

const NOMAD_SWAP_COST: int = 0
const NOMAD_DUEL_BONUS: int = 20

# Mercador de Relíquias / Obelisco / Forja das Dunas / Escriba / Oásis / Salteadores
const RELIC_BUY_COST: int = 12
const RELIC_SELL_GOLD: int = 20
const OBELISK_PRAYER_GOLD: int = 12
const SCRIBE_ALMS_GOLD: int = 15
const OASIS_DRINK_CARD_CHANCE: float = 0.45
const OASIS_FEVER_LOSS: int = 10
const OASIS_WISH_COST: int = 5
const OASIS_WISH_CHANCE: float = 0.5
const OASIS_WISH_GOLD: int = 20
const BANDITS_SEARCH_CHANCE: float = 0.6
const BANDITS_SEARCH_AMBUSH_BONUS: int = 11
const BANDITS_SETUP_BONUS: int = 20

# ---- Mina dos Cristais ----
const VEIN_WIN_CHANCE: float = 0.45
const VEIN_LOSS_CHANCE: float = 0.30
const VEIN_WIN_GOLD: int = 40
const VEIN_LOSS_GOLD: int = 20
const VEIN_AMBUSH_BONUS: int = 14
const VEIN_CHIP_GOLD: int = 10

const SHARD_CARD_CHANCE: float = 0.60
const SHARD_AMBUSH_BONUS: int = 17
const SHARD_COVER_GOLD: int = 15

const MINER_SWAP_COST: int = 0
const MINER_LISTEN_GOLD: int = 15

const CART_WIN_CHANCE: float = 0.45
const CART_LOSS_CHANCE: float = 0.30
const CART_WIN_GOLD: int = 50
const CART_LOSS_GOLD: int = 20
const CART_AMBUSH_BONUS: int = 14
const CART_SIFT_GOLD: int = 14

const ECHO_LAW_CHANCE: float = 0.30
const ECHO_WRONG_LOSS: int = 15
const ECHO_WHISPER_CARD_CHANCE: float = 0.50
const ECHO_AMBUSH_BONUS: int = 17
const ECHO_SILENCE_GOLD: int = 8

const PROSPECT_SEARCH_CHANCE: float = 0.6
const PROSPECT_SEARCH_AMBUSH_BONUS: int = 20
const PROSPECT_SETUP_BONUS: int = 20

const MIRROR_ALTAR_GOLD: int = 20
# --- Mina (eventos novos) ---
const MAPWALL_PAINT_COST: int = 10
const CANTEEN_SOUP_GOLD: int = 10
const NOTICE_OBEY_GOLD: int = 10
const NOTICE_MIX_CARD_CHANCE: float = 0.5
const NOTICE_MIX_AMBUSH_BONUS: int = 14
const NOTICE_TEAR_GOLD: int = 20
const MAPWALL_TEAR_GOLD: int = 40
const NOTICE_TEAR_AMBUSH_BONUS: int = 8
const BATS_CHIP_GOLD: int = 12
const BATS_LIGHT_CARD_CHANCE: float = 0.5
const BATS_AMBUSH_BONUS: int = 14
const LIFT_EPIC_CHANCE: float = 0.30
const LIFT_LOSS_CHANCE: float = 0.35
const LIFT_LOSS_GOLD: int = 10
const LIFT_AMBUSH_BONUS: int = 20
const LIFT_BELL_GOLD: int = 12
# --- Cume Congelado ---
const EXPED_LAMP_GOLD: int = 20
const EXPED_PACK_CHANCE: float = 0.55
const EXPED_PACK_GOLD: int = 15
const EXPED_AMBUSH_BONUS: int = 14
const FROZEN_TOUCH_GOLD: int = 20
const FROZEN_AMBUSH_BONUS: int = 30
const ROPE_AMBUSH_BONUS: int = 30
const SPRING_SOAK_CHANCE: float = 0.55
const SPRING_SOAK_LOSS: int = 15
const SPRING_WISH_COST: int = 5
const SPRING_WISH_CHANCE: float = 0.5
const SPRING_WISH_GOLD: int = 30
const PRINTS_FOLLOW_CHANCE: float = 0.5
const PRINTS_AMBUSH_BONUS: int = 17
const PRINTS_MEASURE_GOLD: int = 10
const HERMIT_HELP_GOLD: int = 15
const CABLE_WIN_CHANCE: float = 0.45
const CABLE_LOSS_CHANCE: float = 0.30
const CABLE_WIN_GOLD: int = 30
const CABLE_LOSS_GOLD: int = 15
const CABLE_AMBUSH_BONUS: int = 14
const CABLE_LOOT_GOLD: int = 25
const BELL_LAW_CHANCE: float = 0.4
const BELL_AMBUSH_BONUS: int = 17
const BELL_TAP_GOLD: int = 20
const FISH_CARD_CHANCE: float = 0.5
const FISH_GOLD: int = 20
const FISH_AMBUSH_BONUS: int = 14
const FISH_BUCKET_GOLD: int = 15
# --- Caldeira ---
const FORGE2_HELP_GOLD: int = 25
const APPRENTICE_BUY_COST: int = 6
const APPRENTICE_HELP_GOLD: int = 15
const APPRENTICE_AMBUSH_BONUS: int = 30
const STONES_WIN_CHANCE: float = 0.45
const STONES_LOSS_CHANCE: float = 0.30
const STONES_WIN_GOLD: int = 50
const STONES_LOSS_GOLD: int = 20
const STONES_AMBUSH_BONUS: int = 14
const STONES_AROUND_GOLD: int = 8
const NEST_EGG_CHANCE: float = 0.5
const NEST_AMBUSH_BONUS: int = 17
const NEST_COAL_GOLD: int = 12
const MOLD_FILL_COST: int = 15
const MOLD_TOUCH_COST: int = 0
const GEYSER_GRAB_CHANCE: float = 0.55
const GEYSER_GRAB_GOLD: int = 22
const GEYSER_GRAB_LOSS: int = 8
const GEYSER_PLUG_LAW_CHANCE: float = 0.4
const GEYSER_AMBUSH_BONUS: int = 17
const STATUE_POLISH_GOLD: int = 25
const STATUE_AMBUSH_BONUS: int = 50
const SMELT_GOLD: int = 22
const SMELT_STIR_GOLD: int = 10
const ASH_SWEEP_GOLD: int = 20
# ---- Costa do Farol
const BOTTLE_THROW_GOLD: int = 18
const BOAT_GRATEFUL_CHANCE: float = 0.7
const BOAT_AMBUSH_BONUS: int = 20
const BOAT_NET_GOLD: int = 15
const WRECK_WIN_CHANCE: float = 0.5
const WRECK_LOSS_CHANCE: float = 0.3
const WRECK_WIN_GOLD: int = 55
const WRECK_LOSS_GOLD: int = 18
const WRECK_AMBUSH_BONUS: int = 15
const WRECK_WAIT_GOLD: int = 15
# ---- Arquivo das Horas
const CLOCK_WIND_LAW_CHANCE: float = 0.45
const CLOCK_AMBUSH_BONUS: int = 18
const CLOCK_SET_GOLD: int = 20
const LIBRARIAN_BORROW_COST: int = 15
# ---- construções da Costa e do Arquivo
const LIGHT_LAW_CHANCE: float = 0.55
const LIGHT_AMBUSH_BONUS: int = 18
const LIGHT_OIL_GOLD: int = 18
const TOWER_ADJUST_COST: int = 12
const TOWER_TAKE_CHANCE: float = 0.5
const TOWER_AMBUSH_BONUS: int = 16
const TOWER_STOP_GOLD: int = 16
const STUDY_QUILL_CHANCE: float = 0.5
const STUDY_AMBUSH_BONUS: int = 18
# ---- eventos novos da Costa e do Arquivo
const CRAB_BUY_COST: int = 8
const CRAB_HAGGLE_CHANCE: float = 0.5
const CRAB_HAGGLE_LOSS: int = 8
const CRAB_AMBUSH_BONUS: int = 14
const GUARD_COVER_GOLD: int = 14
const GUARD_WAKE_CHANCE: float = 0.6
const GUARD_AMBUSH_BONUS: int = 14
const TIDE_DRAG_GOLD: int = 12
const TIDE_AMBUSH_BONUS: int = 18
const SCRIBE_READ_GOLD: int = 10
const SCRIBE_AMBUSH_BONUS: int = 14
const FEE_PAY_COST: int = 10
const FEE_DENY_GOLD: int = 10
const FEE_AMBUSH_BONUS: int = 14
const QUIET_SHUSH_CHANCE: float = 0.5
const QUIET_SHUSH_GOLD: int = 14
const QUIET_DROP_GOLD: int = 12
const QUIET_AMBUSH_BONUS: int = 14
const REJECT_ALTAR_GOLD: int = 12
const REJECT_AMBUSH_BONUS: int = 18
const CHAPEL_AMBUSH_BONUS: int = 18
const REJECTED_LAWS: Array = [
	"Peça que perde a vez ganha um abraço da vizinha.",
	"A última peça de cada lado pode descansar um turno.",
	"Ninguém é capturado no dia do próprio aniversário.",
	"Quem pula por cima de uma amiga deixa um bilhete pra ela.",
	"Peça sozinha no canto tem direito a companhia.",
	"Toda Dama nova ganha um nome escolhido pelas outras.",
]
# Eventos sem bioma (da floresta) que também aparecem nos biomas novos, para o
# sorteio não girar só entre três cenas.
const SHARED_EVENTS: Array = ["merchant", "altar", "traveler", "forge"]
const SHARED_BIOMES: Array = ["costa", "arquivo"]

var hud_bar: HUDBar
var inventory_ui: InventoryUI
var card_tooltip: ActionCardTooltip
var rule_tooltip: RuleCardTooltip
var discard_modal: RuleDiscardModal
var pick_modal: ItemPickModal
# Escolha feita no ItemPickModal antes de resolver a opção (carta/Lei do jogador ou carta oferecida).
var picked_card: ActionCard = null
var picked_law: RuleCard = null
var _pending_pick_choice: String = ""
var _picked_offer: bool = false
var _beat_busy: bool = false   # tocando a narração antes da escolha de carta
var _beat_done: bool = false   # a narração da opção já tocou (não repetir depois da escolha)   # true = picked_card veio da oferta (não está no baralho)

# Falas das novas opções "achar uma carta" (escolha 1 de 3 comuns).
const SCAVENGE_TEXT := {
	"chest": "",   # a narração da escolha já conta a cena
	"mushrooms": "Embaixo de um chapéu de cogumelo, sem pisar no círculo, tem uma carta seca e inteira.",
	"sandstorm": "Por baixo da areia, o último entalhe: um olho aberto, ocupando a pedra toda. Encaixada na pupila, uma carta.",
	"crystal_vein": "Dentro do cristal, como um inseto no âmbar, uma carta. Ela sai inteira.",
	"cable_car": "A caixa do operador abre facilmente. Lá dentro tem uma carta.",
	"geyser": "Entre um jato e outro, você descola uma carta grudada na pedra quente.",
}

var title_label: Label
var text_label: Label
var gold_label: Label
var status_label: Label
var preview_hbox: HBoxContainer
var choices_box: VBoxContainer
var leave_btn: Button
var art_frame: Control
var art_layer: Control
var art_rect: TextureRect
var art_has_texture: bool = false
var fx: EventFx
var _kb_scale: float = 1.05      # zoom lento (Ken Burns): entra em 1.14 e assenta em 1.05
var _sway_t: float = 0.0
var _luck_played: bool = false
var _last_kind: String = ""
var dim_rect: ColorRect
var flash_rect: ColorRect
var wheel: LuckWheel
var luck_overlay: Control
var luck_dim: ColorRect
var panel_ref: PanelContainer
var luck_spinning: bool = false

var event: Dictionary = {}
var resolved: bool = false
# Desfecho que termina em duelo: "" | "ambushed" | "setup" (ver RunManager.ambush_kind).
var pending_ambush_kind: String = ""
var pending_ambush_bonus: int = 0

# Se definido (testes/depuração), força este evento em vez de sortear.
static var forced_event_id: String = ""
# Debug (painel TESTAR EVENTO): abre este evento UMA vez e depois volta ao sorteio normal.
static var debug_next_event_id: String = ""
# Idem: força o resultado do sorteio (0..1) em vez de randf() — só testes.
static var forced_roll: float = -1.0
# Pula a roleta/animações (testes).
static var skip_animations: bool = false

func _roll() -> float:
	return forced_roll if forced_roll >= 0.0 else randf()

func _pct(x: float) -> int:
	return int(round(x * 100.0))

func _ready() -> void:
	_setup_ui()
	event = _pick_event()
	# Altar de Espelho: a primeira aparição do chefe final tem trilha própria
	# (o mapa volta com a música do bioma ao sair)
	if String(event.get("id", "")) == "mirror_altar":
		Music.play("espelho", 2.5)
	if not legacy_view and EventStage.supports(event):
		_enter_stage()
		return
	_show_event()
	_intro()

# ==========================================
# CUTSCENE (EventStage): o evento encenado no tabuleiro, no lugar do painel com arte + roleta
# ==========================================

# true = força o painel antigo (arte parada + roleta) mesmo nos eventos que têm cutscene.
static var legacy_view: bool = false
var stage: EventStage = null

func _enter_stage() -> void:
	stage = EventStage.new()
	stage.skip = skip_animations
	stage.title = String(event["title"])
	add_child(stage)
	move_child(stage, 0)
	panel_ref.visible = false
	# As cartas/Leis ganhas e o botão de seguir saem do painel antigo e vão para o palco.
	preview_hbox.get_parent().remove_child(preview_hbox)
	stage.preview_anchor.add_child(preview_hbox)
	leave_btn.get_parent().remove_child(leave_btn)
	leave_btn.custom_minimum_size = Vector2(380, 64)
	stage.footer.add_child(leave_btn)
	stage.choice_made.connect(_on_choice_pressed)
	_refresh_gold_label()
	stage.can_skip_intro = MetaProgress.has_seen_event(String(event["id"])) and not TutorialManager.is_active
	await stage.play_intro(event)
	if not is_inside_tree():
		return
	MetaProgress.mark_event_seen(String(event["id"]))
	_show_stage_choices()

func _show_stage_choices() -> void:
	var list: Array = []
	for choice in event["choices"]:
		var req: String = choice.get("requires", "")
		var ok: bool = _requirement_met(req)
		list.append({"id": choice["id"], "label": choice["label"], "hint": choice["hint"] if ok else _requirement_text(req),
			"enabled": ok, "color": _choice_color(choice["id"], String(choice.get("hint", "")))})
	stage.show_choices("O que você faz?", list)

# A roleta (LuckWheel) girando sobre o palco até o desfecho já sorteado.
func _stage_spin(segments: Array, outcome: String) -> void:
	stage.box.visible = false
	wheel.setup(segments)
	var vp_size := get_viewport().get_visible_rect().size
	wheel.position = (Vector2(1190.0, vp_size.y / 2.0) - wheel.size / 2.0).floor()
	luck_dim.modulate.a = 0.0
	luck_overlay.visible = true
	create_tween().tween_property(luck_dim, "modulate:a", 0.75, 0.25)
	wheel.visible = true
	wheel.modulate.a = 1.0
	wheel.scale = Vector2.ONE * 0.2
	wheel.pivot_offset = wheel.size / 2.0
	var pop = create_tween()
	pop.tween_property(wheel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await pop.finished
	luck_spinning = true
	wheel.spin_to(outcome)
	await wheel.finished
	luck_spinning = false
	_luck_played = true
	await get_tree().create_timer(0.6).timeout
	var out = create_tween()
	out.set_parallel(true)
	out.tween_property(wheel, "scale", Vector2.ONE * 0.2, 0.25)
	out.tween_property(wheel, "modulate:a", 0.0, 0.25)
	out.tween_property(luck_dim, "modulate:a", 0.0, 0.25)
	await out.finished
	luck_overlay.visible = false
	wheel.visible = false
	wheel.modulate.a = 1.0

func _stage_choice(choice_id: String) -> void:
	var segments: Array = _luck_segments(event["id"], choice_id)
	var outcome: String = ""
	var kind: String = ""
	if not segments.is_empty():
		outcome = _pick_outcome(segments)
		for s in segments:
			if s["key"] == outcome:
				kind = s.get("kind", "neutral")
	if not _beat_done:
		await stage.play_choice(event["id"], choice_id, not segments.is_empty())
	_beat_done = false
	if not is_inside_tree():
		return
	# Escolha de sorte: a MESMA roleta de antes decide, por cima da cena.
	if not segments.is_empty() and not skip_animations:
		await _stage_spin(segments, outcome)
		if not is_inside_tree():
			return
	var gold_before: int = RunManager.gold
	var deck_before: int = RunManager.player_deck.size()
	var laws_before: int = RunManager.active_rules.size()
	preview_hbox.visible = false
	var txt: String = _resolve(event["id"], choice_id, outcome)
	var gained: bool = RunManager.player_deck.size() > deck_before or RunManager.active_rules.size() > laws_before \
		or (choice_id != "skip" and not preview_hbox.get_children().is_empty() and RunManager.player_deck.size() >= deck_before)
	var ambush: bool = pending_ambush_kind != ""
	await stage.play_result(event["id"], kind, RunManager.gold - gold_before, gained, ambush)
	if not is_inside_tree():
		return
	preview_hbox.visible = true
	_refresh_gold_label()
	var col := Color(0.78, 0.82, 0.9)
	if ambush:
		col = Color(1.0, 0.5, 0.45) if pending_ambush_kind == "ambushed" else Color(0.6, 0.95, 0.65)
	elif kind == "bad":
		col = Color(0.95, 0.7, 0.45)
	elif gained or RunManager.gold > gold_before:
		col = Color(0.6, 0.95, 0.65)
	stage.narrate(txt, col)
	leave_btn.visible = true
	if ambush:
		leave_btn.text = "LUTAR!"
		PixelUI.skin_button(leave_btn, Color(0.9, 0.3, 0.3), "", "icone_mapa")

# Leve oscilação da arte (respirar) por cima do zoom lento.
func _process(delta: float) -> void:
	if art_rect == null:
		return
	_sway_t += delta
	art_rect.pivot_offset = ART_SIZE / 2.0
	art_rect.scale = Vector2.ONE * (_kb_scale + 0.006 * sin(_sway_t * 0.55))
	art_rect.position = Vector2(sin(_sway_t * 0.42) * 3.0, cos(_sway_t * 0.31) * 2.0)

# ==========================================
# DADOS DOS EVENTOS
# ==========================================

# Cada escolha: {id, label, hint, requires (opcional): String}.
func _build_events() -> Array[Dictionary]:
	return [
		{
			"id": "chest", "title": "COFRE ENTERRADO",
			"text": "Um cofre preso entre as raízes, meio engolido pela terra. A tranca está podre de velha: uma batida boa e ela cede. Se ninguém ouvir.",
			"choices": [
				{"id": "pry", "label": "FORÇAR A TRANCA", "hint": "%d%%: +%d ouro  /  %d%%: -%d ouro  /  %d%%: EMBOSCADA" % [_pct(CHEST_WIN_CHANCE), CHEST_WIN_GOLD, _pct(CHEST_NEEDLE_CHANCE), CHEST_LOSS_GOLD, _pct(1.0 - CHEST_WIN_CHANCE - CHEST_NEEDLE_CHANCE)]},
				{"id": "scavenge", "label": "CAVAR EM VOLTA", "hint": "Escolha 1 entre 3 cartas comuns", "pick": "offer:0:0"},
			]
		},
		{
			"id": "merchant", "title": "MERCADOR ENCAPUZADO",
			"text": "Um sujeito de capuz abre a capa: cartas que caíram das ilhas quando o mundo rachou, embrulhadas em pano. Ele compra as suas também.",
			"choices": [
				{"id": "buy", "label": "COMPRAR (%d ouro)" % MERCHANT_BUY_COST, "hint": "Escolha 1 entre 3 cartas", "requires": "gold_%d" % MERCHANT_BUY_COST, "pick": "offer:0:3"},
				{"id": "sell", "label": "VENDER UMA CARTA", "hint": "Você escolhe a carta: +%d a +%d ouro, conforme a raridade" % [_sell_value_r(ActionCard.Rarity.COMMON), _sell_value_r(ActionCard.Rarity.LEGENDARY)], "requires": "deck_%d" % MIN_DECK_FOR_SACRIFICE, "pick": "card"},
				{"id": "skip", "label": "RECUSAR", "hint": "Segue viagem"},
			]
		},
		{
			"id": "altar", "title": "ALTAR DAS LEIS",
			"text": "Um altar de pedra coberto de musgo, com uma runa que pulsa fraca. Antes da Rachadura, cada lugar guardava as suas Leis em altares assim, e este ainda tem um pedaço de uma.",
			"choices": [
				{"id": "offer", "label": "OFERECER UMA CARTA", "hint": "Escolha uma carta em troca de 1 Lei nova", "requires": "deck_%d" % MIN_DECK_FOR_SACRIFICE, "pick": "card"},
				{"id": "pray", "label": "DESCANSAR AO PÉ DO ALTAR", "hint": "+%d ouro" % ALTAR_PRAYER_GOLD},
			]
		},
		{
			"id": "forge", "title": "FERREIRO ANDARILHO",
			"text": "Um ferreiro andarilho bate brasa numa bigorna no meio da mata. Por umas moedas, ele martela uma carta sua até ela virar coisa melhor.",
			"choices": [
				{"id": "forge", "label": "FORJAR (%d ouro)" % FORGE_COST, "hint": "Você escolhe a carta; ela sobe de raridade", "requires": "upgradable_%d" % FORGE_COST, "pick": "upgradable"},
				{"id": "help", "label": "AJUDAR NO TRABALHO", "hint": "+%d ouro pelo trabalho" % FORGE_HELP_GOLD},
			]
		},
		{
			"id": "library", "title": "BIBLIOTECA ESQUECIDA",
			"text": "Uma biblioteca de pedra engolida pelo mato. Lá dentro, no meio do salão, um tomo preso por correntes treme sozinho.",
			"choices": [
				{"id": "read", "label": "FOLHEAR AS PÁGINAS", "hint": "Escolha 1 entre 3 cartas (comuns ou raras)", "pick": "offer:0:1"},
				{"id": "tome", "label": "SOLTAR O TOMO ACORRENTADO", "hint": "%d%%: carta épica  /  %d%%: EMBOSCADA" % [_pct(TOME_CHANCE), _pct(1.0 - TOME_CHANCE)]},
			]
		},
		{
			"id": "traveler", "title": "VIAJANTE FERIDO",
			"text": "Um viajante caído na beira da trilha, com a borda rachada e a bolsa aberta. Ele pede ajuda com a voz fraca.",
			"choices": [
				{"id": "help", "label": "PAGAR O CURATIVO (%d ouro)" % TRAVELER_HELP_COST, "hint": "Escolha 1 entre 3 cartas raras ou melhores", "requires": "gold_%d" % TRAVELER_HELP_COST, "pick": "offer:1:3"},
				{"id": "rob", "label": "ROUBAR A BOLSA", "hint": "%d%%: +%d ouro  /  %d%%: -%d ouro  /  %d%%: EMBOSCADA" % [_pct(TRAVELER_ROB_CHANCE), TRAVELER_ROB_GOLD, _pct(TRAVELER_ROB_LOSS_CHANCE), TRAVELER_ROB_LOSS, _pct(1.0 - TRAVELER_ROB_CHANCE - TRAVELER_ROB_LOSS_CHANCE)]},
				{"id": "skip", "label": "IGNORAR", "hint": "Segue viagem"},
			]
		},
		{
			"id": "camp", "title": "ACAMPAMENTO ABANDONADO",
			"text": "Um acampamento largado às pressas: fogueira ainda morna, mochilas jogadas, ninguém por perto. Fácil demais.",
			"choices": [
				{"id": "search", "label": "VASCULHAR AS MOCHILAS", "hint": "%d%%: 1 carta (comum ou rara)  /  %d%%: EMBOSCADA (+%d ouro se vencer)" % [_pct(CAMP_SEARCH_CHANCE), _pct(1.0 - CAMP_SEARCH_CHANCE), CAMP_SEARCH_AMBUSH_BONUS]},
				{"id": "setup", "label": "ARMAR UMA EMBOSCADA", "hint": "Duelo garantido, com o inimigo desprevenido (você começa jogando). Vitória: +%d ouro" % CAMP_SETUP_BONUS},
				{"id": "skip", "label": "CONTORNAR", "hint": "Segue viagem"},
			]
		},
		{
			"id": "fountain", "title": "FONTE ENCANTADA",
			"text": "Uma fonte de pedra no meio do nada, com uma água que brilha por conta própria. No fundo, moedas de quem fez pedidos antes.",
			"choices": [
				{"id": "drink", "label": "MERGULHAR NA FONTE", "hint": "%d%%: 1 carta (comum ou rara)  /  %d%%: -%d ouro" % [_pct(FOUNTAIN_DRINK_CARD_CHANCE), _pct(1.0 - FOUNTAIN_DRINK_CARD_CHANCE), FOUNTAIN_THIRST_LOSS]},
				{"id": "wish", "label": "JOGAR UMA MOEDA (%d ouro)" % FOUNTAIN_WISH_COST, "hint": "%d%%: +%d ouro  /  %d%%: nada acontece" % [_pct(FOUNTAIN_WISH_CHANCE), FOUNTAIN_WISH_GOLD, _pct(1.0 - FOUNTAIN_WISH_CHANCE)], "requires": "gold_%d" % FOUNTAIN_WISH_COST},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Nada acontece"},
			]
		},
		{
			"id": "mushrooms", "title": "CÍRCULO DE COGUMELOS",
			"text": "Um círculo perfeito de cogumelos vermelhos. Lá de dentro vêm umas risadinhas. Dizem que quem pisa no meio dança até o sol nascer.",
			"choices": [
				{"id": "eat", "label": "PISAR NO CÍRCULO", "hint": "%d%%: +%d ouro  /  %d%%: -%d ouro" % [_pct(MUSHROOM_WIN_CHANCE), MUSHROOM_WIN_GOLD, _pct(1.0 - MUSHROOM_WIN_CHANCE), MUSHROOM_LOSS_GOLD]},
				{"id": "scavenge", "label": "INSPECIONAR OS COGUMELOS", "hint": "Escolha 1 entre 3 cartas comuns", "pick": "offer:0:0"},
			]
		},
		{
			"id": "hunter", "title": "CAÇADOR SOLITÁRIO",
			"text": "Um caçador de capuz verde, com arco nas costas, te mede de cima a baixo. Tem um negócio pra propor. Ou uma briga, tanto faz.",
			"choices": [
				{"id": "swap", "label": "TROCAR UMA CARTA", "hint": "Escolha uma carta sua para trocar por outra da mesma raridade", "requires": "swapcard_0", "pick": "card"},
				{"id": "challenge", "label": "DESAFIAR PARA UM DUELO", "hint": "Duelo garantido. Vitória: +%d ouro" % HUNTER_DUEL_BONUS},
				{"id": "skip", "label": "RECUSAR", "hint": "Segue viagem"},
			]
		},
		{
			"id": "witch", "title": "BRUXA DA CLAREIRA",
			"text": "Uma bruxa mexe um caldeirão de poção verde. Diz que a poção acabou de ficar pronta e que ninguém teve coragem de provar ainda.",
			"choices": [
				{"id": "potion", "label": "PROVAR A POÇÃO", "hint": "%d%%: carta rara ou melhor  /  %d%%: perde 1 carta  /  %d%%: +%d ouro" % [_pct(WITCH_CARD_CHANCE), _pct(WITCH_LOSS_CHANCE), _pct(1.0 - WITCH_CARD_CHANCE - WITCH_LOSS_CHANCE), WITCH_GOLD]},
				{"id": "herbs", "label": "COMPRAR ERVAS (%d ouro)" % WITCH_HERBS_COST, "hint": "Escolha 1 entre 3 cartas comuns", "requires": "gold_%d" % WITCH_HERBS_COST, "pick": "offer:0:0"},
				{"id": "skip", "label": "RECUSAR", "hint": "Segue viagem"},
			]
		},
		{
			"id": "monk", "title": "MONGE ERMITÃO",
			"text": "Um monge de olhos fechados medita embaixo de uma árvore velha, cercado de pergaminhos. Ele não escreve Lei nova, mas sabe de cor as antigas e troca uma das suas por outra.",
			"choices": [
				{"id": "swap", "label": "REESCREVER UMA LEI", "hint": "Escolha uma Lei para virar outra que você ainda não tem", "requires": "swaplaw_0", "pick": "law"},
				{"id": "alms", "label": "AJUDAR NO JARDIM", "hint": "Ele paga o serviço: +%d ouro" % MONK_ALMS_GOLD},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Segue viagem"},
			]
		},
		# ---------------- Deserto das Torres ----------------
		{
			"id": "mirage", "biome": "deserto", "title": "MIRAGEM NO HORIZONTE",
			"text": "Uma lagoa tremendo no horizonte, bonita demais pra ser real. Onde o ar treme, a areia parece mais fofa.",
			"choices": [
				{"id": "run", "label": "CORRER ATÉ A LAGOA", "hint": "%d%%: 1 carta (oásis de verdade)  /  %d%%: -%d ouro (sede)  /  %d%%: +%d ouro (ruínas)" % [_pct(MIRAGE_OASIS_CHANCE), _pct(MIRAGE_THIRST_CHANCE), MIRAGE_THIRST_LOSS, _pct(1.0 - MIRAGE_OASIS_CHANCE - MIRAGE_THIRST_CHANCE), MIRAGE_RUIN_GOLD]},
				{"id": "dig", "label": "CAVAR ONDE O AR TREME", "hint": "+%d ouro" % MIRAGE_DIG_GOLD},
				{"id": "skip", "label": "SEGUIR EM FRENTE", "hint": "Nada acontece"},
			]
		},
		{
			"id": "sarcophagus", "biome": "deserto", "title": "SARCÓFAGO ENTREABERTO",
			"text": "Um sarcófago de pedra meio enterrado, com a tampa torta. Sai um friozinho da fresta, e tem ouro brilhando lá dentro.",
			"choices": [
				{"id": "open", "label": "EMPURRAR A TAMPA", "hint": "%d%%: carta rara ou melhor  /  %d%%: -%d ouro (maldição)  /  %d%%: EMBOSCADA" % [_pct(SARC_CARD_CHANCE), _pct(SARC_CURSE_CHANCE), SARC_CURSE_GOLD, _pct(1.0 - SARC_CARD_CHANCE - SARC_CURSE_CHANCE)]},
				{"id": "skip", "label": "RESPEITAR OS MORTOS", "hint": "Segue viagem"},
			]
		},
		{
			"id": "caravan", "biome": "deserto", "title": "CARAVANA À DERIVA",
			"text": "Uma caravana parada à sombra de uma tenda listrada. O caravaneiro vende cartas: um maço barato na frente e as boas no baú do fundo.",
			"choices": [
				{"id": "bread", "label": "MAÇO BARATO (%d ouro)" % CARAVAN_BREAD_COST, "hint": "Escolha 1 entre 3 cartas comuns", "requires": "gold_%d" % CARAVAN_BREAD_COST, "pick": "offer:0:0"},
				{"id": "rare", "label": "O BAÚ DO FUNDO (%d ouro)" % CARAVAN_RARE_COST, "hint": "Escolha 1 entre 3 cartas raras ou melhores", "requires": "gold_%d" % CARAVAN_RARE_COST, "pick": "offer:1:3"},
				{"id": "skip", "label": "RECUSAR", "hint": "Segue viagem"},
			]
		},
		{
			"id": "sphinx", "biome": "deserto", "title": "ESFINGE DE PEDRA",
			"text": "Uma esfinge de olho vazio fecha o caminho. Na frente dela, três placas de pedra: uma ampulheta, uma sombra e uma boca fechada. Cada uma cobra um preço.",
			"choices": [
				{"id": "time", "label": "PISAR NA AMPULHETA", "hint": "%d%%: 1 Lei nova  /  %d%%: -%d ouro" % [_pct(SPHINX_LAW_CHANCE), _pct(1.0 - SPHINX_LAW_CHANCE), SPHINX_WRONG_LOSS]},
				{"id": "shadow", "label": "PISAR NA SOMBRA", "hint": "%d%%: carta rara ou melhor  /  %d%%: EMBOSCADA (guardiões de pedra)" % [_pct(SPHINX_SHADOW_CARD_CHANCE), _pct(1.0 - SPHINX_SHADOW_CARD_CHANCE)]},
				{"id": "silence", "label": "PISAR NA BOCA FECHADA", "hint": "+%d ouro: a esfinge gosta de quem fica quieto" % SPHINX_SILENCE_GOLD},
			]
		},
		{
			"id": "sandstorm", "biome": "deserto", "title": "TEMPESTADE DE AREIA",
			"text": "A tempestade te empurrou para dentro de umas ruínas. Nas paredes, entalhes de um disco que via outra coisa. No meio da sala, uma pedra coberta de areia.",
			"choices": [
				{"id": "cross", "label": "SAIR NA TEMPESTADE", "hint": "%d%%: +%d ouro  /  %d%%: -%d ouro  /  %d%%: EMBOSCADA" % [_pct(STORM_WIN_CHANCE), STORM_WIN_GOLD, _pct(STORM_LOSS_CHANCE), STORM_LOSS_GOLD, _pct(1.0 - STORM_WIN_CHANCE - STORM_LOSS_CHANCE)]},
				{"id": "shelter", "label": "ESPERAR O VENTO PASSAR", "hint": "+%d ouro" % STORM_SHELTER_GOLD},
				{"id": "scavenge", "label": "TIRAR A AREIA DA PEDRA", "hint": "Escolha 1 entre 3 cartas comuns", "pick": "offer:0:0"},
			]
		},
		{
			"id": "nomad", "biome": "deserto", "title": "NÔMADE DAS DUNAS",
			"text": "Um nômade de turbante azul gira uma moeda nos dedos ao lado de um tapete com um tabuleiro desenhado. Troca cartas, e respeita quem joga bem.",
			"choices": [
				{"id": "swap", "label": "TROCAR UMA CARTA", "hint": "Escolha uma carta sua para trocar por outra da mesma raridade", "requires": "swapcard_0", "pick": "card"},
				{"id": "challenge", "label": "DESAFIAR PARA UM DUELO", "hint": "Duelo garantido. Vitória: +%d ouro" % NOMAD_DUEL_BONUS},
				{"id": "skip", "label": "RECUSAR", "hint": "Segue viagem"},
			]
		},
		{
			"id": "relics", "biome": "deserto", "title": "MERCADOR DE RELÍQUIAS",
			"text": "Debaixo de um toldo de linho, um velho vende amuletos e cartas desenterradas de tumbas. Compra o que você tiver, sem perguntar de onde veio.",
			"choices": [
				{"id": "buy", "label": "COMPRAR (%d ouro)" % RELIC_BUY_COST, "hint": "Escolha 1 entre 3 cartas", "requires": "gold_%d" % RELIC_BUY_COST, "pick": "offer:0:3"},
				{"id": "sell", "label": "VENDER UMA CARTA", "hint": "Você escolhe a carta: +%d a +%d ouro, conforme a raridade" % [_sell_value_r(ActionCard.Rarity.COMMON), _sell_value_r(ActionCard.Rarity.LEGENDARY)], "requires": "deck_%d" % MIN_DECK_FOR_SACRIFICE, "pick": "card"},
				{"id": "skip", "label": "RECUSAR", "hint": "Segue viagem"},
			]
		},
		{
			"id": "obelisk", "biome": "deserto", "title": "OBELISCO DAS LEIS",
			"text": "Um obelisco coberto de hieróglifos, com oferendas velhas aos pés. Como os altares da mata, ele guarda um pedaço de uma Lei perdida.",
			"choices": [
				{"id": "offer", "label": "OFERECER UMA CARTA", "hint": "Você escolhe a carta que vai; ganha 1 Lei nova", "requires": "deck_%d" % MIN_DECK_FOR_SACRIFICE, "pick": "card"},
				{"id": "pray", "label": "DESCANSAR NA SOMBRA DELE", "hint": "+%d ouro" % OBELISK_PRAYER_GOLD},
			]
		},
		{
			"id": "scribe", "biome": "deserto", "title": "ESCRIBA DE PAPIRO",
			"text": "Um escriba sentado sobre uma pilha de papiros. Lei nova ele não escreve mais, mas sabe de cor as que já existem, e troca uma das suas por outra.",
			"choices": [
				{"id": "swap", "label": "REESCREVER UMA LEI", "hint": "Escolha uma Lei para virar outra que você ainda não tem", "requires": "swaplaw_0", "pick": "law"},
				{"id": "alms", "label": "ORGANIZAR OS PAPIROS", "hint": "Ele paga o serviço: +%d ouro" % SCRIBE_ALMS_GOLD},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Segue viagem"},
			]
		},
		{
			"id": "oasis", "biome": "deserto", "title": "OÁSIS SAGRADO",
			"text": "Uma lagoa quietinha no meio das palmeiras. Na margem, uma estaca cheia de fitas e moedas que outros viajantes deixaram.",
			"choices": [
				{"id": "drink", "label": "MERGULHAR NA LAGOA", "hint": "%d%%: 1 carta (comum ou rara)  /  %d%%: -%d ouro" % [_pct(OASIS_DRINK_CARD_CHANCE), _pct(1.0 - OASIS_DRINK_CARD_CHANCE), OASIS_FEVER_LOSS]},
				{"id": "wish", "label": "DEIXAR UMA MOEDA (%d ouro)" % OASIS_WISH_COST, "hint": "%d%%: +%d ouro  /  %d%%: nada acontece" % [_pct(OASIS_WISH_CHANCE), OASIS_WISH_GOLD, _pct(1.0 - OASIS_WISH_CHANCE)], "requires": "gold_%d" % OASIS_WISH_COST},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Nada acontece"},
			]
		},
		{
			"id": "bandits", "biome": "deserto", "title": "ACAMPAMENTO DE SALTEADORES",
			"text": "Uma tenda de salteadores rasgada, fogueira apagada, um camelo amarrado. Os donos saíram agorinha e deixaram os sacos abertos.",
			"choices": [
				{"id": "search", "label": "VASCULHAR OS SACOS", "hint": "%d%%: 1 carta (comum ou rara)  /  %d%%: EMBOSCADA (+%d ouro se vencer)" % [_pct(BANDITS_SEARCH_CHANCE), _pct(1.0 - BANDITS_SEARCH_CHANCE), BANDITS_SEARCH_AMBUSH_BONUS]},
				{"id": "setup", "label": "ESPERAR ATRÁS DA DUNA", "hint": "Duelo garantido, com o inimigo desprevenido (você começa jogando). Vitória: +%d ouro" % BANDITS_SETUP_BONUS},
				{"id": "skip", "label": "CONTORNAR", "hint": "Segue viagem"},
			]
		},
		# ---------------- Mina dos Cristais ----------------
		{
			"id": "crystal_vein", "biome": "mina", "title": "VEIO DE CRISTAL",
			"text": "Um cristal do tamanho de uma porta cresce da parede, estalando por dentro. Vale uma fortuna. Ou vale o teto.",
			"choices": [
				{"id": "pry", "label": "QUEBRAR O CRISTAL", "hint": "%d%%: +%d ouro  /  %d%%: -%d ouro (desabamento)  /  %d%%: EMBOSCADA" % [_pct(VEIN_WIN_CHANCE), VEIN_WIN_GOLD, _pct(VEIN_LOSS_CHANCE), VEIN_LOSS_GOLD, _pct(1.0 - VEIN_WIN_CHANCE - VEIN_LOSS_CHANCE)]},
				{"id": "chip", "label": "JUNTAR AS LASCAS", "hint": "+%d ouro" % VEIN_CHIP_GOLD},
				{"id": "scavenge", "label": "OLHAR DENTRO DO CRISTAL", "hint": "Escolha 1 entre 3 cartas comuns", "pick": "offer:0:0"},
			]
		},
		{
			"id": "mirror_shard", "biome": "mina", "title": "ESPELHO RACHADO",
			"text": "Um espelho de cristal rachado de ponta a ponta. O seu reflexo se mexe um instante depois de você.",
			"choices": [
				{"id": "gaze", "label": "ENCARAR O REFLEXO", "hint": "%d%%: carta rara ou melhor  /  %d%%: EMBOSCADA (o reflexo ataca)" % [_pct(SHARD_CARD_CHANCE), _pct(1.0 - SHARD_CARD_CHANCE)]},
				{"id": "cover", "label": "COBRIR O ESPELHO", "hint": "+%d ouro dos cacos de baixo" % SHARD_COVER_GOLD},
				{"id": "skip", "label": "DESVIAR O OLHAR", "hint": "Segue viagem"},
			]
		},
		{
			"id": "echo_miner", "biome": "mina", "title": "MINEIRO DO ECO",
			"text": "Um mineiro de olhos leitosos escuta a parede com a picareta encostada. Diz que viu você chegando, duas vezes. Tem cartas viradas num pano.",
			"choices": [
				{"id": "swap", "label": "TROCAR UMA CARTA", "hint": "Escolha uma carta sua para trocar por outra da mesma raridade", "requires": "swapcard_0", "pick": "card"},
				{"id": "listen", "label": "ESCUTAR A PAREDE COM ELE", "hint": "+%d ouro: ele divide o que o eco achar" % MINER_LISTEN_GOLD},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Segue viagem"},
			]
		},
		{
			"id": "ore_cart", "biome": "mina", "title": "CARRINHO DESGOVERNADO",
			"text": "Um carrinho de minério cheio de ouro desce o trilho sozinho. Ao lado, uma alavanca de freio. Nenhum mineiro por perto.",
			"choices": [
				{"id": "brake", "label": "PULAR NA ALAVANCA", "hint": "%d%%: +%d ouro  /  %d%%: -%d ouro  /  %d%%: EMBOSCADA" % [_pct(CART_WIN_CHANCE), CART_WIN_GOLD, _pct(CART_LOSS_CHANCE), CART_LOSS_GOLD, _pct(1.0 - CART_WIN_CHANCE - CART_LOSS_CHANCE)]},
				{"id": "skip", "label": "SAIR DA FRENTE", "hint": "Segue viagem"},
			]
		},
		{
			"id": "echo_chamber", "biome": "mina", "title": "CÂMARA DO ECO",
			"text": "Uma caverna redonda de paredes espelhadas, onde todo som volta duas vezes. No centro, uma pedra com uma fenda que guarda um eco antigo.",
			"choices": [
				{"id": "shout", "label": "BATER NA PEDRA", "hint": "%d%%: 1 Lei nova  /  %d%%: -%d ouro" % [_pct(ECHO_LAW_CHANCE), _pct(1.0 - ECHO_LAW_CHANCE), ECHO_WRONG_LOSS]},
				{"id": "whisper", "label": "EMPURRAR UMA PEDRINHA NA FENDA", "hint": "%d%%: carta rara ou melhor  /  %d%%: EMBOSCADA (alguém escuta)" % [_pct(ECHO_WHISPER_CARD_CHANCE), _pct(1.0 - ECHO_WHISPER_CARD_CHANCE)]},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Segue viagem"},
			]
		},
		{
			"id": "prospectors", "biome": "mina", "title": "ACAMPAMENTO DE GARIMPEIROS",
			"text": "Um acampamento de garimpeiros com lanterna acesa e sopa quente, mas ninguém por perto. Só umas sombras paradas no fundo da galeria.",
			"choices": [
				{"id": "search", "label": "VASCULHAR OS SACOS", "hint": "%d%%: 1 carta (comum ou rara)  /  %d%%: EMBOSCADA (+%d ouro se vencer)" % [_pct(PROSPECT_SEARCH_CHANCE), _pct(1.0 - PROSPECT_SEARCH_CHANCE), PROSPECT_SEARCH_AMBUSH_BONUS]},
				{"id": "setup", "label": "APAGAR A LANTERNA E ESPERAR", "hint": "Duelo garantido, com o inimigo desprevenido (você começa jogando). Vitória: +%d ouro" % PROSPECT_SETUP_BONUS},
				{"id": "skip", "label": "CONTORNAR", "hint": "Segue viagem"},
			]
		},
		{
			"id": "mirror_altar", "biome": "mina", "title": "ALTAR DE ESPELHO",
			"text": "Um altar de cristal com uma face espelhada. Nela, uma versão sua mais velha e gasta. Uma mão de cristal sai do espelho pedindo uma carta.",
			"choices": [
				{"id": "offer", "label": "OFERECER UMA CARTA", "hint": "Você escolhe uma carta para entregar e ganha 1 Lei nova", "requires": "deck_%d" % MIN_DECK_FOR_SACRIFICE, "pick": "card"},
				{"id": "gaze", "label": "SÓ OLHAR", "hint": "+%d ouro" % MIRROR_ALTAR_GOLD},
				{"id": "skip", "label": "VIRAR AS COSTAS", "hint": "Segue viagem"},
			]
		},
		# ---------------- Mina dos Cristais (eventos novos) ----------------
		{
			"id": "map_wall", "biome": "mina", "title": "O MAPA DAS MINAS",
			"text": "Uma parede lisa com o mundo pintado em tinta de cristal, os lugares colados uns nos outros. No meio, alguém passou a mão e borrou tudo.",
			"choices": [
				{"id": "paint", "label": "COMPLETAR O MAPA (%d ouro)" % MAPWALL_PAINT_COST, "hint": "Ganha 1 Lei nova", "requires": "gold_%d" % MAPWALL_PAINT_COST},
				{"id": "copy", "label": "COPIAR O MAPA", "hint": "As grutas do mapa param de esconder os nodos + 1 carta comum"},
				{"id": "tear", "label": "ARRANCAR O PEDAÇO BORRADO", "hint": "+%d ouro, mas a parede desaba: EMBOSCADA" % MAPWALL_TEAR_GOLD},
			]
		},
		{
			"id": "cave_canteen", "biome": "mina", "title": "A CANTINA DO SUBSOLO",
			"text": "Uma panela enorme de sopa de cristal fervendo numa gruta. O cozinheiro, redondo e suado, mexe sem parar.",
			"choices": [
				{"id": "mixed", "label": "PEDIR O PRATO MISTURADO", "hint": "Ganha 1 Lei nova, mas a sopa se mexe: EMBOSCADA"},
				{"id": "soup", "label": "PEDIR A SOPA NORMAL", "hint": "+%d ouro (ele paga a gorjeta ao contrário)" % CANTEEN_SOUP_GOLD},
				{"id": "ask", "label": "PERGUNTAR QUEM ERA \"ELE\"", "hint": "Escolha 1 entre 3 cartas comuns", "pick": "offer:0:0"},
			]
		},
		{
			"id": "notice_board", "biome": "mina", "title": "O QUADRO DE AVISOS",
			"text": "Um quadro de cortiça com avisos de segurança. Metade riscada. A lâmpada do lado pisca sozinha.",
			"choices": [
				{"id": "skip", "label": "IR EMBORA", "hint": "Segue viagem"},
				{"id": "mix", "label": "JUNTAR MINÉRIOS DE VEIOS DIFERENTES", "hint": "%d%%: carta rara ou melhor  /  %d%%: EMBOSCADA" % [_pct(NOTICE_MIX_CARD_CHANCE), _pct(1.0 - NOTICE_MIX_CARD_CHANCE)]},
				{"id": "tear", "label": "RASGAR OS AVISOS", "hint": "+%d ouro, EMBOSCADA" % NOTICE_TEAR_GOLD},
			]
		},
		# ---------------- Cume Congelado ----------------
		{
			"id": "expedition_camp", "biome": "cume", "title": "A BARRACA DA EXPEDIÇÃO",
			"text": "Uma barraca meio enterrada na neve, com um caderno aberto do lado. Ninguém responde lá dentro.",
			"choices": [
				{"id": "lamp", "label": "ACENDER O LAMPIÃO", "hint": "+%d ouro do que estava escondido na barraca" % EXPED_LAMP_GOLD},
				{"id": "pack", "label": "PEGAR A MOCHILA", "hint": "%d%%: +%d ouro e 1 carta rara  /  %d%%: EMBOSCADA (nevasca)" % [_pct(EXPED_PACK_CHANCE), EXPED_PACK_GOLD, _pct(1.0 - EXPED_PACK_CHANCE)]},
				{"id": "read", "label": "LER O CADERNO ATÉ O FIM", "hint": "Nenhuma recompensa. Só a última linha"},
			]
		},
		{
			"id": "frozen_disc", "biome": "cume", "title": "O DISCO NO GELO",
			"text": "Um disco liso, sem rosto, preso num bloco de gelo do jeito que parou.",
			"choices": [
				{"id": "melt", "label": "DERRETER O GELO", "hint": "Escolha 1 entre 3 cartas raras ou melhores", "pick": "offer:1:3"},
				{"id": "touch", "label": "ENCOSTAR NO GELO", "hint": "+%d ouro" % FROZEN_TOUCH_GOLD},
				{"id": "hit", "label": "BATER NO GELO", "hint": "O gelo estala: EMBOSCADA (+%d ouro se vencer)" % FROZEN_AMBUSH_BONUS},
			]
		},
		{
			"id": "safety_rope", "biome": "cume", "title": "A CORDA DE SEGURANÇA",
			"text": "Uma corda congelada sobe e some na neve. Lá de cima, bem longe, uma voz pergunta quem está puxando.",
			"choices": [
				{"id": "promise", "label": "RESPONDER \"VOU SUBIR\"", "hint": "Escolha 1 entre 3 cartas raras ou melhores", "pick": "offer:1:3"},
				{"id": "deny", "label": "RESPONDER \"NINGUÉM VAI SUBIR MAIS\"", "hint": "A neve desaba: EMBOSCADA (+%d ouro se vencer)" % ROPE_AMBUSH_BONUS},
				{"id": "pull", "label": "PUXAR A CORDA", "hint": "Ganha 1 Lei nova"},
			]
		},
		{
			"id": "hot_spring", "biome": "cume", "title": "AS TERMAS DAS VELHAS",
			"text": "Duas peças velhinhas de molho numa fonte termal, no meio da neve, fofocando sobre quem subiu e não desceu.",
			"choices": [
				{"id": "soak", "label": "ENTRAR NA ÁGUA", "hint": "%d%%: 1 carta (comum ou rara)  /  %d%%: -%d ouro (perde a noção do tempo)" % [_pct(SPRING_SOAK_CHANCE), _pct(1.0 - SPRING_SOAK_CHANCE), SPRING_SOAK_LOSS]},
				{"id": "wish", "label": "JOGAR UMA MOEDA NO VAPOR (%d ouro)" % SPRING_WISH_COST, "hint": "%d%%: +%d ouro  /  %d%%: nada acontece" % [_pct(SPRING_WISH_CHANCE), SPRING_WISH_GOLD, _pct(1.0 - SPRING_WISH_CHANCE)], "requires": "gold_%d" % SPRING_WISH_COST},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Segue viagem"},
			]
		},
		{
			"id": "ice_hermit", "biome": "cume", "title": "O EREMITA DO IGLU",
			"text": "Uma peça de gorro de pele tomando chá na porta de um iglu. Diz que reescreve Leis com a caligrafia do frio.",
			"choices": [
				{"id": "swap", "label": "REESCREVER UMA LEI", "hint": "Escolha uma Lei para virar outra que você ainda não tem", "requires": "swaplaw_0", "pick": "law"},
				{"id": "help", "label": "AJUDAR A CORTAR GELO", "hint": "Ele paga o serviço: +%d ouro" % HERMIT_HELP_GOLD},
				{"id": "skip", "label": "RECUSAR", "hint": "Segue viagem"},
			]
		},
		{
			"id": "cable_car", "biome": "cume", "title": "O TELEFÉRICO PARADO",
			"text": "Uma cabine enferrujada pendurada num cabo sobre o abismo, balançando sozinha. A casinha da estação está aberta.",
			"choices": [
				{"id": "ride", "label": "SUBIR NA CABINE", "hint": "%d%%: +%d ouro  /  %d%%: -%d ouro  /  %d%%: EMBOSCADA" % [_pct(CABLE_WIN_CHANCE), CABLE_WIN_GOLD, _pct(CABLE_LOSS_CHANCE), CABLE_LOSS_GOLD, _pct(1.0 - CABLE_WIN_CHANCE - CABLE_LOSS_CHANCE)]},
				{"id": "loot", "label": "REVIRAR A ESTAÇÃO", "hint": "+%d ouro" % CABLE_LOOT_GOLD},
				{"id": "scavenge", "label": "ABRIR A CAIXA DO OPERADOR", "hint": "Escolha 1 entre 3 cartas comuns", "pick": "offer:0:0"},
			]
		},
		{
			"id": "mountain_bell", "biome": "cume", "title": "O SINO DA MONTANHA",
			"text": "Um sino de bronze pendurado num arco de gelo. Dizem que ele chama a neve.",
			"choices": [
				{"id": "ring", "label": "TOCAR COM FORÇA", "hint": "%d%%: 1 Lei nova  /  %d%%: EMBOSCADA (avalanche)" % [_pct(BELL_LAW_CHANCE), _pct(1.0 - BELL_LAW_CHANCE)]},
				{"id": "tap", "label": "BATER DE LEVE", "hint": "+%d ouro" % BELL_TAP_GOLD},
				{"id": "skip", "label": "DEIXAR QUIETO", "hint": "Segue viagem"},
			]
		},
		{
			"id": "fur_trader", "biome": "cume", "title": "O PELEIRO",
			"text": "Um mercador todo agasalhado, puxando um trenó cheio de coisas. Compra e vende de tudo, menos frio.",
			"choices": [
				{"id": "buy", "label": "COMPRAR (%d ouro)" % MERCHANT_BUY_COST, "hint": "Escolha 1 entre 3 cartas", "requires": "gold_%d" % MERCHANT_BUY_COST, "pick": "offer:0:3"},
				{"id": "sell", "label": "VENDER UMA CARTA", "hint": "Você escolhe a carta: +%d a +%d ouro, conforme a raridade" % [_sell_value_r(ActionCard.Rarity.COMMON), _sell_value_r(ActionCard.Rarity.LEGENDARY)], "requires": "deck_%d" % MIN_DECK_FOR_SACRIFICE, "pick": "card"},
				{"id": "skip", "label": "RECUSAR", "hint": "Segue viagem"},
			]
		},
		{
			"id": "ice_fishing", "biome": "cume", "title": "PESCA NO GELO",
			"text": "Um buraco no lago congelado, com uma vara fincada e um balde deixados para trás. A linha está esticada.",
			"choices": [
				{"id": "fish", "label": "PUXAR A LINHA", "hint": "%d%%: 1 carta  /  %d%%: +%d ouro" % [_pct(FISH_CARD_CHANCE), _pct(1.0 - FISH_CARD_CHANCE), FISH_GOLD]},
				{"id": "bucket", "label": "ESVAZIAR O BALDE", "hint": "+%d ouro" % FISH_BUCKET_GOLD},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Segue viagem"},
			]
		},
		{
			"id": "ice_altar", "biome": "cume", "title": "O ALTAR DE GELO",
			"text": "Um altar de pedra preso no gelo, com uma runa azul pulsando por baixo da neve. Ele já não faz Lei nenhuma: só entrega o pedaço que guardou, em troca de uma carta.",
			"choices": [
				{"id": "offer", "label": "OFERECER UMA CARTA", "hint": "Escolha uma carta em troca de 1 Lei nova", "requires": "deck_%d" % MIN_DECK_FOR_SACRIFICE, "pick": "card"},
				{"id": "chip", "label": "QUEBRAR O GELO DA BASE", "hint": "+%d ouro" % ICE_ALTAR_GOLD},
			]
		},
		# ---------------- Caldeira ----------------
		{
			"id": "lost_forge", "biome": "caldeira", "title": "A FORJA ESQUECIDA",
			"text": "Uma bigorna com uma coroa pela metade em cima, e a fornalha ainda acesa. Quem estava trabalhando saiu correndo.",
			"choices": [
				{"id": "forge", "label": "TERMINAR O SERVIÇO", "hint": "Você escolhe uma carta e ela sobe de raridade", "requires": "upgradable_0", "pick": "upgradable", "free": true},
				{"id": "help", "label": "PISAR NO FOLE", "hint": "+%d ouro achado nas cinzas" % FORGE2_HELP_GOLD},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Segue viagem"},
			]
		},
		{
			"id": "apprentice", "biome": "caldeira", "title": "O APRENDIZ DA FERREIRA",
			"text": "Uma peça jovem de óculos enormes e avental, nervosa, escondendo uma bancada de peças com defeito.",
			"choices": [
				{"id": "buy", "label": "COMPRAR BARATINHO (%d ouro)" % APPRENTICE_BUY_COST, "hint": "Escolha 1 entre 3 cartas comuns", "requires": "gold_%d" % APPRENTICE_BUY_COST, "pick": "offer:0:0"},
				{"id": "help", "label": "AJUDAR A ESCONDER O ERRO", "hint": "+%d ouro" % APPRENTICE_HELP_GOLD},
				{"id": "report", "label": "CONTAR PRA MESTRA", "hint": "Ela manda os ajudantes: EMBOSCADA (+%d ouro se vencer)" % APPRENTICE_AMBUSH_BONUS},
			]
		},
		{
			"id": "lava_stones", "biome": "caldeira", "title": "PEDRAS NO RIO DE LAVA",
			"text": "Pedras chatas boiando num rio de lava. Do outro lado, um baú de obsidiana com a tampa entreaberta.",
			"choices": [
				{"id": "jump", "label": "PULAR PELAS PEDRAS", "hint": "%d%%: +%d ouro  /  %d%%: -%d ouro  /  %d%%: EMBOSCADA" % [_pct(STONES_WIN_CHANCE), STONES_WIN_GOLD, _pct(STONES_LOSS_CHANCE), STONES_LOSS_GOLD, _pct(1.0 - STONES_WIN_CHANCE - STONES_LOSS_CHANCE)]},
				{"id": "skip", "label": "IR EMBORA", "hint": "Segue viagem"},
			]
		},
		{
			"id": "crown_mold", "biome": "caldeira", "title": "O MOLDE DA COROA",
			"text": "Um bloco de pedra cavado em forma de coroa. Uma calha despeja ouro derretido do lado, sem parar.",
			"choices": [
				{"id": "fill", "label": "ENCHER O MOLDE (%d ouro)" % MOLD_FILL_COST, "hint": "Ganha 1 Lei nova", "requires": "gold_%d" % MOLD_FILL_COST},
				{"id": "swap", "label": "MERGULHAR UMA CARTA NO OURO", "hint": "Escolha uma carta sua para trocar por outra da mesma raridade", "requires": "swapcard_0", "pick": "card"},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Segue viagem"},
			]
		},
		{
			"id": "geyser", "biome": "caldeira", "title": "O GÊISER",
			"text": "Um gêiser de vapor e lava que estoura de tempos em tempos. Na beirada da boca, moedas presas na crosta.",
			"choices": [
				{"id": "grab", "label": "PEGAR AS MOEDAS ENTRE UM JATO E OUTRO", "hint": "%d%%: +%d ouro  /  %d%%: -%d ouro" % [_pct(GEYSER_GRAB_CHANCE), GEYSER_GRAB_GOLD, _pct(1.0 - GEYSER_GRAB_CHANCE), GEYSER_GRAB_LOSS]},
				{"id": "plug", "label": "TAMPAR COM UMA PEDRA", "hint": "%d%%: 1 Lei nova  /  %d%%: EMBOSCADA" % [_pct(GEYSER_PLUG_LAW_CHANCE), _pct(1.0 - GEYSER_PLUG_LAW_CHANCE)]},
				{"id": "scavenge", "label": "SECAR AS CARTAS DA PEDRA", "hint": "Escolha 1 entre 3 cartas comuns", "pick": "offer:0:0"},
			]
		},
		{
			"id": "glassblower", "biome": "caldeira", "title": "A VIDREIRA",
			"text": "Uma peça de lenço na cabeça soprando vidro de lava. Na prateleira, cartas com moldura de vidro.",
			"choices": [
				{"id": "buy", "label": "COMPRAR (%d ouro)" % MERCHANT_BUY_COST, "hint": "Escolha 1 entre 3 cartas", "requires": "gold_%d" % MERCHANT_BUY_COST, "pick": "offer:0:3"},
				{"id": "sell", "label": "VENDER UMA CARTA", "hint": "Você escolhe a carta: +%d a +%d ouro, conforme a raridade" % [_sell_value_r(ActionCard.Rarity.COMMON), _sell_value_r(ActionCard.Rarity.LEGENDARY)], "requires": "deck_%d" % MIN_DECK_FOR_SACRIFICE, "pick": "card"},
				{"id": "skip", "label": "RECUSAR", "hint": "Segue viagem"},
			]
		},
		{
			"id": "melted_statue", "biome": "caldeira", "title": "A ESTÁTUA DERRETIDA",
			"text": "A estátua de uma peça coroada, com a metade de baixo escorrida como cera. Tem uma inscrição na base.",
			"choices": [
				{"id": "read", "label": "LER A INSCRIÇÃO INTEIRA", "hint": "Escolha 1 entre 3 cartas raras ou melhores", "pick": "offer:1:3"},
				{"id": "polish", "label": "POLIR A ESTÁTUA", "hint": "+%d ouro" % STATUE_POLISH_GOLD},
				{"id": "crown", "label": "TIRAR A COROA DELA", "hint": "Alguém vigia a estátua: EMBOSCADA (+%d ouro se vencer)" % STATUE_AMBUSH_BONUS},
			]
		},
		{
			"id": "smelter", "biome": "caldeira", "title": "O CALDEIRÃO DE FUNDIÇÃO",
			"text": "Um caldeirão enorme de metal derretido, borbulhando em cima de um buraco de lava. Tudo que cai ali vira lingote.",
			"choices": [
				{"id": "melt", "label": "DERRETER UMA CARTA", "hint": "Você escolhe a carta: vira +%d a +%d ouro (preço cheio)" % [_melt_value_r(ActionCard.Rarity.COMMON), _melt_value_r(ActionCard.Rarity.LEGENDARY)], "requires": "deck_%d" % MIN_DECK_FOR_SACRIFICE, "pick": "card"},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Segue viagem"},
			]
		},
		{
			"id": "ash_altar", "biome": "caldeira", "title": "O ALTAR DAS CINZAS",
			"text": "Um altar de obsidiana coberto de cinza, com marcas de mãos de quem já passou. No meio, uma fresta de lava respira.",
			"choices": [
				{"id": "offer", "label": "OFERECER UMA CARTA", "hint": "Você escolhe uma carta para ganhar 1 Lei nova", "requires": "deck_%d" % MIN_DECK_FOR_SACRIFICE, "pick": "card"},
				{"id": "sweep", "label": "VARRER A CINZA", "hint": "+%d ouro" % ASH_SWEEP_GOLD},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Segue viagem"},
			]
		},
		# ---------------- Costa do Farol ----------------
		{
			"id": "sand_bottle", "biome": "costa", "title": "A GARRAFA NA AREIA",
			"text": "Uma garrafa lacrada meio enterrada na areia, com um papel enrolado dentro. A maré já tentou levar ela duas vezes.",
			"choices": [
				{"id": "open", "label": "QUEBRAR O LACRE", "hint": "Escolha 1 entre 3 cartas (comuns ou raras)", "pick": "offer:0:1"},
				{"id": "throw", "label": "DEVOLVER AO MAR", "hint": "+%d ouro" % BOTTLE_THROW_GOLD},
				{"id": "skip", "label": "DEIXAR ONDE ESTÁ", "hint": "Segue viagem"},
			]
		},
		{
			"id": "capsized_boat", "biome": "costa", "title": "O BARCO VIRADO",
			"text": "Um barco de pesca virado na areia. Lá debaixo, alguém pede ajuda.",
			"choices": [
				{"id": "flip", "label": "DESVIRAR O BARCO", "hint": "%d%%: 1 carta rara ou melhor  /  %d%%: EMBOSCADA" % [_pct(BOAT_GRATEFUL_CHANCE), _pct(1.0 - BOAT_GRATEFUL_CHANCE)]},
				{"id": "net", "label": "LEVAR A REDE E IR EMBORA", "hint": "+%d ouro" % BOAT_NET_GOLD},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Segue viagem"},
			]
		},
		{
			"id": "shallow_wreck", "biome": "costa", "title": "O NAUFRÁGIO RASO",
			"text": "Os restos de um naufrágio perto da areia, com um baú preso entre as tábuas. A maré está subindo.",
			"choices": [
				{"id": "dive", "label": "IR ATÉ O BAÚ AGORA", "hint": "%d%%: +%d ouro  /  %d%%: -%d ouro  /  %d%%: EMBOSCADA" % [_pct(WRECK_WIN_CHANCE), WRECK_WIN_GOLD, _pct(WRECK_LOSS_CHANCE), WRECK_LOSS_GOLD, _pct(1.0 - WRECK_WIN_CHANCE - WRECK_LOSS_CHANCE)]},
				{"id": "wait", "label": "ESPERAR A MARÉ BAIXAR", "hint": "+%d ouro (o que sobrar na areia)" % WRECK_WAIT_GOLD},
				{"id": "skip", "label": "SEGUIR VIAGEM", "hint": "Segue viagem"},
			]
		},
		{
			"id": "lighthouse_inside", "biome": "costa", "title": "O FAROL POR DENTRO",
			"text": "Um farol listrado e apagado. Lá dentro, uma escada em caracol, barris de óleo e o diário de bordo do faroleiro.",
			"choices": [
				{"id": "light", "label": "ACENDER A LÂMPADA", "hint": "%d%%: 1 Lei nova  /  %d%%: EMBOSCADA" % [_pct(LIGHT_LAW_CHANCE), _pct(1.0 - LIGHT_LAW_CHANCE)]},
				{"id": "log", "label": "LER O DIÁRIO DE BORDO", "hint": "Escolha 1 entre 3 cartas (comuns ou raras)", "pick": "offer:0:1"},
				{"id": "oil", "label": "LEVAR O ÓLEO", "hint": "+%d ouro" % LIGHT_OIL_GOLD},
			]
		},
		{
			"id": "crab_realtor", "biome": "costa", "title": "O CARANGUEJO CORRETOR",
			"text": "Um caranguejo de gravata-borboleta, em cima de uma pilha de conchas vazias, cada uma com uma plaquinha de preço.",
			"choices": [
				{"id": "buy", "label": "COMPRAR UMA CONCHA (%d ouro)" % CRAB_BUY_COST, "hint": "Escolha 1 entre 3 cartas comuns", "requires": "gold_%d" % CRAB_BUY_COST, "pick": "offer:0:0"},
				{"id": "haggle", "label": "PECHINCHAR", "hint": "%d%%: 1 carta comum de graça  /  %d%%: -%d ouro" % [_pct(CRAB_HAGGLE_CHANCE), _pct(1.0 - CRAB_HAGGLE_CHANCE), CRAB_HAGGLE_LOSS]},
				{"id": "stomp", "label": "PISAR NA PILHA", "hint": "EMBOSCADA"},
			]
		},
		{
			"id": "sleepy_lifeguard", "biome": "costa", "title": "O SALVA-VIDAS COCHILANDO",
			"text": "Uma cadeira alta de salva-vidas. Lá em cima, alguém ronca embaixo de duas placas que se contradizem.",
			"choices": [
				{"id": "cover", "label": "COBRIR ELE COM O GUARDA-SOL", "hint": "+%d ouro" % GUARD_COVER_GOLD},
				{"id": "wake", "label": "ACORDAR", "hint": "%d%%: 1 carta rara ou melhor  /  %d%%: EMBOSCADA" % [_pct(GUARD_WAKE_CHANCE), _pct(1.0 - GUARD_WAKE_CHANCE)]},
				{"id": "read", "label": "LER AS PLACAS DE NOVO", "hint": "Segue viagem"},
			]
		},
		{
			"id": "tideline_pieces", "biome": "costa", "title": "AS PEÇAS NA LINHA DA MARÉ",
			"text": "Dezenas de discos lisos e sem rosto, meio enterrados onde a maré deixa as algas. Todos virados para o mar.",
			"choices": [
				{"id": "turn", "label": "VIRAR UM DELES", "hint": "Escolha 1 entre 3 cartas raras", "pick": "offer:1:1"},
				{"id": "drag", "label": "LEVAR UM PARA LONGE DA ÁGUA", "hint": "+%d ouro" % TIDE_DRAG_GOLD},
				{"id": "count", "label": "CONTAR QUANTOS SÃO", "hint": "EMBOSCADA"},
			]
		},
		{
			"id": "tide_scribe", "biome": "costa", "title": "O ESCRIBA DA MARÉ BAIXA",
			"text": "Um velho escreve Leis na areia molhada com uma pena de gaivota. A onda apaga, e ele começa de novo.",
			"choices": [
				{"id": "ask", "label": "PEDIR UMA LEI PARA VOCÊ", "hint": "Ganha 1 Lei nova"},
				{"id": "read", "label": "LER A AREIA ANTES DA ONDA", "hint": "+%d ouro" % SCRIBE_READ_GOLD},
				{"id": "erase", "label": "APAGAR COM O PÉ", "hint": "EMBOSCADA"},
			]
		},
		{
			"id": "tide_altar", "biome": "costa", "title": "O ALTAR DA MARÉ",
			"text": "Um altar de pedra coberto de cracas, que a maré cobre e descobre. Ele já não faz Lei nenhuma: só entrega o pedaço que guardou, em troca de uma carta.",
			"choices": [
				{"id": "offer", "label": "OFERECER UMA CARTA", "hint": "Escolha uma carta em troca de 1 Lei nova", "requires": "deck_%d" % MIN_DECK_FOR_SACRIFICE, "pick": "card"},
				{"id": "comb", "label": "CATAR AS CONCHAS DA BASE", "hint": "+%d ouro" % TIDE_ALTAR_GOLD},
			]
		},
		# ---------------- Arquivo das Horas ----------------
		{
			"id": "archive_altar", "biome": "arquivo", "title": "O ALTAR DO ARQUIVO",
			"text": "No meio das estantes, um altar de pedra coberto de fichas e lacres. Ele já não aceita pedidos novos: só entrega o pedaço de Lei que tem arquivado, em troca de uma carta.",
			"choices": [
				{"id": "offer", "label": "OFERECER UMA CARTA", "hint": "Escolha uma carta em troca de 1 Lei nova", "requires": "deck_%d" % MIN_DECK_FOR_SACRIFICE, "pick": "card"},
				{"id": "file", "label": "ORGANIZAR AS FICHAS", "hint": "+%d ouro" % ARCHIVE_ALTAR_GOLD},
			]
		},
		{
			"id": "late_fee", "biome": "arquivo", "title": "A MULTA POR ATRASO",
			"text": "Um fiscal de óculos fundo de garrafa, atrás de um carimbo enorme, diz que você tem um livro atrasado.",
			"choices": [
				{"id": "pay", "label": "PAGAR A MULTA (%d ouro)" % FEE_PAY_COST, "hint": "Escolha 1 entre 3 cartas (comuns ou raras)", "requires": "gold_%d" % FEE_PAY_COST, "pick": "offer:0:1"},
				{"id": "deny", "label": "DIZER QUE NÃO FOI VOCÊ", "hint": "+%d ouro" % FEE_DENY_GOLD},
				{"id": "run", "label": "SAIR CORRENDO", "hint": "EMBOSCADA"},
			]
		},
		{
			"id": "quiet_room", "biome": "arquivo", "title": "A SALA DO SILÊNCIO",
			"text": "Uma sala de leitura com uma placa de SILÊNCIO. O bibliotecário faz \"shh\" para tudo e é a coisa mais barulhenta da sala.",
			"choices": [
				{"id": "tiptoe", "label": "ATRAVESSAR NA PONTA DA BORDA", "hint": "1 carta comum"},
				{"id": "shush", "label": "FAZER \"SHH\" DE VOLTA", "hint": "%d%%: +%d ouro  /  %d%%: EMBOSCADA" % [_pct(QUIET_SHUSH_CHANCE), QUIET_SHUSH_GOLD, _pct(1.0 - QUIET_SHUSH_CHANCE)]},
				{"id": "drop", "label": "DERRUBAR UM LIVRO \"SEM QUERER\"", "hint": "+%d ouro, EMBOSCADA" % QUIET_DROP_GOLD},
			]
		},
		{
			"id": "rejected_section", "biome": "arquivo", "title": "A SEÇÃO DOS RECUSADOS",
			"text": "Um corredor sem fim de papéis carimbados RECUSADO. Um arquivista de capuz guarda cada um com cuidado.",
			"choices": [
				{"id": "read", "label": "LER UM DOS RECUSADOS", "hint": "Escolha 1 entre 3 cartas raras", "pick": "offer:1:1"},
				{"id": "altar", "label": "LEVAR UM ATÉ UM ALTAR", "hint": "+%d ouro" % REJECT_ALTAR_GOLD},
				{"id": "topple", "label": "DERRUBAR A ESTANTE", "hint": "EMBOSCADA"},
			]
		},
		{
			"id": "seer_chapel", "biome": "arquivo", "title": "A CAPELA DE QUEM VIU",
			"text": "Uma capelinha com a estátua de um disco comum. Na plaquinha: ELE VIU. A sombra dela na parede não para quieta.",
			"choices": [
				{"id": "candle", "label": "ACENDER UMA VELA", "hint": "Escolha 1 entre 3 cartas (comuns ou raras)", "pick": "offer:0:1"},
				{"id": "shadow", "label": "OLHAR A SOMBRA NA PAREDE", "hint": "Ganha 1 Lei nova"},
				{"id": "touch", "label": "TOCAR A ESTÁTUA", "hint": "EMBOSCADA"},
			]
		},
		{
			"id": "clock_tower", "biome": "arquivo", "title": "A TORRE DO RELÓGIO",
			"text": "Dentro da torre do relógio, entre engrenagens do tamanho de uma casa, um relojoeiro procura um defeito há séculos.",
			"choices": [
				{"id": "adjust", "label": "AJUSTAR A ENGRENAGEM (%d ouro)" % TOWER_ADJUST_COST, "hint": "1 Lei nova", "requires": "gold_%d" % TOWER_ADJUST_COST},
				{"id": "take", "label": "LEVAR UMA PEÇA DA MÁQUINA", "hint": "%d%%: 1 carta rara ou melhor  /  %d%%: EMBOSCADA" % [_pct(TOWER_TAKE_CHANCE), _pct(1.0 - TOWER_TAKE_CHANCE)]},
				{"id": "stop", "label": "PARAR OS PONTEIROS", "hint": "+%d ouro" % TOWER_STOP_GOLD},
			]
		},
		{
			"id": "chronicler_study", "biome": "arquivo", "title": "O GABINETE DO CRONISTA",
			"text": "Um gabinete apertado atrás de uma porta sem fechadura. Rascunhos por todo lado, e a pena em cima da mesa ainda está molhada.",
			"choices": [
				{"id": "read", "label": "LER O RASCUNHO", "hint": "Escolha 1 entre 3 cartas (comuns ou raras)", "pick": "offer:0:1"},
				{"id": "errata", "label": "CORRIGIR UMA ERRATA", "hint": "Escolha uma Lei para virar outra que você ainda não tem", "requires": "swaplaw_0", "pick": "law"},
				{"id": "quill", "label": "ROUBAR A PENA", "hint": "%d%%: 1 Lei nova  /  %d%%: EMBOSCADA" % [_pct(STUDY_QUILL_CHANCE), _pct(1.0 - STUDY_QUILL_CHANCE)]},
			]
		},
		{
			"id": "blank_book", "biome": "arquivo", "title": "O LIVRO EM BRANCO",
			"text": "Num atril, um livro com todas as páginas em branco. Ele escreve sozinho o nome de uma das suas Leis, e apaga. A letra é de antes de os altares fecharem.",
			"choices": [
				{"id": "swap", "label": "REESCREVER UMA LEI", "hint": "Escolha uma Lei para virar outra que você ainda não tem", "requires": "swaplaw_0", "pick": "law"},
				{"id": "tear", "label": "ARRANCAR AS PÁGINAS", "hint": "Escolha 1 entre 3 cartas comuns", "pick": "offer:0:0"},
				{"id": "skip", "label": "FECHAR O LIVRO", "hint": "Segue viagem"},
			]
		},
		{
			"id": "stopped_clock", "biome": "arquivo", "title": "O RELÓGIO PARADO",
			"text": "Um relógio de pé parado em um minuto para a meia-noite, com o pêndulo suspenso no ar. A chave de dar corda está do lado.",
			"choices": [
				{"id": "wind", "label": "DAR CORDA", "hint": "%d%%: 1 Lei nova  /  %d%%: EMBOSCADA" % [_pct(CLOCK_WIND_LAW_CHANCE), _pct(1.0 - CLOCK_WIND_LAW_CHANCE)]},
				{"id": "set", "label": "ACERTAR OS PONTEIROS", "hint": "+%d ouro" % CLOCK_SET_GOLD},
				{"id": "skip", "label": "NÃO MEXER", "hint": "Segue viagem"},
			]
		},
		{
			"id": "faceless_librarian", "biome": "arquivo", "title": "A BIBLIOTECÁRIA SEM ROSTO",
			"text": "Um balcão de empréstimos no meio das estantes. Alguém atende, mas não tem rosto.",
			"choices": [
				{"id": "borrow", "label": "PEGAR EMPRESTADO (%d ouro)" % LIBRARIAN_BORROW_COST, "hint": "Escolha 1 entre 3 cartas", "requires": "gold_%d" % LIBRARIAN_BORROW_COST, "pick": "offer:0:3"},
				{"id": "return", "label": "DEVOLVER UMA CARTA", "hint": "Você escolhe a carta: +%d a +%d ouro, conforme a raridade" % [_sell_value_r(ActionCard.Rarity.COMMON), _sell_value_r(ActionCard.Rarity.LEGENDARY)], "requires": "deck_%d" % MIN_DECK_FOR_SACRIFICE, "pick": "card"},
				{"id": "skip", "label": "SAIR EM SILÊNCIO", "hint": "Segue viagem"},
			]
		},
	]

func _pick_event() -> Dictionary:
	var all = _build_events()
	if debug_next_event_id != "":
		var want: String = debug_next_event_id
		debug_next_event_id = ""
		for e in all:
			if e["id"] == want:
				return e
	if forced_event_id != "":
		for e in all:
			if e["id"] == forced_event_id:
				return e
	# Cada bioma tem os seus eventos (a floresta é o padrão de quem não declara "biome").
	var biome: String = RunManager.map_biome
	var biome_events = all.filter(func(e): return String(e.get("biome", "floresta")) == biome)
	if SHARED_BIOMES.has(biome):
		biome_events += all.filter(func(e): return SHARED_EVENTS.has(String(e["id"])))
	if biome_events.is_empty():
		biome_events = all
	var seen: Array = RunManager.seen_event_ids
	var pool = biome_events.filter(func(e): return not seen.has(e["id"]))
	if pool.is_empty():
		for e in biome_events:
			seen.erase(e["id"])
		pool = biome_events
	var chosen: Dictionary = pool[randi() % pool.size()]
	seen.append(chosen["id"])
	return chosen

# Escolha disponível? (ouro, tamanho do baralho, cartas que podem subir de raridade).
func _requirement_met(req: String) -> bool:
	if req == "":
		return true
	var parts = req.split("_")
	var kind: String = parts[0]
	var amount: int = int(parts[1])
	match kind:
		"gold":
			return RunManager.gold >= amount
		"deck":
			return RunManager.player_deck.size() >= amount
		"upgradable":
			return RunManager.gold >= amount and not _upgradable_cards().is_empty()
		"swapcard":
			return RunManager.gold >= amount and not RunManager.player_deck.is_empty()
		"swaplaw":
			return RunManager.gold >= amount and not RunManager.active_rules.is_empty()
	return true

func _requirement_text(req: String) -> String:
	var parts = req.split("_")
	match parts[0]:
		"gold": return "Ouro insuficiente"
		"deck": return "Poucas cartas"
		"upgradable": return "Sem carta para melhorar" if int(parts[1]) <= 0 else "Sem ouro ou sem carta para melhorar"
		"swapcard": return "Sem cartas" if int(parts[1]) <= 0 else "Sem ouro ou sem cartas"
		"swaplaw": return "Sem Leis" if int(parts[1]) <= 0 else "Sem ouro ou sem Leis"
	return ""

# ==========================================
# UI
# ==========================================

# A arte dos eventos é pixel art nativa 1280x576 (dithering de 1px): mostrada
# 1:1 pra ficar nítida (reduzir/ampliar com filtro estraga o dithering).
const CHOICE_W: float = 450.0
const ART_SIZE: Vector2 = Vector2(900, 405)
const ART_DIR: String = "res://assets/sprites/events/"
const EVENT_TINTS := {
	"chest": Color("#6b4a2a"), "merchant": Color("#4a3a6b"), "altar": Color("#3f6f8a"),
	"forge": Color("#8a4a2a"), "library": Color("#4a5a7a"), "traveler": Color("#5a6a3a"),
	"camp": Color("#6a3a3a"), "fountain": Color("#3a7a8a"), "mushrooms": Color("#8a3a4a"),
	"hunter": Color("#4a6a3a"), "witch": Color("#5a3a7a"), "monk": Color("#7a6a3a"),
	"mirage": Color("#3a8a9a"), "sarcophagus": Color("#8a7a3a"), "caravan": Color("#8a5a3a"),
	"sphinx": Color("#9a8a5a"), "sandstorm": Color("#a86a3a"), "nomad": Color("#3a5a8a"),
	"relics": Color("#7a5a8a"), "obelisk": Color("#8a8a5a"),
	"scribe": Color("#6a7a5a"), "oasis": Color("#2a8a7a"), "bandits": Color("#8a3a3a"),
	"crystal_vein": Color("#7a4ab0"), "mirror_shard": Color("#4a8aa8"), "echo_miner": Color("#6a5a7a"),
	"sand_bottle": Color("#3a7a9a"), "capsized_boat": Color("#4a6a8a"), "shallow_wreck": Color("#2a6a7a"),
	"blank_book": Color("#7a6a4a"), "stopped_clock": Color("#8a6a2a"), "faceless_librarian": Color("#5a4a3a"),
	"lighthouse_inside": Color("#c4583e"), "clock_tower": Color("#c8962a"), "chronicler_study": Color("#6a4632"),
	"crab_realtor": Color("#d9704a"), "sleepy_lifeguard": Color("#d8a028"), "tideline_pieces": Color("#9a8f70"), "tide_scribe": Color("#b89f6a"),
	"late_fee": Color("#4aa070"), "quiet_room": Color("#7a8a5a"), "rejected_section": Color("#9a3a3a"), "seer_chapel": Color("#4a5568"),
	"ice_altar": Color("#5a9ad0"), "tide_altar": Color("#3f9aa6"), "archive_altar": Color("#b48836"),
	"ore_cart": Color("#8a6a3a"), "echo_chamber": Color("#5a4a9a"), "prospectors": Color("#7a4a3a"), "mirror_altar": Color("#4a9a8a"),
}

func _setup_ui() -> void:
	var canvas = CanvasLayer.new()
	canvas.name = "EventUILayer"
	canvas.layer = 70
	add_child(canvas)

	add_child(BiomeBackground.new())

	hud_bar = HUDBar.new()
	canvas.add_child(hud_bar)
	hud_bar.open_laws_requested.connect(func(): inventory_ui.open_on_tab(InventoryUI.Tab.LAWS))
	hud_bar.open_cards_requested.connect(func(): inventory_ui.open_on_tab(InventoryUI.Tab.CARDS))

	inventory_ui = InventoryUI.new()
	add_child(inventory_ui)
	inventory_ui.setup()

	discard_modal = RuleDiscardModal.new()
	discard_modal.rule_replaced.connect(_on_reward_law_replaced)
	discard_modal.replacement_canceled.connect(_on_reward_law_declined)
	add_child(discard_modal)

	pick_modal = ItemPickModal.new()
	pick_modal.picked.connect(_on_item_picked)
	pick_modal.canceled.connect(_on_pick_canceled)
	add_child(pick_modal)

	rule_tooltip = RuleCardTooltip.new()
	add_child(rule_tooltip)
	card_tooltip = ActionCardTooltip.new()
	add_child(card_tooltip)

	# Centralizado, mas deslocado pra direita pra não ficar sob o HUD lateral.
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(center)
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 470)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(margin)

	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PixelUI.make_pixel_panel(Color(0.09, 0.1, 0.14, 0.97), Color(0.55, 0.4, 0.8), 18))
	margin.add_child(panel)

	var content_box = VBoxContainer.new()
	content_box.add_theme_constant_override("separation", 10)
	content_box.custom_minimum_size = Vector2(ART_SIZE.x + CHOICE_W + 16, 0)
	panel.add_child(content_box)

	var head = HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 18)
	content_box.add_child(head)
	var kicker = Label.new()
	kicker.text = "ENCONTRO"
	kicker.add_theme_font_size_override("font_size", 24)
	kicker.add_theme_color_override("font_color", Color(0.7, 0.55, 0.95))
	head.add_child(kicker)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 46)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	title_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
	title_label.add_theme_constant_override("outline_size", 8)
	head.add_child(title_label)

	# --- Moldura da arte: imagem do evento (ou placeholder) + camadas de efeito ---
	var art_row = HBoxContainer.new()
	art_row.add_theme_constant_override("separation", 16)
	content_box.add_child(art_row)
	art_frame = Control.new()
	art_frame.custom_minimum_size = ART_SIZE
	art_frame.clip_contents = true
	art_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	art_row.add_child(art_frame)
	# Escolhas empilhadas na DIREITA da arte.
	choices_box = VBoxContainer.new()
	choices_box.alignment = BoxContainer.ALIGNMENT_CENTER
	choices_box.custom_minimum_size = Vector2(CHOICE_W, ART_SIZE.y)
	choices_box.add_theme_constant_override("separation", 12)
	art_row.add_child(choices_box)
	art_layer = Control.new()
	art_layer.size = ART_SIZE
	art_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_frame.add_child(art_layer)
	art_layer.draw.connect(_draw_art_placeholder)
	art_rect = TextureRect.new()
	art_rect.size = ART_SIZE
	art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art_rect.stretch_mode = TextureRect.STRETCH_SCALE
	art_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_layer.add_child(art_rect)
	fx = EventFx.new()
	art_layer.add_child(fx)
	fx.coin_arrived.connect(_on_coin_arrived)

	var frame_line = Panel.new()
	frame_line.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fl = StyleBoxFlat.new()
	fl.bg_color = Color(0, 0, 0, 0)
	fl.set_border_width_all(4)
	fl.border_color = Color("#d9a441")
	frame_line.add_theme_stylebox_override("panel", fl)
	art_frame.add_child(frame_line)

	gold_label = Label.new()
	gold_label.position = Vector2(14, 8)
	gold_label.add_theme_font_size_override("font_size", 26)
	gold_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
	gold_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	gold_label.add_theme_constant_override("outline_size", 6)
	art_frame.add_child(gold_label)

	dim_rect = ColorRect.new()
	dim_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim_rect.color = Color(0.05, 0.03, 0.08, 0.6)
	dim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim_rect.modulate.a = 0.0
	art_frame.add_child(dim_rect)

	preview_hbox = HBoxContainer.new()
	preview_hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	preview_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_hbox.add_theme_constant_override("separation", 24)
	preview_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_frame.add_child(preview_hbox)

	# A roleta fica num overlay de tela cheia (fora do quadro da arte, que corta
	# o que passa da borda): assim a placa do resultado aparece inteira.
	luck_overlay = Control.new()
	luck_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	luck_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	luck_overlay.visible = false
	luck_dim = ColorRect.new()
	luck_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	luck_dim.color = Color(0.05, 0.03, 0.08, 0.78)
	luck_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	luck_overlay.add_child(luck_dim)
	wheel = LuckWheel.new()
	wheel.visible = false
	luck_overlay.add_child(wheel)
	canvas.add_child(luck_overlay)

	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color.WHITE
	flash_rect.modulate.a = 0.0
	art_frame.add_child(flash_rect)

	# --- Texto + escolhas ---
	text_label = Label.new()
	text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(ART_SIZE.x + CHOICE_W - 40, 0)
	text_label.add_theme_font_size_override("font_size", 40)
	text_label.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95))
	content_box.add_child(text_label)
	content_box.move_child(text_label, 1)  # texto do evento logo abaixo do título, acima da arte

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(ART_SIZE.x + CHOICE_W - 40, 0)
	status_label.add_theme_font_size_override("font_size", 36)
	status_label.add_theme_color_override("font_color", Color(0.6, 0.95, 0.65))
	status_label.visible = false
	content_box.add_child(status_label)
	content_box.move_child(status_label, 2)

	leave_btn = Button.new()
	leave_btn.text = "SEGUIR VIAGEM"
	leave_btn.custom_minimum_size = Vector2(CHOICE_W, 72)
	leave_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	leave_btn.add_theme_font_size_override("font_size", 32)
	PixelUI.skin_button(leave_btn, Color(0.4, 0.7, 0.9), "", "icone_mapa")
	leave_btn.pressed.connect(_on_leave_pressed)
	leave_btn.visible = false
	# O botão de seguir ocupa a coluna das escolhas (à direita da arte).
	var leave_holder := CenterContainer.new()
	leave_holder.custom_minimum_size = Vector2(CHOICE_W, ART_SIZE.y)
	leave_holder.add_child(leave_btn)
	art_row.add_child(leave_holder)
	leave_holder.visible = false
	leave_btn.visibility_changed.connect(func(): leave_holder.visible = leave_btn.visible)

	panel_ref = panel

func _load_art() -> void:
	var path = ART_DIR + String(event["id"]) + ".png"
	art_rect.texture = load(path) if ResourceLoader.exists(path) else null
	art_has_texture = art_rect.texture != null
	art_layer.queue_redraw()

# Placeholder (até existir assets/sprites/events/<id>.png): bandas na cor do evento.
func _draw_art_placeholder() -> void:
	if art_has_texture or event.is_empty():
		return
	var base: Color = EVENT_TINTS.get(event["id"], Color("#3a2b41"))
	var bands = 12
	for i in range(bands):
		var t = float(i) / bands
		art_layer.draw_rect(Rect2(0, t * ART_SIZE.y, ART_SIZE.x, ART_SIZE.y / bands + 1), base.darkened(0.55).lerp(base.lightened(0.1), t))
	var font = ThemeDB.fallback_font
	art_layer.draw_string(font, Vector2(0, ART_SIZE.y / 2.0 - 10), Loc.t(String(event["title"])), HORIZONTAL_ALIGNMENT_CENTER, ART_SIZE.x, 54, Color(1, 1, 1, 0.22))
	art_layer.draw_string(font, Vector2(0, ART_SIZE.y / 2.0 + 34), Loc.t("[ arte do evento: %s%s.png  -  900x405 ]" % [ART_DIR.trim_prefix("res://"), event["id"]]), HORIZONTAL_ALIGNMENT_CENTER, ART_SIZE.x, 22, Color(1, 1, 1, 0.35))

# Texto longo não pode empurrar o painel para fora da tela: quebra em linhas
# na largura do painel e, se ainda passar de MAX_TEXT_H, reduz a fonte aos poucos.
const MAX_TEXT_H: float = 190.0
const MIN_TEXT_FONT: int = 22
func _set_fit_text(label: Label, text: String, base_size: int) -> void:
	# Quebra de linha manual (o autowrap do Label crescia o painel além da tela
	# com texto longo trocado em tempo de execução).
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var width: float = label.custom_minimum_size.x
	var font: Font = label.get_theme_font("font")
	var font_size := base_size
	var wrapped := _wrap_text(font, text, width, font_size)
	while font_size > MIN_TEXT_FONT and font.get_multiline_string_size(Loc.t(wrapped), HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).y > MAX_TEXT_H:
		font_size -= 2
		wrapped = _wrap_text(font, text, width, font_size)
	label.add_theme_font_size_override("font_size", font_size)
	label.text = wrapped

func _wrap_text(font: Font, text: String, width: float, font_size: int) -> String:
	var out: Array[String] = []
	for para in text.split("\n"):
		var line := ""
		for word in para.split(" "):
			var trial := word if line == "" else line + " " + word
			if line != "" and font.get_string_size(Loc.t(trial), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
				out.append(line)
				line = word
			else:
				line = trial
		out.append(line)
	return "\n".join(out)

func _show_event() -> void:
	title_label.text = event["title"]
	_set_fit_text(text_label, event["text"], 40)
	text_label.visible = true
	status_label.text = ""
	status_label.visible = false
	_load_art()
	_refresh_gold_label()
	fx.setup(String(event.get("biome", "floresta")), String(event["id"]), EVENT_TINTS.get(event["id"], Color("#d9a441")), ART_SIZE)

	for child in choices_box.get_children():
		child.queue_free()
	var n: int = event["choices"].size()
	for choice in event["choices"]:
		var req: String = choice.get("requires", "")
		var available = _requirement_met(req)
		var btn = Button.new()
		btn.text = "%s\n%s" % [choice["label"], choice["hint"] if available else _requirement_text(req)]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(CHOICE_W, 0 if n > 3 else 140)
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 34)
		PixelUI.skin_button(btn, _choice_color(choice["id"], String(choice.get("hint", ""))))
		btn.disabled = not available
		btn.pressed.connect(_on_choice_pressed.bind(choice["id"]))
		choices_box.add_child(btn)

# Cor do botão da escolha. Vale primeiro o que a dica promete, para todo evento seguir a
# mesma regra: EMBOSCADA garantida = vermelho; sorte (dica com %) = laranja.
func _choice_color(choice_id: String, hint: String = "") -> Color:
	var hu: String = hint.to_upper()
	if hu.contains("EMBOSCADA") and not hu.contains("%"):
		return Color(0.85, 0.35, 0.35)
	if hu.contains("%"):
		return Color(0.9, 0.5, 0.3)
	match choice_id:
		"skip": return Color(0.45, 0.45, 0.5)
		"pry", "tome", "rob", "search", "eat", "potion", "drink", "wish", "run", "open", "time", "shadow", "cross", "mix", "light", "descend", "pack", "soak", "follow", "ride", "ring", "fish", "jump", "egg", "grab", "plug", "flip", "dive", "wind": return Color(0.9, 0.5, 0.3)
		"setup", "challenge", "hit", "deny", "report", "crown", "tear", "mixed": return Color(0.85, 0.35, 0.35)
		_: return Color(0.4, 0.85, 0.5)

func _refresh_gold_label() -> void:
	gold_label.text = "Ouro: %d" % RunManager.gold
	if hud_bar != null:
		hud_bar.update_gold()
		hud_bar.refresh_cards_inventory_count()

# ==========================================
# SORTE (roleta)
# ==========================================

# Escolhas de sorte -> fatias da roleta (a ordem define o sorteio cumulativo).
func _luck_segments(event_id: String, choice_id: String) -> Array:
	match event_id + "." + choice_id:
		"chest.pry":
			return [
				{"key": "win", "chance": CHEST_WIN_CHANCE, "label": "+%d OURO" % CHEST_WIN_GOLD, "kind": "good"},
				{"key": "needle", "chance": CHEST_NEEDLE_CHANCE, "label": "-%d OURO" % CHEST_LOSS_GOLD, "kind": "bad"},
				{"key": "ambush", "chance": 1.0 - CHEST_WIN_CHANCE - CHEST_NEEDLE_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"library.tome":
			return [
				{"key": "epic", "chance": TOME_CHANCE, "label": "CARTA ÉPICA", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - TOME_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"traveler.rob":
			return [
				{"key": "win", "chance": TRAVELER_ROB_CHANCE, "label": "+%d OURO" % TRAVELER_ROB_GOLD, "kind": "good"},
				{"key": "loss", "chance": TRAVELER_ROB_LOSS_CHANCE, "label": "-%d OURO" % TRAVELER_ROB_LOSS, "kind": "bad"},
				{"key": "ambush", "chance": 1.0 - TRAVELER_ROB_CHANCE - TRAVELER_ROB_LOSS_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"camp.search":
			return [
				{"key": "card", "chance": CAMP_SEARCH_CHANCE, "label": "CARTA", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - CAMP_SEARCH_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"fountain.drink":
			return [
				{"key": "card", "chance": FOUNTAIN_DRINK_CARD_CHANCE, "label": "CARTA", "kind": "good"},
				{"key": "thirst", "chance": 1.0 - FOUNTAIN_DRINK_CARD_CHANCE, "label": "-%d OURO" % FOUNTAIN_THIRST_LOSS, "kind": "bad"},
			]
		"fountain.wish":
			return [
				{"key": "win", "chance": FOUNTAIN_WISH_CHANCE, "label": "+%d OURO" % FOUNTAIN_WISH_GOLD, "kind": "good"},
				{"key": "none", "chance": 1.0 - FOUNTAIN_WISH_CHANCE, "label": "NADA", "kind": "bad"},
			]
		"mushrooms.eat":
			return [
				{"key": "win", "chance": MUSHROOM_WIN_CHANCE, "label": "+%d OURO" % MUSHROOM_WIN_GOLD, "kind": "good"},
				{"key": "loss", "chance": 1.0 - MUSHROOM_WIN_CHANCE, "label": "-%d OURO" % MUSHROOM_LOSS_GOLD, "kind": "bad"},
			]
		"witch.potion":
			return [
				{"key": "card", "chance": WITCH_CARD_CHANCE, "label": "CARTA RARA", "kind": "good"},
				{"key": "loss", "chance": WITCH_LOSS_CHANCE, "label": "PERDE CARTA", "kind": "bad"},
				{"key": "gold", "chance": 1.0 - WITCH_CARD_CHANCE - WITCH_LOSS_CHANCE, "label": "+%d OURO" % WITCH_GOLD, "kind": "good"},
			]
		"mirage.run":
			return [
				{"key": "oasis", "chance": MIRAGE_OASIS_CHANCE, "label": "CARTA", "kind": "good"},
				{"key": "thirst", "chance": MIRAGE_THIRST_CHANCE, "label": "-%d OURO" % MIRAGE_THIRST_LOSS, "kind": "bad"},
				{"key": "ruin", "chance": 1.0 - MIRAGE_OASIS_CHANCE - MIRAGE_THIRST_CHANCE, "label": "+%d OURO" % MIRAGE_RUIN_GOLD, "kind": "good"},
			]
		"sarcophagus.open":
			return [
				{"key": "card", "chance": SARC_CARD_CHANCE, "label": "CARTA RARA", "kind": "good"},
				{"key": "curse", "chance": SARC_CURSE_CHANCE, "label": "-%d OURO" % SARC_CURSE_GOLD, "kind": "bad"},
				{"key": "ambush", "chance": 1.0 - SARC_CARD_CHANCE - SARC_CURSE_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"sphinx.time":
			return [
				{"key": "law", "chance": SPHINX_LAW_CHANCE, "label": "NOVA LEI", "kind": "good"},
				{"key": "wrong", "chance": 1.0 - SPHINX_LAW_CHANCE, "label": "-%d OURO" % SPHINX_WRONG_LOSS, "kind": "bad"},
			]
		"sphinx.shadow":
			return [
				{"key": "card", "chance": SPHINX_SHADOW_CARD_CHANCE, "label": "CARTA RARA", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - SPHINX_SHADOW_CARD_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"oasis.drink":
			return [
				{"key": "card", "chance": OASIS_DRINK_CARD_CHANCE, "label": "CARTA", "kind": "good"},
				{"key": "fever", "chance": 1.0 - OASIS_DRINK_CARD_CHANCE, "label": "-%d OURO" % OASIS_FEVER_LOSS, "kind": "bad"},
			]
		"oasis.wish":
			return [
				{"key": "win", "chance": OASIS_WISH_CHANCE, "label": "+%d OURO" % OASIS_WISH_GOLD, "kind": "good"},
				{"key": "none", "chance": 1.0 - OASIS_WISH_CHANCE, "label": "NADA", "kind": "bad"},
			]
		"bandits.search":
			return [
				{"key": "card", "chance": BANDITS_SEARCH_CHANCE, "label": "CARTA", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - BANDITS_SEARCH_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"crystal_vein.pry":
			return [
				{"key": "win", "chance": VEIN_WIN_CHANCE, "label": "+%d OURO" % VEIN_WIN_GOLD, "kind": "good"},
				{"key": "loss", "chance": VEIN_LOSS_CHANCE, "label": "-%d OURO" % VEIN_LOSS_GOLD, "kind": "bad"},
				{"key": "ambush", "chance": 1.0 - VEIN_WIN_CHANCE - VEIN_LOSS_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"mirror_shard.gaze":
			return [
				{"key": "card", "chance": SHARD_CARD_CHANCE, "label": "CARTA RARA", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - SHARD_CARD_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"ore_cart.brake":
			return [
				{"key": "win", "chance": CART_WIN_CHANCE, "label": "+%d OURO" % CART_WIN_GOLD, "kind": "good"},
				{"key": "loss", "chance": CART_LOSS_CHANCE, "label": "-%d OURO" % CART_LOSS_GOLD, "kind": "bad"},
				{"key": "ambush", "chance": 1.0 - CART_WIN_CHANCE - CART_LOSS_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"echo_chamber.shout":
			return [
				{"key": "law", "chance": ECHO_LAW_CHANCE, "label": "NOVA LEI", "kind": "good"},
				{"key": "wrong", "chance": 1.0 - ECHO_LAW_CHANCE, "label": "-%d OURO" % ECHO_WRONG_LOSS, "kind": "bad"},
			]
		"echo_chamber.whisper":
			return [
				{"key": "card", "chance": ECHO_WHISPER_CARD_CHANCE, "label": "CARTA RARA", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - ECHO_WHISPER_CARD_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"prospectors.search":
			return [
				{"key": "card", "chance": PROSPECT_SEARCH_CHANCE, "label": "CARTA", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - PROSPECT_SEARCH_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"sandstorm.cross":
			return [
				{"key": "win", "chance": STORM_WIN_CHANCE, "label": "+%d OURO" % STORM_WIN_GOLD, "kind": "good"},
				{"key": "loss", "chance": STORM_LOSS_CHANCE, "label": "-%d OURO" % STORM_LOSS_GOLD, "kind": "bad"},
				{"key": "ambush", "chance": 1.0 - STORM_WIN_CHANCE - STORM_LOSS_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"notice_board.mix":
			return [
				{"key": "card", "chance": NOTICE_MIX_CARD_CHANCE, "label": "CARTA RARA", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - NOTICE_MIX_CARD_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"expedition_camp.pack":
			return [
				{"key": "loot", "chance": EXPED_PACK_CHANCE, "label": "OURO + CARTA", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - EXPED_PACK_CHANCE, "label": "NEVASCA", "kind": "danger"},
			]
		"hot_spring.soak":
			return [
				{"key": "card", "chance": SPRING_SOAK_CHANCE, "label": "CARTA", "kind": "good"},
				{"key": "loss", "chance": 1.0 - SPRING_SOAK_CHANCE, "label": "-%d OURO" % SPRING_SOAK_LOSS, "kind": "bad"},
			]
		"hot_spring.wish":
			return [
				{"key": "win", "chance": SPRING_WISH_CHANCE, "label": "+%d OURO" % SPRING_WISH_GOLD, "kind": "good"},
				{"key": "none", "chance": 1.0 - SPRING_WISH_CHANCE, "label": "NADA", "kind": "bad"},
			]
		"cable_car.ride":
			return [
				{"key": "win", "chance": CABLE_WIN_CHANCE, "label": "+%d OURO" % CABLE_WIN_GOLD, "kind": "good"},
				{"key": "loss", "chance": CABLE_LOSS_CHANCE, "label": "-%d OURO" % CABLE_LOSS_GOLD, "kind": "bad"},
				{"key": "ambush", "chance": 1.0 - CABLE_WIN_CHANCE - CABLE_LOSS_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"mountain_bell.ring":
			return [
				{"key": "law", "chance": BELL_LAW_CHANCE, "label": "NOVA LEI", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - BELL_LAW_CHANCE, "label": "AVALANCHE", "kind": "danger"},
			]
		"ice_fishing.fish":
			return [
				{"key": "card", "chance": FISH_CARD_CHANCE, "label": "CARTA", "kind": "good"},
				{"key": "gold", "chance": 1.0 - FISH_CARD_CHANCE, "label": "+%d OURO" % FISH_GOLD, "kind": "good"},
			]
		"lava_stones.jump":
			return [
				{"key": "win", "chance": STONES_WIN_CHANCE, "label": "+%d OURO" % STONES_WIN_GOLD, "kind": "good"},
				{"key": "loss", "chance": STONES_LOSS_CHANCE, "label": "-%d OURO" % STONES_LOSS_GOLD, "kind": "bad"},
				{"key": "ambush", "chance": 1.0 - STONES_WIN_CHANCE - STONES_LOSS_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"geyser.grab":
			return [
				{"key": "win", "chance": GEYSER_GRAB_CHANCE, "label": "+%d OURO" % GEYSER_GRAB_GOLD, "kind": "good"},
				{"key": "loss", "chance": 1.0 - GEYSER_GRAB_CHANCE, "label": "-%d OURO" % GEYSER_GRAB_LOSS, "kind": "bad"},
			]
		"geyser.plug":
			return [
				{"key": "law", "chance": GEYSER_PLUG_LAW_CHANCE, "label": "NOVA LEI", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - GEYSER_PLUG_LAW_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"capsized_boat.flip":
			return [
				{"key": "card", "chance": BOAT_GRATEFUL_CHANCE, "label": "CARTA", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - BOAT_GRATEFUL_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"shallow_wreck.dive":
			return [
				{"key": "win", "chance": WRECK_WIN_CHANCE, "label": "+%d OURO" % WRECK_WIN_GOLD, "kind": "good"},
				{"key": "loss", "chance": WRECK_LOSS_CHANCE, "label": "-%d OURO" % WRECK_LOSS_GOLD, "kind": "bad"},
				{"key": "ambush", "chance": 1.0 - WRECK_WIN_CHANCE - WRECK_LOSS_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"crab_realtor.haggle":
			return [
				{"key": "card", "chance": CRAB_HAGGLE_CHANCE, "label": "DE GRAÇA", "kind": "good"},
				{"key": "loss", "chance": 1.0 - CRAB_HAGGLE_CHANCE, "label": "-OURO", "kind": "bad"},
			]
		"sleepy_lifeguard.wake":
			return [
				{"key": "card", "chance": GUARD_WAKE_CHANCE, "label": "CARTA RARA", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - GUARD_WAKE_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"quiet_room.shush":
			return [
				{"key": "gold", "chance": QUIET_SHUSH_CHANCE, "label": "OURO", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - QUIET_SHUSH_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"lighthouse_inside.light":
			return [
				{"key": "law", "chance": LIGHT_LAW_CHANCE, "label": "NOVA LEI", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - LIGHT_LAW_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"clock_tower.take":
			return [
				{"key": "card", "chance": TOWER_TAKE_CHANCE, "label": "CARTA RARA", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - TOWER_TAKE_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"chronicler_study.quill":
			return [
				{"key": "law", "chance": STUDY_QUILL_CHANCE, "label": "NOVA LEI", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - STUDY_QUILL_CHANCE, "label": "EMBOSCADA", "kind": "danger"},
			]
		"stopped_clock.wind":
			return [
				{"key": "law", "chance": CLOCK_WIND_LAW_CHANCE, "label": "NOVA LEI", "kind": "good"},
				{"key": "ambush", "chance": 1.0 - CLOCK_WIND_LAW_CHANCE, "label": "MEIA-NOITE", "kind": "danger"},
			]
	return []

# Sorteia a fatia (usa _roll(), então forced_roll continua valendo nos testes).
func _pick_outcome(segments: Array) -> String:
	var r: float = _roll()
	var acc := 0.0
	for s in segments:
		acc += float(s["chance"])
		if r < acc:
			return s["key"]
	return segments[segments.size() - 1]["key"]

func _choice_def(choice_id: String) -> Dictionary:
	for c in event.get("choices", []):
		if c["id"] == choice_id:
			return c
	return {}

# Abre a escolha da carta/Lei antes de resolver; devolve true se abriu.
func _open_pick(choice_id: String) -> bool:
	var pick: String = String(_choice_def(choice_id).get("pick", ""))
	if pick == "" or TutorialManager.is_active:
		return false
	var label: String = String(_choice_def(choice_id).get("label", ""))
	label = label.split(" (")[0]
	_pending_pick_choice = choice_id
	match pick:
		"card":
			pick_modal.present(label, "Escolha a carta do seu baralho.", RunManager.player_deck.duplicate(), Color(0.95, 0.75, 0.35))
		"upgradable":
			pick_modal.present(label, "Escolha a carta que vai subir de raridade.", _upgradable_cards(), Color(1.0, 0.55, 0.25))
		"law":
			pick_modal.present(label, "Escolha a Lei que vai ser reescrita.", RunManager.active_rules.duplicate(), Color(0.72, 0.55, 1.0))
		_:
			if pick.begins_with("offer"):
				var p = pick.split(":")
				pick_modal.present(label, "Escolha 1 carta. As outras ficam.", _offer_cards(int(p[1]), int(p[2]), 3), Color(0.5, 0.95, 0.6), true)
			else:
				_pending_pick_choice = ""
				return false
	return true

# 3 cartas diferentes entre si (por id) na faixa de raridade.
func _offer_cards(min_r: int, max_r: int, n: int) -> Array:
	var out: Array = []
	var ids: Array = []
	var tries: int = 0
	while out.size() < n and tries < 40:
		tries += 1
		var c: ActionCard = _random_card(min_r, max_r)
		if ids.has(c.id) and tries < 30:
			continue
		ids.append(c.id)
		out.append(c)
	return out

func _on_item_picked(item) -> void:
	var cid: String = _pending_pick_choice
	_pending_pick_choice = ""
	_picked_offer = String(_choice_def(cid).get("pick", "")).begins_with("offer")
	if item is RuleCard:
		picked_law = item as RuleCard
	elif item is ActionCard:
		picked_card = item as ActionCard
	_on_choice_pressed(cid, true)

func _on_pick_canceled() -> void:
	_pending_pick_choice = ""
	_beat_done = false
	picked_card = null
	picked_law = null
	if stage != null:
		_show_stage_choices()
	else:
		choices_box.visible = true

func _on_choice_pressed(choice_id: String, picked: bool = false) -> void:
	if resolved or _beat_busy:
		return
	# "Escolha 1 de 3": a narração da opção vem ANTES da escolha (ex.: "Qual é a carta?").
	if not picked and stage != null and not _beat_done and String(_choice_def(choice_id).get("pick", "")).begins_with("offer") \
			and not TutorialManager.is_active:
		_beat_busy = true
		await stage.play_choice(event["id"], choice_id, false)
		# dá tempo de ler a narração antes da janela de escolha cobrir a cena
		while is_inside_tree() and stage._typing:
			await get_tree().process_frame
		_beat_busy = false
		if not is_inside_tree():
			return
		_beat_done = true
	if not picked and _open_pick(choice_id):
		return
	resolved = true
	_luck_played = false
	_last_kind = ""
	choices_box.visible = false
	for child in preview_hbox.get_children():
		child.queue_free()
	if stage != null:
		_stage_choice(choice_id)
		return
	var segments = _luck_segments(event["id"], choice_id)
	if segments.is_empty():
		_finish_choice(choice_id, "")
		return
	var outcome = _pick_outcome(segments)
	if skip_animations:
		_finish_choice(choice_id, outcome)
		return
	_play_luck(choice_id, segments, outcome)

func _play_luck(choice_id: String, segments: Array, outcome: String) -> void:
	text_label.text = "A sorte está lançada..."
	text_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	var dim_tween = create_tween()
	dim_tween.tween_property(dim_rect, "modulate:a", 1.0, 0.25)
	wheel.setup(segments)
	var vp_size := get_viewport().get_visible_rect().size
	wheel.position = ((vp_size - wheel.size) / 2.0).floor()
	luck_dim.modulate.a = 0.0
	luck_overlay.visible = true
	create_tween().tween_property(luck_dim, "modulate:a", 1.0, 0.25)
	wheel.visible = true
	wheel.scale = Vector2.ONE * 0.2
	wheel.pivot_offset = wheel.size / 2.0
	var pop = create_tween()
	pop.tween_property(wheel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await pop.finished
	luck_spinning = true
	wheel.spin_to(outcome)
	await wheel.finished
	luck_spinning = false
	var kind: String = "neutral"
	for s in segments:
		if s["key"] == outcome:
			kind = s.get("kind", "neutral")
	_luck_played = true
	_last_kind = kind
	_impact(kind)
	await get_tree().create_timer(0.5).timeout
	var out = create_tween()
	out.set_parallel(true)
	out.tween_property(wheel, "scale", Vector2.ONE * 0.2, 0.25)
	out.tween_property(wheel, "modulate:a", 0.0, 0.25)
	out.tween_property(luck_dim, "modulate:a", 0.0, 0.25)
	await out.finished
	luck_overlay.visible = false
	wheel.visible = false
	wheel.modulate.a = 1.0
	text_label.remove_theme_color_override("font_color")
	text_label.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95))
	_finish_choice(choice_id, outcome)

# Flash colorido + tremor da arte conforme o tipo do desfecho.
func _impact(kind: String) -> void:
	var col: Color = LuckWheel.KIND_COLORS.get(kind, Color.WHITE)
	flash_rect.color = col.lightened(0.3)
	var f = create_tween()
	f.tween_property(flash_rect, "modulate:a", 0.55 if kind == "danger" else 0.35, 0.05)
	f.tween_property(flash_rect, "modulate:a", 0.0, 0.5)
	var amp: float = 16.0 if kind == "danger" else (8.0 if kind == "bad" else 4.0)
	var s = create_tween()
	for i in range(8):
		s.tween_property(art_layer, "position", Vector2(randf_range(-amp, amp), randf_range(-amp, amp)) * (1.0 - i / 8.0), 0.04)
	s.tween_property(art_layer, "position", Vector2.ZERO, 0.04)

func _input(e: InputEvent) -> void:
	if luck_spinning and e is InputEventMouseButton and e.pressed:
		wheel.skip()

func _finish_choice(choice_id: String, outcome: String) -> void:
	var gold_before: int = RunManager.gold
	var deck_before: int = RunManager.player_deck.size()
	var laws_before: int = RunManager.active_rules.size()
	_set_fit_text(status_label, _resolve(event["id"], choice_id, outcome), 40)
	_react(RunManager.gold - gold_before,
		RunManager.player_deck.size() > deck_before or RunManager.active_rules.size() > laws_before or (choice_id != "skip" and not preview_hbox.get_children().is_empty() and RunManager.player_deck.size() >= deck_before),
		pending_ambush_kind != "")
	text_label.visible = false
	status_label.visible = true
	_refresh_gold_label()
	if not preview_hbox.get_children().is_empty():
		dim_rect.modulate.a = 1.0
	else:
		dim_rect.modulate.a = 0.0
	leave_btn.visible = true
	if pending_ambush_kind != "":
		leave_btn.text = "LUTAR!"
		status_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45) if pending_ambush_kind == "ambushed" else Color(0.6, 0.95, 0.65))
		PixelUI.skin_button(leave_btn, Color(0.9, 0.3, 0.3), "", "icone_mapa")

# ==========================================
# ENTRADA E REAÇÕES (efeitos de cena)
# ==========================================

# Entrada: cortina que abre, zoom lento da arte e título carimbado.
func _intro() -> void:
	if skip_animations or art_rect == null:
		return
	# Cortina: duas metades escuras que se abrem.
	var curtain_col := Color(0.04, 0.03, 0.07, 1.0)
	var left := ColorRect.new()
	left.color = curtain_col
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.size = Vector2(ART_SIZE.x / 2.0 + 2.0, ART_SIZE.y)
	var right := ColorRect.new()
	right.color = curtain_col
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.size = Vector2(ART_SIZE.x / 2.0 + 2.0, ART_SIZE.y)
	right.position = Vector2(ART_SIZE.x / 2.0 - 2.0, 0)
	art_frame.add_child(left)
	art_frame.add_child(right)
	var ct := create_tween().set_parallel(true)
	ct.tween_property(left, "position:x", -ART_SIZE.x / 2.0 - 4.0, 0.75).set_delay(0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	ct.tween_property(right, "position:x", ART_SIZE.x + 4.0, 0.75).set_delay(0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	ct.finished.connect(func():
		left.queue_free()
		right.queue_free())
	# Zoom lento: começa perto e se afasta devagar.
	_kb_scale = 1.15
	create_tween().tween_property(self, "_kb_scale", 1.05, 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# Título carimbado.
	title_label.modulate.a = 0.0
	await get_tree().process_frame
	if not is_inside_tree():
		return
	title_label.pivot_offset = title_label.size / 2.0
	title_label.scale = Vector2.ONE * 2.6
	var st := create_tween().set_parallel(true)
	st.tween_property(title_label, "modulate:a", 1.0, 0.12).set_delay(0.35)
	st.tween_property(title_label, "scale", Vector2.ONE, 0.22).set_delay(0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.57).timeout
	if not is_inside_tree():
		return
	# Impacto do carimbo: tremor curto, anel de poeira e brilho no objeto.
	var sh := create_tween()
	for i in range(5):
		sh.tween_property(art_layer, "position", Vector2(randf_range(-5, 5), randf_range(-4, 4)) * (1.0 - i / 5.0), 0.03)
	sh.tween_property(art_layer, "position", Vector2.ZERO, 0.03)
	fx.ring(Color(1.0, 0.85, 0.3, 0.8), Vector2(ART_SIZE.x / 2.0, 30.0))
	fx.boost_glow(1.6)

func _on_coin_arrived() -> void:
	if gold_label == null:
		return
	gold_label.pivot_offset = Vector2(40, 14)
	gold_label.scale = Vector2.ONE * 1.35
	create_tween().tween_property(gold_label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# Reação da cena ao desfecho: moedas, brilho dourado, perigo ou maldição.
func _react(gold_delta: int, gained: bool, ambush: bool) -> void:
	if skip_animations or fx == null:
		return
	if ambush:
		fx.pulse_danger()
		fx.ring(Color(0.95, 0.25, 0.2))
		if not _luck_played:
			_flash_color(Color(1.0, 0.3, 0.25), 0.5)
			_shake(14.0)
		return
	if _last_kind == "bad":
		# Maldição/perda: a cena escurece e solta fumaça roxa.
		fx.curse_smoke(30)
		fx.pulse_danger()
		var dk := create_tween()
		flash_rect.color = Color(0.02, 0.0, 0.05)
		dk.tween_property(flash_rect, "modulate:a", 0.78, 0.2)
		dk.tween_interval(0.35)
		dk.tween_property(flash_rect, "modulate:a", 0.0, 1.0)
		_shake(7.0)
		return
	if gold_delta > 0:
		fx.burst_coins(clampi(6 + gold_delta, 8, 26))
		fx.boost_glow(1.8)
		_flash_color(Color(1.0, 0.85, 0.3), 0.3)
	if gained:
		fx.burst_sparkles(24)
		fx.ring()
		fx.boost_glow(2.4)
		_flash_color(Color(1.0, 0.92, 0.55), 0.55)

func _flash_color(col: Color, peak: float) -> void:
	flash_rect.color = col
	var f := create_tween()
	f.tween_property(flash_rect, "modulate:a", peak, 0.06)
	f.tween_property(flash_rect, "modulate:a", 0.0, 0.7)

func _shake(amp: float) -> void:
	var s := create_tween()
	for i in range(10):
		s.tween_property(art_layer, "position", Vector2(randf_range(-amp, amp), randf_range(-amp, amp)) * (1.0 - i / 10.0), 0.04)
	s.tween_property(art_layer, "position", Vector2.ZERO, 0.04)

# ==========================================
# RESOLUÇÃO
# ==========================================

# Devolve o texto do desfecho; cartas/Leis envolvidas aparecem em preview_hbox.
func _resolve(event_id: String, choice_id: String, outcome: String = "") -> String:
	if choice_id == "skip":
		return "Você segue seu caminho."
	if choice_id == "scavenge":
		var found_msg: String = _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.COMMON), "ENCONTRADA")
		var scav_txt: String = SCAVENGE_TEXT.get(event_id, "Você procura com calma e acha uma carta perdida.")
		if scav_txt == "":
			# a narração da escolha já contou a cena: só avisa se o baralho estava cheio
			return "" if found_msg == GOT_CARD_MSG else found_msg
		return "%s %s" % [scav_txt, found_msg]
	match event_id:
		"chest":
			if outcome == "win":
				RunManager.add_gold(CHEST_WIN_GOLD)
				return "A tranca estala e a tampa cede: +%d de ouro." % CHEST_WIN_GOLD
			if outcome == "needle":
				return "Uma farpa de ferro da tranca racha a sua borda. O remendo custa %d de ouro." % _lose_gold(CHEST_LOSS_GOLD)
			return _start_ambush("ambushed", CHEST_AMBUSH_BONUS, "O estalo ecoa pela mata. O dono do cofre voltou, e trouxe amigos.")
		"merchant":
			if choice_id == "buy":
				RunManager.spend_gold(MERCHANT_BUY_COST)
				return "Ele tira uma carta de dentro do capuz (-%d de ouro). %s" % [MERCHANT_BUY_COST, _give_card(_offer_or_random(ActionCard.Rarity.COMMON), "RECEBIDA")]
			var lost = _take_chosen_card()
			if lost != null:
				var sell_gold: int = _sell_value(lost)
				RunManager.add_gold(sell_gold)
				preview_hbox.add_child(_labeled_card_visual("VENDIDA", lost, Color(1.0, 0.6, 0.6, 0.8)))
				return "Ele olha a carta contra a luz da lanterna e paga %d de ouro." % sell_gold
			return "Ele olha suas cartas e devolve todas: \"Isso eu já tenho.\""
		"altar":
			if choice_id == "pray":
				RunManager.add_gold(ALTAR_PRAYER_GOLD)
				return "Quando a runa se apaga, você nota moedas entre as pedras, deixadas por quem passou antes: +%d de ouro." % ALTAR_PRAYER_GOLD
			var offered = _take_chosen_card()
			if offered != null:
				preview_hbox.add_child(_labeled_card_visual("OFERECIDA", offered, Color(1.0, 0.6, 0.6, 0.8)))
			return "A runa engole a carta e devolve o pedaço de Lei que guardava. %s" % _give_random_law()
		"forge":
			if choice_id == "help":
				RunManager.add_gold(FORGE_HELP_GOLD)
				return "Você pula no fole até a brasa ficar branca. Ele paga o trabalho: +%d de ouro." % FORGE_HELP_GOLD
			return _forge_card()
		"library":
			if choice_id == "read":
				return _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "ENCONTRADA")
			if outcome == "epic":
				return "As correntes caem sozinhas e o tomo se abre numa carta que ninguém via há séculos. %s" % _give_card(_offer_or_random(ActionCard.Rarity.EPIC), "ENCONTRADA")
			return _start_ambush("ambushed", TOME_AMBUSH_BONUS, "As correntes se arrastam pelo salão. Os guardiões da biblioteca acordaram, e não gostam de visita.")
		"traveler":
			if choice_id == "help":
				RunManager.spend_gold(TRAVELER_HELP_COST)
				return "Ele remenda a borda, respira fundo e tira da bolsa o melhor que tinha. %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE), "PRESENTE")
			if outcome == "win":
				RunManager.add_gold(TRAVELER_ROB_GOLD)
				return "Ele desmaia de novo antes de perceber. Você sai com +%d de ouro." % TRAVELER_ROB_GOLD
			if outcome == "loss":
				return "Ele não estava tão fraco assim: um tranco, e você foge deixando %d de ouro pra trás." % _lose_gold(TRAVELER_ROB_LOSS)
			return _start_ambush("ambushed", TRAVELER_AMBUSH_BONUS, "Ele assobia, mostrando que era uma armadilha. O bando dele sai do mato.")
		"camp":
			if choice_id == "setup":
				return _start_ambush("setup", CAMP_SETUP_BONUS, "Você se esconde atrás de uma barraca. Quando o bando volta, quem pega de surpresa é você.")
			if outcome == "card":
				return _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "ENCONTRADA")
			return _start_ambush("ambushed", CAMP_SEARCH_AMBUSH_BONUS, "Você aciona sem querer uma corda que toca um sino. O bando volta correndo.")
		"fountain":
			if choice_id == "drink":
				if outcome == "card":
					return "A água fria lava a poeira da sua borda, e uma carta do fundo sobe junto com você. %s" % _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "ENCONTRADA")
				return "A fonte é mais funda do que parece. Quando você consegue sair, %d de ouro ficaram lá embaixo." % _lose_gold(FOUNTAIN_THIRST_LOSS)
			RunManager.spend_gold(FOUNTAIN_WISH_COST)
			if outcome == "win":
				RunManager.add_gold(FOUNTAIN_WISH_GOLD)
				return "A água brilha e devolve mais do que você jogou: +%d de ouro." % FOUNTAIN_WISH_GOLD
			return "A moeda afunda e a água volta a ficar parada. Nada aconteceu (-%d de ouro)." % FOUNTAIN_WISH_COST
		"mushrooms":
			if outcome == "win":
				RunManager.add_gold(MUSHROOM_WIN_GOLD)
				return "O círculo gira, a mata gira, e quando tudo para tem moedas caídas em sua volta: +%d de ouro." % MUSHROOM_WIN_GOLD
			return "Você dança a noite inteira sem querer e, sem perceber, pequenos seres de luz levam algumas moedas embora: -%d de ouro." % _lose_gold(MUSHROOM_LOSS_GOLD)
		"hunter":
			if choice_id == "challenge":
				return _start_ambush("ambushed", HUNTER_DUEL_BONUS, "\"Sem rancor, hein\", ele fala, e arma o tabuleiro em cima de um tronco.")
			return _hunter_swap()
		"witch":
			if choice_id == "herbs":
				RunManager.spend_gold(WITCH_HERBS_COST)
				return "Ela embrulha umas ervas e, no meio delas, uma carta velha. %s" % _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.COMMON), "RECEBIDA")
			if outcome == "card":
				return "A poção borbulha em cima de você e deixa um desenho novo: uma carta. %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE, ActionCard.Rarity.EPIC), "RECEBIDA")
			if outcome == "loss":
				var lost = _take_random_card()
				if lost != null:
					preview_hbox.add_child(_labeled_card_visual("PERDIDA", lost, Color(1.0, 0.6, 0.6, 0.8)))
					return "A poção borbulha em cima de você e apaga uma carta que você tinha:"
				return "A poção borbulha e escorre. Você não tinha nada pra ela apagar."
			RunManager.add_gold(WITCH_GOLD)
			return "Não acontece nada. A bruxa ri tanto da sua cara que te paga pela coragem: +%d de ouro." % WITCH_GOLD
		"monk":
			if choice_id == "alms":
				RunManager.add_gold(MONK_ALMS_GOLD)
				return "Você empurra as pedras do jardim de volta pro lugar. Ele paga sem abrir os olhos: +%d de ouro." % MONK_ALMS_GOLD
			return _monk_swap_law()
		"mirage":
			if choice_id == "dig":
				RunManager.add_gold(MIRAGE_DIG_GOLD)
				return "Onde o ar tremia, a areia estava fofa. Você cava e acha uma bolsa enterrada: +%d de ouro." % MIRAGE_DIG_GOLD
			if outcome == "oasis":
				return "A lagoa era de verdade! Na margem, uma carta esquecida por outro viajante. %s" % _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "ENCONTRADA")
			if outcome == "thirst":
				return "Era miragem. A areia quente racha a sua borda e o remendo custa %d de ouro." % _lose_gold(MIRAGE_THIRST_LOSS)
			RunManager.add_gold(MIRAGE_RUIN_GOLD)
			return "A lagoa some quando você chega. No lugar dela, um poço seco com moedas no fundo: +%d de ouro." % MIRAGE_RUIN_GOLD
		"sarcophagus":
			if outcome == "card":
				return "Entre faixas douradas, uma carta guardada pra outra vida. %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE), "ENCONTRADA")
			if outcome == "curse":
				return "O frio sai da fresta e gruda em você. Ele só solta quando você deixa %d de ouro nos vasos." % _lose_gold(SARC_CURSE_GOLD)
			return _start_ambush("ambushed", SARC_AMBUSH_BONUS, "A tampa cai, e os guardiões da tumba se levantam da areia em volta!")
		"caravan":
			if choice_id == "bread":
				RunManager.spend_gold(CARAVAN_BREAD_COST)
				return "Ele te vende o maço mais barato, amarrado com barbante (-%d de ouro). %s" % [CARAVAN_BREAD_COST, _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.COMMON), "RECEBIDA")]
			RunManager.spend_gold(CARAVAN_RARE_COST)
			return "Ele olha pros lados, abre o baú do fundo e tira uma carta embrulhada em seda (-%d de ouro). %s" % [CARAVAN_RARE_COST, _give_card(_offer_or_random(ActionCard.Rarity.RARE), "RECEBIDA")]
		"sphinx":
			if choice_id == "silence":
				RunManager.add_gold(SPHINX_SILENCE_GOLD)
				return "A esfinge ri baixinho, como quem aprova, e deixa cair uma moeda: +%d de ouro." % SPHINX_SILENCE_GOLD
			if choice_id == "time":
				if outcome == "law":
					return "A areia da ampulheta corre pra cima, e com ela sobe uma Lei esquecida. %s" % _give_random_law()
				return "A areia da ampulheta corre pra baixo e leva %d de ouro junto." % _lose_gold(SPHINX_WRONG_LOSS)
			if outcome == "card":
				return "A sua sombra se estica até a esfinge e volta trazendo uma carta. %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE), "RECEBIDA")
			return _start_ambush("ambushed", SPHINX_AMBUSH_BONUS, "A sombra se levanta do chão, e não vem sozinha: guardiões da esfinge saem da areia!")
		"sandstorm":
			if choice_id == "shelter":
				RunManager.add_gold(STORM_SHELTER_GOLD)
				return "Você espera encostado na pedra, ouvindo a areia bater lá fora. Quando o vento passa, a duna da entrada baixou e deixou moedas à mostra: +%d de ouro." % STORM_SHELTER_GOLD
			if outcome == "win":
				RunManager.add_gold(STORM_WIN_GOLD)
				return "Lá fora, o vento varre uma duna inteira e deixa um baú à mostra: +%d de ouro." % STORM_WIN_GOLD
			if outcome == "loss":
				return "A areia rasga a sua bolsa e %d de ouro voam com o vento." % _lose_gold(STORM_LOSS_GOLD)
			return _start_ambush("ambushed", STORM_AMBUSH_BONUS, "Da cortina de areia saem peças escuras que usavam a tempestade de esconderijo!")
		"relics":
			if choice_id == "buy":
				RunManager.spend_gold(RELIC_BUY_COST)
				return "Ele tira uma carta de uma caixinha de cedro (-%d de ouro). %s" % [RELIC_BUY_COST, _give_card(_offer_or_random(ActionCard.Rarity.COMMON), "RECEBIDA")]
			var sold = _take_chosen_card()
			if sold != null:
				var sell_gold: int = _sell_value(sold)
				RunManager.add_gold(sell_gold)
				preview_hbox.add_child(_labeled_card_visual("VENDIDA", sold, Color(1.0, 0.6, 0.6, 0.8)))
				return "O velho guarda a carta na caixinha e conta as moedas devagar: +%d de ouro." % sell_gold
			return "O velho olha tudo e balança a cabeça: \"Isso não vale nem a areia.\""
		"obelisk":
			if choice_id == "pray":
				RunManager.add_gold(OBELISK_PRAYER_GOLD)
				return "Na sombra do obelisco a areia é fresca, e meio enterradas nela, moedas antigas: +%d de ouro." % OBELISK_PRAYER_GOLD
			var given = _take_chosen_card()
			if given != null:
				preview_hbox.add_child(_labeled_card_visual("OFERECIDA", given, Color(1.0, 0.6, 0.6, 0.8)))
			return "Os hieróglifos acendem, a areia engole a carta e a pedra devolve o pedaço de Lei que guardava. %s" % _give_random_law()
		"scribe":
			if choice_id == "alms":
				RunManager.add_gold(SCRIBE_ALMS_GOLD)
				return "Você empilha os rolos em ordem enquanto ele escreve. Ele paga o serviço: +%d de ouro." % SCRIBE_ALMS_GOLD
			return _monk_swap_law("O escriba")
		"oasis":
			if choice_id == "drink":
				if outcome == "card":
					return "A água fria tira a areia da sua borda, e uma carta deixada como oferenda sobe junto. %s" % _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "ENCONTRADA")
				return "Embaixo da água tem lodo. Você afunda, e %d de ouro ficam presos lá." % _lose_gold(OASIS_FEVER_LOSS)
			RunManager.spend_gold(OASIS_WISH_COST)
			if outcome == "win":
				RunManager.add_gold(OASIS_WISH_GOLD)
				return "Uma fita se solta da estaca e cai na água. Quando ela afunda, a margem brilha de moedas: +%d de ouro." % OASIS_WISH_GOLD
			return "A moeda afunda e a água volta a ficar parada. Nada aconteceu (-%d de ouro)." % OASIS_WISH_COST
		"bandits":
			if choice_id == "setup":
				return _start_ambush("setup", BANDITS_SETUP_BONUS, "Quando o bando volta, você os pega de surpresa.")
			if outcome == "card":
				return _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "ENCONTRADA")
			return _start_ambush("ambushed", BANDITS_SEARCH_AMBUSH_BONUS, "Um apito corta o ar. O bando não tinha ido longe.")
		"crystal_vein":
			if choice_id == "chip":
				RunManager.add_gold(VEIN_CHIP_GOLD)
				return "Você junta as lascas do chão sem encostar no cristal: +%d de ouro." % VEIN_CHIP_GOLD
			if outcome == "win":
				RunManager.add_gold(VEIN_WIN_GOLD)
				return "O cristal se parte limpo. O dinheiro valeu a pena: +%d de ouro." % VEIN_WIN_GOLD
			if outcome == "loss":
				return "O teto racha junto com o cristal. Você escapa da pedra, mas %d de ouro ficam soterrados." % _lose_gold(VEIN_LOSS_GOLD)
			return _start_ambush("ambushed", VEIN_AMBUSH_BONUS, "O estalo ecoa pelas galerias. Quem mora lá embaixo veio ver o barulho.")
		"mirror_shard":
			if choice_id == "cover":
				RunManager.add_gold(SHARD_COVER_GOLD)
				return "Com o espelho coberto, dá pra juntar os cacos do chão sem ninguém olhando: +%d de ouro." % SHARD_COVER_GOLD
			if outcome == "card":
				return "O reflexo para de te imitar, te encara de volta por um tempo e empurra uma carta pra fora do vidro. %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE), "RECEBIDA")
			return _start_ambush("ambushed", SHARD_AMBUSH_BONUS, "O vidro estala. O reflexo sai do espelho, e traz outros reflexos junto.")
		"echo_miner":
			if choice_id == "listen":
				RunManager.add_gold(MINER_LISTEN_GOLD)
				return "Vocês ficam encostados na pedra até o eco contar onde tem minério. Ele divide o achado: +%d de ouro." % MINER_LISTEN_GOLD
			return _hunter_swap(MINER_SWAP_COST, "O mineiro")
		"ore_cart":
			if outcome == "win":
				RunManager.add_gold(CART_WIN_GOLD)
				return "O freio morde o trilho e o carrinho para bem na sua frente. A carga é sua: +%d de ouro." % CART_WIN_GOLD
			if outcome == "loss":
				return "A alavanca quebra, o carrinho passa raspando e arrasta a sua bolsa trilho abaixo: -%d de ouro." % _lose_gold(CART_LOSS_GOLD)
			return _start_ambush("ambushed", CART_AMBUSH_BONUS, "O carrinho bate no fim do trilho com um estrondo. O barulho acordou mineiros próximos, e eles surgem de onde você menos espera.")
		"echo_chamber":
			if choice_id == "shout":
				if outcome == "law":
					return "As duas batidas voltam ao mesmo tempo, a fenda se abre e mostra uma Lei gravada lá dentro. %s" % _give_random_law()
				return "As batidas voltam desencontradas, a câmara treme e %d de ouro rolam pra dentro da fenda." % _lose_gold(ECHO_WRONG_LOSS)
			if outcome == "card":
				return "A pedrinha bate no fundo e o som volta duas vezes. Na segunda, vem uma carta junto. %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE), "RECEBIDA")
			return _start_ambush("ambushed", ECHO_AMBUSH_BONUS, "O som volta, mas quem responde são passos. Alguém escutou.")
		"prospectors":
			if choice_id == "setup":
				return _start_ambush("setup", PROSPECT_SETUP_BONUS, "Você apaga a lanterna e espera no escuro. Quando eles voltam, quem pega de surpresa é você.")
			if outcome == "card":
				return _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "ENCONTRADA")
			return _start_ambush("ambushed", PROSPECT_SEARCH_AMBUSH_BONUS, "As sombras do fundo se mexem. Eram eles, parados no escuro, te olhando o tempo todo.")
		"mirror_altar":
			if choice_id == "gaze":
				RunManager.add_gold(MIRROR_ALTAR_GOLD)
				return "Dinheiro cai do altar: +%d de ouro." % MIRROR_ALTAR_GOLD
			var offered = _take_chosen_card()
			if offered != null:
				preview_hbox.add_child(_labeled_card_visual("OFERECIDA", offered, Color(1.0, 0.6, 0.6, 0.8)))
			return "A mão de cristal fecha na carta e volta pro espelho. Quando sai de novo, traz uma Lei. %s" % _give_random_law()
		"nomad":
			if choice_id == "challenge":
				return _start_ambush("ambushed", NOMAD_DUEL_BONUS, "Ele guarda a moeda, estende o tapete e arruma as peças. \"Sem rancor.\" Começou o duelo.")
			return _nomad_swap()
		# ---------------- Mina (eventos novos) ----------------
		"map_wall":
			if choice_id == "paint":
				RunManager.spend_gold(MAPWALL_PAINT_COST)
				return "Os pedaços se encaixam por um instante e o mapa vira um lugar só. Do meio dele, sai uma Lei (-%d de ouro). %s" % [MAPWALL_PAINT_COST, _give_random_law()]
			if choice_id == "copy":
				var shown: int = 0
				for layer in RunManager.map_data:
					for nd in layer:
						if nd.covered and not nd.revealed:
							nd.revealed = true
							shown += 1
				var lead: String = "Você copia o mapa no verso de uma carta velha. As grutas no caminho não escondem mais nada." if shown > 0 else "Você copia o mapa no verso de uma carta velha. Por aqui já não tem gruta escondendo nada."
				return "%s %s" % [lead, _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.COMMON), "COPIADA")]
			RunManager.add_gold(MAPWALL_TEAR_GOLD)
			return _start_ambush("ambushed", NOTICE_TEAR_AMBUSH_BONUS, "O pedaço sai com tinta e tudo (+%d de ouro). A parede inteira vem atrás, e quem morava atrás dela também." % MAPWALL_TEAR_GOLD)
		"cave_canteen":
			if choice_id == "soup":
				RunManager.add_gold(CANTEEN_SOUP_GOLD)
				return "A sopa é crocante por fora e crocante por dentro. No fundo da tigela, umas moedas que ninguém sabe como foram parar ali: +%d de ouro." % CANTEEN_SOUP_GOLD
			if choice_id == "ask":
				return "\"Eu vendo sopa, não inquérito.\" Mas ele te dá uma carta de troco, pra você parar de perguntar. %s" % _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.COMMON), "TROCO")
			var law_txt: String = _give_random_law()
			return _start_ambush("ambushed", NOTICE_MIX_AMBUSH_BONUS, "No fundo do prato, a gorjeta dele: um pedaço de Lei. %s Aí a sopa se levanta da tigela e vem tirar satisfação." % law_txt)
		"notice_board":
			if choice_id == "tear":
				RunManager.add_gold(NOTICE_TEAR_GOLD)
				return _start_ambush("ambushed", NOTICE_TEAR_AMBUSH_BONUS, "Atrás dos avisos tinha moedas presas na cortiça (+%d de ouro). A lâmpada acende de vez, e a galeria se enche de passos." % NOTICE_TEAR_GOLD)
			if outcome == "card":
				return "Os dois montinhos brilham juntos e viram uma coisa só, que não devia existir. %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE), "MISTURADA")
			return _start_ambush("ambushed", NOTICE_MIX_AMBUSH_BONUS, "O brilho estoura. Era por isso que estava proibido.")
		# ---------------- Cume Congelado ----------------
		"expedition_camp":
			if choice_id == "lamp":
				RunManager.add_gold(EXPED_LAMP_GOLD)
				return "O lampião acende antes de você encostar. Na luz, aparece o que a expedição deixou escondido: +%d de ouro. E uma frase riscada na lona: \"espero encontrar paz lá em cima\"." % EXPED_LAMP_GOLD
			if choice_id == "read":
				return "A última página só tem uma linha, escrita com a mão tremendo: \"Estou cansado desse mundo quebrado, feito de mentiras.\""
			if outcome == "loot":
				RunManager.add_gold(EXPED_PACK_GOLD)
				return "Dentro da mochila, moedas (+%d de ouro) e uma carta enrolada numa meia de lã. %s" % [EXPED_PACK_GOLD, _give_card(_offer_or_random(ActionCard.Rarity.RARE), "DA MOCHILA")]
			return _start_ambush("ambushed", EXPED_AMBUSH_BONUS, "Você puxa a mochila e a neve do teto desce inteira. Da nevasca, saem peças geladas.")
		"frozen_disc":
			if choice_id == "touch":
				RunManager.add_gold(FROZEN_TOUCH_GOLD)
				return "O gelo está morno. Por um instante, parece que o disco olha pra você. Embaixo dele, moedas: +%d de ouro. \"Alguém precisava ficar.\"" % FROZEN_TOUCH_GOLD
			if choice_id == "melt":
				return "O gelo cede devagar. O disco não se mexe. %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE), "DO GELO")
			return _start_ambush("ambushed", FROZEN_AMBUSH_BONUS, "O gelo estala de ponta a ponta. Os cacos se levantam como peças.")
		"safety_rope":
			if choice_id == "promise":
				return "\"Obrigado. Ninguém costuma avisar nada.\" A voz some, contente, e uma carta desce pela corda. %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE), "DE CIMA")
			if choice_id == "pull":
				return "A corda cede e, lá no alto, aparece uma silhueta que não tem nada a ver com a voz. A voz não parou de subir. A silhueta, sim. %s" % _give_random_law()
			return _start_ambush("ambushed", ROPE_AMBUSH_BONUS, "A voz fica quieta. Depois, a montanha inteira responde, e a neve desce varrendo tudo.")
		"hot_spring":
			if choice_id == "wish":
				RunManager.spend_gold(SPRING_WISH_COST)
				if outcome == "win":
					RunManager.add_gold(SPRING_WISH_GOLD)
					return "A moeda some no vapor. As velhinhas aplaudem, e o fundo da termas brilha de moedas: +%d de ouro." % SPRING_WISH_GOLD
				return "A moeda some no vapor. \"Essa foi pro fundo, querido.\" Nada acontece (-%d de ouro)." % SPRING_WISH_COST
			if outcome == "card":
				return "A água quente faz tudo parecer mais simples. Quando você sai, uma carta grudou na sua borda. %s" % _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "DO VAPOR")
			return "Você fecha os olhos um minutinho. Quando abre, as velhinhas foram embora e %d de ouro também." % _lose_gold(SPRING_SOAK_LOSS)
		"ice_hermit":
			if choice_id == "help":
				RunManager.add_gold(HERMIT_HELP_GOLD)
				return "Vocês cortam blocos em silêncio até o iglu ganhar mais uma fileira. Ele paga com moedas geladas: +%d de ouro." % HERMIT_HELP_GOLD
			return _monk_swap_law("O eremita")
		"cable_car":
			if choice_id == "loot":
				RunManager.add_gold(CABLE_LOOT_GOLD)
				return "Na gaveta da estação, os trocados das últimas passagens: +%d de ouro." % CABLE_LOOT_GOLD
			if outcome == "win":
				RunManager.add_gold(CABLE_WIN_GOLD)
				return "A cabine range, anda um pouco e para de novo. No banco, você encontra uma bolsa esquecida: +%d de ouro." % CABLE_WIN_GOLD
			if outcome == "loss":
				return "A cabine dá um solavanco e a sua bolsa cai no abismo. Lá embaixo, %d de ouro somem na neve." % _lose_gold(CABLE_LOSS_GOLD)
			return _start_ambush("ambushed", CABLE_AMBUSH_BONUS, "A cabine balança até a estação, e lá tem gente esperando por ela.")
		"mountain_bell":
			if choice_id == "tap":
				RunManager.add_gold(BELL_TAP_GOLD)
				return "O sino faz um \"tim\" tão baixinho que se perde na vastidão do cume. Do arco, cai uma moeda: +%d de ouro." % BELL_TAP_GOLD
			if outcome == "law":
				return "O som atravessa a montanha inteira e volta trazendo uma Lei que estava presa no gelo. %s" % _give_random_law()
			return _start_ambush("ambushed", BELL_AMBUSH_BONUS, "O sino chama a neve, e a neve vem. Junto com ela, peças geladas.")
		"fur_trader":
			if choice_id == "buy":
				RunManager.spend_gold(MERCHANT_BUY_COST)
				return "Ele tira uma carta de dentro de um fardo de pele (-%d de ouro). %s" % [MERCHANT_BUY_COST, _give_card(_offer_or_random(ActionCard.Rarity.COMMON), "RECEBIDA")]
			var sold = _take_chosen_card()
			if sold != null:
				var sell_gold: int = _sell_value(sold)
				RunManager.add_gold(sell_gold)
				preview_hbox.add_child(_labeled_card_visual("VENDIDA", sold, Color(1.0, 0.6, 0.6, 0.8)))
				return "Ele cheira a carta, aprova e paga %d de ouro." % sell_gold
			return "Ele olha suas cartas e balança a cabeça: \"Isso não esquenta ninguém.\""
		"ice_fishing":
			if choice_id == "bucket":
				RunManager.add_gold(FISH_BUCKET_GOLD)
				return "No fundo do balde, embaixo dos peixes, umas moedas: +%d de ouro." % FISH_BUCKET_GOLD
			if outcome == "card":
				return "Na ponta da linha, em vez de peixe, uma carta enrolada. %s" % _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "PESCADA")
			if outcome == "gold":
				RunManager.add_gold(FISH_GOLD)
				return "Você puxa uma bolsa inteira do lago congelado: +%d de ouro." % FISH_GOLD
			return "Você puxa uma bolsa inteira do lago congelado: +%d de ouro." % FISH_GOLD
		# ---------------- Caldeira ----------------
		"lost_forge":
			if choice_id == "help":
				RunManager.add_gold(FORGE2_HELP_GOLD)
				return "O fole sopra e a cinza voa. Embaixo dela, moedas derretidas que ainda valem: +%d de ouro." % FORGE2_HELP_GOLD
			return _forge_card(0)
		"apprentice":
			if choice_id == "buy":
				RunManager.spend_gold(APPRENTICE_BUY_COST)
				return "\"Tá meio torta, mas funciona. Acho.\" (-%d de ouro). %s" % [APPRENTICE_BUY_COST, _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.COMMON), "COM DEFEITO")]
			if choice_id == "help":
				RunManager.add_gold(APPRENTICE_HELP_GOLD)
				return "Vocês jogam as cartas tortas no fundo do balde. Ele te paga em silêncio: +%d de ouro. \"A mestra não pode saber que eu errei. Ela nunca erra.\"" % APPRENTICE_HELP_GOLD
			return _start_ambush("ambushed", APPRENTICE_AMBUSH_BONUS, "Você chama a mestra. Ela não vem. Manda os ajudantes, que não gostam de quem dedura.")
		"lava_stones":
			if outcome == "win":
				RunManager.add_gold(STONES_WIN_GOLD)
				return "Pedra, pedra, pedra, baú. Você abre a tampa de obsidiana e ela está cheia: +%d de ouro." % STONES_WIN_GOLD
			if outcome == "loss":
				return "Uma pedra afunda no meio do pulo. Você escapa, mas %d de ouro derretem no rio." % _lose_gold(STONES_LOSS_GOLD)
			return _start_ambush("ambushed", STONES_AMBUSH_BONUS, "Do outro lado, o baú tinha dono. E o dono tinha amigos.")
		"crown_mold":
			if choice_id == "fill":
				RunManager.spend_gold(MOLD_FILL_COST)
				return "O ouro enche o molde e esfria numa coroa perfeita. Dentro dela, uma Lei inteira (-%d de ouro). \"Aqui se forjava o que vira Dama.\" %s" % [MOLD_FILL_COST, _give_random_law()]
			return _hunter_swap(MOLD_TOUCH_COST, "O ouro derretido")
		"geyser":
			if choice_id == "grab":
				if outcome == "win":
					RunManager.add_gold(GEYSER_GRAB_GOLD)
					return "Você conta os jatos, entra no intervalo e sai com as moedas: +%d de ouro." % GEYSER_GRAB_GOLD
				return "Você conta errado. O jato sobe na sua frente e %d de ouro voam com ele." % _lose_gold(GEYSER_GRAB_LOSS)
			if outcome == "law":
				return "A pedra segura, o gêiser engasga e cospe uma Lei que estava presa lá no fundo. %s" % _give_random_law()
			return _start_ambush("ambushed", GEYSER_AMBUSH_BONUS, "A pedra voa longe. O gêiser estoura, e o barulho chama gente.")
		# ---------------- Costa do Farol ----------------
		"sand_bottle":
			if choice_id == "throw":
				RunManager.add_gold(BOTTLE_THROW_GOLD)
				return "A garrafa some no mar. A onda seguinte devolve outra coisa no lugar dela: uma bolsinha encharcada. +%d de ouro." % BOTTLE_THROW_GOLD
			return "O papel diz só: \"Para quem achar. Eu não precisei.\" Enrolada nele, uma carta. %s" % _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "DA GARRAFA")
		"capsized_boat":
			if choice_id == "net":
				RunManager.add_gold(BOAT_NET_GOLD)
				return "Presas nas boias da rede, umas moedas de quem pescou antes: +%d de ouro. A voz debaixo do barco fica quieta." % BOAT_NET_GOLD
			if outcome == "card":
				return "O barco vira de volta. Um pescador sem linha sai de baixo, tossindo areia: \"Eu disse que dividia.\" %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE), "DA PESCARIA")
			return _start_ambush("ambushed", BOAT_AMBUSH_BONUS, "O barco vira. Não tinha pescador nenhum ali embaixo, só um bando esperando quem viesse ajudar.")
		"shallow_wreck":
			if choice_id == "wait":
				RunManager.add_gold(WRECK_WAIT_GOLD)
				return "A maré sobe, leva o baú embora e, quando desce, deixa umas moedas espalhadas na areia: +%d de ouro." % WRECK_WAIT_GOLD
			if outcome == "win":
				RunManager.add_gold(WRECK_WIN_GOLD)
				return "Você chega no baú antes da água. A tampa cede e ele está cheio de moedas velhas: +%d de ouro." % WRECK_WIN_GOLD
			if outcome == "loss":
				return "A maré chega primeiro. Uma onda te arrasta de volta pra areia e leva %d de ouro junto." % _lose_gold(WRECK_LOSS_GOLD)
			return _start_ambush("ambushed", WRECK_AMBUSH_BONUS, "O baú tinha dono. O dono estava escondido atrás das tábuas.")
		# ---------------- Arquivo das Horas ----------------
		"blank_book":
			if choice_id == "tear":
				return "As páginas saem em branco, menos uma. Nela, desenhada à mão, uma carta inteira. %s" % _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.COMMON), "DA PÁGINA")
			return _monk_swap_law("O livro", "O livro escreve por cima da sua Lei uma outra, antiga, copiada ali antes de os altares fecharem:")
		"crab_realtor":
			if choice_id == "buy":
				RunManager.spend_gold(CRAB_BUY_COST)
				return "\"Mobiliada! Nem eu sabia.\" Dentro da concha, uma coisa esquecida pelo dono anterior (-%d de ouro). %s" % [CRAB_BUY_COST, _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.COMMON), "DA CONCHA")]
			if choice_id == "stomp":
				return _start_ambush("ambushed", CRAB_AMBUSH_BONUS, "As conchas estalam. O caranguejo assobia e a família inteira sai da areia, andando de lado na sua direção.")
			if outcome == "card":
				return "\"Tá bom, tá bom, leva. Mas não conta pra ninguém.\" %s" % _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.COMMON), "PECHINCHA")
			return "\"Pechincha é ofensa no meu ramo!\" Ele te cobra a visita: -%d de ouro. \"Volte sempre! Os preços sobem com a maré.\"" % _lose_gold(CRAB_HAGGLE_LOSS)
		"sleepy_lifeguard":
			if choice_id == "cover":
				RunManager.add_gold(GUARD_COVER_GOLD)
				return "Ele sorri dormindo e solta a boia do colo. Lá dentro, as moedas de quem ele nunca salvou: +%d de ouro." % GUARD_COVER_GOLD
			if choice_id == "read":
				return "PROIBIDO NADAR. NADAR É OBRIGATÓRIO. As placas continuam lá, se contradizendo. O salva-vidas continua ali, vigiando o mar de olhos fechados."
			if outcome == "card":
				return "Ele acorda num pulo e apita sem parar. \"HERÓI DA PRAIA! Você salvou... alguém? Salvou alguém!\" Ele te dá a medalha dele. %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE), "DO HERÓI")
			return _start_ambush("ambushed", GUARD_AMBUSH_BONUS, "Ele acorda apitando, e o apito chama a praia inteira. Ninguém gostou de ser acordado.")
		"tideline_pieces":
			if choice_id == "turn":
				return "Embaixo, gasta pela água, está a mesma marca que você tem. Meio apagada, como quem foi riscado e passado a limpo. Você não lembra de ter perdido isso. Embaixo do disco, uma carta. %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE, ActionCard.Rarity.RARE), "DA MARÉ")
			if choice_id == "drag":
				RunManager.add_gold(TIDE_DRAG_GOLD)
				return "Você arrasta um disco até a areia seca. Quando olha para trás, ele está de novo na linha da maré, virado para o mar. Onde ele estava, umas moedas: +%d de ouro. Alguns lugares não deixam ninguém ir embora." % TIDE_DRAG_GOLD
			return _start_ambush("ambushed", TIDE_AMBUSH_BONUS, "Você perde a conta duas vezes. Na terceira, a maré sobe de repente e os discos se levantam da areia, todos olhando para você.")
		"tide_scribe":
			if choice_id == "ask":
				return "Ele escreve, a onda apaga, e ele ri. Depois tira do chapéu um papel seco e dobrado: \"Essa eu escrevi antes. Essa vale.\" %s" % _give_random_law()
			if choice_id == "read":
				RunManager.add_gold(SCRIBE_READ_GOLD)
				return "Dá tempo de ler só o começo de uma: \"Peça nenhuma precisa virar outra coisa para...\" e a água leva o resto. \"Essa eu nunca consigo terminar.\" Ele te dá umas moedas pela companhia: +%d de ouro." % SCRIBE_READ_GOLD
			return _start_ambush("ambushed", SCRIBE_AMBUSH_BONUS, "Ele fica olhando para você, quieto, muito tempo. \"Até você? A maré pelo menos esperava eu terminar.\" A maré sobe rápido demais.")
		"late_fee":
			if choice_id == "pay":
				RunManager.spend_gold(FEE_PAY_COST)
				return "Ele carimba a ficha com força demais e te devolve o livro (-%d de ouro). \"Nada pessoal. É o regulamento.\" %s" % [FEE_PAY_COST, _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "DEVOLVIDA")]
			if choice_id == "deny":
				RunManager.add_gold(FEE_DENY_GOLD)
				return "Ele confere a ficha, depois você, depois a ficha. \"Hm. Era alguém parecido. Muito parecido.\" Ele te paga uma indenização, contrariado: +%d de ouro." % FEE_DENY_GOLD
			return _start_ambush("ambushed", FEE_AMBUSH_BONUS, "\"PARADO! EMPRÉSTIMO NÃO SE FOGE!\" As estantes de rodinha vêm atrás de você.")
		"quiet_room":
			if choice_id == "tiptoe":
				return "Ele aprova com a cabeça e, sem uma palavra, te dá um marcador de página. %s" % _give_card(_random_card(ActionCard.Rarity.COMMON, ActionCard.Rarity.COMMON), "MARCADOR")
			if choice_id == "drop":
				RunManager.add_gold(QUIET_DROP_GOLD)
				return _start_ambush("ambushed", QUIET_AMBUSH_BONUS, "O baque ecoa pelo Arquivo inteiro. O bibliotecário desmaia de verdade e derruba as moedas da mesa (+%d de ouro). Os livros da sala acordam." % QUIET_DROP_GOLD)
			if outcome == "gold":
				RunManager.add_gold(QUIET_SHUSH_GOLD)
				return "Vocês entram numa guerra de \"shh\" cada vez mais alta, até ele perder o fôlego e desmaiar em cima da mesa. Caem moedas: +%d de ouro. (Cochichado:) \"Obrigado pela visita. SHHH.\"" % QUIET_SHUSH_GOLD
			return _start_ambush("ambushed", QUIET_AMBUSH_BONUS, "A guerra de \"shh\" fica tão alta que acorda os livros da sala.")
		"rejected_section":
			if choice_id == "read":
				var lei: String = String(REJECTED_LAWS[randi() % REJECTED_LAWS.size()])
				return "\"%s\" Carimbado: RECUSADO. \"Bonita, não é? Ia valer em todo lugar.\" Atrás do papel, uma carta que alguém guardou junto. %s" % [lei, _give_card(_offer_or_random(ActionCard.Rarity.RARE, ActionCard.Rarity.RARE), "RECUSADA")]
			if choice_id == "altar":
				RunManager.add_gold(REJECT_ALTAR_GOLD)
				return "\"Não vai adiantar. Mas obrigado por tentar.\" Ele te dá umas moedas para a viagem: +%d de ouro. Você guarda o papel. O altar nem vai olhar." % REJECT_ALTAR_GOLD
			return _start_ambush("ambushed", REJECT_AMBUSH_BONUS, "Os papéis voam pelo corredor todo. O arquivista não diz nada, só começa a recolher. Os carimbados se juntam em peças. \"Vai levar séculos. Tudo bem. Eu tenho séculos.\"")
		"seer_chapel":
			var saida: String = " A devota mais velha, sem levantar os olhos: \"Quando ele voltar, ele vai levar quem acreditou primeiro. Ele prometeu.\""
			if choice_id == "candle":
				return "Ela encosta a borda dela na sua, como quem abençoa. \"Ele vai ver essa luz. Ele sempre viu mais que a gente.\" %s%s" % [_give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "BÊNÇÃO"), saida]
			if choice_id == "shadow":
				return "A sombra para de mudar, só por um instante, numa forma alta que você não reconhece. Os devotos param de rezar ao mesmo tempo. \"Ela nunca para pra ninguém.\" A devota tira uma Lei de baixo do pedestal: \"Ele deixou essa pra quem fizesse a sombra parar.\" %s%s" % [_give_random_law(), saida]
			return _start_ambush("ambushed", CHAPEL_AMBUSH_BONUS, "A pedra está quente, como uma peça que acabou de ser jogada. A estátua racha e de dentro escorre escuridão. Os devotos se levantam devagar: \"Você não devia ter tocado nele.\"")
		"lighthouse_inside":
			if choice_id == "oil":
				RunManager.add_gold(LIGHT_OIL_GOLD)
				return "O óleo ainda serve, e alguém lá fora paga bem por ele: +%d de ouro. Na tampa do barril, riscado a faca: \"pro dia que o mar voltar\"." % LIGHT_OIL_GOLD
			if choice_id == "log":
				return "\"Dia 1: o mar recuou. Dia 2: recuou mais. Dia 4.000: ele volta amanhã.\" Numa página solta, a mesma letra: \"um pequeno pediu a minha luz emprestada. Disse que devolvia.\" Entre as folhas, uma carta. %s" % _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "DO DIÁRIO")
			if outcome == "law":
				return "O pavio pega na primeira faísca e a luz gira por cima do mar inteiro. No fundo da lâmpada, onde a luz bate, uma Lei. %s" % _give_random_law()
			return _start_ambush("ambushed", LIGHT_AMBUSH_BONUS, "A luz gira por cima do mar, e o mar responde. O que estava lá embaixo sobe a escada atrás de você.")
		"clock_tower":
			if choice_id == "adjust":
				RunManager.spend_gold(TOWER_ADJUST_COST)
				return "A engrenagem estala no lugar e a torre inteira respira. \"Ainda falta um minuto. Mas é o minuto mais certo que eu já vi.\" Dele cai uma Lei (-%d de ouro). %s" % [TOWER_ADJUST_COST, _give_random_law()]
			if choice_id == "stop":
				RunManager.add_gold(TOWER_STOP_GOLD)
				return "Tudo para. No silêncio, você escuta um tique-taque que não vem de nenhum relógio. O relojoeiro empurra moedas na sua direção, nervoso: \"solta, solta, solta\" (+%d de ouro)." % TOWER_STOP_GOLD
			if outcome == "card":
				return "A peça sai na sua mão e a torre atrasa mais um segundo. Atrás dela, presa nos dentes, uma carta. %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE), "DA MÁQUINA")
			return _start_ambush("ambushed", TOWER_AMBUSH_BONUS, "A máquina engasga, as engrenagens se soltam e rolam atrás de você, com dente e tudo.")
		"chronicler_study":
			if choice_id == "read":
				return "\"Capítulo seguinte.\" Riscado. \"Capítulo seguinte.\" Riscado. No pé da página, numa letra caprichada e irritada: \"Não quebrou. Está no capítulo seguinte. Ainda não chegamos lá.\" Embaixo da pilha, uma carta. %s" % _give_card(_offer_or_random(ActionCard.Rarity.COMMON, ActionCard.Rarity.RARE), "DO RASCUNHO")
			if choice_id == "errata":
				return _monk_swap_law("A pena do Cronista")
			if outcome == "law":
				return "A pena escreve sozinha na sua mão, uma Lei inteira, sem nenhuma errata. %s" % _give_random_law()
			return _start_ambush("ambushed", STUDY_AMBUSH_BONUS, "A tinta escorre da mesa e as notas de rodapé se levantam das páginas. Ninguém tira nada do gabinete sem ser anotado.")
		"stopped_clock":
			if choice_id == "set":
				RunManager.add_gold(CLOCK_SET_GOLD)
				return "O ponteiro se mexe um minuto pra trás. De dentro da caixa do pêndulo caem moedas que estavam presas: +%d de ouro." % CLOCK_SET_GOLD
			if outcome == "law":
				return "O relógio bate meia-noite. Na última badalada, uma Lei cai de dentro da caixa do pêndulo. %s" % _give_random_law()
			return _start_ambush("ambushed", CLOCK_AMBUSH_BONUS, "O relógio bate meia-noite, e a badalada acorda quem dormia entre as estantes.")
		"faceless_librarian":
			if choice_id == "borrow":
				RunManager.spend_gold(LIBRARIAN_BORROW_COST)
				return "\"Prazo de devolução: nunca.\" (-%d de ouro). %s" % [LIBRARIAN_BORROW_COST, _give_card(_offer_or_random(ActionCard.Rarity.COMMON), "EMPRESTADA")]
			var ret = _take_chosen_card()
			if ret != null:
				var ret_gold: int = _sell_value(ret)
				RunManager.add_gold(ret_gold)
				preview_hbox.add_child(_labeled_card_visual("DEVOLVIDA", ret, Color(1.0, 0.6, 0.6, 0.8)))
				return "Ela guarda a carta numa gaveta e paga a multa ao contrário: %d de ouro." % ret_gold
			return "Ela passa a mão por cima das suas cartas, sem olhar: \"Nenhuma dessas é daqui.\""
		"glassblower":
			if choice_id == "buy":
				RunManager.spend_gold(MERCHANT_BUY_COST)
				return "Ela tira uma carta da prateleira, ainda morna da moldura de vidro (-%d de ouro). %s" % [MERCHANT_BUY_COST, _give_card(_offer_or_random(ActionCard.Rarity.COMMON), "DE VIDRO")]
			var sold2 = _take_chosen_card()
			if sold2 != null:
				var sell_gold: int = _sell_value(sold2)
				RunManager.add_gold(sell_gold)
				preview_hbox.add_child(_labeled_card_visual("VENDIDA", sold2, Color(1.0, 0.6, 0.6, 0.8)))
				return "Ela olha a carta contra a luz da lava e paga %d de ouro." % sell_gold
			return "Ela olha suas cartas e devolve todas: \"Não dá pra emoldurar nenhuma dessas.\""
		"melted_statue":
			if choice_id == "polish":
				RunManager.add_gold(STATUE_POLISH_GOLD)
				return "Você tira a fuligem do rosto dela. Ela parece ter se deformado com os anos perto desse calor. Ao ir embora, você encontra no degrau moedas de quem passou antes: +%d de ouro." % STATUE_POLISH_GOLD
			if choice_id == "read":
				return "\"Um dentre muitos. Viu um mundo além do nosso. Desapareceu...\" Embaixo da inscrição, uma carta presa na pedra. %s" % _give_card(_offer_or_random(ActionCard.Rarity.RARE), "DA ESTÁTUA")
			return _start_ambush("ambushed", STATUE_AMBUSH_BONUS, "A coroa sai fácil demais. Alguém estava vigiando, e não gostou.")
		"smelter":
			var melted = _take_chosen_card()
			if melted != null:
				var melt_gold: int = _melt_value(melted)
				RunManager.add_gold(melt_gold)
				preview_hbox.add_child(_labeled_card_visual("DERRETIDA", melted, Color(1.0, 0.6, 0.6, 0.8)))
				return "A carta afunda no metal e sai do outro lado como lingote: +%d de ouro." % melt_gold
			return "Você não tem nada que valha a pena derreter."
		"ice_altar":
			if choice_id == "chip":
				RunManager.add_gold(ICE_ALTAR_GOLD)
				return "Embaixo do gelo da base, moedas congeladas de quem passou antes: +%d de ouro." % ICE_ALTAR_GOLD
			var offered_i = _take_chosen_card()
			if offered_i != null:
				preview_hbox.add_child(_labeled_card_visual("OFERECIDA", offered_i, Color(1.0, 0.6, 0.6, 0.8)))
			return "A runa engole a carta, o gelo estala e devolve o pedaço de Lei que o altar guardava. %s" % _give_random_law()
		"tide_altar":
			if choice_id == "comb":
				RunManager.add_gold(TIDE_ALTAR_GOLD)
				return "Entre as conchas grudadas na pedra, moedas que a maré deixou: +%d de ouro." % TIDE_ALTAR_GOLD
			var offered_t = _take_chosen_card()
			if offered_t != null:
				preview_hbox.add_child(_labeled_card_visual("OFERECIDA", offered_t, Color(1.0, 0.6, 0.6, 0.8)))
			return "Uma onda pequena leva a carta pra dentro da pedra. Quando volta, traz o pedaço de Lei que o altar guardava. %s" % _give_random_law()
		"archive_altar":
			if choice_id == "file":
				RunManager.add_gold(ARCHIVE_ALTAR_GOLD)
				return "Você põe as fichas em ordem. Entre elas, moedas de quem pagou a taxa e nunca voltou: +%d de ouro." % ARCHIVE_ALTAR_GOLD
			var offered_a = _take_chosen_card()
			if offered_a != null:
				preview_hbox.add_child(_labeled_card_visual("OFERECIDA", offered_a, Color(1.0, 0.6, 0.6, 0.8)))
			return "A gaveta engole a carta, carimba e devolve o pedaço de Lei que estava arquivado. %s" % _give_random_law()
		"ash_altar":
			if choice_id == "sweep":
				RunManager.add_gold(ASH_SWEEP_GOLD)
				return "Você varre a cinza e acha moedas embaixo das marcas de mão: +%d de ouro." % ASH_SWEEP_GOLD
			var offered2 = _take_chosen_card()
			if offered2 != null:
				preview_hbox.add_child(_labeled_card_visual("OFERECIDA", offered2, Color(1.0, 0.6, 0.6, 0.8)))
			return "A fresta engole a carta e a cinza se mexe sozinha, desenhando uma Lei. %s" % _give_random_law()
	return ""

# Marca o desfecho como duelo (o botão vira "LUTAR!"); devolve o texto da cena.
func _start_ambush(kind: String, bonus_gold: int, flavor: String) -> String:
	pending_ambush_kind = kind
	pending_ambush_bonus = bonus_gold
	return flavor

# Perde até `amount` de ouro (nunca abaixo de 0); devolve o quanto perdeu de verdade.
func _lose_gold(amount: int) -> int:
	var real = mini(amount, RunManager.gold)
	RunManager.gold -= real
	return real

# Sorteia uma carta com raridade entre min e max (padrão: até a mais alta).
func _random_card(min_rarity: int, max_rarity: int = ActionCard.Rarity.LEGENDARY) -> ActionCard:
	var pool = LootTables.get_player_action_cards().filter(func(c): return c.rarity >= min_rarity and c.rarity <= max_rarity)
	if pool.is_empty():
		pool = LootTables.get_unlocked_action_cards().filter(func(c): return c.rarity >= min_rarity and c.rarity <= max_rarity)
	if pool.is_empty():
		pool = LootTables.get_all_action_cards().filter(func(c): return c.rarity >= min_rarity and c.rarity <= max_rarity)
	if pool.is_empty():
		pool = LootTables.get_unlocked_action_cards()
	if pool.is_empty():
		pool = LootTables.get_all_action_cards()
	return LootTables.pick_weighted_actions(pool, 1)[0]

# Adiciona a carta ao baralho; se estiver cheio, vira ouro (metade do preço).
const GOT_CARD_MSG := "Você ganhou uma carta:"

func _give_card(card: ActionCard, caption: String) -> String:
	preview_hbox.add_child(_labeled_card_visual(caption, card, Color(1.2, 1.15, 0.85)))
	if RunManager.add_card_to_deck(card):
		return GOT_CARD_MSG
	var compensation = int(card.cost_gold / 2.0)
	RunManager.add_gold(compensation)
	return "Seu baralho tá cheio, então ela vira +%d de ouro." % compensation

# Carta escolhida no ItemPickModal (vender/oferecer/derreter); sem escolha, sorteia.
func _take_chosen_card() -> ActionCard:
	if picked_card != null and not _picked_offer and RunManager.player_deck.has(picked_card):
		var c: ActionCard = picked_card
		picked_card = null
		RunManager.player_deck.erase(c)
		return c
	return _take_random_card()

# Carta escolhida entre as oferecidas (escolha 1 de 3); sem escolha, sorteia.
func _offer_or_random(min_rarity: int, max_rarity: int = ActionCard.Rarity.LEGENDARY) -> ActionCard:
	if picked_card != null and _picked_offer:
		var c: ActionCard = picked_card
		_picked_offer = false
		picked_card = null
		return c
	return _random_card(min_rarity, max_rarity)

# Preço de venda conforme a raridade (o caldeirão de fundição paga o preço cheio).
static func _sell_value_r(r: int) -> int:
	return int(round(ActionCard.get_cost_by_rarity(r) * 0.8))

static func _melt_value_r(r: int) -> int:
	return ActionCard.get_cost_by_rarity(r)

func _sell_value(card: ActionCard) -> int:
	return _sell_value_r(card.rarity)

func _melt_value(card: ActionCard) -> int:
	return _melt_value_r(card.rarity)

func _take_random_card() -> ActionCard:
	if RunManager.player_deck.is_empty():
		return null
	var card: ActionCard = RunManager.player_deck[randi() % RunManager.player_deck.size()]
	RunManager.player_deck.erase(card)
	return card

func _upgradable_cards() -> Array:
	return RunManager.player_deck.filter(func(c: ActionCard): return c.rarity < ActionCard.Rarity.LEGENDARY)

func _forge_card(cost: int = FORGE_COST) -> String:
	var candidates = _upgradable_cards()
	if candidates.is_empty():
		return "Não há nada que ele possa melhorar."
	var old_card: ActionCard = candidates[randi() % candidates.size()]
	if picked_card != null and candidates.has(picked_card):
		old_card = picked_card
	picked_card = null
	var target_rarity = old_card.rarity + 1
	var pool = LootTables.get_player_action_cards().filter(func(c): return c.rarity == target_rarity and c.id != old_card.id)
	if pool.is_empty():
		pool = LootTables.get_unlocked_action_cards().filter(func(c): return c.rarity == target_rarity and c.id != old_card.id)
	if pool.is_empty():
		pool = LootTables.get_all_action_cards().filter(func(c): return c.rarity == target_rarity and c.id != old_card.id)
	if pool.is_empty():
		return "A forja esfria e não rende nada. Seu ouro fica com você."
	RunManager.spend_gold(cost)
	var upgraded: ActionCard = pool[randi() % pool.size()]
	var idx = RunManager.player_deck.find(old_card)
	RunManager.player_deck[idx] = upgraded
	_add_transform(_card_visual(old_card, TRANSFORM_CARD_SCALE), _card_visual(upgraded, TRANSFORM_CARD_SCALE), "forge",
		ActionCardVisual.get_rarity_color(upgraded.rarity), "ANTES", "FORJADA")
	if cost <= 0:
		return "A brasa ainda estava viva. A carta sai da forja transformada:"
	return "A carta sai da forja transformada (-%d de ouro):" % cost

# Caçador: troca 1 carta aleatória do baralho por outra da MESMA raridade (outro id).
func _hunter_swap(cost: int = HUNTER_SWAP_COST, who: String = "O caçador") -> String:
	if RunManager.player_deck.is_empty():
		return "%s não vê nenhuma carta pra trocar." % who
	var old_card: ActionCard = RunManager.player_deck[randi() % RunManager.player_deck.size()]
	if picked_card != null and RunManager.player_deck.has(picked_card):
		old_card = picked_card
	picked_card = null
	var pool = LootTables.get_player_action_cards().filter(func(c: ActionCard): return c.rarity == old_card.rarity and c.id != old_card.id)
	if pool.is_empty():
		pool = LootTables.get_unlocked_action_cards().filter(func(c: ActionCard): return c.rarity == old_card.rarity and c.id != old_card.id)
	if pool.is_empty():
		pool = LootTables.get_all_action_cards().filter(func(c: ActionCard): return c.rarity == old_card.rarity and c.id != old_card.id)
	if pool.is_empty():
		return "%s balança a cabeça: não tem troca justa pra essa carta." % who
	if cost > 0:
		RunManager.spend_gold(cost)
	var new_card: ActionCard = LootTables.pick_weighted_actions(pool, 1)[0]
	RunManager.player_deck[RunManager.player_deck.find(old_card)] = new_card
	_add_transform(_card_visual(old_card, TRANSFORM_CARD_SCALE), _card_visual(new_card, TRANSFORM_CARD_SCALE), "swap",
		ActionCardVisual.get_rarity_color(new_card.rarity), "ANTES", "TROCADA")
	if cost > 0:
		return "%s fecha negócio (-%d de ouro):" % [who, cost]
	return "%s fecha negócio:" % who

# Nômade: mesma troca do Caçador (mesma raridade), com o custo e a fala do deserto.
func _nomad_swap() -> String:
	var res: String = _hunter_swap(NOMAD_SWAP_COST, "O nômade")
	return res

# Monge/escriba/livro: troca 1 Lei por outra que o jogador ainda não tem. Ninguém escreve
# Lei nova (os altares recusam desde a ordem dele): é sempre uma Lei que já existia.
func _monk_swap_law(who: String = "O monge", done: String = "") -> String:
	if RunManager.active_rules.is_empty():
		return "%s não encontra nenhuma Lei sua para reescrever." % who
	var old_rule: RuleCard = RunManager.active_rules[randi() % RunManager.active_rules.size()]
	if picked_law != null and RunManager.active_rules.has(picked_law):
		old_rule = picked_law
	picked_law = null
	var owned_ids: Array[String] = []
	for r in RunManager.active_rules:
		owned_ids.append(r.id)
	var pool = LootTables.get_player_rules().filter(func(r: RuleCard): return not owned_ids.has(r.id))
	if pool.is_empty():
		pool = LootTables.get_unlocked_rules().filter(func(r: RuleCard): return not owned_ids.has(r.id))
	if pool.is_empty():
		pool = LootTables.get_all_rules().filter(func(r: RuleCard): return not owned_ids.has(r.id))
	pool.shuffle()
	RunManager.remove_rule(old_rule.id)
	for cand in pool:
		if RunManager.add_rule(cand):
			_add_transform(_law_visual(old_rule, TRANSFORM_LAW_SCALE), _law_visual(cand, TRANSFORM_LAW_SCALE), "law",
				Color(0.72, 0.55, 1.0), "REVOGADA", "NOVA LEI")
			return done if done != "" else "%s troca a sua Lei por outra que já existia e que ele sabe de cor:" % who
	# Nenhuma serviu (todas incompatíveis ou sem opções): devolve a original.
	RunManager.add_rule(old_rule)
	return "%s não acha Lei melhor pra você." % who

func _give_random_law() -> String:
	var owned_ids: Array[String] = []
	for r in RunManager.active_rules:
		owned_ids.append(r.id)
	var pool = LootTables.get_player_rules().filter(func(r: RuleCard): return not owned_ids.has(r.id))
	if pool.is_empty():
		pool = LootTables.get_unlocked_rules().filter(func(r: RuleCard): return not owned_ids.has(r.id))
	if pool.is_empty():
		pool = LootTables.get_all_rules().filter(func(r: RuleCard): return not owned_ids.has(r.id))
	if pool.is_empty():
		RunManager.add_gold(10)
		return "Você já conhece todas as Leis. A pedra devolve +10 de ouro."
	var rule: RuleCard = LootTables.pick_weighted_rules(pool, 1)[0]
	if RunManager.add_rule(rule):
		preview_hbox.add_child(_labeled_law_visual("NOVA LEI", rule, Color(1.2, 1.15, 0.85)))
		return "Uma Lei se revela:"
	# Limite de Leis: o jogador escolhe qual revogar.
	discard_modal.prompt_replace(rule)
	return "Suas Leis tão lotadas. Escolhe qual vai sair."

func _on_reward_law_replaced(_old: RuleCard, new_rule: RuleCard) -> void:
	_set_fit_text(status_label, "Uma Lei se revela:", 40)
	preview_hbox.add_child(_labeled_law_visual("NOVA LEI", new_rule, Color(1.2, 1.15, 0.85)))

func _on_reward_law_declined() -> void:
	_set_fit_text(status_label, "Você recusou a Lei oferecida.", 40)

func _on_leave_pressed() -> void:
	if pending_ambush_kind != "":
		# Escaramuça 6x6 forçada; ao vencer, volta pro mapa (nó do "?" já consumido).
		RunManager.ambush_kind = pending_ambush_kind
		RunManager.ambush_bonus_gold = pending_ambush_bonus
		RunManager.current_node_type = MapNode.NodeType.Duelo
		RunManager.current_board_size = RunManager.AMBUSH_BOARD_SIZE
		RunManager.current_board_layout = Board.LAYOUT_CLASSIC
		SceneTransition.go("res://scenes/main.tscn")
		return
	SceneTransition.go(MAP_SCENE_PATH)

# Pré-visualizações (mesmo padrão da BetView).
# Carta / Lei com tooltip no hover, sem legenda (usado pela tela de transformação).
func _card_visual(card: ActionCard, sc: float) -> Control:
	var visual = ActionCardVisual.new(card, true, sc)
	visual.mouse_filter = Control.MOUSE_FILTER_STOP
	visual.mouse_entered.connect(func():
		if card_tooltip:
			card_tooltip.show_tooltip(card, visual.global_position + Vector2(visual.custom_minimum_size.x / 2.0, 0.0)))
	visual.mouse_exited.connect(func():
		if card_tooltip:
			card_tooltip.hide_tooltip())
	return visual

func _law_visual(rule: RuleCard, sc: float) -> Control:
	var visual = RuleCardVisual.new(rule, null, true, sc)
	visual.mouse_filter = Control.MOUSE_FILTER_STOP
	visual.mouse_entered.connect(func():
		if rule_tooltip:
			rule_tooltip.show_tooltip(rule, visual.global_position + Vector2(visual.custom_minimum_size.x / 2.0, 0.0)))
	visual.mouse_exited.connect(func():
		if rule_tooltip:
			rule_tooltip.hide_tooltip())
	return visual

func _add_transform(old_v: Control, new_v: Control, kind: String, accent: Color, old_cap: String, new_cap: String) -> void:
	var reveal := TransformReveal.new(old_v, new_v, kind, accent, old_cap, new_cap)
	preview_hbox.add_child(reveal)
	if skip_animations:
		reveal.finish_now()

func _labeled_card_visual(caption: String, card: ActionCard, tint: Color) -> Control:
	var box = VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var label = Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
	box.add_child(label)
	var visual = ActionCardVisual.new(card, true, PREVIEW_SCALE)
	visual.modulate = tint
	visual.mouse_filter = Control.MOUSE_FILTER_STOP
	visual.mouse_entered.connect(func():
		if card_tooltip:
			card_tooltip.show_tooltip(card, visual.global_position + Vector2(visual.custom_minimum_size.x / 2.0, 0.0))
	)
	visual.mouse_exited.connect(func():
		if card_tooltip:
			card_tooltip.hide_tooltip()
	)
	box.add_child(visual)
	return box

func _labeled_law_visual(caption: String, rule: RuleCard, tint: Color) -> Control:
	var box = VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var label = Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
	box.add_child(label)
	var visual = RuleCardVisual.new(rule, null, true, PREVIEW_SCALE)
	visual.modulate = tint
	visual.mouse_filter = Control.MOUSE_FILTER_STOP
	visual.mouse_entered.connect(func():
		if rule_tooltip:
			rule_tooltip.show_tooltip(rule, visual.global_position + Vector2(visual.custom_minimum_size.x / 2.0, 0.0))
	)
	visual.mouse_exited.connect(func():
		if rule_tooltip:
			rule_tooltip.hide_tooltip()
	)
	box.add_child(visual)
	return box

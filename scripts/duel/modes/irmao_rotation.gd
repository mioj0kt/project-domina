class_name IrmaoRotation
extends RefCounted

# O IRMÃO (chefe do Lado de Baixo) não tem Lei própria: ele COPIA a Lei de cada chefe
# que o jogador derrotou nesta run, DUAS de cada vez, e troca o par no meio do duelo,
# comentando cada uma. É uma revisão da run inteira num duelo só.
#
# Como funciona: o modo de duelo "de verdade" (main.current_duel) é sempre um chefe
# comum (DuelBoss, DuelBossDesert, ...) com a Lei daquela run; a segunda Lei é outro
# modo de chefe (`second`) rodando no MESMO tabuleiro. O controller processa os eventos
# das duas, e as views acham o modo de cada chefe por IrmaoRotation.duel_of (main.law_duels).
# A cada PHASE_PLIES jogadas, o tabuleiro esquece as Leis do par (Board.clear_law_state)
# e entra o par seguinte.
#
# A ordem segue os biomas da run (floresta -> arquivo), de dois em dois, dando a volta:
# (floresta, deserto), (mina, cume), (caldeira, costa), (arquivo, floresta)...

# 6 rodadas por par: a Lei mais lenta (4 rodadas) ainda age dentro do par.
const PHASE_PLIES: int = 12
const ORDER: Array[String] = ["floresta", "deserto", "mina", "cume", "caldeira", "costa", "arquivo"]

var laws: Array = []          # [{"biome": String, "law": String}]
var index: int = 0            # par atual (0, 1, 2...)
var second: DuelBoss = null   # a segunda Lei copiada (a primeira é main.current_duel)
var fixed_rules: Array = []   # Leis de chefe que estão no quadro do inimigo agora
var _ply: int = 0

func _init() -> void:
	for b in ORDER:
		laws.append({"biome": b, "law": _run_law(b)})

# --- consulta usada pelas views: o modo ativo de um chefe (exato) / o modificador ---
static func duel_of(host, cls):
	if host == null:
		return null
	if host.has_method("law_duel_of"):
		return host.law_duel_of(cls)
	var d = host.get("current_duel")
	return d if d != null and d.get_script() == cls else null

static func mod_of(host, field: String):
	if host == null:
		return null
	var duels: Array = host.law_duels() if host.has_method("law_duels") else [host.get("current_duel")]
	for d in duels:
		if d != null and d.get(field) != null:
			return d.get(field)
	return null

static func _run_law(b: String) -> String:
	if RunManager == null:
		return ""
	match b:
		"floresta": return RunManager.forest_boss_law_id
		"deserto": return RunManager.desert_boss_law_id
		"mina": return RunManager.mine_boss_law_id
		"cume": return RunManager.cume_boss_law_id
		"caldeira": return RunManager.caldeira_boss_law_id
		"costa": return RunManager.costa_boss_law_id
		"arquivo": return RunManager.arquivo_boss_law_id
	return ""

static func _new_boss(b: String) -> DuelBoss:
	match b:
		"deserto": return DuelBossDesert.new()
		"mina": return DuelBossMine.new()
		"cume": return DuelBossCume.new()
		"caldeira": return DuelBossCaldeira.new()
		"costa": return DuelBossCosta.new()
		"arquivo": return DuelBossArquivo.new()
	return DuelBoss.new()

func _entry(slot: int) -> Dictionary:
	return laws[slot % laws.size()]

func current_biomes() -> Array:
	return [String(_entry(index * 2)["biome"]), String(_entry(index * 2 + 1)["biome"])]

func next_biomes() -> Array:
	return [String(_entry(index * 2 + 2)["biome"]), String(_entry(index * 2 + 3)["biome"])]

func plies_left() -> int:
	return PHASE_PLIES - (_ply % PHASE_PLIES)

# Modo de duelo da Lei na posição `slot` da ordem (o construtor de cada chefe já
# sorteia/guarda a Lei da run quando ela ainda não existe).
func _make(slot: int) -> DuelBoss:
	var e: Dictionary = _entry(slot)
	var d: DuelBoss = _new_boss(String(e["biome"]))
	if String(e["law"]) != "":
		d.law_id = String(e["law"])
	else:
		e["law"] = d.law_id
	d.mod_biome = String(e["biome"])
	return d

# A primeira Lei vira o modo do duelo; a segunda é preparada depois da moeda
# (setup_second), quando os times já existem.
func first_phase() -> DuelBoss:
	index = 0
	_ply = 0
	second = _make(1)
	return _make(0)

func all_fixed_rules(primary: DuelBoss) -> Array:
	var out: Array = []
	out.append_array(primary.get_enemy_fixed_rules())
	if second != null:
		out.append_array(second.get_enemy_fixed_rules())
	return out

func setup_second(host) -> void:
	if second == null:
		return
	second.setup(host.board, host.human_team, host.ai_team, host.sudden_death_mgr)
	second.apply_board_modifiers()

# Chamado pelo controller no fim de cada jogada (depois dos eventos das Leis).
func after_ply(host) -> void:
	if host.is_game_over:
		return
	_ply += 1
	if _ply % PHASE_PLIES == 0:
		await rotate(host)

func rotate(host) -> void:
	for old in [host.current_duel, second]:
		if old is DuelBossArquivo:
			(old as DuelBossArquivo).restore_errata()   # Errata: a Lei riscada do jogador volta
	var old_caps: int = host.current_duel.captures_by_player
	index += 1
	var nxt: DuelBoss = _make(index * 2)
	var nxt2: DuelBoss = _make(index * 2 + 1)
	var board: Board = host.board
	var center: Vector2 = host.board_offset + Vector2(board.cols * host.cell_size / 2.0, board.rows * host.cell_size / 2.0)

	# 1) o Irmão "vira a página": as Leis velhas somem do tabuleiro
	Sfx.play("irmao_pressentimento")
	board.clear_law_state()
	if host.frog_animation_view != null:
		host.frog_animation_view.active_flies.clear()
		host.frog_animation_view.hazard_tiles = []
		var bait: Array = []
		for b in board.bait_flies:
			bait.append(b["pos"])
		host.frog_animation_view.ensure_static_flies(bait)
	Juice.ring(host, center, host.cell_size * 3.5, Color(1.0, 0.35, 0.3), 6.0, 0.6)
	host.queue_redraw()
	await host.get_tree().create_timer(0.35).timeout

	# 2) entram as duas Leis seguintes, no mesmo tabuleiro
	second = null
	nxt.setup(board, host.human_team, host.ai_team, host.sudden_death_mgr)
	nxt.captures_by_player = old_caps
	nxt.apply_board_modifiers()
	host.current_duel = nxt
	second = nxt2
	setup_second(host)
	var new_rules: Array = all_fixed_rules(nxt)
	host.replace_enemy_fixed_rules(fixed_rules, new_rules)
	fixed_rules = new_rules
	host.ensure_mine_overlay()
	var frog = host.law_duel_with(DuelBoss.LAW_FROG)
	if frog != null:
		frog.should_spawn_new_flies = false
		await host.frog_animation_view.spawn_new_flies(frog.hazard_tiles)

	Sfx.play("irmao_impacto")
	var names: Array = []
	for r in new_rules:
		names.append(String(r.name).to_upper())
	host.rule_banner_view.pop_rule_trigger(center, "O IRMÃO COPIA: %s" % " + ".join(names), Color(1.0, 0.42, 0.34))
	if host.boss_banter != null and is_instance_valid(host.boss_banter):
		var cb: Array = current_biomes()
		host.boss_banter.law_id = nxt.law_id
		host.boss_banter.react("copy_" + String(cb[0]), true)
		host.boss_banter.queue_line(BossDialogue.pick("irmao", "copy_" + String(cb[1])))
	host.queue_redraw()
	await host.get_tree().create_timer(0.6).timeout

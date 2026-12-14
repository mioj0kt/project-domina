class_name DuelHard
extends DuelBase

func setup(p_board: Board, p_human_team: int, p_ai_team: int, p_sudden_death_mgr: SuddenDeathManager) -> void:
	super.setup(p_board, p_human_team, p_ai_team, p_sudden_death_mgr)

func apply_board_modifiers() -> void:
	# Nenhum modificador aplicado ao tabuleiro
	pass

func get_base_gold() -> int:
	return 25

func get_capture_gold() -> int:
	return mini(captures_by_player, CAPTURE_GOLD_CAP + 1)

func get_survival_gold(alive: int) -> int:
	return mini(int(ceil(float(alive) / 3.0)), SURVIVAL_GOLD_CAP + 1)

# Sem Leis fixas (a Coroa de Ferro e a Lei exclusiva de inimigo saíram): o Duelo Forte
# agora tem um DESAFIO (DuelChallenge), e cumpri-lo é o que dá a escolha de Lei.
var challenge: DuelChallenge = null
var challenge_ok: bool = false

func calculate_reward_gold(win_kind: String = "") -> Dictionary:
	var d: Dictionary = super.calculate_reward_gold(win_kind)
	if challenge != null:
		challenge_ok = challenge.success(win_kind)
		d["challenge_title"] = DuelChallenge.title(challenge.id)
		d["challenge_ok"] = challenge_ok
	return d

func get_enemy_random_rule_count() -> int:
	return EnemyScaling.hard_rules()

func get_enemy_card_count() -> int:
	return EnemyScaling.hard_cards()

class_name CardFootnote
extends ActionCard

# Nota de Rodapé (Arquivo das Horas): uma Lei do adversário (não as de chefe)
# fica riscada por 3 turnos dele. A Lei sai do pipeline e volta inteira depois.
#
# Estado no host (META): [regra, jogadas restantes]. O controlador chama tick()
# no fim de cada jogada e restore_all() quando o duelo acaba.

const PLIES: int = 6
const META := "footnotes"

func _init() -> void:
	id = "footnote"
	icon_path = "res://assets/sprites/cards/icons/footnote.png"
	name = "Nota de Rodapé"
	description = "Risca uma Lei do inimigo por 3 turnos. Leis de chefe não podem ser riscadas."
	rarity = Rarity.COMMON
	target_type = TargetType.NONE

static func _candidates(board: Board, team: int) -> Array:
	var out: Array = []
	if board.rule_pipeline == null:
		return out
	var player_side: bool = team == board.human_team_color
	for r in board.rule_pipeline.active_rules:
		if r.boss_law or r.erratum:
			continue
		var is_player_rule: bool = RunManager != null and RunManager.active_rules.has(r)
		# o jogador risca as Leis do inimigo; a IA risca as do jogador
		if player_side == is_player_rule:
			continue
		out.append(r)
	return out

func can_play(board: Board, team: int, _context: Dictionary = {}) -> bool:
	return not _candidates(board, team).is_empty()

func execute(board: Board, _target_pos: Vector2i, team: int, context: Dictionary = {}) -> void:
	var cands: Array = _candidates(board, team)
	if cands.is_empty():
		return
	var pick: RuleCard = cands[randi() % cands.size()]
	board.rule_pipeline.active_rules.erase(pick)
	pick.erratum = true
	var main = context.get("main")
	if main != null:
		var list: Array = main.get_meta(META, [])
		list.append([pick, PLIES])
		main.set_meta(META, list)
	Sfx.play("errata")
	_pop_banner(context, "RISCADA: %s" % pick.name.to_upper(), Color(0.9, 0.35, 0.3))

# Fim de jogada: conta as jogadas e devolve as Leis cujo prazo acabou.
static func tick(host: Node, board: Board) -> Array:
	var back: Array = []
	if host == null or not host.has_meta(META):
		return back
	var keep: Array = []
	for e in host.get_meta(META):
		var left: int = int(e[1]) - 1
		if left > 0:
			keep.append([e[0], left])
			continue
		var r: RuleCard = e[0]
		r.erratum = false
		if board != null and board.rule_pipeline != null and not board.rule_pipeline.active_rules.has(r):
			board.rule_pipeline.add_rule_unchecked(r)
		back.append(r)
	host.set_meta(META, keep)
	return back

static func restore_all(host: Node) -> void:
	if host == null or not host.has_meta(META):
		return
	for e in host.get_meta(META):
		(e[0] as RuleCard).erratum = false
	host.remove_meta(META)

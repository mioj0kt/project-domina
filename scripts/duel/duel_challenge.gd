class_name DuelChallenge
extends RefCounted

# Desafio do Duelo Forte. Cada nó de Duelo Forte sorteia um (MapNode.challenge),
# mostrado no mapa e, no duelo, numa plaquinha que acompanha o andamento.
# Vencer o duelo dá ouro + Carta; vencer CUMPRINDO o desafio dá também a escolha de Lei.
#
#   clean_hands   Mãos limpas : vença sem jogar Cartas de Ação
#   lightning     Relâmpago   : vença em até N turnos seus (N cresce com o tabuleiro)
#   before_end    Antes do fim: vença capturando tudo ou travando o inimigo (não por pontos)
#   coronation    Coroação    : promova 2 peças a Dama no duelo
#   double_strike Golpe duplo : capture 2 ou mais peças num lance só
#   first_blood   Primeiro sangue: faça a primeira captura do duelo (antes de perder peça)
#   king_hunt     Caça à Dama : capture uma Dama inimiga
#   arsenal       Arsenal     : jogue 3 Cartas no duelo
#   no_crown      Sem coroa   : vença sem promover nenhuma Dama
#   overtime      Prorrogação : vença na contagem de pontos da Morte Súbita

signal changed

const IDS: Array[String] = ["clean_hands", "lightning", "before_end", "coronation", "double_strike",
	"first_blood", "king_hunt", "arsenal", "no_crown", "overtime"]
const CROWNS_NEEDED: int = 2
const CARDS_NEEDED: int = 3

enum State { PENDING, OK, FAILED }

var id: String = ""
var limit: int = 0          # Relâmpago: máximo de turnos
var turns: int = 0          # turnos do jogador já jogados
var crowns: int = 0         # Coroação: promoções do jogador
var achieved: bool = false  # Coroação / Golpe duplo: meta batida
var failed: bool = false    # Mãos limpas / Relâmpago / Sem coroa / Primeiro sangue: regra quebrada
var cards: int = 0          # Arsenal: Cartas jogadas
var won_on_points: bool = false   # Prorrogação: a vitória veio da contagem da Morte Súbita
var _last_kings: int = -1

static func random_id() -> String:
	return IDS.pick_random()

static func title(cid: String) -> String:
	match cid:
		"clean_hands": return "Mãos limpas"
		"lightning": return "Relâmpago"
		"before_end": return "Antes do fim"
		"coronation": return "Coroação"
		"double_strike": return "Golpe duplo"
		"first_blood": return "Primeiro sangue"
		"king_hunt": return "Caça à Dama"
		"arsenal": return "Arsenal"
		"no_crown": return "Sem coroa"
		"overtime": return "Prorrogação"
	return ""

# Turnos do Relâmpago: o tabuleiro maior pede mais tempo para chegar no inimigo.
static func lightning_limit(board_size: Vector2i) -> int:
	return 2 * maxi(board_size.x, board_size.y) + 2

static func describe(cid: String, board_size: Vector2i) -> String:
	match cid:
		"clean_hands": return "Vença sem jogar Cartas."
		"lightning": return "Vença em até %d turnos." % lightning_limit(board_size)
		"before_end": return "Vença sem ir para os pontos."
		"coronation": return "Faça 2 Damas."
		"double_strike": return "Capture 2 peças num lance."
		"first_blood": return "Capture antes do inimigo."
		"king_hunt": return "Capture uma Dama inimiga."
		"arsenal": return "Jogue 3 Cartas."
		"no_crown": return "Vença sem fazer Dama."
		"overtime": return "Vença nos pontos."
	return ""

func setup(cid: String, board_size: Vector2i) -> void:
	id = cid
	limit = lightning_limit(board_size)

func state() -> int:
	if failed:
		return State.FAILED
	if achieved:
		return State.OK
	return State.PENDING

# Texto curto do andamento, mostrado embaixo do nome na plaquinha.
func progress_text() -> String:
	match id:
		"clean_hands":
			return "Carta jogada" if failed else "Nenhuma Carta jogada"
		"lightning":
			return "Turno %d de %d" % [mini(turns, limit), limit] if not failed else "Passou de %d turnos" % limit
		"before_end":
			return "Eliminação ou bloqueio"
		"coronation":
			return "Damas %d de %d" % [mini(crowns, CROWNS_NEEDED), CROWNS_NEEDED]
		"double_strike", "king_hunt":
			return "Feito!" if achieved else "Ainda não"
		"first_blood":
			return "Feito!" if achieved else ("O inimigo capturou primeiro" if failed else "Ninguém capturou ainda")
		"arsenal":
			return "Cartas %d de %d" % [mini(cards, CARDS_NEEDED), CARDS_NEEDED]
		"no_crown":
			return "Você promoveu uma Dama" if failed else "Nenhuma Dama promovida"
		"overtime":
			return "Leve até a Morte Súbita"
	return ""

# [atual, total] para a barra em blocos da plaquinha; [] quando o desafio não conta nada.
func progress_counts() -> Array:
	match id:
		"lightning": return [mini(turns, limit), limit]
		"coronation": return [mini(crowns, CROWNS_NEEDED), CROWNS_NEEDED]
		"arsenal": return [mini(cards, CARDS_NEEDED), CARDS_NEEDED]
	return []

# --- eventos do duelo -------------------------------------------------------

func on_card_played() -> void:
	cards += 1
	if id == "clean_hands" and not failed:
		failed = true
	if id == "arsenal" and cards >= CARDS_NEEDED and not achieved:
		achieved = true
	changed.emit()

# Uma peça saiu do tabuleiro (captura ou outra causa). mine = era do jogador.
func on_piece_lost(mine: bool, was_king: bool) -> void:
	if id == "first_blood" and not achieved and not failed:
		if mine:
			failed = true
		else:
			achieved = true
		changed.emit()
	if id == "king_hunt" and not mine and was_king and not achieved:
		achieved = true
		changed.emit()

func on_player_turn_done() -> void:
	turns += 1
	if id == "lightning" and turns > limit and not failed:
		failed = true
	changed.emit()

func on_combo(count: int) -> void:
	if id == "double_strike" and count >= 2 and not achieved:
		achieved = true
		changed.emit()

# Conta as promoções do jogador pela subida no nº de Damas dele (vale para coroação
# no tabuleiro, por Carta ou por Lei).
func on_board_checked(board: Board, team: int) -> void:
	var k: int = 0
	for r in range(board.rows):
		for c in range(board.cols):
			var p = board.grid[r][c]
			if p != Board.EMPTY and p.owner_team == team and p.is_king:
				k += 1
	if _last_kings < 0:
		_last_kings = k
		return
	if k > _last_kings:
		crowns += k - _last_kings
		if id == "coronation" and crowns >= CROWNS_NEEDED and not achieved:
			achieved = true
		if id == "no_crown":
			failed = true
		changed.emit()
	_last_kings = k

# Resultado final (chamado na vitória). win_kind: "elimination", "blockade" ou "" (pontos).
func success(win_kind: String) -> bool:
	match id:
		"clean_hands", "lightning":
			return not failed
		"before_end":
			return win_kind == "elimination" or win_kind == "blockade"
		"overtime":
			return won_on_points
		"no_crown":
			return not failed
		"coronation", "double_strike", "first_blood", "king_hunt", "arsenal":
			return achieved
	return false

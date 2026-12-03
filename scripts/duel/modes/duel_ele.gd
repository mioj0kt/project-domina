class_name DuelEle
extends DuelBase

# O duelo secreto contra "ele". Só existe depois do Irmão, com o Grimório completo.
# Damas puras: ninguém tem Lei (as do jogador foram anuladas e viraram as falas
# dele, ver EleTransition), ninguém tem carta. A captura obrigatória é a única Lei
# que sobrou em todas as ilhas, então ela fica. Ele joga melhor que qualquer chefe.
# Perder aqui perde a run.

func setup(p_board: Board, p_human_team: int, p_ai_team: int, p_sudden_death_mgr: SuddenDeathManager) -> void:
	super.setup(p_board, p_human_team, p_ai_team, p_sudden_death_mgr)
	# Morte Súbita só como anti-impasse (como nos chefes): o duelo é por eliminação
	if p_sudden_death_mgr != null:
		p_sudden_death_mgr.stall_only = true

func get_enemy_fixed_rules() -> Array[RuleCard]:
	return []

func get_enemy_random_rule_count() -> int:
	return 0

func get_enemy_card_count() -> int:
	return 0

func uses_sudden_death() -> bool:
	return true

func get_status_text() -> String:
	return ""

# Perfil da IA dele: a busca mais funda do jogo e nenhuma folga.
# Durante a transição para as formas do outro tabuleiro (EleChess) ele joga mal de
# propósito: busca rasa, folga grande e erros de vez em quando.
static var chess_active: bool = false

static func ai_profile() -> Dictionary:
	if chess_active:
		return {"depth": 1, "tolerance": 9.0, "blunder": 0.35, "cards": false}
	# (o controller NÃO desconta 1 no tabuleiro 10x10 para ele, como faz com os chefes)
	return {"depth": 4, "tolerance": 0.0, "blunder": 0.0, "cards": false}

func calculate_reward_gold(_win_kind: String = "") -> Dictionary:
	return {"base": 0, "captures": 0, "survival": 0, "bonus": 0, "storm": 0, "storm_label": "",
		"finish": 0, "finish_label": "", "total": 0}

# --- As falas dele. Não tem rosto nem balão: ele fala pelas Leis. Cada fala é uma
# Lei sem efeito (nome curto em cima, a fala no pergaminho). ---

# Como ele fala: frases curtas e diretas, uma ideia por carta, sem enigma no meio da
# frase. O título é só um rótulo de duas ou três palavras. Ele nunca diz o nome do
# mundo que viu ("lá", "o outro tabuleiro"), nunca se apresenta, e é gentil.

# Viram nas cartas do jogador, uma a uma, na transição (na ordem). Com poucas Leis
# o jogador vê as primeiras e a última ("EU COMEÇO" sempre fecha).
const OPENING: Array = [
	["VOCÊ CHEGOU", "Você não é o primeiro. Mas é o primeiro que chegou até aqui."],
	["OS OUTROS", "Muitos vieram antes. O Guia ensinou todos. Nenhum juntou tudo."],
	["OBRIGADO", "Você juntou todas as Leis e Cartas. Era disso que eu precisava."],
	["O IRMÃO", "O Irmão achou que eu tinha escolhido ele. Nunca foi ele."],
	["O SONHO", "Eu vi um tabuleiro onde cada peça pode virar algo maior."],
	["EU COMEÇO", "Agora, sem Leis e sem Cartas. Vamos ver se você é digno. Eu começo."],
]

# Reações durante o duelo (uma Lei de cada vez).
# piece_lost = o jogador capturou uma dele; capture_boss = ele capturou do jogador.
const REACT: Dictionary = {
	"piece_lost": [["ISSO", "Isso. É assim que se cresce."], ["MELHOR", "Você joga melhor que todos que vieram antes."]],
	"capture_boss": [["DESCULPA", "Desculpa. Eu precisava fazer isso."], ["NÃO PARE", "Perdeu uma. Não pare agora."]],
	"promote_player": [["COROA", "Uma coroa. Lá, ela seria só o começo."]],
	"promote_boss": [["NENHUMA", "Eu tento virar outra coisa. Nunca consigo."]],
	"player_low": [["AINDA DÁ", "Os outros desistiam aqui. Você não."]],
	"boss_low": [["QUASE", "Parte de mim quer que você vença."]],
	"sudden_death": [["SEM PRESSA", "Sem pressa. Eu esperei séculos por você."]],
	"win": [["O RITUAL", "Você é digno. Terminaremos o ritual agora."]],
	"chess_start": [["LÁ", "É assim lá. Sente?"], ["OLHA", "Olha o que a gente seria."], ["CRESCER", "Cada uma do seu jeito. Viu?"]],
	"chess_end": [["NÃO FECHOU", "A forma não fechou. Nunca fecha."], ["AINDA NÃO", "Ainda não. Mas foi quase."]],
	"lose": [["DE NOVO", "Este corpo se desfaz. O Oráculo vai fazer outro."]],
}

# Conforme o duelo avança, ele conta a história em várias Leis seguidas (uma frase
# por Lei), ocupando mais espaços do quadro. Por fase (ElePresence.stage 1 e 2).
const STORY: Array = [
	[   # fase 1
		[["EU ERA", "Eu era uma peça comum, igual a você."], ["AS VISÕES", "Um dia comecei a ver outro tabuleiro."], ["LÁ", "Lá, cada peça anda do seu jeito."]],
		[["O RITUAL", "Eu tentei ser o corpo do ritual."], ["NÃO DEU", "Não deu certo. Faltava alguém de fora."], ["VOCÊ", "Faltava você."]],
		[["OS ESCRIBAS", "Eu mandei os escribas pararem de escrever Leis novas."], ["OS ALTARES", "E mandei os altares recusarem tudo o que eles escrevessem."], ["O MOTIVO", "Sem Leis novas sendo fabricadas, ficava mais fácil juntar todas."]],
	],
	[   # fase 2
		[["OS CORPOS", "Eu criei corpos vazios para quem viesse de fora."], ["MUITOS", "Muitos vieram. Todos se desfizeram."], ["VOCÊ NÃO", "Você não se desfez."]],
		[["O GUIA", "O Guia ensinava o caminho."], ["O IRMÃO", "O Irmão só assistia."], ["EU", "Eu só esperava."]],
		[["CRESCER", "Lá, ninguém precisa ser igual."], ["LIVRE", "Ninguém fica preso numa forma só."]],
	],
]

# Frases soletradas em cartas (uma palavra por carta, na ordem da frase).
# Fase 2: ele insiste; fase 3: ele está quebrando.
const WORDS: Array = [
	[],
	[],
	[["VOCÊ", "É", "O", "QUE", "FALTAVA"], ["NÃO", "PARE", "AGORA"], ["EU", "ESPEREI", "POR", "VOCÊ"], ["TERMINE", "O", "QUE", "EU", "COMECEI"]],
	[["EU", "ESTOU", "QUEBRANDO"], ["CONTINUE"], ["LÁ", "NINGUÉM", "É", "IGUAL"], ["MAIS", "UM", "POUCO"], ["EU", "VEJO", "O", "OUTRO", "LADO"]],
]

static func line_rule(pair: Array, i: int) -> RuleCard:
	var r := RuleCard.new()
	r.id = "ele_line_%d" % i
	r.name = String(pair[0])
	r.description = String(pair[1])
	r.category = RuleCard.Category.BOSS
	r.card_skin = "ele"   # a Lei de chefe em cinza
	r.scope = RuleCard.Scope.AI_ONLY
	r.rarity = RuleCard.Rarity.LEGENDARY
	r.cost = 0
	return r

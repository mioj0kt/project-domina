class_name BossDialogue
extends RefCounted
# Personalidade, voz e falas dos Chefes (um por bioma). Para ajustar o tom ou o nome
# de um chefe, é só editar este arquivo.
#
# Cada chefe tem um jeito próprio de falar (e de soar):
#   Musgo (floresta)       : avô da roça, lento, esquecido, cochila no meio da fala;
#                            mede tudo em estações. Voz de madeira grave, fala devagar.
#   Faraó (deserto)        : fala de si na 3ª pessoa, CAPS quando se empolga, vive do
#                            próprio reflexo e exige aplauso. Voz de metal dourado.
#   Garimpeiro (mina)      : cego, ouve tudo; repete palavras como eco, sussurra, conta
#                            coisas e conversa com a mina. Voz oca com eco atrás.
#   Montanhista (cume)     : cansado, poucas palavras, gentil e melancólico; conselho
#                            de montanha e um tremor de frio. Voz soprada e trêmula.
#   Ferreira (caldeira)    : mestra de oficina, mandona e perfeccionista; tudo é
#                            fornada, têmpera e acabamento. Voz firme com "tim".
#   Faroleiro (costa)      : velho marinheiro distraído, conta causos que nunca
#                            termina, chama o jogador de "meu jovem".
#   Cronista (arquivo)     : bibliotecário pontual e pedante; tudo é página,
#                            capítulo, índice e nota de rodapé.
#
# COMO ESCREVER AS FALAS: frases inteiras, que fluem como gente falando (vírgula em
# vez de um ponto a cada duas palavras: a digitação segura em cada ponto e a fala
# fica picada). A marca de cada chefe aparece de leve, não em toda frase. Nada de
# jargão que o jogador não entende (grumete, rebarba, errata...). Até ~80 letras.
# Lore: nunca nomear o xadrez, e nada de "de novo"/"volta outro dia" sobre a run
# (cada run é única).
#
# Campos de voz: voice = grupo do Sfx tocado a cada letra; intro = som da entrada;
# cps = letras por segundo; pause = quanto ela segura nas pontuações (1 = normal);
# pitch_spread = quanto o tom de cada letra varia (fala mais "cantada" ou mais reta).
#
# Eventos:
#   start / start_<id da lei>  : começo do duelo (fala de personalidade e, logo
#                                depois, a que apresenta a lei sorteada)
#   win / lose                 : o JOGADOR venceu / perdeu
#   capture_boss / piece_lost  : o chefe capturou / o jogador capturou
#   multi_capture / boss_combo : o jogador / o chefe capturou 2+ de uma vez
#   boss_low / player_low      : o chefe / o jogador ficou com 3 peças ou menos
#   promote_player / promote_boss
#   card_player                : o jogador usou uma carta
#   sudden_death               : começou a Morte Súbita
#   idle                       : o jogador está pensando há muito tempo
#   law_<tipo>                 : evento da lei do chefe

const DATA := {
	"floresta": {
		"name": "MUSGO, O ANCIÃO",
		"tint": Color(0.55, 1.0, 0.5),
		"voice": "voz_musgo", "intro": "boss_intro_floresta", "cps": 27.0, "pause": 1.5, "pitch_spread": 0.03,
		"events": {
			"start": [
				"Opa, mais um querendo atravessar a minha mata sem pedir licença.",
				"Eu já estava aqui quando os seus avós nem tinham nascido, sabia?",
				"Senta aí, menino, que as raízes não têm pressa nenhuma.",
				"Fazia tanto tempo que ninguém aparecia que eu já conversava com os pássaros.",
				"Quebrou o quê? Não quebrou nada, ué. É só mais uma estação chegando.",
				"Hã? Ah, é você... Eu estava falando de quê mesmo?",
			],
			"start_frog_devourer": ["O sapo acordou com fome hoje, e eu bem que avisei.", "Cuidado com a língua do meu amigo, que ela alcança longe."],
			"start_owl_night": ["Quem manda na noite é a coruja, eu só faço companhia.", "Quando escurecer, nem adianta forçar a vista, menino."],
			"start_closing_forest": ["A mata vai fechando devagarzinho, mas fecha.", "Cada árvore que nasce é uma porta que bate na sua cara."],
			"start_vines": ["Os cipós sabem muito bem pra onde vão. Você é que não sabe.", "Olha onde pisa, menino, que os cipós andam sozinhos."],
			"start_fireflies": ["Pode seguir a luzinha, vai... só não diz que eu não avisei.", "Vaga-lume mente que é uma beleza, sabia?"],
			"start_hungry_roots": ["As raízes estão com fome, e pra falar a verdade sempre estiveram.", "Não foi o chão que tremeu, foram elas se espreguiçando."],
			"win": [
				"Hm. As raízes cederam, e eu nem sabia que elas faziam isso.",
				"Cortou fundo, hein? Pode passar, a mata abre caminho pra você.",
				"A mata vai lembrar de você por muitas estações. Eu também, infelizmente.",
				"Tá bom, tá bom, você venceu. Eu vou tirar um cochilo pra esquecer.",
			],
			"lose": [
				"Pronto, virou adubo. A mata agradece.",
				"As árvores nem precisaram se mexer, olha só que coisa.",
				"Ganhei? Ganhei! E acordei bem na hora de ver.",
				"A mata é paciente, menino. Ela sempre vence no fim.",
			],
			"capture_boss": ["Caiu igualzinho folha seca no outono.", "Essa aí vai pras raízes, que estão com fome.", "Foi só um sopro e lá se foi.", "O outono chegou mais cedo pra você."],
			"piece_lost": [
				"Ai! Essa doeu lá na raiz!",
				"Pera, pera, cuidado com a minha casca!",
				"Perdi uma folha, mas a árvore continua de pé.",
				"Era a minha preferida, eu acho. Já esqueci o nome dela.",
			],
			"multi_capture": ["Opa, opa! Que machadada foi essa?!", "Levou meio pomar de uma vez só, seu ladrão!", "Calma, menino, que isso aí já é desmatamento!"],
			"boss_combo": ["Hehe, uma raiz sempre puxa a outra.", "Uma, duas... perdi a conta, mas foi bonito.", "Viu só? O velho ainda tem seiva!"],
			"boss_low": ["Hm, estou ficando careca de folha.", "Inverno, é? Eu já passei por uns mil desses.", "Tudo bem, que árvore pelada continua sendo árvore."],
			"player_low": ["Ih, ficou ralinho do seu lado, hein?", "Está sobrando pouco broto aí, menino.", "Quer uma dica? Planta umas peças novas que ajuda."],
			"promote_player": ["Coroa de galho? Mas que ousadia a sua.", "Coroado, é? Olha só a pose desse menino.", "No meu tempo, coroa se ganhava com a idade."],
			"promote_boss": ["Até árvore velha dá flor de vez em quando, ué.", "Coroa de musgo, que não existe coisa melhor.", "Olha que florzinha nova no meu galho velho."],
			"card_player": ["Hm, truquezinho de forasteiro...", "Carta? Aqui na mata ninguém usa essas coisas.", "Essa eu nunca tinha visto, e olha que eu já vi muita coisa.", "Papel é árvore morta, sabia? Um pouco de respeito, menino."],
			"sudden_death": ["O sol vai se pôr bem rapidinho agora.", "Ih, apressaram tudo, e eu odeio pressa.", "Agora quem manda é o vento, segura o chapéu."],
			"idle": ["Pensa com calma, que eu vou cochilar um pouquinho... zzz...", "Hã? Ainda é a sua vez? Eu nem tinha notado.", "Leva o tempo que quiser, que eu tenho uns quinhentos anos.", "Quer um conselho? Eu tinha um, mas esqueci."],
			"law_night": ["Shh, já chegou a hora da coruja.", "Escureceu. Tenta adivinhar onde eu estou agora."],
			"law_dawn": ["Amanheceu e a coruja foi dormir.", "Já é dia? Eu estava gostando tanto do escuro."],
			"law_vines": ["Os cipós mudaram de ideia outra vez.", "Eles andam quando ninguém está olhando, sabia?"],
			"law_trees": ["Nasceu mais uma árvore pra fechar o seu caminho.", "A mata cresce e você vai ficando sem lugar."],
			"law_devour": ["Hora da boia do meu amigo!", "Nhac! Você ouviu isso?"],
		},
	},
	"deserto": {
		"name": "O FARAÓ VAIDOSO",
		"tint": Color(1.0, 0.8, 0.35),
		"voice": "voz_farao", "intro": "boss_intro_deserto", "cps": 34.0, "pause": 1.3, "pitch_spread": 0.06,
		"events": {
			"start": [
				"De joelhos diante do FARAÓ! Ou pelo menos jogue direito, já ajuda.",
				"Quatro mil anos esperando um rival à altura, e quem aparece é você.",
				"Pode olhar à vontade, o Faraó deixa.",
				"Que sorte a sua, poder ver o Faraó assim de pertinho.",
				"O mundo girou? Mentira. O Faraó é o centro, o resto é que se mexeu.",
				"Um passo de cada vez, plebeu, que a realeza nunca corre.",
			],
			"start_scorching_sun": ["O Sol é o meu espelho, e ele ADORA me ver ganhando.", "Espero que tenha passado protetor, porque hoje você vai assar."],
			"start_sandstorm": ["Tempestade? É só o meu cabelo balançando ao vento.", "Pode fechar os olhos, se quiser. Ou não, que a vista é linda."],
			"start_quicksand": ["Repare no chão, porque a areia obedece ao Faraó.", "A areia movediça já ouviu falar de você, e está com fome."],
			"start_hourglass": ["O tempo trabalha para o Faraó, sabia?", "Tic-tac, e o seu tempo acaba primeiro."],
			"start_sarcophagi": ["Acordei os meus ancestrais, e eles estão de MAU humor.", "Respeite a minha família, que eles mordem."],
			"start_cacti": ["Cactos! Bonitinhos e cheios de espinho, igualzinho ao Faraó.", "O meu jardineiro é um gênio, então nem encoste nos cactos dele."],
			"win": [
				"IMPOSSÍVEL! Alguém mande refazer o meu busto agora mesmo!",
				"Escriba, anote aí que o Faraó DEIXOU você ganhar.",
				"O meu reino de areia... está desmoronando.",
				"Escriba, apague isso! Ninguém viu nada, entendeu?",
			],
			"lose": [
				"Era de se esperar, afinal o Faraó é perfeito.",
				"Mais um para a minha coleção de múmias.",
				"Pode aplaudir. Isso, mais alto!",
				"Mandem esculpir esta vitória em ouro. Em DOIS ouros!",
			],
			"capture_boss": ["Magnífico, como tudo que o Faraó faz.", "Pelo Sol, essa foi fácil.", "Fácil como ser lindo, coisa que eu faço o dia inteiro.", "Era para você se ajoelhar, mas cair também serve."],
			"piece_lost": [
				"COMO ASSIM você encostou nas MINHAS peças?!",
				"Esse arranhão vai custar caro, e eu cobro em ouro.",
				"Atrevido! Você sabe com quem está falando?!",
				"Era só uma serva, e o Faraó tem milhares. Milhares!",
			],
			"multi_capture": ["GUARDAS! Alguém faça alguma coisa!", "Isso é um GOLPE de Estado!", "Vou mandar enterrar você numa pirâmide bem pequenininha!"],
			"boss_combo": ["Duas de uma vez, mais rápido que o nascer do Sol!", "Viu? Até as jogadas do Faraó são lindas.", "Pode aplaudir essa, que eu espero."],
			"boss_low": ["O Faraó não está perdendo, está apenas economizando.", "Menos peças, mais espaço para o meu brilho.", "Calma, que a coroa continua no lugar."],
			"player_low": ["Sobrou bem pouquinho aí, hein? Que dó. Dó nenhuma, na verdade.", "A sua corte está mais vazia que tumba saqueada.", "Quer se render com elegância? O Faraó ensina."],
			"promote_player": ["Uma coroa? A do Faraó é bem maior.", "Coroou! Que gracinha, e que coroa baratinha.", "Coroa de plebeu brilha menos, isso é ciência."],
			"promote_boss": ["Realeza reconhece realeza, ou seja, eu mesmo.", "A coroa nasceu para o Faraó, simples assim.", "Mais uma coroa, e combina com a minha."],
			"card_player": ["Que truquezinho barato!", "Carta? O meu escriba usa isso para anotar as contas.", "Hm, isso foi quase esperto.", "Cartas! Coisa de quem não tem pirâmide."],
			"sudden_death": ["A areia do relógio está acabando. A SUA, claro.", "O Faraó nunca tem pressa, mas você devia ter.", "Agora o Sol vai assistir tudo de pertinho."],
			"idle": ["O Faraó não espera ninguém, e mesmo assim está esperando. Que honra!", "Está admirando o meu perfil? Pode, mas jogue.", "Escriba, anote que o rival travou de emoção.", "Pense rápido, que a minha maquiagem está derretendo."],
			"law_sun": ["Sinta o abraço quentinho do deus Sol!", "Está calor aí, é? Aqui está ótimo."],
			"law_storm": ["Areia nos olhos! O meu perfume favorito.", "Que ventinho gostoso, não acha?"],
			"law_quicksand": ["O chão se mexeu, porque ele gosta de mim.", "Olha o chão, olha o chão..."],
			"law_hourglass": ["Tic-tac, o seu tempo está acabando.", "A areia escorre, e a sua sorte vai junto."],
			"law_cactus": ["Olha o cacto! O meu jardineiro é mesmo um gênio.", "Espinho está na moda aqui no deserto."],
			"law_sarcophagus": ["Mais um parente acordando para ver o Faraó.", "Visita! Que bom, a família adora visita."],
			"law_mummy": ["Levanta, primo, que tem gente nova por aqui!", "A família cresceu, e ela bate forte."],
		},
	},
	"mina": {
		"name": "O GARIMPEIRO CEGO",
		"tint": Color(0.68, 0.58, 1.0),
		"voice": "voz_garimpeiro", "intro": "boss_intro_mina", "cps": 30.0, "pause": 1.8, "pitch_spread": 0.07,
		"events": {
			"start": [
				"Eu ouvi você chegando lá de cima, e o eco ouviu duas vezes.",
				"Nem precisa acenar, que eu não enxergo, mas escuto tudo... tudo.",
				"Quebrou? Quem disse que quebrou? Só ganhou uma segunda face.",
				"Pisa mais leve, que a mina conta tudo pra mim.",
				"Shh, escuta só... a pedra está falando de você.",
				"Foram cento e doze passos até aqui. Eu contei cada um.",
			],
			"start_lantern": ["O meu lampião não serve pra mim, serve pra te ofuscar.", "Olha pra luz, vai, olha bem."],
			"start_ricochet": ["Os cristais devolvem tudo, até você.", "Aqui embaixo nada anda reto, tudo bate e volta."],
			"start_cave_in": ["Escuta o teto, que ele está cansado de segurar a montanha.", "Cuidado onde você para, que a pedra cai onde quer."],
			"start_rails": ["Os trilhos ainda funcionam, pelo menos eu acho que sim.", "Quem sobe na vagoneta não escolhe onde vai descer."],
			"start_nuggets": ["Tem ouro no chão! Eu sinto o brilho daqui.", "Três pepitas valem uma coroa, essa é a regra da casa."],
			"win": [
				"Hm, o eco ficou mais baixo... pode passar.",
				"Eu ouvi você ganhar, e o eco repetiu. Doeu as duas vezes.",
				"A mina é sua por hoje, mas ela não esquece de nada.",
				"Pode levar, mas a mina anota tudo na pedra, viu?",
			],
			"lose": [
				"Silêncio, finalmente. Era o que faltava.",
				"Mais um pedaço pra parede da mina.",
				"Eu nem precisei enxergar pra saber como ia terminar.",
				"Escutou isso? Foi o seu fim, ecoando lá no fundo.",
			],
			"capture_boss": ["Eu escutei o estalo, e foi do seu lado.", "Tum! Ouviu essa? Ecoou bonito... bonito.", "Uma a menos do seu lado. Eu contei.", "Crec, e lá se foi mais uma."],
			"piece_lost": [
				"Ei! Essa era das boas!",
				"Ouvi alguma coisa rachar... foi minha? Foi minha.",
				"Sorte de principiante, só pode ser.",
				"Quem fez isso? Eu ouvi, e sei muito bem que foi você.",
			],
			"multi_capture": ["Crec, crec, crec! Quantas foram, hein? Quantas?!", "Isso foi um desabamento inteiro!", "Para com isso, que o eco não dá conta de tanto barulho!"],
			"boss_combo": ["Tum, tum! Duas de uma vez, você ouviu?", "O eco gostou tanto dessa que está repetindo até agora.", "Eu contei duas, mas a mina jura que foram três."],
			"boss_low": ["Está ficando quieto demais aqui embaixo...", "Ouço cada vez menos passos do meu lado.", "A mina está me chamando lá pro fundo, mas ainda não é hora."],
			"player_low": ["Os seus passos estão ficando sozinhos, sabia?", "Só escuto uns poucos tec-tec do seu lado.", "Tem eco aí do seu lado, e eco é barulho de vazio."],
			"promote_player": ["Coroa? Estou ouvindo ela tilintar daqui.", "Coroou, e o eco ficou mais pesado.", "Tlim... isso aí é barulho de ouro roubado."],
			"promote_boss": ["Uma coroa de cristal, que brilha até no escuro.", "Mais uma pra minha coleção de tesouros.", "Ouviu esse tlim? É meu... é meu."],
			"card_player": ["Papel aqui na mina? Vai acabar molhado.", "Escutei a carta, e que barulhinho mais chato.", "Isso aí é truque de gente que enxerga.", "Shhh... papel farfalhando. Eu odeio papel farfalhando."],
			"sudden_death": ["O teto está descendo, todo de uma vez.", "Escuta só, o relógio da pedra começou a correr.", "Agora vai ser rápido, que a mina não espera."],
			"idle": ["Está tão quieto... ainda está respirando? Respira mais alto.", "Eu adoro silêncio, mas agora você precisa se mexer.", "Estou contando os seus segundos: trinta e um, trinta e dois...", "Você ainda está aí? Faz um barulhinho."],
			"law_lantern": ["Olha a luz, olha a luz!", "Que clarão! Eu nem pisquei, claro."],
			"law_crystal": ["Mais um espelho pra você se perder.", "Brotou mais um cristal, eu ouvi o tilintar."],
			"law_cave_warn": ["Escuta... o teto está falando com a gente.", "Crec, crec... você ouviu isso?"],
			"law_cave_in": ["Desceu! Eu avisei, não avisei?", "A mina sente fome de vez em quando."],
			"law_nugget_spawn": ["Pepita nova! Eu sinto daqui.", "Ouro brotou no chão. Pega antes de mim, se conseguir."],
		},
	},
	"cume": {
		"name": "O ÚLTIMO MONTANHISTA",
		"tint": Color(0.66, 0.88, 1.0),
		"voice": "voz_montanhista", "intro": "boss_intro_cume", "cps": 25.0, "pause": 2.0, "pitch_spread": 0.025,
		"events": {
			"start": [
				"Chegou até aqui? Então respira, que daqui pra cima o ar cobra caro.",
				"Faz tanto tempo que eu subo que já esqueci de onde eu vim.",
				"O topo é logo ali... sempre foi logo ali.",
				"Não olha pra baixo, que lá embaixo não sobrou mais nada.",
				"Acabou? Não pode ter acabado, eu ainda estou subindo.",
				"B-brr... senta um pouco. Não, melhor não, quem senta aqui não levanta mais.",
			],
			"start_frost": ["Quem fica parado aqui em cima vira estátua de gelo.", "Sozinha no frio, nenhuma peça aguenta três turnos."],
			"start_ice": ["Quando você pisa no gelo, é ele que escolhe pra onde você vai.", "Esse chão não segura ninguém, nem a mim."],
			"start_avalanche": ["Escuta a montanha, que ela está juntando força.", "Quando a neve desce, ela não pede licença pra ninguém."],
			"start_rope": ["Ninguém sobe sozinho, e a corda segura os meus.", "Se você puxar um, o outro vem junto. É regra de montanha."],
			"start_thin_air": ["Aqui em cima o ar é pouco, pelo menos pra você.", "Chegar perto do topo cansa, e eu sei bem como é."],
			"start_polar": ["A aurora protege quem é daqui de cima.", "Olha pro céu, que ele está do meu lado."],
			"win": [
				"Eu ainda estou subindo... não pode ter acabado assim.",
				"Então o topo era isso? Só vento?",
				"Vai, sobe você agora. Eu fico mais um pouco por aqui.",
				"Boa escalada, de verdade. Fazia tempo que ninguém chegava tão alto.",
			],
			"lose": [
				"A montanha guarda quem cai, e guarda pra sempre.",
				"Mais um que não aguentou o frio.",
				"Não tem vergonha em cair. Vergonha é nunca ter subido.",
				"O frio venceu, como sempre vence.",
			],
			"capture_boss": ["Escorregou... acontece com todo mundo aqui em cima.", "O frio leva uma de cada vez.", "Essa ficou na neve.", "Pegou o apoio errado, e a montanha não perdoa."],
			"piece_lost": [
				"Ei! Essa estava amarrada na mesma corda que eu!",
				"Perdi uma. A montanha cobra de todo mundo.",
				"Hm, foi o vento. Só pode ter sido o vento.",
				"Essa veio comigo da primeira subida. Era a última que restava.",
			],
			"multi_capture": ["Uma avalanche sua, é? Bonito, e assustador também.", "Levou a fila inteira da corda... ai.", "Calma, que isso é montanha e não corrida."],
			"boss_combo": ["A neve leva uma atrás da outra.", "Quem anda amarrado junto cai junto.", "Desceu tudo de uma vez. Eu avisei do gelo."],
			"boss_low": ["Ficando sozinho outra vez... já me acostumei.", "Sobrou pouca gente na corda, mas ela ainda segura.", "Tudo bem, no fim eu sempre subo sozinho mesmo."],
			"player_low": ["Sua corda está ficando curta. Cuidado no próximo passo.", "Pouca gente, pouco calor, e o frio percebe isso.", "Respira fundo, que ainda dá pra terminar com dignidade."],
			"promote_player": ["Coroa no frio pesa o dobro, sabia?", "Coroou? Aqui em cima ninguém repara nessas coisas.", "Bonita... só não deixa congelar."],
			"promote_boss": ["Uma coroa de gelo, dessas que nunca derretem.", "Chegou lá embaixo e voltou coroada. Bonito.", "Mais uma no topo. Finalmente alguém chegou."],
			"card_player": ["Papel no vento? Segura firme, senão voa.", "Isso aí é truque de quem mora lá embaixo.", "Carta molhada de neve não vale nada.", "Isso esquenta? Não? Então não serve pra nada aqui."],
			"sudden_death": ["O tempo virou, e agora é descer ou ficar.", "Tem tempestade chegando, não dá mais pra pensar muito.", "O ar está acabando pra nós dois."],
			"idle": ["Tudo bem, eu espero. Esperar é o que eu mais faço.", "B-brr... pensa logo, que o frio não espera ninguém.", "Olhando o caminho? Faz bem, só não demora demais.", "Já esperei séculos aqui em cima, mais um pouco não faz mal."],
			"law_freeze": ["Ficou parada demais, e agora virou gelo.", "Congelou. Eu avisei pra não ficar parada."],
			"law_thaw": ["Esquentou? Aproveita, porque dura pouco.", "Juntinho todo mundo esquenta. Sorte sua."],
			"law_avalanche_warn": ["Ouviu esse estalo? É a encosta cedendo.", "A neve está escorregando lá em cima..."],
			"law_avalanche": ["Lá vem ela!", "Desceu tudo! Segura firme aí!"],
			"law_rope_break": ["A corda arrebentou! Quem foi que esticou demais?", "Corda velha... uma hora ia acontecer."],
			"law_rope_tie": ["Amarrei outra vez, pode vir.", "Corda nova. Quero ver você puxar essa.", "Quem cai puxa o outro, e quem segura puxa de volta."],
			"law_winded": ["Ficou sem fôlego? Respira devagar.", "O ar daqui de cima é todo meu."],
			"law_polar": ["Olha a aurora!", "O céu acendeu outra vez."],
		},
	},
	"caldeira": {
		"name": "A FERREIRA DA CALDEIRA",
		"tint": Color(1.0, 0.62, 0.32),
		"voice": "voz_ferreira", "intro": "boss_intro_caldeira", "cps": 42.0, "pause": 0.9, "pitch_spread": 0.04,
		"events": {
			"start": [
				"Entra, entra, mas cuidado com o chão que ele ainda está quente.",
				"Toda coroa que existe passou por esta bigorna, sem exceção.",
				"Você chegou na hora certa, a fornada está quase no ponto.",
				"Nem pensa em sentar. Aqui ninguém senta, aqui se trabalha.",
				"Quebrou? Nada quebrou. Só estava esperando a próxima fornada.",
				"O meu aprendiz falou de você e ficou tremendo. Ele treme por tudo.",
			],
			"win": [
				"Nada quebrou, só estava esperando a próxima fornada.",
				"Hm, essa saiu torta. Volta pro fogo que sai melhor.",
				"Pode levar a vitória, mas não esquece que fui eu que fiz as peças.",
				"Está bom, o acabamento ficou decente. Decente, não fica se achando.",
			],
			"lose": [
				"Peça mole não aguenta o calor da forja.",
				"Volta pro molde, quem sabe sai coisa melhor.",
				"Derreteu, como acontece com quem não foi bem temperado.",
				"Próxima! E alguém varre esse chão, por favor.",
			],
			"capture_boss": ["Essa vai direto pro caldeirão.", "Vai virar metal de novo.", "Martelada certa, e uma peça a menos.", "Sobrou metal nessa, então eu cortei fora."],
			"piece_lost": [
				"Ai! Essa estava quase pronta!",
				"Arranhou o meu acabamento!",
				"Tudo bem, tenho molde pra mais umas mil.",
				"O metal dessa estava fraco, eu sabia. Culpa do aprendiz.",
			],
			"multi_capture": ["Ei! Quem deixou você mexer na minha bancada?!", "Isso foi trabalho de marreta. Malfeito, mas foi de marreta.", "Três horas de forja jogadas no lixo! Três horas!"],
			"boss_combo": ["Uma martelada e duas peças. Isso sim é ofício.", "Viu a técnica? Anota, que eu não vou repetir.", "Batida limpa, não sobrou nem faísca."],
			"boss_low": ["Pouca peça e muita brasa, ainda dá tempo.", "Calma, eu só estou esquentando o forno.", "Menos peça, menos trabalho pra refazer. Está ótimo."],
			"player_low": ["Sobrou pouco metal aí. Quer que eu derreta o resto?", "A sua fornada está bem fraquinha, aprendiz.", "Com isso aí você não faz nem um prego."],
			"promote_player": ["Coroa feita sem forja? Quem fez essa porcaria?", "Coroou sozinho? Deixa eu ver esse acabamento.", "Hm, ficou torta no aro. Eu faria bem melhor."],
			"promote_boss": ["Essa saiu do meu martelo, olha só o brilho.", "Coroa novinha, direto da bigorna.", "Têmpera perfeita. De nada."],
			"card_player": ["Papel perto do fogo? Que corajoso.", "Truque bonito, pena que queima rapidinho.", "Isso aí não aguenta a temperatura daqui.", "Em vez de carta, aprende a segurar um martelo."],
			"sudden_death": ["Forno no máximo! Agora vai ou racha!", "Sem tempo pra polimento, bate e pronto.", "O metal esfria rápido, então mexe essas peças!"],
			"idle": ["Vai ficar olhando pro metal até ele esfriar?", "Anda, anda, que a forja não espera gente indecisa.", "O meu aprendiz também pensa assim, por isso ainda é aprendiz.", "Ou bate o martelo ou larga ele. Decide logo."],
			# Leis da Ferreira
			"start_anvil": ["Está vendo as bigornas? Quem aguentar em cima delas sai coroado.", "As minhas bigornas estão quentes. Sobe lá, se tiver coragem."],
			"start_foundry": ["Pode quebrar à vontade, que eu derreto e faço de novo.", "Tenho molde pra mais umas mil peças."],
			"start_crown_price": ["Quer coroa? Eu faço, mas o metal tem que sair de algum lugar.", "Toda coroa tem um preço, e eu cobro em peça."],
			"start_lava_flow": ["Cuidado por onde anda, que a lava desce quando quer.", "O vulcão está de bom humor hoje. Olha como escorre bonito."],
			"start_hammer": ["Toda peça passou pela minha bigorna, e eu posso pegar de volta.", "Escolhe uma peça pra mim, ou eu mesma escolho."],
			"start_boiling_cauldron": ["Cada peça que cai esquenta mais o meu caldeirão.", "Briga bastante, que o caldeirão adora."],
			"law_crown_price": ["Obrigada pelo metal.", "Uma coroa por uma peça. Negócio justo.", "Derreteu bonito, e a coroa está paga."],
			"law_anvil_crown": ["Martelada certa!", "Saiu da bigorna brilhando."],
			"law_foundry_pour": ["Fornada nova saindo!", "Derreteu ali e nasceu aqui.", "Viu só? Tenho molde pra mais umas mil."],
			"law_lava_warn": ["Ouviu o vulcão? Sai da frente.", "Lá vem a lava escorrendo."],
			"law_hammer_warn": ["Bonita essa coroa. Deixa eu ver de perto.", "Essa coroa é minha, vem cá."],
			"law_hammer_mark": ["Essa aí vai voltar pra bigorna.", "Pode correr, que o martelo vai atrás.", "Estou de olho em você, aprendiz."],
			"law_hammer": ["De volta pra forja!", "Martelada!"],
			"law_cauldron_warn": ["O caldeirão está borbulhando...", "Vai transbordar! Corre!"],
			"law_cauldron": ["Espirrou pra todo lado!", "Ops, fervura demais."],
		},
	},
	"costa": {
		"name": "O VELHO FAROLEIRO",
		"tint": Color(0.55, 0.85, 0.82),
		"voice": "voz_faroleiro", "intro": "boss_intro_costa", "cps": 28.0, "pause": 1.6, "pitch_spread": 0.03,
		"events": {
			"start": [
				"Terra à vista! Ah, não, é só você chegando, meu jovem.",
				"Bem-vindo a bordo! Quer dizer, à praia. Dá no mesmo.",
				"Teve um inverno, lá pelos anos de... bom, foi um inverno frio.",
				"Não quebrou nada, meu jovem. O mar só recuou, e daqui a pouco ele volta.",
				"O farol nunca apaga. Eu é que às vezes esqueço de olhar pra ele.",
				"Senta aí, que a maré conta o resto da história.",
			],
			"start_spring_tide": ["A maré hoje está brava, meu jovem.", "Hoje o mar vem buscar tudo o que é dele."],
			"start_debris": ["O mar devolve tudo o que leva, até o que não presta.", "Cuidado com o que está boiando, que já foi barco de alguém."],
			"start_anchor": ["Guardei uma âncora velha especialmente pra você.", "Peça que anda sozinha vai pro fundo. Fica junto das outras."],
			"start_crabs": ["Cuidado onde pisa, que os caranguejos não pedem licença.", "Esses caranguejos são a minha tripulação. A única que me sobrou."],
			"start_storm": ["O tempo vai virar hoje. O meu joelho nunca mente.", "Ouviu esse trovão? É o céu limpando a garganta."],
			"start_fog_beam": ["Neblina das grossas hoje. Fica perto da luz do farol.", "Fora do facho do farol, quem decide é o mar.", "Tem vulto andando na neblina. Quando a luz chegar, confere onde eles estão."],
			"win": [
				"Huum... vou acender o farol. Alguém tem que mostrar o caminho.",
				"Navegou bem, meu jovem. Melhor do que eu naquele inverno de...",
				"O mar só recuou. Daqui a pouco ele volta, ele sempre volta.",
				"Leva o vento com você, que eu fico aqui com a maré.",
			],
			"lose": [
				"Homem ao mar! Ah, não, era só você mesmo.",
				"A maré levou, como sempre leva.",
				"Afundou bonito, meu jovem. Já vi naufrágio pior. Eu acho.",
				"O mar não guarda rancor, mas também não devolve nada.",
			],
			"capture_boss": ["Essa foi direto pro fundo.", "Foi pro fundo, igual o meu barco... ou era outro barco?", "Mais uma pra minha coleção de naufrágios.", "Pescou? Não, fui eu que pesquei."],
			"piece_lost": ["Homem ao mar! Quer dizer... peça ao mar!", "Ei! Essa era da minha tripulação!", "Huum, foi a maré que levou, não fui eu que deixei.", "Perdi uma, e era a que me ajudava no leme."],
			"multi_capture": ["Uma onda inteira de uma vez! Credo, meu jovem.", "Varreu o barco de ponta a ponta!", "Calma, calma, que isso é praia e não tempestade!"],
			"boss_combo": ["A onda leva uma atrás da outra.", "Uma atrás da outra, igual gaivota em fila.", "O mar nunca leva uma só."],
			"boss_low": ["Pouca tripulação... mas eu já naveguei com menos.", "Sozinho no farol outra vez. Tudo bem.", "O barco está vazio, mas ainda flutua."],
			"player_low": ["O seu barco está fazendo água, meu jovem.", "Pouca gente a bordo. Cuidado com a próxima onda.", "Queria te jogar uma boia, mas não tenho nenhuma."],
			"promote_player": ["Promovido a capitão! Parabéns, meu jovem.", "Uma coroa molhada continua sendo coroa.", "Olha só, subiu de posto."],
			"promote_boss": ["Mais um capitão no meu barco!", "Coroa de concha. Bonita, não é?", "Chegou na outra margem e voltou coroada."],
			"card_player": ["Mensagem na garrafa? Deixa eu ler também.", "Cuidado pra isso aí não molhar.", "Carta de navegação? Está de cabeça pra baixo.", "Isso é truque de quem nunca saiu do porto."],
			"sudden_death": ["Tempestade no horizonte! Segura o leme!", "A maré virou, agora tudo acontece rápido.", "Todo mundo a postos! Não tem mais tempo!"],
			"idle": ["Pensando, meu jovem? A maré não espera ninguém.", "Huum... eu cochilaria, mas tenho que cuidar do farol.", "Teve um inverno, lá pelos anos de... ah, é a sua vez.", "Olhando o horizonte também? É bonito, não é?"],
			"law_tide_warn": ["Lá vem a maré!", "Espuma na areia. Você sabe o que isso quer dizer."],
			"law_tide": ["Molhou os pés, meu jovem?", "O mar veio buscar o que é dele."],
			"law_current": ["A correnteza puxou!", "Pro meio, pro meio, que o mar é quem manda!"],
			"law_debris": ["Lá vem mais um naufrágio.", "A maré trouxe uns pedaços de barco."],
			"law_anchor": ["Âncora ao mar!", "Essa aí não sai do lugar tão cedo."],
			"law_anchor_free": ["Soltou? Alguém ajudou, foi?", "Içaram a âncora. Bem pensado."],
			"law_crab_pinch": ["Beliscou! Hehe.", "Os caranguejos gostaram de você."],
			"law_storm_cloud": ["Vai cair, vai cair... bem ali! Eu sinto no joelho.", "O céu está apontando pra você. Sai daí!"],
			"law_storm_strike": ["Huum! Esse caiu caprichado.", "Dizem que raio não cai duas vezes. Aqui cai quantas quiser."],
			"law_beam_pull": ["Ei! Quem mexeu no meu farol?", "Está puxando a luz pra você, é? Espertinho."],
		},
	},
	"arquivo": {
		"name": "O CRONISTA",
		"tint": Color(0.95, 0.85, 0.6),
		"voice": "voz_cronista", "intro": "boss_intro_arquivo", "cps": 40.0, "pause": 1.1, "pitch_spread": 0.03,
		"events": {
			"start": [
				"Ah, é você. Pelo menos chegou na página certa.",
				"Silêncio, estou anotando a sua chegada... pronto: atrasada.",
				"Lei eu não escrevo mais, porque ele proibiu. Mas capítulo ninguém proibiu.",
				"Tudo o que vai acontecer aqui já está escrito, inclusive isto.",
				"Não quebrou, apenas está no capítulo seguinte. Ainda não chegamos lá.",
				"Cuidado com as estantes, que elas andam. Eu não.",
				"Três, dois, um... pode começar, e com pontualidade, por favor.",
			],
			"start_errata": ["As suas Leis têm erros, e eu vou corrigir.", "O que você trouxe nem sempre vale. Eu decido quando."],
			"start_page_turn": ["Vamos virar umas páginas, que tal?", "Este capítulo está fora de ordem, mas eu arrumo."],
			"start_rewind_page": ["Releitura obrigatória para todos.", "O que você capturar, eu apago da história."],
			"start_clock_hands": ["Tic, tac... não fique no caminho dos ponteiros.", "Os ponteiros não param para ninguém."],
			"start_time_drain": ["O tempo é todo meu, criança. Eu só empresto um pouco.", "Se ficar enrolando, cada segundo seu escorre para o meu lado."],
			"start_library_silence": ["Isto é uma biblioteca, então silêncio. Regras são regras.", "Aqui se vem para ler, e não para jogar. Muito, pelo menos."],
			"win": [
				"Hmm. Vou ter que reescrever o final.",
				"Isso não estava no rascunho, mas vou anotar mesmo assim.",
				"Nota de rodapé: você venceu. Em letra bem pequena.",
				"O resto está no capítulo seguinte. Pode ir ler.",
			],
			"lose": [
				"Exatamente como estava escrito.",
				"Fim do capítulo. Pode fechar o livro.",
				"Eu avisei lá na página três.",
				"Arquivado, junto com todos os outros.",
			],
			"capture_boss": ["Anotado, exatamente como estava escrito.", "Mais uma página riscada.", "Isso já estava no índice.", "Correção feita."],
			"piece_lost": ["Isso não estava no rascunho! Preciso corrigir.", "Uma página a menos? Inaceitável.", "Quem rasgou isso?", "Hmpf, um erro de digitação."],
			"multi_capture": ["Um capítulo inteiro de uma vez?! E fora de ordem!", "Pulou páginas! Que falta de método.", "Isso é rasura, não é jogada."],
			"boss_combo": ["Em ordem alfabética, como deve ser.", "Um, dois, três, tudo bem numerado.", "Capítulo encerrado."],
			"boss_low": ["Restam poucas páginas, mas todas importantes.", "O volume está fino, mas continua sendo um livro.", "Edição limitada, e por isso rara."],
			"player_low": ["O seu livro está terminando, percebe?", "Faltam poucas linhas para a sua história.", "Últimas páginas. Aproveite enquanto pode."],
			"promote_player": ["Promovida? Isso não estava no sumário.", "Hm, uma coroa sem revisão.", "Vou ter que atualizar o índice por sua causa."],
			"promote_boss": ["Coroada no prazo, exatamente como previsto.", "Nota de rodapé: agora é Dama.", "Capítulo novo, título novo."],
			"card_player": ["Isso é citação sem fonte.", "Um truque? Vou anotar.", "Papel solto não vale nada aqui dentro.", "Releia as regras. Fui eu que escrevi."],
			"sudden_death": ["Prazo final, e sem extensões!", "O relógio está correndo para os dois.", "Última página. Escreva rápido."],
			"idle": ["Tic, tac... o capítulo não vai se escrever sozinho.", "Estou contando: quarenta e um, quarenta e dois...", "Vou anotar a sua demora, e em vermelho.", "Ainda pensando? Eu já sei o que você vai fazer."],
			"law_errata": ["Essa Lei está riscada até a próxima revisão.", "Corrigido. Volta a valer depois da revisão."],
			"law_page_warn": ["Marcando as páginas...", "Essas duas vão trocar de lugar."],
			"law_page_turn": ["Página virada!", "Pronto, agora está na ordem certa."],
			"law_sand_full": ["O tempo escorreu, e é a minha vez outra vez.", "A areia chegou ao fundo. O turno é meu."],
			"law_sand_reset": ["Virou a minha ampulheta? Que atrevimento.", "Hm, você capturou, então o tempo recomeça."],
			"law_silence": ["Shhh!", "Silêncio, e as cartas guardadas, por favor."],
			"law_rewind_page": ["Voltei uma página. Pode reler.", "Isso não aconteceu. Já apaguei."],
			"law_clock_hit": ["O ponteiro passou por cima. Uma vez a menos.", "Tic... perdeu a hora."],
			"law_gear": ["As engrenagens giraram.", "O mecanismo nunca para."],
		},
	},
	# O IRMÃO (Lado de Baixo): o "vilão" do tutorial. Barulhento, exagerado, CAPS e
	# MUAHAHA, sem noção. Acha que manda no plano e não manda em nada. Não tem Lei
	# própria: copia a de cada chefe que o jogador derrotou (IrmaoRotation) e comenta.
	"irmao": {
		"name": "O IRMÃO",
		"tint": Color(1.0, 0.32, 0.26),
		"voice": "voz_irmao", "intro": "irmao_impacto", "cps": 40.0, "pause": 0.7, "pitch_spread": 0.09,
		"events": {
			"start": [
				"Finalmente alguém chegou até aqui! Eu ensaiei a risada e tudo. MUAHAHAHA!",
				"Séculos de cara no chão, e olha eu aqui de pé, e MALVADO!",
				"Ele ia odiar ver o estrago que eu faço sozinho. Ou ia gostar, lá no fundo.",
				"Sabe quem eu sou? O lado MALVADO! E hoje eu trouxe as Leis de todo mundo!",
				"Eu juntei tudo o que você enfrentou até aqui. Revisão final, vai cair na prova!",
			],
			"copy_floresta": ["Essa aqui é do velho da mata. Eu uso melhor, porque não cochilo.", "Peguei emprestada do Musgo, e ele nem vai lembrar."],
			"copy_deserto": ["A Lei do Faraó! Agora quem é o centro do mundo sou EU. MUAHAHA!", "Essa Lei de areia brilha muito mais na minha mão."],
			"copy_mina": ["Peguei a Lei do Garimpeiro e ele nem viu. HAHA, entendeu? Não viu!", "Lá vem coisa da mina! Eco, eco, eco!"],
			"copy_cume": ["A Lei do Montanhista. Brrr, que frio mais maligno!", "Uma Lei gelada, pra combinar com o meu coração."],
			"copy_caldeira": ["A Lei da Ferreira! Ela ia brigar comigo, mas ela não está aqui!", "Fornada nova saindo QUENTINHA!"],
			"copy_costa": ["A Lei do Faroleiro. Velho bom, e a Lei é melhor ainda.", "Agora a maré vem comigo. SPLASH MALIGNO!"],
			"copy_arquivo": ["A Lei do Cronista! Ele escreveu que eu ia perder, então eu RASGUEI.", "Lei de papel! Corta mais do que parece."],
			"law_any": ["Gostou? Fui eu que... bom, que peguei emprestado.", "MUAHAHA! Funcionou! Funcionou mesmo!", "Isso foi de propósito. Quase tudo que eu faço é."],
			"win": [
				"Ué... eu achei que a gente estava ganhando.",
				"Ele disse que ia dar certo. Mentiu, ou eu que não entendi a parte do... deixa pra lá.",
				"NÃO VALE! Eu estava copiando a Lei errada!",
				"Tá, tá bom, você venceu. Mas a minha risada foi boa, admite.",
			],
			"lose": [
				"Daquela vez a gente quase teve tudo na mão. Esse quase me custou séculos!",
				"MUAHAHAHA! Lado de baixo, um. Você, zero!",
				"Viu? Eu sou o vilão MESMO, pode anotar aí.",
				"E nem adianta chamar o Guia, porque agora quem está por cima sou EU!",
			],
			"capture_boss": ["NHAC! Essa é minha!", "Mais uma pra minha coleção!", "Pulei por cima, igualzinho daquela vez!", "MUAHAHA! Eu conheço cada casa daqui, passei séculos de cara nelas!"],
			"piece_lost": ["EI! Essa peça é minha!", "Ai. Eu nem gostava tanto dessa.", "Quem inventou essa tal de captura obrigatória?! Sempre foi assim? Que universo chato.", "Tá, essa doeu."],
			"multi_capture": ["DUAS?! Isso é contra as regras! Que regras? AS MINHAS!", "Pera, pera, PERA!", "Você está roubando! Eu sei porque é o que eu faria!"],
			"boss_combo": ["COMBO DO MAL!", "Uma, duas... MUAHAHAHA!", "Aprendi essa vendo você jogar!"],
			"boss_low": ["Estou ficando sem peças, mas com MUITA atitude.", "Isso faz parte do plano. Que plano? O meu, oras.", "Ele também sumia nessas horas, sabia?"],
			"player_low": ["Ih, está sobrando pouquinho aí, hein!", "Quer desistir? Eu deixo, às vezes eu sou bonzinho.", "MUAHAHA! Estou quase lá!"],
			"promote_player": ["Coroou?! Igual ao Guia, e olha no que deu.", "Cuidado com essa coroa, que ela vira as coisas de ponta-cabeça.", "Que coroa bonita. Me dá?"],
			"promote_boss": ["COROA DO LADO DE BAIXO!", "Agora eu sou importante. Ainda mais importante!", "Olha eu de Dama! Combinou comigo!"],
			"card_player": ["Carta?! Isso é truque de quem não sabe dar risada!", "Eu também tenho cartas! Muitas! Bom, algumas.", "Ui, essa eu não conhecia."],
			"sudden_death": ["MORTE SÚBITA! Eu adoro esse nome!", "Agora é sério. Mais ou menos sério.", "Corre, corre, CORRE!"],
			"idle": ["Pensando? Eu nunca penso, e funciona!", "Estou ficando com tédio de ser malvado sozinho.", "Cadê ele? Estava aqui agorinha! Ele sempre some assim.", "Vai jogar ou vai ficar rezando?"],
		},
	},
}

static func _boss(biome: String) -> Dictionary:
	return DATA.get(biome, DATA["floresta"])

static func boss_name(biome: String) -> String:
	return str(_boss(biome).get("name", "CHEFE"))

static func boss_tint(biome: String) -> Color:
	return _boss(biome).get("tint", Color.WHITE)

static func voice(biome: String) -> String:
	return str(_boss(biome).get("voice", "voz_musgo"))

static func intro_sound(biome: String) -> String:
	return str(_boss(biome).get("intro", "boss_intro_floresta"))

static func type_cps(biome: String) -> float:
	return float(_boss(biome).get("cps", 34.0))

static func pause_mul(biome: String) -> float:
	return float(_boss(biome).get("pause", 1.0))

static func pitch_spread(biome: String) -> float:
	return float(_boss(biome).get("pitch_spread", 0.04))

# Sorteia uma fala do evento. `last` evita repetir a mesma fala em sequência.
# Devolve "" se não houver. (No começo do duelo o balão fala primeiro uma fala de
# personalidade ("start") e depois a da lei ("start_<id>") — ver BossBanterView.)
static func pick(biome: String, event: String, _law_id: String = "", last: String = "") -> String:
	var events: Dictionary = _boss(biome)["events"]
	var pool: Array = events.get(event, [])
	if pool.is_empty() and event.begins_with("law_"):
		pool = events.get("law_any", [])   # o Irmão comenta qualquer Lei copiada
	if pool.is_empty():
		return ""
	var options: Array = pool.filter(func(s): return s != last)
	if options.is_empty():
		options = pool
	return str(options[randi() % options.size()])

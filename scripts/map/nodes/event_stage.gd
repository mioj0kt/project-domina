class_name EventStage
extends Control

# PALCO DE CUTSCENE dos eventos ("?" do mapa). No lugar da arte parada + roleta, o evento
# vira uma cena jogada no TABULEIRO DAS BATALHAS, estendido para fora da tela (o mundo é
# grande): cenário do bioma, a peça do jogador entrando aos saltos em diagonal, personagens
# e objetos com sprite próprio, falas numa caixa de diálogo e as escolhas dentro dela.
# O desfecho é encenado (suspense, moedas, susto, emboscada) em vez de sorteado numa roleta.
#
# Quem manda é o EventView: ele sorteia o evento, resolve os efeitos (_resolve) e chama
# aqui play_intro / show_choices / play_choice / play_result / narrate.
# A peça do jogador nunca fala (o Ascendente não fala): só os outros e o narrador.

signal advanced()
signal choice_made(choice_id: String)

# Botão PULAR CENA: evento já visto em outra run pula falas e animações até a escolha.
var can_skip_intro: bool = false
var _intro_running: bool = false
var skip_btn: Button

const CELL: float = 96.0
const ROWS: int = 26                         # sobra bastante para baixo: o chão nunca acaba antes da tela
const COLS: int = 30
const ORIGIN_TILE := Vector2(15.5, 10.5)     # casa (0,0) do palco dentro do tabuleirão
const PXS: float = 3.0                        # escala dos sprites (pixel art nativo -> tela)
const ART: String = "res://assets/sprites/events/cena/"
const FOREST: String = "res://assets/sprites/biomas/floresta/tabuleiro/"
const LIB: String = "res://assets/sprites/events/biblioteca/"
# Biblioteca: a fachada fica na casa (1,-2); a porta está em (50,60) dentro do sprite.
const LIB_CELL := Vector2i(1, -2)
const LIB_DOOR_OFF := Vector2(50, 60)
# Interior da biblioteca (coordenadas do mundo, com o foco mais baixo na tela).
const ROOM_FOCUS := Vector2(1190, 500)
const ROOM_L: float = -680.0          # borda de dentro da parede esquerda
const ROOM_R: float = 680.0            # borda de dentro da parede direita
const ROOM_WALL_Y: float = -274.0      # pé da parede do fundo (estantes)
const ROOM_WINDOW_SLOT: int = 4        # qual módulo da parede do fundo é a janela
const BLD_DIR: String = "res://assets/sprites/events/construcoes/"

# Eventos em que a peça ENTRA numa construção (fachada -> porta abre -> salão por dentro).
# Cada um tem a sua pasta/prefixo com: fachada, porta_1..3, luz_porta, caminho_1..3,
# clara_* / escura_* (chão), parede_face_1..3, janela, parede_topo_1..2, parede_quina_esq/dir,
# parede_lateral_1..2(_esq), luz_janela e os móveis.
const BUILDINGS: Dictionary = {
	"library": {"dir": LIB, "pre": "bib_", "cell": Vector2i(1, -2), "door_off": Vector2(50, 60), "door_y": 26.0, "half": 65.0,
		"light_off": Vector2(-5, 20), "tint": Color(0.25, 0.3, 0.55), "flash": Color(0.55, 0.65, 0.95),
		"room": Color(0.05, 0.06, 0.13, 0.26), "dark": Color(0.02, 0.02, 0.04), "window": 4,
		"target": ["atril_tomo", Vector2i(1, -1)],
		"props": [["candelabro", Vector2(0.15, -1.25), false], ["candelabro", Vector2(1.85, -1.25), true], ["coluna", Vector2(-2.4, -1.6), false],
			["coluna", Vector2(4.4, -1.6), false], ["estante_solta", Vector2(-5.6, -1.2), false], ["estante_caida", Vector2(3.6, 2.2), false],
			["mesa", Vector2(-4.9, 2.2), false], ["pilha_livros_1", Vector2(-1.6, -2.0), false], ["pilha_livros_2", Vector2(3.0, 0.4), false],
			["pilha_livros_3", Vector2(-6.2, 4.0), false], ["pilha_livros_1", Vector2(5.6, 3.6), true]],
		"special": {Vector2i(0, -1): "escura_05_tapete", Vector2i(1, -1): "escura_05b_tapete", Vector2i(2, -1): "escura_05c_tapete", Vector2i(1, 1): "clara_07_rosacea"},
		"pool_l": ["00_lisa", "00_lisa", "00_lisa", "00_lisa", "01_veios", "01_veios", "01_veios", "02_rachada", "03_poeira", "03_poeira", "04_pagina", "05_cera", "06_musgo"],
		"pool_d": ["00_tacos", "00_tacos", "00_tacos", "00_tacos", "01_gasta", "01_gasta", "01_gasta", "02_prego", "02_prego", "03_poeira", "03_poeira", "00_tacos", "01_gasta", "00_tacos", "01_gasta", "00_tacos", "02_prego", "04_tinta"]},
	"lighthouse_inside": {"dir": BLD_DIR, "pre": "farol_", "cell": Vector2i(1, -2), "door_off": Vector2(43, 78), "door_y": 10.0, "half": 70.0,
		"light_off": Vector2(-5, 20), "tint": Color(0.55, 0.45, 0.3), "flash": Color(1.0, 0.85, 0.55),
		"room": Color(0.08, 0.07, 0.04, 0.2), "dark": Color(0.03, 0.03, 0.05), "window": 4,
		"target": ["mesa_diario", Vector2i(1, -1)],
		"props": [["coluna", Vector2(-0.6, -1.5), false], ["coluna", Vector2(2.6, -1.5), true], ["lampiao_pe", Vector2(0.1, -1.15), false], ["lampiao_pe", Vector2(1.9, -1.15), true],
			["lente_farol", Vector2(-3.0, -1.4), false], ["escada_caracol", Vector2(4.6, -1.6), false], ["fogao", Vector2(-5.4, -1.2), false],
			["barris", Vector2(6.2, 0.4), false], ["caixas", Vector2(-5.9, 0.6), false], ["corda_rolo", Vector2(-6.3, 2.0), false],
			["rede_dormir", Vector2(-4.4, 3.2), false], ["mesa_mapa", Vector2(4.4, 3.0), false], ["boia_parede", Vector2(6.3, 2.2), false]],
		"out": [["cerca_corda", Vector2(-3.2, -0.4), false], ["cerca_corda", Vector2(5.2, -0.4), true], ["poste_lanterna", Vector2(-1.9, 0.5), false],
			["barco_pequeno", Vector2(5.0, 1.3), false], ["rede_secando", Vector2(-4.4, 1.2), false]],
		"special": {Vector2i(0, -1): "escura_tapete", Vector2i(1, -1): "escura_tapete", Vector2i(2, -1): "escura_tapete", Vector2i(1, 0): "clara_passadeira", Vector2i(1, 1): "escura_passadeira", Vector2i(1, 2): "clara_passadeira", Vector2i(1, 3): "escura_passadeira", Vector2i(1, 4): "clara_passadeira", Vector2i(1, 5): "escura_passadeira", Vector2i(1, 6): "clara_passadeira"},
		"pool_l": ["00", "00", "00", "00", "01", "01", "02", "03"], "pool_d": ["00", "00", "00", "01", "01", "02", "03"]},
	"clock_tower": {"dir": BLD_DIR, "pre": "torre_", "cell": Vector2i(1, -2), "door_off": Vector2(55, 78), "door_y": 10.0, "half": 70.0,
		"light_off": Vector2(-5, 20), "tint": Color(0.5, 0.42, 0.25), "flash": Color(1.0, 0.85, 0.45),
		"room": Color(0.06, 0.05, 0.03, 0.22), "dark": Color(0.03, 0.02, 0.02), "window": 4,
		"target": ["relojoeiro", Vector2i(1, -1), true],
		"props": [["coluna_ferro", Vector2(-0.6, -1.5), false], ["coluna_ferro", Vector2(2.6, -1.5), false], ["lampiao_pe", Vector2(0.1, -1.15), false], ["lampiao_pe", Vector2(1.9, -1.15), true],
			["bancada_relojoeiro", Vector2(1.0, -1.5), false], ["maquina_central", Vector2(-3.4, -1.4), false], ["armario_relogios", Vector2(4.6, -1.5), false],
			["pendulo_grande", Vector2(6.0, -1.3), false], ["correntes", Vector2(-5.7, -1.4), false], ["eixo", Vector2(-6.2, 1.0), false],
			["engrenagens_pilha", Vector2(-5.0, 2.8), false], ["engrenagens_pilha", Vector2(5.6, 3.2), true], ["caixa_ferramentas", Vector2(4.2, 2.4), false]],
		"out": [["grade_ferro", Vector2(-3.2, -0.4), false], ["grade_ferro", Vector2(5.2, -0.4), true], ["poste_relogio", Vector2(-1.9, 0.5), false],
			["poste_relogio", Vector2(3.9, 0.5), true], ["banco", Vector2(5.2, 1.3), false]],
		"special": {Vector2i(0, -1): "escura_tapete", Vector2i(1, -1): "escura_tapete", Vector2i(2, -1): "escura_tapete", Vector2i(1, 0): "clara_passadeira", Vector2i(1, 1): "escura_passadeira", Vector2i(1, 2): "clara_passadeira", Vector2i(1, 3): "escura_passadeira", Vector2i(1, 4): "clara_passadeira", Vector2i(1, 5): "escura_passadeira", Vector2i(1, 6): "clara_passadeira"},
		"pool_l": ["00", "00", "00", "01", "01", "02", "03"], "pool_d": ["00", "00", "00", "01", "01", "02", "03"]},
	# Tempestade de Areia: a tempestade chega, a peça corre para dentro das ruínas
	# e lá dentro os entalhes da parede contam as visões dele.
	"sandstorm": {"dir": BLD_DIR, "pre": "ruina_", "cell": Vector2i(1, -2), "door_off": Vector2(55, 60), "door_y": 14.0, "half": 70.0,
		"light_off": Vector2(-5, 30), "tint": Color(0.6, 0.42, 0.22), "flash": Color(1.0, 0.72, 0.4),
		"room": Color(0.14, 0.07, 0.02, 0.24), "dark": Color(0.06, 0.035, 0.02), "window": 4,
		"target": ["estela", Vector2i(1, -1)],
		"murals": {1: "mural_1", 2: "mural_2", 3: "mural_3", 5: "mural_4", 6: "mural_5"},
		"props": [["coluna", Vector2(-0.55, -1.5), false], ["coluna", Vector2(2.55, -1.5), true], ["braseiro", Vector2(0.1, -1.15), false], ["braseiro", Vector2(1.9, -1.15), true],
			["coluna_quebrada", Vector2(-5.7, -1.3), false], ["vaso", Vector2(5.9, -1.2), false], ["escombros", Vector2(-5.2, 2.6), false],
			["monte_areia", Vector2(4.6, 3.2), false], ["vaso", Vector2(-6.2, 0.9), true], ["coluna_quebrada", Vector2(6.1, 1.6), true], ["monte_areia", Vector2(-3.4, 4.4), true], ["monte_areia", Vector2(0.1, -0.55), false], ["monte_areia", Vector2(2.0, -0.6), true]],
		"out": [["coluna_caida", Vector2(-3.6, -0.3), false], ["obelisco", Vector2(-1.9, 0.4), false], ["disco_pedra", Vector2(4.8, 0.9), false],
			["duna", Vector2(5.2, -0.5), false], ["duna", Vector2(-4.8, 1.2), true]],
		"special": {Vector2i(1, 0): "clara_passadeira", Vector2i(1, 1): "escura_passadeira", Vector2i(1, 2): "clara_passadeira", Vector2i(1, 3): "escura_passadeira", Vector2i(1, 4): "clara_passadeira", Vector2i(1, 5): "escura_passadeira", Vector2i(1, 6): "clara_passadeira"},
		"pool_l": ["00", "00", "00", "01", "02", "03"], "pool_d": ["00", "00", "01", "01", "02", "03"]},
	"chronicler_study": {"dir": BLD_DIR, "pre": "gab_", "cell": Vector2i(1, -2), "door_off": Vector2(55, 62), "door_y": 8.0, "half": 70.0,
		"light_off": Vector2(-5, 20), "tint": Color(0.3, 0.25, 0.2), "flash": Color(0.95, 0.85, 0.6),
		"room": Color(0.06, 0.05, 0.08, 0.26), "dark": Color(0.02, 0.02, 0.04), "window": 4,
		"target": ["escrivaninha", Vector2i(1, -1)],
		"props": [["candelabro", Vector2(0.1, -1.15), false], ["candelabro", Vector2(1.9, -1.15), true], ["lareira", Vector2(-3.6, -1.5), false],
			["globo", Vector2(-1.4, -1.2), false], ["ampulheta_grande", Vector2(3.4, -1.3), false], ["estante_alta", Vector2(5.2, -1.6), false],
			["poltrona", Vector2(-4.6, 2.4), false], ["mesinha_cha", Vector2(-3.2, 2.6), false],
			["quadro_cavalete", Vector2(4.6, 1.0), false], ["rascunhos_pilha", Vector2(5.6, 3.2), false], ["rascunhos_pilha", Vector2(2.8, 1.8), true],
			["bolas_papel", Vector2(-1.8, 1.6), false], ["bolas_papel", Vector2(3.4, 3.8), true], ["cabideiro", Vector2(-6.0, 0.6), false]],
		"out": [["estante_fora", Vector2(-2.6, -0.5), false], ["estante_fora", Vector2(4.6, -0.5), true], ["pilhas_livros", Vector2(-1.6, 0.6), false],
			["pilhas_livros", Vector2(3.8, 0.8), true]],
		"special": {Vector2i(0, -1): "escura_tapete", Vector2i(1, -1): "escura_tapete", Vector2i(2, -1): "escura_tapete", Vector2i(1, 0): "clara_passadeira", Vector2i(1, 1): "escura_passadeira", Vector2i(1, 2): "clara_passadeira", Vector2i(1, 3): "escura_passadeira", Vector2i(1, 4): "clara_passadeira", Vector2i(1, 5): "escura_passadeira", Vector2i(1, 6): "clara_passadeira"},
		"pool_l": ["00", "00", "00", "00", "01", "01", "02", "03"], "pool_d": ["00", "00", "00", "01", "01", "02", "03"]},
}

const BOX_RECT := Rect2(500, 792, 1380, 262)
const BAR_H: float = 64.0
const TEXT_W: float = 1150.0
const NARRATOR_TINT := Color(0.74, 0.80, 0.92)
# Quem fala: [nome mostrado, cor do nome, tinta da caixa]. A caixa muda de cor com o personagem.
const SPEAKERS: Dictionary = {
	"MERCADOR": ["O MERCADOR", Color("#b79cf0"), Color(0.72, 0.60, 1.0)],
	"FERREIRO": ["O FERREIRO", Color("#f0a268"), Color(1.0, 0.66, 0.42)],
	"VIAJANTE": ["O VIAJANTE", Color("#e6dcc0"), Color(0.95, 0.90, 0.76)],
	"CAÇADOR": ["O CAÇADOR", Color("#9fd07c"), Color(0.62, 0.92, 0.55)],
	"BRUXA": ["A BRUXA", Color("#c79af5"), Color(0.82, 0.55, 1.0)],
	"MONGE": ["O MONGE", Color("#f3c26a"), Color(1.0, 0.80, 0.42)],
	# deserto
	"CARAVANEIRO": ["O CARAVANEIRO", Color("#f0a860"), Color(1.0, 0.68, 0.38)],
	"NÔMADE": ["O NÔMADE", Color("#8fa8f0"), Color(0.50, 0.62, 1.0)],
	"ANTIQUÁRIO": ["O ANTIQUÁRIO", Color("#e8dcc0"), Color(0.92, 0.86, 0.70)],
	"ESCRIBA": ["O ESCRIBA", Color("#e6c06a"), Color(0.95, 0.78, 0.40)],
	# mina
	"MINEIRO": ["O MINEIRO", Color("#e3c25a"), Color(0.90, 0.78, 0.40)],
	"COZINHEIRO": ["O COZINHEIRO", Color("#f2b8a0"), Color(1.0, 0.72, 0.62)],
	# 4º campo (opcional): id do ator que fala ("" = voz sem ninguém em cena, sem retrato)
	"VOZ DO POÇO": ["UMA VOZ NO POÇO", Color("#b9a8e0"), Color(0.66, 0.58, 0.90), ""],
	# cume
	"VELHA1": ["A VELHA DE TOUCA", Color("#a8d4f0"), Color(0.62, 0.82, 1.0), "npc"],
	"VELHA2": ["A VELHA DE CACHOS", Color("#f0a8b8"), Color(1.0, 0.66, 0.74), "npc2"],
	"EREMITA": ["O EREMITA", Color("#cfe3f0"), Color(0.75, 0.88, 1.0)],
	"PELEIRO": ["O PELEIRO", Color("#e0b07a"), Color(0.95, 0.72, 0.45)],
	"VOZ DE CIMA": ["UMA VOZ LÁ DE CIMA", Color("#d6dff0"), Color(0.76, 0.82, 0.94), ""],
	# caldeira
	"APRENDIZ": ["O APRENDIZ", Color("#f0b070"), Color(1.0, 0.70, 0.40)],
	"VIDREIRA": ["A VIDREIRA", Color("#f6c48a"), Color(1.0, 0.78, 0.50)],
	# costa
	"VOZ DO BARCO": ["UMA VOZ DEBAIXO DO BARCO", Color("#9fd3e0"), Color(0.62, 0.86, 0.95), ""],
	# arquivo
	"BIBLIOTECÁRIA": ["A BIBLIOTECÁRIA (SEM ROSTO)", Color("#d8c8a8"), Color(0.88, 0.80, 0.64), "npc"],
	"RELOJOEIRO": ["O RELOJOEIRO", Color("#e8c890"), Color(0.95, 0.80, 0.55), "npc"],
	"CARANGUEJO": ["O CARANGUEJO CORRETOR", Color("#f0a060"), Color(1.0, 0.65, 0.40), "npc"],
	"SALVA-VIDAS": ["O SALVA-VIDAS (DORMINDO)", Color("#e8cc78"), Color(0.95, 0.85, 0.55), "npc"],
	"ESCRIBA DA MARÉ": ["O ESCRIBA DA MARÉ", Color("#d4c8ac"), Color(0.88, 0.84, 0.72), "npc"],
	"FISCAL": ["O FISCAL", Color("#9adab0"), Color(0.62, 0.86, 0.70), "npc"],
	"BIBLIOTECÁRIO": ["O BIBLIOTECÁRIO", Color("#acbc8c"), Color(0.78, 0.86, 0.60), "npc"],
	"ARQUIVISTA": ["O ARQUIVISTA", Color("#c49a78"), Color(0.86, 0.70, 0.56), "npc"],
	"DEVOTOS": ["OS DEVOTOS", Color("#9aa6c0"), Color(0.70, 0.76, 0.88), "d1"],
	"DEVOTA": ["A DEVOTA MAIS VELHA", Color("#e4d9bc"), Color(0.92, 0.88, 0.76), "npc"],
}

# Biomas do palco: casas do tabuleiro e cenário espalhado em volta da clareira.
const BIOMES: Dictionary = {
	"floresta": {"skin": "wood", "shade": Color(0.03, 0.07, 0.04, 0.20)},
	"deserto": {"skin": "desert", "shade": Color(0.10, 0.06, 0.02, 0.10)},
	"mina": {"skin": "mine", "shade": Color(0.03, 0.02, 0.07, 0.36)},
	"cume": {"skin": "cume", "shade": Color(0.55, 0.68, 0.90, 0.08)},
	"caldeira": {"skin": "caldeira", "shade": Color(0.16, 0.03, 0.02, 0.26)},
	"costa": {"skin": "costa", "shade": Color(0.10, 0.16, 0.22, 0.06)},
	"arquivo": {"skin": "arquivo", "shade": Color(0.08, 0.05, 0.02, 0.30)},
}
const DESERT: String = "res://assets/sprites/biomas/deserto/tabuleiro/"
const MINE: String = "res://assets/sprites/biomas/mina/"
const CUME: String = "res://assets/sprites/biomas/cume/tabuleiro/"
const CALDEIRA: String = "res://assets/sprites/biomas/caldeira/tabuleiro/"
const COSTA: String = "res://assets/sprites/biomas/costa/tabuleiro/"
const ARQUIVO: String = "res://assets/sprites/biomas/arquivo/tabuleiro/"
# Sprites com quadro `_2` que NÃO tocam em loop: o segundo quadro é trocado na hora certa
# (olhos da esfinge acendendo, hieróglifos acendendo, cristal rachando, rodas do carrinho).
const NO_LOOP: Array = ["sphinx", "obelisk", "vein_cristal", "sarcophagus",
	"mapwall_parede", "elevador_gaiola", "exp_lampiao", "disco_gelo", "sino_arco", "molde_coroa"]

# Roteiro de cada evento: quem está em cena (ator: [sprite, casa, é_peça, no_chão, escala]; no_chão = desenhado deitado no piso, centrado na casa) e as falas de abertura
# ([quem, texto]; quem = "" é narração). "target" é o ator para onde a peça olha/vai.
const SCRIPTS: Dictionary = {
	"chest": {
		"actors": {"chest": ["chest", Vector2i(1, -1), true]}, "target": "chest", "coins": true,
		"lines": [["", "Um cofre preso entre as raízes, meio engolido pela terra."], ["", "A tranca está podre de velha. Uma batida boa e ela pode ceder."]],
	},
	"merchant": {
		"actors": {"stall": ["merchant_stall", Vector2i(2, -2), false], "lantern": ["lantern", Vector2i(3, -1), false], "goods": ["merchant_goods", Vector2i(1, 0), false, true], "npc": ["merchant", Vector2i(1, -1), true]}, "target": "npc",
		"lines": [["MERCADOR", "Psiu. Aqui."], ["MERCADOR", "Quando o mundo rachou, cartas de todos os tipos foram espalhadas para todos os lados. Juntei algumas."], ["MERCADOR", "Compro e vendo, sem perguntas."]],
	},
	"altar": {
		"actors": {"runes": ["altar_runes", Vector2i(1, -1), false, true], "altar": ["altar", Vector2i(1, -1), true]}, "target": "altar",
		"lines": [["", "Um altar de pedra coberto de musgo, com uma runa que pulsa fraca. Tem algo escrito embaixo dela."], ["", "\"Seguindo a ordem natural do universo, as leis devem ser mantidas em seus biomas originais.\""], ["", "Este ainda tem um pedaço de uma, esperando uma troca."]],
	},
	"forge": {
		"actors": {"forge": ["forge", Vector2i(3, -1), false], "anvil": ["anvil", Vector2i(2, -1), true], "hammer": ["hammer", Vector2i(1, 0), false, true], "npc": ["smith", Vector2i(1, -1), true]}, "target": "npc",
		"lines": [["FERREIRO", "Fogo bom, bigorna boa."], ["FERREIRO", "Por umas moedas eu bato numa carta sua até ela virar coisa melhor. Ou você pode me ajudar com esse serviço que te pago uns trocados."]],
	},
	"library": {
		# cena em dois atos (ver _library_intro): fachada no meio do mato e depois o salão por dentro
		"actors": {}, "target": "tome",
		"lines_out": [["", "Uma biblioteca de pedra no meio do mato, com hera até o telhado."], ["", "A porta range e se abre sozinha. Lá dentro, uma luz azul e fria."]],
		"lines": [["", "Lá dentro tudo parou há séculos. Páginas pelo chão, velas derretidas, estantes até o teto."], ["", "No meio do salão, um tomo preso por correntes treme sozinho."]],
	},
	# ---- eventos novos da Costa
	"crab_realtor": {
		"actors": {"npc": ["caranguejo_corretor", Vector2i(0, -1), true], "shells": ["conchas_venda", Vector2i(2, -1), false, false, 1.1],
			"skylight": ["concha_claraboia", Vector2i(-2, -1), false], "rock": ["rochas/rocha_4_poca_estrela_clara", Vector2i(5, -2), false]},
		"cam": Vector2(140, 0), "sea": {"x": 4.5, "amp": 1, "bend": 0.8}, "target": "npc",
		"lines": [["CARANGUEJO", "Bem-vindo, bem-vindo! Imóveis à beira-mar! Vista pro mar em todos os cômodos. Só tem um cômodo."],
			["CARANGUEJO", "Essa aqui é aconchegante. Essa outra é... arejada. Tem um buraco. Chamo de claraboia."],
			["CARANGUEJO", "Preço de amigo, hein? Pra você eu nem cobro a vista. Só a concha."]],
	},
	"sleepy_lifeguard": {
		"actors": {"npc": ["salvavidas_cadeira", Vector2i(1, -2), false, false, 1.1], "signs": ["placas_praia", Vector2i(3, -1), false],
			"umbrella": ["boia_guardasol", Vector2i(-1, -1), false]},
		"sea": {"x": 4.5, "amp": 1, "bend": 0.8}, "target": "npc", "cam": Vector2(140, -40),
		"lines": [["", "Uma cadeira alta de salva-vidas. Lá em cima, alguém ronca. Do lado, duas placas: PROIBIDO NADAR. E embaixo: NADAR É OBRIGATÓRIO."],
			["SALVA-VIDAS", "...bandeira vermelha... bandeira amarela... bandeira de bolinha..."],
			["SALVA-VIDAS", "...não corre na beira... ninguém corre na beira..."]],
	},
	"tideline_pieces": {
		# discos do tamanho e do formato da peça do jogador (sem rosto), gastos pelo mar
		"actors": {"flipped": ["disco_virado", Vector2i(2, 0), true], "d1": ["disco_liso_1", Vector2i(1, -1), true], "d2": ["disco_liso_2", Vector2i(3, -1), true],
			"d3": ["disco_liso_2", Vector2i(4, 0), true], "d4": ["disco_liso_4", Vector2i(1, 1), true], "d5": ["disco_liso_1", Vector2i(3, -2), true],
			"d6": ["disco_liso_4", Vector2i(4, -1), true], "d7": ["disco_liso_2", Vector2i(4, -2), true], "d8": ["disco_liso_1", Vector2i(5, 0), true],
			"d9": ["disco_liso_4", Vector2i(2, -2), true]},
		# mar à direita: os discos da beira ficam no raso; os da faixa da maré são cobertos e descobertos
		"cam": Vector2(140, 0), "sea": {"x": 4.0, "slope": 0.3, "bend": 0.8, "amp": 1},
		"target": "flipped",
		"lines": [["", "Na faixa onde a maré deixa as algas, dezenas de discos lisos, sem rosto, meio enterrados. Todos virados para o mar."],
			["", "São do seu tamanho. Do seu formato. Quase do seu jeito."],
			["", "Nenhum deles tem rosto. Mas todos estão olhando na mesma direção."]],
	},
	"tide_scribe": {
		"actors": {"npc": ["escriba_mare", Vector2i(1, -1), true], "laws": ["leis_areia", Vector2i(2, -1), false, true, 1.1],
			"paper": ["papel_dobrado", Vector2i(0, 0), false, true]},
		"cam": Vector2(140, 0), "sea": {"x": 4.6, "amp": 1, "bend": 0.8}, "target": "npc",
		"lines": [["", "Um velho de chapéu de palha furado escreve Leis na areia molhada, com uma pena de gaivota. A onda vem e apaga. Ele começa de novo."],
			["ESCRIBA DA MARÉ", "Bom dia. Cuidado onde pisa, essa aí ainda está secando."],
			["ESCRIBA DA MARÉ", "Altar nenhum aceita o que eu escrevo. Desde que ele mandou. Então eu escrevo pra maré."],
			["ESCRIBA DA MARÉ", "Ela pelo menos lê antes de apagar."]],
	},
	# ---- eventos novos do Arquivo
	"late_fee": {
		"actors": {"npc": ["fiscal", Vector2i(1, -2), true], "desk": ["carimbo_mesa", Vector2i(1, -1), false, false, 1.1],
			"card": ["ficha_atraso", Vector2i(3, -1), false, true]},
		"target": "desk",
		"lines": [["FISCAL", "Ahá. Consta aqui um livro em seu nome. Atrasado."],
			["FISCAL", "Trezentos e doze anos de atraso. A multa é por dia. Eu fiz a conta. Eu sempre faço a conta."]],
	},
	"quiet_room": {
		"actors": {"npc": ["bibliotecario_shh", Vector2i(1, -1), true], "sign": ["placa_silencio", Vector2i(2, -3), false],
			"table": ["mesa_leitura", Vector2i(-1, -2), false, false, 1.1], "book": ["livro_caido", Vector2i(3, 0), false, true]},
		"target": "npc",
		"lines": [["", "Uma sala de leitura com uma placa enorme: SILÊNCIO. No meio, um bibliotecário faz \"shh\" para tudo: para o relógio, para as páginas, para a própria respiração."],
			["BIBLIOTECÁRIO", "SHHHHH!"],
			["BIBLIOTECÁRIO", "Aqui é silêncio. SHHHH! Isso foi pra mim mesmo."]],
	},
	"rejected_section": {
		"actors": {"npc": ["arquivista_monge", Vector2i(1, -1), true], "shelf": ["estante_recusados", Vector2i(2, -2), false, false, 1.1],
			"shelf2": ["estante_recusados", Vector2i(-1, -2), false, false, 1.1], "paper": ["papel_recusado", Vector2i(0, 0), false, true]},
		"target": "npc", "cam": Vector2(0, -40),
		"lines": [["", "Um corredor de estantes que não acaba. Em todas, papéis com o mesmo carimbo vermelho: RECUSADO."],
			["ARQUIVISTA", "Cada um desses ia ser uma Lei. Foi escrito direitinho. Levado ao altar. E o altar nem olhou."],
			["ARQUIVISTA", "Ele mandou a gente parar de escrever. Eu parei. Ninguém mandou parar de arquivar."],
			["ARQUIVISTA", "Então eu guardo. Alguém tem que lembrar do que quase existiu."]],
	},
	"seer_chapel": {
		"actors": {"shadow": ["sombra_parede", Vector2i(1, -3), false, false, 1.2], "statue": ["estatua_disco", Vector2i(1, -2), false, false, 1.1],
			"candles": ["velas_livros", Vector2i(-1, -2), false], "candles2": ["velas_livros", Vector2i(3, -2), false],
			"flowers": ["flores_papel", Vector2i(2, -1), false, true],
			"npc": ["devota_velha", Vector2i(0, -1), true], "d1": ["devoto", Vector2i(2, -1), true], "d2": ["devoto", Vector2i(-1, 0), true]},
		"target": "statue", "cam": Vector2(0, -50), "slow": {"shadow": 1.1},
		"lines": [["", "No fundo do Arquivo, uma capelinha improvisada. No pedestal, a estátua de um disco comum, sem coroa, sem enfeite. Na plaquinha: ELE VIU."],
			["", "A sombra da estátua na parede não é redonda. E não para quieta."],
			["DEVOTOS", "Ele era igual a nós. Ele era igual a nós."],
			["DEVOTA", "Chegou, visitante? Senta. Aqui todo mundo é bem-vindo, todo mundo é igual. Foi o que ele ensinou."],
			["DEVOTA", "Ele era uma peça comum. Nem coroa tinha. E viu um lugar onde ninguém precisa ficar igual pra sempre. Você imagina?"],
			["DEVOTA", "Ele prometeu que ia voltar pra levar todo mundo. A gente acende uma vela por dia. Pra ele achar o caminho."]],
	},
	# ---- construções (mesma cena em dois atos da biblioteca: fachada e depois por dentro)
	"lighthouse_inside": {
		"actors": {}, "target": "desk",
		"lines_out": [["", "Um farol listrado, sozinho na ponta da ilha. A porta de madeira está entreaberta."], ["", "A porta cede com o vento. Lá dentro, cheiro de óleo e de mar."]],
		"lines": [["", "Uma escada em caracol sobe até a lâmpada, apagada há muito tempo. Na mesa, um diário de bordo aberto."],
			["", "Nas paredes, marcas de até onde a maré já subiu. A mais alta tem uma data riscada e, embaixo, a mesma letra: \"ele volta amanhã\"."]],
	},
	"clock_tower": {
		"actors": {}, "target": "npc",
		"lines_out": [["", "Uma torre de relógio no meio das estantes. Os ponteiros marcam um minuto para a meia-noite."], ["", "Lá dentro, um tique-taque tão grande que a porta treme. Ela se abre sozinha."]],
		"lines": [["RELOJOEIRO", "Cuidado com os dentes. Das engrenagens, digo. Os meus estão ótimos."],
			["RELOJOEIRO", "Esta torre dá a hora do Arquivo inteiro. Se ela atrasa, tudo atrasa. Se ela adianta... ninguém quer saber o que acontece se ela adiantar."],
			["RELOJOEIRO", "Ela está um minuto atrasada desde a outra vez. Um minuto! Procuro o defeito há séculos e não acho."]],
	},
	"chronicler_study": {
		"actors": {}, "target": "desk",
		"lines_out": [["", "No fundo do Arquivo, uma porta pequena entre duas estantes. Na placa de latão, só um relógio desenhado."], ["", "A porta não tem fechadura. Quem mora aqui nunca achou que alguém fosse entrar."]],
		"lines": [["", "Um gabinete apertado, abarrotado de rascunhos. A pena em cima da mesa ainda está molhada."],
			["", "Na parede, dezenas de folhas pregadas. Todas começam igual: CAPÍTULO SEGUINTE. Todas estão riscadas."]],
	},
	"traveler": {
		"actors": {"bag": ["traveler_bag", Vector2i(2, -1), false, true], "npc": ["traveler", Vector2i(1, -1), true]}, "target": "npc",
		"lines": [["VIAJANTE", "Ei... me ajuda. Uns bandidos me pegaram na trilha."], ["VIAJANTE", "Racharam a minha borda. Ficaria bastante agradecido se me ajudasse com umas moedas para o curativo; em troca, te dou o melhor que tenho na bolsa."]],
	},
	"camp": {
		# barracas grandes (escala 2: cada uma ocupa umas 2 casas de largura)
		"actors": {"tent": ["camp_barraca_grande", Vector2i(0, -2), false, false, 2.0], "tent2": ["camp_barraca_media", Vector2i(3, -2), false, false, 2.0],
			"tent3": ["camp_barraca_pequena", Vector2i(-3, -1), false, false, 2.0], "tarp": ["camp_lona", Vector2i(4, 1), false, false, 2.0],
			"log": ["camp_tora", Vector2i(2, 0), false, true, 2.0], "pack": ["camp_pack", Vector2i(-1, -1), false, false, 1.5],
			"camp": ["camp_fogueira", Vector2i(1, -1), false, false, 2.0]}, "target": "camp", "cam": Vector2(0, -120),
		"lines": [["", "Um acampamento largado às pressas. A fogueira ainda está morna."], ["", "As mochilas ficaram. Os donos podem voltar a qualquer momento."]],
	},
	"fountain": {
		"actors": {"fountain": ["fountain", Vector2i(1, -1), true]}, "target": "fountain",
		"lines": [["", "Uma fonte de pedra no meio do nada, com uma água que brilha por conta própria."], ["", "No fundo, moedas de quem fez pedidos antes. Dizem que às vezes ela os realiza."]],
	},
	"mushrooms": {
		"actors": {"ring": ["mushrooms", Vector2i(1, -1), false, true]}, "target": "ring",
		"lines": [["", "Um círculo perfeito de cogumelos vermelhos."], ["", "Você escuta risadinhas na mata ao redor quanto mais se aproxima do círculo."]],
	},
	"hunter": {
		"actors": {"bow": ["bow", Vector2i(2, -2), false], "quiver": ["quiver", Vector2i(3, -1), false], "npc": ["hunter", Vector2i(1, -1), true]}, "target": "npc",
		"lines": [["CAÇADOR", "Parado! ...Ah. É só uma peça perdida."], ["CAÇADOR", "Posso trocar cartas. Ou a gente resolve no tabuleiro, se tiver coragem."]],
	},
	"witch": {
		"actors": {"pot": ["cauldron", Vector2i(2, -1), true], "npc": ["witch", Vector2i(1, -1), true]}, "target": "npc",
		"lines": [["BRUXA", "Chegou na hora. Acabei agorinha minha mais nova poção."], ["BRUXA", "Nesse mundo já tentaram o absurdo, e você sabe o preço que custou. Basta olhar ao redor."], ["BRUXA", "Desde então, tento me conectar mais à natureza e viver em paz com minhas poções."], ["BRUXA", "Enfim. Quer provar? Não garanto nada. Ou leva umas ervas, que são mais seguras e mais sem graça."]],
	},
	"monk": {
		"actors": {"tree": ["monk_tree", Vector2i(1, -2), false], "scroll": ["scroll_roxo", Vector2i(2, 0), false, true], "scroll2": ["scroll_verde", Vector2i(0, -2), false, true],
			"scroll3": ["scroll_amarelo", Vector2i(3, -1), false, true], "scroll4": ["scroll_vermelho", Vector2i(-1, -1), false, true], "scroll5": ["scroll", Vector2i(2, -3), false, true], "npc": ["monk", Vector2i(1, -1), true]}, "target": "npc",
		"lines": [["MONGE", "..."], ["MONGE", "Nunca vi alguém como você por essas bandas."], ["MONGE", "Quem se recusou a escutar as promessas dele costuma viver aqui, depois da Rachadura."], ["MONGE", "Todos insatisfeitos com o mundo..."], ["MONGE", "Você também está insatisfeito? Lei nova eu não escrevo, altar nenhum aceita. Mas sei de cor as antigas, e troco uma das suas por outra."], ["MONGE", "Ou me ajude com o jardim: as pedras não se arrumam sozinhas."]],
	},
	# ------------------------------------------------------------- deserto
	"mirage": {
		"actors": {"pond": ["mirage_lagoa", Vector2i(1, -2), false, true, 1.5], "palm": ["mirage_palmeira", Vector2i(3, -2), false, false, 1.3],
			"ruin": ["mirage_ruina", Vector2i(-1, -3), false, false, 1.3], "bones": ["mirage_ossos", Vector2i(2, 0), false, true], "hole": ["mirage_buraco", Vector2i(3, -1), false, true]},
		"target": "pond",
		"lines": [["", "Uma lagoa tremendo no horizonte, bonita demais pra ser real."], ["", "Onde o ar treme, a areia parece mais fofa. Talvez a miragem esteja escondendo alguma coisa."]],
	},
	"sarcophagus": {
		"actors": {"sarc": ["sarcophagus", Vector2i(1, -1), false, false, 1.5], "cold": ["sarcophagus_frio", Vector2i(1, -1), false, true],
			"vases": ["vasos_oferenda", Vector2i(3, -1), false, false, 1.2], "dune": ["duna_pequena", Vector2i(-2, -2), false, false, 1.5]},
		"target": "sarc",
		"lines": [["", "Um sarcófago de pedra meio enterrado, com a tampa torta."], ["", "Sai um friozinho da fresta. E tem ouro brilhando lá dentro."]],
	},
	"caravan": {
		"actors": {"tent": ["caravan_tenda", Vector2i(3, -2), false, false, 1.6], "camel": ["camelo_deitado", Vector2i(-1, -2), false, false, 1.5],
			"camel2": ["camelo_em_pe", Vector2i(5, 0), false, false, 1.5], "chests": ["caravan_baus", Vector2i(2, 0), false, false, 1.2],
			"cards": ["caravan_cartas", Vector2i(1, 0), false, true], "npc": ["caravan_npc", Vector2i(1, -1), true]},
		"target": "npc",
		"lines": [["CARAVANEIRO", "Ô de casa! Chega mais, que a sombra é de graça."], ["CARAVANEIRO", "Na frente, o maço barato. No baú do fundo, as boas. E não, elas não são roubadas."]],
	},
	"sphinx": {
		"actors": {"sphinx": ["sphinx", Vector2i(1, -2), false, false, 1.5], "signs": ["sphinx_simbolos", Vector2i(1, 0), false, true, 1.2]},
		"target": "sphinx", "cam": Vector2(0, -90),
		"lines": [["", "Uma esfinge de olho vazio fecha o caminho. Na frente dela, três placas: uma ampulheta, uma sombra, uma boca fechada."], ["", "\"De onde as visões vieram? Ninguém responde. Ele também nunca respondeu.\""], ["", "\"Você também não vai responder. Então pise numa placa e pague o preço dela.\""]],
	},
	"sandstorm": {
		"actors": {}, "target": "stone",
		"lines_out": [["", "No horizonte, o céu virou uma parede laranja. E a parede está andando."],
			["", "Ela vem rápido. A única coisa de pé por perto é a entrada de umas ruínas, meio engolidas pela duna."],
			["", "A laje da entrada afunda na areia sozinha, como se alguém lá dentro tivesse aberto."]],
		# 3º campo: módulo da parede do fundo que a câmera mostra (os entalhes)
		"lines": [["", "Lá dentro, o vento vira um assobio abafado. A areia escorre pelas frestas do teto."],
			["", "Na parede, entalhes antigos. No primeiro, uma fileira de discos. Todos iguais.", 1],
			["", "No segundo, um deles está separado dos outros. Saem riscos de cima dele, como se ele visse uma coisa que os outros não viam.", 2],
			["", "No terceiro, um tabuleiro que não é daqui. Em pé nele, formas que nenhuma peça tem: uma com ameias, uma com crina, uma de chapéu pontudo, uma de coroa.", 3],
			["", "No quarto, todos seguem aquele um, em fila, levando plaquinhas até um círculo.", 5],
			["", "No quinto, o círculo está rachado e os discos estão espalhados. Aquele um foi riscado até a pedra afundar.", 6],
			["", "No meio da sala, uma pedra maior, quase toda coberta de areia. Na base, alguém riscou com a ponta da borda: ELE VIU. NÓS FOMOS JUNTO."]],
	},
	"nomad": {
		"actors": {"rug": ["nomad_tapete", Vector2i(2, 0), false, true, 1.2], "fire": ["nomad_fogueira", Vector2i(3, -1), false],
			"camel": ["camelo_deitado", Vector2i(0, -3), false, false, 1.5], "coin": ["nomad_moeda", Vector2i(2, -2), false], "npc": ["nomad", Vector2i(1, -1), true]},
		"target": "npc",
		"lines": [["NÔMADE", "..."], ["NÔMADE", "Sempre gostei de colecionar cartas. Mas quando ele chegou com seu sonho profético, todo mundo quis tomar as minhas."], ["NÔMADE", "Veja o preço que todos pagaram por essa ideia maluca. Além de perder minha coleção, dificilmente consigo voltar pra casa."], ["NÔMADE", "Enfim. Tenho umas cartas que ando juntando. Posso trocar uma, ou podemos duelar."]],
	},
	"relics": {
		"actors": {"stall": ["relics_toldo", Vector2i(2, -2), false, false, 1.5], "amulets": ["relics_amuletos", Vector2i(1, 0), false, true, 1.2],
			"urn": ["relics_urna", Vector2i(3, -1), false, false, 1.3], "npc": ["relics_npc", Vector2i(1, -1), true]},
		"target": "npc",
		"lines": [["ANTIQUÁRIO", "Hm? Um cliente. Faz tempo."], ["ANTIQUÁRIO", "Vejo que você tem algumas cartas... Compro o que você tiver. Não pergunto de onde veio."]],
	},
	"obelisk": {
		"actors": {"obelisk": ["obelisk", Vector2i(1, -2), false, false, 1.2], "base": ["obelisk_base", Vector2i(1, -1), false, false, 1.2]},
		"target": "obelisk", "cam": Vector2(0, -110),
		"lines": [["", "Um obelisco coberto de hieróglifos, com oferendas velhas aos pés."], ["", "Como os altares da mata, ele guarda um pedaço de uma Lei perdida. E pede uma carta em troca."]],
	},
	"scribe": {
		"actors": {"rolls": ["scribe_rolos", Vector2i(2, -2), false, false, 1.3], "desk": ["scribe_mesa", Vector2i(2, -1), false, false, 1.2],
			"p1": ["papiro_1", Vector2i(0, -1), false, true], "p2": ["papiro_2", Vector2i(3, 0), false, true], "p3": ["papiro_3", Vector2i(1, 0), false, true],
			"npc": ["scribe", Vector2i(1, -1), true]},
		"target": "npc",
		"lines": [["ESCRIBA", "Suas Leis foram escritas com pressa. Dá pra ver daqui."], ["", "Se forem usadas do jeito errado, podem fazer um estrago..."], ["ESCRIBA", "Eu anotava tudo certinho, sabe. Antes de ele pedir pra eu parar de anotar."], ["ESCRIBA", "Lei nova eu não escrevo, que altar nenhum aceita. Mas as que já existem eu sei de cor."], ["ESCRIBA", "Troco uma das suas por outra, de graça. Ou me ajude a arrumar esses papiros."]],
	},
	"oasis": {
		"actors": {"pond": ["oasis_lagoa", Vector2i(1, -1), false, true, 1.4], "palm": ["palmeira_1", Vector2i(-1, -2), false, false, 1.3],
			"palm2": ["palmeira_2", Vector2i(3, -2), false, false, 1.3], "ribbons": ["oasis_fitas", Vector2i(3, 0), false]},
		"target": "pond",
		"lines": [["", "Uma lagoa quietinha no meio das palmeiras, com um céu mais azul que o de verdade."], ["", "Na margem, uma estaca cheia de fitas e moedas que outros viajantes deixaram."]],
	},
	"bandits": {
		"actors": {"tent": ["bandits_tenda", Vector2i(1, -2), false, false, 1.6], "fire": ["bandits_fogueira", Vector2i(-1, -1), false, false, 1.3],
			"camel": ["camelo_amarrado", Vector2i(4, -1), false, false, 1.5], "bags": ["bandits_sacos", Vector2i(2, 0), false, false, 1.2],
			"sword": ["cimitarra", Vector2i(3, -2), false]},
		"target": "tent", "cam": Vector2(0, -60),
		"lines": [["", "Tenda rasgada, fogueira apagada, camelo amarrado."], ["", "Sinais claros de que os donos saíram há pouco tempo e estão por perto."], ["", "Você percebe que deixaram os sacos abertos."]],
	},
	# ---------------------------------------------------------------- mina
	"crystal_vein": {
		"actors": {"vein": ["vein_cristal", Vector2i(1, -2), false, false, 1.5], "chips": ["vein_lascas", Vector2i(0, -1), false, true],
			"pick": ["picareta", Vector2i(2, 0), false, true], "rubble": ["desabamento", Vector2i(2, -1), false, false, 1.4]},
		"target": "vein", "cam": Vector2(0, -80),
		"lines": [["", "Um cristal do tamanho de uma porta cresce da parede, brilhando em violeta."], ["", "Dá pra ouvir ele estalando por dentro. Vale uma fortuna. Ou vale o teto caindo sobre sua cabeça."]],
	},
	"mirror_shard": {
		"actors": {"mirror": ["mirror_shard", Vector2i(1, -1), false, false, 1.5], "shards": ["cacos", Vector2i(2, 0), false, true]},
		"target": "mirror",
		"lines": [["", "Um espelho de cristal rachado de ponta a ponta."], ["", "O seu reflexo se mexe um instante depois de você. Como se houvesse um atraso."]],
	},
	"echo_miner": {
		"actors": {"stall": ["miner_banca", Vector2i(2, 0), false, true, 1.2], "lamp": ["lanterna_mina", Vector2i(0, -1), false],
			"pick": ["picareta", Vector2i(3, -1), false, true], "npc": ["miner", Vector2i(1, -1), true]},
		"target": "npc",
		"lines": [["MINEIRO", "Eu escutei você chegando."], ["MINEIRO", "Aqui embaixo o eco chega bem antes da gente."], ["MINEIRO", "Quer trocar uma carta? Estão todas viradas, é mais justo assim. Ou vem escutar a parede comigo: ela fala muita coisa."]],
	},
	"ore_cart": {
		"actors": {"cart": ["carrinho", Vector2i(2, -1), false, false, 1.4], "lever": ["alavanca", Vector2i(0, -2), false, false, 1.3],
			"ore": ["minerio_espalhado", Vector2i(3, 0), false, true]},
		"target": "cart", "rails": true,
		"lines": [["", "Um carrinho de minério cheio de ouro, descendo o trilho sozinho."], ["", "Do lado do trilho, uma alavanca de freio. Nenhum sinal de alguém por perto."]],
	},
	"echo_chamber": {
		"actors": {"wave": ["onda_eco", Vector2i(1, -1), false, true, 2.0], "stone": ["echo_pedra", Vector2i(1, -1), false, false, 1.5],
			"c1": ["cristal_espelho_3", Vector2i(-2, -2), false, false, 1.3], "c2": ["cristal_espelho_2", Vector2i(4, -2), false, false, 1.3],
			"c3": ["cristal_espelho_1", Vector2i(-3, 1), false], "c4": ["cristal_espelho_2", Vector2i(4, 1), false], "c5": ["cristal_espelho_1", Vector2i(1, -4), false, false, 1.3]},
		"target": "stone", "cam": Vector2(0, -60),
		"lines": [["", "Uma rocha grande e redonda, com uma fenda por onde se enxergam paredes espelhadas lá dentro. Todo som volta duas vezes, de lugares diferentes."], ["", "No centro, uma pedra brilhante. Dela vem o eco de uma batida que ninguém deu."]],
	},
	"prospectors": {
		"actors": {"tarp": ["prosp_lona", Vector2i(1, -2), false, false, 1.5], "lamp": ["prosp_lanterna", Vector2i(-1, -1), false],
			"pot": ["prosp_panela", Vector2i(3, -1), false, false, 1.2], "picks": ["prosp_picaretas", Vector2i(4, -2), false, false, 1.2],
			"bags": ["prosp_sacos", Vector2i(2, 0), false, false, 1.2], "sh1": ["sombra_gente_1", Vector2i(-3, -3), false, false, 1.4], "sh2": ["sombra_gente_2", Vector2i(6, -3), false, false, 1.4]},
		"target": "bags", "cam": Vector2(0, -60),
		"lines": [["", "Lanterna acesa, picaretas encostadas, uma panela de sopa quente."], ["", "Nenhum garimpeiro por perto."]],
	},
	"mirror_altar": {
		"actors": {"altar": ["mirror_altar", Vector2i(1, -2), false, false, 1.5], "hand": ["mirror_mao", Vector2i(1, -1), false],
			"v1": ["vela_cristal", Vector2i(-1, -1), false, false, 1.2], "v2": ["vela_cristal", Vector2i(3, -1), false, false, 1.2]},
		"target": "altar", "cam": Vector2(0, -80),
		"lines": [["", "Um altar de cristal com uma face espelhada. Nela, uma figura macabra te encara."], ["", "Deixando a aparência macabra de lado, ela parece ser amigável, até familiar."], ["", "Uma mão escura sai do espelho e se abre, pedindo uma carta. Em troca, promete uma Lei."]],
	},
	# ---------------------------------------------------------------- mina (novos)
	"map_wall": {
		"actors": {"wall": ["mapwall_parede", Vector2i(1, -2), false, false, 1.3], "paints": ["mapwall_tintas", Vector2i(3, 0), false, true],
			"c1": ["cristal_espelho_1", Vector2i(-2, -2), false], "c2": ["cristal_espelho_2", Vector2i(4, -2), false]},
		"target": "wall", "cam": Vector2(0, -80),
		"lines": [["", "Uma parede lisa com o mundo inteiro pintado em tinta de cristal. Floresta, areia, mina, gelo e fogo, tudo colado um no outro."], ["", "Bem no meio, alguém borrou o que tinha ali. Do lado, potes de tinta ainda molhados."]],
	},
	"cave_canteen": {
		"actors": {"pot": ["cantina_panela", Vector2i(3, -1), false, false, 1.2], "table": ["cantina_mesa", Vector2i(-2, -2), false, false, 1.2],
			"sign": ["cantina_placa", Vector2i(-1, -3), false], "npc": ["cozinheiro", Vector2i(1, -1), true]},
		"target": "npc",
		"lines": [["COZINHEIRO", "Opa, um rosto novo! Vem, senta! Hoje tem sopa de cristal. Ontem também tinha. Amanhã também vai ter."], ["COZINHEIRO", "Comer cristal, você me pergunta? Sim, é comum nessa região. Eles podem ser bem nutritivos."], ["COZINHEIRO", "Pode confiar nas mãos do chef aqui. Antes de ele aparecer, eu era o maior cozinheiro dessas terras."], ["COZINHEIRO", "O prato misturado é a especialidade da casa. Eu acho o melhor."]],
	},
	"notice_board": {
		"actors": {"board": ["quadro_avisos", Vector2i(1, -2), false, false, 1.3], "lamp": ["quadro_lampada", Vector2i(3, -2), false, false, 1.2],
			"ore": ["minerios_juntos", Vector2i(0, -1), false, true]},
		"target": "board", "cam": Vector2(0, -60),
		"lines": [["", "Um quadro de cortiça com avisos: \"NÃO JUNTE MINÉRIO DE VEIOS DIFERENTES\". \"NÃO RASGUE ESTE QUADRO\". \"NÃO OLHE PARA A LÂMPADA\"."], ["", "Metade está riscada por cima. A lâmpada do lado pisca sozinha, sem ninguém tocar."]],
	},
	# ---------------------------------------------------------------- cume congelado
	"expedition_camp": {
		"actors": {"tent": ["exp_barraca", Vector2i(1, -2), false, false, 1.3], "book": ["exp_caderno", Vector2i(0, -1), false, true],
			"lamp": ["exp_lampiao", Vector2i(-1, -2), false, false, 1.2], "pack": ["exp_mochila", Vector2i(3, -1), false]},
		"target": "tent", "cam": Vector2(0, -60),
		"lines": [["", "Uma barraca meio enterrada na neve, com a lona dura de gelo. Ninguém responde lá dentro."], ["", "Do lado de fora, um caderno aberto, um lampião apagado e uma mochila ainda fechada."]],
	},
	"frozen_disc": {
		"actors": {"ice": ["disco_gelo", Vector2i(1, -2), false, false, 1.3], "puddle": ["poca_gelo", Vector2i(1, -1), false, true, 1.2],
			"shard": ["gelo/gelo_6_meio_derretido_clara", Vector2i(3, -1), false]},
		"target": "ice", "cam": Vector2(0, -60),
		"lines": [["", "Um bloco de gelo do tamanho de uma porta. Dentro dele, uma peça lisa, sem rosto, parada do jeito que congelou."], ["", "Parece que estava subindo. Parece que desistiu bem aqui."]],
	},
	"safety_rope": {
		"actors": {"post": ["corda_poste", Vector2i(1, -1), false, false, 1.2], "sil": ["silhueta_alto", Vector2i(1, -6), false]},
		"target": "post", "cam": Vector2(0, -120),
		"lines": [["", "Uma corda congelada amarrada num poste. Ela sobe a encosta e some na neve, lá no alto."], ["", "Você dá um leve puxão."], ["VOZ DE CIMA", "Quem está puxando? Se for subir, avisa antes!"], ["", "A voz vem de muito longe. Mais longe do que a corda parece alcançar."]],
	},
	"hot_spring": {
		"actors": {"pond": ["termas_lagoa", Vector2i(1, -2), false, true, 1.7], "towels": ["termas_toalhas", Vector2i(3, 0), false, true],
			"kettle": ["chaleira", Vector2i(-1, -1), false, false, 1.2], "npc": ["velha_1", Vector2i(0, -2), true], "npc2": ["velha_2", Vector2i(2, -2), true]},
		"target": "npc",
		"lines": [["VELHA1", "Olha, mais um subindo. Que bonitinho."], ["VELHA2", "Esse também vai tentar o topo? Todos tentam. Nenhum desce."], ["VELHA1", "Entra, querido, a água está tão relaxante. Ou joga uma moeda no vapor, que dá sorte."], ["VELHA2", "Estamos curtindo a vida nesse mundo quebrado."]],
	},
	"ice_hermit": {
		"actors": {"igloo": ["iglu", Vector2i(2, -2), false, false, 1.3], "blocks": ["blocos_gelo", Vector2i(4, 0), false],
			"npc": ["eremita", Vector2i(0, -1), true]},
		"target": "npc",
		"lines": [["EREMITA", "Senta. O chá esfria rápido aqui em cima. As Leis esfriam mais devagar."], ["EREMITA", "Eu escrevo com a caligrafia do frio. O que eu escrevo, fica."], ["EREMITA", "Posso reescrever uma das suas. Ou você pode me ajudar com o gelo, que o iglu não se mantém sozinho."]],
	},
	"cable_car": {
		"actors": {"station": ["teleferico_estacao", Vector2i(-2, -2), false, false, 1.3], "cabin": ["teleferico_cabine", Vector2i(2, -2), false, false, 1.2]},
		"target": "cabin", "cam": Vector2(0, -110),
		"lines": [["", "Uma cabine enferrujada pendurada num cabo, em cima do abismo. Ela balança sozinha, rangendo."], ["", "A casinha da estação está aberta. A gaveta de passagens também."]],
	},
	"mountain_bell": {
		"actors": {"arch": ["sino_arco", Vector2i(1, -2), false, false, 1.3], "snow1": ["props/prop_09_monte_neve", Vector2i(-1, -1), false],
			"snow2": ["props/prop_10_monte_neve_vento", Vector2i(3, -1), false]},
		"target": "arch", "cam": Vector2(0, -100),
		"lines": [["", "Um sino de bronze pendurado num arco de pedra coberto de gelo."], ["", "Dizem que ele chama a neve. Tudo ao redor está quieto demais."]],
	},
	"fur_trader": {
		"actors": {"sled": ["treno", Vector2i(3, -2), false, false, 1.2], "furs": ["peles_expostas", Vector2i(2, 0), false, true],
			"npc": ["peleiro", Vector2i(1, -1), true]},
		"target": "npc",
		"lines": [["PELEIRO", "Ô de casa! Quer dizer... ô de neve!"], ["PELEIRO", "Compro, vendo, troco. Só não vendo frio, que isso aqui tem de graça."]],
	},
	"ice_fishing": {
		"actors": {"hole": ["buraco_gelo", Vector2i(1, -1), false, true, 1.2], "rod": ["vara_pesca", Vector2i(2, -2), false, false, 1.2],
			"bucket": ["balde_peixes", Vector2i(3, -1), false, false, 1.2], "fish": ["peixe_peca", Vector2i(1, -1), false]},
		"target": "hole",
		"lines": [["", "Um buraco redondo no lago congelado, com uma vara fincada do lado e um balde de peixes esquecido."], ["", "A linha está esticada. Alguma coisa lá embaixo está puxando."]],
	},
	# ---------------------------------------------------------------- caldeira
	"lost_forge": {
		"actors": {"furnace": ["forja_fornalha", Vector2i(2, -3), false, false, 1.3], "anvil": ["forja_bigorna", Vector2i(1, -1), false, false, 1.2],
			"bellows": ["forja_fole", Vector2i(-1, -2), false, false, 1.2]},
		"target": "anvil", "cam": Vector2(0, -80),
		"lines": [["", "Uma bigorna com uma coroa pela metade em cima, ainda vermelha. A fornalha atrás continua acesa."], ["", "O martelo está no chão. Quem estava trabalhando saiu correndo e não voltou."]],
	},
	"apprentice": {
		"actors": {"bench": ["aprendiz_banca", Vector2i(3, -1), false, false, 1.2], "bucket": ["aprendiz_balde", Vector2i(-1, -2), false, false, 1.2],
			"npc": ["aprendiz", Vector2i(1, -1), true]},
		"target": "npc",
		"lines": [["APRENDIZ", "N-não olha pra bancada! Quer dizer... oi."], ["APRENDIZ", "A mestra me mandou fazer cartas. Saíram todas tortas. Todas."], ["APRENDIZ", "Vendo baratinho, se quiser. Ou me ajuda a sumir com elas. Só não conta pra ela."]],
	},
	"lava_stones": {
		"actors": {"s1": ["pedra_boiando", Vector2i(0, -1), false, true, 1.6], "s2": ["pedra_boiando", Vector2i(1, -2), false, true, 1.6],
			"chest": ["bau_obsidiana", Vector2i(2, -3), false, false, 1.5]},
		"target": "chest", "cam": Vector2(0, -90), "lava": [-2, -1],
		"lines": [["", "Um rio de lava atravessa a galeria. Umas pedras chatas boiam nele, subindo e descendo devagar."], ["", "Do outro lado, um baú de obsidiana com a tampa entreaberta. Dá pra ver o brilho lá dentro."]],
	},
	"crown_mold": {
		"actors": {"mold": ["molde_coroa", Vector2i(1, -1), false, false, 1.2], "chute": ["calha_ouro", Vector2i(3, -2), false, false, 1.2]},
		"target": "mold", "cam": Vector2(0, -60),
		"lines": [["", "Um bloco de pedra cavado em forma de coroa, vazio."], ["", "Do lado, uma calha despeja ouro derretido sem parar. Ninguém para encher o molde."]],
	},
	"geyser": {
		"actors": {"mouth": ["geiser_boca", Vector2i(1, -2), false, true, 1.3], "jet": ["geiser_jato", Vector2i(1, -2), false, false, 1.3]},
		"target": "mouth", "coins": true, "cam": Vector2(0, -100),
		"lines": [["", "Uma boca de pedra no chão, borbulhando. De tempos em tempos, ela estoura num jato de vapor e lava."], ["", "Na beirada, moedas presas na crosta. Dá pra contar o intervalo entre um jato e outro."]],
	},
	"glassblower": {
		"actors": {"furnace": ["vidreira_forno", Vector2i(-1, -2), false, false, 1.2], "shelf": ["vidreira_prateleira", Vector2i(3, -2), false, false, 1.2],
			"npc": ["vidreira", Vector2i(1, -1), true]},
		"target": "npc",
		"lines": [["VIDREIRA", "Cuidado onde pisa. Aqui tudo é vidro. Menos o chão, que é lava."], ["VIDREIRA", "Eu sopro vidro de lava. Cada carta ganha uma moldura que não quebra nunca."], ["VIDREIRA", "Compra uma? Ou me vende uma das suas, que eu emolduro e revendo mais caro. Sou honesta."]],
	},
	"melted_statue": {
		"actors": {"statue": ["estatua_derretida", Vector2i(1, -2), false, false, 1.3], "crown": ["estatua_coroa", Vector2i(2, -1), false, true],
			"ash": ["cinza_monte", Vector2i(3, -1), false, true]},
		"target": "statue", "cam": Vector2(0, -110),
		"lines": [["", "A estátua de uma peça coroada. A metade de baixo escorreu como cera e endureceu no chão."], ["", "Na base, uma inscrição meio derretida. A coroa, de ouro de verdade, continua inteira."]],
	},
	"smelter": {
		"actors": {"pot": ["caldeirao_grande", Vector2i(1, -2), false, false, 1.3], "ladle": ["concha_fundicao", Vector2i(3, -1), false, true],
			"ingots": ["lingotes", Vector2i(-1, -1), false]},
		"target": "pot", "cam": Vector2(0, -80),
		"lines": [["", "Um caldeirão enorme de metal derretido, borbulhando em cima de um buraco de lava."], ["", "Tudo que cai ali sai do outro lado como lingote. Tudo mesmo."]],
	},
	"ice_altar": {
		"actors": {"runes": ["altar_gelo_runas", Vector2i(1, -1), false, true], "altar": ["altar_gelo", Vector2i(1, -1), true]}, "target": "altar",
		"lines": [["", "Um altar de pedra preso no gelo. A runa azul pulsa por baixo da neve, devagar, como quem respira no frio."],
			["", "Na base, quase apagado: \"Este altar já não escreve nada. Só entrega o que guardou.\""],
			["", "Ainda tem um pedaço de uma Lei aqui, esperando uma troca."]],
	},
	"tide_altar": {
		"actors": {"runes": ["altar_mare_runas", Vector2i(1, -1), false, true], "altar": ["altar_mare", Vector2i(1, -1), true]}, "target": "altar",
		"cam": Vector2(140, 0), "sea": {"x": 4.4, "amp": 1, "bend": 0.8},
		"lines": [["", "Um altar de pedra coberto de cracas, na beira da água. A maré cobre ele duas vezes por dia, e duas vezes por dia devolve."],
			["", "Na base, embaixo das algas: \"Este altar já não escreve nada. Só entrega o que guardou.\""],
			["", "A runa acende com a água baixa. Ainda tem um pedaço de Lei ali."]],
	},
	"archive_altar": {
		"actors": {"runes": ["altar_arquivo_runas", Vector2i(1, -1), false, true], "altar": ["altar_arquivo", Vector2i(1, -1), true]}, "target": "altar",
		"lines": [["", "Um altar de pedra no meio das estantes, coberto de fichas amareladas e lacres de cera."],
			["", "Na plaquinha, carimbado: \"ESTE ALTAR NÃO ACEITA NOVOS PEDIDOS. SÓ ENTREGA O QUE JÁ ESTÁ ARQUIVADO.\""],
			["", "Na gaveta de baixo, ainda tem um pedaço de Lei esperando troca."]],
	},
	"ash_altar": {
		"actors": {"altar": ["altar_cinzas", Vector2i(1, -2), false, false, 1.3], "ash": ["cinza_monte", Vector2i(3, -1), false, true],
			"ash2": ["cinza_monte", Vector2i(-1, -1), false, true]},
		"target": "altar", "cam": Vector2(0, -80),
		"lines": [["", "Um altar de obsidiana coberto de cinza, com marcas de mãos de quem já passou por aqui."], ["", "No meio, uma fresta de lava respira devagar, como se esperasse alguma coisa."]],
	},
	# ---------------------------------------------------------------- costa
	"sand_bottle": {
		"actors": {"bottle": ["garrafa_areia", Vector2i(3, -1), false, false, 1.2],
			"shells": ["conchas_monte", Vector2i(1, -1), false], "steps": ["pegadas_gaivota", Vector2i(-1, -1), false, true],
			"rock": ["rochas/rocha_4_poca_estrela_clara", Vector2i(5, -2), false]},
		"sea": {"x": 4.2, "amp": 1, "bend": 0.8}, "target": "bottle", "cam": Vector2(140, -40),
		"lines": [["", "Uma garrafa meio enterrada na areia molhada, com a rolha lacrada de cera."], ["", "Tem um papel enrolado lá dentro. A maré já veio buscar ela duas vezes, e devolveu."]],
	},
	"capsized_boat": {
		"actors": {"boat": ["barco_virado", Vector2i(1, -1), false, false, 1.2], "oar": ["remo_quebrado", Vector2i(5, 0), false],
			"net": ["rede_boias", Vector2i(-1, -2), false], "bucket": ["balde_pescador", Vector2i(-1, 0), false]},
		"sea": {"x": 5.0, "amp": 1, "bend": 0.8}, "target": "boat", "cam": Vector2(140, -50), "free": Rect2i(-2, -3, 7, 4),
		"lines": [["", "Um barco de pesca virado de cabeça pra baixo na areia, com o remo partido do lado."], ["VOZ DO BARCO", "Ei! Aí fora! Tem alguém aí?"],
			["VOZ DO BARCO", "A onda virou o barco em cima de mim e eu não consigo sair. Me ajuda, que eu divido a pescaria. Juro pela minha linha."]],
	},
	"shallow_wreck": {
		"actors": {"hull": ["naufragio_casco", Vector2i(4, -2), false, false, 1.2], "chest": ["bau_naufragio", Vector2i(1, -1), false, false, 1.1],
			"mast": ["mastro_quebrado", Vector2i(3, -3), false], "anchor": ["ancora_naufragio", Vector2i(3, 1), false],
			"rock": ["rochas/rocha_6_alga_pendurada_escura", Vector2i(-1, 0), false]},
		"sea": {"x": 3.5, "amp": 1, "bend": 0.8}, "target": "chest", "cam": Vector2(140, -70), "free": Rect2i(-2, -5, 8, 5),
		"lines": [["", "Os restos de um naufrágio, a poucos passos da areia. A água bate na cintura de uma peça."], ["", "No meio das tábuas, um baú com as alças de ferro. A maré está começando a subir."]],
	},
	# ---------------------------------------------------------------- arquivo
	"blank_book": {
		"actors": {"lectern": ["atril_livro", Vector2i(1, -1), false, false, 1.1], "ink": ["pena_tinteiro", Vector2i(3, -1), false],
			"pages": ["paginas_soltas", Vector2i(-1, -1), false, true]},
		"target": "lectern", "cam": Vector2(0, -60),
		"lines": [["", "Num atril, um livro aberto com todas as páginas em branco. A pena do lado ainda está molhada."], ["", "Quando você chega perto, a primeira página escreve sozinha o nome de uma das suas Leis. E apaga."], ["", "A letra é antiga. Alguém copiou Leis aqui antes de os altares fecharem."]],
	},
	"stopped_clock": {
		"actors": {"clock": ["relogio_pe", Vector2i(1, -2), false, false, 1.1], "gear": ["engrenagens_chao", Vector2i(3, -1), false, true],
			"key": ["chave_corda", Vector2i(0, -1), false, true]},
		"target": "clock", "cam": Vector2(0, -100),
		"lines": [["", "Um relógio de pé parado em um minuto para a meia-noite. O pêndulo está suspenso no meio do balanço, sem cair."], ["", "Do lado, a chave de dar corda. Ninguém sabe o que acontece quando ele bater a hora."]],
	},
	"faceless_librarian": {
		"actors": {"npc": ["bibliotecaria", Vector2i(1, -2), true], "desk": ["balcao_emprestimo", Vector2i(1, -1), false, false, 1.1],
			"cart": ["carrinho_livros", Vector2i(4, -2), false], "bell": ["sineta", Vector2i(-1, -1), false],
			"lamp": ["props/prop_1_castical_vela", Vector2i(-2, -2), false]},
		"target": "desk", "cam": Vector2(0, -60), "free": Rect2i(-3, -4, 9, 4),
		"lines": [["", "Um balcão de empréstimos no meio das estantes. A sineta toca sozinha quando você chega."], ["BIBLIOTECÁRIA", "Shhh. Silêncio, por favor."],
			["BIBLIOTECÁRIA", "Não procure o meu rosto. Ele está emprestado há muito tempo e ninguém devolveu."], ["BIBLIOTECÁRIA", "Quer levar uma carta? Ou devolver uma que não lê mais?"]],
	},
}

# Frase curta que acompanha a ação de cada escolha (evento.escolha). Sem entrada = sem frase.
const BEATS: Dictionary = {
	"chest.pry": "Você pula em cima da tranca...",
	"chest.scavenge": "Em volta do cofre, uma carta é encontrada como se o dono tivesse deixado cair. Qual é a carta?",
	"merchant.buy": "\"Não vai se arrepender.\"",
	"merchant.sell": "\"Vamos ver o que você tem de bom.\"",
	"library.tome": "Você empurra o tomo. As correntes rangem...",
	"lighthouse_inside.light": "Você sobe a escada em caracol, degrau por degrau, até a lâmpada...",
	"crab_realtor.buy": "Você aponta para uma concha. O caranguejo bate as garras de alegria.",
	"crab_realtor.haggle": "Você faz uma oferta. Bem baixa.",
	"crab_realtor.stomp": "Você pisa na pilha de conchas.",
	"sleepy_lifeguard.cover": "Você abre o guarda-sol por cima dele, devagarinho.",
	"sleepy_lifeguard.wake": "Você bate na perna da cadeira.",
	"sleepy_lifeguard.read": "Você lê as placas de novo. Continuam se contradizendo.",
	"tideline_pieces.turn": "Você vira um dos discos.",
	"tideline_pieces.drag": "Você arrasta um disco até a areia seca.",
	"tideline_pieces.count": "Você começa a contar. Um, dois, três...",
	"tide_scribe.ask": "Você pede que ele escreva uma Lei para você.",
	"tide_scribe.read": "Você corre para ler a areia antes da próxima onda.",
	"tide_scribe.erase": "Você passa o pé por cima da escrita.",
	"late_fee.pay": "Você conta as moedas na mesa dele.",
	"late_fee.deny": "Você mostra que não tem nada com você. Nem livro, nem mão.",
	"late_fee.run": "Você sai correndo.",
	"quiet_room.tiptoe": "Você atravessa a sala na ponta da borda.",
	"quiet_room.shush": "Você faz \"shh\" de volta.",
	"quiet_room.drop": "Um livro escorrega da mesa. Sem querer. Quase sem querer.",
	"rejected_section.read": "Você puxa um papel ao acaso.",
	"rejected_section.altar": "Ele te entrega um papel com cuidado, como quem entrega um bebê.",
	"rejected_section.topple": "Você empurra a estante.",
	"seer_chapel.candle": "Você acende uma vela e coloca junto das outras.",
	"seer_chapel.shadow": "Você fica olhando a sombra na parede.",
	"seer_chapel.touch": "Você encosta na estátua.",
	"lighthouse_inside.log": "Você vira as páginas do diário. A letra fica mais tremida a cada uma.",
	"lighthouse_inside.oil": "Você enche um odre com o óleo do barril.",
	"clock_tower.adjust": "O relojoeiro te passa uma chave. Você encaixa no dente certo e gira.",
	"clock_tower.take": "Você puxa uma engrenagem pequena de dentro da máquina...",
	"clock_tower.stop": "Você segura o ponteiro grande com toda a força.",
	"chronicler_study.read": "Você puxa a folha de cima da pilha.",
	"chronicler_study.errata": "Você molha a pena e risca uma palavra numa das suas Leis.",
	"chronicler_study.quill": "Você pega a pena. Ela ainda está quente.",
	"library.read": "Ao folhear um pouco as páginas, você encontra uma carta no meio do tomo. Qual carta é essa?",
	"traveler.rob": "Você mexe na bolsa dele enquanto ele geme...",
	"traveler.help": "Você deixa as moedas do lado dele.",
	"camp.search": "Você revira as mochilas...",
	"camp.setup": "Você se esconde atrás da barraca e espera.",
	"fountain.drink": "Você pula na água...",
	"fountain.wish": "Você empurra uma moeda pra dentro da fonte...",
	"mushrooms.eat": "Você pula pro meio do círculo...",
	"witch.potion": "A bruxa derrama uma concha da poção em cima de você...",
	"altar.offer": "Você deixa uma carta sobre a pedra.",
	"altar.pray": "Você descansa ao pé do altar até a runa se apagar.",
	"forge.forge": "O martelo desce três vezes.",
	"forge.help": "Você pula no fole, uma vez, duas, cem...",
	"hunter.challenge": "O caçador sorri e arma o tabuleiro.",
	"monk.swap": "\"Será rápido.\"",
	"monk.alms": "Você empurra as pedras do jardim de volta pro lugar.",
	"mirage.run": "Você corre até a lagoa...",
	"mirage.dig": "Você cava onde o ar treme.",
	"sarcophagus.open": "Você empurra a tampa...",
	"sphinx.time": "Você pula na placa da ampulheta. A areia para de correr...",
	"sphinx.shadow": "Você pula na placa da sombra. Os olhos da esfinge se acendem...",
	"sphinx.silence": "Você pula na placa da boca fechada e espera.",
	"sandstorm.cross": "Você sai de volta para dentro da tempestade...",
	"sandstorm.shelter": "Você se encosta na pedra e espera o vento passar.",
	"sandstorm.scavenge": "Você tira a areia da pedra com a borda, devagar...",
	"nomad.challenge": "O nômade guarda a moeda e estende o tapete.",
	"obelisk.offer": "Você deixa uma carta aos pés do obelisco.",
	"obelisk.pray": "Você descansa na sombra fresca do obelisco.",
	"scribe.alms": "Você empilha os papiros em ordem.",
	"oasis.drink": "Você pula na lagoa...",
	"oasis.wish": "Você empurra uma moeda pra dentro da água azul...",
	"bandits.search": "Você revira os sacos...",
	"bandits.setup": "Você se esconde atrás da duna e espera.",
	"crystal_vein.pry": "Você bate no cristal com toda a força...",
	"crystal_vein.chip": "Você prefere agir com cautela e só junta as lascas do chão.",
	"mirror_shard.gaze": "Você encara o reflexo. Ele para de te imitar...",
	"mirror_shard.cover": "Você puxa um pano velho por cima do espelho.",
	"echo_miner.listen": "Você encosta na parede com ele e escuta.",
	"ore_cart.brake": "Você pula na alavanca...",
	"echo_chamber.shout": "Você bate na pedra. O som vai e volta de dois lados...",
	"echo_chamber.whisper": "Você empurra uma pedrinha pra dentro da fenda...",
	"prospectors.search": "Você revira os sacos...",
	"prospectors.setup": "Você apaga a lanterna e espera no escuro.",
	"mirror_altar.offer": "Você empurra uma carta até a mão de cristal...",
	"mirror_altar.gaze": "Você só olha. Ela olha de volta. Um sentimento de que vocês se encontrarão novamente te assombra.",
	"map_wall.paint": "Você mergulha a borda na tinta e pinta por cima do borrão...",
	"map_wall.copy": "Você copia o mapa no verso de uma carta velha.",
	"map_wall.tear": "Você puxa o pedaço borrado com toda a força...",
	"cave_canteen.mixed": "\"Um misturado saindo!\"",
	"cave_canteen.soup": "\"Uma normal, pra já.\"",
	"cave_canteen.ask": "Você espera ele parar de mexer a panela.",
	"notice_board.mix": "Você empurra um minério pra perto do outro...",
	"notice_board.tear": "Você arranca os avisos da cortiça...",
	"expedition_camp.lamp": "Você encosta no lampião...",
	"expedition_camp.pack": "Você puxa a mochila de dentro da neve...",
	"expedition_camp.read": "Você vira as páginas até a última.",
	"frozen_disc.melt": "Você se encosta no gelo e espera ele ceder...",
	"frozen_disc.touch": "Você encosta no gelo, só um pouco.",
	"frozen_disc.hit": "Você pula com tudo em cima do bloco...",
	"safety_rope.promise": "Você puxa a corda duas vezes: \"vou subir\".",
	"safety_rope.deny": "Você solta a corda. Ela fica parada.",
	"safety_rope.pull": "Você puxa a corda com força...",
	"hot_spring.soak": "Você entra devagar na água quente...",
	"hot_spring.wish": "Você joga uma moeda no vapor...",
	"ice_hermit.swap": "O eremita molha a pena no gelo e escreve. \"Quanto tempo não faço isso... As coisas eram tão mais simples antigamente.\"",
	"ice_hermit.help": "Você empurra os blocos de gelo até o iglu.",
	"cable_car.ride": "Você pula pra dentro da cabine. Ela balança...",
	"cable_car.loot": "Você revira a gaveta da estação.",
	"mountain_bell.ring": "Você pula com tudo na corda do sino...",
	"mountain_bell.tap": "Você encosta no sino, de leve.",
	"ice_fishing.fish": "Você puxa a linha. Ela puxa de volta...",
	"ice_fishing.bucket": "Você vira o balde.",
	"lost_forge.forge": "Você empurra uma carta pra bigorna. O martelo desce sozinho...",
	"lost_forge.help": "Você pula no fole, uma vez, duas, cem...",
	"apprentice.help": "Vocês jogam as cartas tortas no fundo do balde.",
	"apprentice.report": "Você grita chamando a mestra.",
	"lava_stones.jump": "Você pula na primeira pedra. Ela afunda um pouco...",
	"crown_mold.fill": "Você vira a calha. O ouro escorre pro molde...",
	"crown_mold.swap": "Você mergulha uma carta no ouro...",
	"geyser.grab": "Você conta os jatos e corre...",
	"geyser.plug": "Você empurra uma pedra pra boca do gêiser...",
	"melted_statue.read": "Você limpa a inscrição e lê, letra por letra.",
	"melted_statue.polish": "Você esfrega a fuligem do rosto dela.",
	"melted_statue.crown": "Você pula e puxa a coroa...",
	"smelter.melt": "Você deixa uma carta cair no metal...",
	"ice_altar.offer": "Você deixa uma carta sobre o gelo.",
	"ice_altar.chip": "Você bate no gelo da base com a borda.",
	"tide_altar.offer": "Você deixa uma carta numa poça, em cima da pedra.",
	"tide_altar.comb": "Você cata as conchas grudadas na base.",
	"archive_altar.offer": "Você enfia uma carta na gaveta do altar.",
	"archive_altar.file": "Você começa a pôr as fichas em ordem.",
	"ash_altar.offer": "Você empurra uma carta pra dentro da fresta...",
	"ash_altar.sweep": "Você varre a cinza com a borda.",
	"sand_bottle.open": "Você quebra o lacre de cera e puxa o papel...",
	"sand_bottle.throw": "Você joga a garrafa de volta no mar, o mais longe que dá.",
	"capsized_boat.flip": "Você empurra a borda do barco com toda a força...",
	"capsized_boat.net": "Você puxa a rede de boias e vai embora devagar.",
	"shallow_wreck.dive": "Você entra na água, tábua por tábua, até o baú...",
	"shallow_wreck.wait": "Você senta na areia e espera a maré baixar.",
	"blank_book.swap": "Você encosta a pena na página em branco...",
	"blank_book.tear": "Você arranca as páginas, uma por uma.",
	"stopped_clock.wind": "Você gira a chave. Uma volta, duas, três...",
	"stopped_clock.set": "Você empurra o ponteiro do minuto, devagar.",
	"faceless_librarian.borrow": "Ela carimba a ficha sem olhar pra você.",
	"faceless_librarian.return": "Você deixa a carta no balcão.",
}

var title: String = ""
var skip: bool = false                 # testes: sem animação nem espera
var cam: Vector2 = Vector2.ZERO        # deslocamento da câmera (px do mundo)
var focus: Vector2 = Vector2(1190, 430)   # ponto da tela onde fica a casa (0,0)
var actors: Dictionary = {}            # id -> {tex, pos, z, scale, alpha, piece, shake, emote, emote_t, flip}
var _props: Array = []                 # cenário: [tex, pos(mundo, pé), espelhado]
var _clutter: Array = []               # miudezas do chão: [tex, pos]
var _parts: Array = []                 # partículas: {pos, vel, life, max, tex, col, size, grav}
var _t: float = 0.0
var _target: String = ""
var _talker: String = ""               # ator que está falando agora (boca mexendo)
var _interior: bool = false            # construção: cenário trocado para o salão
var _bld: Dictionary = {}              # BUILDINGS[evento] da construção desta cena
var _path_tiles: Array = []            # casas de chão trocadas (caminho de lajotas): [casa, textura]
var _ambient_t: float = 0.0
var biome: String = "floresta"
var _event_id: String = ""
var _storm: bool = false               # tempestade de areia passando pela cena
var _storm_k: float = 1.0              # força da tempestade (a de Tempestade de Areia cresce na chegada)
var _storm_front: float = -99999.0     # x na tela da frente da parede de areia (-99999: sem frente)
var _mural_hi: int = -1                # entalhe da parede iluminado (módulo da parede do fundo)
var _mural_zoom: int = -1              # entalhe mostrado de perto, por cima da cena
var _mural_zoom_a: float = 0.0
var _choice: String = ""               # última escolha (alguns desfechos dependem dela)
var _lava_rows: Array = []             # fileiras de lava atravessando a cena (pedras no rio)
# Mar da Costa à direita da cena (ver "mar da Costa" mais abaixo): a maré vai e volta.
var _sea: Dictionary = {}
var _jet_t: float = 2.0                # gêiser: tempo até o próximo jato
var _tex: Dictionary = {}

var ui: CanvasLayer
var box: PanelContainer
var portrait: TextureRect
var continue_btn: Button
var name_plate: Label
var text_label: Label

var choices_row: HBoxContainer
var footer: HBoxContainer              # o EventView pendura aqui o botão de seguir/lutar
var preview_anchor: CenterContainer    # o EventView pendura aqui as cartas/Leis ganhas
var _flash: ColorRect
var _full_text: String = ""
var _shown: float = 0.0
var _typing: bool = false
var _waiting: bool = false
var _voice_t: float = 0.0

static func supports(event: Dictionary) -> bool:
	return SCRIPTS.has(String(event.get("id", ""))) and BIOMES.has(String(event.get("biome", "floresta")))

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_scenery()
	_build_ui()
	# a peça do jogador começa fora da tela, embaixo à esquerda
	_add_actor("player", PieceSkin.player_marked_texture(), Vector2i(-6, 6), true)

func _tx(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex[path]

func cell_pos(c: Vector2i) -> Vector2:
	return Vector2(c) * CELL

func _add_actor(id: String, tex: Texture2D, cell: Vector2i, piece: bool, flat: bool = false) -> void:
	actors[id] = {"id": id, "tex": tex, "pos": cell_pos(cell), "z": 0.0, "scale": 1.0, "alpha": 1.0, "piece": piece, "flat": flat,
		"shake": Vector2.ZERO, "emote": "", "emote_t": 0.0, "flip": false}

# Sprite de cena com quadros extras: `<nome>_fala.png` (boca aberta enquanto fala) e
# `<nome>_2.png` (segundo quadro em loop: fogo, poção, água).
func _add_scene_actor(id: String, sprite: String, cell: Vector2i, piece: bool, flat: bool = false) -> void:
	if sprite.begins_with("res://"):
		_add_actor(id, _tx(sprite), cell, piece, flat)
		actors[id]["sprite"] = sprite
		return
	if sprite.contains("/"):
		# peça de cenário do tabuleiro do bioma (ex.: "props/prop_09_monte_neve")
		var bdir: String = {"caldeira": CALDEIRA, "costa": COSTA, "arquivo": ARQUIVO}.get(biome, CUME)
		_add_actor(id, _tx(bdir + sprite + ".png"), cell, piece, flat)
		actors[id]["sprite"] = sprite
		return
	_add_actor(id, _tx(ART + sprite + ".png"), cell, piece, flat)
	var talk := _tx(ART + sprite + "_fala.png")
	if talk != null:
		actors[id]["talk"] = talk
	actors[id]["sprite"] = sprite
	var f2 := _tx(ART + sprite + "_2.png")
	if f2 != null and not (sprite in NO_LOOP):
		var fr: Array = [actors[id]["tex"], f2]
		var f3 := _tx(ART + sprite + "_3.png")
		if f3 != null:
			fr.append(f3)
		actors[id]["frames"] = fr
		actors[id]["fp"] = 0.34

# Moedas soltas espalhadas em volta da base do cofre: mais juntas perto dele e
# rareando para fora, algumas em montinhos, nenhuma no caminho da peça.
func _scatter_coins(center: Vector2) -> void:
	var tex := _tx(ART + "coin.png")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	var base: Vector2 = center + Vector2(0, CELL * 0.12)
	var n: int = 0
	var tries: int = 0
	while n < 22 and tries < 300:
		tries += 1
		var ang: float = rng.randf() * TAU
		var r: float = lerpf(0.6, 2.0, pow(rng.randf(), 0.9))
		var off := Vector2(cos(ang) * r * CELL * 0.95, sin(ang) * r * CELL * 0.5)
		if off.y < -CELL * 0.18 and absf(off.x) < CELL * 0.55:
			continue   # escondida atrás do cofre
		var p: Vector2 = base + off
		var path_d: float = absf(p.x + p.y) / sqrt(2.0)
		if path_d < CELL * 0.45 and p.y > 0.0:
			continue   # no caminho por onde a peça chega
		var id: String = "coin%d" % n
		_add_actor(id, tex, Vector2i.ZERO, false, true)
		actors[id]["pos"] = p.round()
		n += 1
		# às vezes um montinho: uma segunda moeda quase em cima
		if rng.randf() < 0.3 and n < 22:
			var id2: String = "coin%d" % n
			_add_actor(id2, tex, Vector2i.ZERO, false, true)
			actors[id2]["pos"] = (p + Vector2(rng.randf_range(-9, 9), -6)).round()
			n += 1

# Textura do ator neste instante (quadro animado / boca aberta).
func _actor_tex(a: Dictionary) -> Texture2D:
	var t: Texture2D = a["tex"]
	if a.has("frames"):
		var fr: Array = a["frames"]
		t = fr[int(_t / float(a["fp"])) % fr.size()]
	if a.has("talk") and _talker == String(a.get("id", "")) and _typing and int(_t * 9.0) % 2 == 1:
		t = a["talk"]
	return t

# ------------------------------------------------------------------ cenário ----

func _load_list(base: String, names: Array) -> Array:
	var out: Array = []
	for n in names:
		var t := _tx(base + String(n) + ".png")
		if t != null:
			out.append(t)
	return out

func _build_scenery(keep_free: Rect2i = Rect2i()) -> void:
	_props.clear()
	_clutter.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var trees: Array = []
	var bushes: Array = []
	var small: Array = []
	var tree_k: float = 0.34
	var bush_k: float = 0.5
	var small_k: float = 0.6
	match biome:
		"deserto":
			var mono: Array = []
			for i in range(1, 15):
				mono.append("monolitos/monolito_%d_chao_%s" % [i, "claro" if i % 2 == 1 else "escuro"])
			trees = _load_list(DESERT, mono) + _load_list(DESERT, ["torres/torre_enterrada_1_chao_claro", "torres/torre_enterrada_2_chao_escuro",
				"torres/torre_enterrada_3_chao_claro", "torres/torre_enterrada_4_chao_escuro", "torres/torre_enterrada_5_chao_escuro", "torres/torre_enterrada_6_chao_claro"])
			bushes = _load_list(DESERT, ["ruinas/coluna_quebrada_chao_claro", "ruinas/laje_inclinada_chao_escuro", "ruinas/bloco_de_ruina", "pedras/pedra_grande_2",
				"pedras/pedra_grande_3", "pedras/rochas_grupo", "vegetacao/arbusto_1_chao_escuro", "vegetacao/arbusto_4_chao_claro", "vegetacao/tufo_seco_alto", "vegetacao/cacto_mini"])
			small = _load_list(DESERT, ["vegetacao/tufo_seco_1", "vegetacao/tufo_seco_2", "vegetacao/capim_ralo", "vegetacao/flor_do_deserto", "vegetacao/ondinha_de_areia",
				"pedras/seixos", "pedras/pedrinha", "pedras/pedra_media_1", "ossos_e_restos/osso", "ossos_e_restos/cranio_pequeno", "ossos_e_restos/caco_de_vaso",
				"ossos_e_restos/escaravelho", "poeira/areia_soprada_1", "poeira/areia_soprada_2", "folhas/folha_seca_1", "ruinas/hieroglifo_no_chao"])
			tree_k = 0.16
		"mina":
			var cr: Array = []
			for n in ["1_violeta_alto", "2_violeta_largo", "3_gelo_pequeno", "4_gelo_alto", "5_esmeralda", "6_misto"]:
				cr.append("tabuleiro/cristais/cristal_%s_clara" % n)
				cr.append("tabuleiro/cristais/cristal_%s_escura" % n)
			trees = _load_list(MINE, cr)
			bushes = _load_list(MINE, ["gruta/rocha_solta_4", "gruta/rocha_solta_3", "tabuleiro/cristais/cristal_3_gelo_pequeno_clara", "tabuleiro/cristais/cristal_5_esmeralda_escura"])
			small = _load_list(MINE, ["gruta/rocha_solta_1", "gruta/rocha_solta_2", "gruta/rocha_solta_3"])
			tree_k = 0.22
		"cume":
			var pin: Array = []
			for n in ["pinheiros/pinheiro_1_alto_fino", "pinheiros/pinheiro_2_largo_baixo", "pinheiros/pinheiro_3_torto_vento", "pinheiros/pinheiro_4_jovem",
					"pinheiros/pinheiro_5_seco_gelo", "pinheiros/pinheiro_6_dupla", "totens/totem_1_alta_reta", "totens/totem_2_torta_vento", "totens/totem_4_bandeira"]:
				pin.append(n + "_clara")
				pin.append(n + "_escura")
			trees = _load_list(CUME, pin)
			bushes = _load_list(CUME, ["gelo/gelo_1_cubo_rachado_clara", "gelo/gelo_2_tres_pontas_escura", "gelo/gelo_3_ponta_alta_clara", "gelo/gelo_5_estalagmite_torta_escura",
				"gelo/gelo_6_meio_derretido_clara", "props/prop_07_rocha_grande_neve", "props/prop_08_duas_rochas", "props/prop_09_monte_neve", "props/prop_11_pedra_veio_gelo",
				"totens/totem_3_caida_clara"])
			small = _load_list(CUME, ["miudezas/02_floco_3x3", "miudezas/03_floco_5x5", "miudezas/05_caco_gelo_3x3", "miudezas/06_caco_gelo_4x3", "miudezas/07_neve_soprada_10x6",
				"miudezas/08_neve_soprada_8x5", "miudezas/09_neve_soprada_6x4", "miudezas/12_montinho_neve", "miudezas/13_montinho_gelo", "miudezas/14_capim_congelado",
				"miudezas/11_pegada", "props/prop_10_monte_neve_vento", "props/prop_12_lasca_gelo_deitada"])
			tree_k = 0.16
			bush_k = 0.16
			small_k = 0.28
		"caldeira":
			var bas: Array = []
			for n in ["basalto/basalto_1_tres_colunas", "basalto/basalto_2_alta_fina", "basalto/basalto_5_fresta_lava", "basalto/basalto_6_cinza_topo",
					"chamines/chamine_2_alta_rachada", "chamines/chamine_3_dupla"]:
				bas.append(n + "_clara")
				bas.append(n + "_escura")
			trees = _load_list(CALDEIRA, bas)
			bushes = _load_list(CALDEIRA, ["basalto/basalto_3_grupo_baixo_clara", "basalto/basalto_4_partida_caida_escura", "chamines/chamine_1_pequena_redonda_clara",
				"chamines/chamine_4_apagada_escura", "props/prop_7_obsidiana", "props/prop_11_rocha_veio_lava", "props2/prop_1_braseiro_escura", "props2/prop_4_monte_carvao",
				"props2/prop_13_fumarola_baixa", "props/prop_3_coroas_rejeitadas"])
			small = _load_list(CALDEIRA, ["miudezas/02_brasa_3x3", "miudezas/03_brasa_4x3", "miudezas/05_brasa_apagando_3x3", "miudezas/08_floco_cinza_4x3",
				"miudezas/09_cinza_soprada_10x6", "miudezas/10_cinza_soprada_8x5", "miudezas/13_escoria_4x3", "miudezas/14_lasca_obsidiana_5x3", "miudezas/33_carvao_4x3",
				"miudezas/36_rachadinha_8x4", "miudezas/37_rachadinha_10x5", "miudezas/38_poca_lava_6x4", "miudezas/19_pepita_ouro_3x2", "props/prop_12_cinza_brasa",
				"props/prop_8_pedra_pomes", "props/prop_10_escorrida_lava"])
			tree_k = 0.16
			bush_k = 0.2
			small_k = 0.34
		"costa":
			var palms: Array = []
			for n in ["palmeiras/palmeira_1_alta_reta", "palmeiras/palmeira_2_inclinada_vento", "palmeiras/palmeira_3_baixa_larga", "palmeiras/palmeira_4_com_cocos",
					"palmeiras/palmeira_5_jovem", "palmeiras/palmeira_6_seca", "rochas/rocha_1_grande_redonda", "rochas/rocha_3_pontuda"]:
				palms.append(n + "_clara")
				palms.append(n + "_escura")
			trees = _load_list(COSTA, palms)
			bushes = _load_list(COSTA, ["rochas/rocha_2_duas_juntas_clara", "rochas/rocha_4_poca_estrela_escura", "rochas/rocha_6_alga_pendurada_clara",
				"postes/poste_1_corda_clara", "postes/poste_3_quebrado_escura", "props/prop_7_duna_pequena", "props/prop_8_monte_conchas", "props/prop_11_tronco_sal",
				"props/prop_10_capim_praia"])
			small = _load_list(COSTA, ["miudezas/04_conchinha_coral", "miudezas/05_conchinha_creme", "miudezas/06_conchinha_espiral", "miudezas/07_estrela_mar",
				"miudezas/08_areia_soprada_10x6", "miudezas/09_areia_soprada_8x5", "miudezas/11_pegadas_par", "miudezas/13_marca_onda", "miudezas/14_bolha_espuma_3x3",
				"miudezas/16_pedaco_rede", "miudezas/17_pena_gaivota", "miudezas/19_vidro_mar_2x2", "miudezas/20_vidro_mar_3x2", "props/prop_12_macao_algas", "props/prop_9_concha_espiral"])
			tree_k = 0.14
			bush_k = 0.16
			small_k = 0.3
		"arquivo":
			var shelves: Array = []
			for n in ["estantes/estante_1_cheia", "estantes/estante_2_torta", "estantes/estante_3_vao_vazio", "estantes/estante_4_alta_escada", "estantes/estante_6_teia",
					"relogios/relogio_1_reto", "relogios/relogio_4_engrenagens", "moveis/movel_7_esfera_armilar"]:
				shelves.append(n + "_clara")
				shelves.append(n + "_escura")
			trees = _load_list(ARQUIVO, shelves)
			bushes = _load_list(ARQUIVO, ["livros/livros_1_pilha_alta_clara", "livros/livros_2_pilha_aberto_escura", "livros/livros_5_globo_clara", "livros/livros_6_carrinho_escura",
				"moveis/movel_1_poltrona_clara", "moveis/movel_2_fichario_escura", "moveis/movel_5_cesto_pergaminhos_clara", "moveis/movel_8_caixas_arquivo_escura",
				"props/prop_7_monte_paginas", "props/prop_1_castical_vela"])
			small = _load_list(ARQUIVO, ["miudezas/02_poeira_2x2", "miudezas/07_engrenagem_4x4", "miudezas/08_engrenagem_5x5", "miudezas/10_parafuso", "miudezas/11_mola",
				"miudezas/12_pagina_rasgada", "miudezas/13_cantinho_dobrado", "miudezas/14_rabisco_1", "miudezas/17_pena_pequena", "miudezas/21_tachinha",
				"miudezas/23_lasca_lacre", "miudezas/29_mancha_cha", "props/prop_8_pagina_voando", "props/prop_9_livro_caido", "props/prop_5_engrenagem_caida"])
			tree_k = 0.16
			bush_k = 0.18
			small_k = 0.32
		_:
			for i in range(1, 15):
				var t := _tx(FOREST + "arvores/arvore_copa_%d.png" % i)
				if t != null:
					trees.append(t)
			bushes = _load_list(FOREST, ["arvores/arbusto_1", "arvores/arbusto_3", "arvores/arbusto_5", "arvores/arbusto_7", "vegetacao/moita_grande", "vegetacao/samambaia_grande", "vegetacao/moita_frutos"])
			small = _load_list(FOREST, ["pedras/pedra_grande", "pedras/rochas_grupo", "pedras/pedra_musgo", "madeira/tronco_caido", "madeira/toco_em_pe", "madeira/tora_deitada",
				"cogumelos/cogumelos_duplo", "vegetacao/flor_branca", "vegetacao/flor_vermelha", "vegetacao/tufo_grama_escuro_alto", "vegetacao/trevo", "folhas/folhas_mistas", "pedras/seixos"])
	# A clareira da cena (em volta da casa 0,0 e o caminho por onde a peça entra) fica livre.
	for cy in range(-9, 8):
		for cx in range(-14, 15):
			var c := Vector2i(cx, cy)
			var d: float = Vector2(float(cx) * 0.8, float(cy)).length()
			var on_path: bool = absi(cx + cy) <= 1 and cx <= 0 and cy >= 0
			if on_path or (keep_free.size != Vector2i.ZERO and keep_free.has_point(c)):
				continue
			var p: Vector2 = cell_pos(c) + Vector2(rng.randf_range(-20.0, 20.0), rng.randf_range(-14.0, 18.0))
			var r: float = rng.randf()
			if d > 4.2 and not trees.is_empty() and r < tree_k + 0.03 * (d - 4.2):
				_props.append([trees[rng.randi() % trees.size()], p + Vector2(0, CELL * 0.4), rng.randf() < 0.5])
			elif d > 3.0 and not bushes.is_empty() and r < bush_k:
				_props.append([bushes[rng.randi() % bushes.size()], p + Vector2(0, CELL * 0.25), rng.randf() < 0.5])
			elif d > 1.8 and not small.is_empty() and r < small_k:
				_clutter.append([small[rng.randi() % small.size()], p])
	_props.sort_custom(func(a, b): return a[1].y < b[1].y)

# --------------------------------------------------------------------- UI ----

func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 69
	add_child(ui)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.modulate.a = 0.0
	ui.add_child(_flash)

	preview_anchor = CenterContainer.new()
	preview_anchor.position = Vector2(500, 150)
	preview_anchor.size = Vector2(1380, 620)
	preview_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(preview_anchor)

	# A MESMA caixa de diálogo do tutorial (painel de personagem + retrato + nome + texto +
	# botão CONTINUAR), tingida com a cor de quem fala.
	box = PanelContainer.new()
	box.position = BOX_RECT.position
	box.size = BOX_RECT.size
	box.add_theme_stylebox_override("panel", TutorialGuideView._char_panel(NARRATOR_TINT, 22))
	box.visible = false
	ui.add_child(box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	box.add_child(h)
	portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(136, 136)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	h.add_child(portrait)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	h.add_child(v)
	name_plate = Label.new()
	name_plate.add_theme_font_size_override("font_size", 30)
	v.add_child(name_plate)
	text_label = Label.new()
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	text_label.custom_minimum_size = Vector2(TEXT_W, 104.0)
	text_label.add_theme_font_size_override("font_size", 36)
	text_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.97))
	text_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	v.add_child(text_label)
	choices_row = HBoxContainer.new()
	choices_row.add_theme_constant_override("separation", 12)
	choices_row.visible = false
	v.add_child(choices_row)
	footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	v.add_child(footer)
	continue_btn = Button.new()
	continue_btn.text = "CONTINUAR"
	continue_btn.custom_minimum_size = Vector2(260, 56)
	continue_btn.add_theme_font_size_override("font_size", 26)
	PixelUI.skin_button(continue_btn, Color(0.4, 0.85, 0.45), "", "icone_confirmar")
	continue_btn.pressed.connect(_on_continue)
	continue_btn.visible = false
	footer.add_child(continue_btn)

	skip_btn = Button.new()
	skip_btn.text = "PULAR CENA"
	skip_btn.tooltip_text = "Você já viu este evento: vai direto para a escolha"
	skip_btn.custom_minimum_size = Vector2(250, 52)
	skip_btn.add_theme_font_size_override("font_size", 24)
	PixelUI.skin_button(skip_btn, Color(0.75, 0.62, 1.0), "", "icone_mapa")
	skip_btn.position = BOX_RECT.position + Vector2(BOX_RECT.size.x - 262, -66)
	skip_btn.pressed.connect(skip_intro)
	skip_btn.visible = false
	ui.add_child(skip_btn)

func _on_continue() -> void:
	if _typing:
		_typing = false
		text_label.visible_characters = -1
		return
	if _waiting:
		advanced.emit()

# ---------------------------------------------------------------- desenho ----

func _w2s(p: Vector2) -> Vector2:
	return (focus + p - cam).round()

func _process(delta: float) -> void:
	_t += delta
	# texto letra a letra
	if _typing:
		_shown += delta * 95.0
		var n: int = int(_shown)
		if n >= _full_text.length():
			n = _full_text.length()
			_typing = false
		text_label.visible_characters = n
		_voice_t -= delta
		if _voice_t <= 0.0 and _typing:
			_voice_t = 0.07
			Sfx.play("voz_guia", -6.0)
	if _talker != "" and actors.has(_talker):
		portrait.texture = _actor_tex(actors[_talker])
	if _interior and not skip:
		_library_ambient(delta)
	elif not skip and (_storm or biome in ["mina", "cume", "caldeira"]):
		_biome_ambient(delta)
	if not skip and actors.has("jet"):
		_geyser_tick(delta)
	for id in actors:
		var a: Dictionary = actors[id]
		if float(a["emote_t"]) > 0.0:
			a["emote_t"] = float(a["emote_t"]) - delta
	for i in range(_parts.size() - 1, -1, -1):
		var p: Dictionary = _parts[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			_parts.remove_at(i)
			continue
		p["vel"] = (p["vel"] as Vector2) + Vector2(0, float(p["grav"])) * delta
		p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
	queue_redraw()

func _draw() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var off: Vector2 = _w2s(-ORIGIN_TILE * CELL)
	if _interior:
		_draw_room_floor(off)
		_draw_room_back()
	else:
		var bd: Dictionary = BIOMES.get(biome, BIOMES["floresta"])
		BoardSkin.draw_tiles(self, off, ROWS, COLS, CELL, Color.WHITE, Color.WHITE, String(bd["skin"]))
		for pt in _path_tiles:
			draw_texture_rect(pt[1], Rect2(_w2s(cell_pos(pt[0]) - Vector2(CELL, CELL) / 2.0), Vector2(CELL, CELL)), false)
		if not _lava_rows.is_empty():
			_draw_lava_rows()
		if not _sea.is_empty():
			_draw_sea_floor()
		# sombra do bioma sobre o tabuleiro (mata, sol, escuro da mina)
		draw_rect(Rect2(Vector2.ZERO, vp), bd["shade"])
		if _storm:
			draw_rect(Rect2(Vector2.ZERO, vp), Color(0.8, 0.56, 0.28, (0.05 + 0.02 * sin(_t * 1.7)) * lerpf(0.4, 2.2, _storm_k)))
	for c in _clutter:
		var ct: Texture2D = c[0]
		var csz: Vector2 = ct.get_size() * PXS
		draw_texture_rect(ct, Rect2(_w2s(c[1]) - csz / 2.0, csz), false)
	# cenário e atores, ordenados pela altura na tela (quem está mais embaixo fica na frente)
	var items: Array = []
	for pr in _props:
		items.append([float(pr[1].y), 0, pr])
	var over: Array = []
	for id in actors:
		var a: Dictionary = actors[id]
		if a.get("flat", false):
			_draw_actor(a)   # coisas no chão ficam por baixo de tudo
			continue
		if a.get("over", false):
			over.append(a)   # entrando pela porta: por cima da fachada
			continue
		items.append([float((a["pos"] as Vector2).y) + (CELL * 0.3 if a["piece"] else CELL * 0.36), 1, a])
	items.sort_custom(func(x, y): return x[0] < y[0])
	for it in items:
		if it[1] == 0:
			var pr2: Array = it[2]
			var t: Texture2D = pr2[0]
			var sz: Vector2 = t.get_size() * PXS
			var foot: Vector2 = _w2s(pr2[1])
			var sway: float = roundf(sin(_t * 0.9 + foot.x * 0.01) * 1.0) * PXS if sz.y > 90.0 else 0.0
			draw_rect(Rect2(foot + Vector2(-sz.x * 0.3, -6.0), Vector2(sz.x * 0.6, 9.0)), Color(0.04, 0.03, 0.05, 0.28))
			var rect := Rect2(foot + Vector2(-sz.x / 2.0 + sway * 0.0, -sz.y), sz)
			if pr2[2]:
				draw_texture_rect(t, Rect2(rect.position + Vector2(rect.size.x, 0), Vector2(-rect.size.x, rect.size.y)), false)
			else:
				draw_texture_rect(t, rect, false)
		else:
			_draw_actor(it[2])
			if not _sea.is_empty() and not _interior and _sea_wet(it[2]["pos"]):
				_draw_sea_veil(it[2])   # dentro d'água: o raso passa por cima
	for a4 in over:
		_draw_actor(a4)
	if _interior:
		_draw_room_front()
	for p in _parts:
		var a2: float = clampf(float(p["life"]) / maxf(float(p["max"]), 0.01) * 2.0, 0.0, 1.0)
		var pp: Vector2 = _w2s(p["pos"])
		if p["tex"] != null:
			var pt: Texture2D = p["tex"]
			var psz: Vector2 = pt.get_size() * PXS
			draw_texture_rect(pt, Rect2(pp - psz / 2.0, psz), false, Color(1, 1, 1, a2))
		else:
			var col: Color = p["col"]
			col.a *= a2
			var s: float = float(p["size"])
			var w: float = float(p.get("w", s))   # rajada de areia: risco comprido
			draw_rect(Rect2((pp - Vector2(w, s) / 2.0).round(), Vector2(w, s)), col)
	# balões de reação
	for id in actors:
		var a3: Dictionary = actors[id]
		if float(a3["emote_t"]) > 0.0 and String(a3["emote"]) != "":
			_draw_emote(a3)
	if _storm and not _interior:
		_draw_storm(vp)
	if _interior and _mural_zoom >= 0 and _mural_zoom_a > 0.01:
		_draw_mural_closeup()
	# bordas escuras + faixas de cinema
	for k in range(6):
		var w: float = 34.0
		var al: float = 0.34 * (1.0 - float(k) / 6.0)
		draw_rect(Rect2(float(k) * w, 0, w, vp.y), Color(0.02, 0.03, 0.03, al))
		draw_rect(Rect2(vp.x - float(k + 1) * w, 0, w, vp.y), Color(0.02, 0.03, 0.03, al))
	draw_rect(Rect2(0, 0, vp.x, BAR_H), Color(0.02, 0.02, 0.03))
	draw_rect(Rect2(0, vp.y - BAR_H * 0.4, vp.x, BAR_H * 0.4), Color(0.02, 0.02, 0.03))
	if title != "":
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(500, 46), Loc.t(title), HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1.0, 0.85, 0.35))

func _draw_actor(a: Dictionary) -> void:
	var t: Texture2D = _actor_tex(a)
	if t == null or float(a["alpha"]) <= 0.01:
		return
	var sc: float = float(a["scale"])
	var sz: Vector2 = t.get_size() * PXS * sc
	var base: Vector2 = _w2s(a["pos"]) + (a["shake"] as Vector2)
	var z: float = float(a["z"])
	var col: Color = a.get("tint", Color.WHITE)
	col.a *= float(a["alpha"])
	if a.get("flat", false):
		draw_texture_rect(t, Rect2((base - sz / 2.0).round(), sz), false, col)
	elif a["piece"]:
		# o DISCO fica centrado na casa: o que passa da peça (chapéu da bruxa, vela do
		# monge, capuz) sobe para cima, em vez de empurrar o disco para baixo
		var disc: float = sz.x / 2.0
		draw_texture_rect(t, Rect2((base + Vector2(-sz.x / 2.0, disc - sz.y - z)).round(), sz), false, col)
	else:
		var foot: Vector2 = base + Vector2(0, CELL * 0.36)
		var tl: Vector2 = (foot + Vector2(-sz.x / 2.0, -sz.y - z)).round()
		draw_texture_rect(t, Rect2(tl, sz), false, col)
		# camadas por cima do sprite (porta abrindo, luz da porta): [textura, deslocamento em px nativos]
		for ov in a.get("overlays", []):
			if ov[0] != null:
				var ot: Texture2D = ov[0]
				draw_texture_rect(ot, Rect2(tl + (ov[1] as Vector2) * PXS * sc, ot.get_size() * PXS * sc), false, col)
		# Altar de Espelho: no lugar do reflexo, olhos (primeira aparição do chefe final)
		if a.has("mirror") and a["mirror"].get("eyes", false):
			_draw_mirror_eyes(a, tl, sc)
		# espelho: o reflexo da peça do jogador dentro da face lisa
		elif a.has("mirror") and actors.has("player"):
			var m: Dictionary = a["mirror"]
			var pl: Dictionary = actors["player"]
			var pt2: Texture2D = pl["tex"]
			var rs: float = float(m["size"]) * PXS * sc
			var par: float = clampf(((pl["pos"] as Vector2).x - (a["pos"] as Vector2).x) * 0.05, -rs * 0.2, rs * 0.2)
			var rc: Vector2 = tl + (m["center"] as Vector2) * PXS * sc + Vector2(-par, float(m.get("lag", 0.0)))
			var mc: Color = m["tint"]
			mc.a *= float(pl["alpha"]) * float(a["alpha"])
			draw_texture_rect(pt2, Rect2((rc - Vector2(rs, rs) / 2.0).round(), Vector2(rs, rs)), false, mc)

# Altar de Espelho: um olho enorme na face escura do espelho (primeira aparição do
# chefe final). Quadros de 22x30 que cobrem a face lisa (canto em px nativos 7,6):
# a pupila segue a peça do jogador e o olho pisca de vez em quando.
const MIRROR_FACE_OFF := Vector2(7, 6)
const BLINK_EVERY: float = 4.6
func _draw_mirror_eyes(a: Dictionary, tl: Vector2, sc: float) -> void:
	var u: float = PXS * sc
	var al: float = float(a["alpha"])
	var frame: String = "mirror_olho"
	if actors.has("player"):
		var dx: float = (actors["player"]["pos"] as Vector2).x - (a["pos"] as Vector2).x
		if dx < -CELL * 0.6:
			frame = "mirror_olho_esq"
		elif dx > CELL * 0.6:
			frame = "mirror_olho_dir"
	# piscada: meio, fechado, meio (o resto do tempo, aberto)
	var bt: float = fmod(_t + 1.3, BLINK_EVERY)
	if bt < 0.06 or (bt >= 0.18 and bt < 0.24):
		frame = "mirror_olho_meio"
	elif bt < 0.18:
		frame = "mirror_olho_fechado"
	var tex: Texture2D = _tx(ART + frame + ".png")
	if tex == null:
		return
	var breathe: float = 0.92 + 0.08 * sin(_t * 1.4)   # a escuridão respira de leve
	draw_texture_rect(tex, Rect2((tl + MIRROR_FACE_OFF * u).round(), (tex.get_size() * u).round()), false, Color(breathe, breathe, breathe, al))


func _draw_emote(a: Dictionary) -> void:
	var txt: String = a["emote"]
	var font: Font = ThemeDB.fallback_font
	var tsz: Vector2 = (a["tex"] as Texture2D).get_size() * PXS * float(a["scale"])
	var top: float = maxf(CELL * 0.62, tsz.y - tsz.x / 2.0 + 14.0) if a["piece"] else (tsz.y - CELL * 0.3)
	var pop: float = clampf((0.9 - float(a["emote_t"])) * 8.0, 0.0, 1.0) if float(a["emote_t"]) > 0.6 else 1.0
	var c: Vector2 = _w2s(a["pos"]) + Vector2(0, -top - 26.0 - 6.0 * pop - float(a["z"]))
	var w: float = maxf(44.0, 20.0 + float(txt.length()) * 20.0)
	var r := Rect2(c - Vector2(w / 2.0, 22.0), Vector2(w, 44.0))
	# balão nas cores do jogo: fundo ameixa, borda creme, texto dourado/creme
	var edge := Color(0.89, 0.85, 0.74)
	var fill := Color(0.18, 0.13, 0.17)
	draw_rect(r.grow(3.0), edge)
	draw_rect(r, fill)
	draw_rect(Rect2(c + Vector2(-6.0, 25.0), Vector2(12.0, 3.0)), edge)
	draw_rect(Rect2(c + Vector2(-3.0, 28.0), Vector2(6.0, 3.0)), edge)
	draw_rect(Rect2(c + Vector2(-3.0, 22.0), Vector2(6.0, 3.0)), fill)
	var col := Color(1.0, 0.8, 0.32) if txt == "!" else edge
	draw_string(font, c + Vector2(-w / 2.0, 12.0), Loc.t(txt), HORIZONTAL_ALIGNMENT_CENTER, w, 34, col)

# ------------------------------------------------------------- animações ----

func _wait(sec: float) -> void:
	if skip:
		return
	await get_tree().create_timer(sec).timeout

# Salto de uma casa (como a peça anda no tabuleiro): arco para cima e poeirinha na chegada.
func hop_to(id: String, cell: Vector2i, dur: float = 0.26, height: float = 46.0) -> void:
	if not actors.has(id):
		return
	var a: Dictionary = actors[id]
	var to: Vector2 = cell_pos(cell)
	if skip:
		a["pos"] = to
		return
	var from: Vector2 = a["pos"]
	var tw := create_tween()
	tw.tween_method(func(k: float):
		a["pos"] = from.lerp(to, k)
		a["z"] = sin(k * PI) * height, 0.0, 1.0, dur)
	await tw.finished
	a["z"] = 0.0
	Sfx.play("salto", -8.0)
	_dust(to + Vector2(0, CELL * 0.3), 5)

func walk(id: String, cells: Array) -> void:
	for c in cells:
		await hop_to(id, c)
		await _wait(0.05)

# Pulinho no lugar (falar, reagir).
func bump(id: String, height: float = 22.0) -> void:
	if skip or not actors.has(id):
		return
	var a: Dictionary = actors[id]
	var tw := create_tween()
	tw.tween_method(func(k: float): a["z"] = sin(k * PI) * height, 0.0, 1.0, 0.2)
	await tw.finished
	a["z"] = 0.0

func shake(id: String, amp: float = 6.0, dur: float = 0.5) -> void:
	if skip or not actors.has(id):
		return
	var a: Dictionary = actors[id]
	var tw := create_tween()
	var n: int = int(dur / 0.04)
	for i in range(n):
		tw.tween_callback(func(): a["shake"] = Vector2(randf_range(-amp, amp), randf_range(-amp * 0.4, amp * 0.4)))
		tw.tween_interval(0.04)
	await tw.finished
	a["shake"] = Vector2.ZERO

func emote(id: String, txt: String, dur: float = 1.0) -> void:
	if actors.has(id):
		actors[id]["emote"] = txt
		actors[id]["emote_t"] = dur

func cam_to(to: Vector2, dur: float) -> void:
	if skip:
		cam = to
		return
	create_tween().tween_property(self, "cam", to, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func flash(col: Color, peak: float = 0.4, dur: float = 0.6) -> void:
	if skip:
		return
	_flash.color = col
	var tw := create_tween()
	tw.tween_property(_flash, "modulate:a", peak, 0.06)
	tw.tween_property(_flash, "modulate:a", 0.0, dur)

func _dust(at: Vector2, n: int) -> void:
	for i in range(n):
		_parts.append({"pos": at + Vector2(randf_range(-14, 14), 0), "vel": Vector2(randf_range(-50, 50), randf_range(-50, -10)), "life": 0.35, "max": 0.35,
			"tex": null, "col": Color(0.85, 0.78, 0.62, 0.7), "size": PXS * 2.0, "grav": 60.0})

func coins(at: Vector2, n: int, to_player: bool = true) -> void:
	var ct := _tx(ART + "coin.png")
	for i in range(n):
		var v := Vector2(randf_range(-170, 170), randf_range(-420, -220))
		if to_player and actors.has("player"):
			v.x += ((actors["player"]["pos"] as Vector2).x - at.x) * 0.9
		_parts.append({"pos": at + Vector2(randf_range(-10, 10), -20), "vel": v, "life": randf_range(0.7, 1.1), "max": 1.0, "tex": ct, "col": Color.WHITE, "size": 0.0, "grav": 900.0})
	if n > 0:
		Sfx.play("moeda_pousa", -4.0)

func sparkles(at: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		var ang: float = randf() * TAU
		_parts.append({"pos": at + Vector2(randf_range(-20, 20), randf_range(-30, 10)), "vel": Vector2(cos(ang), sin(ang)) * randf_range(40, 190) + Vector2(0, -60),
			"life": randf_range(0.5, 1.1), "max": 1.0, "tex": null, "col": col.lerp(Color.WHITE, randf() * 0.5), "size": PXS * float(1 + randi() % 2), "grav": -30.0})

# ------------------------------------------------------------- diálogos ----

func _set_text(who: String, text: String) -> void:
	box.visible = true
	var sp: Array = SPEAKERS.get(who, [])
	var sid: String = _speaker_actor(who)
	_talker = sid if not sp.is_empty() and actors.has(sid) else ""
	if sp.is_empty():
		# narração: caixa neutra, com o retrato do que está em cena
		name_plate.add_theme_color_override("font_color", Color(0.78, 0.84, 0.95))
		box.add_theme_stylebox_override("panel", TutorialGuideView._char_panel(NARRATOR_TINT, 22))
		# o narrador não "é" ninguém: com personagem em cena, a caixa fica sem retrato
		# (senão parece que o personagem está falando); com objeto, mostra o objeto
		var show_obj: bool = actors.has(_target) and _target != "npc"
		portrait.texture = actors[_target]["tex"] if show_obj else null
		portrait.visible = show_obj
		# sem o título do evento (ex.: "BRUXA DA CLAREIRA") em cima da narração, que soava como o nome de quem fala
		name_plate.text = title if show_obj else ""
	else:
		name_plate.text = sp[0]
		name_plate.add_theme_color_override("font_color", sp[1])
		box.add_theme_stylebox_override("panel", TutorialGuideView._char_panel(sp[2], 22))
		portrait.texture = actors[sid]["tex"] if actors.has(sid) else null
		portrait.visible = actors.has(sid)
	text_label.remove_theme_color_override("font_color")
	text_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.97))
	text_label.custom_minimum_size.y = 104.0
	_full_text = text
	text_label.text = text
	_shown = 0.0
	text_label.visible_characters = -1 if skip else 0
	_typing = not skip

# Mostra uma fala e espera o clique.
func say(who: String, text: String) -> void:
	choices_row.visible = false
	_set_text(who, text)
	if skip:
		return
	_waiting = true
	continue_btn.visible = true
	await advanced
	_waiting = false
	continue_btn.visible = false

# Mostra um texto sem esperar clique (desfecho: o botão de seguir aparece ao lado).
func narrate(text: String, col: Color = Color(0.78, 0.82, 0.9)) -> void:
	choices_row.visible = false
	continue_btn.visible = false
	_set_text("", text)
	text_label.add_theme_color_override("font_color", col)

func _unhandled_input(e: InputEvent) -> void:
	var press: bool = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) \
		or (e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_SPACE or e.keycode == KEY_ENTER))
	if not press:
		return
	if _typing:
		_typing = false
		text_label.visible_characters = -1
		return
	if _waiting:
		advanced.emit()

# Escolhas dentro da caixa de diálogo. `choices`: [{id, label, hint, enabled, color}].
func show_choices(prompt: String, choices: Array) -> void:
	_set_text("", prompt)
	_typing = false
	text_label.visible_characters = -1
	continue_btn.visible = false
	for ch in choices_row.get_children():
		ch.queue_free()
	var n: int = maxi(choices.size(), 1)
	var w: float = (TEXT_W - 12.0 * float(n - 1)) / float(n)
	for c in choices:
		var btn := Button.new()
		btn.text = "%s\n%s" % [c["label"], c["hint"]]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(w, 118)
		btn.add_theme_font_size_override("font_size", 22)
		PixelUI.skin_button(btn, c["color"])
		btn.disabled = not c["enabled"]
		var cid: String = c["id"]
		btn.pressed.connect(func():
			choices_row.visible = false
			choice_made.emit(cid))
		choices_row.add_child(btn)
	text_label.custom_minimum_size.y = 40.0
	choices_row.visible = true

# ------------------------------------------------------------- roteiro ----

# Abertura: a câmera vem de longe, a peça entra saltando em diagonal, os personagens falam.
func play_intro(event: Dictionary) -> void:
	var base_skip: bool = skip
	_intro_running = true
	skip_btn.visible = can_skip_intro and not skip
	await _play_intro(event)
	_intro_running = false
	skip_btn.visible = false
	skip = base_skip   # a escolha e o desfecho voltam a ser animados

# Pula o resto da abertura: tudo que ainda falta acontece na hora (skip), a fala
# atual termina e a espera pelo CONTINUAR é liberada.
func skip_intro() -> void:
	if not _intro_running:
		return
	Sfx.play("clique")
	skip = true
	skip_btn.visible = false
	_typing = false
	text_label.visible_characters = -1
	if _waiting:
		advanced.emit()

func _play_intro(event: Dictionary) -> void:
	var sc: Dictionary = SCRIPTS[String(event["id"])]
	_event_id = String(event["id"])
	var b: String = String(event.get("biome", "floresta"))
	# "free": retângulo de casas sem cenário em volta de objetos grandes (casco do naufrágio etc.)
	var free_r: Rect2i = sc.get("free", Rect2i())
	if b != biome or free_r.size != Vector2i.ZERO:
		biome = b
		_build_scenery(free_r)
	if BUILDINGS.has(String(event["id"])):
		_bld = BUILDINGS[String(event["id"])]
		await _library_intro(sc)
		return
	_target = String(sc["target"])
	for id in sc["actors"]:
		var d: Array = sc["actors"][id]
		_add_scene_actor(id, String(d[0]), d[1], d[2], d.size() > 3 and bool(d[3]))
		if d.size() > 4:
			actors[id]["scale"] = float(d[4])   # sprites que ocupam várias casas
	for sid in sc.get("slow", {}):
		if actors.has(sid):
			actors[sid]["fp"] = float(sc["slow"][sid])
	if sc.get("coins", false):
		_scatter_coins(actors[_target]["pos"])
	_setup_special(sc)
	if _event_id == "ore_cart" and actors.has("cart") and not skip:
		_cart_roll_in()   # o carrinho vem descendo o trilho de longe enquanto a peça chega
	cam = Vector2(-260, 190)
	cam_to(sc.get("cam", Vector2.ZERO), 2.4)   # cenas com coisas altas sobem a câmera
	await _wait(0.5)
	await walk("player", [Vector2i(-5, 5), Vector2i(-4, 4), Vector2i(-3, 3), Vector2i(-2, 2), Vector2i(-1, 1)])
	if _target == "npc":
		emote(_target, "!", 0.9)   # só personagens reagem com balão
		await bump(_target)
	else:
		emote("player", "?", 0.9)
	await _wait(0.35)
	for line in sc["lines"]:
		var who: String = line[0]
		if who != "" and actors.has(_speaker_actor(who)):
			bump(_speaker_actor(who), 12.0)
		await say(who, line[1])

# Carrinho desgovernado: entra pela esquerda do trilho, rápido, e vai perdendo
# velocidade até parar na frente da peça (quem segura é o freio, se alguém puxar).
func _cart_roll_in() -> void:
	var a: Dictionary = actors["cart"]
	var dest: Vector2 = a["pos"]
	var from: Vector2 = cell_pos(Vector2i(-12, -1))
	a["pos"] = from
	var tw := create_tween()
	tw.tween_method(func(k: float):
		a["pos"] = from.lerp(dest, k)
		a["shake"] = Vector2(0.0, sin(k * 120.0) * 2.0 * (1.0 - k)), 0.0, 1.0, 3.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished
	a["shake"] = Vector2.ZERO
	_dust(dest + Vector2(-CELL * 0.4, CELL * 0.3), 8)

# "Sair da frente": o carrinho volta a andar e some trilho abaixo.
func _cart_roll_away() -> void:
	var a: Dictionary = actors["cart"]
	var from: Vector2 = a["pos"]
	var to: Vector2 = cell_pos(Vector2i(12, -1))
	var tw := create_tween()
	tw.tween_method(func(k: float):
		a["pos"] = from.lerp(to, k)
		a["shake"] = Vector2(0.0, sin(k * 120.0) * 2.0), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished

# A ação da escolha. `luck`: a escolha depende de sorte (tem suspense antes do desfecho).
func play_choice(event_id: String, choice_id: String, luck: bool) -> void:
	if choice_id == "skip":
		if event_id == "ore_cart" and actors.has("cart") and not skip:
			await _cart_roll_away()
		return
	if not actors.has(_target):
		return
	var tgt: Dictionary = actors[_target]
	_on_choice(event_id, choice_id)
	# a peça se aproxima (meio salto na direção do alvo) e age
	var beat: String = BEATS.get(event_id + "." + choice_id, "")
	if beat != "":
		narrate(beat)
	if not skip:
		var a: Dictionary = actors["player"]
		var home: Vector2 = a["pos"]
		var near: Vector2 = home.lerp(tgt["pos"], 0.42)
		# esfinge: a peça pula em cima da placa escolhida
		if event_id == "sphinx" and actors.has("signs"):
			var dx: float = {"time": -16.0, "shadow": 0.0, "silence": 16.0}.get(choice_id, 0.0) * PXS * 1.2
			near = (actors["signs"]["pos"] as Vector2) + Vector2(dx, -6.0)
		var tw := create_tween()
		tw.tween_method(func(k: float):
			a["pos"] = home.lerp(near, k)
			a["z"] = sin(k * PI) * 30.0, 0.0, 1.0, 0.22)
		await tw.finished
		a["z"] = 0.0
		Sfx.play("salto", -8.0)
		if luck:
			# suspense: a coisa treme, a peça espera
			emote("player", "...", 1.3)
			await shake(_target, 3.0, 0.45)
			await _wait(0.25)
			await shake(_target, 6.0, 0.55)
			await _wait(0.2)
		else:
			await bump(_target, 14.0)
			await _wait(0.25)
		var tw2 := create_tween()
		tw2.tween_method(func(k: float):
			a["pos"] = near.lerp(home, k)
			a["z"] = sin(k * PI) * 22.0, 0.0, 1.0, 0.2)
		await tw2.finished
		a["z"] = 0.0
	# a narração da escolha fica na tela até o jogador clicar (não some sozinha
	# quando o desfecho ou a roleta entram)
	if beat != "" and not skip:
		_waiting = true
		continue_btn.visible = true
		await advanced
		_waiting = false
		continue_btn.visible = false

# O desfecho encenado. `kind`: "good" | "bad" | "danger" | "neutral" | "" (escolha sem sorte).
func play_result(event_id: String, kind: String, gold_delta: int, gained: bool, ambush: bool) -> void:
	if skip:
		return
	var tpos: Vector2 = actors[_target]["pos"] if actors.has(_target) else Vector2.ZERO
	_on_result(event_id, kind, gold_delta, gained, ambush)
	if ambush:
		await _play_ambush()
		return
	if kind == "bad" or (gold_delta < 0 and not gained and kind != ""):
		Sfx.play("erro")
		flash(Color(0.45, 0.1, 0.5), 0.42, 0.9)
		emote("player", "!", 0.9)
		sparkles(tpos, Color(0.6, 0.3, 0.8), 22)
		await shake("player", 9.0, 0.5)
		return
	if event_id == "chest" and gold_delta > 0:
		for id in actors:
			if String(id).begins_with("coin"):
				actors[id]["alpha"] = 0.0   # as moedas do chão vão junto para a bolsa
		if actors.has("chest"):
			actors["chest"]["tex"] = _tx(ART + "chest_open.png")
	if event_id == "library" and (gained or kind == "good"):
		_pages_burst(tpos + Vector2(0, -CELL * 0.6), 16)
	if gold_delta > 0:
		coins(tpos, clampi(5 + gold_delta, 8, 24))
		flash(Color(1.0, 0.85, 0.35), 0.25, 0.6)
		Sfx.play("acerto")
		await bump("player", 30.0)
	if gained:
		sparkles(tpos, Color(1.0, 0.9, 0.5), 30)
		flash(Color(1.0, 0.95, 0.7), 0.32, 0.7)
		Sfx.play("item")
		await bump("player", 30.0)
	if gold_delta == 0 and not gained and kind == "neutral":
		emote("player", "...", 1.0)
	await _wait(0.2)

# Emboscada: peças escuras saltam de fora da tela e cercam a peça do jogador.
func _play_ambush() -> void:
	var black := PieceSkin.enemy_texture()
	var from: Array = [Vector2i(-7, -3), Vector2i(5, 5), Vector2i(-6, 7), Vector2i(6, -6)]
	var to: Array = [Vector2i(-3, -1), Vector2i(1, 3), Vector2i(-3, 3), Vector2i(3, -3)]
	Sfx.play("erro")
	flash(Color(0.9, 0.2, 0.2), 0.45, 0.8)
	emote("player", "!", 1.2)
	shake("player", 7.0, 0.5)
	for i in range(4):
		_add_actor("foe%d" % i, black, from[i], true)
	for i in range(4):
		var id: String = "foe%d" % i
		var f: Vector2i = from[i]
		var t: Vector2i = to[i]
		# dois saltos em diagonal até a posição de cerco
		var mid := Vector2i(int(round((f.x + t.x) / 2.0)), int(round((f.y + t.y) / 2.0)))
		_foe_run(id, [mid, t])
	await _wait(1.0)
	for i in range(4):
		emote("foe%d" % i, "!", 0.8)
	await _wait(0.4)

func _foe_run(id: String, cells: Array) -> void:
	for c in cells:
		await hop_to(id, c, 0.22, 60.0)

# ------------------------------------------------------------- biblioteca ----

# Ato 1: a fachada no meio do mato. A peça chega pelo caminho de lajotas, a porta se abre
# sozinha e ela entra. Ato 2: o cenário troca para o salão e as falas continuam lá dentro.
# Textura da construção atual (pasta + prefixo do BUILDINGS).
func _B(n: String) -> Texture2D:
	return _tx(String(_bld.get("dir", LIB)) + String(_bld.get("pre", "bib_")) + n + ".png")

func _library_intro(sc: Dictionary) -> void:
	_target = "house"
	_build_scenery(Rect2i(-6, -7, 15, 7))
	_library_outside()
	if _event_id == "sandstorm":
		await _storm_arrival(sc)
		await _ruins_tour(sc)
		return
	# a fachada é alta: a câmera fica mais para cima para caber o telhado
	cam = Vector2(-260, -20)
	cam_to(Vector2(0, -190), 2.4)
	await _wait(0.5)
	await walk("player", [Vector2i(-5, 5), Vector2i(-4, 4), Vector2i(-3, 3), Vector2i(-2, 2), Vector2i(-1, 1), Vector2i(0, 0)])
	emote("player", "?", 0.9)
	await _wait(0.35)
	var lo: Array = sc["lines_out"]
	await say(lo[0][0], lo[0][1])
	# a porta abre sozinha, quadro a quadro, e sai luz
	var house: Dictionary = actors["house"]
	var door_off: Vector2 = _bld.get("door_off", LIB_DOOR_OFF)
	for f in [1, 2, 3]:
		house["overlays"] = [[_B("porta_%d" % f), door_off]]
		if f == 1:
			Sfx.play("mover", -4.0)
		await _wait(0.16)
	house["overlays"].append([_B("luz_porta"), door_off + (_bld.get("light_off", Vector2(-5, 20)) as Vector2)])
	await say(lo[1][0], lo[1][1])
	await _library_enter()
	_library_inside()
	if not skip:
		# vem do escuro
		_flash.color = _bld.get("dark", Color(0.02, 0.02, 0.05))
		_flash.modulate.a = 1.0
		create_tween().tween_property(_flash, "modulate:a", 0.0, 0.7)
	cam = Vector2(-200, 150)
	cam_to(Vector2.ZERO, 1.8)
	await _wait(0.3)
	await walk("player", [Vector2i(-5, 5), Vector2i(-4, 4), Vector2i(-3, 3), Vector2i(-2, 2), Vector2i(-1, 1)])
	emote("player", "!", 0.9)
	shake("tome", 2.0, 0.4)
	await _wait(0.35)
	for line in sc["lines"]:
		await say(line[0], line[1])

func _library_outside() -> void:
	var bcell: Vector2i = _bld.get("cell", LIB_CELL)
	_add_actor("house", _B("fachada"), bcell, false)
	var foot: Vector2 = cell_pos(bcell) + Vector2(0, CELL * 0.36)
	if _event_id == "library":
		var half: float = 65.0 * PXS                         # meia largura da fachada
		var wall_y: float = foot.y - 26.0 * PXS + 12.0       # pé da parede (acima dos degraus)
		var m1 := _tx(LIB + "bib_muro_1.png")
		var m2 := _tx(LIB + "bib_muro_2.png")
		var mq := _tx(LIB + "bib_muro_quebrado.png")
		# mureta saindo das laterais e sumindo na mata (a ponta desmoronada fica para fora)
		for side in [-1.0, 1.0]:
			var x: float = foot.x + side * (half + 26.0 * PXS)
			_props.append([m1 if side < 0 else m2, Vector2(x, wall_y), side > 0])
			x += side * 52.0 * PXS
			_props.append([m2 if side < 0 else m1, Vector2(x, wall_y), side < 0])
			x += side * 39.0 * PXS
			_props.append([mq, Vector2(x, wall_y), side < 0])
		_props.append([_tx(LIB + "bib_estatua.png"), Vector2(foot.x - half + 8.0 * PXS, foot.y + 6.0), false])
		_props.append([_tx(LIB + "bib_poste_lanterna.png"), Vector2(foot.x + 40.0 * PXS, foot.y + 4.0), false])
		var lm := _tx(LIB + "bib_livros_mato.png")
		_clutter.append([lm, cell_pos(Vector2i(-2, -1)) + Vector2(10, 20)])
		_clutter.append([lm, cell_pos(Vector2i(4, 1))])
	else:
		for op in _bld.get("out", []):
			_props.append([_B(String(op[0])), (op[1] as Vector2) * CELL + Vector2(0, CELL * 0.36), bool(op[2])])
	_props.sort_custom(func(a, b): return a[1].y < b[1].y)
	# caminho por onde a peça vem, alargando perto dos degraus
	_path_tiles.clear()
	var cells: Array = [Vector2i(0, -1), Vector2i(2, -1), Vector2i(1, 0)]
	for k in range(-6, 2):
		cells.append(Vector2i(k, -k))
	for i in range(cells.size()):
		_path_tiles.append([cells[i], _B("caminho_%d" % (1 + i % 3))])

# Tempestade de Areia, ato 1: o céu fecha, a parede de areia vem do horizonte,
# a laje das ruínas afunda e a peça corre para dentro quando a tempestade bate.
func _storm_arrival(sc: Dictionary) -> void:
	var vp: Vector2 = get_viewport_rect().size
	_storm = true
	_storm_k = 0.12
	_storm_front = -260.0
	cam = Vector2(-260, -20)
	cam_to(Vector2(0, -190), 2.4)
	await _wait(0.5)
	await walk("player", [Vector2i(-5, 5), Vector2i(-4, 4), Vector2i(-3, 3), Vector2i(-2, 2), Vector2i(-1, 1), Vector2i(0, 0)])
	var lo: Array = sc["lines_out"]
	# o lençol de areia vem chegando pela esquerda, atrás da peça
	if not skip:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(self, "_storm_front", vp.x * 0.34, 4.5).set_trans(Tween.TRANS_SINE)
		tw.tween_property(self, "_storm_k", 0.45, 4.5)
	emote("player", "!", 0.9)
	await say(lo[0][0], lo[0][1])
	if not skip:
		var tw2 := create_tween().set_parallel(true)
		tw2.tween_property(self, "_storm_front", vp.x * 0.46, 3.0)
		tw2.tween_property(self, "_storm_k", 0.65, 3.0)
	await say(lo[1][0], lo[1][1])
	# a laje afunda na areia, quadro a quadro
	var house: Dictionary = actors["house"]
	var door_off: Vector2 = _bld.get("door_off", LIB_DOOR_OFF)
	for f in [1, 2, 3]:
		house["overlays"] = [[_B("porta_%d" % f), door_off]]
		if f == 1:
			Sfx.play("mover", -4.0, 0.7)
			shake("house", 2.0, 0.5)
		await _wait(0.22)
	house["overlays"].append([_B("luz_porta"), door_off + (_bld.get("light_off", Vector2(-5, 20)) as Vector2)])
	await say(lo[2][0], lo[2][1])
	# a tempestade bate: varre a tela, tudo treme, e a peça entra correndo
	if not skip:
		Sfx.play("vento_nascer", 2.0)
		var tw3 := create_tween().set_parallel(true)
		tw3.tween_property(self, "_storm_front", vp.x * 0.6, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw3.tween_property(self, "_storm_k", 1.0, 1.0)
		for id in actors:
			shake(id, 4.0, 1.4)
	await _library_enter()
	_storm = false
	_storm_front = -99999.0
	_storm_k = 1.0
	_library_inside()
	if not skip:
		_flash.color = Color(0.9, 0.6, 0.3)
		_flash.modulate.a = 1.0
		create_tween().tween_property(_flash, "modulate:a", 0.0, 1.1)

# Tempestade de Areia, ato 2: dentro das ruínas, a câmera passa pelos entalhes da parede
# enquanto a narração conta o que cada um mostra.
func _ruins_tour(sc: Dictionary) -> void:
	cam = Vector2(-200, 150)
	cam_to(Vector2.ZERO, 1.8)
	await _wait(0.3)
	await walk("player", [Vector2i(-5, 5), Vector2i(-4, 4), Vector2i(-3, 3), Vector2i(-2, 2), Vector2i(-1, 1)])
	emote("player", "?", 0.9)
	await _wait(0.35)
	for line in sc["lines"]:
		if line.size() > 2:
			var slot: int = int(line[2])
			_mural_hi = slot
			var wx: float = ROOM_L + float(slot) * 52.0 * PXS + 26.0 * PXS
			cam_to(Vector2(wx * 0.4, -110.0), 1.1)
			# o entalhe aparece de perto, por cima da cena
			if not skip:
				if _mural_zoom >= 0 and _mural_zoom != slot:
					var tf := create_tween()
					tf.tween_property(self, "_mural_zoom_a", 0.0, 0.25)
					await tf.finished
				_mural_zoom = slot
				create_tween().tween_property(self, "_mural_zoom_a", 1.0, 0.45)
			await _wait(0.6)
		else:
			_mural_hi = -1
			if _mural_zoom >= 0 and not skip:
				create_tween().tween_property(self, "_mural_zoom_a", 0.0, 0.35)
			cam_to(Vector2.ZERO, 1.2)
		await say(line[0], line[1])
	_mural_hi = -1
	_mural_zoom = -1
	_mural_zoom_a = 0.0
	cam_to(Vector2.ZERO, 1.0)
	shake(_target, 2.0, 0.4)

# Entalhe visto de perto: o módulo da parede em tamanho grande, numa moldura escura.
func _draw_mural_closeup() -> void:
	var t := _B(String(_bld.get("murals", {}).get(_mural_zoom, "")))
	if t == null:
		return
	var a: float = _mural_zoom_a
	var k: float = 6.0
	var sz: Vector2 = t.get_size() * k
	var ctr := Vector2(ROOM_FOCUS.x, 120.0 + sz.y / 2.0 + (1.0 - a) * 30.0)
	var r := Rect2((ctr - sz / 2.0).round(), sz)
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0.03, 0.02, 0.01, 0.45 * a))
	draw_rect(r.grow(k * 2.0), Color(0.12, 0.08, 0.05, a))
	draw_rect(r.grow(k), Color(0.45, 0.33, 0.2, a))
	draw_texture_rect(t, r, false, Color(1, 1, 1, a))
	# luz de tocha passando de leve pela pedra
	draw_rect(r, Color(1.0, 0.8, 0.45, 0.06 * a * (1.0 + sin(_t * 3.0))))

# Tempestade no estilo da do mapa e da do duelo: riscos de areia em escadinha voando na
# diagonal (escuro com a ponta clara), um lençol de areia creme que vem engolindo o
# tabuleiro pela esquerda, com a beira recortada e pontilhada, e as bordas da tela
# escurecidas em pontilhado.
const STORM_COLS: Array = [Color(0.42, 0.27, 0.14), Color(0.66, 0.46, 0.24), Color(1.0, 0.93, 0.72)]
const STORM_SAND := Color(0.92, 0.86, 0.7)
const BAYER4: Array = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
var _storm_streaks: Array = []   # [pos 0..1, velocidade, comprimento, tom]

func _storm_edge(y: float) -> float:
	var n: float = 90.0 * sin(y * 0.0052 + _t * 0.5) + 46.0 * sin(y * 0.0137 - _t * 0.9) + 18.0 * sin(y * 0.041 + _t * 1.7)
	return roundf((_storm_front + n) / PXS) * PXS

func _draw_storm(vp: Vector2) -> void:
	var u: float = PXS
	if _storm_streaks.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		for i in range(420):
			var tone: int = rng.randi() % 10
			_storm_streaks.append([Vector2(rng.randf(), rng.randf()), rng.randf_range(0.45, 1.1), rng.randi_range(6, 26), 0 if tone < 6 else 1])
	# lençol de areia avançando pela esquerda (cobre de 0 até a beira)
	if _storm_front > -9999.0:
		var y: float = 0.0
		while y < vp.y:
			var edge: float = _storm_edge(y)
			var solid: float = edge - 14.0 * u
			if solid > 0.0:
				draw_rect(Rect2(0, y, minf(solid, vp.x), u), STORM_SAND)
				# ondinhas do vento dentro do lençol
				var ry: int = int(y / u)
				if ry % 9 == 0:
					var rx: float = fposmod(float(ry * 37) + _t * 60.0, maxf(solid, 1.0))
					draw_rect(Rect2(roundf(rx / u) * u, y, u * 10.0, u), Color(0.8, 0.68, 0.48, 0.6))
			# beira pontilhada: a areia rareia em degraus (pontilhado ordenado)
			var x: float = maxf(solid, 0.0)
			while x < minf(edge, vp.x):
				var k: float = clampf((edge - x) / (14.0 * u), 0.0, 1.0)
				var bx: int = int(x / u) % 4
				var by: int = int(y / u) % 4
				if float(BAYER4[by * 4 + bx]) / 16.0 < k:
					draw_rect(Rect2(x, y, u, u), STORM_SAND)
				x += u
			# sombrinha marrom na beira
			if edge > 0.0 and edge < vp.x:
				draw_rect(Rect2(edge, y, u, u), Color(0.55, 0.38, 0.2, 0.55))
			y += u
	# riscos de areia: a cada 3 pixels para o lado, 1 para baixo; ponta clara na frente
	var n_on: int = int(float(_storm_streaks.size()) * clampf(0.25 + 0.75 * _storm_k, 0.0, 1.0))
	for i in range(n_on):
		var g: Array = _storm_streaks[i]
		var p0: Vector2 = g[0]
		var sp: float = float(g[1]) * (0.5 + 0.8 * _storm_k)
		var px: float = fposmod(p0.x + _t * sp * 0.55, 1.15) - 0.075
		var py: float = fposmod(p0.y + _t * sp * 0.18, 1.0)
		var q := Vector2(floor(px * vp.x / u) * u, floor(py * vp.y / u) * u)
		var n: int = int(g[2])
		var col: Color = STORM_COLS[int(g[3])]
		col.a = 0.85
		var k2: int = 0
		while k2 < n:
			var seg: int = mini(3, n - k2)
			@warning_ignore("integer_division")
			var r := Rect2(q + Vector2(-float(k2 + seg) * u, -float(k2 / 3) * u), Vector2(float(seg) * u, u))
			draw_rect(r, col if k2 > 0 else STORM_COLS[2])
			k2 += 3
	# grãos soltos
	for i in range(int(60.0 * _storm_k)):
		var gx: float = fposmod(float(i * 151) + _t * (300.0 + float(i % 7) * 40.0), vp.x)
		var gy: float = fposmod(float(i * 89) + _t * 90.0, vp.y)
		draw_rect(Rect2(Vector2(gx, gy).snapped(Vector2(u, u)), Vector2(u, u)), STORM_COLS[2] if i % 3 else STORM_COLS[0])
	# bordas da tela escurecidas em pontilhado
	var band: float = 18.0 * u
	var yy: float = 0.0
	while yy < vp.y:
		var xx: float = 0.0
		while xx < band:
			var k3: float = 1.0 - xx / band
			var b2: int = BAYER4[(int(yy / u) % 4) * 4 + int(xx / u) % 4]
			if float(b2) / 16.0 < k3 * k3 * (0.6 + 0.4 * _storm_k):
				draw_rect(Rect2(xx, yy, u, u), Color(0.36, 0.25, 0.2, 0.9))
				draw_rect(Rect2(vp.x - xx - u, yy, u, u), Color(0.36, 0.25, 0.2, 0.9))
			xx += u
		yy += u

# A peça sobe os degraus e some no escuro da porta.
func _library_enter() -> void:
	var a: Dictionary = actors["player"]
	await hop_to("player", Vector2i(1, -1))
	await _wait(0.1)
	var foot: Vector2 = cell_pos(_bld.get("cell", LIB_CELL)) + Vector2(0, CELL * 0.36)
	var door_floor: Vector2 = foot + Vector2(0, -float(_bld.get("door_y", 26.0)) * PXS)   # soleira da porta
	var stand: Vector2 = door_floor + Vector2(0, -14.0 * PXS)
	if skip:
		a["alpha"] = 0.0
		return
	a["over"] = true
	var from: Vector2 = a["pos"]
	var tw := create_tween()
	tw.tween_method(func(k: float):
		a["pos"] = from.lerp(stand, k)
		a["z"] = sin(k * PI) * 40.0, 0.0, 1.0, 0.3)
	await tw.finished
	a["z"] = 0.0
	Sfx.play("salto", -8.0)
	await _wait(0.15)
	# entra: encolhe, escurece e some
	var tw2 := create_tween()
	tw2.tween_method(func(k: float):
		a["pos"] = stand + Vector2(0, -10.0 * PXS * k)
		a["scale"] = lerpf(1.0, 0.78, k)
		a["tint"] = Color.WHITE.lerp(_bld.get("tint", Color(0.25, 0.3, 0.55)), k)
		a["alpha"] = 1.0 - k, 0.0, 1.0, 0.45)
	await tw2.finished
	flash(_bld.get("flash", Color(0.55, 0.65, 0.95)), 0.5, 0.35)
	await _wait(0.3)

func _library_inside() -> void:
	_interior = true
	focus = ROOM_FOCUS
	_props.clear()
	_clutter.clear()
	_path_tiles.clear()
	_parts.clear()
	var keep: Dictionary = actors["player"]
	actors.clear()
	actors["player"] = keep
	keep["pos"] = cell_pos(Vector2i(-6, 6))
	keep["alpha"] = 1.0
	keep["scale"] = 1.0
	keep["over"] = false
	keep.erase("tint")
	var tg: Array = _bld.get("target", ["atril_tomo", Vector2i(1, -1)])
	var tid: String = String(SCRIPTS.get(_event_id, {}).get("target", "tome"))
	_add_actor(tid, _B(String(tg[0])), tg[1], tg.size() > 2 and bool(tg[2]))
	var talk := _B(String(tg[0]) + "_fala")
	if talk != null:
		actors[tid]["talk"] = talk
	_target = tid
	for pr in _bld.get("props", []):
		_lib_prop(String(pr[0]), pr[1], bool(pr[2]))
	_props.sort_custom(func(a, b): return a[1].y < b[1].y)
	if _event_id == "library":
		for pc in [Vector2(-3.4, 0.6), Vector2(2.3, 1.3), Vector2(-5.8, 5.2), Vector2(0.6, 3.8), Vector2(4.6, -0.6), Vector2(-4.3, -1.4)]:
			_clutter.append([_tx(LIB + "bib_paginas_voando_%d.png" % (1 + int(absf(pc.x * 7.0)) % 3)), pc * CELL])
	else:
		var i: int = 0
		for pc in [Vector2(-3.4, 0.6), Vector2(2.3, 1.3), Vector2(-5.8, 5.2), Vector2(0.6, 3.8), Vector2(4.6, -0.6)]:
			var ct := _B("chao_detalhe_%d" % (1 + i % 3))
			if ct != null:
				_clutter.append([ct, pc * CELL])
			i += 1

func _lib_prop(prop_name: String, cell: Vector2, flip: bool = false) -> void:
	_props.append([_B(prop_name), cell * CELL + Vector2(0, CELL * 0.36), flip])

func _lib_floor_tex(cx: int, cy: int) -> Texture2D:
	# casas especiais (tapete sob o alvo, rosácea na frente dele...)
	var sp: Dictionary = _bld.get("special", {})
	var key := Vector2i(cx, cy)
	if sp.has(key):
		return _B(String(sp[key]))
	var h: int = absi(((cx + 40) * 92837111) ^ ((cy + 40) * 689287499)) % 1000003
	var light: bool = (cx + cy) % 2 != 0
	if light:
		var pool: Array = _bld.get("pool_l", ["00_lisa"])
		return _B("clara_" + String(pool[h % pool.size()]))
	var pool2: Array = _bld.get("pool_d", ["00_tacos"])
	return _B("escura_" + String(pool2[h % pool2.size()]))

func _draw_room_floor(off: Vector2) -> void:
	for r in range(ROWS):
		for c in range(COLS):
			var cx: int = c - 15
			var cy: int = r - 10
			var t := _lib_floor_tex(cx, cy)
			if t != null:
				draw_texture_rect(t, Rect2(off + Vector2(c, r) * CELL, Vector2(CELL, CELL)), false)
	# penumbra azulada do salão
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), _bld.get("room", Color(0.05, 0.06, 0.13, 0.26)))

# Parede do fundo: estantes (topo + frente), quinas e a janela.
func _draw_room_back() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var fw: float = 52.0 * PXS
	var fh: float = 52.0 * PXS
	var tw: float = 26.0 * PXS
	var top_y: float = ROOM_WALL_Y - fh
	# fora do salão: escuro
	var tl: Vector2 = _w2s(Vector2(ROOM_L - tw, top_y - tw))
	draw_rect(Rect2(0, 0, vp.x, maxf(tl.y, 0.0)), _bld.get("dark", Color(0.02, 0.02, 0.04)))
	var slot: int = 0
	var x: float = ROOM_L
	while x < ROOM_R:
		var w: float = minf(fw, ROOM_R - x)
		var wall_name: String = "janela" if slot == int(_bld.get("window", ROOM_WINDOW_SLOT)) else "parede_face_%d" % (1 + (slot * 2) % 3)
		if _bld.get("murals", {}).has(slot):
			wall_name = String(_bld["murals"][slot])
		var t := _B(wall_name)
		var dst := Rect2(_w2s(Vector2(x, top_y)), Vector2(w, fh))
		draw_texture_rect_region(t, dst, Rect2(0, 0, w / PXS, 52.0))
		if slot == _mural_hi:
			# luz quente sobre o entalhe que a narração está mostrando
			var pulse: float = 0.16 + 0.04 * sin(_t * 2.0)
			draw_rect(dst.grow(-PXS * 3.0), Color(1.0, 0.82, 0.5, pulse))
		elif _mural_hi >= 0 and _bld.get("murals", {}).has(slot):
			draw_rect(dst, Color(0.05, 0.03, 0.02, 0.3))
		x += fw
		slot += 1
	x = ROOM_L - tw
	var k: int = 0
	while x < ROOM_R + tw:
		var tt := _B("parede_topo_%d" % (1 + k % 2))
		draw_texture_rect(tt, Rect2(_w2s(Vector2(x, top_y - tw)), Vector2(tw, tw)), false)
		x += tw
		k += 1
	draw_texture_rect(_B("parede_quina_esq"), Rect2(_w2s(Vector2(ROOM_L - tw, top_y)), Vector2(tw, fh)), false)
	draw_texture_rect(_B("parede_quina_dir"), Rect2(_w2s(Vector2(ROOM_R, top_y)), Vector2(tw, fh)), false)
	# sombra da estante no chão
	var sy: Vector2 = _w2s(Vector2(ROOM_L, ROOM_WALL_Y))
	draw_rect(Rect2(sy, Vector2(ROOM_R - ROOM_L, 4.0 * PXS)), Color(0.03, 0.02, 0.05, 0.35))

# Paredes laterais (na frente de tudo), luz da janela e o escuro de fora.
func _draw_room_front() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var tw: float = 26.0 * PXS
	var fh: float = 52.0 * PXS
	# feixe de luz da janela caindo no chão
	var wx: float = ROOM_L + float(int(_bld.get("window", ROOM_WINDOW_SLOT))) * 52.0 * PXS
	var beam := _B("luz_janela")
	if beam != null:
		var bs: Vector2 = beam.get_size() * PXS
		draw_texture_rect(beam, Rect2(_w2s(Vector2(wx + 26.0 * PXS - bs.x * 0.35, ROOM_WALL_Y - 12.0 * PXS)), bs), false, Color(1, 1, 1, 0.85 + 0.1 * sin(_t * 0.8)))
	var y: float = ROOM_WALL_Y
	var i: int = 0
	while _w2s(Vector2(0, y)).y < vp.y:
		var n: int = 1 + i % 2
		draw_texture_rect(_B("parede_lateral_%d_esq" % n), Rect2(_w2s(Vector2(ROOM_L - tw, y)), Vector2(tw, fh)), false)
		draw_texture_rect(_B("parede_lateral_%d" % n), Rect2(_w2s(Vector2(ROOM_R, y)), Vector2(tw, fh)), false)
		y += fh
		i += 1
	var l: float = _w2s(Vector2(ROOM_L - tw, 0)).x
	var r: float = _w2s(Vector2(ROOM_R + tw, 0)).x
	var dk: Color = _bld.get("dark", Color(0.02, 0.02, 0.04))
	if l > 0.0:
		draw_rect(Rect2(0, 0, l, vp.y), dk)
	if r < vp.x:
		draw_rect(Rect2(r, 0, vp.x - r, vp.y), dk)

# Páginas soltas flutuando e poeira na luz da janela.
func _library_ambient(delta: float) -> void:
	_ambient_t -= delta
	if _ambient_t > 0.0:
		return
	_ambient_t = randf_range(0.35, 0.8)
	var vp: Vector2 = get_viewport_rect().size
	if _event_id == "sandstorm":
		# fios de areia escorrendo pelas frestas do teto, e de vez em quando uma rajada abafada
		_ambient_t = 0.04
		for sx in [-430.0, 130.0, 520.0]:
			_parts.append({"pos": Vector2(sx + randf_range(-6, 6), ROOM_WALL_Y - 120.0), "vel": Vector2(randf_range(-6, 6), randf_range(260, 340)),
				"life": 1.5, "max": 1.5, "tex": null, "col": [Color(0.95, 0.82, 0.55, 0.85), Color(0.85, 0.68, 0.42, 0.8)][randi() % 2], "size": PXS, "grav": 120.0})
		if randf() < 0.02 and not skip:
			shake("player", 1.5, 0.3)
	if _event_id == "library" and randf() < 0.45:
		var p0: Vector2 = cam - focus + Vector2(randf_range(150.0, vp.x - 150.0), vp.y * randf_range(0.2, 0.7))
		_parts.append({"pos": p0, "vel": Vector2(randf_range(-30, 30), randf_range(-20, -6)), "life": 4.0, "max": 4.0,
			"tex": _tx(LIB + "bib_paginas_voando_%d.png" % (1 + randi() % 3)), "col": Color.WHITE, "size": 0.0, "grav": 2.0})
	var wx: float = ROOM_L + float(int(_bld.get("window", ROOM_WINDOW_SLOT))) * 52.0 * PXS + 26.0 * PXS
	for j in range(2):
		_parts.append({"pos": Vector2(wx + randf_range(-40, 120), ROOM_WALL_Y + randf_range(0, 360)), "vel": Vector2(randf_range(4, 14), randf_range(-8, 8)),
			"life": 2.6, "max": 2.6, "tex": null, "col": Color(0.8, 0.88, 1.0, 0.55), "size": PXS, "grav": 0.0})

func _pages_burst(at: Vector2, n: int) -> void:
	for i in range(n):
		var ang: float = randf_range(-PI * 0.95, -PI * 0.05)
		_parts.append({"pos": at, "vel": Vector2(cos(ang), sin(ang)) * randf_range(120, 300), "life": randf_range(1.0, 1.6), "max": 1.4,
			"tex": _tx(LIB + "bib_paginas_voando_%d.png" % (1 + randi() % 3)), "col": Color.WHITE, "size": 0.0, "grav": 160.0})

# ------------------------------------------------------- deserto e mina ----

# Detalhes de cada cena que não cabem na tabela SCRIPTS.
func _setup_special(sc: Dictionary) -> void:
	_storm = bool(sc.get("storm", false))
	_lava_rows = sc.get("lava", [])
	if not _lava_rows.is_empty():
		_clear_rows(int(_lava_rows.min()), int(_lava_rows.max()))
	_sea = sc.get("sea", {})
	if not _sea.is_empty():
		# nada de cenário dentro do mar nem na faixa que a maré molha
		_props = _props.filter(func(p): return not (_sea_wet(p[1]) or _sea_wet(p[1] - Vector2(0, CELL * 0.45)) or _sea_wet(p[1] + Vector2(CELL * 0.35, -CELL * 0.3))))
		_clutter = _clutter.filter(func(c): return not (_sea_wet(c[1]) or _sea_wet(c[1] + Vector2(CELL * 0.3, 0))))
	if sc.get("rails", false):
		# trilho atravessando a cena na fileira do carrinho
		_path_tiles.clear()
		for x in range(-9, 8):
			_path_tiles.append([Vector2i(x, -1), _tx(ART + "trilho_h.png")])
		_path_tiles.append([Vector2i(8, -1), _tx(ART + "trilho_fim.png")])
	match _event_id:
		"mirage":
			actors["palm"]["alpha"] = 0.55       # a palmeira da miragem é meio de mentira
			actors["pond"]["alpha"] = 0.85
		"crystal_vein":
			actors["rubble"]["alpha"] = 0.0      # só aparece se desabar
		"obelisk":
			actors["base"]["pos"] = actors["obelisk"]["pos"] + Vector2(0, 6)   # oferendas no pé do obelisco
		"mirror_shard":
			actors["mirror"]["mirror"] = {"center": Vector2(15, 24), "size": 18.0, "tint": Color(0.62, 0.82, 1.0, 0.6)}
		"mirror_altar":
			# no espelho, olhos (primeira aparição do chefe final); a mão que sai dele é escura
			actors["altar"]["mirror"] = {"center": Vector2(18, 22), "size": 20.0, "tint": Color(0.70, 0.66, 0.78, 0.75), "eyes": true}
			actors["hand"]["tint"] = Color(0.28, 0.2, 0.32)
			actors["hand"]["alpha"] = 0.0
			actors["hand"]["pos"] = actors["altar"]["pos"] + Vector2(0, -CELL * 0.55)
		"prospectors":
			for id in ["sh1", "sh2"]:
				actors[id]["alpha"] = 0.32
		"echo_chamber":
			actors["wave"]["alpha"] = 0.7
		"nomad":
			actors["coin"]["z"] = 34.0          # a moeda girando no ar, ao lado dele
		# ------------------------------------------------ mina (novos)
		# ------------------------------------------------ cume
		"frozen_disc":
			actors["puddle"]["alpha"] = 0.0      # só aparece se o gelo derreter
		"hot_spring":
			# as duas de molho dentro da água (o sprite da lagoa tem o vapor em cima)
			var pc: Vector2 = actors["pond"]["pos"]
			actors["npc"]["pos"] = pc + Vector2(-CELL * 0.95, CELL * 0.15)
			actors["npc2"]["pos"] = pc + Vector2(CELL * 0.95, CELL * 0.25)
		"safety_rope":
			# a corda deitada na neve, subindo a encosta a partir do poste
			var rope := _tx(ART + "corda_subindo.png")
			var base: Vector2 = actors["post"]["pos"]
			var seg_h: float = rope.get_size().y * PXS
			for i in range(2):
				var rid: String = "rope%d" % i
				_add_actor(rid, rope, Vector2i.ZERO, false, true)
				actors[rid]["pos"] = (base + Vector2(0, -CELL * 0.35 - seg_h * (0.5 + float(i)))).round()
				actors[rid]["alpha"] = [0.95, 0.7][i]
			actors["sil"]["pos"] = (base + Vector2(0, -CELL * 0.35 - seg_h * 2.0 - CELL * 0.2)).round()
			actors["sil"]["alpha"] = 0.0
		"cable_car":
			# a cabine pendurada no cabo, que atravessa a cena lá no alto
			var cab: Dictionary = actors["cabin"]
			cab["z"] = 70.0
			var ct: Texture2D = cab["tex"]
			var cable := _tx(ART + "cabo.png")
			var line_z: float = 70.0 + ct.get_size().y * PXS * 1.2 - 3.0 * PXS * 1.2
			var w: float = cable.get_size().x * PXS * 1.25
			for i in range(12):
				var kid: String = "cable%d" % i
				_add_actor(kid, cable, Vector2i(2, -2), false)
				actors[kid]["scale"] = 1.25
				actors[kid]["pos"] = (cab["pos"] as Vector2) + Vector2(-w * 4.0 + w * float(i), -1.0)
				actors[kid]["z"] = line_z - cable.get_size().y * PXS * 1.25 * 0.5
		"ice_fishing":
			actors["fish"]["alpha"] = 0.0        # só pula pra fora na emboscada
		# ------------------------------------------------ caldeira
		"geyser":
			var mouth: Dictionary = actors["mouth"]
			actors["jet"]["pos"] = (mouth["pos"] as Vector2) - Vector2(0, CELL * 0.36 + 6.0)
			actors["jet"]["alpha"] = 0.0
			actors["jet"]["fp"] = 0.12
			_jet_t = 1.6
		"melted_statue":
			actors["crown"]["alpha"] = 0.0       # a coroa está na cabeça dela (no sprite)

func _swap(id: String, sprite: String) -> void:
	if actors.has(id):
		var t := _tx(ART + sprite + ".png")
		if t != null:
			actors[id]["tex"] = t

# Ator que fala por um nome de SPEAKERS (4º campo; padrão "npc").
func _speaker_actor(who: String) -> String:
	var sp: Array = SPEAKERS.get(who, [])
	return String(sp[3]) if sp.size() > 3 else "npc"

# Tira cenário de cima de fileiras que viram outra coisa (rio de lava).
func _clear_rows(r0: int, r1: int) -> void:
	var top: float = (float(r0) - 0.6) * CELL
	var bot: float = (float(r1) + 0.6) * CELL
	_props = _props.filter(func(p): return p[1].y < top or p[1].y > bot + CELL * 0.45)
	_clutter = _clutter.filter(func(c): return c[1].y < top or c[1].y > bot)

# Rio de lava animado atravessando a cena, com crosta escura nas margens.
func _draw_lava_rows() -> void:
	var fi: int = 1 + int(_t * 5.0) % 4
	var r0: int = int(_lava_rows.min())
	var r1: int = int(_lava_rows.max())
	for r in range(r0, r1 + 1):
		for x in range(-15, 16):
			var v: String = ["", "_v2", "_v3", "_v4"][absi(x * 7 + r * 3) % 4]
			var t := _tx(CALDEIRA + "lagos/anim/lago_1111%s_f%d.png" % [v, fi])
			if t == null:
				t = _tx(CALDEIRA + "lagos/lago_1111.png")
			if t != null:
				draw_texture_rect(t, Rect2(_w2s(cell_pos(Vector2i(x, r)) - Vector2(CELL, CELL) / 2.0), Vector2(CELL, CELL)), false)
	var x0: float = _w2s(cell_pos(Vector2i(-15, 0)) - Vector2(CELL, 0) / 2.0).x
	var w: float = CELL * 31.0
	var ytop: float = _w2s(Vector2(0, (float(r0) - 0.5) * CELL)).y
	var ybot: float = _w2s(Vector2(0, (float(r1) + 0.5) * CELL)).y
	var crust := Color(0.10, 0.05, 0.05)
	var glow := Color(1.0, 0.55, 0.15, 0.55)
	draw_rect(Rect2(x0, ytop - PXS * 2.0, w, PXS * 3.0), crust)
	draw_rect(Rect2(x0, ytop + PXS, w, PXS), glow)
	draw_rect(Rect2(x0, ybot - PXS, w, PXS * 3.0), crust)
	draw_rect(Rect2(x0, ybot - PXS * 2.0, w, PXS), glow)

# ------------------------------------------------------------- mar da Costa ----
# O mar fica à DIREITA da cena, em casas inteiras de água (as mesmas do mapa e da maré
# do duelo: agua_clara/agua_escura animadas, espuma_aviso na areia que encosta na água).
# A costa é torta (entra mais em cima, foge para a direita embaixo), então a praia
# continua para fora da tela. A maré alaga e seca uma casa a mais em cada fileira.
# _sea = {"x": costa em y=0 (casas), "slope": quanto a costa recua por fileira,
#         "bend": curva da costa, "curl": quanto ela foge para a direita embaixo, "amp": 1 ou 2
#         casas de maré}
const SEA_PERIOD: float = 8.0
const SEA_DIR := "res://assets/sprites/biomas/costa/tabuleiro/agua/"
const SEA_ROWS := Vector2i(-11, 14)
const SEA_TINT := Color(0.55, 0.86, 0.9, 0.42)

# 0 = maré baixa, 1 = maré cheia (fica um tempo parada em cada ponta)
func _sea_tide() -> float:
	var v: float = sin(_t * TAU / SEA_PERIOD)
	return clampf(0.5 + 0.75 * v, 0.0, 1.0)

func _sea_shore(r: int) -> float:
	var rr: float = float(r)
	var curl: float = float(_sea.get("curl", 0.4)) * pow(maxf(0.0, rr - 0.5), 2.0)
	return float(_sea["x"]) + float(_sea.get("slope", 0.3)) * rr + float(_sea.get("bend", 0.5)) * sin(rr * 0.55 + 0.7) + curl

# primeira coluna sempre de água numa fileira
func _sea_col(r: int) -> int:
	return int(floor(_sea_shore(r) + 0.5))

# quanto a casa está alagada: 1 = mar, entre 0 e 1 = casa da maré, 0 = areia
func _sea_cell(c: Vector2i) -> float:
	var sc: int = _sea_col(c.y)
	if c.x >= sc:
		return 1.0
	var tide_cells: int = int(_sea.get("amp", 1))
	if c.x >= sc - tide_cells:
		var k: int = sc - c.x          # 1 = casa da maré mais perto do mar
		return clampf(_sea_tide() * float(tide_cells) - float(k - 1), 0.0, 1.0)
	return 0.0

func _sea_cell_of(p: Vector2) -> Vector2i:
	return Vector2i(int(floor(p.x / CELL + 0.5)), int(floor(p.y / CELL + 0.5)))

# está dentro da área que a água chega a cobrir (mar ou maré)?
func _sea_wet(p: Vector2) -> bool:
	if _sea.is_empty():
		return false
	var c: Vector2i = _sea_cell_of(p)
	return c.x >= _sea_col(c.y) - int(_sea.get("amp", 1))

func _sea_water_tex(c: Vector2i) -> Texture2D:
	var dark: bool = absi(c.x + c.y) % 2 == 1
	var fi: int = (int(_t * 2.5) + absi(c.x * 7 + c.y * 13) % 3) % 3
	return _tx(SEA_DIR + ("agua_escura_%d.png" if dark else "agua_clara_%d.png") % (fi + 1))

func _draw_sea_floor() -> void:
	var half := Vector2(CELL, CELL) / 2.0
	var tide_cells: int = int(_sea.get("amp", 1))
	for r in range(SEA_ROWS.x, SEA_ROWS.y):
		var sc: int = _sea_col(r)
		for c in range(sc - tide_cells, 17):
			var w: float = _sea_cell(Vector2i(c, r))
			if w <= 0.0:
				continue
			var t: Texture2D = _sea_water_tex(Vector2i(c, r))
			if t != null:
				draw_texture_rect(t, Rect2(_w2s(cell_pos(Vector2i(c, r)) - half), Vector2(CELL, CELL)), false, Color(1, 1, 1, w))
	# espuma na casa de areia que encosta na água (a arte encosta na borda ESQUERDA da casa:
	# gira para o lado da água). Na casa da maré, a espuma vai e volta junto com ela.
	var fi2: int = int(_t * 1.6) % 2
	var ft: Texture2D = _tx(SEA_DIR + "espuma_aviso_%d.png" % (fi2 + 1))
	if ft == null:
		return
	for r in range(SEA_ROWS.x, SEA_ROWS.y):
		for c in range(_sea_col(r) - tide_cells - 1, _sea_col(r) + 1):
			var cell := Vector2i(c, r)
			var dry: float = 1.0 - _sea_cell(cell)
			if dry <= 0.0:
				continue
			for d in [[Vector2i(1, 0), PI], [Vector2i(0, -1), PI / 2.0], [Vector2i(0, 1), -PI / 2.0]]:
				var wet: float = _sea_cell(cell + (d[0] as Vector2i))
				var al: float = minf(dry, wet)
				if al <= 0.02:
					continue
				draw_set_transform(_w2s(cell_pos(cell)), float(d[1]), Vector2.ONE)
				draw_texture_rect(ft, Rect2(-half, half * 2.0), false, Color(1, 1, 1, al))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# algas soltas na areia, onde a maré chega no máximo
	var wt: Texture2D = _tx(ART + "linha_algas_v.png")
	if wt != null:
		for r in range(SEA_ROWS.x, SEA_ROWS.y):
			var hsh: int = absi(r * 37 + 11)
			if hsh % 3 == 0:
				continue
			var seg_h: float = float(14 + hsh % 12)
			var src_y: float = float((hsh * 7) % int(wt.get_height() - seg_h))
			var cx: float = (float(_sea_col(r) - tide_cells) - 0.62) * CELL
			var cy: float = (float(r) - 0.5) * CELL + float(hsh % 5) * PXS * 4.0
			var dst := Rect2(_w2s(Vector2(cx - wt.get_width() * PXS * 0.5, cy)), Vector2(wt.get_width(), seg_h) * PXS)
			draw_texture_rect_region(wt, dst, Rect2(0, src_y, wt.get_width(), seg_h))

# Quem está dentro d'água fica tingido de água (o próprio sprite, de novo, por cima).
func _draw_sea_veil(a: Dictionary) -> void:
	var w: float = _sea_cell(_sea_cell_of(a["pos"]))
	if w <= 0.0 or a.get("flat", false):
		return
	var t: Texture2D = _actor_tex(a)
	if t == null:
		return
	var col: Color = SEA_TINT
	col.a *= w * float(a["alpha"])
	var sz: Vector2 = t.get_size() * PXS * float(a["scale"])
	var base: Vector2 = _w2s(a["pos"]) + (a["shake"] as Vector2)
	var tl: Vector2
	if a["piece"]:
		tl = (base + Vector2(-sz.x / 2.0, sz.x / 2.0 - sz.y - float(a["z"]))).round()
	else:
		tl = (base + Vector2(-sz.x / 2.0, CELL * 0.36 - sz.y - float(a["z"]))).round()
	draw_texture_rect(t, Rect2(tl, sz), false, col)

# Gêiser: estoura de tempos em tempos (o jato aparece, solta respingos e some).
func _geyser_tick(delta: float) -> void:
	var jet: Dictionary = actors["jet"]
	_jet_t -= delta
	if float(jet["alpha"]) > 0.0:
		if randf() < 0.5:
			var top: Vector2 = (jet["pos"] as Vector2) + Vector2(randf_range(-14, 14), CELL * 0.36 - randf_range(60, 160))
			_parts.append({"pos": top, "vel": Vector2(randf_range(-90, 90), randf_range(-160, -40)), "life": 0.9, "max": 0.9, "tex": null,
				"col": [Color(1.0, 0.62, 0.18), Color(1.0, 0.85, 0.4), Color(0.9, 0.9, 0.92, 0.8)][randi() % 3], "size": PXS, "grav": 380.0})
		if _jet_t <= 0.0:
			jet["alpha"] = 0.0
			_jet_t = randf_range(2.6, 4.2)
	elif _jet_t <= 0.0:
		_geyser_burst()

func _geyser_burst() -> void:
	if not actors.has("jet"):
		return
	actors["jet"]["alpha"] = 1.0
	_jet_t = 1.3
	Sfx.play("lava_mare", -10.0, 1.3)
	_dust((actors["mouth"]["pos"] as Vector2), 8)

# Morcegos de cristal: o bando acorda e sai voando pra fora da cena.

func _on_choice(event_id: String, choice_id: String) -> void:
	_choice = choice_id
	match event_id + "." + choice_id:
		"sandstorm.scavenge":
			# por baixo da areia, o último entalhe: um olho aberto
			if actors.has("stone"):
				_dust((actors["stone"]["pos"] as Vector2), 10)
				actors["stone"]["tex"] = _B("estela_olho")
				flash(Color(1.0, 0.85, 0.6), 0.35, 0.6)
				shake("stone", 3.0, 0.5)
		"sandstorm.cross":
			flash(Color(1.0, 0.7, 0.4), 0.55, 0.9)
			if actors.has("player"):
				shake("player", 4.0, 0.8)
		"crystal_vein.pry":
			_swap("vein", "vein_cristal_2")
		"mirror_shard.cover":
			_swap("mirror", "mirror_shard_coberto")
			actors["mirror"].erase("mirror")
		"ore_cart.brake":
			_swap("lever", "alavanca_puxada")
		"mirror_altar.offer":
			if actors.has("hand") and not skip:
				var h: Dictionary = actors["hand"]
				var tw := create_tween()
				tw.tween_method(func(k: float): h["alpha"] = k, 0.0, 0.85, 0.5)
		"sphinx.time", "sphinx.shadow", "sphinx.silence":
			_swap("sphinx", "sphinx_2")
		"echo_chamber.shout", "echo_chamber.whisper":
			if actors.has("wave"):
				actors["wave"]["scale"] = 3.0
		"notice_board.tear":
			if actors.has("lamp"):
				actors["lamp"].erase("frames")   # a lâmpada para de piscar e acende de vez
				_swap("lamp", "quadro_lampada_2")
		"expedition_camp.lamp":
			_swap("lamp", "exp_lampiao_2")
			sparkles(actors["lamp"]["pos"] as Vector2, Color(1.0, 0.85, 0.4), 14)
		"frozen_disc.hit":
			_swap("ice", "disco_gelo_2")
		"mountain_bell.ring", "mountain_bell.tap":
			_swap("arch", "sino_arco_2")
		"lost_forge.forge":
			sparkles(actors["anvil"]["pos"] as Vector2, Color(1.0, 0.6, 0.2), 20)
		"crown_mold.fill":
			_swap("mold", "molde_coroa_2")
			sparkles(actors["mold"]["pos"] as Vector2, Color(1.0, 0.85, 0.3), 18)
		"geyser.grab", "geyser.plug":
			_jet_t = minf(_jet_t, 0.5)
		"smelter.melt":
			sparkles(actors["pot"]["pos"] as Vector2, Color(1.0, 0.55, 0.15), 18)
		"ash_altar.offer":
			flash(Color(1.0, 0.45, 0.15), 0.25, 0.6)

# No desfecho (antes da animação padrão de ganho/perda).
func _on_result(event_id: String, kind: String, gold_delta: int, gained: bool, ambush: bool) -> void:
	var good: bool = gained or gold_delta > 0 or kind == "good"
	match event_id:
		"sarcophagus":
			_swap("sarc", "sarcophagus_aberto")
			if actors.has("cold"):
				actors["cold"]["alpha"] = 0.0
		"obelisk":
			if good:
				_swap("obelisk", "obelisk_2")
		"crystal_vein":
			if kind == "bad" and actors.has("rubble"):
				actors["rubble"]["alpha"] = 1.0
				shake("player", 10.0, 0.6)
				_dust(actors["rubble"]["pos"] + Vector2(0, CELL * 0.3), 18)
		"mirage":
			if kind == "bad" or good:
				# a miragem some
				for id in ["pond", "palm"]:
					if actors.has(id) and not skip:
						var a: Dictionary = actors[id]
						var tw := create_tween()
						tw.tween_method(func(k: float): a["alpha"] = (1.0 - k) * 0.85, 0.0, 1.0, 0.8)
		"ore_cart":
			if actors.has("cart"):
				actors["cart"].erase("frames")   # o carrinho para
		"mirror_altar":
			if actors.has("hand") and not skip:
				var h: Dictionary = actors["hand"]
				create_tween().tween_method(func(k: float): h["alpha"] = 0.85 * (1.0 - k), 0.0, 1.0, 0.6)
		"echo_chamber":
			if actors.has("wave"):
				actors["wave"]["scale"] = 2.0
		# ------------------------------------------------ mina (novos)
		"map_wall":
			if _choice == "paint":
				_swap("wall", "mapwall_parede_2")   # o borrão some e o mapa fica inteiro
				sparkles(actors["wall"]["pos"] as Vector2, Color(0.7, 0.95, 1.0), 26)
			elif _choice == "tear":
				shake("wall", 10.0, 0.6)
				_dust((actors["wall"]["pos"] as Vector2) + Vector2(0, CELL * 0.3), 20)
		# ------------------------------------------------ cume
		"frozen_disc":
			if _choice == "melt":
				_swap("ice", "disco_gelo_2")
				if actors.has("puddle") and not skip:
					var pd: Dictionary = actors["puddle"]
					create_tween().tween_method(func(k: float): pd["alpha"] = k, 0.0, 1.0, 0.8)
			elif _choice == "hit":
				sparkles(actors["ice"]["pos"] as Vector2, Color(0.8, 0.92, 1.0), 26)
				_dust(actors["ice"]["pos"] as Vector2, 14)
		"safety_rope":
			if _choice == "pull" and actors.has("sil") and not skip:
				var sl: Dictionary = actors["sil"]
				create_tween().tween_method(func(k: float): sl["alpha"] = k * 0.85, 0.0, 1.0, 1.2)
		"mountain_bell":
			if _choice == "tap":
				_swap("arch", "sino_arco")
			elif ambush:
				flash(Color(0.9, 0.95, 1.0), 0.5, 0.9)
				for i in range(30):
					_parts.append({"pos": (actors["arch"]["pos"] as Vector2) + Vector2(randf_range(-500, 500), randf_range(-420, -260)),
						"vel": Vector2(randf_range(-60, 60), randf_range(220, 420)), "life": 1.4, "max": 1.4, "tex": null,
						"col": Color(0.95, 0.97, 1.0, 0.9), "size": PXS * float(1 + randi() % 3), "grav": 120.0})
		"cable_car":
			if kind == "bad":
				shake("cabin", 14.0, 0.7)
		"ice_fishing":
			if ambush and actors.has("fish") and not skip:
				var f: Dictionary = actors["fish"]
				f["alpha"] = 1.0
				var tw := create_tween()
				tw.tween_method(func(k: float): f["z"] = sin(k * PI) * 110.0, 0.0, 1.0, 0.5)
		# ------------------------------------------------ caldeira
		"lost_forge":
			if _choice == "help" and actors.has("furnace"):
				shake("furnace", 3.0, 0.4)
				_dust((actors["furnace"]["pos"] as Vector2) + Vector2(0, -CELL * 0.8), 10)
		"geyser":
			if _choice == "plug" and kind == "good" and actors.has("jet"):
				actors["jet"]["alpha"] = 0.0
				actors.erase("jet")              # o gêiser engasga e para de vez
			elif kind == "bad" or ambush:
				_geyser_burst()
		"lava_stones":
			if kind == "bad" and actors.has("s2") and not skip:
				var st: Dictionary = actors["s2"]
				create_tween().tween_method(func(k: float): st["alpha"] = 1.0 - k, 0.0, 1.0, 0.7)
		# ------------------------------------------------ costa / arquivo
		"sleepy_lifeguard":
			if _choice == "wake":
				_swap("npc", "salvavidas_acordado")
				actors["npc"].erase("talk")
				shake("npc", 6.0, 0.4)
		"tide_scribe":
			if _choice == "erase":
				_swap("laws", "leis_areia_apagada")
		"seer_chapel":
			if _choice == "touch":
				_swap("statue", "estatua_disco_rachada")
				shake("statue", 5.0, 0.5)
			elif _choice == "shadow":
				actors["shadow"].erase("frames")   # a sombra para numa forma só, por um instante
		"rejected_section":
			if _choice == "topple":
				shake("shelf", 8.0, 0.5)
				_dust((actors["shelf"]["pos"] as Vector2) + Vector2(0, CELL * 0.2), 14)
		"capsized_boat":
			if _choice == "flip":
				shake("boat", 10.0, 0.5)
				_dust((actors["boat"]["pos"] as Vector2) + Vector2(0, CELL * 0.2), 16)
				if good and not ambush and not actors.has("fisher"):
					# o pescador sai de baixo do barco, encharcado
					_add_scene_actor("fisher", "pescador", Vector2i(3, -1), true)
					var fa: Dictionary = actors["fisher"]
					fa["alpha"] = 0.0
					create_tween().tween_method(func(k: float): fa["alpha"] = k, 0.0, 1.0, 0.6)
		"shallow_wreck":
			if kind == "bad" or ambush:
				shake("chest", 8.0, 0.5)
			elif good:
				_swap("chest", "bau_naufragio_aberto")
				sparkles(actors["chest"]["pos"] as Vector2, Color(1.0, 0.85, 0.35), 18)
		"stopped_clock":
			if _choice == "wind":
				shake("clock", 6.0, 0.6)
				if good:
					_swap("clock", "relogio_pe_andando")
					sparkles(actors["clock"]["pos"] as Vector2, Color(0.95, 0.85, 0.5), 22)
		"blank_book":
			if _choice == "swap" or _choice == "write":
				_swap("lectern", "atril_livro_escrito")
				sparkles(actors["lectern"]["pos"] as Vector2, Color(0.75, 0.6, 1.0), 20)
		"melted_statue":
			if _choice == "crown" and actors.has("crown") and not skip:
				var cr: Dictionary = actors["crown"]
				var from: Vector2 = (actors["statue"]["pos"] as Vector2) + Vector2(0, -CELL * 1.6)
				var to: Vector2 = cr["pos"]
				cr["alpha"] = 1.0
				create_tween().tween_method(func(k: float): cr["pos"] = from.lerp(to, k) + Vector2(0, -sin(k * PI) * 60.0), 0.0, 1.0, 0.5)

# Tempestade passando (rajadas de areia) e brilhinhos dos cristais na mina.
func _biome_ambient(delta: float) -> void:
	_ambient_t -= delta
	if _ambient_t > 0.0:
		return
	var vp: Vector2 = get_viewport_rect().size
	var origin: Vector2 = cam - focus
	if _storm:
		_ambient_t = 1.0   # os riscos de areia são desenhados em _draw_storm (mesmo estilo do mapa)
	elif biome == "cume":
		# neve caindo devagar
		_ambient_t = 0.06
		_parts.append({"pos": origin + Vector2(randf_range(0.0, vp.x), randf_range(-20.0, vp.y * 0.3)), "vel": Vector2(randf_range(-40, 10), randf_range(50, 100)),
			"life": 7.0, "max": 7.0, "tex": null, "col": Color(0.96, 0.98, 1.0, randf_range(0.55, 0.9)), "size": PXS * float(1 + randi() % 2), "grav": 0.0})
	elif biome == "caldeira":
		# brasas subindo do chão
		_ambient_t = randf_range(0.06, 0.14)
		_parts.append({"pos": origin + Vector2(randf_range(80.0, vp.x - 80.0), randf_range(vp.y * 0.35, vp.y - 120.0)), "vel": Vector2(randf_range(-25, 25), randf_range(-90, -35)),
			"life": 2.6, "max": 2.6, "tex": null, "col": [Color(1.0, 0.55, 0.15), Color(1.0, 0.78, 0.3), Color(0.95, 0.35, 0.1)][randi() % 3], "size": PXS, "grav": -8.0})
	elif biome == "costa":
		# respingos de espuma e brisa do mar
		_ambient_t = randf_range(0.12, 0.25)
		_parts.append({"pos": origin + Vector2(-10.0, randf_range(vp.y * 0.1, vp.y * 0.8)), "vel": Vector2(randf_range(160, 260), randf_range(-20, 20)),
			"life": 6.0, "max": 6.0, "tex": null, "col": Color(0.92, 0.97, 1.0, randf_range(0.35, 0.7)), "size": PXS, "grav": 0.0})
	elif biome == "arquivo":
		# poeira dourada parada no ar das estantes
		_ambient_t = randf_range(0.18, 0.34)
		_parts.append({"pos": origin + Vector2(randf_range(80.0, vp.x - 80.0), randf_range(60.0, vp.y - 200.0)), "vel": Vector2(randf_range(-8, 8), randf_range(-10, 4)),
			"life": 2.4, "max": 2.4, "tex": null, "col": Color(1.0, 0.86, 0.55, 0.8), "size": PXS, "grav": 0.0})
	else:
		_ambient_t = randf_range(0.15, 0.35)
		var p: Vector2 = origin + Vector2(randf_range(100.0, vp.x - 100.0), randf_range(80.0, vp.y - 200.0))
		var cc: Color = [Color(0.56, 0.42, 0.82), Color(0.66, 0.86, 0.94), Color(0.25, 0.61, 0.47)][randi() % 3]
		_parts.append({"pos": p, "vel": Vector2(0, randf_range(-14, -4)), "life": 1.4, "max": 1.4, "tex": null, "col": cc, "size": PXS, "grav": 0.0})

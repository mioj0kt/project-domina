class_name MapNode
extends RefCounted

enum NodeType {
	Começo,
	Duelo,
	DueloForte,
	Evento,
	Loja,
	Chefe,
	Aposta,
	Altar,
	Arcano   # acervo de Cartas (escolhe 1 de 3 / 2 de 5 / 1 dupla de 3)
}

var id: Vector2i
var type: NodeType = NodeType.Duelo
var position: Vector2 = Vector2.ZERO
var parents: Array[MapNode] = []
var children: Array[MapNode] = []

# Armazena Vector2i(linhas, colunas)
var board_size: Vector2i = Vector2i(8, 8)

# Mina dos Cristais: nodo escondido por uma área coberta até a peça entrar.
var covered: bool = false
var revealed: bool = false
var cave_id: int = -1          # gruta a que o nodo pertence (vários nodos podem dividir uma)
var cave_order: int = 0        # 0 e 1 = nodos ligados pelo túnel; 2 = nodo "de carona"
var cave_edge: bool = false    # a gruta tem túnel entre os dois primeiros

# Deserto das Torres: duelo coberto por uma tempestade de areia (o duelo ganha um efeito).
var storm: bool = false
var storm_id: int = -1

# Cume Congelado: duelo num glaciar de gelo fino / nodo em cima de uma ponte de corda
# (fileira do desfiladeiro). Os duelos ganham um efeito próprio.
var glacier: bool = false
var glacier_id: int = -1
var bridge: bool = false

# Caldeira: duelo chamuscado pela erupção / nodo da fileira da maré de lava.
# island: engolido pela lava e de pé numa ilha de basalto; sunk: afundou (sem acesso).
var scorched: bool = false
var tide: bool = false
var island: bool = false
var sunk: bool = false

# Arquivo das Horas: nó reescrito pelo Cronista (Capítulo Reescrito) / duelo que
# nasceu da reescrita (duelo rasurado: uma Lei de cada lado começa riscada).
var rewritten: bool = false
var rasurado: bool = false

# Disposição inicial das peças (ver Board.layout_cells); só duelos comuns/fortes sorteiam.
var board_layout: String = Board.LAYOUT_CLASSIC
# Duelo Forte: desafio do duelo (DuelChallenge.IDS). Sorteado na primeira vez que é lido.
var challenge: String = ""

func get_challenge() -> String:
	if type != NodeType.DueloForte:
		return ""
	if challenge == "":
		challenge = DuelChallenge.random_id()
	return challenge

func has_special_layout() -> bool:
	return board_layout != Board.LAYOUT_CLASSIC

func get_layout_text() -> String:
	return Board.layout_name(board_layout) if has_special_layout() else ""

func get_size_text() -> String:
	return "%dx%d" % [board_size.x, board_size.y]

class_name BoardPiece
extends RefCounted

const TEXTURE_WHITE_PATH: String = "res://assets/sprites/pieces/white.png"
const TEXTURE_BLACK_PATH: String = "res://assets/sprites/pieces/black.png"
const TEXTURE_WHITE_KING_PATH: String = "res://assets/sprites/pieces/white-king.png"
const TEXTURE_BLACK_KING_PATH: String = "res://assets/sprites/pieces/black-king.png"
const TEXTURE_MUMMY_PATH: String = "res://assets/sprites/pieces/mumia.png"
const TEXTURE_MUMMY_KING_PATH: String = "res://assets/sprites/pieces/mumia-king.png"
const TEXTURE_MUMMY_WHITE_PATH: String = "res://assets/sprites/pieces/mumia-branca.png"
const TEXTURE_MUMMY_WHITE_KING_PATH: String = "res://assets/sprites/pieces/mumia-king-branca.png"

var owner_team: int = Board.WHITE
var is_king: bool = false
var color_override: Color = Color.TRANSPARENT
# Árvore da floresta (chefe): peça neutra (owner_team = Board.NEUTRAL) que não
# anda, bloqueia a casa e pode ser capturada por qualquer lado (opcionalmente).
var is_tree: bool = false
# Sarcófago do Deserto (chefe): é uma "árvore" (neutro, bloqueia, derrubável
# pulando por cima) que, ao ser derrubada, libera uma múmia do chefe.
var is_sarcophagus: bool = false
# Cacto do Deserto (chefe): também é uma "árvore" neutra; quem o derruba pulando
# por cima se espeta e perde a próxima jogada.
var is_cactus: bool = false
# Rocha do Desabamento (chefe da Mina): também é uma "árvore" neutra (bloqueia,
# qualquer lado derruba pulando por cima, opcional); só muda o desenho.
var is_rock: bool = false
var is_shelf: bool = false
# Duelo contra "ele": forma do outro tabuleiro que a peça assume por alguns turnos
# ("peao", "torre", "cavalo", "bispo", "rainha", "rei"; "" = disco normal).
var chess_form: String = ""   # Arquivo das Horas: estante com rodinhas que desliza pela coluna (GearMod)
# Lampião (chefe da Mina): a peça presa (rooted_turns) está ofuscada pela luz,
# não enraizada — só muda o desenho do status.
var dazzled: bool = false
# Múmia (Sarcófagos): peça comum do chefe com sprite próprio.
var is_mummy: bool = false
# Sarcófago criado por CARTA: time de quem jogou a carta — a múmia nasce para ele
# (0 = sarcófago do chefe, que usa Board.mummy_team).
var mummy_owner: int = 0
# Emboscada: turnos (do dono da peça) em que ela NÃO pode se mover/capturar.
var rooted_turns: int = 0
# Herdeiro: turnos (do dono) restantes como Dama temporária; 0 = Dama normal ou comum.
var temp_king_turns: int = 0
# Lei do Luto: turnos (do dono) com escudo — a próxima captura contra a peça falha.
var shield_turns: int = 0
# Estopim: marcada; quando capturada, ela e as diagonais pegam fogo.
var fuse: bool = false
# Lei da Ponte de Recuo: esta peça já usou o seu recuo em ponte.
var back_hop_used: bool = false
var side_step_used: bool = false   # Lei do Desvio: o passo para o lado já foi usado
# Lei da Guarda Real: Dama inicial que NÃO conta para ativar a Morte Súbita.
var sd_exempt: bool = false
# --- Chefe do Cume ---
# Geada: turnos do dono parada e sozinha (0..3); com 3 vira gelo (frozen): não
# anda nem captura até uma peça aliada parar colada nela.
var frost: int = 0
var frozen: bool = false
# Ar Rarefeito: a peça presa (rooted_turns) está sem fôlego — só muda o desenho.
var winded: bool = false
# Luz Polar: escudo da aurora (a próxima captura contra ela falha).
var polar_shield: bool = false
# Carta Congelar: turnos (do dono) que a peça ainda fica congelada; ao zerar, descongela.
var freeze_turns: int = 0
# Costa do Farol (chefe): âncora (presa até uma aliada encostar na diagonal),
# beliscão do caranguejo (perde a próxima jogada) e o caranguejo em si (neutro).
var anchored: bool = false
var pinched: bool = false
var stunned: bool = false   # Tempestade: atingida pelo raio (perde a vez)
var is_crab: bool = false
# Destroço à deriva (chefe da Costa): obstáculo neutro que flutua de lado.
var is_debris: bool = false
var debris_dir: int = 1
# Bóia (carta): imune à correnteza e captura mesmo na água.
var buoy_turns: int = 0
# Arquivo das Horas: ponteiro do relógio (perde a próxima jogada) e
# Marca-Página (carta): se for capturada, volta para a casa marcada.
var clocked: bool = false
var bookmark_turns: int = 0
var bookmark_pos: Vector2i = Vector2i(-1, -1)
# --- Chefe da Caldeira ---
# Coroa Torta: Dama recém-coroada "sem acabamento": anda e captura só 1 casa até
# a primeira captura (aí vira Dama completa).

static func make_tree() -> BoardPiece:
	var t = BoardPiece.new(Board.NEUTRAL, false)
	t.is_tree = true
	return t

static func make_sarcophagus() -> BoardPiece:
	var t = BoardPiece.new(Board.NEUTRAL, false)
	t.is_tree = true
	t.is_sarcophagus = true
	return t

static func make_rock() -> BoardPiece:
	var t = BoardPiece.new(Board.NEUTRAL, false)
	t.is_tree = true
	t.is_rock = true
	return t

static func make_shelf() -> BoardPiece:
	var t = BoardPiece.new(Board.NEUTRAL, false)
	t.is_tree = true
	t.is_shelf = true
	return t

static func make_crab() -> BoardPiece:
	var t = BoardPiece.new(Board.NEUTRAL, false)
	t.is_tree = true
	t.is_crab = true
	return t

static func make_debris(dir: int) -> BoardPiece:
	var t = BoardPiece.new(Board.NEUTRAL, false)
	t.is_tree = true
	t.is_debris = true
	t.debris_dir = dir
	return t

static func make_cactus() -> BoardPiece:
	var t = BoardPiece.new(Board.NEUTRAL, false)
	t.is_tree = true
	t.is_cactus = true
	return t

func _init(p_owner: int = Board.WHITE, p_is_king: bool = false) -> void:
	owner_team = p_owner
	is_king = p_is_king

func get_texture() -> String:
	if is_mummy:
		# Múmia da cor do dono: branca (borda clara) ou preta (borda escura).
		if owner_team == Board.WHITE:
			return TEXTURE_MUMMY_WHITE_KING_PATH if is_king else TEXTURE_MUMMY_WHITE_PATH
		return TEXTURE_MUMMY_KING_PATH if is_king else TEXTURE_MUMMY_PATH
	if owner_team == Board.WHITE:
		return TEXTURE_WHITE_KING_PATH if is_king else TEXTURE_WHITE_PATH
	elif owner_team == Board.BLACK:
		return TEXTURE_BLACK_KING_PATH if is_king else TEXTURE_BLACK_PATH
	return ""

func clone() -> BoardPiece:
	var copy = BoardPiece.new(owner_team, is_king)
	copy.color_override = color_override
	copy.is_tree = is_tree
	copy.is_sarcophagus = is_sarcophagus
	copy.is_cactus = is_cactus
	copy.is_rock = is_rock
	copy.is_shelf = is_shelf
	copy.dazzled = dazzled
	copy.is_mummy = is_mummy
	copy.mummy_owner = mummy_owner
	copy.rooted_turns = rooted_turns
	copy.temp_king_turns = temp_king_turns
	copy.shield_turns = shield_turns
	copy.fuse = fuse
	copy.back_hop_used = back_hop_used
	copy.side_step_used = side_step_used
	copy.sd_exempt = sd_exempt
	copy.frost = frost
	copy.frozen = frozen
	copy.winded = winded
	copy.polar_shield = polar_shield
	copy.freeze_turns = freeze_turns
	copy.anchored = anchored
	copy.pinched = pinched
	copy.stunned = stunned
	copy.is_crab = is_crab
	copy.is_debris = is_debris
	copy.debris_dir = debris_dir
	copy.buoy_turns = buoy_turns
	copy.clocked = clocked
	copy.bookmark_turns = bookmark_turns
	copy.bookmark_pos = bookmark_pos
	copy.chess_form = chess_form
	return copy

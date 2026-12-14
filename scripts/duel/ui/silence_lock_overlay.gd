class_name SilenceLockOverlay
extends Control

# Silêncio: cobre UMA carta da mão (do jogador ou do inimigo) com correntes em
# X e um cadeado, enquanto aquele time estiver silenciado (Board.silenced_turns).
# Desenhado à mão em pixel art. Entra com as correntes "batendo" na carta e o
# cadeado caindo; some com o cadeado abrindo. rattle() sacode o cadeado (é
# chamado quando o jogador tenta usar uma carta silenciada).
#
# Uso: adicionar como último filho do widget da carta, em tela cheia nele.
#   for_human = true  -> mão de baixo (jogador)
#   for_human = false -> mão de cima (inimigo)

const GROUP_HUMAN := "silence_locks_human"
const GROUP_AI := "silence_locks_ai"

const C_OUT := Color("14101a")
const C_TINT := Color(0.07, 0.06, 0.14, 0.62)
const C_CHAIN := Color("8d97b5")
const C_CHAIN_LIGHT := Color("c9d2ea")
const C_CHAIN_DARK := Color("4c5370")
const C_LOCK := Color("6d7799")
const C_LOCK_LIGHT := Color("aab6d8")
const C_LOCK_DARK := Color("3d4360")
const C_KEYHOLE := Color("0e0b14")
const C_RUNE := Color(0.7, 0.8, 1.0)

var for_human: bool = true
var _t: float = 0.0           # 0 = escondido, 1 = trancado (anima entre os dois)
var _on: bool = false
var _rattle: float = 0.0      # 1 -> 0, sacudida do cadeado
var _turns: int = 0
var _font: Font = preload("res://assets/fonts/domina_serifa.ttf")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_to_group(GROUP_HUMAN if for_human else GROUP_AI)
	# carta nova comprada já silenciada: aparece trancada direto
	_on = _silenced_turns() > 0
	_t = 1.0 if _on else 0.0

func rattle() -> void:
	_rattle = 1.0
	queue_redraw()

func _silenced_turns() -> int:
	var host = get_tree().current_scene if is_inside_tree() else null
	if host == null or not ("board" in host) or host.board == null:
		return 0
	var team: int = host.human_team if for_human else host.ai_team
	return int(host.board.silenced_turns.get(team, 0))

func _process(delta: float) -> void:
	_turns = _silenced_turns()
	var want: bool = _turns > 0
	if want != _on:
		_on = want
	var target := 1.0 if _on else 0.0
	if not is_equal_approx(_t, target):
		_t = move_toward(_t, target, delta * (2.6 if _on else 3.2))
	_rattle = maxf(0.0, _rattle - delta * 2.2)
	visible = _t > 0.0
	if visible:
		queue_redraw()

func _px(p: Vector2, s: float) -> Vector2:
	return (p / s).floor() * s

func _draw() -> void:
	if _t <= 0.0:
		return
	var w: float = size.x
	var h: float = size.y
	var P: float = maxf(2.0, floor(w / 50.0))   # tamanho do "pixel"
	var e: float = ease(clampf(_t, 0.0, 1.0), 0.4)
	var a: float = clampf(_t * 1.6, 0.0, 1.0)

	# véu escuro por cima da carta (as cores da carta ficam apagadas)
	draw_rect(Rect2(Vector2.ZERO, size), Color(C_TINT, C_TINT.a * a))

	# correntes em X: entram esticando dos cantos para o centro
	var m: float = P * 3.0
	var corners := [[Vector2(m, m), Vector2(w - m, h - m)], [Vector2(w - m, m), Vector2(m, h - m)]]
	for pair in corners:
		var a0: Vector2 = pair[0]
		var a1: Vector2 = pair[1]
		var mid: Vector2 = (a0 + a1) * 0.5
		var p0: Vector2 = mid.lerp(a0, e)
		var p1: Vector2 = mid.lerp(a1, e)
		_draw_chain(p0, p1, P, a)

	# cadeado: cai de cima e balança um pouco ao assentar; sacode no rattle()
	var shake: float = sin(_rattle * 38.0) * _rattle * P * 2.0
	var drop: float = (1.0 - e) * -h * 0.35
	var c := Vector2(w * 0.5 + shake, h * 0.52 + drop)
	var open_amt: float = 0.0 if _on else (1.0 - _t)   # sumindo: a alça abre
	_draw_lock(_px(c, P), P, a, open_amt)

	# turnos restantes, numa plaquinha embaixo do cadeado
	if _turns > 0 and _t > 0.6:
		var txt := str(_turns)
		var fs: int = int(P * 6.0)
		var bw: float = P * 7.0
		var bh: float = P * 6.0
		var br := Rect2(_px(Vector2(c.x - bw * 0.5, c.y + P * 9.0), P), Vector2(bw, bh))
		draw_rect(br.grow(P), Color(C_OUT, a))
		draw_rect(br, Color(0.18, 0.2, 0.32, a))
		draw_string(_font, Vector2(br.position.x, br.position.y + bh * 0.5 + fs * 0.32), Loc.t(txt),
				HORIZONTAL_ALIGNMENT_CENTER, bw, fs, Color(C_RUNE, a))

# Corrente: elos alternando de lado (deitado / em pé) ao longo da linha.
func _draw_chain(p0: Vector2, p1: Vector2, P: float, a: float) -> void:
	var dir: Vector2 = p1 - p0
	var length: float = dir.length()
	if length < P * 2.0:
		return
	dir /= length
	var step: float = P * 4.0
	var n: int = int(length / step)
	for i in range(n + 1):
		var q: Vector2 = _px(p0 + dir * (i * step), P)
		var flat: bool = i % 2 == 0
		var lw: float = P * (4.0 if flat else 2.0)
		var lh: float = P * (2.0 if flat else 4.0)
		var r := Rect2(q - Vector2(lw, lh) * 0.5, Vector2(lw, lh))
		draw_rect(r.grow(P), Color(C_OUT, a))
		draw_rect(r, Color(C_CHAIN, a))
		# brilho em cima, sombra embaixo
		draw_rect(Rect2(r.position, Vector2(r.size.x, P)), Color(C_CHAIN_LIGHT, a))
		draw_rect(Rect2(Vector2(r.position.x, r.end.y - P), Vector2(r.size.x, P)), Color(C_CHAIN_DARK, a))

# Cadeado em pixel: alça em arco (abre ao sumir), corpo com rebites e fechadura.
func _draw_lock(c: Vector2, P: float, a: float, open_amt: float) -> void:
	var bw: float = P * 12.0
	var bh: float = P * 9.0
	var body := Rect2(c - Vector2(bw * 0.5, 0.0), Vector2(bw, bh))
	# alça: dois pilares + topo, levantando quando abre
	var lift: float = floor(open_amt * 3.0) * P
	var sw: float = P * 8.0
	var sh: float = P * 7.0
	var sx: float = c.x - sw * 0.5
	var sy: float = body.position.y - sh - lift
	# o pilar esquerdo continua preso no corpo; o direito se solta quando abre
	var pillars := [Rect2(sx, sy + P * 2.0, P * 2.0, sh - P * 2.0 + lift), Rect2(sx + sw - P * 2.0, sy + P * 2.0, P * 2.0, sh - P * 2.0)]
	var top := [Rect2(sx + P, sy + P, sw - P * 2.0, P * 2.0), Rect2(sx + P * 2.0, sy, sw - P * 4.0, P)]
	for r in pillars + top:
		draw_rect(r.grow(P), Color(C_OUT, a))
	for r in pillars + top:
		draw_rect(r, Color(C_LOCK_DARK, a))
	for r in top:
		draw_rect(Rect2(r.position, Vector2(r.size.x, P)), Color(C_LOCK_LIGHT, a))
	# corpo
	draw_rect(body.grow(P), Color(C_OUT, a))
	draw_rect(body, Color(C_LOCK, a))
	draw_rect(Rect2(body.position, Vector2(bw, P)), Color(C_LOCK_LIGHT, a))
	draw_rect(Rect2(body.position + Vector2(0.0, P), Vector2(P, bh - P)), Color(C_LOCK_LIGHT, a * 0.7))
	draw_rect(Rect2(Vector2(body.position.x, body.end.y - P), Vector2(bw, P)), Color(C_LOCK_DARK, a))
	draw_rect(Rect2(Vector2(body.end.x - P, body.position.y + P), Vector2(P, bh - P)), Color(C_LOCK_DARK, a))
	# rebites
	for rv in [Vector2(P * 1.0, P * 1.0), Vector2(bw - P * 2.0, P * 1.0), Vector2(P * 1.0, bh - P * 2.0), Vector2(bw - P * 2.0, bh - P * 2.0)]:
		draw_rect(Rect2(body.position + rv, Vector2(P, P)), Color(C_LOCK_DARK, a))
	# fechadura: furo redondo + fenda
	var k := Vector2(c.x - P, body.position.y + P * 3.0)
	draw_rect(Rect2(k, Vector2(P * 2.0, P * 2.0)), Color(C_KEYHOLE, a))
	draw_rect(Rect2(k + Vector2(0.0, P * 2.0), Vector2(P * 2.0, P * 2.0)), Color(C_KEYHOLE, a))

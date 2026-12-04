class_name NetSync
extends RefCounted

# Retrato do tabuleiro para o VERSUS: o que é preciso para os dois PCs
# conferirem se estão iguais (hash) e, se não estiverem, copiar o estado de
# quem jogou. Vai sempre no referencial do host (NetSession.flip).
#
# Usa reflexão nas variáveis do Board e da BoardPiece: peças inteiras (campos
# simples), dicionários de casas (chave = Vector2i, valor simples) e números.
# O que não é simples (listas de objetos, direções) fica de fora — é raro,
# e a próxima jogada corrige.

const SKIP_BOARD := ["rows", "cols", "grid", "human_team_color", "ai_team_color", "rule_pipeline",
	"is_simulation", "layout_id", "skin_id", "_known_kings", "_known_pieces", "initial_piece_count"]
const COL_FIELDS := ["beacon_col", "refuge_col"]
const SIMPLE := [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING]

static func _vars(obj: Object) -> Array:
	var out: Array = []
	for p in obj.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out.append(p["name"])
	return out

static func _piece_data(p: BoardPiece, ns: NetSession) -> Dictionary:
	var d: Dictionary = {}
	for n in _vars(p):
		var v = p.get(n)
		var t := typeof(v)
		if t in SIMPLE:
			d[n] = v
		elif t == TYPE_VECTOR2I:
			d[n] = ns.flip(v)
	return d

static func snapshot(board: Board) -> Dictionary:
	var ns := NetSession.get_inst()
	var cells: Dictionary = {}
	for r in range(board.rows):
		for c in range(board.cols):
			var p: BoardPiece = board.grid[r][c]
			if p != Board.EMPTY:
				cells[ns.flip(Vector2i(c, r))] = _piece_data(p, ns)
	var tiles: Dictionary = {}
	var nums: Dictionary = {}
	for n in _vars(board):
		if n in SKIP_BOARD:
			continue
		var v = board.get(n)
		var t := typeof(v)
		if t == TYPE_DICTIONARY:
			var dd: Dictionary = {}
			var ok := true
			for k in v.keys():
				var kt := typeof(k)
				if kt != TYPE_VECTOR2I and kt != TYPE_INT:
					ok = false
					break
				var nk = ns.flip(k) if kt == TYPE_VECTOR2I else k
				var val = v[k]
				dd[nk] = val if typeof(val) in SIMPLE else true   # complexo: só a presença
			if ok:
				tiles[n] = dd
		elif t in SIMPLE:
			nums[n] = ns.flip_col(v) if n in COL_FIELDS else v
	return {"cells": cells, "tiles": tiles, "nums": nums}

# Hash estável (ordena as chaves) só do que importa para o jogo.
static func digest(snap: Dictionary) -> int:
	return _canon(snap).hash()

static func _canon(v) -> String:
	match typeof(v):
		TYPE_DICTIONARY:
			var keys: Array = v.keys()
			var parts: Array = []
			for k in keys:
				parts.append(_canon(k) + ":" + _canon(v[k]))
			parts.sort()
			return "{" + ",".join(parts) + "}"
		TYPE_VECTOR2I:
			return "%d_%d" % [v.x, v.y]
		TYPE_FLOAT:
			return "%.3f" % v
		_:
			return str(v)

# Copia o retrato para o tabuleiro (peças recriadas; casas sobrescritas).
static func apply(board: Board, snap: Dictionary) -> void:
	var ns := NetSession.get_inst()
	for r in range(board.rows):
		for c in range(board.cols):
			board.grid[r][c] = Board.EMPTY
	var cells: Dictionary = snap.get("cells", {})
	for k in cells.keys():
		var pos: Vector2i = ns.flip(k)
		if not board.is_valid_pos(pos.y, pos.x):
			continue
		var data: Dictionary = cells[k]
		var p := BoardPiece.new(int(data.get("owner_team", Board.WHITE)), bool(data.get("is_king", false)))
		for n in data.keys():
			var v = data[n]
			p.set(n, ns.flip(v) if typeof(v) == TYPE_VECTOR2I else v)
		board.grid[pos.y][pos.x] = p
	var tiles: Dictionary = snap.get("tiles", {})
	for n in tiles.keys():
		var cur = board.get(n)
		if typeof(cur) != TYPE_DICTIONARY:
			continue
		var src: Dictionary = tiles[n]
		var dst: Dictionary = {}
		for k in src.keys():
			var lk = ns.flip(k) if typeof(k) == TYPE_VECTOR2I else k
			var old = cur.get(lk)
			# valor complexo (só "presença" no retrato): mantém o que já havia
			dst[lk] = old if (old != null and not (typeof(old) in SIMPLE)) else src[k]
		board.set(n, dst)
	var nums: Dictionary = snap.get("nums", {})
	for n in nums.keys():
		var v = nums[n]
		board.set(n, ns.flip_col(v) if n in COL_FIELDS else v)
	board.sync_crowns(false)
	board.sync_losses(false)


# Onde dois retratos diferem (para o log de divergência).
static func diff(a: Dictionary, b: Dictionary, limit: int = 6) -> Array:
	var out: Array = []
	for sec in ["cells", "tiles", "nums"]:
		var da: Dictionary = a.get(sec, {})
		var db: Dictionary = b.get(sec, {})
		var keys: Array = da.keys()
		for k in db.keys():
			if not keys.has(k):
				keys.append(k)
		for k in keys:
			if _canon(da.get(k)) != _canon(db.get(k)):
				if sec == "cells" and da.has(k) and db.has(k):
					for f in da[k].keys():
						if _canon(da[k].get(f)) != _canon(db[k].get(f)):
							out.append("%s %s.%s: %s / %s" % [sec, _canon(k), f, da[k].get(f), db[k].get(f)])
				elif sec == "tiles":
					out.append("tiles %s: %s / %s" % [k, _canon(da.get(k)), _canon(db.get(k))])
				else:
					out.append("%s %s: %s / %s" % [sec, _canon(k), _canon(da.get(k)), _canon(db.get(k))])
				if out.size() >= limit:
					return out
	return out

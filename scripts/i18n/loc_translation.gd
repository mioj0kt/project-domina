class_name LocTranslation
extends Translation

# Tradução para inglês do jogo inteiro sem mexer nos textos do código: o Godot
# pergunta a esta Translation o que mostrar no lugar de cada texto (Label, Button,
# tooltip... fazem isso sozinhos; o que é desenhado à mão passa por Loc.t()).
#
# Como acha a tradução de um texto em português:
#   1. igual a uma chave de EXACT;
#   2. encaixa num modelo de TEMPLATES, em que {0} {1}... são as partes que mudam
#      (números, nomes). As partes que mudam também são traduzidas se forem
#      textos conhecidos (ex.: o nome de uma carta dentro de uma frase);
#   3. texto de várias linhas: traduz linha por linha.
# O que não acha volta igual (fica em português). Os dados ficam em en_strings.gd.

const DATA := preload("res://scripts/i18n/en_strings.gd")

var _tpls: Array = []        # [[RegEx, [índices dos {n} na ordem], modelo em inglês, pedaço fixo mais longo]]
var _cache: Dictionary = {}
var _upper: Dictionary = {}  # "TEXTO EM MAIÚSCULAS" -> tradução em maiúsculas (títulos que o código põe em caixa alta)

func _init() -> void:
	locale = "en"
	for k in DATA.EXACT:
		var up: String = String(k).to_upper()
		if not _upper.has(up):
			_upper[up] = String(DATA.EXACT[k]).to_upper()
	var keys: Array = DATA.TEMPLATES.keys()
	# os modelos com mais texto fixo primeiro (mais específicos)
	keys.sort_custom(func(a, b): return _fixed_len(a) > _fixed_len(b))
	for k in keys:
		var src: String = k
		var pat := "(?s)^"
		var order: Array = []
		var longest := ""
		var i := 0
		var rx_ph := RegEx.create_from_string("\\{(\\d+)\\}")
		for m in rx_ph.search_all(src):
			var chunk: String = src.substr(i, m.get_start() - i)
			pat += _escape(chunk)
			if chunk.length() > longest.length():
				longest = chunk
			pat += "(.+?)"
			order.append(int(m.get_string(1)))
			i = m.get_end()
		var tail: String = src.substr(i)
		pat += _escape(tail) + "$"
		if tail.length() > longest.length():
			longest = tail
		var rx := RegEx.create_from_string(pat)
		if rx.is_valid():
			_tpls.append([rx, order, String(DATA.TEMPLATES[k]), longest])

static func _fixed_len(s: String) -> int:
	return RegEx.create_from_string("\\{\\d+\\}").sub(s, "", true).length()

static func _escape(s: String) -> String:
	var out := ""
	for ch in s:
		if "\\^$.|?*+()[]{}".contains(ch):
			out += "\\" + ch
		else:
			out += ch
	return out

func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var s := String(src_message)
	if s.is_empty():
		return src_message
	if _cache.has(s):
		return _cache[s]
	var r: String = _lookup(s, 0)
	if _cache.size() > 20000:
		_cache.clear()
	_cache[s] = r
	return r

func lookup(s: String) -> String:
	return String(_get_message(s, &""))

func _lookup(s: String, depth: int) -> String:
	if DATA.EXACT.has(s):
		return DATA.EXACT[s]
	if _upper.has(s):
		return _upper[s]
	if depth > 3:
		return s
	for t in _tpls:
		var longest: String = t[3]
		if longest != "" and not s.contains(longest):
			continue
		var m: RegExMatch = (t[0] as RegEx).search(s)
		if m == null:
			continue
		var out: String = t[2]
		var order: Array = t[1]
		for gi in range(order.size()):
			var part: String = m.get_string(gi + 1)
			out = out.replace("{%d}" % int(order[gi]), _lookup(part, depth + 1))
		return out
	# várias linhas: traduz cada uma
	if s.contains("\n"):
		var lines := s.split("\n")
		var changed := false
		for li in range(lines.size()):
			var tl := _lookup(lines[li], depth + 1) if lines[li] != "" else ""
			if tl != lines[li]:
				lines[li] = tl
				changed = true
		if changed:
			return "\n".join(lines)
	# espaços em volta: traduz o miolo
	var st := s.strip_edges()
	if st != s and st != "":
		var tm := _lookup(st, depth + 1)
		if tm != st:
			return s.replace(st, tm)
	return s

class_name Loc
extends RefCounted

# Idioma do jogo. Inglês é o padrão; o português é o texto original do código.
# Quem troca é o SettingsMenu (Configurações > IDIOMA), e a escolha fica salva.
# Labels, botões e tooltips se traduzem sozinhos quando o idioma muda; texto
# desenhado à mão (draw_string) passa por Loc.t().

const LANGS: Array = ["en", "pt"]
const LANG_NAMES: Dictionary = {"en": "ENGLISH", "pt": "PORTUGUÊS"}

static var lang: String = ""
static var _tr: LocTranslation = null
static var _added: bool = false

static func set_lang(l: String) -> void:
	if not LANGS.has(l):
		l = "en"
	if _tr == null:
		_tr = LocTranslation.new()
	lang = l
	if l == "en":
		if not _added:
			TranslationServer.add_translation(_tr)
			_added = true
		TranslationServer.set_locale("en")
	else:
		# sem a tradução registrada, o português (o texto do código) aparece como está
		if _added:
			TranslationServer.remove_translation(_tr)
			_added = false
		TranslationServer.set_locale("pt_BR")

# Texto desenhado à mão: traduz se o jogo estiver em inglês.
static func t(s) -> String:
	var str_s := String(s)
	if lang != "en" or _tr == null:
		return str_s
	return _tr.lookup(str_s)

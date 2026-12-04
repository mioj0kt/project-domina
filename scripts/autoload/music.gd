class_name Music
extends Node
# Trilha sonora do jogo. Um nó próprio (criado na primeira chamada, filho da raiz,
# então sobrevive à troca de cenas) toca no canal "Music" com fade cruzado.
# Uso: Music.play("menu") | Music.play("floresta") | Music.play("") = fade out.
# Se a faixa pedida já está tocando, não reinicia (menu -> meta -> menu continua).
# Duelos: Music.play_duel("floresta") toca seções de 8 compassos sorteadas (sem repetir a
# anterior), cada uma em 2 camadas sincronizadas (base + tensão). Music.set_tension(0..1)
# faz a camada de tensão subir/descer; Music.muffle(true/false) abafa tudo (moeda girando).
# As faixas são geradas por tools/music_gen.py e tools/music_duel.py (Caldeira: tools/music_caldeira.py).

const TRACKS := {
	"menu": "res://assets/audio/musica/mapa/menu.ogg",
	"floresta": "res://assets/audio/musica/mapa/floresta.ogg",
	"deserto": "res://assets/audio/musica/mapa/deserto.ogg",
	"mina": "res://assets/audio/musica/mapa/mina.ogg",
	"cume": "res://assets/audio/musica/mapa/cume.ogg",
	"caldeira": "res://assets/audio/musica/mapa/caldeira.ogg",
	"espelho": "res://assets/audio/musica/mapa/espelho.ogg",
	"costa": "res://assets/audio/musica/mapa/costa.ogg",       # tools/music_costa_arquivo.py
	"arquivo": "res://assets/audio/musica/mapa/arquivo.ogg",   # tools/music_costa_arquivo.py
	"irmao": "res://assets/audio/musica/mapa/irmao.ogg",       # tools/music_irmao.py
	# epílogo "lá": a mesma canção arranjada por bioma, todas com o mesmo comprimento
	# (trocadas com sync = true); tools/music_epilogo.py
	"epi_prologo": "res://assets/audio/musica/epilogo/prologo.ogg",
	"epi_floresta": "res://assets/audio/musica/epilogo/floresta.ogg",
	"epi_deserto": "res://assets/audio/musica/epilogo/deserto.ogg",
	"epi_mina": "res://assets/audio/musica/epilogo/mina.ogg",
	"epi_cume": "res://assets/audio/musica/epilogo/cume.ogg",
	"epi_caldeira": "res://assets/audio/musica/epilogo/caldeira.ogg",
	"epi_costa": "res://assets/audio/musica/epilogo/costa.ogg",
	"epi_arquivo": "res://assets/audio/musica/epilogo/arquivo.ogg",
	"epi_irmao": "res://assets/audio/musica/epilogo/irmao.ogg",
}
# (+6 dB em relação à versão antiga: a trilha estava baixa mesmo no 100%)
const TRACK_DB := {"menu": -1.0, "floresta": -2.0, "deserto": -2.0, "mina": -2.0, "cume": -2.0, "caldeira": -2.0, "espelho": 0.0, "costa": -2.0, "arquivo": -2.0, "irmao": -2.0,
	"epi_prologo": -2.0, "epi_floresta": -2.0, "epi_deserto": -2.0, "epi_mina": -2.0, "epi_cume": -2.0,
	"epi_caldeira": -2.0, "epi_costa": -2.0, "epi_arquivo": -2.0, "epi_irmao": -3.0}
const SILENT_DB := -60.0
# Seções de duelo: musica/duelo/<bioma>/ e musica/duelo/chefe_<bioma>/ (os nomes dos
# arquivos continuam os que tools/music_*.py geram).
const DUEL_DIR := "res://assets/audio/musica/duelo/"

const DUEL_SECTIONS := {"floresta": 6, "deserto": 6, "mina": 6, "cume": 6, "caldeira": 6, "boss_floresta": 6, "boss_deserto": 6, "boss_mina": 6, "boss_cume": 6, "boss_caldeira": 6, "costa": 6, "arquivo": 6, "boss_costa": 6, "boss_arquivo": 6, "irmao": 6, "boss_irmao": 6, "boss_ele": 6}
const DUEL_SD_SECTIONS := {"floresta": 2, "deserto": 2, "mina": 2, "cume": 2, "caldeira": 2, "boss_floresta": 2, "boss_deserto": 2, "boss_mina": 2, "boss_cume": 2, "boss_caldeira": 2, "costa": 2, "arquivo": 2, "boss_costa": 2, "boss_arquivo": 2, "irmao": 2, "boss_irmao": 2, "boss_ele": 2}   # Morte Súbita: andamento maior, mais seco e urgente
# Biomas sem seções de duelo próprias usam as de outro (provisório).
const DUEL_ALIAS := {}
const DUEL_BASE_DB := -3.0

## Chave de duelo que realmente tem seções (aplica DUEL_ALIAS); "" se nenhuma.
static func duel_key(key: String) -> String:
	key = String(DUEL_ALIAS.get(key, key))
	return key if DUEL_SECTIONS.has(key) else ""
const DUEL_TENSION_DB := -2.0
# Andamento das faixas que têm algo no cenário batendo junto (marretas da Caldeira).
# Tem que bater com tools/music_caldeira.py. Toda faixa/seção começa num tempo forte.
const TRACK_BPM := {"caldeira": 84.0}
const DUEL_BPM := {"caldeira": 96.0, "boss_caldeira": 108.0}
const DUEL_SD_BPM := {"caldeira": 128.0, "boss_caldeira": 136.0}
const MUFFLE_HZ := 900.0
const OPEN_HZ := 20500.0

static var _inst: Music = null
# --- duelo
var _duel_biome: String = ""
var _duel_on: bool = false
var _duel_master: float = 0.0       # 0..1 (fade geral do duelo)
var _duel_master_target: float = 0.0
var _tension: float = 0.0
var _tension_target: float = 0.0
var _slots: Array = []              # 2 slots: {"base": player, "tens": player, "len": float, "live": bool}
var _slot_cur: int = 0
var _last_section: int = -1
var _sd_on: bool = false
var _last_sd: int = -1
var _lpf: AudioEffectLowPassFilter = null
var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _active: AudioStreamPlayer = null
var _current: String = ""
var _tween: Tween = null

## Quantos tempos (batidas) já tocaram na faixa atual, já descontando a latência da
## saída de áudio (para o que se vê bater junto com o que se ouve). -1 se a faixa que
## está tocando não tem andamento conhecido (TRACK_BPM / DUEL_BPM).
static func beat_time() -> float:
	if _inst == null:
		return -1.0
	return _inst._beat_time()

func _beat_time() -> float:
	var p: AudioStreamPlayer = null
	var bpm: float = 0.0
	if _duel_on:
		var cur: Dictionary = _slots[_slot_cur]
		if cur["live"]:
			p = cur["base"]
		bpm = float((DUEL_SD_BPM if _sd_on else DUEL_BPM).get(_duel_biome, 0.0))
	elif _current != "" and _active != null:
		p = _active
		bpm = float(TRACK_BPM.get(_current, 0.0))
	if p == null or bpm <= 0.0 or not p.playing:
		return -1.0
	var pos: float = p.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	return maxf(0.0, pos) * bpm / 60.0

func _duel_folder() -> String:
	return _duel_biome.replace("boss_", "chefe_")

## sync = true: a faixa nova começa no mesmo ponto em que a anterior estava (faixas
## com o mesmo andamento e o mesmo comprimento, como os arranjos do epílogo): a troca
## soa como a mesma música mudando de instrumentos, sem recomeçar.
static func play(track: String, fade: float = 1.6, sync: bool = false) -> void:
	if _inst == null or not is_instance_valid(_inst):
		var loop := Engine.get_main_loop()
		if not (loop is SceneTree):
			return
		_inst = Music.new()
		(loop as SceneTree).root.add_child.call_deferred(_inst)
	# adiado: a raiz pode estar "ocupada" montando a cena que chamou isto
	_inst._go.call_deferred(track, fade, sync)

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Sfx.ensure_buses()
	_a = _make_player()
	_b = _make_player()
	for i in range(2):
		_slots.append({"base": _make_player(), "tens": _make_player(), "len": 0.0, "live": false, "gain": 1.0, "gain_t": 1.0})
	var bus := AudioServer.get_bus_index("Music")
	if bus != -1:
		_lpf = AudioEffectLowPassFilter.new()
		_lpf.cutoff_hz = OPEN_HZ
		AudioServer.add_bus_effect(bus, _lpf)

func _make_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.volume_db = SILENT_DB
	add_child(p)
	return p

func _go(track: String, fade: float, sync: bool = false) -> void:
	_brk_target = 0.0   # trocou de música: nada de quebra pendurada
	_brk = 0.0
	if _brk_amp != null:
		_brk_amp.volume_db = 0.0
		_brk_pitch.pitch_scale = 1.0
		_brk_enable(false)
	var was_duel := _duel_on
	_muffle(false, 0.2)   # nunca deixa o filtro preso (ex.: moeda interrompida por troca de cena)
	if was_duel:
		_duel_stop(fade)
	if track == _current and not was_duel:
		return
	_current = track
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var old := _active
	var start_at: float = 0.0
	if sync and old != null and old.playing:
		start_at = old.get_playback_position() + AudioServer.get_time_since_last_mix()
	if old != null:
		var tw_out := create_tween()
		tw_out.tween_property(old, "volume_db", SILENT_DB, fade)
		tw_out.tween_callback(old.stop)
	if track == "" or not TRACKS.has(track):
		_active = null
		return
	var stream: AudioStream = load(TRACKS[track])
	if stream == null:
		_active = null
		return
	if "loop" in stream:
		stream.loop = true
	var nxt: AudioStreamPlayer = _b if old == _a else _a
	nxt.stream = stream
	nxt.volume_db = SILENT_DB
	if start_at > 0.0 and stream.get_length() > 0.0:
		start_at = fmod(start_at, stream.get_length())
	nxt.play(start_at)
	_active = nxt
	_tween = create_tween()
	_tween.tween_property(nxt, "volume_db", float(TRACK_DB.get(track, -8.0)), fade)

# ----------------------------------------------------------------- duelos ---
static func play_duel(biome: String, fade: float = 1.5) -> void:
	_ensure_inst()
	_inst._duel_start.call_deferred(biome, fade)

# Morte Súbita: troca (com fade rápido) para as seções próprias, mais rápidas e urgentes.
static func sudden_death() -> void:
	_ensure_inst()
	_inst._sd_start.call_deferred()

static func set_tension(v: float, _time: float = 1.2) -> void:
	_ensure_inst()
	_inst._tension_target = clampf(v, 0.0, 1.0)

# Abafa a música (filtro passa-baixa) enquanto algo importante acontece; false = solta.
static func muffle(on: bool, time: float = 0.3) -> void:
	_ensure_inst()
	_inst._muffle.call_deferred(on, time)

# --- A música quebrando (duelo contra "ele"). amount 0..1: quanto mais alto, mais a
# trilha falha: cortes curtos (notas faltando), picotes, chiado de bits (LOFI),
# afinação oscilando e "fita arrastando" (afinação caindo e voltando).
# Music.set_break(0) desliga tudo e tira os efeitos do caminho.
static func set_break(amount: float) -> void:
	_ensure_inst()
	if _inst != null:
		_inst._brk_target = 0.0 if _inst._airy else clampf(amount, 0.0, 1.0)

# Suspiro: a música respira (eco largo, graves mais leves) e a quebra some na hora.
# Usado enquanto as peças estão nas formas do outro tabuleiro (duelo contra "ele").
static func set_airy(on: bool, time: float = 1.4) -> void:
	_ensure_inst()
	if _inst != null:
		_inst._set_airy.call_deferred(on, time)

var _airy: bool = false
var _airy_rev: AudioEffectReverb = null
var _airy_hpf: AudioEffectHighPassFilter = null

func _set_airy(on: bool, time: float) -> void:
	var bus := AudioServer.get_bus_index("Music")
	if bus == -1:
		return
	if _airy_rev == null:
		_airy_rev = AudioEffectReverb.new()
		_airy_rev.room_size = 0.85
		_airy_rev.damping = 0.25
		_airy_rev.spread = 1.0
		_airy_rev.wet = 0.0
		_airy_rev.dry = 1.0
		_airy_hpf = AudioEffectHighPassFilter.new()
		_airy_hpf.cutoff_hz = 20.0
		AudioServer.add_bus_effect(bus, _airy_hpf)
		AudioServer.add_bus_effect(bus, _airy_rev)
	_airy = on
	if on:
		# a música para de quebrar na hora
		_brk = 0.0
		_brk_target = 0.0
		if _brk_amp != null:
			_brk_amp.volume_db = 0.0
			_brk_pitch.pitch_scale = 1.0
			_brk_enable(false)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_airy_rev, "wet", 0.38 if on else 0.0, time)
	tw.tween_property(_airy_hpf, "cutoff_hz", 320.0 if on else 20.0, time)

# Um tranco na música agora (junto com um rasgo de tela): picote rápido.
static func glitch(strength: float = 1.0) -> void:
	_ensure_inst()
	if _inst != null and _inst._brk > 0.0:
		_inst._brk_chop(strength)

var _brk: float = 0.0
var _brk_target: float = 0.0
var _brk_amp: AudioEffectAmplify = null
var _brk_dist: AudioEffectDistortion = null
var _brk_pitch: AudioEffectPitchShift = null
var _brk_next: float = 0.0
var _brk_t: float = 0.0
var _brk_gate: float = 1.0       # 1 = música passa; 0 = cortada
var _brk_gate_until: float = 0.0
var _brk_drag: float = 0.0       # 0..1 queda de afinação ("fita arrastando")
var _brk_chops: int = 0
var _brk_chop_next: float = 0.0

func _brk_setup() -> void:
	var bus := AudioServer.get_bus_index("Music")
	if bus == -1 or _brk_amp != null:
		return
	_brk_dist = AudioEffectDistortion.new()
	_brk_dist.mode = AudioEffectDistortion.MODE_LOFI
	_brk_dist.pre_gain = 0.0
	_brk_dist.post_gain = -2.0
	_brk_dist.drive = 0.0
	_brk_dist.keep_hf_hz = 16000.0
	_brk_pitch = AudioEffectPitchShift.new()
	_brk_pitch.pitch_scale = 1.0
	_brk_amp = AudioEffectAmplify.new()
	_brk_amp.volume_db = 0.0
	for e in [_brk_dist, _brk_pitch, _brk_amp]:
		AudioServer.add_bus_effect(bus, e)
	_brk_enable(false)

func _brk_index(e: AudioEffect) -> int:
	var bus := AudioServer.get_bus_index("Music")
	for i in range(AudioServer.get_bus_effect_count(bus)):
		if AudioServer.get_bus_effect(bus, i) == e:
			return i
	return -1

func _brk_enable(on: bool) -> void:
	var bus := AudioServer.get_bus_index("Music")
	for e in [_brk_dist, _brk_pitch, _brk_amp]:
		var i := _brk_index(e)
		if i >= 0:
			AudioServer.set_bus_effect_enabled(bus, i, on)

func _brk_chop(strength: float) -> void:
	_brk_chops = randi_range(3, 3 + int(5.0 * clampf(strength, 0.0, 1.0)))
	_brk_chop_next = 0.0

func _brk_process(delta: float) -> void:
	if _brk <= 0.0 and _brk_target <= 0.0:
		return
	_brk_setup()
	if _brk_amp == null:
		return
	var was_on: bool = _brk > 0.0
	_brk = move_toward(_brk, _brk_target, delta * 0.25)
	if _brk <= 0.0:
		_brk_amp.volume_db = 0.0
		_brk_pitch.pitch_scale = 1.0
		_brk_enable(false)
		return
	if not was_on:
		_brk_enable(true)
	_brk_t += delta
	# chiado de bits sobe com a quebra
	_brk_dist.drive = lerpf(0.0, 0.55, _brk)
	_brk_dist.keep_hf_hz = lerpf(16000.0, 2500.0, _brk)
	# cortes curtos (notas faltando): mais frequentes e mais longos com a quebra
	if _brk_t >= _brk_next:
		_brk_next = _brk_t + randf_range(lerpf(7.0, 0.9, _brk), lerpf(11.0, 2.2, _brk))
		var kind: float = randf()
		if kind < 0.55:
			_brk_gate = 0.0
			_brk_gate_until = _brk_t + randf_range(0.05, lerpf(0.12, 0.35, _brk))
		elif kind < 0.8 or _brk < 0.5:
			_brk_chop(_brk)
		else:
			_brk_drag = 1.0   # a fita arrasta
	# picote: liga/desliga rápido algumas vezes
	if _brk_chops > 0 and _brk_t >= _brk_chop_next:
		_brk_chops -= 1
		_brk_gate = 0.0 if _brk_gate > 0.5 else 1.0
		_brk_gate_until = _brk_t + 0.045
		_brk_chop_next = _brk_t + 0.05
	elif _brk_gate < 1.0 and _brk_t >= _brk_gate_until:
		_brk_gate = 1.0
	_brk_amp.volume_db = 0.0 if _brk_gate > 0.5 else -60.0
	# afinação: oscila cada vez mais, e cai quando a fita arrasta
	_brk_drag = move_toward(_brk_drag, 0.0, delta * 1.6)
	var wob: float = sin(_brk_t * 2.3) * 0.012 * _brk + sin(_brk_t * 7.1) * 0.006 * _brk
	var drag: float = -0.28 * sin(_brk_drag * PI) * _brk
	_brk_pitch.pitch_scale = clampf(1.0 + wob + drag, 0.6, 1.2)

static func _ensure_inst() -> void:
	if _inst == null or not is_instance_valid(_inst):
		var loop := Engine.get_main_loop()
		if not (loop is SceneTree):
			return
		_inst = Music.new()
		(loop as SceneTree).root.add_child.call_deferred(_inst)

func _muffle(on: bool, time: float) -> void:
	if _lpf == null:
		return
	var tw := create_tween()
	tw.tween_property(_lpf, "cutoff_hz", MUFFLE_HZ if on else OPEN_HZ, time)

func _duel_start(biome: String, fade: float) -> void:
	if not DUEL_SECTIONS.has(biome):
		return
	if _duel_on and _duel_biome == biome:
		return
	_muffle(false, 0.2)
	# tira a trilha comum (menu/mapa) em fade
	if _current != "":
		_current = ""
		if _active != null:
			var old := _active
			var tw := create_tween()
			tw.tween_property(old, "volume_db", SILENT_DB, fade)
			tw.tween_callback(old.stop)
			_active = null
	_duel_biome = biome
	_duel_on = true
	_duel_master_target = 1.0
	_tension = 0.0
	_tension_target = 0.0
	_sd_on = false
	for sl in _slots:
		sl["live"] = false
	_start_section(0, false)

func _sd_start() -> void:
	if not _duel_on or _sd_on or not DUEL_SD_SECTIONS.has(_duel_biome):
		return
	_sd_on = true
	var old := _slot_cur
	_slots[old]["gain_t"] = 0.0
	_start_section(1 - old, true)

func _duel_stop(_fade: float) -> void:
	_duel_master_target = 0.0
	_duel_on = false      # _process termina o fade e para os players

func _pick_section() -> int:
	var n: int = int(DUEL_SECTIONS[_duel_biome])
	var s := randi() % n + 1
	if n > 1 and s == _last_section:
		s = s % n + 1
	_last_section = s
	return s

func _start_section(slot_i: int, fade_in: bool) -> void:
	var sl: Dictionary = _slots[slot_i]
	var base_path: String
	var tens_path: String
	if _sd_on:
		var n: int = int(DUEL_SD_SECTIONS[_duel_biome])
		var k := randi() % n + 1
		if n > 1 and k == _last_sd:
			k = k % n + 1
		_last_sd = k
		base_path = DUEL_DIR + "%s/duel_%s_sd%d.ogg" % [_duel_folder(), _duel_biome, k]
		tens_path = ""
	else:
		var sec := _pick_section()
		base_path = DUEL_DIR + "%s/duel_%s_s%d_base.ogg" % [_duel_folder(), _duel_biome, sec]
		tens_path = DUEL_DIR + "%s/duel_%s_s%d_tensao.ogg" % [_duel_folder(), _duel_biome, sec]
	if not ResourceLoader.exists(base_path):
		return
	var bs: AudioStream = load(base_path)
	var ts: AudioStream = load(tens_path) if (tens_path != "" and ResourceLoader.exists(tens_path)) else null
	sl["base"].stream = bs
	sl["tens"].stream = ts
	sl["len"] = bs.get_length()
	sl["live"] = true
	sl["gain"] = 0.0 if fade_in else 1.0
	sl["gain_t"] = 1.0
	sl["base"].play()
	if ts != null:
		sl["tens"].play()
	_slot_cur = slot_i

func _process(delta: float) -> void:
	if _inst != self:
		return
	_brk_process(delta)
	# fade geral
	_duel_master = move_toward(_duel_master, _duel_master_target, delta / 1.5)
	_tension = move_toward(_tension, _tension_target, delta / 2.0)
	var mdb: float = linear_to_db(maxf(_duel_master, 0.0001))
	var tdb: float = linear_to_db(maxf(_tension, 0.0001)) * 0.6   # sobe suave, sem salto
	for sl in _slots:
		if not sl["live"]:
			continue
		sl["gain"] = move_toward(float(sl["gain"]), float(sl["gain_t"]), delta * 3.0)
		var gdb: float = linear_to_db(maxf(float(sl["gain"]), 0.0001))
		sl["base"].volume_db = DUEL_BASE_DB + mdb + gdb
		sl["tens"].volume_db = DUEL_TENSION_DB + mdb + maxf(tdb, -50.0) + gdb
		if float(sl["gain_t"]) <= 0.0 and float(sl["gain"]) <= 0.001:
			sl["base"].stop()
			sl["tens"].stop()
			sl["live"] = false
	if not _duel_on:
		if _duel_master <= 0.001:
			for sl in _slots:
				if sl["live"]:
					sl["base"].stop()
					sl["tens"].stop()
					sl["live"] = false
		return
	# encadeia a próxima seção um pouquinho antes do fim da atual (sem buraco)
	var cur: Dictionary = _slots[_slot_cur]
	if cur["live"] and cur["base"].playing and float(cur["len"]) - cur["base"].get_playback_position() < 0.10:
		var nxt := 1 - _slot_cur
		_start_section(nxt, false)
	for sl in _slots:
		if sl["live"] and not sl["base"].playing:
			sl["tens"].stop()
			sl["live"] = false

class_name PeopleVoice
extends Node
## Voices for everyone who talks, offline.
##
## Kinds, picked in Settings (stored in user://people.cfg):
##   * "spoken": real words. First choice is the voice bank: lines rendered
##     ahead of time by a neural voice (Kokoro, tools/voices/), one cast
##     voice per person, stored as res://audio/voices/<voice>/<hash>.ogg,
##     one clip per sentence. A line plays from the bank when every one of
##     its sentences is there. Otherwise the computer's own text-to-speech
##     voice says it (needs audio/general/text_to_speech = true) and, in
##     debug builds, the missing sentences are written to
##     user://voice_missing.tsv so `python tools/voices/render.py` can
##     render them next time.
##   * "murmur": a sung-speech babble synthesised here, like the voices in
##     many story games: every person has their own pitch, throat size
##     (formants), speed, breathiness and gravel, and the vowels follow the
##     words being typed. No files, no network.
##   * "off".
## The dialogue box tells us each line (DialogueBox.line_shown); barks in the
## world come through say_at().

const CFG := "user://people.cfg"
const MODES := ["spoken", "murmur", "off"]
const MODE_NAMES := {"spoken": "Spoken words", "murmur": "Murmur (story-game babble)", "off": "Off"}
const RATE := 16000
const MAX_SECONDS := 4.0
const BANK_DIR := "res://audio/voices"
const MISSING_LOG := "user://voice_missing.tsv"
## Strangers (merchants, rivals, anyone not on the roster) share this pool.
const STRANGERS_MALE := ["stranger_m0", "stranger_m1", "stranger_m2"]
const STRANGERS_FEMALE := ["stranger_f0", "stranger_f1", "stranger_f2"]
## How far a bark from the bank carries.
const BARK_RANGE := 28.0

## Vowel formants (Hz) for an adult male throat; scaled per person.
const VOWELS := {
	"a": [730.0, 1090.0], "e": [530.0, 1840.0], "i": [300.0, 2250.0],
	"o": [570.0, 840.0], "u": [320.0, 900.0], "y": [400.0, 1900.0],
}

var mode := "spoken"
var volume := 0.9
var _tts_voices: Array = []      # [{id, sex}]
var _tts_ok := false
var _player: AudioStreamPlayer
var _speaking_tts := false
var _line_serial := 0
var _tables := {}                # "who|vowel" -> PackedFloat32Array (one cycle)
var _tasks: Array = []
var _missing_logged := {}        # paths already written to MISSING_LOG this run


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "DialogueVoice"
	_player.bus = _voice_bus()
	add_child(_player)
	_load_settings()
	_find_tts_voices()


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG) == OK:
		mode = str(cfg.get_value("voice", "mode", mode))
		volume = float(cfg.get_value("voice", "volume", volume))
	if not MODES.has(mode):
		mode = "spoken"


func set_mode(m: String) -> void:
	mode = m if MODES.has(m) else "spoken"
	_save_settings()


func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	_save_settings()


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("voice", "mode", mode)
	cfg.set_value("voice", "volume", volume)
	cfg.save(CFG)


func _find_tts_voices() -> void:
	_tts_voices.clear()
	_tts_ok = false
	if DisplayServer.get_name() == "headless" or not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return
	for v in DisplayServer.tts_get_voices():
		var lang := str(v.get("language", ""))
		if not lang.begins_with("en"):
			continue
		var n := str(v.get("name", "")).to_lower()
		var sex := "female" if (n.contains("zira") or n.contains("hazel") or n.contains("susan") or n.contains("female")
				or n.contains("aria") or n.contains("jenny") or n.contains("libby") or n.contains("sonia") or n.contains("catherine")) else "male"
		_tts_voices.append({"id": v.get("id", ""), "sex": sex, "name": v.get("name", "")})
	_tts_ok = not _tts_voices.is_empty()


## True when spoken words can actually play.
func can_speak() -> bool:
	return _tts_ok or has_bank()


## True when the rendered voice bank is in the game.
func has_bank() -> bool:
	return DirAccess.dir_exists_absolute(BANK_DIR)


func active_mode() -> String:
	if mode == "spoken" and not can_speak():
		return "murmur"
	return mode


static func _voice_bus() -> StringName:
	for b in [&"Voice", &"Dialogue"]:
		if AudioServer.get_bus_index(b) != -1:
			return b
	return &"Master"


# ------------------------------------------------------------------ hooks

func watch(box: Node) -> void:
	if box.has_signal("line_shown") and not box.is_connected("line_shown", _on_line):
		box.connect("line_shown", _on_line)
	if box.has_signal("box_closed") and not box.is_connected("box_closed", stop):
		box.connect("box_closed", stop)


func _on_line(who: String, text: String) -> void:
	stop()
	if who == "" or who.to_lower() == "you":
		return
	speak(who, text)


## Speaks a dialogue line now (not positional).
func speak(who: String, text: String) -> void:
	var m := active_mode()
	if m == "off":
		return
	var clean := _plain(text)
	var v := PeopleRoster.voice_for(who)
	if m == "spoken":
		var clips := bank_clips(who, text)
		if not clips.is_empty():
			_play_clips(_player, clips)
			return
		if _tts_ok:
			_tts(clean, v)
			return
	_murmur_async(who, clean, v, _player)


## A bark in the world, from `node`'s position. Rendered voice when the bank
## has the line; otherwise murmur, or system words if you are right next to them.
func say_at(who: String, text: String, node: Node3D, listener: Node3D = null) -> void:
	var m := active_mode()
	if m == "off" or node == null or not is_instance_valid(node):
		return
	var v := PeopleRoster.voice_for(who)
	var p := node.get_node_or_null("BarkVoice") as AudioStreamPlayer3D
	if p == null:
		p = AudioStreamPlayer3D.new()
		p.name = "BarkVoice"
		p.position = Vector3(0, 1.6, 0)
		p.unit_size = 7.0
		p.max_distance = BARK_RANGE
		p.bus = _voice_bus()
		node.add_child(p)
	if m == "spoken":
		var clips := bank_clips(who, text)
		if not clips.is_empty():
			_play_clips(p, clips)
			return
		if _tts_ok and listener and is_instance_valid(listener) and listener.global_position.distance_to(node.global_position) < 6.0 and not _speaking_tts:
			_tts(_plain(text), v, false)
			return
	_murmur_async(who, _plain(text), v, p)


# ------------------------------------------------------------------ voice bank

## Which cast voice in the bank speaks for `who`: their roster key, or one of
## the stranger voices picked from the name (stable, and the same sex as
## PeopleRoster.voice_for gives them).
static func bank_voice(who: String) -> String:
	var key := PeopleRoster.key_for_name(who)
	if key != "":
		return key
	var h := absi(who.hash())
	var pool: Array = STRANGERS_FEMALE if (h % 2) == 1 else STRANGERS_MALE
	return pool[(h / 13) % pool.size()]


static var _regex := {}


## A compiled pattern, built once: lines are split and hashed every time
## someone talks, so compiling them every time was wasted main-thread work.
static func _re(pattern: String) -> RegEx:
	var r: RegEx = _regex.get(pattern)
	if r == null:
		r = RegEx.create_from_string(pattern)
		_regex[pattern] = r
	return r


## The words of a line as they are said: no BBCode, no *actions*, single spaces.
static func spoken_text(text: String) -> String:
	var t := _re("\\[[^\\]]*\\]").sub(text, "", true)
	t = _re("\\*[^*]*\\*").sub(t, " ", true)
	t = t.replace("*", "").replace("\n", " ")
	t = _re("\\s+").sub(t, " ", true)
	return t.strip_edges()


## A line split into sentences, each one clip in the bank. Pieces with no
## letters ("...") are dropped.
static func sentences(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var t := spoken_text(text)
	var cur := ""
	var i := 0
	while i < t.length():
		var c := t[i]
		cur += c
		if c in ".!?":
			# Swallow the rest of "...", "?!", and closing quotes or brackets.
			while i + 1 < t.length() and t[i + 1] in ".!?\"')":
				i += 1
				cur += t[i]
			if i + 1 >= t.length() or t[i + 1] == " ":
				_add_sentence(out, cur)
				cur = ""
		i += 1
	_add_sentence(out, cur)
	return out


static func _add_sentence(out: PackedStringArray, s: String) -> void:
	s = s.strip_edges()
	if _re("[A-Za-z0-9]").search(s) != null:
		out.append(s)


## Where the clip of one sentence in one voice lives.
static func bank_path(voice: String, sentence: String) -> String:
	var k := _re("\\s+").sub(sentence.strip_edges().to_lower(), " ", true)
	return "%s/%s/%s.ogg" % [BANK_DIR, voice, k.md5_text().substr(0, 16)]


## Clips for a whole line in `who`'s voice, in order, or [] if any piece is
## missing (then nothing plays from the bank: never two voices in one line).
## A sentence that is missing whole is tried once more split at its first
## comma, which catches quirks like "Darling, " stuck on the front of a line.
func bank_clips(who: String, text: String) -> Array:
	if not has_bank():
		return []
	var voice := bank_voice(who)
	var out: Array = []
	var missing: Array = []
	for s in sentences(text):
		var p := bank_path(voice, s)
		if ResourceLoader.exists(p):
			out.append(p)
			continue
		var cut := s.find(", ")
		if cut > 0:
			var a := bank_path(voice, s.substr(0, cut + 1))
			var b := bank_path(voice, s.substr(cut + 2))
			if ResourceLoader.exists(a) and ResourceLoader.exists(b):
				out.append(a)
				out.append(b)
				continue
		missing.append([p, s])
	if not missing.is_empty():
		_log_missing(voice, missing)
		return []
	return out


func _log_missing(voice: String, missing: Array) -> void:
	if not OS.is_debug_build():
		return
	var f := FileAccess.open(MISSING_LOG, FileAccess.READ_WRITE if FileAccess.file_exists(MISSING_LOG) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	for m in missing:
		if _missing_logged.has(m[0]):
			continue
		_missing_logged[m[0]] = true
		f.store_line("%s\t%s\t%s" % [voice, String(m[0]).get_file().get_basename(), m[1]])
	f.close()


## Plays clips back to back on `player` (2D or 3D). Each clip already ends in
## a short breath of silence, so they run straight on.
func _play_clips(player: Node, paths: Array) -> void:
	_line_serial += 1
	if player == _player and _speaking_tts:
		DisplayServer.tts_stop()
		_speaking_tts = false
	var stream: AudioStream
	if paths.size() == 1:
		stream = load(paths[0])
	else:
		var pl := AudioStreamPlaylist.new()
		pl.loop = false
		pl.shuffle = false
		pl.fade_time = 0.0
		pl.stream_count = mini(paths.size(), AudioStreamPlaylist.MAX_STREAMS)
		for i in pl.stream_count:
			pl.set_list_stream(i, load(paths[i]))
		stream = pl
	if stream == null:
		return
	player.stream = stream
	var db := linear_to_db(maxf(volume, 0.001))
	if player is AudioStreamPlayer:
		(player as AudioStreamPlayer).volume_db = db
	elif player is AudioStreamPlayer3D:
		(player as AudioStreamPlayer3D).volume_db = db + 3.0
	player.play()


func stop() -> void:
	_line_serial += 1
	if _player and _player.playing:
		_player.stop()
	if _speaking_tts and DisplayServer.get_name() != "headless":
		DisplayServer.tts_stop()
	_speaking_tts = false


func _tts(text: String, v: Dictionary, interrupt := true) -> void:
	var sex: String = v.get("sex", "male")
	var pool := _tts_voices.filter(func(x): return x.sex == sex)
	if pool.is_empty():
		pool = _tts_voices
	# Same person, same voice: pick from the pitch so it's stable.
	var idx := int(float(v.get("f0", 120.0)) * 7.0) % pool.size()
	# System voices sound most human near their own pitch and a little quicker
	# than their default, so the roster's values are only leaned on lightly.
	var pitch := clampf(lerpf(1.0, float(v.get("tts_pitch", 1.0)), 0.35), 0.75, 1.3)
	var rate := clampf(float(v.get("tts_rate", 1.0)) * 1.25, 1.1, 1.6)
	if pool.size() == 1 and sex == "female" and _tts_voices.all(func(x): return x.sex == "male"):
		pitch = minf(pitch + 0.45, 2.0)   # only a male voice installed: lift it
	DisplayServer.tts_speak(text, pool[idx].id, int(volume * 100.0), pitch, rate, 0, interrupt)
	_speaking_tts = true


static func _plain(text: String) -> String:
	var re := _re("\\[[^\\]]*\\]")
	var t := re.sub(text, "", true)
	return t.replace("*", "").strip_edges()


# ------------------------------------------------------------------ murmur synth

func _murmur_async(who: String, text: String, v: Dictionary, player: Node) -> void:
	_line_serial += 1
	var serial := _line_serial
	var tables := _tables_for(who, v)
	var seed_value := randi()
	var voice := v.duplicate(true)   # the worker gets its own copy: v can change on the main thread
	var task := func() -> void:
		var wav := PeopleVoice.synth(text, voice, tables, seed_value)
		_play_when_ready.call_deferred(wav, player, serial)
	_tasks.append(WorkerThreadPool.add_task(task))


func _process(_delta: float) -> void:
	for id in _tasks.duplicate():
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			_tasks.erase(id)


func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()


func _play_when_ready(wav: AudioStreamWAV, player: Node, serial: int) -> void:
	if not is_instance_valid(player) or wav == null:
		return
	if player == _player and serial != _line_serial:
		return   # the line was skipped before the voice was ready
	player.stream = wav
	if player is AudioStreamPlayer:
		(player as AudioStreamPlayer).volume_db = linear_to_db(maxf(volume, 0.001))
	elif player is AudioStreamPlayer3D:
		(player as AudioStreamPlayer3D).volume_db = linear_to_db(maxf(volume, 0.001)) - 2.0
	player.play()


## One cycle of each vowel for this person, built once.
func _tables_for(who: String, v: Dictionary) -> Dictionary:
	var out := {}
	for vow in VOWELS:
		var k: String = who + "|" + str(vow)
		if not _tables.has(k):
			_tables[k] = PeopleVoice.vowel_table(vow, float(v.get("f0", 120.0)), float(v.get("formant", 1.0)))
		out[vow] = _tables[k]
	return out


## A single glottal cycle shaped by the vowel's formants (additive synthesis).
static func vowel_table(vowel: String, f0: float, formant: float, n := 512) -> PackedFloat32Array:
	var f: Array = VOWELS.get(vowel, VOWELS["a"])
	var f1: float = f[0] * formant
	var f2: float = f[1] * formant
	var f3: float = 2600.0 * formant
	var t := PackedFloat32Array()
	t.resize(n)
	var harmonics := int(minf(5000.0 / f0, 48.0))
	var amps := PackedFloat32Array()
	for k in range(1, harmonics + 1):
		var hz := k * f0
		var a := 1.0 / pow(k, 0.65)
		a *= _res(hz, f1, 90.0) + 0.75 * _res(hz, f2, 130.0) + 0.25 * _res(hz, f3, 220.0) + 0.04
		amps.append(a)
	var peak := 0.0
	for i in n:
		var s := 0.0
		var ph := TAU * float(i) / float(n)
		for k in amps.size():
			s += amps[k] * sin(ph * (k + 1))
		t[i] = s
		peak = maxf(peak, absf(s))
	if peak > 0.0:
		for i in n:
			t[i] /= peak
	return t


static func _res(hz: float, center: float, bw: float) -> float:
	var x := (hz - center) / bw
	return 1.0 / (1.0 + x * x)


## The babble for a whole line: one syllable per vowel group, pauses at
## punctuation, a falling (or for questions rising) tune at the end.
static func synth(text: String, v: Dictionary, tables: Dictionary, seed_value: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var f0: float = float(v.get("f0", 120.0))
	var speed: float = float(v.get("speed", 4.5)) * 1.3   # people talk quicker than the roster numbers
	var breath: float = float(v.get("breath", 0.2))
	var growl: float = float(v.get("growl", 0.0))
	var syl := _syllables(text)
	if syl.is_empty():
		return null
	var data := PackedFloat32Array()
	var limit := int(MAX_SECONDS * RATE)
	var phase := 0.0
	var count := 0
	for s in syl:
		if data.size() >= limit:
			break
		if s.pause > 0.0:
			var pad := int(s.pause * RATE)
			for i in pad:
				data.append(0.0)
			continue
		count += 1
		var dur := (1.0 / speed) * rng.randf_range(0.7, 1.15) * (1.35 if s.stress else 1.0)
		var samples := int(dur * RATE)
		var tab: PackedFloat32Array = tables.get(s.vowel, tables.get("a"))
		var n := tab.size()
		var contour := 1.0 + 0.09 * sin(count * 1.7) + rng.randf_range(-0.05, 0.05)
		if s.end == "?":
			contour *= 1.18
		elif s.end == ".":
			contour *= 0.86
		if s.stress:
			contour *= 1.08
		var noise_len := int(0.018 * RATE) if s.consonant else 0
		var attack := int(0.012 * RATE)
		var release := int(0.035 * RATE)
		for i in samples:
			var tt := float(i) / float(samples)
			var glide := 1.0 + (0.06 if s.end == "?" else -0.04) * tt
			var hz := f0 * contour * glide
			phase += hz / RATE
			if phase >= 1.0:
				phase -= floorf(phase)
			var w := tab[int(phase * n) % n]
			if growl > 0.0:
				# Vocal fry: every other cycle quieter.
				var cyc := int(phase * 2.0) % 2
				w *= 1.0 - growl * 0.45 * float(cyc)
			var env := 1.0
			if i < attack:
				env = float(i) / attack
			elif i > samples - release:
				env = maxf(float(samples - i) / release, 0.0)
			var nz := rng.randf_range(-1.0, 1.0)
			var out := w * (1.0 - breath * 0.5) + nz * breath * 0.18
			if i < noise_len:
				out = out * 0.4 + nz * 0.35
			data.append(out * env * 0.55)
		# A breath between syllables.
		for i in int(0.012 * RATE):
			data.append(0.0)
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav


## Splits text into syllables: [{vowel, consonant, stress, end, pause}].
static func _syllables(text: String) -> Array:
	var out: Array = []
	var words := text.split(" ", false)
	for wi in words.size():
		var w: String = words[wi].to_lower()
		var groups: Array = []
		var prev_vowel := false
		var lead_consonant := false
		for c in w:
			var is_v := "aeiouy".contains(c)
			if is_v and not prev_vowel:
				groups.append({"vowel": c, "consonant": lead_consonant})
			if not is_v and c.to_upper() != c.to_lower():
				lead_consonant = true
			elif is_v:
				lead_consonant = false
			prev_vowel = is_v
		if groups.is_empty() and w.to_upper() != w.to_lower():
			groups.append({"vowel": "a", "consonant": true})
		var end := ""
		if w.ends_with("?"):
			end = "?"
		elif w.ends_with(".") or w.ends_with("!"):
			end = "."
		for gi in groups.size():
			var g: Dictionary = groups[gi]
			g["stress"] = gi == 0 and groups.size() > 1
			g["end"] = end if gi == groups.size() - 1 else ""
			g["pause"] = 0.0
			out.append(g)
		if w.ends_with(",") or w.ends_with(";") or w.ends_with(":"):
			out.append({"pause": 0.12})
		elif end != "" or w.ends_with("..."):
			out.append({"pause": 0.24})
	return out

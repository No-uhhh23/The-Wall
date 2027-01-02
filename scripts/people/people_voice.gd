class_name PeopleVoice
extends Node
## Voices for everyone who talks, offline.
##
## Kinds, picked in Settings (stored in user://people.cfg):
##   * "spoken": real words. First choice is the voice bank: lines rendered
##     ahead of time by a neural voice (Kokoro, tools/voices/), one cast
##     voice per person, stored as res://audio/voices/<voice>/<hash>.ogg,
##     one clip per sentence. A line plays from the bank when every one of
##     its sentences is there. Only a build with no bank at all lets the
##     computer's own text-to-speech voice talk instead. In
##     debug builds the missing sentences are written to
##     user://voice_missing.tsv so `python tools/voices/render.py` can
##     render them next time.
##   * "off".
## A line nobody recorded is silent: the words on screen say it. (There used
## to be a made-up babble for those. It sounded awful; do not bring it back.)
## The dialogue box tells us each line (DialogueBox.line_shown); barks in the
## world come through say_at().
## Nothing is read from disk on the main thread: the lists of all voices are read once
## at the start, a clip on a worker when somebody speaks, one after the other. The words
## never wait for it, and a clip whose line is over by then is dropped.

const CFG := "user://people.cfg"
const MODES := ["spoken", "off"]
const MODE_NAMES := {"spoken": "Spoken words", "off": "Off"}
const BANK_DIR := "res://audio/voices"
const MISSING_LOG := "user://voice_missing.tsv"
## Strangers (merchants, rivals, anyone not on the roster) share this pool.
const ShopPeople := preload("res://scripts/alchemy/explorers.gd")
const TownTales := preload("res://scripts/quests/towns/town_tales.gd")
const STRANGERS_MALE := ["stranger_m0", "stranger_m1", "stranger_m2"]
const STRANGERS_FEMALE := ["stranger_f0", "stranger_f1", "stranger_f2"]
## How voices sit in the world. Tuned against how third-person RPGs mix
## speech: you hear people from where they stand (direction comes from the
## camera, distance from your character: see PlayerEars), at full level only
## within conversation range, falling off like a real voice (about -6 dB per
## doubling of distance) and muffled with distance. Dialogue stays clearer and
## is only partly panned so a line never sits in one ear.
## How far a bark carries.
const BARK_RANGE := 26.0
## Full level out to this many metres, then -6 dB per doubling.
const BARK_NEAR := 2.5
const BARK_DB := -3.0
## In a fight people shout.
const SHOUT_DB := 4.0
## Conversation lines: closer range, gentler pan, no muffling.
const TALK_NEAR := 3.5
const TALK_DB := -1.0
const TALK_RANGE := 40.0
const TALK_PAN := 0.55
## Rendered clips are mastered hot (about -19 dBFS RMS); games anchor speech
## nearer -23/-24 LUFS, so the Voice bus trims them.
const VOICE_BUS_DB := -4.0
## The rest of the sound dips while someone is speaking, as in most games (Mix.DIPS):
## in full for a conversation or a bark this near, not at all for one out of earshot.
const Mix := preload("res://scripts/audio/mix.gd")
const HEED_NEAR := 9.0
const HEED_FAR := 14.0
const VrmFace := preload("res://scripts/characters/vrm_face.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const SHELF := 3 * 1024 * 1024      # bytes of clips kept for saying again
const TOO_LATE := 1500              # ms after which a word in passing is let go

const FIRST_MODE := "spoken"
const FIRST_VOLUME := 0.9
var mode := FIRST_MODE
var volume := FIRST_VOLUME
var _tts_voices: Array = []      # [{id, sex}]
var _tts_ok := false
var _player: AudioStreamPlayer
var _speaking_tts := false
var _line_serial := 0
var _missing_logged := {}        # paths already written to MISSING_LOG this run
var _mouths := {}               # voice -> [the same for <voice>.mouth (tools/voices/mouths.py), the whole file]
var _packs := {}                 # voice -> {hash: Vector2i(offset, length)} from audio/voices/<voice>.vpack (tools/voices/pack.py)
var _lists := {"done": false, "packs": {}, "mouths": {}, "loose": {}}      # filled on a worker
var _bank := false
var _shelf := {}                 # path -> clip: the last ones heard, oldest first
var _shelf_bytes := {}           # path -> size
var _asked: Array = []           # [player, paths, ticket, msec] still to be read
var _now: Array = []             # the one being read
var _read := {"done": true}      # its clips
var _tickets := 0
var _talk: AudioStreamPlayer3D   # the speaker's own mouth during a dialogue line
var _miming: Node3D              # who moves their lips to a dialogue line nobody recorded
var _box: Node                   # the DialogueBox we listen to
var _barks: Array[AudioStreamPlayer3D] = []      # words in passing, being said
var _dip := 0.0                  # how far the rest is pushed down, 0..1


func _ready() -> void:
	_ensure_voice_bus()
	_player = AudioStreamPlayer.new()
	_player.name = "DialogueVoice"
	_player.bus = _voice_bus()
	add_child(_player)
	_load_settings()
	_find_tts_voices()
	_bank = DirAccess.dir_exists_absolute(BANK_DIR)
	Pace.background(_read_lists.bind(_lists), "voices: lists")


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
	return _bank


func active_mode() -> String:
	if mode == "spoken" and not can_speak():
		return "off"
	return mode


## Speech gets its own bus (trimmed to sit under the mix like game dialogue)
func _ensure_voice_bus() -> void:
	var idx := AudioServer.get_bus_index(&"Voice")
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, &"Voice")
		AudioServer.set_bus_send(idx, &"Master")
	AudioServer.set_bus_volume_db(idx, VOICE_BUS_DB)


func _process(delta: float) -> void:
	if not _now.is_empty() and _read.done:
		_clips_read()
	var speaking := (_player and _player.playing) or (_talk and is_instance_valid(_talk) and _talk.playing) or _speaking_tts
	var want := 1.0 if speaking else _heed()
	# Quick to dip, slow to come back.
	var was := _dip
	_dip = move_toward(_dip, want, delta * (4.0 if want > _dip else 0.8))
	if _dip != was:
		Mix.dip(_dip)


## How much the barks around you are meant for your ears, 0..1.
func _heed() -> float:
	if _barks.is_empty():
		return 0.0
	var ear := get_viewport().get_camera_3d()
	var most := 0.0
	for i in range(_barks.size() - 1, -1, -1):
		var p := _barks[i]
		if not is_instance_valid(p) or not p.is_inside_tree() or not p.playing:
			_barks.remove_at(i)
		elif ear:
			most = maxf(most, 1.0 - smoothstep(HEED_NEAR, HEED_FAR, ear.global_position.distance_to(p.global_position)))
	return most


static func _voice_bus() -> StringName:
	for b in [&"Voice", &"Dialogue"]:
		if AudioServer.get_bus_index(b) != -1:
			return b
	return &"Master"


# ------------------------------------------------------------------ hooks

func watch(box: Node) -> void:
	_box = box
	if box.has_signal("line_shown") and not box.is_connected("line_shown", _on_line):
		box.connect("line_shown", _on_line)
	if box.has_signal("box_closed") and not box.is_connected("box_closed", stop):
		box.connect("box_closed", stop)


func _on_line(who: String, text: String) -> void:
	stop()
	if who == "" or who.to_lower() == "you":
		return
	speak(who, text)


## Speaks a dialogue line now, from the speaker's mouth when they stand
## near you in the world, otherwise straight to the ears (narration, letters,
## voices with no body).
func speak(who: String, text: String) -> void:
	var m := active_mode()
	var clean := spoken_text(text)
	if m == "off":
		_mime_line(who, clean)
		return
	var v := PeopleRoster.voice_for(who)
	if m == "spoken":
		var clips := bank_clips(who, text)
		if not clips.is_empty():
			var mouth := _talk_player_for(who)
			_play_clips(mouth if mouth else _player, clips, clean)
			return
		if _tts_ok and not has_bank():
			_tts(clean, v)
	_mime_line(who, clean)


## A line with words on the screen only: the lips move all the same, until it is over or passed.
func _mime_line(who: String, words: String) -> void:
	_miming = _speaker_node(who)
	VrmFace.mime(_miming, words)


## A bark in the world, from `node`'s position. Rendered voice when the bank
## has the line; otherwise they only show the words.
func say_at(who: String, text: String, node: Node3D, listener: Node3D = null) -> void:
	var m := active_mode()
	if node == null or not is_instance_valid(node):
		return
	if m == "off":
		VrmFace.mime(node, spoken_text(text))
		return
	var v := PeopleRoster.voice_for(who)
	var p := node.get_node_or_null("BarkVoice") as AudioStreamPlayer3D
	if p == null:
		p = AudioStreamPlayer3D.new()
		p.name = "BarkVoice"
		p.position = Vector3(0, 1.55, 0)
		_tune_bark(p)
		node.add_child(p)
	if m == "spoken":
		var clips := bank_clips(who, text)
		if not clips.is_empty():
			_play_clips(p, clips, spoken_text(text))
			return
		if _tts_ok and not has_bank() and listener and is_instance_valid(listener) and listener.global_position.distance_to(node.global_position) < 6.0 and not _speaking_tts:
			_tts(_plain(text), v, false)
	VrmFace.mime(node, spoken_text(text))


func _tune_bark(p: AudioStreamPlayer3D) -> void:
	p.bus = _voice_bus()
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.unit_size = BARK_NEAR
	p.max_db = 0.0
	p.max_distance = BARK_RANGE
	p.attenuation_filter_cutoff_hz = 6000.0
	p.attenuation_filter_db = -18.0
	p.set_meta("voice_db", BARK_DB)


## The NPC saying a dialogue line: the nearest body in the world with that
## name (within talking range of you), or null.
func _speaker_node(who: String) -> Node3D:
	var me: Node3D = null
	if _box and is_instance_valid(_box) and _box.get("player") is Node3D:
		me = _box.get("player")
	if me == null or not me.is_inside_tree():
		return null
	return body_of(who, me, SPEAKERS)


## Whom the view goes to when they speak (TalkView), and who speaks with a mouth of their own:
## everybody with a name, so shopkeepers, householders and the keepers of the harbour too.
const FACES: Array[StringName] = [&"npcs", &"story_voice", &"story_npcs"]
const SPEAKERS: Array[StringName] = [&"npcs", &"story_voice", &"story_npcs", Adventurer.NAMED]


## Whoever is called that and stands nearest to `me`, within hearing; or null. Lily's own lines are hers.
static func body_of(who: String, me: Node3D, groups := FACES) -> Node3D:
	var key := PeopleRoster.key_for_name(who)
	var low := who.to_lower()
	var best: Node3D = null
	var best_d := 14.0
	if who == ShopPeople.LILY and str(me.get("class_id")) == "apothecary":
		return me      # you are her
	var among: Array[Node] = []
	for g in groups:
		among += me.get_tree().get_nodes_in_group(g)
	for n in among:
		if not (n is Node3D) or n == me or not (n as Node3D).is_visible_in_tree():
			continue
		var match_name := (key != "" and str(n.get_meta("people_key", "")) == key) \
				or str(n.get("display_name") if n.get("display_name") != null else "").to_lower() == low
		if not match_name:
			continue
		var d := (n as Node3D).global_position.distance_to(me.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func _talk_player_for(who: String) -> AudioStreamPlayer3D:
	var n := _speaker_node(who)
	if n == null:
		return null
	if _talk == null or not is_instance_valid(_talk):
		_talk = AudioStreamPlayer3D.new()
		_talk.name = "TalkVoice"
		_talk.bus = _voice_bus()
		_talk.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		_talk.unit_size = TALK_NEAR
		_talk.max_db = 0.0
		_talk.max_distance = TALK_RANGE
		_talk.panning_strength = TALK_PAN
		_talk.attenuation_filter_db = 0.0
		_talk.set_meta("voice_db", TALK_DB)
	if _talk.get_parent() != n:
		if _talk.get_parent():
			_talk.get_parent().remove_child(_talk)
		n.add_child(_talk)
		_talk.position = Vector3(0, 1.55, 0)
	return _talk


# ------------------------------------------------------------------ voice bank

## Which cast voice in the bank speaks for `who`: their roster key, or one of
## the stranger voices picked from the name (stable, and the same sex as
## PeopleRoster.voice_for gives them).
static func bank_voice(who: String) -> String:
	var shop := ShopPeople.voice_of(who)     # Lily, and the people who come to her
	if shop != "":
		return shop
	var key := PeopleRoster.key_for_name(who)
	if key != "":
		return key
	key = TownTales.voice_of(who)            # the towns beyond the Wall
	if key != "":
		return key
	var h := absi(who.hash())
	var pool: Array = STRANGERS_FEMALE if PeopleRoster.sounds_female(who) else STRANGERS_MALE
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
	# a line recorded in one take is the best there is
	var take := bank_path(voice, spoken_text(text))
	if _has_clip(take):
		return [take]
	var out: Array = []
	var missing: Array = []
	for s in sentences(text):
		var p := bank_path(voice, s)
		if _has_clip(p):
			out.append(p)
			continue
		var cut := s.find(", ")
		if cut > 0:
			var a := bank_path(voice, s.substr(0, cut + 1))
			var b := bank_path(voice, s.substr(cut + 2))
			if _has_clip(a) and _has_clip(b):
				out.append(a)
				out.append(b)
				continue
		missing.append([p, s])
	if not missing.is_empty():
		_log_missing(voice, missing)
		return []
	return out


## The bank is packed, one file per voice (12,000 loose clips made every
## fresh import crawl). A loose clip, freshly rendered and not packed yet, wins.
func _pack(voice: String) -> Dictionary:
	if _lists.done:
		return _lists.packs.get(voice, {})
	if not _packs.has(voice):      # somebody speaks before the lists are in
		_packs[voice] = _read_list("%s/%s.vpack" % [BANK_DIR, voice])
	return _packs[voice]


## The sounds of a clip as two-byte keys, or nothing if nobody listened to it yet.
func _sounds(path: String) -> PackedByteArray:
	var voice := path.get_base_dir().get_file()
	var got: Array = _lists.get("mouths", {}).get(voice, []) if _lists.done else _mouths.get(voice, [])
	if got.is_empty() and not _lists.done:
		got = _read_mouths("%s/%s.mouth" % [BANK_DIR, voice])
		_mouths[voice] = got
	if got.is_empty() or _is_loose(path):
		return PackedByteArray()
	var at: Vector2i = got[0].get(path.get_file().get_basename(), Vector2i.ZERO)
	return (got[1] as PackedByteArray).slice(at.x, at.x + at.y)


static func _read_mouths(path: String) -> Array:
	return [_read_list(path, "MTH1"), FileAccess.get_file_as_bytes(path)] if FileAccess.file_exists(path) else []


## What the lips do through these clips, one after the other (VrmFace.at reads it).
func _track(paths: Array, words: String) -> Array:
	var times := PackedFloat32Array()
	var keys := PackedByteArray()
	var begins := 0.0
	var all := true
	for path: String in paths:
		var b := _sounds(path)
		all = all and not b.is_empty()
		var step := 0
		for i in range(0, b.size() - 1, 2):
			step += b[i]
			if b[i] == 255 and b[i + 1] == 0:      # a long wait
				continue
			times.append(begins + step * 0.02)
			keys.append(b[i + 1])
		begins += (_shelf[path] as AudioStream).get_length()
	return [times, keys] if all else VrmFace.track_of(words, begins)


static func _read_list(path: String, kind := "VPK1") -> Dictionary:
	var idx := {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f and f.get_buffer(4).get_string_from_ascii() == kind:
		var n := f.get_32()
		var all := f.get_buffer(n * 24)
		for i in n:
			var o := i * 24
			idx[all.slice(o, o + 16).get_string_from_ascii()] = Vector2i(all.decode_u32(o + 16), all.decode_u32(o + 20))
	return idx


## On a worker: files only, nothing here may ask the main thread for anything.
static func _read_lists(into: Dictionary) -> void:
	for name in DirAccess.get_files_at(BANK_DIR):
		if name.ends_with(".vpack"):
			into.packs[name.get_basename()] = _read_list(BANK_DIR + "/" + name)
		elif name.ends_with(".mouth"):
			into.mouths[name.get_basename()] = _read_mouths(BANK_DIR + "/" + name)
	for dir in DirAccess.get_directories_at(BANK_DIR):
		for name in DirAccess.get_files_at(BANK_DIR + "/" + dir):
			into.loose["%s/%s/%s" % [BANK_DIR, dir, name.trim_suffix(".import").trim_suffix(".remap")]] = true
	into.done = true


func _is_loose(path: String) -> bool:
	return _lists.loose.has(path) if _lists.done else ResourceLoader.exists(path)


func _has_clip(path: String) -> bool:
	return _is_loose(path) or _pack(path.get_base_dir().get_file()).has(path.get_file().get_basename())


## Starts reading what was asked for next, what is said to you before what is said in passing.
func _read_next() -> void:
	while _now.is_empty() and not _asked.is_empty():
		var next := 0
		for i in _asked.size():
			if _asked[i][0] == _player or _asked[i][0] == _talk:
				next = i
		var ask: Array = _asked.pop_at(next)
		if not _still_wanted(ask):
			continue
		var want: Array = []      # [path, file or "", offset, length]
		for path: String in ask[1]:
			if _shelf.has(path):
				continue
			var voice := path.get_base_dir().get_file()
			var at: Vector2i = _pack(voice).get(path.get_file().get_basename(), Vector2i.ZERO)
			want.append([path, "" if _is_loose(path) else "%s/%s.vpack" % [BANK_DIR, voice], at.x, at.y])
		_now = ask
		_read = {"done": false, "clips": {}}
		Pace.background(_read_clips.bind(want, _read), "voices: clip")


## On a worker.
static func _read_clips(want: Array, into: Dictionary) -> void:
	for w: Array in want:
		if w[1] == "":
			into.clips[w[0]] = [load(w[0]), 0]
			continue
		var f := FileAccess.open(w[1], FileAccess.READ)
		if f and w[3] > 0:
			f.seek(w[2])
			into.clips[w[0]] = [AudioStreamOggVorbis.load_from_buffer(f.get_buffer(w[3])), w[3]]
	into.done = true


func _clips_read() -> void:
	var ask := _now
	_now = []
	for path: String in _read.clips:
		if _read.clips[path][0]:
			_shelf[path] = _read.clips[path][0]
			_shelf_bytes[path] = _read.clips[path][1]
	if _still_wanted(ask):
		_start(ask[0], ask[1])
	var held := 0
	for b: int in _shelf_bytes.values():
		held += b
	for path: String in _shelf.keys():
		if held <= SHELF:
			break
		held -= int(_shelf_bytes[path])
		_shelf.erase(path)
		_shelf_bytes.erase(path)
	_read_next()


func _still_wanted(ask: Array) -> bool:
	if not is_instance_valid(ask[0]) or not (ask[0] as Node).is_inside_tree() or int(ask[0].get_meta("ticket", -1)) != ask[2]:
		return false
	return ask[0] == _player or ask[0] == _talk or Time.get_ticks_msec() - int(ask[3]) < TOO_LATE


## Whatever this mouth was about to say, it doesn't.
func forget(mouth: Variant) -> void:
	if is_instance_valid(mouth):
		mouth.set_meta("ticket", -1)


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
func _play_clips(player: Node, paths: Array, words := "") -> void:
	_line_serial += 1
	if player == _player and _speaking_tts:
		DisplayServer.tts_stop()
		_speaking_tts = false
	_tickets += 1
	player.set_meta("ticket", _tickets)
	player.set_meta("words", words)
	VrmFace.unmime(player.get_parent())      # the voice itself will lead them
	player.stop()
	if paths.all(func(p: String) -> bool: return _shelf.has(p)):
		_start(player, paths)
		return
	_asked.append([player, paths, _tickets, Time.get_ticks_msec()])
	_read_next()


func _start(player: Node, paths: Array) -> void:
	for path: String in paths:
		if not _shelf.has(path):
			return
		var clip: AudioStream = _shelf[path]      # now the newest on the shelf
		_shelf.erase(path)
		_shelf[path] = clip
	var stream: AudioStream
	if paths.size() == 1:
		stream = _shelf[paths[0]]
	else:
		var pl := AudioStreamPlaylist.new()
		pl.loop = false
		pl.shuffle = false
		pl.fade_time = 0.0
		pl.stream_count = mini(paths.size(), AudioStreamPlaylist.MAX_STREAMS)
		for i in pl.stream_count:
			pl.set_list_stream(i, _shelf[paths[i]])
		stream = pl
	player.stream = stream
	if player is AudioStreamPlayer3D:
		player.set_meta(VrmFace.MOUTH, _track(paths, player.get_meta("words", "")))
		VrmFace.unmime(player.get_parent())
	var db := linear_to_db(maxf(volume, 0.001))
	if player is AudioStreamPlayer:
		(player as AudioStreamPlayer).volume_db = db
	elif player is AudioStreamPlayer3D:
		(player as AudioStreamPlayer3D).volume_db = db + float(player.get_meta("voice_db", BARK_DB))
		if player != _talk:
			var c := Combat.combatant_of(player.get_parent())
			if c and c.in_combat():
				player.volume_db += SHOUT_DB
			if not _barks.has(player):
				_barks.append(player)
	player.play()


func stop() -> void:
	_line_serial += 1
	forget(_player)
	forget(_talk)
	if _player and _player.playing:
		_player.stop()
	if _talk and is_instance_valid(_talk) and _talk.playing:
		_talk.stop()
	if _speaking_tts and DisplayServer.get_name() != "headless":
		DisplayServer.tts_stop()
	_speaking_tts = false
	VrmFace.unmime(_miming if is_instance_valid(_miming) else null)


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

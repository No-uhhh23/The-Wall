class_name Moments
extends RefCounted
## The bells of the best moments: an errand done, a level, home alive, a chapter
## of the story, a gate's seal broken, a duel won or lost. One family of sounds
## (tools/sfx/moments.py), in the key the music is in just then (audio/music/keys.json,
## tools/music/keys.py). Whoever shows the words plays the sound with them, so a
## banner that waits for a fight to end is heard when it is read.
##
## Two at once: only the bigger one, or the bigger one after what has begun.

const Mix := preload("res://scripts/audio/mix.gd")
const DIR := "res://audio/sfx/moments/%s.ogg"
## How big a moment is, its dB, and how long until another one may begin (s).
const ALL := {
	"lost": [1, -11.0, 1.2], "home": [1, -13.0, 1.8], "quest": [2, -11.0, 1.1], "won": [3, -9.5, 1.2],
	"level": [4, -10.0, 1.3], "seal": [5, -10.5, 2.6], "chapter": [5, -8.0, 2.6],
}
const DIPS_MUSIC := ["seal", "chapter"]      # by Mix.HUSH_DB, while they ring
const HUSH := 3.0
const TOGETHER := 0.08         # seconds: what comes this close together counts as at once
const STEP := 8.0              # seconds of music to a letter in keys.json

static var played: Array = []  # tests: [name, msec, semitones], newest last
static var _streams := {}
static var _keys := {}
static var _next := ""         # chosen, about to be played
static var _rung := 0          # how big the one that rings is
static var _free_at := 0       # msec
static var _dip: Tween


## Has the files read on a thread; they are there long before anything happens.
static func warm() -> void:
	for n: String in ALL:
		if not _streams.has(n) and ResourceLoader.exists(DIR % n):
			ResourceLoader.load_threaded_request(DIR % n)
	if _keys.is_empty():
		_keys = JSON.parse_string(FileAccess.get_file_as_string("res://audio/music/keys.json"))


static func is_one(what: StringName) -> bool:
	return ALL.has(String(what))


static func ring(what: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not ALL.has(what):
		return
	if _next != "":
		if ALL[what][0] > ALL[_next][0]:
			_next = what
		return
	var now := Time.get_ticks_msec()
	var wait := TOGETHER
	if now < _free_at:
		if ALL[what][0] <= _rung:
			return
		wait = maxf(wait, (_free_at - now) / 1000.0)
	_next = what
	tree.create_timer(wait).timeout.connect(_play)


static func _play() -> void:
	var what := _next
	_next = ""
	var tree := Engine.get_main_loop() as SceneTree
	var s := _stream(what)
	if tree == null or s == null:
		return
	var up := _semitones()
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	p.volume_db = ALL[what][1]
	p.pitch_scale = pow(2.0, up / 12.0)
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.finished.connect(p.queue_free)
	tree.root.add_child(p)
	p.play()
	_rung = ALL[what][0]
	_free_at = Time.get_ticks_msec() + int(ALL[what][2] * 1000.0)
	played.append([what, Time.get_ticks_msec(), up])
	if played.size() > 20:
		played.pop_front()
	if what in DIPS_MUSIC:
		if _dip:
			_dip.kill()
		_dip = tree.create_tween()
		_dip.tween_method(Mix.hush, Mix.hushed(), 1.0, 0.25)
		_dip.tween_interval(HUSH)
		_dip.tween_method(Mix.hush, 1.0, 0.0, 1.2)


static func _stream(what: String) -> AudioStream:
	if not _streams.has(what):
		_streams[what] = ResourceLoader.load_threaded_get(DIR % what) if ResourceLoader.load_threaded_get_status(DIR % what) == ResourceLoader.THREAD_LOAD_LOADED else load(DIR % what)
	return _streams[what]


## A fight song's layers are in one key, kept under the first.
static func _line(song: String) -> String:
	return _keys.get(song, _keys.get(song + "_1", ""))


## From C to the note the music rests on now, the shorter way. 0 when there is none.
static func _semitones() -> int:
	var tree := Engine.get_main_loop() as SceneTree
	var m := tree.get_first_node_in_group("music_director")
	if m == null:
		return 0
	var now: Array = m.call("sounding")
	var line: String = _line(now[0])
	if line == "":
		return 0
	var k := line.unicode_at(clampi(int(now[1] / STEP), 0, line.length() - 1)) - 65
	return k if k <= 5 else k - 12


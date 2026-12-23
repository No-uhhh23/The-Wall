class_name MusicDirector
extends Node
## Picks the music for the place, the hour and the moment, and crossfades.
##   calm   - title screen, the climb, the outpost (where the player picks: Songbook)
##   wild   - the land beyond the Wall: a day and a night theme per region,
##            and themes for castles, ruins, caves and vaults
##   danger - something hunts you but no blow has landed yet
##   fight  - when you are in a fight (or a duel)
##   boss   - a boss is close and awake: three layers, one more per stage
## The tracks are res://audio/music/<track>.ogg, rendered by tools/music.
## pick_mood() says what is going on, pick_track() which file that means here.
## Missing files fall back to MusicSynth's loops. A wild theme comes back where
## it left off, and rests for a while after playing through twice.
## "Dynamic music" off keeps it to calm/wild.

const FADE := 2.5
const SONG_TIME := 120.0      # an outpost song lasts about this long (whole times through)
const SONG_FADE := 4.0
const FIGHT_HOLD := 9.0       # seconds the fight music stays after the last blow
const BOSS_RANGE := 70.0
const MOOD_DB := {"calm": -5.0, "wild": -6.0, "danger": -7.0, "fight": -6.0, "boss": -5.0}
const SYNTH_DB := -4.0        # the generated loops are louder than the tracks
const IN_FADE := {"danger": 1.6, "fight": 0.7, "boss": 0.9}
const HUNT_RANGE := 26.0
const SETTLE := 5.0           # seconds in a new place before its theme starts
const PLAYS_BEFORE_REST := 2
const REST := Vector2(50.0, 95.0)
const REGIONS := ["vale", "deepwood", "frost", "badlands", "mire", "ashen", "shimmer", "highlands", "highlands", "shimmer", "deepwood", "frost"]
const GREEN := [0, 1, 4, 7, 8, 11]   # regions with the living lands' fight music
const PLACE_RANGE := {"castle": 95.0, "ruins": 60.0}
const RUIN_KINDS := ["drowned_temple", "colossus", "hamlet", "ribs", "circle", "arch"]
const OUTPOST_SCENE := "res://scenes/main.tscn"
const FILE_DIR := "res://audio/music/"

var mood := ""
var track := ""                   # file name playing now ("" = synth loop)
var boss_stage := 1
var _boss_on := false
var _boss_mix: AudioStreamSynchronized
var _boss_db: Array = [0.0, -60.0, -60.0]
var _at: Dictionary = {}          # track -> seconds, where a wild theme stopped
var _next_track := ""
var _next_t := 0.0
var _played := 0.0
var _rest_t := 0.0
var _song_from := 0               # msec: when this song would have begun from the top
var _fade: Tween
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _streams: Dictionary = {}     # mood -> AudioStream
var _thread: Thread
var _queue: Array = ["calm", "wild", "fight", "boss"]
var _last_fight_msec := -100000
var _check_t := 0.0
var _mutex := Mutex.new()
var _rendered: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)
	Combat.events.hit_landed.connect(_on_hit)
	Combat.events.duel_started.connect(func(d: Dictionary) -> void:
		if _involves_player(d.get("a")) or _involves_player(d.get("b")):
			_last_fight_msec = Time.get_ticks_msec() + 60000)
	Combat.events.duel_ended.connect(func(_w, _l, _d) -> void:
		_last_fight_msec = Time.get_ticks_msec() - int(FIGHT_HOLD * 1000) + 2500)
	if DisplayServer.get_name() == "headless":
		return   # tests: no audio work
	_thread = Thread.new()
	_thread.start(_render_all)
	_log_audio_state()


## One line in the game log (user://logs/godot.log) about the sound output,
## so a silent game can be diagnosed from the log alone.
func _log_audio_state() -> void:
	await get_tree().create_timer(12.0, true, false, true).timeout
	var buses := []
	for i in AudioServer.bus_count:
		buses.append("%s %.1fdB%s peak %.1f" % [AudioServer.get_bus_name(i), AudioServer.get_bus_volume_db(i),
				" MUTED" if AudioServer.is_bus_mute(i) else "", AudioServer.get_bus_peak_volume_left_db(i, 0)])
	print("[audio] driver %s, device '%s' of %s, %d Hz, mood '%s', playing %s | %s" % [
			AudioServer.get_driver_name(), AudioServer.output_device, AudioServer.get_output_device_list(),
			int(AudioServer.get_mix_rate()), mood, _players.any(func(p): return p.playing), ", ".join(buses)])


func _exit_tree() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()


func _render_all() -> void:
	for m in _queue:
		if _file_for({"calm": "haven", "wild": "vale_day", "fight": "combat_green", "boss": "boss_1"}.get(m, m)) != "":
			continue
		var s := MusicSynth.get_loop(m)
		_mutex.lock()
		_rendered[m] = s
		_mutex.unlock()


func _process(delta: float) -> void:
	if mood == "boss" and _boss_mix:
		for i in 3:
			var want_db := 0.0 if i < boss_stage else -60.0
			if absf(_boss_db[i] - want_db) > 0.05:
				# Linear in loudness, so a layer swells in over about two seconds.
				var a := db_to_linear(_boss_db[i])
				_boss_db[i] = linear_to_db(maxf(move_toward(a, db_to_linear(want_db), delta * 0.5), 0.001))
				_boss_mix.set_sync_stream_volume(i, _boss_db[i])
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = 0.5
	var want := pick_mood()
	var t := pick_track(want)
	if want == mood and t == track:
		_next_track = t
		_rest(want)
		if want == "calm":
			_next_song()
		return
	# Walking along a border should not flip the music back and forth.
	if want == mood and want in ["wild", "danger", "fight"]:
		if t != _next_track:
			_next_track = t
			_next_t = 0.0
		_next_t += 0.5
		if _next_t < SETTLE or want != "wild":
			return
	if not _loaded(["boss_1", "boss_2", "boss_3"] if want == "boss" and t != "" else [t if t != "" else want]):
		return   # still reading the song on a worker thread; look again in half a second
	var s := _stream_for(want, t)
	if s:
		track = t
		_play(want, s)


## Songs are read on a worker thread before they play: a whole song read at once
## held up a frame by up to 10 ms when the music changed beyond the Wall.
func _loaded(names: Array) -> bool:
	var all := true
	for m: String in names:
		if _streams.has(m):
			continue
		var f := _file_for(m)
		if f == "" or not ResourceLoader.exists(f):
			continue   # made in code, or a raw file read the old way
		var st := ResourceLoader.load_threaded_get_status(f)
		if st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(f)
			all = false
		elif st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			all = false
		elif st == ResourceLoader.THREAD_LOAD_LOADED:
			var got = ResourceLoader.load_threaded_get(f)
			if got is AudioStream:
				if "loop" in got:
					got.loop = true
				_streams[m] = got
	return all


## Wild themes breathe: after two times through, the land is quiet for a while.
func _rest(m: String) -> void:
	if m != "wild":
		return
	var p := _players[_active]
	if _rest_t > 0.0:
		_rest_t -= 0.5
		if _rest_t <= 0.0:
			_played = 0.0
			p.play()
			p.volume_db = -40.0
			create_tween().tween_property(p, "volume_db", _db(m), 4.0)
		return
	_played += 0.5
	if p.playing and p.stream and _played > p.stream.get_length() * PLAYS_BEFORE_REST - 6.0:
		_rest_t = randf_range(REST.x, REST.y)
		var tw := create_tween()
		tw.tween_property(p, "volume_db", -60.0, 5.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(p.stop)


## The outpost's playlist: after about two minutes, at the end of a time through,
## the players slip into the next song.
func _next_song() -> void:
	if not in_outpost() or Songbook.repeating() != "":
		return
	var p := _players[_active]
	if p.stream == null:
		return
	var length := p.stream.get_length()
	var times := maxf(1.0, roundf(SONG_TIME / length))
	if (Time.get_ticks_msec() - _song_from) / 1000.0 > length * times - SONG_FADE:
		_song_from = Time.get_ticks_msec()      # in case it is the only song on
		Songbook.next()


## Something about the choice of music changed: look again now.
func recheck() -> void:
	_check_t = 0.0
	_cache_at = Vector3.INF


func in_outpost() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == OUTPOST_SCENE


## BossFight tells us which stage it is in.
func set_boss(on: bool, stage := 1) -> void:
	_boss_on = on
	boss_stage = clampi(stage, 1, 3)
	if on:
		_check_t = 0.0


## What should be playing now.
func pick_mood() -> String:
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if scene else ""
	var base := "wild" if path.contains("/beyond/") else "calm"
	if not EssentialsSettings.get_value("dynamic_music"):
		return base
	var player := _local_player()
	if player == null:
		return base
	if Combat.is_dead(player):
		return base
	if _boss_on:
		return "boss"
	for b in get_tree().get_nodes_in_group("bosses"):
		if b is Node3D and not Combat.is_dead(b) and (b as Node3D).global_position.distance_to(player.global_position) < BOSS_RANGE:
			if b.get("target") == player or Time.get_ticks_msec() - _last_fight_msec < FIGHT_HOLD * 1000:
				return "boss"
	if Time.get_ticks_msec() - _last_fight_msec < FIGHT_HOLD * 1000:
		return "fight"
	if base == "wild" and _hunted(player):
		return "danger"
	return base


func _hunted(player: Node3D) -> bool:
	for m in get_tree().get_nodes_in_group("mobs"):
		if m is Node3D and m.get("target") == player and not Combat.is_dead(m) \
				and (m as Node3D).global_position.distance_squared_to(player.global_position) < HUNT_RANGE * HUNT_RANGE:
			return true
	return false


## Which track a mood means here and now ("" = none, use the synth loop).
func pick_track(m: String) -> String:
	var t := ""
	match m:
		"calm":
			t = Songbook.song() if in_outpost() else "haven"
			if _file_for(t) == "":
				t = "haven"
		"danger": t = "danger"
		"boss": t = "boss_1"
		"fight": t = "combat_green" if region() in GREEN or region() < 0 else "combat_scorch"
		"wild":
			t = _place_theme()
			if t == "":
				t = "%s_%s" % [REGIONS[maxi(region(), 0)], "night" if WorldTime.is_night() or region() == BeyondWorldGen.Biome.NIGHTFOLD else "day"]
	return t if _file_for(t) != "" else ""


var _cache_at := Vector3.INF
var _cache_msec := 0
var _cache_region := -1
var _cache_theme := ""


## Region and place theme only change when you move: worked out again after 4 m or 2 s,
## not three times every half second (the land lookup is costly on a busy frame).
func _refresh_cache() -> void:
	var p := _local_player()
	var at := p.global_position if p else Vector3.ZERO
	if _cache_at != Vector3.INF and at.distance_squared_to(_cache_at) < 16.0 and Time.get_ticks_msec() - _cache_msec < 2000:
		return
	_cache_at = at
	_cache_msec = Time.get_ticks_msec()
	_cache_region = _region_now()
	_cache_theme = _place_theme_now()


## The region you stand in (BeyondWorldGen.Biome), -1 inside the Wall.
func region() -> int:
	_refresh_cache()
	return _cache_region


func _region_now() -> int:
	var scene := get_tree().current_scene
	var gen: Variant = scene.get("gen") if scene else null
	var p := _local_player()
	if p == null or not gen is BeyondWorldGen or (gen as BeyondWorldGen).biome.is_empty():
		return -1
	return (gen as BeyondWorldGen).biome_at(p.global_position.x, p.global_position.z)


func _place_theme() -> String:
	_refresh_cache()
	return _cache_theme


func _place_theme_now() -> String:
	var p := _local_player()
	if p == null:
		return ""
	var sec := get_tree().root.get_node_or_null("Secrets")
	if sec:
		for q in sec.get("places"):
			if is_instance_valid(q) and q is SecretPlace and (q as SecretPlace).global_position.distance_to(p.global_position) < 11.0:
				match String((q as SecretPlace).def.get("form", "")):
					"vault", "ring": return "vault"
					"grotto", "buried": return "cave"
	for l in get_tree().get_nodes_in_group("beyond_landmarks"):
		var kind := String(l.get_meta("landmark_kind", ""))
		var theme := "castle" if kind == "castle" and not String(l.get_meta("landmark_name", "")).begins_with("Ruins") else ("ruins" if kind == "castle" or kind in RUIN_KINDS else "")
		if theme != "" and l is Node3D and (l as Node3D).global_position.distance_to(p.global_position) < float(PLACE_RANGE[theme]):
			return theme
	return ""


func _stream_for(m: String, t: String) -> AudioStream:
	if t == "":
		return _stream(m)
	if m != "boss":
		return _stream(t)
	if _boss_mix == null:
		_boss_mix = AudioStreamSynchronized.new()
		_boss_mix.stream_count = 3
		for i in 3:
			_boss_mix.set_sync_stream(i, _stream("boss_%d" % (i + 1)))
	_boss_db = [0.0, -60.0, -60.0]
	for i in 3:
		_boss_mix.set_sync_stream_volume(i, _boss_db[i])
	return _boss_mix


func _db(m: String) -> float:
	return float(MOOD_DB.get(m, -6.0)) + (SYNTH_DB if track == "" else 0.0)


func _stream(m: String) -> AudioStream:
	if _streams.has(m):
		return _streams[m]
	var f := _file_for(m)
	if f != "":
		# A song that just arrived with an update may not be imported yet.
		var s = load(f) if ResourceLoader.exists(f) else AudioStreamOggVorbis.load_from_file(f)
		if s is AudioStream:
			if "loop" in s:
				s.loop = true
			_streams[m] = s
			return s
	_mutex.lock()
	var r: AudioStream = _rendered.get(m)
	_mutex.unlock()
	if r:
		_streams[m] = r
	return r


func _file_for(m: String) -> String:
	for ext in ["ogg", "mp3", "wav"]:
		var p := "%s%s.%s" % [FILE_DIR, m, ext]
		if ResourceLoader.exists(p) or (ext == "ogg" and FileAccess.file_exists(p)):
			return p
	return ""


func _play(m: String, s: AudioStream) -> void:
	var fade := SONG_FADE if m == "calm" and mood == "calm" else FADE
	var back := m == "wild" or (m == "calm" and mood != "calm")   # pick up where it stopped
	mood = m
	var old := _players[_active]
	if old.playing and old.has_meta("track"):
		_at[old.get_meta("track")] = old.get_playback_position()
	_active = 1 - _active
	var nu := _players[_active]
	nu.stream = s
	nu.volume_db = -40.0
	nu.set_meta("track", track)
	_rest_t = 0.0
	_played = 0.0
	var from := float(_at.get(track, 0.0)) if back else 0.0
	_song_from = Time.get_ticks_msec() - int(from * 1000.0)
	nu.play(from)
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel()
	var tw := _fade
	tw.tween_property(nu, "volume_db", _db(m), IN_FADE.get(m, fade)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old.playing:
		tw.tween_property(old, "volume_db", -60.0, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(old.stop)


func _on_hit(attacker: Node, target: Node, _amount: float, _info: Dictionary) -> void:
	if _involves_player(attacker) or _involves_player(target):
		_last_fight_msec = maxi(_last_fight_msec, Time.get_ticks_msec())


func _involves_player(n: Variant) -> bool:
	return n is Node and is_instance_valid(n) and (n as Node).has_node("PlayerController")


var _player: Node3D
var _player_scene: Node


## Searching the whole scene (20,000-50,000 nodes) for the player took ~0.5 ms in the
## cloud and up to ~16 ms on Noah's PC, several times every half second: found once
## per scene now.
func _local_player() -> Node3D:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	if scene == _player_scene and is_instance_valid(_player) and _player.is_inside_tree():
		return _player
	var ctl := scene.find_child("PlayerController", true, false)
	_player = ctl.get_parent() as Node3D if ctl else null
	_player_scene = scene if _player else null
	return _player


## A little hall reverb on the music bus so the synth's plucks bloom. The
## rendered tracks carry their own halls, so they go through dry.
func _ensure_bus() -> void:
	var idx := AudioServer.get_bus_index(&"Music")
	if idx < 0:
		GameSettings.set_value("music_volume", GameSettings.get_value("music_volume"))   # creates the bus
		idx = AudioServer.get_bus_index(&"Music")
	if idx < 0:
		return
	if _file_for("haven") != "":
		return
	for i in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx, i) is AudioEffectReverb:
			return
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.72
	rv.damping = 0.55
	rv.wet = 0.28
	rv.dry = 0.85
	rv.spread = 0.8
	AudioServer.add_bus_effect(idx, rv)

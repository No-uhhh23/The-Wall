class_name MusicDirector
extends Node
## Picks the music for the place, the hour and the moment, and crossfades.
##   calm   - title screen, the climb, the outpost (where the player picks: Songbook)
##   wild   - the land beyond the Wall: a day and a night theme per region, themes
##            for castles, ruins, caves and vaults, and in between the pieces of
##            the road playlist (BeyondSongs.ROAD)
##   danger - something hunts you but no blow has landed yet: the coming fight's
##            own pulse, in its key, so the first blow falls into it on the beat
##   fight  - when you are in a fight (or a duel): BeyondSongs.FIGHTS. A second
##            layer joins on a barline when it turns against you (heat())
##   boss   - a boss is close and awake: three layers, one more per stage
##   hush   - a fight has just ended: a last chord, then only the wind for a while
## The tracks are res://audio/music/<track>.ogg, rendered by tools/music.
## pick_mood() says what is going on, pick_track() which file that means here.
## Missing files fall back to MusicSynth's loops. A wild theme comes back where
## it left off, and rests for a while after playing through twice.
## "Dynamic music" off keeps it to calm/wild.

const FADE := 2.5
const SONG_TIME := 120.0      # an outpost song lasts about this long (whole times through)
const SONG_FADE := 4.0
const FIGHT_HOLD := 9.0       # seconds the fight music stays after the last blow
const DOWN_HOLD := 2.0        # the same when whoever it was lies dead and nobody else is coming
const BOSS_RANGE := 70.0
const MOOD_DB := {"calm": -5.0, "wild": -6.0, "danger": -7.0, "fight": -6.0, "boss": -5.0}
const SYNTH_DB := -4.0        # the generated loops are louder than the tracks
const IN_FADE := {"danger": 1.6, "fight": 0.04, "boss": 0.04}   # fights begin with a blow
const OUT_FADE := {"fight": 0.5, "boss": 0.5}
const HUSH := Vector2(12.0, 22.0)   # seconds of quiet after a fight
const RESUME := 45.0          # a fight that flares up again this soon goes on where it was
const MIN_ENDING := 14.0      # a scuffle shorter than this gets no closing chord
const ROAD_REST := Vector2(10.0, 24.0)   # between a region's theme and a road piece
const HEAT_ON := 0.5          # the second layer joins above this and leaves below
const HEAT_OFF := 0.3
const BOSS_LOAD := 170.0      # read the boss music from this far away
const RICH := 1500            # a pack worth this much in gold is worth dying for
const HUNT_RANGE := 26.0
const RIVAL_RANGE := 45.0     # people have bows
const SETTLE := 5.0           # seconds in a new place before its theme starts
const PLAYS_BEFORE_REST := 2
const REST := Vector2(50.0, 95.0)
const REGIONS := ["vale", "deepwood", "frost", "badlands", "mire", "ashen", "shimmer", "highlands", "highlands", "shimmer", "deepwood", "frost"]
const PLACE_RANGE := {"castle": 95.0, "ruins": 60.0}
const RUIN_KINDS := ["drowned_temple", "colossus", "hamlet", "ribs", "circle", "arch"]
const OUTPOST_SCENE := "res://scenes/main.tscn"
const FILE_DIR := "res://audio/music/"

var mood := ""
var track := ""                   # file name playing now ("" = synth loop)
var boss_stage := 1
var _boss_on := false
var _boss_mix: AudioStreamSynchronized
var _boss_heard := 1              # the stage the ear is at: changes on a barline
var _boss_db: Array = [0.0, -60.0, -60.0]
var _at: Dictionary = {}          # track -> seconds, where a wild theme stopped
var _next_track := ""
var _barline := false             # waiting for one
var _on_beat := false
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
var preview := ""                 # the songbook is open beyond and this is being tried out
var _tried := false               # what is playing was only being tried out
var _road := ""                   # the road piece whose turn it is, "" for the land's own theme
var _fight := {false: "", true: ""}   # the next ordinary fight and the next dire one, read ahead
var _fight_id := ""               # the fight that is on, or was last
var _fight_from := 0              # msec
var _fight_ended := -1000000
var _hush_t := 0.0
var _duel_won := false            # a yielded duel ends with everybody alive
var _foe: Node                    # who last traded blows with the player
var _hot := false
var _hot_msec := 0
var _bar_now := -1
var _mixes: Dictionary = {}       # fight id -> its layers
var _sting: AudioStreamPlayer      # closing chords
var _blow: AudioStreamPlayer       # the hit over an entrance
var _check_t := 0.0
var _mutex := Mutex.new()
var _rendered: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("music_director")
	_ensure_bus()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)
	_sting = AudioStreamPlayer.new()
	_blow = AudioStreamPlayer.new()
	for p in [_sting, _blow]:
		p.bus = _players[0].bus
		add_child(p)
	Combat.events.hit_landed.connect(_on_hit)
	Combat.events.duel_started.connect(func(d: Dictionary) -> void:
		if _involves_player(d.get("a")) or _involves_player(d.get("b")):
			_last_fight_msec = Time.get_ticks_msec() + 60000)
	Combat.events.duel_ended.connect(func(w: Node, _l: Node, _d: Dictionary) -> void:
		_duel_won = _involves_player(w)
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
		if _file_for({"calm": "haven", "wild": "vale_day", "fight": "steel_before_breakfast_1", "boss": "what_the_wall_was_for_1"}.get(m, m)) != "":
			continue
		var s := MusicSynth.get_loop(m)
		_mutex.lock()
		_rendered[m] = s
		_mutex.unlock()


func _process(delta: float) -> void:
	if mood == "fight" or mood == "boss":
		_on_the_bar(delta)
	if mood == "boss" and _boss_mix:
		for i in 3:
			var want_db := 0.0 if i < _boss_heard else -60.0
			if absf(_boss_db[i] - want_db) > 0.05:
				# Linear in loudness, so a layer is in within half a second of its barline.
				var a := db_to_linear(_boss_db[i])
				_boss_db[i] = linear_to_db(maxf(move_toward(a, db_to_linear(want_db), delta * 2.5), 0.001))
				_boss_mix.set_sync_stream_volume(i, _boss_db[i])
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = 0.5
	var want := pick_mood()
	if want == "fight" and mood == "boss" and not _hunted(_local_player()):
		want = "wild"      # the boss is down: let it end, don't start another fight
	if want != "calm":
		_read_ahead(want)
	if mood in ["fight", "boss"] and want in ["wild", "calm", "danger"]:
		var wait := _to_next(track, "bar")
		if wait > 0.03 and not _barline:
			_barline = true
			_check_t = wait       # let it finish the bar
			return
		_barline = false
		if want != "danger":
			_end_fight(want)
			return
	_barline = false
	if mood == "hush":
		_hush_t -= 0.5
		if want in ["wild", "calm"] and _hush_t > 0.0:
			return
	var t := pick_track(want)
	if want == mood and t == track:
		_next_track = t
		_rest(want)
		if want == "calm":
			_next_song()
		return
	# Walking along a border should not flip the music back and forth.
	if want == mood and want in ["wild", "danger", "fight"] and preview == "":
		if t != _next_track:
			_next_track = t
			_next_t = 0.0
		_next_t += 0.5
		if _next_t < SETTLE or want != "wild":
			return
	if not _loaded(_files_of(want, t)):
		return   # still reading the song on a worker thread; look again in half a second
	# The hunt and its fight share a beat: the first blow waits for it, never long.
	if want == "fight" and mood == "danger" and track == t + "_hunt" and not _on_beat:
		_on_beat = true
		var wait := _to_next(t, "beat")
		if wait > 0.02:
			_check_t = wait
			return
	_on_beat = false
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
			Reads.ask(f)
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


## The land breathes: its own theme, a little quiet, a piece for the road, a longer
## quiet, and the land's theme again. Castles, ruins and caves only have their own.
func _rest(m: String) -> void:
	if m != "wild":
		return
	var p := _players[_active]
	if _rest_t > 0.0:
		_rest_t -= 0.5
		if _rest_t <= 0.0:
			_played = 0.0
			_at.erase(track)
			if _place_theme() == "":
				_road = BeyondSongs.next_road(_dark()) if _road == "" else ""
			if pick_track(m) != track:
				_next_track = pick_track(m)
				_next_t = SETTLE
				track = ""        # the next look starts it
				return
			p.play()
			p.volume_db = -40.0
			_fade = create_tween()
			_fade.tween_property(p, "volume_db", _db(m), 4.0)
		return
	_played += 0.5
	var plays := PLAYS_BEFORE_REST if p.stream and p.stream.get_length() < 60.0 else 1
	if p.playing and p.stream and _played > p.stream.get_length() * plays - 5.0:
		_rest_t = randf_range(ROAD_REST.x, ROAD_REST.y) if track != _road and _place_theme() == "" else randf_range(REST.x, REST.y)
		# Kept in _fade, so that a fight starting under it takes it over: left to itself it
		# would stop this player seconds later, whatever was on it by then.
		if _fade:
			_fade.kill()
		_fade = create_tween()
		_fade.tween_property(p, "volume_db", -60.0, 4.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_fade.tween_callback(p.stop)


func _dark() -> bool:
	return WorldTime.is_night() or region() == BeyondWorldGen.Biome.NIGHTFOLD


## A piece from the road list, now (the songbook beyond the Wall).
func play_road(id: String) -> void:
	_road = id
	BeyondSongs._last_road = id
	_at.erase(id)
	if track == id and _players[_active].playing:
		return
	_rest_t = 0.0
	_hush_t = 0.0
	_next_track = id
	_next_t = SETTLE
	recheck()


# --- Fights --------------------------------------------------------------------

## Chooses the next fights' music and reads it on worker threads long before a blow.
func _read_ahead(want: String) -> void:
	if mood not in ["danger", "fight", "boss"] and Time.get_ticks_msec() - _fight_ended > RESUME * 1000:
		_fight_id = ""
	for dire: bool in [false, true]:
		var id: String = _fight[dire]
		if id == "" or (not Songbook.is_on(id) and id != _fight_id):
			_fight[dire] = BeyondSongs.next_fight(dire, _fight[not dire] if id == "" else "")
		id = _fight[dire]
		if _loaded([id + "_1", id + "_2", id + "_hunt", id + "_end", id + "_blow"]) and not _mixes.has(id):
			_mixes[id] = _layered(id, 2)
			break      # one a look: nothing here is worth a slow frame
	if mood in ["wild", "hush"]:
		_pack_worth()  # so that it is known when it counts
	if want != "boss" and _boss_mix == null:
		var p := _local_player()
		for b in get_tree().get_nodes_in_group("bosses"):
			if p and b is Node3D and (b as Node3D).global_position.distance_squared_to(p.global_position) < BOSS_LOAD * BOSS_LOAD:
				_loaded(_files_of("boss", BeyondSongs.BOSS.id))
				break


## Which piece this fight has. Chosen when something starts to hunt you, kept to the end,
## and kept a while longer in case it is not the end.
func _fight_track() -> String:
	if preview != "":
		return preview
	var dire := mood != "fight" and dire_straits()
	# Wolves' music won't do when a man steps in, or when it has turned into that kind of fight.
	if _fight_id == "" or _fight_id == BeyondSongs.BOSS.id or (dire and not BeyondSongs.info(_fight_id).dire):
		if _fight[dire] == "":
			_read_ahead("fight")
		_fight_id = _fight[dire]
	return _fight_id


## Everything on the line: a human out for your pack, an elite, a crowd, a full pack,
## or little life left.
func dire_straits() -> bool:
	var p := _local_player()
	if p == null:
		return false
	var h := Combat.health_of(p)
	if h and h.health < h.max_health * 0.4:
		return true
	return _grim_foe() or _hunters(p) >= 4 or _pack_worth() >= RICH


func _grim_foe() -> bool:
	if not is_instance_valid(_foe) or Combat.is_dead(_foe) or not _foe.is_inside_tree():
		return false
	var h := Combat.health_of(_foe)
	return (h != null and h.faction == &"player" and not in_outpost()) or String(_foe.get("elite") if "elite" in _foe else "") != ""


func _foe_down() -> bool:
	return not is_instance_valid(_foe) or Combat.is_dead(_foe)


func _hunters(p: Node3D) -> int:
	var n := 0
	for b in get_tree().get_nodes_in_group("players"):      # people out for your pack
		var brain := b.get_node_or_null("NpcCombatBrain") if b != p else null
		if brain and brain.get("target") == p and not Combat.is_dead(b) \
				and (b as Node3D).global_position.distance_squared_to(p.global_position) < RIVAL_RANGE * RIVAL_RANGE:
			n += 1
	for m in get_tree().get_nodes_in_group("mobs"):
		if m is Node3D and m.get("target") == p and not Combat.is_dead(m) \
				and (m as Node3D).global_position.distance_squared_to(p.global_position) < HUNT_RANGE * HUNT_RANGE:
			n += 1
	return n


var _worth := 0
var _worth_msec := -100000


## What the bag and purse would fetch. Looked up every half minute, it hardly changes faster.
func _pack_worth() -> int:
	if Time.get_ticks_msec() - _worth_msec > (30000 if mood in ["wild", "hush"] or _worth_msec < 0 else 600000):
		_worth_msec = Time.get_ticks_msec()
		_worth = PlayerData.gold
		for e: Variant in PlayerData.bag:
			if e is Dictionary and e.has("id"):
				_worth += int(PlayerData.item(StringName(e.id)).value) * int(e.get("count", 1))
	return _worth


## How badly it is going, 0 to 1 and over.
func heat() -> float:
	var p := _local_player()
	if p == null:
		return 0.0
	var h := Combat.health_of(p)
	var hurt := 1.0 - h.health / maxf(h.max_health, 1.0) if h else 0.0
	var long := (Time.get_ticks_msec() - _fight_from) / 1000.0
	return clampf((hurt - 0.25) / 0.45, 0.0, 1.0) * 0.7 + minf(maxi(_hunters(p) - 1, 0) * 0.18, 0.54) \
			+ (0.4 if _grim_foe() else 0.0) + (0.2 if _pack_worth() >= RICH else 0.0) + clampf((long - 25.0) / 100.0, 0.0, 0.25)


## Every frame of a fight, and cheap: a look at the clock. Layers come and go on barlines.
func _on_the_bar(delta: float) -> void:
	var s := BeyondSongs.info(track)
	var p := _players[_active]
	if s.is_empty() or not p.playing:
		return
	var at := p.get_playback_position() / _bar_of(track)
	var bar := int(at) * 2 + int(fposmod(at, 1.0) >= float(s.get("split", 1.0)))
	if bar != _bar_now:
		_bar_now = bar
		_boss_heard = boss_stage
		if mood == "fight":
			var h := 1.0 if preview != "" else heat()
			if h > HEAT_ON:
				_hot_msec = Time.get_ticks_msec()
			# In at once; out only after a while, so it doesn't flicker.
			_hot = h > HEAT_ON or (_hot and (h > HEAT_OFF or Time.get_ticks_msec() - _hot_msec < 8000))
	var mix: AudioStreamSynchronized = _mixes.get(track)
	if mood == "fight" and mix:
		var a := db_to_linear(mix.get_sync_stream_volume(1))
		var to := 1.0 if _hot else 0.001
		if absf(a - to) > 0.002:
			mix.set_sync_stream_volume(1, linear_to_db(maxf(move_toward(a, to, delta * (8.0 if _hot else 0.5)), 0.001)))


## Seconds until the next "beat" or "bar" of the fight (or hunt) that is playing.
func _to_next(id: String, what: String) -> float:
	var s := BeyondSongs.info(id)
	var p := _players[_active]
	if s.is_empty() or not p.playing:
		return 0.0
	var pos := p.get_playback_position() + AudioServer.get_time_since_last_mix()
	var step := _bar_of(id) / (float(s.beats) if what == "beat" else 1.0)
	return step - fposmod(pos, step)


## Seconds in a bar, from the recording itself (a render's length is rounded a little).
func _bar_of(id: String) -> float:
	var s := _stream(id + "_1")
	return s.get_length() / float(BeyondSongs.info(id).get("bars", 1)) if s else 1.0


## What is to be heard now, [song, seconds into it], or ["", 0.0]. For Moments.
func sounding() -> Array:
	if _sting.playing and _sting.has_meta("from"):
		return _sting.get_meta("from")
	var p := _players[_active]
	if not p.playing or p.volume_db < -50.0:
		return ["", 0.0]
	var id := String(p.get_meta("track", ""))
	return [id if id != "" else mood, p.get_playback_position()]


## The fight is over, on a barline: its last chord, in the key it had got to, and then
## nothing. If you lost, there is no chord.
func _end_fight(want: String) -> void:
	var id := track
	var p := _players[_active]
	var pos := p.get_playback_position()
	var me := _local_player()
	# Only for a win: running away, or waiting until they lose interest, just fades.
	var won := me != null and not Combat.is_dead(me) and not _tried and (_foe_down() or _duel_won)
	_duel_won = false
	var s := BeyondSongs.info(id)
	var end: AudioStream = null
	if won and not s.is_empty() and Time.get_ticks_msec() - _fight_from > MIN_ENDING * 1000 and _loaded([id + "_end"]):
		end = _streams.get(id + "_end")
	if end:
		if "loop" in end:
			end.loop = false
		_sting.stream = end
		_sting.volume_db = _db(mood)
		_sting.set_meta("from", [id, pos])
		_sting.pitch_scale = pow(2.0, BeyondSongs.lift(id, int(pos / _bar_of(id))) / 12.0)
		_sting.play()
	if not s.is_empty() and not _tried:
		_at[id] = pos
		BeyondSongs.heard(id)
		for dire: bool in [false, true]:      # another one next time
			if _fight[dire] == id:
				_fight[dire] = ""
	_fight_ended = Time.get_ticks_msec()
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(p, "volume_db", -60.0, 0.35 if end else 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_fade.tween_callback(p.stop)
	mood = "hush"
	track = ""
	_hush_t = 6.0 if want == "calm" else (randf_range(HUSH.x, HUSH.y) if end else 4.0)


func _files_of(m: String, t: String) -> Array:
	if t == "":
		return [m]
	match m:
		"boss": return [t + "_1", t + "_2", t + "_3"]
		"fight": return [t + "_1", t + "_2"]
	return [t]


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
	if preview != "":
		return "fight"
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
	var since := Time.get_ticks_msec() - _last_fight_msec
	if since < FIGHT_HOLD * 1000 and (since < DOWN_HOLD * 1000 or not _foe_down() or _hunted(player)):
		return "fight"
	if base == "wild" and _hunted(player):
		return "danger"
	return base


func _hunted(player: Node3D) -> bool:
	return _hunters(player) > 0


## Which track a mood means here and now ("" = none, use the synth loop).
func pick_track(m: String) -> String:
	var t := ""
	match m:
		"calm":
			t = Songbook.song() if in_outpost() else "haven"
			if _file_for(t) == "":
				t = "haven"
		"danger": t = _fight_track() + "_hunt"
		"boss":
			_fight_id = BeyondSongs.BOSS.id
			return _fight_id if _file_for(_fight_id + "_1") != "" else ""
		"fight":
			t = _fight_track()
			return t if _file_for(t + "_1") != "" else ""
		"wild":
			t = _place_theme()
			if t == "" and _road != "" and _file_for(_road) != "":
				t = _road
			if t == "":
				t = "%s_%s" % [REGIONS[maxi(region(), 0)], "night" if _dark() else "day"]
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
	if m == "fight":
		if not _mixes.has(t):
			_mixes[t] = _layered(t, 2)
		var hot := preview != "" or heat() > HEAT_ON
		_hot = hot
		_hot_msec = Time.get_ticks_msec()
		(_mixes[t] as AudioStreamSynchronized).set_sync_stream_volume(1, 0.0 if hot else -60.0)
		return _mixes[t]
	if m != "boss":
		return _stream(t)
	if _boss_mix == null:
		_boss_mix = _layered(t, 3)
	_boss_heard = boss_stage
	for i in 3:
		_boss_db[i] = 0.0 if i < boss_stage else -60.0
		_boss_mix.set_sync_stream_volume(i, _boss_db[i])
	return _boss_mix


func _layered(t: String, n: int) -> AudioStreamSynchronized:
	var mix := AudioStreamSynchronized.new()
	mix.stream_count = n
	for i in n:
		mix.set_sync_stream(i, _stream("%s_%d" % [t, i + 1]))
	return mix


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


var _found := {}      # name -> file: asked for several times a look, it never moves


func _file_for(m: String) -> String:
	if _found.has(m):
		return _found[m]
	for ext in ["ogg", "mp3", "wav"]:
		var p := "%s%s.%s" % [FILE_DIR, m, ext]
		if ResourceLoader.exists(p) or (ext == "ogg" and FileAccess.file_exists(p)):
			_found[m] = p
			return p
	return ""


func _play(m: String, s: AudioStream) -> void:
	var fade := SONG_FADE if m == "calm" and mood == "calm" else FADE
	var back := m == "wild" or (m == "calm" and mood != "calm")   # pick up where it stopped
	var from_mood := mood
	if from_mood == "fight" and m == "danger":
		_fight_ended = Time.get_ticks_msec()     # it may flare up again: then it goes on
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
	var from := float(_at.get(track, 0.0)) if back else 0.0
	_played = from if m == "wild" else 0.0
	if m in ["fight", "boss"]:
		from = _entrance(m)
		_fight_from = Time.get_ticks_msec()
		_duel_won = false
		_bar_now = -1
		if _sting.playing:
			_sting.stop()          # it may be in another key
		if (from > 0.0 or BeyondSongs.info(track).get("soft", false)) and _streams.has(track + "_blow"):
			_blow.stream = _streams[track + "_blow"]
			if "loop" in _blow.stream:
				_blow.stream.loop = false
			_blow.volume_db = _db(m) - 1.0
			_blow.pitch_scale = pow(2.0, BeyondSongs.lift(track, int(roundf(from / _bar_of(track)))) / 12.0)
			_blow.play()
		_tried = preview != ""
	_song_from = Time.get_ticks_msec() - int(from * 1000.0)
	nu.play(from)
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel()
	var tw := _fade
	tw.tween_property(nu, "volume_db", _db(m), IN_FADE.get(m, fade)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old.playing:
		tw.tween_property(old, "volume_db", -60.0, OUT_FADE.get(m, 0.8 if from_mood in ["fight", "boss"] else fade)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(old.stop)


## Where a fight comes in: where it broke off if that was a moment ago, else at one of the
## places in the piece that open with a blow. Always the start of a bar.
func _entrance(m: String) -> float:
	var s := BeyondSongs.info(track)
	if m == "boss" or s.is_empty() or preview != "":
		return 0.0
	if _at.has(track) and Time.get_ticks_msec() - _fight_ended < RESUME * 1000:
		return floorf(float(_at[track]) / _bar_of(track)) * _bar_of(track)
	return float((s.enter as Array).pick_random()) * _bar_of(track)


func _on_hit(attacker: Node, target: Node, _amount: float, _info: Dictionary) -> void:
	if (_involves_player(attacker) or _involves_player(target)) and not Combat.duel_of(target).get("practice", false):
		_last_fight_msec = maxi(_last_fight_msec, Time.get_ticks_msec())
		_foe = target if _involves_player(attacker) else attacker
		if mood not in ["fight", "boss"] and not _on_beat:
			_check_t = 0.0        # don't wait half a second to notice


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

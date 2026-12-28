extends Node3D
## What the outpost sounds like: talk over the market while people are about by
## day, the hammer at the Emberforge and the saw by the bow shop (made by the
## people of OutpostWork, blow for blow), the evening at the inn and the tavern,
## muffled through the wall and clear inside, and the cathedral's bell on the
## hour. Files: audio/sfx/outpost (tools/sfx/outpost.py); how loud is said here.
## Everything is on Ambience, so it follows that slider and gives way to voices.

const DIR := "res://audio/sfx/outpost/%s.ogg"
const FILES := ["market_0", "market_1", "room", "room_wall", "anvil_0", "anvil_1", "anvil_2", "anvil_3", "anvil_4", "anvil_5", "anvil_6", "saw_0", "saw_1", "saw_2", "cathedral_bell"]
const SILENT := -60.0
## Talk in the open: file, how far it carries, dB with a street full of people.
const MARKET_REACH := 46.0
const MARKET_DB := -7.0
const FULL := 7.0              # people within earshot of the middle that make it full
const MIDST := 24.0            # metres
## The market wakes and goes home (hours).
const WAKES := [6.5, 8.5]
const HOME := [18.5, 20.5]
## Rooms with guests of an evening: the hall's half size in the house's own space.
const ROOMS := {"LastHearthInn": Vector2(7.0, 5.5), "LedgeTavern": Vector2(6.0, 4.5)}
const ROOM_REACH := 32.0
const ROOM_DB := -9.0
const WALL_DB := -2.5
const DOORWAY := 3.0           # metres over which the talk opens up
const CEILING := 3.4
const ANVIL_DB := -2.0
const SAW_DB := -7.0
const BELL := Vector3(0, 24, -2)      # in the cathedral's own space
const BELL_DB := 3.0
const BELL_NIGHT := -8.0
const BELL_INDOORS := -7.0

var player: Node3D
var work: Node3D
var muted := true
var rung := 0                  # strokes of the bell so far (tests)
var _got := {}                 # file -> stream
var _town: Node
var _markets: Array = []       # [player, where]
var _rooms: Array = []         # [house, node, door, room player, wall player]
var _anvil: AudioStreamPlayer3D
var _saw: AudioStreamPlayer3D
var _bell: AudioStreamPlayer3D
var _t := 0.0
var _minutes := -1.0


func _ready() -> void:
	for f: String in FILES:
		ResourceLoader.load_threaded_request(DIR % f)


func _process(delta: float) -> void:
	_toll()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	if _bell == null:
		_set_up()
		return
	var was := muted
	muted = _out_of_hearing()
	if muted:
		if not was:
			for p: AudioStreamPlayer3D in [_anvil, _saw, _bell]:
				p.stop()
	var ear := _ear()
	for m: Array in _markets:
		_carry(m[0], linear_to_db(_about(m[1])) + MARKET_DB if not muted else SILENT, ear, 1.5)
	for r: Array in _rooms:
		var open := 0.0
		var full := 0.0
		if not muted and work.at_work(r[0], "table") > 0:
			full = 1.0
			open = _open(r, ear)
		_carry(r[3], linear_to_db(maxf(open, 0.001)) + ROOM_DB if full > 0.0 else SILENT, ear, 4.0)
		_carry(r[4], linear_to_db(maxf(1.0 - open, 0.001)) + WALL_DB if full > 0.0 else SILENT, ear, 4.0)


## Behind a curtain, on the cliff below the town, in a picture show: nothing.
func _out_of_hearing() -> bool:
	var loading := get_node_or_null(^"/root/Loading")
	if loading != null and loading.busy or Combat.accord_failing or not is_instance_valid(player):
		return true
	if SaveGame.loaded and not SaveGame.intro_done and String(SaveGame.extra.get("intro", {}).get("stage", "climb")) == "climb":
		return true
	return get_tree().get_first_node_in_group("shadow_play") != null


func _ear() -> Vector3:
	var l := get_viewport().get_audio_listener_3d()
	if l == null:
		var c := get_viewport().get_camera_3d()
		return c.global_position if c else player.global_position
	return l.global_position


## One bed: only runs while it can be heard, and never jumps.
func _carry(p: AudioStreamPlayer3D, want: float, ear: Vector3, step: float) -> void:
	if ear.distance_to(p.global_position) > p.max_distance + 4.0:
		want = SILENT
	if want <= SILENT + 1.0 and p.volume_db <= SILENT + 1.0:
		if p.playing:
			p.stop()
		return
	if not p.playing:
		_level(p, -40.0)
		p.play(fposmod(Time.get_ticks_msec() / 1000.0 + absf(p.global_position.z) * 0.13, p.stream.get_length()))      # the two of one room run in step, others don't
	_level(p, move_toward(p.volume_db, maxf(want, SILENT), step if p.volume_db > -34.0 else 3.0))


## Godot makes a sound louder than it is once nearer than its unit_size: not here, a crowd isn't a point.
func _level(p: AudioStreamPlayer3D, db: float) -> void:
	p.volume_db = db
	p.max_db = db


## How much talk there is round here, 0.001 to 1: by the hour, and by who really is about.
func _about(at: Vector3) -> float:
	var h := WorldTime.hour()
	var day := smoothstep(WAKES[0], WAKES[1], h) * (1.0 - smoothstep(HOME[0], HOME[1], h))
	if day <= 0.0:
		return 0.001
	var n := 0.0
	for g: String in ["npcs", "merchants"]:
		for a: Node in get_tree().get_nodes_in_group(g):
			if a is Node3D and (a as Node3D).visible and (a as Node3D).global_position.distance_squared_to(at) < MIDST * MIDST:
				n += 1.0
	return clampf(day * minf(n / FULL, 1.0), 0.001, 1.0) if n >= 2.0 else 0.001


## 0 outside with the wall between, 1 well inside; it opens over the doorway.
func _open(r: Array, ear: Vector3) -> float:
	var at: Vector3 = (r[1] as Node3D).global_transform.affine_inverse() * ear
	var door: Vector3 = r[2]
	var half: Vector2 = ROOMS[r[0]]
	if at.y > CEILING or at.y < -1.5:
		return 0.0
	var off := Vector2(at.x - door.x, at.z - door.z).length()
	if absf(at.x) < half.x and absf(at.z) < half.y:
		return lerpf(0.6, 1.0, clampf(off / DOORWAY, 0.0, 1.0))
	return 0.6 * clampf(1.0 - off / DOORWAY, 0.0, 1.0)


func _set_up() -> void:
	for f: String in FILES:
		if ResourceLoader.load_threaded_get_status(DIR % f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
	if _town == null:
		for n in get_parent().find_children("*", "", true, false):
			if n is TownBuilder:
				_town = n
				break
	if _town == null or (_town.buildings as Array).is_empty():
		return
	for f: String in FILES:
		var s: AudioStreamOggVorbis = ResourceLoader.load_threaded_get(DIR % f)
		if f.begins_with("market") or f.begins_with("room"):
			s = s.duplicate()
			s.loop = true
		_got[f] = s
	# the middle of the lower and of the upper stalls, and the square before the shrine
	var stalls: Array = []
	for n in get_tree().get_nodes_in_group(preload("res://scripts/polish/carving.gd").GROUP):
		if String(n.get_meta("place", "")) in _stall_names():
			stalls.append((n as Node3D).global_position)
	stalls.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z < b.z)
	var half := stalls.size() / 2
	if half > 0:
		_market("market_0", _middle(stalls.slice(0, half)))
		_market("market_1", _middle(stalls.slice(half)))
	var square := get_parent().find_child("TourShrine", true, false) as Node3D
	if square:
		_market("market_0", square.global_position + Vector3(0, 2.0, 0))
	for house: String in ROOMS:
		var b: Dictionary = _town.building_named(house)
		if b.is_empty():
			continue
		var x := (b.node as Node3D).global_transform
		var mid := x * Vector3(0, 1.6, 0)
		_rooms.append([house, b.node, x.affine_inverse() * (b.door as Vector3), _player(_got.room, mid, ROOM_REACH, 0.18), _player(_got.room_wall, mid, ROOM_REACH, 0.35)])
	_anvil = _player(_any("anvil", 1.03), Vector3.ZERO, 62.0, 0.2)
	_anvil.max_polyphony = 3           # a blow falls while the last one still rings
	_saw = _player(_any("saw", 1.0), Vector3.ZERO, 34.0, 0.2)
	var c: Dictionary = _town.building_named("Chapel")
	_bell = _player(_got.cathedral_bell, (c.node as Node3D).global_transform * BELL if not c.is_empty() else Vector3(-96, 24, -166), 480.0, 0.45)
	work.struck.connect(_on_struck)
	work.sawing.connect(_on_sawing)


func _stall_names() -> Array:
	return TownBuilder.STALLS.map(func(s: Array) -> String: return s[1])


func _middle(of: Array) -> Vector3:
	var sum := Vector3.ZERO
	for p: Vector3 in of:
		sum += p
	return sum / of.size()


func _market(file: String, at: Vector3) -> void:
	_markets.append([_player(_got[file], at, MARKET_REACH, 0.55), at])


## `near`: the part of its reach over which it stays as loud as it is.
func _player(s: AudioStream, at: Vector3, reach: float, near: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.unit_size = reach * near
	p.attenuation_filter_db = -10.0
	p.max_distance = reach
	p.volume_db = SILENT
	p.bus = &"Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else &"Master"
	add_child(p)
	p.global_position = at
	return p


## Any one of these, never the same twice running.
func _any(kind: String, pitch: float) -> AudioStreamRandomizer:
	var out := AudioStreamRandomizer.new()
	out.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	out.random_pitch = pitch
	for f: String in FILES:
		if f.begins_with(kind):
			out.add_stream(-1, _got[f])
	return out


func _on_struck(at: Vector3, hard: float) -> void:
	if muted:
		return
	_anvil.global_position = at
	_level(_anvil, ANVIL_DB - (1.0 - hard) * 14.0)
	_anvil.play()


func _on_sawing(at: Vector3) -> void:
	if muted:
		return
	_saw.global_position = at
	_level(_saw, SAW_DB)
	_saw.play()


## One stroke when an hour turns of itself: not on loading, sleeping or any other leap of the clock.
func _toll() -> void:
	var now := WorldTime.minutes
	var before := _minutes
	_minutes = now
	if before < 0.0 or now <= before or now - before > 3.0 or floorf(now / 60.0) == floorf(before / 60.0) or GameClock._tween_to >= 0.0:
		return
	if _bell == null or _out_of_hearing():
		return
	rung += 1
	var ear := _ear()
	var roof := PhysicsRayQueryParameters3D.create(ear + Vector3.UP * 0.3, ear + Vector3.UP * 16.0, 1)
	var inside := not get_world_3d().direct_space_state.intersect_ray(roof).is_empty()
	_level(_bell, BELL_DB + BELL_NIGHT * WorldTime.night_amount() + (BELL_INDOORS if inside else 0.0))
	_bell.attenuation_filter_cutoff_hz = 700.0 if inside else 3500.0
	_bell.play()

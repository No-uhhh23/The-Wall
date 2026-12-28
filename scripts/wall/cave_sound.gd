class_name CaveSound
extends Node3D
## The cavern behind the fissure: a very low bed, a drop now and then where there is
## water, and the wind of the outside left behind at the crack, to come back as a
## draught before each gate. Files: audio/sfx/air (tools/sfx/air.py).

const DIR := "res://audio/sfx/air/%s.ogg"
const DROPS := 5
const LEVEL := -7.0
const DROP := -7.0
const SILENT := -60.0
const GAP := Vector2(3.0, 11.0)     # seconds between drops
const NEAR_WATER := 38.0

var cavern: Node3D
var deep := 0.0                # 0 outside or before a gate, 1 far inside
var inside := false
var drops: Array = []          # tests: [msec, where], newest last
var _bed: AudioStreamPlayer
var _drop: AudioStreamPlayer3D
var _wait := 2.0
var _t := 0.0
var _want := SILENT
var _now := SILENT


func _ready() -> void:
	ResourceLoader.load_threaded_request(DIR % "cave")
	for i in DROPS:
		ResourceLoader.load_threaded_request(DIR % ("drip_%d" % i))
	_bed = AudioStreamPlayer.new()
	_drop = AudioStreamPlayer3D.new()
	for p: Node in [_bed, _drop]:
		p.set("bus", &"Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else &"Master")
		add_child(p)
	_bed.volume_db = SILENT
	_drop.unit_size = 14.0
	_drop.max_distance = 70.0
	_drop.volume_db = DROP
	_drop.max_db = DROP
	_drop.attenuation_filter_cutoff_hz = 20500.0


func _exit_tree() -> void:
	WallAmbience.shut = 0.0


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		_look()
	WallAmbience.shut = move_toward(WallAmbience.shut, deep, delta * 0.5)
	_now = move_toward(_now, _want, delta * (18.0 if _now < -30.0 else 5.0))
	if _now <= SILENT + 0.5:
		if _bed.playing:
			_bed.stop()
	elif _bed.playing or _start():
		_bed.volume_db = _now
	if not inside:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(GAP.x, GAP.y)
		_fall()


func _start() -> bool:
	if _bed.stream == null:
		for f in ["cave"] + range(DROPS).map(func(i: int) -> String: return "drip_%d" % i):
			if ResourceLoader.load_threaded_get_status(DIR % f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return false
		var s: AudioStreamOggVorbis = (ResourceLoader.load_threaded_get(DIR % "cave") as AudioStream).duplicate()
		s.loop = true
		_bed.stream = s
		var any := AudioStreamRandomizer.new()
		any.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		any.random_pitch = 1.12
		any.random_volume_offset_db = 2.5
		for i in DROPS:
			any.add_stream(-1, ResourceLoader.load_threaded_get(DIR % ("drip_%d" % i)))
		_drop.stream = any
	_bed.play(randf() * _bed.stream.get_length())
	return true


func _ear() -> Vector3:
	var l := get_viewport().get_audio_listener_3d()
	var c := get_viewport().get_camera_3d()
	return l.global_position if l else c.global_position if c else Vector3.ZERO


func _look() -> void:
	var p := cavern.to_local(_ear())
	inside = p.z < WallCavern.FACE_Z - 6.0 and p.y < 60.0 and not BeyondAir.unheard(get_tree())
	if not inside:
		deep = 0.0
		_want = SILENT
		return
	deep = smoothstep(WallCavern.FACE_Z - 6.0, WallCavern.FACE_Z - 62.0, p.z)
	var gate := 1e9
	for d: Array in (cavern as WallCavern)._door_spots:
		gate = minf(gate, p.distance_to(d[0]))
	var draught := 1.0 - smoothstep(6.0, 20.0, gate)
	_want = LEVEL - 12.0 * (1.0 - deep) + 2.0 * draught
	deep *= 1.0 - 0.6 * draught


## One drop, from the water nearest you or another within hearing.
func _fall() -> void:
	if _drop.stream == null:
		return
	var ear := _ear()
	var near: Array = []
	for m: Node in cavern.find_children("Pool*", "MeshInstance3D", true, false):
		if (m as Node3D).global_position.distance_to(ear) < NEAR_WATER:
			near.append(m)
	if near.is_empty():
		return
	var pool: MeshInstance3D = near.pick_random()
	var box := pool.get_aabb()
	var at := pool.global_position + Vector3(randf_range(-0.35, 0.35) * box.size.x, 0.0, randf_range(-0.35, 0.35) * box.size.z)
	_drop.global_position = at
	_drop.play()
	drops.append([Time.get_ticks_msec(), at])
	if drops.size() > 40:
		drops.pop_front()

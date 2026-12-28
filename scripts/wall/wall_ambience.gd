class_name WallAmbience
extends Node
## The sound of the Wall, synthesised (no audio files): a low moaning wind
## that rises and gusts the closer you get, a sub-bass rumble from deep in the
## rock, thunder rolling down after each lightning strike, and the crack of
## falling rock. Volume follows the active camera's distance to the face.
##
## The samples are made on a thread of their own, not in _process: per-sample
## GDScript cost the main thread a few ms every frame, and a slow frame left
## the buffer empty (crackle, wind dropping out). The main thread only sets
## _closeness / _gust_target and queues thunder and rock events.

var wall: Node3D
## How far the rock shuts the wind out, 0 to 1 (CaveSound).
static var shut := 0.0
const OPEN_DB := -6.0
const SHUT_DB := -22.0

const RATE := 22050.0
var _player: AudioStreamPlayer
var _pb: AudioStreamGeneratorPlayback
var _rng := RandomNumberGenerator.new()

# wind state
var _brown := 0.0
var _bp := [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0]]   # state-variable filters
var _rumble := 0.0
var _rumble2 := 0.0
var _t := 0.0
var _gust := 0.0
var _gust_target := 0.3
var _gust_timer := 0.0
var _closeness := 0.0
# one-shot events: {delay, dur, amp, kind, t}
var _events: Array = []
var _ev_lp := 0.0
var _ev_lp2 := 0.0
var _incoming: Array = []        # events queued by the main thread
var _mutex := Mutex.new()
var _thread: Thread
var _running := false


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.15
	_player = AudioStreamPlayer.new()
	_player.stream = gen
	_player.volume_db = OPEN_DB
	_player.bus = &"Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else &"Master"
	add_child(_player)
	_player.play()
	_pb = _player.get_stream_playback()
	if _pb == null:
		return
	_running = true
	_thread = Thread.new()
	_thread.start(_run, Thread.PRIORITY_HIGH)


func _exit_tree() -> void:
	_running = false
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	_thread = null


func _run() -> void:
	while _running:
		if _pb.get_frames_available() >= 256:
			_fill()
		else:
			OS.delay_msec(4)


func _process(delta: float) -> void:
	if _pb == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam and wall:
		var local := wall.to_local(cam.global_position)
		var d := maxf(local.z, 0.0)
		_closeness = lerpf(_closeness, 1.0 - clampf((d - 10.0) / 380.0, 0.0, 1.0), clampf(delta * 0.5, 0.0, 1.0))
	_player.volume_db = lerpf(OPEN_DB, SHUT_DB, shut)
	_gust_timer -= delta
	if _gust_timer <= 0.0:
		_gust_timer = randf_range(2.0, 7.0)   # not _rng: the audio thread owns it
		_gust_target = randf_range(0.15, 1.0)


func _fill() -> void:
	var n := _pb.get_frames_available()
	if n <= 0:
		return
	_mutex.lock()
	if not _incoming.is_empty():
		_events.append_array(_incoming)
		_incoming.clear()
	_mutex.unlock()
	var base_gain := lerpf(0.12, 0.75, _closeness)
	# Filter frequencies sweep slowly, so set them once per buffer.
	var t0 := _t
	var f0 := 2.0 * sin(PI * (170.0 + 70.0 * sin(t0 * 0.23) + 120.0 * _gust) / RATE)
	var f1 := 2.0 * sin(PI * (310.0 + 140.0 * sin(t0 * 0.17 + 1.3) + 200.0 * _gust) / RATE)
	var f2 := 2.0 * sin(PI * (620.0 + 260.0 * sin(t0 * 0.11 + 2.1) + 300.0 * _gust) / RATE)
	var a2 := 0.22 * _gust
	var q := 0.06   # low damping = strong resonance: the moan and whistle
	var l0: float = _bp[0][0]
	var b0: float = _bp[0][1]
	var l1: float = _bp[1][0]
	var b1: float = _bp[1][1]
	var l2: float = _bp[2][0]
	var b2: float = _bp[2][1]
	var buf := PackedVector2Array()
	buf.resize(n)
	for i in n:
		_t += 1.0 / RATE
		_gust = lerpf(_gust, _gust_target, 0.00003)
		var white := _rng.randf() * 2.0 - 1.0
		_brown = clampf(_brown * 0.995 + white * 0.06, -1.0, 1.0)
		var src := white * 0.5 + _brown * 0.5
		l0 += f0 * b0
		b0 += f0 * (src - l0 - q * b0)
		l1 += f1 * b1
		b1 += f1 * (src - l1 - q * b1)
		l2 += f2 * b2
		b2 += f2 * (src - l2 - q * b2)
		var w := (b0 * 0.9 + b1 * 0.55 + b2 * a2) * 0.22 * (0.45 + _gust)
		# Rumble deep in the rock.
		_rumble += (_brown - _rumble) * 0.004
		_rumble2 += (_rumble - _rumble2) * 0.004
		var r := _rumble2 * 3.5 * (0.6 + 0.4 * sin(_t * 0.07))
		var s := (w + r) * base_gain
		if not _events.is_empty():
			s += _event_sample(white)
		s = clampf(s, -1.0, 1.0)
		buf[i] = Vector2(s, s)
	_bp[0][0] = l0
	_bp[0][1] = b0
	_bp[1][0] = l1
	_bp[1][1] = b1
	_bp[2][0] = l2
	_bp[2][1] = b2
	_pb.push_buffer(buf)


func _event_sample(white: float) -> float:
	if _events.is_empty():
		return 0.0
	var out := 0.0
	_ev_lp += (white - _ev_lp) * 0.02
	_ev_lp2 += (_ev_lp - _ev_lp2) * 0.05
	for i in range(_events.size() - 1, -1, -1):
		var e: Dictionary = _events[i]
		e.t += 1.0 / RATE
		var t: float = e.t - e.delay
		if t < 0.0:
			continue
		var dur: float = e.dur
		if t > dur:
			_events.remove_at(i)
			continue
		var env: float
		if e.kind == 0:
			# Thunder: sharp crack, then a long uneven roll.
			env = exp(-t * 0.9) * (0.7 + 0.3 * sin(t * 9.0 + sin(t * 3.1) * 2.0))
			var crack := exp(-t * 14.0) * white * 0.25   # soft: a far-off storm, not a blast
			out += (_ev_lp2 * 9.0 * env + crack) * float(e.amp)
		else:
			# Rock hitting the ground: thump and crumble.
			env = exp(-t * 4.0)
			out += (_ev_lp2 * 10.0 + white * 0.25 * exp(-t * 10.0)) * env * float(e.amp)
	return out


## Called by WallStorm when lightning strikes.
func thunder(world_pos: Vector3, strength: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var dist := 800.0
	if cam:
		dist = cam.global_position.distance_to(world_pos)
	_queue({"delay": dist / 343.0 * 0.35, "dur": 7.0, "amp": strength * lerpf(0.35, 0.15, clampf(dist / 2500.0, 0, 1)), "kind": 0, "t": 0.0})


## Called by TheWall when a falling rock lands.
func rock_impact(world_pos: Vector3, size: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var dist := cam.global_position.distance_to(world_pos)
	if dist > 600.0:
		return
	_queue({"delay": dist / 343.0, "dur": 2.0, "amp": clampf(size / 4.0, 0.2, 1.0) * (1.0 - dist / 600.0), "kind": 1, "t": 0.0})


func _queue(e: Dictionary) -> void:
	_mutex.lock()
	_incoming.append(e)
	_mutex.unlock()

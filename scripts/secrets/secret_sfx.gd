class_name SecretSfx
extends RefCounted
## Little synthesised sounds for the hidden places (no audio files needed):
## discovery chime, bells, stone grinding, flame catching, a failure hiss,
## the cache opening and a whisper. Real files win: drop
## res://audio/secrets/<name>.ogg (or .wav) to replace one.

const RATE := 22050
const NAMES := ["discover", "solved", "bell", "grind", "flame", "fail", "open", "whisper", "rune"]
static var _cache := {}
static var _mutex := Mutex.new()
static var _warm_task := -1


## Synthesises every sound on a worker thread (Essentials calls this at boot),
## so the first bell or grind never stalls a frame. Pitch is applied by the
## player, so one take per name covers every pitch.
static func warm() -> void:
	if _warm_task != -1:
		return
	_warm_task = WorkerThreadPool.add_task(func() -> void:
		for n: String in NAMES:
			_stream(n))


## Waits for warm() to finish (call before quitting).
static func finish_warm() -> void:
	if _warm_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_warm_task)
		_warm_task = -2


## Drops the cached sounds (on quit, so nothing is reported as leaked).
static func clear() -> void:
	_mutex.lock()
	_cache.clear()
	_mutex.unlock()


static func play(name: String, at: Node, pitch := 1.0, volume_db := 0.0) -> void:
	if at == null or not at.is_inside_tree():
		return
	var stream := _stream(name)
	if stream == null:
		return
	var p: Node
	if at is Node3D and name != "discover":
		var p3 := AudioStreamPlayer3D.new()
		p3.unit_size = 8.0
		p3.max_distance = 60.0
		p3.volume_db = volume_db
		p3.pitch_scale = maxf(pitch, 0.05)
		p = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.volume_db = volume_db
		p2.pitch_scale = maxf(pitch, 0.05)
		p = p2
	p.set("stream", stream)
	p.set("bus", "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master")
	at.add_child(p)
	if p is AudioStreamPlayer3D and at is Node3D:
		(p as Node3D).global_position = (at as Node3D).global_position
	p.call("play")
	p.connect("finished", p.queue_free)


static func _stream(name: String) -> AudioStream:
	_mutex.lock()
	var hit: AudioStream = _cache.get(name)
	_mutex.unlock()
	if hit:
		return hit
	for ext in ["ogg", "wav"]:
		var path := "res://audio/secrets/%s.%s" % [name, ext]
		if ResourceLoader.exists(path):
			var f: AudioStream = load(path)
			_mutex.lock()
			_cache[name] = f
			_mutex.unlock()
			return f
	var s: PackedFloat32Array
	match name:
		"discover": s = _chord([523.25, 659.25, 783.99, 1046.5], 2.6, 0.18)
		"solved": s = _chord([392.0, 493.88, 587.33, 783.99], 2.2, 0.12)
		"bell": s = _bell(440.0, 2.4)
		"grind": s = _noise(0.7, 180.0, 0.5)
		"flame": s = _noise(0.5, 900.0, 0.8)
		"fail": s = _noise(0.9, 2500.0, 0.35)
		"open": s = _chord([261.63, 329.63, 392.0], 1.4, 0.05)
		"whisper": s = _noise(1.6, 3200.0, 0.18)
		"rune": s = _bell(660.0, 1.2, 0.5)
		_: return null
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	var bytes := PackedByteArray()
	bytes.resize(s.size() * 2)
	for i in s.size():
		bytes.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 30000.0))
	w.data = bytes
	_mutex.lock()
	if _cache.has(name):
		w = _cache[name]   # the worker (or main thread) got there first
	else:
		_cache[name] = w
	_mutex.unlock()
	return w


## Notes rolled one after another, each a soft bell, ringing together.
static func _chord(freqs: Array, length: float, gap: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for k in freqs.size():
		var start := int(k * gap * RATE)
		var f: float = freqs[k]
		for i in range(start, n):
			var t := float(i - start) / RATE
			var env := minf(t * 60.0, 1.0) * exp(-t * 2.2)
			out[i] += (sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.0 * t) + 0.12 * sin(TAU * f * 3.01 * t)) * env * 0.22
	return out


static func _bell(f: float, length: float, gain := 0.7) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var partials := [[1.0, 1.0, 1.6], [2.0, 0.6, 2.4], [2.76, 0.4, 3.2], [5.4, 0.2, 5.0], [0.5, 0.3, 1.1]]
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for p in partials:
			v += sin(TAU * f * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]))
		out[i] = v * minf(t * 200.0, 1.0) * gain * 0.3
	return out


## Filtered noise burst: grinding stone (low), flame (mid), hiss (high).
static func _noise(length: float, cutoff: float, gain: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cutoff)
	var a := clampf(TAU * cutoff / RATE, 0.0, 1.0)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		y += a * (rng.randf_range(-1.0, 1.0) - y)
		var env := minf(t * 20.0, 1.0) * clampf((length - t) / (length * 0.6), 0.0, 1.0)
		out[i] = y * env * gain * (2.5 if cutoff < 500.0 else 1.0)
	return out

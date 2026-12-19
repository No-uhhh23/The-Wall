extends RefCounted
## Small sounds made in code, once, on a worker thread: footsteps for every
## kind of ground, landings, a heartbeat, rain, wind and thunder.
## Real recordings win: res://audio/foley/<name>.ogg or .wav.
## Preload it: const Foley := preload("res://scripts/polish/foley.gd")

const RATE := 22050
const TAKES := 5
## surface: [length s, low cut Hz, high cut Hz, grains, thud Hz, thud level, level]
const GROUND := {
	"grass": [0.17, 700.0, 4200.0, 26, 78.0, 0.35, 0.5],
	"dirt": [0.14, 250.0, 2400.0, 18, 85.0, 0.6, 0.6],
	"leaves": [0.22, 1400.0, 7000.0, 34, 75.0, 0.3, 0.6],
	"stone": [0.11, 500.0, 5200.0, 7, 150.0, 0.5, 0.6],
	"wood": [0.16, 150.0, 1500.0, 4, 125.0, 1.0, 0.75],
	"sand": [0.22, 500.0, 3000.0, 60, 65.0, 0.25, 0.5],
	"snow": [0.24, 900.0, 3600.0, 40, 90.0, 0.35, 0.7],
	"mud": [0.24, 120.0, 1300.0, 12, 70.0, 0.6, 0.7],
	"ash": [0.2, 300.0, 1800.0, 50, 60.0, 0.4, 0.5],
	"glass": [0.2, 2600.0, 9000.0, 16, 140.0, 0.3, 0.5],
	"water": [0.34, 300.0, 3200.0, 22, 60.0, 0.3, 0.8],
}

static var _cache: Dictionary = {}
static var _mutex := Mutex.new()
static var _task := -1


static func warm() -> void:
	if _task != -1 or DisplayServer.get_name() == "headless":
		return
	_task = WorkerThreadPool.add_task(func() -> void:
		for g: String in GROUND:
			for k in TAKES:
				stream("step_%s_%d" % [g, k])
		for n: String in ["heart", "land", "rain", "wind", "thunder_0", "thunder_1", "bell", "hoof", "wing"]:
			stream(n))


static func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -2
	_mutex.lock()
	_cache.clear()
	_mutex.unlock()


static func stream(name: String) -> AudioStream:
	_mutex.lock()
	var hit: AudioStream = _cache.get(name)
	_mutex.unlock()
	if hit:
		return hit
	var s: AudioStream
	for ext in ["ogg", "wav"]:
		var p := "res://audio/foley/%s.%s" % [name, ext]
		if ResourceLoader.exists(p):
			s = load(p)
	if s == null:
		s = _make(name)
	_mutex.lock()
	_cache[name] = s
	_mutex.unlock()
	return s


static func bus() -> StringName:
	return &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"


# --- making them --------------------------------------------------------------------

static func _make(name: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = name.hash()
	if name.begins_with("step_"):
		return _step(rng, GROUND.get(name.split("_")[1], GROUND.dirt))
	match name:
		"heart": return _heart()
		"bell": return _bell()
		"hoof": return _hoof(rng)
		"wing": return _wing(rng)
		"land": return _step(rng, [0.3, 120.0, 1400.0, 10, 55.0, 1.6, 0.9])
		"rain": return _loop(rng, 5.0, 900.0, 7500.0, 0.0, 420)
		"wind": return _loop(rng, 9.0, 130.0, 620.0, 0.75, 0)
	return _thunder(rng)


## A footfall: many tiny grains of filtered noise over a soft thud.
static func _step(rng: RandomNumberGenerator, g: Array) -> AudioStreamWAV:
	var n := int(float(g[0]) * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var env := PackedFloat32Array()
	env.resize(n)
	for k in int(g[3]):
		# Heel, then the roll onto the toes.
		var at := int(pow(rng.randf(), 1.7) * 0.75 * n)
		var lvl := rng.randf_range(0.25, 1.0) * (1.0 - float(at) / n)
		var dec := rng.randf_range(250.0, 900.0)
		for i in range(at, mini(at + 400, n)):
			env[i] += lvl * exp(-float(i - at) * dec / RATE)
	var lo := 0.0
	var hi := 0.0
	var ka := 1.0 - exp(-TAU * float(g[2]) / RATE)
	var kb := 1.0 - exp(-TAU * float(g[1]) / RATE)
	var ph := 0.0
	for i in n:
		var w := rng.randf_range(-1.0, 1.0)
		hi += (w - hi) * ka
		lo += (hi - lo) * kb
		var t := float(i) / RATE
		ph += TAU * float(g[4]) * (1.0 + 0.8 * exp(-t * 60.0)) / RATE
		out[i] = (hi - lo) * minf(env[i], 1.6) + sin(ph) * exp(-t * 38.0) * float(g[5]) * 0.5
	return _wav(out, float(g[6]), false)


static func _heart() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(0.6 * RATE))
	for beat: Array in [[0.0, 1.0, 52.0], [0.2, 0.7, 60.0]]:
		for i in range(int(float(beat[0]) * RATE), out.size()):
			var t := float(i) / RATE - float(beat[0])
			out[i] += sin(TAU * float(beat[2]) * t * (1.0 + 0.4 * exp(-t * 30.0))) * exp(-t * 18.0) * minf(t * 200.0, 1.0) * float(beat[1])
	return _wav(out, 0.9, false)


## A hollow knock: the shoe, then the hoof behind it.
static func _hoof(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(0.12 * RATE))
	for part: Array in [[1180.0, 0.8, 75.0, 0.0], [760.0, 1.0, 55.0, 0.003], [2350.0, 0.3, 130.0, 0.0], [310.0, 0.6, 40.0, 0.004]]:
		for i in out.size():
			var t := float(i) / RATE - float(part[3])
			if t > 0.0:
				out[i] += sin(TAU * float(part[0]) * t) * exp(-t * float(part[2])) * float(part[1])
	for i in 90:
		out[i] += rng.randf_range(-0.6, 0.6) * (1.0 - i / 90.0)
	return _wav(out, 0.7, false)


## One beat of a big wing: air pushed down, then let go.
static func _wing(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(0.5 * RATE))
	var hi := 0.0
	var lo := 0.0
	for i in out.size():
		var x := float(i) / out.size()
		var push := exp(-pow((x - 0.28) / 0.13, 2.0)) + 0.35 * exp(-pow((x - 0.66) / 0.12, 2.0))
		hi += (rng.randf_range(-1.0, 1.0) - hi) * (0.05 + 0.16 * push)
		lo += (hi - lo) * 0.018
		out[i] = (hi - lo) * push
	return _wav(out, 0.7, false)


## A cracked old bell, low, with a long hum.
static func _bell() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(5.5 * RATE))
	for part: Array in [[0.5, 1.0, 0.55], [1.0, 0.8, 0.9], [1.19, 0.6, 1.3], [1.5, 0.35, 1.7], [2.0, 0.5, 1.9], [2.74, 0.25, 3.2], [3.76, 0.15, 5.0]]:
		var f := 147.0 * float(part[0])
		for i in out.size():
			var t := float(i) / RATE
			out[i] += sin(TAU * f * t) * (1.0 + 0.25 * sin(TAU * 1.3 * float(part[0]) * t)) * exp(-t * float(part[2])) * float(part[1]) * minf(t * 400.0, 1.0)
	return _wav(out, 0.8, false)


static func _thunder(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(5.0 * RATE))
	var a := 0.0
	var b := 0.0
	var rolls: Array = []
	for k in 6:
		rolls.append([rng.randf_range(0.0, 2.4), rng.randf_range(0.3, 1.0), rng.randf_range(0.9, 2.4)])
	for i in out.size():
		var t := float(i) / RATE
		a += (rng.randf_range(-1.0, 1.0) - a) * 0.045
		b += (a - b) * 0.03
		var e := 0.0
		for r: Array in rolls:
			if t > float(r[0]):
				e += float(r[1]) * exp(-(t - float(r[0])) * float(r[2])) * minf((t - float(r[0])) * 12.0, 1.0)
		out[i] = (a * 0.5 + b * 2.2) * e
	return _wav(out, 0.8, false)


## Seamless noise bed: the tail is folded back over the start.
static func _loop(rng: RandomNumberGenerator, sec: float, lo_hz: float, hi_hz: float, gusts: float, drops: int) -> AudioStreamWAV:
	var n := int(sec * RATE)
	var fold := int(0.5 * RATE)
	var raw := PackedFloat32Array()
	raw.resize(n + fold)
	var hi := 0.0
	var lo := 0.0
	for i in raw.size():
		var t := float(i % n) / n
		var g := 1.0 + gusts * (sin(TAU * t * 2.0) * 0.5 + sin(TAU * t * 5.0 + 1.0) * 0.35)
		hi += (rng.randf_range(-1.0, 1.0) - hi) * (1.0 - exp(-TAU * hi_hz * (0.6 + 0.4 * g) / RATE))
		lo += (hi - lo) * (1.0 - exp(-TAU * lo_hz / RATE))
		raw[i] = (hi - lo) * maxf(g, 0.1)
	for k in drops:   # drops close by
		var at := rng.randi_range(0, n - 500)
		var f := rng.randf_range(1400.0, 4200.0)
		var v := rng.randf_range(0.05, 0.3)
		for i in 400:
			raw[at + i] += sin(TAU * f * i / RATE) * exp(-i * 0.018) * v
	var out := raw.slice(0, n)
	for i in fold:
		var w := float(i) / fold
		out[i] = raw[i] * sqrt(w) + raw[n + i] * sqrt(1.0 - w)
	return _wav(out, 0.5, true)


static func _wav(d: PackedFloat32Array, level: float, loop: bool) -> AudioStreamWAV:
	var peak := 0.001
	for v in d:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(d.size() * 2)
	var k := level * 32000.0 / peak
	for i in d.size():
		bytes.encode_s16(i * 2, int(d[i] * k))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = d.size()
	return w

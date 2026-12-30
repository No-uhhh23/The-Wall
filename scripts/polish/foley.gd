extends RefCounted
## Footsteps: step(surface), real recordings for every kind of ground.
## And small sounds made in code, once, on a worker thread: a heartbeat, rain,
## wind, thunder, wings.
## Real recordings win: res://audio/foley/<name>.ogg or .wav.
## Preload it: const Foley := preload("res://scripts/polish/foley.gd")

const RATE := 22050
const WATER := "res://audio/water/step_%d.ogg"
## Every kind of ground there are recorded steps for (audio/foley/steps, made by
## tools/sfx/steps/build.py, all equally loud): how loud it is in the game, dB.
## Soft ground is quiet, hard ground carries. ground_underfoot.gd names them.
const GROUND := {
	"grass": -3.0, "straw": -2.5, "dirt": -2.0, "leaves": -2.5, "forest": -2.5, "gravel": -2.0,
	"cobble": -1.0, "stone": -1.0, "rock": -1.0, "wood": -1.0, "bridge": 0.0, "carpet": -5.0,
	"snow": -2.0, "ice": -2.5, "sand": -4.0, "mud": -2.5, "ash": -4.0, "glass": -4.0,
	"bone": -2.5, "metal": -2.0, "water": -2.0,
}

## What a mount adds to any ground (audio/foley/hooves), as loud as the steps.
const FEET := ["hoof", "hoof_hard", "paw", "claw"]

static var _cache: Dictionary = {}
static var _mutex := Mutex.new()
static var _task := -1
static var _takes: Dictionary = {}    # surface -> its recorded steps
static var _left: Dictionary = {}     # surface -> takes not heard since the last shuffle


static func warm() -> void:
	if _task != -1 or DisplayServer.get_name() == "headless":
		return
	_task = WorkerThreadPool.add_task(func() -> void:
		for g: String in GROUND:
			_steps(g)
		for n: String in ["heart", "rain", "wind", "thunder_0", "thunder_1", "bell", "wing"]:
			stream(n)
		for f: String in FEET:
			_steps(f))


static func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -2
	_mutex.lock()
	_cache.clear()
	_takes.clear()
	_left.clear()
	_mutex.unlock()


## The next footfall on a surface. Goes through all its takes in a new order
## each round, so none is heard twice in a row.
static func step(surface: String) -> AudioStream:
	var takes := _steps(surface if GROUND.has(surface) or surface in FEET else "dirt")
	if takes.is_empty():
		return null
	var left: Array = _left.get(surface, [])
	if left.is_empty():
		var last: Variant = _left.get(surface + "/last")
		left = range(takes.size())
		left.shuffle()
		if left[-1] == last and left.size() > 1:
			left.push_front(left.pop_back())
		_left[surface] = left
	var k: int = left.pop_back()
	_left[surface + "/last"] = k
	return takes[k]


static func _steps(surface: String) -> Array:
	_mutex.lock()
	var got: Variant = _takes.get(surface)
	_mutex.unlock()
	if got != null:
		return got
	var list := []
	var path := WATER if surface == "water" else "res://audio/foley/%s/" % ("hooves" if surface in FEET else "steps") + surface + "_%d.ogg"
	while ResourceLoader.exists(path % list.size()):
		list.append(load(path % list.size()))
	_mutex.lock()
	_takes[surface] = list
	_mutex.unlock()
	return list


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


## How long before a foot comes down its sound must start, to be heard with it (s): the
## way to the speaker, the take's own rise, and what the player says a wireless speaker adds.
static func lead() -> float:
	return minf(AudioServer.get_output_latency(), 0.1) + 0.012 + float(GameSettings.get_value("speaker_delay"))


## Your own feet, and those of the mount under you, are not somewhere in the world but
## with you: a plain player starts at once (one in 3D waits for the next physics tick)
## and takes nothing off the top, where a step is clear.
static func close_player(parent: Node) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus()
	parent.add_child(p)
	return p


static func bus() -> StringName:
	return &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"


# --- making them --------------------------------------------------------------------

static func _make(name: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = name.hash()
	match name:
		"heart": return _heart()
		"bell": return _bell()
		"wing": return _wing(rng)
		"rain": return _loop(rng, 5.0, 900.0, 7500.0, 0.0, 420)
		"wind": return _loop(rng, 9.0, 130.0, 620.0, 0.75, 0)
	return _thunder(rng)


static func _heart() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(0.6 * RATE))
	for beat: Array in [[0.0, 1.0, 52.0], [0.2, 0.7, 60.0]]:
		for i in range(int(float(beat[0]) * RATE), out.size()):
			var t := float(i) / RATE - float(beat[0])
			out[i] += sin(TAU * float(beat[2]) * t * (1.0 + 0.4 * exp(-t * 30.0))) * exp(-t * 18.0) * minf(t * 200.0, 1.0) * float(beat[1])
	return _wav(out, 0.9, false)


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

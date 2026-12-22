extends RefCounted
## Water sounds, synthesised like SecretSfx: filtered noise for the wash plus
## little rising "bubble" notes, which is what makes water sound like water.
## Everything is made once on a worker thread (warm()) and cached. Asking for a
## sound that is not ready returns null: silence, never a hitch.
## Real files win (step and wade are recorded, tools/sfx/steps/build.py): drop res://audio/water/<name>_<n>.ogg (or .wav).

const RATE := 22050
## name: [takes, seconds, noise gain, noise cutoff Hz, noise attack s, noise decay /s,
##        bubbles, bubble Hz low, high, bubble gain, thump gain]
const RECIPES := {
	"step": [6, 0.32, 0.55, 2600.0, 0.006, 15.0, 9, 420.0, 1500.0, 0.16, 0.0],
	"wade": [6, 0.65, 0.42, 1000.0, 0.14, 6.0, 15, 260.0, 900.0, 0.13, 0.0],
	"stroke": [2, 0.80, 0.50, 1400.0, 0.20, 5.5, 18, 240.0, 1000.0, 0.13, 0.0],
	"splash": [2, 0.75, 0.80, 3600.0, 0.008, 7.0, 26, 320.0, 1500.0, 0.15, 0.15],
	"plunge": [2, 1.50, 0.95, 2400.0, 0.012, 3.6, 60, 130.0, 900.0, 0.17, 0.75],
	"surface": [2, 0.95, 0.60, 3000.0, 0.09, 5.0, 28, 500.0, 1900.0, 0.13, 0.0],
	"drip": [3, 0.20, 0.0, 1000.0, 0.01, 20.0, 2, 900.0, 2000.0, 0.42, 0.0],
	"plop": [2, 0.32, 0.30, 2800.0, 0.004, 20.0, 5, 260.0, 650.0, 0.34, 0.1],
}

## Brings every sound to the loudness of a recorded footstep (dB), so that what
## water_world.gd asks for compares: at the same dB a plunge is as loud as a step.
## Measured by ear curve; measure again when a sound changes.
const EVEN := {"stroke": -8.0, "splash": -18.0, "plunge": -18.0, "surface": -16.0, "drip": -3.0, "plop": -7.5}

static var _cache := {}      # name -> Array of AudioStream
static var _mutex := Mutex.new()
static var _task := -1


static func warm() -> void:
	if _task != -1 or not _cache.is_empty():
		return
	_task = WorkerThreadPool.add_task(_make_all, false, "water sounds")


static func finish_warm() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## On quit: waits for the worker, then drops the cache so nothing leaks.
static func clear() -> void:
	finish_warm()
	_cache = {}


## A random take, or null while the worker has not got to it yet.
static func take(name: String) -> AudioStream:
	_mutex.lock()
	var takes: Array = _cache.get(name, [])
	_mutex.unlock()
	return null if takes.is_empty() else takes[randi() % takes.size()]


static func _make_all() -> void:
	for name: String in RECIPES:
		var takes := []
		for n in int(RECIPES[name][0]):
			var s: AudioStream = null
			for ext in ["ogg", "wav"]:
				var path := "res://audio/water/%s_%d.%s" % [name, n, ext]
				if ResourceLoader.exists(path):
					s = load(path)
					break
			takes.append(s if s else _synth(RECIPES[name], hash(name) + n * 977))
		_mutex.lock()
		_cache[name] = takes
		_mutex.unlock()


static func _synth(r: Array, seed_value: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := int(float(r[1]) * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	# The wash: white noise through two one-pole low-passes, minus its rumble.
	var gain: float = r[2]
	if gain > 0.0:
		var a := clampf(TAU * float(r[3]) / RATE, 0.0, 0.9)
		var attack: float = r[4]
		var decay: float = r[5]
		var y1 := 0.0
		var y2 := 0.0
		var low := 0.0
		for i in n:
			var t := float(i) / RATE
			y1 += a * (rng.randf_range(-1.0, 1.0) - y1)
			y2 += a * (y1 - y2)
			low += 0.02 * (y2 - low)
			var env := t / attack if t < attack else exp(-(t - attack) * decay)
			out[i] = (y2 - low) * env * gain * 1.6
	# The bubbles: short notes that rise as they ring, scattered over the sound.
	for b in int(r[6]):
		var f := float(r[7]) * pow(float(r[8]) / float(r[7]), rng.randf())
		var start := 0 if b == 0 and gain <= 0.0 else int(pow(rng.randf(), 1.4) * 0.75 * n)
		var ring := 14.0 + f * 0.022
		var amp := float(r[9]) * rng.randf_range(0.35, 1.0)
		var rise := rng.randf_range(1.0, 5.0)
		var ph := 0.0
		for i in mini(int(4.5 / ring * RATE), n - start):
			var t := float(i) / RATE
			ph += TAU * f * (1.0 + rise * t) / RATE
			out[start + i] += sin(ph) * minf(t * 400.0, 1.0) * exp(-t * ring) * amp
	# The body hitting the surface.
	var thump: float = r[10]
	if thump > 0.0:
		var ph := 0.0
		for i in mini(int(0.4 * RATE), n):
			var t := float(i) / RATE
			ph += TAU * (46.0 + 70.0 * exp(-t * 18.0)) / RATE
			out[i] += sin(ph) * exp(-t * 11.0) * thump
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var tail := minf(float(n - i) / 400.0, 1.0)   # no click at the end
		bytes.encode_s16(i * 2, int(clampf(out[i] * tail, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w

extends RefCounted
## Notes for the town quests, made here so no files are needed: a hollow reed,
## the same notes in the throat of something as big as a hill, and Old Merrow.
## Four notes, 0 to 3, low to high.

const RATE := 22050
const NOTES := [293.66, 349.23, 440.0, 523.25]     # D F A C
static var _made := {}


static func stream(voice: String, note: int) -> AudioStreamWAV:
	var key := "%s%d" % [voice, note]
	if not _made.has(key):
		_made[key] = _make(voice, NOTES[note])
	return _made[key]


## Plays one note where `at` stands. Returns how long to wait before the next.
static func play(voice: String, note: int, at: Node3D, db := 0.0) -> float:
	if at == null or not at.is_inside_tree():
		return 0.4
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(voice, note)
	p.unit_size = 30.0 if voice != "reed" else 12.0
	p.max_distance = 260.0
	p.volume_db = db
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	at.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return {"reed": 0.62, "hark": 0.95, "bell": 0.85}[voice]


static func _make(voice: String, f: float) -> AudioStreamWAV:
	var secs: float = {"reed": 1.1, "hark": 3.4, "bell": 4.5}[voice]
	var n := int(secs * RATE)
	var out := PackedByteArray()
	out.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f)
	var breath := 0.0
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		match voice:
			"reed":
				breath = lerpf(breath, rng.randf_range(-1.0, 1.0), 0.35)
				var wob := f * (1.0 + 0.004 * sin(TAU * 5.2 * t) * minf(t * 3.0, 1.0))
				v = sin(TAU * wob * t) * 0.62 + sin(TAU * 3.0 * f * t) * 0.16 + sin(TAU * 2.0 * f * t) * 0.07 + breath * 0.10
				v *= minf(t / 0.06, 1.0) * minf((secs - t) / 0.45, 1.0)
			"hark":
				var g := f * 0.25
				var bend := g * (1.0 - 0.05 * exp(-t * 5.0))
				v = sin(TAU * bend * t) * 0.55 + sin(TAU * bend * 2.0 * t + 0.6) * 0.34 + sin(TAU * bend * 3.0 * t) * 0.14
				v += sin(TAU * bend * 4.01 * t) * 0.10 * (0.6 + 0.4 * sin(TAU * 2.1 * t))
				v *= smoothstep(0.0, 0.35, t) * pow(maxf(1.0 - t / secs, 0.0), 0.8)
			"bell":
				var b := f * 0.5
				for h: Array in [[0.5, 0.42, 0.7], [1.0, 0.5, 1.0], [1.19, 0.28, 1.6], [1.5, 0.16, 2.0], [2.0, 0.26, 2.2], [2.74, 0.14, 3.4], [4.07, 0.08, 5.5]]:
					v += sin(TAU * b * h[0] * t) * h[1] * exp(-t * h[2])
				v *= 0.62 * minf(t / 0.004, 1.0) * minf((secs - t) / 0.4, 1.0)
		out.encode_s16(i * 2, int(clampf(v * 0.8, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = out
	return w

extends RefCounted
## Brewing sounds, synthesised once each: grind, plop, bubble, pour, cork, chime.

const RATE := 22050
static var _cache := {}


static func play(at: Node, name: String, pitch := 1.0, db := -10.0) -> void:
	if at == null or not at.is_inside_tree():
		return
	if not _cache.has(name):
		_cache[name] = _make(name)
	var p := AudioStreamPlayer.new()
	p.stream = _cache[name]
	p.pitch_scale = pitch
	p.volume_db = db
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	at.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


static func _make(name: String) -> AudioStreamWAV:
	var long: float = {"grind": 0.22, "plop": 0.3, "bubble": 0.14, "pour": 0.3, "cork": 0.12, "chime": 1.2}[name]
	var n := int(RATE * long)
	var b := PackedByteArray()
	b.resize(n * 2)
	var low := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := float(i) / n
		var v := 0.0
		match name:
			"grind":
				low = lerpf(low, randf_range(-1, 1), 0.28)
				v = low * sin(u * PI) * (0.6 + 0.4 * sin(t * 260.0))
			"plop":
				ph += TAU * lerpf(190.0, 620.0, u * u) / RATE
				v = sin(ph) * exp(-u * 5.0) + randf_range(-0.25, 0.25) * exp(-u * 16.0)
			"bubble":
				ph += TAU * lerpf(320.0, 780.0, u) / RATE
				v = sin(ph) * sin(u * PI) * 0.5
			"pour":
				low = lerpf(low, randf_range(-1, 1), 0.16)
				ph += TAU * (520.0 + 160.0 * sin(t * 43.0)) / RATE
				v = (low * 0.8 + sin(ph) * 0.12) * sin(u * PI)
			"cork":
				ph += TAU * lerpf(900.0, 260.0, u) / RATE
				v = sin(ph) * exp(-u * 9.0)
			"chime":
				for k: Array in [[784.0, 0.0], [988.0, 0.09], [1175.0, 0.18], [1568.0, 0.27]]:
					if t > k[1]:
						v += sin(TAU * k[0] * (t - k[1])) * exp(-(t - k[1]) * 4.5) * 0.28
		b.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = b
	return w

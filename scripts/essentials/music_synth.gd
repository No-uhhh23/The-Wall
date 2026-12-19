class_name MusicSynth
extends RefCounted
## Writes the game's placeholder score in code: one seamless loop per mood,
## rendered once on a worker thread and cached in user://music/.
## Plucked strings (Karplus-Strong, a lute/harp sound), soft pads, bells and
## drums, all in the same key family so moods crossfade cleanly. Real music
## replaces it by dropping files in res://audio/music/<mood>.ogg (see
## MusicDirector).
##
## Moods: "calm" (outpost, title), "wild" (the land beyond), "fight", "boss".

const RATE := 22050
const VERSION := 3

const MOODS := {
	"calm": {"bpm": 72, "bars": 16, "chords": [[50, 54, 57, 62], [47, 50, 54, 59], [43, 47, 50, 55], [45, 49, 52, 57]],
		"scale": [62, 64, 66, 69, 71, 74, 76, 78], "arp": true, "melody": 0.55, "pad": 0.16, "drums": "", "bell": 0.0, "drone": 0.0, "seed": 11},
	"wild": {"bpm": 60, "bars": 16, "chords": [[45, 52, 57, 60], [41, 48, 53, 57], [43, 50, 55, 59], [40, 47, 52, 55]],
		"scale": [57, 60, 62, 64, 67, 69, 72], "arp": false, "melody": 0.3, "pad": 0.13, "drums": "", "bell": 0.5, "drone": 33.0, "seed": 23},
	"fight": {"bpm": 112, "bars": 16, "chords": [[38, 50, 53, 57], [34, 46, 50, 53], [36, 48, 52, 55], [33, 45, 49, 52]],
		"scale": [62, 64, 65, 67, 69, 70, 72, 74], "arp": true, "melody": 0.4, "pad": 0.11, "drums": "drive", "bell": 0.0, "drone": 0.0, "seed": 37},
	"boss": {"bpm": 96, "bars": 16, "chords": [[36, 48, 51, 55], [32, 44, 48, 51], [29, 41, 44, 48], [31, 43, 47, 50]],
		"scale": [60, 62, 63, 65, 67, 68, 71, 72], "arp": true, "melody": 0.35, "pad": 0.15, "drums": "taiko", "bell": 0.25, "drone": 24.0, "seed": 53},
}


static func cache_path(mood: String) -> String:
	return "user://music/%s_v%d.wav" % [mood, VERSION]


## Loads the cached loop or renders it (seconds of CPU on first run).
static func get_loop(mood: String) -> AudioStreamWAV:
	var path := cache_path(mood)
	if FileAccess.file_exists(path):
		var s := AudioStreamWAV.load_from_file(path)
		if s:
			_set_loop(s)
			return s
	var w := render(mood)
	DirAccess.make_dir_recursive_absolute("user://music")
	w.save_to_wav(path)
	return w


static func render(mood: String) -> AudioStreamWAV:
	var m: Dictionary = MOODS.get(mood, MOODS.calm)
	var rng := RandomNumberGenerator.new()
	rng.seed = m.seed
	var beat := 60.0 / float(m.bpm)
	var bar := beat * 4.0
	var bars: int = m.bars
	var total := int(bar * bars * RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)
	var chords: Array = m.chords
	for b in bars:
		var chord: Array = chords[(b / 2) % chords.size()]
		var t0 := b * bar
		# Pad: the chord held over the bar, slow swell.
		if m.pad > 0.0 and b % 2 == 0:
			for i in range(1, chord.size()):
				_pad(buf, t0, bar * 2.0, _hz(chord[i]), m.pad / chord.size(), total)
		if m.drone > 0.0 and b % 4 == 0:
			_pad(buf, t0, bar * 4.0, _hz(m.drone), m.pad * 0.9, total, 0.5)
		# Bass pluck on the root.
		_pluck(buf, t0, _hz(chord[0]), 0.34, 0.996, total, rng)
		if m.drums != "":
			_pluck(buf, t0 + beat * 2.0, _hz(chord[0]), 0.26, 0.995, total, rng)
		# Arpeggio: eighth notes up and down the chord.
		if m.arp:
			var pattern := [1, 2, 3, 2, 1, 2, 3, 2] if m.drums == "" else [1, 3, 2, 3, 1, 3, 2, 3]
			for k in 8:
				if m.drums == "" and rng.randf() < 0.18:
					continue
				var note: int = chord[pattern[k]] + (12 if m.drums == "" else 0)
				_pluck(buf, t0 + k * beat * 0.5 + rng.randf() * 0.012, _hz(note), 0.11 + rng.randf() * 0.03, 0.9975, total, rng)
		else:
			# Sparse, slow broken chord.
			for k in 3:
				if rng.randf() < 0.65:
					_pluck(buf, t0 + k * beat * 1.33 + rng.randf() * 0.2, _hz(chord[1 + k % 3] + 12), 0.10, 0.9985, total, rng)
		# Melody: a few notes from the scale, phrases every other bar.
		if b % 2 == 1 and rng.randf() < m.melody * 1.6:
			var scale: Array = m.scale
			var idx := rng.randi_range(2, scale.size() - 2)
			var n := rng.randi_range(2, 4)
			for k in n:
				idx = clampi(idx + rng.randi_range(-2, 2), 0, scale.size() - 1)
				_pluck(buf, t0 + k * beat * (1.0 if m.drums == "" else 0.5), _hz(scale[idx]), 0.16, 0.9982, total, rng)
		if m.bell > 0.0 and b % 4 == 2 and rng.randf() < m.bell * 1.5:
			_bell(buf, t0 + beat * rng.randi_range(0, 3), _hz(m.scale[rng.randi_range(0, m.scale.size() - 1)] + 12), 0.08, total)
		# Drums.
		match m.drums:
			"drive":
				for k in 8:
					if k % 4 == 0:
						_kick(buf, t0 + k * beat * 0.5, 0.55, 55.0, total)
					if k % 4 == 2:
						_tom(buf, t0 + k * beat * 0.5, 0.25, 140.0, total, rng)
					_hat(buf, t0 + k * beat * 0.5, 0.05 if k % 2 == 0 else 0.03, total, rng)
				if b % 4 == 3:
					for k in 4:
						_tom(buf, t0 + bar - beat + k * beat * 0.25, 0.22, 110.0 + k * 18.0, total, rng)
			"taiko":
				for k in [0, 3, 6]:
					_kick(buf, t0 + k * beat * 0.5, 0.7, 42.0, total)
				_tom(buf, t0 + beat * 2.0, 0.35, 90.0, total, rng)
				_tom(buf, t0 + beat * 3.5, 0.25, 120.0, total, rng)
	# Tail wraps to the start so the loop is seamless, then gentle limiting.
	var peak := 0.0
	for i in total:
		peak = maxf(peak, absf(buf[i]))
	var gain := 0.85 / maxf(peak, 0.0001)
	gain = minf(gain, 2.5)
	var bytes := PackedByteArray()
	bytes.resize(total * 2)
	for i in total:
		var v := buf[i] * gain
		v = v / (1.0 + absf(v) * 0.35)        # soft clip
		bytes.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	_set_loop(w)
	return w


static func _set_loop(w: AudioStreamWAV) -> void:
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = w.data.size() / 2 if not w.stereo else w.data.size() / 4


static func _hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


## Adds a sample, wrapping past the end so loops stay seamless.
static func _add(buf: PackedFloat32Array, i: int, v: float, total: int) -> void:
	buf[i % total] += v


## Karplus-Strong plucked string.
static func _pluck(buf: PackedFloat32Array, t: float, hz: float, amp: float, decay: float, total: int, rng: RandomNumberGenerator) -> void:
	var n := maxi(int(RATE / hz), 2)
	var ring := PackedFloat32Array()
	ring.resize(n)
	for i in n:
		ring[i] = rng.randf_range(-1.0, 1.0)
	# Soften the attack a little (low-pass the noise burst).
	for i in range(1, n):
		ring[i] = ring[i] * 0.5 + ring[i - 1] * 0.5
	var start := int(t * RATE)
	var length := int(RATE * clampf(2.2 * 110.0 / hz + 0.8, 0.8, 3.5))
	var idx := 0
	var env := amp
	for s in length:
		var a := ring[idx]
		var nxt := ring[(idx + 1) % n]
		ring[idx] = (a + nxt) * 0.5 * decay
		_add(buf, start + s, a * env, total)
		idx = (idx + 1) % n
		if s > length - 2000:
			env *= 0.9975


## Soft pad: a few harmonics with a slow swell and release, light vibrato.
static func _pad(buf: PackedFloat32Array, t: float, dur: float, hz: float, amp: float, total: int, bright := 1.0) -> void:
	var start := int(t * RATE)
	var n := int(dur * RATE)
	var att := 0.35 * n
	var rel := 0.3 * n
	var w := TAU * hz / RATE
	var ph := 0.0
	for s in n:
		var e := minf(s / att, 1.0) * minf((n - s) / rel, 1.0)
		var vib := 1.0 + 0.0025 * sin(TAU * 4.8 * s / RATE)
		ph += w * vib
		var v := sin(ph) + 0.35 * bright * sin(ph * 2.0 + 0.3) + 0.18 * bright * sin(ph * 3.0 + 1.1) + 0.5 * sin(ph * 1.003)
		_add(buf, start + s, v * e * amp * 0.5, total)


## Bell: inharmonic partials, long decay.
static func _bell(buf: PackedFloat32Array, t: float, hz: float, amp: float, total: int) -> void:
	var start := int(t * RATE)
	var n := int(4.0 * RATE)
	var partials := [[1.0, 1.0, 1.0], [2.76, 0.45, 1.6], [5.4, 0.25, 2.6], [0.5, 0.35, 0.7]]
	for s in n:
		var tt := float(s) / RATE
		var v := 0.0
		for p in partials:
			v += p[1] * sin(TAU * hz * p[0] * tt) * exp(-tt * p[2])
		_add(buf, start + s, v * amp * minf(tt * 200.0, 1.0), total)


static func _kick(buf: PackedFloat32Array, t: float, amp: float, base: float, total: int) -> void:
	var start := int(t * RATE)
	var n := int(0.45 * RATE)
	var ph := 0.0
	for s in n:
		var tt := float(s) / RATE
		var f := base + 110.0 * exp(-tt * 30.0)
		ph += TAU * f / RATE
		_add(buf, start + s, sin(ph) * exp(-tt * 7.0) * amp, total)


static func _tom(buf: PackedFloat32Array, t: float, amp: float, base: float, total: int, rng: RandomNumberGenerator) -> void:
	var start := int(t * RATE)
	var n := int(0.3 * RATE)
	var ph := 0.0
	var lp := 0.0
	for s in n:
		var tt := float(s) / RATE
		ph += TAU * (base * (1.0 + 0.4 * exp(-tt * 25.0))) / RATE
		lp = lp * 0.7 + rng.randf_range(-1.0, 1.0) * 0.3
		_add(buf, start + s, (sin(ph) * 0.85 + lp * 0.3 * exp(-tt * 40.0)) * exp(-tt * 11.0) * amp, total)


static func _hat(buf: PackedFloat32Array, t: float, amp: float, total: int, rng: RandomNumberGenerator) -> void:
	var start := int(t * RATE)
	var n := int(0.05 * RATE)
	var prev := 0.0
	for s in n:
		var x := rng.randf_range(-1.0, 1.0)
		var hp := x - prev
		prev = x
		_add(buf, start + s, hp * exp(-float(s) / RATE * 70.0) * amp, total)

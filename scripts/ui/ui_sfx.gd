class_name UiSfx
extends RefCounted
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## Small, quiet interface sounds so menus answer the hand: a tick when the
## pointer finds a button, a click when it is pressed, a page turn between
## tabs, a soft breath when a menu opens or shuts, a clink when gear goes on.
##
## Synthesised on a worker at boot (Essentials calls warm()), never on the
## main thread at play time. Real files win: drop
## res://audio/ui/<name>.ogg (or .wav) to replace one.
##
## Every BaseButton in the game is wired automatically (Essentials hands each
## new one to wire()); call play("name") for anything else. A button can opt
## out with  button.set_meta("ui_sfx", false)  (or "ui_sfx_click" for the
## press only, when the press already makes its own sound).

const RATE := 22050
const NAMES := ["hover", "click", "tab", "open", "close", "equip", "deny", "coin"]
## Base loudness per sound (dB, on the SFX bus).
const VOLUME := {"hover": -24.0, "click": -15.0, "tab": -17.0, "open": -16.0,
		"close": -18.0, "equip": -13.0, "deny": -15.0, "coin": -14.0}
const POOL := 6
## Hover ticks closer together than this are dropped (sweeping across a row).
const HOVER_GAP_MS := 45

static var _cache := {}
static var _mutex := Mutex.new()
static var _warm_task := -1
static var _last_hover := 0


static func warm() -> void:
	if _warm_task != -1:
		return
	_warm_task = PaceJobs.add_task(func() -> void:
		for n: String in NAMES:
			_stream(n), false, "UiSfx warm")


static func finish_warm() -> void:
	if _warm_task >= 0:
		PaceJobs.task_wait(_warm_task)
		_warm_task = -2


static func clear() -> void:
	_mutex.lock()
	_cache.clear()
	_mutex.unlock()


## Hover tick + press click on a button. Safe to call more than once.
static func wire(b: BaseButton) -> void:
	if b.has_meta("_ui_sfx_wired"):
		return
	b.set_meta("_ui_sfx_wired", true)
	b.mouse_entered.connect(func():
		if not b.disabled and b.get_meta("ui_sfx", true):
			play("hover"))
	b.focus_entered.connect(func():
		# Keyboard / pad focus moves sound like hovering; mouse clicks that
		# also take focus are already covered by the press.
		if not b.disabled and b.get_meta("ui_sfx", true) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			play("hover"))
	b.button_down.connect(func():
		if b.get_meta("ui_sfx", true) and b.get_meta("ui_sfx_click", true):
			play("deny" if b.disabled else "click"))


static func play(name: String, pitch := 1.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	if name == "hover":
		var now := Time.get_ticks_msec()
		if now - _last_hover < HOVER_GAP_MS:
			return
		_last_hover = now
	_mutex.lock()
	var stream: AudioStream = _cache.get(name)
	_mutex.unlock()
	if stream == null:
		if _warm_task >= 0 and not PaceJobs.task_done(_warm_task):
			return   # still warming: skip rather than stall the frame
		stream = _stream(name)
		if stream == null:
			return
	var p := _player(tree.root)
	p.stream = stream
	p.volume_db = VOLUME.get(name, -16.0)
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.play()


## A fixed pool under root; the oldest sound is cut when all are busy.
static func _player(root: Window) -> AudioStreamPlayer:
	var pool := root.get_node_or_null("UiSfx")
	if pool == null:
		pool = Node.new()
		pool.name = "UiSfx"
		pool.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(pool)
		var bus := &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		for i in POOL:
			var p := AudioStreamPlayer.new()
			p.bus = bus
			pool.add_child(p)
	for p: AudioStreamPlayer in pool.get_children():
		if not p.playing:
			pool.move_child(p, -1)
			return p
	var oldest: AudioStreamPlayer = pool.get_child(0)
	pool.move_child(oldest, -1)
	return oldest


static func _stream(name: String) -> AudioStream:
	_mutex.lock()
	var hit: AudioStream = _cache.get(name)
	_mutex.unlock()
	if hit:
		return hit
	for ext in ["ogg", "wav"]:
		var path := "res://audio/ui/%s.%s" % [name, ext]
		if ResourceLoader.exists(path):
			var f: AudioStream = load(path)
			_mutex.lock()
			_cache[name] = f
			_mutex.unlock()
			return f
	var s: PackedFloat32Array
	match name:
		"hover": s = _tick(2600.0, 0.035, 0.35)
		"click": s = _mix(_tick(1500.0, 0.06, 0.8), _knock(180.0, 0.07, 0.5))
		"tab": s = _swish(0.13, 3200.0, 0.55, false)
		"open": s = _mix(_swish(0.28, 1400.0, 0.5, false), _glint([880.0, 1318.5], 0.5, 0.05, 0.18))
		"close": s = _swish(0.22, 1100.0, 0.45, true)
		"equip": s = _mix(_glint([1760.0, 2637.0], 0.35, 0.015, 0.3), _knock(140.0, 0.09, 0.6))
		"deny": s = _knock(95.0, 0.14, 0.7)
		"coin": s = _mix(_glint([2093.0, 3136.0, 2637.0], 0.45, 0.04, 0.22), _tick(4200.0, 0.03, 0.3))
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
		w = _cache[name]
	else:
		_cache[name] = w
	_mutex.unlock()
	return w


static func _buf(length: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * RATE))
	return out


static func _mix(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	var out := a if a.size() >= b.size() else b
	var other := b if a.size() >= b.size() else a
	for i in other.size():
		out[i] += other[i]
	return out


## A short bright tick: a decaying sine with a tiny noise edge.
static func _tick(f: float, length: float, gain: float) -> PackedFloat32Array:
	var out := _buf(length)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f)
	for i in out.size():
		var t := float(i) / RATE
		var env := minf(t * 900.0, 1.0) * exp(-t * 90.0)
		out[i] = (sin(TAU * f * t) * 0.8 + rng.randf_range(-1, 1) * 0.2) * env * gain
	return out


## A soft low knock (wood / leather), pitch falling.
static func _knock(f: float, length: float, gain: float) -> PackedFloat32Array:
	var out := _buf(length)
	var ph := 0.0
	for i in out.size():
		var t := float(i) / RATE
		ph += TAU * f * (1.0 + 1.5 * exp(-t * 60.0)) / RATE
		out[i] = sin(ph) * minf(t * 600.0, 1.0) * exp(-t * 38.0) * gain
	return out


## Filtered noise that sweeps (a page turning, cloth moving). reverse closes.
static func _swish(length: float, cutoff: float, gain: float, reverse: bool) -> PackedFloat32Array:
	var out := _buf(length)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cutoff * length)
	var y := 0.0
	var y2 := 0.0
	var n := out.size()
	for i in n:
		var u := float(i) / n
		var k := 1.0 - u if reverse else u
		var a := clampf(TAU * cutoff * (0.35 + 0.9 * k) / RATE, 0.0, 1.0)
		y += a * (rng.randf_range(-1.0, 1.0) - y)
		y2 += a * (y - y2)
		var env := sin(PI * pow(u, 0.6 if not reverse else 1.4))
		out[i] = (y - y2 * 0.6) * env * gain * 2.2
	return out


## Bell-ish glints, rolled.
static func _glint(freqs: Array, length: float, gap: float, gain: float) -> PackedFloat32Array:
	var out := _buf(length)
	for k in freqs.size():
		var start := int(k * gap * RATE)
		var f: float = freqs[k]
		for i in range(start, out.size()):
			var t := float(i - start) / RATE
			var env := minf(t * 400.0, 1.0) * exp(-t * 9.0)
			out[i] += (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.01 * t)) * env * gain
	return out

class_name MoonwellWake
extends Node
## Death sends you to the Moonwell. Its waters bring the fallen back: you lie
## on your back in the glowing pool, then gasp, sit bolt upright coughing up
## water, and climb to your feet. The body's motion is PoseDriver's "wake"
## sequence; this node places the player, holds the controls while it plays,
## fades the screen and makes the gasp, splash and coughs.
##
##   MoonwellWake.start(player, town, from_black)
##
## from_black: the screen is already covered (loading curtain); otherwise it
## fades to black first (died in the outpost itself).

## The Moonwell's pool in TownBuilder space (town_builder.gd, "the Moonwell").
const WELL := Vector3(68, 0, -178)
## Where you lie: a little off centre, head toward the stones, feet toward town.
const LIE_AT := Vector3(-0.6, 0.35, -0.9)

var player: CharacterBody3D
var _driver: PoseDriver
var _fade: ColorRect
var _layer: CanvasLayer
var _sfx: AudioStreamPlayer
var _held: Array[Node] = []

static var _coughs: Array[AudioStreamWAV] = []
static var _gasp: AudioStreamWAV
static var _voice_sex := ""


## Where a dead player wakes, in world space.
static func well_point(town: Node3D) -> Vector3:
	return town.to_global(WELL + LIE_AT) if town else WELL + LIE_AT


static func start(who: CharacterBody3D, town: Node3D, from_black: bool) -> MoonwellWake:
	var w := MoonwellWake.new()
	w.name = "MoonwellWake"
	w.player = who
	who.add_child(w)
	w._run(well_point(town), from_black)
	return w


func _run(at: Vector3, from_black: bool) -> void:
	_build_fade(1.0 if from_black else 0.0)
	_hold_controls(true)
	if not from_black:
		var tw := create_tween()
		tw.tween_property(_fade, "color:a", 1.0, 0.9)
		await tw.finished
	var hud := player.get_node_or_null("PlayerCombatInput")
	if hud and hud.get("hud"):
		hud.hud.death_clear()
	# Back in the body, in the water.
	var h := Combat.health_of(player)
	if h and h.is_dead():
		h.revive(1.0)
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0                      # look's forward (-Z) = feet toward town...
	player.rotation.y = PI                       # ... feet south, toward the town
	var pc := player.get_node_or_null("PlayerController")
	if pc:
		pc.set("_yaw", PI)                       # the camera behind the head, looking down the body
	var look = player.get("look")
	_driver = look.get_node_or_null("PoseDriver") if look else null
	await get_tree().physics_frame
	await get_tree().physics_frame
	if _driver:
		_driver.begin_wake()
		_driver.wake_cue.connect(_on_cue)
	# Under a loading screen: lie still until it has lifted.
	var loading := get_node_or_null("/root/Loading")
	while loading and loading.get("busy"):
		await get_tree().process_frame
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 1.6).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(2.4).timeout
	if _driver and is_instance_valid(_driver):
		_driver.release_wake()
	else:
		_finish()


func _on_cue(what: String) -> void:
	match what:
		"gasp":
			_play(_gasp_sound(), -4.0)
			_splash()
		"cough":
			_play(_cough_sound(), -6.0)
		"done":
			_finish()


func _splash() -> void:
	var ww: Node = preload("res://scripts/water/water_world.gd").current
	if ww and is_instance_valid(ww) and ww.has_method("surge"):
		ww.surge(player.global_position, 0.7)


func _finish() -> void:
	_hold_controls(false)
	if _layer:
		_layer.queue_free()
	queue_free()


func _exit_tree() -> void:
	_hold_controls(false)


## No walking, swinging or jumping until you are on your feet again. The
## camera still follows the mouse.
func _hold_controls(on: bool) -> void:
	if on:
		for n in ["PlayerController", "PlayerCombatInput"]:
			var c := player.get_node_or_null(n)
			if c and c.is_physics_processing():
				c.set_physics_process(false)
				_held.append(c)
		player.set("move_intent", Vector3.ZERO)
		player.set("wants_jump", false)
		player.set("wants_sprint", false)
	else:
		for c in _held:
			if is_instance_valid(c):
				c.set_physics_process(true)
		_held.clear()


func _build_fade(alpha: float) -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 50
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.01, 0.03, 0.04, alpha)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)


func _play(s: AudioStream, db: float) -> void:
	if s == null:
		return
	if _sfx == null:
		_sfx = AudioStreamPlayer.new()
		_sfx.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
		add_child(_sfx)
	_sfx.stream = s
	_sfx.volume_db = db
	_sfx.pitch_scale = randf_range(0.95, 1.05)
	_sfx.play()


# --- the voice: synthesised, so it suits any body --------------------------------

const RATE := 22050


func _female() -> bool:
	var look = player.get("look")
	return look != null and str(look.get("sex")) == "female"


func _cough_sound() -> AudioStreamWAV:
	_voice_ready()
	return _coughs.pick_random()


func _gasp_sound() -> AudioStreamWAV:
	_voice_ready()
	return _gasp


func _voice_ready() -> void:
	var sex := "female" if _female() else "male"
	if sex == _voice_sex and not _coughs.is_empty():
		return
	_voice_sex = sex
	var f0 := 215.0 if sex == "female" else 118.0
	_coughs.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4021
	for i in 4:
		_coughs.append(_make_cough(rng, f0 * rng.randf_range(0.92, 1.08), rng.randf_range(0.24, 0.34)))
	_gasp = _make_gasp(rng, f0)


## One cough: a hard glottal burst, a wet rasp of breath and a short grunt of voice.
static func _make_cough(rng: RandomNumberGenerator, f0: float, dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var bp := _Bandpass.new(1050.0, 1.1)
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := minf(t / 0.006, 1.0) * exp(-t * 13.0)
		var noise := bp.step(rng.randf_range(-1.0, 1.0)) * 2.2
		# rattle: the breath catching on water in the throat
		noise *= 1.0 + 0.5 * sin(TAU * 31.0 * t) * exp(-t * 6.0)
		var f := f0 * (1.0 - 0.25 * t / dur)
		ph = fmod(ph + f / RATE, 1.0)
		var buzz := (ph * 2.0 - 1.0)
		lp += (buzz - lp) * 0.18
		var voice := lp * minf(t / 0.015, 1.0) * exp(-t * 22.0) * 0.55
		out[i] = tanh((noise + voice) * env * 1.4) * 0.8
	return _wav(out)


## The first breath: a sharp, rising intake that catches.
static func _make_gasp(rng: RandomNumberGenerator, f0: float) -> AudioStreamWAV:
	var dur := 0.62
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var bp := _Bandpass.new(1400.0, 1.6)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / dur
		bp.tune(1300.0 + 1500.0 * k, 1.6)
		var env := smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.78, 1.0, k))
		var noise := bp.step(rng.randf_range(-1.0, 1.0)) * 2.6
		ph = fmod(ph + f0 * (1.4 + 0.6 * k) / RATE, 1.0)
		lp += ((ph * 2.0 - 1.0) - lp) * 0.12
		var voice := lp * 0.22 * smoothstep(0.2, 0.6, k) * (1.0 - smoothstep(0.85, 1.0, k))
		out[i] = tanh((noise * (0.6 + 0.4 * k) + voice) * env * 1.3) * 0.75
	return _wav(out)


static func _wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w


class _Bandpass:
	var a0 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0

	func _init(f: float, q: float) -> void:
		tune(f, q)

	func tune(f: float, q: float) -> void:
		var w := TAU * f / 22050.0
		var alpha := sin(w) / (2.0 * q)
		var n := 1.0 + alpha
		a0 = alpha / n
		a1 = 0.0
		a2 = -alpha / n
		b1 = -2.0 * cos(w) / n
		b2 = (1.0 - alpha) / n

	func step(x: float) -> float:
		var y := a0 * x + a1 * x1 + a2 * x2 - b1 * y1 - b2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		return y

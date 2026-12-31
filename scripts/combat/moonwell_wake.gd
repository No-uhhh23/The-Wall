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
static var WELL: Vector3 = TownBuilder.spring()
## Where you lie: a little off centre, head toward the stones, feet toward town.
const LIE_AT := Vector3(-0.6, 0.35, -0.9)

var player: CharacterBody3D
var _driver: PoseDriver
var _fade: ColorRect
var _layer: CanvasLayer
var _sfx: AudioStreamPlayer
var _held: Array[Node] = []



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
	await get_tree().create_timer(2.4, false).timeout
	if _driver and is_instance_valid(_driver):
		_driver.release_wake()
	else:
		_finish()


func _on_cue(what: String) -> void:
	match what:
		"gasp":
			_play(_gasp_sound(), -15.0)
			get_tree().create_timer(0.9, false).timeout.connect(_splash)   # rising onto the elbows
		"cough":
			_play(_cough_sound(), -17.0 + randf_range(-1.5, 1.5))
		"done":
			_finish()


func _splash() -> void:
	if not is_instance_valid(player):
		return
	var ww: Node = preload("res://scripts/water/water_world.gd").current
	if ww and is_instance_valid(ww) and ww.has_method("surge"):
		ww.surge(player.global_position, 0.35)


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
	Blackout.watch(_fade)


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


# --- the voice: real recorded breaths and coughs (audio/foley/moonwell/) ------------

const SOUND_DIR := "res://audio/foley/moonwell/"
const COUGHS := {"male": ["cough_m_1", "cough_m_2", "cough_m_3", "cough_m_4", "cough_m_7"],
	"female": ["cough_f_1", "cough_f_2", "cough_f_3", "cough_f_5"]}
var _last_cough := ""


func _sex() -> String:
	var look = player.get("look")
	return "female" if look != null and str(look.get("sex")) == "female" else "male"


func _cough_sound() -> AudioStream:
	var pool: Array = COUGHS[_sex()].duplicate()
	pool.erase(_last_cough)
	_last_cough = pool.pick_random()
	return load(SOUND_DIR + _last_cough + ".wav")


func _gasp_sound() -> AudioStream:
	return load(SOUND_DIR + ("gasp_f" if _sex() == "female" else "gasp_m") + ".wav")

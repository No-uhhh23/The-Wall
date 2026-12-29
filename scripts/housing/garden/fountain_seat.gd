extends Node
## Sitting by the fountain (FountainCourt adds one of these): walk up to one of the
## three marble benches and press E.
##
## They walk over, turn round and sit; the picture leaves their shoulder and drifts
## slowly round the court (SHOTS), never cutting. Touch the mouse or right stick and
## you look about for yourself; leave it alone and the drifting goes on. Holding the
## jump key lets the hours run, to see the sun go down over the water. Walking, E,
## dodge or Esc stands up again.

const Pose := preload("res://scripts/romance/scene_player.gd")
const VrmFace := preload("res://scripts/characters/vrm_face.gd")

const PROMPT := "Sit by the fountain"
const SEAT_R := 4.24              # hips, metres from the fountain's middle
const FEET_R := 3.42              # where they stand before they sit
const SEAT_UP := 0.46             # the top of the seat, over the paving
const HEAD := 1.12                # of somebody sitting, over the paving
const AWAY := Vector2(0, 100000)  # (see ScenePlayer: moved off the screen, not hidden)
const KEEP := ["ColorFilter", "LoadingScreen"]
const HOURS := 46.0               # how much faster the clock runs while the hours are let go by
const ALONE := 9.0                # seconds without a hand on the mouse before the drifting goes on

## The slow way round, all measured from the fountain's middle and the bench sat on:
## [how far round from the bench, distance, height], [what it looks at: the same three],
## field of view, seconds it stays, how far round it creeps meanwhile.
const SHOTS := [
	[[0.27, 6.0, 1.86], [-0.55, 0.9, 1.02], 52.0, 11.0, -0.05],        # over their shoulder: the whole fountain
	[[0.62, 2.95, 1.42], [0.0, 4.2, 1.02], 42.0, 9.0, -0.14],          # their face, flowers and blossom behind
	[[1.55, 3.15, 0.98], [0.0, 0.0, 0.98], 46.0, 10.0, 0.22],          # low along the water
	[[2.75, 3.35, 1.62], [0.0, 0.0, 1.72], 34.0, 9.0, -0.20],          # up into the cranes
	[[2.05, 4.7, 1.72], [0.12, 2.5, 0.98], 44.0, 11.0, 0.22],          # across the water, back at whoever sits there
	[[5.2, 5.6, 2.5], [0.2, 1.2, 0.75], 54.0, 10.0, 0.12],
]

var is_open := false              # for the menus ("modal_ui")
var seated := false               # down, and the camera under way (tests)

var court: Node3D
var hosts: Node
var player: Adventurer
var cam: Camera3D

var _bench := 0.0                 # the angle of the bench sat on
var _was: Camera3D
var _shot := 0
var _stay := 0.0
var _from := Transform3D()
var _from_fov := 60.0
var _k := 1.0                     # how far the picture has come from _from to where it is going
var _over := 1.0                  # seconds that takes
var _hand := 0.0                  # > 0: they look about themselves, for this long still
var _yaw := 0.0
var _pitch := -0.1
var _layer: CanvasLayer
var _hint: Label
var _clock: Label
var _put_by := {}
var _look_t := 0.0
var _leave := false
var _rng := RandomNumberGenerator.new()


func setup(p_court: Node3D) -> void:
	name = "FountainSeat"
	court = p_court
	court.add_child(self)
	add_to_group("modal_ui")
	set_process(false)
	set_process_input(false)
	_wire.call_deferred()


func _wire() -> void:
	var main: Node = court.home.get_parent()
	for i in 3000:
		hosts = main.get_node_or_null("OutpostHosts")
		if hosts and hosts.get("dialogue"):
			break
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if hosts == null:
		return
	player = main.get_node("Player")
	for a: float in court.BENCHES:
		var here := spot(a, FEET_R)
		hosts.add_interaction(func() -> Vector3: return here, 1.75, func() -> String: return PROMPT, sit.bind(a),
			func() -> bool: return not is_open and not hosts.intro_active and player.mount == null)


## `r` from the fountain's middle at angle a, `up` over the paving, in the world.
func spot(a: float, r: float, up := 0.0) -> Vector3:
	return court.home.to_global(court.at(0.0, 0.0) + Vector3(cos(a) * r, 0.03 + up, sin(a) * r))


# --------------------------------------------------------------- down and up again

## Comes back when they have stood up.
func sit(a: float) -> void:
	if is_open:
		return
	is_open = true
	_leave = false
	_bench = a
	_open_display()
	_hold(true)
	_was = get_viewport().get_camera_3d()
	cam = Camera3D.new()
	cam.name = "FountainCamera"
	cam.near = 0.05
	cam.far = _was.far if _was else 4000.0
	cam.cull_mask = _was.cull_mask if _was else 0xFFFFF
	add_child(cam)
	if _was:
		cam.global_transform = _was.global_transform
		cam.fov = _was.fov
	ArtStyle.add_post(cam)
	cam.make_current()
	_shot = 0
	_go(4.6)
	set_process(true)
	await _walk_to(spot(a, FEET_R))
	_through(true)
	var middle := spot(a, 0.0)
	var low := spot(a, SEAT_R)
	var turn := atan2(-(middle.x - low.x), -(middle.z - low.z))
	var tw := create_tween().set_parallel()
	tw.tween_property(player, "rotation:y", player.rotation.y + angle_difference(player.rotation.y, turn), 0.45).set_trans(Tween.TRANS_SINE)
	await tw.finished
	_pose(0.0, 4.2)
	_tails(true)
	tw = create_tween()
	tw.tween_property(player, "global_position", Vector3(low.x, player.global_position.y, low.z), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	VrmFace.set_mood(player, "soft")
	seated = true
	_look_t = 5.0
	await _settled()
	if not is_inside_tree():
		return
	set_process_input(true)
	_say_keys()
	while not _leave and is_inside_tree():
		await get_tree().process_frame
	if not is_inside_tree():
		return
	await _stand()


## Down, before their hands are their own again (bedside.gd has something to say here).
func _settled() -> void:
	pass


func _stand() -> void:
	seated = false
	set_process_input(false)
	Controls.say(_hint, "")
	_clock.text = ""
	VrmFace.set_mood(player, "")
	var ctl := player.get_node_or_null("PlayerController")
	if ctl:                                    # the picture comes home behind them
		ctl._yaw = player.rotation.y
		ctl._pitch = -0.16
	_hand = 0.0
	_shot = -1
	_go(1.5)
	var up := spot(_bench, FEET_R)
	var d: Node = player.look.get_driver()
	d.clear()
	d.weight = 0.0
	var tw := create_tween()
	tw.tween_property(player, "global_position", Vector3(up.x, player.global_position.y, up.z), 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	_through(false)
	_tails(false)
	while _k < 1.0 and is_inside_tree():
		await get_tree().process_frame
	if not is_inside_tree():
		return
	set_process(false)
	if is_instance_valid(_was):
		_was.make_current()
	cam.queue_free()
	cam = null
	_hold(false)
	_layer.queue_free()
	_layer = null
	is_open = false


func _exit_tree() -> void:
	if is_open:                      # the scene goes while somebody sits
		is_open = false
		_put_by.clear()


## On their own feet to the front of the bench, and straight there if anything is in the way.
func _walk_to(to: Vector3) -> void:
	var t := 0.0
	while is_inside_tree():
		var way := to - player.global_position
		way.y = 0.0
		if way.length() < 0.16 or t > 2.2:
			break
		player.move_intent = way.normalized() * clampf(way.length() * 1.6, 0.25, 0.55)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	player.move_intent = Vector3.ZERO
	player.velocity = Vector3.ZERO
	if t > 2.2:
		player.global_position = Vector3(to.x, player.global_position.y, to.z)


## The game's hands off them, or back on.
func _hold(on: bool) -> void:
	for n: String in ["PlayerController", "PlayerCombatInput"]:
		var c := player.get_node_or_null(n)
		if c:
			c.set_physics_process(not on)
			c.set_process_unhandled_input(not on)
			if n == "PlayerCombatInput":
				c.set_process(not on)
	var fighter := player.get_node_or_null("Combatant")      # it drops any pose it didn't ask for
	if fighter:
		fighter.set_process(not on)
	player.move_intent = Vector3.ZERO
	player.wants_sprint = false
	if on:
		player.set_meta(&"planted", true)
	else:
		player.remove_meta(&"planted")


## Coat tails and cloaks lie on the seat instead of hanging down through it.
func _tails(on: bool) -> void:
	var cloth: Node = player.look.get_node_or_null("ClothDriver")
	if cloth:
		cloth.seat_y = spot(0.0, 0.0, SEAT_UP).y
		cloth.seat_back = 0.13 if on else 0.0


## Hips on the seat, feet on the ground: the marble must not push them off.
func _through(on: bool) -> void:
	var stone := court.get_node("Stone") as PhysicsBody3D
	if on:
		player.add_collision_exception_with(stone)
	else:
		player.remove_collision_exception_with(stone)
	var worn: Node = player.look.get_node_or_null("VrmBody")
	if worn:
		worn.lap(on)


## Sitting, the head turned a little to whatever they look at.
func _pose(turn: float, rate: float, nod := 0.0) -> void:
	var p := Pose.SIT.duplicate()
	p.merge(Pose.shins(player.look.tall), true)
	p["_name"] = "g_sit_fountain%.2f" % turn
	p["head"] = Vector3(nod, turn, 0.0)
	p["spine"] = Vector3(-0.07, turn * 0.25, 0.0)
	var d: Node = player.look.get_driver()
	d.weight = 1.0
	d.set_pose(p, rate)


# --------------------------------------------------------------------- the picture

func _go(seconds: float) -> void:
	_from = cam.global_transform
	_from_fov = cam.fov
	_k = 0.0
	_over = seconds
	_stay = 0.0


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	_k = minf(_k + delta / _over, 1.0)
	_stay += delta
	if _hand > 0.0:
		_hand -= delta
		if _hand <= 0.0:                    # let go of: drift on from here
			_go(6.0)
	elif seated and _k >= 1.0 and _stay > _over + float(SHOTS[_shot][3]):
		_shot = (_shot + 1) % SHOTS.size()
		_go(8.0)
	_aim()
	if not seated:
		return
	_stick(delta)
	_look_t -= delta
	if _look_t <= 0.0:                      # up at the cranes, along the flowers, down at the fish
		_look_t = _rng.randf_range(4.0, 8.0)
		_pose(_rng.randf_range(-0.42, 0.42), 1.6, _rng.randf_range(-0.14, 0.12))
	var hours: bool = court.has_method("_dusk") and Input.is_action_pressed("jump") and not hosts.intro_active
	if hours:
		WorldTime.advance(delta * HOURS)
		court._dusk()                        # (its lamps and the water's glow come up smoothly with it)
	_clock.modulate.a = move_toward(_clock.modulate.a, 1.0 if hours else 0.0, delta * 2.0)
	_clock.text = WorldTime.clock_text()
	if _stay > 1.0 and InputMap.has_action("move_forward") and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.5:
		_leave = true


## Where the picture should be now: [transform, field of view].
func _want() -> Array:
	if _hand > 0.0:
		var head := spot(_bench, SEAT_R - 0.05, HEAD)
		var way := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch)
		var back := head + way * Vector3(0.42, 0.18, 0.0) + way.z * 2.1
		back.y = maxf(back.y, spot(0.0, 0.0, 0.35).y)
		return [Transform3D(way, back), 58.0]
	if _shot < 0:
		return [_was.global_transform, _was.fov] if is_instance_valid(_was) else [cam.global_transform, cam.fov]
	var s: Array = SHOTS[_shot]
	var creep := float(s[4]) * minf(_stay / (_over + float(s[3])), 1.2)
	var eye := spot(_bench + s[0][0] + creep, s[0][1], s[0][2])
	var at := spot(_bench + s[1][0], s[1][1], s[1][2])
	return [Transform3D(Basis.looking_at(at - eye), eye), s[2]]


## Moves go round the fountain, not through it.
func _aim() -> void:
	var want := _want()
	var to: Transform3D = want[0]
	if _k >= 1.0:
		cam.global_transform = to
		cam.fov = want[1]
		return
	var k := _k * _k * _k * (_k * (_k * 6.0 - 15.0) + 10.0)
	var o := spot(0.0, 0.0)
	var a := _from.origin - o
	var b := to.origin - o
	var pa := Vector3(atan2(a.z, a.x), Vector2(a.x, a.z).length(), a.y)
	var pb := Vector3(atan2(b.z, b.x), Vector2(b.x, b.z).length(), b.y)
	var turn := pa.x + angle_difference(pa.x, pb.x) * k
	var out := lerpf(pa.y, pb.y, k)
	var lift := sin(PI * k) * clampf(absf(angle_difference(pa.x, pb.x)) * 0.35, 0.0, 0.5)
	cam.global_position = o + Vector3(cos(turn) * out, lerpf(pa.z, pb.z, k) + lift, sin(turn) * out)
	cam.global_basis = Basis(_from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k))
	cam.fov = lerpf(_from_fov, want[1], k)


# ----------------------------------------------------------------------- their hands

func _input(event: InputEvent) -> void:
	if not seated:
		return
	if event is InputEventMouseMotion:
		if event.relative.length() > (0.5 if _hand > 0.0 else 3.0):
			var sens := 0.0025 * float(GameSettings.get_value("mouse_sensitivity"))
			_turn(Vector2(event.relative.x, event.relative.y) * sens)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("toggle_mouse") or event.is_action_pressed("dodge"):
		if _stay > 0.4:
			_leave = true
	else:
		return
	get_viewport().set_input_as_handled()


func _stick(delta: float) -> void:
	if InputMap.has_action("look_left"):
		var v := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if v.length() > 0.12:
			_turn(v * delta * 2.2)


func _turn(d: Vector2) -> void:
	if _hand <= 0.0:                       # take over from where the picture is
		var way := spot(_bench, 0.0) - spot(_bench, SEAT_R)
		_yaw = atan2(-way.x, -way.z)
		_pitch = -0.12
		_hand = ALONE
		_go(1.6)
	_hand = ALONE
	_yaw = wrapf(_yaw - d.x, -PI, PI)
	_pitch = clampf(_pitch - d.y * (-1.0 if GameSettings.get_value("invert_y") else 1.0), -0.55, 0.42)


# ------------------------------------------------------------------------ on screen

func _open_display() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "FountainSeatLayer"
	_layer.layer = 14
	add_child(_layer)
	_hint = _label(18, -52.0, Control.PRESET_BOTTOM_WIDE)
	_clock = _label(30, -104.0, Control.PRESET_BOTTOM_WIDE)
	_clock.modulate.a = 0.0
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var l := n as CanvasLayer
		if l != _layer and l != hosts.dialogue and l.visible and not KEEP.has(String(l.name)):
			_put_by[l] = l.offset
			l.offset = AWAY
	_layer.tree_exiting.connect(func() -> void:
		for l: Variant in _put_by:
			if is_instance_valid(l):
				l.offset = _put_by[l]
		_put_by.clear())


func _say_keys() -> void:
	Controls.say(_hint, "{look}  look around      Hold {jump}  let the hours pass      {interact}  stand up")
	_hint.modulate = Color(0.95, 0.91, 0.82, 0.0)
	var tw := _hint.create_tween()
	tw.tween_property(_hint, "modulate:a", 0.85, 1.2)
	tw.tween_interval(6.0)
	tw.tween_property(_hint, "modulate:a", 0.0, 2.0)


func _label(size: int, y: float, where: Control.LayoutPreset) -> Label:
	var l := Label.new()
	l.theme = UiTheme.get_theme()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.06))
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(where)
	l.offset_top = y
	l.offset_bottom = y + 40.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(l)
	return l

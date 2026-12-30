extends CanvasLayer
## Working the anvil in the Emberforge with your own hands, when Holt improves a
## weapon: blow the fire until the steel is gold, strike where the ring closes,
## twice over, then into the water. The weapon is already better and paid for
## when this begins, so nothing can be lost here; clean work leaves ore over.
##
##   var ore: int = await station.work(weapon_id, ore_id, ore_used)

const Sfx := preload("res://scripts/alchemy/alchemy_sfx.gd")
const Hud := preload("res://scripts/outpost/stores/anvil_hud.gd")
const Rooms := preload("res://scripts/outpost/stores/emberforge_rooms.gd")
const HEATS := 2
const BLOWS := 4
const HEAT_UP := 0.34           # a second, with the bellows going
const COOL := 0.10
const GOLD := 0.80              # the heat to let go at
const GOLD_HALF := [0.085, 0.065]
const RING := [1.05, 0.82]      # seconds a ring takes to close, first heat and second
const CLEAN := 0.075            # seconds either side of the moment
const FAIR := 0.17
## How the hammer lies in its own part (room.py, anvil): its handle along +X and its head along Y once this is undone.
var _in_hand := (Basis(Vector3.UP, deg_to_rad(62.0)) * Basis(Vector3.RIGHT, PI * 0.5)).inverse()
const MARKS := [0.02, 0.20, 0.10, 0.29]      # where the blows fall, along the blade

signal finished(ore: int)

var rooms: Rooms
var player: Node
var is_open := false            # for the menus ("modal_ui")
var step := ""                  # heat, strike, quench, done
var heats := 0
var blow := 0
var warmth := 0.0               # of the steel, 0..1
var ring := 0.0                 # 0 wide .. 1 closed on the mark; past 1 it is late
var judge := ""                 # "Clean", "Good", "Early", "Late", "Too hot"
var judge_t := 0.0
var scores: Array[float] = []
var weapon := {}
var ore_id := &""
var ore_back := 0
var hold_test := false          # tests hold the bellows with this
var done_t := 0.0
var cam: Camera3D
var _hud: Hud
var _was_cam: Camera3D
var _view_from := Transform3D()
var _view_to := Transform3D()
var _view_t := 1.0
var _ore_used := 0
var _pump := 0.0
var _pumping := false
var _swing := 1.0               # 0 the hammer is down .. 1 back up
var _gap := 0.0                 # a breath between two blows
var _spray: CPUParticles3D
var _flash: CPUParticles3D
var _shown: Node3D
var _hammer_rest := Transform3D()
var _hot_rest := Transform3D()
var _hid: Array[Node] = []
var _controller: Node
var _mouse := Input.MOUSE_MODE_CAPTURED
var _ring_player: AudioStreamPlayer
var _anvils: Array[AudioStream] = []
var _shake := 0.0
var _leaving := false


func _init() -> void:
	layer = 52
	process_priority = 50        # last: some of what it hides turns itself back on every frame
	add_to_group("modal_ui")


func setup(p_rooms: Rooms, p_player: Node) -> void:
	rooms = p_rooms
	player = p_player
	name = "AnvilStation"
	_hud = Hud.new()
	_hud.station = self
	add_child(_hud)
	_ring_player = AudioStreamPlayer.new()
	_ring_player.bus = Sfx._bus()
	_ring_player.max_polyphony = 3
	add_child(_ring_player)
	set_process(false)
	set_process_input(false)


func work(id: StringName, p_ore: StringName, used: int) -> int:
	if is_open:
		return 0
	is_open = true
	_leaving = false
	weapon = ItemCatalog.get_item(id)
	ore_id = p_ore
	_ore_used = used
	ore_back = 0
	scores.clear()
	heats = 0
	judge = ""
	_enter()
	_begin_heat()
	set_process(true)
	set_process_input(true)
	return await finished


## 0..1 over everything done so far.
func total() -> float:
	var s := 0.0
	for v in scores:
		s += v
	return s / maxi(1, scores.size())


# --------------------------------------------------------------- coming and going

func _enter() -> void:
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_hold(true)
	_was_cam = get_viewport().get_camera_3d()
	cam = Camera3D.new()
	cam.near = 0.03
	cam.far = 400.0
	rooms.add_child(cam)
	if _was_cam:
		cam.global_transform = _was_cam.global_transform
		cam.environment = _was_cam.environment
		cam.attributes = _was_cam.attributes
	cam.fov = 50.0
	cam.make_current()
	if is_instance_valid(player) and player.get("look") is Node3D:
		player.look.visible = false      # one's own body would stand in the way of one's hands
	_hammer_rest = rooms.parts.Hammer.transform
	_hot_rest = rooms.parts.Hot.transform
	if _anvils.is_empty():
		for i in 6:
			_anvils.append(load("res://audio/sfx/outpost/anvil_%d.ogg" % i))
	_spray = rooms.sparks(46, 0.6, 0.020, Color(1.0, 0.7, 0.3))
	_spray.one_shot = true
	_spray.explosiveness = 0.95
	_spray.direction = Vector3.UP
	_spray.spread = 75.0
	_spray.initial_velocity_min = 0.8
	_spray.initial_velocity_max = 3.2
	_spray.gravity = Vector3(0, -7.0, 0)
	# drawn out along their flight
	var streak := BoxMesh.new()
	streak.size = Vector3(0.0035, 0.034, 0.0035)
	var glowing := StandardMaterial3D.new()
	glowing.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glowing.vertex_color_use_as_albedo = true
	glowing.albedo_color = Color(2.6, 1.7, 0.8)
	glowing.disable_fog = true
	glowing.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glowing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak.material = glowing
	_spray.mesh = streak
	_spray.particle_flag_align_y = true
	_spray.scale_amount_min = 0.5
	_spray.scale_amount_max = 1.5
	rooms.add_child(_spray)
	_flash = rooms.sparks(1, 0.16, 0.42, Color(1.0, 0.72, 0.36))
	_flash.one_shot = true
	_flash.gravity = Vector3.ZERO
	_flash.initial_velocity_max = 0.0
	rooms.add_child(_flash)
	_hud.visible = true
	_hud.modulate.a = 0.0
	create_tween().tween_property(_hud, "modulate:a", 1.0, 0.4).set_delay(0.3)


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	set_process_input(false)
	step = ""
	rooms.blaze = 0.0
	rooms.close = 0.0
	rooms.heat = 0.0
	create_tween().tween_property(_hud, "modulate:a", 0.0, 0.25)
	if is_instance_valid(_was_cam):
		var from := cam.global_transform
		var tw := create_tween()
		tw.tween_method(func(k: float) -> void:
			if is_instance_valid(_was_cam):
				cam.global_transform = from.interpolate_with(_was_cam.global_transform, k), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
		if is_instance_valid(_was_cam):
			_was_cam.make_current()
	_tidy()
	finished.emit(ore_back)


func _tidy() -> void:
	if is_instance_valid(player) and player.get("look") is Node3D:
		player.look.visible = true
	set_process(false)
	_hud.visible = false
	for n: Node in [cam, _spray, _flash, _shown]:
		if is_instance_valid(n):
			n.queue_free()
	_shown = null
	if is_instance_valid(rooms):
		rooms.parts.Hammer.transform = _hammer_rest
		rooms.parts.Hot.transform = _hot_rest
		rooms.parts.Hot.visible = false
		rooms.parts.Hand.visible = false
		_stir(0.0)
		rooms.bellows(1.0)
	_hold(false)
	Input.mouse_mode = _mouse
	is_open = false


func _exit_tree() -> void:
	if is_open:
		_tidy()


## The player stands still, and the bars, the clock and the compass step aside.
func _hold(on: bool) -> void:
	for n: Node in _hid:
		if is_instance_valid(n):
			n.set("visible", true)
	_hid.clear()
	var scene := get_tree().current_scene
	if on:
		for l: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if l != self and l.visible and l.layer > 0 and l.layer < 100 and l.name != "Captions":
				_hid.append(l)
				l.visible = false
	if not is_instance_valid(_controller):
		_controller = scene.find_child("PlayerController", true, false) if scene else null
	if _controller == null:
		return
	_controller.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	var body := _controller.get_parent()
	if on and "move_intent" in body:
		body.move_intent = Vector3.ZERO
		body.wants_sprint = false


# ------------------------------------------------------------------------ the hands

func _input(ev: InputEvent) -> void:
	if not is_open:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_ESCAPE or ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		_leave()
		return
	var press: bool = (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT) \
		or (ev is InputEventKey and ev.physical_keycode in [KEY_SPACE, KEY_E, KEY_ENTER] and not ev.echo) \
		or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_A)
	if press and ev.is_pressed():
		tap()
	if press or ev is InputEventKey or ev is InputEventMouse or ev is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


func _held() -> bool:
	if hold_test:
		return true
	if not DisplayServer.window_is_focused() and DisplayServer.get_name() != "headless":
		return false
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)


func tap() -> void:
	if step == "strike" and _gap <= 0.0 and ring > 0.25:
		var off := (ring - 1.0) * float(RING[heats])
		if absf(off) <= CLEAN:
			_struck(1.0, "Clean")
		elif absf(off) <= FAIR:
			_struck(0.65, "Good")
		else:
			_struck(0.2, "Early" if off < 0.0 else "Late")
	elif step == "done" and done_t > 0.9:
		_leave()


# ------------------------------------------------------------------------- the work

func _place(part: String, at: Transform3D) -> void:
	(rooms.parts[part] as Node3D).transform = at


func _look(eye: Vector3, to: Vector3) -> void:
	_view_from = cam.transform
	_view_to = Transform3D(Basis.looking_at(to - eye), eye)
	_view_t = 0.0


func _begin_heat() -> void:
	step = "heat"
	rooms.close = 1.0
	warmth = 0.22 if heats == 0 else 0.42
	_pumping = false
	var c: Vector3 = rooms.spots.coals[0]
	(rooms.parts.Hot as Node3D).visible = true
	# its tip in the fire, its tang toward the smith
	_place("Hot", Transform3D(Basis(Vector3.UP, deg_to_rad(14.0)) * Basis(Vector3.BACK, deg_to_rad(-7.0)), c + Vector3(-0.30, 0.075, 0.02)))
	_place("Hammer", _hammer_rest)
	(rooms.parts.Hand as Node3D).visible = false
	_look(c + Vector3(-1.28, 0.70, 0.62), c + Vector3(0.05, 0.02, -0.12))


func _begin_strikes() -> void:
	step = "strike"
	rooms.close = 0.0
	blow = 0
	ring = 0.0
	_gap = 0.75
	var a: Vector3 = rooms.spots.anvil[0]
	_place("Hot", _hot_rest)
	_look(a + Vector3(0.12, 0.62, 0.92), a + Vector3(0.08, -0.075, 0.0))
	_pose_hammer()


## Where blow `i` falls, in the rooms' space.
func mark(i: int) -> Vector3:
	return _hot_rest * Vector3(MARKS[i % MARKS.size()], 0.012, 0.0)


## The hammer over the next mark, or on its way down to it.
func _pose_hammer() -> void:
	# still on the last mark while it falls and rebounds, then over to the next
	var at := mark(maxi(blow - 1, 0)).lerp(mark(mini(blow, BLOWS - 1)), smoothstep(0.35, 1.0, _swing))
	var up := 1.0 - pow(1.0 - clampf(_swing, 0.0, 1.0), 2.0)
	# the handle runs from the smith (+Z) to the head; the head is 0.29 along it, and strikes with its flat end
	var lean := Basis(Vector3.UP, deg_to_rad(68.0)) * Basis(Vector3.BACK, deg_to_rad(lerpf(4.0, 58.0, up)))
	var head := lean * Vector3(0.29, -0.095, 0.0)
	(rooms.parts.Hand as Node3D).visible = true
	var held := Transform3D(lean * _in_hand, at - head + Vector3(0, 0.004 + 0.12 * up, 0.04 * up))
	_place("Hammer", held)
	_place("Hand", held)


func _struck(value: float, word: String) -> void:
	scores.append(value)
	judge = word
	judge_t = 0.0
	_swing = 0.0
	_gap = 0.42
	ring = 0.0
	warmth = maxf(0.45, warmth - 0.07)
	var at := mark(blow)
	_spray.position = at
	_spray.amount = int(30 + 60 * value)
	_spray.restart()
	_flash.position = at + Vector3(0, 0.03, 0)
	_flash.scale_amount_min = 0.5 + 0.5 * value
	_flash.scale_amount_max = 0.5 + 0.5 * value
	_flash.restart()
	_shake = 0.35 + 0.65 * value
	_ring_player.stream = _anvils.pick_random()
	_ring_player.pitch_scale = randf_range(0.97, 1.04) * (1.0 if value > 0.5 else 0.88)
	_ring_player.volume_db = -11.0 + 4.0 * value
	_ring_player.play()
	blow += 1


func _process(delta: float) -> void:
	for n: Node in _hid:
		if is_instance_valid(n):
			n.set("visible", false)
	_view_t = minf(1.0, _view_t + delta / 0.7)
	var k := smoothstep(0.0, 1.0, _view_t)
	if not _leaving:
		_shake = move_toward(_shake, 0.0, delta * 5.0)
		cam.transform = _view_from.interpolate_with(_view_to, k)
		cam.position += Vector3(0, -0.006 * _shake, 0)
	judge_t += delta
	match step:
		"heat":
			_do_heat(delta)
		"strike":
			_do_strike(delta)
		"quench":
			_do_quench(delta)
		"done":
			done_t += delta
			if is_instance_valid(_shown):
				_shown.position.y = (rooms.spots.anvil[0] as Vector3).y + 0.10 + 0.012 * sin(done_t * 1.4)
	rooms.heat = warmth
	_hud.queue_redraw()


func in_gold() -> bool:
	return absf(warmth - GOLD) <= float(GOLD_HALF[mini(heats, 1)])


func _do_heat(delta: float) -> void:
	var held := _held() and _view_t > 0.6
	rooms.blaze = 1.0 if held else 0.0
	_pump = fmod(_pump + delta * (1.35 if held else 0.0), 1.0)
	rooms.bellows(0.5 + 0.5 * cos(_pump * TAU))
	if held:
		if not _pumping or _pump < delta * 1.35:
			Sfx.play(self, "bellows", randf_range(0.80, 0.9), -9.0)
		_pumping = true
		warmth += HEAT_UP * delta
		if warmth >= 1.0:
			_heated(0.3, "Too hot")
	elif _pumping:
		_pumping = false
		if warmth > GOLD + float(GOLD_HALF[mini(heats, 1)]):
			_heated(0.45, "Too hot")
		elif in_gold():
			_heated(1.0 if absf(warmth - GOLD) < 0.045 else 0.8, "Gold")
	else:
		warmth = maxf(0.2, warmth - COOL * delta)


func _heated(value: float, word: String) -> void:
	scores.append(value)
	judge = word
	judge_t = 0.0
	rooms.blaze = 0.0
	rooms.bellows(1.0)
	_begin_strikes()


func _do_strike(delta: float) -> void:
	_swing = minf(1.0, _swing + delta / 0.38)
	_pose_hammer()
	if _gap > 0.0:
		_gap -= delta
		if _gap <= 0.0 and blow >= BLOWS:
			heats += 1
			if heats < HEATS:
				_begin_heat()
			else:
				_begin_quench()
		return
	ring += delta / float(RING[heats])
	if (ring - 1.0) * float(RING[heats]) > FAIR + 0.10:
		_struck(0.0, "Late")


func _begin_quench() -> void:
	step = "quench"
	(rooms.parts.Hand as Node3D).visible = false
	done_t = 0.0
	_place("Hammer", _hammer_rest)
	var s: Vector3 = rooms.spots.steam[0]
	_look(s + Vector3(-0.42, 0.95, 0.98), s + Vector3(0.0, 0.05, 0.0))


func _do_quench(delta: float) -> void:
	var before := done_t
	done_t += delta
	var s: Vector3 = rooms.spots.steam[0]
	var down := smoothstep(0.45, 0.8, done_t)
	_place("Hot", Transform3D(Basis(Vector3.BACK, deg_to_rad(lerpf(-24.0, -13.0, down))), s + Vector3(-0.10, lerpf(0.46, -0.035, down), 0.0)))
	if before < 0.7 and done_t >= 0.7:
		Sfx.play(self, "pour", 1.7, -5.0)
		Sfx.play(self, "boil", 1.8, -9.0)
		_cloud(s)
	if done_t > 0.7:
		warmth = maxf(0.0, warmth - delta * 0.45)
	_stir(smoothstep(0.65, 0.85, done_t) * (1.0 - smoothstep(1.4, 2.6, done_t)))
	if done_t > 2.3:
		_done()


## How hard the water boils round the blade, and the blade's red in it.
func _stir(boil: float) -> void:
	rooms.water.set_shader_parameter("boil", boil)
	rooms.water.set_shader_parameter("hot", Rooms.iron(warmth) * boil)


## Steam off the water: sheets of wisps that swell up and thin out.
func _cloud(at: Vector3) -> void:
	for i in 8:
		var wide := i % 2 == 0      # a broad cloud over all the water, and thin jets where the steel goes in
		var m: ShaderMaterial = rooms.steam(at + Vector3(-0.20 + 0.055 * i, -0.02, 0.10 - 0.07 * (i % 3)),
			Vector2(0.62 + 0.05 * i, 0.70 + 0.08 * i) if wide else Vector2(0.20, 0.45 + 0.07 * i), Color(0.80, 0.77, 0.74), 0.0)
		m.set_shader_parameter("fine", 1.9 if wide else 1.0)
		m.set_shader_parameter("below", Vector3(1.3, 0.46, 0.10))
		var sheet: Node = rooms.get_child(-1)
		var tw := create_tween()
		tw.tween_interval(0.05 * i)
		tw.tween_method(func(v: float) -> void: m.set_shader_parameter("thick", v), 0.0, 1.6, 0.2)
		tw.tween_method(func(v: float) -> void: m.set_shader_parameter("thick", v), 1.6, 0.0, 2.4)
		tw.tween_callback(func() -> void:
			rooms.forget(sheet)
			sheet.queue_free())


## How much of the ore clean work leaves over.
static func ore_left(score: float, used: int) -> int:
	return ceili(used * 0.5) if score >= 0.85 else (ceili(used * 0.25) if score >= 0.6 else 0)


func _done() -> void:
	step = "done"
	done_t = 0.0
	ore_back = ore_left(total(), _ore_used)
	if ore_back > 0:
		PlayerData.add_item(ore_id, ore_back)
		PlayerData.notifier.changed.emit("items")
		PlayerData.save()
	(rooms.parts.Hot as Node3D).visible = false
	var a: Vector3 = rooms.spots.anvil[0]
	_shown = Node3D.new()
	var model := ItemVisuals.build(String(weapon.id))
	if model:
		var box: AABB = model.get_meta("aabb")
		var long := box.get_longest_axis_size()
		model.position = -box.get_center()
		_shown.add_child(model)
		_shown.scale = Vector3.ONE * minf(1.0, 0.95 / maxf(long, 0.1))
		# lying along the anvil, its flat to the light
		_shown.basis = Basis(Vector3.UP, deg_to_rad(8.0)) * Basis(Vector3.RIGHT, deg_to_rad(-62.0)) * Basis(Vector3.BACK, -PI * 0.5) * Basis.from_scale(_shown.scale)
	_shown.position = a + Vector3(0.02, 0.10, 0.0)
	rooms.add_child(_shown)
	_look(a + Vector3(0.06, 0.62, 0.98), a + Vector3(0.02, 0.09, 0.0))
	Sfx.play(self, "chime", 1.0, -8.0)

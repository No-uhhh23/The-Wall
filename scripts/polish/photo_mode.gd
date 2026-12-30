extends CanvasLayer
## Photo mode (P): the world stops and the camera comes loose.
## Pictures go to user://photos/.

const REACH := 40.0
const HELP := "Move  WASD   ·   Up / down  E / Q   ·   Faster  Shift   ·   Zoom  Wheel   ·   Tilt  Z / X   ·   Blur  B   ·   Hide me  H   ·   Grid  G   ·   Hide this  Tab   ·   Take picture  Space   ·   Leave  P"

var player: Node3D
var active := false
var _opening := false
var cam: Camera3D
var last_file := ""
var _was: Camera3D
var _yaw := 0.0
var _pitch := 0.0
var _roll := 0.0
var _hidden: Array = []
var _help: Label
var _said: Label
var _grid: Control
var _blur := 0.0
var _saving := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 110
	visible = false
	_grid = Control.new()
	_grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.visible = false
	_grid.draw.connect(func() -> void:
		var s := _grid.size
		for k: float in [1.0 / 3.0, 2.0 / 3.0]:
			_grid.draw_line(Vector2(s.x * k, 0), Vector2(s.x * k, s.y), Color(1, 1, 1, 0.35))
			_grid.draw_line(Vector2(0, s.y * k), Vector2(s.x, s.y * k), Color(1, 1, 1, 0.35)))
	add_child(_grid)
	_help = _line(-64.0)
	_help.text = HELP
	_said = _line(-100.0)


func _line(y: float) -> Label:
	var l := UiTheme.label("", "", true)
	l.theme = UiTheme.get_theme()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_left = 40.0
	l.offset_right = -40.0
	l.offset_top = y
	l.offset_bottom = y + 30.0
	l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	add_child(l)
	return l


func can_open() -> bool:
	return not _opening and player != null and is_instance_valid(player) and not Combat.is_dead(player) \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not get_tree().paused


func open() -> void:
	_was = get_viewport().get_camera_3d()
	if _was == null:
		return
	_opening = true
	CharacterLook.all_awake = true      # people behind you rest; the camera may go there
	await get_tree().physics_frame
	for i in 2:
		if is_inside_tree():
			await get_tree().process_frame
	_opening = false
	if not is_inside_tree() or not is_instance_valid(_was) or get_tree().paused:
		CharacterLook.all_awake = false
		return
	active = true
	WorldHold.hold(self, true)
	cam = Camera3D.new()
	cam.process_mode = Node.PROCESS_MODE_ALWAYS
	cam.fov = _was.fov
	cam.near = _was.near
	cam.far = _was.far
	cam.attributes = CameraAttributesPractical.new()
	get_tree().current_scene.add_child(cam)
	cam.global_transform = _was.global_transform
	var e := cam.global_basis.get_euler()
	_yaw = e.y
	_pitch = e.x
	_roll = 0.0
	_blur = 0.0
	cam.make_current()
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n != self and (n as CanvasLayer).visible and n.name != "ColorFilter":
			(n as CanvasLayer).visible = false
			_hidden.append(n)
	for n in get_tree().current_scene.find_children("*", "Label3D", true, false):
		if (n as Label3D).visible:
			(n as Label3D).visible = false
			_hidden.append(n)
	visible = true
	_help.visible = true
	_said.text = ""


func close() -> void:
	if not active:
		return
	active = false
	visible = false
	for n in _hidden:
		if is_instance_valid(n):
			n.set("visible", true)
	_hidden.clear()
	if is_instance_valid(player):
		player.visible = true      # H hid you for the picture only
	if is_instance_valid(_was):
		_was.make_current()
	CharacterLook.all_awake = false
	if is_instance_valid(cam):
		cam.queue_free()
	WorldHold.hold(self, false)


func _exit_tree() -> void:
	CharacterLook.all_awake = false
	if active:
		WorldHold.hold(self, false)


func _input(event: InputEvent) -> void:
	if not active:
		if event.is_action_pressed("photo_mode") and not event.is_echo() and can_open():
			open()
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion:
		var s := 0.0022 * float(GameSettings.get_value("mouse_sensitivity")) * cam.fov / 70.0
		_yaw -= event.relative.x * s
		_pitch = clampf(_pitch - event.relative.y * s, -1.5, 1.5)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam.fov = maxf(cam.fov - 3.0, 12.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam.fov = minf(cam.fov + 3.0, 100.0)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			take()
	elif event.is_action_pressed("photo_mode") and not event.is_echo():
		close()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: close()
			KEY_SPACE: take()
			KEY_TAB: _help.visible = not _help.visible
			KEY_G: _grid.visible = not _grid.visible
			KEY_H: player.visible = not player.visible
			KEY_B: _set_blur(0.0 if _blur > 0.16 else _blur + 0.07)


## Blur behind whatever the middle of the picture rests on.
func _set_blur(v: float) -> void:
	_blur = v
	var at: CameraAttributesPractical = cam.attributes
	at.dof_blur_far_enabled = v > 0.0
	at.dof_blur_amount = v
	var d := cam.global_position.distance_to(player.global_position + Vector3(0, 1.2, 0))
	var f := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(f, f - cam.global_basis.z * 120.0)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		d = f.distance_to(hit.position)
	at.dof_blur_far_distance = d + 1.0
	at.dof_blur_far_transition = maxf(d * 1.2, 4.0)


func _process(_delta: float) -> void:
	if not active or not is_instance_valid(cam) or not is_instance_valid(player):
		return
	var dt := minf(_delta, 0.05)
	var m := Vector3(Input.get_axis("move_left", "move_right"), 0.0, Input.get_axis("move_forward", "move_back"))
	m.y = float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	_roll = clampf(_roll + (float(Input.is_physical_key_pressed(KEY_Z)) - float(Input.is_physical_key_pressed(KEY_X))) * dt * 0.6, -0.8, 0.8)
	cam.global_basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0)) * Basis(Vector3.BACK, _roll)
	var step := cam.global_basis * m * dt * (11.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 3.5)
	var to := cam.global_position + step
	var home := player.global_position + Vector3(0, 1.2, 0)
	if to.distance_to(home) > REACH:
		to = home + (to - home).normalized() * REACH
	if step.length() > 0.0001:   # not through walls or the ground
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, to + step.normalized() * 0.25)
		if not cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return
	cam.global_position = to


func take() -> void:
	if _saving:
		return
	_saving = true
	visible = false
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("user://photos")
	last_file = "user://photos/the_wall_%s.png" % Time.get_datetime_string_from_system().replace(":", "-")
	var ok := img != null and img.save_png(last_file) == OK
	if active:
		visible = true
		_said.text = "Saved to " + ProjectSettings.globalize_path(last_file) if ok else "That picture could not be saved."
	_saving = false

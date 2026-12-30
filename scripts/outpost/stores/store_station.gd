extends CanvasLayer
## Something to do with one's own hands in one of the big stores: the camera goes
## to the work, the body and the interface step aside, Esc gives everything back.
## AnvilStation and GuardStation are made on this.
##
## A new one: extend it, call _enter(field of view) to begin, set `step`, do the
## work in _work(delta), answer presses in _press(event), undo everything of its
## own in _put_down(), and emit its own signal in _left().

const Sfx := preload("res://scripts/alchemy/alchemy_sfx.gd")

var rooms: Node3D
var player: Node
var is_open := false            # for the menus ("modal_ui")
var step := ""
var judge := ""                 # the last word on how it went
var judge_t := 0.0
var scores: Array[float] = []
var done_t := 0.0
var cam: Camera3D
var _hud: Control
var _was_cam: Camera3D
var _view_from := Transform3D()
var _view_to := Transform3D()
var _view_t := 1.0
var _hid: Array[Node] = []
var _controller: Node
var _mouse := Input.MOUSE_MODE_CAPTURED
var _leaving := false
var _shake := 0.0


func _init() -> void:
	layer = 52
	process_priority = 50        # last: some of what it hides turns itself back on every frame
	add_to_group("modal_ui")


func setup(p_rooms: Node3D, p_player: Node) -> void:
	rooms = p_rooms
	player = p_player
	_hud.station = self
	add_child(_hud)
	set_process(false)
	set_process_input(false)


## 0..1 over everything done so far.
func total() -> float:
	var s := 0.0
	for v in scores:
		s += v
	return s / maxi(1, scores.size())


# ------------------------------------------------------------ what each one fills in

func _work(_delta: float) -> void:
	pass


## True when the event was one of its own keys.
func _press(_ev: InputEvent) -> bool:
	return false


func _put_down() -> void:
	pass


func _left() -> void:
	pass


# --------------------------------------------------------------- coming and going

func _enter(fov: float) -> void:
	is_open = true
	_leaving = false
	scores.clear()
	judge = ""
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
	cam.fov = fov
	cam.make_current()
	if is_instance_valid(player) and player.get("look") is Node3D:
		player.look.visible = false      # one's own body would stand in the way of one's hands
	_hud.visible = true
	_hud.modulate.a = 0.0
	create_tween().tween_property(_hud, "modulate:a", 1.0, 0.4).set_delay(0.3)
	set_process(true)
	set_process_input(true)


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	set_process_input(false)
	step = ""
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
	_left()


func _tidy() -> void:
	if is_instance_valid(player) and player.get("look") is Node3D:
		player.look.visible = true
	set_process(false)
	_hud.visible = false
	if is_instance_valid(cam):
		cam.queue_free()
	if is_instance_valid(rooms):
		_put_down()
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


func _input(ev: InputEvent) -> void:
	if not is_open:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_ESCAPE or ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		_leave()
		return
	if _press(ev) or ev is InputEventKey or ev is InputEventMouse or ev is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------------ the view

func _place(part: String, at: Transform3D) -> void:
	(rooms.parts[part] as Node3D).transform = at


func _look(eye: Vector3, to: Vector3) -> void:
	_view_from = cam.transform
	_view_to = Transform3D(Basis.looking_at(to - eye), eye)
	_view_t = 0.0


## Where the shaking puts the camera, a little off its place.
func _jolt() -> Vector3:
	return Vector3(0, -0.006 * _shake, 0)


func _process(delta: float) -> void:
	for n: Node in _hid:
		if is_instance_valid(n):
			n.set("visible", false)
	_view_t = minf(1.0, _view_t + delta / 0.7)
	if not _leaving:
		_shake = move_toward(_shake, 0.0, delta * 5.0)
		cam.transform = _view_from.interpolate_with(_view_to, smoothstep(0.0, 1.0, _view_t))
		cam.position += _jolt()
	judge_t += delta
	_work(delta)
	_hud.queue_redraw()

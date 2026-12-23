class_name Spyglass
extends Node3D
## A brass spyglass on a jointed stand that people can look through.
##
## Places are Marker3Ds in group "spyglass_spots" (TownDetails.spyglass_spot, put down by the
## town builder, so they live in the town cache); +Z is where it looks. Once the
## people are in, register() stands a spyglass on each and gives it the E prompt.
##
## Looking: mouse or right stick turns it, the wheel or W/S (left stick) draws it
## out or in, E, Esc or the dodge button steps away. The camera sits just past
## the front glass; a round lens is drawn over it. Over the cliff the vista puts
## out its trees and far sights while someone looks (CliffVista.set_lens).

## false = the spyglasses stand there, but nobody is offered a look.
static var usable := true

const GROUP := "spyglass_spots"
const PIVOT := 1.46                  # height of the joint
const ZOOM := Vector2(2.5, 12.0)     # times the bare eye (70 degrees)
const START_ZOOM := 4.0
const LENS := preload("res://art/shaders/spyglass_lens.gdshader")

## What each kind of place allows: degrees to each side, down, up, and how far
## past the joint the eye sits (over the parapet at the Lookout).
const VIEWS := {
	"lookout": {"side": 72.0, "down": -38.0, "up": 14.0, "ahead": 5.0, "still": true, "start": Vector2(8.0, -13.0)},
	"town": {"side": 180.0, "down": -12.0, "up": 55.0, "ahead": 0.95, "start": Vector2(0.0, 8.0)},
}

var is_open := false                 # for the menus ("modal_ui")

var _view: Dictionary
var _hosts: Node
var _barrel: Node3D
var _yoke: Node3D
var _cam: Camera3D
var _layer: CanvasLayer
var _lens: ColorRect
var _shade: ColorRect
var _caption: Label
var _hint: Label
var _yaw := 0.0                      # degrees, + = right
var _pitch := 0.0
var _zoom := START_ZOOM
var _zoom_want := START_ZOOM
var _lead := Vector2.ZERO           # degrees still to turn: brass has some weight
var _clicked := 0                    # the last ring the tubes slid past
var _back_to: Camera3D
var _held: Array = []                # [node, process_mode]
var _hidden: Array = []              # canvas layers
var _vista: CliffVista
var _found := {}
var _faced := false                   # has turned to the open side of its yard


static func register(hosts: Node, tree: SceneTree) -> void:
	for m: Node3D in tree.get_nodes_in_group(GROUP):
		if m.has_node("Spyglass"):
			continue
		var s := Spyglass.new()
		s.name = "Spyglass"
		s._hosts = hosts
		s._view = VIEWS[m.get_meta("view", "town")]
		m.add_child(s)


func _ready() -> void:
	add_to_group("modal_ui")
	_yaw = _view.start.x
	_pitch = _view.start.y
	_build()
	_aim()
	set_process(false)
	set_process_input(false)
	if _hosts and usable:
		var ref: WeakRef = weakref(self)
		_hosts.add_interaction(func() -> Vector3: return OutpostHosts.place_of(ref), 2.2,
			func() -> String: return "Look through the spyglass",
			func() -> void: await look(),
			func() -> bool: return not _hosts.intro_active)


# ---------------------------------------------------------------- the thing itself

func _build() -> void:
	var tm := TownMesh.new()
	# three turned legs in brass shoes, hinged on a crown, with a spreader between
	for k in 3:
		var a := TAU * k / 3.0 + PI / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		var foot := d * 0.44
		var hip := d * 0.075 + Vector3(0, 1.10, 0)
		var at := func(t: float) -> Vector3: return foot.lerp(hip, t)
		tm.tube([at.call(0.0), at.call(0.07)], [0.012, 0.024], "brass", 8)
		tm.tube([at.call(0.06), at.call(0.10), at.call(0.12), at.call(0.30), at.call(0.42), at.call(0.45), at.call(0.48), at.call(0.72), at.call(0.93), at.call(0.96)],
			[0.022, 0.026, 0.019, 0.024, 0.021, 0.029, 0.021, 0.026, 0.021, 0.017], "wood_dark", 9)
		tm.tube([at.call(0.43), at.call(0.47)], [0.031, 0.031], "brass", 9)
		tm.tube([at.call(0.93), hip + Vector3(0, 0.01, 0)], [0.026, 0.021], "brass", 8)
		var across := Vector3(-d.z, 0, d.x)
		tm.tube([hip - across * 0.036, hip + across * 0.036], [0.021, 0.021], "brass", 8)      # hinge pin
		tm.tube([at.call(0.45), Vector3(0, 0.60, 0)], [0.007, 0.007], "iron", 5)
	tm.lathe(Vector3(0, 0.55, 0), [Vector2(0, 0), Vector2(0.03, 0.005), Vector2(0.036, 0.05), Vector2(0.018, 0.09), Vector2(0, 0.095)], 12, "brass")
	# the crown, a turned column, the ball it swivels on
	tm.lathe(Vector3(0, 1.03, 0), [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.05, 0.02), Vector2(0.075, 0.05), Vector2(0.082, 0.08), Vector2(0.06, 0.11), Vector2(0.03, 0.13), Vector2(0.026, 0.18),
		Vector2(0.036, 0.20), Vector2(0.036, 0.215), Vector2(0.024, 0.235), Vector2(0.026, 0.25)], 16, "brass")
	tm.blob(Vector3(0, 1.30, 0), Vector3(0.042, 0.042, 0.042), "brass", 14, 8)
	tm.commit(self, "Stand")

	_yoke = Node3D.new()
	_yoke.name = "Yoke"
	_yoke.position.y = PIVOT
	add_child(_yoke)
	for s: float in [-1.0, 1.0]:      # the fork
		tm.tube([Vector3(0, -0.13, 0), Vector3(s * 0.05, -0.115, 0), Vector3(s * 0.088, -0.07, 0), Vector3(s * 0.094, 0.0, 0), Vector3(s * 0.094, 0.028, 0)], [0.018, 0.017, 0.015, 0.017, 0.004], "brass", 8)
		tm.push(Transform3D(Basis(Vector3.BACK, -s * PI / 2), Vector3(s * 0.094, 0, 0)))      # thumb screws
		tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.012, 0), Vector2(0.012, 0.022), Vector2(0.026, 0.026), Vector2(0.028, 0.038), Vector2(0.02, 0.046), Vector2(0, 0.048)], 10, "copper")
		tm.pop()
	tm.commit(_yoke, "Fork")

	_barrel = Node3D.new()
	_barrel.name = "Barrel"
	_yoke.add_child(_barrel)
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))      # +Y of the lathe runs along +Z
	# eye cup, two brass draws, the leather-bound body, the hood over the front glass
	tm.lathe(Vector3(0, -0.70, 0), [Vector2(0.018, 0.006), Vector2(0.026, 0.0), Vector2(0.036, 0.006), Vector2(0.038, 0.02), Vector2(0.028, 0.045), Vector2(0.026, 0.06)], 16, "leather_dark")
	tm.lathe(Vector3(0, -0.645, 0), [Vector2(0.026, 0), Vector2(0.026, 0.17), Vector2(0.036, 0.172), Vector2(0.039, 0.18), Vector2(0.036, 0.19), Vector2(0.039, 0.20), Vector2(0.036, 0.208),
		Vector2(0.034, 0.21), Vector2(0.034, 0.38), Vector2(0.046, 0.382), Vector2(0.050, 0.392), Vector2(0.046, 0.402), Vector2(0.050, 0.412), Vector2(0.046, 0.42), Vector2(0.044, 0.425)], 20, "brass")
	tm.lathe(Vector3(0, -0.222, 0), [Vector2(0.0445, 0), Vector2(0.046, 0.01), Vector2(0.049, 0.18)], 20, "leather")
	tm.lathe(Vector3(0, -0.045, 0), [Vector2(0.049, 0), Vector2(0.056, 0.004), Vector2(0.058, 0.045), Vector2(0.056, 0.086), Vector2(0.049, 0.09)], 20, "brass")      # the band it hangs by
	tm.lathe(Vector3(0, 0.043, 0), [Vector2(0.049, 0), Vector2(0.054, 0.30), Vector2(0.054, 0.31)], 20, "leather")
	tm.lathe(Vector3(0, 0.35, 0), [Vector2(0.054, 0), Vector2(0.063, 0.004), Vector2(0.066, 0.014), Vector2(0.062, 0.024), Vector2(0.066, 0.034), Vector2(0.063, 0.044), Vector2(0.060, 0.05),
		Vector2(0.064, 0.20), Vector2(0.071, 0.205), Vector2(0.072, 0.222), Vector2(0.066, 0.228), Vector2(0.060, 0.222), Vector2(0.058, 0.10)], 22, "brass")
	tm.lathe(Vector3(0, 0.45, 0), [Vector2(0.059, 0), Vector2(0.03, 0.012), Vector2(0, 0.016)], 20, "gem_blue")
	tm.lathe(Vector3(0, -0.692, 0), [Vector2(0, 0.0), Vector2(0.019, 0.002)], 12, "ink")
	# stitching along the leather, and the cord somebody wound where hands go
	for k in 9:
		tm.box(Vector3(0, 0.07 + k * 0.03, 0.0515 + k * 0.0004), Vector3(0.012, 0.004, 0.003), "rope", Vector3.ZERO, false)
	for k in 5:
		tm.lathe(Vector3(0, -0.205 + k * 0.011, 0), [Vector2(0.046, 0), Vector2(0.051, 0.0055), Vector2(0.047, 0.011)], 14, "rope")
	tm.pop()
	# focusing knob underneath, and the front cap swinging on its chain
	tm.tube([Vector3(0, -0.028, -0.30), Vector3(0, -0.050, -0.30)], [0.020, 0.013], "brass", 10)
	tm.tube([Vector3(-0.030, -0.046, -0.30), Vector3(0.030, -0.046, -0.30)], [0.006, 0.006], "brass", 8)
	for s: float in [-1.0, 1.0]:
		tm.tube([Vector3(s * 0.022, -0.046, -0.30), Vector3(s * 0.036, -0.046, -0.30)], [0.013, 0.013], "copper", 10)
	tm.tube([Vector3(0.05, -0.03, 0.40), Vector3(0.062, -0.09, 0.405), Vector3(0.058, -0.15, 0.40)], [0.003, 0.003, 0.003], "brass", 4)
	tm.push(Transform3D(Basis(Vector3.BACK, PI / 2 - 0.2), Vector3(0.056, -0.205, 0.40)))
	tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.056, 0), Vector2(0.06, 0.006), Vector2(0.06, 0.02), Vector2(0.05, 0.022)], 16, "brass")
	tm.pop()
	tm.commit(_barrel, "Glass")
	for mi: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mi.visibility_range_end = 70.0


func _aim() -> void:
	_yoke.rotation.y = -deg_to_rad(_yaw)
	_barrel.rotation.x = -deg_to_rad(_pitch)


# ---------------------------------------------------------------- looking

## Comes back when they step away.
func look() -> void:
	if is_open:
		return
	is_open = true
	_open_layer()
	await _fade(1.0)
	_back_to = get_viewport().get_camera_3d()
	var scene := get_tree().current_scene
	_vista = scene.get_node_or_null("Vista") as CliffVista if scene else null
	_cam = Camera3D.new()
	_cam.far = 30000.0
	_cam.near = 0.1
	add_child(_cam)
	ArtStyle.add_post(_cam)
	_hold(true)
	if not _view.has("still") and not _faced:
		_faced = true
		_yaw = _open_way()
	_place(0.0)
	_cam.make_current()
	if _vista:
		_vista.set_lens(true)
	_lens.visible = true
	_iris(0.0)
	set_process(true)
	set_process_input(true)
	UiSfx.play("open")
	# The card may need a moment for what it has never drawn: stay dark till the
	# picture is there, then open the eye.
	for i in 4:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	_shade.color.a = 0.0
	create_tween().tween_method(_iris, 0.0, 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	while is_open and is_inside_tree():
		await get_tree().process_frame
	if not is_inside_tree():
		return
	set_process(false)
	UiSfx.play("close")
	var shut := create_tween()
	shut.tween_method(_iris, 1.0, 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await shut.finished
	_shade.color.a = 1.0
	_put_back()
	await _fade(0.0)
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null


func close() -> void:
	is_open = false
	set_process_input(false)


func _put_back() -> void:
	if _vista:
		_vista.set_lens(false)
	if is_instance_valid(_back_to):
		_back_to.make_current()
	if is_instance_valid(_cam):
		_cam.queue_free()
	_cam = null
	if is_instance_valid(_lens):
		_lens.visible = false
		_caption.visible = false
		_hint.visible = false
	_hold(false)


func _exit_tree() -> void:
	if is_open or _cam:      # the scene goes while someone looks
		is_open = false
		_hold(false)


## The player stands still and the HUD is put away, or back.
func _hold(on: bool) -> void:
	if on:
		var ctl := get_tree().current_scene.find_child("PlayerController", true, false)
		if ctl == null:
			return
		var body := ctl.get_parent()
		body.move_intent = Vector3.ZERO
		body.wants_sprint = false
		for n: Node in [ctl] + body.get_children().filter(func(c: Node) -> bool: return c is PlayerCombatInput):
			_held.append([n, n.process_mode])
			n.process_mode = Node.PROCESS_MODE_DISABLED
		for c: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if c != _layer and c.visible and c.layer < _layer.layer:
				c.visible = false
				_hidden.append(c)
	else:
		for h: Array in _held:
			if is_instance_valid(h[0]):
				h[0].process_mode = h[1]
		for c: Variant in _hidden:
			if is_instance_valid(c):
				c.visible = true
		_held.clear()
		_hidden.clear()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		var turn := 0.0025 * float(GameSettings.get_value("mouse_sensitivity")) * _cam.fov / 70.0
		_turn(Vector2(event.relative.x, event.relative.y) * rad_to_deg(turn))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_draw_out(1.18)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_draw_out(1.0 / 1.18)
	elif event.is_action_pressed("interact") or event.is_action_pressed("toggle_mouse") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("dodge"):
		close()
	elif event.is_echo():
		pass
	get_viewport().set_input_as_handled()


func _draw_out(by: float) -> void:
	_zoom_want = clampf(_zoom_want * by, ZOOM.x, ZOOM.y)


## The eye opens (0 shut, 1 open).
func _iris(k: float) -> void:
	if is_instance_valid(_lens):
		(_lens.material as ShaderMaterial).set_shader_parameter("iris", k)


func _turn(d: Vector2) -> void:
	_lead += Vector2(d.x, d.y * (-1.0 if GameSettings.get_value("invert_y") else 1.0))


func _follow(delta: float) -> void:
	var d := _lead * (1.0 - exp(-22.0 * delta))
	_lead -= d
	_yaw += d.x
	_yaw = wrapf(_yaw, -180.0, 180.0) if _view.side >= 180.0 else clampf(_yaw, -_view.side, _view.side)
	_pitch = clampf(_pitch - d.y, _view.down, _view.up)


func _process(delta: float) -> void:
	if InputMap.has_action("look_left"):
		var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		_turn(stick * delta * _cam.fov * 1.1)
	if InputMap.has_action("move_forward"):
		_draw_out(exp((Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")) * delta * 1.2))
	_follow(delta)
	_place(delta)
	# Out of focus while the tubes slide, sharp again as they settle; a soft
	# click at every ring they pass.
	var slide := absf(log(_zoom_want / _zoom))
	(_lens.material as ShaderMaterial).set_shader_parameter("blur", clampf(slide * 2.2 - 0.05, 0.0, 1.0))
	var ring := roundi(log(_zoom / ZOOM.x) / log(1.18))
	if ring != _clicked:
		_clicked = ring
		UiSfx.play("hover", 0.55 + 0.035 * ring)
	_name_what_shows()


func _place(delta: float) -> void:
	_zoom = _zoom_want if delta <= 0.0 else lerpf(_zoom, _zoom_want, 1.0 - exp(-9.0 * delta))
	_aim()
	# held in the hand: it breathes a little, the same on screen at any zoom
	var t := Time.get_ticks_msec() * 0.001
	var sway := Vector2(sin(t * 0.9) + 0.5 * sin(t * 1.7), cos(t * 0.7) + 0.4 * sin(t * 2.1)) * 0.10 / _zoom
	if not bool(GameSettings.get_value("camera_shake")):
		sway = Vector2.ZERO
	_cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(35.0)) / _zoom))
	var look_at := Basis(Vector3.UP, PI - deg_to_rad(_yaw + sway.x)) * Basis(Vector3.RIGHT, deg_to_rad(_pitch + sway.y))
	# over the edge the eye stays put, so the cliff's own lip never swings into view
	var out := Vector3.BACK if _view.has("still") else Basis(Vector3.UP, -deg_to_rad(_yaw)) * Vector3.BACK
	_cam.transform = Transform3D(look_at, Vector3(0, PIVOT + 0.1, 0) + out * float(_view.ahead))
	if not _view.has("still"):
		# Grass and leaves right before the glass would fill the picture: leave
		# out what is nearer than half the way to the first solid thing.
		var free := 14.0
		for c: Vector2 in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var side := c * tan(deg_to_rad(_cam.fov * 0.5)) * Vector2(1.6, 1.0)
			free = minf(free, _reach(_cam.global_position, _cam.global_basis * Vector3(side.x, side.y, -1.0), 14.0))
		_cam.near = clampf(free * 0.5, 0.1, 7.0)


## How far one sees from a point before something solid stands in the way.
func _reach(from: Vector3, dir: Vector3, most: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * most)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return from.distance_to(hit.position) if hit else most


## The side with the longest view, so a glass in a yard does not open on a wall.
## The way it was set down wins when that is nearly as good.
func _open_way() -> float:
	var best := float(_view.start.x)
	var most := -1.0
	for k in 24:
		var yaw := wrapf(float(_view.start.x) + k * 15.0, -180.0, 180.0)
		var sum := 0.0
		for off: Vector2 in [Vector2(0, 0), Vector2(-9, 0), Vector2(9, 0), Vector2(0, -5), Vector2(0, 7)]:
			var out := Basis(Vector3.UP, -deg_to_rad(yaw + off.x)) * Basis(Vector3.RIGHT, -deg_to_rad(_pitch + off.y)) * Vector3.BACK
			sum += _reach(global_transform * (Vector3(0, PIVOT + 0.1, 0) + Basis(Vector3.UP, -deg_to_rad(yaw)) * Vector3.BACK * float(_view.ahead)), global_basis * out, 160.0)
		sum -= absf(wrapf(yaw - float(_view.start.x), -180.0, 180.0)) * 0.5
		if sum > most:
			most = sum
			best = yaw
	return best


## The land's name, or what the glass has found.
func _name_what_shows() -> void:
	var text := ""
	var seen := false
	if _vista and _vista.front:
		var fwd := -_cam.global_basis.z
		if _view.side < 180.0 and _pitch < 4.0:
			text = _vista.region_at_bearing(_yaw)
		if _zoom > 5.0:
			var best := cos(deg_to_rad(_cam.fov * 0.22))
			for s: Dictionary in _vista.front.sights():
				var dot := fwd.dot((s.at - _cam.global_position).normalized())
				if dot > best:
					best = dot
					text = s.name
					seen = true
	if seen and not _found.has(text):
		_found[text] = true
		UiSfx.play("equip", 0.8)
		if Input.get_connected_joypads().size() > 0:
			Input.start_joy_vibration(Input.get_connected_joypads()[0], 0.15, 0.3, 0.18)
	_caption.text = text
	_caption.modulate = Color(1.0, 0.88, 0.6) if seen else Color(0.93, 0.89, 0.8)
	(_lens.material as ShaderMaterial).set_shader_parameter("zoom", inverse_lerp(ZOOM.x, ZOOM.y, _zoom))


# ---------------------------------------------------------------- on screen

func _open_layer() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "SpyglassLens"
	_layer.layer = 60
	add_child(_layer)
	_lens = ColorRect.new()
	_lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = LENS
	_lens.material = m
	_lens.visible = false
	_layer.add_child(_lens)
	_caption = _label(30, -92.0)
	_hint = _label(18, -44.0)
	_hint.text = "Mouse  look around      Wheel or %s / %s  zoom      %s  step away" % [_key("move_forward"), _key("move_back"), _key("interact")] if Input.get_connected_joypads().is_empty() \
		else "Right stick  look around      Left stick  zoom      %s  step away" % Controls.pad_text("dodge").split(" / ")[0]
	_hint.modulate = Color(0.85, 0.8, 0.7, 0.75)
	_shade = ColorRect.new()
	_shade.color = Color(0, 0, 0, 0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_shade)


## The key as this player has bound it.
func _key(action: String) -> String:
	return Controls.binding_text(action).split(" / ")[0]


func _label(size: int, y: float) -> Label:
	var l := Label.new()
	l.theme = UiTheme.get_theme()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.06))
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = y
	l.offset_bottom = y + 40.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens.add_child(l)
	return l


func _fade(to: float) -> void:
	var tw := create_tween()
	tw.tween_property(_shade, "color:a", to, 0.22)
	await tw.finished

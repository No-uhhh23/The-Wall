extends Node3D
## The Wall: art-style showcase. Open res://art/scenes/style_showcase.tscn
## and press F6 to see every material, the sky, post pass and a slash.
## Keys: 1-4 switch environment, P toggles the post pass, Space plays a slash,
## right mouse drag orbits, wheel zooms.

const MATERIAL_DIR := "res://art/materials/"
const ENV_NAMES := ["outpost_day", "beyond_day", "golden_hour", "combat"]

var _cam: Camera3D
var _env: WorldEnvironment
var _post: Node3D
var _yaw := 2.1
var _pitch := -0.25
var _dist := 26.0
var _label: Label


func _ready() -> void:
	_env = WorldEnvironment.new()
	_env.environment = ArtStyle.environment("outpost_day")
	add_child(_env)
	add_child(load("res://art/lighting/sun_rig.tscn").instantiate())

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	plane.subdivide_width = 64
	plane.subdivide_depth = 64
	ground.mesh = plane
	ground.material_override = ArtStyle.terrain({"use_vertex_color": false})
	ground.position.y = -1.0
	add_child(ground)

	var paths := _list_materials(MATERIAL_DIR)
	var cols := 8
	for i in paths.size():
		var mat: Material = load(paths[i])
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh_for(paths[i])
		mi.material_override = mat
		@warning_ignore("integer_division")
		var row := i / cols
		@warning_ignore("integer_division")
		var rows := (paths.size() + cols - 1) / cols
		mi.position = Vector3((i % cols - (cols - 1) * 0.5) * 3.2, 0.2, (row - (rows - 1) * 0.5) * 3.6)
		add_child(mi)
		var lab := Label3D.new()
		lab.text = paths[i].get_file().get_basename()
		lab.font_size = 28
		lab.outline_size = 6
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.position = mi.position + Vector3(0, 1.9, 0)
		add_child(lab)

	_cam = Camera3D.new()
	_cam.fov = 55
	add_child(_cam)
	_post = ArtStyle.add_post(_cam)
	_update_cam()

	_label = Label.new()
	_label.position = Vector2(12, 8)
	_label.text = "1-4 environment | P post pass | Space slash | RMB orbit | wheel zoom"
	var layer := CanvasLayer.new()
	layer.add_child(_label)
	add_child(layer)


func _list_materials(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".tres"):
			out.append(dir + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_list_materials(dir + d + "/"))
	return out


func _mesh_for(path: String) -> Mesh:
	var f := path.get_file()
	if f.contains("cloak") or f.contains("cloth"):
		var q := QuadMesh.new()
		q.size = Vector2(1.6, 2.2)
		q.subdivide_width = 12
		q.subdivide_depth = 12
		return q
	if f.contains("body"):
		var c := CapsuleMesh.new()
		c.radius = 0.5
		c.height = 2.0
		return c
	if f.contains("water") or f.contains("terrain"):
		var b := BoxMesh.new()
		b.size = Vector3(2.4, 0.6, 2.4)
		return b
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	return s


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k >= KEY_1 and k <= KEY_4:
			_env.environment = ArtStyle.environment(ENV_NAMES[k - KEY_1])
			_label.text = "Environment: " + ENV_NAMES[k - KEY_1]
		elif k == KEY_P:
			_post.visible = not _post.visible
		elif k == KEY_SPACE:
			play_slash()
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= event.relative.x * 0.005
		_pitch = clamp(_pitch - event.relative.y * 0.005, -1.4, 0.3)
		_update_cam()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = max(4.0, _dist * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = min(120.0, _dist * 1.1)
		_update_cam()


## Plays a slash facing the camera, a few metres in front of it.
func play_slash() -> void:
	var local := Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.0, deg_to_rad(-25.0))), Vector3(0.0, -0.2, -4.0))
	ArtStyle.spawn_slash(self, _cam.global_transform * local)


func _update_cam() -> void:
	var dir := Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch))
	_cam.position = dir * _dist + Vector3(0, 1, 0)
	_cam.look_at(Vector3(0, 0.5, 0))

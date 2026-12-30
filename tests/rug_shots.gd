extends SceneTree
## Woven rugs (art/shaders/rug.gdshader) on a plain floor: a sheet of sizes and dyes from above, as the player sees one, and close.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --audio-driver Dummy --resolution 1600x900 --path . \
##     --script res://tests/rug_shots.gd -- --out=<dir>     (seconds; needs nothing imported)

const DYES := {
	"red": [Color(0.50, 0.23, 0.19), Color(0.22, 0.16, 0.16), Color(0.80, 0.70, 0.52), Color(0.30, 0.40, 0.44)],
	"blue": [Color(0.25, 0.34, 0.44), Color(0.15, 0.18, 0.24), Color(0.80, 0.74, 0.60), Color(0.58, 0.32, 0.22)],
	"green": [Color(0.33, 0.40, 0.28), Color(0.20, 0.20, 0.16), Color(0.82, 0.72, 0.52), Color(0.62, 0.42, 0.24)],
}
## the sizes the houses, manors and castles use
const SIZES := [Vector2(2.4, 1.7), Vector2(2.6, 2.0), Vector2(1.6, 2.4), Vector2(3.8, 2.7), Vector2(2.0, 1.8), Vector2(3.6, 2.4),
	Vector2(1.7, 1.3), Vector2(3.0, 1.9), Vector2(5.4, 4.0), Vector2(1.3, 2.1), Vector2(6.2, 1.7), Vector2(2.0, 4.2)]

var out := "user://shots"
var cam := Camera3D.new()


func _initialize() -> void:
	root.msaa_3d = Viewport.MSAA_4X
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.30, 0.24, 0.20)
	plane.material = fm
	floor_.mesh = plane
	floor_.position.y = -0.01
	world.add_child(floor_)
	var spots: Array[Vector3] = []
	for i in SIZES.size():
		var at := Vector3((i % 4) * 6.6, 0, (i / 4) * 4.7)
		spots.append(at)
		world.add_child(_rug(at, SIZES[i], ["red", "blue", "green"][(i + i / 4) % 3]))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.25
	world.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.65, 0.78)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.add_child(env)
	world.add_child(cam)
	cam.fov = 50.0
	await _shot("sheet", Vector3(9.9, 17.5, 4.8), Vector3(9.9, 0, 4.79))
	for i in SIZES.size():
		var s: Vector2 = SIZES[i]
		await _shot("top%d" % i, spots[i] + Vector3(0, maxf(s.y, s.x * 0.56) * 1.13, 0.01), spots[i])
	await _shot("player", spots[0] + Vector3(0.9, 2.6, 2.3), spots[0])
	await _shot("low", spots[3] + Vector3(0, 1.6, 5.0), spots[3])
	await _shot("close", spots[0] + Vector3(-0.7, 0.55, 1.1), spots[0] + Vector3(-0.6, 0, 0.45))
	print("done")
	OS.kill(OS.get_process_id())


func _rug(at: Vector3, size: Vector2, dye: String) -> MeshInstance3D:
	var h := size * 0.5
	var n := (size * 10.0).round()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-h.x, 0, h.y), Vector3(h.x, 0, h.y), Vector3(h.x, 0, -h.y), Vector3(-h.x, 0, -h.y)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([n + Vector2(0.0005, 0.9995), n + Vector2(0.9995, 0.9995), n + Vector2(0.9995, 0.0005), n + Vector2(0.0005, 0.0005)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/rug.gdshader")
	for i in 4:
		m.set_shader_parameter(["field", "dark", "cream", "accent"][i], DYES[dye][i])
	mesh.surface_set_material(0, m)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	return node


func _shot(name_: String, from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to, Vector3.FORWARD if absf(from.x - to.x) < 0.01 and absf(from.z - to.z) < 0.02 else Vector3.UP)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/rug_%s.jpg" % [out, name_], 0.92)

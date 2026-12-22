extends SceneTree
## Portraits of the carcasses (models/remains) on plain ground, in seconds. Needs a renderer:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x800 \
##     --script res://tests/remains_shots.gd -- --out=<dir> [--only=elk,bear] [--views=a,b,head] [--night]

const R := preload("res://scripts/beyond/beyond_remains.gd")
const VIEWS := {"a": Vector3(1.0, 0.55, 0.55), "b": Vector3(-0.8, 0.42, -0.9), "top": Vector3(0.05, 1.0, 0.1), "low": Vector3(1.0, 0.18, -0.25)}
var out := "user://shots"
var only: PackedStringArray = []
var views: PackedStringArray = ["a", "b"]
var night := false


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
		if a.begins_with("--views="):
			views = a.substr(8).split(",")
		if a == "--night":
			night = true
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.65, 0.85)
	env.ambient_light_energy = 0.12 if night else 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 60, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.light_color = Color(0.6, 0.7, 1.0) if night else Color(1.0, 0.95, 0.86)
	sun.light_energy = 0.12 if night else 1.25
	root.add_child(sun)
	sun.force_update_transform()
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	var dirt := StandardMaterial3D.new()
	floor_mesh.mesh = plane
	floor_mesh.material_override = dirt
	root.add_child(floor_mesh)
	var cam := Camera3D.new()
	cam.fov = 38.0
	root.add_child(cam)
	for biome: int in R.LIVED:
		var who: String = R.LIVED[biome][0]
		_shoot(who, biome, dirt, cam)
	_shoot("hound", BeyondWorldGen.Biome.VALE, dirt, cam)
	var giants: Array = R.giants(BeyondWorldGen.Biome.BADLANDS)
	for i in 2:
		_shoot(["giant_spine", "giant_skull"][i], BeyondWorldGen.Biome.BADLANDS, dirt, cam, giants[i])
	OS.kill(OS.get_process_id())


func _shoot(who: String, biome: int, dirt: StandardMaterial3D, cam: Camera3D, giant: Mesh = null) -> void:
	if not only.is_empty() and not who in only:
		return
	var soil: Color = R.LOOK[biome].get("soil", Color(0.11, 0.085, 0.06))
	dirt.albedo_color = soil.lerp(Color(0.26, 0.24, 0.15), 0.6)
	var node := Node3D.new()
	root.add_child(node)
	var mi: MeshInstance3D
	if giant:
		mi = MeshInstance3D.new()
		mi.mesh = giant
		node.add_child(mi)
	else:
		mi = R.lay(node, who, biome, func(_x: float, _z: float) -> float: return 0.0, 0.0)
	mi.force_update_transform()
	var box := mi.mesh.get_aabb()
	var mid := box.get_center()
	mid.y = box.end.y * 0.35
	for v in views:
		var far := Vector2(box.size.x, box.size.z).length() * 0.98
		if v == "head":
			var h: Array = mi.mesh.get_meta("solid")[-1]
			mid = Vector3(h[0][0], h[0][1], -h[0][2])
			far = 3.2
		cam.position = mid + (Vector3(0.7, 0.5, -1.0) if v == "head" else VIEWS[v]).normalized() * far
		cam.look_at(mid, Vector3.UP if v != "top" else Vector3.FORWARD)
		cam.force_update_transform()
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, who, v], 0.9)
	print("SHOT ", who, "  ", mi.mesh.get_faces().size() / 3, " triangles")
	node.free()

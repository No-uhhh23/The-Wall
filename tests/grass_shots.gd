extends SceneTree
## The town lawn on a small test field: ground shader, blades and finishing
## pass, without building the town (~1 minute in the cloud).
## Run: godot --audio-driver Dummy --path . --script res://tests/grass_shots.gd -- [--out=DIR] [--only=a,b] [--size=1920x1080] [--time] [--north]
## Needs a Vulkan renderer (real or lavapipe), not --headless.

const TurfMesh := preload("res://scripts/plants/turf_mesh.gd")
const FIELD := 56.0
const STEP := 1.25
const BLADES := 80
var _at := Vector3.ZERO   # --north puts the field in the Wallwood, which has its own colours and leaves
const FAR_BLADES := 14

## name: [eye above the field, look-at], as the player sees it.
const SHOTS := {
	"player": [Vector3(0.0, 4.2, 4.6), Vector3(0.6, 0.0, 0.4)],
	"down": [Vector3(3.0, 5.5, 3.0), Vector3(3.0, 0.0, 0.6)],
	"low": [Vector3(-3.0, 1.0, 5.0), Vector3(-3.0, 0.3, 0.0)],
	"far": [Vector3(0.0, 3.0, 20.0), Vector3(0.0, 0.5, 0.0)],
	"litter": [Vector3(-13.0, 5.2, 2.6), Vector3(-13.0, 0.0, 0.9)],
	"path": [Vector3(-17.5, 3.6, 2.0), Vector3(-18.6, 0.0, 0.2)],
	"clover": [Vector3(-13.6, 3.0, 4.4), Vector3(-13.6, 0.0, 3.2)],
	"wide": [Vector3(-14.0, 11.0, 5.0), Vector3(-14.0, 0.0, 0.5)],
	"fir": [Vector3(-8.2, 5.0, 3.2), Vector3(-7.6, 0.6, 0.6)],
	"high": [Vector3(0.0, 16.0, 22.0), Vector3(0.0, 0.0, 0.0)],
}


func _initialize() -> void:
	var out := "user://shots"
	var only: PackedStringArray = []
	var size := Vector2i(1920, 1080)
	var timed := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
		elif a == "--north":
			_at = Vector3(0, 0, -205)
		elif a == "--time":   # GPU time of each view; only ratios mean much on a software renderer
			timed = true
		elif a.begins_with("--size="):
			var p := a.substr(7).split("x")
			size = Vector2i(int(p[0]), int(p[1]))
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_size(size)
	root.size = size
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	_field(world)
	await _wood(world)
	# someone to scale it by, casting a shadow
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.8
	body.mesh = cap
	body.position = _at + Vector3(-1.2, 0.9, 1.2)
	body.material_override = ArtStyle.toon(Color(0.16, 0.22, 0.42))
	world.add_child(body)
	var cam := Camera3D.new()
	cam.fov = 60.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	for shot: String in SHOTS:
		if not only.is_empty() and not shot in only:
			continue
		cam.global_position = _at + SHOTS[shot][0]
		cam.look_at(_at + SHOTS[shot][1])
		RenderingServer.global_shader_parameter_set("plant_viewer", Vector4(cam.position.x, cam.position.y, cam.position.z, 1.0))
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/grass_%s.png" % [out, shot])
		print("saved grass_", shot)
		if timed:
			var vp := root.get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(vp, true)
			var ms: Array[float] = []
			for i in 14:
				await process_frame
				if i > 3:
					ms.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
			ms.sort()
			print("saved TIME %s: %.1f ms" % [shot, ms[ms.size() / 2]])
	OS.kill(OS.get_process_id())


## A trail, two stones and trees with their leaves beneath, west of the field.
func _wood(world: Node3D) -> void:
	LitterMap.clear()
	var trail := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 24:
		var z := -12.0 + k
		var across := [-1.9, -1.0, 1.0, 1.9]
		for i in 3:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var x: float = across[i + q.x]
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(x, z + q.y))
				st.set_color(Color(1, 1, 1, 1.0 if absf(x) < 1.5 else 0.0))
				st.add_vertex(Vector3(-19.0 + x, 0.02, z + q.y))
	trail.mesh = st.commit()
	var tm := ShaderMaterial.new()
	tm.shader = load("res://scenes/outpost/materials/wallwood_trail.gdshader")
	trail.material_override = tm
	trail.position = _at
	world.add_child(trail)
	for at: Vector3 in [Vector3(-15.2, 0.1, 0.4), Vector3(-15.6, 0.05, 2.2)]:
		var rock := MeshInstance3D.new()
		rock.mesh = load("res://scripts/wall/wall_props.gd").rock_mesh(Vector3(0.9, 0.6, 0.8), int(at.z * 10.0), 0.3)
		rock.position = at + _at
		rock.material_override = ArtStyle.toon(Color(0.45, 0.43, 0.46))
		world.add_child(rock)
		LitterMap.stone(at + _at, 0.45)
	var field = load("res://scripts/plants/plant_field.gd").new()
	field.toon = true
	field.litter = true
	world.add_child(field)
	field.add("fir", Transform3D(Basis(), _at + Vector3(-6.5, 0, -0.5)), Color(0.16, 0.30, 0.18))
	field.add("oak", Transform3D(Basis(), _at + Vector3(-13.5, 0, -7.5)), Color(0.45, 0.42, 0.16))
	await field.finish()


## Laid like TownBuilder's grass: same patches, spacing and settings.
func _field(world: Node3D) -> void:
	var none := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	none.fill(Color(0, 0, 0, 0))
	var mask := ImageTexture.create_from_image(none)
	var rect := Vector4(_at.x - FIELD, _at.z - FIELD, FIELD * 2.0, FIELD * 2.0)
	var gm := ShaderMaterial.new()
	gm.shader = load("res://scenes/outpost/materials/town_ground.gdshader")
	var bm := ShaderMaterial.new()
	bm.shader = load("res://scenes/outpost/materials/town_grass.gdshader")
	for m: ShaderMaterial in [gm, bm]:
		m.set_shader_parameter("mask_tex", mask)
		m.set_shader_parameter("mask_rect", rect)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(FIELD, FIELD) * 2.0
	ground.mesh = pm
	ground.material_override = gm
	ground.position = _at
	world.add_child(ground)
	bm.set_shader_parameter("far_share", float(FAR_BLADES) / BLADES)
	bm.set_shader_parameter("flex", 0.2)
	bm.set_shader_parameter("flex_height", 0.3)
	bm.set_shader_parameter("push_ground", 1.0)
	var mesh := TurfMesh.patch(BLADES, BLADES, 1.6, 0.17, 0.42, 2, 7)
	mesh.surface_set_material(0, bm)
	var rng := RandomNumberGenerator.new()
	rng.seed = 78
	var n := int(FIELD * 1.6 / STEP)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n * n
	for i in n * n:
		var at := Vector3((i % n + rng.randf() - n * 0.5) * STEP, -0.01, (i / n + rng.randf() - n * 0.5) * STEP)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.2)), at))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.position = _at
	world.add_child(mmi)

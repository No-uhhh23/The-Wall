extends SceneTree
## The town lawn on a small test field: ground shader, blades and finishing
## pass, without building the town (~1 minute in the cloud).
## Run: godot --audio-driver Dummy --path . --script res://tests/grass_shots.gd -- [--out=DIR] [--only=a,b] [--size=1920x1080] [--time]
## Needs a Vulkan renderer (real or lavapipe), not --headless.

const TurfMesh := preload("res://scripts/plants/turf_mesh.gd")
const FIELD := 56.0
const STEP := 1.25
const BLADES := 80
const FAR_BLADES := 14

## name: [eye above the field, look-at], as the player sees it.
const SHOTS := {
	"player": [Vector3(0.0, 4.2, 4.6), Vector3(0.6, 0.0, 0.4)],
	"down": [Vector3(3.0, 5.5, 3.0), Vector3(3.0, 0.0, 0.6)],
	"low": [Vector3(-3.0, 1.0, 5.0), Vector3(-3.0, 0.3, 0.0)],
	"far": [Vector3(0.0, 3.0, 20.0), Vector3(0.0, 0.5, 0.0)],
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
	# someone to scale it by, casting a shadow
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.8
	body.mesh = cap
	body.position = Vector3(-1.2, 0.9, 1.2)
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
		cam.global_position = SHOTS[shot][0]
		cam.look_at(SHOTS[shot][1])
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


## Laid like TownBuilder's grass: same patches, spacing and settings.
func _field(world: Node3D) -> void:
	var none := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	none.fill(Color(0, 0, 0, 0))
	var mask := ImageTexture.create_from_image(none)
	var rect := Vector4(-FIELD, -FIELD, FIELD * 2.0, FIELD * 2.0)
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
	world.add_child(mmi)

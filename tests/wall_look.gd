extends SceneTree
## The Wall alone, from its foot to the town, in the renderer players see. About a minute.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan \
##     --audio-driver Dummy --resolution 960x540 --path . --script res://tests/wall_look.gd -- --out=/tmp/wall [--only=near,mid] [--env=outpost_day]

const VIEWS := {
	"near": [Vector3(-46, 8.7, -288), Vector3(-52, 11, -300)],
	"walk": [Vector3(58, 8.7, -276), Vector3(30, 18, -300)],
	"up": [Vector3(-34, 8.7, -284), Vector3(-40, 60, -298)],
	"fissure": [Vector3(6, 9, -246), Vector3(0, 40, -300)],
	"mid": [Vector3(-60, 6, -190), Vector3(-30, 55, -300)],
	"town": [Vector3(30, 3, 0), Vector3(0, 130, -300)],
	"home": [Vector3(67, 9, -179), Vector3(20, 60, -300)],
	"maw_town": [Vector3(7, 9, -121), Vector3(0, 62, -300)],
	"maw_trail": [Vector3(-4, 9, -206), Vector3(0, 55, -300)],
	"maw_side": [Vector3(-120, 9, -190), Vector3(0, 60, -290)],
	"maw_foot": [Vector3(10, 9, -240), Vector3(0, 30, -300)],
	"wide": [Vector3(-150, 6, -120), Vector3(120, 60, -300)],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var opt := {"out": "/tmp/wall", "only": "", "env": "outpost_day"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1]
	DirAccess.make_dir_recursive_absolute(opt.out)
	RenderingServer.render_loop_enabled = false
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment(opt.env)
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(900, 500)
	ground.position = Vector3(0, 7.0, -60)
	ground.material_override = ArtStyle.toon(Color(0.20, 0.24, 0.12))
	world.add_child(ground)
	var dark := MeshInstance3D.new()      # the cave is not built here
	dark.mesh = BoxMesh.new()
	dark.mesh.size = Vector3(40, 110, 1)
	dark.position = Vector3(0, 55, OutpostBuilder.WALL_Z - 14.0)
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color(0.004, 0.005, 0.007)
	dark.material_override = ink
	world.add_child(dark)
	var wall := TheWall.new()
	wall.position = Vector3(0, 7.0, OutpostBuilder.WALL_Z)
	wall.fissure_x = 0.0
	wall.fissure_hw0 = WallCavern.HW0
	wall.fissure_top = WallCavern.TOP
	wall.carved_gates = true
	wall.carved_foot = true
	wall.rockfall = false
	wall.ambience = false
	wall.alive = false
	world.add_child(wall)
	while not wall.is_built():
		await process_frame
	wall.sync_with_scene()
	var cam := Camera3D.new()
	cam.far = 9000.0
	cam.fov = 70.0
	world.add_child(cam)
	cam.make_current()
	# what the carved foot costs to draw
	for v: String in ["home", "mid", "near", "town"] if opt.has("count") else []:
		cam.look_at_from_position(VIEWS[v][0], VIEWS[v][1])
		var n := []
		for on in [false, true]:
			for m in wall.find_children("Foot*", "MeshInstance3D", true, false):
				m.visible = on
			for i in 2:
				await process_frame
				RenderingServer.force_draw(false)
			for what in [RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME, RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME]:
				n.append(RenderingServer.get_rendering_info(what))
		print("[count] %s: draws %d -> %d, triangles %dk -> %dk" % [v, n[0], n[2], n[1] / 1000, n[3] / 1000])
	for v: String in VIEWS:
		if opt.only != "" and not v in opt.only.split(","):
			continue
		cam.look_at_from_position(VIEWS[v][0], VIEWS[v][1])
		for i in 3:
			await process_frame
			RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [opt.out, v], 0.92)
		print("saved ", v)
	if opt.has("film"):      # about 6 s a frame in the cloud: --film=<first frame>
		# from the wood to the fissure, a look up from its foot, then a slow pan from the plaza
		DirAccess.make_dir_recursive_absolute(opt.out + "/film")
		var stand := [Vector3(85, 8.7, -205), Vector3(52, 8.7, -248), Vector3(24, 8.7, -268), Vector3(10, 8.7, -272), Vector3(10, 8.7, -272)]
		var see := [Vector3(20, 45, -300), Vector3(5, 30, -300), Vector3(-2, 30, -300), Vector3(0, 40, -300), Vector3(6, 150, -294)]
		for i in range(int(opt.film), 150):
			if i < 110:
				var t := i / 110.0 * 3.999
				var k := int(t)
				var f := smoothstep(0.0, 1.0, t - k) if k == 3 else t - k
				cam.look_at_from_position((stand[k] as Vector3).lerp(stand[k + 1], f), (see[k] as Vector3).lerp(see[k + 1], f))
			else:
				cam.look_at_from_position(Vector3(20, 9, -60), Vector3(-60 + (i - 110) * 2.0, 130, -300))
			await process_frame
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/film/%03d.jpg" % [opt.out, i], 0.92)
	OS.kill(OS.get_process_id())

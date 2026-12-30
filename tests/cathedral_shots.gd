extends SceneTree
## The Cathedral alone on plain ground in the town's own air, by the hour, in Forward+ (haze is only right there):
##   LOAD_PACE=0 VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan \
##     --audio-driver Dummy --path . --script res://tests/cathedral_shots.gd -- --out=/tmp/cathedral [name:hour:view:property=value,...]
## property: any of the Environment's, tried on top of the hour's look.

const VIEWS := {
	"west": [Vector3(34, 1.7, 16), Vector3(3, 12.3, 11)],      # from the lane, into the afternoon sun
	"far": [Vector3(75, 1.7, 26), Vector3(3, 10, 8)],
	"front": [Vector3(4, 1.7, 40), Vector3(0, 11, 0)],
	"lit": [Vector3(-40, 1.7, 30), Vector3(0, 11, 4)],      # the sun behind you
}


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	var out := "/tmp/cathedral"
	var shots: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		else:
			shots.append(a)
	if shots.is_empty():
		shots = ["afternoon:15.7:west", "noon:12.5:west", "dusk:18.3:west", "lit:15.7:lit"]
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	root.size = Vector2i(960, 540)
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	ground.mesh = pm
	ground.material_override = TownMats.get_mat("cobble")
	world.add_child(ground)
	await TownBuilding.build(world, {"name": "Chapel", "title": "Cathedral", "pos": Vector3.ZERO, "yaw": 0.0, "w": 18.4, "d": 26, "floors": 1,
		"kind": "cathedral", "turret": 1, "wall": "minster_wall", "chimney": false, "trade_look": "chapel", "hood": false, "seed": hash("Chapel")})
	var cam := Camera3D.new()
	cam.fov = 65.0
	cam.far = 3000.0
	world.add_child(cam)
	cam.make_current()
	ArtStyle.add_post(cam)
	DayNight.attach(world)
	WorldTime.frozen = true
	for l in root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	for s in shots:
		var p := s.split(":")
		WorldTime.set_time(3, float(p[1]))
		await create_timer(1.2).timeout
		var e := world.get_world_3d().environment
		var was := {}
		if p.size() > 3:
			for kv in p[3].split(","):
				var k := kv.get_slice("=", 0)
				was[k] = e.get(k)
				e.set(k, str_to_var(kv.get_slice("=", 1)))
		cam.global_position = VIEWS[p[2]][0]
		cam.look_at(VIEWS[p[2]][1])
		await process_frame      # (moves it)
		for i in 2:
			RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, p[0]], 0.92)
		print("saved ", p[0], "  haze ", e.fog_density, " ", e.fog_sun_scatter)
		for k: String in was:
			e.set(k, was[k])
	OS.kill(OS.get_process_id())      # a normal quit hangs for minutes in the cloud

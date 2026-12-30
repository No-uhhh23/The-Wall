extends SceneTree
## Pictures of the Emberforge's inside without the town round it, and of the
## work at its anvil (about 30 s to load, then a second or two each).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 --fixed-fps 60 \
##     --path . --script res://tests/store_shots.gd -- <out dir> <view,view|all|work> [hour]

const VIEWS := {
	"door": [Vector3(0.0, 1.75, 4.0), Vector3(0.4, 1.4, -1.0)],
	"out": [Vector3(0.6, 1.8, 8.2), Vector3(0.4, 1.4, -1.0)],
	"forge": [Vector3(0.3, 1.75, 1.6), Vector3(4.4, 1.3, 0.2)],
	"counter": [Vector3(-0.6, 1.75, 3.6), Vector3(-3.0, 1.1, 0.4)],
	"wall": [Vector3(-1.5, 1.7, -0.6), Vector3(-5.1, 1.7, 0.0)],
	"back": [Vector3(-0.8, 1.75, 0.6), Vector3(-1.6, 1.4, -4.1)],
	"anvil": [Vector3(1.4, 1.65, 1.35), Vector3(2.2, 0.75, 0.0)],
	"stone": [Vector3(1.6, 1.7, 1.4), Vector3(4.2, 0.9, 3.1)],
	"glass": [Vector3(1.2, 1.7, -1.2), Vector3(4.0, 1.6, -3.9)],
	"keeper": [Vector3(-3.4, 1.75, -0.6), Vector3(0.6, 1.3, 3.2)],
	"roof": [Vector3(-4.6, 1.7, 3.6), Vector3(1.5, 3.0, -1.0)],
}

var out := ""


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var only: Array = VIEWS.keys() if args[1] == "all" else Array(args[1].split(","))
	WorldTime.frozen = true
	WorldTime.set_time(2, float(args[2]) if args.size() > 2 else 21.5)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	ground.mesh = pm
	ground.material_override = TownMats.get_mat("cobble")
	world.add_child(ground)
	var spec := {}
	for s: Dictionary in TownBuilder.new()._building_specs():
		if s.name == "Emberforge":
			spec = s.duplicate()
	spec.pos = Vector3.ZERO
	var r: Dictionary = await TownBuilding.build(world, spec)
	var t := Time.get_ticks_msec()
	var rooms: Node3D = load("res://scripts/outpost/stores/emberforge_rooms.gd").new()
	await rooms.setup(r.node)
	print("rooms up in %d ms" % (Time.get_ticks_msec() - t))
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.05
	world.add_child(cam)
	ArtStyle.add_post(cam)
	world.add_child(DayNight.new())
	for i in 3:
		await process_frame
	for cl in root.find_children("*", "CanvasLayer", true, false):
		cl.visible = false
	var door: Node3D = r.node.get_node_or_null("Door")
	if door:
		door.is_open = true
		door._t = 1.0
		door._pose()
	for k: String in only:
		cam.make_current()
		if k == "work":
			await _work(rooms)
			continue
		cam.global_position = r.node.to_global(VIEWS[k][0])
		cam.look_at(r.node.to_global(VIEWS[k][1]))
		rooms._look_t = 0.0
		for i in 5:
			await process_frame
		await _save("%s_%s" % [k, args[2] if args.size() > 2 else "21.5"])
	OS.kill(OS.get_process_id())


func _save(called: String) -> void:
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, called], 0.9)
	print("saved %s  %d draws  %dk triangles" % [called, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


## Works the anvil well, a picture of each part of it.
func _work(rooms: Node3D) -> void:
	var st: CanvasLayer = load("res://scripts/outpost/stores/anvil_station.gd").new()
	root.add_child(st)
	st.setup(rooms, null)
	st.work(&"arming_sword+1", &"iron_ore", 3)
	var got := {}
	RenderingServer.render_loop_enabled = false      # drawn only for the pictures; needs --fixed-fps 60
	while st.is_open:
		await process_frame
		st.hold_test = st.step == "heat" and st.warmth < 0.80
		var shot := ""
		match st.step:
			"heat":
				shot = "heat" if st.warmth > 0.62 else ""
			"strike":
				if st._gap <= 0.0 and st.ring > 0.6:
					shot = "strike"
				elif st.blow > 1 and st.judge_t < 0.05:
					shot = "struck"
				if st.ring >= 0.99:
					st.tap()
			"quench":
				shot = "quench" if st.done_t > 1.0 else ""
			"done":
				shot = "done" if st.done_t > 1.2 else ""
				if got.has("done"):
					st.tap()
		if shot != "" and not got.has(shot):
			got[shot] = true
			await _save("work_" + shot)
			RenderingServer.render_loop_enabled = false
	print("ore back ", st.ore_back, "  score ", st.total())

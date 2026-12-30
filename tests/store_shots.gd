extends SceneTree
## Pictures of a big store's inside without the town round it, and of the work one
## can do there (about 30 s to load, then a second or two each).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 --fixed-fps 60 \
##     --path . --script res://tests/store_shots.gd -- <out dir> <view,view|all|work> [hour] [emberforge|armory|runesmith|goose|needle]

const STORES := {"emberforge": "Emberforge", "armory": "WallstoneArmory", "runesmith": "Runesmith", "goose": "Fletcher", "needle": "Tailor"}
const VIEWS := {"emberforge": {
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
}, "armory": {
	"door": [Vector3(0.0, 1.75, 3.5), Vector3(0.0, 1.9, -2.0)],
	"out": [Vector3(0.5, 1.8, 8.0), Vector3(0.3, 1.6, -1.0)],
	"up": [Vector3(-0.2, 1.7, 3.3), Vector3(0.3, 4.2, -2.0)],
	"counter": [Vector3(0.4, 1.75, 2.9), Vector3(-3.4, 1.4, 0.2)],
	"shields": [Vector3(-1.6, 1.75, 0.2), Vector3(-4.6, 1.9, 0.2)],
	"arm": [Vector3(0.6, 1.7, 2.6), Vector3(2.2, 1.3, 0.3)],
	"suits": [Vector3(1.6, 1.7, 0.3), Vector3(4.2, 1.1, -1.0)],
	"fire": [Vector3(0.9, 1.65, 0.2), Vector3(1.9, 1.3, -3.6)],
	"back": [Vector3(-0.4, 1.7, -1.2), Vector3(0.2, 2.6, 3.6)],
	"harness": [Vector3(0.0, 1.6, -0.4), Vector3(0.0, 1.35, -3.0)],
	"gallery": [Vector3(3.2, 5.65, -2.4), Vector3(-3.6, 4.9, -2.9)],
	"over": [Vector3(-3.4, 5.65, -2.2), Vector3(2.2, 2.2, 2.6)],
}, "runesmith": {
	"door": [Vector3(0.0, 1.75, 3.5), Vector3(0.0, 1.9, -2.0)],
	"out": [Vector3(0.5, 1.8, 8.0), Vector3(0.3, 1.6, -1.0)],
	"up": [Vector3(1.2, 1.7, 1.9), Vector3(-1.6, 4.6, -1.0)],
	"counter": [Vector3(-0.3, 1.75, 2.7), Vector3(3.2, 1.4, 0.3)],
	"stair": [Vector3(0.6, 1.7, 0.9), Vector3(-4.0, 1.5, 0.1)],
	"table": [Vector3(-0.1, 1.75, 1.3), Vector3(-0.9, 1.0, -0.6)],
	"stone": [Vector3(-0.2, 1.7, -0.9), Vector3(0.1, 1.3, -3.6)],
	"tower": [Vector3(0.6, 1.7, 1.0), Vector3(3.6, 1.9, 2.8)],
	"back": [Vector3(0.4, 1.7, -1.4), Vector3(-0.3, 1.7, 3.6)],
	"loft": [Vector3(-2.4, 5.6, -2.3), Vector3(3.9, 4.8, -3.0)],
	"over": [Vector3(3.2, 5.65, -2.3), Vector3(-2.0, 2.4, 2.4)],
	"furnace": [Vector3(1.6, 1.6, -1.6), Vector3(3.3, 0.9, -3.2)],
}, "needle": {
	"door": [Vector3(0.0, 1.75, 3.5), Vector3(0.0, 1.9, -2.0)],
	"up": [Vector3(1.2, 1.7, 1.9), Vector3(-1.0, 4.7, -1.0)],
	"counter": [Vector3(0.2, 1.75, 2.6), Vector3(-3.2, 1.4, 0.2)],
	"stair": [Vector3(-0.7, 1.7, 1.2), Vector3(3.0, 1.4, -0.2)],
	"table": [Vector3(0.75, 1.95, 1.05), Vector3(0.6, 0.95, -0.35)],
	"back": [Vector3(-0.2, 1.7, -0.6), Vector3(0.3, 1.4, -3.6)],
	"tower": [Vector3(0.3, 1.7, 0.9), Vector3(-2.6, 2.1, 2.9)],
	"front": [Vector3(0.3, 1.7, -1.4), Vector3(-0.3, 1.7, 3.6)],
	"loft": [Vector3(2.4, 5.6, -2.3), Vector3(-3.0, 4.8, -3.2)],
	"over": [Vector3(-2.4, 5.65, -2.3), Vector3(1.4, 2.2, 2.4)],
}, "goose": {
	"door": [Vector3(0.0, 1.75, 4.0), Vector3(0.0, 2.0, -2.0)],
	"out": [Vector3(0.5, 1.8, 9.2), Vector3(0.0, 2.2, 0.0)],
	"bows": [Vector3(0.3, 1.75, 1.3), Vector3(4.2, 1.6, -0.7)],
	"hearth": [Vector3(-0.7, 1.7, 1.7), Vector3(-4.0, 1.1, 0.1)],
	"bench": [Vector3(-1.3, 1.75, -1.0), Vector3(-4.1, 1.3, -2.7)],
	"goose": [Vector3(-1.6, 1.1, 1.3), Vector3(-2.75, 0.25, 0.7)],
	"over": [Vector3(0.9, 1.6, 3.4), Vector3(0.0, 4.3, 0.0)],
	"back": [Vector3(0.2, 1.7, -2.8), Vector3(0.0, 2.2, 4.2)],
	"range": [Vector3(0.0, 1.75, -2.2), Vector3(0.0, 1.8, -10.0)],
	"lane": [Vector3(3.8, 2.2, -29.0), Vector3(0.0, 2.0, -5.0)],
	"front": [Vector3(-3.5, 2.0, 14.5), Vector3(0.2, 3.0, 4.0)],
	"yard": [Vector3(-6.0, 2.6, -13.0), Vector3(0.5, 1.8, -5.0)],
}}

var out := ""
var store := "emberforge"


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	store = args[3] if args.size() > 3 else store
	var views: Dictionary = VIEWS[store]
	var only: Array = views.keys() if args[1] == "all" else Array(args[1].split(","))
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
		if s.name == STORES[store]:
			spec = s.duplicate()
	spec.pos = Vector3.ZERO
	var r: Dictionary = await TownBuilding.build(world, spec)
	var t := Time.get_ticks_msec()
	var rooms: Node3D = load("res://scripts/outpost/stores/%s_rooms.gd" % store).new()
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
			if store == "emberforge":
				await _work(rooms)
			elif store == "runesmith":
				await _runes(rooms)
			elif store == "needle":
				await _seam(rooms)
			elif store == "goose":
				await _range(rooms)
			else:
				await _guard(rooms)
			continue
		cam.global_position = r.node.to_global(views[k][0])
		cam.look_at(r.node.to_global(views[k][1]))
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


## Holds the shield well, a picture of each kind of blow.
func _runes(rooms: Node3D) -> void:
	var st: CanvasLayer = load("res://scripts/outpost/stores/rune_station.gd").new()
	root.add_child(st)
	st.setup(rooms, null)
	st._rng.seed = 4
	st.cut()
	var got := {}
	RenderingServer.render_loop_enabled = false      # drawn only for the pictures; needs --fixed-fps 60
	while st.is_open:
		await process_frame
		var shot := ""
		if st.step == "cut":
			st.move((st.guide - st.tip) * (0.10 if st.line < 2 else 0.3))
			if st.along > st.lines[st.line].long * 0.55:
				shot = ["cut", "cut2", "cut3"][mini(st.line, 2)] if st.line < 2 or st.lines[st.line].rune == 2 else ""
		elif st.step == "done" and st.done_t > 1.4:
			shot = "runes"
			if got.has("runes"):
				st._leave()
		if shot != "" and not got.has(shot):
			got[shot] = true
			await _save("work_" + shot)
			RenderingServer.render_loop_enabled = false
	print("score %.2f %s" % [st.total(), st.told])


func _seam(rooms: Node3D) -> void:
	var st: CanvasLayer = load("res://scripts/outpost/stores/seam_station.gd").new()
	root.add_child(st)
	st.setup(rooms, null)
	st.sew()
	var got := {}
	RenderingServer.render_loop_enabled = false      # drawn only for the pictures; needs --fixed-fps 60
	while st.is_open:
		await process_frame
		var shot := ""
		if st.step == "draw":
			st.take()
			if st.stitch == 3 and st.slack < 0.62:
				shot = "draw"
			elif st.stitch == 6 and st.slack < 0.12:
				shot = "snug"
			if st.slack <= [0.0, 0.05, 0.0, -0.02, 0.0, 0.34, 0.02, -0.3, 0.0][st.stitch]:      # one left loose, one too tight, to see them
				st.let_go()
		elif st.step == "done" and st.done_t > 1.4:
			shot = "sewn"
			if got.has("sewn"):
				st._leave()
		if shot != "" and not got.has(shot):
			got[shot] = true
			await _save("work_" + shot)
			RenderingServer.render_loop_enabled = false
	print("score %.2f %s" % [st.total(), st.told])


func _guard(rooms: Node3D) -> void:
	var st: CanvasLayer = load("res://scripts/outpost/stores/guard_station.gd").new()
	root.add_child(st)
	st.setup(rooms, null)
	st.bout()
	var got := {}
	RenderingServer.render_loop_enabled = false
	while st.is_open:
		await process_frame
		var shot := ""
		if st.step == "guard":
			if not st._settled and st._met == "" and st.left() <= 0.03:
				st.raise(st.side)
			if st._t > st._long * 0.8 and not st._settled:
				shot = "coming_" + st.side
			elif st._settled and st._back > 0.03 and st._back < 0.09:
				shot = "met_" + st.side
		elif st.step == "done" and st.done_t > 1.2:
			shot = "done"
			if got.has("done"):
				st.raise("high")
		if shot != "" and not got.has(shot):
			got[shot] = true
			await _save("guard_" + shot)
			RenderingServer.render_loop_enabled = false
	print("score ", st.total())


## Shoots a round the way a steady arm would, a picture of each part of it.
func _range(rooms: Node3D) -> void:
	var st: CanvasLayer = load("res://scripts/outpost/stores/range_station.gd").new()
	root.add_child(st)
	st.setup(rooms, null)
	st.round_()
	var got := {}
	RenderingServer.render_loop_enabled = false
	while st.is_open:
		await process_frame
		var shot := ""
		if st.step == "shoot":
			st.aim_at(st.shot % 4)
			st.hold_test = st.state == 0 and not st._need_let_go or st.state == 3 and st._drawn_for < st.draw_time() + 0.5
			if st.state == 0 and st._up >= 1.0 and st.shot == 0:
				shot = "ready"
			elif st.state == 3 and st._drawn_for > st.draw_time() + 0.3:
				shot = "drawn_%d" % (st.shot % 4)
			elif st.shot > 0 and st.judge_t < 0.1 and st.marks.size() == st.shot:
				shot = "hit_%d" % ((st.shot - 1) % 4)
		elif st.step == "done" and st.done_t > 1.2:
			shot = "done"
			if got.has("done"):
				st._leave()
		if shot != "" and not got.has(shot):
			got[shot] = true
			await _save("range_" + shot)
			RenderingServer.render_loop_enabled = false
	print("points ", st.points, "  ", st.marks)

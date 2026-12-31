extends SceneTree
## Pictures of Lily's rooms without the town round them (about 20 s to load).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 \
##     --path . --script res://tests/lily_rooms_shots.gd -- <out dir> <view,view|all> [hour]
## The view "station:<recipe>" brews that potion, with a picture of each step.
## With "lily" after the hour she lies in her bed ("uncovered": without the quilt).
## "shut", "shut2" and "shut3" show the doors closed, "ajar" and "ajar3" half open. The shelf holds one of each bottle.

const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const Bottles := preload("res://scripts/alchemy/bottles.gd")
const UP := 3.95
const SPEC := {"name": "Apothecary", "yaw": 90.0, "w": 9.5, "d": 8.0, "floors": 2, "h1": 3.8, "hu": 2.9, "kind": "apothecary",
	"back_door": true, "seed": 777, "stairs": true, "stairs_side": true, "rooms": "lily", "lean": 0.0, "wall": "stone_warm", "upper": "plaster_fairy",
	"timber": true, "roof": "shingle_moss", "ivy": true, "flowers": true, "flowers_all": true, "chimney": true, "trade_look": "herbalist"}      # as in TownBuilder
const VIEWS := {
	"left": [Vector3(3.2, 1.75, 3.0), Vector3(-3.6, 1.2, -1.6)],
	"front": [Vector3(0.1, 1.7, 3.3), Vector3(-0.6, 1.25, -3.0)],
	"right": [Vector3(-3.4, 1.8, 0.8), Vector3(3.6, 1.3, -1.2)],
	"back": [Vector3(-0.2, 1.75, -3.0), Vector3(0.0, 1.35, 3.0)],
	"brew": [Vector3(-1.9, 1.75, -0.4), Vector3(-3.9, 1.0, -1.1)],
	"pot": [Vector3(-2.7, 1.75, -0.9), Vector3(-3.75, 0.9, -1.05)],
	"fire": [Vector3(-2.3, 0.7, -0.8), Vector3(-3.6, 0.45, -1.05)],
	"counter": [Vector3(-0.6, 1.55, 2.3), Vector3(-0.8, 1.0, -0.4)],
	"nook": [Vector3(-0.9, 1.6, 0.7), Vector3(-3.9, 1.0, 3.1)],
	"stair": [Vector3(0.9, 1.6, 3.2), Vector3(3.8, 2.3, -1.5)],
	"top": [Vector3(1.8, UP + 1.65, -2.2), Vector3(-1.0, UP + 1.0, 2.2)],
	"bed": [Vector3(-1.3, UP + 1.65, -2.9), Vector3(-3.9, UP + 0.8, 1.2)],
	"bed2": [Vector3(-1.75, UP + 1.6, 3.1), Vector3(-4.0, UP + 0.9, -1.4)],
	"sit": [Vector3(3.9, UP + 1.7, -3.4), Vector3(0.2, UP + 0.9, 2.4)],
	"sit2": [Vector3(-0.3, UP + 1.65, 3.4), Vector3(3.2, UP + 0.9, -2.2)],
	"sky": [Vector3(1.2, UP + 1.4, 2.6), Vector3(-0.4, UP + 5.0, -1.0)],
	"glass": [Vector3(3.2, 1.9, 1.2), Vector3(4.8, 1.75, 1.9)],
	"glass2": [Vector3(-2.6, 1.8, 2.4), Vector3(-4.8, 1.7, 1.9)],
	"out": [Vector3(3.6, 2.2, 10.0), Vector3(0.0, 3.0, 0.0)],
	"door": [Vector3(0.3, 1.7, 6.6), Vector3(-0.3, 1.5, -2.0)],
	"shut": [Vector3(0.3, 1.7, 7.0), Vector3(0.0, 1.5, 3.0)],
	"shut2": [Vector3(0.2, 1.65, 0.6), Vector3(0.0, 1.4, 4.0)],
	"shut3": [Vector3(0.4, 1.7, -7.6), Vector3(0.0, 1.5, -3.0)],
	"ajar": [Vector3(0.3, 1.7, 7.0), Vector3(0.0, 1.5, 3.0)],
	"ajar3": [Vector3(0.4, 1.7, -7.6), Vector3(0.0, 1.5, -3.0)],
	"shut4": [Vector3(0.5, 1.8, -5.7), Vector3(0.1, 2.35, -4.0)],
	"foot": [Vector3(2.6, 1.3, -6.0), Vector3(1.4, 0.7, -4.0)],
	"garden": [Vector3(0.6, 1.7, -7.4), Vector3(0.0, 1.5, -3.0)],
	"near_counter": [Vector3(-0.35, 1.45, 0.75), Vector3(-0.75, 1.05, -0.4)],
	"near_nook": [Vector3(-2.35, 1.35, 1.55), Vector3(-3.35, 0.65, 2.75)],
	"near_bench": [Vector3(-3.35, 1.55, -0.2), Vector3(-4.4, 1.05, -1.3)],
	"near_shelf": [Vector3(-1.75, 1.72, -2.45), Vector3(-1.83, 1.58, -3.5)],
	"near_hutch": [Vector3(-1.75, 1.6, -2.2), Vector3(-2.1, 1.35, -3.9)],
	"near_tea": [Vector3(0.15, UP + 1.5, 1.95), Vector3(1.15, UP + 0.45, 0.65)],
	"near_bed": [Vector3(-2.4, UP + 1.35, 1.9), Vector3(-4.0, UP + 0.65, 0.4)],
	"asleep": [Vector3(-2.15, UP + 1.75, 1.75), Vector3(-4.0, UP + 0.75, 0.05)],
	"asleep2": [Vector3(-3.3, UP + 2.1, 0.75), Vector3(-4.15, UP + 0.75, 0.12)],
	"near_chest": [Vector3(-1.15, UP + 1.45, -0.95), Vector3(-2.26, UP + 0.35, 0.15)],
	"near_desk": [Vector3(0.75, UP + 1.55, 2.75), Vector3(0.0, UP + 0.8, 3.75)],
	"window": [Vector3(-3.9, 1.9, 6.0), Vector3(-2.6, 1.7, 1.0)],
}


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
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
	var spec := SPEC.duplicate()
	spec.pos = Vector3.ZERO
	var r: Dictionary = await TownBuilding.build(world, spec)
	var t := Time.get_ticks_msec()
	var home: Node3D = load("res://scripts/housing/apothecary_home.gd").new()          # its rooms alone, without the yard
	r.node.add_child(home)
	await home._rooms(0.0)
	var rooms: Node3D = home.rooms
	print("rooms up in %d ms" % (Time.get_ticks_msec() - t))
	if "lily" in args:      # she is in her bed
		var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
		a.display_name = "Lily"
		a.class_id = "apothecary"
		a.sex = "female"
		home.add_child(a)
		a.look._is_local = 1
		a.set_physics_process(false)
		a.position = preload("res://scripts/housing/lily/lily_plan.gd").BED
		a.rotation.y = atan2(-1.0, 0.0)
		var d: Node = a.look.get_driver()
		d.lie = d.BED_LIE.merged(load("res://scripts/housing/lily/lily_life.gd").ARMS_IN, true)
		d.begin_wake(true)
		preload("res://scripts/characters/vrm_face.gd").shut_eyes(a, true)
		if not "uncovered" in args:
			rooms.tuck_in(true)
			a.look.get_node("VrmBody").skirt.tucked(true)
	var shapes := {}
	for id: String in Items.RECIPES:
		if shapes.size() < home.shelf_spots.size() and not shapes.has(Items.RECIPES[id].bottle):
			var b := Bottles.make(id, 1 + shapes.size() % 3)
			home.add_child(b)
			b.global_position = home.shelf_spots[shapes.size()]
			shapes[Items.RECIPES[id].bottle] = b
	var cam := Camera3D.new()
	cam.fov = 66.0
	cam.near = 0.05
	world.add_child(cam)
	ArtStyle.add_post(cam)
	world.add_child(DayNight.new())
	for i in 3:
		await process_frame
	for cl in root.find_children("*", "CanvasLayer", true, false):
		cl.visible = false
	for k: String in only:
		if k.begins_with("station:"):
			cam.global_position = home.station + Vector3(0, 1.6, 0)
			cam.look_at(home.cauldron)
			cam.make_current()
			await _station(home, k.get_slice(":", 1), out)
			continue
		for d: TownDoor in [rooms.get_node("FrontDoor"), rooms.get_node("BackDoor")]:
			d.is_open = not k.begins_with("shut")
			d._t = 0.2 if k.begins_with("ajar") else float(d.is_open)
			d._pose()
		cam.global_position = r.node.to_global(VIEWS[k][0])
		cam.look_at(r.node.to_global(VIEWS[k][1]))
		cam.make_current()
		rooms._look_t = 0.0
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var file := "%s/rooms_%s_%s.jpg" % [out, k, args[2] if args.size() > 2 else "21.5"]
		root.get_texture().get_image().save_jpg(file, 0.9)
		print("saved %s  %d draws  %dk triangles" % [file, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	OS.kill(OS.get_process_id())


func _station(home: Node3D, recipe: String, out: String) -> void:
	var st: Node3D = preload("res://scripts/alchemy/brew_station.gd").new()
	var layer := CanvasLayer.new()
	root.add_child(layer)
	st.setup(home, layer)
	st.autoplay = true
	Engine.time_scale = 2.0
	st.brew(recipe)
	for step: String in ["grind", "add", "simmer", "stir", "pour", "done"]:
		while st.busy and st.step != step and not (step == "stir" and st.step == "pour"):
			await process_frame
		if st.step != step:
			continue
		var t := 0.0
		while t < (1.5 if step == "add" else 4.0) and st.step == step:
			await process_frame
			t += st.get_process_delta_time()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/station_%s.jpg" % [out, step], 0.9)
		print("saved station_%s  %d draws" % [step, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])

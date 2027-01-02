extends SceneTree
## Pictures of the caves behind the Wall without the outpost round them (~1 min).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 \
##     --path . --script res://tests/cave_shots.gd -- <out dir> <view,view|all|g0..g19> [hour,hour] [who|lily|sealed]
## "lily" stands Lily (lit by the real day and night) 3 m before the camera: does she sit in the
## rock's light? (Views p_*; Vulkan shows people as the PC does: --rendering-method forward_plus.)

const VIEWS := {      # camera, looking at (cave space: floor about 1.3)
	"enter": [Vector3(0.5, 3.4, -352), Vector3(0, 5.5, -395)],
	"hall": [Vector3(2.5, 3.6, -374), Vector3(3, 6.5, -402)],
	"west": [Vector3(13, 3.6, -389), Vector3(-26, 5, -390)],
	"door1": [Vector3(5, 3.4, -388), Vector3(21.8, 4.0, -393)],
	"shroom": [Vector3(16.35, 2.25, -396.85), Vector3(15.85, 1.95, -397.45)],
	"shroom2": [Vector3(16.35, 1.72, -396.75), Vector3(15.8, 1.98, -397.5)],
	"pool2": [Vector3(16.5, 2.6, -396.5), Vector3(6, 0.5, -407)],
	"pool": [Vector3(3.0, 2.9, -392), Vector3(13, 3.0, -404)],
	"up": [Vector3(-2, 2.6, -384), Vector3(5, 24, -400)],
	"door0": [Vector3(3.5, 3.2, -330), Vector3(-10, 4, -339)],
	"door2": [Vector3(-14, 3.4, -385), Vector3(-26, 4.0, -387)],
	"door9": [Vector3(-31, 3.2, -504), Vector3(-35.4, 4.0, -514)],
	"face1": [Vector3(15, 3.0, -391), Vector3(22, 3.2, -392)],
	"back": [Vector3(2, 3.4, -388), Vector3(0, 7, -350)],
	"floor": [Vector3(3, 3.0, -383), Vector3(-2, 1.0, -391)],
	"r1": [Vector3(-50, 3.4, -412), Vector3(-64, 5, -430)],
	"r1b": [Vector3(-67, 3.2, -424), Vector3(-48, 5, -418)],
	"r2": [Vector3(38, 3.4, -431), Vector3(58, 6, -446)],
	"r2b": [Vector3(62, 3.4, -434), Vector3(44, 6, -440)],
	"r3": [Vector3(-26, 3.2, -484), Vector3(-34, 4, -508)],
	"r4": [Vector3(-103, 3.4, -492), Vector3(-92, 5, -512)],
	"r5": [Vector3(82, 3.6, -508), Vector3(66, 7, -534)],
	"r5b": [Vector3(56, 3.6, -530), Vector3(84, 7, -526)],
	"r6": [Vector3(13, 3.4, -576), Vector3(10, 5, -602)],
	"r6b": [Vector3(22, 3.4, -588), Vector3(-2, 5, -594)],
	"t02": [Vector3(14, 3.2, -424), Vector3(32, 3.0, -427)],
	"t25": [Vector3(48, 3.2, -468), Vector3(76, 3.0, -478)],
	"t36": [Vector3(-14, 3.2, -522), Vector3(9, 3.5, -538)],
	"spur": [Vector3(-15, 3.2, -614), Vector3(-34, 3.0, -614)],
	"p_crack": [Vector3(3, 3.0, -352), Vector3(9, 3.2, -345)],
	"p_hall": [Vector3(8, 3.0, -379), Vector3(18, 3.2, -376)],
	"p_door0": [Vector3(-3, 3.0, -334), Vector3(-10, 3.0, -339)],
	"p_west": [Vector3(-50, 3.0, -424), Vector3(-44, 3.2, -432)],
	"p_low": [Vector3(-34, 3.0, -495), Vector3(-42, 3.2, -492)],
	"p_red": [Vector3(66, 3.4, -528), Vector3(58, 3.4, -520)],
	"mouth": [Vector3(2, 3.0, -285), Vector3(0, 12, -330)],
}


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var only: Array = VIEWS.keys() if args[1] == "all" else Array(args[1].split(","))
	WorldTime.frozen = true
	var hours := Array((args[2] if args.size() > 2 else "11").split(",")).map(func(h: String) -> float: return float(h))
	WorldTime.set_time(2, hours[0])
	RenderingServer.render_loop_enabled = false
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	env.environment.background_mode = Environment.BG_COLOR if args.size() > 4 else env.environment.background_mode
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ob := OutpostBuilder.new()
	var spawns: Array = ob._spawns_by_level()
	var shape := WallShape.new()
	shape.fissure_x = OutpostBuilder.FISSURE_X
	shape.fissure_hw0 = WallCavern.HW0
	shape.fissure_top = WallCavern.TOP
	var cave := WallCavern.new()
	world.add_child(cave)
	var t := Time.get_ticks_msec()
	await cave.build(OutpostBuilder.FISSURE_X, shape, spawns)
	print("cave up in %d ms" % (Time.get_ticks_msec() - t))
	ob.free()
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.05
	cam.far = 1500.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	var who := MeshInstance3D.new()      # someone 1.8 m tall, for size
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.8
	who.mesh = cap
	world.add_child(who)
	if args.size() > 3 and args[3] == "sealed":      # as on a new game (main.gd _seal_if_locked)
		for door: Node3D in cave.doors:
			var seal := GateSeal.new()
			door.add_child(seal)
			seal.position = Vector3(0, 0, -1.6)
			seal.build(CarvedDoorway.HW * 2.0 - 0.1, door.height, Color(0.80, 0.62, 0.42), true)
		for m: MeshInstance3D in cave.find_children("*", "MeshInstance3D", true, false):      # (the first gate too, which a game never seals)
			if m.get_instance_shader_parameter("warded") != null:
				m.set_instance_shader_parameter("warded", 1.0)
	var lily: CharacterLook = null
	if args.size() > 3 and args[3] == "lily":
		lily = CharacterLook.new()
		lily.is_lily = true
		lily.class_id = "apothecary"
		lily.show_cloak = false
		lily.add_to_group("players")
		world.add_child(lily)
		DayNight.attach(world)
		for i in 10:
			await process_frame
	for k: String in only:
		var v: Array = VIEWS.get(k, [])
		if v.is_empty():      # gate 7: "g7" from the way, "n7" its name, "s7" from the side, "i7" from inside, "l7" and "k7" its jambs, "c7" and "d7" those who stand there, close, "q7" the left one's face
			var door: Node3D = cave.doors[int(k.substr(1))]
			var from: Array = {"g": [Vector3(2.6, 2.4, 9.5), Vector3(0, 3.7, 0)], "n": [Vector3(0.6, 3.2, 5.0), Vector3(0, 5.9, 0)], "s": [Vector3(4.6, 1.9, 3.6), Vector3(-1.0, 2.8, -0.6)], "l": [Vector3(-4.6, 1.9, 3.6), Vector3(-3.28, 1.75, 0)], "k": [Vector3(4.6, 1.9, 3.6), Vector3(3.28, 1.75, 0)], "c": [Vector3(-2.7, 1.9, 2.5), Vector3(-3.28, 1.95, 0)], "q": [Vector3(-2.9, 2.35, 1.55), Vector3(-3.28, 2.25, 0)], "d": [Vector3(2.7, 1.9, 2.5), Vector3(3.28, 1.95, 0)], "i": [Vector3(0.4, 1.9, 1.2), Vector3(-0.2, 2.2, -6)]}[k[0]]
			v = [door.transform * from[0], door.transform * from[1]]
			var wall := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(door.transform * Vector3(0, 2.6, 1.5), v[0]))
			if k[0] == "g" and not wall.is_empty():      # (a narrow way: as far back as there is air)
				v[0] = wall.position.lerp(door.transform * Vector3(0, 2.6, 1.5), 0.12)
		cam.global_position = v[0]
		cam.look_at(v[1])
		var at: Vector3 = v[0] + (v[1] - v[0]) * Vector3(1, 0, 1) * 0.35
		if lily:
			at = v[0] + ((v[1] - v[0]) * Vector3(1, 0, 1)).normalized() * 3.0
		var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 5, at.z), Vector3(at.x, -4, at.z)))
		who.visible = args.size() > 3 and args[3] == "who" and not hit.is_empty()
		if who.visible:
			who.position = hit.position + Vector3.UP * 0.9
		if lily and not hit.is_empty():
			lily.global_position = hit.position
			lily.rotation.y = atan2(at.x - cam.position.x, at.z - cam.position.z)
			cam.global_position.y = hit.position.y + 1.5
			cam.look_at(hit.position + Vector3.UP * 1.1)
		for h: float in hours:
			WorldTime.set_time(2, h)
			for i in 5:
				await process_frame
			RenderingServer.force_draw(false)
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg(args[0] + ("/%s.jpg" % k if hours.size() == 1 else "/%s_%s.jpg" % [k, h]), 0.92)
		print(k)
	OS.kill(OS.get_process_id())

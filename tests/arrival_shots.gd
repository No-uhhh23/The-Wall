extends SceneTree
## The first look out of a gate beyond the Wall, in the renderer players use, with the light, air and
## finishing pass of play: ground, Wall, trees, grass, stones and the gate, but no towns, castles or mobs
## (the whole land does not fit in the cloud's memory in Vulkan). About a minute to the first picture.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json LOAD_PACE=0 xvfb-run -a godot --rendering-driver vulkan \
##     --audio-driver Dummy --path . --script res://tests/arrival_shots.gd -- --gate=amber_meadow --hours=17.3,12 --out=/tmp/arrive
##   --views=out,down,on,back,side   ahead over your shoulder; down at the court; 45 m along; back at the gate; along the crag
##                   walk: a third of the way to the greatest sight, looking at it
##   --size=960x540
##   --serve=DIR   stays open: reads DIR/jobs.txt, one a line, and writes DIR/done:
##                 shoot NAME VIEW HOUR | at NAME X,Z,UP,YAW,PITCH HOUR | gate SPAWN (moves there) | shader res://... (reads it again) | run /tmp/x.gd (its static run(tree)) | quit
class Land extends Node3D:
	var gen; var player; var terrain; var rim_land; var scatter; var spawns_root; var ready_to_play := true

const Sights := preload("res://scripts/beyond/gate_sights.gd")

var who: CharacterLook
var args := {"gate": "amber_meadow", "hours": "17.3", "out": "/tmp/arrive", "views": "out,down,on,back", "size": "960x540"}
var land: Land
var cam: Camera3D
var air: BeyondAtmosphere
var cover: Node      # loaded late: its scripts name autoloads, which are not there yet when this one is read
var wall: TheWall
var marker: Marker3D
var _t: BeyondTerrain
var _hour := -1.0
var _pieces := []
var _goal := Vector3.INF      # the greatest sight before this gate


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			args[a.trim_prefix("--").get_slice("=", 0)] = a.substr(a.find("=") + 1)
	go.call_deferred()


func go() -> void:
	var px: PackedStringArray = args.size.split("x")
	root.size = Vector2i(int(px[0]), int(px[1]))
	root.disable_3d = true
	DirAccess.make_dir_recursive_absolute(args.out)
	land = Land.new()
	land.name = "Beyond"
	land.gen = BeyondWorldGen.new()
	land.gen.load_or_generate()
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	land.add_child(we)
	land.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var p := Node3D.new()
	land.player = p
	land.add_child(p)
	root.add_child(land)
	current_scene = land
	var t := BeyondTerrain.new()
	t.material = load("res://art/materials/terrain_beyond.tres")
	land.add_child(t)
	await t.setup(land.gen)
	var rim := BeyondRimLand.new()
	land.add_child(rim)
	await rim.setup(t)
	rim.viewer = p
	t.viewer = p
	land.terrain = t
	land.rim_land = rim
	var lakes := MeshInstance3D.new()
	lakes.name = "Water"
	lakes.mesh = BeyondRimLand.water_mesh(land.gen.rim)
	lakes.material_override = load("res://art/materials/water_lake.tres")
	land.add_child(lakes)
	wall = TheWall.attach_back(land, land.gen)
	wall.finish_now()
	_t = t
	# The trails as they are stored, and the ways inside the sights.
	const Trails := preload("res://scripts/beyond/beyond_trails.gd")
	Trails._mask = Trails.draw_mask(Trails.load_stored().get("edges", []))
	Trails.wear_sight_paths(land.gen, Trails._mask)
	var worn := Image.create_from_data(Trails.MASK_N, Trails.MASK_NZ, false, Image.FORMAT_RG8, Trails._mask)
	worn.generate_mipmaps()
	(t.material as ShaderMaterial).set_shader_parameter("trail_mask", ImageTexture.create_from_image(worn))
	(t.material as ShaderMaterial).set_shader_parameter("trail_strength", 1.0)
	await stand_at(StringName(args.gate))
	DayNight.attach(land)
	air = BeyondAtmosphere.attach(land)
	cam = Camera3D.new()
	cam.far = 6000.0
	cam.fov = 70.0
	land.add_child(cam)
	cam.make_current()
	ArtStyle.add_post(cam)
	print("ARRIVE built %.0f s" % (Time.get_ticks_msec() / 1000.0))
	for hour: String in args.hours.split(","):
		for v: String in args.views.split(","):
			await shoot("%s_%s_%s" % [args.gate, v, hour], v, float(hour))
	if args.has("serve"):
		await _serve(args.serve)
	OS.kill(OS.get_process_id())


## Builds the gate and what grows round it, and clears away the gate before.
func stand_at(spawn: StringName) -> void:
	for old in [marker, land.scatter, cover, land.get_node_or_null("Sights")]:
		if old:
			old.free()
	args.gate = String(spawn)
	_hour = -1.0      # the sky of another land: its light has to be worked out anew
	marker = Marker3D.new()
	marker.name = String(spawn)
	marker.position = land.gen.arrivals[spawn][0]
	marker.rotation.y = land.gen.arrivals[spawn][1]
	land.add_child(marker)
	land.player.position = marker.position
	var arch := BeyondArch.new()
	arch.position = Vector3(0, 0, BeyondWorldGen.GATE_BACK)
	arch.rotation.y = PI
	marker.add_child(arch)
	await arch.build(spawn, land.gen, _t.material)
	var clear := [[Vector2(marker.position.x, marker.position.z), 30.0, 0.1]]
	var court: Vector3 = marker.transform * Vector3(0, 0, BeyondWorldGen.GATE_BACK)
	clear.append([Vector2(court.x, court.z), 12.2, 12.2])
	# Trails and landmarks are not here, and both push the sights about: --plan=FILE has where the game put them
	# (FileAccess.store_var of the land's _sights).
	var ahead := {spawn: FileAccess.open(args.plan, FileAccess.READ).get_var()[spawn] if args.has("plan") else Sights.plan(spawn, land.gen, [])}
	clear.append_array(Sights.clearings(ahead, land.gen))
	_goal = Vector3.INF
	_pieces = ahead[spawn]
	if args.has("elder") and spawn == &"deepwood_hollow":      # the Elder Tree: --elder=FILE, [its transform] from the game
		var tree := Node3D.new()
		tree.name = "ElderTree"
		marker.add_child(tree)
		tree.global_transform = FileAccess.open(args.elder, FileAccess.READ).get_var()[0]
		await BeyondSites.build(tree, land.gen, "elder_tree", BeyondWorldGen.SEED + 7919 * (BeyondLandmarks.SITES.keys().find("The Elder Tree") + 1))
		_pieces = _pieces + [["elder_tree", tree.global_transform, 40.0]]
	var most := 0.0
	for piece: Array in ahead[spawn]:
		if float(piece[2]) > most and piece[1].origin.distance_to(marker.position) < 250.0:
			most = piece[2]
			_goal = piece[1].origin + Vector3.UP * most * 0.8
	if Sights.OWN.has(spawn):      # its giant always comes first
		_goal = ahead[spawn][0][1].origin + Vector3.UP * (ahead[spawn][0][1].basis.x.length() if ahead[spawn][0][0] in Sights.GIANTS else 26.0)
	var sight := Sights.new()
	sight.name = "Sights"
	land.add_child(sight)
	await sight.raise(ahead[spawn], ShaftGate.region_for_spawn(spawn), land.gen, spawn)
	for piece: Array in ahead[spawn]:
		print("SIGHT %s %.0f m off" % [piece[0], piece[1].origin.distance_to(marker.position)])
	var things: Node3D = load("res://scripts/beyond/beyond_scatter.gd").new()
	things.name = "Scatter"
	land.add_child(things)
	land.scatter = things
	await things.build(land.gen, clear + Sights.openings(ahead, land.gen), marker.position)
	cover = load("res://scripts/beyond/beyond_groundcover.gd").attach(land, clear)


func ground(x: float, z: float) -> float:
	return maxf(land.gen.height_at(x, z), 0.0)


func shoot(nm: String, view: String, hour: float) -> void:
	var ahead := -marker.global_basis.z
	var at := marker.global_position
	var look := ahead.rotated(Vector3.UP, Sights.turn_to(_pieces, at + ahead * 14.0, marker.global_rotation.y)) + Vector3.UP * Sights.first_look(StringName(args.gate))      # as the player's own camera stands
	var stand := at + ahead * 14.0      # beyond.gd _place_player
	stand.y = land.gen.height_at(stand.x, stand.z)
	var eye := stand + Vector3.UP * 1.68 - look * 5.0
	var to := eye + look * 10.0
	if who == null:      # the traveller stands before the camera, as in the game
		who = CharacterLook.new()
		who.class_id = "shadow"
		land.add_child(who)
	who.visible = view in ["out", "walk"]
	who.global_position = stand
	who.global_basis = Basis.looking_at(Vector3(look.x, 0, look.z))
	match view:
		"down":
			eye += Vector3.UP * 1.2 - ahead * 0.6
			to = at + ahead * 1.6
		"on":
			eye = at + ahead * 45.0
			eye.y = ground(eye.x, eye.z) + 1.9
			to = eye + ahead.rotated(Vector3.UP, 0.5) * 10.0 + Vector3.DOWN * 0.4
		"walk":
			eye = at + ahead * 47.5 + ahead.cross(Vector3.UP) * 6.5 if args.gate == "glasswind_steppe" else at.lerp(_goal, 0.24 if args.gate == "mirefen_shallows" else 0.31)
			eye.y = ground(eye.x, eye.z) + 1.9
			to = _goal
			if args.gate != "glasswind_steppe":
				to.y = clampf(to.y, eye.y + eye.distance_to(to) * 0.10, eye.y + eye.distance_to(to) * 0.24)
			var on := ((_goal - eye) * Vector3(1, 0, 1)).normalized()
			var by := eye + on * 5.0 + on.cross(Vector3.UP) * -1.3
			by.y = ground(by.x, by.z)
			who.global_position = by
			who.global_basis = Basis.looking_at(on)
		"back":
			eye = at + ahead * 26.0
			eye.y = ground(eye.x, eye.z) + 2.2
			to = at + Vector3.UP * 6.0
		"gate":      # the gate itself, from the court's edge
			eye = at + ahead * 15.0 + ahead.cross(Vector3.UP) * 4.0
			eye.y = ground(eye.x, eye.z) + 1.9
			to = at - ahead * 7.0 + Vector3.UP * 8.0
		"keeper":
			eye = at + ahead * 1.5 + ahead.cross(Vector3.UP) * 3.0
			eye.y = at.y + 1.75
			to = at - ahead * 8.0 + ahead.cross(Vector3.UP) * 7.0 + Vector3.UP * 3.6
		"side":
			to = eye + ahead.rotated(Vector3.UP, -1.1) * 10.0
	await picture(nm, eye, to, hour)


func picture(nm: String, eye: Vector3, to: Vector3, hour: float) -> void:
	var t0 := Time.get_ticks_msec()
	WorldTime.set_time(5, hour)
	WorldTime.frozen = true
	land.player.position = Vector3(eye.x, ground(eye.x, eye.z), eye.z)
	cam.position = eye
	cam.look_at(to)
	air._target = air._mood_at(land.player.position)
	air._cur = air._target.duplicate(true)
	if land.rim_land.has_node("Homes"):
		land.rim_land.get_node("Homes").stand_all(land.player.position)
	for i in 4:
		await process_frame
	await land.terrain.refresh_now(land.player.position)
	await cover.refresh_now()
	wall.sync_with_scene()
	for kind in air._fx:      # embers, motes: as if they had been drifting for a while
		air._fx[kind].preprocess = air._fx[kind].lifetime
		air._fx[kind].restart()
	root.disable_3d = false
	var full: float = root.scaling_3d_scale
	if hour != _hour:      # the sky's light takes a few frames: drawn small, they cost little
		root.scaling_3d_scale = 0.3
		for i in 10:
			await process_frame
		root.scaling_3d_scale = full
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [args.out, nm], 0.92)
	print("ARRIVE %s %d draws %.1f s" % [nm, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), (Time.get_ticks_msec() - t0) / 1000.0])
	_hour = hour
	root.disable_3d = true


func _serve(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	while true:
		await create_timer(0.3).timeout
		if not FileAccess.file_exists(dir + "/jobs.txt"):
			continue
		var lines := FileAccess.get_file_as_string(dir + "/jobs.txt").split("\n", false)
		DirAccess.remove_absolute(dir + "/jobs.txt")
		for line in lines:
			var w := line.split(" ", false)
			match w[0]:
				"quit":
					return
				"shoot":
					await shoot(w[1], w[2], float(w[3]))
				"at":
					var n := w[2].split_floats(",")
					var eye := Vector3(n[0], ground(n[0], n[1]) + n[2], n[1])
					await picture(w[1], eye, eye - Basis.from_euler(Vector3(deg_to_rad(n[4]), deg_to_rad(n[3]), 0)).z * 10.0, float(w[3]))
				"gate":
					await stand_at(StringName(w[1]))
				"shader":
					var sh: Shader = load(w[1])
					sh.code = FileAccess.get_file_as_string(w[1])
				"run":
					var g := GDScript.new()
					g.source_code = FileAccess.get_file_as_string(w[1])
					if g.reload() == OK:
						await g.call("run", self)
		FileAccess.open(dir + "/done", FileAccess.WRITE).store_string("ok")

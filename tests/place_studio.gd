extends SceneTree
## Pictures of the outpost's places (scripts/outpost/town/places) on the town's own ground, without houses:
## about 20 s from start to the first picture, instead of a whole load of the town.
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 \
##     --path . --script res://tests/place_studio.gd -- --dir=<dir> --only=<place>[,<place>] [--grass] [--heights=x,z,step] "--view=name:x,y,z:x,y,z[:fov]"
## In a view y is above the ground. More of the town: --with=cliff,ruins,stream,districts

var town: TownBuilder


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	var dir := "user://studio"
	var only := PackedStringArray()
	var views := []
	var grass := false
	var with := PackedStringArray()
	var houses := PackedStringArray()      # built too; a view named House/x is in that house's own frame
	var level := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="): dir = a.substr(6)
		elif a.begins_with("--only="): only = a.substr(7).split(",")
		elif a.begins_with("--view="): views.append(a.substr(7).split(":"))
		elif a.begins_with("--with="): with = a.substr(7).split(",")
		elif a.begins_with("--heights="): level = a.substr(10)
		elif a.begins_with("--houses="): houses = a.substr(9).split(",")
		elif a == "--grass": grass = true
	DirAccess.make_dir_recursive_absolute(dir)
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	town = TownBuilder.new()
	world.add_child(town)
	var t0 := Time.get_ticks_msec()
	await town.lay_out([0.0])      # OutpostBuilder.FISSURE_X
	await town._build_ground()
	var frames := {}
	for s: Dictionary in town.standing_specs:
		if s.name in houses:
			var b: Dictionary = await TownBuilding.build(town, s)
			frames[s.name] = (b.node as Node3D).global_transform
	print("[studio] ground %d ms" % (Time.get_ticks_msec() - t0))
	if level != "":
		var q := level.split_floats(",")
		for j in range(-6, 7):
			var row := ""
			for i in range(-6, 7):
				row += "%6.2f" % town._gy(q[0] + i * q[2], q[1] + j * q[2])
			print("[heights] z %6.1f %s" % [q[1] + j * q[2], row])
	if "plan" in with:
		for b: Dictionary in town.buildings if "buildings" in town else []:
			print("[heights] house ", b.get("name", "?"), " ", b.get("at"), " yaw ", b.get("yaw"))
		for b: Dictionary in town.bridges:
			print("[heights] bridge ", b)
		for h: Array in town._houses:
			print("[heights] walls ", h)
	if "cliff" in with: await town._build_cliff_edge()
	if "ruins" in with: await town.Ruins.new().build(town, town.ground, town._hits_footprint)
	if "stream" in with: await town._build_stream()
	if "districts" in with: await town._build_districts()
	await town.Places.build(town, only)
	if grass:
		await town._build_grass()
		await town.Cobbles.lay(town, town.ground)
	await town._grow_plants()
	if "plots" in with:
		var plots := Node3D.new()
		plots.name = "Places"
		town.add_child(plots)
		for info: Dictionary in Homestead.PLOTS:
			var tm := TownMesh.new()
			tm.plants = []
			preload("res://scripts/housing/plot_stories.gd").draw(tm, info.id, info.at, town._gy)
			tm.commit(plots, info.id)
			TownProps.grow(plots, tm.plants)
	print("[studio] places %d ms" % (Time.get_ticks_msec() - t0))
	for mi: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
		if str(town.get_path_to(mi)).begins_with("Places") and mi.mesh and mi.name != "Shadow":
			var n := 0
			for s in mi.mesh.get_surface_count():
				n += mi.mesh.surface_get_array_len(s) / 3
			print("[size] %s: %d triangles, %d draws" % [mi.name, n, mi.mesh.get_surface_count()])
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	world.add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	we.environment = env
	world.add_child(we)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.make_current()
	for v: PackedStringArray in views:
		var a := v[1].split_floats(",")
		var b := v[2].split_floats(",")
		cam.fov = float(v[3]) if v.size() > 3 else 65.0
		cam.global_position = Vector3(a[0], town._gy(a[0], a[2]) + a[1], a[2])
		var own: PackedStringArray = v[0].split("/")
		if own.size() > 1:
			cam.global_position = frames[own[0]] * Vector3(a[0], a[1], a[2])
			cam.look_at(frames[own[0]] * Vector3(b[0], b[1], b[2]))
		else: cam.look_at(Vector3(b[0], town._gy(b[0], b[2]) + b[1], b[2]))
		await process_frame
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, v[0].replace("/", "_")], 0.9)
	print("[studio] done %d ms" % (Time.get_ticks_msec() - t0))
	OS.kill(OS.get_process_id())

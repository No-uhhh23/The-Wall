extends SceneTree
## Pictures of the outpost's places (scripts/outpost/town/places) on the town's own ground, without houses:
## about 20 s from start to the first picture, instead of a whole load of the town.
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 \
##     --path . --script res://tests/place_studio.gd -- --dir=<dir> --only=<place>[,<place>] [--grass] [--heights=x,z,step] "--view=name:x,y,z:x,y,z[:fov]"
## In a view y is above the ground. More of the town: --with=plaza,cliff,ruins,stream,districts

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
	var manor := ""      # with --with=plots: plot id, then how far it is built (0 to 9), then things on show: stormlee,9,full
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="): dir = a.substr(6)
		elif a.begins_with("--only="): only = a.substr(7).split(",")
		elif a.begins_with("--view="): views.append(a.substr(7).split(":"))
		elif a.begins_with("--with="): with = a.substr(7).split(",")
		elif a.begins_with("--heights="): level = a.substr(10)
		elif a.begins_with("--houses="): houses = a.substr(9).split(",")
		elif a == "--grass": grass = true
		elif a.begins_with("--manor="): manor = a.substr(8)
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
	if "plaza" in with:
		town.anim = TownAnim.new()
		town.add_child(town.anim)
		await town._build_plaza()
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
		var site := HomesteadSite.new()
		town.add_child(site)
		if manor != "":
			own(manor)
		await site.setup(town, null)
		if site.home:
			frames["Manor"] = site.home.global_transform
			print("[studio] manor %d ms" % (Time.get_ticks_msec() - t0))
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
		var eye := cam.global_position
		RenderingServer.global_shader_parameter_set(&"plant_viewer", Vector4(eye.x, eye.y, eye.z, 1.0))      # or the grass is drawn as from afar
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, v[0].replace("/", "_")], 0.9)
	print("[studio] done %d ms" % (Time.get_ticks_msec() - t0))
	OS.kill(OS.get_process_id())


## Owns a plot, built up to a stage: 0 the cottage, 1-4 rooms round the hall, 5 the second storey, 6-8 rooms
## upstairs. "work": the next step is being built.
static func own(what: String) -> void:
	var w := what.split(",")
	PlayerData.gold = 1000000
	for i in Homestead.PLOTS.size():
		if Homestead.PLOTS[i].id == w[0]:
			Homestead.buy(i)
	for k in int(w[1]) + (1 if "work" in w else 0):
		if k == 4:
			Homestead.order_upper()
		else:
			var slots := Homestead.free_slots()
			Homestead.order_room(Homestead.free_kinds()[0], slots[0])
		if k < int(w[1]):
			WorldTime.minutes = Homestead.ready_at() + 1.0
			Homestead.update()
	if not "full" in w:
		return
	for slot: String in Homestead.rooms():
		var r := Homestead.room(slot)
		r.chests = 3
		var ids := Array(ItemCatalog.all_ids()).filter(func(id: String) -> bool: return Homestead.fits(r.kind, id)) if r.kind != "relics" else LootCatalog.ITEMS.keys()
		if r.kind == "armor":
			var sets := {}
			for id in ids:
				var it := ItemCatalog.get_item(id)
				sets[it.set] = sets.get(it.set, []) + [String(id)]
			for k in mini(sets.size(), 20):
				r.shown[str(k)] = sets.values()[k]
		elif r.kind in ["weapons", "relics"]:
			for k in mini(ids.size(), 24):
				r.shown[str(k)] = [String(ids[(k * 7) % ids.size()])]

extends SceneTree
## The far view alone (ground, Wall, storm, sky, air) in the renderer players use, on a machine
## without a graphics card: about 12 s a picture after 30 s of building. Needs mesa-vulkan-drivers.
## The opengl3 renderer mixes colours written to FOG differently: never judge haze by it.
##   xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . --script res://tests/air_shots.gd -- --out=/tmp/air --v=name,x,z,up,yaw,pitch,hour ...
##   --place=halfwater   with that hand-made place (BeyondPlaces) standing there;  --use=N  and its Nth spot used, 9 seconds ago
class Land extends Node3D:
	var gen; var player; var ready_to_play := true
func _initialize(): go.call_deferred()
func go():
	root.size = Vector2i(800,450)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="): root.size = Vector2i(int(a.substr(7).split("x")[0]), int(a.substr(7).split("x")[1]))
	root.disable_3d = true
	var land := Land.new(); land.name = "Beyond"; land.gen = BeyondWorldGen.new(); land.gen.load_or_generate()
	var we := WorldEnvironment.new(); we.name = "WorldEnvironment"; we.environment = load("res://art/lighting/env_beyond_day.tres"); we.environment.ssao_enabled = false; land.add_child(we)
	land.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var p := Node3D.new(); land.player = p; land.add_child(p)
	root.add_child(land); current_scene = land
	var t := BeyondTerrain.new(); t.material = load("res://art/materials/terrain_beyond.tres"); land.add_child(t)
	await t.setup(land.gen)
	var rim := BeyondRimLand.new(); land.add_child(rim); await rim.setup(t); rim.viewer = p
	if "--north=1" in OS.get_cmdline_user_args():      # the northern square's ground and the wave, 40 s more
		await t.build_north()
	var lakes := MeshInstance3D.new(); lakes.mesh = BeyondRimLand.water_mesh(land.gen.rim); land.add_child(lakes)
	lakes.material_override = load("res://art/materials/water_lake.tres")
	var wall := TheWall.attach_back(land, land.gen)
	wall.finish_now()
	print("AIR wall ",Time.get_ticks_msec())
	var dn := DayNight.attach(land)
	var at := BeyondAtmosphere.attach(land)
	if "--north=1" in OS.get_cmdline_user_args(): load("res://scripts/beyond/unfallen/unfallen.gd").attach(land)
	var cam := Camera3D.new(); cam.far = 6000; cam.fov = 70; land.add_child(cam); cam.make_current()
	var shots := []
	var out := "/tmp/air"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--v="): shots.append(a.substr(4).split(","))
	var frames := 26          # --frames=8: quicker, for pictures at the same hour as the one before
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--frames="): frames = int(a.substr(9))
	var place: BeyondPlace
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--place="):
			var key := StringName(a.substr(8))
			var info: Dictionary = BeyondPlaces.PLACES[key]
			var on := Node3D.new(); on.position = Vector3(info.xz.x, land.gen.height_at(info.xz.x, info.xz.y), info.xz.y); on.rotation.y = info.yaw; land.add_child(on)
			place = await BeyondPlace.raise(load(BeyondPlaces.FOLDER + String(key) + ".gd"), key, on, land.gen, land)
			place.set_process(false)
			print("AIR place ", key, " ", place.find_children("*", "MeshInstance3D", true, false).map(func(m: MeshInstance3D) -> int: return m.mesh.get_faces().size() / 3).reduce(func(x: int, y: int) -> int: return x + y), " triangles, ", place.find_children("*", "OmniLight3D", true, false).size(), " lights")
		if a.begins_with("--use="):
			(place.find_children("*", "SecretSpot", true, false)[int(a.substr(6))] as SecretSpot).use()
	DirAccess.make_dir_recursive_absolute(out)
	for s in shots:
		var xz := Vector2(float(s[1]),float(s[2]))
		WorldTime.set_time(5,float(s[6]))
		p.position = Vector3(xz.x,land.gen.height_at(xz.x,xz.y),xz.y)
		if place:
			for i in 180: place.tick(0.05 if shots.find(s) == 0 else 0.0, 20.0)
		cam.position = p.position+Vector3(0,float(s[3]),0); cam.rotation_degrees = Vector3(float(s[5]),float(s[4]),0)
		at._target = at._mood_at(p.position); at._cur = at._target.duplicate(true)
		for k in at._fx: at._fx[k].visible = false
		if rim.has_node("Homes"): rim.get_node("Homes").stand_all(p.position)
		for i in 4: await process_frame
		wall.sync_with_scene()
		var last := Time.get_ticks_msec()
		root.disable_3d = false
		# radiance of the sky takes a few frames
		for i in frames if shots.find(s) > 0 and s[6] == shots[shots.find(s) - 1][6] else 26: await process_frame
		wall.sync_with_scene()
		for i in 2: await process_frame
		root.get_texture().get_image().save_jpg(out + "/%s.jpg" % s[0],0.92)
		root.disable_3d = true
		print("AIR ",s[0]," ",Time.get_ticks_msec()-last)
	OS.kill(OS.get_process_id())

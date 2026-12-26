extends SceneTree
## The far view alone (ground, Wall, storm, sky, air) in the renderer players use, on a machine
## without a graphics card: about 12 s a picture after 30 s of building. Needs mesa-vulkan-drivers.
## The opengl3 renderer mixes colours written to FOG differently: never judge haze by it.
##   xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . --script res://tests/air_shots.gd -- --out=/tmp/air --v=name,x,z,up,yaw,pitch,hour ...
##   --cover=1   with the grass, flowers and stones near you (stand 1.7 m up);  --scatter=1  and the trees and rocks (a minute more the first time)
##   --film=name:id*n:x:z:yaw:far:hour[:come[:gap[:up]]]   a strip of six moments of a pack living there: the camera stands `far` m
##       from it, looking along yaw; from the third moment on you stand `come` m from the first of them (0: you stay away)
##   --place=halfwater   with that hand-made place (BeyondPlaces) standing there;  --use=N  and its Nth spot used, 9 seconds ago
class Land extends Node3D:
	var gen; var player; var terrain; var rim_land; var scatter; var ready_to_play := true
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
	land.terrain = t; land.rim_land = rim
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
	var cover: BeyondGroundCover
	if "--cover=1" in OS.get_cmdline_user_args():
		if "--scatter=1" in OS.get_cmdline_user_args():
			var things := BeyondScatter.new(); things.name = "Scatter"; land.add_child(things); land.scatter = things
			await things.build(land.gen, [], Vector3(float(shots[0][1]), 0, float(shots[0][2])))
		cover = BeyondGroundCover.attach(land)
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
		if cover:
			t.viewer = p
			await t.refresh_now(p.position)      # fine ground under the grass
			await cover.refresh_now()
		wall.sync_with_scene()
		var last := Time.get_ticks_msec()
		root.disable_3d = false
		# radiance of the sky takes a few frames
		for i in frames if shots.find(s) > 0 and s[6] == shots[shots.find(s) - 1][6] else (12 if cover else 26): await process_frame
		wall.sync_with_scene()
		for i in 2: await process_frame
		root.get_texture().get_image().save_jpg(out + "/%s.jpg" % s[0],0.92)
		if cover: print("AIR cost ", s[0], " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		root.disable_3d = true
		print("AIR ",s[0]," ",Time.get_ticks_msec()-last)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--film="):
			p.add_to_group("players")
			await _film(land, p, cam, at, a.substr(7).split(":"), out)
	OS.kill(OS.get_process_id())


func _film(land: Land, p: Node3D, cam: Camera3D, air: Node, f: PackedStringArray, out: String) -> void:
	var gen: BeyondWorldGen = land.gen
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	WorldTime.set_time(5, float(f[6]))
	var xz := Vector2(float(f[2]), float(f[3]))
	var pack: Array = []
	var what := f[1].split("*")
	var band: Array = []      # "band The Dry Sailors*5": that warband on the march, slantwise toward the camera
	if what[0].begins_with("band "):
		for l: String in load("res://scripts/mobs/mob_squads.gd").ROUND_BANDS:
			for b: Array in load("res://scripts/mobs/mob_squads.gd").ROUND_BANDS[l]:
				if b[0] == what[0].substr(5): band = b
	for i in int(what[1]):
		var m := Mob.create(StringName(what[0] if band.is_empty() else band[1] if i == 0 else band[2][i % (band[2] as Array).size()]), 20)
		var q := xz + Vector2.from_angle(TAU * i / int(what[1])) * (3.0 + int(what[1]))
		m.ground_height = gen.height_at
		m.position = Vector3(q.x, gen.height_at(q.x, q.y) + 0.3 + float(MobCatalog.MOBS[m.mob_id].get("hover", 0.0)), q.y)
		m.home = Vector3(xz.x, gen.height_at(xz.x, xz.y), xz.y)
		pack.append(m)
	p.position = Vector3(xz.x, 500.0, xz.y)      # nobody there yet
	if band.is_empty():
		RimLife.settle(gen, pack, xz, rng)
	var walk := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(float(f[4]) - 62.0))
	for i in pack.size() if not band.is_empty() else 0:
		var q := Vector3(xz.x, 0, xz.y) - walk * (ceilf(i * 0.5) * 2.7 + 14.0) + walk.cross(Vector3.UP) * (0.0 if i == 0 else 1.3 if i % 2 else -1.3)
		(pack[i] as Mob).position = Vector3(q.x, gen.height_at(q.x, q.z) + 0.3 + float(MobCatalog.MOBS[pack[i].mob_id].get("hover", 0.0)), q.z)
		(pack[i] as Mob).home = q
	var floor_ := StaticBody3D.new()      # the ground under them (these pictures have none to stand on)
	var shape := ConcavePolygonShape3D.new()
	var faces := PackedVector3Array()
	var c0: Vector3 = (pack[0] as Mob).position.snapped(Vector3(2, 0, 2))
	for i in range(-45, 45):
		for j in range(-45, 45):
			var q: Array = [Vector2(i, j), Vector2(i + 1, j), Vector2(i, j + 1), Vector2(i + 1, j + 1)].map(func(k: Vector2) -> Vector3:
				var w := Vector2(c0.x, c0.z) + k * 2.0
				return Vector3(w.x, gen.height_at(w.x, w.y), w.y))
			faces.append_array(PackedVector3Array([q[0], q[1], q[2], q[1], q[3], q[2]]))
	shape.set_faces(faces)
	shape.backface_collision = true
	var cs := CollisionShape3D.new(); cs.shape = shape; floor_.add_child(cs); land.add_child(floor_)
	for m: Mob in pack:
		land.add_child(m)
		m._plate.scale = Vector3.ONE * 0.001      # no name for the judge to read
	for i in pack.size() if not band.is_empty() else 0:
		var m: Mob = pack[i]
		m.set_meta("from", m.position)
		if i == 0: await BandBanner.raise(m, band[0], Color(String(band[4])))
	var yaw := float(f[4])
	var far := float(f[5])
	var come := float(f[7]) if f.size() > 7 else 0.0
	var gap := float(f[8]) if f.size() > 8 else 0.8
	var up := float(f[9]) if f.size() > 9 else 2.2
	var cell := root.size
	var sheet := Image.create(cell.x * 3, cell.y * 2, false, Image.FORMAT_RGB8)
	if land.find_child("Homes", true, false): land.find_child("Homes", true, false).stand_all(Vector3(xz.x, 0, xz.y))
	var step := func(sec: float) -> void:
		for i in int(sec * 30.0):
			for m in pack:
				if is_instance_valid(m) and m.has_meta("from"):      # as MobSquads leads them: a point that walks on
					m.set_meta("from", m.get_meta("from") + walk * 1.7 / 30.0)
					m.march = m.get_meta("from")
					m.home = m.march
			await process_frame
	var beside := f[4].begins_with("side")      # a herd at the water, from the side and a little from the lake
	if beside:
		for m: Mob in pack: m.get_node("Habits")._pasture_t = 0.0
		for i in 70:
			await step.call(1.0)
			if pack[-1].get_node("Habits").mode == MobHabits.Mode.DRINKS: break
		await step.call(14.0)
	await step.call(10.0)
	var mid := Vector3.ZERO
	for m: Mob in pack: mid += m.global_position / pack.size()
	var back := Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw)))
	if beside:
		var to_lake: Vector3 = pack[-1].get_node("Habits")._look
		back = (to_lake.cross(Vector3.UP) * (-1.0 if f[4] == "side2" else 1.0) + to_lake * 0.75).normalized()
	cam.position = mid + back * far
	cam.position.y = maxf(gen.height_at(cam.position.x, cam.position.z), 0.0) + up
	cam.fov = 45.0
	cam.look_at(Vector3(mid.x, mid.y + 0.8, mid.z))
	air._target = air._mood_at(cam.position); air._cur = air._target.duplicate(true)
	for k in air._fx: air._fx[k].visible = false
	var you: MeshInstance3D
	for i in 6:
		if i == 2 and come > 0.0:
			var b: Vector3 = (pack[0] as Mob).global_position
			var side := back.rotated(Vector3.UP, 1.1)
			p.position = Vector3(b.x + side.x * come, 0, b.z + side.z * come); p.position.y = gen.height_at(p.position.x, p.position.z)
			you = MeshInstance3D.new(); var c := CapsuleMesh.new(); c.radius = 0.26; c.height = 1.8; you.mesh = c; you.material_override = ArtStyle.toon(Color(0.2, 0.34, 0.6)); land.add_child(you); you.position = p.position + Vector3(0, 0.9, 0)
		if i: await step.call(gap)
		root.disable_3d = false
		var still := pack.filter(func(m) -> bool: return is_instance_valid(m))
		for m: Mob in still: m.process_mode = Node.PROCESS_MODE_DISABLED      # it holds its breath while the light settles
		for k in 24 if i == 0 else 4: await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, cell), Vector2i(i % 3, i / 3) * cell)
		root.disable_3d = true
		for m: Mob in still: m.process_mode = Node.PROCESS_MODE_INHERIT
	sheet.save_jpg(out + "/%s.jpg" % f[0], 0.9)
	print("AIR film ", f[0], " ", pack.map(func(m) -> String: return "%s %s" % [m.state, m.global_position.snapped(Vector3.ONE)] if is_instance_valid(m) else "gone"))
	if you: you.queue_free()
	floor_.queue_free()
	for m in pack:
		if is_instance_valid(m): m.queue_free()

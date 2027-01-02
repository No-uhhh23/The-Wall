extends SceneTree
## Pictures of one hand-made place (scripts/beyond/places/) or hidden mount's lair on an empty flat, in
## well under a minute. In the real land: tests/look.gd --scene=beyond.
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/place_shots.gd -- --place=wreck_field --out=/tmp/w/p --biome=11 \
##     --view=name:eye_x,eye_y,eye_z,at_x,at_y,at_z[,hour[,seconds[,use]]] ...
## All in the place's own metres (y above the ground). `seconds` runs the place
## `--level=1` counts y from the place's middle, not from the ground under each point.
## `--real=1` takes the true ground of the place's site (a few seconds longer).
## first; `use` = 1 presses its first E spot before that.

class Lawn extends RefCounted:
	var b := 0
	var real: BeyondWorldGen = null      # --real=1: the true ground at the place's own site
	var off := Vector2.ZERO
	func height_at(x: float, z: float) -> float: return real.height_at(x + off.x, z + off.y) if real else 20.0 + sin(x * 0.05) * 0.25 + cos(z * 0.043) * 0.3
	func biome_at(_x: float, _z: float) -> int: return b
	func normal_at(_x: float, _z: float) -> Vector3: return Vector3.UP


var args := {"out": "/tmp/places", "biome": "0", "place": "wreck_field", "ground": "6a6660"}
var views: Array = []
var scene: Node
var cam := Camera3D.new()
var you := Node3D.new()
var ground := StandardMaterial3D.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv[0] == "view":
			views.append(kv[1])
		else:
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(args.out)
	root.size = Vector2i(1280, 720) if not args.has("small") else Vector2i(800, 450)
	RenderingServer.render_loop_enabled = false
	OS.low_processor_usage_mode_sleep_usec = 0
	cam.far = 6000.0
	cam.fov = 62.0
	WorldTime.set_time(2, 12.0)
	WorldTime.frozen = true
	ground.albedo_color = Color(args.ground)
	ground.roughness = 0.95
	_lawn()
	scene.add_child(cam)
	scene.add_child(you)
	cam.current = true
	var at := Node3D.new()
	scene.add_child(at)
	at.position = Vector3(0, scene.gen.height_at(0, 0), 0)
	if args.has("real"):
		at.rotation.y = float(BeyondPlaces.PLACES[StringName(args.place)].yaw)
		var sea := MeshInstance3D.new()
		var flat := PlaneMesh.new()
		flat.size = Vector2.ONE * 1200.0
		sea.mesh = flat
		var blue := StandardMaterial3D.new()
		blue.albedo_color = Color(0.10, 0.22, 0.27)
		blue.roughness = 0.2
		sea.material_override = blue
		scene.add_child(sea)
	var t0 := Time.get_ticks_msec()
	var p := await BeyondPlace.raise(load(HiddenMounts.LAIR if HiddenMounts.LAIRS.has(StringName(args.place)) else BeyondPlaces.FOLDER + str(args.place) + ".gd"), StringName(args.place), at, scene.gen, scene)
	p.set_process(false)
	var tris := 0
	var heavy := []
	for mi: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
		if not mi.mesh is ArrayMesh:
			continue
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var n: int = (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] != null else arr[Mesh.ARRAY_VERTEX].size()) / 3
			tris += n
			heavy.append([n, mi.name, mi.mesh.surface_get_name(s)])
	print("BUILT ", args.place, " in ", Time.get_ticks_msec() - t0, " ms, ", tris / 1000, "k triangles")
	heavy.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("HEAVY ", heavy.slice(0, 8))
	views.push_front(views[0])      # (the first picture draws with the camera of the frame before)
	for v: String in views:
		var parts := v.split(":")
		var n := Array(parts[1].split(",")).map(func(q: String) -> float: return float(q))
		WorldTime.set_time(2, n[6] if n.size() > 6 else 12.0)
		var eye := Vector3(n[0], n[1] + (0.0 if args.has("level") else p.g(n[0], n[2])), n[2])
		var to := Vector3(n[3], n[4] + (0.0 if args.has("level") else p.g(n[3], n[5])), n[5])
		you.global_position = p.to_global(Vector3(eye.x, p.g(eye.x, eye.z), eye.z))
		cam.global_position = p.to_global(eye)
		cam.look_at(p.to_global(to))
		if n.size() > 8 and n[8] > 0.0:
			for s: SecretSpot in p.find_children("*", "SecretSpot", true, false):
				s.use()
				break
		if parts.size() > 2:
			p.call("show_as", parts[2])      # a pose it knows
		for i in int((n[7] if n.size() > 7 else 0.4) * 30.0):
			p.tick(1.0 / 30.0, Vector2(eye.x, eye.z).length())
		for i in 4:
			await process_frame
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [args.out, parts[0]], 0.9)
		print("SAVED ", parts[0])
	OS.kill(OS.get_process_id())


## Just enough of a world for a wonder to stand in.
func _lawn() -> void:
	var gen := Lawn.new()
	gen.b = int(args.biome)
	var cell := 8.0
	if args.has("real"):
		gen.real = BeyondWorldGen.new()
		gen.real.generate()
		gen.off = BeyondPlaces.PLACES[StringName(args.place)].xz
		gen.b = gen.real.biome_at(gen.off.x, gen.off.y)
		cell = 4.0
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar gen\nvar player\nvar ready_to_play := true\nvar wonders\n"
	s.reload()
	scene = s.new()
	scene.gen = gen
	root.add_child(scene)
	current_scene = scene
	scene.player = you
	var we := WorldEnvironment.new()
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	scene.add_child(we)
	var sun: Node3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	scene.add_child(sun)
	DayNight.attach(scene)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 101:
		for i in 101:
			var x := (i - 50) * cell
			var z := (j - 50) * cell
			st.set_uv(Vector2(x, z) * 0.1)
			st.add_vertex(Vector3(x, gen.height_at(x, z), z))
	for j in 100:
		for i in 100:
			var a := j * 101 + i
			for q: int in [a, a + 1, a + 101, a + 1, a + 102, a + 101]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = ground
	scene.add_child(mi)

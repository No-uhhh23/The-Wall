extends SceneTree
## Pictures of every built thing in the land beyond, in one run: landmarks,
## small places, one of each trail prop, hidden places and chests, far-side
## gates and the scattered region pieces. Draws only the frames it saves, so
## it is quick on a software renderer (the land takes a few minutes to load).
##   LOAD_PACE=0 xvfb-run godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/beyond_survey.gd -- --no-mobs --no-mount --out=/tmp/survey [--only=structures,scatter:VENT] [--hour=23]
## Sets: landmarks structures secrets stashes gates trailprops scatter. A set may
## name one thing after a colon (part of its name or kind).

var scene: Node
var gen: BeyondWorldGen
var cam: Camera3D
var out := "user://survey"
var sun_side := Vector3(0.5, 0, 1)
var hour := -1.0


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1280, 720)
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
		elif a.begins_with("--hour="):
			hour = float(a.substr(7))
	DirAccess.make_dir_recursive_absolute(out)
	var t0 := Time.get_ticks_msec()
	scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	print("world ready in ", (Time.get_ticks_msec() - t0) / 1000.0, " s")
	gen = scene.gen
	for i in 20:
		await process_frame
	scene.player.get_node("PlayerController").set_physics_process(false)
	scene.player.set_physics_process(false)
	scene.player.visible = false
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	for v in root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	cam = Camera3D.new()
	cam.far = 6000.0
	cam.fov = 60.0
	scene.add_child(cam)
	cam.current = true
	scene.terrain.viewer = cam
	if only.is_empty():
		only = ["scatter", "structures", "gates", "trailprops", "landmarks", "stashes", "secrets"]
	for o in only:
		var bits := o.split(":")
		await call("_" + bits[0], bits[1] if bits.size() > 1 else "")
	print("done in ", (Time.get_ticks_msec() - t0) / 1000.0, " s")
	OS.kill(OS.get_process_id())


func _wanted(want: String, name: String) -> bool:
	return want == "" or name.contains(want)


func _shot(name: String, eye: Vector3, at: Vector3, lift := 1.7) -> void:
	eye.y = maxf(eye.y, gen.height_at(eye.x, eye.z) + lift)
	scene.player.global_position = Vector3(eye.x, gen.height_at(eye.x, eye.z) + 1.0, eye.z)
	cam.global_position = eye
	cam.look_at(at)
	await scene.terrain.refresh_now(eye)
	for i in 45:   # grass cells and plant detail fill in a cell per frame
		if hour >= 0.0:
			WorldTime.set_time(2, hour)
		await process_frame
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name.validate_filename().replace(" ", "")], 0.88)
	print("saved %s  %d draws  %.2f M triangles" % [name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6])


## Two views of a node: from its front (local -Z) and from behind a corner.
func _around(name: String, n: Node3D, r: float, h: float, views := 2) -> void:
	var xf := n.global_transform.orthonormalized()
	for v in views:
		var a: float = [-0.45, 2.0][v]
		var eye := xf * (Vector3(sin(a), 0, -cos(a)) * r)
		eye.y = gen.height_at(eye.x, eye.z) + 2.2 + h * 0.15
		await _shot("%s_%d" % [name, v], eye, n.global_position + Vector3(0, h * 0.4, 0))


func _structures(want: String) -> void:
	var seen := {}
	for n: Node3D in scene.get_node("Structures").get_children():
		var kind: String = n.get_meta("poi_kind")
		if want != "" and not _wanted(want, kind + n.name):
			continue
		if want == "" and seen.get(kind, 0) >= 1:
			continue
		seen[kind] = seen.get(kind, 0) + 1
		await _around("struct_%s_%s" % [kind, n.name], n, float(n.get_meta("poi_radius")) * 1.05, 6.0)


func _landmarks(want: String) -> void:
	for l: Node3D in scene.landmarks.get_children():
		if want != "" and not _wanted(want, l.name):
			continue
		var kind: String = l.get_meta("landmark_kind", "isle")
		if kind == "isle":
			if want != "" or String(l.name).ends_with("1"):
				await _shot("land_%s" % l.name, l.global_position + Vector3(90, -10, 60), l.global_position - Vector3(0, 15, 0))
			continue
		var r: float = {"castle": 120.0, "beacon": 60.0, "arch": 75.0, "circle": 24.0, "ribs": 75.0, "elder_tree": 70.0}.get(kind, 46.0)
		await _around("land_%s" % l.name, l, r, {"castle": 60.0, "beacon": 60.0, "arch": 60.0, "elder_tree": 50.0}.get(kind, 14.0))


func _gates(want: String) -> void:
	for m: Node3D in scene.spawns_root.get_children():
		if want == "" and m.get_index() % 4 != 0 or not _wanted(want, m.name):
			continue
		if not m.has_node("WayBack"):
			await scene._make_way_back(m)
		await _around("gate_%s" % m.name, m.get_node("WayBack"), 26.0, 12.0)


func _secrets(want: String) -> void:
	var seen := {}
	for p: SecretPlace in root.get_node("Secrets").places:
		var id := String(p.def.id)
		var form := "%s_%s" % [p.def.form, p.def.get("seal", "")]
		if (want == "" and seen.has(form)) or not _wanted(want, id + form):
			continue
		seen[form] = true
		var xf := p.global_transform
		await _shot("secret_%s_%s_out" % [p.def.form, id], xf * Vector3(8, 5, 20), xf * Vector3(0, 2.5, 3))
		if p.def.form in ["grotto", "vault"]:
			await _shot("secret_%s_%s_front" % [p.def.form, id], xf * Vector3(-1.0, 2.5, 15), xf * Vector3(0, 2.5, 8))
			cam.global_position = xf * Vector3(0, 1.9, 4)
			cam.look_at(xf * Vector3(0, 1.3, -6.5))
			for i in 10:
				await process_frame
			RenderingServer.force_draw(false)
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/secret_%s_%s_in.jpg" % [out, p.def.form, id], 0.88)


func _stashes(want: String) -> void:
	var st: Node3D = root.get_node("Secrets").stashes
	var seen := {}
	for s: Dictionary in st.stashes:
		var kind := str(s.get("kind", ""))
		if seen.has(kind) or not _wanted(want, kind):
			continue
		seen[kind] = true
		var n := st.get_node_or_null("Stash_" + String(s.key)) as Node3D
		if n:
			await _around("stash_%s" % kind, n, 9.0, 2.0)


func _trailprops(want: String) -> void:
	var props: Node3D = scene.trails.find_child("Props", true, false)
	if props == null:
		for c in scene.trails.get_children():
			if c.has_method("update_near"):
				props = c
	if props == null:
		print("no trail props node")
		return
	var seen := {}
	for i in props.props.size():
		var it: Dictionary = props.props[i]
		var kind := str(it.get("kind", ""))
		if seen.has(kind) or not _wanted(want, kind):
			continue
		seen[kind] = true
		var n: Node3D = props._built[i] if props._built.has(i) else props._build(i)
		await process_frame
		await _around("trail_%s" % kind, n, {"bridge": 20.0, "camp": 11.0, "ford": 14.0}.get(kind, 6.0), 2.0)


func _scatter(want: String) -> void:
	for kind: String in ["VENT", "HOODOO", "GLASSTREE", "SUCCULENT", "POOL", "ICE", "BONES", "BASALT", "SPIRE", "OBSIDIAN", "SHARD", "CRYSTAL", "LOG", "OUTCROP", "BOULDER"]:
		if want != "" and want != kind:
			continue
		var best := Transform3D()
		var best_d := INF
		var count := 0
		for mmi in scene.scatter.get_children():
			if not mmi is MultiMeshInstance3D or not ("_%s_" % kind.replace("ICE", "POOL")) in String(mmi.name):
				continue
			var mm: MultiMesh = mmi.multimesh
			for i in mm.instance_count:
				var xf: Transform3D = mm.get_instance_transform(i)
				var b := gen.biome_at(xf.origin.x, xf.origin.z)
				if kind in ["ICE", "POOL"] and (b == BeyondWorldGen.Biome.FROSTPEAKS) != (kind == "ICE"):
					continue
				count += 1
				var d := xf.origin.length() * 0.01 + i * 0.001 + (1.0 - gen.normal_at(xf.origin.x, xf.origin.z).y) * 500.0
				for k in 6:
					var a := k * TAU / 6.0
					if gen.biome_at(xf.origin.x + cos(a) * 150.0, xf.origin.z + sin(a) * 150.0) != b:
						d += 1000.0
				if d < best_d:
					best_d = d
					best = xf
		print("%d of %s" % [count, kind])
		if best_d == INF:
			continue
		var r: float = {"HOODOO": 30.0, "SUCCULENT": 7.0, "SPIRE": 45.0, "BONES": 20.0, "OBSIDIAN": 22.0, "SHARD": 24.0, "LOG": 7.0, "BOULDER": 9.0}.get(kind, 16.0)
		for v in 2:
			var a := 0.6 + v * 2.3
			var eye := best.origin + Vector3(cos(a), 0, sin(a)) * r
			eye.y = gen.height_at(eye.x, eye.z) + 1.8 + r * 0.12
			await _shot("scatter_%s_%d" % [kind, v], eye, best.origin + Vector3.UP * r * 0.15)

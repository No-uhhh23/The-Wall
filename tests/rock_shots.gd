extends SceneTree
## Loose stones, boulders, outcrops and columns of the land beyond, one ground
## picture per region (from a player's eye height) and close views per kind.
## Run (opengl3 + xvfb in the cloud, about 2 min):
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/rock_shots.gd -- --no-mobs --no-mount --no-loot --out=/tmp/r \
##     [--regions=5,3] [--kinds=BASALT,BOULDER,OUTCROP,SPIRE] [--hour=12]

const DIST := {"BASALT": 11.0, "BOULDER": 15.0, "OUTCROP": 14.0, "SPIRE": 40.0}

var out_dir := "/tmp/rocks"
var scene: Node
var cam: Camera3D
var sun_way := Vector3(0.8, 0, 0.6)   # level, the way the light travels: lit sides face us


func _initialize() -> void:
	var regions: Array = range(8)
	var kinds: Array = DIST.keys()
	var hour := 12.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--regions="):
			regions = Array(a.substr(10).split(",", false)).map(func(s): return int(s))
		elif a.begins_with("--kinds="):
			kinds = Array(a.substr(8).split(",", false))
		elif a.begins_with("--hour="):
			hour = float(a.substr(7))
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	RenderingServer.render_loop_enabled = false
	scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	print("ready ", Time.get_ticks_msec())
	var clock := root.get_node_or_null("GameClock")
	if clock and clock.has_method("set_time"):
		clock.set_time(hour)
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var p: Node3D = scene.player
	p.get_node("PlayerController").set_physics_process(false)
	p.set_physics_process(false)
	p.visible = false
	cam = Camera3D.new()
	cam.far = 6000.0
	cam.fov = 60.0
	scene.add_child(cam)
	cam.current = true
	var gen: BeyondWorldGen = scene.gen
	for l: DirectionalLight3D in root.find_children("*", "DirectionalLight3D", true, false):
		if l.visible and l.light_energy > 0.3:
			var w := -l.global_basis.z
			sun_way = Vector3(w.x, 0, w.z).normalized().rotated(Vector3.UP, 0.6)
			break
	for b: int in regions:
		var at := _spot(gen, b)
		if at == Vector3.INF:
			print("no spot for ", b)
			continue
		var eye := at - sun_way * 5.0
		eye.y = gen.height_at(eye.x, eye.z) + 2.4
		# Settle the ground cover, then look at the biggest stone close by.
		scene.player.global_position = at + Vector3.UP
		await scene.get_node("GroundCover").refresh_now()
		var best := 0.0
		var stone := at
		for mmi: MultiMeshInstance3D in scene.get_node("GroundCover").find_children("*", "MultiMeshInstance3D", true, false):
			if not mmi.multimesh.mesh in _pebble_meshes(scene):
				continue
			for i in mmi.multimesh.instance_count:
				var xf := mmi.multimesh.get_instance_transform(i)
				var d := xf.origin.distance_to(at)
				if d < 45.0 and xf.basis.y.length() > best:
					best = xf.basis.y.length()
					stone = xf.origin
		eye = stone - sun_way * 3.6
		eye.y = maxf(gen.height_at(eye.x, eye.z), stone.y) + 1.7
		await _shoot(eye, stone + sun_way * 0.8, "region_%d" % b, gen)
	for kind: String in kinds:
		var found := _nearest(gen, kind)
		if found == Vector3.INF:
			print("no ", kind)
			continue
		var d: float = DIST.get(kind, 15.0)
		var eye := found - sun_way * d
		eye.y = gen.height_at(eye.x, eye.z) + 1.8 + d * 0.1
		await _shoot(eye, found + Vector3.UP * d * 0.12, kind.to_lower(), gen)
	OS.kill(OS.get_process_id())


## The full-detail pebble meshes of the ground cover.
func _pebble_meshes(world: Node) -> Array:
	var gc: BeyondGroundCover = world.get_node("GroundCover")
	return gc._pebbles_far.keys().map(func(k: int) -> Mesh: return gc._meshes[k])


## Fairly level ground well inside region `b`, off the trails.
func _spot(gen: BeyondWorldGen, b: int) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + b
	for k in 60000:
		var x := rng.randf_range(-1900, 1900)
		var z := rng.randf_range(-1900, 1900)
		if gen.biome_at(x, z) != b or gen.height_at(x, z) < 4.0:
			continue
		var ny := gen.normal_at(x, z).y
		if ny < 0.9 or ny > 0.985:
			continue
		var ok := true
		for e in 8:
			var o := Vector2.from_angle(e * TAU / 8.0) * 60.0
			ok = ok and gen.biome_at(x + o.x, z + o.y) == b
		if ok:
			return Vector3(x, gen.height_at(x, z), z)
	return Vector3.INF


func _nearest(gen: BeyondWorldGen, kind: String) -> Vector3:
	var best := Vector3.INF
	var best_d := INF
	for mmi in scene.scatter.get_children():
		if not mmi is MultiMeshInstance3D or not ("_%s_" % kind) in String(mmi.name):
			continue
		var mm: MultiMesh = mmi.multimesh
		for i in mm.instance_count:
			var o := mm.get_instance_transform(i).origin
			var d := o.length() + absf(gen.normal_at(o.x, o.z).y - 0.95) * 800.0
			if d < best_d:
				best_d = d
				best = o
	return best


func _shoot(eye: Vector3, target: Vector3, label: String, gen: BeyondWorldGen) -> void:
	scene.player.global_position = Vector3(eye.x, gen.height_at(eye.x, eye.z) + 1.0, eye.z)
	cam.global_position = eye
	cam.look_at(target)
	scene.terrain.refresh_now(eye)
	var gc := scene.get_node_or_null("GroundCover")
	if gc:
		await gc.refresh_now()
	for i in 20:
		await process_frame
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	var path := "%s/%s.png" % [out_dir, label]
	root.get_texture().get_image().save_png(path)
	print("saved ", path, " at ", eye, " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		" draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

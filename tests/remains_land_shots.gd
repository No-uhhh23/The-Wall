extends SceneTree
## The carcasses where they really lie beside the trails: the first one of each
## kind in every region, by day (and one more at night with --night).
##   LOAD_PACE=0 xvfb-run -a godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 \
##     --script res://tests/remains_land_shots.gd -- --no-mobs --no-mount --no-loot --out=<dir> [--only=elk,ox] [--giants] [--night] [--eye | --far]
## --eye: a step away at a player's eye height. --far: from 30 m.

const R := preload("res://scripts/beyond/beyond_remains.gd")
var out := "user://shots"
var only: PackedStringArray = []
var hour := 10.0
var giants := false
var eye_level := false
var far_off := false
var scene: Node3D
var cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
		elif a == "--night":
			hour = 23.0
		elif a == "--eye":
			eye_level = true
		elif a == "--far":
			far_off = true
		elif a == "--giants":
			giants = true
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute(out)
	BeyondTravel.pending_spawn = &"verdant_gate"
	var t0 := Time.get_ticks_msec()
	scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.ready_to_play:
		await process_frame
	print("ready in ", Time.get_ticks_msec() - t0, " ms")
	WorldTime.set_time(3, hour)
	WorldTime.frozen = true
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	scene.trails.get_node("Props").set_process(false)
	for c in root.find_children("*", "Control", true, false):
		(c as Control).modulate.a = 0.0
	scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	scene.player.visible = false
	cam = Camera3D.new()
	cam.far = 1500.0
	cam.fov = 55.0
	scene.add_child(cam)
	cam.current = true
	scene.terrain.viewer = cam
	var props: Node3D = scene.trails.get_node("Props")
	var seen := {}
	var tally := {}
	for i in props.props.size():
		var p: Dictionary = props.props[i]
		if p.kind != "bones":
			continue
		var tag := "%s_%s" % [BeyondWorldGen.BIOME_NAMES[p.biome].trim_prefix("The ").replace(" ", "_").to_lower(), p.who]
		tally[tag] = int(tally.get(tag, 0)) + 1
		if giants or seen.has(p.who) or not (only.is_empty() or p.who in only) or p.who != R.LIVED[p.biome][0] and p.who != "hound":
			continue
		seen[p.who] = true
		if not props._built.has(i):
			props._build(i)
		var trail: Dictionary = scene.trails.nearest(p.xz)
		var from: Vector2 = scene.trails.point_at(trail.edge, trail.s)
		var room: Vector2 = R.ROOM[p.who]
		var at := Vector3(p.xz.x, scene.gen.height_at(p.xz.x, p.xz.y) + 0.35, p.xz.y)
		var away := room.y * 1.05 + 2.0
		if eye_level:
			away = room.y * 0.6 + 1.9
		elif far_off:
			away = 30.0
		print("%s: slope %d degrees" % [tag, rad_to_deg(acos(scene.gen.normal_at(p.xz.x, p.xz.y).y))])
		await _shoot(at, _open_side(at, (from - p.xz).normalized().rotated(0.5), away), away, tag)
	print("lying by the trails: ", tally)
	if giants:
		for mmi in scene.scatter.get_children():
			if mmi is MultiMeshInstance3D and "_BONES_" in String(mmi.name):
				var v := String(mmi.name).get_slice("_", 4)
				if not seen.has(v):
					seen[v] = true
					var o: Vector3 = mmi.multimesh.get_instance_transform(0).origin
					await _shoot(o + Vector3.UP * 2.0, Vector2(1, 0.6).normalized(), 27.0, "giant_" + v)
	OS.kill(OS.get_process_id())


## The first side, starting from the one wanted, with no hill in the way.
func _open_side(at: Vector3, side: Vector2, far: float) -> Vector2:
	for k in 24:
		var d := side.rotated(k * TAU / 24.0)
		var eye := at + Vector3(d.x, 0, d.y) * far
		eye.y = scene.gen.height_at(eye.x, eye.z) + 1.7
		var clear := true
		for t in range(1, 20):
			var q := at.lerp(eye, t / 20.0)
			clear = clear and scene.gen.height_at(q.x, q.z) < q.y - 0.05
		if clear:
			return d
	return side


func _shoot(at: Vector3, side: Vector2, far: float, tag: String) -> void:
	var eye := at + Vector3(side.x, 0, side.y) * far
	eye.y = scene.gen.height_at(eye.x, eye.z) + 1.7 if eye_level or far_off else maxf(scene.gen.height_at(eye.x, eye.z) + 1.9, at.y + far * 0.22)
	scene.player.global_position = eye
	cam.global_position = eye
	cam.look_at(at)
	scene.terrain.refresh_now(eye)
	for k in 45:                     # let the ground cover and the sky catch up
		await process_frame
	cam.force_update_transform()
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, tag], 0.92)
	print("SHOT ", tag, " at ", at)

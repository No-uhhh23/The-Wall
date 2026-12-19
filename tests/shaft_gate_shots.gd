extends SceneTree
## Renders the shaft gates and the Wallwood trails, and checks them.
## Run (needs a renderer):
##   godot --audio-driver Dummy --path . --script res://tests/shaft_gate_shots.gd [-- --only=name,name] [--checks-only]
## Saves PNGs to user://shots/gate_*.png.
## Checks: 16 shaft triggers where they always were, every mouth reachable
## from its forecourt, every trail free of colliders from the ring road to
## the mouth.

const WALL_Z := -300.0

## One gate per region (shaft index, west to east).
const GATES := {
	"shimmer": 0, "verdant": 1, "frost": 2, "deepwood": 3,
	"stonehorn": 5, "sunscar": 8, "ashen": 9, "mire": 11,
}

var cam: Camera3D
var _outpost: OutpostBuilder


func _x(i: int) -> float:
	return (i - 7.5) * 32.0


func _shots() -> Dictionary:
	var s := {}
	for r in GATES:
		var x := _x(GATES[r])
		s["%s_front" % r] = [Vector3(x + 2.0, 1.7, WALL_Z + 21.0), -4.0, 22.0]
		s["%s_close" % r] = [Vector3(x - 4.5, 1.7, WALL_Z + 11.0), 28.0, 22.0]
		s["%s_court" % r] = [Vector3(x - 3.2, 1.7, WALL_Z + 13.5), 32.0, -24.0]
		s["%s_jamb" % r] = [Vector3(x - 1.5, 1.7, WALL_Z + 6.0), -38.0, 12.0]
		s["%s_ivy" % r] = [Vector3(x - 2.0, 4.0, WALL_Z + 9.0), -38.0, 30.0]
	# on the trails themselves, looking along them
	for k in [[6, 0.12, "trail_a"], [10, 0.45, "trail_b"], [3, 0.8, "trail_c"], [13, 0.3, "trail_d"]]:
		var pts: PackedVector2Array = _outpost._trails[k[0]]["main"]
		var i := int(pts.size() * float(k[1]))
		var p := pts[i]
		var ahead := pts[mini(i + 12, pts.size() - 1)] - p
		var yaw := rad_to_deg(atan2(ahead.x, -ahead.y))
		s[k[2]] = [Vector3(p.x, 1.7, p.y), yaw, 2.0]
		s[k[2] + "_down"] = [Vector3(p.x, 1.7, p.y), yaw, -28.0]
	# straight down on a trail with a fork
	for ti in _outpost._trails.size():
		var tr: Dictionary = _outpost._trails[ti]
		if not (tr["islands"] as Array).is_empty():
			var c: Vector2 = tr["islands"][0]
			s["fork_above"] = [Vector3(c.x, 30.0, c.y + 8.0), 0.0, -75.0]
			break
	s["trail_above"] = [Vector3(_x(7) + 16.0, 34.0, -190.0), 0.0, -42.0]
	s["tunnel"] = [Vector3(_x(2), 1.7, WALL_Z + 1.0), 0.0, 6.0]
	s["row"] = [Vector3(_x(4), 34.0, WALL_Z + 70.0), 28.0, 14.0]
	return s


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var only: PackedStringArray = []
	for a in args:
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	var t0 := Time.get_ticks_msec()
	var world := Node3D.new()
	world.name = "World"
	root.add_child(world)
	var we := WorldEnvironment.new()
	we.environment = ArtStyle.environment("outpost_day")
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	var rig: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	for prop in ["light_color", "light_energy", "light_angular_distance", "shadow_enabled",
			"shadow_bias", "shadow_normal_bias", "shadow_blur", "directional_shadow_mode",
			"directional_shadow_split_1", "directional_shadow_split_2", "directional_shadow_split_3",
			"directional_shadow_blend_splits", "directional_shadow_max_distance"]:
		sun.set(prop, rig.get(prop))
	rig.free()
	world.add_child(sun)
	sun.transform.basis = Basis.looking_at(Vector3(0.55, -0.5, 0.67).normalized())
	var outpost: OutpostBuilder = load("res://scenes/outpost/outpost.tscn").instantiate()
	world.add_child(outpost)
	_outpost = outpost
	print("outpost built in %d ms" % (Time.get_ticks_msec() - t0))
	var walls := world.find_children("*", "Node3D", true, false).filter(func(n): return n is TheWall)
	if not walls.is_empty():
		(walls[0] as TheWall).finish_now()
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 4000.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	await physics_frame
	await physics_frame
	var ok := _checks(world, outpost)
	if "--checks-only" in args:
		quit(0 if ok else 1)
		return
	await create_timer(0.5).timeout
	DirAccess.make_dir_recursive_absolute("user://shots")
	var shots := _shots()
	for name in shots:
		if only.size() > 0 and not name in only:
			continue
		var s: Array = shots[name]
		cam.make_current()
		cam.global_position = s[0]
		cam.rotation = Vector3(deg_to_rad(s[2]), deg_to_rad(-s[1]), 0)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var p := "user://shots/gate_%s.png" % name
		img.save_png(p)
		print("saved ", ProjectSettings.globalize_path(p), "  t=%d ms" % (Time.get_ticks_msec() - t0))
	for a in args:
		if a.begins_with("--cost="):   # --cost=<other ancient_stone.gdshader>: GPU ms, this one against that one
			await _cost(outpost, a.substr(7))
	quit(0 if ok else 1)


func _cost(outpost: Node, other: String) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var now: Shader = load("res://scenes/wall/materials/ancient_stone.gdshader")
	var old := Shader.new()
	old.code = FileAccess.get_file_as_string(other)
	var mats := {}
	for mi: MeshInstance3D in outpost.find_children("*", "MeshInstance3D", true, false):
		for i in (mi.mesh.get_surface_count() if mi.mesh else 0):
			var m := mi.mesh.surface_get_material(i) as ShaderMaterial
			if m and m.shader == now:
				mats[m] = true
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for view in ["verdant_close", "shimmer_jamb", "verdant_front"]:
		var s: Array = _shots()[view]
		cam.global_position = s[0]
		cam.rotation = Vector3(deg_to_rad(s[2]), deg_to_rad(-s[1]), 0)
		var out := "COST %s" % view
		for pass_i in 4:
			for m: ShaderMaterial in mats:
				m.shader = now if pass_i % 2 == 0 else old
			for i in 30:
				await process_frame
			var t: Array[float] = []
			for i in 60:
				await process_frame
				t.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			t.sort()
			out += "  %s %.2f ms" % ["now" if pass_i % 2 == 0 else "other", t[30]]
		print(out)


func _checks(world: Node3D, outpost: OutpostBuilder) -> bool:
	var ok := true
	var space := world.get_world_3d().direct_space_state
	var entrances := world.get_tree().get_nodes_in_group("shafts")
	if entrances.size() != 16:
		push_error("FAIL: %d shaft triggers, want 16" % entrances.size()); ok = false
	for e in entrances:
		var a: Vector3 = (e as Node3D).global_position
		var i := int(round(a.x / 32.0 + 7.5))
		if absf(a.x - _x(i)) > 0.01 or absf(a.z - (WALL_Z - 14.0)) > 0.01:
			push_error("FAIL: trigger moved: %s" % a); ok = false
		for h in [0.6, 1.6, 3.0]:
			var q := PhysicsRayQueryParameters3D.create(Vector3(a.x, h, WALL_Z + 12.0), Vector3(a.x, h, a.z))
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				push_error("FAIL: mouth at x=%.0f blocked at h=%.1f by %s at %s" % [a.x, h, hit.collider.get_parent().name if hit.collider else "?", hit.position]); ok = false
	# every trail walkable: rays along it at knee and chest height
	var blocked := 0
	for tr in outpost._trails:
		var pts: PackedVector2Array = tr["main"]
		for i in range(0, pts.size() - 3, 3):
			var a := pts[i]
			var b := pts[i + 3]
			for h in [0.5, 1.4]:
				var q := PhysicsRayQueryParameters3D.create(Vector3(a.x, h, a.y), Vector3(b.x, h, b.y))
				var hit := space.intersect_ray(q)
				if not hit.is_empty():
					blocked += 1
					if blocked < 6:
						push_error("FAIL: trail blocked near %s by %s" % [hit.position, (hit.collider as Node).get_parent().name])
	if blocked > 0:
		ok = false
	print("trails: %d, total length %.0f m, forks %d" % [outpost._trails.size(),
		outpost._trails.reduce(func(acc, t): return acc + _len(t["main"]), 0.0),
		outpost._trails.reduce(func(acc, t): return acc + (t["forks"] as Array).size(), 0)])
	print("gate checks: ", "OK" if ok else "FAILED")
	return ok


func _len(p: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(1, p.size()):
		l += p[i].distance_to(p[i - 1])
	return l

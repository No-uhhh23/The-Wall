extends SceneTree
## Pictures of the Duel Ring alone (duel_arena.gd, places/duel_ring.gd, the seats), without the town: about 30 s.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --audio-driver Dummy --resolution 1280x720 --path . \
##     --script res://tests/duel_ring_shots.gd -- --dir=<dir> [--hour=day|dusk|night] [--t=-1,0.6,1.9,3.0] "--view=name:x,y,z:x,y,z[:fov]" ...
## Views are from the middle of the ring, y over the land round it. --t: seconds into a duel (below 0: quiet).

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	var dir := "user://duel"
	var views := []
	var ts := PackedFloat64Array([-1.0])
	var hour := "day"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="): dir = a.substr(6)
		elif a.begins_with("--hour="): hour = a.substr(7)
		elif a.begins_with("--t="): ts = a.substr(4).split_floats(",")
		elif a.begins_with("--view="): views.append(a.substr(7).split(":"))
	DirAccess.make_dir_recursive_absolute(dir)
	if "--lod0" in OS.get_cmdline_user_args():      # every mesh at its finest
		root.mesh_lod_threshold = 0.0
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var town := Node3D.new()
	world.add_child(town)
	var flat := func(_x: float, _z: float) -> float: return 0.0
	var tm := TownMesh.new()
	preload("res://scripts/outpost/town/places/duel_ring.gd").draw(tm, flat)
	var b := TownBuilder.new()
	b._duel_seats(tm, Vector3(-58, 0, -112))
	tm.commit(town, "Ring")
	preload("res://scripts/outpost/town/duel_arena.gd").raise(town, flat)
	var arena: Node3D = town.get_node("DuelArena")
	var land := MeshInstance3D.new()      # the land round it
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 64:
		for r: Vector2 in [Vector2(13.1, 0), Vector2(70, 0), Vector2(70, 1), Vector2(13.1, 0), Vector2(70, 1), Vector2(13.1, 1)]:
			var q := TAU * (k + r.y) / 64.0
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(cos(q) * r.x - 58, 0, sin(q) * r.x - 112))
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.20, 0.19, 0.10)
	soil.roughness = 1.0
	st.set_material(soil)
	land.mesh = st.commit()
	world.add_child(land)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.light_angular_distance = 0.0
	world.add_child(sun)
	var we := WorldEnvironment.new()
	var env: Environment = (load("res://art/lighting/env_outpost_day.tres") as Environment).duplicate()
	we.environment = env
	world.add_child(we)
	var night := 0.0
	match hour:
		"day":
			sun.rotation_degrees = Vector3(-46, -50, 0)
			sun.light_energy = 1.25
			sun.light_color = Color(1.0, 0.95, 0.86)
		"dusk":
			sun.rotation_degrees = Vector3(-13, 65, 0)
			sun.light_energy = 0.9
			sun.light_color = Color(1.0, 0.66, 0.40)
			night = 0.35
			env.ambient_light_energy *= 0.55
			env.background_energy_multiplier = 0.45
		"night":
			sun.rotation_degrees = Vector3(-50, 30, 0)
			sun.light_energy = 0.22
			sun.light_color = Color(0.62, 0.72, 1.0)
			night = 1.0
			env.ambient_light_energy *= 0.22
			env.background_energy_multiplier = 0.05
			env.fog_enabled = false
	RenderingServer.global_shader_parameter_set(&"night_amount", night)
	for l: Light3D in arena.find_children("*", "OmniLight3D", true, false):
		if l != arena._heart and l != arena._frost:
			l.light_energy *= lerpf(0.55, 1.3, night)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.make_current()
	for i in 2:
		await process_frame
	for v: PackedStringArray in views.slice(0, 1):      # once for nothing: the first picture can lack what is still being compiled
		cam.global_position = Vector3(-76, 3, -112)
		cam.look_at(Vector3(-58, 0, -112))
		for i in 3:
			await process_frame
			RenderingServer.force_draw(false, 0.05)
		await create_timer(2.0).timeout
	for t in ts:
		arena._lit = 255      # no sound
		if t >= 0.0:
			arena.set_state(t)
		for v: PackedStringArray in views:
			var a := v[1].split_floats(",")
			var to := v[2].split_floats(",")
			cam.fov = float(v[3]) if v.size() > 3 else 65.0
			cam.global_position = Vector3(a[0] - 58, a[1], a[2] - 112)
			cam.look_at(Vector3(to[0] - 58, to[1], to[2] - 112))
			await process_frame
			for i in 3:
				RenderingServer.force_draw(false, 0.05)
			root.get_texture().get_image().save_jpg("%s/%s_%s%s.jpg" % [dir, hour, v[0], "" if t < 0.0 else "_%.1f" % t], 0.92)
	OS.kill(OS.get_process_id())

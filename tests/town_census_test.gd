extends SceneTree
## What the outpost holds after a fresh load, after a death beyond, and after
## walking home through a gate: visible geometry by the scene's top-level
## child and by script, overall and near a spot (--at=x,z, default the
## homestead). Prints the differences against the fresh load.
##   godot --headless --path . --script res://tests/town_census_test.gd -- [--at=67,-182] [--r=250]

const GF := preload("res://scripts/ui/game_flow.gd")

var _at := Vector2(67, -182)
var _r := 250.0


func _initialize() -> void:
	_run.call_deferred()


func _opt(n: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % n):
			return a.get_slice("=", 1)
	return d


func _wait(want: String, secs := 200.0) -> void:
	var t0 := Time.get_ticks_msec()
	var l := root.get_node("Loading")
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		await process_frame
		var s := current_scene
		if s and s.scene_file_path.contains(want) and not l.busy and s.get("ready_to_play") != false:
			break
	await create_timer(8.0).timeout


func _census() -> Dictionary:
	var out := {}
	var s := current_scene
	var stack: Array[Node] = [s]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is Light3D and (n as Node3D).is_visible_in_tree():
			var lk := "light %s%s" % [n.get_class(), " shadowed" if (n as Light3D).shadow_enabled else ""]
			var lv: Array = out.get(lk, [0, 0])
			lv[0] += 1
			var lp := (n as Node3D).global_position
			if Vector2(lp.x, lp.z).distance_to(_at) < _r:
				lv[1] += 1
			out[lk] = lv
			continue
		if not (n is GeometryInstance3D) or not (n as Node3D).is_visible_in_tree():
			continue
		var top: Node = n
		while top.get_parent() and top.get_parent() != s:
			top = top.get_parent()
		var scr := (n.get_script() as Script).resource_path.get_file() if n.get_script() else n.get_class()
		var p := (n as Node3D).global_position
		var near := Vector2(p.x, p.z).distance_to(_at) < _r
		for k in ["top " + String(top.name).rstrip("0123456789@"), "kind " + scr]:
			var v: Array = out.get(k, [0, 0])
			v[0] += 1
			if near:
				v[1] += 1
			out[k] = v
	return out


func _diff(tag: String, a: Dictionary, b: Dictionary) -> void:
	var keys := a.keys()
	for k in b.keys():
		if not keys.has(k):
			keys.append(k)
	keys.sort()
	var ta := 0
	var tb := 0
	for k in a:
		if String(k).begins_with("top "):
			ta += a[k][0]
	for k in b:
		if String(k).begins_with("top "):
			tb += b[k][0]
	print("CENSUS %s: visible geometry %d (fresh %d), game hour %s" % [tag, tb, ta, _hour()])
	for k in keys:
		var va: Array = a.get(k, [0, 0])
		var vb: Array = b.get(k, [0, 0])
		if va != vb:
			print("   %-60s all %5d -> %5d   near %5d -> %5d" % [k, va[0], vb[0], va[1], vb[1]])


func _hour() -> String:
	return "%.1f" % WorldTime.hour()


func _cam(tag: String) -> void:
	var c := root.get_viewport().get_camera_3d()
	if c == null:
		print("CAMERA %s: none" % tag)
		return
	var arm := c.get_parent() as SpringArm3D
	print("CAMERA %s: %s at %s looking %s, fov %.0f, far %.0f, arm %s, player %s" % [tag, c.get_path(), c.global_position.snapped(Vector3.ONE * 0.1),
			(-c.global_basis.z).snapped(Vector3.ONE * 0.01), c.fov, c.far, "%.1f (now %.1f)" % [arm.spring_length, arm.get_hit_length()] if arm else "-",
			current_scene.find_child("Player", true, false).global_position.snapped(Vector3.ONE * 0.1) if current_scene.find_child("Player", true, false) else "?"])


func _draws(tag: String) -> void:
	await create_timer(4.0).timeout
	var r := []
	for i in 30:
		await process_frame
	for k in [RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME, RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME, RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME]:
		r.append(RenderingServer.get_rendering_info(k))
	print("DRAWS %s: objects %d, draw calls %d, primitives %d" % [tag, r[0], r[1], r[2]])


func _run() -> void:
	var at := _opt("at", "67,-182").split(",")
	_at = Vector2(float(at[0]), float(at[1]))
	_r = float(_opt("r", "250"))
	SaveGame.new_game("warrior", "female")
	SaveGame.mark_intro_done()
	PlayerData.ensure_started()
	PlayerData.save()
	GF.continue_game(self)
	await _wait("main.tscn")
	var fresh := _census()
	print("CENSUS fresh hour %s" % _hour())
	_cam("fresh load")
	if "--draws" in OS.get_cmdline_user_args():
		await _draws("fresh load, at the start")
		var pl: Node3D = current_scene.find_child("Player", true, false)
		pl.global_position = Vector3(67.4, -0.2, -178.9)
		await _draws("fresh load, moved to the homestead")
		_cam("fresh load, moved")
	print("CENSUS fresh load: player at %s" % [current_scene.find_child("Player", true, false).global_position if current_scene.find_child("Player", true, false) else "?"])
	BeyondTravel.enter(self, &"verdant_gate")
	await _wait("beyond.tscn")
	Combat.health_of(current_scene.player).take_damage(1.0e9, null, {})
	await _wait("main.tscn")
	var after_death := _census()
	_cam("after death")
	if "--draws" in OS.get_cmdline_user_args():
		await _draws("after death")
	await create_timer(5.0).timeout
	_cam("after death, 5 s later")
	print("CENSUS after death: player at %s" % [current_scene.find_child("Player", true, false).global_position if current_scene.find_child("Player", true, false) else "?"])
	_diff("after a death beyond", fresh, after_death)
	BeyondTravel.enter(self, &"verdant_gate")
	await _wait("beyond.tscn")
	BeyondTravel.return_to_outpost(self)
	await _wait("main.tscn")
	_cam("after a gate home")
	_diff("after a gate home", fresh, _census())
	print("town_census_test: done")
	OS.kill(OS.get_process_id())

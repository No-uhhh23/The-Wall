extends SceneTree
## All sixteen gates out and back through the loading screen: walks into each one in the cave, must come out
## at that gate on solid ground, walk 4 s, go home through the way back. Headless, about 45 s a gate:
##   godot --headless --fixed-fps 60 --path . --script res://tests/gates_there_and_back_test.gd -- [--parts=4 --part=0] [--only=sunken_fen,verdant_gate] [--stay=4]
## An empty save folder (XDG_DATA_HOME) also tests the first trip, when the land is built from nothing.
var bad := 0
var errs := 0
class Ear extends Logger:
	var of: SceneTree
	func _log_error(_f: String, file: String, line: int, code: String, why: String, _n: bool, type: int, _bt: Array) -> void:
		if type == ERROR_TYPE_SCRIPT:
			of.errs += 1
			print("SCRIPTERR ", file, ":", line, " ", why if why else code)
func _initialize() -> void: _r.call_deferred()
func arg(k: String, d: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="): return float(a.get_slice("=", 1))
	return d
func there(p: String, secs := 200.0) -> bool:
	var t := Time.get_ticks_msec()
	while current_scene == null or current_scene.scene_file_path != p or root.get_node("Loading").busy:
		if Time.get_ticks_msec() - t > secs * 1000.0: return false
		await process_frame
	return true
func fail(s: String) -> void:
	bad += 1; print("FAIL ", s)
func pl() -> Node3D:
	var p = current_scene.get("player")
	return p if p else get_first_node_in_group("player")
func _r() -> void:
	var ear := Ear.new(); ear.of = self; OS.add_logger(ear)
	OS.low_processor_usage_mode_sleep_usec = 0
	for s: StringName in BeyondTravel.SPAWNS: GateLocks.mark(s, "open")
	change_scene_to_file(BeyondTravel.OUTPOST_SCENE)
	if not await there(BeyondTravel.OUTPOST_SCENE): fail("outpost never came"); _end(); return
	var names := BeyondTravel.SPAWNS.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): names = Array(a.substr(7).split(",")).map(func(x: String) -> StringName: return StringName(x))
	var part := int(arg("part", 0)); var parts := int(arg("parts", 1))
	for i in names.size():
		if i % parts != part: continue
		var want: StringName = names[i]
		var gate: Node3D = null
		for k in 1800:
			for s in get_nodes_in_group("shafts"):
				if String(s.get_meta("spawn", s.name)) == String(want) or s.name == want: gate = s
			if gate == null:
				var ob = current_scene.get("outpost")
				if ob:
					var ss := get_nodes_in_group("shafts")
					for j in ob.shafts.size():
						if String(ob.shafts[j].spawn) == String(want) and j < ss.size(): gate = ss[j]
			if gate: break
			await process_frame
		if gate == null: fail("%s: no shaft in the cave" % want); continue
		await create_timer(1.0).timeout
		var p := pl()
		p.global_position = gate.global_position + gate.global_basis.z.normalized() * 8.0 + Vector3(0, 1, 0)
		await create_timer(1.0).timeout
		var cave_floor: bool = p.is_on_floor()
		p.global_position = gate.global_position
		var t := Time.get_ticks_msec()
		if not await there(BeyondTravel.BEYOND_SCENE): fail("%s: the land never came" % want); _end(); return
		var load_s := (Time.get_ticks_msec() - t) / 1000.0
		p = pl()
		if current_scene.spawn_name != want: fail("%s: came out at %s" % [want, current_scene.spawn_name])
		await create_timer(arg("stay", 4.0)).timeout
		var at := p.global_position
		if not p.is_on_floor(): fail("%s: not on the ground at %s" % [want, at])
		if p.is_dead(): fail("%s: dead on arrival" % want)
		var m: Node3D = current_scene.spawns_root.get_node(String(want))
		if at.distance_to(m.global_position) > 40.0: fail("%s: %d m from the gate" % [want, at.distance_to(m.global_position)])
		# walk away from the gate for 3 s
		var away := (at - (m.get_node("WayBack") as Node3D).global_position); away.y = 0; away = away.normalized()
		var before := p.global_position
		p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
		for f in 240:
			p.set("move_intent", away)
			await physics_frame
		p.set("move_intent", Vector3.ZERO)
		p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_INHERIT
		var gone := p.global_position.distance_to(before)
		if gone < 4.0: fail("%s: walked only %.1f m from the gate in 4 s" % [want, gone])
		t = Time.get_ticks_msec()
		p.global_position = (m.get_node("WayBack") as Node3D).global_transform * Vector3(0, 1.0, -4.5)
		if not await there(BeyondTravel.OUTPOST_SCENE): fail("%s: never got home" % want); _end(); return
		var home_s := (Time.get_ticks_msec() - t) / 1000.0
		await create_timer(2.0).timeout
		p = pl()
		for k in 300:      # held still until the town round them is up, which takes a slow machine a while
			if p.can_process() and p.is_on_floor(): break
			await create_timer(0.1).timeout
		if not p.is_on_floor(): fail("%s: home but not on the ground %s" % [want, p.global_position])
		print("GATE %-20s cave floor %s, out %.1f s at %s floor, walked %.1f m, home %.1f s at %s, errors %d" % [want, cave_floor, load_s, at.round(), gone, home_s, p.global_position.round(), errs])
	_end()
func _end() -> void:
	print("GATES %s: %d wrong, %d script errors" % ["PASS" if bad == 0 and errs == 0 else "FAIL", bad, errs])
	OS.kill(OS.get_process_id())

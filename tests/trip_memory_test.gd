extends SceneTree
## Does memory keep growing with every trip beyond the Wall and back? Prints what is
## held at each arrival, and the growth per trip once the first ones have filled the caches.
##
##   godot --headless --path . --script res://tests/trip_memory_test.gd -- [--trips=6] [--stay=60] [--how=walk|travel|death] [--limit=30] [--orphans]
##
## --stay: seconds spent beyond before going home. The far places go up while you play,
## so a short stay and a long one are different tests.
## --how: walk home, fast travel to another gate first, or die there.
## Headless about 50 s a trip and the stay. FAIL: more than --limit MB kept per trip.
## --orphans: names the nodes that are in no tree any more.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const SPAWN: Array[StringName] = [&"verdant_gate", &"frostpeak_ledge"]

var _loading: Node
var _home: Array[float] = []


func _initialize() -> void:
	_run.call_deferred()


func _opt(name: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _arrive(want: String) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1500000:
		await process_frame
		var s := current_scene
		if s and s.scene_file_path.contains(want) and not _loading.busy and s.get("ready_to_play") != false:
			await create_timer(5.0).timeout      # what is built after the curtain
			return true
	print("FAIL: did not arrive at ", want)
	return false


func _say(what: String) -> void:
	var mb := OS.get_static_memory_usage() / 1048576.0
	if what.begins_with("home"):
		_home.append(mb)
	var process := 0.0
	if OS.get_name() == "Linux":
		var out := []
		OS.execute("grep", ["VmRSS", "/proc/%d/status" % OS.get_process_id()], out)
		process = float(String(out[0]).get_slice(":", 1).strip_edges().get_slice(" ", 0)) / 1024.0 if out else 0.0
	print("MEMORY %-12s %6.0f MB, process %6.0f MB, video %5.0f MB, objects %7d, resources %6d, nodes %6d, in no tree %d, builders %d, jobs %d, places %d" % [what, mb, process,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT),
			Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Pace.waiting, Pace.jobs, Pace.in_play])
	if "--orphans" in OS.get_cmdline_user_args():
		var kinds := {}
		for id in Node.get_orphan_node_ids():
			var n := instance_from_id(id) as Node
			if n and n.get_parent() == null:
				var s: Script = n.get_script()
				var k := "%s %s" % [n.get_class(), s.resource_path.get_file() if s else String(n.name).rstrip("0123456789")]
				kinds[k] = int(kinds.get(k, 0)) + 1
		var ks := kinds.keys()
		ks.sort_custom(func(a: String, b: String) -> bool: return kinds[a] > kinds[b])
		for k: String in ks.slice(0, 15):
			print("   %5d  %s" % [kinds[k], k])


func _run() -> void:
	await process_frame
	_loading = root.get_node("Loading")
	Pace.record = "--record" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/ui/title_menu.tscn")
	await create_timer(2.0).timeout
	SaveGame.new_game("warrior", "female")
	SaveGame.mark_intro_done()
	PlayerData.ensure_started()
	PlayerData.save()
	load("res://scripts/ui/game_flow.gd").continue_game(self)
	if not await _arrive("main.tscn"):
		OS.kill(OS.get_process_id())
	_say("home 0")
	for i in int(_opt("trips", "6")):
		BeyondTravel.enter(self, SPAWN[i % SPAWN.size()])
		if not await _arrive("beyond.tscn"):
			OS.kill(OS.get_process_id())
		_say("beyond %d" % (i + 1))
		await create_timer(float(_opt("stay", "60"))).timeout
		_say("  leaving %d" % (i + 1))
		if _opt("how", "walk") == "travel":
			var other := SPAWN[(i + 1) % SPAWN.size()]
			GateLocks.mark(other, "open")
			print("moved: ", await current_scene.fast_travel(other))
			await create_timer(10.0).timeout
			_say("  travelled %d" % (i + 1))
		if _opt("how", "walk") == "death":
			Combat.health_of(current_scene.player).take_damage(1.0e9, null, {})
		else:
			BeyondTravel.return_to_outpost(self)
		if not await _arrive("main.tscn"):
			OS.kill(OS.get_process_id())
		_say("home %d" % (i + 1))
	var n := _home.size()
	var from := mini(2, n - 2)       # the first trips fill the caches
	var per := (_home[n - 1] - _home[from]) / (n - 1 - from)
	print("%s: %.0f MB more per trip, from trip %d to %d" % ["PASS" if per <= float(_opt("limit", "30")) else "FAIL", per, from, n - 1])
	OS.kill(OS.get_process_id())

extends SceneTree
## Diagnostic: loads the real save (in memory), enters the land beyond at the
## shaft the story recommends for the current step, and prints where the step's
## trigger/waypoint is versus the landmark the player sees.
## The test may autosave; back up user://save_0.cfg first.
##   godot --headless --path . --script res://tests/quest_stuck_probe.gd

var J: Node
var MQ: Script


func _initialize() -> void:
	_run.call_deferred()


var _fail := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fail += 1


func _loading_idle() -> void:
	var l := root.get_node_or_null(^"Loading")
	var t := 0.0
	while l != null and bool(l.get("busy")) and t < 30.0:
		await _wait(0.2)
		t += 0.2


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _run() -> void:
	J = root.get_node("Journey")
	MQ = load("res://scripts/story/main_quest.gd")
	SaveGame.load_game()
	PlayerChoice.class_id = SaveGame.class_id
	J._loaded = false
	J._load()
	var c: Dictionary = MQ.current()
	print("current: ", c.get("key", "<none>"), " target ", c.get("target", {}))
	var site: String = c.get("target", {}).get("site", "")
	if site == "":
		quit(0)
		return
	# Repair: a later step done with an earlier one open closes the earlier one.
	var saved: Dictionary = J.quests.duplicate(true)
	var q: Dictionary = J.quests[String(c["quest"])]
	q["steps"][2]["done"] = true
	var nfix: int = MQ.repair()
	_check(nfix >= 2 and q["steps"][0]["done"] and q["steps"][1]["done"], "repair closes steps before a done one (%d)" % nfix)
	J.quests = saved
	_check(MQ.current().get("key", "") == c["key"], "real save state untouched by the check")
	# Outpost: the marker moves from the trail start to the shaft mouth.
	await _loading_idle()
	BeyondTravel.return_to_outpost(self)
	var t0 := 0.0
	while t0 < 90.0 and (current_scene == null or current_scene.get_node_or_null("StoryOutpost") == null or current_scene.get_node("StoryOutpost").hosts == null or current_scene.get_node("StoryOutpost").hosts.player == null):
		await _wait(0.5)
		t0 += 0.5
	await _wait(2.0)
	var so: Node = current_scene.get_node("StoryOutpost")
	var hosts: Node = so.hosts
	var spawn0: StringName = MQ.nearest_spawn(MQ.site_xz(site))
	var start: Vector3 = so._trail_start(spawn0)
	hosts.player.global_position = Vector3(start.x, start.y + 1.0, start.z + 60.0)
	await _wait(1.2)
	var wp: Variant = hosts._waypoint_target
	_check(wp is Vector3 and (wp as Vector3).distance_to(start) < 1.0, "in town the marker is the trail start (%s)" % [wp])
	hosts.player.global_position = Vector3(start.x, start.y + 1.0, start.z - 30.0)
	await _wait(1.2)
	wp = hosts._waypoint_target
	_check(wp is Vector3 and (wp as Vector3).z < start.z - 80.0, "on the trail the marker moves to the shaft mouth (%s)" % [wp])
	var xz: Vector2 = MQ.site_xz(site)
	var spawn: StringName = MQ.nearest_spawn(xz)
	print("site_xz ", xz, " spawn ", spawn, " shaft ", MQ.shaft_for(spawn))
	await _loading_idle()
	BeyondTravel.enter(self, spawn)
	var t := 0.0
	await _wait(1.0)
	while t < 240.0 and (current_scene == null or current_scene.get_node_or_null("StoryOutpost") != null or current_scene.get_node_or_null("StoryBeyond") == null or current_scene.get_node("StoryBeyond").player == null or current_scene.get_node("StoryBeyond")._sites.is_empty()):
		await _wait(0.5)
		t += 0.5
	var sb: Node = current_scene.get_node("StoryBeyond")
	var p: Vector3 = sb.site_position(site)
	print("site_position ", p)
	for n in get_nodes_in_group("beyond_landmarks"):
		var d := Vector2(n.global_position.x, n.global_position.z).distance_to(Vector2(p.x, p.z))
		if d < 400.0:
			print("  landmark ", n.get_meta("landmark_name"), " at ", n.global_position, " d=", int(d))
	print("spawn pos ", sb.player.global_position, " d=", int(Vector2(p.x, p.z).distance_to(Vector2(sb.player.global_position.x, sb.player.global_position.z))))
	# Walk toward the site and see when the step moves.
	var from: Vector3 = sb.player.global_position
	var key: String = c["key"]
	for k in range(0, 41):
		var f := float(k) / 40.0
		var at: Vector3 = from.lerp(p, f)
		sb.player.global_position = Vector3(at.x, sb._ground(at).y + 1.5, at.z)
		await _wait(0.4)
		var now: Dictionary = MQ.current()
		if String(now.get("key", "")) != key:
			print("step advanced at f=%.2f d=%d -> %s" % [f, int(Vector2(at.x, at.z).distance_to(Vector2(p.x, p.z))), now.get("key", "")])
			break
	_check(String(MQ.current().get("key", "")) != key, "walking to the site moves the step on")
	var hud := root.find_child("EssentialsHud", true, false)
	if hud == null:
		for n2 in get_nodes_in_group("essentials_hud"):
			hud = n2
	if hud and hud.has_method("_scan"):
		hud._scan()
		_check(hud._markers.any(func(m: Dictionary) -> bool: return m.kind == "quest"), "compass shows the quest marker beyond the Wall")
	else:
		print("SKIP  compass (no EssentialsHud found)")
	print("quest_stuck_probe: ", "PASS" if _fail == 0 else "FAIL (%d)" % _fail)
	quit(1 if _fail else 0)

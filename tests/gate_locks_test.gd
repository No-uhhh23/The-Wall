extends SceneTree
## Sealed gates and fast travel (scripts/beyond/gate_locks.gd).
##   godot --headless --audio-driver Dummy --path . --script res://tests/gate_locks_test.gd
## One gate open on a new game, the rest sealed on both sides; wardens gather
## at a sealed gate, beating them breaks the seal, walking through opens it,
## fast travel only between open gates and only while standing at one.

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_fails += 1


func _ready_in(part: String) -> bool:
	for i in 900:
		await create_timer(0.1).timeout
		var s := current_scene
		if s and s.scene_file_path.contains(part) and s.find_child("PlayerController", true, false) and s.get("ready_to_play") != false:
			return true
	print("  stuck waiting for ", part)
	return false


func _seals_in(n: Node) -> int:
	return n.find_children("Seal", "GateSeal", true, false).size()


func _run() -> void:
	await process_frame
	SaveGame.new_game("shadow", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	var first := GateLocks.FIRST_GATE
	_check(GateLocks.open_list() == [first], "only the first gate is open on a new game")

	change_scene_to_file("res://scenes/main.tscn")
	_check(await _ready_in("main.tscn"), "outpost loads")
	_check(_seals_in(current_scene) == BeyondTravel.SPAWNS.size() - 1, "every other shaft has a seal in the outpost (%d)" % _seals_in(current_scene))

	BeyondTravel.enter(self, &"stonehorn_rise")   # sealed: must land at the first gate
	_check(await _ready_in("beyond"), "beyond loads")
	var b := current_scene
	_check(b.spawn_name == first, "a sealed gate can't be entered from home (arrived at %s)" % b.spawn_name)
	# from far off a gate is only its crag; the gate and its seal come together once you are near (GATE_FROM)
	var here: Vector3 = b.player.global_position
	var near_by: Array = b.get_node("Spawns").get_children().filter(func(m: Node3D) -> bool: return m.name != first and Vector2(m.global_position.x - here.x, m.global_position.z - here.z).length() < b.GATE_FROM - 50.0)
	for i in 900:
		if near_by.all(func(m: Node) -> bool: return _seals_in(m) == 1):
			break
		await create_timer(0.1).timeout
	_check(near_by.size() > 3 and near_by.all(func(m: Node) -> bool: return _seals_in(m) == 1), "every other gate near enough to stand is sealed (%d)" % near_by.size())
	_check(b.get_node("Spawns").get_children().all(func(m: Node) -> bool: return m.name == first or _seals_in(m) == 1 or m.get_node("WayBack").area == null), "and none stands open")
	_check(b.gate_at_player() == first, "standing at the arrival gate")
	_check(not await b.fast_travel(&"stonehorn_rise"), "no fast travel to a sealed gate")

	# Walk up to a sealed gate: found, wardens gather.
	var target := &"stonehorn_rise"
	var m := b.get_node("Spawns/" + String(target)) as Node3D
	b.player.global_position = m.global_position + (-m.global_transform.basis.z) * 60.0 + Vector3(0, 2, 0)
	var w := b.get_node_or_null("GateWardens") as GateWardens
	var band: Array = []
	for i in 40:
		await create_timer(0.25).timeout
		band = w._bands.get(target, []) if w else []
		if not band.is_empty() and w.spawner.all_in():   # they arrive one each frame
			break
	_check(GateLocks.state(target) == "found", "coming near finds the gate")
	_check(GateLocks.nearest_open(self, b.player.global_position).name == first, "but the way home is still the gate that is open")
	_check(band.size() >= 2, "a band of wardens gathers (%d)" % band.size())
	for mob in band:
		print("    warden ", mob.mob_id, " lvl ", mob.level, " ", mob.elite)
		mob.take_damage(1.0e7, b.player, {})
	for i in 40:
		await create_timer(0.25).timeout
		if GateLocks.state(target) == "broken":
			break
	_check(GateLocks.state(target) == "broken", "beating the wardens breaks the seal")
	for i in 100:
		if Moments.played.any(func(x: Array) -> bool: return x[0] == "seal"):
			break
		await create_timer(0.1).timeout
	_check(Moments.played.filter(func(x: Array) -> bool: return x[0] == "seal").size() == 1, "and its bells ring once")
	await create_timer(3.0).timeout
	_check(m.find_children("Seal", "GateSeal", true, false).is_empty(), "the seal is gone from the arch")

	# Walk through it: home by its shaft, open from now on.
	b._go_home(target)
	_check(await _ready_in("main.tscn"), "home again")
	_check(GateLocks.is_open(target), "walking through opens the gate")
	_check(_seals_in(current_scene) == BeyondTravel.SPAWNS.size() - 2, "its shaft seal is gone in the outpost")
	var pp: Vector3 = current_scene.player.global_position
	var info: Dictionary = current_scene.outpost.return_point(target)
	_check(Vector2(pp.x - info.mouth.x, pp.z - info.mouth.z).length() < 8.0, "came out of that gate's shaft")

	# From the outpost: straight to it. Beyond: hop between open gates at a gate only.
	while root.get_node("Loading").get("busy"):      # nobody can travel behind the curtain
		await process_frame
	BeyondTravel.enter(self, target)
	_check(await _ready_in("beyond"), "fast travel from the outpost")
	b = current_scene
	_check(b.spawn_name == target, "arrived at the opened gate")
	_check(GateLocks.nearest_open(self, b.player.global_position).name == target, "which is now the way home")
	b.player.global_position += Vector3(80, 0, 0)
	_check(not await b.fast_travel(first), "no fast travel away from a gate")
	await b._place_player(target)
	_check(await b.fast_travel(first), "fast travel between open gates at a gate")
	var fm := b.get_node("Spawns/" + String(first)) as Node3D
	_check(b.player.global_position.distance_to(fm.global_position) < 20.0, "arrived at the other gate")

	print("gate_locks_test: ", "PASS" if _fails == 0 else "FAILED (%d)" % _fails)
	quit(0 if _fails == 0 else 1)

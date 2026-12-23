extends SceneTree
## Townspeople and companions go up steps and round people without leaping.
## Default: a bare stage with one obstacle each. --town: watches everybody in the outpost.
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/smooth_people_test.gd [-- --town --secs=60]

const ADVENTURER := preload("res://scenes/characters/adventurer.tscn")
const LEAP := 3.0          # metres a second upward: nobody climbs that fast
const JERK := 0.35         # metres further in one tick than their pace allows

var _bad := 0
var _last := {}            # who: [position, was it standing]
var _leaps := {}
var _jerks := {}
var _worst_up := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	seed(5)
	if "--town" in OS.get_cmdline_user_args():
		await _town()
	else:
		await _stage()
	print("SMOOTH %s" % ("all good" if _bad == 0 else "%d FAILED" % _bad))
	OS.kill(OS.get_process_id())


func _check(ok: bool, what: String) -> void:
	print("SMOOTH %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_bad += 1


## Once a tick for everybody watched.
func _look_at(who: Array) -> void:
	for a: Adventurer in who:
		if not is_instance_valid(a):
			continue
		var p := a.global_position
		if _last.has(a):
			var by: Vector3 = p - _last[a]
			var up := by.y * 60.0 / maxi(a._lod, 1)
			_worst_up[a] = maxf(_worst_up.get(a, 0.0), up)
			if a.velocity.y > LEAP and not a.has_meta("aloft"):
				a.set_meta("aloft", true)
				_leaps[a] = _leaps.get(a, 0) + 1
			elif a.velocity.y <= 0.1 and a.has_meta("aloft"):
				a.remove_meta("aloft")
			if by.length() > a.sprint_speed / 60.0 * a._lod + JERK:
				_jerks[a] = _jerks.get(a, 0) + 1
				if "--town" not in OS.get_cmdline_user_args():
					print("SMOOTH   moved by %s to %s in one tick" % [by, p])
				if "--town" in OS.get_cmdline_user_args() and Adventurer.in_view(a, p):
					print("SMOOTH   %s moved %.1f m at once in view at %s" % [a.display_name, by.length(), p])
		_last[a] = p


func _forget() -> void:
	_last.clear()
	_leaps.clear()
	_jerks.clear()
	_worst_up.clear()


# ---------------------------------------------------------------- the stage

var _floor: Node3D

func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = size
	b.add_child(c)
	_floor.add_child(b)
	b.global_position = at


func _person(at: Vector3, kind := "", to := Vector3.INF) -> Adventurer:
	var a: Adventurer = ADVENTURER.instantiate()
	a.class_id = "life"
	a.sex = "female"
	a.display_name = "Tester"
	if kind == "town":
		var b := NpcBrain.new()
		b.name = "NpcBrain"
		a.add_child(b)
	elif kind == "guide":
		var g := GuideBrain.new()
		g.name = "GuideBrain"
		a.add_child(g)
	a.position = at
	_floor.add_child(a)
	if kind == "town":
		_send(a, to)
	elif kind == "guide":
		a.get_node("GuideBrain").go_to(to)
	return a


func _send(a: Adventurer, to: Vector3) -> void:
	var b: NpcBrain = a.get_node("NpcBrain")
	b._path = PackedVector3Array()
	b._target = to
	b._wait = 0.0
	b._give_up = 60.0


## Walks someone from (0,0,0) to (0,?,-10) past whatever `build` puts between.
func _case(what: String, kind: String, build: Callable, limit := 12.0, end := Vector3(0, 0, -10), up_ok := 2.0) -> void:
	_floor = Node3D.new()
	root.add_child(_floor)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	build.call()
	_forget()
	var a := _person(Vector3(0, 0.05, 0), kind, end)
	for i in 20:
		await physics_frame
	var got := -1.0
	for i in int(limit * 60.0):
		await physics_frame
		_look_at([a])
		var off := a.global_position - end
		off.y = 0.0
		if off.length() < 2.0:
			got = i / 60.0
			break
		if kind == "town" and a.get_node("NpcBrain")._wait > 0.0:      # they gave up; the errand is still theirs
			_send(a, end)
	_check(got >= 0.0 and _leaps.get(a, 0) == 0 and _jerks.get(a, 0) == 0 and _worst_up.get(a, 0.0) <= up_ok,
		"%-34s %s, %d leaps, %d jerks, fastest up %.1f m/s" % [kind + ": " + what, "there in %.1f s" % got if got >= 0.0 else "NOT THERE", _leaps.get(a, 0), _jerks.get(a, 0), _worst_up.get(a, 0.0)])
	_floor.queue_free()
	await process_frame


func _stage() -> void:
	for kind: String in ["town", "guide"]:
		await _case("open ground", kind, func() -> void: pass)
		for h: float in [0.3, 0.5, 0.9]:
			await _case("a ledge of %.2f m" % h, kind, func() -> void: _box(Vector3(0, h / 2.0, -14), Vector3(60, h, 18)), 14.0, Vector3(0, h, -10))
		await _case("somebody standing in the way", kind, func() -> void: _person(Vector3(0, 0.05, -5)))
		await _case("two people side by side", kind, func() -> void:
			_person(Vector3(-0.45, 0.05, -5))
			_person(Vector3(0.45, 0.05, -5)))
		await _case("a counter", kind, func() -> void: _box(Vector3(0.3, 0.5, -5), Vector3(3, 1.0, 0.6)), 14.0)
		await _case("a wall with a way round", kind, func() -> void: _box(Vector3(0.5, 1.5, -5), Vector3(5, 3, 0.4)), 16.0)
	await _meeting()
	await _company()


## Two walking straight at each other.
func _meeting() -> void:
	_floor = Node3D.new()
	root.add_child(_floor)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	_forget()
	var a := _person(Vector3(0, 0.05, 0), "town", Vector3(0, 0, -12))
	var b := _person(Vector3(0.05, 0.05, -12), "town", Vector3(0, 0, 0))
	var got := -1.0
	for i in 600:
		await physics_frame
		_look_at([a, b])
		if a.global_position.z < -10.0 and b.global_position.z > -2.0:
			got = i / 60.0
			break
	_check(got >= 0.0 and _leaps.is_empty() and _jerks.is_empty(), "two people meeting head on: %s, %d leaps, jerks %s" % ["past in %.1f s" % got if got >= 0.0 else "NOT PAST", _leaps.get(a, 0) + _leaps.get(b, 0), _jerks.values()])
	_floor.queue_free()
	await process_frame


## A companion following you along a wall, up a ledge and round a corner.
func _company() -> void:
	_floor = Node3D.new()
	root.add_child(_floor)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	_box(Vector3(-2.2, 1.5, -10), Vector3(0.6, 3, 14))
	_box(Vector3(0, 0.25, -24), Vector3(60, 0.5, 14))
	_forget()
	var lead := Node3D.new()
	_floor.add_child(lead)
	lead.global_position = Vector3(0, 0, 0)
	var a := _person(Vector3(-1.5, 0.05, 2.5))
	var b := CompanionBrain.new()
	b.leader = lead
	a.add_child(b)
	for i in 900:
		await physics_frame
		var z := lead.global_position.z
		lead.global_position = Vector3(0, 0.5 if z < -17.0 else 0.0, maxf(z - 4.0 / 60.0, -26.0))
		_look_at([a])
	var off := lead.global_position.distance_to(a.global_position)
	_check(off < 5.0 and _leaps.is_empty() and _jerks.is_empty(), "companion past a wall and up a ledge: ends %.1f m from you, %d leaps, fastest up %.1f m/s" % [off, _leaps.get(a, 0), _worst_up.get(a, 0.0)])
	_floor.queue_free()
	await process_frame


# ---------------------------------------------------------------- the town

func _town() -> void:
	var secs := 60.0
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--secs="):
			secs = s.substr(7).to_float()
	change_scene_to_file("res://scenes/main.tscn")
	for i in 5:
		await process_frame
	while root.get_node("Loading").get("busy"):
		await process_frame
	for i in 400:
		await process_frame
	var me := current_scene.get_node("Player") as Node3D
	var town: Node = null
	for n: Node in get_nodes_in_group("npcs"):
		if n.has_node("NpcBrain") and n.get_node("NpcBrain").town:
			town = n.get_node("NpcBrain").town
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var leaps := 0
	var jerks := 0
	var walked := 0
	# six streets, everybody in turn sent right through where you stand
	for stop in 6:
		var at: Vector3 = town.street_point(r)
		me.global_position = at + Vector3(0, 0.4, 0)
		for i in 30:
			await physics_frame
		var some := get_nodes_in_group("npcs").filter(func(n: Node) -> bool: return n is Adventurer and n.has_node("NpcBrain") and n.is_visible_in_tree())
		var near := some.slice(0, 14)
		for i in near.size():
			var b: NpcBrain = near[i].get_node("NpcBrain")
			var from: Vector3 = at
			while from.distance_to(at) < 5.0 or from.distance_to(at) > 25.0:
				from = town.street_point(r)
			near[i].global_position = from + Vector3(0, 0.3, 0)
			b._wait = 0.0
			b._path = town.route(from, at + (at - from) * 0.8)
			b._target = b._path[0]
			b._give_up = 20.0
		for i in 20:
			await physics_frame
		_forget()
		for i in int(secs / 6.0 * 60.0):
			await physics_frame
			_look_at(get_nodes_in_group("npcs").filter(func(n: Node) -> bool: return n is Adventurer and n.is_visible_in_tree()))
		for a: Adventurer in _leaps:
			print("SMOOTH   %s leapt %d times near %s" % [a.display_name, _leaps[a], a.global_position])
			leaps += _leaps[a]
		for a in _jerks:
			jerks += _jerks[a]
		walked = maxi(walked, _last.size())
	_check(leaps == 0, "the town, %d people, %.0f s: %d leaps, %d moved at once (seen or not)" % [walked, secs, leaps, jerks])

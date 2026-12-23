extends SceneTree
## Walks in on everybody in the outpost: greeted by day, asked down from
## upstairs, shown out when one stays, woken at night, bolted out until morning.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/householders_test.gd [-- Cottage02,Bakery] [--shots=DIR with a renderer]

const Lines := preload("res://scripts/outpost/householders_lines.gd")
var _bad := 0
var _ears := Ears.new()


## Hears script errors, which would otherwise pass by unnoticed.
class Ears extends Logger:
	var heard := {}
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _notify: bool, error_type: int, _traces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			heard["%s:%d %s" % [file, line, rationale if rationale != "" else code]] = true


var h: Node
var p: Adventurer
var shots := ""


func _initialize() -> void:
	_run()


func _run() -> void:
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
		elif not a.begins_with("--"):
			only.append_array(a.split(","))
	OS.add_logger(_ears)
	RenderingServer.render_loop_enabled = false   # drawn only for a picture
	await process_frame
	SaveGame.intro_done = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	WorldTime.frozen = true
	WorldTime.set_time(3, 12.0)
	for i in 3000:
		await process_frame
		h = main.get_node_or_null("Householders")
		if h and not h.houses.is_empty() and not h.hosts.intro_active:
			break
		if h and h.hosts and i > 600:
			h.hosts.intro_active = false
	p = main.get_node("Player")
	p.get_node("PlayerController").set_physics_process(false)
	_check(h.houses.size() == Lines.HOUSES.size(), "every household has its house: %d of %d" % [h.houses.size(), Lines.HOUSES.size()])
	var d := 3
	for house: Dictionary in h.houses:
		if only.is_empty() or house.name in only:
			d += 1
			await _house(house, d)
	_check(_ears.heard.is_empty(), "no script errors %s" % [_ears.heard.keys()])
	print("OWNERS %s" % ("all good" if _bad == 0 else "%d FAILED" % _bad))
	OS.kill(OS.get_process_id())


func _check(ok: bool, what: String) -> void:
	print("OWNERS %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_bad += 1


func _house(house: Dictionary, d: int) -> void:
	var nm: String = house.name
	var kind: String = h._kind(house)
	var node: Node3D = house.node
	var says: Dictionary = house.says
	WorldTime.set_time(d, 12.0)
	var ground: Vector3 = node.to_global(house.facts.ways[0][0])
	await _put(node.to_global(Vector3(0, 0.2, 30)))
	await _put(ground)
	if kind != "shop":
		await _until(func() -> bool: return is_instance_valid(h.owner_) and h.owner_.visible, 5.0)
		_check(is_instance_valid(h.owner_), "%s: %s is at home" % [nm, says.who])
	if kind == "home":
		await _until(func() -> bool: return h.last_said == "hello", 3.0)
		_check(h.last_said == "hello", nm + ": greeted at the door")
		await _wait(6.0)
		_check(h._step == 0, nm + ": left alone downstairs by day")
		if is_instance_valid(h.owner_):
			await _shot(nm + "_day", h.owner_)
	# where one shouldn't be
	var up := Vector3.INF
	for f in range(1, (house.facts.floors as Array).size()):
		var q: Vector3 = node.to_global(house.facts.ways[f - 1][-1])
		if h.private_at(house, q):
			up = q
			break
	if up == Vector3.INF and not (house.facts.rooms as Array).is_empty():
		var r: Array = house.facts.rooms[0]
		up = node.to_global(Vector3(r[1].get_center().x, house.facts.floors[r[0]], r[1].get_center().y))
	var out: int = h.shown_out
	if up != Vector3.INF:
		h.last_said = ""
		await _put(up)
		await _until(func() -> bool: return h.last_said == "up", 3.0)
		_check(h.last_said == "up", nm + ": asked down from upstairs")
		await _until(func() -> bool: return h.last_said == "up2", 20.0)
		if is_instance_valid(h.owner_):
			var far: float = h.owner_.global_position.distance_to(p.global_position)
			_check(far < (3.2 if nm != "Windmill" else 5.0), nm + ": came up after you (%.1f m away)" % far)
			await _shot(nm + "_asked", h.owner_)
		await _put(ground)
		await _wait(1.0)
		_check(h._step == 0 and h.shown_out == out and h.last_said == "left", nm + ": fine once you go down")
		await _put(up)
		await _until(func() -> bool: return h.shown_out > out, 26.0)
		_check(h.shown_out == out + 1, nm + ": shown out for staying")
		await _wait(1.5)
		_check(not h.private_at(house, p.global_position), nm + ": and not left standing in the room")
	else:
		up = node.to_global(house.facts.ways[0][-1])
	# at night
	WorldTime.set_time(d, 23.5)
	await _put(node.to_global(Vector3(0, 0.2, 30)))
	h.last_said = ""
	out = h.shown_out
	await _put(ground)
	if kind == "home":
		await _until(func() -> bool: return is_instance_valid(h.owner_) and h.owner_.visible, 5.0)
		if is_instance_valid(h.owner_) and h._in_bed:
			await _shot(nm + "_asleep", h.owner_)
		await _until(func() -> bool: return h.last_said == "woken", 8.0)
		_check(h.last_said == "woken", nm + ": woken by somebody downstairs")
		await _until(func() -> bool: return h.last_said == "night", 18.0)
		if is_instance_valid(h.owner_):
			var far: float = h.owner_.global_position.distance_to(p.global_position)
			print("OWNERS       %s is %.1f m away, on floor %d" % [says.who, far, h.floor_at(house, h.owner_.global_position)])
			await _shot(nm + "_night", h.owner_)
	else:
		await _wait(6.0)
		_check(h._step == 0, nm + ": nobody minds downstairs at night")
		await _put(up)
		await _until(func() -> bool: return h.last_said == "night", 9.0)
		_check(h.last_said == "night", nm + ": angry upstairs at night")
		if is_instance_valid(h.owner_):
			await _shot(nm + "_night", h.owner_)
	await _until(func() -> bool: return h.shown_out > out, 20.0)
	_check(h.shown_out == out + 1, nm + ": shown out at night")
	await _wait(1.5)
	if kind == "home":
		_check(h.floor_at(house, p.global_position) < 0, nm + ": stands in the street")
		var door: TownDoor = node.get_node("Door")
		_check(door.barred() and not door.is_open, nm + ": the door is bolted")
		h.last_said = ""
		h._refused = -99.0
		door.refuse()
		_check(h.last_said == "shut", nm + ": and somebody answers from behind it")
		WorldTime.set_time(d + 1, 6.2)
		await _wait(0.6)
		_check(not door.barred(), nm + ": open again in the morning")


func _put(at: Vector3) -> void:
	p.global_position = at + Vector3(0, 0.1, 0)
	p.velocity = Vector3.ZERO
	p.move_intent = Vector3.ZERO
	await _wait(0.5)


func _wait(s: float) -> void:
	for i in int(s * 60.0):
		await physics_frame


func _until(what: Callable, s: float) -> void:
	for i in int(s * 60.0):
		if what.call():
			return
		await physics_frame


func _shot(nm: String, of: Node3D) -> void:
	if shots == "":
		return
	var cam := Camera3D.new()
	root.add_child(cam)
	var at := of.global_position + Vector3(0, 1.1, 0)
	var from := p.global_position + Vector3(0, 1.75, 0)
	var way := from - at
	way.y = 0.0
	if way.length() < 1.6 or way.length() > 4.0:
		way = of.global_basis * Vector3(0.6, 0, -2.4)
	cam.global_position = at + way.normalized() * 2.3 + Vector3(0, 0.5, 0)
	cam.look_at(at)
	cam.fov = 60
	cam.near = 0.05
	cam.far = 14.0
	cam.make_current()
	for i in 3:
		await process_frame
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [shots, nm], 0.9)
	cam.queue_free()

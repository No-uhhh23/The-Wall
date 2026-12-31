extends SceneTree
## E means the one you look at (AimedAt), in the real town: Fen beside you, Wenna Grey behind her counter, the shop door.
##   godot --headless --fixed-fps 60 --path . --script res://tests/aimed_at_test.gd        about 2 minutes

var bad := 0
var p: Adventurer
var hosts: Node


func _initialize() -> void:
	_go.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("[aim] ", "ok    " if ok else "FAIL  ", what)
	bad += 0 if ok else 1


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _said() -> String:
	return "" if hosts._current.is_empty() else String(hosts._current.text.call())


func _look_at(at: Vector3) -> void:
	var pc := p.get_node("PlayerController")
	for k in 3:      # the camera stands aside of the shoulder, so its line turns a little as it goes round
		var eye := root.get_camera_3d().get_camera_transform().origin
		pc._yaw += angle_difference(Vector2(-root.get_camera_3d().global_basis.z.x, -root.get_camera_3d().global_basis.z.z).angle_to(Vector2(at.x - eye.x, at.z - eye.z)), 0.0)
		await _wait(25)


func _go() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	RenderingServer.render_loop_enabled = false
	SaveGame.new_game("shadow", "male")
	root.get_node("Journey").finish_intro()
	change_scene_to_file("res://scenes/main.tscn")
	while not (current_scene and current_scene.has_node("OutpostHosts") and root.get_node("Loading")._curtain == null):
		await process_frame
	hosts = current_scene.get_node("OutpostHosts")
	p = current_scene.get_node("Player")
	await _wait(120)
	WorldTime.minutes = floorf(WorldTime.minutes / 1440.0) * 1440.0 + 11 * 60
	var merchants: Node = current_scene.find_children("*", "OutpostMerchants", true, false)[0]
	var wenna: Dictionary = merchants.stands.filter(func(s): return s.shop.id == "fletcher")[0]
	var fen: Dictionary = merchants.stands.filter(func(s): return s.shop.id == "stall_bolts")[0]
	var to_door: Vector3 = Basis(Vector3.UP, wenna.yaw) * Vector3.FORWARD
	var side := to_door.cross(Vector3.UP)
	p.global_position = wenna.pos + to_door * 2.3 + Vector3(0, 0.1, 0)
	await _wait(120)
	print("[aim] to Wenna %.2f m, to Fen %.2f m" % [p.global_position.distance_to(wenna.pos), p.global_position.distance_to(fen.pos)])
	fen.pos = p.global_position + side * 1.2 + to_door * 0.5      # beside you, as in Noah's picture
	if fen.body:
		fen.body.global_position = fen.pos
	await _look_at(wenna.pos)
	_check(_said().begins_with("Trade with Wenna"), "Wenna in the middle, Fen nearer: \"%s\"" % _said())
	var pc := p.get_node("PlayerController")
	var from: float = pc._yaw
	await _look_at(fen.pos)
	_check(_said() == "Talk to Fen", "looking at Fen: \"%s\"" % _said())
	var way := angle_difference(pc._yaw, from)
	var turns := 0
	var was := _said()
	for k in 240:      # slowly back to Wenna, with a hand that shakes
		pc._yaw += way / 240.0 + sin(k * 2.1) * 0.02
		await process_frame
		if _said() != was:
			turns += 1
			was = _said()
	_check(turns == 1, "the prompt changed %d time(s) on the way back" % turns)
	var door: Node3D = null
	var keeper := root.get_node("DoorKeeper")
	for d: Node3D in keeper.doors:
		if door == null or d.global_position.distance_to(wenna.pos) < door.global_position.distance_to(wenna.pos):
			door = d
	fen.pos = door.global_position + Vector3(0, -900, 0)
	p.global_position = door.global_transform * Vector3(0, 0.1, door.hang + 1.6 * signf(door.to_local(wenna.pos).z))
	await _wait(60)
	await _look_at(door.global_transform * Vector3(0, 0, door.hang))
	_check(_said().contains("door"), "in front of a door: \"%s\"" % _said())
	print("[aim] ", "PASSED" if bad == 0 else "%d FAILED" % bad)
	SaveGame.erase()
	OS.kill(OS.get_process_id())

extends SceneTree
## People out of the picture rest (CharacterLook.rest) and are awake, posed and
## in their place again when the camera turns to them; fighters never rest; the
## hurt still heal.
##   godot --headless --fixed-fps 60 --path . --script res://tests/crowd_rest_test.gd

var fails := 0


## Sees where the body is drawn: after everything else has had its turn.
class Eye extends Node:
	var look: Node3D
	var was := Vector3.INF
	var worst := 0.0
	func _ready() -> void:
		process_priority = 1000
	func _process(_delta: float) -> void:
		if was != Vector3.INF:
			worst = maxf(worst, look.global_position.distance_to(was))
		was = look.global_position


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame      # a sixtieth of a second; without a picture to draw process frames run ahead of the clock


func _run() -> void:
	SaveGame.new_game("shadow", "female")
	PlayerData.ensure_started()
	var stage := Node3D.new()
	root.add_child(stage)
	current_scene = stage
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	stage.add_child(ground)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.8, 0)
	stage.add_child(cam)
	cam.current = true
	var a: Adventurer = load("res://scenes/characters/npc.tscn").instantiate()
	stage.add_child(a)
	a.get_node("NpcBrain").process_mode = Node.PROCESS_MODE_DISABLED
	a.global_position = Vector3(0, 0.1, -45)
	await _frames(60)
	check(not a.look.resting, "in the picture at 45 m: awake")
	cam.rotation.y = PI
	await _frames(16)
	check(a.look.resting and not a.look.is_processing(), "behind you at 45 m: resting")
	a.move_intent = Vector3(1, 0, 0)
	await _frames(120)
	check(a.global_position.x > 2.0, "walks on meanwhile (%.1f m)" % a.global_position.x)
	cam.rotation.y = 0.0
	await _frames(3)
	check(not a.look.resting, "awake three frames after you turn round")
	await _frames(6)
	check(a.look.global_position.distance_to(a.global_position) < 0.4, "and in their place (%.2f m off)" % a.look.global_position.distance_to(a.global_position))
	var eye := Eye.new()
	eye.look = a.look
	stage.add_child(eye)
	await _frames(60)
	var worst := eye.worst
	eye.queue_free()
	check(worst > 0.0 and worst < a.walk_speed / 60.0 * 2.5, "walks smoothly again (longest step %.2f m)" % worst)
	a.move_intent = Vector3.ZERO
	cam.rotation.y = PI
	a.global_position = Vector3(0, 0.1, -6)
	await _frames(16)
	check(not a.look.resting, "behind you but near: awake")
	a.global_position = Vector3(0, 0.1, -20)
	await _frames(16)
	check(a.look.resting, "behind you at 20 m, no shadow: resting")
	WorldTime.shade = Vector3(0, 0, 8)      # a low sun behind them
	await _frames(3)
	check(not a.look.resting, "their long shadow falls past you into the picture: awake")
	WorldTime.shade = Vector3(0, 0, -8)
	await _frames(16)
	check(a.look.resting, "it falls away from you: resting")
	WorldTime.shade = Vector3(8, 0, 0)
	await _frames(16)
	check(a.look.resting, "it falls past behind you: resting")
	CharacterLook.all_awake = true
	await _frames(3)
	check(not a.look.resting, "photo mode wakes everybody")
	CharacterLook.all_awake = false
	WorldTime.shade = Vector3.ZERO
	a.global_position = Vector3(0, 0.1, -45)
	await _frames(16)
	check(a.look.resting, "far again: resting")
	Combat.combatant_of(a)._last_action_msec = Combat.now_msec()
	await _frames(8)
	check(not a.look.resting, "a fighter doesn't rest")
	var h := Combat.health_of(a)
	check(not h.is_processing(), "nothing to heal: idle")
	h.take_damage(10.0)
	var low := h.health
	check(h.is_processing(), "hurt: at work")
	await _frames(60 * 8)
	check(h.health > low, "and heals (%.1f to %.1f)" % [low, h.health])
	h.health = h.max_health
	check(not h.is_processing(), "whole: idle again")
	print("CROWD REST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	OS.kill(OS.get_process_id())

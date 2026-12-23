extends SceneTree
## What a crowd of monsters after you costs each physics tick, and its parts.
## No pictures: scripts and physics only.
##   godot --headless --fixed-fps 60 --path . --script res://tests/mob_chase_cost.gd [-- --mobs=40]

const KINDS: Array[StringName] = [&"revenant", &"revenant_archer", &"revenant_shieldbearer", &"rimefang_wolf", &"thornback_boar"]

var _mobs: Array[Mob] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	seed(4)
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
	stage.add_child(cam)
	cam.current = true
	var you: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	stage.add_child(you)
	Combat.health_of(you).invulnerable = true
	var count := 40
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mobs="):
			count = int(a.substr(7))
	for i in count:
		var m := Mob.create(KINDS[i % KINDS.size()], 5)
		var at := Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * (12.0 + 26.0 * i / count)
		m.position = at + Vector3(0, 0.2, 0)
		stage.add_child(m)
		_mobs.append(m)
	for i in 60:
		await process_frame
	for riding: bool in [false, true]:
		var on := []
		var off := []
		for turn in 16:
			for work: bool in [true, false]:
				for m in _mobs:
					if m.state != Mob.State.ATTACK:
						m.target = you
						m.state = Mob.State.CHASE
					m.home = you.global_position
					m.set_physics_process(work)
				for i in 20:
					if riding:      # past them all, at a gallop
						you.global_position = Vector3(sin(turn + i * 0.05), 0.0, cos(turn + i * 0.05)) * 12.0
					cam.global_position = you.global_position + Vector3(0, 2, 4)
					var t := Time.get_ticks_usec()
					await process_frame
					(on if work else off).append((Time.get_ticks_usec() - t) / 1000.0)
		var busy := _mobs.filter(func(m: Mob) -> bool: return m.state == Mob.State.CHASE).size()
		on.sort()
		off.sort()
		print("CHASE %s: %d monsters (%d chasing, the rest at blows), %.2f ms a tick, %.3f each" % ["you gallop past" if riding else "you stand still",
			_mobs.size(), busy, on[on.size() / 2] - off[off.size() / 2], (on[on.size() / 2] - off[off.size() / 2]) / _mobs.size()])
	for part: Array in [["_valid_target", [you]], ["_must_wait", [6.0]], ["_must_wait", [30.0]], ["_choose_attack", [30.0]], ["_closest_range", []], ["_standoff_range", []],
			["_stand_range", []], ["_shoulder_out", [0.0]], ["_update_plate", [0.0]], ["_far_steps", []], ["_leashed", []], ["_think", []], ["_move", [Vector3.FORWARD * 3.0, null, 1.0 / 60]], ["move_and_slide", []]]:
		var t := Time.get_ticks_usec()
		for r in 20:
			for m in _mobs:
				m.callv(part[0], part[1])
		print("CHASE   %-16s %-34s %6.1f us each" % [part[0], str(part[1]).left(34), (Time.get_ticks_usec() - t) / 20.0 / _mobs.size()])
	OS.kill(OS.get_process_id())

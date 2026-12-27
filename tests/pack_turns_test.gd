extends SceneTree
## A pack never lands its blows in one instant, and none of it stands idle.
## godot --headless --fixed-fps 60 --path . --script res://tests/pack_turns_test.gd -- --no-mobs

const ADV := "res://scenes/characters/adventurer.tscn"
var bad := 0
var world: Node3D


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print(("ok   " if good else "FAIL ") + what)
	bad += int(not good)


## Stands before `band` for 12 s. Returns the most lost within a quarter second,
## in blows of one archer's first arrow, and how often each opened an attack.
func _stand(band: Array, bosses := false) -> Dictionary:
	var you: Adventurer = load(ADV).instantiate()
	world.add_child(you)
	you.global_position = Vector3(0, 0.1, 0)
	await physics_frame
	var health := Combat.health_of(you)
	health.max_health = 99999.0
	health.health = 99999.0
	var mobs: Array[Mob] = []
	for k in band.size():
		var m := Mob.create(band[k], 20)
		m.position = Vector3(k * 2.5 - band.size() * 1.25, 0.4, -14)
		m.home = m.position
		world.add_child(m)
		m.ground_height = func(_x: float, _z: float) -> float: return 0.0
		m.is_boss = bosses
		mobs.append(m)
	await physics_frame
	for m in mobs:
		m.target = you
		m._set_state(Mob.State.CHASE)
	var past: Array[float] = []
	var worst := 0.0
	var opened := {}
	var was := {}
	for i in 60 * 12:
		await physics_frame
		past.append(health.health)
		worst = maxf(worst, past[maxi(past.size() - 16, 0)] - health.health)
		for m in mobs:
			var on := m.state == Mob.State.ATTACK
			if on and not was.get(m, false):
				opened[m] = int(opened.get(m, 0)) + 1
			was[m] = on
	var single := 15.0 * mobs[0]._damage_mult
	for m in mobs:
		m.queue_free()
	you.queue_free()
	await physics_frame
	return {"worst": worst / single, "opened": opened.values()}


func _run() -> void:
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	world.add_child(ground)
	var b := &"gale_bowman"
	var g := &"gale_guard"
	var one := await _stand([b])
	ok(one.worst > 1.2 and one.worst < 1.5, "both arrows of a fork hit, the second for a third (%.2f)" % one.worst)
	for band: Array in [[b, b, b], [b, b, b, b, b, b], [g, g, b, b], [g, g, g]]:
		var r := await _stand(band)
		# An archer who steps back while drawing lands up to 0.15 s late: a light shove may touch his arrow.
		ok(r.worst < 2.2, "%s: no two full blows in one instant (%.2f)" % [band, r.worst])
		ok(r.opened.size() >= mini(band.size(), 2) and (g in band or (r.opened.size() == band.size() and r.opened.min() >= 2)), "each gets its turn (%s)" % [r.opened])
	var kings := await _stand([b, b, b], true)
	ok(kings.worst > 3.0, "bosses keep their own time (%.2f)" % kings.worst)
	print("RESULT pack turns: %d failed" % bad)
	OS.kill(OS.get_process_id())

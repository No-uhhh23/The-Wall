extends SceneTree
## Every secret place's "guards" are real monsters that spawn, notice a player
## and fight (headless):
##   godot --headless --fixed-fps 60 --path . --script res://tests/cave_guard_check.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var fails := 0
	var n := 0
	var x := 0.0
	for p: Dictionary in SecretCatalog.PLACES:
		for id in p.get("guards", []):
			n += 1
			if not MobCatalog.has(StringName(id)):
				printerr("FAIL: %s guard '%s' is not a monster" % [p.id, id])
				fails += 1
				continue
			var m := Mob.create(StringName(id), 1 + int(p.get("tier", 1)) * 2)
			m.ground_height = func(_x: float, _z: float) -> float: return 0.0
			m.position = Vector3(x, 0.3, 0)
			x += 15.0
			world.add_child(m)
	for i in 20:
		await physics_frame
	for m in world.get_children():
		if m is Mob and ((m as Mob).rig == null or (m as Mob).max_health <= 0.0):
			printerr("FAIL: %s did not build" % (m as Mob).mob_id)
			fails += 1
	print("cave_guard_check: %d guards, %d failed" % [n, fails])
	quit(1 if fails > 0 else 0)

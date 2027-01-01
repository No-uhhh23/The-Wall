extends SceneTree
## Headless check that every mount keeps its gallop, whatever happens to the
## rider's own numbers in the saddle: experience, a level, a ring put on, a
## speed buff starting and running out. (Each of those used to put the rider
## back on their own two feet's speeds until they got down and up again.)
## Run: godot --headless --path . --fixed-fps 60 --script res://tests/mount_sprint_test.gd

var fails := 0
var p: Adventurer
var world: Node3D


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	Controls.apply()   # the game registers its key actions at boot
	MountVault.skipped = true
	SaveGame.extra = {}
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	world.add_child(ground)
	p = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	await _frames(30)
	var foot := await _speed()
	_check(absf(foot - p.sprint_speed) < 0.2, "sprints on foot (%.1f m/s)" % foot)

	var happenings := {
		"experience": func(): PlayerData.add_xp(1),
		"a level": func(): PlayerData.add_xp(PlayerData.xp_to_next()),
		"equipment": func(): PlayerData.notifier.changed.emit("equipment"),
		"a speed buff": func(): SkillRuntime.add_buff("test_haste", 600.0, {"move_speed_pct": 0.25}),
		"the buff's end": _end_buff,
	}
	for info: Dictionary in MountCatalog.MOUNTS:
		var m := Mount.new()
		m.info = info
		p.global_position = Vector3(0, 0.05, 0)      # the plain ends some 1300 m out
		m.player = p
		world.add_child(m)
		m.global_position = p.global_position
		await _frames(2)
		m.ride()
		await _frames(5)
		var bad: Array[String] = []
		for what: String in happenings:
			(happenings[what] as Callable).call()
			var v := await _speed()
			if absf(v - float(info.gallop)) > 0.3:
				bad.append("%s: %.1f m/s" % [what, v])
		_check(bad.is_empty(), "%s gallops at %.0f through everything %s" % [info.name, info.gallop, bad])
		if String(info.get("ability", "")) == "fly":
			p.global_position.y += 60.0
			m.take_off()
			PlayerData.add_xp(1)
			var v := await _speed()
			_check(m.flying and absf(v - float(info.fly.boost)) < 0.5, "    and flies at full speed (%.1f of %.0f)" % [v, info.fly.boost])
			m.land()
			p.global_position.y = 0.1
			await _frames(5)
			v = await _speed()
			_check(absf(v - float(info.gallop)) < 0.3, "    and gallops again once down (%.1f)" % v)
		# A buff picked up in the saddle counts on foot, and leaves no trace.
		SkillRuntime.add_buff("test_haste", 600.0, {"move_speed_pct": 0.25})
		m.dismount()
		await _frames(5)
		var hasty := await _speed()
		_end_buff()
		m.ride()
		SkillRuntime.add_buff("test_haste", 600.0, {"move_speed_pct": 0.25})
		_end_buff()
		m.dismount()
		await _frames(5)
		var plain := await _speed()
		_check(absf(hasty - foot * 1.25) < 0.3 and absf(plain - foot) < 0.2,
			"    on foot after: %.1f with a speed buff, %.1f without" % [hasty, plain])
		m.queue_free()
		await _frames(2)
	print("mount sprint: %d failure(s)" % fails)
	quit(1 if fails else 0)


func _end_buff() -> void:
	SkillRuntime.buffs["test_haste"].until = 0
	SkillRuntime.expire_buffs()


## The speed reached by holding forward and Shift, as a player would.
func _speed() -> float:
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _frames(110)
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await _frames(5)
	return v


func _frames(n: int) -> void:
	for i in n:
		await physics_frame

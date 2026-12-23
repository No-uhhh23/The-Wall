extends SceneTree
## How long the game stands still when a rival adventurer shows up beyond the
## Wall (RivalSpawner). Headless, so building time only.
##   LOAD_PACE=0 godot --headless --path . --script res://tests/rival_cost.gd [-- --steps]
## --steps: what each part of building one costs, all at once as it used to be.

var _stage: Node3D
var _me: Adventurer


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	Engine.max_fps = 0
	seed(5)
	SaveGame.new_game("shadow", "female")
	PlayerData.ensure_started()
	_stage = Node3D.new()
	root.add_child(_stage)
	current_scene = _stage
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	_stage.add_child(ground)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 3, 9)
	_stage.add_child(cam)
	cam.current = true
	_me = load("res://scenes/characters/adventurer.tscn").instantiate()
	_stage.add_child(_me)
	_me.global_position = Vector3(0, 0.1, 6)
	for i in 30:
		await process_frame
	if "--steps" in OS.get_cmdline_user_args():
		await _steps()
	else:
		await _rivals()
	OS.kill(OS.get_process_id())


func _steps() -> void:
	for n in 14:
		var t := [Time.get_ticks_usec()]
		var lap := func() -> float:
			var was: int = t[0]
			t[0] = Time.get_ticks_usec()
			return (t[0] - was) / 1000.0
		var npc: Adventurer = load(RivalSpawner.NPC_SCENE).instantiate()
		npc.display_name = "Rival %d" % n
		var a: float = lap.call()
		_stage.add_child(npc)
		npc.global_position = Vector3(n * 3 - 20, 0.2, -6)
		var b: float = lap.call()
		Combat.combatant_of(npc).equip(WeaponData.make(RivalSpawner.KITS[n % 12]))
		var c: float = lap.call()
		RivalSpawner.Wardrobe.fighter(npc, 3)
		var d: float = lap.call()
		var after := []
		for i in 4:
			await process_frame
			after.append(snappedf(lap.call(), 0.1))
		print("%-10s %-7s instantiate %5.1f  add %6.1f  weapon %5.1f  clothes %5.1f  then %s" % [npc.class_id, npc.sex, a, b, c, d, after])


func _rivals() -> void:
	for sex: String in CharacterLook.BASE_VRM:   # you always come from the outpost, where both have been seen
		var known: Adventurer = load(RivalSpawner.NPC_SCENE).instantiate()
		known.sex = sex
		known.class_id = "shadow"
		_stage.add_child(known)
		known.queue_free()
	for i in 20:
		await process_frame
	var spawner := RivalSpawner.new()
	spawner.player = _me
	spawner.max_rivals = 0      # called by hand below
	_stage.add_child(spawner)
	var bad := 0
	for n in 14:
		var reading := 0.0
		var before := Time.get_ticks_usec()
		var frames := 0
		while not is_instance_valid(spawner._waits):
			await process_frame
			frames += 1
			reading = maxf(reading, (Time.get_ticks_usec() - before) / 1000.0)
			before = Time.get_ticks_usec()
		before = Time.get_ticks_usec()
		var npc := spawner.spawn_one() as Adventurer
		var worst := (Time.get_ticks_usec() - before) / 1000.0
		var add := worst
		for i in 12:      # weapon, then one piece of armour each frame
			before = Time.get_ticks_usec()
			await process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - before) / 1000.0)
		var on := Equipment.of(npc).get_all().size()
		if on < 1 or npc.look.get_node_or_null("VrmBody") == null:
			bad += 1
		print("%-7s %-7s built in %3d frames, longest %5.1f ms (body piece %4.1f)   appears %5.1f ms, longest frame after %5.1f ms   %d pieces" % [npc.class_id, npc.sex, frames, reading, npc.look.longest_step, add, worst, on])
		spawner.rivals.erase(npc)
		npc.queue_free()
		for i in 4:
			await process_frame
	print("RIVALS %s" % ["OK" if bad == 0 else "FAILED: %d without body or clothes" % bad])

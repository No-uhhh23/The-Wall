extends SceneTree
## Real arrows at the heads of creatures that stand, walk and strike: each must hit, stick there and move along; the
## aim in the middle of the picture must find the head too; one just past it must not hit. Headless, ~20 s:
##   godot --headless --path . --fixed-fps 60 --script res://tests/head_shot_test.gd

const KINDS: Array[StringName] = [&"veilneck", &"hush_elk", &"shardhorn_stag", &"glacier_wyrm", &"veil_cobra", &"crag_gryphon",
	&"duskwing_bat", &"cloud_ray", &"hoarback_mammoth", &"barkhide_treant", &"rimecoil", &"aldervane", &"rootwarden"]

var fails := 0
var checks := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _initialize() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var i := 0
	for id in KINDS:
		i += 1
		var m := Mob.create(id, 1)
		m.ai_enabled = false
		m.ground_height = func(_x: float, _z: float) -> float: return 0.0
		m.position = Vector3(i * 60.0, 0, 0)
		world.add_child(m)
		m.set_physics_process(false)
		m.health = 1e9
		for pose in 3:
			m.rig.move_speed = 3.0 if pose == 1 else 0.0
			if pose == 2:
				var a: Dictionary = (m.def.get("attacks", [{}]) as Array)[0]
				m.rig.play(StringName(a.get("anim", "bite")), 0.2, 0.2, 1.0, 0.3, a)
			for f in 24:
				await physics_frame
			var head := _head(m)
			for side: float in [-1.0, 1.0]:
				var was := m.health
				var from := head + Vector3(side * 12.0, 1.0, -2.0)
				var p := Projectile.fire(world, from, (head - from).normalized(), 60.0, 5.0, {"type": &"pierce"}, "arrow")
				for f in 20:
					await physics_frame
				ok(m.health < was, "%s: an arrow at the head hits (pose %d, side %d)" % [id, pose, side])
				ok(is_instance_valid(p) and m.is_ancestor_of(p), "%s: and sticks in the body" % id)
				if is_instance_valid(p):
					p.queue_free()
		var was := m.health
		var top := _head(m) + Vector3(0, 4.0 * m.rig.size + 3.0, 0)
		Projectile.fire(world, top + Vector3(12, 0, 0), Vector3.LEFT, 60.0, 5.0, {"type": &"pierce"}, "arrow")
		for f in 20:
			await physics_frame
		ok(m.health == was, "%s: one over its head misses" % id)
	# the hero's aim, in the middle of the picture
	var hero: CharacterBody3D = load("res://scenes/characters/player.tscn").instantiate()
	hero.position = Vector3(0, 0, 200)
	world.add_child(hero)
	var prey := Mob.create(&"veilneck", 1)
	prey.ai_enabled = false
	prey.position = Vector3(0, 0, 170)
	world.add_child(prey)
	await physics_frame
	await physics_frame
	prey.set_physics_process(false)
	hero.set_physics_process(false)
	var hands: Node = hero.get_node("PlayerCombatInput")
	var eye: Camera3D = hands._camera
	eye.global_position = Vector3(1, 2.4, 205)
	eye.look_at(_head(prey))
	eye.force_update_transform()
	var aim: Vector3 = hands._screen_aim_point()
	ok(aim.distance_to(_head(prey)) < 0.6, "the aim rests on the head, not behind it (%.1f m off)" % aim.distance_to(_head(prey)))
	hero.queue_free()
	prey.queue_free()
	# what it costs to ask 60 creatures a frame, all near the line
	var herd: Array[Mob] = []
	for k in 60:
		var m := Mob.create(&"veilneck", 1)
		m.ai_enabled = false
		m.position = Vector3(k % 6 * 1.2 - 3.0, 0, 100 + k * 3)
		world.add_child(m)
		herd.append(m)
	await physics_frame
	for m in herd:
		m.part_hit(Vector3.ZERO, Vector3.ONE)
	var t := Time.get_ticks_usec()
	for n in 20:
		for m in herd:
			m.part_hit(Vector3(0, 1.5, 90), Vector3(0, 1.5, 390))
	print("60 creatures in line: %.2f ms" % ((Time.get_ticks_usec() - t) / 20000.0))
	t = Time.get_ticks_usec()
	for n in 20:
		for m in herd:
			m.part_hit(Vector3(0, 1.5, 90), Vector3(300, 1.5, 90))
	print("60 creatures aside: %.2f ms" % ((Time.get_ticks_usec() - t) / 20000.0))
	t = Time.get_ticks_usec()
	MobParts.new(herd[0].rig)
	print("first time for one: %.2f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	print("%d checks, %d failed" % [checks, fails])
	OS.kill(OS.get_process_id()) if fails == 0 else quit(1)


## The middle of its head's boxes.
func _head(m: Mob) -> Vector3:
	m.part_hit(Vector3.ZERO, Vector3.ONE)
	var parts: MobParts = m._parts
	for key: String in ["head", "face", "body"]:
		var on: Node3D = m.rig.pivots.get(key)
		if parts._boxes.has(on):
			return on.global_transform * ((parts._boxes[on][0][0] as Transform3D).origin)
	return m.rig.mouth.global_position

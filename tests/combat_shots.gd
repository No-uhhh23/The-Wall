extends SceneTree
## Renders the held combat poses and a live exchange with slash trails, and
## saves user://shots/combat_*.png. Needs a renderer (not --headless).
## Run: godot --audio-driver Dummy --path . --script res://tests/combat_shots.gd
##   optional: -- --env=combat   (lighting preset)

const ADV := "res://scenes/characters/adventurer.tscn"

var world: Node3D
var cam: Camera3D


func _initialize() -> void:
	await process_frame
	var env_name := "outpost_day"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--env="):
			env_name = a.substr(6)
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment(env_name)
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	ground.material_override = load("res://art/materials/ground_grass.tres")
	floor_body.add_child(ground)
	world.add_child(floor_body)
	cam = Camera3D.new()
	cam.fov = 45
	world.add_child(cam)
	ArtStyle.add_post(cam)
	DirAccess.make_dir_recursive_absolute("user://shots")

	# 1. Held strike poses, one weapon each.
	var strikes := [
		["sword", "sweep_strike", "metal"], ["sword", "over_strike", "dragon"], ["hammer", "slam_strike", "life"],
		["spear", "thrust_strike", "water"], ["crossbow", "aim_xbow", "shadow"], ["bow", "draw_bow", "life"],
		["staff", "cast_strike", "water"], ["sword+shield", "block_shield", "metal"],
	]
	var winds := [
		["sword", "sweep_wind", "metal"], ["sword", "over_wind", "dragon"], ["hammer", "slam_wind", "life"],
		["spear", "thrust_wind", "water"], ["greatsword", "guard_2h", "shadow"], ["dagger", "back_wind", "dragon"],
		["staff", "nova_wind", "water"], ["fists", "guard_fists", "metal"],
	]
	for set_ in [["strikes", strikes], ["windups", winds]]:
		var people := []
		for i in set_[1].size():
			var e: Array = set_[1][i]
			people.append(_posed(e[0], e[1], e[2], Vector3((i % 4) * 2.2 - 3.3, 0.05, -(i / 4) * 3.0)))
		await _frames(40)
		for i in people.size():
			var p: Node3D = people[i]
			for v in [["front", Vector3(-1.6, 1.5, -3.4)], ["side", Vector3(-3.6, 1.3, -0.4)]]:
				for q in people:
					q.visible = q == p
				cam.look_at_from_position(p.global_position + v[1], p.global_position + Vector3(0, 1.0, 0))
				await _frames(2)
				await _save("pose_%s_%d_%s" % [set_[0], i, v[0]])
		for p in people:
			p.queue_free()
		await _frames(3)

	# 2. A live exchange: sword vs hammer, captured in the hold after the strike.
	var a := _fighter("Aldra", "sword", "metal", Vector3(-0.9, 0.05, 0))
	var b := _fighter("Bram", "hammer", "dragon", Vector3(0.9, 0.05, 0))
	await _frames(20)
	_face(a, b)
	_face(b, a)
	var ca := Combat.combatant_of(a)
	var cb := Combat.combatant_of(b)
	ca.lock_target = b
	cb.lock_target = a
	ca.want_light = true
	await _until(func(): return ca._phase == 2, 120)
	_shot("x", Vector3(0.5, 1.7, -4.2), Vector3(0, 1.0, 0))
	await _save("combat_exchange_sword")
	await _frames(40)
	cb.want_heavy = true
	await _until(func(): return cb._phase == 2, 160)
	await _frames(2)
	await _save("combat_exchange_hammer")
	ca.want_block = true
	await _frames(30)
	cb.want_light = true
	await _until(func(): return cb._phase == 2, 160)
	await _save("combat_exchange_block")
	quit()


func _posed(kind: String, pose: String, cls: String, pos: Vector3) -> Adventurer:
	var a := _fighter(kind, kind.split("+")[0], cls, pos)
	if kind.ends_with("+shield"):
		Combat.combatant_of(a).equip(WeaponData.make("shield"))
	var c := Combat.combatant_of(a)
	c.set_physics_process(false)
	c.state = Combatant.State.ATTACK
	c._set_pose(CombatMoves.pose(pose, CombatMoves.STANCE if not pose.begins_with("guard") else {}), 30.0)
	a.get_node("NameLabel").text = pose
	return a


func _fighter(name: String, kind: String, cls: String, pos: Vector3) -> Adventurer:
	var a: Adventurer = load(ADV).instantiate()
	a.display_name = name
	a.class_id = cls
	a.sex = "male" if randf() < 0.5 else "female"
	world.add_child(a)
	a.global_position = pos
	a.get_node("NpcCombatBrain").set_physics_process(false)
	Combat.combatant_of(a).equip(WeaponData.make(kind))
	return a


func _face(a: Node3D, b: Node3D) -> void:
	var d := b.global_position - a.global_position
	a.rotation.y = atan2(-d.x, -d.z)


func _shot(_n: String, from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(cond: Callable, max_frames: int) -> void:
	for i in max_frames:
		if cond.call():
			return
		await physics_frame


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "user://shots/%s.png" % name
	root.get_texture().get_image().save_png(path)
	print("saved ", ProjectSettings.globalize_path(path))

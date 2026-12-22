extends SceneTree
## Dead bodies on slopes (scripts/combat/ground_rest.gd): every monster and boss, a person and
## their loot, on level ground, 20, 35 and 50 degrees. Each must lie along the slope, touch it as it
## touches level ground, and have its loot beside it.
##   godot --headless --fixed-fps 60 --path . --script res://tests/rest_test.gd [-- --only=thornkin,rimeclaw]

const SLOPES := [0.0, 20.0, 35.0, 50.0]

var fails := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	for i in SLOPES.size():
		var hill := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(400, 2, 160)
		cs.shape = box
		cs.position.y = -1
		hill.add_child(cs)
		hill.rotation.x = deg_to_rad(SLOPES[i])
		world.add_child(hill)
		hill.global_position = Vector3(i * 1000.0, 0, 0)
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	for id: StringName in MobCatalog.ids():
		if only.is_empty() or String(id) in only:
			await _monster(world, id)
	if only.is_empty():
		await _person(world, "male")
		await _person(world, "female")
	print("rest_test: %d checks, %d failed" % [checks, fails])
	quit(1 if fails else 0)


## Distance of the lowest joint from the slope it lies on.
func _low(joints: Array, normal: Vector3, origin: Vector3) -> float:
	var low := INF
	for j: Vector3 in joints:
		low = minf(low, (j - origin).dot(normal))
	return low


func _monster(world: Node3D, id: StringName) -> void:
	var out := []
	for i in SLOPES.size():
		var m := Mob.create(id, 1)
		m.ai_enabled = false
		m.position = Vector3(i * 1000.0, (2.0 if m.flying else 0.0), 0)   # first: four in one spot shove each other
		world.add_child(m)
		m.rotation.y = 0.7
		m.corpse_time = 60.0
		out.append(m)
	for f in 20:
		await physics_frame
	var bags := []
	for m: Mob in out:
		m.take_damage(m.max_health * 5.0, null, {})
		var style := StringName(MobDeath.STYLES[m.rig.plan][0])
		m.rig.die(&"boss" if m.is_boss else style, 1.0)
		var bag := LootBag.new()
		bag.gold = 5
		world.add_child(bag)
		bag.global_position = m.global_position
		bag.follow(m)
		bags.append(bag)
	for f in (900 if out[0].is_boss else 600):
		await physics_frame
	var level := 0.0
	for i in out.size():
		if not is_instance_valid(out[i]):
			continue      # burst into shards
		var m: Mob = out[i]
		var n := Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(SLOPES[i]))
		var o := Vector3(i * 1000.0, 0, 0)
		var joints := []
		for k in m.rig.pivots:
			if m.rig.pivots[k] is Node3D:
				joints.append((m.rig.pivots[k] as Node3D).global_position)
		var low := _low(joints, n, o)
		if i == 0:
			level = low
		var off := rad_to_deg(m.rig.global_basis.y.normalized().angle_to(n))
		var sz := m.collision_size().x
		_check(off < 4.0, "%s on %d deg lies %.0f deg off the slope" % [id, SLOPES[i], off])
		_check(absf(low - level) < 0.08 + sz * 0.14 + (0.1 if m.flying else 0.0), "%s on %d deg: %.2f m from the slope, %.2f on level ground" % [id, SLOPES[i], low, level])
		_check(m.rest.still, "%s on %d deg came to rest" % [id, SLOPES[i]])
		var slid := (m.global_position - o).length()
		_check(slid < (0.6 if SLOPES[i] < 25.0 else 11.0), "%s on %d deg slid %.1f m" % [id, SLOPES[i], slid])
		_check((bags[i].global_position as Vector3).distance_to(m.rest.middle) < 0.2, "%s on %d deg: loot lies with it" % [id, SLOPES[i]])
		m.queue_free()
	for b in bags:
		b.queue_free()
	await physics_frame


func _person(world: Node3D, sex: String) -> void:
	var level := 0.0
	for i in SLOPES.size():
		var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
		a.sex = sex
		a.position = Vector3(i * 1000.0 + 40.0, 0.1, 0)
		world.add_child(a)
		a.rotation.y = 0.7
		var h := Combat.health_of(a)
		if h == null:
			load("res://scripts/characters/wardrobe.gd").fighter(a, 1)
			h = Combat.health_of(a)
		for f in 30:
			await physics_frame
		Combat.deal_damage(null, a, 9999.0, {})
		for f in 300:
			await physics_frame
		var n := Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(SLOPES[i]))
		var c := Combat.combatant_of(a)
		_check(c != null and c.is_dead() and c.rest != null, "%s on %d deg is dead" % [sex, SLOPES[i]])
		var joints := []
		for k in ["head", "hips", "ankle_l", "ankle_r"]:
			joints.append(a.look.get_slot(k).global_position)
		var o := Vector3(i * 1000.0, 0, 0)
		var low := _low(joints, n, o)
		var head := ((joints[0] as Vector3) - o).dot(n)
		if i == 0:
			level = low
		_check(absf(low - level) < 0.1 and head < 0.45, "%s on %d deg: lowest joint %.2f m off (level %.2f), head %.2f" % [sex, SLOPES[i], low, level, head])
		_check(c.rest.still, "%s on %d deg came to rest" % [sex, SLOPES[i]])
		a.queue_free()
		await physics_frame

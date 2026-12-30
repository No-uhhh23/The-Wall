extends SceneTree
## How the dead lie: which way for which blow, hands and heels on the ground (flat, and on a 20 degree slope), at rest
## nothing works on them, revived they stand as before.   godot --headless --fixed-fps 60 --script tests/lie_test.gd
const Fallen := preload("res://scripts/characters/anim/fallen.gd")
const VrmFace := preload("res://scripts/characters/vrm_face.gd")
const CLASSES := ["metal", "dragon", "shadow", "water", "life"]
var bad := 0
var world: Node3D
var slope := 0.0


func ok(what: String, yes: bool, more := "") -> void:
	if not yes:
		bad += 1
	print("  ", "ok   " if yes else "BAD  ", what, " ", more)


func _initialize() -> void:
	await process_frame
	world = Node3D.new()
	root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.position = Vector3(0, 5, 9)
	cam.look_at(Vector3.ZERO)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(80, 1, 80)
	ground.add_child(shape)
	world.add_child(ground)
	ground.position.y = -0.5

	# 1. The way follows the blow.
	var seen := {}
	for i in 200:
		var dice := i / 200.0
		seen["front " + Fallen.new(Vector3(0.1, 0, 1), dice).way] = true
		seen["side " + Fallen.new(Vector3(1, 0, 0.1), dice).way] = true
		seen["behind " + Fallen.new(Vector3(0.1, 0, -1), dice).way] = true
	var ways := seen.keys()
	ways.sort()
	ok("ways", ways == ["behind front", "behind side", "front back", "front crumpled", "side crumpled", "side side"], str(ways))

	# 2. Ten of them, every way, flat and sloping.
	for deg: float in [0.0, 20.0]:
		slope = deg_to_rad(deg)
		ground.basis = Basis(Vector3.RIGHT, slope)
		ground.position = -ground.basis.y * 0.5
		var all: Array[Adventurer] = []
		for i in 10:
			var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
			a.class_id = CLASSES[i % 5]
			a.sex = "male" if i < 5 else "female"
			var at := ground.basis * Vector3((i % 5) * 3.0 - 6.0, 0, (i / 5) * 4.0 - 2.0)
			a.position = at + Vector3(0, 0.1, 0)
			a.rotation.y = i * 1.3
			world.add_child(a)
			all.append(a)
		for f in 40:
			await physics_frame
		for i in 10:
			var d: Node = all[i].look.get_driver()
			Combat.health_of(all[i]).take_damage(9999.0, null, {})
			var a := i * TAU / 10.0
			d._fallen = Fallen.new(Vector3(sin(a), 0, cos(a)), fmod(i * 0.37 + 0.05, 1.0))
		for f in 330:
			await physics_frame
		var worst := {}
		var deep := 1.0
		var asleep := 0
		for a in all:
			asleep += 1 if a.look.lain else 0
			for key in ["head", "hips", "hand_l", "hand_r", "elbow_l", "elbow_r", "ankle_l", "ankle_r", "knee_l", "knee_r"]:
				var y := (a.look.get_slot(key) as Node3D).global_position.dot(ground.basis.y)
				var k: String = key.split("_")[0]
				worst[k] = maxf(worst.get(k, 0.0), y)
				deep = minf(deep, y)
		var said := ""
		for k: String in worst:
			said += "%s %.0f, " % [k, worst[k] * 100.0]
		ok("%d degrees: hands and heels at most 8 cm up" % int(deg), worst.hand <= 0.08 and worst.ankle <= 0.08, "highest in cm: " + said)
		ok("nothing in the ground", deep > 0.02, "%.3f" % deep)
		ok("all at rest", asleep == 10, str(asleep))
		if deg == 0.0:
			await _cost(all)
			var one := all[2]
			var rig: Node3D = one.look.get_node("Rig")
			one.global_position.x += 0.6
			for f in 5:
				await physics_frame
			ok("shoved: posed again", not one.look.lain)
			for f in 90:
				await physics_frame
			Combat.health_of(one).revive()
			for f in 60:
				await physics_frame
			var head: float = one.look.get_slot("head").global_position.y - one.global_position.y
			ok("revived: on their feet", rig.transform.is_equal_approx(Transform3D.IDENTITY) and head > 1.2 and not one.look.lain, "head %.2f" % head)
			ok("clothes hang again, eyes open", one.look.get_node("ClothDriver").lying == 0.0 and not VrmFace.of(one).shut)
		for a in all:
			a.queue_free()
		await process_frame
	print("RESULT lie_test ", "PASS" if bad == 0 else "FAIL", " bad ", bad)
	OS.kill(OS.get_process_id())


func _cost(all: Array[Adventurer]) -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	var took := []
	for there in [true, false]:
		for a in all:
			a.process_mode = Node.PROCESS_MODE_INHERIT if there else Node.PROCESS_MODE_DISABLED
		for f in 10:
			await process_frame
		var t := Time.get_ticks_usec()
		for f in 60:
			await process_frame
		took.append((Time.get_ticks_usec() - t) / 60000.0)
	for a in all:
		a.process_mode = Node.PROCESS_MODE_INHERIT
	print("  cost of ten at rest: %.2f ms a frame, switched off %.2f" % took)

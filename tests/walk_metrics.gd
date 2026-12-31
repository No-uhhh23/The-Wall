extends SceneTree
## Measures the walk and run: steps per second, how far the hips and head bob,
## and how much the head jerks frame to frame. Headless is fine:
##   godot --headless --path . --fixed-fps 60 --script res://tests/walk_metrics.gd
## Human reference: walking ~1.8-2.0 steps/s, jogging ~2.6-2.8, sprinting
## ~3.0-3.3; head bob ~3-6 cm walking, ~6-9 cm running. The sprint is kept under 3.5 cm on purpose.

const ADV := "res://scenes/characters/adventurer.tscn"


func _initialize() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2000, 1, 2000)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var fails := 0
	for spec in [["slow walk", 0.4, false], ["walk (default)", 1.0, false], ["sprint", 1.0, true]]:
		var a: Adventurer = load(ADV).instantiate()
		a.class_id = "life"
		a.sex = "male"
		world.add_child(a)
		a.global_position = Vector3.ZERO
		var brain := a.get_node_or_null("NpcCombatBrain")
		if brain:
			brain.set_physics_process(false)
			brain.set_process(false)
		for i in 5:
			await process_frame
		a.move_intent = Vector3(0, 0, -spec[1])
		a.wants_sprint = spec[2]
		for i in 90:
			await process_frame
		var look: CharacterLook = a.look
		var tl: Node3D = look.get_slot("thigh_l")
		var tr: Node3D = look.get_slot("thigh_r")
		var hips: Node3D = look.get_slot("hips")
		var head: Node3D = look.get_slot("head")
		var steps := 0
		var last_sign := 0.0
		var hip_min := 9.0
		var hip_max := -9.0
		var head_min := 9.0
		var head_max := -9.0
		var jerk := 0.0
		var prev_v := 0.0
		var prev_y := 0.0
		var frames := 240
		for i in frames:
			await process_frame
			var d := tl.rotation.x - tr.rotation.x
			var sg := signf(d)
			if last_sign != 0.0 and sg != 0.0 and sg != last_sign:
				steps += 1
			if sg != 0.0:
				last_sign = sg
			hip_min = minf(hip_min, hips.position.y)
			hip_max = maxf(hip_max, hips.position.y)
			var hy := head.global_position.y - a.global_position.y
			head_min = minf(head_min, hy)
			head_max = maxf(head_max, hy)
			var v := (hy - prev_y) * 60.0
			if i > 1:
				jerk = maxf(jerk, absf(v - prev_v) * 60.0)
			prev_v = v
			prev_y = hy
		var sps := steps / (frames / 60.0)
		var spd := Vector2(a.velocity.x, a.velocity.z).length()
		print("%-15s speed %.1f m/s  steps/s %.2f  hip bob %.1f cm  head bob %.1f cm  peak head accel %.1f m/s2" % [
				spec[0], spd, sps, (hip_max - hip_min) * 100.0, (head_max - head_min) * 100.0, jerk])
		if sps > 3.5 or (spec[2] and head_max - head_min > 0.035):      # a sprint glides: Noah, Dec 31
			fails += 1
		a.queue_free()
		await process_frame
	print("walk metrics: %s" % ("OK" if fails == 0 else "%d gait(s) too fast or bobbing" % fails))
	quit(fails)

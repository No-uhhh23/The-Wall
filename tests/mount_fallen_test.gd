extends SceneTree
## A rider who dies: the mount stays on the ground beside or over them, never on top of them; also on a bridge.
##   godot --headless --fixed-fps 60 --script tests/mount_fallen_test.gd
class Land:
	extends BeyondWorldGen
	func height_at(_x: float, _z: float) -> float:
		return 0.0

var bad := 0


func _initialize() -> void:
	await process_frame
	for bridge in [false, true]:
		var world := Node3D.new()
		root.add_child(world)
		for high: float in ([0.0, 1.5] if bridge else [0.0]):
			var floor_ := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = Vector3(60, 0.4, 60) if high == 0.0 else Vector3(12, 0.4, 12)
			floor_.add_child(shape)
			floor_.position.y = high - 0.2
			world.add_child(floor_)
		var top := 1.5 if bridge else 0.0
		var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
		a.position = Vector3(0, top + 0.1, 0)
		world.add_child(a)
		var m: Mount = load("res://scripts/mounts/mount.gd").new()
		m.info = MountCatalog.MOUNTS[0]
		m.player = a
		world.add_child(m)
		if bridge:
			m.gen = Land.new()
		m.global_position = Vector3(0, top, 0)
		for f in 20:
			await physics_frame
		m.ride()
		for f in 40:
			await physics_frame
		Combat.health_of(a).take_damage(9999.0, null, {})
		var highest := -9.0
		var lowest := 99.0
		for f in 200:
			await physics_frame
			if a.mount == null:
				highest = maxf(highest, m.global_position.y)
				lowest = minf(lowest, m.global_position.y)
		var good := highest < top + 0.12 and lowest > top - 0.12 and a.mount == null
		bad += 0 if good else 1
		print("  ", "ok  " if good else "BAD ", "bridge " if bridge else "ground ", "at %.1f: mount between %.2f and %.2f, rider at %.2f, %.1f m apart" % [top, lowest, highest, a.global_position.y, Vector2(a.global_position.x - m.global_position.x, a.global_position.z - m.global_position.z).length()])
		world.queue_free()
		await process_frame
	print("RESULT mount_fallen_test ", "PASS" if bad == 0 else "FAIL")
	OS.kill(OS.get_process_id())

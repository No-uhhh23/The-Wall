extends SceneTree
## Every bridge over the outpost's stream stands with its four corners on firm
## ground, and the water still runs free under its middle. About 10 s.
## Run: godot --headless --path . --script res://tests/bridge_test.gd

func _initialize() -> void:
	await process_frame
	var town := TownBuilder.new()
	town.ground = TownGround.new(town.town_seed)
	town._define_roads()
	town._define_stream()
	town._plan_bridges()
	await town._stamp_all([])
	town.ground.finish()
	var bad := 0
	for br: Dictionary in town.bridges:
		var a: Vector2 = br.a
		var b: Vector2 = br.b
		var side: Vector2 = (b - a).normalized().orthogonal() * (br.width / 2 + 0.5)
		for end: Vector2 in [a, b]:
			for s: float in [-1.0, 0.0, 1.0]:
				var p: Vector2 = end + side * s
				var drop: float = town.ground.height(end.x, end.y) - town.ground.height(p.x, p.y)
				if absf(drop) > 0.12 or town.ground.height(p.x, p.y) < town.ground.water_y((a.x + b.x) / 2, (a.y + b.y) / 2) + 0.3:
					bad += 1
					print("  corner %s of the bridge at %s is %.2f m below the road" % [p, (a + b) / 2, drop])
		var mid := (a + b) / 2
		if town.ground.height(mid.x, mid.y) > town.ground.water_y(mid.x, mid.y) - 0.5:
			bad += 1
			print("  no water under the bridge at ", mid)
	print("RESULT %d bridges, %d faults" % [town.bridges.size(), bad])
	town.free()
	OS.kill(OS.get_process_id())

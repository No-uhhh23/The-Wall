extends SceneTree
## Headless check of the land-beyond polish pieces on their own (no full
## scene): region atmosphere and ground cover. Visits every spawn area and
## prints the mood, ground cover counts and build times.
## Run: godot --headless --path . --script res://tests/beyond_polish_test.gd

class Stub extends Node3D:
	var gen: BeyondWorldGen
	var player: Node3D


func _initialize() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var gen := BeyondWorldGen.new()
	var made := gen.load_or_generate()
	print("terrain ", "generated" if made else "cached", " in ", Time.get_ticks_msec() - t0, " ms")
	var stub := Stub.new()
	stub.gen = gen
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	stub.add_child(we)
	var sun := DirectionalLight3D.new()
	stub.add_child(sun)
	stub.player = Node3D.new()
	stub.add_child(stub.player)
	root.add_child(stub)
	var sc := BeyondScatter.new()
	stub.add_child(sc)
	var ts := Time.get_ticks_msec()
	sc.build(gen, [])
	var kinds := {}
	for mmi in sc.get_children():
		if not mmi is MultiMeshInstance3D:   # the plants
			continue
		var k := String(mmi.name).split("_")[3]
		kinds[k] = kinds.get(k, 0) + (mmi as MultiMeshInstance3D).multimesh.instance_count
	print("scatter built in ", Time.get_ticks_msec() - ts, " ms: ", sc.instance_count, " ", kinds)
	var atmo := BeyondAtmosphere.attach(stub)
	var t1 := Time.get_ticks_msec()
	var gc := BeyondGroundCover.attach(stub, [])
	print("ground cover first build ", Time.get_ticks_msec() - t1, " ms")
	for spawn in BeyondTravel.SPAWNS:
		var xz: Vector2 = gen.find_flat(BeyondTravel.SPAWNS[spawn].xz, 120.0, 2.0)
		stub.player.global_position = Vector3(xz.x, gen.height_at(xz.x, xz.y), xz.y)
		var t2 := Time.get_ticks_msec()
		gc.refresh_now()
		var dt := Time.get_ticks_msec() - t2
		for i in 240:   # 4 s for the mood to settle
			await process_frame
		var count := 0
		for cell in gc.get_children():
			for mmi in cell.get_children():
				count += (mmi as MultiMeshInstance3D).multimesh.instance_count
		var fx := []
		for p in atmo.get_children():
			if p.emitting:
				fx.append("%s %.2f" % [String(p.name).trim_prefix("FX_"), p.amount_ratio])
		print("%-18s %-26s cover=%5d cells=%3d build=%4d ms fog=%.5f %s  fx=%s" % [spawn,
			BeyondWorldGen.BIOME_NAMES[gen.biome_at(xz.x, xz.y)], count, gc.get_child_count(), dt,
			atmo.env.fog_density, atmo.env.fog_light_color.to_html(false), ", ".join(fx)])
	# Tints must not pile up frame after frame when nothing resets the values.
	var d0 := atmo.env.fog_density
	var e0 := sun.light_energy
	for i in 120:
		await process_frame
	print("stable after 120 frames: fog %.6f -> %.6f, sun %.3f -> %.3f %s" % [d0, atmo.env.fog_density, e0, sun.light_energy,
		"OK" if is_equal_approx(d0, atmo.env.fog_density) and absf(e0 - sun.light_energy) < 0.01 else "<-- DRIFT"])
	quit()

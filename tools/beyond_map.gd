extends SceneTree
## Renders a top-down map of the land beyond to user://shots/beyond_map.png
## (shaded relief, biome colours, arrival points red, towns and hand-made places yellow).
## Run: godot --headless --path . --script res://tools/beyond_map.gd

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var gen := BeyondWorldGen.new()
	var made := gen.load_or_generate()
	print("terrain ", "generated" if made else "loaded from cache", " in ", Time.get_ticks_msec() - t0, " ms")
	var n := BeyondWorldGen.SIZE
	var img := Image.create(n, BeyondWorldGen.ROWS, false, Image.FORMAT_RGB8)
	var light := Vector3(-1, 1.4, -0.8).normalized()
	var hmin := 1e9
	var hmax := -1e9
	for zi in BeyondWorldGen.ROWS:
		for xi in n:
			var i := zi * n + xi
			var h := gen.heights[i]
			hmin = minf(hmin, h)
			hmax = maxf(hmax, h)
			var x := xi * BeyondWorldGen.SPACING - BeyondWorldGen.HALF
			var z := zi * BeyondWorldGen.SPACING - BeyondWorldGen.NORTH
			var nrm := gen.normal_at(x, z)
			var g := Color8(gen.ground[i * 3], gen.ground[i * 3 + 1], gen.ground[i * 3 + 2])
			var r := Color8(gen.rock[i * 3], gen.rock[i * 3 + 1], gen.rock[i * 3 + 2])
			var c := r.lerp(g, smoothstep(0.62, 0.8, nrm.y))
			if h < BeyondWorldGen.SEA_LEVEL:
				c = c.lerp(Color(0.15, 0.35, 0.5), 0.7)
			var shade := clampf(nrm.dot(light), 0.0, 1.0) * 0.75 + 0.35
			img.set_pixel(xi, zi, c * shade)
	for s in BeyondTravel.SPAWNS:
		var p: Vector2 = BeyondTravel.SPAWNS[s].xz
		var px := int((p.x + BeyondWorldGen.HALF) / BeyondWorldGen.SPACING)
		var pz := int((p.y + BeyondWorldGen.NORTH) / BeyondWorldGen.SPACING)
		img.fill_rect(Rect2i(px - 4, pz - 4, 9, 9), Color.WHITE)
		img.fill_rect(Rect2i(px - 2, pz - 2, 5, 5), Color.RED)
	var places := BeyondWorldGen.TOWNS.values().map(func(t: Array) -> Vector2: return t[0])
	for k in BeyondPlaces.PLACES:
		places.append(BeyondPlaces.PLACES[k].xz)
	for p: Vector2 in places:
		img.fill_rect(Rect2i(int((p.x + BeyondWorldGen.HALF) / BeyondWorldGen.SPACING) - 3, int((p.y + BeyondWorldGen.NORTH) / BeyondWorldGen.SPACING) - 3, 7, 7), Color.YELLOW)
	DirAccess.make_dir_recursive_absolute("user://shots")
	img.save_png("user://shots/beyond_map.png")
	print("height range ", hmin, " .. ", hmax)
	var counts := {}
	for b in gen.biome:
		counts[b] = counts.get(b, 0) + 1
	for b in counts:
		print("  ", BeyondWorldGen.BIOME_NAMES[b], ": ", snappedf(100.0 * counts[b] / gen.biome.size(), 0.1), "%")
	print("saved ", ProjectSettings.globalize_path("user://shots/beyond_map.png"))
	quit()

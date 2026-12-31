## The outpost's grass and paths: no sharp fold where no wall stands, no street that leans sideways. Headless, 20 s.
##   godot --headless --path . --script res://tests/ground_folds_test.gd
extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var town := TownBuilder.new()
	root.add_child(town)
	await town.lay_out([0.0])
	var g: TownGround = town.ground
	var raw := g.without_plots()
	var held = TownBuilder.Terraces.new().holding(town, g)
	g.with_plots(raw)
	var S := TownGround.SX
	var bad := []
	for j in range(1, TownGround.SZ - 1):
		for i in range(1, S - 1):
			var k := j * S + i
			var h := g.hgt[k]
			var bend := maxf(absf(g.hgt[k - 1] + g.hgt[k + 1] - 2.0 * h), absf(g.hgt[k - S] + g.hgt[k + S] - 2.0 * h))
			var drop := maxf(maxf(absf(g.hgt[k - 1] - h), absf(g.hgt[k + 1] - h)), maxf(absf(g.hgt[k - S] - h), absf(g.hgt[k + S] - h)))
			if bend > 0.4 and not held.any(func(h): return h[0].distance_to(Vector2(i + TownGround.X0, j + TownGround.Z0)) < h[1] + 0.8):
				bad.append([bend, i + TownGround.X0, j + TownGround.Z0, drop, g.flat[k], g.carve[k]])
	print("cells folded over 0.4 m: ", bad.size())
	var fails := 0
	bad.sort_custom(func(a, b): return a[0] > b[0])
	var seen := []
	for b in bad:
		var p := Vector2(b[1], b[2])
		var c = null
		for s in seen:
			if s[0].distance_to(p) < 9.0:
				c = s
				break
		if c == null:
			var near := []
			for q: Array in g._pads:
				var r := (p - (q[0] as Vector2)).rotated(q[2])
				var d := Vector2(maxf(absf(r.x) - q[1].x, 0), maxf(absf(r.y) - q[1].y, 0)).length()
				if d < 9.0:
					near.append([snappedf(d, 0.1), snappedf(q[3], 0.01), q[4], q[5]])
			seen.append([p, 1, b, Levels_sharp(p), near])
		else:
			c[1] += 1
	for name in town.roads:
		var pts: PackedVector2Array = town.roads[name].pts
		var hw: float = town.roads[name].w * 0.5
		var side := 0.0
		var along := 0.0
		var at := Vector2.ZERO
		for i in range(3, pts.size() - 3):
			var d := (pts[i + 1] - pts[i - 1]).normalized()
			var o := Vector2(-d.y, d.x) * hw
			if g._cell(g.carve, pts[i].x, pts[i].y) > 0.02: continue
			var t := absf(g.height(pts[i].x + o.x, pts[i].y + o.y) - g.height(pts[i].x - o.x, pts[i].y - o.y)) / (hw * 2)
			if t > side:
				side = t
				at = pts[i]
			along = maxf(along, absf(g.height(pts[i + 2].x, pts[i + 2].y) - g.height(pts[i - 2].x, pts[i - 2].y)) / 4.0)
		if side > 0.35 or along > 0.4:
			fails += 1
		print("%s side %.2f at %s along %.2f" % [name, side, at, along])
	print("places ", seen.size())
	fails += bad.filter(func(b: Array) -> bool: return b[3] > 1.15).size()
	print("ground_folds_test: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	for s in seen.slice(0, 12):
		print(s[0], " n=", s[1], " bend %.2f drop %.2f flat %.2f carve %.2f" % [s[2][0], s[2][3], s[2][4], s[2][5]], " terrace %.2f" % s[3], " pads(d,level,feather,yields) ", s[4])
	OS.kill(OS.get_process_id())
func Levels_sharp(p: Vector2) -> float:
	var L = TownGround.Levels
	return maxf(absf(L.sharp(p.x + 1.5, p.y) - L.sharp(p.x - 1.5, p.y)), absf(L.sharp(p.x, p.y + 1.5) - L.sharp(p.x, p.y - 1.5)))

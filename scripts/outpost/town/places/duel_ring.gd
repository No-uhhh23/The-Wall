extends RefCounted
## The duel ring's floor: raked sand, and set in it, level with it, the marks a duel is fought by. Two slabs
## where the two stand, each with the hollows ten thousand boots have left; the line between them that nobody
## may cross before the word is given; round it a band of dark and pale stones, chasing each other.
## All of it lies flat, so nobody trips over it. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const AT := Vector2(-58.0, -112.0)


static func draw(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(8100)
	var y := 0.0
	for k in 8:
		y = maxf(y, float(h.call(AT.x + cos(k * 0.785) * 6.0, AT.y + sin(k * 0.785) * 6.0)))
	tm.push(Transform3D(Basis(Vector3.UP, 0.0), Vector3(AT.x, y, AT.y)))
	# the band: two serpents of setts, one dark, one pale, winding round each other
	for row in 5:
		var rad := 9.05 + row * 0.42
		var n := int(TAU * rad / 0.62)
		for k in n:
			var a := TAU * (k + 0.5 * (row % 2)) / n
			if r.randf() < 0.05:
				continue
			var snake := sin(a * 8.0) * 1.05
			var d := absf(row - 2.0 - snake)
			var e := absf(row - 2.0 + snake)
			var mat := "ancient_dark"
			if minf(d, e) > 0.75:
				if r.randf() < 0.22:
					continue      # the ground between is only trodden stone, much of it gone under the sand
				mat = "ancient_cut"
			else:
				mat = "stone_dark_cut" if d < e else "stone_big_cut"
			Stones.block(tm, Vector3(cos(a) * rad, -0.05 + r.randf_range(-0.012, 0.008), sin(a) * rad), Vector3(0.39, 0.16, TAU * rad / n - 0.03), mat, Vector3(r.randfn(0, 1.2), -rad_to_deg(a) + r.randfn(0, 2.0), r.randfn(0, 1.2)), 2, 0.07)
	# the middle: a round stone with a slot for the blade that is planted while the two make their vows
	for k in 9:
		var a := TAU * k / 9.0
		Stones.block(tm, Vector3(cos(a) * 0.92, -0.05, sin(a) * 0.92), Vector3(0.6, 0.17, 0.6), "ancient_cut", Vector3(0, -rad_to_deg(a), 0), 3, 0.05)
	J.slab(tm, J.disc(0.62, 22, 0.012, 3), -0.15, 0.045, "ancient_slab", 4, 0.03)
	tm.box(Vector3(0, 0.044, 0), Vector3(0.24, 0.008, 0.055), "coal", Vector3(0, 20, 0), false)
	for k in 12:
		var a := TAU * k / 12.0
		tm.tube([Vector3(cos(a) * 0.3, 0.047, sin(a) * 0.3), Vector3(cos(a) * 0.52, 0.045, sin(a) * 0.52)], [0.012, 0.007], "ancient_dark", 4)
	# the two places, and from each a sword of dark or of pale stone, laid in the ground, that points at the other
	for s: float in [-1.0, 1.0]:
		tm.push(Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(0, 0, s * 6.9)))
		for q: Array in [[-0.52, 0.02, 1.02, 1.5, 1.0], [0.53, -0.02, 1.0, 1.44, -1.5]]:      # one slab once, cracked through
			Stones.block(tm, Vector3(q[0], -0.045, q[1]), Vector3(q[2], 0.17, q[3]), "ancient_cut", Vector3(r.randfn(0, 0.6), q[4], r.randfn(0, 0.6)), 5, 0.035)
		for side: float in [-1.0, 1.0]:      # where the feet go: worn right into it
			tm.push(Transform3D(Basis(Vector3.UP, side * -0.3), Vector3(side * 0.24, 0.043, 0.1 - side * 0.12)))
			J.slab(tm, PackedVector2Array([Vector2(-0.05, -0.17), Vector2(0.05, -0.17), Vector2(0.078, -0.05), Vector2(0.066, 0.06), Vector2(0.06, 0.15), Vector2(0.0, 0.19), Vector2(-0.06, 0.15), Vector2(-0.066, 0.06), Vector2(-0.078, -0.05)]), -0.05, 0.005, "ancient_dark", 6, 0.004)
			tm.pop()
		var mat := "stone_big_cut" if s > 0.0 else "stone_dark_cut"
		tm.push_at(Vector3(0, 0, -1.7))
		for k in 9:      # the blade
			var w := lerpf(0.92, 0.42, k / 8.0)
			for x: float in [-0.25, 0.25]:
				Stones.block(tm, Vector3(x * w, -0.045, -1.1 - k * 0.34), Vector3(w * 0.49, 0.16, 0.33), mat, Vector3(r.randfn(0, 1), r.randfn(0, 1.5), -x * 9.0), 2, 0.05)
		tm.tube([Vector3(0, 0.03, -0.95), Vector3(0, 0.035, -3.8)], [0.028, 0.012], "brass", 5)      # its fuller, run with metal
		for x in 11:      # the guard, swept forward
			var u := (x - 5) / 5.0
			Stones.block(tm, Vector3(u * 1.75, -0.045, -0.72 - 0.55 * u * u), Vector3(0.34, 0.17, 0.42 - 0.12 * absf(u)), "ancient_dark" if x % 2 else mat, Vector3(0, rad_to_deg(0.6 * u), 0), 2, 0.06)
		for q in 4:      # the grip, bound, and the pommel
			Stones.block(tm, Vector3(0, -0.045, -0.36 + q * 0.29), Vector3(0.44, 0.16, 0.27), "ancient_dark" if q % 2 else mat, Vector3(0, r.randfn(0, 2), 0), 2, 0.05)
		for q in 7:
			var a := TAU * q / 7.0
			Stones.block(tm, Vector3(cos(a) * 0.3, -0.045, 1.12 + sin(a) * 0.3), Vector3(0.28, 0.16, 0.25), mat, Vector3(0, -rad_to_deg(a), 0), 2, 0.07)
		tm.push_at(Vector3(0, 0, 1.12))
		J.slab(tm, J.disc(0.19, 10, 0.006, 8), -0.1, 0.045, "verdigris", 12, 0.02)
		tm.pop()
		tm.pop()
		tm.pop()
	# what was fought here: a snapped blade, a few long scars, a dark place or two that will not rake out
	tm.box(Vector3(6.9, 0.03, -3.1), Vector3(0.42, 0.008, 0.05), "iron_rust", Vector3(2, 34, 3), false)
	tm.pop()

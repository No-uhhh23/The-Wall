extends RefCounted
## At the foot of the old stair below the tailor's: the garden it once led down to. The fountain has been dry
## since before the town, so people filled it with flowers; the four beds are still dug every spring by whoever
## has the time. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const AT := Vector2(-18.0, -22.6)


static func draw(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(8700)
	var g := func(x: float, z: float) -> float: return float(h.call(AT.x + x, AT.y + z)) - float(h.call(AT.x, AT.y))
	tm.push_at(Kit.on(h, AT.x, AT.y))
	# the fountain: a basin of eight stones, one pushed out by a root, a foot, and the bowl it carried, tipped in
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		var off := 0.24 if k == 2 else 0.0
		Stones.block(tm, Vector3(cos(a) * (1.62 + off), 0.2 - off * 0.3, sin(a) * (1.62 + off)), Vector3(0.36, 0.66, 1.22), "ancient_cut", Vector3(r.randfn(0, 1.5), -rad_to_deg(a) + off * 40.0, r.randfn(0, 1.5) - off * 30.0), 6, 0.06)
		Stones.block(tm, Vector3(cos(a) * (1.62 + off), 0.57 - off * 0.3, sin(a) * (1.62 + off)), Vector3(0.52, 0.13, 1.36), "ancient_cut", Vector3(0, -rad_to_deg(a) + off * 40.0, -off * 30.0), 5, 0.05)
	tm.lathe(Vector3.ZERO, [Vector2(1.5, 0.0), Vector2(1.45, 0.42), Vector2(0.7, 0.5), Vector2(0, 0.52)], 16, "ancient_bed")
	J.turned(tm, Vector3(0, 0.35, 0), [Vector2(0.44, 0), Vector2(0.44, 0.1), Vector2(0.3, 0.18), Vector2(0.22, 0.4), Vector2(0.27, 0.62), Vector2(0.2, 0.86), Vector2(0.17, 1.02), Vector2(0.24, 1.1), Vector2(0.2, 1.17), Vector2(0, 1.12)], 16, "ancient_smooth")
	tm.push(Transform3D(Basis(Vector3.BACK, -0.62) * Basis(Vector3.RIGHT, 0.2), Vector3(0.78, 0.86, 0.12)))
	tm.lathe(Vector3.ZERO, [Vector2(0.0, -0.32), Vector2(0.24, -0.3), Vector2(0.55, -0.12), Vector2(0.78, 0.1), Vector2(0.85, 0.2), Vector2(0.82, 0.25), Vector2(0.72, 0.2), Vector2(0.4, 0.0), Vector2(0, -0.08)], 20, "ancient_smooth")
	for k in 6:
		tm.herb("trail", Vector3(0.74 * cos(k * 0.5 - 1.2), 0.22, 0.74 * sin(k * 0.5 - 1.2)), 1.2, PI / 2 - (k * 0.5 - 1.2), Color(0.86, 0.55, 0.7))
	tm.herb("basket", Vector3(0.1, 0.12, 0), 2.2, 0.0, Color(0.93, 0.7, 0.78))
	tm.pop()
	for k in 15:
		var a := k * 2.4
		var d := 0.55 + 0.75 * sqrt(k / 15.0)
		if cos(a) * d > 0.5 and absf(sin(a) * d) < 0.7:
			continue
		tm.herb(["spikes", "daisy", "bells", "flowers"][k % 4], Vector3(cos(a) * d, 0.48, sin(a) * d), r.randf_range(0.9, 1.3), a, [Color(0.62, 0.5, 0.86), Color(0.95, 0.9, 0.82), Color(0.52, 0.62, 0.92), Color(0.95, 0.62, 0.72)][k % 4])
	tm.herb("ivy", Vector3(0, 0.9, 0.26), 0.9)
	tm.add_shape(TownMesh.cyl_shape(1.85, 0.7), Transform3D(Basis(), Vector3(0, 0.32, 0)), "stone")
	# flags round it and out along the four ways, sunk and split
	for ring in 2:
		var rad := 2.35 + ring * 0.62
		var n := 17 + ring * 5
		for k in n:
			if r.randf() < 0.07 + ring * 0.12:
				continue
			var a := TAU * k / n + ring * 0.1
			var p := Vector3(cos(a) * rad, 0, sin(a) * rad)
			p.y = float(g.call(p.x, p.z)) - 0.045 + r.randf_range(-0.012, 0.012)
			Stones.block(tm, p, Vector3(0.58, 0.16, TAU * rad / n - 0.04), "ancient_cut", Vector3(r.randfn(0, 1.6), -rad_to_deg(a) + r.randfn(0, 2), r.randfn(0, 1.6)), 3, 0.07)
	for w in 4:
		var a := PI / 2 * w
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x)
		for k in 6:
			for q: float in [-0.36, 0.36]:
				if r.randf() < 0.1:
					continue
				var p := d * (3.35 + k * 0.62) + s * (q + r.randfn(0, 0.03))
				p.y = float(g.call(p.x, p.z)) - 0.05 + r.randf_range(-0.014, 0.01)
				Stones.block(tm, p, Vector3(0.58, 0.16, 0.68), "ancient_cut", Vector3(r.randfn(0, 2), -rad_to_deg(a) + r.randfn(0, 4), r.randfn(0, 2)), 3, 0.09)
	# the four beds, each with something else in it
	for w in 4:
		var mid := PI / 4 + PI / 2 * w
		var kinds: Array = [["spikes", "spikes", "daisy"], ["box", "bells", "flowers"], ["bush", "meadow", "bush"], ["flowers", "daisy", "spikes"]][w]
		var tint: Array = [[Color(0.58, 0.48, 0.86), Color(0.62, 0.52, 0.84), Color(0.95, 0.9, 0.8)], [Color(0.93, 0.92, 0.86), Color(0.52, 0.62, 0.92), Color(0.9, 0.42, 0.28)], [Color(0.93, 0.6, 0.68), Color(0.98, 0.8, 0.32), Color(0.95, 0.75, 0.78)], [Color(0.98, 0.8, 0.32), Color(0.95, 0.9, 0.8), Color(0.9, 0.42, 0.28)]][w]
		for rad: float in [3.45, 6.55]:      # the edging, in two arcs and two straight sides
			var span := 0.5 if rad < 4.0 else 0.64
			var n := int(2.0 * span * rad / 0.55)
			for k in n:
				var a := mid - span + 2.0 * span * (k + 0.5) / n
				if r.randf() < 0.06:
					continue
				var p := Vector3(cos(a) * rad, 0, sin(a) * rad)
				p.y = float(g.call(p.x, p.z)) + 0.05
				Stones.block(tm, p, Vector3(0.2, 0.34, 2.0 * span * rad / n - 0.03), "ancient_cut", Vector3(r.randfn(0, 4), -rad_to_deg(a) + r.randfn(0, 3), r.randfn(0, 4)), 3, 0.1)
		for e: float in [-1.0, 1.0]:
			for k in 5:
				var a0 := mid + e * 0.5
				var a1 := mid + e * 0.64
				var p := Vector3(cos(a0) * 3.45, 0, sin(a0) * 3.45).lerp(Vector3(cos(a1) * 6.55, 0, sin(a1) * 6.55), (k + 0.5) / 5.0)
				p.y = float(g.call(p.x, p.z)) + 0.05
				Stones.block(tm, p, Vector3(0.6, 0.34, 0.2), "ancient_cut", Vector3(r.randfn(0, 4), -rad_to_deg(mid + e * 0.6) + r.randfn(0, 3), r.randfn(0, 4)), 3, 0.1)
		for row in 5:
			var rad := 3.95 + row * 0.53
			var span := lerpf(0.42, 0.56, row / 4.0)
			var n := int(2.0 * span * rad / 0.42)
			for k in n:
				if r.randf() < 0.1:
					continue
				var a := mid - span + 2.0 * span * (k + 0.5) / n + r.randfn(0, 0.02)
				var p := Vector3(cos(a) * rad, 0, sin(a) * rad)
				p.y = float(g.call(p.x, p.z)) - 0.02
				var i := row / 2
				tm.herb(kinds[i], p, r.randf_range(0.75, 1.15) * (0.9 if kinds[i] == "bush" else 1.0), r.randf() * TAU, tint[i])
	# two benches worn to the shape of people, and an arch of living boughs on the side away from the stair
	for s: float in [-1.0, 1.0]:
		tm.push_at(Vector3(s * 7.45, float(g.call(s * 7.45, 0.0)), 0), -90.0 * s)
		Stones.block(tm, Vector3(0, 0.43, 0), Vector3(1.9, 0.17, 0.6), "ancient_cut", Vector3(1, 0, 0.6), 7, 0.05)
		for x: float in [-0.65, 0.65]:
			Stones.block(tm, Vector3(x, 0.15, 0), Vector3(0.3, 0.46, 0.5), "stone_dark_cut", Vector3(0, x * 6.0, 0), 4, 0.08)
		Stones.block(tm, Vector3(0, 0.86, -0.3), Vector3(1.8, 0.62, 0.16), "ancient_cut", Vector3(-9, 0, -0.8), 7, 0.07)
		tm.add_shape(TownMesh.box_shape(Vector3(1.9, 0.5, 0.6)), Transform3D(Basis(), Vector3(0, 0.25, 0)), "stone")
		tm.pop()
	TownWares.basket(tm, Vector3(-7.2, float(g.call(-7.2, 1.35)), 1.35), "apple_green", r, 1.1)
	TownWares.bucket(tm, Vector3(-6.9, float(g.call(-6.9, 1.9)), 1.95), true)
	var z := 7.35
	for q in 3:
		var pts := []
		for k in 9:
			var a := PI * k / 8.0
			pts.append(Vector3(cos(a) * 1.35, float(g.call(cos(a) * 1.35, z)) * (1.0 - sin(a)) + sin(a) * 2.75 - (0.25 if k in [0, 8] else 0.0), z + (q - 1) * 0.42 + r.randf_range(-0.05, 0.05)))
		Kit.limb(tm, pts, 0.07, 0.05, "bark", 8720 + q, 8, 0.12, 0.8)
	for k in 9:
		var a := PI * (0.1 + 0.8 * k / 8.0)
		tm.tube([Vector3(cos(a) * 1.36, sin(a) * 2.75, z - 0.5), Vector3(cos(a) * 1.33, sin(a) * 2.75, z + 0.5)], [0.025, 0.02], "pole_grey", 5)
		for q in 2:
			tm.herb("bush", Vector3(cos(a) * 1.42, sin(a) * 2.75 - 0.18, z - 0.3 + q * 0.6), r.randf_range(0.75, 1.05), r.randf() * TAU, Color(0.94, 0.66, 0.7))
			tm.herb("trail", Vector3(cos(a) * 1.3, sin(a) * 2.7, z - 0.3 + q * 0.6), 1.0, r.randf() * TAU, Color(0.94, 0.66, 0.7))
	for s: float in [-1.0, 1.0]:
		tm.add_shape(TownMesh.box_shape(Vector3(0.25, 2.0, 1.0)), Transform3D(Basis(), Vector3(s * 1.36, 1.0, z)), "timber")
	tm.pop()

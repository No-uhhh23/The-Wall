extends RefCounted
## The two places where the lanes meet. West: a dead thorn that has been the signpost longer than anyone can
## say, and a millstone let into the road under it. East: a cartwheel on a mast that turns in the wind, with a
## picture hanging from every spoke, for those who can't read. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const WEST := Vector2(-77.6, -42.4)
const EAST := Vector2(74.6, -38.2)
const MILL := Vector2(-72.0, -47.4)
## [the words, where it is, how high on the trunk]
const ARMS := [["Market", Vector2(0, -92), 2.95], ["Lookout", Vector2(0, 34), 2.6], ["Armory", Vector2(-90, -35), 2.25], ["Baths", Vector2(99, 17), 1.92]]


static func draw(tm: TownMesh, h: Callable) -> void:
	_thorn(tm, h)
	_millstone(tm, h)
	_mast(tm, h)


static func _thorn(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(8500)
	var at := Kit.on(h, WEST.x, WEST.y)
	tm.push_at(at)
	Kit.limb(tm, [Vector3(0, -0.4, 0), Vector3(0.05, 1.0, 0.0), Vector3(-0.03, 2.1, 0.04), Vector3(0.05, 3.2, 0), Vector3(0.45, 4.1, -0.2), Vector3(1.0, 4.7, -0.3)], 0.23, 0.06, "timber_old", 8501, 13, 0.16, 0.9, 0.7)
	for q: Array in [[Vector3(0.02, 3.1, 0), Vector3(-0.55, 3.7, 0.2), Vector3(-0.8, 4.5, 0.1), Vector3(-1.4, 4.9, 0.3)], [Vector3(0.3, 3.85, -0.1), Vector3(0.35, 4.5, 0.3), Vector3(0.1, 5.1, 0.5)], [Vector3(-0.6, 3.9, 0.17), Vector3(-1.2, 4.0, -0.2), Vector3(-1.7, 4.4, -0.3)], [Vector3(0.7, 4.4, -0.24), Vector3(1.4, 4.4, 0.0), Vector3(1.8, 4.75, 0.1)]]:
		Kit.limb(tm, q, 0.09, 0.02, "timber_old", 8502 + r.randi() % 90, 8, 0.14, 0.7)
		for k in 3:
			var p: Vector3 = (q[1] as Vector3).lerp(q[-1], 0.3 + 0.3 * k)
			var tip := p + Vector3(r.randf_range(-0.5, 0.5), r.randf_range(0.15, 0.5), r.randf_range(-0.4, 0.4))
			Kit.limb(tm, [p, p.lerp(tip, 0.5) + Vector3(0, 0.06, 0), tip], 0.03, 0.008, "timber_old", 8600 + r.randi() % 99, 5, 0.1, 0.5)
	# the arms: each a board split from one log, notched to a point, wedged through the trunk
	for k in ARMS.size():
		var d: Vector2 = ((ARMS[k][1] as Vector2) - WEST).normalized()
		tm.push(Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)) * Basis(Vector3.BACK, [0.05, -0.04, 0.03, -0.06][k]), Vector3(0, ARMS[k][2], 0)))      # +X the way it points
		J.beam(tm, Vector3(-0.42, 0, 0), Vector3(1.18, 0, 0), 0.05, 0.27, "boards_grey", 8520 + k, {"arris": 0.012, "rough": 0.008, "parts": 5})
		for s: float in [-1.0, 1.0]:
			tm.tri(Vector3(1.17, 0.135, s * 0.024), Vector3(1.17, -0.135, s * 0.024), Vector3(1.4, 0.0, 0), "boards_grey")
			tm.tri(Vector3(1.17, -0.135, s * 0.024), Vector3(1.17, 0.135, s * 0.024), Vector3(1.4, 0.0, 0), "boards_grey")
		for x: float in [-0.17, 0.2]:
			tm.tube([Vector3(x, 0.17, 0.0), Vector3(x, 0.0, 0.05), Vector3(x, -0.17, 0.0), Vector3(x, 0.0, -0.05), Vector3(x, 0.17, 0.0)], [0.016, 0.016, 0.016, 0.016, 0.016], "rope", 5)
		tm.pop()
	# what hangs in it: a lantern, a lost glove, a child's shoe somebody will come back for
	tm.tube([Vector3(-0.72, 4.05, 0.13), Vector3(-0.72, 3.5, 0.13)], [0.01, 0.01], "rope", 4)
	TownFurniture.lantern(tm, Vector3(-0.72, 3.52, 0.13), "lantern", 1.15)
	for k in 6:
		var p := Vector3(0.5 + 0.17 * k, 4.12 + 0.09 * k, -0.2)
		var long := r.randf_range(0.4, 0.8)
		J.cloth(tm, 1, 5, ["cloth_rust", "cloth_oat", "cloth_slate", "cloth_moss"][k % 4], 0, Vector2(0.08, long), func(u: float, v: float) -> Vector3: return p + Vector3(0.3 * v * v + (u - 0.5) * 0.08, -long * v, 0.05 * sin(v * 6.0 + k)), "b")
	# a ring of stones round its foot, wide enough to sit on
	for k in 11:
		var a := TAU * k / 11.0
		Stones.block(tm, Vector3(cos(a) * 1.0, 0.13, sin(a) * 1.0), Vector3(0.5, 0.5, TAU / 11.0 - 0.03), "ancient_cut", Vector3(r.randfn(0, 3), -rad_to_deg(a) + r.randfn(0, 3), r.randfn(0, 3)), 5, 0.09)
	tm.lathe(Vector3(0, 0.0, 0), [Vector2(0.85, 0.0), Vector2(0.8, 0.3), Vector2(0.4, 0.36), Vector2(0, 0.38)], 12, "ancient_bed")
	for k in 7:
		tm.herb(["bells", "daisy", "meadow"][k % 3], Vector3(cos(k * 0.9) * 0.58, 0.32, sin(k * 0.9) * 0.58), 0.9, k * 1.0, Color(0.93, 0.85, 0.5))
	tm.add_shape(TownMesh.cyl_shape(1.2, 0.4), Transform3D(Basis(), Vector3(0, 0.2, 0)), "stone")
	tm.add_shape(TownMesh.cyl_shape(0.26, 4.0), Transform3D(Basis(), Vector3(0, 2.0, 0)), "timber")
	tm.pop()


## A worn-out millstone, dressed side up, right where the lanes cross, and setts round it.
static func _millstone(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(8540)
	var y := -9.0
	for k in 9:
		y = maxf(y, float(h.call(MILL.x + (cos(k * 0.8) if k else 0.0) * 0.9, MILL.y + (sin(k * 0.8) if k else 0.0) * 0.9)))
	tm.push_at(Vector3(MILL.x, y, MILL.y))
	J.slab(tm, J.disc(1.02, 30, 0.012, 7), -0.3, 0.035, "ancient_slab", 21, 0.03)
	for k in 10:      # its furrows
		var a := TAU * k / 10.0
		for q in 3:
			var from := Vector3(cos(a) * 0.26, 0.036, sin(a) * 0.26) if q == 0 else Vector3(cos(a + 0.2 * q) * (0.35 + 0.22 * q), 0.036, sin(a + 0.2 * q) * (0.35 + 0.22 * q))
			var to := Vector3(cos(a + 0.25 + 0.13 * q) * 0.96, 0.034, sin(a + 0.25 + 0.13 * q) * 0.96)
			tm.tube([from, to], [0.014, 0.012], "ancient_dark", 3)
	J.slab(tm, J.disc(0.17, 12, 0.0, 7), -0.3, 0.04, "coal", 22, 0.01)
	for ring in 2:
		var rad := 1.27 + ring * 0.44
		var n := 15 + ring * 6
		for k in n:
			if ring == 1 and r.randf() < 0.35:
				continue
			var a := TAU * (k + 0.5 * ring) / n
			var p := Vector3(cos(a) * rad, 0, sin(a) * rad)
			p.y = float(h.call(MILL.x + p.x, MILL.y + p.z)) - y - 0.045
			Stones.block(tm, p, Vector3(0.4, 0.17, TAU * rad / n - 0.04), "ancient_cut", Vector3(r.randfn(0, 1.5), -rad_to_deg(a) + r.randfn(0, 3), r.randfn(0, 1.5)), 2, 0.09)
	tm.pop()


static func _mast(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(8560)
	var at := Kit.on(h, EAST.x, EAST.y)
	tm.push_at(at)
	var post := J.beam(tm, Vector3(0, -0.5, 0), Vector3(0.05, 4.05, 0.03), 0.24, 0.24, "timber_old", 8561, {"up": Vector3.BACK, "arris": 0.045, "rough": 0.014, "taper": 0.75})
	J.wind(tm, post, 1.6, 5, 0.018, "rope")
	for k in 4:      # knees at the foot
		var a := PI / 2 * k + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		Kit.limb(tm, [d * 0.85 + Vector3(0, -0.2, 0), d * 0.6 + Vector3(0, 0.4, 0), d * 0.1 + Vector3(0, 1.15, 0)], 0.085, 0.05, "timber_old", 8562 + k, 8, 0.1, 0.5)
		Stones.block(tm, d * 0.95 + Vector3(0, 0.06, 0), Vector3(0.45, 0.36, 0.4), "ancient_cut", Vector3(r.randfn(0, 6), 90 - rad_to_deg(a), 0), 4, 0.12)
	tm.add_shape(TownMesh.cyl_shape(0.2, 4.0), Transform3D(Basis(), Vector3(0, 2.0, 0)), "timber")
	# the wheel, laid flat on the mast head: a real one, dished, its tyre long since sold
	tm.push(Transform3D(Basis(Vector3.BACK, 0.05), Vector3(0.05, 4.1, 0.03)))
	J.turned(tm, Vector3(0, -0.12, 0), [Vector2(0.1, 0), Vector2(0.17, 0.03), Vector2(0.15, 0.1), Vector2(0.2, 0.15), Vector2(0.2, 0.24), Vector2(0.14, 0.3), Vector2(0.09, 0.36), Vector2(0, 0.4)], 14, "wood_dark")
	for k in 10:
		var a := TAU * k / 10.0
		var d := Vector3(cos(a), 0, sin(a))
		J.beam(tm, d * 0.14 + Vector3(0, 0.05, 0), d * 1.42 + Vector3(0, 0.1, 0), 0.07, 0.05, "timber_old", 8570 + k, {"arris": 0.015, "rough": 0.004})
	for k in 5:      # felloes
		var a0 := TAU * k / 5.0 + 0.3
		var pts := PackedVector3Array()
		for q in 7:
			var a := a0 + TAU / 5.0 * q / 6.0
			pts.append(Vector3(cos(a) * 1.46, 0.1, sin(a) * 1.46))
		J.sweep(tm, pts, 0.12, 0.09, "timber_old", 8580 + k, {"arris": 0.02})
	# from the rim the pictures: a loaf, a moon, a fish, a hammer, a tub with steam, each cut from a plank and painted once
	for k in 5:
		var a := TAU * k / 5.0
		var d := Vector3(cos(a), 0, sin(a)) * 1.46
		for s: float in [-0.17, 0.17]:
			var side := Vector3(-sin(a), 0, cos(a)) * s
			tm.tube([d + side + Vector3(0, 0.08, 0), d + side + Vector3(0, -0.36, 0)], [0.009, 0.009], "iron_rust", 4)
		tm.push(Transform3D(Basis(Vector3.UP, PI / 2 - a), d + Vector3(0, -0.72, 0)))
		J.disc_board(0.4, -0.4, 0.4)
		for q in 3:
			tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
			J.slab(tm, J.disc_board(0.42, -0.42 + q * 0.28 + 0.006, -0.42 + (q + 1) * 0.28 - 0.006), -0.025, 0.025, "boards_grey", 8590 + k * 3 + q, 0.008)
			tm.pop()
		for face: float in [0.0, PI]:
			tm.push(Transform3D(Basis(Vector3.UP, face), Vector3.ZERO))
			_picture(tm, k)
			tm.pop()
		tm.pop()
	tm.pop()
	# ribbons at the hub, and under it a bench that goes all the way round, where people wait for each other
	for k in 7:
		var a := TAU * k / 7.0 + 0.2
		var p := Vector3(0.05 + cos(a) * 0.2, 4.0, 0.03 + sin(a) * 0.2)
		var long := r.randf_range(0.7, 1.3)
		J.cloth(tm, 1, 7, ["cloth_red", "cloth_gold", "cloth_teal", "cloth_cream"][k % 4], 0, Vector2(0.09, long), func(u: float, v: float) -> Vector3: return p + Vector3(cos(a) * 0.25 * v + (u - 0.5) * 0.09, -long * v, sin(a) * 0.25 * v + 0.06 * sin(v * 6.0 + k)), "b")
	for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		var p := Vector3(cos(a), 0, sin(a)) * 1.55
		var q := Vector3(cos(b), 0, sin(b)) * 1.55
		if k == 5:
			continue      # the way in
		J.beam(tm, p + Vector3(0, 0.46, 0) + (q - p) * 0.02, q + Vector3(0, 0.46, 0) - (q - p) * 0.02, 0.36, 0.09, "timber_old", 8620 + k, {"arris": 0.025, "rough": 0.012})
		for t: float in [0.16, 0.84]:
			Stones.block(tm, p.lerp(q, t) + Vector3(0, 0.17, 0), Vector3(0.26, 0.5, 0.3), "ancient_cut", Vector3(0, -rad_to_deg((a + b) * 0.5) + r.randfn(0, 6), r.randfn(0, 2)), 4, 0.1)
		tm.add_shape(TownMesh.box_shape(Vector3(0.36, 0.5, p.distance_to(q))), Transform3D(Basis(Vector3.UP, -(a + b) * 0.5), (p + q) * 0.5 + Vector3(0, 0.25, 0)), "timber")
	TownWares.basket(tm, Vector3(1.35, 0.51, 0.62), "apple", r, 1.0)
	tm.pop()


static func _picture(tm: TownMesh, k: int) -> void:
	var z := 0.03
	match k:
		0:      # a loaf
			tm.blob(Vector3(0, -0.02, z), Vector3(0.27, 0.15, 0.035), "paint_ochre", 14, 6)
			for x: float in [-0.13, 0.0, 0.13]:
				tm.tube([Vector3(x - 0.04, -0.1, z + 0.028), Vector3(x + 0.03, 0.07, z + 0.03)], [0.012, 0.012], "paint_cream", 5)
		1:      # the moon, over water
			var pts := []
			var th := []
			for q in 11:
				var a := lerpf(0.6, TAU - 0.6, q / 10.0)
				pts.append(Vector3(cos(a) * 0.2, 0.04 + sin(a) * 0.2, z))
				th.append(0.006 + 0.05 * sin(PI * q / 10.0))
			tm.tube(pts, th, "paint_cream", 7)
			for q in 2:
				tm.tube([Vector3(-0.2, -0.24 - q * 0.07, z), Vector3(-0.07, -0.2 - q * 0.07, z), Vector3(0.07, -0.26 - q * 0.07, z), Vector3(0.2, -0.22 - q * 0.07, z)], [0.012, 0.014, 0.014, 0.01], "paint_blue", 5)
		2:      # a fish
			tm.blob(Vector3(-0.03, 0, z), Vector3(0.22, 0.11, 0.03), "paint_blue", 14, 6)
			tm.tube([Vector3(0.17, 0, z), Vector3(0.3, 0.12, z)], [0.02, 0.045], "paint_blue", 6)
			tm.tube([Vector3(0.17, 0, z), Vector3(0.3, -0.12, z)], [0.02, 0.045], "paint_blue", 6)
			tm.blob(Vector3(-0.17, 0.03, z + 0.025), Vector3(0.018, 0.018, 0.012), "paint_cream", 7, 4)
		3:      # hammer over anvil
			tm.box(Vector3(0, -0.13, z), Vector3(0.36, 0.09, 0.03), "paint_black", Vector3.ZERO, false)
			tm.box(Vector3(0, -0.22, z), Vector3(0.14, 0.1, 0.03), "paint_black", Vector3.ZERO, false)
			tm.tube([Vector3(-0.2, -0.02, z + 0.01), Vector3(0.1, 0.17, z + 0.01)], [0.018, 0.018], "paint_ochre", 6)
			tm.box(Vector3(0.12, 0.18, z + 0.01), Vector3(0.1, 0.2, 0.05), "paint_black", Vector3(0, 0, 32), false)
		_:      # a tub, steaming
			tm.box(Vector3(0, -0.13, z), Vector3(0.4, 0.17, 0.03), "paint_red", Vector3.ZERO, false)
			tm.box(Vector3(0, -0.04, z + 0.005), Vector3(0.45, 0.035, 0.035), "paint_cream", Vector3.ZERO, false)
			for q in 3:
				var x := -0.13 + q * 0.13
				tm.tube([Vector3(x, 0.02, z), Vector3(x + 0.04, 0.09, z), Vector3(x - 0.03, 0.16, z), Vector3(x + 0.02, 0.25, z)], [0.014, 0.016, 0.014, 0.004], "paint_cream", 5)


static func finish(root: Node3D, h: Callable) -> void:
	for k in ARMS.size():
		var d: Vector2 = ((ARMS[k][1] as Vector2) - WEST).normalized()
		var b := Basis(Vector3.UP, atan2(-d.y, d.x)) * Basis(Vector3.BACK, [0.05, -0.04, 0.03, -0.06][k])
		for face in 2:
			var on := b * Basis(Vector3.UP, PI * face)
			var node := Node3D.new()
			node.transform = Transform3D(on, Kit.on(h, WEST.x, WEST.y, ARMS[k][2]) + b * Vector3(0.68, 0, 0) + on * Vector3(0, 0, 0.03))
			root.add_child(node)
			Carving.cut(node, Transform3D(), ARMS[k][0], Carving.room_on(Vector2(0.86, 0.25)), "wood", Carving.REACH)
	TownFx.light(root, Kit.on(h, WEST.x - 0.7, WEST.y + 0.2, 3.1), Color(1.0, 0.74, 0.45), 1.2, 8.0)

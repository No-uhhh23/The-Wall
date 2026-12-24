extends "res://scripts/beyond/places/stead.gd"
## Where the Hermit Got It Wrong: a cottage that stands on its chimney, roof in
## the ground, cellar in the air, a tree growing down out of the eaves. Whoever
## lives here says that it is the rest of the world that has turned over.

const W := 6.6
const D := 5.2
const H := 2.7


func tint() -> Dictionary:
	return {"stone_a": Color(0.42, 0.43, 0.42), "stone_b": Color(0.31, 0.33, 0.34), "stone_c": Color(0.48, 0.45, 0.40)}


func draw() -> void:
	var base := k._span(Vector3.ZERO, 8, 7).y
	var top := base + 2.4 + H      # the floor, which is the roof
	# everything of the house is drawn as it was built, and then stood on its head
	k.tm.push(Transform3D(Basis.from_euler(Vector3(0.0, 0.35, PI + deg_to_rad(5.0))), Vector3(0, top, 0)))
	k.fine.push(k.tm.xf)
	var hw := W * 0.5
	var hd := D * 0.5
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.pole(Vector3(sx * hw, -0.2, sz * hd), Vector3(sx * hw, H + 0.1, sz * hd), 0.16, 0.15, "timber_old", null, 8, 0.01)
		k.tm.push(Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3.ZERO))
		k.tm.box(Vector3(0, H * 0.5, hw - 0.1), Vector3(D - 0.1, H, 0.2), "limewash", Vector3.ZERO, false)
		k.boarding(-hd, hd, H, func(z: float) -> float: return Kit.under_roof(z, D, H, 2.4, 0.55), hw, "boards_grey", [], 0.0)
		for q: Array in [[Vector3(-hd, 0.1, hw + 0.02), Vector3(hd, 0.1, hw + 0.02)], [Vector3(-hd, H, hw + 0.02), Vector3(hd, H, hw + 0.02)], [Vector3(-hd, 0.1, hw + 0.02), Vector3(0, H, hw + 0.02)], [Vector3(hd, 0.1, hw + 0.02), Vector3(0, H, hw + 0.02)]]:
			k.board(q[0], q[1], 0.2, 0.1, Vector3(0, 0, 1), "timber_old")
		k.tm.pop()
	for sz: float in [-1.0, 1.0]:
		k.tm.box(Vector3(0, H * 0.5, sz * (hd - 0.1)), Vector3(W - 0.1, H, 0.2), "limewash", Vector3.ZERO, false)
		var f := Vector3(0, 0, sz)
		var z := sz * (hd + 0.02)
		for q: Array in [[Vector3(-hw, 0.1, z), Vector3(hw, 0.1, z)], [Vector3(-hw, H, z), Vector3(hw, H, z)], [Vector3(-hw * 0.4, 0.1, z), Vector3(-hw * 0.4, H, z)], [Vector3(hw * 0.4, 0.1, z), Vector3(hw * 0.4, H, z)], [Vector3(-hw, 0.1, z), Vector3(-hw * 0.4, H, z)], [Vector3(hw, 0.1, z), Vector3(hw * 0.4, H, z)]]:
			k.board(q[0], q[1], 0.2, 0.1, f, "timber_old")
	k._door_and_panes(0.0, [-1.95, 1.95], hd, 0.2, true, "shutter_moss", "boards_green")
	k.roof(W, D, H, 2.4, 0.75, "thatch", Callable(), 0.12)
	k.tm.box(Vector3(0, -0.12, 0), Vector3(W + 0.3, 0.26, D + 0.3), "boards", Vector3.ZERO, false)
	k.tm.box(Vector3(0, H * 0.5, 0), Vector3(W - 0.3, H, D - 0.3), "wood_dark", Vector3.ZERO, false)
	# the cellar steps go up to nothing; joists, and roots of what used to be a garden
	for i in 6:
		k.pole(Vector3(-hw - 0.2, -0.36, -hd + 0.5 + i * 0.85), Vector3(hw + 0.2, -0.36, -hd + 0.5 + i * 0.85), 0.11, 0.10, "timber_old", null, 7, 0.01)
	k.fine.pop()
	k.tm.pop()
	# what it stands on: the chimney, driven into the hill, and the earth heaped by the ridge
	var chim := k._at(1.5, -0.6, 0.0)
	Kit.Stones.courses(k.tm, chim - Vector3(0, 1.0, 0), Vector3(1.5, 3.4, 1.3), "stone_dark_cut", k.rng, 0.4, 0.0, 3)
	for i in 74:      # sods and stones thrown up by the ridge when it went in
		var u := rng.randf_range(-1.0, 1.0)
		var v := rng.randf_range(-1.0, 1.0)
		var high := (1.0 - v * v) * (1.0 - 0.5 * u * u)
		var q := Basis(Vector3.UP, 0.35) * Vector3(u * 5.0, 0, v * 2.3)
		k.stones.put("round" if i % 3 else "flat", k._at(q.x, q.z, high * 0.95 - 0.12), Vector3(1.25, 0.7, 1.0) * rng.randf_range(0.7, 1.35) * (0.55 + 0.6 * high), Kit.Loose.turned(rng.randf_range(-25, 25), rng.randf() * 360.0, v * 40.0), 0.95 if i % 4 else 0.3, 0.3)
	k._box_shape(Vector3(0, base + 2.4, 0), Vector3(W * 0.95, 5.0, D * 0.9), "wood", Basis(Vector3.UP, 0.35))
	# up here is his ground: a bench, washing, cabbages, a smoking pipe of a stove, a ladder to it all
	var b := Basis(Vector3.UP, 0.35)
	k.tm.push(Transform3D(b * Basis(Vector3.BACK, deg_to_rad(-5.0)), Vector3(0, top + 0.27, 0)))
	k.fine.push(k.tm.xf)
	k._decking(-hw - 0.3, hw + 0.3, 0.02, -hd - 0.3, hd + 0.3, "boards_grey", 0.12)
	for i in 5:
		k.fine.herb("bush", Vector3(-2.5 + 0.15 * (i % 2), 0.10, -1.8 + i * 0.8), 0.5, i * 1.3)
	k.tm.box(Vector3(-2.5, 0.10, -0.2), Vector3(1.0, 0.2, 4.2), "sod", Vector3.ZERO, false)
	for sz: float in [-1.0, 1.0]:
		k.pole(Vector3(-hw - 0.2, 0, sz * (hd + 0.2)), Vector3(-hw - 0.2, 1.1, sz * (hd + 0.2)), 0.06, 0.05)
		k.pole(Vector3(hw + 0.2, 0, sz * (hd + 0.2)), Vector3(hw + 0.2, 1.1, sz * (hd + 0.2)), 0.06, 0.05)
		k.pole(Vector3(-hw - 0.3, 1.0, sz * (hd + 0.2)), Vector3(hw + 0.3, 1.02, sz * (hd + 0.2)), 0.045, 0.04)
	TownFurniture.table(k.fine, Vector3(1.0, 0.06, 0.4), 12.0, Vector2(1.4, 0.8), false, k.rng)
	TownFurniture.chair(k.fine, Vector3(1.0, 0.06, 1.4), 180.0)
	Kit.TownWares.candle(k.fine, Vector3(1.2, 0.85, 0.4))
	Kit.TownWares.open_book(k.fine, Vector3(0.7, 0.83, 0.5), 10.0)
	k.tm.tube([Vector3(2.7, 0, -1.8), Vector3(2.7, 2.4, -1.8), Vector3(2.75, 2.6, -1.75), Vector3(3.2, 2.65, -1.6)], [0.13, 0.12, 0.12, 0.14], "iron_rust", 8)
	TownFurniture.bed(k.fine, Vector3(2.2, 0.06, -0.9), 90.0, "rug_green")
	_smoke = k.here(Vector3(3.3, 2.7, -1.6))
	_up = k.here(Vector3(0.6, 0.1, -1.7))
	_book = k.here(Vector3(0.7, 0.9, 0.5))
	k.fine.pop()
	k.tm.pop()
	# his cellar stair, which used to go down: now it climbs along the wall to the deck, on posts of odd lengths
	var deck := top + 0.27 + (hw + 0.8) * sin(deg_to_rad(5.0)) + 0.06
	var up_x := -hw - 0.95
	var top_z := 0.9
	var low: Vector3 = b * Vector3(up_x, 0, 0)
	var run := 0.0
	for i in 60:      # out along the wall until it meets the hill
		run = 1.0 + i * 0.2
		low = b * Vector3(up_x, 0, top_z + run)
		if deck - run * 0.72 < k._g(low.x, low.z) + 0.1:
			break
	var steps := int(run / 0.30)
	k.into(Vector3.ZERO, rad_to_deg(0.35))
	for i in steps:
		var t := (i + 1.0) / steps
		k.board(Vector3(up_x - 0.62, deck - run * 0.72 * (1.0 - t), top_z + run * (1.0 - t)), Vector3(up_x + 0.62, deck - run * 0.72 * (1.0 - t) + 0.03 * sin(i * 2.3), top_z + run * (1.0 - t)), 0.34, 0.07, Vector3.UP, "boards_barn" if i % 5 == 2 else "boards_grey")
	for sx: float in [-0.60, 0.60]:
		k.pole(Vector3(up_x + sx, deck - run * 0.72 - 0.35, top_z + run + 0.1), Vector3(up_x + sx, deck - 0.12, top_z - 0.1), 0.09, 0.08, "timber_old", null, 7, 0.01)
		for j in 3:
			var z := top_z + run * j * 0.33
			var foot: Vector3 = b * Vector3(up_x + sx, 0, z)
			var y := deck - run * 0.72 * j * 0.33
			k.pole(Vector3(up_x + sx * 1.1, k._g(foot.x, foot.z) - 0.6, z + 0.1), Vector3(up_x + sx, y + (1.0 if sx < 0.0 else -0.1), z), 0.10, 0.08, "timber_old", null, 7, 0.015)
	k.pole(Vector3(up_x - 0.62, deck - run * 0.72 * 0.66 + 0.95, top_z + run * 0.66), Vector3(up_x - 0.62, deck + 0.95, top_z), 0.045, 0.04, "pole_grey", null, 6, 0.01)
	k._decking(up_x - 0.7, -hw + 0.1, deck, -0.3, top_z + 0.1, "boards_grey", 0.06)
	var way := ConcavePolygonShape3D.new()
	way.backface_collision = true
	var foot_y := deck - run * 0.72 - 0.12
	var e := [Vector3(up_x - 0.7, foot_y, top_z + run + 0.15), Vector3(up_x + 0.7, foot_y, top_z + run + 0.15), Vector3(up_x + 0.7, deck, top_z), Vector3(up_x - 0.7, deck, top_z), Vector3(-hw + 0.1, deck, top_z), Vector3(-hw + 0.1, deck, -0.4), Vector3(up_x - 0.7, deck, -0.4)]
	way.set_faces(PackedVector3Array([e[0], e[1], e[2], e[0], e[2], e[3], e[3], e[4], e[5], e[3], e[5], e[6]]))
	k.tm.add_shape(way, Transform3D.IDENTITY, "wood")
	k.out()
	# his signpost, which is right as he sees it: foot in the air, arms below
	var s := k._at(-7.5, 6.4, 0.0)
	k.pole(s - Vector3(0, 0.4, 0), s + Vector3(0.1, 3.0, 0), 0.10, 0.14, "timber_old", null, 7)
	k.stones.put("round", s + Vector3(0.1, 3.2, 0), Vector3(0.8, 0.6, 0.7), Kit.Loose.turned(0, 20, 8), 0.7, 0.2)
	k.board(s + Vector3(-0.7, 0.75, 0.1), s + Vector3(0.9, 0.62, 0.1), 0.24, 0.05, Vector3(0, 0, 1), "boards_grey")
	k.board(s + Vector3(0.75, 1.15, 0.1), s + Vector3(-0.8, 1.25, 0.1), 0.22, 0.05, Vector3(0, 0, 1), "boards_grey")
	# chairs, a lamp and a kettle hang under the porch on strings, the right way down
	for i in 3:
		var a := 0.5 + i * 1.1
		var p := Vector3(cos(a) * 5.4, base + 1.6 + 0.4 * (i % 2), sin(a) * 4.6)
		var up := Vector3(p.x * 0.55, top - 0.4, p.z * 0.55)
		k.rope(up, p + Vector3(0, 0.4, 0), 0.0, 0.012)
	for q: Array in [[Vector3(-2.6, top - 2.3, 3.6), 1.7], [Vector3(2.9, top - 2.0, 2.9), 1.4]]:      # lanterns, hung the right way up for once
		k.rope(q[0], (q[0] as Vector3) + Vector3(0.1, 2.2, -1.0), 0.0, 0.012)
		TownFurniture.lantern(k.tm, q[0], "lantern", q[1])
		k.lights.append([(q[0] as Vector3) + Vector3(0, -0.5, 0.6), Color(1.0, 0.66, 0.36), 8.0, 1.9])
	k.stones.pave(_path(), func(_t: float) -> float: return 1.7, func(_t: float) -> float: return 0.35, 0.8)


var _smoke := Vector3.ZERO
var _up := Vector3.ZERO
var _book := Vector3.ZERO


func _path() -> Array:
	var out := []
	for i in 15:
		out.append(Vector2(-5.6 - 0.8 * sin(i * 0.4), 4.0 + i * 1.05))
	return out


func dress() -> void:
	lamp(_book + Vector3(0, 0.6, 0), Color(1.0, 0.72, 0.42), 1.2, 7.0)
	chest(_up, 3, 180.0)
	use_spot(_book, 1.8, func() -> String: return "Read the hermit's book", func() -> void:
		say("It is written upside down. \"Day 9,014. Another one came past, walking on the ceiling. I waved. One should be kind to them.\"", 8.0))

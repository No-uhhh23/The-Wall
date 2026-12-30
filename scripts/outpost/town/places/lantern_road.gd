extends RefCounted
## The last stretch of the north road, before the wood and the cave. Everybody who goes through the Wall walks
## it, so it is where the town keeps count: two leaning stones with the tally of those who went out and those
## who came home, a line of lanterns between them, one for each who is still out there, and along the road
## the things of people nobody came back to fetch. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const Carved := preload("res://scripts/outpost/town/ruin_stones.gd")
const GATE := Vector2(-1.0, -186.4)
const WIDE := 5.1          # from the middle of the road to the middle of each stone
const MID := [Vector2(5.6, -146), Vector2(3, -152), Vector2(-1.4, -159), Vector2(-5, -166), Vector2(-4.4, -173), Vector2(-2, -180), Vector2(-0.9, -186.4), Vector2(0, -191)]

static var _board := Transform3D()      # where the board hangs on the right stone: draw() finds it, finish() hangs it


static func draw(tm: TownMesh, h: Callable) -> void:
	_tally(tm, h)
	_line(tm, h)
	_stakes(tm, h)
	_kerb(tm, h)


static func _tally(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(7100)
	for s: float in [-1.0, 1.0]:
		var foot := Kit.on(h, GATE.x + s * WIDE, GATE.y, 0.0)
		var tall := 5.7 if s < 0.0 else 5.2
		# +Z looks back at the town; both lean in over the road, one more than the other
		tm.push(Transform3D(Basis(Vector3.UP, s * -0.16) * Basis(Vector3.BACK, s * (0.085 if s < 0.0 else 0.05)) * Basis(Vector3.RIGHT, 0.02), foot))
		var skin := Kit.block_skin(tm, Vector3(0, tall * 0.5 - 0.5, 0), Vector3(1.75, tall + 1.0, 0.95), "ancient_cut", Vector3.ZERO, 16, 0.085)
		var face := PackedVector3Array()      # what looks at the town: only this is cut
		for i in range(0, skin.size(), 3):
			var n: Vector3 = (skin[i + 2] - skin[i]).cross(skin[i + 1] - skin[i]).normalized()
			if n.z > 0.8:
				face.append_array(skin.slice(i, i + 3))
		# (Carved.cut lays its strokes 13 mm out; on a face this flat 4 are enough)
		var front := func(x: float, y: float) -> Vector3:
			var p: Variant = Kit.touch(face, Vector3(x, y, 3.0), Vector3.FORWARD)
			return (p if p != null else Vector3(x, y, 0.0)) - Vector3(0, 0, 0.009)
		var sides := func(y: float) -> Vector2:      # how far the face reaches left and right at a height
			var out := Vector2(1.0, -1.0)
			for k in 47:
				var x := -0.92 + k * 0.04
				if Kit.touch(face, Vector3(x, y, 3.0), Vector3.FORWARD) != null:
					out = Vector2(minf(out.x, x), maxf(out.y, x))
			return out
		# the head of each: a sun going down on the one, coming up on the other
		var lo: Vector2 = sides.call(tall - 1.0)
		var hi: Vector2 = sides.call(tall - 1.0 - s * 0.5)
		var wide := Vector2(maxf(lo.x, hi.x), minf(lo.y, hi.y))
		var top := Vector2((wide.x + wide.y) * 0.5, tall - 1.0)
		var big := clampf((wide.y - wide.x) * 0.5 / 0.64, 0.6, 1.0)
		for ring in 3:
			var line := []
			for k in 15:
				var a := PI * k / 14.0
				line.append(top + Vector2(cos(a), sin(a) * -s) * (0.17 + ring * 0.1) * big)
			Carved.cut(tm, front, [line], 0.045 * big)
		for k in 7:
			var a := PI * (k + 0.5) / 7.0
			var d := Vector2(cos(a), sin(a) * -s) * big
			Carved.cut(tm, front, [[top + d * 0.44, top + d * 0.5, top + d * 0.58]], 0.045 * big)
		# the tally: four strokes and one across, row after row, cut by different hands
		var rows := 13 if s < 0.0 else 9
		for row in rows:
			var y := tall - 1.62 - row * 0.235
			var up: Vector2 = sides.call(y + 0.08)
			var low: Vector2 = sides.call(y - 0.08)
			var x := maxf(up.x, low.x) + 0.07 + r.randf_range(0, 0.05)
			var end := minf(up.y, low.y) - 0.05
			var groups := 6 if not (s > 0.0 and row == rows - 1) else 2
			for g in groups:
				if x + 0.17 > end:
					break
				if r.randf() < 0.05:
					x += 0.24
					continue
				var tilt := r.randf_range(-0.02, 0.02)
				for q in 4:
					var p := Vector2(x + q * 0.043, y + r.randf_range(-0.008, 0.008))
					Carved.cut(tm, front, [[p + Vector2(tilt, 0.07), p + Vector2(tilt * 0.4, 0.03), p + Vector2(-tilt, -0.07)]], 0.02)
				Carved.cut(tm, front, [[Vector2(x - 0.03, y - 0.05), Vector2(x + 0.02, y - 0.024), Vector2(x + 0.16, y + 0.05)]], 0.018)
				x += 0.245
		# an iron band where it split once, bent to the stone all the way round
		var belt := tall * (0.78 if s < 0.0 else 0.85)
		var girth := PackedVector2Array()
		for k in 96:
			var d := Vector3(cos(TAU * k / 96.0), 0, sin(TAU * k / 96.0))
			for y: float in [belt - 0.055, belt + 0.055]:
				var p: Variant = Kit.touch(skin, Vector3(0, y, 0) + d * 3.0, -d)
				if p != null:
					girth.append(Vector2(p.x, p.z))
		girth = Geometry2D.convex_hull(girth)      # closed; iron is stretched over a hollow, not pressed into it
		J.sheet(tm, girth.size() - 1, 5, "iron_rust", Vector3.UP, Vector2(4.6, 0.16), func(u: float, v: float) -> Vector3:
			var q := girth[roundi(u * (girth.size() - 1))]
			var k := roundi(v * 5.0)
			q += q.normalized() * [-0.06, 0.014, 0.024, 0.024, 0.014, -0.06][k]
			return Vector3(q.x, belt + [0.055, 0.055, 0.045, -0.045, -0.055, -0.055][k], q.y))
		if s > 0.0:      # the board hangs flat on the face, clear of its bumps
			var at := Vector2(0.0, 1.2)
			var span: Vector2 = sides.call(at.y)
			at.x = (span.x + span.y) * 0.5
			var l: Vector3 = front.call(at.x - 0.4, at.y)
			var ri: Vector3 = front.call(at.x + 0.4, at.y)
			var u: Vector3 = front.call(at.x, at.y + 0.2)
			var dn: Vector3 = front.call(at.x, at.y - 0.2)
			var out := (ri - l).cross(u - dn).normalized()
			var mid: Vector3 = front.call(at.x, at.y)
			var proud := 0.0
			for q: Vector3 in [l, ri, u, dn]:
				proud = maxf(proud, (q - mid).dot(out))
			var right := Vector3.UP.cross(out).normalized()
			_board = tm.xf * Transform3D(Basis(right, out.cross(right), out) * Basis(Vector3.BACK, 0.03), mid + out * (proud + 0.036))
		tm.add_shape(TownMesh.box_shape(Vector3(1.7, tall, 0.95)), Transform3D(Basis(), Vector3(0, tall * 0.5, 0)), "stone")
		tm.pop()
		# packing stones, moss, and what is laid down there: candles, a cup, somebody's flowers
		Kit.rubble(tm, h, Vector2(foot.x, foot.z - 0.2), 1.25, 15, 0.62, 7110 + int(s), "ancient_cut")
		Stones.block(tm, foot + Vector3(-s * 0.1, 0.1, 1.05), Vector3(1.9, 0.3, 0.95), "ancient_cut", Vector3(1.5, s * 5.0, 1), 6, 0.06)
		for k in 9:
			var c := foot + Vector3(-s * 0.1 + r.randf_range(-0.8, 0.8), 0.25, 1.05 + r.randf_range(-0.3, 0.32))
			var tallc := r.randf_range(0.04, 0.17)
			tm.cyl(c, r.randf_range(0.024, 0.04), tallc, "wax", 7, 0.02)
			if k % 3 != 2:
				tm.flame(c + Vector3(0, tallc, 0), 0.05, 0.09)
		tm.herb("bundle", foot + Vector3(s * 0.45, 0.27, 1.2), 0.9, 1.0 + s, Color(0.93, 0.9, 0.82))
		tm.herb("ivy", foot + Vector3(s * 0.75, 0.5, 0.5), 1.1, 0.3)
		tm.herb("ivy", foot + Vector3(s * 0.8, 1.3, 0.42), 0.8, 1.3)
	var left := Kit.on(h, GATE.x - WIDE, GATE.y)
	TownWares.round_shield(tm, left + Vector3(-1.02, 0.42, 0.78), 14.0, "paint_ochre", 0.44, 18.0)
	TownWares.boots(tm, left + Vector3(0.72, 0.26, 1.2), 30.0)
	var right := Kit.on(h, GATE.x + WIDE, GATE.y)
	TownWares.helmet(tm, right + Vector3(-0.55, 0.38, 0.98), 25.0, "iron_rust")


## Where the lanterns hang on the line: [point, is it lit]
static func _hooks(h: Callable) -> Array:
	var a := Kit.on(h, GATE.x - WIDE + 0.55, GATE.y + 0.12, 5.35)
	var b := Kit.on(h, GATE.x + WIDE - 0.45, GATE.y + 0.12, 4.95)
	var out := []
	for k in 11:
		var t := (k + 0.7) / 11.4
		out.append([a.lerp(b, t) - Vector3(0, 4.0 * t * (1.0 - t) * 0.85, 0), k % 4 != 2])
	return out


static func _line(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(7200)
	var hooks := _hooks(h)
	var a := Kit.on(h, GATE.x - WIDE + 0.55, GATE.y + 0.12, 5.35)
	var b := Kit.on(h, GATE.x + WIDE - 0.45, GATE.y + 0.12, 4.95)
	Kit.rope(tm, a, b, 0.85, 0.03, "rope", 26)
	Kit.rope(tm, a + Vector3(0, 0.05, 0.03), b + Vector3(0, 0.04, -0.03), 0.87, 0.016, "rope", 26)
	for e: Vector3 in [a, b]:
		tm.tube([e + Vector3(0, 0.12, -0.3), e + Vector3(0, 0.12, 0.04), e + Vector3(0, -0.08, 0.06), e + Vector3(0, -0.08, -0.3)], [0.03, 0.03, 0.03, 0.03], "iron_rust", 6)
		for k in 4:
			tm.tube([e + Vector3(-0.05, -0.05, 0.02), e + Vector3(0.02 * k - 0.02, -0.5 - 0.12 * k, 0.05)], [0.02, 0.012], "rope", 4)
	for k in hooks.size():
		var p: Vector3 = hooks[k][0]
		var drop := r.randf_range(0.12, 0.62)
		tm.tube([p, p - Vector3(0, drop, 0)], [0.009, 0.009], "rope", 4)
		if hooks[k][1]:
			TownFurniture.lantern(tm, p - Vector3(0, drop - 0.02, 0), "lantern" if k % 3 else "lantern_rose", r.randf_range(0.78, 1.02))
		else:      # home again: only the hook and the name tag are left
			tm.tube([p - Vector3(0, drop, 0), p - Vector3(0.03, drop + 0.07, 0), p - Vector3(-0.02, drop + 0.1, 0), p - Vector3(-0.04, drop + 0.05, 0)], [0.008, 0.008, 0.008, 0.006], "iron", 5)
		tm.push(Transform3D(Basis(Vector3.UP, r.randf_range(-0.7, 0.7)), p - Vector3(0.0, 0.1, -0.04)))
		tm.box(Vector3(0, -0.06, 0), Vector3(0.05, 0.12, 0.008), ["wood", "boards_grey", "copper_old"][k % 3], Vector3(0, 0, r.randf_range(-14, 14)), false)
		tm.pop()


## Stakes along the road, each with what one person left behind.
static func _stakes(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(7300)
	var road := Kit.curve(MID.map(func(v: Vector2) -> Vector3: return Vector3(v.x, 0, v.y)), 6)
	for k in 7:
		var i := 5 + k * 5
		var s := -1.0 if k % 2 else 1.0
		var way := (road[i + 1] - road[i]).normalized()
		var p2 := road[i] + Vector3(-way.z, 0, way.x) * s * r.randf_range(4.5, 5.0)
		var p := Kit.on(h, p2.x, p2.z)
		var tall := r.randf_range(2.5, 3.3)
		tm.push(Transform3D(Basis(Vector3.UP, atan2(-(p2.x - road[i].x), -(p2.z - road[i].z)) + 0.5 * s), p))      # +Z over the road, turned to those who come
		var top := Vector3(r.randf_range(-0.25, 0.25), tall, r.randf_range(-0.05, 0.3))
		var bend := Vector3(r.randf_range(-0.14, 0.14), tall * 0.5, r.randf_range(-0.12, 0.1))
		Kit.limb(tm, [Vector3(0, -0.45, 0), bend, top], 0.1, 0.055, "timber_old", 7310 + k, 10, 0.12, 0.7, 0.3)
		for q in 5:
			var a := TAU * q / 5.0 + k
			Stones.block(tm, Vector3(cos(a) * 0.26, 0.07, sin(a) * 0.26), Vector3(0.34, 0.27, 0.26), "ancient_cut", Vector3(r.randfn(0, 10), 90 - rad_to_deg(a), r.randfn(0, 6)), 3, 0.13)
		tm.add_shape(TownMesh.cyl_shape(0.15, tall), Transform3D(Basis(), Vector3(0, tall * 0.5, 0)), "timber")
		var at := bend.lerp(top, 0.45) + Vector3(0, 0, 0.11)
		var strap := func(y: float) -> void:
			var q := bend.lerp(top, (y - bend.y) / (top.y - bend.y))
			J.turned(tm, Vector3(q.x, y, q.z), [Vector2(0.08, 0), Vector2(0.105, 0.012), Vector2(0.1, 0.04), Vector2(0.108, 0.06), Vector2(0.08, 0.078)], 10, "rope")
		strap.call(at.y + 0.32)
		match k:
			0, 4:
				TownWares.round_shield(tm, at + Vector3(0, 0, 0.02), 0.0, ["paint_blue", "paint_red"][k / 4], 0.46, 6.0)
				TownWares.helmet(tm, top + Vector3(0, 0.02, 0), 12.0, ["steel", "iron_rust"][k / 4])
			1:
				TownWares.heater_shield(tm, at + Vector3(0, -0.05, 0.03), 0.0, "paint_green", 1.05)
				tm.push(Transform3D(Basis(Vector3.BACK, 0.35), at + Vector3(0.22, -0.55, 0)))
				TownWares.sword(tm, Vector3.ZERO, 0.0, Vector3(0, 0, 180), 1.0, "iron_rust")
				tm.pop()
			2, 5:      # a cloak on a crossbar, the wind still in it
				J.beam(tm, at + Vector3(-0.62, 0.42, -0.02), at + Vector3(0.6, 0.47, -0.02), 0.06, 0.05, "timber_old", 7340 + k, {"arris": 0.014, "rough": 0.006})
				var ph := r.randf() * TAU
				J.cloth(tm, 9, 10, ["cloth_wine", "cloth_moss"][k / 5], 5, Vector2(1.05, 1.5), func(u: float, v: float) -> Vector3:
					var fold := 0.075 * sin(u * 15.0 + ph) * (0.4 + v)
					return at + Vector3((u - 0.5) * (1.0 - 0.3 * v) + 0.12 * v * v, 0.42 + 0.05 * u - v * (1.35 - 0.28 * sin(u * 9.0 + ph)), 0.06 + fold + 0.2 * v * v), "lrb")
				if k == 5:
					TownWares.helmet(tm, top + Vector3(0, 0.0, 0), -8.0, "copper")
			3:
				tm.push(Transform3D(Basis(Vector3.RIGHT, 0.45), at + Vector3(0, -0.45, 0.1)))
				TownWares.boots(tm, Vector3.ZERO, 0.0)
				tm.pop()
				Kit.rope(tm, at + Vector3(-0.05, 0.3, 0), at + Vector3(0.0, -0.2, 0.08), 0.0, 0.008, "leather_dark", 3)
				J.cushion(tm, at + Vector3(0.22, 0.0, 0.0), Vector3(0.4, 0.46, 0.24), "leather", 5, 0.45, 12, 8)
			_:
				J.beam(tm, at + Vector3(-0.4, 0.3, -0.02), at + Vector3(0.42, 0.28, -0.02), 0.05, 0.045, "timber_old", 7350, {"arris": 0.012})
				for q in 4:      # four of one company, their tags on one bar
					var x := -0.32 + q * 0.21
					var l: float = [0.22, 0.36, 0.28, 0.4][q]
					tm.tube([at + Vector3(x, 0.3, 0.02), at + Vector3(x, 0.3 - l, 0.03)], [0.006, 0.006], "leather_dark", 4)
					J.turned_flat(tm, at + Vector3(x, 0.24 - l, 0.04), 0.075, 0.02, ["copper_old", "brass", "copper_old", "iron_rust"][q])
		for q in 3:      # ribbons
			var c := top - Vector3(0, 0.16 + q * 0.07, 0)
			var way2 := r.randf_range(0.25, 0.5)
			J.cloth(tm, 1, 5, ["cloth_rust", "cloth_oat", "cloth_slate"][(q + k) % 3], 0, Vector2(0.07, 0.6), func(u: float, v: float) -> Vector3: return c + Vector3(way2 * v * v + 0.05, -0.55 * v, (u - 0.5) * 0.07 + 0.04 * sin(v * 7.0 + q * 2.0)), "b")
		tm.pop()


## Old kerbs, sunk and shouldered aside by roots, thinning out toward the trees.
static func _kerb(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(7400)
	var road := Kit.curve(MID.map(func(v: Vector2) -> Vector3: return Vector3(v.x, 0, v.y)), 10)
	for s: float in [-1.0, 1.0]:
		var due := 0.0
		for i in road.size() - 1:
			var way := road[i + 1] - road[i]
			due -= way.length()
			if due > 0.0:
				continue
			var l := r.randf_range(0.6, 1.15)
			due = l + 0.05
			if r.randf() < 0.12:
				due += r.randf_range(0.4, 1.4)
				continue
			var d := way.normalized()
			var p := road[i] + d * l * 0.5 + Vector3(-d.z, 0, d.x) * s * (3.15 + r.randfn(0, 0.07))
			if absf(p.z - GATE.y) < 1.0:
				continue
			Stones.block(tm, Kit.on(h, p.x, p.z, 0.02), Vector3(r.randf_range(0.26, 0.4), 0.3, l), "ancient_cut", Vector3(r.randfn(0, 3), rad_to_deg(atan2(d.x, d.z)) + r.randfn(0, 4), r.randfn(0, 6)), 3, 0.09)


static func finish(root: Node3D, h: Callable) -> void:
	TownFx.light(root, Kit.on(h, GATE.x, GATE.y + 0.8, 3.6), Color(1.0, 0.72, 0.44), 1.7, 12.0)
	Carving.board(root, _board, Vector3(1.15, 0.46, 0.05), "Light one when you go\nput it out when you are home", false)

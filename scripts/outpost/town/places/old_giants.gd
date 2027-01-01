extends RefCounted
## The giants' leavings, each where town_ruins.gd has its stone to read: the king who listens in the sunken
## court, the open hand people still give stones to, the legs whose owner walked on, the head that began to
## smile, and the seat the town keeps warm. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const Giants := preload("res://scripts/outpost/town/giants.gd")
const Carved := preload("res://scripts/outpost/town/ruin_stones.gd")
const J := Kit.J
const Stones := Kit.Stones
const KING := Vector2(-75.4, -0.6)
const HAND := Vector2(78, -83)
const LEGS := Vector2(-70, -168)
const HEAD := Vector2(42, -164)
const SEAT := Vector2(-234, 2)
const HEAD_YAW := -6.0


static func draw(tm: TownMesh, h: Callable) -> void:
	_king(tm, h)
	_hand(tm, h)
	_legs(tm, h)
	_head(tm, h)
	_seat(tm, h)


## Stands the frame at `at`; what it gives back is the ground inside that frame.
static func frame(tm: TownMesh, h: Callable, at: Vector2, yaw: float) -> Callable:
	var base: float = h.call(at.x, at.y)
	tm.push_at(Vector3(at.x, base, at.y), yaw)
	var c := cos(deg_to_rad(yaw))
	var s := sin(deg_to_rad(yaw))
	return func(x: float, z: float) -> float: return float(h.call(at.x + x * c + z * s, at.y - x * s + z * c)) - base


static func _king(tm: TownMesh, h: Callable) -> void:
	var low := frame(tm, h, KING, 43.0)
	var r := J.dice(1717)
	Giants.king(tm, 2.5, low)
	# the floor broke where he came up through it
	for k in 26:
		var a := TAU * k / 26.0 + r.randf_range(-0.08, 0.08)
		var p := Vector3(sin(a) * r.randf_range(4.0, 4.6), 0, cos(a) * r.randf_range(2.5, 3.1) - 0.3)
		var s := r.randf_range(0.5, 1.15)
		Stones.block(tm, Vector3(p.x, float(low.call(p.x, p.z)) + 0.08, p.z), Vector3(s * 1.25, 0.22, s), "boulder", Vector3(r.randf_range(4, 24) * cos(a), r.randf() * 360.0, -r.randf_range(4, 24) * sin(a)), 3, 0.09)
	# where they sat to hear it breathe: two rows of worn seats, turned to him
	for row in 2:
		for k in 7:
			if (row == 0 and k == 5) or (row == 1 and k == 1):
				continue
			var a: float = (k - 3) * [0.24, 0.2][row]
			if row == 1 and absf(a) < 0.1:
				continue      # the way in
			var d: float = [6.6, 8.3][row]
			var p := Vector3(sin(a) * d, 0, cos(a) * d - 0.6)
			p.y = low.call(p.x, p.z)
			if p.y > 0.6:
				continue
			tm.push(Transform3D(Basis(Vector3.UP, a + r.randfn(0, 0.05)), p))
			for sx: float in [-0.42, 0.42]:
				Stones.block(tm, Vector3(sx, 0.16, 0), Vector3(0.26, 0.44, 0.4), "ancient_cut", Vector3(0, r.randfn(0, 5), 0), 3, 0.06)
			Stones.block(tm, Vector3(0, 0.43, 0), Vector3(1.32, 0.16, 0.52), "ancient_cut", Vector3(r.randfn(0, 1.5), 0, r.randfn(0, 2)), 5, 0.05)
			tm.add_shape(TownMesh.box_shape(Vector3(1.3, 0.5, 0.5)), Transform3D(Basis(), Vector3(0, 0.25, 0)), "stone")
			if k == 3 and row == 0 or k == 1 and row == 0:
				J.cushion(tm, Vector3(0.1, 0.57, 0), Vector3(0.5, 0.13, 0.42), "cloth_rust" if k == 3 else "cloth_moss", k * 7, 0.4)
			tm.pop()
	# the lamp somebody brought, snuffed and turned over
	J.turned(tm, Vector3(1.5, float(low.call(1.5, 5.6)) + 0.02, 5.6), [Vector2(0, 0), Vector2(0.09, 0), Vector2(0.1, 0.04), Vector2(0.05, 0.07), Vector2(0.07, 0.16), Vector2(0.03, 0.2), Vector2(0, 0.2)], 12, "iron_rust")
	for e: Array in [[-3.2, 2.4, "ivy", 1.5], [3.0, -2.0, "bush", 0.9], [-4.4, 0.4, "daisy", 1.0], [-3.9, 1.6, "daisy", 0.9], [4.6, 1.2, "bells", 1.0]]:
		if e[2] != "ivy":
			tm.herb(e[2], Vector3(e[0], low.call(e[0], e[1]), e[1]), e[3], r.randf() * TAU, Color(0.93, 0.92, 0.86))
	tm.pop()


static func _hand(tm: TownMesh, h: Callable) -> void:
	var low := frame(tm, h, HAND, -35.0)
	var r := J.dice(2121)
	var s := 3.1
	var tilt := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-50)) * Basis(Vector3.UP, 0.14), Vector3(0, 0.95, 0.6))
	tm.push(tilt)
	Giants.hand(tm, s, [0.52, 0.46, 0.5, 0.62], 0.62, 0.85, 21, [1.0, 1.0, 1.0, 0.62])
	# a carved band round the wrist: open hands, one after another
	for y: float in [-0.13, -0.42]:
		var ring := []
		var thick := []
		for k in 33:
			var a := TAU * k / 32.0
			ring.append(Vector3(sin(a) * 0.315, y, cos(a) * 0.27) * s)
			thick.append(0.075)
		tm.tube(ring, thick, "ancient_smooth", 7)
	# what it is given: stones, river-worn, some with a name on them
	for k in 74:
		var at := Vector2(clampf(r.randfn(0.0, 0.15), -0.32, 0.32), clampf(r.randfn(0.55, 0.16), 0.2, 0.95))
		var pile := 0.34 * exp(-(at - Vector2(0, 0.55)).length_squared() / 0.05)
		var rad := r.randf_range(0.1, 0.24)
		var p := Vector3(at.x, at.y, 0.13 + pile * r.randf_range(0.35, 1.0)) * s
		tm.push(Transform3D(Basis.from_euler(Vector3(r.randf() * TAU, r.randf() * TAU, r.randf() * TAU)), p))
		tm.blob(Vector3.ZERO, Vector3(rad, rad * r.randf_range(0.5, 0.72), rad * r.randf_range(0.75, 0.95)), "river_stone", 10, 7)
		tm.pop()
	tm.pop()
	# the ones that would not fit, laid in a spiral at its foot, and a cairn by the way in
	for k in 58:
		var a := 0.9 + k * 0.2
		var d := 1.0 + k * 0.035
		var p := Vector3(-0.2 + sin(a) * d * 0.95, 0, 3.8 + cos(a) * d * 0.7)
		var rad := r.randf_range(0.09, 0.15)
		tm.push_at(Vector3(p.x, float(low.call(p.x, p.z)) + rad * 0.25, p.z), r.randf() * 360.0)
		tm.blob(Vector3.ZERO, Vector3(rad * 1.2, rad * 0.62, rad), "river_stone", 9, 6)
		tm.pop()
	var y := 0.0
	for k in 6:
		var rad := 0.42 - k * 0.055
		tm.push_at(Vector3(2.7, float(low.call(2.7, 4.4)) + y + rad * 0.3, 4.4) + Vector3(r.randfn(0, 0.025), 0, r.randfn(0, 0.025)), r.randf() * 360.0, Vector3(r.randfn(0, 3), 0, r.randfn(0, 3)))
		tm.blob(Vector3.ZERO, Vector3(rad, rad * 0.4, rad * 0.86), "river_stone", 14, 8)
		tm.pop()
		y += rad * 0.66
	tm.add_shape(TownMesh.cyl_shape(0.4, 1.4), Transform3D(Basis(), Vector3(2.7, 0.5, 4.4)), "stone")
	# a basket of them for whoever came without
	var bx := Vector3(-2.7, float(low.call(-2.7, 3.6)), 3.6)
	J.turned(tm, bx, [Vector2(0, 0.02), Vector2(0.25, 0), Vector2(0.3, 0.12), Vector2(0.34, 0.3), Vector2(0.36, 0.33), Vector2(0.32, 0.33), Vector2(0.28, 0.2), Vector2(0, 0.2)], 18, "wicker")
	for k in 12:
		var a := k * 2.4
		tm.blob(bx + Vector3(cos(a) * 0.055 * sqrt(k) * 1.2, 0.25 + 0.05 * (k % 2), sin(a) * 0.055 * sqrt(k) * 1.2), Vector3(0.09, 0.055, 0.075), "river_stone", 9, 6)
	# turf heaved up where the arm goes down
	Kit.rubble(tm, low, Vector2(0.3, -1.9), 1.5, 9, 0.75, 2122)
	Kit.rubble(tm, low, Vector2(-2.0, -0.9), 0.9, 6, 0.5, 2123)
	for k in 9:
		var a := r.randf_range(1.9, 4.6)
		var p := Vector3(sin(a) * 2.4, 0, -0.9 + cos(a) * 1.9)
		tm.herb(["meadow", "daisy", "bells"][k % 3], Vector3(p.x, low.call(p.x, p.z), p.z), r.randf_range(0.8, 1.2), r.randf() * TAU, Color(0.93, 0.92, 0.86))
	tm.pop()


static func _legs(tm: TownMesh, h: Callable) -> void:
	var low := frame(tm, h, LEGS, 12.0)
	var r := J.dice(2222)
	var big := 1.3
	# what he stood on: three courses, the front corner gone with the foot that left
	for c in 3:
		var w := 9.0 - c * 0.9
		var d := 6.4 - c * 0.8
		var y := -0.35 + c * 0.55
		for side in 4:
			var long := w if side % 2 == 0 else d
			var off := d * 0.5 if side % 2 == 0 else w * 0.5
			var x := -long * 0.5
			while x < long * 0.5 - 0.25:
				var l := minf(r.randf_range(0.8, 1.7), long * 0.5 - x)
				var turn := side * PI * 0.5
				var p := Basis(Vector3.UP, turn) * Vector3(x + l * 0.5, 0, off - 0.42)
				var lost := p.x < -1.2 and p.z > 0.8 and r.randf() < 0.32 + c * 0.24
				if not lost:
					Stones.block(tm, p + Vector3(0, y + 0.27, 0), Vector3(l - 0.02, 0.54, 0.86), "ancient_cut", Vector3(r.randfn(0, 0.6), rad_to_deg(turn) + r.randfn(0, 0.8), r.randfn(0, 0.6)), 4, 0.045)
				x += l
		tm.add_shape(TownMesh.box_shape(Vector3(w - 0.1, 0.55, d - 0.1)), Transform3D(Basis(), Vector3(0, y + 0.27, 0)), "stone")
	_packed(tm, low, Vector2(9.0, 6.4), 3, 0.55, -0.35, J.dice(2223))
	for i in 5:
		for j in 3:
			if i == 0 and j == 2:
				continue
			Stones.block(tm, Vector3((i - 2) * 1.34, 1.2 + r.randf_range(-0.02, 0.02), (j - 1) * 1.3), Vector3(1.32, 0.3, 1.28), "ancient_cut", Vector3(r.randfn(0, 0.7), r.randfn(0, 0.8), r.randfn(0, 0.7)), 4, 0.04)
	tm.add_shape(TownMesh.box_shape(Vector3(6.7, 0.3, 4.0)), Transform3D(Basis(), Vector3(0, 1.2, 0)), "stone")
	for sx: float in [-1.0, 1.0]:
		var step := 0.75 if sx < 0.0 else -0.55
		var at := Vector3(sx * 1.55, 1.32, step)
		tm.push(Transform3D(Basis(Vector3.UP, sx * 0.1), at))
		Carved.foot(tm, Vector3.ZERO, 2.7 * big, -sx)
		tm.push(Transform3D(Basis.from_scale(Vector3.ONE * big), Vector3.ZERO))
		Carved.leg(tm, Vector3(0, 0.55, -0.2), 5.5 if sx < 0.0 else 3.0, 1.0, 5 if sx < 0.0 else 9)
		# sandals: a sole, straps over the foot and wound up the shin
		var sole := []
		for k in 25:
			var a := TAU * k / 24.0
			sole.append(Vector3(cos(a) * lerpf(0.46, 0.56, 0.5 + 0.5 * sin(a)), 0.05, 0.36 + sin(a) * 1.28))
		var thick := []
		thick.resize(25)
		thick.fill(0.085)
		tm.tube(sole, thick, "ancient_smooth", 7)
		for q: Array in [[0.95, 0.46, 0.62], [0.55, 0.42, 0.84], [0.2, 0.42, 1.06]]:
			var over := []
			for k in 13:
				var a := PI * k / 12.0
				over.append(Vector3(cos(a) * q[1] * 1.04, sin(a) * q[2] * 0.95 + 0.04, float(q[0])))
			var w := []
			w.resize(13)
			w.fill(0.062)
			tm.tube(over, w, "ancient_smooth", 6)
		tm.pop()
		tm.pop()
	# a hem of his cloak, still caught on the back of the plinth
	J.sheet(tm, 40, 10, Giants.SKIN, Vector3.BACK, Vector2(4.6, 2.4), func(u: float, v: float) -> Vector3:
		var x := lerpf(-2.9, 2.6, u)
		var top := 3.4 + 0.9 * sin(u * 5.0) + 0.35 * sin(u * 17.0)
		return Vector3(x, lerpf(1.25, top, v), -1.95 - 0.3 * v + 0.16 * sin(u * 34.0) * (1.0 - 0.4 * v) + 0.25 * sin(u * 6.0)), true)
	tm.add_shape(TownMesh.box_shape(Vector3(5.4, 2.4, 0.5)), Transform3D(Basis(), Vector3(-0.1, 2.4, -2.05)), "stone")
	Kit.rubble(tm, low, Vector2(-4.4, 3.4), 1.3, 8, 0.8, 2223)
	Kit.rubble(tm, low, Vector2(4.6, -2.4), 1.2, 6, 0.7, 2224)
	# and the rest of him walked on: his prints, full of rain, then of flowers
	for k in 5:
		var sx := 1.0 if k % 2 else -1.0
		var at := Vector3(sx * 1.35 + 0.3 * k, 0, 7.4 + k * 4.4)
		_print(tm, low, at, sx, 0.06 + 0.05 * k, k, r)
	tm.pop()


## A bare footprint as long as a cart, its mud squeezed up round the edge. nr: how old it looks.
## What a plinth is filled with behind its dressed blocks: broken stone rammed into earth, course by course. Shown
## where blocks are gone from the front left corner (Noah, Jan 1: a statue this heavy never stood on a hollow ring).
static func _packed(tm: TownMesh, low: Callable, size: Vector2, courses: int, tall: float, y0: float, r: RandomNumberGenerator) -> void:
	tm.box(Vector3(0, y0 - 0.38, 0), Vector3(size.x - 0.5, 0.8, size.y - 0.5), "ancient_bed", Vector3.ZERO, false)      # the footing, where the hill falls away
	for c in courses:
		var half := size * 0.5 - Vector2(0.45, 0.4) * c - Vector2(0.30, 0.30)
		var y := y0 + c * tall
		tm.box(Vector3(0, y + tall * 0.5, 0), Vector3(half.x * 2.0 - 0.62, tall + 0.02, half.y * 2.0 - 0.62), "ancient_bed", Vector3.ZERO, false)
		for side in 2:      # along the front, then along the left
			var long := half.x if side == 0 else half.y
			var x := -long + 0.25
			while x < (0.6 if side == 0 else long):
				var s := r.randf_range(0.26, 0.42)
				var deep := r.randf_range(0.10, 0.42) + s * 0.6
				var p := Vector3(x + s, 0, half.y - deep) if side == 0 else Vector3(-half.x + deep, 0, -(x + s))
				var lie := 0.0
				while lie < tall - 0.08:      # two or three, one on another, to the top of the course
					var h := minf(r.randf_range(0.20, 0.34), tall - lie + 0.05)
					var q := p + Vector3(r.randfn(0, 0.05), y + lie + h * 0.5, r.randfn(0, 0.05))
					if r.randf() < 0.62:
						TownProps.boulder(tm, q, Vector3(s * 1.25, h * 0.66, s * 1.1), r.randi())
					else:      # a piece of an older wall
						Stones.block(tm, q, Vector3(s * 2.1, h * 1.05, s * 1.7), "ancient_cut", Vector3(r.randfn(0, 7), r.randf() * 360.0, r.randfn(0, 7)), 3, 0.06)
					lie += h * 0.86
				x += s * 1.75
	for k in 15:      # and what has run out of the gap
		var s := r.randf_range(0.08, 0.30)
		var p := Vector3(-r.randf_range(1.2, 4.6), 0, size.y * 0.5 + absf(r.randfn(0.1, 0.55)))
		TownProps.boulder(tm, p + Vector3(0, float(low.call(p.x, p.z)) + s * 0.25, 0), Vector3(s * 1.2, s * 0.75, s), r.randi())


static func _print(tm: TownMesh, low: Callable, at: Vector3, sx: float, turn: float, nr: int, r: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, turn)
	var edge := func(a: float, out: float) -> Vector3:
		# heel at -z, ball at +z, hollow on the inner side
		var z := sin(a)
		var w := 0.52 + 0.17 * smoothstep(-0.4, 0.7, z) - 0.02
		var x := cos(a) * w
		if cos(a) * sx < 0.0:
			x *= 1.0 - 0.34 * exp(-pow((z + 0.1) / 0.4, 2.0))
		var p := b * Vector3(x * (1.0 + out * 0.9), 0, z * (1.32 + out * 0.6)) + at
		return p
	var ground := func(p: Vector3, up: float) -> Vector3: return Vector3(p.x, float(low.call(p.x, p.z)) + up, p.z)
	J.sheet(tm, 40, 5, "earth", Vector3.UP, Vector2(6.0, 0.6), func(u: float, v: float) -> Vector3:
		var up := 0.11 * sin(v * PI) * (0.75 + 0.25 * sin(u * 50.0 + nr)) - 0.03
		return ground.call(edge.call(u * TAU, lerpf(-0.12, 0.38, v)), up))
	var toes := []
	for k in 5:
		var x := -sx * (0.5 - k * 0.235)
		toes.append([b * Vector3(x, 0, 1.72 - 0.045 * k * k) + at, 0.2 if k == 0 else 0.135 - 0.006 * k])
	for t: Array in toes:
		J.sheet(tm, 16, 4, "earth", Vector3.UP, Vector2(1.0, 0.3), func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var d: float = t[1] * lerpf(0.85, 1.55, v)
			return ground.call((t[0] as Vector3) + Vector3(cos(a) * d, 0, sin(a) * d), 0.07 * sin(v * PI) - 0.02))
	if nr < 3:
		var mid: Vector3 = ground.call(at, 0.045)
		J.sheet(tm, 40, 3, "water", Vector3.UP, Vector2(1.0, 1.0), func(u: float, v: float) -> Vector3:
			var p: Vector3 = edge.call(u * TAU, 0.0)
			return Vector3(p.x, mid.y, p.z).lerp(mid, v))
		for t: Array in toes:
			var c: Vector3 = ground.call(t[0], 0.03)
			tm.cyl(c, t[1], 0.01, "water", 12)
	for k in [2, 4, 7, 20, 30][nr]:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * (0.9 if nr >= 3 else 1.0)
		var p: Vector3 = (edge.call(a, 0.12) as Vector3 if nr < 3 else at.lerp(edge.call(a, -0.1), d))
		tm.herb(["daisy", "bells", "meadow", "flowers"][r.randi() % 4], ground.call(p, 0.0), r.randf_range(0.6, 0.95), r.randf() * TAU, [Color(0.93, 0.92, 0.86), Color(0.52, 0.62, 0.92), Color(0.98, 0.8, 0.32)][r.randi() % 3])


static func _head(tm: TownMesh, h: Callable) -> void:
	var low := frame(tm, h, HEAD, HEAD_YAW)
	var r := J.dice(2323)
	var s := 2.2
	tm.push(Transform3D(Basis.from_euler(Vector3(deg_to_rad(-13), 0, 0)) * Basis(Vector3.BACK, deg_to_rad(-44)), Vector3(0.1, s * 0.66, 0)))
	Giants.smiler(tm, s)
	tm.pop()
	# the furrow she ploughed when she came down, and what the ground threw up
	for k in 22:
		var a := lerpf(-0.5, PI + 0.5, k / 21.0)
		var p := Vector3(cos(a) * 3.6 + 0.4, 0, -sin(a) * 2.2 - 0.3)
		var s2 := r.randf_range(0.35, 0.85)
		Stones.block(tm, Vector3(p.x, float(low.call(p.x, p.z)) + s2 * 0.12, p.z), Vector3(s2 * 1.2, s2 * 0.6, s2), "boulder", Vector3(r.randf_range(-20, 20), r.randf() * 360.0, r.randf_range(-20, 20)), 4, 0.12)
	# the drums of her neck, rolled a little way off
	for e: Array in [[-5.2, 0.9, 74.0], [-6.7, -0.7, 38.0]]:
		tm.push_at(Vector3(e[0], float(low.call(e[0], e[1])) + 0.5, e[1]), e[2], Vector3(0, 0, 90))
		J.turned(tm, Vector3(0, -0.55, 0), [Vector2(0, 0.06), Vector2(0.5, 0), Vector2(0.86, 0.04), Vector2(0.9, 0.12), Vector2(0.88, 0.6), Vector2(0.9, 1.0), Vector2(0.84, 1.08), Vector2(0.4, 1.02), Vector2(0, 1.06)], 26, Giants.SKIN)
		tm.add_shape(TownMesh.cyl_shape(0.88, 1.1), Transform3D(), "stone")
		tm.pop()
	# children come here: a stool to reach her brow, and a daisy chain left on her nose
	var st := Vector3(1.5, float(low.call(1.5, 3.3)), 3.3)
	J.turned(tm, st + Vector3(0, 0.34, 0), [Vector2(0, 0), Vector2(0.19, 0), Vector2(0.2, 0.03), Vector2(0.18, 0.055), Vector2(0, 0.05)], 16, "wood")
	for k in 3:
		var a := TAU * k / 3.0
		tm.tube([st + Vector3(cos(a) * 0.1, 0.35, sin(a) * 0.1), st + Vector3(cos(a) * 0.18, 0.0, sin(a) * 0.18)], [0.024, 0.018], "wood_dark", 7)
	for k in 16:
		var a := r.randf() * TAU
		var d := r.randf_range(3.3, 4.7)
		var p := Vector3(cos(a) * d, 0, sin(a) * d * 0.7)
		if p.z > 1.6 and absf(p.x) < 2.4:
			continue
		tm.herb(["daisy", "meadow", "bells", "flowers"][k % 4], Vector3(p.x, low.call(p.x, p.z), p.z), r.randf_range(0.8, 1.2), a, [Color(0.93, 0.92, 0.86), Color(0.98, 0.8, 0.32), Color(0.52, 0.62, 0.92)][k % 3])
	tm.herb("bush", Vector3(3.4, low.call(3.4, -1.6), -1.6), 1.1)
	tm.pop()


static func _seat(tm: TownMesh, h: Callable) -> void:
	var low := frame(tm, h, SEAT, 96.0)
	var r := J.dice(2424)
	# three steps up to it, higher than a man can take in one stride
	for c in 3:
		var w := 9.4 - c * 1.5
		var d := 8.6 - c * 1.5
		var y := -0.3 + c * 0.42
		for side in 4:
			var long := w if side % 2 == 0 else d
			var off := d * 0.5 if side % 2 == 0 else w * 0.5
			var x := -long * 0.5
			while x < long * 0.5 - 0.25:
				var l := minf(r.randf_range(0.9, 1.8), long * 0.5 - x)
				var turn := side * PI * 0.5
				var p := Basis(Vector3.UP, turn) * Vector3(x + l * 0.5, 0, off - 0.45)
				Stones.block(tm, p + Vector3(0, y + 0.2, 0.3), Vector3(l - 0.02, 0.44, 0.92), "ancient_cut", Vector3(r.randfn(0, 0.8), rad_to_deg(turn) + r.randfn(0, 0.8), r.randfn(0, 0.8)), 4, 0.05)
				x += l
		tm.add_shape(TownMesh.box_shape(Vector3(w, 0.44, d)), Transform3D(Basis(), Vector3(0, y + 0.2, 0.3)), "stone")
	for i in 4:
		for j in 4:
			Stones.block(tm, Vector3((i - 1.5) * 1.4, 0.88, 0.3 + (j - 1.5) * 1.3), Vector3(1.38, 0.22, 1.28), "ancient_cut", Vector3(r.randfn(0, 0.6), 0, r.randfn(0, 0.6)), 3, 0.04)
	var y0 := 0.98
	# the seat, on two carved cheeks with the dark between them
	for sx: float in [-1.0, 1.0]:
		tm.push(Transform3D(Basis(Vector3.UP, 0), Vector3(sx * 2.1, y0, -0.5)))
		Stones.courses(tm, Vector3.ZERO, Vector3(0.8, 2.0, 3.6), "ancient_cut", r, 0.68, 0.0, 4)
		tm.pop()
		tm.add_shape(TownMesh.box_shape(Vector3(0.8, 3.4, 3.8)), Transform3D(Basis(), Vector3(sx * 2.1, y0 + 1.7, -0.5)), "stone")
		# arms: a post, a rail worn hollow by an elbow, a beast's head at the end of it
		Stones.courses(tm, Vector3(sx * 2.15, y0 + 2.3, -1.5), Vector3(0.66, 0.9, 1.4), "ancient_cut", r, 0.5, 0.0, 4)
		tm.lathe(Vector3(sx * 2.15, y0 + 2.3, 0.95), [Vector2(0.3, 0), Vector2(0.24, 0.12), Vector2(0.19, 0.45), Vector2(0.25, 0.8), Vector2(0.3, 0.92)], 14, "ancient_smooth")
		J.sheet(tm, 16, 14, Giants.SKIN, Vector3.UP, Vector2(2.4, 3.6), func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var dip := 0.1 * exp(-pow((v - 0.55) / 0.22, 2.0))
			var end := smoothstep(0.0, 0.05, minf(v, 1.0 - v))
			return Vector3(sx * 2.15 + signf(cos(a)) * pow(absf(cos(a)), 0.6) * 0.42 * end, y0 + 3.36 + signf(sin(a)) * pow(absf(sin(a)), 0.7) * 0.2 * end - dip * maxf(sin(a), 0.0), lerpf(-2.3, 1.35, v)))
		_ram(tm, Transform3D(Basis(), Vector3(sx * 2.15, y0 + 3.4, 1.42)))
	Stones.block(tm, Vector3(0, y0 + 2.12, -0.35), Vector3(5.0, 0.36, 3.9), "ancient_cut", Vector3.ZERO, 6, 0.02)
	tm.box(Vector3(0, y0 + 1.0, -1.6), Vector3(3.6, 2.0, 0.5), "ancient_cut", Vector3.ZERO, false)
	tm.add_shape(TownMesh.box_shape(Vector3(5.0, 0.5, 3.9)), Transform3D(Basis(), Vector3(0, y0 + 2.1, -0.35)), "stone")
	# the back: two shafts, a pointed arch between them with its ribs, and his sign, an open door over a sun
	var zb := -2.35
	for sx: float in [-1.0, 1.0]:
		var top := 8.4 if sx > 0.0 else 6.1
		var y := y0
		while y < top:
			var c := minf(r.randf_range(0.7, 1.0), top - y)
			Stones.block(tm, Vector3(sx * 2.2, y + c * 0.5, zb), Vector3(0.82, c - 0.015, 0.86), "ancient_cut", Vector3(r.randfn(0, 0.5), r.randfn(0, 1.0), r.randfn(0, 0.5)), 4, 0.04)
			y += c
		if sx > 0.0:
			J.turned(tm, Vector3(sx * 2.2, top, zb), [Vector2(0.56, 0), Vector2(0.6, 0.1), Vector2(0.5, 0.2), Vector2(0.3, 0.3), Vector2(0.22, 0.5), Vector2(0.38, 0.72), Vector2(0.44, 0.98), Vector2(0.34, 1.24), Vector2(0.12, 1.5), Vector2(0, 1.72)], 18, "ancient_smooth")
		tm.add_shape(TownMesh.box_shape(Vector3(0.82, top - y0, 0.86)), Transform3D(Basis(), Vector3(sx * 2.2, (top + y0) * 0.5, zb)), "stone")
	var arch := func(x: float) -> float: return 5.2 + 3.3 * sqrt(maxf(0.0, 1.0 - pow(absf(x) / 1.95, 1.6)))
	J.sheet(tm, 40, 26, Giants.SKIN, Vector3.BACK, Vector2(3.8, 6.0), func(u: float, v: float) -> Vector3:
		var x := lerpf(-1.82, 1.82, u)
		var brk := 7.0 + 0.5 * sin(x * 4.0) + (x + 1.8) * 0.75      # its left shoulder is gone
		var y := lerpf(y0 + 2.2, minf(arch.call(x), brk), v)
		var z := 0.0
		var rel := Vector2(x, y - 5.7)
		z += 0.09 * Giants._hump(rel.length() - 0.82, 0.05)
		z += 0.05 * smoothstep(0.3, 0.9, sin(rel.angle() * 16.0)) * smoothstep(0.9, 1.0, rel.length()) * smoothstep(1.5, 1.25, rel.length())
		z -= 0.14 * smoothstep(0.31, 0.27, absf(x)) * smoothstep(5.2, 5.25, y) * smoothstep(6.15 - 0.6 * x * x, 6.1 - 0.6 * x * x, y)
		z += 0.13 * smoothstep(0.3, 0.05, float(arch.call(x)) - y)
		z -= 0.07 * Giants._hump(x, 1.2) * Giants._hump(y - 4.0, 0.9)      # where he leaned
		return Vector3(x, y, zb + 0.22 + z))
	J.sheet(tm, 20, 12, Giants.SKIN, Vector3.FORWARD, Vector2(3.8, 6.0), func(u: float, v: float) -> Vector3:
		var x := lerpf(-1.82, 1.82, u)
		var brk := 7.0 + 0.5 * sin(x * 4.0) + (x + 1.8) * 0.75
		return Vector3(x, lerpf(y0, minf(arch.call(x), brk), v), zb - 0.25))
	J.sheet(tm, 40, 2, "ancient_slab", Vector3.UP, Vector2(3.8, 0.5), func(u: float, v: float) -> Vector3:
		var x := lerpf(-1.82, 1.82, u)
		var brk := 7.0 + 0.5 * sin(x * 4.0) + (x + 1.8) * 0.75
		return Vector3(x, minf(arch.call(x), brk) + 0.05 * sin(v * PI), lerpf(zb + 0.36, zb - 0.25, v)))
	tm.add_shape(TownMesh.box_shape(Vector3(3.7, 6.0, 0.5)), Transform3D(Basis(), Vector3(0, 4.4, zb)), "stone")
	# KEEP THIS CHAIR WARM: every house has given a square to the quilt
	var dyes := ["cloth_rust", "cloth_oat", "cloth_moss", "cloth_slate", "cloth_wine", "cloth_gold", "cloth_teal", "cloth_brown", "cloth_cream", "cloth_blue"]
	var yt := y0 + 2.36
	var spread := func(u: float, v: float) -> Vector3:
		var x := lerpf(-1.62, 1.7, u) + 0.12 * sin(v * 7.0)
		var s := v * 5.6
		var y := yt + 0.05
		var z := -1.75 + s
		var front := 3.35
		if s > front:
			var q := s - front
			var bend := minf(q / 0.5, 1.0)
			z = -1.75 + front + 0.32 * sin(bend * PI * 0.5) + 0.07 * sin(u * 21.0) * smoothstep(0.2, 1.2, q)
			y -= 0.32 * (1.0 - cos(bend * PI * 0.5)) + maxf(q - 0.5, 0.0) * (0.93 + 0.1 * sin(u * 5.0))
		else:
			y += 0.05 * sin(u * 9.0 + v * 4.0) * sin(v * 13.0) + 0.04 * sin(u * 17.0)
		return Vector3(x, y, z)
	for i in 7:
		for j in 11:
			var key: String = dyes[(i * 3 + j * 7 + (i * j) % 4) % dyes.size()]
			J.cloth(tm, 4, 4, key, [0, 1, 4, 0, 2][(i * 5 + j * 3) % 5], Vector2(0.55, 0.55), func(u: float, v: float) -> Vector3: return spread.call((i + u) / 7.0, (j + v) / 11.0) + Vector3(0, 0.025 * sin(u * PI) * sin(v * PI), 0.02 * sin(u * PI) * sin(v * PI)), "lrtb")
	J.cushion(tm, Vector3(0.15, y0 + 2.95, -1.55), Vector3(2.7, 1.15, 0.95), "cloth_wine", 5, 0.45, 28, 14)
	# felt slippers, a cartload of wool each, warming on the step
	for sx: float in [-1.0, 1.0]:
		tm.push(Transform3D(Basis(Vector3.UP, sx * 0.13 + 0.05), Vector3(sx * 0.62 + 0.1, 0.97, 2.35)))
		_slipper(tm, 1.75, sx)
		tm.pop()
	# the pan of embers under the seat, a stack of wood for it, and the ladder of whoever shakes out the quilt
	TownProps.fire_bowl(tm, Vector3(0, y0, -0.2), 2425)
	for k in 14:
		var row := k / 5
		tm.tube([Vector3(-3.75 + (k % 5) * 0.21 + row * 0.1, 0.65 + row * 0.18, 1.0), Vector3(-3.75 + (k % 5) * 0.21 + row * 0.1, 0.65 + row * 0.18, 1.85)], [0.095, 0.09], "log", 8)
	for sx: float in [-0.24, 0.24]:
		J.beam(tm, Vector3(3.55, float(low.call(3.55, 0.3)) + 0.42, 0.3 + sx), Vector3(2.6, y0 + 3.75, 0.1 + sx * 0.8), 0.09, 0.07, "pole_grey", 31 + int(sx * 10))
	for k in 8:
		var t := (k + 0.7) / 8.4
		var c := Vector3(3.55, float(low.call(3.55, 0.3)) + 0.42, 0.3).lerp(Vector3(2.6, y0 + 3.75, 0.1), t)
		tm.tube([c + Vector3(0, 0, -0.27), c + Vector3(0, 0, 0.27)], [0.025, 0.025], "pole_grey", 7)
	Kit.rubble(tm, low, Vector2(-4.6, -3.4), 1.3, 8, 0.85, 2426)
	Kit.rubble(tm, low, Vector2(-3.4, -4.7), 1.0, 6, 0.6, 2427)
	tm.pop()


static func _slipper(tm: TownMesh, long: float, sx: float) -> void:
	J.sheet(tm, 24, 22, "sackcloth", Vector3.UP, Vector2(1.6, 2.0), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var z := lerpf(-0.42, 0.62, v)
		var end := sqrt(maxf(0.0, 1.0 - pow(absf(v * 2.0 - 1.0), 5.0)))
		var w := (0.2 + 0.05 * sin(v * 5.0 - 0.6)) * end
		var high := lerpf(0.26, 0.2, smoothstep(0.3, 1.0, v)) * end + 0.12 * smoothstep(0.88, 1.0, v)
		var y := sin(a) * high
		if sin(a) > 0.0 and v < 0.5:      # the hole for the foot
			y = high * lerpf(1.0, 0.25, smoothstep(0.75, 0.5, absf(cos(a)))) * minf(sin(a) * 3.0, 1.0)
		return Vector3(cos(a) * w + sx * 0.03 * v, maxf(y, -0.015), z) * long)
	var rim := []
	var thick := []
	for k in 21:
		var a := TAU * k / 20.0
		rim.append(Vector3(cos(a) * 0.17, 0.245 - 0.02 * sin(a), -0.17 + sin(a) * 0.23) * long)
		thick.append(0.05 * long)
	tm.tube(rim, thick, "fur_pale", 9)
	tm.blob(Vector3(sx * 0.02, 0.23, 0.32) * long, Vector3.ONE * 0.07 * long, "cloth_rust", 10, 7)


## A ram's head at the end of an arm, facing +Z.
static func _ram(tm: TownMesh, at: Transform3D) -> void:
	tm.push(at)
	J.sheet(tm, 22, 16, Giants.SKIN, Vector3.BACK, Vector2(1.6, 1.0), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var t := v
		var rad := lerpf(0.4, 0.17, smoothstep(0.1, 0.85, t)) * sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, (t - 0.8) / 0.2), 2.0)))
		var brow := 0.05 * exp(-pow((t - 0.42) / 0.09, 2.0)) * maxf(sin(a), 0.0)
		return Vector3(cos(a) * rad * 0.9, sin(a) * (rad + brow) - 0.12 * t, t * 0.85))
	for sx: float in [-1.0, 1.0]:
		var pts := []
		var thick := []
		for k in 22:
			var t := k / 21.0
			var a := lerpf(1.5, 7.6, t)
			var d := lerpf(0.36, 0.1, t)
			pts.append(Vector3(sx * (0.34 + 0.18 * t), 0.02 + sin(a) * d, 0.12 + cos(a) * d))
			thick.append(lerpf(0.13, 0.03, t) * (1.0 + 0.12 * sin(k * 2.1)))
		tm.tube(pts, thick, "ancient_smooth", 9)
		tm.blob(Vector3(sx * 0.24, 0.1, 0.42), Vector3(0.05, 0.06, 0.05), "ancient_dark", 8, 5)
	tm.pop()


static func finish(root: Node3D, h: Callable) -> void:
	TownFx.light(root, Kit.on(h, KING.x + 3.6, KING.y + 4.4, 2.0), Color(0.5, 0.64, 0.95), 1.3, 11.0)
	TownFx.light(root, Kit.on(h, SEAT.x + 0.3, SEAT.y, 1.9), Color(1.0, 0.6, 0.32), 0.7, 5.0)

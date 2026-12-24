extends RefCounted
## The first thing you see when you come up over the edge: a pine the cliff wind has killed, bent and
## bleached, on the knoll above the gate. Everybody who gets up alive ties the rope that held them round
## it, and there is always a fire and a pot of something under it for the next one.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const TREE := Vector2(-72.7, 19.2)
const FIRE := Vector2(-68.3, 19.0)
const DYES := ["cloth_rust", "cloth_oat", "cloth_slate", "cloth_wine", "cloth_moss", "cloth_cream", "cloth_crimson"]


static func draw(tm: TownMesh, h: Callable) -> void:
	_tree(tm, Kit.on(h, TREE.x, TREE.y, -0.12))
	_seat(tm, h)
	_fire(tm, Kit.on(h, FIRE.x, FIRE.y))
	Kit.steps(tm, h, Vector2(-70.0, 27.6), Vector2(-69.9, 21.9), 1.9, 41)
	Kit.rubble(tm, h, Vector2(-71.7, 26.4), 0.7, 6, 0.75, 42)
	Kit.rubble(tm, h, Vector2(-68.3, 25.2), 0.6, 5, 0.6, 43)
	Kit.rubble(tm, h, Vector2(-74.6, 20.6), 0.9, 6, 0.9, 44)


static func _tree(tm: TownMesh, foot: Vector3) -> void:
	tm.push_at(foot)
	var trunk := Kit.limb(tm, [Vector3(0, 0, 0), Vector3(-0.35, 0.9, 0.05), Vector3(-0.1, 2.0, -0.1), Vector3(0.55, 3.0, 0.05), Vector3(0.75, 4.0, 0.25), Vector3(1.7, 5.0, 0.1), Vector3(3.3, 5.7, -0.15), Vector3(5.0, 5.9, -0.1)],
		0.56, 0.05, "pole_grey", 11, 18, 0.17, 0.9, 0.75)
	# what it lost: a snapped top, a dead spur, and the boughs the wind left on one side
	var boughs := [
		[[Vector3(0.62, 3.6, 0.15), Vector3(0.3, 4.6, 0.3), Vector3(0.75, 5.7, 0.15), Vector3(0.6, 6.7, 0.35), Vector3(1.15, 7.5, 0.3)], 0.27, 0.05, 12],
		[[Vector3(-0.1, 2.35, 0), Vector3(-0.9, 2.9, 0.25), Vector3(-1.5, 3.7, 0.2), Vector3(-2.3, 3.95, 0.45)], 0.17, 0.03, 13],
		[[Vector3(0.6, 3.1, 0.1), Vector3(1.5, 3.4, 0.75), Vector3(2.7, 3.35, 1.0), Vector3(3.9, 3.75, 1.45), Vector3(4.7, 3.7, 1.4)], 0.2, 0.03, 14],
		[[Vector3(1.6, 4.95, 0.1), Vector3(2.4, 5.0, -0.9), Vector3(3.5, 5.4, -1.5), Vector3(4.4, 5.3, -2.3)], 0.16, 0.025, 15],
		[[Vector3(0.7, 5.6, 0.2), Vector3(1.7, 6.3, -0.2), Vector3(2.7, 6.7, 0.1), Vector3(3.5, 7.1, -0.1)], 0.12, 0.02, 16],
		[[Vector3(0.45, 4.9, 0.3), Vector3(-0.3, 5.5, 0.6), Vector3(-0.5, 6.2, 0.6)], 0.1, 0.03, 17],
		[[Vector3(3.2, 5.65, -0.1), Vector3(3.9, 6.3, 0.4), Vector3(4.9, 6.6, 0.4)], 0.08, 0.015, 18],
		[[Vector3(2.7, 3.35, 1.0), Vector3(3.3, 3.2, 1.8), Vector3(4.2, 3.4, 2.3)], 0.08, 0.015, 19],
	]
	var tips := []
	for b: Array in boughs:
		var path := Kit.limb(tm, b[0], b[1], b[2], "pole_grey", b[3], 9 if b[1] > 0.12 else 6, 0.16, 1.2)
		tips.append(path)
		var r := J.dice(b[3])      # twigs, clawing the way the wind goes
		for k in 5:
			var i := path.size() - 2 - r.randi() % (path.size() / 2)
			var p := path[i]
			var d := Vector3(r.randf_range(0.35, 0.9), r.randf_range(-0.15, 0.5), r.randf_range(-0.4, 0.4))
			tm.tube([p, p + d * 0.5 + Vector3(0, 0.08, 0), p + d], [0.028, 0.018, 0.006], "pole_grey", 4)
	# roots that hold the knoll together
	for q: Array in [[Vector3(1.9, 0.0, 0.5), 21], [Vector3(-1.5, -0.1, 0.8), 22], [Vector3(-0.8, -0.05, -1.5), 23], [Vector3(0.7, 0.0, 1.7), 24], [Vector3(1.1, -0.05, -1.3), 25]]:
		var out: Vector3 = q[0]
		Kit.limb(tm, [out * 0.16 + Vector3(0, 0.42, 0), out * 0.42 + Vector3(0, 0.2, 0.05), out * 0.75 + Vector3(0.1, 0.1, 0), out * 1.2 + Vector3(0, -0.12, 0)], 0.2, 0.05, "pole_grey", q[1], 8, 0.14, 0.4)
	tm.add_shape(TownMesh.cyl_shape(0.6, 3.0), Transform3D(Basis(), Vector3(-0.15, 1.4, 0)), "timber")
	_ropes(tm, trunk)
	_hung(tm, tips, trunk)
	tm.pop()


## Rope upon rope round the trunk, no two of one age, their ends left hanging.
static func _ropes(tm: TownMesh, trunk: PackedVector3Array) -> void:
	var r := J.dice(77)
	var at := func(y: float) -> Vector3:
		for k in trunk.size() - 1:
			if trunk[k + 1].y >= y:
				return trunk[k].lerp(trunk[k + 1], inverse_lerp(trunk[k].y, trunk[k + 1].y, y))
		return trunk[-1]
	var y := 0.72
	while y < 2.15:
		var turns := r.randi_range(2, 5)
		var thick := r.randf_range(0.016, 0.028)
		var mat: String = ["rope", "rope", "sackcloth", "cloth_oat", "cloth_slate", "cloth_rust", "rope"][r.randi() % 7]
		var tilt := Vector3(r.randf_range(-0.09, 0.09), 0, r.randf_range(-0.09, 0.09))
		var swell := r.randf_range(0.0, 0.05)
		var pts := []
		for k in turns * 14 + 1:
			var a := TAU * k / 14.0
			var yy := y + thick * 1.75 * k / 14.0
			var c: Vector3 = at.call(yy)
			var rad := 0.60 + swell + 0.035 * sin(a * 3.0 + yy * 4.0) - 0.05 * absf(yy - 1.4)
			pts.append(Vector3(c.x, yy, c.z) + Vector3(cos(a), 0, sin(a)) * rad + Vector3(0, (cos(a) * tilt.x + sin(a) * tilt.z), 0))
		var rad := []
		rad.resize(pts.size())
		rad.fill(thick)
		tm.tube(pts, rad, mat, 4)
		# the knot and the two ends
		var e: Vector3 = pts[r.randi() % 14]
		var out := (e - at.call(e.y) as Vector3) * Vector3(1, 0, 1)
		out = out.normalized()
		tm.blob(e + out * 0.02, Vector3.ONE * thick * 2.6, mat, 6, 4)
		for s: float in [-0.05, 0.06]:
			var long := r.randf_range(0.25, 0.75)
			tm.tube([e, e + out * 0.06 + Vector3(s, -long * 0.4, s), e + out * 0.03 + Vector3(s * 1.6, -long, -s)], [thick, thick, thick * 1.3], mat, 4)
		y += turns * thick * 1.75 + r.randf_range(0.0, 0.05)


## Things people left: strips of the shirt they climbed in, boots, an ice axe, a bell to ring.
static func _hung(tm: TownMesh, tips: Array, trunk: PackedVector3Array) -> void:
	var r := J.dice(91)
	var spots := []
	for p: PackedVector3Array in tips + [trunk.slice(trunk.size() * 3 / 5)]:
		for k in range(p.size() / 3, p.size()):
			spots.append(p[k] - Vector3(0, 0.05, 0))
	for k in 46:
		var p: Vector3 = spots[(k * 7) % spots.size()] + Vector3(r.randf_range(-0.1, 0.1), 0, r.randf_range(-0.05, 0.05))
		var long := r.randf_range(0.45, 1.25)
		var wide := r.randf_range(0.07, 0.13)
		var ph := r.randf() * TAU
		var way := r.randf_range(0.2, 0.5)
		tm.tube([p + Vector3(-0.05, 0.07, 0.04), p + Vector3(0.05, 0.0, 0.05), p + Vector3(0.04, 0.0, -0.05), p + Vector3(-0.05, 0.07, -0.04)], [0.02, 0.022, 0.022, 0.02], TownMats_dye(k), 4)
		J.cloth(tm, 1, 6, DYES[k % DYES.size()], [0, 0, 1, 5][k % 4], Vector2(wide, long), func(u: float, v: float) -> Vector3:
			return p + Vector3(way * v * v * long + (u - 0.5) * wide * cos(v * 3.0 + ph), -long * v * (1.0 - 0.18 * way), (u - 0.5) * wide * sin(v * 3.0 + ph) + 0.05 * sin(v * 6.0 + ph) * v), "b")
	# the bell, over the way in, with a rope worn shiny by hands
	var hang: Vector3 = tips[2][9]
	var b := hang - Vector3(0, 0.62, 0)
	tm.tube([hang + Vector3(0, 0.12, 0), hang + Vector3(0.09, 0, 0.09), b + Vector3(0, 0.12, 0), hang + Vector3(-0.09, 0, -0.09), hang + Vector3(0, 0.12, 0)], [0.02, 0.02, 0.02, 0.02, 0.02], "rope", 5)
	J.turned(tm, b - Vector3(0, 0.36, 0), [Vector2(0.2, 0.03), Vector2(0.24, 0.0), Vector2(0.255, 0.02), Vector2(0.225, 0.08), Vector2(0.18, 0.18), Vector2(0.155, 0.3), Vector2(0.12, 0.38), Vector2(0.05, 0.42), Vector2(0.045, 0.47), Vector2(0, 0.49)], 18, "verdigris")
	J.turned(tm, b - Vector3(0, 0.36, 0), [Vector2(0, 0.33), Vector2(0.13, 0.29), Vector2(0.17, 0.12), Vector2(0.2, 0.03)], 14, "coal")
	Kit.rope(tm, b - Vector3(0, 0.1, 0), b + Vector3(0.04, -1.45, 0.05), 0.0, 0.011, "rope", 4)
	tm.blob(b - Vector3(0, 0.36, 0), Vector3(0.05, 0.06, 0.05), "iron", 7, 5)
	for k in 3:
		tm.blob(b + Vector3(0.04, -1.45 + k * 0.05, 0.05), Vector3(0.03, 0.035, 0.03), "rope", 6, 4)
	# boots by their laces, and the axe that did not have to go back down
	for q: Array in [[tips[2][13], 25.0], [tips[1][9], -60.0], [tips[3][8], 130.0]]:
		var p: Vector3 = q[0]
		tm.tube([p + Vector3(-0.04, -0.62, 0), p + Vector3(0, 0.05, 0), p + Vector3(0.05, -0.55, 0.02)], [0.006, 0.008, 0.006], "leather_dark", 4)
		tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(q[1])) * Basis(Vector3.RIGHT, 0.5), p + Vector3(0, -0.95, 0)))
		TownWares.boots(tm, Vector3.ZERO, 0.0)
		tm.pop()
	TownWares.pickaxe(tm, Vector3(0.72, 0.25, 0.55), 20.0, Vector3(0, 0, 76))


static func TownMats_dye(k: int) -> String:
	return ["rope", "cloth_oat", "cloth_rust", "rope"][k % 4]


## A half ring of drystone to sit on with your back to the drop, turf along its top, gone slack at one end.
static func _seat(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(303)
	var c := Vector2(-69.0, 19.3)
	for k in 13:
		var a := lerpf(-3.05, 0.5, k / 12.0)
		var p := c + Vector2(cos(a) * 3.6, sin(a) * 2.9)
		if p.distance_to(TREE) < 1.0:
			continue
		var foot := Kit.on(h, p.x, p.y, -0.16)
		var out := Vector2(cos(a) / 3.6, sin(a) / 2.9).normalized()
		tm.push(Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), foot))
		var tall := 0.52 if k < 11 else 0.34
		Stones.courses(tm, Vector3.ZERO, Vector3(0.93, tall, 0.52), "ancient_cut", r, 0.23, 0.0, 3, 0.09)
		if k < 11:      # the back, lower and ragged
			Stones.courses(tm, Vector3(0, 0, 0.34), Vector3(0.95, 0.86 + 0.12 * sin(k * 2.1), 0.3), "ancient_cut", r, 0.24, 0.35, 3, 0.1)
		Stones.block(tm, Vector3(0, tall + 0.05, -0.04), Vector3(0.9, 0.12, 0.6), "ancient_cut", Vector3(r.randfn(0, 1.5), r.randfn(0, 3), r.randfn(0, 1.5)), 5, 0.08)
		tm.add_shape(TownMesh.box_shape(Vector3(0.95, 1.0, 0.85)), Transform3D(Basis(), Vector3(0, 0.3, 0.12)), "stone")
		if k % 3 == 1 and k < 10:
			J.cushion(tm, Vector3(0, tall + 0.14, -0.06), Vector3(0.52, 0.12, 0.44), ["fur", "sackcloth", "fur_pale"][k % 3], k, 0.4, 12, 6)
		tm.pop()
	TownWares.backpack(tm, Kit.on(h, -71.6, 17.6), 40.0, r)
	TownWares.bedroll(tm, Kit.on(h, -66.6, 17.9), -30.0, "cloth_rust")


static func _fire(tm: TownMesh, at: Vector3) -> void:
	var r := J.dice(505)
	tm.push_at(at)
	for k in 9:
		var a := TAU * k / 9.0 + r.randf_range(-0.12, 0.12)
		Stones.block(tm, Vector3(cos(a) * 0.62, 0.06, sin(a) * 0.62), Vector3(0.36, 0.26, 0.26), "stone_dark_cut", Vector3(r.randfn(0, 6), 90 - rad_to_deg(a), r.randfn(0, 6)), 4, 0.12)
	tm.blob(Vector3(0, 0.0, 0), Vector3(0.55, 0.07, 0.55), "coal", 12, 4)
	for k in 6:
		var a := k * 1.15
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([d * 0.5 + Vector3(0, 0.04, 0), d * 0.05 + Vector3(0, 0.3, 0)], [0.06, 0.045], "bark" if k % 2 else "coal", 7)
	for k in 7:
		tm.blob(Vector3(r.randf_range(-0.25, 0.25), 0.07, r.randf_range(-0.25, 0.25)), Vector3.ONE * 0.05, "fire", 5, 4)
	tm.flame(Vector3(0, 0.06, 0), 0.62, 0.72)
	# three ash poles, lashed, and the pot everybody eats from
	var top := Vector3(0.03, 1.72, 0)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var d := Vector3(cos(a), 0, sin(a))
		Kit.limb(tm, [d * 0.98 + Vector3(0, -0.05, 0), d * 0.5 + Vector3(0.02, 0.86, 0), top - d * 0.16 + Vector3(0, 0.24, 0)], 0.034, 0.024, "bark", 60 + k, 6, 0.08, 0.4)
	for k in 4:
		var pts := []
		for q in 9:
			pts.append(top + Vector3(cos(TAU * q / 8.0) * 0.085, -0.04 + k * 0.024 + 0.02 * sin(TAU * q / 8.0 + k), sin(TAU * q / 8.0) * 0.085))
		tm.tube(pts, [0.013, 0.013, 0.013, 0.013, 0.013, 0.013, 0.013, 0.013, 0.013], "rope", 4)
	for k in 8:
		tm.blob(top - Vector3(0, 0.12 + k * 0.07, 0), Vector3(0.012, 0.04, 0.028) if k % 2 else Vector3(0.028, 0.04, 0.012), "iron", 6, 4)
	tm.push(Transform3D(Basis().scaled(Vector3.ONE * 1.5), Vector3(0.03, 0.72, 0)))
	TownWares.cooking_pot(tm, Vector3.ZERO)
	tm.pop()
	tm.add_shape(TownMesh.cyl_shape(0.8, 1.2), Transform3D(Basis(), Vector3(0, 0.6, 0)), "stone")
	tm.pop()


static func finish(root: Node3D, h: Callable) -> void:
	TownFx.light(root, Kit.on(h, FIRE.x, FIRE.y, 1.0), Color(1, 0.62, 0.32), 1.7, 9.0)
	root.add_child(TownFx.smoke(Kit.on(h, FIRE.x, FIRE.y, 1.9)))
	# nailed to the trunk, at the height of somebody who has just got up from their knees
	var at := Kit.on(h, TREE.x + 0.26, TREE.y + 0.84, 1.05)
	Carving.board(root, Transform3D(Basis(Vector3.UP, 0.32) * Basis(Vector3.BACK, 0.07), at), Vector3(1.0, 0.4, 0.05), "You made it\ntie your rope here", false)

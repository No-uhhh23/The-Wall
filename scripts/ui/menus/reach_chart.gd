extends "res://scripts/ui/menus/town_chart.gd"
## The long ground to one side of the town, in the same hand as the town's chart: the brink as it runs, the Long Walk
## and the ways off it, the woods, and a small drawing of everything that stands there. Made from ReachShape and
## ReachPlaces alone, so it is whole before anything of it is built. Drawn by MapCharts.capture_sides().

const STEP := 4.0      ## metres between the heights read
var side := 1.0


## Pure work: heights, brink and trees of one side.
static func read_side(rect: Rect2, s: float) -> Dictionary:
	var w := int(rect.size.x / STEP) + 1
	var d := int(rect.size.y / STEP) + 1
	var h := PackedFloat32Array()
	h.resize(w * d)
	for j in d:
		for i in w:
			var x := rect.position.x + i * STEP
			h[j * w + i] = ReachShape.ground(s * clampf(absf(x), ReachShape.FROM, ReachShape.TO - 1.0), clampf(rect.position.y + j * STEP, ReachShape.WALL_Z + 2.0, ReachShape.edge(x)))
	var brink := PackedFloat32Array()
	for i in 1024:
		brink.append(ReachShape.edge(rect.position.x + rect.size.x * (i + 0.5) / 1024.0))
	var list: Array = []
	var a := ReachShape.FROM
	while a < ReachShape.TIP:
		Reach._scatter(s, a, list, [])
		a += Reach.WOODS
	var trees: Array = []
	for e: Array in list:
		if TREES.has(e[0]) or e[0] in ["elm", "pine", "poplar", "blossom", "mossy"]:
			var x: Transform3D = e[1]
			trees.append([Vector2(x.origin.x, x.origin.z), 2.9 * x.basis.get_scale().x, e[2], e[0]])
	return {"w": w, "d": d, "heights": h, "brink": brink, "trees": trees}


func _init(p := {}, s := 1.0) -> void:
	plan = p
	side = s


func draw() -> void:
	var walk := PackedVector2Array()
	var wood := PackedVector2Array()
	var a := ReachShape.FROM - 4.0
	while a < 2126.0:
		walk.append(Vector2(side * a, ReachShape.road(side * a)))
		if a < ReachShape.FORK_END:
			wood.append(Vector2(side * a, ReachShape.wood_path(side * a)))
		a += 8.0
	var ways: Array = []
	for w: Array in ReachPlaces.WAYS:
		if ReachPlaces.at(w[0]).x * side > 0.0:
			ways.append(ReachPlaces.way(w))
	for over: bool in [false, true]:
		for e: Array in [[wood, 2.6]] + ways.map(func(w: PackedVector2Array) -> Array: return [w, 2.0]) + [[walk, 4.2]]:
			pen.band(e[0], e[1], DIRT if over else INK, 0.0 if over else 0.9, over)
	_worn(walk, 4.2, false)
	for w: PackedVector2Array in ways:
		_worn(w, 2.0, false)
	var up: Array = []
	for t: Array in plan.trees:
		up.append([t[0].y, _tree.bind(t)])
	for n: String in ReachPlaces.SPOTS:
		var c := ReachPlaces.at(n)
		if c.x * side > 0.0:
			up.append([c.y, _place.bind(n, c)])
	up.sort_custom(func(a1: Array, b1: Array) -> bool: return a1[0] < b1[0])
	for u: Array in up:
		(u[1] as Callable).call()


func _place(n: String, c: Vector2) -> void:
	if n.begins_with("rows") or n == "kindled":
		var r := 14.0 if n == "kindled" else 27.0
		for i in 26 if n == "kindled" else 70:
			var p := c + Vector2.from_angle(i * 2.39996) * r * sqrt((i + 0.5) / (26.0 if n == "kindled" else 70.0))
			if ReachShape.off_road(p.x, p.y) > 4.0:
				_headstone(p, i)
		if n == "kindled":
			pen.disc(c, 2.4, Color(0.86, 0.42, 0.16))
	elif n.begins_with("barrow"):
		_disc(c, 14.0, Color(0.62, 0.64, 0.40))
		_disc(c, 8.0, Color(0.70, 0.71, 0.46), 0.5, 0.4)
		pen.disc(c + (Vector2(c.x, ReachShape.road(c.x)) - c).normalized() * 12.0, 2.2, INK)
	elif n.begins_with("wreck") or n == "shipyard":
		var long := 17.0 if n == "shipyard" else 12.0
		var turn := 0.0 if n == "shipyard" else 0.6
		var pts := PackedVector2Array()
		for i in 24:
			var t := TAU * i / 24.0
			pts.append(c + Vector2(cos(t) * long, sin(t) * long * 0.26 * (1.0 + 0.2 * cos(t))).rotated(turn))
		if n == "shipyard":
			_disc(c, 26.0, Color(0.80, 0.68, 0.48), 0.6, 0.45)
		pen.fill(pts, Color(0.55, 0.38, 0.25))
		pts.append(pts[0])
		pen.line(pts, INK, 1.1)
		for i in 7:
			var x := (i - 3) * long * 0.25
			var y := long * 0.24 * sqrt(1.0 - pow(x / long, 2.0))
			pen.stroke(c + Vector2(x, -y).rotated(turn), c + Vector2(x, y).rotated(turn), Color(PAPER, 0.8), 1.05)
	elif n.begins_with("mill"):
		_house({"kind": "bakery", "at": c, "half": Vector2(4, 4), "yaw": 0.0, "round": true, "walls": 9.0, "name": "Windmill"})
	elif n == "kites":
		for i in 5:
			var p := c + Vector2.from_angle(i * 2.39996) * (6.0 + i * 3.6)
			pen.fill([p + Vector2(0, -4), p + Vector2(2.6, -0.6), p + Vector2(0, 4), p + Vector2(-2.6, -0.6)], [Color(0.72, 0.25, 0.20), Color(0.82, 0.60, 0.24), Color(0.26, 0.42, 0.55)][i % 3])
			pen.stroke(p + Vector2(0, 4), p + Vector2(2.5, 9), INK, 0.60)
	elif n == "cairns":
		for i in 9:
			var p := c + Vector2.from_angle(i * 2.39996) * 11.0 * sqrt(i + 0.3)
			for q in 4:
				_disc(p - Vector2(0, q * 0.9), 1.3 - q * 0.28, Color(0.80, 0.77, 0.70), 0.5)
	elif n == "vigil":
		_disc(c, 11.0, Color(0.80, 0.77, 0.70))
		_disc(c, 4.0, Color(0.66, 0.62, 0.56), 0.8)
	elif n == "willows":
		_disc(c, 7.0, WATER, 0.7)
	elif n in ["last_bell", "beacon"]:
		_disc(c, 6.0, COBBLE)
		_disc(c, 3.0, Color(0.86, 0.42, 0.16) if n == "beacon" else Color(0.85, 0.62, 0.22), 0.7)
	elif n in ["lychgate", "harbour_gate"]:
		for s: float in [-1.0, 1.0]:
			_disc(c + Vector2(0, s * 5.0), 2.0, COBBLE, 0.8)
		pen.stroke(c - Vector2(0, 5), c + Vector2(0, 5), INK, 2.10)
	elif n == "ropewalk":
		_house({"kind": "stable", "at": c, "half": Vector2(17, 3), "yaw": 0.1, "round": false, "front": false, "name": n})
	elif n in ["sail_loft", "lodge"]:
		_house({"kind": "scribe" if n == "sail_loft" else "warden", "at": c, "half": Vector2(8, 3.4) if n == "sail_loft" else Vector2(4, 3), "yaw": -0.28, "round": false, "front": false, "name": n})
	elif n.begins_with("wagon"):
		_box(c, Vector2(2.6, 1.6), 0.0, Color(0.72, 0.25, 0.20), 0.9)


func _headstone(p: Vector2, i: int) -> void:
	var w := 0.55 + 0.1 * (i % 3)
	var q := PackedVector2Array([p + Vector2(-w, 0), p + Vector2(-w, -1.5), p + Vector2(-w * 0.5, -2.0), p + Vector2(w * 0.5, -2.0), p + Vector2(w, -1.5), p + Vector2(w, 0)])
	if i % 4 == 3:      # a cross
		q = PackedVector2Array([p + Vector2(-0.2, 0), p + Vector2(-0.2, -1.3), p + Vector2(-0.8, -1.3), p + Vector2(-0.8, -1.7), p + Vector2(-0.2, -1.7), p + Vector2(-0.2, -2.3),
			p + Vector2(0.2, -2.3), p + Vector2(0.2, -1.7), p + Vector2(0.8, -1.7), p + Vector2(0.8, -1.3), p + Vector2(0.2, -1.3), p + Vector2(0.2, 0)])
	pen.fill(q, Color(0.90, 0.86, 0.75))
	pen.outline(q, INK, 0.7)
	pen.stroke(p + Vector2(-w, 0.06), p + Vector2(w * 1.9, 0.1), Color(INK, 0.6), 0.41)

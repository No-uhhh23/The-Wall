extends RefCounted
## The town, drawn as a chart in the same hand as the land beyond's: hills, wood, water, roads by their width,
## trees, and every roof where it stands, tinted by what the house is for. Made from the town's own plan
## (TownBuilder), so it follows the town, and is the same at any hour. reach_chart.gd adds the land on both sides. Every house stands up from its own footprint
## with its own roof, walls and floors. Drawn once into a mesh (ink_pen.gd) that stays sharp however close you look;
## InkChart shows it on the Map tab, MapCharts.capture_outpost() takes the corner map's picture of it.

const GROUND := preload("res://scenes/ui/menus/town_chart_ground.gdshader")
const Pen := preload("res://scripts/ui/menus/ink_pen.gd")
const HeartRoots := preload("res://scripts/outpost/town/heart_roots.gd")
const INK := Color(0.25, 0.17, 0.12)
const PAPER := Color(0.93, 0.87, 0.72)
const COBBLE := Color(0.88, 0.80, 0.64)
const DIRT := Color(0.79, 0.67, 0.48)
const WATER := Color(0.55, 0.67, 0.66)
const DEEP := Color(0.42, 0.56, 0.58)
const HOME := Color(0.70, 0.60, 0.48)
## What a house is for (TownBuilder's "kind", or its "trade") -> its roof on the chart.
const ROOFS := {
	"inn": Color(0.74, 0.27, 0.18), "tavern": Color(0.74, 0.27, 0.18), "bunkhouse": Color(0.74, 0.42, 0.30), "bath": Color(0.30, 0.56, 0.60),
	"smithy": Color(0.33, 0.35, 0.42), "armory": Color(0.33, 0.35, 0.42), "fletcher": Color(0.33, 0.35, 0.42),
	"exchange": Color(0.85, 0.62, 0.22), "stash": Color(0.85, 0.62, 0.22), "vault": Color(0.85, 0.62, 0.22), "bakery": Color(0.86, 0.66, 0.38),
	"scribe": Color(0.30, 0.42, 0.62), "cartographer": Color(0.30, 0.42, 0.62), "warden": Color(0.30, 0.42, 0.62),
	"runesmith": Color(0.50, 0.33, 0.56), "apothecary": Color(0.40, 0.55, 0.28), "cathedral": Color(0.93, 0.89, 0.80),
	"stable": Color(0.62, 0.50, 0.34),
}
const WALLS := {"stone": Color(0.78, 0.72, 0.62), "plaster": Color(0.93, 0.87, 0.74), "boards": Color(0.66, 0.53, 0.38), "brick": Color(0.72, 0.50, 0.40), "minster": Color(0.90, 0.85, 0.74), "shingle": Color(0.62, 0.48, 0.34)}
## Species -> [row, column] of its stamps (tools/map/draw_stamps.py), and its height for every metre of its crown.
const STAMP_OF := {"oak": [0, 0], "spreading": [0, 1], "elm": [0, 2], "aspen": [8, 0], "poplar": [8, 2], "spruce": [1, 0], "fir": [1, 2], "pine": [1, 3], "willow": [4, 0], "cherry": [0, 1], "blossom": [0, 3], "maple": [0, 0], "mossy": [0, 2]}
const TREES := {"oak": 1.0, "spreading": 1.25, "aspen": 0.8, "spruce": 0.8, "fir": 0.8, "willow": 1.2, "cherry": 1.0, "maple": 1.1,
	"elm": 1.1, "pine": 0.8, "poplar": 0.8, "blossom": 1.0, "mossy": 0.9}

const DRAWN := "res://art/map/town.json"

var plan := {}
var _book := {}
var pen := Pen.new()
const UNITS := 1.5      # how wide a stroke of the pen is for every metre it was once drawn with
const UP := 0.62         # how far up the sheet a metre of height goes


## Everything the drawing needs, read from the outpost that stands.
static func read(outpost: Node) -> Dictionary:
	var t: TownBuilder = outpost.town
	var out := {"roads": t.roads, "stream": t.stream_pts, "bridges": t.bridges, "trails": outpost._paths, "stalls": t._stalls,
		"plots": Homestead.PLOTS, "heights": t.ground.hgt, "houses": [], "yards": [], "trees": []}
	# the plan's own dice, thrown as when the town was laid out
	var dice := t._rng.state
	t._rng.seed = t.town_seed
	for s: Dictionary in t._building_specs():
		if s.name in TownBuilder.GONE:
			continue
		var round: bool = s.get("round", false)
		out.houses.append({"at": Vector2(s.pos.x, s.pos.z), "half": Vector2(s.w, s.w if round else s.d) * 0.5, "yaw": deg_to_rad(s.yaw), "round": round,
			"kind": s.get("trade", s.kind), "name": s.name, "title": String(s.get("title", "")), "front": s.get("gable_front", false), "path": t._door_path(s),
			"walls": s.get("h1", 3.8) + (s.get("floors", 1) - 1) * s.get("hu", 3.0), "floors": s.get("floors", 1), "form": s.get("roof_form", "gable"), "pitch": clampf(s.get("pitch", 1.0), 0.6, 1.35),
			"wall": WALLS.get(String(s.get("upper", s.wall)).get_slice("_", 0), PAPER), "thatch": String(s.get("roof", "")) in ["thatch", "sod"], "slate": String(s.get("roof", "")) == "slate",
			"chimney": s.get("chimney", true) and not round, "timber": s.get("timber", String(s.get("upper", s.wall)).begins_with("plaster")), "turret": s.get("turret", 0), "door": s.get("door_x", 0.0)})
		var yard: Array = t._yard_of(s)
		if not yard.is_empty():
			out.yards.append(yard)
	t._rng.state = dice
	for f: Node in outpost.find_children("Plants", "", true, false):
		if not "_sp" in f:
			continue
		for i: int in f._sp.size():
			var x: Transform3D = f._xf[i]
			if TREES.has(f._sp[i]) and absf(x.origin.x) < ReachShape.FROM:      # (the land beside the town brings its own)
				out.trees.append(tree(f._sp[i], x, f._col[i]))
	return out


## One tree: where, how wide, what colour, which kind. The same for the town's and the land's.
static func tree(kind: String, x: Transform3D, c: Color) -> Array:
	return [Vector2(x.origin.x, x.origin.z), 2.6 * float(TREES[kind]) * x.basis.get_scale().x, c, kind]


## Draws everything into `pen`. Pure work: a worker may do it.
func draw() -> void:
	_water()
	_ways()
	_places()
	for y: Array in plan.yards:
		_box(y[0], y[1], y[2], Color(0.80, 0.72, 0.52), 0.0)
		_fence(_corners(y[0], y[1], y[2]))
	# whatever stands up, from north to south, so that what is nearer stands before what is behind it
	var up: Array = []
	for i: int in plan.stalls.size():
		var s: Dictionary = plan.stalls[i]
		up.append([s.at.y + 1.9, _stall.bind(s.at, deg_to_rad(s.yaw), [Color(0.72, 0.25, 0.20), Color(0.26, 0.42, 0.55), Color(0.82, 0.60, 0.24), Color(0.38, 0.50, 0.30)][i % 4])])
	for t: Array in plan.trees:
		up.append([t[0].y, _tree.bind(t)])
	for h: Dictionary in plan.houses:
		up.append([h.at.y + (h.half.x if h.round else 0.0), _house.bind(h)])
	up.append([HeartRoots.AT.y, _heart_tree])
	up.append_array(_standing())
	up.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for u: Array in up:
		(u[1] as Callable).call()


## More that stands up, for the sheets drawn from this one.
func _standing() -> Array:
	return []


func _fence(q: PackedVector2Array) -> void:
	for i in 4:
		var a := q[i]
		var z := q[(i + 1) % 4]
		pen.stroke(a, z, Color(INK, 0.75), 0.6)
		var n := int(a.distance_to(z) / 1.4)
		for k in n + 1:
			var p := a.lerp(z, float(k) / maxi(n, 1))
			pen.stroke(p, p - Vector2(0, 0.6), INK, 0.5)


func _line(pts: PackedVector2Array, w: float, c: Color) -> void:
	pen.band(pts, w, c)


func _water() -> void:
	var pts: PackedVector2Array = plan.stream
	pen.band(pts, 4.8, INK, 1.1)
	pen.band(pts, 4.8, WATER)
	pen.band(pts, 1.5, WATER.lerp(DEEP, 0.45))
	for side: float in [-1.0, 1.0]:      # the run of the water
		var bit := PackedVector2Array()
		for i in pts.size():
			var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal()
			bit.append(pts[i] + d * side * (1.3 + 0.35 * sin(i * 1.7)))
			if i % 4 == 3:
				pen.line(bit, Color(INK, 0.45), 0.5, 0.8)
				bit = PackedVector2Array()


## Roads that leave the town: reach_chart.gd draws each in one stroke from end to end of the land.
const RUN_ON := ["ring_road", "cliff_walk"]
## Everything one walks on: [points, width, colour, its ink's width (0: none), (its width at every point)]. The land beside the town adds its own.
func _lanes() -> Array:
	var out: Array = []
	for h: Dictionary in plan.houses:      # the worn way to every door
		if (h.path as PackedVector2Array).size() > 1:
			out.append([h.path, 1.5, Color(DIRT, 0.9), 0.0])
	for t: PackedVector2Array in plan.trails:
		out.append([t, 3.4, DIRT, 0.9])
	for kind: String in ["dirt", "cobble"]:
		for r: String in plan.roads:
			if plan.roads[r].kind == kind and not r in RUN_ON:
				out.append([plan.roads[r].pts, float(plan.roads[r].w), DIRT if kind == "dirt" else COBBLE, 1.0])
	return out


func _ways() -> void:
	var lanes := _lanes()
	for l: Array in lanes:      # all the ink first, so that no road draws a line across another
		if l[3] > 0.0:
			pen.band(l[0], l[1], INK, l[3], true, l[4] if l.size() > 4 else PackedFloat32Array())
	_plaza(1.012, INK)
	for l: Array in lanes:
		pen.band(l[0], l[1], l[2], 0.0, true, l[4] if l.size() > 4 else PackedFloat32Array())
	for l: Array in lanes:
		if l[3] > 0.0:
			_worn(l[0], l[1], l[2] == COBBLE)
	_plaza(1.0, COBBLE.lightened(0.12))
	_flags()
	for b: Dictionary in plan.bridges:
		var along: Vector2 = ((b.b as Vector2) - (b.a as Vector2)).normalized()
		var a: Vector2 = b.a.lerp(b.b, 0.12)
		var z: Vector2 = b.a.lerp(b.b, 0.88)
		var side := along.orthogonal() * (float(b.width) * 0.5 + 0.4)
		pen.fill([a + side, z + side, z - side, a - side], Color(0.80, 0.75, 0.66) if b.stone else Color(0.62, 0.45, 0.29))
		for s: float in [-1.0, 1.0]:
			pen.stroke(a + side * s, z + side * s, INK, 0.7 * UNITS)
		var n := maxi(6, int(a.distance_to(z) / 0.9))
		for i in range(1, n):      # planks or courses, no two alike, and the posts of the rail
			var p := a.lerp(z, (i + 0.18 * sin(i * 2.7)) / n)
			pen.stroke(p + side, p - side, Color(INK, 0.55), 0.5 + 0.25 * sin(i * 1.9))
			if i % 3 == 0:
				for s: float in [-1.0, 1.0]:
					pen.disc(p + side * s, 0.34, INK)


## Flagstones in rings round the plaza's middle, no two alike.
func _flags() -> void:
	var edge := func(a: float) -> Vector2:
		return Vector2(cos(a) * 25.0, sin(a) * 19.0) * (1.0 + 0.12 * sin(a * 3.0 + 1.0) + 0.06 * sin(a * 7.0)) + Vector2(cos(a), sin(a)) * 3.0
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for r in range(1, 15):
		var f := r / 15.0
		var pts := PackedVector2Array()
		for i in 73:
			var a := TAU * i / 72.0
			pts.append(Vector2(0, -96) + edge.call(a) * (f + 0.004 * sin(a * 11.0 + r)))
		for part in 24:      # the pen leans on it here and there
			pen.line(pts.slice(part * 3, part * 3 + 4), Color(INK, 0.66), dice.randf_range(0.40, 0.78))
		var n := int(f * 62.0)
		for k in n:
			var a := TAU * (k + dice.randf() * 0.5) / n
			if dice.randf() < 0.30:      # here and there a darker stone, or a paler one
				var a2 := a + TAU * 0.75 / n
				var g := minf(f + 1.0 / 15.0, 0.995)
				pen.fill(PackedVector2Array([edge.call(a) * f, edge.call(a2) * f, edge.call(a2) * g, edge.call(a) * g].map(func(q: Vector2) -> Vector2: return q + Vector2(0, -96))),
						[Color(0.62, 0.52, 0.40, 0.35), Color(0.56, 0.54, 0.44, 0.32), Color(0.98, 0.94, 0.82, 0.5)][dice.randi() % 3])
			pen.stroke(Vector2(0, -96) + edge.call(a) * f, Vector2(0, -96) + edge.call(a) * minf(f + 1.0 / 15.0, 0.995), Color(INK, 0.62), dice.randf_range(0.36, 0.66))


## What a road is made of: setts in rows, or the ruts of carts. Fine strokes, there from close by.
func _worn(pts: PackedVector2Array, w: float, cobbled: bool) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = int(pts[0].x * 7.0 + pts[0].y)
	for i in pts.size() - 1:
		var long := pts[i].distance_to(pts[i + 1])
		var d := (pts[i + 1] - pts[i]) / maxf(long, 0.01)
		var x := d.orthogonal()
		var s := dice.randf() * 1.5
		while s < long:
			var p := pts[i] + d * s
			if cobbled:
				var o := dice.randf_range(-0.42, 0.42) * w
				var r := dice.randf_range(0.22, 0.38)
				pen.line(PackedVector2Array([p + x * o - d * r, p + x * (o + r), p + x * o + d * r, p + x * (o - r), p + x * o - d * r]), Color(INK, 0.5), 0.36)
				s += 0.55
			else:
				var o := (0.24 if dice.randf() < 0.5 else -0.24) * w + dice.randf_range(-0.1, 0.1)
				pen.line(PackedVector2Array([p + x * o, p + d * dice.randf_range(1.2, 2.6) + x * (o + dice.randf_range(-0.12, 0.12))]), Color(INK, 0.5), 0.38, 0.7)
				s += dice.randf_range(1.2, 3.0)


## TownBuilder._stamp_all()'s flagstones.
func _plaza(grow: float, c: Color, only_line := false) -> void:
	var pts := PackedVector2Array()
	for i in 73:
		var a := TAU * i / 72.0
		pts.append(Vector2(0, -96) + Vector2(cos(a) * 25.0, sin(a) * 19.0) * (1.0 + 0.12 * sin(a * 3.0 + 1.0) + 0.06 * sin(a * 7.0)) * grow + Vector2(cos(a), sin(a)) * 3.0 * grow)
	if only_line:
		pen.line(pts, c, 0.45 * UNITS)
	else:
		pts.remove_at(72)
		pen.fill(pts, c)


func _disc(at: Vector2, r: float, fill: Color, line := 0.6, ink := 0.8) -> void:
	pen.disc(at, r, fill)
	pen.ring(at, r, Color(INK, ink), line * UNITS)


func _old_ring(ring: Vector2) -> void:
	_disc(ring, 17.0, Color(0.74, 0.68, 0.56))
	_disc(ring, 14.6, Color(0.69, 0.62, 0.50), 0.4, 0.5)
	_disc(ring, 12.2, Color(0.90, 0.80, 0.58))
	for s: float in [-1.0, 1.0]:
		var d := Vector2(s, -1.0).normalized()
		pen.stroke(ring - d * 6.5, ring + d * 7.0, Color(0.55, 0.13, 0.12), 1.3 * UNITS)
		pen.stroke(ring - d * 3.6 - d.orthogonal() * 2.0, ring - d * 3.6 + d.orthogonal() * 2.0, Color(0.55, 0.13, 0.12), 1.1 * UNITS)
	for i in 44:      # its seats, and the rake's marks in the sand
		var d := Vector2.from_angle(TAU * i / 44.0)
		pen.stroke(ring + d * 12.4, ring + d * 14.6, Color(INK, 0.6), 0.4)
		pen.stroke(ring + d.rotated(0.07) * 14.8, ring + d.rotated(0.07) * 17.0, Color(INK, 0.6), 0.4)
	for r: float in [4.0, 7.0, 9.6]:
		for i in 9:
			var bit := PackedVector2Array()
			for k in 6:
				bit.append(ring + Vector2.from_angle(TAU * i / 9.0 + r + k * 0.07) * r)
			pen.line(bit, Color(INK, 0.5), 0.4, 0.8)


func _places() -> void:
	# the duel ring: seats round the sand, and crossed blades
	var ring := Vector2(-58, -112)
	if not _drawn("DuelRing", ring, []):
		_old_ring(ring)
	# the training yard
	_disc(Vector2(-120, -16), 11.0, Color(0.82, 0.70, 0.50), 0.5, 0.5)
	for p: Vector2 in [Vector2(-125, -19), Vector2(-120, -21), Vector2(-115, -19)]:
		_disc(p, 1.6, PAPER, 0.5)
		pen.disc(p, 0.6, Color(0.6, 0.15, 0.13))
	for c: Vector2 in [Vector2(-205, -100), Vector2(205, -100)]:      # the wanderers' camps
		_disc(c, 11.0, Color(0.80, 0.68, 0.48), 0.5, 0.45)
		for i in 5:
			var a := TAU * (i + 0.3) / 5.0
			var p := c + Vector2(cos(a), sin(a)) * 7.4
			pen.fill([p + Vector2(-2.4, 1.8), p + Vector2(0, -2.6), p + Vector2(2.4, 1.8)], PAPER)
			pen.line([p + Vector2(-2.4, 1.8), p + Vector2(0, -2.6), p + Vector2(2.4, 1.8), p + Vector2(-2.4, 1.8)], INK, 0.5 * UNITS)
		pen.disc(c, 1.5, Color(0.86, 0.42, 0.16))
	# the Moonwell and the shrine's fountain
	_disc(Vector2(68, -178), 7.0, Color(0.80, 0.78, 0.72))
	_disc(Vector2(68, -178), 4.2, Color(0.48, 0.74, 0.80))
	var rims := [[Vector2(68, -178), 4.2, 7.0]]
	if not _drawn("Shrine", Vector2(10, -92), []):
		_disc(Vector2(10, -92), 6.4, Color(0.95, 0.92, 0.84), 0.7)
		_disc(Vector2(10, -92), 4.4, Color(0.40, 0.68, 0.72), 0.5)
		_disc(Vector2(10, -92), 1.5, Color(0.96, 0.82, 0.42), 0.5)
		rims.append([Vector2(10, -92), 4.4, 6.4])
	# the Lookout over the drop
	pen.fill([Vector2(-8, 32), Vector2(8, 32), Vector2(8, 38), Vector2(4, 41), Vector2(-4, 41), Vector2(-8, 38)], COBBLE)
	pen.line([Vector2(-8, 32), Vector2(-8, 38), Vector2(-4, 41), Vector2(4, 41), Vector2(8, 38), Vector2(8, 32)], INK, 0.9 * UNITS)
	# Lily's garden and fountain court
	_box(Vector2(-27.6, -61.8), Vector2(8.6, 7.2), 0.0, Color(0.55, 0.62, 0.36), 0.7)
	_disc(TownBuilder.COURT_AT, TownBuilder.COURT_R - 0.6, Color(0.84, 0.80, 0.70))
	_disc(TownBuilder.COURT_AT, 2.6, WATER, 0.5)
	rims.append([TownBuilder.COURT_AT, 2.6, 3.5])
	pen.ring(TownBuilder.COURT_AT, 3.5, Color(INK, 0.8), 0.5 * UNITS)
	for r: float in [4.9, 6.3]:      # its paving, laid in rings
		if r < TownBuilder.COURT_R - 1.0:
			pen.ring(TownBuilder.COURT_AT, r, Color(INK, 0.5), 0.41)
			for i in int(r * 4.0):
				var d := Vector2.from_angle(TAU * i / int(r * 4.0) + r)
				pen.stroke(TownBuilder.COURT_AT + d * (r - 1.4), TownBuilder.COURT_AT + d * r, Color(INK, 0.45), 0.41)
	for i in 28:
		var p := Vector2(-35.4 + (i % 7) * 2.6, -67.0 + (i / 7) * 3.7)
		pen.fill(PackedVector2Array([p + Vector2(-1.1, -0.5), p + Vector2(1.1, -0.5), p + Vector2(1.1, 0.5), p + Vector2(-1.1, 0.5)]), Color(0.52, 0.42, 0.30))
		for k in 5:
			var q := p + Vector2(-0.9 + k * 0.45, 0.25 * sin(k * 2.4 + i))
			pen.stroke(q, q - Vector2(0, 0.75), Color(0.22, 0.28, 0.14), 0.5)
			pen.disc(q - Vector2(0, 0.85), 0.24, [Color(0.74, 0.36, 0.40), Color(0.90, 0.78, 0.44), Color(0.60, 0.48, 0.66), PAPER][(i * 5 + i / 7) % 4])
			pen.ring(q - Vector2(0, 0.85), 0.24, Color(INK, 0.8), 0.4)
	for w: Array in rims:      # the stones of their kerbs, light on the water
		for i in 22:
			var d := Vector2.from_angle(TAU * i / 22.0)
			pen.stroke(w[0] + d * w[1], w[0] + d * w[2], Color(INK, 0.6), 0.41)
		for i in 7:
			var bit := PackedVector2Array()
			for k in 5:
				bit.append(w[0] + Vector2.from_angle(i * 2.4 + k * 0.16) * w[1] * (0.5 + 0.38 * (i % 2)))
			pen.line(bit, Color(INK, 0.5), 0.45, 0.8)
	# the manors' land: fenced squares
	for p: Dictionary in plan.plots:
		_box(p.at, Vector2.ONE * 14.6, 0.0, Color(0.80, 0.77, 0.52, 0.55), 0.0)
		for i in 6:      # mown in strips, one this way and one that, and waiting for a house
			if i % 2 == 0:
				_box(p.at + Vector2(-12.17 + i * 4.87, 0), Vector2(2.43, 14.6), 0.0, Color(0.62, 0.66, 0.40, 0.45), 0.0)
			for k in 26:
				var m: Vector2 = p.at + Vector2(-14.2 + i * 4.87 + fposmod(k * 1.9 + i, 4.2), -13.8 + k * 1.1)
				pen.stroke(m, m + Vector2(0.12 * sin(k + i), 0.9), Color(INK, 0.55), 0.41)
		var c: Array[Vector2] = [Vector2(-14.6, -14.6), Vector2(14.6, -14.6), Vector2(14.6, 14.6), Vector2(-14.6, 14.6)]
		for i in 4:      # a paling round it, open in the middle of the south side
			var a: Vector2 = p.at + c[i]
			var b: Vector2 = p.at + c[(i + 1) % 4]
			for k in 20:
				if i == 2 and (k == 9 or k == 10):
					continue
				var m := a.lerp(b, k / 20.0)
				var n := a.lerp(b, (k + 1) / 20.0)
				pen.stroke(m, m - Vector2(0, 1.7), INK, 0.8)
				for up: float in [0.6, 1.3]:
					pen.stroke(m - Vector2(0, up), n - Vector2(0, up), Color(INK, 0.85), 0.45)
		var post: Vector2 = p.at + Vector2(4.2, 13.2)      # and a board that says it is to be had
		pen.stroke(post, post - Vector2(0, 3.2), INK, 1.0)
		_box(post - Vector2(0, 3.2), Vector2(1.9, 1.0), 0.0, PAPER, 0.7)
		for up: float in [3.5, 2.9]:
			pen.stroke(post + Vector2(-1.2, -up), post + Vector2(1.2, -up), Color(INK, 0.8), 0.41)
	# the great fissure in the Wall: the way into the cave
	var mouth := PackedVector2Array([Vector2(-46, -297), Vector2(-38, -303), Vector2(-40, -307), Vector2(-24, -310), Vector2(-22, -316), Vector2(-9, -320), Vector2(-4, -330), Vector2(4, -330),
		Vector2(10, -319), Vector2(21, -317), Vector2(26, -309), Vector2(41, -308), Vector2(40, -302), Vector2(47, -297)])
	pen.fill(mouth, Color(0.10, 0.07, 0.07))
	pen.line(mouth, INK, 1.0 * UNITS)


func _leaf(c: Color) -> Color:
	return Color(0.58, 0.64, 0.38).lerp(Color(c.r, c.g, c.b).lightened(0.25), 0.40).lerp(Color(0.80, 0.74, 0.56), 0.22)


func _tree(t: Array) -> void:
	var at: Vector2 = t[0]
	var of: Array = STAMP_OF.get(t[3], [0, 0])
	pen.stamp(at, clampf(t[1], 1.6, 4.4) * 2.7, of[0], of[1], _leaf(t[2]), int(at.x * 3.0) % 2 == 0)


func _heart_tree() -> void:
	var at: Vector2 = HeartRoots.AT
	for i in 7:      # its shade on the paving
		var oval := PackedVector2Array()
		for k in 40:
			var d := Vector2.from_angle(TAU * k / 40.0)
			oval.append(at + Vector2(4.0, 1.5) + d * Vector2(23.0, 8.5) * (1.0 - i * 0.05) * (1.0 + 0.05 * sin(k * 2.3)))
		pen.fill(oval, Color(0.30, 0.22, 0.20, 0.07))
	if _drawn("HeartTree", at, []):
		return
	_disc(at, 6.5, COBBLE.lightened(0.05), 0.5, 0.5)
	pen.stamp(at + Vector2(0, 3.0), 30.0, 0, 0, Color(0.96, 0.66, 0.68))
	for i in 9:      # its lanterns
		var p := at + Vector2(0, -15.5) + Vector2.from_angle(i * 2.39996) * 8.6 * sqrt((i + 0.5) / 9.0)
		pen.disc(p, 0.5, Color(0.98, 0.84, 0.50))
		pen.ring(p, 0.5, INK, 0.5)


func _corners(at: Vector2, half: Vector2, yaw: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(at + (c * half).rotated(-yaw))
	return out


func _box(at: Vector2, half: Vector2, yaw: float, fill: Color, ink: float) -> void:
	var q := _corners(at, half, yaw)
	pen.fill(q, fill)
	if ink > 0.0:
		pen.outline(q, Color(INK, ink), 0.9)


const SUN := Vector3(-0.55, 0.62, -0.28)      # from where the light comes; the same as on the chart of the land beyond


## A place on a house: p in its own space (x along its front, y up, z to its front), on the sheet.
static func _on(at: Vector2, yaw: float, p: Vector3) -> Vector2:
	return at + Vector2(p.x, p.z).rotated(-yaw) - Vector2(0, p.y * UP)


## One flat side of something, in its own space: washed by how it stands to the sun, hatched where it is in the shade,
## and not drawn at all when it is turned away. Returns whether it was.
func _side(at: Vector2, yaw: float, pts: Array, c: Color, edge := 0.9) -> bool:
	var n: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
	var flat := Vector2(n.x, n.z).rotated(-yaw)
	var out := Vector3(flat.x, n.y, flat.y)
	if out.z * UP + out.y * 1.0 <= 0.02:
		return false
	var lit := out.dot(SUN.normalized())
	var q := PackedVector2Array()
	for p: Vector3 in pts:
		q.append(_on(at, yaw, p))
	pen.fill(q, c.lightened(0.16 * lit) if lit > 0.0 else c.darkened(0.10 - 0.22 * lit))
	if lit < 0.05 and q.size() == 4:
		var long := q[0].distance_to(q[1])
		for k in range(1, int(long / 0.5)):
			pen.stroke(q[3].lerp(q[2], k * 0.5 / long), q[3].lerp(q[2], k * 0.5 / long).lerp(q[0].lerp(q[1], k * 0.5 / long), 0.82), Color(INK, 0.55), 0.36)
	pen.outline(q, INK, edge)
	return true


func _stall(at: Vector2, yaw: float, c: Color) -> void:
	var w := 2.5
	var d := 1.9
	pen.fill(_corners(at + Vector2(0.7, 0.5), Vector2(w, d), yaw), Color(0.2, 0.15, 0.1, 0.35))
	for x: float in [-w, w]:
		for z: float in [-d, d]:
			pen.stroke(_on(at, yaw, Vector3(x, 0, z)), _on(at, yaw, Vector3(x, 2.4, z)), INK, 0.8)
	_side(at, yaw, [Vector3(-w, 0.0, d - 0.3), Vector3(w, 0.0, d - 0.3), Vector3(w, 1.0, d - 0.3), Vector3(-w, 1.0, d - 0.3)], Color(0.66, 0.53, 0.38), 0.6)
	for s: float in [-1.0, 1.0]:      # a striped awning
		for i in 5:
			var x := -w + i * w * 0.4
			var q := [Vector3(x, 2.3, s * d), Vector3(x + w * 0.4, 2.3, s * d), Vector3(x + w * 0.4, 3.3, 0), Vector3(x, 3.3, 0)]
			if s < 0.0:
				q = [q[1], q[0], q[3], q[2]]
			_side(at, yaw, q, c if i % 2 == 0 else PAPER, 0.4)


## What a house throws on the grass, away from the sun in the north-west: a thin wash, and strokes across it. Seen from
## the south and above, its foot is not as deep as its plan.
func _shadow(foot: PackedVector2Array, at: Vector2) -> void:
	var q := PackedVector2Array()
	for p in foot:
		var low := Vector2(p.x, at.y + (p.y - at.y) * 0.79)
		q.append(low)
		q.append(low + Vector2(2.3, 0.9))
	q = Geometry2D.convex_hull(q)
	q.remove_at(q.size() - 1)
	pen.fill(q, Color(0.2, 0.15, 0.1, 0.20))
	var box := Rect2(q[0], Vector2.ZERO)
	for p in q:
		box = box.expand(p)
	var c := box.position.x - box.size.y
	while c < box.end.x:
		for cut in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([Vector2(c, box.end.y), Vector2(c + box.size.y, box.position.y)]), q):
			pen.stroke(cut[0], cut[-1], Color(INK, 0.5), 0.5)
		c += 0.62


## How worn the ground is, for the sheet's shader: round every house and its yard, and beside the roads. One byte a metre.
func trodden(rect: Rect2) -> Image:
	const CELL := 2.0      # metres
	var w := int(rect.size.x / CELL)
	var d := int(rect.size.y / CELL)
	var worn := PackedByteArray()
	var woods := PackedByteArray()
	worn.resize(w * d)
	woods.resize(w * d)
	var spot := func(b: PackedByteArray, at: Vector2, r: float, most: float) -> void:
		at = (at - rect.position) / CELL
		r /= CELL
		for z in range(maxi(int(at.y - r), 0), mini(int(at.y + r) + 1, d)):
			for x in range(maxi(int(at.x - r), 0), mini(int(at.x + r) + 1, w)):
				var v := int(255.0 * minf(most * (1.0 - at.distance_to(Vector2(x, z)) / r), 1.0))
				if v > b[z * w + x]:
					b[z * w + x] = v
	for h: Dictionary in plan.houses:
		spot.call(worn, h.at, (h.half as Vector2).length() + 7.0, 1.3)
	for l: Array in _lanes():
		var pts: PackedVector2Array = l[0]
		for i in pts.size() - 1:
			var long := maxf(pts[i].distance_to(pts[i + 1]), 0.01)
			for k in maxi(1, int(long / 3.0)):
				spot.call(worn, pts[i].lerp(pts[i + 1], minf(k * 3.0 / long, 1.0)), float(l[1]) * 0.5 + 4.5, 1.1)
	for s: Dictionary in plan.stalls:
		spot.call(worn, s.at, 7.0, 1.2)
	for t: Array in plan.trees:      # where the trees stand close, the ground between them is dark
		spot.call(woods, t[0], clampf(t[1], 1.6, 4.4) * 3.4 + 4.0, 0.9)
	var both := PackedByteArray()
	both.resize(w * d * 2)
	for i in w * d:
		both[i * 2] = worn[i]
		both[i * 2 + 1] = woods[i]
	return Image.create_from_data(w, d, false, Image.FORMAT_RG8, both)


## The drawing of a house as it really stands (tools/map/draw_places.py), if it is still built as it was drawn.
func _drawn(nm: String, at: Vector2, like: Array) -> bool:
	if _book.is_empty() and FileAccess.file_exists(DRAWN):
		_book = JSON.parse_string(FileAccess.get_file_as_string(DRAWN))
	var e: Dictionary = _book.get(nm, {})
	if e.is_empty():
		return false
	for i in like.size():
		if absf(float(like[i]) - float(e["as"][i])) > 0.3:
			return false
	pen.picture(Rect2(at + Vector2(e.left, e.top), Vector2(e.wide, e.high)), Rect2(Vector2(e.on[0], e.on[1]) / Vector2(_book.sheet[0], _book.sheet[1]), Vector2(e.on[2], e.on[3]) / Vector2(_book.sheet[0], _book.sheet[1])))
	return true


func _house(h: Dictionary) -> void:
	var c: Color = ROOFS.get(h.kind, HOME)
	c = c.lerp(Color(0.74, 0.63, 0.46), 0.34)      # thin colour on old paper
	var at: Vector2 = h.at
	var half: Vector2 = h.half
	var yaw: float = h.yaw
	var tall: float = h.get("walls", 3.8)
	var wall: Color = h.get("wall", PAPER)
	var like := [half.x * 2.0, half.y * 2.0, rad_to_deg(yaw)]
	if h.round:
		if _book.has(h.name):
			pen.disc(at + Vector2(1.6, 0.9), half.x, Color(0.2, 0.15, 0.1, 0.34))
		if _drawn(h.name, at, like):
			return
		_tower(at, half.x, tall, c, wall, h.name == "Windmill")
		return
	_shadow(_corners(at, half, yaw), at)
	if _drawn(h.name, at, like):
		return
	if h.kind == "cathedral":      # a long nave, two arms, and a tower with its spire
		_block(at + Vector2(0, -half.y * 0.25).rotated(-yaw), Vector2(half.x * 1.1, half.x * 0.42), yaw, 8.0, 5.0, c, wall, h, false)
		_block(at, Vector2(half.x * 0.58, half.y), yaw, 11.0, 7.0, c, wall, h, true)
		_tower(at + Vector2(half.x * 0.62, half.y * 0.72).rotated(-yaw), 2.8, 17.0, Color(0.52, 0.56, 0.62), wall, false)
		return
	var turret := Vector2(half.x * signf(h.get("turret", 0)), half.y * 0.85).rotated(-yaw)
	var has: bool = int(h.get("turret", 0)) != 0
	if has and turret.y < 0.0:
		_tower(at + turret, 1.5, tall + 1.5, c, wall)
	_block(at, half, yaw, tall, 0.0, c, wall, h, h.front or half.y > half.x)
	if has and turret.y >= 0.0:
		_tower(at + turret, 1.5, tall + 1.5, c, wall)


## A tower: round wall, and a cone on it.
func _tower(at: Vector2, r: float, tall: float, c: Color, wall: Color, sails := false) -> void:
	pen.disc(at + Vector2(1.6, 0.6), r, Color(0.2, 0.15, 0.1, 0.34))
	var foot := PackedVector2Array()
	for i in 13:
		foot.append(at + Vector2.from_angle(PI * i / 12.0) * r)
	var up := Vector2(0, -tall * UP)
	var q := foot.duplicate()
	for i in 13:
		q.append(foot[12 - i] + up)
	pen.fill(q, wall.lightened(0.06))
	for i in 12:      # its dark side
		if i < 6:
			pen.fill(PackedVector2Array([foot[i], foot[i + 1], foot[i + 1] + up, foot[i] + up]), Color(0.3, 0.2, 0.12, 0.34 - 0.055 * i))
	for k in int(tall / 0.8):
		for i in 5:
			var a := (i * 2 + k % 2) % 11
			pen.stroke(foot[a] + up * (k + 0.6) * 0.8 / tall, foot[a + 1] + up * (k + 0.6) * 0.8 / tall, Color(INK, 0.5), 0.36)
	pen.outline(q, INK, 1.0)
	for k in maxi(int(tall / 3.4), 1):
		_pane(at + Vector2(-0.25 * r, r * 0.95) + Vector2(0, -(k * 3.2 + 2.0) * UP), Vector2(0.45, 0.62))
	var top := at + up
	var tip := top + Vector2(0, -(r * 2.1 + 1.0) * UP)
	var eave := r + 0.55
	for i in 16:
		var a := PI * i / 15.0 - 0.0
		var b := PI * (i + 1) / 15.0
		if i == 15:
			break
		var lit := Vector2.from_angle((a + b) * 0.5).dot(Vector2(-0.9, 0.15))
		pen.fill(PackedVector2Array([top + Vector2(cos(a), sin(a) * 0.9) * eave, top + Vector2(cos(b), sin(b) * 0.9) * eave, tip]), c.lightened(0.2 * lit) if lit > 0.0 else c.darkened(-0.32 * lit))
	pen.fill(PackedVector2Array([top + Vector2(-eave, 0), top + Vector2(eave, 0), tip]), Color(c, 0.01))
	for k in range(1, 7):
		var f := k / 7.0
		var ring := PackedVector2Array()
		for i in 9:
			ring.append((top + Vector2(cos(PI * i / 8.0), sin(PI * i / 8.0) * 0.9) * eave).lerp(tip, f))
		pen.line(ring, Color(INK, 0.55), 0.38)
	var rim := PackedVector2Array([tip])
	for i in 16:
		rim.append(top + Vector2(cos(PI * i / 15.0), sin(PI * i / 15.0) * 0.9) * eave)
	pen.outline(rim, INK, 1.0)
	if sails:
		var hub := top + Vector2(0, r * 0.7)
		for i in 4:
			var d := Vector2.from_angle(0.5 + i * PI / 2)
			var x := d.orthogonal() * 1.9
			pen.fill(PackedVector2Array([hub + d * 1.2, hub + d * 9.0, hub + d * 9.0 + x, hub + d * 1.2 + x]), PAPER)
			pen.outline(PackedVector2Array([hub + d * 1.2, hub + d * 9.0, hub + d * 9.0 + x, hub + d * 1.2 + x]), INK, 0.7)
			pen.stroke(hub, hub + d * 9.0, INK, 1.2)
			for k in range(1, 8):
				pen.stroke(hub + d * (1.2 + k), hub + d * (1.2 + k) + x, Color(INK, 0.6), 0.38)
			pen.stroke(hub + d * 1.2 + x * 0.5, hub + d * 9.0 + x * 0.5, Color(INK, 0.6), 0.38)
		pen.disc(hub, 0.5, INK)


func _pane(at: Vector2, half: Vector2) -> void:
	var q := PackedVector2Array([at + Vector2(-half.x, -half.y), at + Vector2(half.x, -half.y), at + half, at + Vector2(-half.x, half.y)])
	pen.fill(q, Color(0.30, 0.24, 0.20))
	pen.stroke(at - Vector2(0, half.y), at + Vector2(0, half.y), Color(0.86, 0.72, 0.42), 0.4)
	pen.outline(q, INK, 0.5)


## Walls and roof of a house with corners. rise: of the ridge, 0 to take it from the house's own pitch.
func _block(at: Vector2, half: Vector2, yaw: float, tall: float, rise: float, c: Color, wall: Color, h: Dictionary, ridge_z: bool) -> void:
	var w := half.x
	var d := half.y
	var deep := w if ridge_z else d
	if rise <= 0.0:
		rise = float(h.get("pitch", 1.0)) * deep * 0.95
	var form: String = h.get("form", "gable")
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(h.name)
	# walls: [a, b] along the foot, seen from outside left to right
	for e: Array in [[Vector3(-w, 0, d), Vector3(w, 0, d), 0], [Vector3(w, 0, d), Vector3(w, 0, -d), 1], [Vector3(w, 0, -d), Vector3(-w, 0, -d), 2], [Vector3(-w, 0, -d), Vector3(-w, 0, d), 3]]:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var up := Vector3(0, tall, 0)
		if not _side(at, yaw, [a, b, b + up, a + up], wall):
			continue
		var gable: bool = form == "gable" and ((int(e[2]) % 2 == 0) == ridge_z)
		if gable:
			_side(at, yaw, [a + up, b + up, (a + b) * 0.5 + up * ((tall + rise) / tall)], wall)
		var long := a.distance_to(b)
		var floors: int = h.get("floors", 1)
		if h.get("timber", false):      # the frame
			for f in floors:
				var y := tall * (f + 1.0) / floors
				pen.stroke(_on(at, yaw, a + Vector3(0, y, 0)), _on(at, yaw, b + Vector3(0, y, 0)), Color(0.34, 0.22, 0.14), 0.8)
			for k in range(1, int(long / 2.0)):
				var p := a.lerp(b, k * 2.0 / long)
				pen.stroke(_on(at, yaw, p), _on(at, yaw, p + up), Color(0.34, 0.22, 0.14), 0.41)
		else:      # courses of stone or boards
			for k in int(tall / 0.7):
				var s := dice.randf() * 2.0
				while s < long - 0.6:
					var y := Vector3(0, 0.5 + k * 0.7, 0)
					pen.stroke(_on(at, yaw, a.lerp(b, s / long) + y), _on(at, yaw, a.lerp(b, minf(s + dice.randf_range(0.5, 1.4), long) / long) + y), Color(INK, 0.5), 0.36)
					s += dice.randf_range(1.2, 3.2)
		var n := maxi(int(long / 2.7), 1)
		for f in floors:
			for k in n:
				var t := (k + 0.5) / n
				var mid := a.lerp(b, t) + Vector3(0, tall / floors * (f + 0.5), 0)
				var door: bool = e[2] == 0 and f == 0 and k == n / 2
				var x := (b - a).normalized()
				var hw := 0.62 if door else 0.46
				var y0 := -tall / floors * 0.5 if door else -0.6
				var y1 := 0.45 if door else 0.62
				var q := PackedVector2Array([_on(at, yaw, mid - x * hw + Vector3(0, y0, 0)), _on(at, yaw, mid + x * hw + Vector3(0, y0, 0)), _on(at, yaw, mid + x * hw + Vector3(0, y1, 0)), _on(at, yaw, mid - x * hw + Vector3(0, y1, 0))])
				pen.fill(q, Color(0.42, 0.26, 0.15) if door else Color(0.33, 0.27, 0.22))
				pen.outline(q, INK, 0.5)
				if not door:
					pen.stroke(q[0].lerp(q[1], 0.5), q[2].lerp(q[3], 0.5), Color(0.88, 0.74, 0.44), 0.4)
	var o := 0.6      # the eaves
	var t0 := tall - o * rise / deep * 0.5
	var t1 := tall + rise
	match form:
		"flat", "steps":
			_side(at, yaw, [Vector3(-w, tall, d), Vector3(w, tall, d), Vector3(w, tall, -d), Vector3(-w, tall, -d)], c)
			var q := PackedVector2Array()
			for p: Vector3 in [Vector3(-w, tall, -d), Vector3(w, tall, -d), Vector3(w, tall, d), Vector3(-w, tall, d)]:
				q.append(_on(at, yaw, p))
			for i in 4:      # battlements
				var n := int(q[i].distance_to(q[(i + 1) % 4]) / 1.3)
				for k in n + 1:
					var p := q[i].lerp(q[(i + 1) % 4], float(k) / n)
					pen.fill(PackedVector2Array([p + Vector2(-0.34, 0.05), p + Vector2(0.34, 0.05), p + Vector2(0.34, -0.6), p + Vector2(-0.34, -0.6)]), wall)
					pen.outline(PackedVector2Array([p + Vector2(-0.34, 0.05), p + Vector2(0.34, 0.05), p + Vector2(0.34, -0.6), p + Vector2(-0.34, -0.6)]), INK, 0.5)
			if form == "steps":
				for k in range(1, 3):
					_block(at - Vector2(0, tall * UP + (k - 1) * 1.3 * UP), half * (1.0 - 0.28 * k), yaw, 1.3, 0.1, c, wall, {"name": h.name, "form": "top"}, ridge_z)
		"top":
			_side(at, yaw, [Vector3(-w, tall, d), Vector3(w, tall, d), Vector3(w, tall, -d), Vector3(-w, tall, -d)], c)
		"hip", "terrace":
			var k := 0.55 if form == "terrace" else 0.0
			var y := tall + deep * (0.4 if form == "terrace" else 0.8)
			var rx := maxf(w - d, 0.0) + k * d
			var rz := maxf(d - w, 0.0) + k * w
			var e := [Vector3(-w - o, tall - 0.2, d + o), Vector3(w + o, tall - 0.2, d + o), Vector3(w + o, tall - 0.2, -d - o), Vector3(-w - o, tall - 0.2, -d - o)]
			var r := [Vector3(-rx, y, rz), Vector3(rx, y, rz), Vector3(rx, y, -rz), Vector3(-rx, y, -rz)]
			if k > 0.0:
				_side(at, yaw, r, c.lightened(0.1))
			for i: int in _back_to_front(yaw, [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)]):
				_roof(at, yaw, [e[i], e[(i + 1) % 4], r[(i + 1) % 4], r[i]], c, h, dice)
			if k > 0.0:
				_side(at, yaw, r, c.lightened(0.1))
		_:
			var slopes := [[Vector3(-w - 0.4, t0, d + o), Vector3(w + 0.4, t0, d + o), Vector3(w + 0.4, t1, 0), Vector3(-w - 0.4, t1, 0)],
				[Vector3(w + 0.4, t0, -d - o), Vector3(-w - 0.4, t0, -d - o), Vector3(-w - 0.4, t1, 0), Vector3(w + 0.4, t1, 0)]]
			var ways := [Vector3(0, 0, 1), Vector3(0, 0, -1)]
			if ridge_z:
				slopes = [[Vector3(w + o, t0, d + 0.4), Vector3(w + o, t0, -d - 0.4), Vector3(0, t1, -d - 0.4), Vector3(0, t1, d + 0.4)],
					[Vector3(-w - o, t0, -d - 0.4), Vector3(-w - o, t0, d + 0.4), Vector3(0, t1, d + 0.4), Vector3(0, t1, -d - 0.4)]]
				ways = [Vector3(1, 0, 0), Vector3(-1, 0, 0)]
			for i: int in _back_to_front(yaw, ways):
				_roof(at, yaw, slopes[i], c, h, dice)
			var ends := [Vector3(0, t1, -d - 0.4), Vector3(0, t1, d + 0.4)] if ridge_z else [Vector3(-w - 0.4, t1, 0), Vector3(w + 0.4, t1, 0)]
			pen.stroke(_on(at, yaw, ends[0]), _on(at, yaw, ends[1]), INK, 1.3)
			if h.get("chimney", false):
				var p := _on(at, yaw, (ends[0] as Vector3).lerp(ends[1], 0.24))
				pen.fill(PackedVector2Array([p + Vector2(-0.5, 0.5), p + Vector2(0.5, 0.5), p + Vector2(0.5, -1.3), p + Vector2(-0.5, -1.3)]), Color(0.66, 0.56, 0.47))
				pen.fill(PackedVector2Array([p + Vector2(0.1, 0.5), p + Vector2(0.5, 0.5), p + Vector2(0.5, -1.3), p + Vector2(0.1, -1.3)]), Color(0.3, 0.2, 0.12, 0.35))
				pen.outline(PackedVector2Array([p + Vector2(-0.5, 0.5), p + Vector2(0.5, 0.5), p + Vector2(0.5, -1.3), p + Vector2(-0.5, -1.3)]), INK, 0.8)
				pen.stroke(p + Vector2(-0.68, -1.3), p + Vector2(0.68, -1.3), INK, 1.1)


static func _back_to_front(yaw: float, ways: Array) -> Array:
	var order := range(ways.size())
	order.sort_custom(func(a: int, b: int) -> bool: return Vector2(ways[a].x, ways[a].z).rotated(-yaw).y < Vector2(ways[b].x, ways[b].z).rotated(-yaw).y)
	return order


## One slope of a roof [eave, eave, ridge, ridge] with its rows of shingles, slates or straw.
func _roof(at: Vector2, yaw: float, q: Array, c: Color, h: Dictionary, dice: RandomNumberGenerator) -> void:
	if not _side(at, yaw, q, c, 1.1):
		return
	var p := [_on(at, yaw, q[0]), _on(at, yaw, q[1]), _on(at, yaw, q[2]), _on(at, yaw, q[3])]
	var long: float = (q[0] as Vector3).distance_to(q[1])
	var deep: float = ((q[0] as Vector3) + q[1]).distance_to((q[2] as Vector3) + q[3]) * 0.5
	if h.get("thatch", false):
		for i in int(long * deep * 0.9):
			var x := dice.randf()
			var y := dice.randf_range(0.0, 0.85)
			var a: Vector2 = (p[0] as Vector2).lerp(p[1], x).lerp((p[3] as Vector2).lerp(p[2], x), y)
			var x2 := x + dice.randf_range(-0.02, 0.02)
			pen.line(PackedVector2Array([a, (p[0] as Vector2).lerp(p[1], x2).lerp((p[3] as Vector2).lerp(p[2], x2), y + dice.randf_range(0.08, 0.2))]), Color(INK, 0.6), 0.38)
		return
	var rows := maxi(int(deep / 0.62), 2)
	for k in range(1, rows):
		var a: Vector2 = (p[0] as Vector2).lerp(p[3], float(k) / rows)
		var b: Vector2 = (p[1] as Vector2).lerp(p[2], float(k) / rows)
		pen.stroke(a, b, Color(INK, 0.62), 0.38)
		var a2: Vector2 = (p[0] as Vector2).lerp(p[3], float(k - 1) / rows)
		var b2: Vector2 = (p[1] as Vector2).lerp(p[2], float(k - 1) / rows)
		var n := int(long / 0.75)
		for i in n:
			if dice.randf() < 0.7:
				var t := (i + 0.5 * (k % 2) + dice.randf() * 0.2) / n
				if t < 1.0:
					pen.stroke(a.lerp(b, t), a2.lerp(b2, t), Color(INK, 0.5), 0.34)

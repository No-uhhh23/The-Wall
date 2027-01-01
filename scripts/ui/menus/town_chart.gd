extends Control
## The town, drawn as a chart in the same hand as the land beyond's: hills, wood, water, roads by their width,
## trees, and every roof where it stands, tinted by what the house is for. Made from the town's own plan
## (TownBuilder), so it follows the town, and is the same at any hour. Drawn once, by MapCharts.capture_outpost().

const GROUND := preload("res://scenes/ui/menus/town_chart_ground.gdshader")
const HeartRoots := preload("res://scripts/outpost/town/heart_roots.gd")
const INK := Color(0.25, 0.17, 0.12)
const PAPER := Color(0.93, 0.87, 0.72)
const COBBLE := Color(0.88, 0.80, 0.64)
const DIRT := Color(0.79, 0.67, 0.48)
const WATER := Color(0.42, 0.62, 0.64)
const DEEP := Color(0.27, 0.45, 0.52)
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
const TREES := {"oak": 1.0, "spreading": 1.25, "aspen": 0.8, "spruce": 0.8, "fir": 0.8, "willow": 1.2, "cherry": 1.0, "maple": 1.1}

var plan := {}
var _k := 1.0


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
			"kind": s.get("trade", s.kind), "name": s.name, "title": String(s.get("title", "")), "front": s.get("gable_front", false), "path": t._door_path(s)})
		var yard: Array = t._yard_of(s)
		if not yard.is_empty():
			out.yards.append(yard)
	t._rng.state = dice
	for f: Node in outpost.find_children("Plants", "", true, false):
		if not "_sp" in f:
			continue
		for i: int in f._sp.size():
			if TREES.has(f._sp[i]):
				var x: Transform3D = f._xf[i]
				out.trees.append([Vector2(x.origin.x, x.origin.z), 2.6 * float(TREES[f._sp[i]]) * x.basis.get_scale().x, f._col[i]])
	return out


func setup(p: Dictionary, rect: Rect2, px: float) -> void:
	plan = p
	_k = px
	size = rect.size * px
	var g := ColorRect.new()
	g.size = size
	g.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = GROUND
	m.set_shader_parameter("heights", ImageTexture.create_from_image(Image.create_from_data(TownGround.SX, TownGround.SZ, false, Image.FORMAT_RF, (p.heights as PackedFloat32Array).to_byte_array())))
	m.set_shader_parameter("grid_pos", Vector2(TownGround.X0, TownGround.Z0) - Vector2(0.5, 0.5))
	m.set_shader_parameter("grid_size", Vector2(TownGround.SX, TownGround.SZ))
	m.set_shader_parameter("rect_pos", rect.position)
	m.set_shader_parameter("rect_size", rect.size)
	g.material = m
	add_child(g)


func _draw() -> void:
	# from here on in metres of the world
	draw_set_transform(-MapCharts.OUTPOST_RECT.position * _k, 0.0, Vector2.ONE * _k)
	_water()
	_ways()
	_places()
	for y: Array in plan.yards:
		_box(y[0], y[1], y[2], Color(0.80, 0.72, 0.52), 0.35)
	for i: int in plan.stalls.size():
		var s: Dictionary = plan.stalls[i]
		_stall(s.at, deg_to_rad(s.yaw), [Color(0.72, 0.25, 0.20), Color(0.26, 0.42, 0.55), Color(0.82, 0.60, 0.24), Color(0.38, 0.50, 0.30)][i % 4])
	_trees()
	for h: Dictionary in plan.houses:
		_house(h)
	_heart_tree()


func _line(pts: PackedVector2Array, w: float, c: Color) -> void:
	draw_polyline(pts, c, w, true)
	for p: Vector2 in [pts[0], pts[-1]]:
		draw_circle(p, w * 0.5, c, true, -1.0, true)


func _water() -> void:
	var pts: PackedVector2Array = plan.stream
	_line(pts, 6.0, INK.lerp(WATER, 0.25))
	_line(pts, 4.6, WATER)
	_line(pts, 1.6, DEEP)


## The town's roads run on into the long ground on both sides: from their last bend to where Reach's begin.
func _ways_out() -> Array:
	var out: Array = []
	for side: float in [-1.0, 1.0]:
		for to: Vector2 in [Vector2(side * 276.0, ReachShape.road(side * 276.0)), Vector2(side * 276.0, ReachShape.wood_path(side * 276.0))]:
			var best := Vector2.INF
			for r: String in plan.roads:
				var pts: PackedVector2Array = plan.roads[r].pts
				for p: Vector2 in pts:
					if p.x * side > 195.0 and p.distance_to(to) < best.distance_to(to):
						best = p
			if best.is_finite():
				out.append(PackedVector2Array([best, best.lerp(to, 0.5) + Vector2(0, (to.y - best.y) * 0.12), to]))
	return out


func _ways() -> void:
	var on := _ways_out()
	for t: PackedVector2Array in on:
		_line(t, 5.0, Color(INK, 0.75))
	for t: PackedVector2Array in on:
		_line(t, 3.8, DIRT)
	for h: Dictionary in plan.houses:      # the worn way to every door
		if (h.path as PackedVector2Array).size() > 1:
			_line(h.path, 1.5, Color(DIRT, 0.9))
	for t: PackedVector2Array in plan.trails:
		_line(t, 4.6, Color(INK, 0.75))
	for r: String in plan.roads:
		_line(plan.roads[r].pts, float(plan.roads[r].w) + 1.3, Color(INK, 0.75))
	_plaza(1.03, Color(INK, 0.8))
	for t: PackedVector2Array in plan.trails:
		_line(t, 3.4, DIRT)
	for kind: String in ["dirt", "cobble"]:
		for r: String in plan.roads:
			if plan.roads[r].kind == kind:
				_line(plan.roads[r].pts, float(plan.roads[r].w), DIRT if kind == "dirt" else COBBLE)
	_plaza(1.0, COBBLE.lightened(0.12))
	for ring: float in [0.45, 0.72]:
		_plaza(ring, Color(INK, 0.16), true)
	for b: Dictionary in plan.bridges:
		var along: Vector2 = ((b.b as Vector2) - (b.a as Vector2)).normalized()
		var a: Vector2 = b.a.lerp(b.b, 0.12)
		var z: Vector2 = b.a.lerp(b.b, 0.88)
		var side := along.orthogonal() * (float(b.width) * 0.5 + 0.4)
		draw_colored_polygon([a + side, z + side, z - side, a - side], Color(0.80, 0.75, 0.66) if b.stone else Color(0.62, 0.45, 0.29))
		for s: float in [-1.0, 1.0]:
			draw_line(a + side * s, z + side * s, INK, 0.7, true)
		for i in range(1, 6):
			var p := a.lerp(z, i / 6.0)
			draw_line(p + side, p - side, Color(INK, 0.35), 0.3, true)


## TownBuilder._stamp_all()'s flagstones.
func _plaza(grow: float, c: Color, only_line := false) -> void:
	var pts := PackedVector2Array()
	for i in 73:
		var a := TAU * i / 72.0
		pts.append(Vector2(0, -96) + Vector2(cos(a) * 25.0, sin(a) * 19.0) * (1.0 + 0.12 * sin(a * 3.0 + 1.0) + 0.06 * sin(a * 7.0)) * grow + Vector2(cos(a), sin(a)) * 3.0 * grow)
	if only_line:
		draw_polyline(pts, c, 0.45, true)
	else:
		pts.remove_at(72)
		draw_colored_polygon(pts, c)


func _disc(at: Vector2, r: float, fill: Color, line := 0.6, ink := 0.8) -> void:
	draw_circle(at, r, fill, true, -1.0, true)
	draw_circle(at, r, Color(INK, ink), false, line, true)


func _places() -> void:
	# the duel ring: seats round the sand, and crossed blades
	var ring := Vector2(-58, -112)
	_disc(ring, 17.0, Color(0.74, 0.68, 0.56))
	_disc(ring, 14.6, Color(0.69, 0.62, 0.50), 0.4, 0.5)
	_disc(ring, 12.2, Color(0.90, 0.80, 0.58))
	for s: float in [-1.0, 1.0]:
		var d := Vector2(s, -1.0).normalized()
		draw_line(ring - d * 6.5, ring + d * 7.0, Color(0.55, 0.13, 0.12), 1.3, true)
		draw_line(ring - d * 3.6 - d.orthogonal() * 2.0, ring - d * 3.6 + d.orthogonal() * 2.0, Color(0.55, 0.13, 0.12), 1.1, true)
	# the training yard
	_disc(Vector2(-120, -16), 11.0, Color(0.82, 0.70, 0.50), 0.5, 0.5)
	for p: Vector2 in [Vector2(-125, -19), Vector2(-120, -21), Vector2(-115, -19)]:
		_disc(p, 1.6, PAPER, 0.5)
		draw_circle(p, 0.6, Color(0.6, 0.15, 0.13), true, -1.0, true)
	for c: Vector2 in [Vector2(-205, -100), Vector2(205, -100)]:      # the wanderers' camps
		_disc(c, 11.0, Color(0.80, 0.68, 0.48), 0.5, 0.45)
		for i in 5:
			var a := TAU * (i + 0.3) / 5.0
			var p := c + Vector2(cos(a), sin(a)) * 7.4
			draw_colored_polygon([p + Vector2(-2.4, 1.8), p + Vector2(0, -2.6), p + Vector2(2.4, 1.8)], PAPER)
			draw_polyline([p + Vector2(-2.4, 1.8), p + Vector2(0, -2.6), p + Vector2(2.4, 1.8), p + Vector2(-2.4, 1.8)], INK, 0.5, true)
		draw_circle(c, 1.5, Color(0.86, 0.42, 0.16), true, -1.0, true)
	# the Moonwell and the shrine's fountain
	_disc(Vector2(68, -178), 7.0, Color(0.80, 0.78, 0.72))
	_disc(Vector2(68, -178), 4.2, Color(0.48, 0.74, 0.80))
	_disc(Vector2(10, -92), 6.4, Color(0.95, 0.92, 0.84), 0.7)
	_disc(Vector2(10, -92), 4.4, Color(0.40, 0.68, 0.72), 0.5)
	_disc(Vector2(10, -92), 1.5, Color(0.96, 0.82, 0.42), 0.5)
	# the Lookout over the drop
	draw_colored_polygon([Vector2(-8, 32), Vector2(8, 32), Vector2(8, 38), Vector2(4, 41), Vector2(-4, 41), Vector2(-8, 38)], COBBLE)
	draw_polyline([Vector2(-8, 32), Vector2(-8, 38), Vector2(-4, 41), Vector2(4, 41), Vector2(8, 38), Vector2(8, 32)], INK, 0.9, true)
	# Lily's garden and fountain court
	_box(Vector2(-27.6, -61.8), Vector2(8.6, 7.2), 0.0, Color(0.55, 0.62, 0.36), 0.7)
	_disc(TownBuilder.COURT_AT, TownBuilder.COURT_R - 0.6, Color(0.84, 0.80, 0.70))
	_disc(TownBuilder.COURT_AT, 2.6, WATER, 0.5)
	for i in 28:
		var p := Vector2(-35.4 + (i % 7) * 2.6, -67.4 + (i / 7) * 3.7)
		draw_circle(p, 0.7, [Color(0.80, 0.36, 0.42), Color(0.92, 0.80, 0.42), Color(0.62, 0.48, 0.72), PAPER][(i * 5 + i / 7) % 4], true, -1.0, true)
	# the manors' land: fenced squares
	for p: Dictionary in plan.plots:
		_box(p.at, Vector2.ONE * 14.6, 0.0, Color(0.76, 0.74, 0.50), 0.0)
		var c := [Vector2(-14.6, -14.6), Vector2(14.6, -14.6), Vector2(14.6, 14.6), Vector2(-14.6, 14.6)]
		for i in 4:
			draw_dashed_line(p.at + c[i], p.at + c[(i + 1) % 4], INK, 0.7, 2.2, true, true)
	# the great fissure in the Wall: the way into the cave
	var mouth := PackedVector2Array([Vector2(-46, -297), Vector2(-38, -303), Vector2(-40, -307), Vector2(-24, -310), Vector2(-22, -316), Vector2(-9, -320), Vector2(-4, -330), Vector2(4, -330),
		Vector2(10, -319), Vector2(21, -317), Vector2(26, -309), Vector2(41, -308), Vector2(40, -302), Vector2(47, -297)])
	draw_colored_polygon(mouth, Color(0.10, 0.07, 0.07))
	draw_polyline(mouth, INK, 1.0, true)


func _trees() -> void:
	for pass_i in 2:
		for t: Array in plan.trees:
			var at: Vector2 = t[0]
			var r: float = minf(t[1], 4.2)
			if pass_i == 0:
				draw_circle(at + Vector2(0.9, 1.1), r, Color(0.20, 0.19, 0.13, 0.32), true, -1.0, true)
			else:
				var c: Color = (t[2] as Color)
				c = Color(0.40, 0.47, 0.28).lerp(Color(c.r, c.g, c.b), 0.38).lerp(Color(0.66, 0.60, 0.44), 0.18)
				draw_circle(at, r, c.darkened(0.24), true, -1.0, true)
				draw_circle(at + Vector2(-0.22, -0.26) * r, r * 0.68, c.lightened(0.10), true, -1.0, true)


func _heart_tree() -> void:
	var at: Vector2 = HeartRoots.AT
	for ring: Array in [[8.6, 3.6, Color(0.42, 0.13, 0.17)], [8.4, 3.0, Color(0.80, 0.42, 0.50)], [4.6, 3.0, Color(0.90, 0.58, 0.62)]]:
		for i in 11:
			draw_circle(at + Vector2.from_angle(TAU * i / 11.0) * ring[0], ring[1], ring[2], true, -1.0, true)
		draw_circle(at, ring[0], ring[2], true, -1.0, true)
	draw_circle(at, 2.4, Color(0.97, 0.80, 0.55), true, -1.0, true)


func _corners(at: Vector2, half: Vector2, yaw: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(at + (c * half).rotated(-yaw))
	return out


func _box(at: Vector2, half: Vector2, yaw: float, fill: Color, ink: float) -> void:
	var q := _corners(at, half, yaw)
	draw_colored_polygon(q, fill)
	if ink > 0.0:
		q.append(q[0])
		draw_polyline(q, Color(INK, ink), 0.6, true)


func _stall(at: Vector2, yaw: float, c: Color) -> void:
	var half := Vector2(2.5, 1.9)
	draw_colored_polygon(_corners(at + Vector2(0.6, 0.7), half, yaw), Color(0.2, 0.15, 0.1, 0.35))
	for i in 5:
		draw_colored_polygon(_corners(at + Vector2(-2.0 + i, 0).rotated(-yaw), Vector2(0.52, 1.9), yaw), c if i % 2 == 0 else PAPER)
	var q := _corners(at, half, yaw)
	q.append(q[0])
	draw_polyline(q, INK, 0.5, true)


func _house(h: Dictionary) -> void:
	var c: Color = ROOFS.get(h.kind, HOME)
	var at: Vector2 = h.at
	var half: Vector2 = h.half + Vector2(0.7, 0.7)
	var yaw: float = h.yaw
	var sun := Vector2(-0.77, -0.64)
	if h.round:
		draw_circle(at + Vector2(1.4, 1.6), half.x, Color(0.2, 0.15, 0.1, 0.4), true, -1.0, true)
		for i in 12:      # a cone, lit from one side
			var a := TAU * i / 12.0
			var lit := Vector2.from_angle(a + TAU / 24.0).dot(sun)
			draw_colored_polygon([at, at + Vector2.from_angle(a) * half.x, at + Vector2.from_angle(a + TAU / 12.0) * half.x], c.lightened(0.16 * lit) if lit > 0.0 else c.darkened(-0.3 * lit))
		draw_circle(at, half.x, INK, false, 0.8, true)
		if h.name == "Windmill":
			for i in 4:
				var d := Vector2.from_angle(0.5 + i * PI / 2)
				draw_colored_polygon([at + d * 1.0, at + d * 9.0, at + d * 9.0 + d.orthogonal() * 1.9, at + d * 1.0 + d.orthogonal() * 1.9], PAPER)
				draw_polyline([at, at + d * 9.0, at + d * 9.0 + d.orthogonal() * 1.9, at + d * 1.0 + d.orthogonal() * 1.9], INK, 0.5, true)
		return
	draw_colored_polygon(_corners(at + Vector2(1.5, 1.8), half, yaw), Color(0.2, 0.15, 0.1, 0.4))
	if h.kind == "cathedral":      # a long nave with two arms
		_gable(at, Vector2(half.x * 0.62, half.y), yaw, c, sun, true)
		_gable(at + Vector2(0, -half.y * 0.25).rotated(-yaw), Vector2(half.x * 1.15, half.x * 0.42), yaw, c, sun, false)
		_disc(at + Vector2(0, -half.y * 0.25).rotated(-yaw), 2.6, Color(0.85, 0.62, 0.22), 0.6)
		return
	_gable(at, half, yaw, c, sun, h.front or half.y > half.x)


## Two roof slopes meeting at a ridge, and its ink.
func _gable(at: Vector2, half: Vector2, yaw: float, c: Color, sun: Vector2, along_z: bool) -> void:
	for s: float in [-1.0, 1.0]:
		var off := Vector2(half.x * 0.5 * s, 0) if along_z else Vector2(0, half.y * 0.5 * s)
		var part := Vector2(half.x * 0.5, half.y) if along_z else Vector2(half.x, half.y * 0.5)
		var lit := off.normalized().rotated(-yaw).dot(sun)
		draw_colored_polygon(_corners(at + off.rotated(-yaw), part, yaw), c.lightened(0.2 * lit) if lit > 0.0 else c.darkened(-0.3 * lit))
	var end := (Vector2(0, half.y) if along_z else Vector2(half.x, 0)).rotated(-yaw)
	draw_line(at - end, at + end, Color(INK, 0.8), 0.5, true)
	var q := _corners(at, half, yaw)
	q.append(q[0])
	draw_polyline(q, INK, 0.8, true)

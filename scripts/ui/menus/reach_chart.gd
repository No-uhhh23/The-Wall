extends "res://scripts/ui/menus/town_chart.gd"
## The outpost's chart: the town and the long ground on both sides of it, the brink as it runs, the Long Walk and the
## ways off it, the woods, and a small drawing of everything that stands there. It is printed on three sheets
## (MapCharts.capture_outpost), but every sheet draws the one whole land, moved to its own window: what crosses from
## one sheet to the next is the same on both, and there is no seam to hide. Keep it so: nothing here may ask which
## sheet it is on, except to leave out what lies outside it.
## The land comes from ReachShape, ReachPlaces and Reach._scatter alone, so it follows them by itself; a new kind of
## place needs its drawing in _place().

const GROUND := preload("res://scenes/ui/menus/town_chart_ground.gdshader")
const NORTH_ROWS := 104      ## metres of the town's heights north of TownGround.Z0: the wood's climb (Rise)
const BRINK_PX := 2270
var at_rect := Rect2()


## Pure work, for a worker: the land's trees and brink, the climb under the wood. Needs Reach's grids (ReachShape.grid).
static func read_land() -> Dictionary:
	var north := PackedFloat32Array()
	north.resize(TownGround.SX * NORTH_ROWS)
	for j in NORTH_ROWS:
		for i in TownGround.SX:
			north[j * TownGround.SX + i] = Rise.north(TownGround.X0 + i, TownGround.Z0 - NORTH_ROWS + j)
	var brink := PackedFloat32Array()
	brink.resize(BRINK_PX)
	for i in BRINK_PX:
		brink[i] = ReachShape.edge((i + 0.5) * 2.0 - BRINK_PX)
	var trees: Array = []
	for side: float in [-1.0, 1.0]:
		var a := ReachShape.FROM
		while a < ReachShape.TIP:
			var list: Array = []
			Reach._scatter(side, a, list, [])
			for e: Array in list:
				if TREES.has(e[0]):
					trees.append(tree(e[0], e[1], (e[2] as Color).srgb_to_linear()))      # (as PlantField keeps the town's)
			a += Reach.WOODS
	return {"north": north, "brink": brink, "land_trees": trees,
		"west": ReachShape.grid(false).to_byte_array(), "east": ReachShape.grid(true).to_byte_array()}


## The ground every sheet shares.
static func ground(p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GROUND
	var town: PackedFloat32Array = p.north.duplicate()
	town.append_array(p.heights)
	for t: Array in [["town", TownGround.SX, TownGround.SZ + NORTH_ROWS, town.to_byte_array()], ["west", ReachShape.NX, ReachShape.NZ, p.west],
			["east", ReachShape.NX, ReachShape.NZ, p.east], ["brink", BRINK_PX, 1, (p.brink as PackedFloat32Array).to_byte_array()]]:
		m.set_shader_parameter(t[0], ImageTexture.create_from_image(Image.create_from_data(t[1], t[2], false, Image.FORMAT_RF, t[3])))
	return m


func setup(p: Dictionary, look: ShaderMaterial, rect: Rect2, px: float) -> void:
	plan = p
	at_rect = rect
	_k = px
	size = rect.size * px
	var g := ColorRect.new()
	g.size = size
	g.show_behind_parent = true
	g.material = look.duplicate()
	(g.material as ShaderMaterial).set_shader_parameter("rect_pos", rect.position)
	(g.material as ShaderMaterial).set_shader_parameter("rect_size", rect.size)
	add_child(g)


func _draw() -> void:
	# from here on in metres of the world
	draw_set_transform(-at_rect.position * _k, 0.0, Vector2.ONE * _k)
	_water()
	_ways()
	_places()
	for y: Array in plan.yards:
		_box(y[0], y[1], y[2], Color(0.80, 0.72, 0.52), 0.35)
	for i: int in plan.stalls.size():
		var s: Dictionary = plan.stalls[i]
		_stall(s.at, deg_to_rad(s.yaw), [Color(0.72, 0.25, 0.20), Color(0.26, 0.42, 0.55), Color(0.82, 0.60, 0.24), Color(0.38, 0.50, 0.30)][i % 4])
	_trees()
	for n: String in ReachPlaces.SPOTS:
		var c := ReachPlaces.at(n)
		if at_rect.grow(70.0).has_point(c):
			_place(n, c)
	for h: Dictionary in plan.houses:
		_house(h)
	_heart_tree()


## The town's own, and the land's: the Long Walk carries on from the Cliff Walk, the wood path from the ring road.
func _lanes() -> Array:
	var out: Array = []
	for side: float in [-1.0, 1.0]:
		if side * at_rect.get_center().x < -ReachShape.FROM:      # all of it is on the other side of the town
			continue
		var ways: Array = []
		for w: Array in ReachPlaces.WAYS:
			if ReachPlaces.at(w[0]).x * side > 0.0:
				ways.append([ReachPlaces.way(w), 2.0, DIRT, 1.3])
		out.append_array(ways)
	var window := at_rect.grow(20.0)
	for e: Array in [["ring_road", ReachShape.wood_path, ReachShape.FORK_END, 2.6], ["cliff_walk", ReachShape.road, 2126.0, 4.2]]:
		var pts := PackedVector2Array()
		for side: float in [-1.0, 1.0]:
			var on := PackedVector2Array()
			var a := ReachShape.FROM
			while a < e[2]:
				on.append(Vector2(side * a, (e[1] as Callable).call(side * a)))
				a += 4.0 if a < ReachShape.FROM + TAPER else 8.0
			if side < 0.0:
				on.reverse()
				pts.append_array(on)
				pts.append_array(plan.roads[e[0]].pts)
			else:
				pts.append_array(on)
		var seen := PackedVector2Array()      # (they run from west to east: one stretch of them lies in this window)
		for p: Vector2 in pts:
			if p.x > window.position.x and p.x < window.end.x:
				seen.append(p)
		out.append([seen, e[3], DIRT, 1.3, plan.roads[e[0]].w])
	out.append_array(super())
	return out


func _trees() -> void:
	var all: Array = plan.trees
	var seen := at_rect.grow(7.0)
	plan.trees = (all + plan.land_trees).filter(func(t: Array) -> bool: return seen.has_point(t[0]))
	super()
	plan.trees = all


func _place(n: String, c: Vector2) -> void:
	if n.begins_with("rows") or n == "kindled":
		var r := 14.0 if n == "kindled" else 27.0
		for i in 26 if n == "kindled" else 70:
			var p := c + Vector2.from_angle(i * 2.39996) * r * sqrt((i + 0.5) / (26.0 if n == "kindled" else 70.0))
			if ReachShape.off_road(p.x, p.y) > 4.0:
				draw_rect(Rect2(p - Vector2(0.9, 1.4), Vector2(1.8, 2.8)), Color(0.93, 0.90, 0.80))
				draw_rect(Rect2(p - Vector2(0.9, 1.4), Vector2(1.8, 2.8)), INK, false, 0.5)
		if n == "kindled":
			draw_circle(c, 2.4, Color(0.86, 0.42, 0.16), true, -1.0, true)
	elif n.begins_with("barrow"):
		_disc(c, 14.0, Color(0.62, 0.64, 0.40))
		_disc(c, 8.0, Color(0.70, 0.71, 0.46), 0.5, 0.4)
		draw_circle(c + (Vector2(c.x, ReachShape.road(c.x)) - c).normalized() * 12.0, 2.2, INK, true, -1.0, true)
	elif n.begins_with("wreck") or n == "shipyard":
		var long := 17.0 if n == "shipyard" else 12.0
		var turn := 0.0 if n == "shipyard" else 0.6
		var pts := PackedVector2Array()
		for i in 24:
			var t := TAU * i / 24.0
			pts.append(c + Vector2(cos(t) * long, sin(t) * long * 0.26 * (1.0 + 0.2 * cos(t))).rotated(turn))
		if n == "shipyard":
			_disc(c, 26.0, Color(0.80, 0.68, 0.48), 0.6, 0.45)
		draw_colored_polygon(pts, Color(0.55, 0.38, 0.25))
		pts.append(pts[0])
		draw_polyline(pts, INK, 0.9, true)
		for i in 7:
			var x := (i - 3) * long * 0.25
			var y := long * 0.24 * sqrt(1.0 - pow(x / long, 2.0))
			draw_line(c + Vector2(x, -y).rotated(turn), c + Vector2(x, y).rotated(turn), Color(PAPER, 0.8), 0.7, true)
	elif n.begins_with("mill"):
		_house({"kind": "bakery", "at": c, "half": Vector2(4, 4), "yaw": 0.0, "round": true, "name": "Windmill"})
	elif n == "kites":
		for i in 5:
			var p := c + Vector2.from_angle(i * 2.39996) * (6.0 + i * 3.6)
			draw_colored_polygon([p + Vector2(0, -4), p + Vector2(2.6, -0.6), p + Vector2(0, 4), p + Vector2(-2.6, -0.6)], [Color(0.72, 0.25, 0.20), Color(0.82, 0.60, 0.24), Color(0.26, 0.42, 0.55)][i % 3])
			draw_line(p + Vector2(0, 4), p + Vector2(2.5, 9), INK, 0.4, true)
	elif n == "cairns":
		for i in 9:
			var p := c + Vector2.from_angle(i * 2.39996) * 11.0 * sqrt(i + 0.3)
			for q in 3:
				_disc(p - Vector2(0, q * 1.8), 2.0 - q * 0.5, Color(0.80, 0.77, 0.70), 0.5)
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
		draw_line(c - Vector2(0, 5), c + Vector2(0, 5), INK, 1.4, true)
	elif n == "ropewalk":
		_house({"kind": "stable", "at": c, "half": Vector2(17, 3), "yaw": 0.1, "round": false, "front": false, "name": n})
	elif n in ["sail_loft", "lodge"]:
		_house({"kind": "scribe" if n == "sail_loft" else "warden", "at": c, "half": Vector2(8, 3.4) if n == "sail_loft" else Vector2(4, 3), "yaw": -0.28, "round": false, "front": false, "name": n})
	elif n.begins_with("wagon"):
		_box(c, Vector2(2.6, 1.6), 0.0, Color(0.72, 0.25, 0.20), 0.9)

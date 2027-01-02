extends "res://scripts/ui/menus/town_chart.gd"
## The outpost's chart: the town and the long ground on both sides of it, the brink as it runs, the Long Walk and the
## ways off it, the woods, and a small drawing of everything that stands there. One drawing of the one whole land
## (MapCharts.capture_outpost): the Map tab shows it live, the corner map has three pictures of it. Keep it so.
## The land comes from ReachShape, ReachPlaces and Reach._scatter alone, so it follows them by itself; a new kind of
## place needs its drawing in _place().

const NORTH_ROWS := 104      ## metres of the town's heights north of TownGround.Z0: the wood's climb (Rise)
const BRINK_PX := 2270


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


## What the ground's shader needs of it: textures.
static func ground(p: Dictionary) -> Dictionary:
	var town: PackedFloat32Array = p.north.duplicate()
	town.append_array(p.heights)
	var out := {}
	for t: Array in [["town", TownGround.SX, TownGround.SZ + NORTH_ROWS, town.to_byte_array()], ["west", ReachShape.NX, ReachShape.NZ, p.west],
			["east", ReachShape.NX, ReachShape.NZ, p.east], ["brink", BRINK_PX, 1, (p.brink as PackedFloat32Array).to_byte_array()]]:
		out[t[0]] = ImageTexture.create_from_image(Image.create_from_data(t[1], t[2], false, Image.FORMAT_RF, t[3]))
	return out


func _init(p := {}) -> void:
	plan = p
	plan.trees = plan.trees + plan.land_trees


const TAPER := 90.0      ## over so many metres the town's roads grow as narrow as the land's
## The town's own, and the land's: the Long Walk carries on from the Cliff Walk, the wood path from the ring road.
func _lanes() -> Array:
	var out: Array = []
	for w: Array in ReachPlaces.WAYS:
		out.append([ReachPlaces.way(w), 2.0, DIRT, 0.9])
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
		var wides := PackedFloat32Array()
		for p: Vector2 in pts:
			wides.append(lerpf(plan.roads[e[0]].w, e[3], clampf((absf(p.x) - ReachShape.FROM) / TAPER, 0.0, 1.0)))
		out.append([pts, e[3], DIRT, 1.0, wides])
	out.append_array(super())
	return out


func _standing() -> Array:
	var out: Array = []
	for n: String in ReachPlaces.SPOTS:
		var c := ReachPlaces.at(n)
		out.append([c.y, _place.bind(n, c)])
	return out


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
	elif ReachPlaces.east_farm(n):
		var nth := int(n[-1])
		for f: Array in ReachPlaces.FIELDS:
			if f[0] != n:
				continue
			var turn := -deg_to_rad(f[3])
			var half: Vector2 = f[2]
			var at: Vector2 = c + f[1]
			var tone: Color = [Color(0.66, 0.50, 0.56), Color(0.78, 0.68, 0.42), Color(0.50, 0.58, 0.36), Color(0.56, 0.60, 0.44)][nth]
			var ring := PackedVector2Array()
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
				ring.append(at + (q * half).rotated(turn))
			pen.fill(ring.slice(0, 4), Color(0.56, 0.42, 0.28))
			var rows := int(half.y / 0.8)
			for i in rows:
				var y := lerpf(-half.y, half.y, (i + 0.5) / rows)
				pen.stroke(at + Vector2(-half.x + 0.5, y).rotated(turn), at + Vector2(half.x - 0.5, y).rotated(turn), tone, 0.8)
			pen.line(ring, INK, 0.6)
		for e: Array in ReachPlaces.HOMES:
			if e[0] == n:
				_house({"kind": "stable", "at": c + (e[1] as Vector2), "half": Vector2(3.6, 2.5), "yaw": deg_to_rad(e[2]), "round": false, "front": false, "name": n})
	elif n.begins_with("farm"):
		var farm: Dictionary = load("res://scripts/outpost/reach/places/farms.gd").FARMS[n]
		for f: Dictionary in farm.fields:
			var half: Vector2 = f.half
			var turn := -deg_to_rad(f.yaw)
			var at: Vector2 = c + f.at
			var tone: Color = {"wickgourd": Color(0.80, 0.58, 0.34), "earleaf": Color(0.62, 0.52, 0.46), "bonegrain": Color(0.90, 0.84, 0.66)}[f.crop]
			var ring := PackedVector2Array()
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
				ring.append(at + (q * half).rotated(turn))
			pen.fill(ring.slice(0, 4), Color(0.56, 0.42, 0.28))
			var rows := int(half.y / 0.8)
			for i in rows:
				var y := lerpf(-half.y, half.y, (i + 0.5) / rows)
				pen.stroke(at + Vector2(-half.x + 0.5, y).rotated(turn), at + Vector2(half.x - 0.5, y).rotated(turn), tone, 0.8)
			pen.line(ring, INK, 0.6)
		for e: Array in farm.homes:
			var size: Vector2 = {"croft": Vector2(3.7, 2.7), "mound": Vector2(3.4, 3.4), "tree": Vector2(3.4, 3.4), "barn": Vector2(3.6, 2.5), "byre": Vector2(2.5, 1.9)}[e[0]]
			_house({"kind": "stable", "at": c + (e[1] as Vector2), "half": size, "yaw": deg_to_rad(e[2]), "round": e[0] in ["mound", "tree"], "front": false, "name": n})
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

@tool
class_name TownCharacter
extends RefCounted
## What makes each building itself: the part that says, from across the street,
## what happens inside. A baker's domed oven, a map-maker's armillary sphere,
## a keep for the armourer, a beekeeper's row of skeps.
##
## TownBuilding calls build() once the shell stands. The spec's "trade" key
## picks the function (see TRADES); TownBuilder._building_specs() hands them out.
##   b.tm     the shell's mesh: walls, roofs, anything that must cast a shadow
##   b.trade  props: no shadows, not drawn beyond TownBuilding.TRADE_RANGE
## Everything is in building space (door on +Z). Big yard pieces go on the side
## given by b.yard_side() and need "yard" in the spec, so TownBuilder keeps
## lamps, trees and ruins off that ground.

const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const Art := preload("res://scripts/outpost/town/street_art.gd")
const Masonry := preload("res://scripts/outpost/town/masonry.gd")
const Landmarks := preload("res://scripts/outpost/town/town_landmarks.gd")
const DW := 1.9
const DH := 2.75
const DYES := ["cloth_wine", "cloth_oat", "cloth_moss", "cloth_slate", "cloth_rust", "cloth_brown"]


static func build(b: TownBuilding) -> void:
	var r := RandomNumberGenerator.new()     # its own dice: nothing else reshuffles
	r.seed = hash(b.spec.name) + 77
	match String(b.spec.get("trade_look", "")):
		"baker": _baker(b, r)
		"tailor": _tailor(b, r)
		"herbalist": _herbalist(b, r)
		"scribe": _scribe(b, r)
		"fletcher": _fletcher(b, r)
		"exchange": _exchange(b, r)
		"inn": _inn(b, r)
		"runesmith": _runesmith(b, r)
		"smith": _smith(b, r)
		"armourer": _armourer(b, r)
		"stash": _stash(b, r)
		"miller": _miller(b, r)
		"bunk_laundry": _bunk_laundry(b, r)
		"bunk_sod": _bunk_sod(b, r)
		"tavern": _tavern(b, r)
		"baths": _baths(b, r)
		"cartographer": _cartographer(b, r)
		"vault": _vault(b, r)
		"chapel": _chapel(b, r)
		"stables": _stables(b, r)
		"wardens": _wardens(b, r)
		"lamplighter": _lamplighter(b, r)
		"fisher": _fisher(b, r)
		"gardener": _gardener(b, r)
		"woodcutter": _woodcutter(b, r)
		"mushrooms": _mushrooms(b, r)
		"beekeeper": _beekeeper(b, r)
		"potter": _potter(b, r)
		"quilter": _quilter(b, r)
		"stargazer": _stargazer(b, r)
		"birds": _birds(b, r)
		"candles": _candles(b, r)
		"cider": _cider(b, r)
		"adventurer": _adventurer(b, r)
		"musician": _musician(b, r)
		"painter": _painter(b, r)
		"carver": _carver(b, r)
		"hunter": _hunter(b, r)
		"cats": _cats(b, r)
		"clocks": _clocks(b, r)


# ---------------------------------------------------------------- shared pieces

## Something small, made big: everything until pop() is s times its size.
static func _zoom(tm: TownMesh, p: Vector3, yaw: float, s: float, rot := Vector3.ZERO) -> void:
	tm.push_at(p, yaw, rot)
	tm.push(Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO))


static func _unzoom(tm: TownMesh) -> void:
	tm.pop()
	tm.pop()


## The frame of the yard wall: origin on the wall's foot, +Z away from the house.
static func _yard(b: TownBuilding, tm: TownMesh) -> void:
	var s := b.yard_side()
	tm.push_at(Vector3(s * b.hw, 0, 0), s * 90.0)


## Along the yard wall, `t` runs from the back (-1) to the front (+1) of the house.
static func _along(b: TownBuilding, t: float) -> float:
	return -b.yard_side() * t * b.hd


static func _ring(c: Vector3, r: float, axis := 1, n := 18, a0 := 0.0, a1 := TAU) -> Array:
	var out := []
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		match axis:
			0: out.append(c + Vector3(0, sin(a), cos(a)) * r)
			1: out.append(c + Vector3(cos(a), 0, sin(a)) * r)
			_: out.append(c + Vector3(cos(a), sin(a), 0) * r)
	return out


static func _even(n: int, r: float) -> Array:
	var out := []
	out.resize(n)
	out.fill(r)
	return out


static func _hoop(tm: TownMesh, c: Vector3, r: float, thick: float, mat: String, axis := 1, sides := 5, n := 18) -> void:
	tm.tube(_ring(c, r, axis, n), _even(n + 1, thick), mat, sides)


## A rope or line sagging from a to b; returns its points.
static func _line(tm: TownMesh, a: Vector3, b: Vector3, sag: float, mat := "rope", thick := 0.012, n := 8) -> Array:
	var pts := []
	for i in n + 1:
		var t := float(i) / n
		pts.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	tm.tube(pts, _even(n + 1, thick), mat, 4)
	return pts


static func _on_line(pts: Array, t: float) -> Vector3:
	var f := clampf(t, 0.0, 1.0) * (pts.size() - 1)
	var i := mini(int(f), pts.size() - 2)
	return (pts[i] as Vector3).lerp(pts[i + 1], f - i)


## A cloth hung over a line between two of its points, with folds in it.
static func _hung(tm: TownMesh, a: Vector3, b: Vector3, drop: float, mat: String, r: RandomNumberGenerator) -> void:
	var side := (b - a).cross(Vector3.UP).normalized()
	var ph := r.randf() * TAU
	var low := drop * r.randf_range(0.9, 1.05)
	var w := a.distance_to(b)
	var weave: int = [0, 5, 4, 0, 2][int(ph * 7.0) % 5] if mat != "parchment" else 0
	J.cloth(tm, 6, 5, mat, weave, Vector2(w, low), func(u: float, v: float) -> Vector3:
		return a.lerp(b, u + 0.02 * sin(v * 4.0 + ph)) - Vector3(0, low * v + 0.05 * v * sin(u * 4.0 + ph) + 0.03 * sin(PI * u) * (1.0 - v), 0) + side * (0.03 + 0.06 * v) * sin(u * 9.0 + ph))


## A striped or plain awning over a window or counter. Call in a wall's frame.
static func _awning(tm: TownMesh, y: float, x: float, width: float, depth: float, cloths: Array, fall := 0.55) -> void:
	var ph := x * 3.0 + y
	# one cloth, sagging between its two irons, its front edge cut in soft dags
	J.cloth(tm, 10, 7, cloths[0], 1 if cloths.size() > 1 else 0, Vector2(width, depth + fall + 0.3), func(u: float, v: float) -> Vector3:
		var on := minf(v / 0.78, 1.0)
		var over := maxf(v - 0.78, 0.0) / 0.22
		var sag := 0.10 * sin(PI * u) * sin(PI * on * 0.8) + 0.02 * sin(u * 13.0 + ph)
		return Vector3(x + (u - 0.5) * width, y - fall * on - sag * on - over * (0.16 + 0.07 * absf(sin(u * PI * 5.0))), 0.04 + (depth - 0.04) * on + 0.03 * over * sin(u * 11.0 + ph)))
	Art.J.beam(tm, Vector3(x - width * 0.5 - 0.08, y - fall - 0.02, depth - 0.02), Vector3(x + width * 0.5 + 0.08, y - fall + 0.01, depth - 0.02), 0.045, 0.045, "timber", int(absf(ph) * 9.0), {"arris": 0.012, "rough": 0.006})
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(x + sx * width / 2, y - fall - 0.5, 0.03), Vector3(x + sx * width / 2, y - fall - 0.24, depth * 0.45), Vector3(x + sx * width / 2, y - fall, depth)], [0.018, 0.016, 0.016], "iron_rust", 4)


## A dormer window in the front or back slope. x along the ridge, t up the slope (0 eave, 1 ridge).
static func _dormer(b: TownBuilding, x: float, t: float, back := false, width := 1.5) -> void:
	var tm := b.tm
	var rise: float = (b.markers._ridge as Vector3).y - b.top_y
	var deep := b.top_hd
	tm.push_at(Vector3.ZERO, 180.0 if back else 0.0)
	var z := deep * (1.0 - t) + 0.35
	var foot := b.top_y + rise * t * 0.8 - 0.35
	var low := maxf(foot, b.top_y + 0.03)      # not down through the ceiling
	var h := 1.75
	var long := deep * 0.75
	var wall: String = b.spec.get("upper", b.spec.get("wall", "plaster"))
	tm.box(Vector3(x, (low + foot + h) / 2, z - long / 2), Vector3(width, foot + h - low, long), wall, Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(x + sx * (width / 2 - 0.05), (low + foot + h) / 2, z + 0.02), Vector3(0.14, foot + h - low, 0.1), "timber", Vector3.ZERO, false)
	tm.box(Vector3(x, foot + h - 0.05, z + 0.02), Vector3(width + 0.1, 0.14, 0.1), "timber", Vector3.ZERO, false)
	tm.box(Vector3(x, foot + 0.55, z + 0.05), Vector3(width, 0.09, 0.2), "timber", Vector3.ZERO, false)
	b.light_window(false)
	tm.box(Vector3(x, foot + 1.12, z + 0.015), Vector3(width - 0.45, 1.0, 0.04), "pane", Vector3.ZERO, false)
	tm.box(Vector3(x, foot + 1.12, z + 0.045), Vector3(0.05, 1.0, 0.03), "timber", Vector3.ZERO, false)
	tm.push_at(Vector3(x, 0, z - long / 2 + 0.1), 90.0)
	tm.gable_roof(Vector3.ZERO, long, width, foot + h, 0.95, b.spec.get("roof", "shingle_red"), 0.24, 0.0, 0.05, 0.1, wall, false)
	tm.pop()
	tm.pop()


## A square buttress leaning on a wall. Call in the wall's frame.
static func _buttress(tm: TownMesh, x: float, h: float, mat: String, out := 0.9, width := 0.7) -> void:
	tm.box(Vector3(x, h * 0.3, out / 2), Vector3(width, h * 0.6, out), mat)
	tm.box(Vector3(x, h * 0.62, out * 0.3), Vector3(width * 0.9, h * 0.5, out * 0.6), mat, Vector3.ZERO, false)
	tm.box(Vector3(x, h * 0.62, out * 0.72), Vector3(width + 0.08, 0.14, out * 0.75), "stone_dark", Vector3(38, 0, 0), false)
	tm.box(Vector3(x, h * 0.88, out * 0.36), Vector3(width, 0.14, out * 0.75), "stone_dark", Vector3(38, 0, 0), false)


static func _post(tm: TownMesh, p: Vector3, h: float, thick := 0.14, solid := false) -> void:
	tm.box(p + Vector3(0, h / 2, 0), Vector3(thick, h, thick), "timber", Vector3.ZERO, solid)


## A lean-to roof on two posts against the yard wall. Yard frame.
static func _lean_to(b: TownBuilding, x: float, width: float, depth: float, high: float, low: float, mat: String) -> void:
	var tm := b.tm
	var ang := rad_to_deg(atan2(high - low, depth))
	var long := sqrt(depth * depth + (high - low) * (high - low)) + 0.5
	tm.box(Vector3(x, (high + low) / 2 + 0.05, depth / 2 + 0.1), Vector3(width + 0.5, 0.14, long), mat, Vector3(ang, 0, 0), false)
	tm.box(Vector3(x, low - 0.12, depth - 0.1), Vector3(width + 0.2, 0.18, 0.18), "timber", Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		_post(tm, Vector3(x + sx * (width / 2 - 0.1), 0, depth - 0.1), low - 0.1, 0.2, true)
		tm.box(Vector3(x + sx * (width / 2 - 0.1), (high + low) / 2 - 0.1, depth / 2), Vector3(0.12, 0.14, long - 0.4), "timber", Vector3(ang, 0, 0), false)


static func _gear(tm: TownMesh, c: Vector3, r: float, teeth: int, mat: String, thick := 0.08) -> void:
	## Upright, facing +Z.
	_hoop(tm, c, r * 0.86, r * 0.12, mat, 2, 5, 20)
	for k in 3:
		tm.box(c, Vector3(r * 1.7, r * 0.13, thick * 0.6), mat, Vector3(0, 0, k * 60.0 + 10.0), false)
	for k in teeth:
		var a := TAU * k / teeth
		tm.box(c + Vector3(cos(a), sin(a), 0) * r, Vector3(r * 0.24, r * 0.16, thick), mat, Vector3(0, 0, rad_to_deg(a)), false)
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), c + Vector3(0, 0, -thick * 0.7)))
	tm.cyl(Vector3.ZERO, r * 0.16, thick * 1.4, mat, 8)
	tm.pop()


## A disc on a wall, facing +Z.
static func _disc(tm: TownMesh, c: Vector3, r: float, thick: float, mat: String, sides := 24) -> void:
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), c))
	tm.cyl(Vector3.ZERO, r, thick, mat, sides)
	tm.pop()


## Where a sign over the door goes: on the wall if there is one above the door,
## else out in front of the eave on an iron bracket.
static func _emblem(b: TownBuilding, up := 1.4) -> Vector3:
	if b.floors > 1:
		return Vector3(b.door_x, b.h1 + up, b.hd + b.jetty + 0.06)
	var c := Vector3(b.door_x, b.top_y - 0.12, b.hd + 0.95)
	for sx: float in [-0.4, 0.4]:
		b.trade.tube([Vector3(c.x + sx, 2.95, b.hd), Vector3(c.x + sx, 2.85, c.z - 0.25), c + Vector3(sx, -0.2, -0.05)], _even(3, 0.028), "iron", 5)
	return c


static func _spin(b: TownBuilding, name: String, at: Vector3, part: TownMesh, speed: Vector3) -> void:
	var n := Node3D.new()
	n.name = name
	n.position = at
	b.node.add_child(n)
	var mi := part.commit(n, name, false)
	if mi:
		mi.visibility_range_end = 200.0
	n.set_meta("town_anim", [speed, 0.0, 0.0, 0.0])   # TownAnim.rescan() picks it up


# ---------------------------------------------------------------- Lantern Way

## Crust & Crumb: a brick oven swelling out of the side wall, a pretzel as big
## as a cartwheel, striped awnings, bread in the window.
static func _baker(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	_yard(b, tm)
	_yard(b, p)
	var x := _along(b, -0.15)
	# (its back stays inside the wall: a stair goes up on the other side of it)
	const S := 0.82
	const Z := 1.22
	tm.lathe(Vector3(x, 0, Z), [Vector2(1.75, 0), Vector2(1.75, 1.0), Vector2(1.85, 1.02), Vector2(1.85, 1.14), Vector2(1.6, 1.16), Vector2(1.55, 1.7), Vector2(1.3, 2.25), Vector2(0.8, 2.65), Vector2(0.4, 2.8), Vector2(0.4, 3.0), Vector2(0, 3.0)].map(func(q: Vector2) -> Vector2: return Vector2(q.x * S, q.y * S)), 18, "brick", Vector3.ZERO, true)
	tm.cyl(Vector3(x, 2.2, Z), 0.33, 3.1, "brick", 9, 0.26)
	tm.cyl(Vector3(x, 5.3, Z), 0.37, 0.14, "stone_dark", 9)
	b.smoke_points.append(tm.xf * Vector3(x, 5.6, Z))
	p.push(Transform3D(Basis.from_scale(Vector3(S, S, S)), Vector3(x * (1.0 - S), 0, Z - 0.75 * S)))
	# its mouth, a stone arch with the fire showing
	p.push_at(Vector3(x, 1.15, 2.3))
	for k in 7:
		var a := PI * k / 6.0
		p.box(Vector3(cos(a) * 0.48, sin(a) * 0.48 + 0.12, 0.02), Vector3(0.22, 0.2, 0.34), "stone_big", Vector3(0, 0, rad_to_deg(a)), false)
	p.box(Vector3(0, 0.24, -0.02), Vector3(0.72, 0.5, 0.14), "coal", Vector3.ZERO, false)
	p.flame(Vector3(0, 0.0, 0.14), 0.75, 0.75)
	p.box(Vector3(0, -0.06, 0.3), Vector3(1.5, 0.1, 0.55), "stone_big", Vector3.ZERO, false)
	for k in 4:
		W.loaf(p, Vector3(-0.55 + k * 0.36, 0.0, 0.36), r.randf_range(-15, 15), 1.3)
	p.pop()
	p.tube([Vector3(x + 1.5, 0.0, 2.35), Vector3(x + 1.75, 2.5, 1.1)], [0.025, 0.025], "wood", 5)   # the peel
	p.box(Vector3(x + 1.77, 2.65, 1.03), Vector3(0.36, 0.5, 0.03), "wood", Vector3(-27, 0, 0), false)
	p.pop()
	tm.pop()
	p.pop()
	# the pretzel, standing on the porch roof
	p.push_at(Vector3(b.door_x, 4.25, b.hd + 1.75))
	var pts := []
	for i in 41:
		var t := float(i) / 40.0
		var a := lerpf(-0.32 * PI, 2.32 * PI, t) - PI * 0.5
		var rr := 0.82
		var q := Vector3(cos(a) * rr * 1.15, sin(a) * rr * -0.9, sin(t * TAU) * 0.07)
		if t < 0.16 or t > 0.84:      # the two ends cross and come down on the ring
			var e := (0.16 - t) / 0.16 if t < 0.16 else (t - 0.84) / 0.16
			q = q.lerp(Vector3(-0.42 if t < 0.5 else 0.42, -0.42, 0.12), e)
		pts.append(q)
	var rs := []
	for i in 41:
		rs.append(0.1 + 0.07 * sin(PI * i / 40.0))
	p.tube(pts, rs, "crust", 9)
	for i in range(5, 37, 2):
		p.blob((pts[i] as Vector3) + Vector3(r.randf_range(-0.05, 0.05), r.randf_range(-0.05, 0.05), 0.15), Vector3(0.028, 0.028, 0.02), "flour", 5, 3)
	p.box(Vector3(0, -0.85, 0), Vector3(1.5, 0.12, 0.16), "timber", Vector3.ZERO, false)
	p.pop()
	# awnings and bread shelves under the front windows
	for sx: float in [-1.0, 1.0]:
		var wx := sx * (b.hw - 1.45)
		p.push_at(Vector3(wx, 0, b.hd + 0.1))
		_awning(p, 3.15, 0, 2.0, 0.85, ["cloth_rust", "cloth_oat"], 0.4)
		p.box(Vector3(0, 0.78, 0.3), Vector3(1.7, 0.07, 0.5), "wood", Vector3(12, 0, 0), false)
		for sy: float in [-0.7, 0.7]:
			p.box(Vector3(sy, 0.38, 0.4), Vector3(0.08, 0.78, 0.08), "wood_dark", Vector3.ZERO, false)
		for k in 5:
			if k % 2:
				W.round_loaf(p, Vector3(-0.64 + k * 0.32, 0.8, 0.32), 1.25)
			else:
				W.loaf(p, Vector3(-0.64 + k * 0.32, 0.8, 0.32), r.randf_range(-10, 10), 1.3)
		p.pop()
	# sheaves of wheat by the porch
	for sx: float in [-1.0, 1.0]:
		_sheaf(p, Vector3(b.door_x + sx * 2.2, 0, b.hd + 1.95), r)


static func _sheaf(p: TownMesh, at: Vector3, r: RandomNumberGenerator) -> void:
	p.lathe(at, [Vector2(0.24, 0), Vector2(0.11, 0.5), Vector2(0.13, 0.62), Vector2(0.32, 1.05), Vector2(0, 1.0)], 9, "straw")
	p.cyl(at + Vector3(0, 0.5, 0), 0.135, 0.1, "rope", 8, -1.0, false, false)
	for k in 12:
		var a := TAU * k / 12.0
		var q := at + Vector3(cos(a) * 0.28, 1.0 + r.randf_range(0.0, 0.15), sin(a) * 0.28)
		p.blob(q, Vector3(0.035, 0.1, 0.035), "cheese", 5, 3)


## Needle & Hem: a reel of thread wound round the turret with the needle still
## through it, and the week's dyeing drying in the yard.
static func _tailor(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var c := Vector3(b._turret_at.x, 0, b._turret_at.y)
	var tr := b._turret_at.z
	var y0 := b.turret_top - 2.7
	var h := 1.9
	tm.cyl(c + Vector3(0, y0 - 0.2, 0), tr + 0.42, 0.2, "wood_dark", 18)
	tm.cyl(c + Vector3(0, y0 + h, 0), tr + 0.42, 0.2, "wood_dark", 18)
	var prof := [Vector2(tr, 0)]
	for k in 13:
		prof.append(Vector2(tr + 0.2 + 0.05 * sin(k * 2.4), (k + 0.15) * h / 13.0))
		prof.append(Vector2(tr + 0.28 + 0.05 * sin(k * 2.4), (k + 0.5) * h / 13.0))
	prof.append(Vector2(tr, h))
	tm.lathe(c + Vector3(0, y0, 0), prof, 18, "rug_red")
	# the needle, slantwise through the thread, and its loose end
	var a0 := c + Vector3(-1.9, y0 - 0.9, tr + 0.5)
	var a1 := c + Vector3(1.6, y0 + 3.0, tr + 0.5)
	p.tube([a0, a0.lerp(a1, 0.12), a0.lerp(a1, 0.8), a1], [0.01, 0.06, 0.08, 0.075], "steel", 7)
	_hoop(p, a1 + (a1 - a0).normalized() * 0.2, 0.17, 0.05, "steel", 2, 5, 12)
	var eye := a1 + (a1 - a0).normalized() * 0.2
	_line(p, c + Vector3(tr * 0.75, y0 + h * 0.85, tr * 0.75), eye, 0.35, "rug_red", 0.035, 10)
	var loose := []
	for k in 13:
		var t := k / 12.0
		loose.append(eye + Vector3(0.3 * sin(t * 7.0) + 0.35 * t, -2.6 * t, 0.12 * sin(t * 5.0)))
	p.tube(loose, _even(13, 0.035), "rug_red", 5)
	# the week's colours hung down the turret, each length with its pole through the hem
	for k in 5:
		var mid_a := deg_to_rad(8.0 + k * 33.0)      # from the street round to the yard side
		var high := y0 - 0.35 - 0.22 * (k % 2)
		var long := 3.0 + 0.55 * ((k * 2) % 3)
		var half := 0.40 / tr
		var flap := k * 1.7
		J.cloth(tm, 18, 9, ["cloth_teal", "cloth_gold", "cloth_crimson", "cloth_blue", "cloth_purple"][k], 0, Vector2(0.80, long), func(u: float, v: float) -> Vector3:
			var a := mid_a - (u - 0.5) * 2.0 * half * (1.0 - 0.10 * v)
			var fall := 0.35 + 0.65 * smoothstep(0.0, 0.5, v)
			var rr := tr + 0.10 + 0.10 * v * v + fall * (0.040 * sin(u * 15.0 + flap + 0.6 * v) + 0.022 * sin(u * 31.0 + flap * 2.0))
			return c + Vector3(cos(a) * rr, high - long * v - 0.05 * sin(u * PI) * v, sin(a) * rr))
		var bar := []
		for q in 5:
			var a := mid_a + (q / 4.0 - 0.5) * 2.4 * half
			bar.append(c + Vector3(cos(a) * (tr + 0.08), high + 0.02, sin(a) * (tr + 0.08)))
		tm.tube(bar, _even(5, 0.035), "timber_old", 6)
	_tailor_front(b, r)
	# the great shears on the upper wall, and a quilt airing out of the window
	var wall := b.hd + b.jetty
	var pin := Vector3(b.door_x + 0.15, 4.70, wall + 0.12)
	for s: float in [-1.0, 1.0]:
		var way := Vector3(sin(0.30) * s, cos(0.30), 0)
		var over := Vector3(way.y, -way.x, 0)
		p.tube([pin - way * 0.15, pin + way * 0.10, pin + way * 0.55, pin + way * 1.05], [0.07, 0.085, 0.06, 0.012], "steel", 6)
		p.tube([pin, pin - way * 0.30, pin - way * 0.42 - over * s * 0.03], [0.06, 0.045, 0.04], "brass", 7)
		_hoop(p, pin - way * 0.62 - over * s * 0.05, 0.20, 0.042, "brass", 2, 6, 16)
	_disc(p, pin + Vector3(0, 0, 0.05), 0.07, 0.05, "brass", 12)
	# the dye yard behind the turret
	p.push_at(Vector3(-b.hw, 0, 0), -90.0)
	tm.push_at(Vector3(-b.hw, 0, 0), -90.0)
	for k in 3:
		var at := Vector3(-b.hd + 0.95 + k * 1.35, 0, 0.95 + 0.25 * (k % 2))
		tm.lathe(at, [Vector2(0.5, 0), Vector2(0.58, 0.62), Vector2(0.52, 0.62), Vector2(0.5, 0.5), Vector2(0, 0.5)], 12, "wood", Vector3.ZERO, true)
		p.cyl(at + Vector3(0, 0.5, 0), 0.5, 0.03, DYES[k], 12)
		_hoop(p, at + Vector3(0, 0.18, 0), 0.54, 0.02, "iron", 1, 4, 14)
		_hoop(p, at + Vector3(0, 0.5, 0), 0.575, 0.02, "iron", 1, 4, 14)
		p.tube([at + Vector3(0.1, 0.4, 0), at + Vector3(0.5, 1.4, 0.1)], [0.025, 0.02], "wood", 5)
	for z: float in [1.95, 2.75]:
		for x: float in [-b.hd + 0.1, b.hd - 2.3]:
			_post(tm, Vector3(x, 0, z), 2.7, 0.12, z < 2.0)
		var l := _line(p, Vector3(-b.hd + 0.1, 2.6, z), Vector3(b.hd - 2.3, 2.6, z), 0.12)
		for k in 4:
			_hung(p, _on_line(l, 0.05 + k * 0.24), _on_line(l, 0.23 + k * 0.24), r.randf_range(1.3, 1.9), DYES[(k + (0 if z < 2.0 else 3)) % DYES.size()], r)
	p.pop()
	tm.pop()
	# buttons down the front corner, and a bolt of cloth over the door
	p.push_at(Vector3(b.door_x, 0, b.hd))
	_awning(p, 3.55, 0, 2.9, 1.1, ["cloth_slate", "cloth_oat"], 0.45)
	p.pop()
	for k in 5:
		var q := Vector3(b.hw + 0.02 - 0.32, 0.85 + k * 0.6, b.hd + 0.06)
		_disc(p, q, 0.19, 0.06, ["brass", "cloth_rose", "bone", "cloth_teal", "brass"][k], 14)
		for h2 in 4:
			var ha := TAU * h2 / 4.0 + 0.78
			p.blob(q + Vector3(cos(ha) * 0.06, sin(ha) * 0.06, 0.065), Vector3(0.02, 0.02, 0.01), "coal", 5, 2)


## Before the door of Needle & Hem: rolls of cloth in a cask, folded wool on a table under the
## window, a cloak on a figure, a pack and a pair of straps on the wall.
static func _tailor_front(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var p := b.trade
	var out := b.hd + 0.55
	_trodden(p, b, r)
	var cask := Vector3(b.door_x - 1.25, 0, out)
	TownFurniture.barrel(p, cask)
	for k in 6:
		var a := TAU * k / 6.0 + 0.4
		var lean := Vector3(cos(a), 0, sin(a))
		p.tube([cask + lean * 0.10 + Vector3(0, 0.6, 0), cask + lean * (0.18 + 0.04 * (k % 2)) + Vector3(0, 1.45 + 0.13 * (k % 3), 0)], [0.075, 0.075], ["cloth_crimson", "cloth_teal", "cloth_gold", "cloth_blue", "cloth_rose", "cloth_moss"][k], 9)
		p.tube([cask + lean * (0.18 + 0.04 * (k % 2)) + Vector3(0, 1.44 + 0.13 * (k % 3), 0), cask + lean * (0.184 + 0.04 * (k % 2)) + Vector3(0, 1.47 + 0.13 * (k % 3), 0)], [0.022, 0.022], "wood", 6)
	var at := Vector3(b.door_x + 2.15, 0, out + 0.05)
	_wares_table(p, at, r, 1.7)
	for k in 4:      # piles, each of another height
		for j in 3 + (k * 2) % 3:
			p.box(at + Vector3(-0.60 + k * 0.38 + r.randf_range(-0.012, 0.012), 0.862 + j * 0.062, r.randf_range(-0.02, 0.02)), Vector3(0.30, 0.056, 0.36), ["cloth_blue", "cloth_cream", "cloth_crimson", "cloth_gold", "cloth_teal", "cloth_oat"][(k + j * 2) % 6], Vector3(0, r.randf_range(-4, 4), 0), false)
	J.cloth(p, 7, 7, "cloth_crimson", 0, Vector2(0.5, 0.9), func(u: float, v: float) -> Vector3:
		return at + Vector3(0.50 + (u - 0.5) * 0.46, 0.845 - maxf(v - 0.35, 0.0) * 0.80, 0.02 + minf(v, 0.35) * 0.98 + 0.03 * sin(u * 9.0) * maxf(v - 0.35, 0.0)))
	# the cloak: a figure on one leg, wool falling from its shoulders
	var f := Vector3(b.door_x + 3.45, 0, out + 0.10)
	p.tube([f, f + Vector3(0, 1.0, 0)], [0.04, 0.03], "timber_old", 7)
	p.cyl(f, 0.24, 0.05, "wood_dark", 12)
	p.lathe(f + Vector3(0, 0.95, 0), [Vector2(0.0, 0.0), Vector2(0.15, 0.02), Vector2(0.13, 0.2), Vector2(0.17, 0.42), Vector2(0.16, 0.5), Vector2(0.06, 0.58), Vector2(0.055, 0.68), Vector2(0.0, 0.70)], 14, "cloth_oat")
	J.cloth(p, 26, 9, "cloth_green", 0, Vector2(2.0, 1.4), func(u: float, v: float) -> Vector3:
		var a := lerpf(0.45, TAU - 0.45, u)
		var rr := lerpf(0.10, 0.215, smoothstep(0.0, 0.14, v)) + 0.17 * v + (0.012 + 0.035 * v) * sin(a * 9.0)
		return f + Vector3(sin(a) * rr, 1.54 - 1.30 * v - 0.05 * smoothstep(0.0, 0.14, v), cos(a) * rr * 0.86))
	p.blob(f + Vector3(0, 1.47, 0.13), Vector3(0.03, 0.03, 0.015), "brass", 7, 4)


## Moss & Wildflower: Lily's house stays as Noah shaped it. Only a garland of
## wildflowers over the door and along the jetty, and a few mushrooms.
static func _herbalist(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var p := b.trade
	for k in 22:
		var t := k / 21.0
		var x := lerpf(-b.hw + 0.2, b.hw - 0.2, t)
		var y := b.h1 + 0.02 - 0.22 * absf(sin(t * PI * 4.0))
		p.herb("ivy", Vector3(x, y, b.hd + b.jetty + 0.06), r.randf_range(0.55, 0.8), 0.0)
		if k % 2 == 0:
			p.herb("flowers", Vector3(x, y - 0.08, b.hd + b.jetty + 0.1), r.randf_range(0.55, 0.75), r.randf() * TAU, p.Herbs.petal(r))


## Inkwell & Quill: stepped gables like a shelf of books, an open book over the
## door, and a quill taller than a man in the inkwell on the roof.
static func _scribe(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	_stepped_gable(b, "brick")
	# an open book of lime wood, hung in the smith's hoop over the way in
	var c := Art.sign_arm(p, Vector3(b.door_x - 1.5, 3.75, b.hd + b.jetty), 0.95, 0.42)
	_hoop(p, c, 0.42, 0.024, "iron_rust", 0, 6, 20)
	p.push_at(c + Vector3(0, -0.12, 0), 90.0)
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			J.sheet(p, 5, 1, "wood" if k else "leather_dark", Vector3.BACK, Vector2(0.3, 0.4), func(u: float, v: float) -> Vector3:
				return Vector3(sx * u * (0.33 - 0.015 * k), 0.14 * sin(u * PI * 0.8) - 0.17 + (0.37 - 0.02 * k) * v, 0.012 * k), true)
	p.pop()
	# what turns on the gable with the wind is a quill
	var ry: float = (b.markers._ridge as Vector3).y
	var at := Vector3(0, ry + 0.72, b.top_hd - 0.1)
	tm.lathe(at, [Vector2(0.19, 0), Vector2(0.23, 0.12), Vector2(0.17, 0.26), Vector2(0.08, 0.32), Vector2(0.11, 0.4), Vector2(0, 0.38)], 9, "ancient_smooth")
	tm.tube([at + Vector3(0, 0.3, 0), at + Vector3(0, 1.25, 0)], [0.022, 0.014], "iron_rust", 5)
	_feather(tm, at + Vector3(-0.62, 0.98, 0), Vector3(1.35, 0.42, 0.0), 0.17, "verdigris")
	# an oriel full of books on each side of the door
	for sx: float in [-1.0, 1.0]:
		var x := sx * (b.hw - 1.35)
		b.light_window(true)
		tm.box(Vector3(x, 1.75, b.hd + 0.32), Vector3(1.6, 1.6, 0.6), "pane", Vector3.ZERO, false)
		for ex: float in [-0.8, 0.0, 0.8]:
			tm.box(Vector3(x + ex, 1.75, b.hd + 0.62), Vector3(0.1, 1.7, 0.1), "timber", Vector3.ZERO, false)
		for ey: float in [0.92, 1.8, 2.58]:
			tm.box(Vector3(x, ey, b.hd + 0.36), Vector3(1.75, 0.1, 0.72), "timber", Vector3.ZERO, false)
		tm.box(Vector3(x, 2.8, b.hd + 0.36), Vector3(1.95, 0.1, 0.95), b.spec.roof, Vector3(24, 0, 0), false)
		tm.lathe(Vector3(x, 0.3, b.hd + 0.1), [Vector2(0.1, 0), Vector2(0.55, 0.58), Vector2(0, 0.58)], 8, "timber")
		var bx := x - 0.68
		while bx < x + 0.62:
			var bw := r.randf_range(0.07, 0.13)
			var bh := r.randf_range(0.42, 0.62)
			p.box(Vector3(bx + bw / 2, 0.99 + bh / 2, b.hd + 0.64), Vector3(bw, bh, 0.05), ["book_red", "book_blue", "book_green", "leather"][r.randi() % 4], Vector3(0, 0, r.randf_range(-4, 4)), false)
			bx += bw + 0.015
	# stacked books either side of the step, for people to sit on
	for sx: float in [-1.0, 1.0]:
		_zoom(p, Vector3(b.door_x + sx * 1.35, 0.02, b.hd + 0.62), 0, 2.4)
		W.book_stack(p, Vector3.ZERO, r, 4)
		_unzoom(p)


## Brick steps climbing the front and back gables (the roof's ridge runs front to back).
static func _stepped_gable(b: TownBuilding, mat: String) -> void:
	var tm := b.tm
	var ry: float = (b.markers._ridge as Vector3).y
	var n := 5
	for sz: float in [-1.0, 1.0]:
		for k in n:
			var t0 := float(k) / n
			var half := (b.top_hw + 0.62) * (1.0 - t0) + 0.38
			var y0 := lerpf(b.top_y - 0.35, ry, t0)
			var y1 := lerpf(b.top_y - 0.35, ry, float(k + 1) / n) + 0.42
			tm.box(Vector3(0, (y0 + y1) / 2, sz * (b.top_hd + 0.02)), Vector3(half * 2, y1 - y0, 0.42), mat, Vector3.ZERO, false)
			for sx: float in [-1.0, 1.0]:
				tm.box(Vector3(sx * (half - 0.28), y1 + 0.05, sz * (b.top_hd + 0.02)), Vector3(0.72, 0.13, 0.56), "stone_warm", Vector3.ZERO, false)
		tm.push_at(Vector3(0, 0, sz * (b.top_hd + 0.24)), 0.0 if sz > 0 else 180.0)
		var wy := b.top_y + (ry - b.top_y) * 0.36
		b.light_window(false)
		tm.box(Vector3(0, wy, 0.02), Vector3(0.95, 1.2, 0.05), "pane", Vector3.ZERO, false)
		tm.box(Vector3(0, wy, 0.05), Vector3(0.06, 1.2, 0.04), "timber", Vector3.ZERO, false)
		for sx: float in [-1.0, 1.0]:
			tm.box(Vector3(sx * 0.53, wy, 0.04), Vector3(0.13, 1.3, 0.1), "stone_warm", Vector3.ZERO, false)
		tm.box(Vector3(0, wy + 0.7, 0.04), Vector3(1.3, 0.2, 0.12), "stone_warm", Vector3.ZERO, false)
		tm.box(Vector3(0, wy - 0.68, 0.06), Vector3(1.3, 0.12, 0.2), "stone_warm", Vector3.ZERO, false)
		tm.pop()


## A great feather rooted at `foot`, curving along `reach`.
static func _feather(tm: TownMesh, foot: Vector3, reach: Vector3, wide: float, mat: String) -> void:
	var n := 14
	var side := Vector3(reach.y, -reach.x, 0).normalized()
	var pts := []
	for i in n + 1:
		var t := float(i) / n
		pts.append(foot + reach * t + side * sin(t * PI) * -0.22 * reach.length() * 0.5)
	var rs := []
	for i in n + 1:
		rs.append(lerpf(0.05, 0.012, float(i) / n))
	tm.tube(pts, rs, "bone", 5)
	for i in range(3, n):
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		for s: float in [-1.0, 1.0]:
			var w0 := wide * sin(PI * pow((t0 - 0.18) / 0.82, 0.7)) * (1.0 if s > 0 else 0.7)
			var w1 := wide * sin(PI * pow((t1 - 0.18) / 0.82, 0.7)) * (1.0 if s > 0 else 0.7)
			var lift := reach.normalized() * 0.16
			for f: float in [-1.0, 1.0]:
				var nn := Vector3(side.x * s * 0.35, 0, f).normalized()
				tm.quad(pts[i], pts[i + 1], (pts[i + 1] as Vector3) + side * s * w1 + lift + Vector3(0, 0, 0.0), (pts[i] as Vector3) + side * s * w0 * 0.93 + lift, mat, [], [nn, nn, nn, nn])


## Grey Goose: a longbow the width of the gable, drawn, and butts in the yard.
static func _fletcher(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	# the butts, shot full, and barrels of arrows
	_yard(b, p)
	for k in 2:
		var x := _along(b, -0.6 + k * 1.0)
		_zoom(p, Vector3(x, 0, 1.1), r.randf_range(-6, 6), 1.45)
		W.target_butt(p, Vector3.ZERO, 0, r)
		_unzoom(p)
		for j in 3:
			W.arrow(p, Vector3(x + r.randf_range(-0.4, 0.4), 1.35 + r.randf_range(-0.35, 0.35), 2.0), Vector3(0, -0.08, -1).normalized(), 0.8, "feather_red" if j == 0 else "feather")
	p.pop()
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(sx * (b.hw - 0.42), 0, b.hd + 0.75)
		F.barrel(p, at)
		_zoom(p, at + Vector3(0, 0.75, 0), 0, 1.5)
		W.arrow_sheaf(p, Vector3.ZERO, r, 12, "feather" if sx < 0 else "feather_red")
		_unzoom(p)
	preload("res://scripts/outpost/stores/goose_yard.gd").shopfront(p, b.hd, r)
	_trodden(p, b, r)
	# goose feathers strung along the eave
	var l := _line(p, Vector3(-b.hw + 0.2, b.h1 - 0.35, b.hd + 0.12), Vector3(-1.7, b.h1 - 0.35, b.hd + 0.12), 0.1)
	for k in 7:
		var q := _on_line(l, (k + 0.5) / 7.0)
		p.push_at(q)
		_feather(p, Vector3(0, 0, 0), Vector3(r.randf_range(-0.1, 0.1), -0.5, 0), 0.08, ["feather", "feather_dark", "feather"][k % 3])
		p.pop()


# ---------------------------------------------------------------- the plaza

## The Loot Exchange: a counting house with a columned front, a pediment with
## a coin in it, and the scales over everything.
static func _exchange(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var out := 2.6
	var half := 3.7
	var top := 4.7
	var x0 := b.door_x
	for k in 4:
		var x := x0 + (-1.0 + k * 2.0 / 3.0) * (half - 0.4)
		tm.box(Vector3(x, 0.18, b.hd + out - 0.4), Vector3(0.95, 0.36, 0.95), "stone_big")
		tm.lathe(Vector3(x, 0.36, b.hd + out - 0.4), [Vector2(0.42, 0), Vector2(0.42, 0.12), Vector2(0.34, 0.2), Vector2(0.36, 1.4), Vector2(0.3, top - 1.0), Vector2(0.42, top - 0.75), Vector2(0.46, top - 0.6), Vector2(0, top - 0.6)], 14, "stone_warm", Vector3.ZERO, true)
		tm.box(Vector3(x, top - 0.15, b.hd + out - 0.4), Vector3(1.0, 0.24, 1.0), "stone_big", Vector3.ZERO, false)
	tm.box(Vector3(x0, top + 0.28, b.hd + out / 2), Vector3(half * 2 + 0.5, 0.62, out + 0.5), "stone_warm")
	for k in 9:      # bosses along the frieze, a mason's idea of fruit and flowers
		var bx := x0 + (k - 4) * 0.84
		tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(bx, top + 0.28, b.hd + out + 0.23)))
		tm.lathe(Vector3.ZERO, [Vector2(0.2, 0), Vector2(0.21, 0.05), Vector2(0.15, 0.06), Vector2(0.13, 0.1), Vector2(0.05, 0.13), Vector2(0, 0.13)] if k % 2 else [Vector2(0.16, 0), Vector2(0.17, 0.07), Vector2(0.08, 0.15), Vector2(0, 0.16)], 10, "ancient_smooth")
		tm.pop()
	# pediment
	var y := top + 0.6
	var rise := 1.9
	var fz := b.hd + out + 0.2
	tm.push_at(Vector3(x0, 0, b.hd + out / 2 - 0.4), 90.0)
	tm.gable_roof(Vector3.ZERO, out + 1.3, half * 2 + 0.3, y, rise / (half + 0.15), b.spec.roof, 0.2, 0.0, 0.0, 0.2, "stone_warm", false)
	tm.pop()
	# scales carved in the gable, a wreath of laurel round them
	var mid := Vector3(x0, y + 0.72, fz + 0.02)
	for k in 22:
		var a := TAU * (k + 0.5) / 22.0
		var d := Vector3(cos(a), sin(a), 0)
		var along := Vector3(-d.y, d.x, 0) * (1.0 if d.x > 0.0 else -1.0)
		p.tube([mid + d * 0.55, mid + d * 0.6 + along * 0.09 + Vector3(0, 0, 0.05), mid + d * 0.62 + along * 0.19], [0.02, 0.042, 0.006], "ancient_smooth", 5)
	_hoop(p, mid, 0.55, 0.03, "ancient_smooth", 2, 5, 22)
	p.tube([mid + Vector3(0, -0.34, 0.02), mid + Vector3(0, 0.3, 0.04)], [0.034, 0.026], "verdigris", 6)
	p.tube([mid + Vector3(-0.33, 0.16, 0.04), mid + Vector3(0, 0.27, 0.05), mid + Vector3(0.33, 0.2, 0.04)], [0.016, 0.028, 0.016], "verdigris", 5)
	for sx: float in [-1.0, 1.0]:
		var pan := mid + Vector3(sx * 0.33, -0.12 + 0.02 * sx, 0.05)
		for e: float in [-0.11, 0.11]:
			p.tube([mid + Vector3(sx * 0.33, 0.18 + 0.02 * sx, 0.04), pan + Vector3(e, 0, 0)], [0.007, 0.007], "verdigris", 3)
		p.lathe(pan - Vector3(0, 0.06, 0), [Vector2(0, 0), Vector2(0.08, 0.01), Vector2(0.13, 0.06), Vector2(0.11, 0.05), Vector2(0, 0.02)], 9, "verdigris")
	# an old griffin keeps watch on the peak
	Art._beast_head(tm, Transform3D(Basis(), Vector3(x0, y + rise + 0.05, b.hd + out - 0.35)), 1.15, "ancient_smooth", 1)
	# what came in today, chained by the columns
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(x0 + sx * (half + 0.9), 0, b.hd + 0.9)
		F.crate(p, at, 0.8, r.randf_range(-10, 10))
		F.crate(p, at + Vector3(sx * 0.9, 0, 0.1), 0.7, r.randf_range(-10, 10))
		W.strongbox(p, at + Vector3(0.1, 0.8, 0), r.randf_range(-12, 12), 1.4)
		W.round_shield(p, at + Vector3(-sx * 0.1, 0.45, 0.62), 0, "shutter_clay" if sx < 0 else "shutter_slate", 0.42, -14)


## The Last Hearth: windows lit in the roof for whoever is still out there,
## a balcony of airing quilts, and a chimney you can see from the Wall.
static func _inn(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	for k in 3:
		_dormer(b, (k - 1) * 4.2 + 0.5, 0.18, false, 1.7)
		if k != 1:
			_dormer(b, (k - 1) * 4.2, 0.18, true, 1.7)
	# the balcony along the first floor
	var y := b.h1 + 0.12
	var z0 := b.hd + b.jetty
	var x0 := -b.hw + 1.7
	var x1 := b.hw + 0.3
	var out := 1.15
	tm.box(Vector3((x0 + x1) / 2, y, z0 + out / 2), Vector3(x1 - x0, 0.14, out), "timber")
	tm.box(Vector3((x0 + x1) / 2, y + 1.0, z0 + out - 0.06), Vector3(x1 - x0, 0.1, 0.12), "timber", Vector3.ZERO, false)
	var x := x0
	while x <= x1 + 0.01:
		_post(tm, Vector3(x, y, z0 + out - 0.06), 1.05, 0.12)
		x += (x1 - x0) / 6.0
	x = x0 + 0.2
	while x < x1:
		p.box(Vector3(x, y + 0.5, z0 + out - 0.06), Vector3(0.05, 0.95, 0.05), "timber", Vector3.ZERO, false)
		x += 0.24
	for k in 5:
		var bx := lerpf(x0 + 0.4, x1 - 0.4, k / 4.0)
		tm.box(Vector3(bx, y - 0.45, z0 + 0.35), Vector3(0.13, 1.15, 0.13), "timber", Vector3(42, 0, 0), false)
	for k in 3:
		var qx: float = [x0 + 1.5, x0 + 5.6, x1 - 2.6][k]
		var a := Vector3(qx, y + 1.08, z0 + out + 0.03)
		_hung(p, a, a + Vector3(1.4, 0, 0), 1.0, ["cloth_slate", "cloth_oat", "cloth_rust"][k], r)
	# lanterns along the balcony's foot, one for each room
	for k in 7:
		F.lantern(p, Vector3(lerpf(x0 + 0.5, x1 - 0.5, k / 6.0), y - 0.2, z0 + out + 0.02), "lantern", 1.1)
	# the hearth's own fire showing at the chimney's crown, and a flame of iron on it
	for q: Vector3 in b.smoke_points:
		p.flame(q + Vector3(0, -0.35, 0), 1.1, 1.3)
	# somewhere to sit outside
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(b.door_x + sx * 4.2, 0, b.hd + 1.7)
		if sx < 0 and at.x < -b.hw + 2.4:
			at.x = -b.hw + 2.9
		F.barrel(p, at)
		W.tankard(p, at + Vector3(0.12, 0.95, 0.1), 40)
		W.candle(p, at + Vector3(-0.12, 0.95, 0))
		F.stool(p, at + Vector3(0.9, 0, 0.1))
		F.stool(p, at + Vector3(-0.8, 0, 0.35))


## Vell the Runesmith: no hat on the tower. A shard of the Wall hangs there
## instead, with rings of runes turning round it.
static func _runesmith(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var c := Vector3(b._turret_at.x, 0, b._turret_at.y)
	var tr := b._turret_at.z
	var y := b.turret_top
	# claws of stone round an open top
	tm.cyl(c + Vector3(0, y, 0), tr + 0.35, 0.3, "stone_dark", 16)
	for k in 6:
		var a := TAU * k / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([c + d * (tr + 0.1) + Vector3(0, y + 0.1, 0), c + d * (tr + 0.45) + Vector3(0, y + 1.1, 0), c + d * (tr + 0.2) + Vector3(0, y + 2.2, 0), c + d * (tr - 0.45) + Vector3(0, y + 3.0, 0)], [0.32, 0.26, 0.17, 0.03], "stone_dark", 6)
	# (raw as it came out of the rock: seven long faces, a broken tip)
	var shard := TownMesh.new()
	_raw_shard(shard, Vector3(0, -1.5, 0), 0.52, 3.1, r)
	for k in 4:
		var a := TAU * k / 4.0 + 0.5
		_raw_shard(shard, Vector3(cos(a) * 0.8, -1.0 + 0.3 * k, sin(a) * 0.8), 0.1, r.randf_range(0.4, 0.8), r)
	_spin(b, "Shard", c + Vector3(0, y + 2.1, 0), shard, Vector3(0, 0.35, 0))
	var ring := TownMesh.new()
	_hoop(ring, Vector3.ZERO, tr + 0.95, 0.06, "verdigris", 1, 6, 28)
	for k in 12:
		var a := TAU * k / 12.0
		ring.box(Vector3(cos(a), 0, sin(a)) * (tr + 0.95), Vector3(0.12, 0.36 + 0.14 * r.randf(), 0.26), "stone_dark", Vector3(r.randf_range(-6, 6), -rad_to_deg(a), 0), false)
		ring.box(Vector3(cos(a), 0, sin(a)) * (tr + 1.02), Vector3(0.04, 0.2, 0.035), "rune_old", Vector3(0, -rad_to_deg(a), 20 if k % 2 else -20), false)
	_spin(b, "RuneRing", c + Vector3(0, y + 1.7, 0), ring, Vector3(0, -0.5, 0))
	b.lights.append([c + Vector3(0, y + 2.0, 0), Color(0.62, 0.78, 0.86), 0.8, 9.0])
	# runes winding up the tower
	for k in 26:
		var t := k / 25.0
		var a := t * TAU * 1.6 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var q := c + d * (lerpf(tr, tr * 0.95, t) + 0.02) + Vector3(0, lerpf(1.0, y - 0.9, t), 0)
		if absf(q.x) < b.hw + b.jetty and q.z < b.hd + b.jetty:
			continue
		p.push_at(q, rad_to_deg(atan2(d.x, d.z)))
		_rune(p, Vector3.ZERO, r, 0.42)
		p.pop()
	# standing stones by the door, each with its rune
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(b.door_x + sx * 1.75, 0, b.hd + 1.5)
		if absf(at.x - c.x) < tr + 0.5:
			continue
		Stones.block(tm, at + Vector3(0, 0.95, 0), Vector3(0.72, 2.0, 0.42), "stone_dark_cut", Vector3(r.randf_range(-3, 3), sx * -14, sx * 3), 5, 0.06, 0.25)
		p.push_at(at + Vector3(0, 0, 0.23), sx * -14)
		_rune(p, Vector3(0, 1.2, 0.02), r, 0.6)
		_rune(p, Vector3(0, 0.55, 0.02), r, 0.4)
		p.pop()
	_yard_crystals(b, p, r)
	_runesmith_front(b, r)


## What stands and hangs before Vell's door: a slate with one great rune on an iron arm, uncut
## staffs in a cask, a table of stones, crystals pushing up beside the slabs, charms under the jetty.
static func _runesmith_front(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var out := b.hd + b.jetty
	var hang := Vector3(b.door_x - 1.95, 2.55, out + 0.75)
	tm.tube([hang + Vector3(0, 1.15, -0.75), hang + Vector3(0, 1.20, -0.2), hang + Vector3(0, 1.12, 0.5)], [0.04, 0.034, 0.02], "iron", 7)
	tm.tube([hang + Vector3(0, 0.55, -0.75), hang + Vector3(0, 0.72, -0.4), hang + Vector3(0, 1.14, -0.1)], [0.02, 0.02, 0.02], "iron", 6)
	for s: float in [-0.26, 0.26]:
		tm.tube([hang + Vector3(0, 1.14, s), hang + Vector3(0, 0.60, s)], [0.013, 0.013], "iron", 5)
	# the slate is a thick disc, a rune of light let into both faces, a rim of verdigris
	tm.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), hang))
	tm.cyl(Vector3(0, -0.05, 0), 0.60, 0.10, "stone_dark", 22)
	tm.pop()
	tm.push(Transform3D(Basis(Vector3.UP, PI * 0.5), hang))
	_ring_flat(tm, 0.60, 0.045, "verdigris")
	tm.pop()
	for s: float in [-1.0, 1.0]:
		p.push(Transform3D(Basis(Vector3.UP, s * PI * 0.5), hang + Vector3(s * 0.062, 0, 0)))
		p.box(Vector3.ZERO, Vector3(0.075, 0.82, 0.03), "rune_old", Vector3.ZERO, false)
		for q: float in [-1.0, 1.0]:
			p.box(Vector3(q * 0.15, 0.24, 0), Vector3(0.065, 0.40, 0.03), "rune_old", Vector3(0, 0, q * 48.0), false)
			p.box(Vector3(q * 0.15, -0.24, 0), Vector3(0.065, 0.40, 0.03), "rune_old", Vector3(0, 0, -q * 48.0), false)
		p.pop()
	_raw_shard(tm, hang + Vector3(0, -0.62, 0), 0.09, -0.5, r)
	b.lights.append([hang + Vector3(0.7, 0.0, 0.3), Color(0.55, 0.74, 1.0), 0.5, 4.5])
	# staffs still in their bark
	var cask := Vector3(b.door_x - 3.15, 0, out + 0.12)
	TownFurniture.barrel(p, cask)
	for k in 7:
		var a := TAU * k / 7.0 + r.randf() * 0.5
		var lean := Vector3(cos(a), 0, sin(a))
		p.tube([cask + lean * 0.06 + Vector3(0, 0.75, 0), cask + lean * 0.16 + Vector3(0, 1.35, 0), cask + lean * r.randf_range(0.2, 0.34) + Vector3(0, r.randf_range(1.75, 2.15), 0)], [0.026, 0.022, 0.016], ["timber_old", "wood_dark", "timber"][k % 3], 6)
	# a table with what the miners brought today
	var at := Vector3(b.door_x - 4.45, 0, out + 0.20)
	_wares_table(p, at, r, 1.5)
	for k in 4:
		W.crystal_cluster(p, at + Vector3(-0.54 + k * 0.36, 0.83, r.randf_range(-0.12, 0.12)), r, r.randf_range(0.42, 0.7), ["gem_clear", "crystal"][k % 2])
	# crystals that came up by themselves where the slabs lie
	for e: Array in [[-1.15, 2.7, 0.8], [1.25, 3.3, 0.65], [-1.35, 4.3, 0.5]]:
		_raw_cluster(tm, Vector3(b.door_x + e[0], -0.05, b.hd + e[1]), e[2], r)
	_trodden(p, b, r)
	# charms on cords under the jetty
	for k in 6:
		var from := Vector3(b.door_x - 4.0 + k * 1.05 + r.randf_range(-0.15, 0.15), b.h1 - 0.28, out - 0.05)
		if absf(from.x - hang.x) < 0.35 or absf(from.x - b.door_x) < 0.3:
			continue
		var long := r.randf_range(0.35, 0.7)
		p.tube([from, from - Vector3(0, long, 0)], [0.006, 0.006], "timber_old", 4)
		if k % 2:
			_raw_shard(p, from - Vector3(0, long, 0), 0.045, -0.26, r)
		else:
			p.push(Transform3D(Basis(Vector3.UP, r.randf_range(-0.5, 0.5)), from - Vector3(0, long + 0.15, 0)))
			_ring_flat(p, 0.15, 0.016, "timber_old")
			for q in 4:
				p.box(Vector3.ZERO, Vector3(0.008, 0.29, 0.008), "cloth_cream", Vector3(0, 0, 45.0 * q), false)
			p.pop()


## A hoop standing in XY.
static func _ring_flat(tm: TownMesh, rad: float, thick: float, mat: String) -> void:
	var pts := []
	var radii := []
	for k in 25:
		pts.append(Vector3(cos(TAU * k / 24.0), sin(TAU * k / 24.0), 0) * rad)
		radii.append(thick)
	tm.tube(pts, radii, mat, 6)


static func _raw_cluster(tm: TownMesh, at: Vector3, s: float, r: RandomNumberGenerator) -> void:
	for k in 5:
		var a := TAU * k / 5.0 + r.randf() * 0.6
		var lean := Vector3(cos(a), 0, sin(a))
		tm.push(Transform3D(Basis(Vector3.UP.cross(lean).normalized(), 0.0 if k == 0 else r.randf_range(0.25, 0.6)), at + (Vector3.ZERO if k == 0 else lean * 0.10 * s)))
		_raw_shard(tm, Vector3.ZERO, 0.10 * s * (1.0 if k == 0 else r.randf_range(0.5, 0.8)), 0.95 * s * (1.0 if k == 0 else r.randf_range(0.4, 0.75)), r)
		tm.pop()


## One long crystal as the miners find them: uneven faces, a tip that broke once.
static func _raw_shard(tm: TownMesh, foot: Vector3, rad: float, long: float, r: RandomNumberGenerator) -> void:
	const N := 7
	var ring := [[], [], []]
	for k in N:
		var a := TAU * (k + r.randf_range(-0.25, 0.25)) / N
		var w := rad * r.randf_range(0.75, 1.1)
		ring[0].append(foot + Vector3(cos(a) * w * 0.8, long * r.randf_range(0.14, 0.26), sin(a) * w * 0.8))
		ring[1].append(foot + Vector3(cos(a) * w, long * r.randf_range(0.42, 0.56), sin(a) * w))
		ring[2].append(foot + Vector3(cos(a) * w * 0.82, long * r.randf_range(0.7, 0.84), sin(a) * w * 0.82))
	var tip := foot + Vector3(rad * r.randf_range(-0.4, 0.4), long, rad * r.randf_range(-0.4, 0.4))
	for k in N:
		var j := (k + 1) % N
		var m := "gem_clear"
		tm.tri(foot, ring[0][k], ring[0][j], m)
		tm.quad(ring[0][j], ring[0][k], ring[1][k], ring[1][j], m)
		tm.quad(ring[1][j], ring[1][k], ring[2][k], ring[2][j], m)
		tm.tri(ring[2][j], ring[2][k], tip, m)


static func _yard_crystals(b: TownBuilding, p: TownMesh, r: RandomNumberGenerator) -> void:
	for k in 3:
		_zoom(p, Vector3(-b.hw - 0.75, 0, -b.hd + 1.2 + k * 2.1), 0, r.randf_range(2.6, 4.2))
		W.crystal_cluster(p, Vector3.ZERO, r, 1.0, "gem_clear")
		_unzoom(p)


## Two to four strokes of light.
static func _rune(p: TownMesh, c: Vector3, r: RandomNumberGenerator, s: float, mat := "rune_old") -> void:
	p.box(c, Vector3(0.06, 1.0, 0.03) * Vector3(s, s, 1), mat, Vector3.ZERO, false)
	for k in r.randi_range(1, 3):
		var side := 1.0 if r.randf() < 0.5 else -1.0
		p.box(c + Vector3(side * 0.16, r.randf_range(-0.35, 0.35), 0) * s, Vector3(0.05 * s, 0.46 * s, 0.03), mat, Vector3(0, 0, side * r.randf_range(35, 60)), false)


# ---------------------------------------------------------------- the working quarter

## Emberforge: a soot-black stack with fire in its mouth and an open forge
## shed where Holt works in the weather. The sign on the ridge is an anvil.
static func _smith(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	# the great stack, with iron bands and a crown of fire
	var side := signf(b._stack_at.x)
	var at := Vector3(b._stack_at.x, 0, b._stack_at.y)
	var ry: float = (b.markers._ridge as Vector3).y
	at.x += side * 1.0      # clear of the room behind the wall (EmberforgeRooms)
	tm.lathe(at, [Vector2(1.45, 0), Vector2(1.42, 2.6), Vector2(1.25, 4.4), Vector2(1.0, ry + 1.6), Vector2(1.25, ry + 1.9), Vector2(1.25, ry + 2.3), Vector2(0.85, ry + 2.3), Vector2(0.8, ry + 1.6), Vector2(0, ry + 1.6)], 10, "stone_smoked", Vector3.ZERO, true)
	for y: float in [2.6, 4.4, 6.2, 8.0]:
		if y < ry + 1.0:
			var rr := lerpf(1.25, 1.0, clampf((y - 4.4) / (ry - 2.8), 0, 1)) if y >= 4.4 else 1.42
			tm.cyl(at + Vector3(0, y, 0), rr + 0.05, 0.16, "iron", 10, -1.0, false, false)
	for k in 3:
		var a := TAU * k / 3.0
		tm.flame(at + Vector3(cos(a) * 0.35, ry + 2.15, sin(a) * 0.35), 1.3, r.randf_range(1.5, 2.1))
	b.lights.append([at + Vector3(0, ry + 2.6, 0), Color(1.0, 0.5, 0.15), 1.6, 9.0])
	for q in b.smoke_points.size():
		b.smoke_points[q] = at + Vector3(0, ry + 2.8, 0)
	# the open forge on the other side
	_yard(b, tm)
	_yard(b, p)
	var depth := 3.6
	_lean_to(b, 0, b.d - 0.6, depth, b.h1 - 0.35, 2.75, "slate")
	var fx := _along(b, -0.45)
	tm.box(Vector3(fx, 0.5, 0.95), Vector3(2.0, 1.0, 1.4), "stone_smoked")
	tm.box(Vector3(fx, 2.35, 0.55), Vector3(1.5, 1.3, 0.9), "stone_smoked", Vector3.ZERO, false)
	tm.box(Vector3(fx, 1.62, 0.75), Vector3(2.0, 0.24, 1.3), "iron", Vector3.ZERO, false)
	W.coal_pile(p, Vector3(fx, 1.0, 1.0), r, 0.6)
	for k in 2:
		p.flame(Vector3(fx - 0.25 + k * 0.5, 1.12, 1.25), 0.9, 0.75)
	b.lights.append([tm.xf * Vector3(fx, 1.6, 1.7), Color(1.0, 0.55, 0.25), 1.3, 7.0])
	_zoom(p, Vector3(fx + 1.55, 0.55, 0.9), -90, 1.9)
	W.bellows(p, Vector3.ZERO, 0)
	_unzoom(p)
	var ax := _along(b, 0.3)
	_post(tm, Vector3(ax, 0, 2.0), 0.55, 0.6, true)
	_zoom(p, Vector3(ax, 0.55, 2.0), 0, 1.0)
	F.anvil(p, Vector3(0, -0.45, 0), 90)
	_unzoom(p)
	W.hammer(p, Vector3(ax + 0.35, 0.72, 2.0), 0, Vector3(0, 0, 80), 0.5, 0.08)
	F.barrel(p, Vector3(ax + (0.9 if ax > 0 else -0.9), 0, 0.7))
	# work waiting at the street end: the grindstone, a cask of blades, bars and coal
	var e := _along(b, 0.80)
	var inward := signf(-e)
	TownDetails.grindstone(p, Vector3(e + inward * 0.5, 0, 2.3), 70)
	F.barrel(p, Vector3(e + inward * 0.1, 0, 0.75))
	for k in 5:
		var a := TAU * k / 5.0
		W.sword(p, Vector3(e + inward * 0.1 + cos(a) * 0.14, 1.32, 0.75 + sin(a) * 0.14), rad_to_deg(a), Vector3(180, 0, 9), 0.85)
	_zoom(p, Vector3(e + inward * 1.1, 0, 0.6), 25, 1.7)
	W.ingots(p, Vector3.ZERO, 0, "copper", 5)
	_unzoom(p)
	W.coal_pile(p, Vector3(e + inward * 1.0, 0, 2.9), r, 0.55)
	for k in 3:
		W.round_shield(p, Vector3(e + inward * (0.35 + 0.85 * k), 1.75, 0.08), 0, ["red", "gold", "blue"][k], 0.36)
	# tools and shoes hung on the wall
	for k in 7:
		var q := Vector3(lerpf(ax - 1.2, ax + 1.2, k / 6.0), 1.95 + 0.12 * (k % 2), 0.06)
		if k % 3 == 0:
			W.tongs(p, q + Vector3(0, 0.1, 0), 0, Vector3(0, 0, 180))
		elif k % 3 == 1:
			W.hammer(p, q + Vector3(0, -0.3, 0.02), 0, Vector3.ZERO, 0.4, 0.06)
		else:
			_zoom(p, q, 0, 2.0)
			W.horseshoe(p, Vector3.ZERO, 0)
			_unzoom(p)
	tm.pop()
	p.pop()
	# the gilded anvil hung over the way in, on an iron arm
	var an := Vector3(b.door_x + 1.95, 2.72, b.hd + 1.0)
	tm.tube([an + Vector3(0, 0.95, -1.0), an + Vector3(0, 1.02, -0.4), an + Vector3(0, 0.98, 0.45)], [0.035, 0.032, 0.022], "iron", 7)
	tm.tube([an + Vector3(0, 0.35, -1.0), an + Vector3(0, 0.55, -0.55), an + Vector3(0, 0.95, -0.25)], [0.02, 0.02, 0.02], "iron", 6)
	for s: float in [-0.2, 0.2]:
		tm.tube([an + Vector3(0, 0.98, s), an + Vector3(0, 0.6, s)], [0.012, 0.012], "iron", 5)
	tm.push(Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 0.52), an))
	an = Vector3.ZERO
	tm.lathe(an, [Vector2(0.95, 0), Vector2(0.9, 0.3), Vector2(0.42, 0.55), Vector2(0.4, 0.85), Vector2(0.75, 1.1), Vector2(0, 1.1)], 4, "brass", Vector3.ZERO, false, 1.0, PI / 4)
	tm.box(an + Vector3(0, 1.3, 0), Vector3(2.0, 0.5, 0.85), "brass", Vector3.ZERO, false)
	tm.push(Transform3D(Basis(Vector3.BACK, -PI / 2), an + Vector3(0.98, 1.36, 0)))
	tm.lathe(Vector3.ZERO, [Vector2(0.4, 0), Vector2(0.33, 0.5), Vector2(0.12, 1.1), Vector2(0, 1.2)], 9, "brass", Vector3(-0.14, 0, 0))
	tm.pop()
	# a hammer left lying on it
	tm.tube([an + Vector3(-1.9, 1.72, 0.25), an + Vector3(0.35, 1.86, -0.05)], [0.09, 0.08], "timber", 6)
	tm.box(an + Vector3(0.4, 1.86, -0.05), Vector3(0.42, 0.5, 1.0), "iron", Vector3(0, -8, 4), false)
	tm.pop()
	# ingots and scrap by the door
	_zoom(p, Vector3(b.door_x + side * 3.0, 0, b.hd + 0.7), 10, 2.2)
	W.ingots(p, Vector3.ZERO, 0, "iron", 5)
	_unzoom(p)
	TownDetails.cart_wheel(p, Vector3(b.door_x - side * 3.2, 0, b.hd + 0.3), Vector3(1, 0, 0))
	# a fire basket on either side of the porch, so the front says what is done inside
	for s: float in [-1.0, 1.0]:
		var f := Vector3(b.door_x + s * 2.05, 0, b.hd + 0.62)
		for k in 3:
			var a := TAU * k / 3.0 + 0.4
			tm.tube([f + Vector3(cos(a) * 0.30, 0, sin(a) * 0.30), f + Vector3(cos(a) * 0.07, 0.55, sin(a) * 0.07), f + Vector3(cos(a) * 0.27, 1.02, sin(a) * 0.27)], [0.022, 0.024, 0.018], "iron", 5)
		tm.lathe(f + Vector3(0, 0.80, 0), [Vector2(0.10, 0), Vector2(0.24, 0.10), Vector2(0.29, 0.26), Vector2(0.26, 0.26), Vector2(0.20, 0.12), Vector2(0, 0.08)], 10, "iron")
		W.coal_pile(p, f + Vector3(0, 0.93, 0), r, 0.24)
		p.flame(f + Vector3(0, 1.02, 0), 0.42, 0.55)
		b.lights.append([f + Vector3(0, 1.35, 0.15), Color(1.0, 0.55, 0.25), 1.1, 5.5])
		# and a long red cloth behind it with the house's anvil and flame
		var c := Vector3(b.door_x + s * 2.42, 3.55, b.hd + 0.16)
		J.cloth(p, 5, 9, "cloth_wine", 0, Vector2(0.86, 2.0), func(u: float, v: float) -> Vector3:
			return c + Vector3((u - 0.5) * 0.86, -v * (2.0 - 0.42 * absf(u - 0.5) * 2.0), 0.03 * sin(v * 5.0 + s) * v + 0.02 * sin(u * 9.0)), "b")
		tm.tube([c + Vector3(-0.52, 0.02, 0.0), c + Vector3(0.52, 0.02, 0.0)], [0.028, 0.028], "iron", 6)
		var g := c + Vector3(0, -1.0, 0.075)
		p.box(g + Vector3(0.02, 0, 0), Vector3(0.46, 0.12, 0.03), "brass", Vector3.ZERO, false)
		p.box(g + Vector3(0, -0.12, 0), Vector3(0.16, 0.14, 0.03), "brass", Vector3.ZERO, false)
		p.box(g + Vector3(0, -0.22, 0), Vector3(0.34, 0.07, 0.03), "brass", Vector3.ZERO, false)
		for k in 3:
			p.box(g + Vector3((k - 1) * 0.11, 0.20 + 0.07 * (1 - absi(k - 1)), 0), Vector3(0.10, 0.20 + 0.12 * (1 - absi(k - 1)), 0.03), "brass", Vector3(0, 0, (1 - k) * -14.0), false)
	# the trade said large, on the beam of the porch: a gilded anvil between two hammers on a black board
	var bd := Vector3(b.door_x, 3.62, b.hd + 2.12)
	for k in 4:
		J.plank(p, bd + Vector3(0, (k - 1.5) * 0.25, 0), Vector3(2.7 - 0.12 * absf(k - 1.5), 0.24, 0.07), "wood_dark", 40 + k)
	for sy: float in [-0.53, 0.53]:
		p.box(bd + Vector3(0, sy, 0.02), Vector3(2.72, 0.05, 0.10), "iron", Vector3.ZERO, false)
	var g2 := bd + Vector3(0, -0.02, 0.07)
	p.box(g2 + Vector3(0.0, 0.18, 0), Vector3(0.74, 0.17, 0.09), "brass", Vector3.ZERO, false)
	p.box(g2 + Vector3(-0.46, 0.215, 0), Vector3(0.26, 0.09, 0.08), "brass", Vector3(0, 0, -8), false)
	p.box(g2 + Vector3(0.0, 0.0, 0), Vector3(0.28, 0.22, 0.08), "brass", Vector3.ZERO, false)
	p.box(g2 + Vector3(0.0, -0.17, 0), Vector3(0.40, 0.10, 0.09), "brass", Vector3.ZERO, false)
	p.box(g2 + Vector3(0.0, -0.27, 0), Vector3(0.58, 0.09, 0.10), "brass", Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		var lean := Vector3(0, 0, s * 24.0)
		p.box(g2 + Vector3(s * 0.94, -0.06, 0), Vector3(0.07, 0.62, 0.06), "brass", lean, false)
		p.box(g2 + Vector3(s * 0.94 - s * 0.12, 0.22, 0.01), Vector3(0.34, 0.17, 0.10), "brass", lean, false)
		p.tube([bd + Vector3(s * 1.2, 0.5, 0), Vector3(b.door_x + s * 1.2, 4.45, b.hd + 0.05)], [0.02, 0.02], "iron", 5)
	# what is for sale and what waits to be worked, out where people pass
	_wares_table(p, Vector3(b.door_x + side * 3.75, 0, b.hd + 1.05), r, 1.9)
	for k in 4:
		W.sword(p, Vector3(b.door_x + side * 3.75 + (k - 1.5) * 0.42, 0.90, b.hd + 1.02), 90, Vector3(90, 0, 4 * (k - 1)), 0.62 + 0.08 * (k % 2))
	W.axe(p, Vector3(b.door_x + side * 4.95, 0.45, b.hd + 0.55), 20, Vector3(-14, 0, 0), 0.95)
	TownDetails.crates(p, Vector3(b.door_x - side * 4.3, 0, b.hd + 0.95), r)
	TownDetails.sacks(p, Vector3(b.door_x - side * 3.1, 0, b.hd + 1.25), r)
	W.coal_pile(p, Vector3(b.door_x - side * 4.3, 0, b.hd + 1.9), r, 0.5)
	_trodden(p, b, r)


## A trestle of old boards for goods out of doors, its long side to the street.
static func _wares_table(p: TownMesh, at: Vector3, r: RandomNumberGenerator, long: float) -> void:
	for k in 3:
		J.plank(p, at + Vector3(0, 0.80, (k - 1) * 0.23), Vector3(long, 0.06, 0.22), "wood_dark", r.randi() % 900)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			p.tube([at + Vector3(s * (long * 0.5 - 0.18), 0.78, 0), at + Vector3(s * (long * 0.5 - 0.10), 0, z * 0.33)], [0.035, 0.035], "timber_old", 6)
		p.box(at + Vector3(s * (long * 0.5 - 0.14), 0.4, 0), Vector3(0.05, 0.05, 0.42), "timber_old", Vector3.ZERO, false)


## Old slabs sunk in the ground from the door to the street, no two alike.
static func _trodden(p: TownMesh, b: TownBuilding, r: RandomNumberGenerator) -> void:
	for k in 7:
		var at := Vector3(b.door_x + (0.42 if k % 2 else -0.42) + r.randf_range(-0.12, 0.12), -0.02, b.hd + 1.35 + k * 0.46)
		Stones.block(p, at, Vector3(r.randf_range(0.72, 0.95), 0.12, r.randf_range(0.55, 0.75)), "ancient_smooth", Vector3(0, r.randf_range(-14, 14), 0), 1, 0.05)


## Wallstone Armory: a little keep. Battlements for a roof, bartizans on the
## corners, a portcullis drawn up over the door, shields hung along the wall.
static func _armourer(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0]:
			var c := Vector3(sx * b.top_hw, 0, sz * b.top_hd)
			tm.lathe(c + Vector3(0, b.top_y - 2.6, 0), [Vector2(0, 0), Vector2(0.25, 0.1), Vector2(0.95, 1.1), Vector2(0.95, 3.6), Vector2(1.1, 3.7), Vector2(1.1, 3.95), Vector2(0, 3.95)], 12, "stone_keep")
			tm.cone_roof(c + Vector3(0, b.top_y + 1.4, 0), 1.05, 2.3, "slate", 12, Vector3.ZERO, 0.2)
			for k in 3:
				var a := atan2(sz, sx) + (k - 1) * 0.8
				tm.box(c + Vector3(cos(a) * 0.95, b.top_y + 0.2, sin(a) * 0.95), Vector3(0.05, 0.8, 0.14), "ancient_dark", Vector3(0, -rad_to_deg(a), 0), false)
			# a pennon on a crooked staff, one to a corner, no two of a length
			var lean := Vector3(r.randf_range(-0.12, 0.12), 0, r.randf_range(-0.12, 0.12))
			var mast := c + Vector3(0, b.top_y + 3.5, 0)
			tm.tube([mast, mast + Vector3(0, 0.8, 0) + lean * 0.3, mast + Vector3(0, 1.7, 0) + lean], [0.035, 0.028, 0.016], "timber_old", 5)
			var long := r.randf_range(0.9, 1.5)
			var ph := r.randf() * TAU
			J.cloth(p, 7, 3, ["cloth_wine", "cloth_slate"][int(sx * sz) % 2], 0, Vector2(long, 0.46), func(u: float, v: float) -> Vector3:
				return mast + lean + Vector3(u * long, 1.62 - 0.22 * u - (0.46 * v + 0.0) * (1.0 - 0.72 * u) - 0.12 * u * u, 0.13 * sin(u * 5.0 + ph) * u), "rtb")
	Landmarks.keep(b, r)
	# portcullis teeth over the head of the door, drawn up high enough for it to open under them
	for k in 6:
		var x := b.door_x + (k - 2.5) * 0.31
		p.box(Vector3(x, DH + 0.5, b.hd + 0.12), Vector3(0.07, 0.8, 0.07), "iron", Vector3.ZERO, false)
		p.lathe(Vector3(x, DH - 0.08, b.hd + 0.12), [Vector2(0, 0), Vector2(0.05, 0.18), Vector2(0, 0.18)], 4, "iron")
	for y: float in [0.38, 0.68]:
		p.box(Vector3(b.door_x, DH + y, b.hd + 0.12), Vector3(DW, 0.07, 0.05), "iron", Vector3.ZERO, false)
	# carved over the way in: a warden's shield with his two blades behind it
	var z := b.hd + b.jetty + 0.04
	var cy := b.h1 + b.hu * 0.58
	_arms(p, Vector3(b.door_x, cy, z))
	# a long banner down each side of it, on a pole, ending in two tails
	for sx: float in [-1.0, 1.0]:
		var top := Vector3(b.door_x + sx * 1.95, cy + 1.15, z + 0.22)
		p.tube([top + Vector3(-0.50, 0.03, 0), top + Vector3(0.50, 0.03, 0)], [0.028, 0.028], "timber_old", 6)
		for e: float in [-0.52, 0.52]:
			p.blob(top + Vector3(e, 0.03, 0), Vector3(0.045, 0.045, 0.045), "brass", 6, 4)
			p.tube([top + Vector3(e * 0.8, 0.03, 0), top + Vector3(e * 0.8, 0.09, -0.24)], [0.014, 0.014], "iron", 5)
		var wave := r.randf() * TAU
		for part: Array in [["cloth_crimson" if sx < 0 else "cloth_blue", 0.0, 1.0, 0.0], ["cloth_gold", 0.05, 0.11, 0.006], ["cloth_gold", 0.89, 0.95, 0.006]]:
			J.cloth(p, 6 if part[0] != "cloth_gold" else 1, 14, part[0], 0, Vector2(0.86 * (part[2] - part[1]), 2.7), func(u: float, v: float) -> Vector3:
				var across := lerpf(part[1], part[2], u)
				var long := 2.35 + 0.40 * absf(across - 0.5) * 2.0
				return top + Vector3((across - 0.5) * 0.86, -v * long, 0.035 * sin(across * 7.0 + wave + v * 2.0) * v + 0.02 + part[3]), "lrb")
	# a row of shields along the first floor's foot
	var paints := ["shutter_clay", "shutter_slate", "boards_grey", "shutter_moss"]
	for k in 7:
		var x := lerpf(-b.hw + 0.6, b.hw - 0.6, k / 6.0)
		if absf(x - b.door_x) < 1.5:
			continue
		W.round_shield(p, Vector3(x, b.h1 - 0.5, b.hd + 0.2), 0, paints[k % 4], 0.42)
	# armour on stands either side of the way in
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(b.door_x + sx * 2.1, 0, b.hd + 1.1)
		_post(p, at, 1.25, 0.1)
		p.box(at + Vector3(0, 0.05, 0), Vector3(0.7, 0.1, 0.5), "wood_dark", Vector3.ZERO, false)
		W.cuirass(p, at + Vector3(0, 0.85, 0), 0, "steel")
		W.helmet(p, at + Vector3(0, 1.5, 0), 0, "steel", "cloth_slate" if sx < 0 else "cloth_wine")
	# the trade said large: a helm over two blades, on a shield that hangs out over the street
	var arm := Vector3(b.door_x - 1.75, b.h1 - 0.15, b.hd)
	p.tube([arm + Vector3(0, 0.30, 0), arm + Vector3(0, 0.40, 0.8), arm + Vector3(0, 0.32, 1.75)], [0.045, 0.04, 0.026], "iron", 7)
	p.tube([arm + Vector3(0, -0.45, 0), arm + Vector3(0, -0.10, 0.55), arm + Vector3(0, 0.36, 0.95)], [0.026, 0.024, 0.022], "iron", 6)
	for out: float in [0.85, 1.45]:
		p.tube([arm + Vector3(0, 0.36, out), arm + Vector3(0, 0.02, out)], [0.013, 0.013], "iron", 5)
	for s: float in [-1.0, 1.0]:
		_zoom(p, arm + Vector3(s * 0.04, -0.42, 1.15), 90.0 * s, 1.75)
		W.heater_shield(p, Vector3.ZERO, 0, "boards_blue" if s > 0 else "shutter_clay", 1.0)
		_unzoom(p)
	W.helmet(p, arm + Vector3(0, 0.40, 1.15), 90, "steel", "cloth_crimson")
	# a trestle of helms and a row of shields set out under the windows
	_wares_table(p, Vector3(b.door_x + 3.3, 0, b.hd + 0.95), r, 1.7)
	for k in 3:
		W.helmet(p, Vector3(b.door_x + 2.78 + k * 0.52, 0.95, b.hd + 0.95), r.randf_range(-25, 25), ["steel", "iron", "steel"][k], ["cloth_slate", "", "cloth_wine"][k])
	for k in 3:
		_zoom(p, Vector3(b.door_x - 2.6 - k * 0.62, 0.52, b.hd + 0.42), 0, 1.25, Vector3(-14, 0, 0))
		W.heater_shield(p, Vector3.ZERO, 0, ["boards_blue", "shutter_clay", "shutter_moss"][k], 1.0)
		_unzoom(p)
	TownDetails.crates(p, Vector3(b.door_x - 3.6, 0, b.hd + 1.5), r)
	_trodden(p, b, r)
	_yard(b, p)
	W.spear_bundle(p, Vector3(_along(b, 0.6), 0, 0.5), r, 7)
	for k in 3:
		_zoom(p, Vector3(_along(b, -0.6 + k * 0.45), 1.9, 0.06), 0, 1.7)
		W.heater_shield(p, Vector3.ZERO, 0, paints[(k + 1) % 4], 1.0)
		_unzoom(p)
	p.pop()


## A coat of arms in stone: a dressed panel in a rough frame, a shield standing
## out of it, two swords of old iron laid across behind.
static func _arms(p: TownMesh, c: Vector3) -> void:
	Stones.block(p, c + Vector3(0, 0, 0.02), Vector3(1.75, 1.95, 0.14), "ancient_smooth", Vector3.ZERO, 4, 0.02)
	Stones.block(p, c + Vector3(0, 1.08, 0.06), Vector3(2.15, 0.24, 0.3), "ancient_cut", Vector3(0, 0, 0.6), 4, 0.04)
	Stones.block(p, c + Vector3(0, -1.06, 0.05), Vector3(2.0, 0.2, 0.26), "ancient_cut", Vector3(0, 0, -0.8), 4, 0.04)
	for s: float in [-1.0, 1.0]:
		var d := Vector3(s * 0.6, 0.75, 0).normalized()
		p.tube([c - d * 0.92 + Vector3(0, 0, 0.12), c + d * 0.42 + Vector3(0, 0, 0.12 + 0.01 * s), c + d * 0.94 + Vector3(0, 0, 0.12)], [0.012, 0.045, 0.034], "iron_rust", 4)
		var hilt := c - d * -0.62 + Vector3(0, 0, 0.13)
		var side := Vector3(-d.y, d.x, 0)
		p.tube([hilt - side * 0.17, hilt + side * 0.17], [0.026, 0.026], "verdigris", 5)
		p.blob(c + d * 0.97 + Vector3(0, 0, 0.13), Vector3(0.05, 0.05, 0.05), "verdigris", 6, 4)
	# the shield swells toward you: a rim, a ridge down the middle, a tower on it
	J.sheet(p, 12, 12, "boards_blue", Vector3.BACK, Vector2(1.0, 1.2), func(u: float, v: float) -> Vector3:
		var half := 0.5 * (1.0 if v < 0.42 else sqrt(maxf(1.0 - pow((v - 0.42) / 0.58, 2.0), 0.0)))
		var x := (u - 0.5) * 2.0
		var rim := 0.05 if maxf(absf(x), absf(v - 0.5) * 2.0) > 0.82 else 0.0
		return c + Vector3(x * half, 0.6 - v * 1.2 + 0.05 * absf(x), 0.13 + 0.11 * (1.0 - x * x) * (1.0 - pow(absf(v - 0.45) * 1.7, 2.0)) + rim))
	for e: Array in [[Vector3(0, -0.16, 0.25), Vector3(0.34, 0.12, 0.08)], [Vector3(0, 0.04, 0.25), Vector3(0.24, 0.32, 0.08)], [Vector3(0, 0.23, 0.25), Vector3(0.32, 0.08, 0.09)],
			[Vector3(-0.12, 0.31, 0.24), Vector3(0.07, 0.09, 0.08)], [Vector3(0, 0.31, 0.24), Vector3(0.07, 0.09, 0.08)], [Vector3(0.12, 0.31, 0.24), Vector3(0.07, 0.09, 0.08)]]:
		Stones.block(p, c + e[0], e[1], "stone_warm_cut", Vector3.ZERO, 2, 0.03)


## The Stash House: squat, buttressed, strapped in iron, with a padlock the
## size of a door hung on the front of the roof.
static func _stash(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	for side: float in [-1.0, 1.0]:
		tm.push_at(Vector3(side * b.hw, 0, 0), side * 90.0)
		for t: float in [-0.75, 0.75]:
			_buttress(tm, t * b.hd, b.h1, "stone_dark", 1.0, 0.8)
		tm.pop()
	for sx: float in [-1.0, 1.0]:
		tm.push_at(Vector3(sx * (b.hw - 0.5), 0, b.hd))
		_buttress(tm, 0, b.h1, "stone_dark", 0.9, 0.8)
		tm.pop()
	# iron straps round the walls
	for y: float in [1.0, 2.95]:
		for f: Array in [[Vector3(0, 0, -b.hd), 180.0, b.hw], [Vector3(b.hw, 0, 0), 90.0, b.hd], [Vector3(-b.hw, 0, 0), -90.0, b.hd]]:
			p.push_at(f[0], f[1])
			p.box(Vector3(0, y, 0.02), Vector3(float(f[2]) * 2.0, 0.13, 0.05), "iron_rust", Vector3.ZERO, false)
			var x: float = -f[2] + 0.4
			while x < f[2]:
				p.blob(Vector3(x, y, 0.06), Vector3(0.05, 0.05, 0.035), "iron_rust", 6, 3)
				x += 0.6
			p.pop()
	_stash_watch(b)
	Landmarks.strongroom(b, r, _chain)
	# over the door a lintel with the house's own lock let into it: plate, wards and
	# two bolts, each as long as an arm, worn bright where the watch puts a hand
	var c := Vector3(b.door_x, DH + 0.62, b.hd + 0.08)
	Stones.block(tm, c + Vector3(0, 0.02, 0.02), Vector3(2.7, 0.72, 0.3), "ancient_cut", Vector3(0, 0, 0.5), 5, 0.05)
	p.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), c + Vector3(0, 0, 0.17)))
	p.lathe(Vector3.ZERO, [Vector2(0.31, 0), Vector2(0.32, 0.03), Vector2(0.27, 0.045), Vector2(0.24, 0.035), Vector2(0.1, 0.05), Vector2(0.085, 0.085), Vector2(0, 0.09)], 16, "verdigris")
	p.pop()
	for k in 8:
		var a := TAU * k / 8.0 + 0.2
		p.blob(c + Vector3(cos(a) * 0.285, sin(a) * 0.285, 0.21), Vector3(0.02, 0.02, 0.016), "iron_rust", 5, 3)
	p.tube([c + Vector3(0, 0.03, 0.262), c + Vector3(0, -0.055, 0.262)], [0.024, 0.014], "coal", 5)
	for sx: float in [-1.0, 1.0]:
		p.tube([c + Vector3(sx * 0.34, 0.0, 0.2), c + Vector3(sx * 0.95, 0.0, 0.2)], [0.038, 0.034], "iron_rust", 7)
		for q: float in [0.5, 0.82]:
			p.tube([c + Vector3(sx * q, -0.1, 0.16), c + Vector3(sx * q, -0.05, 0.24), c + Vector3(sx * q, 0.05, 0.24), c + Vector3(sx * q, 0.1, 0.16)], [0.02, 0.022, 0.022, 0.02], "iron_rust", 5)
		p.tube([c + Vector3(sx * 0.98, 0.0, 0.2), c + Vector3(sx * 1.08, 0.06, 0.2), c + Vector3(sx * 1.06, 0.14, 0.2), c + Vector3(sx * 0.98, 0.12, 0.2)], [0.03, 0.022, 0.016, 0.008], "iron_rust", 5)
	for sx: float in [-1.0, 1.0]:      # two stone hounds lying on the buttress heads either side
		tm.push_at(Vector3(b.door_x + sx * 1.55, 0, b.hd + 0.5), sx * -16.0)
		Stones.block(tm, Vector3(0, 0.2, 0), Vector3(0.6, 0.42, 0.95), "ancient_cut", Vector3.ZERO, 4, 0.05)
		_hound(tm, Vector3(0, 0.4, 0), 0.62)
		tm.pop()
	# keys on hooks by the door, one for every box inside
	for k in 4:
		_zoom(p, Vector3(b.door_x + 1.55 + 0.34 * k, 2.3 - 0.2 * (k % 2), b.hd + 0.02), 0, 2.0)
		W.key_ring(p, Vector3.ZERO, 0)
		_unzoom(p)
	W.strongbox(p, Vector3(b.door_x + 1.9, 0, b.hd + 0.7), -8, 2.2)
	W.strongbox(p, Vector3(b.door_x + 1.95, 0.72, b.hd + 0.66), 6, 1.5)


## The night watch's cupola astride the ridge: stone piers, bars, a lamp that is
## never put out, and a green copper cockerel for a weathervane.
## Lying with its head up, front paws out, as they carved them for tombs.
static func _hound(tm: TownMesh, at: Vector3, s: float) -> void:
	var m := "ancient_smooth"
	tm.push(Transform3D(Basis.from_scale(Vector3.ONE * s), at))
	tm.tube([Vector3(0, 0.2, -0.72), Vector3(0, 0.27, -0.45), Vector3(0, 0.27, -0.05), Vector3(0, 0.33, 0.25), Vector3(0, 0.55, 0.42), Vector3(0, 0.74, 0.5)], [0.12, 0.25, 0.22, 0.24, 0.17, 0.12], m, 9)
	tm.tube([Vector3(0, 0.76, 0.42), Vector3(0, 0.78, 0.58), Vector3(0, 0.71, 0.76), Vector3(0, 0.68, 0.87)], [0.09, 0.14, 0.085, 0.05], m, 8)
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(sx * 0.17, 0.2, 0.25), Vector3(sx * 0.16, 0.07, 0.55), Vector3(sx * 0.15, 0.06, 0.88)], [0.1, 0.07, 0.065], m, 6)
		tm.tube([Vector3(sx * 0.2, 0.2, -0.6), Vector3(sx * 0.29, 0.16, -0.35), Vector3(sx * 0.27, 0.06, -0.1)], [0.15, 0.14, 0.06], m, 6)
		tm.tube([Vector3(sx * 0.1, 0.88, 0.5), Vector3(sx * 0.17, 0.8, 0.46), Vector3(sx * 0.16, 0.64, 0.5)], [0.03, 0.05, 0.015], m, 5)
	tm.tube([Vector3(0, 0.12, -0.75), Vector3(0.24, 0.06, -0.78), Vector3(0.38, 0.05, -0.5)], [0.07, 0.05, 0.02], m, 5)
	tm.pop()


static func _stash_watch(b: TownBuilding) -> void:
	var tm := b.tm
	var p := b.trade
	var top: Vector3 = b.markers.get("_ridge", Vector3(0, b.h1 + 3.0, 0))
	tm.push_at(top + Vector3(0, -0.55, 0))
	p.push_at(top + Vector3(0, -0.55, 0))
	tm.hewn(Vector3(0, 0.3, 0), Vector3(1.9, 0.75, 1.9), "stone_dark", Vector3.ZERO, false)
	tm.hewn(Vector3(0, 0.74, 0), Vector3(2.1, 0.14, 2.1), "stone", Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			tm.hewn(Vector3(sx * 0.74, 1.35, sz * 0.74), Vector3(0.38, 1.1, 0.38), "stone_dark", Vector3.ZERO, false)
	tm.hewn(Vector3(0, 1.97, 0), Vector3(2.0, 0.2, 2.0), "stone", Vector3.ZERO, false)
	for f in 4:
		p.push_at(Vector3.ZERO, f * 90.0)
		for k in 4:
			var x := -0.4 + k * 0.267
			p.tube([Vector3(x, 0.8, 0.78), Vector3(x, 1.9, 0.78)], [0.026, 0.026], "iron", 6)
		for y: float in [1.08, 1.62]:
			p.box(Vector3(0, y, 0.78), Vector3(1.1, 0.06, 0.035), "iron", Vector3.ZERO, false)
		p.pop()
	TownFurniture.lantern(p, Vector3(0, 1.9, 0), "lantern", 1.7)
	tm.cone_roof(Vector3(0, 2.1, 0), 1.25, 1.35, "shingle_teal", 8, Vector3.ZERO, 0.22)
	# the bird that wakes the watch turns with the wind
	p.tube([Vector3(0, 3.3, 0), Vector3(0, 4.05, 0)], [0.03, 0.018], "iron_rust", 6)
	p.push_at(Vector3(0, 2.5, 0), 35.0)
	TownDetails._plate(p, [Vector2(0.34, 1.86), Vector2(0.25, 1.92), Vector2(0.24, 2.02), Vector2(0.18, 1.95), Vector2(0.13, 2.03), Vector2(0.1, 1.93), Vector2(0.05, 1.78), Vector2(-0.12, 1.72), Vector2(-0.22, 1.95), Vector2(-0.38, 2.05),
		Vector2(-0.52, 1.98), Vector2(-0.4, 1.9), Vector2(-0.5, 1.8), Vector2(-0.36, 1.74), Vector2(-0.38, 1.62), Vector2(-0.2, 1.5), Vector2(-0.03, 1.46), Vector2(0.12, 1.52), Vector2(0.21, 1.66), Vector2(0.22, 1.8)], "verdigris")
	p.pop()
	p.pop()
	tm.pop()


static func _chain(tm: TownMesh, a: Vector3, b: Vector3, sag: float, n: int, s := 0.09, mat := "iron") -> void:
	var len := a.distance_to(b)
	n = maxi(n, int(len / (s * 2.3)))
	for i in n:
		var t := (i + 0.5) / n
		var q := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var d := (b - a).normalized()
		var yaw := atan2(d.x, d.z)
		tm.push(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -asin(clampf(d.y, -1, 1))) * Basis(Vector3.BACK, PI / 2 * (i % 2)), q))
		tm.push(Transform3D(Basis.from_scale(Vector3(0.7, 1, 1.25)), Vector3.ZERO))
		_hoop(tm, Vector3.ZERO, s, s * 0.28, mat, 1, 4, 8)
		tm.pop()
		tm.pop()


## The windmill: a gallery round its waist, a cap like an upturned boat with a
## tail fan, millstones and flour in the yard.
static func _miller(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var rr := b.hw
	var y := b.h1 + 0.5
	tm.lathe(Vector3(0, y - 0.14, 0), [Vector2(rr, 0), Vector2(rr + 1.0, 0), Vector2(rr + 1.0, 0.14), Vector2(rr, 0.14)], 18, "boards")
	for k in 18:
		var a := TAU * k / 18.0
		var d := Vector3(cos(a), 0, sin(a))
		_post(tm, d * (rr + 0.9) + Vector3(0, y, 0), 1.0, 0.09)
		if k % 2 == 0:
			tm.tube([d * (rr + 0.02) + Vector3(0, y - 1.2, 0), d * (rr + 0.85) + Vector3(0, y - 0.12, 0)], [0.07, 0.07], "timber", 5)
	_hoop(tm, Vector3(0, y + 0.98, 0), rr + 0.9, 0.05, "timber", 1, 5, 18)
	_hoop(p, Vector3(0, y + 0.5, 0), rr + 0.9, 0.03, "timber", 1, 4, 18)
	Landmarks.mill(b, r)
	# millstones leaning by the door, sacks of flour going white at the seams
	for k in 2:
		var at := Vector3(1.75 + k * 0.35, 0, rr * (0.86 - 0.12 * k) + 0.3)
		tm.push(Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, PI / 2 - 0.22), at + Vector3(0, 0.66, 0.1 * k)))
		tm.lathe(Vector3.ZERO, [Vector2(0.12, 0), Vector2(0.68, 0), Vector2(0.7, 0.05), Vector2(0.7, 0.18), Vector2(0.12, 0.2), Vector2(0.12, 0)], 16, "stone_big")
		tm.pop()
	TownDetails.sacks(tm, Vector3(-2.0, 0, rr * 0.8 + 0.4), r)
	p.blob(Vector3(-1.5, 0.01, rr + 0.6), Vector3(0.6, 0.02, 0.4), "flour", 9, 2)


## The first bunkhouse: washing day. Forty travellers' shirts, one line.
static func _bunk_laundry(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var z := b.hd + 1.75
	for sx: float in [-1.0, 1.0]:
		var x0 := b.door_x + sx * 1.9
		var x1 := sx * (b.hw - 0.1)
		_post(tm, Vector3(x0, 0, z), 2.75, 0.14, true)
		_post(tm, Vector3(x1, 0, z), 2.75, 0.14, true)
		var l := _line(p, Vector3(x0, 2.6, z), Vector3(x1, 2.6, z), 0.16)
		for k in 4:
			var a := _on_line(l, 0.06 + k * 0.23)
			var c := _on_line(l, 0.24 + k * 0.23)
			if k % 2 == 0:
				_shirt(p, (a + c) / 2, ["cloth_cream", "cloth_blue", "cloth_green", "cloth_orange"][(k + int(sx + 1)) % 4], r)
			else:
				_hung(p, a, c, r.randf_range(0.8, 1.2), ["cloth_stripe", "cloth_cream", "cloth_teal", "cloth_rose"][(k + int(sx + 1)) % 4], r)
	# everybody's boots, in a row
	for k in 9:
		var x := lerpf(-b.hw + 0.5, b.door_x - 1.4, k / 8.0)
		W.boots(p, Vector3(x, 0.02, b.hd + 0.38), r.randf_range(-15, 15))
	F.bench(p, Vector3(b.hw - 2.2, 0, b.hd + 0.5), 0, 3.0)
	W.backpack(p, Vector3(b.hw - 1.4, 0.5, b.hd + 0.45), 5, r)
	W.backpack(p, Vector3(b.hw - 3.0, 0.02, b.hd + 0.95), -30, r)
	_smokestacks(b, 2)
	Landmarks.bunk_back(b, r, 0)


static func _shirt(p: TownMesh, c: Vector3, mat: String, r: RandomNumberGenerator) -> void:
	var a := r.randf_range(-6, 6)
	p.push_at(c, 0, Vector3(0, 0, a))
	for s: float in [1.0, -1.0]:
		var n := Vector3(0, 0, s)
		var z := 0.03 * s
		var nn := [n, n, n, n]
		p.quad(Vector3(-0.3, 0, z), Vector3(0.3, 0, z), Vector3(0.33, -0.85, z), Vector3(-0.33, -0.85, z), mat, [Vector2(0.2, 0.2), Vector2(0.6, 0.2), Vector2(0.6, 0.8), Vector2(0.2, 0.8)], nn)
		for sx: float in [-1.0, 1.0]:
			p.quad(Vector3(sx * 0.3, 0, z), Vector3(sx * 0.62, -0.42, z), Vector3(sx * 0.46, -0.54, z), Vector3(sx * 0.3, -0.3, z), mat, [Vector2(0.2, 0.2), Vector2(0.4, 0.2), Vector2(0.4, 0.4), Vector2(0.2, 0.4)], nn)
	p.pop()


## Little iron stovepipes with hats, leaning every way.
static func _smokestacks(b: TownBuilding, n: int) -> void:
	var ry: float = (b.markers._ridge as Vector3).y
	for k in n:
		var x := lerpf(-b.top_hw * 0.45, b.top_hw * 0.45, float(k) / maxf(n - 1, 1))
		b.tm.tube([Vector3(x, ry - 1.2, -0.9), Vector3(x, ry + 0.3, -0.9), Vector3(x + 0.12, ry + 0.9, -0.85)], _even(3, 0.13), "iron", 8)
		b.tm.lathe(Vector3(x + 0.12, ry + 0.95, -0.85), [Vector2(0.28, 0), Vector2(0, 0.22)], 8, "iron")


## The second bunkhouse: a meadow for a roof, and hammocks on the porch.
static func _bunk_sod(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var ry: float = (b.markers._ridge as Vector3).y
	for k in 90:
		var x := r.randf_range(-b.top_hw - 0.3, b.top_hw + 0.3)
		var t := r.randf_range(0.04, 0.97)
		var sz := 1.0 if k % 3 else -1.0
		var kind: String = ["flowers", "bush", "spikes", "flowers"][r.randi() % 4]
		p.herb(kind, b.on_roof(x, t, sz) + Vector3(0, -0.04, 0), r.randf_range(0.8, 1.3) * (0.6 if kind == "bush" else 1.0), r.randf() * TAU, p.Herbs.petal(r))
	# a goat has found it
	_goat(tm, b.on_roof(b.top_hw * 0.45, 0.93, 1.0) + Vector3(0, 0.0, 0), 70, r)
	# the long porch
	var z := b.hd + 1.8
	for sx: float in [-1.0, 1.0]:
		var x0 := b.door_x + sx * 1.7
		var x1 := sx * (b.hw - 0.2)
		var w := absf(x1 - x0)
		var c := (x0 + x1) / 2
		tm.box(Vector3(c, 2.95, b.hd + 0.95), Vector3(w + 0.4, 0.12, 2.1), "shingle_wood", Vector3(13, 0, 0), false)
		_post(tm, Vector3(x0, 0, z), 2.75, 0.18, true)
		_post(tm, Vector3(x1, 0, z), 2.75, 0.18, true)
		tm.box(Vector3(c, 2.7, z), Vector3(w + 0.3, 0.16, 0.16), "timber", Vector3.ZERO, false)
		_hammock(p, Vector3(x0, 1.75, z), Vector3(x1, 1.75, z), 0.18, "cloth_stripe" if sx < 0 else "cloth_teal")
	W.boots(p, Vector3(b.door_x + 2.6, 0, z - 0.5), 30)
	W.lute(p, Vector3(b.door_x - 1.5, 0, b.hd + 0.35), 0)
	Landmarks.bunk_back(b, r, 1)


## Slung between two square posts (`thick`) standing at a and b, tied to them at that height.
static func _hammock(p: TownMesh, a: Vector3, b: Vector3, thick: float, mat: String) -> void:
	var n := 12
	for i in n:
		var ts := [float(i) / n, float(i + 1) / n]
		var q := []
		for t: float in ts:
			var c := a.lerp(b, 0.12 + t * 0.76) - Vector3(0, 0.25 + 0.85 * 4.0 * t * (1.0 - t) * 0.9, 0)
			q.append([c, 0.12 + 0.42 * sin(PI * t)])
		for j in 6:
			var u0 := j / 3.0 - 1.0
			var u1 := (j + 1) / 3.0 - 1.0
			var v := []
			for e: Array in [[0, u0], [1, u0], [1, u1], [0, u1]]:
				var c: Vector3 = q[e[0]][0]
				var wd: float = q[e[0]][1]
				v.append(c + Vector3(0, wd * 0.55 * float(e[1]) * float(e[1]), wd * float(e[1])))
			var uv := [Vector2(ts[0], j / 6.0), Vector2(ts[1], j / 6.0), Vector2(ts[1], (j + 1) / 6.0), Vector2(ts[0], (j + 1) / 6.0)]
			var up := Vector3(0, 1, -0.5 * (u0 + u1) * 0.5).normalized()
			p.quad(v[0], v[1], v[2], v[3], mat, uv, [up, up, up, up])
			p.quad(v[0], v[1], v[2], v[3], mat, uv, [-up, -up, -up, -up])
	for e in 2:
		var from := a if e == 0 else b
		var to := b if e == 0 else a
		var along := (to - from).normalized()
		var side := along.cross(Vector3.UP)
		# three turns round the post, then the end of them runs down to a ring of cord
		var h := thick / 2.0 + 0.015
		var pts := []
		for k in 13:
			var c: Array = [[1, 1], [-1, 1], [-1, -1], [1, -1]][k % 4]
			pts.append(from + (along * float(c[0]) + side * float(c[1])) * h + Vector3(0, 0.05 - k * 0.009, 0))
		var ring := from.lerp(to, 0.075) - Vector3(0, 0.15, 0)
		pts.append(ring)
		p.tube(pts, _even(14, 0.019), "rope", 5)
		p.blob(ring, Vector3(0.032, 0.032, 0.032), "rope", 6, 4)
		# from there a fan of cords to the hem of the cloth
		var hem := from.lerp(to, 0.12) - Vector3(0, 0.25, 0)
		for k in 5:
			var u := k / 2.0 - 1.0
			p.tube([ring, hem + Vector3(0, 0.066 * u * u, 0.12 * u) + along * 0.01], [0.008, 0.008], "rope", 3)


static func _goat(tm: TownMesh, at: Vector3, yaw: float, _r: RandomNumberGenerator) -> void:
	tm.push_at(at, yaw)
	tm.blob(Vector3(0, 0.72, 0), Vector3(0.23, 0.25, 0.46), "fur_pale", 10, 6)
	for sx: float in [-1.0, 1.0]:
		for z: float in [-0.28, 0.27]:
			tm.tube([Vector3(sx * 0.12, 0.62, z), Vector3(sx * 0.13, 0.3, z + 0.02), Vector3(sx * 0.13, 0.0, z)], [0.075, 0.045, 0.04], "fur_pale", 6)
	tm.tube([Vector3(0, 0.82, 0.32), Vector3(0, 1.08, 0.5)], [0.14, 0.1], "fur_pale", 7)
	tm.blob(Vector3(0, 1.12, 0.62), Vector3(0.1, 0.11, 0.19), "fur_pale", 8, 5)
	tm.tube([Vector3(0, 1.0, 0.7), Vector3(0, 0.84, 0.7)], [0.04, 0.005], "fur_dark", 5)
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(sx * 0.05, 1.2, 0.54), Vector3(sx * 0.09, 1.4, 0.44), Vector3(sx * 0.12, 1.44, 0.28)], [0.03, 0.022, 0.006], "leather_dark", 5)
		tm.blob(Vector3(sx * 0.15, 1.12, 0.52), Vector3(0.09, 0.03, 0.045), "fur_pale", 6, 3)
	tm.tube([Vector3(0, 0.85, -0.42), Vector3(0, 0.98, -0.55)], [0.05, 0.02], "fur_dark", 5)
	tm.pop()


## The Ledge: a cask as tall as the ground floor makes the front of the house,
## and a tankard hangs out over the street.
static func _tavern(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	# the great cask, lying in the yard wall with its head to the street
	_yard(b, tm)
	_yard(b, p)
	var x := _along(b, 0.35)
	tm.push(Transform3D(Basis(Vector3.UP, 0.0) * Basis(Vector3.RIGHT, PI / 2), Vector3(x, 1.42, -0.2)))
	tm.push(Transform3D(Basis.from_scale(Vector3(0.78, 1, 0.78)), Vector3.ZERO))
	tm.lathe(Vector3.ZERO, [Vector2(1.42, 0), Vector2(1.62, 0.7), Vector2(1.7, 1.35), Vector2(1.62, 2.0), Vector2(1.46, 2.55), Vector2(1.36, 2.55), Vector2(1.35, 2.42), Vector2(0, 2.42)], 22, "timber_old", Vector3.ZERO, true)
	for e: Vector2 in [Vector2(0.45, 1.58), Vector2(0.95, 1.69), Vector2(1.72, 1.70), Vector2(2.36, 1.55)]:
		tm.cyl(Vector3(0, e.x, 0), e.y, 0.1, "iron_rust", 22, -1.0, false, false)
	tm.pop()
	tm.pop()
	tm.box(Vector3(x, 0.12, 1.5), Vector3(2.6, 0.24, 0.3), "timber", Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(x + sx * 1.15, 0.4, 1.5), Vector3(0.5, 0.8, 0.4), "timber", Vector3(0, 0, sx * -20), false)
	p.tube([Vector3(x, 0.95, 2.35), Vector3(x, 0.95, 2.75), Vector3(x, 0.78, 2.8)], _even(3, 0.07), "brass", 7)
	p.box(Vector3(x, 1.12, 2.62), Vector3(0.3, 0.07, 0.07), "brass", Vector3.ZERO, false)
	p.tube([Vector3(x, 0.95, 2.62), Vector3(x, 1.12, 2.62)], _even(2, 0.035), "brass", 6)
	W.bucket(p, Vector3(x, 0, 2.95), true)
	# hop leaves carved round the tap, and a little roof to keep the sun off it
	for k in 7:
		var a := lerpf(0.15, PI - 0.15, k / 6.0)
		var d := Vector3(cos(a), sin(a), 0)
		p.tube([Vector3(x, 1.42, 2.23) + d * 0.52, Vector3(x, 1.42, 2.28) + d * 0.68, Vector3(x, 1.42, 2.23) + d * 0.86], [0.02, 0.075, 0.01], "wood", 5)
	for sx: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(x + sx * 1.42, 0, 2.25), Vector3(x + sx * 1.36, 2.72, 2.25), 0.13, 0.12, "timber", 31 + int(sx), {"arris": 0.02, "rough": 0.01, "up": Vector3.BACK})
	tm.box(Vector3(x, 2.98, 1.2), Vector3(3.3, 0.12, 2.85), "shingle_wood", Vector3(14, 0, 0), false)
	tm.pop()
	p.pop()
	# over the street a bush of hops in an iron hoop, a tankard in the middle of it:
	# the oldest sign there is for new ale
	var at := Art.sign_arm(tm, Vector3(b.door_x - 2.9, b.h1 + 2.1, b.hd + b.jetty), 1.35, 0.5)
	_hoop(tm, at, 0.5, 0.024, "iron_rust", 0, 6, 22)
	for k in 26:
		var a := TAU * k / 26.0
		var d := Vector3(0, sin(a), cos(a))
		var q := at + d * (0.5 + 0.03 * sin(k * 2.3)) + Vector3(0.05 * sin(k * 1.7), 0, 0)
		if k % 2:
			p.lathe(q - Vector3(0, 0.1, 0), [Vector2(0, 0), Vector2(0.036, 0.03), Vector2(0.042, 0.07), Vector2(0, 0.12)], 6, "paint_green")
		else:
			p.herb("ivy", q, 0.3, a)
	_zoom(p, at + Vector3(0, -0.2, 0), 90, 2.7)
	W.tankard(p, Vector3.ZERO)
	_unzoom(p)
	# two tables out front, not cleared yet
	for sx: float in [-1.0, 1.0]:
		var c := Vector3(b.door_x + sx * 4.1, 0, b.hd + 1.25)
		F.table(p, c, r.randf_range(-6, 6), Vector2(1.7, 0.8))
		F.bench(p, c + Vector3(0, 0, 0.72), 0, 1.6)
		for k in 4:
			W.tankard(p, c + Vector3(-0.6 + k * 0.4, 0.8, r.randf_range(-0.22, 0.22)), r.randf_range(0, 360))
		W.candle(p, c + Vector3(0.05, 0.8, 0.0))
	# lanterns strung corner to corner under the jetty
	var l := _line(p, Vector3(-b.hw - 0.3, b.h1 + 0.55, b.hd + 1.0), Vector3(b.hw + 0.3, b.h1 + 0.55, b.hd + 1.0), 0.3, "rope", 0.015, 12)
	for k in 9:
		F.lantern(p, _on_line(l, (k + 0.5) / 9.0) - Vector3(0, 0.12, 0), "lantern", 0.8)
	tm.tube([Vector3(-b.hw - 0.3, b.h1 + 0.55, b.hd), Vector3(-b.hw - 0.3, b.h1 + 0.55, b.hd + 1.05)], [0.04, 0.04], "iron", 5)
	tm.tube([Vector3(b.hw + 0.3, b.h1 + 0.55, b.hd), Vector3(b.hw + 0.3, b.h1 + 0.55, b.hd + 1.05)], [0.04, 0.04], "iron", 5)


## Steamhollow: tiled domes, steam from every one, a warm pool by the door.
static func _baths(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var y := b.top_y + 1.5
	_dome(b, Vector3(0, y, 0), 2.75, 0.72, "copper_old", true)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_dome(b, Vector3(sx * (b.hw - 1.15), b.top_y + 0.15, sz * (b.hd - 1.15)), 1.0, 0.7, "copper_old", false)
	b.smoke_points.append(Vector3(0, y + 4.6, 0))
	b.smoke_points.append(Vector3(b.hw - 1.15, b.top_y + 2.7, b.hd - 1.15))
	# a pillared porch in blue and white
	for sx: float in [-1.0, 1.0]:
		tm.lathe(Vector3(b.door_x + sx * 1.6, 0, b.hd + 1.5), [Vector2(0.34, 0), Vector2(0.34, 0.2), Vector2(0.22, 0.3), Vector2(0.24, 1.6), Vector2(0.2, 2.8), Vector2(0.36, 3.05), Vector2(0, 3.05)], 12, "stone_warm", Vector3.ZERO, true)
	tm.box(Vector3(b.door_x, 3.2, b.hd + 0.95), Vector3(4.1, 0.3, 1.9), "stone_blue", Vector3.ZERO, false)
	tm.push_at(Vector3(b.door_x, 3.35, b.hd + 0.95))
	tm.push(Transform3D(Basis.from_scale(Vector3(1.75, 1.0, 0.85)), Vector3.ZERO))
	tm.lathe(Vector3.ZERO, [Vector2(1.0, 0), Vector2(0.94, 0.4), Vector2(0.7, 0.75), Vector2(0.35, 0.95), Vector2(0, 1.0)], 16, "copper_old")
	tm.pop()
	tm.pop()
	# the foot-bath, open to anybody
	_yard(b, tm)
	_yard(b, p)
	var x := _along(b, 0.2)
	tm.lathe(Vector3(x, 0, 1.75), [Vector2(1.7, 0), Vector2(1.7, 0.5), Vector2(1.4, 0.52), Vector2(1.35, 0.2), Vector2(0, 0.2)], 20, "stone_blue", Vector3.ZERO, false)
	var s := CylinderShape3D.new()
	s.radius = 1.7
	s.height = 0.5
	tm.add_shape(s, Transform3D(Basis(), Vector3(x, 0.25, 1.75)))
	p.cyl(Vector3(x, 0.36, 1.75), 1.42, 0.04, "water", 20)
	b.smoke_points.append(tm.xf * Vector3(x, 0.6, 1.75))
	p.tube([Vector3(x, 2.0, 0.0), Vector3(x, 2.0, 0.55), Vector3(x, 1.8, 0.72)], [0.09, 0.09, 0.08], "copper", 8)
	_pour(p, Vector3(x, 1.82, 0.72), Vector3(x, 0.4, 0.98), 0.12)
	# towels on a rail
	var t0 := Vector3(x + 1.9, 1.35, 0.5)
	for k in 2:
		_post(p, Vector3(t0.x, 0, 0.5 + k * 2.0), 1.4, 0.08)
	p.tube([t0, t0 + Vector3(0, 0, 2.0)], [0.03, 0.03], "wood", 5)
	for k in 3:
		_hung(p, t0 + Vector3(0, 0, 0.1 + k * 0.62), t0 + Vector3(0, 0, 0.62 + k * 0.62), 0.75, ["cloth_oat", "cloth_moss", "cloth_slate"][k], r)
	tm.pop()
	p.pop()


## Water falling from a pipe: two thin sheets crossed, so it has body from every side.
static func _pour(p: TownMesh, from: Vector3, to: Vector3, wide: float) -> void:
	const STEPS := 8
	var out := ((to - from) * Vector3(1, 0, 1)).normalized()
	var pts := []
	for i in STEPS + 1:      # out quickly, down ever faster
		var t := float(i) / STEPS
		pts.append(Vector3(lerpf(from.x, to.x, t), lerpf(from.y, to.y, t * t * 0.75 + t * 0.25), lerpf(from.z, to.z, t)))
	for turn: float in [0.8, -0.8]:
		var side := out.cross(Vector3.UP).rotated(Vector3.UP, turn)
		for i in STEPS:
			var w0 := side * wide * lerpf(1.0, 0.75, float(i) / STEPS)
			var w1 := side * wide * lerpf(1.0, 0.75, float(i + 1) / STEPS)
			var v0 := float(i) / STEPS
			var v1 := float(i + 1) / STEPS
			p.quad(pts[i] - w0, pts[i] + w0, pts[i + 1] + w1, pts[i + 1] - w1, "spill",
				[Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)], [out, out, out, out])
	var up := [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]      # and where it lands
	var c := to + Vector3(0, 0.008, 0)
	var h := wide * 5.2
	p.quad(c + Vector3(-h, 0, -h), c + Vector3(h, 0, -h), c + Vector3(h, 0, h), c + Vector3(-h, 0, h), "splash",
		[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], up)


static func _dome(b: TownBuilding, c: Vector3, rad: float, tall: float, mat: String, windows: bool) -> void:
	var tm := b.tm
	var drum := rad * (0.38 if windows else 0.5)
	tm.cyl(c, rad, drum, "stone_blue", 20)
	tm.cyl(c + Vector3(0, drum, 0), rad + 0.14, 0.16, "stone_warm", 20)
	if windows:
		for k in 10:
			var a := TAU * k / 10.0
			b.light_window(true)
			tm.box(c + Vector3(cos(a) * rad, drum * 0.52, sin(a) * rad), Vector3(0.08, drum * 0.62, 0.5), "pane", Vector3(0, -rad_to_deg(a), 0), false)
	var prof := []
	for k in 11:
		var a := PI / 2 * k / 10.0
		prof.append(Vector2(rad * 1.02 * pow(cos(a), 0.85), rad * tall * sin(a)))
	prof[10] = Vector2(0, rad * tall)
	tm.lathe(c + Vector3(0, drum + 0.14, 0), prof, 20, mat)
	for k in 10:      # standing seams where the sheets were folded together
		var a := TAU * k / 10.0
		var seam := []
		for q in range(0, 11, 2):
			seam.append(c + Vector3(cos(a) * (prof[q] as Vector2).x, drum + 0.14 + (prof[q] as Vector2).y, sin(a) * (prof[q] as Vector2).x))
		tm.tube(seam, _even(seam.size(), 0.045 * rad / 2.75 + 0.012), mat, 4)
	tm.lathe(c + Vector3(0, drum + 0.08 + rad * tall, 0), [Vector2(rad * 0.2, 0), Vector2(rad * 0.22, rad * 0.05), Vector2(rad * 0.08, rad * 0.1), Vector2(rad * 0.13, rad * 0.2), Vector2(rad * 0.05, rad * 0.3), Vector2(0, rad * 0.5)], 9, "verdigris")


# ---------------------------------------------------------------- the north

## The Cartographer: an open gallery, a brass armillary sphere turning over the
## roofs, a telescope trained on the Wall and a compass rose on the tower.
static func _cartographer(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var rr := b.hw
	var top := b.top_y
	Landmarks.map_tower(b, r)
	# gallery
	tm.lathe(Vector3(0, top - 1.0, 0), [Vector2(rr, 0), Vector2(rr + 1.2, 0.75), Vector2(rr + 1.2, 1.0), Vector2(0, 1.0)], 18, "stone")
	for k in 18:
		var a := TAU * k / 18.0
		tm.lathe(Vector3(cos(a), 0, sin(a)) * (rr + 1.05) + Vector3(0, top, 0), [Vector2(0.09, 0), Vector2(0.13, 0.25), Vector2(0.06, 0.6), Vector2(0.1, 0.9)], 6, "stone_warm")
	tm.lathe(Vector3(0, top + 0.88, 0), [Vector2(rr + 0.9, 0), Vector2(rr + 1.2, 0), Vector2(rr + 1.2, 0.14), Vector2(rr + 0.9, 0.14), Vector2(rr + 0.9, 0)], 18, "stone_warm")
	# a small lantern room, and the sphere on it
	tm.cyl(Vector3(0, top, 0), 1.45, 2.2, "stone", 12)
	for k in 6:
		var a := TAU * k / 6.0 + 0.26
		b.light_window(false)
		tm.box(Vector3(cos(a) * 1.4, top + 1.15, sin(a) * 1.4), Vector3(0.12, 1.4, 0.7), "pane", Vector3(0, -rad_to_deg(a), 0), false)
	tm.cone_roof(Vector3(0, top + 2.2, 0), 1.6, 1.5, "shingle_blue", 14, Vector3.ZERO, 0.35)
	tm.cyl(Vector3(0, top + 3.3, 0), 0.1, 0.9, "brass", 8)
	var c := Vector3(0, top + 5.2, 0)
	for ax in 3:
		_hoop(tm, c, 1.35 - 0.08 * ax, 0.05, "brass", ax, 5, 26)
	var orb := TownMesh.new()
	_hoop(orb, Vector3.ZERO, 1.12, 0.09, "brass", 1, 4, 24)
	_hoop(orb, Vector3.ZERO, 1.0, 0.04, "copper", 0, 4, 24)
	orb.tube([Vector3(0, -1.55, 0), Vector3(0, 1.55, 0)], [0.03, 0.03], "iron", 5)
	orb.blob(Vector3.ZERO, Vector3(0.36, 0.36, 0.36), "gem_blue", 12, 8)
	orb.blob(Vector3(1.0, 0, 0), Vector3(0.1, 0.1, 0.1), "gold_glint", 7, 5)
	_spin(b, "Armillary", c, orb, Vector3(0, 0.4, 0))
	# the long telescope over the rail, pointed north at the Wall
	tm.push(Transform3D(Basis(Vector3.UP, PI - deg_to_rad(b.spec.yaw)) * Basis(Vector3.RIGHT, -0.42), Vector3(0, top + 1.35, 0)))
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, 1.55)))
	for k in 3:
		tm.cyl(Vector3(0, k * 0.85, 0), 0.17 + 0.045 * k, 0.9, "copper" if k == 1 else "brass", 12)
		tm.cyl(Vector3(0, k * 0.85 + 0.82, 0), 0.23 + 0.045 * k, 0.1, "iron", 12)
	tm.pop()
	tm.pop()
	# compass rose on the front of the tower
	var y := b.h1 + 2.1
	p.push_at(Vector3(0, y, rr + 0.08))
	# a wheel of old oak set in the wall, the winds let into it in green copper
	p.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, -0.14)))
	J.slab(p, J.disc(1.02, 26, 0.012, 5), 0.0, 0.14, "timber_old", 9, 0.02)
	p.pop()
	_hoop(p, Vector3(0, 0, 0.02), 1.04, 0.055, "iron_rust", 2, 6, 26)
	_hoop(p, Vector3(0, 0, 0.02), 0.5, 0.018, "verdigris", 2, 4, 24)
	for k in 8:
		var long := 0.92 if k % 2 == 0 else 0.6
		p.push(Transform3D(Basis(Vector3.BACK, k * PI / 4), Vector3(0, 0, 0.012)))
		for q: float in [-1.0, 1.0]:
			var side := [Vector3(q * 0.13, 0.15, 0.004), Vector3(0, 0, 0.075)] if q < 0.0 else [Vector3(0, 0, 0.075), Vector3(q * 0.13, 0.15, 0.004)]
			p.tri(Vector3(0, long, 0.012), side[0], side[1], "verdigris" if k else "copper")
		p.pop()
	for k in 16:
		var a := TAU * k / 16.0 + PI / 16.0
		p.blob(Vector3(cos(a), sin(a), 0) * 0.86 + Vector3(0, 0, 0.012), Vector3(0.022, 0.022, 0.014), "iron_rust", 5, 3)
	p.pop()
	# maps pinned out to dry
	var l := _line(p, Vector3(-rr - 0.2, 2.6, 1.2), Vector3(-rr - 0.2 - 1.6, 2.3, -1.2), 0.1)
	_post(tm, Vector3(-rr - 1.8, 0, -1.2), 2.4, 0.1)
	for k in 3:
		_hung(p, _on_line(l, 0.08 + k * 0.31), _on_line(l, 0.34 + k * 0.31), 0.7, "parchment", r)


## The Relic Vault: a stepped tomb. No windows to speak of; a sealed eye over
## the door, and what's inside shines out of the top.
static func _vault(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	# battered pylons either side of the door
	for sx: float in [-1.0, 1.0]:
		tm.push_at(Vector3(b.door_x + sx * 2.5, 0, b.hd + 0.35))
		tm.lathe(Vector3.ZERO, [Vector2(1.5, 0), Vector2(1.05, 6.4), Vector2(1.25, 6.6), Vector2(1.25, 7.0), Vector2(0, 7.0)], 4, "stone_dark", Vector3.ZERO, false, 1.0, PI / 4)
		var s := BoxShape3D.new()
		s.size = Vector3(1.9, 6.0, 1.9)
		tm.add_shape(s, Transform3D(Basis(), Vector3(0, 3.0, 0)))
		tm.pop()
		for k in 4:
			p.push_at(Vector3(b.door_x + sx * 2.5, 1.6 + k * 1.2, b.hd + 0.35 + lerpf(1.06, 0.74, (1.6 + k * 1.2) / 6.4) + 0.04), 0, Vector3(-3, 0, 0))
			_rune(p, Vector3.ZERO, r, 0.62, "relic")
			p.pop()
	tm.box(Vector3(b.door_x, 5.0, b.hd + 0.3), Vector3(3.4, 2.0, 1.0), "stone_dark", Vector3.ZERO, false)
	# the seal: an eye that isn't quite shut
	var c := Vector3(b.door_x, 5.0, b.hd + 0.82)
	_disc(tm, c, 0.92, 0.14, "stone_big", 26)
	_hoop(p, c + Vector3(0, 0, 0.16), 0.8, 0.06, "brass", 2, 5, 24)
	p.push(Transform3D(Basis.from_scale(Vector3(1, 0.42, 0.3)), c + Vector3(0, 0, 0.16)))
	p.blob(Vector3.ZERO, Vector3(0.6, 0.6, 0.6), "relic", 16, 8)
	p.pop()
	p.box(c + Vector3(0, 0, 0.34), Vector3(0.09, 0.42, 0.06), "coal", Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		_chain(tm, c + Vector3(sx * 0.85, 0.1, 0.15), Vector3(b.door_x + sx * 2.0, 5.9, b.hd + 1.25), 0.2, 5, 0.1)
	# the light at the top, held in a claw
	var ry: float = (b.markers._ridge as Vector3).y
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([d * 0.9 + Vector3(0, ry - 0.1, 0), d * 1.15 + Vector3(0, ry + 0.9, 0), d * 0.7 + Vector3(0, ry + 1.9, 0), d * 0.25 + Vector3(0, ry + 2.3, 0)], [0.22, 0.18, 0.11, 0.02], "iron", 6)
	var shard := TownMesh.new()
	shard.lathe(Vector3.ZERO, [Vector2(0, -0.8), Vector2(0.45, -0.1), Vector2(0.36, 0.35), Vector2(0, 1.0)], 6, "relic")
	_spin(b, "VaultLight", Vector3(0, ry + 1.2, 0), shard, Vector3(0, 0.3, 0))
	b.lights.append([Vector3(0, ry + 1.4, 0), Color(0.7, 0.4, 1.0), 1.5, 10.0])
	# obelisks at the corners of the approach
	for sx: float in [-1.0, 1.0]:
		tm.lathe(Vector3(sx * (b.hw + 0.9), 0, b.hd + 0.2), [Vector2(0.62, 0), Vector2(0.62, 0.35), Vector2(0.42, 0.36), Vector2(0.28, 3.2), Vector2(0, 3.7)], 4, "stone_dark", Vector3.ZERO, true, 1.0, PI / 4)


## Chapel of the Long Way Home: a rose window over the door, buttresses down
## both sides, and a candle on the step for everyone still out.
static func _chapel(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var turret := signf(b._turret_at.x)
	var ry: float = (b.markers._ridge as Vector3).y
	var c := Vector3(-turret * 0.3, b.top_y + 0.9, b.top_hd + 0.03)
	var rad := 1.55
	_disc(tm, c - Vector3(0, 0, 0.02), rad, 0.05, "coal", 28)
	var glass := ["gem_blue", "gem_red", "gold_glint", "gem_violet"]
	for ring in 2:
		var r0: float = [0.42, 0.98][ring]
		var r1: float = [0.92, 1.45][ring]
		var n: int = [8, 16][ring]
		for k in n:
			var a0 := TAU * (k + 0.08) / n
			var a1 := TAU * (k + 0.92) / n
			var am := (a0 + a1) / 2
			var nn := [Vector3.BACK, Vector3.BACK, Vector3.BACK]
			var m: String = glass[(k + ring) % (2 if ring == 0 else 4)]
			var q := c + Vector3(0, 0, 0.05)
			var i0 := q + Vector3(cos(a0), sin(a0), 0) * r0
			var i1 := q + Vector3(cos(a1), sin(a1), 0) * r0
			var o0 := q + Vector3(cos(a0), sin(a0), 0) * r1 * 0.93
			var o1 := q + Vector3(cos(a1), sin(a1), 0) * r1 * 0.93
			var tip := q + Vector3(cos(am), sin(am), 0) * r1
			p.tri(i0, o0, o1, m, [], nn)
			p.tri(i0, o1, i1, m, [], nn)
			p.tri(o0, tip, o1, m, [], nn)
	_disc(p, c + Vector3(0, 0, 0.0), 0.36, 0.08, "gold_glint", 14)
	_hoop(tm, c + Vector3(0, 0, 0.06), rad, 0.13, "stone_warm", 2, 6, 30)
	_hoop(tm, c + Vector3(0, 0, 0.06), 0.95, 0.05, "stone_warm", 2, 5, 24)
	_hoop(tm, c + Vector3(0, 0, 0.06), 0.39, 0.05, "stone_warm", 2, 5, 14)
	b.lights.append([c + Vector3(0, -0.4, 1.6), Color(0.75, 0.6, 1.0), 0.8, 6.0])
	# buttresses, each with a pinnacle
	for side: float in [-1.0, 1.0]:
		tm.push_at(Vector3(side * b.hw, 0, 0), side * 90.0)
		for k in 4:
			var t := -0.82 + k * 0.52
			if side == turret and t > 0.4:
				continue
			var x := -side * t * b.hd
			_buttress(tm, x, b.h1 - 0.5, "stone", 1.15, 0.6)
			tm.lathe(Vector3(x, b.h1 * 0.6, 0.85), [Vector2(0.3, 0), Vector2(0.24, 0.9), Vector2(0.32, 0.95), Vector2(0, 2.1)], 4, "stone_warm", Vector3.ZERO, false, 1.0, PI / 4)
		tm.pop()
	# the candles
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(b.door_x + sx * 1.75, 0, b.hd + 0.62)
		if sx == turret:
			at = Vector3(b.door_x + sx * 1.2, 0, b.hd + 1.7)
		for s in 3:
			p.box(at + Vector3(0, 0.12 + s * 0.24, -0.28 + (2 - s) * 0.0 + 0.16 * (1 - s)), Vector3(1.0 - s * 0.1, 0.24, 0.62 - s * 0.16), "stone_big", Vector3.ZERO, false)
		for k in 13:
			var s := k % 3
			W.candle(p, at + Vector3(r.randf_range(-0.42, 0.42), 0.24 + s * 0.24, 0.02 - s * 0.16 + r.randf_range(-0.04, 0.1)), r.randf_range(0.1, 0.32), false)


## The Stables: the hayloft open over the street with its hoist, and two carved
## horses' heads where the gable boards cross.
static func _stables(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var ry: float = (b.markers._ridge as Vector3).y
	# loft dormer, wide as a cart, full of hay
	var foot := b.top_y - 0.3
	var z := b.top_hd + 0.3
	var wide := 3.2
	tm.box(Vector3(b.door_x, foot + 1.2, z - 1.6), Vector3(wide, 2.4, 3.2), "boards", Vector3.ZERO, false)
	tm.push_at(Vector3(b.door_x, 0, z - 1.4), 90.0)
	var dy := tm.gable_roof(Vector3.ZERO, 3.6, wide, foot + 2.4, 0.95, b.spec.roof, 0.4, 0.05, 0.1, 0.16, "boards", false)
	tm.pop()
	p.box(Vector3(b.door_x, foot + 1.25, z + 0.02), Vector3(2.0, 1.9, 0.05), "ancient_dark", Vector3.ZERO, false)
	for k in 34:      # hay spilling over the sill, some of it on its way down
		var hx := b.door_x + r.randf_range(-0.92, 0.92)
		var hy := foot + 0.32 + r.randf_range(0.0, 0.75) * (1.0 - absf(hx - b.door_x) * 0.5)
		var way := Vector3(r.randf_range(-0.5, 0.5), r.randf_range(-0.5, 0.2), 0.35)
		p.tube([Vector3(hx, hy, z - 0.05) - way * 0.4, Vector3(hx, hy + 0.05, z + 0.08), Vector3(hx, hy, z + 0.02) + way * 0.6 - Vector3(0, 0.12, 0)], [0.03, 0.085, 0.01], "straw", 5)
	for sx: float in [-1.0, 1.0]:
		p.push_at(Vector3(b.door_x + sx * 1.02, foot + 1.25, z + 0.05), sx * 62.0)
		_leaf_door(p, sx, 1.0, 1.9, int(sx) + 5)
		p.pop()
	tm.box(Vector3(b.door_x, dy - 0.35, z + 0.7), Vector3(0.18, 0.2, 2.2), "timber", Vector3.ZERO, false)
	p.tube([Vector3(b.door_x + 0.0, dy - 0.45, z + 1.55), Vector3(b.door_x + 0.0, foot + 1.0, z + 1.55)], [0.025, 0.025], "rope", 4)
	_hoop(p, Vector3(b.door_x, dy - 0.55, z + 1.55), 0.14, 0.04, "iron", 0, 5, 12)
	TownMesh.Stones.block(p, Vector3(b.door_x, foot + 0.7, z + 1.55), Vector3(0.6, 0.55, 0.9), "straw", Vector3(0, 20, 4), 2, 0.07)
	# horse heads crossing at both gable peaks
	for sx: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			_horse_head(tm, Vector3(sx * (b.top_hw + 0.62), ry - 0.35, -s * 0.18), s)
	# horseshoe over the door, for luck, points up
	_zoom(p, Vector3(b.door_x, DH + 0.42, b.hd + 0.12), 0, 2.6, Vector3(0, 0, 180))
	W.horseshoe(p, Vector3.ZERO, 0)
	_unzoom(p)
	# trough, saddles on the rail, a hitching post
	_yard(b, tm)
	_yard(b, p)
	var x := _along(b, 0.1)
	tm.box(Vector3(x, 0.3, 1.0), Vector3(2.6, 0.12, 0.8), "wood")
	for sz: float in [-1.0, 1.0]:
		tm.box(Vector3(x, 0.5, 1.0 + sz * 0.38), Vector3(2.6, 0.5, 0.1), "wood", Vector3.ZERO, false)
		tm.box(Vector3(x + sz * 1.28, 0.42, 1.0), Vector3(0.12, 0.7, 0.85), "wood", Vector3.ZERO, false)
	p.box(Vector3(x, 0.62, 1.0), Vector3(2.45, 0.04, 0.7), "water", Vector3.ZERO, false)
	for k in 3:
		_post(tm, Vector3(x - 2.4 + k * 2.4, 0, 2.9), 1.15, 0.16, true)
	tm.box(Vector3(x, 1.1, 2.9), Vector3(5.0, 0.13, 0.13), "timber", Vector3.ZERO, false)
	for k in 2:
		W.saddle(p, Vector3(x - 1.2 + k * 2.4, 1.18, 2.9), 90)
	W.pitchfork(p, Vector3(x - 1.9, 0, 0.25), 0)
	W.wheelbarrow(p, Vector3(x + 2.2, 0, 1.4), 35)
	tm.pop()
	p.pop()
	for sx: float in [-1.0, 1.0]:      # stable doors, top half open, down the front
		var dx := b.door_x + sx * 3.4
		p.push_at(Vector3(dx, 0, b.hd + 0.06))
		p.box(Vector3(0, 1.95, 0.0), Vector3(1.36, 1.05, 0.03), "ancient_dark", Vector3.ZERO, false)      # the top half stands open
		for q: float in [-1.0, 1.0]:
			J.beam(p, Vector3(q * 0.75, 0, 0.05), Vector3(q * 0.75, 2.55, 0.05), 0.13, 0.12, "timber", 7 + int(q), {"arris": 0.02, "rough": 0.01, "up": Vector3.BACK})
		J.beam(p, Vector3(-0.92, 2.55, 0.06), Vector3(0.92, 2.58, 0.06), 0.17, 0.14, "timber", 12, {"arris": 0.024, "rough": 0.01, "up": Vector3.BACK})
		p.push_at(Vector3(-0.68, 0.74, 0.05))
		_leaf_door(p, 1.0, 1.36, 1.3, 9)
		p.pop()
		p.box(Vector3(0, 1.42, 0.06), Vector3(1.55, 0.12, 0.16), "timber", Vector3.ZERO, false)
		p.pop()


## A ledged and braced door leaf of silvered boards. Hinge at x 0, reaching to way * w.
static func _leaf_door(p: TownMesh, way: float, w: float, h: float, n: int) -> void:
	var r := J.dice(n + 900)
	var x := 0.0
	while x < w - 0.02:
		var bw: float = minf(r.randf_range(0.15, 0.27), w - x)
		if w - x - bw < 0.09:
			bw = w - x
		p.box(Vector3(way * (x + bw * 0.5), r.randf_range(-0.02, 0.02), 0.004 * r.randf()), Vector3(bw - 0.014, h * r.randf_range(0.97, 1.02), 0.045), "boards_barn" if r.randf() < 0.7 else "boards_grey", Vector3(0, 0, r.randf_range(-0.4, 0.4)), false)
		x += bw
	for y: float in [-0.36, 0.36]:
		J.beam(p, Vector3(way * 0.03, y * h, 0.045), Vector3(way * (w - 0.03), y * h, 0.045), 0.13, 0.045, "timber_old", n + int(y * 10.0), {"arris": 0.016, "rough": 0.006, "up": Vector3.BACK})
		p.box(Vector3(way * w * 0.34, y * h, 0.075), Vector3(w * 0.66, 0.045, 0.014), "iron_rust", Vector3.ZERO, false)
	J.beam(p, Vector3(way * 0.08, -0.29 * h, 0.045), Vector3(way * (w - 0.08), 0.29 * h, 0.045), 0.11, 0.04, "timber_old", n + 3, {"arris": 0.016, "rough": 0.006, "up": Vector3.BACK})


static func _horse_head(tm: TownMesh, foot: Vector3, s: float) -> void:
	## A flat carved head on a neck, looking outward along Z.
	var pts := [Vector3(0, 0, 0), Vector3(0, 0.55, s * 0.32), Vector3(0, 0.98, s * 0.5), Vector3(0, 1.12, s * 0.72)]
	tm.push(Transform3D(Basis.from_scale(Vector3(0.5, 1, 1)), foot))
	tm.tube(pts, [0.2, 0.2, 0.18, 0.15], "wood_dark", 6)
	tm.tube([Vector3(0, 1.12, s * 0.66), Vector3(0, 0.98, s * 0.98), Vector3(0, 0.88, s * 1.18)], [0.17, 0.12, 0.09], "wood_dark", 6)
	tm.tube([Vector3(0, 1.18, s * 0.62), Vector3(0, 1.42, s * 0.6)], [0.06, 0.01], "wood_dark", 4)
	tm.pop()


## The Shaft Wardens: a watch platform with a beacon on the roof, a horn to
## call people home, and a post with an arm for every way through.
static func _wardens(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var ry: float = (b.markers._ridge as Vector3).y
	var y := ry + 0.35
	var hx := 1.7
	var hz := 1.5
	var cx := -signf(b._stack_at.x) * 1.9
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_post(tm, Vector3(cx + sx * hx, b.top_y - 0.4, sz * hz), y - b.top_y + 3.1, 0.2)
			tm.box(Vector3(cx + sx * hx, y - 0.55, sz * (hz - 0.35)), Vector3(0.12, 1.2, 0.12), "timber", Vector3(sz * -40, 0, 0), false)
	tm.box(Vector3(cx, y, 0), Vector3(hx * 2 + 0.5, 0.18, hz * 2 + 0.5), "boards")
	for s: float in [-1.0, 1.0]:
		for yy: float in [0.55, 1.05]:
			tm.box(Vector3(cx, y + yy, s * hz), Vector3(hx * 2, 0.1, 0.1), "timber", Vector3.ZERO, false)
			tm.box(Vector3(cx + s * hx, y + yy, 0), Vector3(0.1, 0.1, hz * 2), "timber", Vector3.ZERO, false)
	tm.push_at(Vector3(cx, 0, 0))
	TownBuilding.hip_roof(tm, hx + 0.1, hz + 0.1, 0.5, 0.0, y + 2.65, 1.5, "shingle_moss", 0.45, 0.1)
	tm.pop()
	# beacon
	TownProps.fire_bowl(tm, Vector3(cx, y + 0.09, 0), 77)
	b.lights.append([Vector3(cx, y + 1.6, 0), Color(1.0, 0.6, 0.25), 1.8, 12.0])
	# the great horn, along the front rail
	var pts := []
	var rs := []
	for i in 13:
		var t := i / 12.0
		pts.append(Vector3(cx - 0.5 + t * 0.8, y + 1.2 + t * t * 0.7, hz + 0.1 + t * 1.4))
		rs.append(lerpf(0.05, 0.32, t * t))
	tm.tube(pts, rs, "old_bone", 10, true)
	var mouth: Vector3 = pts[12]
	var blow := (mouth - (pts[11] as Vector3)).normalized()
	var wide := blow.cross(Vector3.RIGHT).normalized()
	for i in 10:      # its throat
		var rim := func(k: int) -> Vector3: return mouth + wide.rotated(blow, TAU * k / 10.0) * float(rs[12])
		tm.tri(pts[8], rim.call(i), rim.call(i + 1), "wood_dark", [], [blow, blow, blow])
	for i in [4, 9]:
		p.tube([pts[i], (pts[i] as Vector3).lerp(pts[i + 1], 0.35)], [rs[i] + 0.025, rs[i] + 0.035], "brass", 10)
	# sixteen arms
	var at := Vector3(signf(cx) * (b.hw - 0.4), 0, b.hd + 1.35)
	_post(tm, at, 4.2, 0.2, true)
	for k in 16:
		var yy := 1.55 + k * 0.165
		var yaw := r.randf_range(-75, 75) + (180.0 if k % 2 else 0.0)
		p.push_at(at + Vector3(0, yy, 0), yaw)
		var len := r.randf_range(0.75, 1.05)
		var m: String = ["boards", "boards_grey", "sign_slab", "boards_blue", "boards_red"][k % 5]
		p.box(Vector3(len / 2 + 0.05, 0, 0.11), Vector3(len, 0.145, 0.04), m, Vector3(0, 0, r.randf_range(-3, 3)), false)
		p.box(Vector3(len + 0.05, 0, 0.11), Vector3(0.104, 0.104, 0.039), m, Vector3(0, 0, 45), false)
		p.pop()
	F.lantern(p, at + Vector3(0, 4.45, 0), "lantern_blue", 1.4)
	# ropes, picks and packs ready by the door
	for k in 3:
		_zoom(p, Vector3(b.door_x - signf(cx) * (1.55 + k * 0.55), 2.0, b.hd + 0.05), 0, 1.6)
		W.hanging_coil(p, Vector3.ZERO)
		_unzoom(p)
	W.backpack(p, Vector3(b.door_x - signf(cx) * 1.7, 0.02, b.hd + 0.5), 10, r)
	W.backpack(p, Vector3(b.door_x - signf(cx) * 2.35, 0.02, b.hd + 0.5), -14, r)
	W.pickaxe(p, Vector3(b.door_x - signf(cx) * 3.0, 0.5, b.hd + 0.25), 0, Vector3(-14, 0, 8))
	_zoom(p, Vector3(b.door_x, b.h1 + b.hu * 0.55, b.hd + b.jetty + 0.08), 0, 2.6)
	W.antlers(p, Vector3.ZERO, 0)
	_unzoom(p)


# ---------------------------------------------------------------- who lives there

## Keeps the town's lamps: ladder, oil, and a lamp of every colour he's mended.
static func _lamplighter(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var p := b.trade
	var glows := ["lantern", "lantern_rose", "lantern_blue", "lantern", "spring"]
	for k in 7:
		var x := lerpf(-b.hw - 0.2, b.hw + 0.2, k / 6.0)
		var y := b.h1 - 0.1 - 0.18 * (k % 2)
		F.lantern(p, Vector3(x, y, b.hd + b.jetty + 0.35), glows[k % 5], r.randf_range(0.9, 1.5))
		p.tube([Vector3(x, b.h1 + 0.3, b.hd + b.jetty), Vector3(x, b.h1 + 0.32, b.hd + b.jetty + 0.38)], [0.02, 0.02], "iron", 4)
	_yard(b, p)
	var lx := _along(b, 0.3)
	for sx: float in [-0.26, 0.26]:
		p.tube([Vector3(lx + sx, 0, 1.3), Vector3(lx + sx * 0.7, 5.4, 0.55)], [0.04, 0.035], "wood", 5)
	for k in 12:
		var t := (k + 0.7) / 12.6
		p.tube([Vector3(lx - 0.26, t * 5.4, lerpf(1.3, 0.55, t)), Vector3(lx + 0.26, t * 5.4, lerpf(1.3, 0.55, t))], [0.022, 0.022], "wood", 4)
	for k in 3:
		_street_lamp(p, Vector3(_along(b, -0.75) + (k - 1) * 0.75, 0, 1.0 + 0.3 * (k % 2)), glows[k + 1], 1.7 + 0.35 * k)
	F.barrel(p, Vector3(_along(b, 0.85), 0, 0.65))
	p.pop()


static func _street_lamp(p: TownMesh, at: Vector3, glow: String, h: float) -> void:
	p.lathe(at, [Vector2(0.16, 0), Vector2(0.12, 0.1), Vector2(0.045, 0.2), Vector2(0.04, h), Vector2(0, h)], 8, "iron")
	F.lantern(p, at + Vector3(0, h + 0.35, 0), glow, 1.2)


static func _fisher(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	_yard(b, tm)
	_yard(b, p)
	# the boat, keel up on trestles
	var x := _along(b, -0.2)
	_boat(tm, Vector3(x, 0.6, 1.5), 90, 3.6)
	for sx: float in [-1.1, 1.1]:
		tm.box(Vector3(x + sx, 0.42, 1.5), Vector3(0.12, 0.12, 1.4), "timber", Vector3.ZERO, false)
		for sz: float in [-0.55, 0.55]:
			tm.box(Vector3(x + sx, 0.2, 1.5 + sz), Vector3(0.1, 0.5, 0.1), "timber", Vector3(sz * 20, 0, 0), false)
	tm.pop()
	p.pop()
	# the catch, drying along the eave
	var z := b.hd + 0.75
	var l := _line(p, Vector3(-b.hw + 0.1, 2.55, z), Vector3(b.door_x - 1.25, 2.55, z), 0.08)
	var l2 := _line(p, Vector3(b.door_x + 1.35, 2.55, z), Vector3(b.hw - 0.1, 2.55, z), 0.08)
	for q: Array in [l, l2]:
		var n := int((q[0] as Vector3).distance_to(q[-1]) / 0.27)
		for k in n:
			_fish(p, _on_line(q, (k + 0.5) / n), r.randf_range(0.36, 0.55), r)
	for x2: float in [-b.hw + 0.1, b.door_x - 1.25, b.door_x + 1.35, b.hw - 0.1]:
		_post(tm, Vector3(x2, 0, z), 2.6, 0.09)
	# a net over the front of the house, corks and all; the big one over the door
	_net(p, Vector3(b.hw - 0.2, 0, b.hd + 0.09), -2.0, 2.4, 1.0)
	p.push_at(_emblem(b) + Vector3(0, 0, 0.15), 0, Vector3(0, 0, 90))
	_fish(p, Vector3(0, 0.75, 0), 1.5, r)
	p.pop()
	W.bucket(p, Vector3(b.door_x + 1.9, 0, b.hd + 0.4), true)
	for k in 2:
		p.push_at(Vector3(-b.hw + 0.35 + 0.3 * k, 0, b.hd + 0.3), 0, Vector3(-6, 0, 3 - 6 * k))
		p.cyl(Vector3.ZERO, 0.03, 2.4, "wood", 6)
		p.box(Vector3(0, 2.65, 0), Vector3(0.2, 0.75, 0.04), "boards_blue", Vector3.ZERO, false)
		p.pop()


static func _fish(p: TownMesh, top: Vector3, s: float, r: RandomNumberGenerator) -> void:
	## Hung by the tail.
	p.push_at(top, r.randf_range(-30, 30))
	p.push(Transform3D(Basis.from_scale(Vector3(1, 1, 0.45)), Vector3.ZERO))
	p.lathe(Vector3(0, -s, 0), [Vector2(0, 0), Vector2(0.09 * s, 0.05 * s), Vector2(0.17 * s, 0.3 * s), Vector2(0.13 * s, 0.6 * s), Vector2(0.03 * s, 0.86 * s), Vector2(0, 0.88 * s)], 8, "steel")
	p.pop()
	for f: float in [1.0, -1.0]:
		var n := Vector3(0, 0, f)
		for sx: float in [-1.0, 1.0]:
			p.tri(Vector3(0, -0.16 * s, 0.004 * f), Vector3(sx * 0.16 * s, 0.05 * s, 0.004 * f), Vector3(0, -0.03 * s, 0.004 * f), "mail", [], [n, n, n])
		p.tri(Vector3(0.12 * s, -0.5 * s, 0), Vector3(0.27 * s, -0.4 * s, 0), Vector3(0.14 * s, -0.68 * s, 0), "mail", [], [n, n, n])
	p.pop()


static func _net(p: TownMesh, at: Vector3, w: float, top: float, bottom: float) -> void:
	var n := 7
	for i in n + 1:
		for s: float in [-1.0, 1.0]:
			var x0 := w * i / n
			var x1 := clampf(x0 + s * absf(w) * 0.55, minf(0, w), maxf(0, w))
			var full := absf(x1 - x0) / (absf(w) * 0.55)
			if full < 0.05:
				continue
			p.tube([at + Vector3(x0, top, 0), at + Vector3(x1, lerpf(top, bottom, full), 0.05)], [0.008, 0.008], "rope", 3)
	p.tube([at + Vector3(0, top, 0), at + Vector3(w, top, 0)], [0.015, 0.015], "rope", 4)
	for i in n + 1:
		p.blob(at + Vector3(w * i / n, top, 0.02), Vector3(0.06, 0.05, 0.06), "bread", 6, 4)


static func _boat(tm: TownMesh, at: Vector3, yaw: float, long: float) -> void:
	## Upside down, keel to the sky.
	tm.push_at(at, yaw)
	var n := 10
	var m := 6
	var g := []
	for i in n + 1:
		var t := i / float(n) * 2.0 - 1.0
		var wd := 0.72 * pow(1.0 - pow(absf(t), 2.6), 0.6)
		var row := []
		for j in m + 1:
			var a := PI * j / m
			row.append(Vector3(cos(a) * wd, sin(a) * 0.62 * (1.0 - 0.25 * t * t) - 0.12 * t * t, t * long / 2))
		g.append(row)
	for i in n:
		for j in m:
			var nn := Vector3(cos(PI * (j + 0.5) / m), sin(PI * (j + 0.5) / m), 0)
			tm.quad(g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1], "boards_blue" if j in [0, 5] else "boards",
				[Vector2(i * 0.36, j * 0.26), Vector2(i * 0.36 + 0.36, j * 0.26), Vector2(i * 0.36 + 0.36, j * 0.26 + 0.26), Vector2(i * 0.36, j * 0.26 + 0.26)], [nn, nn, nn, nn])
	tm.tube([Vector3(0, 0.45, -long / 2), Vector3(0, 0.64, -long * 0.3), Vector3(0, 0.66, long * 0.3), Vector3(0, 0.45, long / 2)], _even(4, 0.05), "timber", 5)
	var s := BoxShape3D.new()
	s.size = Vector3(1.4, 1.2, long)
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, 0, 0)))
	tm.pop()


static func _gardener(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	_yard(b, tm)
	_yard(b, p)
	# raised beds, bean poles, pumpkins
	for k in 3:
		var x := _along(b, -0.72 + k * 0.72)
		for e: Array in [[Vector3(x, 0.18, 0.75), Vector3(1.5, 0.36, 0.09)], [Vector3(x, 0.18, 2.65), Vector3(1.5, 0.36, 0.09)], [Vector3(x - 0.72, 0.18, 1.7), Vector3(0.09, 0.36, 1.9)], [Vector3(x + 0.72, 0.18, 1.7), Vector3(0.09, 0.36, 1.9)]]:
			tm.box(e[0], e[1], "timber", Vector3.ZERO, false)
		p.box(Vector3(x, 0.24, 1.7), Vector3(1.4, 0.1, 1.85), "leather_dark", Vector3.ZERO, false)
		for j in 8:
			var q := Vector3(x + (0.35 if j % 2 else -0.35), 0.28, 0.95 + int(j / 2) * 0.5)
			match k:
				0: p.herb("bush", q, 0.62, r.randf() * TAU, Color(0.5, 0.75, 0.35))
				1:
					p.tube([q, Vector3(x, 2.1, 1.7)], [0.02, 0.015], "wood", 4)
					p.herb("ivy", q + Vector3(0, 0.6, 0), 0.6, r.randf() * TAU)
					p.herb("ivy", q.lerp(Vector3(x, 2.1, 1.7), 0.6), 0.6, r.randf() * TAU)
				_:
					if j % 3 == 0:
						_pumpkin(p, q + Vector3(0, 0.08, 0), r.randf_range(0.22, 0.34))
					else:
						p.herb("flowers", q, 0.9, r.randf() * TAU, Color(0.95, 0.75, 0.3))
	tm.pop()
	p.pop()
	W.wheelbarrow(p, Vector3(b.door_x + 2.1, 0, b.hd + 1.2), 60)
	_rose_arch(b, r)


static func _pumpkin(p: TownMesh, c: Vector3, s: float) -> void:
	for k in 7:
		var a := TAU * k / 7.0
		p.blob(c + Vector3(cos(a) * s * 0.42, s * 0.62, sin(a) * s * 0.42), Vector3(0.58, 0.72, 0.58) * s, "cloth_orange", 8, 5)
	p.tube([c + Vector3(0, s * 1.2, 0), c + Vector3(s * 0.15, s * 1.65, 0)], [s * 0.12, s * 0.07], "leaf_dark", 5)


static func _rose_arch(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var p := b.trade
	var z := b.hd + 1.7
	for s: float in [-0.3, 0.3]:
		var pts := [Vector3(b.door_x - 1.35, 0, z + s), Vector3(b.door_x - 1.35, 2.0, z + s)]
		pts.append_array(_ring(Vector3(b.door_x, 2.05, z + s), 1.35, 2, 10, PI, 0.0))
		pts.append(Vector3(b.door_x + 1.35, 0, z + s))
		p.tube(pts, _even(pts.size(), 0.035), "wood", 5)
	for k in 30:
		var t := k / 29.0
		var q: Vector3
		if t < 0.28:
			q = Vector3(b.door_x - 1.38, t / 0.28 * 2.0, z)
		elif t > 0.72:
			q = Vector3(b.door_x + 1.38, (1.0 - t) / 0.28 * 2.0, z)
		else:
			var a := PI * (1.0 - (t - 0.28) / 0.44)
			q = Vector3(b.door_x + cos(a) * 1.4, 2.05 + sin(a) * 1.4, z)
		p.herb("ivy", q + Vector3(0, 0, r.randf_range(-0.2, 0.2)), r.randf_range(0.7, 0.95), r.randf() * TAU)
		if k % 2 == 0:
			p.herb("flowers", q + Vector3(0, -0.05, r.randf_range(-0.2, 0.25)), 0.6, r.randf() * TAU, Color(0.9, 0.35, 0.45))


static func _woodcutter(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	_yard(b, tm)
	_yard(b, p)
	# a wall of split logs under its own roof
	_lean_to(b, 0, b.d - 1.0, 1.5, 2.9, 2.3, "shingle_wood")
	var half := (b.d - 1.6) / 2
	var n := int(half * 2 / 0.27)
	for row in 7:
		for k in n:
			var x := -half + (k + 0.5 + 0.5 * (row % 2)) * 0.27
			if x > half:
				continue
			var rad := r.randf_range(0.115, 0.14)
			tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, r.randf() * TAU), Vector3(x, 0.14 + row * 0.235, 0.25 + r.randf_range(-0.04, 0.06))))
			tm.cyl(Vector3.ZERO, rad, 0.75, "bark", 6, -1.0, false, false)
			tm.cyl(Vector3(0, 0.74, 0), rad * 0.94, 0.02, "log", 6)
			tm.pop()
	# the block, the axe in it, chips all round
	var bx := _along(b, 0.4)
	tm.cyl(Vector3(bx, 0, 2.5), 0.4, 0.55, "bark", 11, -1.0, true, false)
	tm.cyl(Vector3(bx, 0.54, 2.5), 0.38, 0.03, "log", 11)
	W.axe(p, Vector3(bx + 0.55, 1.15, 2.5), 0, Vector3(0, 0, 135), 0.95)
	for k in 14:
		p.box(Vector3(bx + r.randf_range(-1, 1), 0.03, 2.5 + r.randf_range(-0.7, 0.7)), Vector3(0.16, 0.03, 0.06), "log", Vector3(0, r.randf_range(0, 180), 0), false)
	for k in 3:
		tm.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(_along(b, -0.45) + 1.4, 0.24 + (0.4 if k == 2 else 0.0), 2.3 + (0.25 if k == 2 else 0.5 * k))))
		tm.cyl(Vector3.ZERO, 0.24, 2.8, "bark", 9)
		tm.pop()
	tm.pop()
	p.pop()
	# the two-man saw over the door
	var c := _emblem(b) + Vector3(0, 0, 0.12)
	p.box(c, Vector3(1.7, 0.16, 0.03), "steel", Vector3.ZERO, false)
	for k in 14:
		var x := (k - 6.5) * 0.12
		p.tri(c + Vector3(x - 0.06, -0.08, 0.015), c + Vector3(x + 0.06, -0.08, 0.015), c + Vector3(x, -0.19, 0.015), "steel", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
	for sx: float in [-1.0, 1.0]:
		p.cyl(c + Vector3(sx * 0.9, -0.15, 0), 0.04, 0.42, "wood", 6)


## Lives in one. Nobody is sure whether it was built or grown.
static func _mushrooms(b: TownBuilding, r: RandomNumberGenerator) -> void:
	Landmarks.mushroom(b, r)


static func _beekeeper(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	_yard(b, tm)
	_yard(b, p)
	tm.box(Vector3(0, 0.72, 1.3), Vector3(b.d - 0.4, 0.1, 0.9), "wood")
	for k in 4:
		tm.box(Vector3(lerpf(-b.hd + 0.6, b.hd - 0.6, k / 3.0), 0.36, 1.3), Vector3(0.12, 0.72, 0.7), "timber", Vector3.ZERO, false)
	for k in 5:
		_skep(p, Vector3(lerpf(-b.hd + 0.8, b.hd - 0.8, k / 4.0), 0.77, 1.3), r.randf_range(0.85, 1.1))
	_lean_to(b, 0, b.d - 0.4, 2.0, 2.9, 2.35, "thatch")
	for k in 9:
		p.herb("flowers" if k % 2 else "spikes", Vector3(lerpf(-b.hd, b.hd, k / 8.0), 0, 2.5 + r.randf_range(-0.2, 0.3)), 1.0, r.randf() * TAU, [Color(0.95, 0.8, 0.3), Color(0.65, 0.5, 0.9)][k % 2])
	tm.pop()
	p.pop()
	# honeycomb over the door, dripping
	var c := _emblem(b, 1.5)
	for e: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(-1, 0), Vector2(0.5, 0.87), Vector2(-0.5, 0.87), Vector2(0.5, -0.87), Vector2(-0.5, -0.87)]:
		p.push(Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, PI / 6), c + Vector3(e.x * 0.44, e.y * 0.44, 0)))
		p.lathe(Vector3.ZERO, [Vector2(0.24, 0), Vector2(0.24, 0.16), Vector2(0.18, 0.16), Vector2(0.18, 0.07), Vector2(0, 0.07)], 6, "cheese")
		p.pop()
	_bee(p, c + Vector3(0.75, 0.45, 0.3), 0.2)
	_bee(p, c + Vector3(-0.8, -0.2, 0.35), 0.17)
	for k in 5:
		W.jar(p, Vector3(b.door_x + 1.35 + k * 0.24, 0.98, b.hd + 0.35), "glass_amber", 1.3)
	p.box(Vector3(b.door_x + 1.85, 0.94, b.hd + 0.35), Vector3(1.4, 0.07, 0.36), "wood", Vector3.ZERO, false)
	for sx: float in [1.3, 2.4]:
		p.box(Vector3(b.door_x + sx, 0.47, b.hd + 0.35), Vector3(0.08, 0.94, 0.3), "wood_dark", Vector3.ZERO, false)


static func _skep(p: TownMesh, at: Vector3, s: float) -> void:
	var prof := []
	for k in 9:
		var a := PI / 2 * k / 9.0
		prof.append(Vector2(cos(a) * 0.34 * s, (k * 0.075) * s))
		prof.append(Vector2(cos(a) * 0.34 * s + 0.03, (k * 0.075 + 0.04) * s))
	prof.append(Vector2(0, 0.7 * s))
	p.lathe(at, prof, 12, "straw")
	p.blob(at + Vector3(0, 0.12 * s, 0.34 * s), Vector3(0.08, 0.06, 0.04), "coal", 7, 4)


static func _bee(p: TownMesh, at: Vector3, s: float) -> void:
	for k in 4:
		p.blob(at + Vector3((k - 1.5) * 0.42 * s, 0, 0), Vector3(0.34, 0.5 - 0.05 * absf(k - 1.5), 0.5) * s, "cheese" if k % 2 else "coal", 8, 5)
	for sz: float in [-1.0, 1.0]:
		p.blob(at + Vector3(0, 0.55 * s, sz * 0.35 * s), Vector3(0.28, 0.45, 0.05) * s, "glass_clear", 7, 4)


static func _potter(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	_yard(b, tm)
	_yard(b, p)
	# bottle kiln
	var x := _along(b, -0.45)
	tm.lathe(Vector3(x, 0, 1.75), [Vector2(1.35, 0), Vector2(1.45, 0.9), Vector2(1.3, 1.9), Vector2(0.8, 3.0), Vector2(0.45, 4.0), Vector2(0.4, 4.8), Vector2(0.5, 4.9), Vector2(0.5, 5.05), Vector2(0.3, 5.05), Vector2(0, 4.7)], 16, "brick", Vector3.ZERO, true)
	for y: float in [0.9, 1.9, 3.0]:
		tm.cyl(Vector3(x, y, 1.75), {0.9: 1.48, 1.9: 1.33, 3.0: 0.83}[y], 0.09, "iron", 16, -1.0, false, false)
	b.smoke_points.append(tm.xf * Vector3(x, 5.3, 1.75))
	p.push_at(Vector3(x, 0.0, 3.17))
	p.box(Vector3(0, 0.45, -0.12), Vector3(0.7, 0.8, 0.14), "coal", Vector3.ZERO, false)
	p.flame(Vector3(0, 0.08, 0.02), 0.7, 0.75)
	p.pop()
	# shelves of ware
	var sx := _along(b, 0.55)
	for y: float in [0.45, 1.2, 1.95]:
		tm.box(Vector3(sx, y, 0.4), Vector3(2.4, 0.07, 0.5), "wood", Vector3.ZERO, false)
		for k in 5:
			var kind: String = ["jar", "urn", "bowl", "jar", "beehive"][(k + int(y * 2)) % 5]
			if not p.Pottery.SHAPES.has(kind):
				kind = "jar"
			p.pot(kind, Vector3(sx - 0.95 + k * 0.47, y + 0.035, 0.4), r.randi(), 1.0, {"size": r.randf_range(0.3, 0.44), "collide": false, "lid": false, "moss": 0.0})
	for e: float in [-1.2, 1.2]:
		tm.box(Vector3(sx + e, 1.05, 0.4), Vector3(0.08, 2.1, 0.5), "timber", Vector3.ZERO, false)
	tm.pop()
	p.pop()
	for sx2: float in [-1.0, 1.0]:
		p.pot("pithos", Vector3(b.door_x + sx2 * 1.55, 0, b.hd + 0.75), r.randi(), 1.0, {"size": 1.15, "moss": 0.0, "plant": "bush"})
	p.pot("urn", Vector3(b.hw - 0.6, 0, b.hd + 0.7), r.randi(), 1.0, {"size": 0.8, "moss": 0.0})


static func _quilter(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	# quilts from the upstairs windows, one on the frame outside
	var y := b.h1 + b.hu * 0.32
	for k in 2:
		_quilt(p, Vector3((k * 2 - 1) * b.hw * 0.56, y, b.hd + b.jetty + 0.2), 1.3, 1.25, r)
	_yard(b, tm)
	_yard(b, p)
	for k in 2:
		var x := _along(b, -0.5 + k * 0.95)
		for sx: float in [-1.15, 1.15]:
			_post(tm, Vector3(x + sx, 0, 1.5), 2.35, 0.12, true)
		tm.box(Vector3(x, 2.3, 1.5), Vector3(2.5, 0.1, 0.1), "timber", Vector3.ZERO, false)
		_quilt(p, Vector3(x, 2.25, 1.56), 2.0, 1.9, r)
		_quilt_back(p, Vector3(x, 2.25, 1.55), 2.0, 1.9)
	W.basket(p, Vector3(_along(b, 0.0), 0, 0.8), "yarn", r, 1.6)
	tm.pop()
	p.pop()
	W.spinning_wheel(p, Vector3(b.door_x + 2.0, 0, b.hd + 0.75), 20)


static func _quilt(p: TownMesh, top: Vector3, w: float, h: float, r: RandomNumberGenerator) -> void:
	var nx := 6
	var ny := maxi(4, int(h / w * nx))
	var pal := ["cloth_rust", "cloth_oat", "cloth_slate", "cloth_brown", "cloth_moss", "cloth_wine"]
	var o := r.randi() % 6
	var n := [Vector3.BACK, Vector3.BACK, Vector3.BACK]
	for i in nx:
		for j in ny:
			var a := top + Vector3(-w / 2 + w * i / nx, -h * j / ny, 0.02 * sin(i * 1.3))
			var c := a + Vector3(w / nx, -h / ny, 0.0)
			var uv := [Vector2(0.3, 0.3), Vector2(0.5, 0.3), Vector2(0.5, 0.5)]
			# four triangles to a block, turned to make pinwheels, plain blocks between
			var dye: String = pal[(i / 2 * 5 + j / 2 * 3 + o) % 6]
			var ground := "cloth_oat" if dye != "cloth_oat" else "cloth_slate"
			var tr := Vector3(c.x, a.y, a.z)
			var bl := Vector3(a.x, c.y, a.z)
			if (i + j) % 2 == 0:
				p.tri(a, tr, c, dye, uv, n)
				p.tri(a, c, bl, ground, uv, n)
			else:
				p.tri(a, tr, bl, dye, uv, n)
				p.tri(tr, c, bl, ground, uv, n)


static func _quilt_back(p: TownMesh, top: Vector3, w: float, h: float) -> void:
	var n := Vector3.FORWARD
	p.quad(top + Vector3(-w / 2, 0, -0.02), top + Vector3(w / 2, 0, -0.02), top + Vector3(w / 2, -h, -0.02), top + Vector3(-w / 2, -h, -0.02), "cloth_cream", [Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.8, 0.8), Vector2(0.2, 0.8)], [n, n, n, n])


static func _stargazer(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	Landmarks.observatory(b, r)
	# stars nailed to the wall, a moon over the door
	for k in 16:
		var q := Vector3(r.randf_range(-b.top_hw + 0.4, b.top_hw - 0.4), r.randf_range(b.h1 + 0.35, b.top_y - 0.3), b.hd + b.jetty + 0.07)
		_star(p, q, r.randf_range(0.09, 0.2))
	var m := _emblem(b, 1.2) + Vector3(0, 0, 0.1)
	var pts := []
	var rs := []
	for i in 15:
		var a := lerpf(-2.2, 2.2, i / 14.0) + PI
		pts.append(m + Vector3(cos(a) * 0.42, sin(a) * 0.42, 0))
		rs.append(0.015 + 0.14 * sin(PI * i / 14.0))
	p.tube(pts, rs, "gold_glint", 7)
	_yard(b, p)
	TownDetails.spyglass_spot(b.node, p.xf * Transform3D(Basis(Vector3.UP, deg_to_rad(40.0)), Vector3(_along(b, 0.3), 0, 1.4)))
	F.stool(p, Vector3(_along(b, 0.05), 0, 1.0))
	p.pop()


static func _star(p: TownMesh, c: Vector3, s: float) -> void:
	for k in 5:
		var a := PI / 2 + TAU * k / 5.0
		var l := a + PI / 5
		var q := a - PI / 5
		p.tri(c + Vector3(cos(a), sin(a), 0) * s, c + Vector3(cos(l), sin(l), 0) * s * 0.42, c + Vector3(0, 0, 0.04), "gold_glint", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
		p.tri(c + Vector3(cos(a), sin(a), 0) * s, c + Vector3(cos(q), sin(q), 0) * s * 0.42, c + Vector3(0, 0, 0.04), "gold_glint", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])


static func _birds(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	_yard(b, tm)
	_yard(b, p)
	# dovecote on a post
	var c := Vector3(_along(b, -0.1), 0, 1.7)
	_post(tm, c, 3.0, 0.24, true)
	for k in 4:
		tm.box(c + Vector3(0, 2.6, 0), Vector3(0.1, 1.1, 0.1), "timber", Vector3(30, k * 90, 0), false)
	tm.lathe(c + Vector3(0, 3.0, 0), [Vector2(0, 0), Vector2(1.0, 0), Vector2(1.0, 0.08), Vector2(0.75, 0.08), Vector2(0.72, 1.7), Vector2(0, 1.7)], 8, "cloth_bed")
	tm.lathe(c + Vector3(0, 3.85, 0), [Vector2(0.72, 0), Vector2(0.98, 0), Vector2(0.98, 0.07), Vector2(0.72, 0.07)], 8, "boards_blue")
	tm.cone_roof(c + Vector3(0, 4.7, 0), 0.95, 1.6, b.spec.roof, 8, Vector3.ZERO, 0.25)
	for lv in 2:
		for k in 8:
			var a := TAU * (k + 0.5) / 8.0
			var q := c + Vector3(cos(a) * 0.69, 3.42 + lv * 0.82, sin(a) * 0.69)
			p.push_at(q, rad_to_deg(atan2(cos(a), sin(a))))
			_disc(p, Vector3(0, 0, 0), 0.14, 0.03, "coal", 10)
			p.pop()
			if (k * 3 + lv) % 4 == 0:
				_dove(p, c + Vector3(cos(a) * 0.88, 3.1 + lv * 0.84, sin(a) * 0.88), rad_to_deg(atan2(cos(a), sin(a))) + r.randf_range(-40, 40), 1.0)
	tm.pop()
	p.pop()
	# bird boxes all over the front, no two alike
	for k in 7:
		var q := Vector3(lerpf(-b.top_hw + 0.55, b.top_hw - 0.55, k / 6.0), (b.h1 + 0.35 if b.floors > 1 else 1.0) + r.randf_range(0.0, 0.25), b.hd + b.jetty + 0.14)
		var m: String = ["boards_red", "boards_blue", "cloth_bed", "boards", "boards_grey"][k % 5]
		p.box(q, Vector3(0.28, 0.32, 0.24), m, Vector3.ZERO, false)
		for s: float in [-1.0, 1.0]:
			p.box(q + Vector3(s * 0.1, 0.22, 0.02), Vector3(0.28, 0.04, 0.34), "wood_dark", Vector3(0, 0, -s * 40), false)
		_disc(p, q + Vector3(0, 0.03, 0.115), 0.055, 0.02, "coal", 8)
	var ry: float = (b.markers._ridge as Vector3).y
	for k in 6:
		var x := lerpf(-b.top_hw * 0.8, b.top_hw * 0.8, (k + r.randf_range(-0.3, 0.3)) / 5.0)
		_dove(p, b.on_roof(x, 1.0, 1.0) + Vector3(0, 0.12, 0), r.randf_range(-60, 60), 1.1)


static func _dove(p: TownMesh, at: Vector3, yaw: float, s: float) -> void:
	p.push_at(at, yaw)
	p.push(Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO))
	p.blob(Vector3(0, 0.12, 0), Vector3(0.075, 0.08, 0.14), "feather", 8, 5)
	p.blob(Vector3(0, 0.24, 0.11), Vector3(0.05, 0.055, 0.055), "feather", 7, 4)
	p.lathe(Vector3(0, 0.235, 0.17), [Vector2(0.015, 0), Vector2(0, 0.03)], 4, "cloth_orange")
	p.box(Vector3(0, 0.11, -0.19), Vector3(0.09, 0.015, 0.16), "feather", Vector3(12, 0, 0), false)
	p.pop()
	p.pop()


static func _candles(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	# candles in pairs on the dipping racks
	_yard(b, tm)
	_yard(b, p)
	for k in 2:
		var x := _along(b, -0.55 + k * 1.0)
		for sx: float in [-1.0, 1.0]:
			_post(tm, Vector3(x + sx, 0, 1.4), 2.0, 0.1, true)
		for z: float in [1.1, 1.4, 1.7]:
			p.tube([Vector3(x - 1.05, 1.95, z), Vector3(x + 1.05, 1.95, z)], [0.02, 0.02], "wood", 5)
			for j in 9:
				var h := r.randf_range(0.45, 0.62)
				p.lathe(Vector3(x - 0.9 + j * 0.225, 1.88 - h, z), [Vector2(0, 0), Vector2(0.045, 0.02), Vector2(0.03, h * 0.9), Vector2(0, h)], 6, ["wax", "cheese", "cloth_rose"][(j + k) % 3])
	F.cauldron(p, Vector3(_along(b, 0.0), 0, 2.4), "candle")
	tm.pop()
	p.pop()
	# the big one by the door, burning day and night
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(b.door_x + sx * 1.55, 0, b.hd + 0.7)
		var h := 1.9 if sx < 0 else 1.35
		tm.lathe(at, [Vector2(0.5, 0), Vector2(0.52, 0.08), Vector2(0.3, 0.12), Vector2(0.27, h * 0.8), Vector2(0.31, h * 0.86), Vector2(0.26, h), Vector2(0.15, h - 0.06), Vector2(0, h - 0.06)], 13, "cheese", Vector3.ZERO, true)
		for k in 4:
			var a := TAU * k / 4.0 + r.randf()
			var d := Vector3(cos(a), 0, sin(a)) * 0.29
			p.tube([at + d + Vector3(0, h * 0.95, 0), at + d * 1.02 + Vector3(0, h * r.randf_range(0.3, 0.7), 0)], [0.03, 0.055], "cheese", 6)
		p.tube([at + Vector3(0, h - 0.08, 0), at + Vector3(0, h + 0.08, 0)], [0.02, 0.015], "coal", 4)
		p.flame(at + Vector3(0, h + 0.0, 0), 0.4, 0.62)
	b.lights.append([Vector3(b.door_x, 2.2, b.hd + 1.2), Color(1.0, 0.75, 0.45), 1.0, 6.0])
	for k in 9:
		var x := lerpf(-b.hw + 0.5, b.hw - 0.5, k / 8.0)
		if absf(x - b.door_x) > 1.4:
			W.candle(p, Vector3(x, 1.4, b.hd + 0.17), r.randf_range(0.14, 0.3))


static func _cider(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	_yard(b, tm)
	_yard(b, p)
	# screw press
	var x := _along(b, 0.35)
	tm.box(Vector3(x, 0.4, 1.7), Vector3(1.7, 0.2, 1.3), "timber")
	for sx: float in [-0.75, 0.75]:
		_post(tm, Vector3(x + sx, 0, 1.7), 2.7, 0.2, true)
	tm.box(Vector3(x, 2.6, 1.7), Vector3(1.9, 0.3, 0.32), "timber", Vector3.ZERO, false)
	tm.cyl(Vector3(x, 1.4, 1.7), 0.1, 1.9, "wood_dark", 9)
	for k in 9:
		_hoop(p, Vector3(x, 1.5 + k * 0.12, 1.7), 0.115, 0.022, "wood_dark", 1, 4, 9)
	tm.box(Vector3(x, 3.1, 1.7), Vector3(1.7, 0.09, 0.09), "wood", Vector3(0, 25, 0), false)
	for k in 14:
		var a := TAU * k / 14.0
		tm.box(Vector3(x + cos(a) * 0.52, 0.9, 1.7 + sin(a) * 0.52), Vector3(0.05, 0.8, 0.18), "wood", Vector3(0, -rad_to_deg(a), 0), false)
	tm.cyl(Vector3(x, 1.28, 1.7), 0.48, 0.12, "wood_dark", 12)
	for y: float in [0.68, 1.12]:
		_hoop(p, Vector3(x, y, 1.7), 0.56, 0.025, "iron", 1, 4, 16)
	W.bucket(p, Vector3(x, 0, 2.6), false)
	# apples in heaps, barrels three high
	var hx := _along(b, -0.45)
	for lv in 4:
		for k in [14, 9, 5, 1][lv]:
			var a: float = TAU * k / [14, 9, 5, 1][lv] + lv * 0.4
			var d: float = [0.56, 0.38, 0.2, 0.0][lv]
			_zoom(p, Vector3(hx + cos(a) * d, 0.02 + lv * 0.15, 2.35 + sin(a) * d), 0, 2.4)
			W.apple(p, Vector3.ZERO, "apple" if (k + lv) % 4 else "apple_green")
			_unzoom(p)
	p.lathe(Vector3(hx, 0, 2.35), [Vector2(0.5, 0), Vector2(0.3, 0.3), Vector2(0, 0.5)], 9, "apple")
	for row in 2:
		for k in 3 - row:
			tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(hx - 0.85 + k * 0.86 + row * 0.43, 0.42 + row * 0.74, 0.25)))
			tm.lathe(Vector3.ZERO, [Vector2(0.33, 0), Vector2(0.42, 0.5), Vector2(0.33, 1.0), Vector2(0.28, 1.0), Vector2(0, 0.95)], 11, "wood")
			tm.cyl(Vector3(0, 0.2, 0), 0.395, 0.06, "iron", 11, -1.0, false, false)
			tm.cyl(Vector3(0, 0.76, 0), 0.39, 0.06, "iron", 11, -1.0, false, false)
			tm.pop()
	tm.pop()
	p.pop()
	# an apple the size of a pumpkin for a sign
	var c := _emblem(b) + Vector3(0, 0, 0.42 if b.floors > 1 else 0.1)
	p.lathe(c, [Vector2(0, -0.3), Vector2(0.2, -0.36), Vector2(0.4, -0.15), Vector2(0.46, 0.1), Vector2(0.36, 0.32), Vector2(0.15, 0.38), Vector2(0, 0.28)], 14, "apple")
	p.tube([c + Vector3(0, 0.28, 0), c + Vector3(0.06, 0.6, 0)], [0.03, 0.025], "bark", 5)
	p.blob(c + Vector3(0.24, 0.55, 0), Vector3(0.2, 0.04, 0.1), "leaf", 8, 3)
	p.tube([c + Vector3(0.06, 0.58, 0), c + Vector3(0.0, 0.75, -0.5)], [0.02, 0.02], "iron", 4)
	for k in 2:
		W.basket(p, Vector3(b.door_x + (k * 2 - 1) * 1.6, 0, b.hd + 0.6), "apples", r, 1.8)


static func _adventurer(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	# the skull of the one that nearly got away, over the door
	var c := _emblem(b, b.hu * 0.45) + Vector3(0, 0, 0.2)
	tm.blob(c + Vector3(0, 0.15, 0), Vector3(0.62, 0.58, 0.5), "old_bone", 14, 9)
	tm.blob(c + Vector3(0, -0.3, 0.3), Vector3(0.36, 0.34, 0.4), "old_bone", 12, 7)
	tm.box(c + Vector3(0, 0.3, 0.42), Vector3(0.95, 0.14, 0.2), "old_bone", Vector3(-20, 0, 0), false)
	for sx: float in [-1.0, 1.0]:
		tm.blob(c + Vector3(sx * 0.27, 0.1, 0.42), Vector3(0.15, 0.13, 0.1), "coal", 9, 5)
		tm.blob(c + Vector3(sx * 0.09, -0.24, 0.68), Vector3(0.045, 0.08, 0.04), "coal", 6, 4)
		for k in 3:
			tm.lathe(c + Vector3(sx * (0.08 + k * 0.11), -0.82 + k * 0.05, 0.56 - k * 0.1), [Vector2(0, 0), Vector2(0.055, 0.26), Vector2(0, 0.28)], 5, "old_bone")
	for sx: float in [-1.0, 1.0]:
		tm.tube([c + Vector3(sx * 0.5, 0.35, 0), c + Vector3(sx * 1.15, 0.75, 0.1), c + Vector3(sx * 1.45, 1.35, 0.35), c + Vector3(sx * 1.3, 1.95, 0.6)], [0.2, 0.17, 0.11, 0.015], "old_bone", 9)
	# claws for a fence, a sword left in a stone
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			var at := Vector3(b.door_x + sx * (1.5 + k * 0.55), 0, b.hd + 1.3 - 0.25 * k)
			tm.tube([at, at + Vector3(sx * 0.12, 0.7, 0.1), at + Vector3(-sx * 0.05, 1.35, 0.3)], [0.13, 0.1, 0.01], "old_bone", 7)
	_yard(b, p)
	_yard(b, tm)
	var x := _along(b, -0.2)      # clear of the turret
	TownProps.boulder(tm, Vector3(x, 0.3, 1.5), Vector3(0.75, 0.55, 0.65), 91)
	_zoom(p, Vector3(x, 1.75, 1.5), 0, 1.7, Vector3(0, 0, 172))
	W.sword(p, Vector3.ZERO, 0)
	_unzoom(p)
	for k in 3:
		var q := Vector3(_along(b, -0.8 + k * 0.4), 2.5 + 0.2 * (k % 2), 0.08)
		if k % 2:
			_zoom(p, q, 0, 1.5)
			W.heater_shield(p, Vector3.ZERO, 0, "boards_red", 1.0)
			_unzoom(p)
		else:
			W.round_shield(p, q, 0, "boards_blue", 0.5)
	tm.pop()
	p.pop()
	F.chest(p, Vector3(b.hw - 0.9, 0, b.hd + 0.6), 0, true)


static func _musician(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	# a lute as tall as the door leaning on the front
	_zoom(p, Vector3(b.hw - 0.85, 0.05, b.hd + 0.75), -8, 3.1)
	W.lute(p, Vector3.ZERO, 0, 12)
	_unzoom(p)
	# chimes under the whole eave, long to short like a set of pipes
	var n := 22
	for k in n:
		var x := lerpf(-b.hw + 0.2, b.hw - 0.2, k / float(n - 1))
		var len := 0.25 + 0.75 * absf(cos(k * 0.36))
		if absf(x - b.door_x) < 1.2:
			len = 0.22
		var top := Vector3(x, minf(b.h1, 3.75) - 0.25, b.hd + 0.62)
		p.tube([top, top - Vector3(0, 0.12, 0)], [0.006, 0.006], "rope", 3)
		p.cyl(top - Vector3(0, 0.12 + len, 0), 0.032, len, "brass" if k % 2 else "copper", 7)
	p.box(Vector3(0, minf(b.h1, 3.75) - 0.22, b.hd + 0.62), Vector3(b.w, 0.07, 0.07), "wood_dark", Vector3.ZERO, false)
	# somewhere for people to listen from
	_yard(b, tm)
	_yard(b, p)
	var x := _along(b, 0.0)
	tm.box(Vector3(x, 0.14, 1.4), Vector3(3.6, 0.28, 2.0), "boards")
	_drum(p, Vector3(x - 0.9, 0.28, 1.0), 0.42, 0.7, "cloth_red")
	_drum(p, Vector3(x - 0.15, 0.28, 0.85), 0.28, 0.5, "cloth_blue")
	F.stool(p, Vector3(x + 0.7, 0.28, 1.3))
	_awning(p, 3.2, x, 3.8, 2.2, ["cloth_teal", "cloth_gold"], 0.5)
	for sx: float in [-1.85, 1.85]:
		_post(tm, Vector3(x + sx, 0, 2.2), 2.65, 0.1)
	for k in 2:
		F.bench(p, Vector3(x, 0, 3.0 + k * 0.7), 0, 2.4)
	tm.pop()
	p.pop()


static func _drum(p: TownMesh, at: Vector3, rad: float, h: float, mat: String) -> void:
	p.cyl(at, rad, h, mat, 14)
	p.cyl(at + Vector3(0, h, 0), rad * 0.97, 0.02, "parchment", 14)
	_hoop(p, at + Vector3(0, h - 0.04, 0), rad + 0.01, 0.025, "wood", 1, 4, 14)
	_hoop(p, at + Vector3(0, 0.04, 0), rad + 0.01, 0.025, "wood", 1, 4, 14)
	for k in 10:
		var a0 := TAU * k / 10.0
		var a1 := TAU * (k + 0.5) / 10.0
		p.tube([at + Vector3(cos(a0) * rad, 0.05, sin(a0) * rad) * Vector3(1.03, 1, 1.03), at + Vector3(cos(a1) * rad * 1.03, h - 0.05, sin(a1) * rad * 1.03)], [0.01, 0.01], "rope", 3)


static func _painter(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	# a mural across the front: hills, a sun, the way out past the Wall
	var y0 := (b.h1 + 0.4) if b.floors > 1 else 0.65
	_yard(b, tm)
	_yard(b, p)
	var half := b.hd - 0.35
	var hh := 2.1
	var by := 0.75
	var c := Vector3(0, by, 0.03)
	var n := 24
	p.box(c + Vector3(0, hh / 2, -0.01), Vector3(half * 2, hh, 0.03), "rug_blue", Vector3.ZERO, false)
	_disc(p, c + Vector3(half * 0.35, hh * 0.66, 0.0), 0.42, 0.03, "cloth_gold", 20)
	for layer in 3:
		var m: String = ["cloth_purple", "cloth_teal", "cloth_green"][layer]
		var z := 0.022 + 0.008 * layer
		for i in n:
			var h := []
			for e in 2:
				var t := float(i + e) / n
				h.append(hh * (0.62 - 0.17 * layer) * (0.72 + 0.28 * sin(t * (9.0 - layer * 2.0) + layer * 2.1)))
			var x0 := lerpf(-half, half, float(i) / n)
			var x1 := lerpf(-half, half, float(i + 1) / n)
			p.quad(c + Vector3(x0, 0, z), c + Vector3(x1, 0, z), c + Vector3(x1, h[1], z), c + Vector3(x0, h[0], z), m, [Vector2(0.3, 0.3), Vector2(0.4, 0.3), Vector2(0.4, 0.4), Vector2(0.3, 0.4)], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	for e: Array in [[Vector3(0, hh, 0.02), Vector3(half * 2 + 0.2, 0.12, 0.1)], [Vector3(0, 0, 0.02), Vector3(half * 2 + 0.2, 0.12, 0.1)], [Vector3(-half, hh / 2, 0.02), Vector3(0.12, hh, 0.1)], [Vector3(half, hh / 2, 0.02), Vector3(0.12, hh, 0.1)]]:
		tm.box(c + e[0], e[1], "timber", Vector3.ZERO, false)
	# easel, pots and what got on the ground
	_easel(p, Vector3(_along(b, 0.4), 0, 2.2), 155, r)
	var paints := ["cloth_red", "cloth_gold", "cloth_blue", "cloth_green", "cloth_purple", "cloth_orange"]
	for k in 7:
		var at := Vector3(_along(b, -0.8) + 0.42 * k * -b.yard_side(), 0, 0.6 + 0.25 * (k % 2))
		p.lathe(at, [Vector2(0.13, 0), Vector2(0.15, 0.26), Vector2(0.13, 0.26), Vector2(0.12, 0.2), Vector2(0, 0.2)], 9, "clay")
		p.cyl(at + Vector3(0, 0.2, 0), 0.125, 0.015, paints[k % 6], 9)
		p.blob(at + Vector3(r.randf_range(-0.3, 0.3), 0.01, 0.5 + r.randf_range(0, 0.5)), Vector3(r.randf_range(0.08, 0.24), 0.008, r.randf_range(0.08, 0.2)), paints[(k + 2) % 6], 9, 2)
	tm.pop()
	p.pop()


static func _easel(p: TownMesh, at: Vector3, yaw: float, _r: RandomNumberGenerator) -> void:
	p.push_at(at, yaw)
	for sx: float in [-1.0, 1.0]:
		p.tube([Vector3(sx * 0.42, 0, 0.2), Vector3(sx * 0.08, 1.9, 0)], [0.025, 0.02], "wood", 5)
	p.tube([Vector3(0, 0, -0.6), Vector3(0, 1.8, 0)], [0.025, 0.02], "wood", 5)
	p.box(Vector3(0, 1.2, 0.12), Vector3(0.95, 0.75, 0.04), "cloth_bed", Vector3(-7, 0, 0), false)
	p.box(Vector3(0, 0.8, 0.18), Vector3(1.0, 0.05, 0.12), "wood", Vector3.ZERO, false)
	p.box(Vector3(0, 1.08, 0.155), Vector3(0.8, 0.28, 0.02), "cloth_green", Vector3(-7, 0, 0), false)
	p.box(Vector3(0, 1.36, 0.125), Vector3(0.8, 0.28, 0.02), "rug_blue", Vector3(-7, 0, 0), false)
	p.blob(Vector3(0.18, 1.36, 0.145), Vector3(0.09, 0.09, 0.01), "cloth_gold", 10, 3)
	p.pop()


static func _carver(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	_yard(b, tm)
	_yard(b, p)
	# half a figure still in its block
	var x := _along(b, 0.3)
	Stones.block(tm, Vector3(x, 0.65, 1.7), Vector3(1.15, 1.3, 1.0), "stone_big_cut", Vector3(0, 8, 0), 5, 0.06)
	tm.lathe(Vector3(x, 1.2, 1.7), [Vector2(0.42, 0), Vector2(0.36, 0.35), Vector2(0.42, 0.75), Vector2(0.46, 0.95), Vector2(0.16, 1.12), Vector2(0.13, 1.25)], 12, "ancient_statue")
	tm.blob(Vector3(x, 2.62, 1.72), Vector3(0.21, 0.27, 0.23), "ancient_statue", 11, 7)
	tm.tube([Vector3(x - 0.4, 2.08, 1.7), Vector3(x - 0.62, 1.6, 1.85), Vector3(x - 0.2, 1.45, 2.12)], [0.13, 0.11, 0.09], "ancient_statue", 8)
	tm.tube([Vector3(x + 0.4, 2.08, 1.7), Vector3(x + 0.72, 2.45, 1.8), Vector3(x + 0.62, 2.95, 1.9)], [0.13, 0.1, 0.08], "ancient_statue", 8)
	for sx: float in [-0.95, 0.95]:      # scaffold
		for sz: float in [1.05, 2.45]:
			_post(tm, Vector3(x + sx, 0, sz), 3.1, 0.09)
	for sz: float in [1.05, 2.45]:
		tm.box(Vector3(x, 1.3, sz), Vector3(2.2, 0.08, 0.3), "wood", Vector3.ZERO, false)
	var bx := _along(b, -0.55)
	for k in 5:
		Stones.block(tm, Vector3(bx + (k % 3 - 1) * 0.85 + (0.4 if k > 2 else 0.0), 0.28 + 0.52 * int(k / 3), 0.9), Vector3(0.8, 0.52, 0.6), "stone_big_cut" if k % 2 else "stone_warm_cut", Vector3(0, r.randf_range(-7, 7), 0), 4, 0.05)
	var s := BoxShape3D.new()
	s.size = Vector3(2.6, 1.0, 0.7)
	tm.add_shape(s, Transform3D(Basis(), Vector3(bx, 0.5, 0.9)))
	W.hammer(p, Vector3(bx, 1.1, 0.9), 0, Vector3(0, 0, 82), 0.4, 0.07)
	for k in 14:
		Stones.block(p, Vector3(x + r.randf_range(-1.2, 1.2), 0.04, 2.6 + r.randf_range(-0.3, 0.6)), Vector3.ONE * r.randf_range(0.08, 0.2), "stone_big_cut", Vector3(r.randf() * 90, r.randf() * 90, 0), 2, 0.2)
	tm.pop()
	p.pop()
	# lions, or perhaps dogs, either side of the door
	for sx: float in [-1.0, 1.0]:
		_stone_beast(tm, Vector3(b.door_x + sx * 1.65, 0, b.hd + 0.85))
	# a green-man face over the lintel
	var c := _emblem(b)
	_disc(tm, c, 0.5, 0.1, "stone_big", 16)
	tm.blob(c + Vector3(0, 0, 0.1), Vector3(0.3, 0.38, 0.16), "ancient_statue", 11, 7)
	tm.blob(c + Vector3(0, -0.02, 0.25), Vector3(0.06, 0.12, 0.08), "ancient_statue", 7, 5)
	for s2: float in [-1.0, 1.0]:
		p.blob(c + Vector3(s2 * 0.12, 0.08, 0.235), Vector3(0.05, 0.03, 0.02), "coal", 7, 3)
	for k in 9:
		var a := PI * (k - 0.5) / 8.0 * 1.35 - 0.4
		p.herb("ivy", c + Vector3(cos(a) * 0.42, sin(a) * 0.45, 0.1), 0.45, 0.0)


static func _stone_beast(tm: TownMesh, at: Vector3) -> void:
	var m := "ancient_statue"
	Stones.block(tm, at + Vector3(0, 0.2, 0), Vector3(0.75, 0.42, 0.95), "stone_big_cut", Vector3.ZERO, 4, 0.03)
	var o := at + Vector3(0, 0.4, 0)
	tm.tube([o + Vector3(0, 0.2, -0.25), o + Vector3(0, 0.45, -0.02), o + Vector3(0, 0.8, 0.14)], [0.27, 0.25, 0.2], m, 10)
	tm.blob(o + Vector3(0, 0.85, 0.16), Vector3(0.29, 0.29, 0.22), m, 11, 7)
	tm.blob(o + Vector3(0, 0.9, 0.3), Vector3(0.17, 0.17, 0.17), m, 10, 6)
	tm.blob(o + Vector3(0, 0.83, 0.44), Vector3(0.1, 0.08, 0.09), m, 8, 5)
	for sx: float in [-1.0, 1.0]:
		tm.tube([o + Vector3(sx * 0.15, 0.55, 0.18), o + Vector3(sx * 0.15, 0.05, 0.32)], [0.09, 0.08], m, 7)
		tm.blob(o + Vector3(sx * 0.15, 0.05, 0.37), Vector3(0.1, 0.06, 0.13), m, 8, 4)
		tm.blob(o + Vector3(sx * 0.22, 0.14, -0.12), Vector3(0.13, 0.2, 0.24), m, 8, 5)
		tm.blob(o + Vector3(sx * 0.15, 1.08, 0.2), Vector3(0.06, 0.08, 0.04), m, 6, 4)
	var s := BoxShape3D.new()
	s.size = Vector3(0.7, 1.4, 0.9)
	tm.add_shape(s, Transform3D(Basis(), at + Vector3(0, 0.7, 0)))


static func _hunter(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	# hides stretched on frames
	_yard(b, tm)
	_yard(b, p)
	for k in 2:
		var x := _along(b, -0.5 + k * 1.0)
		for sx: float in [-0.75, 0.75]:
			tm.tube([Vector3(x + sx, 0, 1.55), Vector3(x + sx * 0.95, 2.3, 1.15)], [0.05, 0.045], "bark", 6)
		for y: float in [0.35, 2.1]:
			var z := lerpf(1.55, 1.15, y / 2.3)
			tm.tube([Vector3(x - 0.9, y, z), Vector3(x + 0.9, y, z)], [0.045, 0.045], "bark", 6)
		_zoom(p, Vector3(x, 1.2, 1.4), 0, 2.1, Vector3(-10, 0, 0))
		W.pelt(p, Vector3.ZERO, 0, ["fur", "fur_dark"][k], 1.0, r)
		_unzoom(p)
	for k in 3:
		_zoom(p, Vector3(_along(b, -0.8 + k * 0.8), 2.75, 0.06), 0, 1.3)
		W.antlers(p, Vector3.ZERO, 0)
		_unzoom(p)
	tm.pop()
	p.pop()
	_zoom(p, _emblem(b, 1.2), 0, 2.7)
	W.antlers(p, Vector3.ZERO, 0)
	_unzoom(p)
	W.bow(p, Vector3(b.door_x + 1.6, 1.9, b.hd + 0.1), 0, Vector3(0, 0, 8), 1.6)
	W.quiver(p, Vector3(b.door_x + 2.05, 1.9, b.hd + 0.06), 0, r)
	W.pelt_pile(p, Vector3(b.door_x - 1.8, 0, b.hd + 0.6), r, 5)
	# and the dog, who hasn't moved since morning
	_dog(p, Vector3(b.door_x + 1.75, 0.02, b.hd + 1.0), -70)


static func _dog(p: TownMesh, at: Vector3, yaw: float) -> void:
	p.push_at(at, yaw)
	p.blob(Vector3(0, 0.17, 0), Vector3(0.2, 0.17, 0.42), "fur", 10, 6)
	p.blob(Vector3(0.1, 0.13, 0.52), Vector3(0.12, 0.11, 0.17), "fur", 9, 5)
	p.blob(Vector3(0.13, 0.09, 0.68), Vector3(0.065, 0.055, 0.09), "fur_pale", 7, 4)
	p.blob(Vector3(0.14, 0.12, 0.76), Vector3(0.025, 0.02, 0.02), "coal", 6, 3)
	for s: float in [-1.0, 1.0]:
		p.blob(Vector3(0.1 + s * 0.12, 0.13, 0.46), Vector3(0.035, 0.09, 0.07), "fur_dark", 7, 4)
		p.tube([Vector3(s * 0.12, 0.08, 0.3), Vector3(0.06 + s * 0.16, 0.05, 0.62)], [0.06, 0.05], "fur", 6)
		p.tube([Vector3(s * 0.16, 0.1, -0.28), Vector3(s * 0.3, 0.05, -0.12)], [0.08, 0.05], "fur", 6)
	p.tube([Vector3(0, 0.14, -0.4), Vector3(0.12, 0.05, -0.62), Vector3(0.32, 0.04, -0.68)], [0.05, 0.04, 0.02], "fur_dark", 6)
	p.pop()


## Nine of them, at last count.
static func _cats(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var coats := ["fur_dark", "cloth_orange", "fur_pale", "coal", "fur"]
	# along the ridge, on the step, at the windows
	_cat(p, b.on_roof(-b.top_hw * 0.4, 1.0, 1.0) + Vector3(0, 0.1, 0), 20, coats[0], true, 1.3)
	_cat(p, b.on_roof(b.top_hw * 0.15, 1.0, 1.0) + Vector3(0, 0.1, 0), -30, coats[1], true, 1.25)
	_cat(p, b.on_roof(b.top_hw * 0.45, 0.45, 1.0) + Vector3(0, 0.05, 0), 80, coats[2], false, 1.25)
	_cat(p, Vector3(b.door_x + 1.35, 0.02, b.hd + 0.6), -20, coats[3], true, 1.15)
	_cat(p, Vector3(b.door_x - 1.5, 0.02, b.hd + 1.1), 60, coats[1], false, 1.15)
	# and the tree she built them
	_yard(b, tm)
	_yard(b, p)
	var c := Vector3(_along(b, 0.1), 0, 1.5)
	tm.tube([c, c + Vector3(0.1, 1.2, 0), c + Vector3(-0.1, 2.5, 0.05), c + Vector3(0.15, 3.4, 0)], [0.17, 0.14, 0.12, 0.09], "bark", 9)
	for e: Array in [[0.9, 0.6, 0.0], [1.7, -0.55, 0.25], [2.5, 0.5, -0.1], [3.35, 0.0, 0.0]]:
		var q := c + Vector3(e[1], e[0], e[2])
		tm.lathe(q, [Vector2(0, 0), Vector2(0.42, 0), Vector2(0.44, 0.06), Vector2(0, 0.08)], 12, "wood")
		p.lathe(q + Vector3(0, 0.07, 0), [Vector2(0.38, 0), Vector2(0.4, 0.07), Vector2(0, 0.05)], 12, ["cloth_rose", "cloth_teal", "cloth_gold"][r.randi() % 3])
		tm.tube([c + Vector3(0, float(e[0]) - 0.35, 0), q], [0.06, 0.05], "bark", 6)
	_cat(p, c + Vector3(0.6, 1.02, 0), 40, coats[4], true, 1.15)
	_cat(p, c + Vector3(-0.55, 1.82, 0.25), -60, coats[0], false, 1.1)
	_cat(p, c + Vector3(0.0, 3.47, 0.0), 10, coats[2], true, 1.2)
	for k in 4:
		p.lathe(c + Vector3(-1.1 + k * 0.38, 0, 1.1), [Vector2(0.1, 0), Vector2(0.15, 0.08), Vector2(0.12, 0.08), Vector2(0, 0.04)], 10, ["cloth_blue", "clay", "cloth_red", "clay"][k])
	tm.pop()
	p.pop()
	# ears on the gable, because why not
	var ry: float = (b.markers._ridge as Vector3).y
	for sx: float in [-1.0, 1.0]:
		tm.lathe(Vector3(sx * b.top_hw * 0.72, ry - 0.75, 0.0), [Vector2(0.75, 0), Vector2(0, 1.75)], 4, b.spec.roof, Vector3(sx * 0.15, 0, 0), false, 1.0, PI / 4)


static func _cat(p: TownMesh, at: Vector3, yaw: float, coat: String, sits: bool, s: float) -> void:
	p.push_at(at, yaw)
	p.push(Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO))
	var head := Vector3(0, 0.37, 0.08) if sits else Vector3(0.05, 0.13, 0.24)
	if sits:
		p.lathe(Vector3(0, 0, -0.02), [Vector2(0.1, 0), Vector2(0.13, 0.06), Vector2(0.11, 0.18), Vector2(0.07, 0.3), Vector2(0, 0.34)], 10, coat, Vector3(0, 0, 0.06))
		for sx: float in [-1.0, 1.0]:
			p.tube([Vector3(sx * 0.045, 0.2, 0.09), Vector3(sx * 0.045, 0.02, 0.13)], [0.035, 0.028], coat, 6)
		p.tube([Vector3(0.08, 0.03, -0.1), Vector3(0.2, 0.03, -0.02), Vector3(0.17, 0.03, 0.12)], [0.03, 0.028, 0.018], coat, 6)
	else:
		p.blob(Vector3(0, 0.09, 0), Vector3(0.12, 0.1, 0.22), coat, 10, 6)
		p.tube([Vector3(0, 0.07, -0.18), Vector3(-0.14, 0.03, -0.22), Vector3(-0.2, 0.03, -0.05)], [0.03, 0.028, 0.018], coat, 6)
	p.blob(head, Vector3(0.08, 0.072, 0.075), coat, 9, 6)
	for sx: float in [-1.0, 1.0]:
		p.lathe(head + Vector3(sx * 0.048, 0.045, 0), [Vector2(0.032, 0), Vector2(0, 0.07)], 4, coat)
		p.blob(head + Vector3(sx * 0.03, 0.012, 0.068), Vector3(0.014, 0.016, 0.008), "gem_green", 6, 3)
	p.pop()
	p.pop()


static func _clocks(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	# the works on the outside of the house: a face and the wheels that drive it
	var c := _emblem(b, b.hu * 0.48) + Vector3(0, 0, 0.06)
	_disc(tm, c, 0.86, 0.12, "wood_dark", 28)
	_disc(p, c + Vector3(0, 0, 0.1), 0.77, 0.04, "parchment", 28)
	_hoop(p, c + Vector3(0, 0, 0.14), 0.8, 0.05, "brass", 2, 6, 28)
	for k in 12:
		var a := TAU * k / 12.0
		p.box(c + Vector3(cos(a) * 0.62, sin(a) * 0.62, 0.15), Vector3(0.2 if k % 3 == 0 else 0.12, 0.05, 0.03), "coal", Vector3(0, 0, rad_to_deg(a)), false)
	for e: Array in [["ClockMinute", 0.6, 0.05, -0.105], ["ClockHour", 0.4, 0.08, -0.00875]]:
		var hand := TownMesh.new()
		hand.box(Vector3(0, float(e[1]) * 0.42, 0), Vector3(e[2], e[1], 0.02), "coal", Vector3.ZERO, false)
		hand.blob(Vector3.ZERO, Vector3(0.07, 0.07, 0.04), "brass", 8, 4)
		_spin(b, e[0], c + Vector3(0, 0, 0.18 + (0.03 if e[0] == "ClockMinute" else 0.0)), hand, Vector3(0, 0, e[3]))
	for e: Array in [["GearA", Vector3(1.4, 0.2, 0), 0.6, 16, 0.4], ["GearB", Vector3(2.3, -0.25, 0.03), 0.42, 10, -0.64], ["GearC", Vector3(-1.35, -0.35, 0), 0.55, 13, -0.48]]:
		var g := TownMesh.new()
		_gear(g, Vector3.ZERO, e[2], e[3], "copper" if e[0] == "GearB" else "brass")
		_spin(b, e[0], c + (e[1] as Vector3) + Vector3(0, 0, 0.06), g, Vector3(0, 0, e[4]))
	# a cuckoo's door in the roof, and the weights hanging by the wall
	for k in 2:
		var x := c.x + (k * 2 - 1) * 0.35 - 1.6
		_chain(p, Vector3(x, b.h1 + 0.2, b.hd + 0.4), Vector3(x, 2.0 - 0.6 * k, b.hd + 0.4), 0.0, 8, 0.035, "brass")
		p.lathe(Vector3(x, 1.35 - 0.6 * k, b.hd + 0.4), [Vector2(0, 0), Vector2(0.1, 0.05), Vector2(0.13, 0.6), Vector2(0, 0.68)], 9, "brass")
	_yard(b, p)
	for k in 3:
		var g := Vector3(_along(b, -0.6 + k * 0.5), 0.55 - 0.07 * k, 0.35)
		p.push_at(g, 0, Vector3(-14, 0, 0))
		_gear(p, Vector3.ZERO, 0.55 - 0.08 * k, 14 - 2 * k, "iron" if k == 1 else "brass", 0.1)
		p.pop()
	F.crate(p, Vector3(_along(b, 0.8), 0, 0.7), 0.7, 10)
	p.pop()

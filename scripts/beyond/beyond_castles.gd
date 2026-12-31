class_name BeyondCastles
extends RefCounted
## The castles of the land beyond, built in code with TownMesh and dressed in
## the castle ornaments (BeyondMats.PALETTES). Each stands on its own hill
## (BeyondWorldGen.CASTLES), about 100 m across and 80 to 100 m to the tip.
##
## The plan, in local space (gate at -Z, y 0 = the lower ward's paving):
##   gate      two great towers, a carved arch, portcullis, stone guardians
##   lower ward  the boss's arena (an inlaid round), colonnades, the region's
##             own garden, stairs up to the wall-walk on both sides
##   upper court  6 m higher, up the grand stair: chapel on the left, keep in
##             the middle, belvedere tower on the right
##   keep      great hall with throne and reliquary; a stair along its right
##             side climbs to the roof terrace and a bridge to the belvedere
##   crypt     under the upper court, shut by a stone that looks like its
##             neighbours (castle_secret.gd: three wardflames open it)
## THEMES gives every region its own towers, heights, roofs and dressing;
## Windhallow ("gale") goes further, in windhallow.gd (outside) and windhallow_rooms.gd (its courts and rooms).
##
## Three meshes: the castle itself (always drawn), its fine carving (near
## FINE_RANGE) and the rooms (near ROOM_RANGE, no shadows).
##
## Metadata on the castle root, used by MobSpawner, LootCache and the story:
##   boss_spot (Vector3), garrison_spots (Array[Vector3]), garrison_high
##   (Array[bool]: on a wall or tower), chest_spot (Vector3), castle_theme,
##   stairs (local points: foot, top step, on the wall), wardflames, crypt.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const Street := preload("res://scripts/outpost/town/street_art.gd")
const Crystals := preload("res://scripts/beyond/crystal_cluster.gd")
const Secret := preload("res://scripts/beyond/castle_secret.gd")

const FINE_RANGE := 260.0
const ROOM_RANGE := 130.0

## stone/dark/floor are material keys; roof = tower tops (_roof()); sides = how
## many faces a tower has; r, h = tower size factors; spire = height of the
## great tower; broken = curtain towers and walls that have fallen in.
const THEMES := {
	"vale": {"stone": "stone_warm", "dark": "stone", "floor": "floor_vale", "banner": "cloth_wine", "rug": "woven_red",
		"roof": "spire", "sides": 20, "r": 1.0, "h": 1.0, "spire": 27.0, "broken": [3, 5], "gaps": [3, 5], "ivy": 1.0, "lived": false, "trees": ["oak", "autumn"]},
	"highlands": {"stone": "stone_mere", "dark": "stone_dark", "floor": "floor_moss", "banner": "cloth_moss", "rug": "woven_green",
		"roof": "cap", "sides": 20, "r": 1.22, "h": 0.92, "spire": 20.0, "broken": [2], "gaps": [2], "ivy": 1.0, "lived": false, "trees": ["pine", "silver"]},
	"frost": {"stone": "stone_rime", "dark": "stone_blue", "floor": "floor_frost", "banner": "cloth_blue", "rug": "woven_blue",
		"roof": "needle", "sides": 8, "r": 0.88, "h": 1.25, "spire": 32.0, "broken": [], "gaps": [], "ivy": 0.0, "lived": true, "snow": true, "trees": ["pine", "pine"]},
	"ashen": {"stone": "stone_black", "dark": "stone_black", "floor": "floor_black", "banner": "minster_cloth", "rug": "woven_red",
		"roof": "horns", "sides": 8, "r": 1.05, "h": 1.15, "spire": 36.0, "broken": [5], "gaps": [], "ivy": 0.0, "lived": true, "embers": true, "trees": []},
	"shimmer": {"stone": "stone_lilac", "dark": "stone_blue", "floor": "floor_lilac", "banner": "cloth_oat", "rug": "woven_blue",
		"roof": "crystal", "sides": 16, "r": 0.85, "h": 1.15, "spire": 34.0, "broken": [4], "gaps": [], "ivy": 0.5, "lived": false, "thorns": true, "trees": ["blossom", "silver"]},
	"badlands": {"stone": "stone_sand", "dark": "sandstone_red", "floor": "sand_floor", "banner": "cloth_rust", "rug": "woven_red",
		"roof": "dome", "sides": 20, "r": 1.05, "h": 0.95, "spire": 22.0, "broken": [], "gaps": [], "ivy": 0.0, "lived": true, "tiled": true, "trees": ["poplar", "poplar"]},
	"gale": {"stone": "stone_gale", "dark": "stone_storm", "gate_h": 19.0, "gate_rim": "trim_gale", "floor": "floor_gale", "banner": "cloth_slate", "rug": "woven_blue",
		"roof": "crest", "sides": 16, "r": 0.92, "h": 1.0, "spire": 28.0, "broken": [], "gaps": [], "ivy": 0.0, "lived": true, "trees": ["silver", "silver"]},
	"mire": {"stone": "stone_mire", "dark": "stone_dark", "floor": "floor_moss", "banner": "cloth_brown", "rug": "woven_green",
		"roof": "cap", "sides": 20, "r": 1.0, "h": 0.9, "spire": 20.0, "broken": [2, 5], "gaps": [2, 5], "ivy": 1.0, "lived": false, "trees": ["silver"]},
}

## Corners of the curtain wall, clockwise from the gate's right.
const RING := [Vector2(34, -50), Vector2(50, -20), Vector2(50, 12), Vector2(42, 48),
	Vector2(-42, 48), Vector2(-50, 12), Vector2(-50, -20), Vector2(-34, -50)]
const T := 4.0          # curtain wall thickness
const WH := 13.0        # wall-walk above the lower ward
const U := 6.0          # the upper court above the lower ward
const TERRACE_Z := 2.0  # front of the upper court
const KEEP := Rect2(-20, 14, 40, 30)
const HALL_H := 11.5    # great hall, floor to vault
const ROOF := 14.0      # the keep's roof terrace above the upper court
const BELVEDERE := Vector3(38, 0, 32)
const CRYPT := Rect2(-25, 3.5, 14, 13)
const POTS := ["amphora", "jar", "urn", "pithos"]
const CRYPT_DOOR := Vector3(-18, 0, TERRACE_Z)

var tm := TownMesh.new()      # the castle
var fd := TownMesh.new()      # fine carving
var ins := TownMesh.new()     # rooms
var rng := RandomNumberGenerator.new()
var th: Dictionary
var theme := "vale"
var stone := ""
var dark := ""
var trim := ""
var root: Node3D
var gen: BeyondWorldGen
var _lights: Array = []           # [local pos, colour, range]
var _garrison: Array = []         # [local position, high]
var _boss_spot := Vector3(0, 0.3, -27)
var _chest_spot := Vector3.ZERO
var _stairs: Array = []
var _lamp := RandomNumberGenerator.new()      # which windows are lit after dark
var _lit := 0.34                  # how many of them
var _flames: Array = []           # local positions of the three wardflames
var _yaw := 0.0                   # the castle's own turn in the world
var _beds := [Vector3(-22, 0, -8), Vector3(22, 0, -8), Vector3(-38, U, 8), Vector3(31.5, U, 12), Vector3(43, U, 18), Vector3(33, U, 43)]      # raised beds, a tree in each
var _later: Array[Callable] = []  # nodes the drawing asks for, put in on the main thread


## Builds a castle under `node`, already placed on its hill with the gate
## facing local -Z.
static func build(node: Node3D, world: BeyondWorldGen, theme_key: String, seed_value: int) -> void:
	var ahead: Array = _ahead.get(_key(theme_key, seed_value), [])
	_ahead.erase(_key(theme_key, seed_value))
	var c: BeyondCastles = ahead[0] if ahead.size() == 2 else _make(theme_key, seed_value)
	c.root = node
	c.gen = world
	await c._build(ahead)
	node.set_meta("castle_theme", c.theme)


static func _make(theme_key: String, seed_value: int) -> BeyondCastles:
	# (loaded here and not above: Windhallow extends this very script)
	var c: BeyondCastles = load("res://scripts/beyond/windhallow_rooms.gd").new() if theme_key == "gale" else BeyondCastles.new()
	c.theme = theme_key if THEMES.has(theme_key) else "vale"
	c.th = THEMES[c.theme]
	c.stone = String(c.th.stone) + "_grand"
	c.dark = String(c.th.dark) + "_grand"
	c._lamp.seed = seed_value + 7
	c.trim = "trim_" + c.theme
	c.rng.seed = seed_value
	return c


static func _key(theme_key: String, seed_value: int) -> String:
	return "%s:%d" % [theme_key, seed_value]


## "theme:seed" -> [castle, [done]]: castles drawn side by side before the land asks for them.
static var _ahead := {}


## Starts drawing these castles ([theme, seed] each, as build() will get them)
## side by side on the workers, and returns at once; build() then picks up its
## drawing. Drawn one after another, the seven castles beyond held every trip
## ~9 s on Noah's PC. A drawing needs neither its node nor the land.
static func draw_ahead(list: Array) -> void:
	var cs: Array = []
	for e: Array in list:
		if _ahead.has(_key(e[0], e[1])) or e[0] == "gale":   # Windhallow draws its road where it stands
			continue
		var entry := [_make(e[0], e[1]), [false]]
		entry[0].tm.plants = []
		_ahead[_key(e[0], e[1])] = entry
		cs.append(entry)
	if cs.is_empty():
		return
	if not Pace.active:   # no loading screen: drawn when asked, as before
		_ahead.clear()
		return
	Pace.background_group(func(i: int) -> void:   # counted, so quitting waits for it (Pace.busy)
		cs[i][0]._draw_all()
		cs[i][1][0] = true, cs.size(), "castle: draw ahead")


func _build(ahead: Array = []) -> void:
	_yaw = root.global_rotation.y
	if ahead.size() == 2:
		var t := Time.get_ticks_msec()
		while not ahead[1][0]:
			await (Engine.get_main_loop() as SceneTree).process_frame
		if Pace.record:
			print("    worker job %-36s %6d ms (waited, drawn ahead)" % ["castle: draw", Time.get_ticks_msec() - t])
	else:
		tm.plants = []
		# The whole castle is drawn on a worker while the loading screen plays (it
		# was the longest builder on the main thread); only the meshes, shapes and
		# nodes are made here. The steps keep their order: they share one rng.
		await Pace.on_worker(_draw_all, "castle: draw", false, get_instance_id())
	for put in _later:
		put.call()
	_later.clear()
	await Pace.rest("castle: drawn")
	await BeyondMats.commit_paced(tm, root, "Castle")
	await BeyondMats.commit_paced(fd, root, "CastleFine", false)
	await BeyondMats.commit_paced(ins, root, "CastleRooms", false)
	_near_only("CastleFine", FINE_RANGE, true)
	_near_only("CastleRooms", ROOM_RANGE, false)
	if not tm.plants.is_empty():
		await TownProps.grow(root, tm.plants)
	for l in _lights:
		_add_light(l[0], l[1], l[2])
	await Pace.rest("castle: lights")
	var xf := root.global_transform
	root.set_meta("boss_spot", xf * _boss_spot)
	root.set_meta("garrison_spots", _garrison.map(func(g: Array) -> Vector3: return xf * (g[0] as Vector3)))
	root.set_meta("garrison_high", _garrison.map(func(g: Array) -> bool: return g[1]))
	root.set_meta("chest_spot", xf * _chest_spot)
	root.set_meta("stairs", _stairs)
	root.set_meta("wardflames", _flames)
	root.set_meta("crypt", Vector3(CRYPT.get_center().x, 0, CRYPT.end.y - 2.6))
	Secret.attach(root, theme, _flames, CRYPT_DOOR, root.get_meta("crypt"))


func _near_only(mesh_name: String, metres: float, shadows: bool) -> void:
	var mi := root.get_node_or_null(mesh_name) as MeshInstance3D
	if mi == null:
		return
	# measured from the middle of the mesh, so add its reach
	var shade := mi.get_node_or_null("Shadow") as MeshInstance3D
	if shade and shadows:
		shade.visibility_range_end = metres
		shade.visibility_range_end_margin = 20.0
	elif shade:
		shade.free()
	mi.visibility_range_end = metres
	mi.visibility_range_end_margin = 20.0
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_light(p: Vector3, col: Color, metres: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.light_energy = 1.6
	l.omni_range = metres
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 90.0
	l.distance_fade_length = 30.0
	root.add_child(l)


# --- Frames and shapes -------------------------------------------------------

func _push(p: Vector3, yaw_deg := 0.0) -> void:
	for m: TownMesh in [tm, fd, ins]:
		m.push_at(p, yaw_deg)


func _pop() -> void:
	for m: TownMesh in [tm, fd, ins]:
		m.pop()


## Yaw that turns local -Z towards `out`.
func _draw_all() -> void:
	for step: Callable in [_ground_works, _curtain, _corner_towers, _gatehouse, _terrace, _colonnades, _keep, _keep_top,
			_great_hall, _roof_stair, _belvedere, _chapel, _crypt, _ward, _region]:
		await step.call()
		await Pace.rest("castle: " + String(step.get_method()))
	if TownMesh._aside():   # a shape made here would have been made off the physics server's thread
		for m: TownMesh in [tm, fd, ins]:
			for sh in m._shapes:
				if sh[0] is Shape3D:
					push_warning("Castle: a %s was made on a worker; use TownMesh.box_shape() and the others" % sh[0].get_class())


static func _facing(out: Vector2) -> float:
	return rad_to_deg(atan2(-out.x, -out.y))


static func _box_shape(size: Vector3) -> Variant:
	return TownMesh.box_shape(size)


func _solid(c: Vector3, size: Vector3, mat := "") -> void:
	tm.add_shape(_box_shape(size), Transform3D(Basis(), c), mat)


func _solid_round(p: Vector3, r: float, y0: float, y1: float) -> void:
	tm.add_shape(TownMesh.cyl_shape(r, y1 - y0), Transform3D(Basis(), p + Vector3(0, (y0 + y1) * 0.5, 0)))


## A convex slab over the outline `pts` (xz), from y0 up to y1.
func _solid_slab(pts: Array, y0: float, y1: float, mat := "") -> void:
	var v := PackedVector3Array()
	for p: Vector2 in pts:
		v.append(Vector3(p.x, y0, p.y))
		v.append(Vector3(p.x, y1, p.y))
	tm.add_shape(TownMesh.hull_shape(v), Transform3D.IDENTITY, mat)


## Paving over a convex outline.
func _pave(m: TownMesh, pts: Array, y: float, mat: String) -> void:
	var up := [Vector3.UP, Vector3.UP, Vector3.UP]
	for k in range(1, pts.size() - 1):
		m.tri(_at(pts[0], y), _at(pts[k], y), _at(pts[k + 1], y), mat, [], up)


static func _at(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


func _disc(m: TownMesh, c: Vector3, r: float, mat: String, sides := 32) -> void:
	var pts := []
	for k in sides:
		pts.append(Vector2(c.x, c.z) + Vector2.from_angle(TAU * k / sides) * r)
	_pave(m, pts, c.y, mat)


## A flat band on a wall that faces -Z, with v = 0 at its foot (friezes).
func _band(m: TownMesh, x0: float, x1: float, y: float, h: float, z: float, mat: String) -> void:
	var n := Vector3.FORWARD
	m.quad(Vector3(x0, y, z), Vector3(x1, y, z), Vector3(x1, y + h, z), Vector3(x0, y + h, z), mat,
		[Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, h), Vector2(x0, h)], [n, n, n, n])


## A pointed arch from (-w, y) over (0, y + rise) to (w, y), `n` steps a side.
static func _arch_line(w: float, y: float, rise: float, n := 5) -> Array:
	rise = maxf(rise, w * 1.001)
	var k := (rise * rise - w * w) / (2.0 * w)      # both arcs turn about a point past the middle
	var a1 := atan2(rise, k)
	var left := []
	for i in n + 1:
		var a := a1 * i / n
		left.append(Vector2(k - (w + k) * cos(a), y + (w + k) * sin(a)))
	var out := left.duplicate()
	for i in range(n - 1, -1, -1):
		out.append(Vector2(-left[i].x, left[i].y))
	return out


## The wall above an arched opening, up to `top`, between z0 (front) and z1.
func _arch_wall(m: TownMesh, w: float, y: float, rise: float, top: float, z0: float, z1: float, mat: String, under := "", n := 5) -> void:
	var l := _arch_line(w, y, rise, n)
	for i in l.size() - 1:
		var a: Vector2 = l[i]
		var b: Vector2 = l[i + 1]
		if a.y >= top and b.y >= top:      # an arch taller than its wall runs into the ceiling
			continue
		if a.y > top:
			a = a.lerp(b, (a.y - top) / (a.y - b.y))
		elif b.y > top:
			b = b.lerp(a, (b.y - top) / (b.y - a.y))
		for side: Array in [[z0, Vector3.FORWARD], [z1, Vector3.BACK]]:
			var z: float = side[0]
			var nn: Vector3 = side[1]
			m.quad(Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(b.x, top, z), Vector3(a.x, top, z), mat, [], [nn, nn, nn, nn])
		var d := (b - a).normalized()
		var dn := Vector3(d.y, -d.x, 0)
		m.quad(Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1), under if under != "" else mat, [], [dn, dn, dn, dn])
		m.quad(Vector3(a.x, top, z0), Vector3(b.x, top, z0), Vector3(b.x, top, z1), Vector3(a.x, top, z1), mat, [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])


## A raised moulding that follows an arch and runs down its sides to `foot`.
## free: it stands in the open, so it has a back as well.
## back: how far its outer edge runs on behind z, to meet a wall that curves away.
func _arch_trim(m: TownMesh, w: float, y: float, rise: float, foot: float, wide: float, z: float, proud: float, mat: String, n := 5, free := false, back := 0.0) -> void:
	var inner := _arch_line(w, y, rise, n)
	var outer := _arch_line(w + wide, y, rise + wide * 1.25, n)
	inner.push_front(Vector2(-w, foot))
	inner.append(Vector2(w, foot))
	outer.push_front(Vector2(-w - wide, foot))
	outer.append(Vector2(w + wide, foot))
	var f := Vector3.FORWARD
	var along := 0.0
	for i in inner.size() - 1:
		var a: Vector2 = inner[i]
		var b: Vector2 = inner[i + 1]
		var c: Vector2 = outer[i + 1]
		var d: Vector2 = outer[i]
		var len := c.distance_to(d)
		m.quad(Vector3(a.x, a.y, z - proud), Vector3(b.x, b.y, z - proud), Vector3(c.x, c.y, z - proud), Vector3(d.x, d.y, z - proud), mat,
			[Vector2(along, 0), Vector2(along + len, 0), Vector2(along + len, wide), Vector2(along, wide)], [f, f, f, f])
		if free:
			m.quad(Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(c.x, c.y, z), Vector3(d.x, d.y, z), mat,
				[Vector2(along, 0), Vector2(along + len, 0), Vector2(along + len, wide), Vector2(along, wide)], [-f, -f, -f, -f])
		along += len
		for e: Array in [[a, b, 1.0], [d, c, -1.0]]:
			var t: Vector2 = ((e[1] as Vector2) - (e[0] as Vector2)).normalized() * float(e[2])
			var nn: Vector3 = Vector3(t.y, -t.x, 0)
			var deep := z + (back if e[2] < 0.0 else 0.0)
			m.quad(Vector3(e[0].x, e[0].y, z - proud), Vector3(e[1].x, e[1].y, z - proud), Vector3(e[1].x, e[1].y, deep), Vector3(e[0].x, e[0].y, deep), mat, [], [nn, nn, nn, nn])


## A tall window in a wall facing -Z at depth z: coloured glass, a stone frame,
## and in big ones a mullion with a ring of tracery.
func _lancet(c: Vector3, w: float, h: float, rich := false) -> void:
	var hw := w * 0.5
	var rise := minf(hw * 1.7, h * 0.45)
	var l := _arch_line(hw, c.y + h - rise, rise, 4)
	l.push_front(Vector2(-hw, c.y))
	l.append(Vector2(hw, c.y))
	_pane(tm, l, c, w, h, ("lamp_" if _lamp.randf() < _lit else "glass_") + theme)
	fd.push_at(Vector3(c.x, 0, 0))
	_arch_trim(fd, hw, c.y + h - rise, rise, c.y, 0.16 + w * 0.09, c.z, 0.22, trim, 4, false, 0.3)
	fd.box(Vector3(0, c.y - 0.12, c.z - 0.2), Vector3(w + 0.7, 0.24, 0.42), trim, Vector3.ZERO, false)
	if rich:
		var bar := 0.07 + w * 0.02
		fd.box(Vector3(0, c.y + (h - rise) * 0.5, c.z - 0.1), Vector3(bar, h - rise, 0.12), trim, Vector3.ZERO, false)
		for k in 2:
			fd.box(Vector3(0, c.y + (h - rise) * (k + 1) / 3.0, c.z - 0.09), Vector3(w, bar, 0.1), trim, Vector3.ZERO, false)
		_ring(fd, Vector3(0, c.y + h - rise * 0.72, c.z - 0.12), hw * 0.42, bar, trim, 12)
	fd.pop()


## The glass of a window: l is its outline from the left foot round to the right one.
func _pane(m: TownMesh, l: Array, c: Vector3, _w: float, h: float, mat: String) -> void:
	var mid := Vector3(c.x, c.y + h * 0.4, c.z - 0.04)
	for i in l.size():
		var a: Vector2 = l[i]
		var b: Vector2 = l[(i + 1) % l.size()]
		m.tri(mid, Vector3(c.x + a.x, a.y, mid.z), Vector3(c.x + b.x, b.y, mid.z), mat, [], [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])


## A flat ring standing in the xy plane.
func _ring(m: TownMesh, c: Vector3, r: float, wide: float, mat: String, sides := 20) -> void:
	var f := Vector3.FORWARD
	for k in sides:
		var a := Vector2.from_angle(TAU * k / sides)
		var b := Vector2.from_angle(TAU * (k + 1) / sides)
		m.quad(c + _xy(a * (r - wide)), c + _xy(b * (r - wide)), c + _xy(b * (r + wide)), c + _xy(a * (r + wide)), mat, [], [f, f, f, f])
		for e: Array in [[r + wide, 1.0], [r - wide, -1.0]]:
			var na := _xy(a) * float(e[1])
			var nb := _xy(b) * float(e[1])
			var back := Vector3(0, 0, 0.16)
			m.quad(c + _xy(a * e[0]), c + _xy(b * e[0]), c + _xy(b * e[0]) + back, c + _xy(a * e[0]) + back, mat, [], [na, nb, nb, na])


static func _xy(v: Vector2) -> Vector3:
	return Vector3(v.x, v.y, 0)


## A rose window facing -Z.
func _rose(c: Vector3, r: float) -> void:
	var f := [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD]
	for k in 24:
		var a := Vector2.from_angle(TAU * k / 24) * r
		var b := Vector2.from_angle(TAU * (k + 1) / 24) * r
		tm.tri(c + Vector3(0, 0, -0.04), c + _xy(a) + Vector3(0, 0, -0.04), c + _xy(b) + Vector3(0, 0, -0.04), "lamp_" + theme, [], f)
	var z := Vector3(0, 0, -0.2)
	_ring(tm, c + z * 1.4, r + 0.15, 0.32, trim, 24)
	_ring(fd, c + z * 1.1, r * 0.30, 0.09, trim, 16)
	for k in 10:
		var a := TAU * k / 10
		var d := _xy(Vector2.from_angle(a))
		fd.box(c + d * r * 0.52 + z * 0.8, Vector3(r * 0.42, 0.13, 0.14), trim, Vector3(0, 0, rad_to_deg(a)), false)
		_ring(fd, c + d * r * 0.80 + z, r * 0.17, 0.06, trim, 10)


## A square post with a pyramid tip and a gold ball.
func _pinnacle(p: Vector3, w: float, h: float) -> void:
	tm.box(p + Vector3(0, h * 0.3, 0), Vector3(w, h * 0.6, w), trim, Vector3.ZERO, false)
	tm.lathe(p + Vector3(0, h * 0.6, 0), [Vector2(0, 0), Vector2(w * 0.95, 0), Vector2(w * 0.95, w * 0.2), Vector2(w * 0.6, w * 0.3), Vector2(0, h * 0.4)], 4, trim, Vector3.ZERO, false, 1.0, PI * 0.25)
	fd.blob(p + Vector3(0, h + w * 0.1, 0), Vector3.ONE * w * 0.24, "metal_" + theme, 8, 5)


## Steps that climb along local +X from (x0, y0) to (x1, y1), between z0 and
## z1, on solid stone down to `foot`. The collision is one smooth ramp.
func _flight(x0: float, y0: float, x1: float, y1: float, z0: float, z1: float, foot: float, mat: String) -> void:
	var n := maxi(int((y1 - y0) / 0.3), 1)
	var dx := (x1 - x0) / n
	var dy := (y1 - y0) / n
	var zc := (z0 + z1) * 0.5
	var wide := z1 - z0
	for k in n:
		var top := y0 + (k + 1) * dy
		var x := x0 + (k + 0.5) * dx
		tm.box(Vector3(x, (top + foot) * 0.5, zc), Vector3(dx, top - foot, wide), mat, Vector3.ZERO, false, 8 | 1)
		fd.box(Vector3(x0 + k * dx + 0.08, top - 0.05, zc), Vector3(0.24, 0.12, wide + 0.06), trim, Vector3.ZERO, false)
	var v := PackedVector3Array()
	for z: float in [z0, z1]:
		for q: Vector2 in [Vector2(x0 - dx * 0.6, y0), Vector2(x1 - dx * 0.6, y1), Vector2(x1, y1), Vector2(x1, foot), Vector2(x0 - dx * 0.6, foot)]:
			v.append(Vector3(q.x, q.y, z))
	tm.add_shape(TownMesh.hull_shape(v), Transform3D.IDENTITY)


## A run of battlements along local X at height y on a wall face at z (outside
## is -Z): a corbelled parapet, merlons with caps, and a frieze beneath.
func _parapet(x0: float, x1: float, y: float, z: float, collide := true) -> void:
	var w := x1 - x0
	var xc := (x0 + x1) * 0.5
	_band(tm, x0, x1, y - 2.0, 0.9, z - 0.06, "frieze_" + theme)
	tm.box(Vector3(xc, y - 0.75, z - 0.3), Vector3(w, 0.35, 0.9), trim, Vector3.ZERO, false)
	tm.box(Vector3(xc, y + 0.1, z - 0.35), Vector3(w, 1.4, 0.7), stone, Vector3.ZERO, false)
	if collide:
		_solid(Vector3(xc, y + 0.6, z - 0.35), Vector3(w, 2.4, 0.7))
	var n := maxi(int(w / 1.25), 1)
	for k in n:
		var x := x0 + (k + 0.5) * w / n
		fd.box(Vector3(x, y - 1.2, z - 0.3), Vector3(0.32, 0.65, 0.6), trim, Vector3(18, 0, 0), false)
	n = maxi(int(w / 2.0), 1)
	for k in n:
		_merlon(Vector3(x0 + (k + 0.5) * w / n, y + 0.8, z - 0.35), 1.15, 0.7)


func _merlon(p: Vector3, w: float, d: float) -> void:
	if th.roof == "dome":
		# stepped crenels, as the desert builds them
		for k in 3:
			tm.box(p + Vector3(0, 0.25 + k * 0.42, 0), Vector3(w * (1.0 - k * 0.3), 0.5, d), stone if k < 2 else trim, Vector3.ZERO, false)
		return
	tm.box(p + Vector3(0, 0.6, 0), Vector3(w, 1.25, d), stone, Vector3.ZERO, false)
	fd.lathe(p + Vector3(0, 1.2, 0), [Vector2(0, 0), Vector2(0.78, 0), Vector2(0.78, 0.16), Vector2(0, 0.62)].map(func(q: Vector2) -> Vector2: return Vector2(q.x * w, q.y)), 4, trim, Vector3.ZERO, false, 1.0, PI * 0.25)
	if th.get("snow", false):
		tm.box(p + Vector3(0, 1.3, 0), Vector3(w * 1.06, 0.2, d * 1.1), "snow_cap", Vector3.ZERO, false)


# --- Towers ------------------------------------------------------------------

## A tower from p.y - foot up to p.y + h (its gallery floor), then a drum with
## windows and a roof. o: foot, batter, broken, drum, roof, windows (first row).
func _tower(p: Vector3, r: float, h: float, o := {}) -> void:
	var sides: int = th.sides
	var ph := PI / 8.0 if sides == 8 else 0.0
	var foot: float = o.get("foot", 6.0)
	var bat: float = o.get("batter", 1.3)
	var broken: bool = o.get("broken", false)
	var mid := h * 0.55
	var prof := [Vector2(r + bat, -foot), Vector2(r + bat * 0.8, 0), Vector2(r + 0.22, minf(4.5, h * 0.3)), Vector2(r + 0.34, minf(4.5, h * 0.3) + 0.2),
		Vector2(r + 0.34, minf(4.5, h * 0.3) + 0.6), Vector2(r, minf(4.5, h * 0.3) + 0.9), Vector2(r, mid), Vector2(r + 0.2, mid + 0.15), Vector2(r + 0.2, mid + 0.5), Vector2(r - 0.05, mid + 0.7)]
	_solid_round(p, r + 0.1, -foot, h + 0.4)
	if broken:
		tm.lathe(p, prof + [Vector2(r - 0.1, h * 0.72), Vector2(0, h * 0.72)], sides, stone, Vector3.ZERO, false, 1.0, ph)
		# what is left of the crown: a ragged ring, highest on one side
		var high := rng.randf() * TAU
		for k in 14:
			var a := TAU * k / 14
			var up := (0.5 + 0.5 * cos(a - high)) * h * 0.24 + rng.randf_range(0.2, 1.6)
			_broken(p + Vector3(cos(a) * (r - 0.75), h * 0.72 + up * 0.5 - 0.1, sin(a) * (r - 0.75)), Vector3(1.3, up, TAU * r / 14 + 0.15), stone, Vector3(0, -rad_to_deg(a), 0), false)
		_rubble(p + Vector3(-p.x, 0, -p.z).normalized() * (r + 2.6) + Vector3(0, 0.0, 0), 5.0)
		_tower_windows(p, r, h * 0.72, o)
		return
	_shaft(p, prof + [Vector2(r - 0.12, h - 1.6)], sides, ph)
	tm.lathe(p, [Vector2(r + 0.06, h - 3.0), Vector2(r + 0.06, h - 2.1)], sides, ("tiles_" if th.get("tiled", false) else "frieze_") + theme, Vector3.ZERO, false, 1.0, ph)
	for lip: Array in [[r - 0.2, r + 0.06, h - 3.0], [r + 0.06, r - 0.2, h - 2.1]]:      # its two edges
		tm.lathe(p, [Vector2(lip[0], lip[2]), Vector2(lip[1], lip[2])], sides, stone, Vector3.ZERO, false, 1.0, ph)
	# the gallery, carried out on corbels
	tm.lathe(p, [Vector2(r - 0.12, h - 1.7), Vector2(r + 0.25, h - 1.5), Vector2(r + 0.95, h - 0.7), Vector2(r + 0.95, h - 0.1), Vector2(r + 1.1, h), Vector2(r + 1.1, h + 0.3), Vector2(r + 0.95, h + 0.4)], sides, trim, Vector3.ZERO, false, 1.0, ph)
	tm.lathe(p, [Vector2(r + 0.95, h + 0.4), Vector2(r + 0.95, h + 1.2), Vector2(r + 0.35, h + 1.2), Vector2(r + 0.35, h + 0.4), Vector2(0, h + 0.4)], sides, stone, Vector3.ZERO, false, 1.0, ph)
	var n := maxi(int(TAU * (r + 0.6) / 1.15), 8)
	for k in n:
		var a := TAU * (k + 0.5) / n
		fd.box(p + Vector3(cos(a) * (r + 0.42), h - 1.35, sin(a) * (r + 0.42)), Vector3(0.75, 0.7, 0.3), trim, Vector3(0, -rad_to_deg(a), 0), false)
	n = maxi(int(TAU * (r + 0.65) / 1.9), 6)
	for k in n:
		var a := TAU * k / n + ph
		tm.push_at(p + Vector3(cos(a) * (r + 0.65), h + 1.2, sin(a) * (r + 0.65)), -rad_to_deg(a) + 90.0)
		fd.push_at(p + Vector3(cos(a) * (r + 0.65), h + 1.2, sin(a) * (r + 0.65)), -rad_to_deg(a) + 90.0)
		_merlon(Vector3(0, -0.1, 0), 1.0, 0.6)
		tm.pop()
		fd.pop()
	_tower_windows(p, r, h, o)
	# the drum and its roof
	var dr := r * 0.74
	var dh: float = o.get("drum", 2.2 + r * 0.55)
	tm.lathe(p, [Vector2(dr, h + 0.3), Vector2(dr, h + 0.4 + dh)], sides, stone, Vector3.ZERO, false, 1.0, ph)
	tm.lathe(p, [Vector2(dr, h + dh - 0.1), Vector2(dr + 0.45, h + dh + 0.25), Vector2(dr + 0.45, h + dh + 0.55), Vector2(0, h + dh + 0.55)], sides, trim, Vector3.ZERO, false, 1.0, ph)
	_solid_round(p, dr, h, h + dh)
	var wins := 6 if r > 3.0 else 4
	for k in wins:
		_on_round(p, dr * (cos(PI / 8.0) if sides == 8 else 0.995), TAU * k / wins + ph * 0.0)
		_lancet(Vector3(0, h + 1.0, 0), minf(0.9, r * 0.24), dh - 1.4)
		_pop()
	_roof(p + Vector3(0, h + dh + 0.5, 0), dr + 0.3, String(o.get("roof", th.roof)))
	if th.get("thorns", false) and r > 3.0:
		_vine(p, r, h)


func _shaft(p: Vector3, prof: Array, sides: int, ph: float) -> void:
	tm.lathe(p, prof, sides, stone, Vector3.ZERO, false, 1.0, ph)


func _tower_windows(p: Vector3, r: float, h: float, o: Dictionary) -> void:
	var flat := cos(PI / 8.0) if int(th.sides) == 8 else 0.995
	var y: float = o.get("windows", 7.0)
	var row := 0
	while y < h - 5.5:
		for k in 4:
			var a := TAU * k / 4.0 + (PI * 0.25 if row % 2 == 1 else 0.0)
			_on_round(p, r * flat, a)
			_lancet(Vector3(0, y, 0), 0.85, 2.3)
			_pop()
		y += 6.2
		row += 1


## A frame on the outside of a round wall, -Z pointing out at angle a.
func _on_round(p: Vector3, r: float, a: float) -> void:
	_push(p + Vector3(cos(a) * r, 0, sin(a) * r), _facing(Vector2.from_angle(a)))


func _roof(p: Vector3, r: float, kind: String) -> void:
	var tile := "roofs_" + theme
	var metal := "metal_" + theme
	match kind:
		"spire", "cap", "needle":
			var tall: float = r * {"spire": 3.3, "cap": 1.9, "needle": 5.2}[kind]
			var eave := r + (0.7 if kind != "needle" else 0.35)
			var sides := 8 if kind == "needle" else 16
			var ph := PI / 8.0 if sides == 8 else 0.0
			var prof := [Vector2(0, -0.25), Vector2(eave, -0.25), Vector2(eave, 0.0)]
			for k in range(1, 9):
				var t := k / 8.0
				prof.append(Vector2(r * (1.0 - t) + 0.7 * pow(1.0 - t, 5.0) - r * 0.10 * sin(t * PI), tall * t))
			# old carpentry: every one leans its own way, a little
			var wry := Vector3(sin(p.x * 1.7 + p.z), 0, cos(p.z * 2.3 + p.x)) * r * (0.16 if kind != "needle" else 0.07)
			tm.lathe(p, prof, sides, tile, wry, false, 1.0, ph)
			if sides == 8:
				for k in 8:     # crisp ridges
					var a := TAU * k / 8 + ph
					fd.tube([p + Vector3(cos(a) * r, 0.1, sin(a) * r), p + Vector3(cos(a) * r * 0.42, tall * 0.5, sin(a) * r * 0.42) + wry * 0.25, p + Vector3(0, tall, 0) + wry], [0.10, 0.08, 0.04], metal, 5)
			if r > 2.6 and kind != "needle":
				for k in 4:     # lucarnes
					_on_round(p, r * 0.80, TAU * (k + 0.5) / 4)
					tm.box(Vector3(0, tall * 0.13, 0.5), Vector3(1.0, 1.7, 1.4), stone, Vector3.ZERO, false)
					_lancet(Vector3(0, tall * 0.13 - 0.65, -0.22), 0.55, 1.3)
					tm.lathe(Vector3(0, tall * 0.13 + 0.8, 0.4), [Vector2(0, 0), Vector2(1.05, 0), Vector2(0, 1.7)], 4, tile, Vector3.ZERO, false, 1.0, PI * 0.25)
					_pop()
			if th.get("snow", false):
				tm.lathe(p, [Vector2(eave - 0.3, 0.02), Vector2(eave + 0.08, 0.02), Vector2(r * 0.93, 0.16 + tall * 0.05), Vector2(r * 0.76, tall * 0.17)], sides, "snow_cap", Vector3.ZERO, false, 1.0, ph)
				for k in 10:
					var a := TAU * k / 10 + rng.randf() * 0.4
					fd.lathe(p + Vector3(cos(a) * eave, -0.2, sin(a) * eave), [Vector2(0, -rng.randf_range(0.6, 1.9)), Vector2(0.11, 0)], 5, "ice_block")
			_finial(p + Vector3(0, tall, 0) + wry, r)
		"dome":
			# a drum of tiles, then an onion
			tm.lathe(p, [Vector2(r - 0.35, -0.2), Vector2(r + 0.25, -0.2), Vector2(r + 0.25, 0.1), Vector2(r, 0.15), Vector2(r, 0.95)], 24, "tiles_" + theme)
			tm.lathe(p, [Vector2(r, 0.95), Vector2(r + 0.22, 1.05), Vector2(r + 0.22, 1.3), Vector2(r, 1.35)], 24, metal)
			var prof := []
			var tall := r * 1.9
			for k in 15:
				var t := k / 14.0
				# swells past its drum, then draws in to a point
				var w := (sqrt(maxf(1.0 - pow(maxf(t * 1.25 - 0.25, 0.0), 2.0), 0.0)) + 0.13 * sin(minf(t * 2.6, 1.0) * PI)) * (1.0 if t < 0.55 else lerpf(1.0, 0.0, pow((t - 0.55) / 0.45, 1.7)))
				prof.append(Vector2(r * (w if k < 14 else 0.0), 1.3 + tall * t))
			tm.lathe(p, prof, 24, tile)
			for k in 8:
				var a := TAU * k / 8
				fd.tube(range(0, 15, 2).map(func(q: int) -> Vector3: return p + Vector3(cos(a) * prof[q].x, prof[q].y, sin(a) * prof[q].x)), [0.13, 0.13, 0.13, 0.12, 0.11, 0.09, 0.07, 0.04], metal, 5)
			tm.lathe(p + Vector3(0, 1.3 + tall - 0.3, 0), [Vector2(0.16, 0), Vector2(0.36, 0.4), Vector2(0.12, 0.8), Vector2(0.26, 1.1), Vector2(0.05, 1.5), Vector2(0, 3.0)], 10, metal)
			_push(p + Vector3(0, 1.3 + tall + 3.1, 0))
			_ring(fd, Vector3.ZERO, 0.42, 0.08, metal, 16)
			_pop()
		"horns":
			# a crown of black claws round a burning heart
			tm.lathe(p, [Vector2(r * 0.8, -0.25), Vector2(r + 0.4, -0.25), Vector2(r + 0.5, 0.5), Vector2(r * 0.9, 0.9), Vector2(0, r * 0.9)], 8, "obsidian", Vector3.ZERO, false, 1.0, PI / 8.0)
			var tall := r * 3.6
			tm.lathe(p, [Vector2(r * 0.42, r * 0.4), Vector2(r * 0.5, tall * 0.35), Vector2(r * 0.2, tall * 0.7), Vector2(0, tall)], 6, "roofs_ashen")
			# the heart: cooled crust, the fire showing only in the cracks between
			tm.lathe(p, [Vector2(r * 0.50, r * 0.55), Vector2(r * 0.54, r * 0.95), Vector2(r * 0.46, r * 1.3)], 8, "ember_seam")
			for k in 11:
				var a := TAU * k / 11.0 + 0.2 * sin(k * 3.7)
				tm.blob(p + Vector3(cos(a) * r * 0.50, r * (0.74 + 0.34 * absf(sin(k * 2.3))), sin(a) * r * 0.50), Vector3(r * 0.17, r * (0.26 + 0.1 * sin(k * 1.9)), r * 0.17), "obsidian", 6, 3)
			for k in 8:
				var a := TAU * k / 8 + PI / 8.0
				var d := Vector3(cos(a), 0, sin(a))
				var long := tall * (0.62 if k % 2 == 0 else 0.42)
				tm.tube([p + d * r * 0.95, p + d * r * 1.32 + Vector3(0, long * 0.3, 0), p + d * r * 1.12 + Vector3(0, long * 0.68, 0), p + d * r * 0.5 + Vector3(0, long, 0)],
					[r * 0.19, r * 0.17, r * 0.11, 0.02], "obsidian", 5)
		"crystal":
			var tall := r * 2.3
			var prof := [Vector2(0, -0.25), Vector2(r + 0.6, -0.25), Vector2(r + 0.6, 0.0)]
			for k in range(1, 8):
				var t := k / 7.0
				prof.append(Vector2(lerpf(r, r * 0.24, pow(t, 0.62)) + 0.5 * pow(1.0 - t, 5.0), tall * t))
			tm.lathe(p, prof, 16, tile)
			tm.lathe(p + Vector3(0, tall, 0), [Vector2(r * 0.24, -0.2), Vector2(r * 0.46, 0.2), Vector2(r * 0.40, 0.5), Vector2(0, 0.5)], 12, metal)
			var c := p + Vector3(0, tall + 0.3, 0)
			for k in 5:
				var a := TAU * k / 5
				var lean := Vector3(cos(a), 0, sin(a)) * (0.42 if k > 0 else 0.0)
				var long := r * (1.9 if k == 0 else rng.randf_range(0.7, 1.15))
				Crystals.into_town_mesh(tm, c, (Vector3.UP + lean).normalized(), long * 0.12, long, "violet" if k % 2 == 0 else "teal", int(p.x * 13.0 + k))


func _finial(p: Vector3, r: float) -> void:
	var metal := "metal_" + theme
	var s := clampf(r / 3.0, 0.5, 1.8)
	tm.lathe(p + Vector3(0, -0.5 * s, 0), [Vector2(0, 0), Vector2(0.24, 0), Vector2(0.1, 0.5), Vector2(0.32, 0.8), Vector2(0.32, 1.0), Vector2(0.08, 1.3), Vector2(0.05, 2.6), Vector2(0, 3.4)].map(func(q: Vector2) -> Vector2: return q * s), 8, metal)
	var cloth := String(th.banner)
	var a := p + Vector3(0, 1.9 * s, 0)
	var long := 2.6 * s
	J.cloth(tm, 5, 2, cloth, 0, Vector2(long, 1.0 * s), func(u: float, v: float) -> Vector3:
		return a + Vector3(long * u, -0.10 * s * u - 1.0 * s * lerpf(v, 0.42, u * u * 0.9), 0.16 * s * sin(u * 5.0 + p.x) * u))


## A thorned stem winding up a tower.
func _vine(p: Vector3, r: float, h: float) -> void:
	# three briars plaited round the tower, one of them winding the other way
	for v in 3:
		var pts := []
		var radii := []
		var start := rng.randf() * TAU
		var way := -1.0 if v == 1 else 1.0
		var reach := h * rng.randf_range(0.75, 0.98)
		var turns := reach / rng.randf_range(15.0, 22.0)
		var n := int(turns * 14)
		var thick := 0.42 if v == 0 else 0.26
		var drift := rng.randf() * TAU
		for k in n + 1:
			var t := k / float(n)
			var a := start + way * (t * turns * TAU + 0.12 * sin(t * 17.0 + drift))
			pts.append(p + Vector3(cos(a), 0, sin(a)) * (r + 0.25 + 0.2 * sin(t * 40.0) + (1.0 - t) * 0.8) + Vector3(0, -0.5 + t * reach + 0.35 * sin(t * 23.0 + drift), 0))
			radii.append(lerpf(thick, 0.07, t))
		tm.tube(pts, radii, "bark", 7)
		for k in range(1, n):
			var out := ((pts[k] as Vector3) - p) * Vector3(1, 0, 1)
			out = out.normalized()
			var side := out.rotated(Vector3.UP, rng.randf_range(-0.7, 0.7)) + Vector3(0, rng.randf_range(-0.2, 0.7), 0)
			fd.push(Transform3D(Basis(Quaternion(Vector3.UP, side.normalized())), pts[k]))
			fd.lathe(Vector3.ZERO, [Vector2(0.13, 0), Vector2(0, rng.randf_range(0.5, 1.0))], 3, "bark")
			fd.pop()
			# leaves in sprays, a rose here and there
			for q in 7:      # each on the cane it grows from
				var d: Vector3 = (out * rng.randf_range(0.2, 1.0) + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.6, 0.9), rng.randf_range(-0.9, 0.9))).normalized()
				var at: Vector3 = (pts[k - 1] as Vector3).lerp(pts[k], rng.randf()) + d * float(radii[k]) * 0.8
				var l := rng.randf_range(0.35, 0.6)
				var wide := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() * l * 0.3
				var up := wide.cross(d).normalized()
				up *= signf(up.y) if up.y != 0.0 else 1.0
				tm.quad(at, at + d * l * 0.5 + wide, at + d * l + Vector3(0, -0.08, 0), at + d * l * 0.5 - wide, "ivy", [], [up, up, up, up])
			if rng.randf() < 0.14:
				_briar_rose(pts[k] + out * 0.45, out)


func _briar_rose(at: Vector3, out: Vector3) -> void:
	fd.push(Transform3D(Basis(Quaternion(Vector3.UP, (out + Vector3(0, 0.4, 0)).normalized())), at))
	for ring in 2:
		for k in 5:
			var a := TAU * (k + ring * 0.5) / 5.0
			fd.blob(Vector3(cos(a), 0.12 * ring, sin(a)) * (0.24 - ring * 0.1), Vector3(0.2, 0.09, 0.2) * (1.0 - ring * 0.25), "cloth_wine" if ring else "cloth_rust", 5, 2)
	fd.blob(Vector3(0, 0.16, 0), Vector3(0.09, 0.1, 0.09), "straw", 4, 2)
	fd.pop()


# --- The curtain --------------------------------------------------------------

## A paved floor on solid stone, with a skirt that runs into the hill.
func _ground_works() -> void:
	_solid_slab(RING, -6.0, 0.0, String(th.floor))
	_pave(tm, RING, 0.0, String(th.floor))
	# the way in: a flagged apron that eases down to the road
	var v := PackedVector3Array()
	for x: float in [-7.0, 7.0]:
		for q: Vector2 in [Vector2(-49, 0), Vector2(-57, 0), Vector2(-64, -0.75), Vector2(-64, -4), Vector2(-49, -4)]:
			v.append(Vector3(x, q.y, q.x))
	tm.add_shape(TownMesh.hull_shape(v), Transform3D.IDENTITY, String(th.floor))
	var up := Vector3.UP
	tm.quad(Vector3(-7, 0.01, -49), Vector3(7, 0.01, -49), Vector3(7, 0.01, -57), Vector3(-7, 0.01, -57), String(th.floor), [], [up, up, up, up])
	tm.quad(Vector3(-7, 0.01, -57), Vector3(7, 0.01, -57), Vector3(7, -0.75, -64), Vector3(-7, -0.75, -64), String(th.floor), [], [up, up, up, up])
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * 7.2, -0.9, -60), Vector3(0.6, 3.0, 9.0), trim)
		_guardian(Vector3(sx * 11.8, -0.3, -60.5), 0.0, 11.0)


## Every stretch between two corners, in a frame with x along it and -Z outside.
func _curtain() -> void:
	for i in RING.size():
		var a: Vector2 = RING[i]
		var b: Vector2 = RING[(i + 1) % RING.size()]
		var mid := (a + b) * 0.5
		var out := (b - a).orthogonal().normalized()
		if out.dot(mid) < 0.0:
			out = -out
		var len := a.distance_to(b)
		var h := WH if i in [0, 1, 5, 6, 7] else U + 11.0
		_push(Vector3(mid.x, 0, mid.y), _facing(out))
		if i == 7:
			_wall(-len * 0.5, -13.0, h, false)
			_wall(13.0, len * 0.5, h, false)
		else:
			_wall(-len * 0.5, len * 0.5, h, i in (th.gaps as Array))
		if i == 0 or i == 6:
			_wall_stair(1.0 if i == 0 else -1.0, h)
		_pop()
		await Pace.rest("castle: curtain")


func _wall(x0: float, x1: float, h: float, broken: bool) -> void:
	var w := x1 - x0
	var xc := (x0 + x1) * 0.5
	var face := -T * 0.5
	if broken:
		# the middle has come down to half height; the ends still stand
		var n := int(w / 2.2)
		for k in n:
			var t := (k + 0.5) / n
			var dip := smoothstep(0.12, 0.42, t) * (1.0 - smoothstep(0.58, 0.88, t))
			var top := lerpf(h + 0.4, h * 0.42, dip) + rng.randf_range(-0.8, 0.8)
			tm.box(Vector3(x0 + (k + 0.5) * w / n, top * 0.5 - 3.0, 0), Vector3(w / n + 0.02, top + 6.0, T), stone)
			if dip > 0.1 or rng.randf() < 0.6:
				_broken(Vector3(x0 + (k + rng.randf_range(0.3, 0.7)) * w / n, top + 0.45, rng.randf_range(-0.9, 0.9)), Vector3(rng.randf_range(1.0, 1.9), 1.0, rng.randf_range(1.2, 2.2)), stone, Vector3(0, rng.randf_range(-12, 12), rng.randf_range(-5, 5)), false)
		_rubble(Vector3(xc, 0, -T * 0.5 - 2.4), 9.0)
		_rubble(Vector3(xc, 0, T * 0.5 + 2.4), 8.0)
	else:
		tm.box(Vector3(xc, h * 0.5 - 3.0, 0), Vector3(w, h + 6.0, T), stone)
		_parapet(x0, x1, h, face)
		tm.box(Vector3(xc, h + 0.02, 0.2), Vector3(w, 0.06, T - 0.6), String(th.floor), Vector3.ZERO, false)
	# a battered foot with a moulding on top
	var n1 := Vector3(0, 0.35, -1).normalized()
	tm.quad(Vector3(x0, -6, face - 2.4), Vector3(x1, -6, face - 2.4), Vector3(x1, 3.4, face - 0.25), Vector3(x0, 3.4, face - 0.25), dark, [], [n1, n1, n1, n1])
	tm.box(Vector3(xc, 3.55, face - 0.15), Vector3(w, 0.4, 0.5), trim, Vector3.ZERO, false)
	# buttresses, with a slit or a banner between them
	var bays := maxi(int(w / 7.5), 1)
	for k in bays + 1:
		var x := x0 + k * w / bays
		if k > 0 and k < bays:
			var top := h - 2.6 if not broken else h * 0.36
			tm.box(Vector3(x, top * 0.5 - 1.0, face - 0.55), Vector3(1.5, top + 2.0, 1.3), stone, Vector3.ZERO, false)
			var sl := Vector3(0, 1.0, -0.8).normalized()
			tm.quad(Vector3(x - 0.75, top, face - 1.2), Vector3(x + 0.75, top, face - 1.2), Vector3(x + 0.75, top + 1.2, face), Vector3(x - 0.75, top + 1.2, face), trim, [], [sl, sl, sl, sl])
			fd.box(Vector3(x, top * 0.55, face - 0.6), Vector3(1.7, 0.3, 1.5), trim, Vector3.ZERO, false)
		if k < bays and not broken:
			var m := x0 + (k + 0.5) * w / bays
			if k % 2 == 1:
				_banner(Vector3(m, h - 2.4, face - 0.1), 1.9, 5.6)
			else:
				_lancet(Vector3(m, 6.0, face), 0.75, 2.6)
	if not broken:
		_garrison.append([tm.xf * Vector3(lerpf(x0, x1, 0.42), h + 0.2, 0.3), true])


## Up the inside of a wall to its walk, from the gate end to the far end.
## dir: which way along local x the far end lies.
func _wall_stair(dir: float, h: float) -> void:
	# in a frame of its own, so the flight always climbs along +x
	var turned := dir < 0.0
	var z0 := T * 0.5
	var z1 := z0 + 2.8
	if turned:
		_push(Vector3.ZERO, 180.0)
		z0 = -T * 0.5 - 2.8
		z1 = -T * 0.5
	var zc := (z0 + z1) * 0.5
	_flight(-8.5, 0.0, 9.5, h, z0, z1, -0.5, stone)
	tm.box(Vector3(11.0, h * 0.5, zc), Vector3(3.0, h, z1 - z0), stone)
	var rail := z1 - 0.15 if not turned else z0 + 0.15
	for k in 5:
		var x := -7.6 + k * 4.2
		var y := h * clampf((x + 8.5) / 18.0, 0.0, 1.0)
		fd.box(Vector3(x, y + 0.7, rail), Vector3(0.35, 1.7, 0.35), trim, Vector3.ZERO, false)
	_stairs.append([tm.xf * Vector3(-9.6, 0, zc), tm.xf * Vector3(10.4, h, zc), tm.xf * Vector3(10.4, h, 0.0)])
	if turned:
		_flames.append(tm.xf * Vector3(3.0, h, 0.2))
		_pop()


func _corner_towers() -> void:
	for i in RING.size():
		var p := _at(RING[i], 0.0)
		var big := i in [0, 7]
		var h: float = (WH + 8.0 + rng.randf_range(0.0, 2.5) + (5.0 if i in [3, 4] else 0.0)) * float(th.h)
		_tower(p, (5.0 if big else 4.6) * float(th.r), h, {"broken": i in (th.broken as Array)})
		await Pace.rest("castle: corner towers")


# --- The gate ------------------------------------------------------------------

func _gatehouse() -> void:
	var z := -50.0
	var gh: float = th.get("gate_h", 25.0 * float(th.h))
	for sx: float in [-1.0, 1.0]:
		_tower(Vector3(sx * 10.2, 0, z - 1.0), 5.0 * lerpf(1.0, th.r, 0.5), gh, {"windows": 9.0})
		_banner_round(Vector3(sx * 10.2, 0, z - 1.0), 5.0 * lerpf(1.0, th.r, 0.5), -PI * 0.5, 17.5, 2.6, 9.0)
		await Pace.rest("castle: gate towers")
	var f := z - 4.6
	var b := z + 5.0
	var top := 18.0
	# the block between them, pierced by the arch
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * 5.4, top * 0.5 - 1.0, (f + b) * 0.5), Vector3(2.8, top + 2.0, b - f), stone)
	_arch_wall(tm, 4.0, 4.6, 4.6, top, f, b, stone, trim, 7)
	_solid(Vector3(0, (8.2 + top) * 0.5, (f + b) * 0.5), Vector3(8.2, top - 8.2, b - f))
	tm.box(Vector3(0, top + 0.02, (f + b) * 0.5), Vector3(13.6, 0.08, b - f), String(th.floor), Vector3.ZERO, false)
	# three orders of carving round the mouth
	_arch_trim(tm, 4.0, 4.6, 4.6, 0.0, 0.55, f, 0.18, trim, 7)
	_arch_trim(tm, 4.55, 4.6, 5.28, 0.0, 0.7, f, 0.42, "frieze_" + theme, 7)
	_arch_trim(fd, 5.25, 4.6, 6.15, 0.0, 0.3, f, 0.62, String(th.get("gate_rim", "metal_" + theme)), 7)
	_rose(Vector3(0, 13.6, f), 1.7)
	for sx: float in [-1.0, 1.0]:
		_lancet(Vector3(sx * 4.2, 11.4, f), 1.0, 3.6, true)
	_push(Vector3(0, 0, 0))
	_parapet(-5.6, 5.6, top, f)
	_pop()
	_push(Vector3(0, 0, b), 180.0)
	_parapet(-6.6, 6.6, top, 0.0)
	_rose(Vector3(0, 13.2, 0), 1.7)
	_arch_trim(tm, 4.0, 4.6, 4.6, 0.0, 0.6, 0.0, 0.25, trim, 7)
	_pop()
	for sx: float in [-1.0, 1.0]:
		_pinnacle(Vector3(sx * 5.0, top + 0.6, f - 0.3), 0.9, 5.2)
	# portcullis, half raised
	var pz := z - 2.4
	for k in 13:
		var x := -3.6 + k * 0.6
		tm.box(Vector3(x, 7.6, pz), Vector3(0.15, 4.8, 0.15), "iron", Vector3.ZERO, false)
		tm.lathe(Vector3(x, 4.7, pz), [Vector2(0, 0), Vector2(0.12, 0.5)], 4, "iron")
	for k in 4:
		tm.box(Vector3(0, 5.6 + k * 1.05, pz), Vector3(7.8, 0.15, 0.2), "iron", Vector3.ZERO, false)
	# the leaves, swung back against the passage
	for sx: float in [-1.0, 1.0]:
		tm.push_at(Vector3(sx * 3.85, 0, z + 3.0), sx * -96.0)
		tm.box(Vector3(-sx * 1.9, 3.3, 0), Vector3(3.8, 6.6, 0.3), "boards")
		for k in 4:
			tm.box(Vector3(-sx * 1.9, 0.8 + k * 1.7, -0.19), Vector3(3.7, 0.24, 0.08), "iron", Vector3.ZERO, false)
		tm.pop()
		_torch(Vector3(sx * 3.85, 3.2, z - 0.4), sx)
		_cresset(Vector3(sx * 5.5, 5.4, f - 0.2))
		_garrison.append([Vector3(sx * 3.0, top + 0.3, z + 1.0), true])
	_garrison.append([Vector3(0, 0.2, z + 12.0), false])


# --- The upper court -------------------------------------------------------------

func _terrace() -> void:
	var z := TERRACE_Z
	var inner := [Vector2(-48.2, z), Vector2(48.2, z), Vector2(48.2, 12), Vector2(40.4, 46.2), Vector2(-40.4, 46.2), Vector2(-48.2, 12)]
	_solid_slab(inner, U - 1.1, U, String(th.floor))
	_pave(tm, inner, U, String(th.floor))
	# the retaining wall, with the crypt's door in it
	var dx := CRYPT_DOOR.x
	for span: Array in [[-48.2, dx - 1.5], [dx + 1.5, -6.0], [6.0, 48.2]]:
		tm.box(Vector3((span[0] + span[1]) * 0.5, U * 0.5 - 0.5, z + 0.75), Vector3(span[1] - span[0], U + 1.0, 1.5), stone)
	tm.box(Vector3(dx, (3.5 + U) * 0.5, z + 0.75), Vector3(3.0, U - 3.5, 1.5), stone)
	_solid(Vector3(0, U * 0.5 - 0.5, z + 1.5), Vector3(12.2, U + 1.0, 3.0))
	# balustrade
	for sx: float in [-1.0, 1.0]:
		var n := 20
		for k in n:
			var x := sx * (7.2 + k * 2.05)
			fd.lathe(Vector3(x, U, z + 0.4), [Vector2(0.2, 0), Vector2(0.2, 0.12), Vector2(0.09, 0.2), Vector2(0.17, 0.45), Vector2(0.08, 0.8), Vector2(0.2, 0.92), Vector2(0, 0.92)], 8, trim)
			fd.lathe(Vector3(x + 1.02, U, z + 0.4), [Vector2(0.2, 0), Vector2(0.2, 0.12), Vector2(0.09, 0.2), Vector2(0.17, 0.45), Vector2(0.08, 0.8), Vector2(0.2, 0.92), Vector2(0, 0.92)], 8, trim)
		tm.box(Vector3(sx * 27.4, U + 1.02, z + 0.4), Vector3(41.6, 0.22, 0.5), trim, Vector3.ZERO, false)
		_solid(Vector3(sx * 27.4, U + 0.6, z + 0.4), Vector3(41.6, 1.2, 0.4))
	_band(tm, -48.0, -6.2, U - 1.0, 0.9, z - 0.06, "frieze_" + theme)
	_band(tm, 6.2, 48.0, U - 1.0, 0.9, z - 0.06, "frieze_" + theme)
	# the grand stair
	_push(Vector3(0, 0, 0), -90.0)
	_flight(-13.0, 0.0, z + 0.05, U, -6.0, 6.0, -0.5, trim)
	_band_floor(-13.0, z, -1.7, 1.7)
	_pop()
	for sx: float in [-1.0, 1.0]:
		_plinth(Vector3(sx * 6.7, 0.0, -12.6), 2.3)
		_beast(Vector3(sx * 6.7, 2.3, -12.6), sx)
		_sloped_rail(sx * 6.7, -11.7, z)
		_brazier(Vector3(sx * 9.4, U, z + 3.2))
	# inlaid way from the stair to the keep's door
	tm.box(Vector3(0, U + 0.02, 8.0), Vector3(7.2, 0.06, 11.6), "inlay_" + theme, Vector3.ZERO, false)
	_garrison.append([Vector3(-9.0, U + 0.2, 8.0), false])
	_garrison.append([Vector3(9.0, U + 0.2, 8.0), false])


## A runner of friezes set into the grand stair's middle, one strip a step.
func _band_floor(x0: float, x1: float, z0: float, z1: float) -> void:
	var n := int(U / 0.3)
	var dx := (x1 - x0) / n
	for k in n:
		var y := (k + 1) * U / n
		var x := x0 + k * dx - 0.045
		var nn: Vector3 = Vector3(-1, 0, 0)
		fd.quad(Vector3(x, y - 0.3, z0), Vector3(x, y - 0.3, z1), Vector3(x, y - 0.1, z1), Vector3(x, y - 0.1, z0), "frieze_" + theme,
			[Vector2(z0, 0), Vector2(z1, 0), Vector2(z1, 0.2), Vector2(z0, 0.2)], [nn, nn, nn, nn])


func _sloped_rail(x: float, z0: float, z1: float) -> void:
	var a := atan2(U, z1 - z0)
	var len := sqrt(U * U + (z1 - z0) * (z1 - z0))
	tm.box(Vector3(x, U * 0.5 + 0.55, (z0 + z1) * 0.5), Vector3(1.1, 1.5, len), trim, Vector3(-rad_to_deg(a), 0, 0))
	tm.box(Vector3(x, U * 0.25, (z0 + z1) * 0.5 + (z1 - z0) * 0.25), Vector3(1.0, U * 0.5, (z1 - z0) * 0.5), stone, Vector3.ZERO, false)


## One of the old lords, lying along z with the head at +z.
func _tomb(q: Vector3) -> void:
	ins.box(q + Vector3(0, 0.45, 0), Vector3(1.5, 0.9, 2.7), trim)
	ins.box(q + Vector3(0, 0.98, 0), Vector3(1.7, 0.18, 2.9), dark, Vector3.ZERO, false)
	ins.blob(q + Vector3(0, 1.15, 0.95), Vector3(0.24, 0.24, 0.28), "ancient_statue", 10, 6)
	ins.blob(q + Vector3(0, 1.1, 0.1), Vector3(0.42, 0.26, 0.95), "ancient_statue", 12, 6)
	ins.box(q + Vector3(0, 1.38, -0.1), Vector3(0.12, 0.06, 1.7), "metal_" + theme, Vector3.ZERO, false)


## What guards a stair: lion before, eagle behind the eyes, lying up on its
## block with one paw over the edge. The two of a pair look toward each other.
func _beast(p: Vector3, sx: float) -> void:
	var m := "ancient_statue"
	tm.push_at(p, sx * 9.0)
	# haunches, a long back, a deep chest rising into the neck
	tm.tube([Vector3(0, 0.42, 1.0), Vector3(0, 0.62, 0.78), Vector3(0, 0.74, 0.35), Vector3(0, 0.80, -0.15), Vector3(0, 1.05, -0.5), Vector3(0.0, 1.45, -0.68), Vector3(-sx * 0.05, 1.82, -0.72)], [0.12, 0.46, 0.44, 0.42, 0.47, 0.38, 0.27], m, 12)
	# the head, turned a little; a hooked beak, a heavy brow
	var h := Vector3(-sx * 0.10, 2.0, -0.82)
	var look := Vector3(-sx * 0.32, -0.10, -1.0).normalized()
	var side := look.cross(Vector3.UP).normalized()
	tm.tube([h - look * 0.28 + Vector3(0, -0.02, 0), h, h + look * 0.24 + Vector3(0, -0.02, 0), h + look * 0.42 + Vector3(0, -0.10, 0), h + look * 0.50 + Vector3(0, -0.24, 0)], [0.18, 0.27, 0.2, 0.11, 0.02], m, 10)
	tm.tube([h + look * 0.2 + Vector3(0, -0.17, 0), h + look * 0.38 + Vector3(0, -0.23, 0)], [0.10, 0.03], m, 6)
	for s: float in [-1.0, 1.0]:
		tm.tube([h + look * 0.30 + side * s * 0.05 + Vector3(0, 0.10, 0), h + look * 0.1 + side * s * 0.19 + Vector3(0, 0.15, 0), h - look * 0.16 + side * s * 0.2 + Vector3(0, 0.17, 0)], [0.03, 0.06, 0.03], m, 5)
		tm.blob(h + look * 0.15 + side * s * 0.18 + Vector3(0, 0.05, 0), Vector3(0.045, 0.04, 0.05), "ancient_dark", 6, 4)
		tm.tube([h - look * 0.12 + side * s * 0.16 + Vector3(0, 0.18, 0), h - look * 0.22 + side * s * 0.23 + Vector3(0, 0.46, 0)], [0.08, 0.015], m, 5)
		# forelegs stretched out, one paw over the edge
		var far := -1.36 if s * sx > 0.0 else -1.12
		tm.tube([Vector3(s * 0.27, 0.8, -0.45), Vector3(s * 0.34, 0.36, -0.52), Vector3(s * 0.32, 0.15, -0.8), Vector3(s * 0.3, 0.11, far)], [0.24, 0.19, 0.13, 0.12], m, 8)
		for c in 3:
			tm.tube([Vector3(s * 0.3 + (c - 1) * 0.08, 0.14, far + 0.05), Vector3(s * 0.3 + (c - 1) * 0.095, 0.09, far - 0.15), Vector3(s * 0.3 + (c - 1) * 0.1, 0.01, far - 0.2)], [0.055, 0.05, 0.015], m, 5)
		# hind legs folded
		tm.tube([Vector3(s * 0.26, 0.6, 0.7), Vector3(s * 0.47, 0.42, 0.5), Vector3(s * 0.45, 0.13, 0.78), Vector3(s * 0.42, 0.10, 0.25)], [0.28, 0.27, 0.13, 0.09], m, 8)
		# wings, half shut: a strong leading edge and seven feathers behind it
		var root_ := Vector3(s * 0.36, 1.12, -0.3)
		var wrist := Vector3(s * 0.62, 1.86, 0.1)
		tm.tube([root_, root_.lerp(wrist, 0.5) + Vector3(s * 0.12, 0.05, -0.12), wrist, wrist + Vector3(-s * 0.02, -0.05, 0.25)], [0.16, 0.13, 0.12, 0.05], m, 7)
		for q in 7:
			var t := q / 6.0
			var from := root_.lerp(wrist, t) + Vector3(s * 0.04, 0, 0.02)
			var long := lerpf(0.75, 1.35, t)
			var dir := Vector3(-s * 0.06, lerpf(-0.12, 0.05, t), 1.0).normalized()
			tm.tube([from, from + dir * long * 0.55 + Vector3(s * 0.05, 0, 0), from + dir * long - Vector3(s * 0.05, 0.14, 0)], [0.07, 0.11, 0.015], m, 5)
	for q in 9:      # the ruff
		var a := lerpf(-2.0, 2.0, q / 8.0)
		var o := Vector3(sin(a) * 0.30, 0, -cos(a) * 0.28)
		tm.tube([Vector3(0, 1.72, -0.7) + o * 0.8, Vector3(0, 1.5, -0.68) + o * 1.35, Vector3(0, 1.18, -0.62) + o * 1.45], [0.05, 0.10, 0.015], m, 5)
	tm.tube([Vector3(0, 0.35, 1.05), Vector3(sx * 0.5, 0.12, 1.1), Vector3(sx * 0.72, 0.1, 0.6), Vector3(sx * 0.66, 0.14, 0.2)], [0.08, 0.06, 0.05, 0.09], m, 6)
	tm.pop()


## The block under a statue: a stepped foot, a die with a carved band, a cap.
func _plinth(p: Vector3, h: float) -> void:
	tm.box(p + Vector3(0, 0.05, 0), Vector3(2.5, 0.5, 3.3), dark, Vector3.ZERO, false)
	tm.box(p + Vector3(0, 0.42, 0), Vector3(2.2, 0.26, 3.0), trim, Vector3.ZERO, false)
	tm.box(p + Vector3(0, h * 0.5 - 0.1, 0), Vector3(1.9, h - 0.4, 2.7), trim)
	tm.box(p + Vector3(0, h - 0.14, 0), Vector3(2.2, 0.28, 3.0), trim, Vector3.ZERO, false)
	for s in 4:
		var d := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][s] as Vector2
		_push(p + Vector3(d.x * 0.96, 0, d.y * 1.36), _facing(d))
		var half := 0.94 if s % 2 == 0 else 1.34
		_band(fd, -half, half, h - 0.95, 0.6, 0.0, "frieze_" + theme)
		_pop()


## A robed warden in stone, h metres tall, both hands on a sword. Faces -Z.
func _guardian(p: Vector3, yaw: float, h: float, m := "ancient_statue", mesh: TownMesh = null) -> void:
	var g := tm if mesh == null else mesh
	var s := h / 10.0
	g.push(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis.from_scale(Vector3.ONE * s), p))
	g.lathe(Vector3.ZERO, [Vector2(2.3, -1.5), Vector2(2.3, 0.9), Vector2(2.05, 1.1), Vector2(1.9, 1.3), Vector2(0, 1.3)], 8, trim, Vector3.ZERO, false, 1.0, PI / 8.0)
	# the robe, in deep folds
	var rows := [[1.3, 1.55], [2.6, 1.3], [4.2, 1.08], [5.4, 1.0], [6.4, 1.18], [7.2, 1.12], [7.7, 0.55]]
	var n := 26
	var pt := func(row: int, k: int) -> Vector3:
		var a := TAU * k / n
		var y: float = rows[row][0]
		var fold := 0.10 * sin(a * 9.0 + y * 0.35) * clampf((5.6 - y) / 3.0, 0.0, 1.0)
		var r: float = rows[row][1] * (1.0 + fold)
		return Vector3(cos(a) * r, y, sin(a) * r * 0.74)
	for row in rows.size() - 1:
		for k in n:
			var q := [pt.call(row, k), pt.call(row, k + 1), pt.call(row + 1, k + 1), pt.call(row + 1, k)]
			var nn: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[3] as Vector3) - q[0]).normalized()
			if nn.dot(Vector3(q[0].x, 0, q[0].z)) < 0.0:
				nn = -nn
			g.quad(q[0], q[1], q[2], q[3], m, [], [nn, nn, nn, nn])
	# hood over a shadowed face
	g.blob(Vector3(0, 8.3, 0.05), Vector3(0.68, 0.86, 0.72), m, 14, 9)
	g.lathe(Vector3(0, 8.55, 0.1), [Vector2(0, -0.6), Vector2(0.80, -0.75), Vector2(0.84, 0.0), Vector2(0.62, 0.6), Vector2(0, 0.95)], 14, m)
	g.blob(Vector3(0, 8.15, -0.62), Vector3(0.34, 0.46, 0.14), "ancient_dark", 10, 6)
	for sx: float in [-1.0, 1.0]:
		g.blob(Vector3(sx * 1.2, 7.05, 0), Vector3(0.62, 0.5, 0.6), m, 10, 6)
		g.tube([Vector3(sx * 1.35, 6.9, 0), Vector3(sx * 1.45, 5.7, -0.45), Vector3(sx * 0.75, 5.15, -1.05), Vector3(sx * 0.12, 5.25, -1.35)], [0.46, 0.42, 0.34, 0.2], m, 10)
	# the sword, point on the plinth
	g.box(Vector3(0, 3.1, -1.4), Vector3(0.42, 3.8, 0.12), trim, Vector3.ZERO, false)
	g.box(Vector3(0, 5.0, -1.4), Vector3(1.9, 0.26, 0.26), "metal_" + theme, Vector3.ZERO, false)
	g.box(Vector3(0, 5.6, -1.4), Vector3(0.2, 1.1, 0.2), m, Vector3.ZERO, false)
	g.blob(Vector3(0, 6.25, -1.4), Vector3.ONE * 0.24, "metal_" + theme, 8, 5)
	g.pop()
	if mesh == null:
		_solid_round(p, 2.2 * s, -1.0, h * 0.85)


## Covered walks against the retaining wall, either side of the grand stair.
func _colonnades() -> void:
	var z := TERRACE_Z - 4.2
	for sx: float in [-1.0, 1.0]:
		var n := 9
		var step := 4.2
		for k in n + 1:
			var x := sx * (9.0 + k * step)
			if absf(x) > 47.0:
				continue
			var gone: bool = not th.lived and (k * 3 + (1 if sx > 0.0 else 4) + theme.length()) % 7 == 2 and k > 0 and k < n
			if gone:      # snapped off: a stump, a wooden prop somebody set in its place, drums on the paving
				_column(tm, Vector3(x, 0, z), 0.34, 1.05, true)
				fd.tube([Vector3(x + 0.5, 0, z + 0.2), Vector3(x + 0.38, 1.6, z + 0.14), Vector3(x + 0.2, 3.2, z)], [0.13, 0.12, 0.11], "timber_old", 7)
				_broken(Vector3(x - 0.9, 0.3, z - 0.9), Vector3(1.3, 0.62, 0.64), trim, Vector3(4, 33, 8))
				_broken(Vector3(x + 0.7, 0.28, z - 1.5), Vector3(0.9, 0.56, 0.6), trim, Vector3(-6, -50, 5))
			else:
				_column(tm, Vector3(x, 0, z), 0.34, 3.1)
			_solid_round(Vector3(x, 0, z), 0.4, 0.0, 3.2)
			# the wall between two arches
			tm.box(Vector3(x, 4.05, z), Vector3(0.56, 1.9, 0.6), trim, Vector3.ZERO, false)
			# pilaster and carved panel on the wall behind
			tm.box(Vector3(x, 2.4, TERRACE_Z - 0.12), Vector3(0.6, 4.8, 0.3), trim, Vector3.ZERO, false)
			if k == n or absf(x + sx * step) > 47.0:
				continue
			_push(Vector3(x + sx * step * 0.5, 0, z))
			_arch_wall(tm, step * 0.5 - 0.28, 3.1, 1.95, 5.0, -0.3, 0.3, trim, "", 4)
			_pop()
			var mid := x + sx * step * 0.5
			if absf(mid - CRYPT_DOOR.x) > 1.6:
				_panel(tm, Vector3(mid, 0.0, TERRACE_Z - 0.05), (k * 2 + (0 if sx > 0.0 else 1)) % 3)
		var xa := sx * 8.6
		var xb := sx * 47.2
		var up := Vector3(0, 1, -0.25).normalized()
		var x0 := minf(xa, xb)
		var x1 := maxf(xa, xb)
		tm.quad(Vector3(x0, 4.85, z - 0.8), Vector3(x1, 4.85, z - 0.8), Vector3(x1, 5.9, TERRACE_Z), Vector3(x0, 5.9, TERRACE_Z), "roofs_" + theme,
			[Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, 4.6), Vector2(x0, 4.6)], [up, up, up, up])
		tm.quad(Vector3(x0, 4.78, z - 0.8), Vector3(x1, 4.78, z - 0.8), Vector3(x1, 5.8, TERRACE_Z), Vector3(x0, 5.8, TERRACE_Z), "wood_dark", [], [-up, -up, -up, -up])
		_band(tm, x0, x1, 4.35, 0.5, z - 0.82, "frieze_" + theme)
		tm.box(Vector3((x0 + x1) * 0.5, 4.6, z - 0.55), Vector3(x1 - x0, 0.5, 0.5), trim, Vector3.ZERO, false)


## The carved panel between two pilasters (the crypt's door wears one too).
func _panel(m: TownMesh, at: Vector3, kind := 0) -> void:
	m.push_at(at)
	var f := [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD]
	m.quad(Vector3(-1.35, 0.15, 0), Vector3(1.35, 0.15, 0), Vector3(1.35, 3.6, 0), Vector3(-1.35, 3.6, 0), dark, [], f)
	# a blind arch on two slim shafts, its sill worn by people sitting on it
	_arch_trim(m, 0.92, 1.95, 1.2, 0.5, 0.2, 0.0, 0.17, trim, 4)
	m.box(Vector3(0, 0.36, -0.2), Vector3(2.6, 0.26, 0.5), trim, Vector3.ZERO, false)
	match kind:
		0:      # the moon over a stone, cut deep
			m.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 2.0, 0.0)))
			m.lathe(Vector3.ZERO, [Vector2(0.56, 0), Vector2(0.55, 0.1), Vector2(0.47, 0.12), Vector2(0.43, 0.04), Vector2(0.2, 0.05), Vector2(0.15, 0.12), Vector2(0, 0.14)], 16, trim)
			m.pop()
			for k in 7:
				var a := TAU * k / 7.0 + 0.3
				m.tube([Vector3(cos(a) * 0.2, 2.0 + sin(a) * 0.2, -0.05), Vector3(cos(a + 0.35) * 0.32, 2.0 + sin(a + 0.35) * 0.32, -0.12), Vector3(cos(a + 0.5) * 0.42, 2.0 + sin(a + 0.5) * 0.42, -0.05)], [0.02, 0.05, 0.015], trim, 4)
		1:      # a tree with its roots showing
			m.tube([Vector3(0.04, 0.5, -0.03), Vector3(-0.03, 1.1, -0.08), Vector3(0.02, 1.7, -0.07)], [0.13, 0.08, 0.06], trim, 6)
			for k in 7:
				var a := lerpf(0.25, PI - 0.25, k / 6.0)
				var tip := Vector3(cos(a) * 0.62, 1.65 + sin(a) * 0.82, -0.04)
				m.tube([Vector3(0, 1.35 + 0.04 * k, -0.07), Vector3(cos(a) * 0.3, 1.6 + sin(a) * 0.3, -0.1), tip], [0.045, 0.04, 0.02], trim, 4)
				m.blob(tip, Vector3(0.12, 0.13, 0.07), trim, 6, 4)
			for sx: float in [-1.0, 1.0]:
				m.tube([Vector3(sx * 0.05, 0.7, -0.05), Vector3(sx * 0.3, 0.58, -0.08), Vector3(sx * 0.6, 0.62, -0.03)], [0.06, 0.045, 0.012], trim, 4)
		2:      # an urn on the sill
			m.lathe(Vector3(0, 0.49, -0.12), [Vector2(0.14, 0), Vector2(0.16, 0.06), Vector2(0.09, 0.14), Vector2(0.24, 0.4), Vector2(0.27, 0.62), Vector2(0.15, 0.82), Vector2(0.13, 0.92), Vector2(0.2, 1.0), Vector2(0, 0.97)], 12, "ancient_statue")
	m.pop()


func _column(m: TownMesh, p: Vector3, r: float, h: float, snapped := false) -> void:
	if snapped:      # no capital: the shaft ends in a rough break
		m.lathe(p, [Vector2(r * 1.7, 0), Vector2(r * 1.7, r * 0.6), Vector2(r * 1.35, r * 0.9), Vector2(r * 1.4, r * 1.2), Vector2(r, r * 1.5), Vector2(r * 0.96, h - 0.1),
			Vector2(r * 0.8, h), Vector2(r * 0.42, h - 0.07), Vector2(0, h + 0.05)], 12, trim)
		return
	m.lathe(p, [Vector2(r * 1.7, 0), Vector2(r * 1.7, r * 0.6), Vector2(r * 1.35, r * 0.9), Vector2(r * 1.4, r * 1.2), Vector2(r, r * 1.5), Vector2(r * 0.88, h - r * 1.9),
		Vector2(r * 1.05, h - r * 1.7), Vector2(r * 0.95, h - r * 1.4), Vector2(r * 1.65, h - r * 0.4), Vector2(r * 1.65, h), Vector2(0, h)], 12, trim)


# --- The keep ----------------------------------------------------------------------

func _keep() -> void:
	var x0 := KEEP.position.x
	var x1 := KEEP.end.x
	var z0 := KEEP.position.y
	var z1 := KEEP.end.y
	var wall := 2.0
	var y0 := U - 0.5
	var top := U + ROOF
	var hy := top - y0
	var dw := 2.6       # half the door
	# walls round the hall, then the solid floor of the roof terrace
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * (x1 - wall * 0.5), y0 + hy * 0.5, (z0 + z1) * 0.5), Vector3(wall, hy, z1 - z0), stone)
		tm.box(Vector3(sx * (dw + (x1 - dw) * 0.5), y0 + hy * 0.5, z0 + wall * 0.5), Vector3(x1 - dw, hy, wall), stone)
	tm.box(Vector3(0, y0 + hy * 0.5, z1 - wall * 0.5), Vector3(x1 - x0, hy, wall), stone)
	tm.box(Vector3(0, U + (HALL_H + ROOF) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0 - 0.1, ROOF - HALL_H, z1 - z0 - 0.1), stone, Vector3.ZERO, true, 8)
	tm.box(Vector3(0, top + 0.02, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.06, z1 - z0), "inlay_" + theme, Vector3.ZERO, false)
	# the west front
	_push(Vector3(0, U, z0))
	_arch_wall(tm, dw, 3.6, 3.2, ROOF, 0.0, wall, stone, trim, 6)
	_solid(Vector3(0, (6.2 + ROOF) * 0.5, wall * 0.5), Vector3(dw * 2.0, ROOF - 6.2, wall))
	_arch_trim(tm, dw, 3.6, 3.2, 0.0, 0.45, 0.0, 0.3, trim, 6)
	_arch_trim(tm, dw + 0.45, 3.6, 3.77, 0.0, 0.7, 0.0, 0.65, "frieze_" + theme, 6)
	_arch_trim(tm, dw + 1.15, 3.6, 4.65, 0.0, 0.35, 0.0, 1.0, trim, 6)
	_rose(Vector3(0, 10.1, 0), 1.75)
	for sx: float in [-1.0, 1.0]:
		_lancet(Vector3(sx * 7.0, 2.6, 0), 1.7, 7.0, true)
		_lancet(Vector3(sx * 11.6, 2.6, 0), 1.7, 7.0, true)
		_banner(Vector3(sx * 4.7, 10.6, -0.35), 1.5, 6.0)
		for x: float in [4.7, 9.3, 14.0]:
			tm.box(Vector3(sx * x, 5.4, -0.35), Vector3(0.9, 11.4, 0.9), trim, Vector3.ZERO, false)
			_pinnacle(Vector3(sx * x, 11.0, -0.45), 0.85, 6.0)
		tm.push_at(Vector3(sx * dw, 0, wall + 0.1), sx * -100.0)
		tm.box(Vector3(-sx * 1.25, 2.5, 0), Vector3(2.5, 5.0, 0.2), "wood_dark", Vector3.ZERO, false)
		tm.pop()
	_parapet(-20.0, 20.0, ROOF, 0.0)
	_pop()
	# the long sides: tall windows between buttresses that carry the flyers
	for sx: float in [-1.0, 1.0]:
		_push(Vector3(sx * x1, U, (z0 + z1) * 0.5), _facing(Vector2(sx, 0)))
		for k in 4:
			var x := -9.6 + k * 6.4
			_lancet(Vector3(x, 3.0, 0), 1.8, 6.6, true)
		for k in 3:
			tm.box(Vector3(-6.4 + k * 6.4, 5.0, -0.5), Vector3(1.2, 12.0, 1.2), stone, Vector3.ZERO, false)
			if sx < 0.0:
				_pinnacle(Vector3(-6.4 + k * 6.4, 11.0, -0.6), 1.0, 7.0)
		if sx > 0.0:
			# open where the roof stair comes in (z 34.5 to 38.5; local x is z here)
			_parapet(-15.0, 5.4, ROOF, 0.0)
			_parapet(9.6, 15.0, ROOF, 0.0)
		else:
			_parapet(-15.0, 15.0, ROOF, 0.0)
		_pop()
		await Pace.rest("castle: keep sides")
	_push(Vector3(0, U, z1), 180.0)
	_parapet(-20.0, 20.0, ROOF, 0.0)
	for k in 5:
		_lancet(Vector3(-12.0 + k * 6.0, 3.0, 0), 1.6, 6.6)
	_pop()
	for c in 4:
		_tower(Vector3(x1 if c % 2 == 0 else x0, U, z0 if c < 2 else z1), 3.6 * lerpf(1.0, th.r, 0.4), (ROOF + 6.5 + (3.0 if c >= 2 else 0.0)) * lerpf(1.0, th.h, 0.5), {"foot": 1.0, "batter": 0.3, "windows": 5.0})
		await Pace.rest("castle: keep towers")


## The storey on the roof terrace, the flyers that hold it, and the great spire.
func _keep_top() -> void:
	var y := U + ROOF
	var hx := 12.0
	var zc := 31.0
	var hz := 10.5
	var h := 13.0
	tm.box(Vector3(0, y + h * 0.5, zc), Vector3(hx * 2.0, h, hz * 2.0), stone)
	await Pace.rest("castle: keep top")
	for s in 4:
		var half := hx if s % 2 == 0 else hz
		var out := hz if s % 2 == 0 else hx
		var d := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][s] as Vector2
		_push(Vector3(d.x * out, y, zc + d.y * out), _facing(d))
		tm.box(Vector3(0, 0.6, -0.2), Vector3(half * 2.0 + 0.8, 1.2, 0.6), dark, Vector3.ZERO, false)
		_band(tm, -half, half, h - 3.4, 1.8, -0.06, "friezebig_" + theme)
		_parapet(-half, half, h, 0.0)
		var n := 4 if s % 2 == 0 else 3
		_lit = 1.0 if s == 0 else 0.25      # one hall high in the keep is never dark
		for k in n:
			_lancet(Vector3((k - (n - 1) * 0.5) * half * 2.0 / n, 2.0, 0), 1.7, 6.8, true)
		_pop()
		_lit = 0.34
		await Pace.rest("castle: upper keep")
	await Pace.rest("castle: keep top")
	for c in 4:
		_pinnacle(Vector3((-1 if c % 2 == 0 else 1) * hx, y + h, zc + (-1 if c < 2 else 1) * hz), 1.5, 9.0)
	await Pace.rest("castle: keep top")
	# flying buttresses from the outer wall to the upper storey
	await Pace.rest("castle: keep top")
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			var z: float = 29.0 + (k - 1) * 6.4
			if sx > 0.0 and k == 2:
				continue     # the roof stair lands here
			_flyer(Vector3(sx * 19.4, y, z), Vector3(sx * hx, y + h * 0.72, z))
	await Pace.rest("castle: keep top")
	# a steep skirt of tiles from the storey up to the spire
	var r := 6.4 * lerpf(1.0, th.r, 0.35)
	var ty := y + h
	var spire_h := float(th.spire)
	await Pace.rest("castle: keep top")
	for s in 4:
		var c0: Vector2 = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)][s]
		var c1: Vector2 = [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)][s]
		var a := Vector3(c0.x * (hx - 1.2), ty + 0.1, zc + c0.y * (hz - 1.2))
		var b := Vector3(c1.x * (hx - 1.2), ty + 0.1, zc + c1.y * (hz - 1.2))
		var a2 := Vector3(c0.x * r * 0.72, ty + 6.5, zc + c0.y * r * 0.72)
		var b2 := Vector3(c1.x * r * 0.72, ty + 6.5, zc + c1.y * r * 0.72)
		var nn: Vector3 = (b - a).cross(a2 - a).normalized()
		if nn.y < 0.0:
			nn = -nn
		var w := a.distance_to(b)
		tm.quad(a, b, b2, a2, "roofs_" + theme, [Vector2(0, 0), Vector2(w, 0), Vector2(w * 0.7, 8.0), Vector2(w * 0.3, 8.0)], [nn, nn, nn, nn])
	await _great_tower(r, ty, zc, spire_h)


## The tower over everything, from the top of the keep (ty) up.
func _great_tower(r: float, ty: float, zc: float, spire_h: float) -> void:
	_tower(Vector3(0, ty, zc), r, spire_h, {"foot": 1.0, "batter": 0.3, "windows": 8.5, "drum": 7.0})
	await Pace.rest("castle: keep top")
	# turrets that cling to the spire
	await Pace.rest("castle: keep top")
	for k in 4:
		var a := TAU * (k + 0.5) / 4
		var p := Vector3(cos(a) * (r + 0.7), ty + spire_h * (0.42 + 0.10 * (k % 2)), zc + sin(a) * (r + 0.7))
		tm.lathe(p, [Vector2(0, -3.6), Vector2(0.5, -2.8), Vector2(1.35, -0.9), Vector2(1.55, -0.6), Vector2(1.35, -0.3), Vector2(1.35, 4.2), Vector2(1.7, 4.5), Vector2(1.7, 4.8), Vector2(0, 4.8)], 12, trim)
		_on_round(p, 1.34, a)
		_lancet(Vector3(0, 0.9, 0), 0.55, 2.2)
		_pop()
		_roof(p + Vector3(0, 4.8, 0), 1.45, String(th.roof))


## A flying buttress: half an arch from the foot `a` up to the wall at `b`.
func _flyer(a: Vector3, b: Vector3) -> void:
	tm.box(a + Vector3(0, 3.0, 0), Vector3(1.5, 6.0, 1.3), stone)
	_pinnacle(a + Vector3(0, 6.0, 0), 1.2, 6.0)
	var pts := []
	for k in 8:
		var t := k / 7.0
		pts.append(Vector3(lerpf(a.x, b.x, t), lerpf(a.y + 4.8, b.y, 1.0 - pow(1.0 - t, 1.8)), a.z))
	for k in 7:
		var p: Vector3 = pts[k]
		var q: Vector3 = pts[k + 1]
		var m := (p + q) * 0.5
		var len := p.distance_to(q)
		var ang := rad_to_deg(atan2(q.y - p.y, q.x - p.x))
		tm.box(m, Vector3(len + 0.15, 0.7, 0.75), trim, Vector3(0, 0, ang), false)


# --- Inside the keep ------------------------------------------------------------------

func _great_hall() -> void:
	var y := U
	var hx := KEEP.end.x - 2.0
	var z0 := KEEP.position.y + 2.0
	var z1 := KEEP.end.y - 2.0
	var h := HALL_H
	var zc := (z0 + z1) * 0.5
	ins.box(Vector3(0, y + 0.04, zc), Vector3(hx * 2.0, 0.08, z1 - z0), "inlay_" + theme, Vector3.ZERO, false)
	_solid(Vector3(0, y - 0.2, zc), Vector3(hx * 2.0, 0.5, z1 - z0))
	# glass and carving on the inner faces
	for sx: float in [-1.0, 1.0]:
		_push(Vector3(sx * hx, y, zc), _facing(Vector2(-sx, 0)))
		for k in 4:
			_inner_window(Vector3(-9.6 + k * 6.4, 3.0, 0), 1.8, 6.6)
		_band(ins, -13.0, 13.0, 1.6, 0.9, -0.05, "frieze_" + theme)
		_band(ins, -13.0, 13.0, 10.0, 0.9, -0.05, "frieze_" + theme)
		for k in 3:
			var x := -6.4 + k * 6.4
			ins.box(Vector3(x, h * 0.5, -0.25), Vector3(0.9, h, 0.5), trim, Vector3.ZERO, false)
			_guardian(Vector3(x, 0.0, -1.3), 0.0, 4.0, "ancient_statue", ins)
			_solid(Vector3(x, 2.0, -1.3), Vector3(1.6, 4.0, 1.6))
		_pop()
		await Pace.rest("castle: great hall")
	await Pace.rest("castle: great hall")
	_push(Vector3(0, y, z1), _facing(Vector2(0, -1)))
	for k in 5:
		_inner_window(Vector3(-12.0 + k * 6.0, 3.0, 0), 1.6, 6.6)
	_pop()
	await Pace.rest("castle: great hall")
	# two rows of columns carrying ribbed arches
	for sx: float in [-1.0, 1.0]:
		var x := sx * 9.0
		for k in 4:
			var z := z0 + 3.2 + k * 6.4
			_column(ins, Vector3(x, y, z), 0.72, 6.6)
			_solid_round(Vector3(x, y, z), 0.85, 0.0, 6.6)
			if k < 3:
				_push(Vector3(x, y, z + 3.2), 90.0)
				_arch_wall(ins, 2.6, 6.6, 3.6, h, -0.45, 0.45, stone, trim, 5)
				_pop()
			ins.box(Vector3(x, y + (6.6 + h) * 0.5, z), Vector3(0.9, h - 6.6, 1.2), stone, Vector3.ZERO, false)
			await Pace.rest("castle: great hall")
	await Pace.rest("castle: great hall")
	for k in 4:
		var z := z0 + 3.2 + k * 6.4
		_hall_arches(Vector3(0, y, z), h)
		if k < 3:
			_chandelier(Vector3(0, y + 7.0, z + 3.2), h - 7.0)
	await Pace.rest("castle: great hall")
	# carpet, dais, throne
	TownFurniture.rug(ins, Vector3(0, y + 0.09, zc - 3.6), Vector2(3.4, 17.5), String(th.rug))
	for k in 3:
		tm.box(Vector3(0, y + 0.15 + k * 0.3, z1 - 3.4 + k * 0.45), Vector3(13.0 - k * 1.8, 0.3, 6.8 - k * 0.9), trim)
	var ty := y + 0.9
	var tz := z1 - 1.9
	_throne(Vector3(0, ty, tz))
	await Pace.rest("castle: great hall")
	for sx: float in [-1.0, 1.0]:
		_brazier(Vector3(sx * 4.6, ty - 0.3, z1 - 4.6), ins)
		_banner_in(Vector3(sx * 3.6, y + 10.4, z1 - 0.12), 1.9, 6.4)
		_tables(sx, y, z0)
		TownFurniture.shelf(ins, Vector3(sx * 14.5, y + 0.05, z1 - 0.45), 0.0, 3.2, "books", rng)
		TownFurniture.weapon_rack(ins, Vector3(sx * 13.0, y + 0.05, z0 + 0.6), 180.0, rng)
		_garrison.append([Vector3(sx * 3.4, y + 0.3, zc - 1.0), false])
	_chest_spot = Vector3(0, ty, z1 - 4.7)
	_lights.append([_chest_spot + Vector3(0, 1.6, -0.8), Color(0.75, 0.5, 1.0), 7.0])
	_lights.append([Vector3(0, y + 6.0, z0 + 6.4), Color(1.0, 0.72, 0.42), 17.0])
	_lights.append([Vector3(0, y + 6.0, z0 + 19.0), Color(1.0, 0.72, 0.42), 17.0])


## The ribs across the hall at one pair of columns; p is the floor between them.
func _hall_arches(p: Vector3, h: float) -> void:
	for part: Array in [[0.0, 8.3], [-13.5, 3.9], [13.5, 3.9]]:
		_push(p + Vector3(part[0], 0, 0))
		_arch_wall(ins, part[1], 6.6, 4.5, h, -0.35, 0.35, trim, "", 6)
		_pop()


## The high seat; at is its foot on the dais, the wall 1.9 m behind.
func _throne(at: Vector3) -> void:
	ins.box(at + Vector3(0, 0.6, 0), Vector3(2.0, 1.2, 1.4), dark)
	ins.box(at + Vector3(0, 1.25, -0.05), Vector3(1.6, 0.16, 1.2), String(th.banner), Vector3.ZERO, false)
	_push(at + Vector3(0, 0, 0.6))
	_arch_wall(ins, 0.01, 2.6, 3.0, 2.62, -0.1, 0.1, trim, "", 2)
	ins.box(Vector3(0, 2.4, 0.1), Vector3(2.3, 4.8, 0.4), trim)
	_arch_trim(ins, 0.95, 3.4, 1.7, 0.0, 0.35, -0.1, 0.12, "metal_" + theme, 5)
	for sx: float in [-1.0, 1.0]:
		_pinnacle_in(Vector3(sx * 1.25, 0.0, 0.0), 0.36, 6.0)
		ins.box(Vector3(sx * 0.95, 1.7, -0.7), Vector3(0.3, 0.3, 1.5), trim, Vector3.ZERO, false)
		ins.blob(Vector3(sx * 0.95, 1.8, -1.45), Vector3.ONE * 0.24, "metal_" + theme, 8, 5)
	ins.lathe(Vector3(0, 4.8, 0.1), [Vector2(0, 0), Vector2(1.3, 0), Vector2(0, 2.0)], 4, "metal_" + theme, Vector3.ZERO, false, 1.0, PI * 0.25)
	_pop()


## What stands on one side of the hall's floor.
func _tables(sx: float, y: float, z0: float) -> void:
	# long tables, set for a feast nobody came to
	for k in 2:
		var z := z0 + 5.6 + k * 7.0
		TownFurniture.table(ins, Vector3(sx * 5.4, y + 0.08, z), 90.0, Vector2(4.6, 1.3))
		for s2: float in [-1.0, 1.0]:
			TownFurniture.bench(ins, Vector3(sx * 5.4 + s2 * 1.15, y + 0.08, z), 90.0, 4.0)
		TownFurniture.candle_ring(ins, Vector3(sx * 5.4, y + 0.95, z), 0.3)


## A window seen from the room: glass and a simple frame, no sill outside.
func _inner_window(c: Vector3, w: float, h: float) -> void:
	var hw := w * 0.5
	var rise := minf(hw * 1.7, h * 0.45)
	var l := _arch_line(hw, c.y + h - rise, rise, 4)
	l.push_front(Vector2(-hw, c.y))
	l.append(Vector2(hw, c.y))
	_pane(ins, l, c, w, h, "glass_" + theme)
	ins.push_at(Vector3(c.x, 0, 0))
	_arch_trim(ins, hw, c.y + h - rise, rise, c.y, 0.28, c.z, 0.2, trim, 4)
	ins.box(Vector3(0, c.y + (h - rise) * 0.5, c.z - 0.1), Vector3(0.1, h - rise, 0.12), trim, Vector3.ZERO, false)
	ins.pop()


func _pinnacle_in(p: Vector3, w: float, h: float) -> void:
	ins.box(p + Vector3(0, h * 0.35, 0), Vector3(w, h * 0.7, w), trim, Vector3.ZERO, false)
	ins.lathe(p + Vector3(0, h * 0.7, 0), [Vector2(0, 0), Vector2(w, 0), Vector2(w * 0.6, w * 0.4), Vector2(0, h * 0.3)], 4, "metal_" + theme, Vector3.ZERO, false, 1.0, PI * 0.25)


func _chandelier(p: Vector3, chain: float) -> void:
	ins.box(p + Vector3(0, chain * 0.5, 0), Vector3(0.06, chain, 0.06), "iron", Vector3.ZERO, false)
	ins.lathe(p, [Vector2(1.45, 0), Vector2(1.6, 0.06), Vector2(1.6, 0.2), Vector2(1.45, 0.26), Vector2(1.38, 0.13), Vector2(1.45, 0)], 20, "metal_" + theme)
	for k in 8:
		var a := TAU * k / 8
		var q := p + Vector3(cos(a), 0, sin(a)) * 1.52
		if k % 2 == 0:
			ins.tube([p + Vector3(0, 1.6, 0), q + Vector3(0, 0.2, 0)], [0.025, 0.025], "iron", 4)
		ins.cyl(q + Vector3(0, 0.22, 0), 0.06, 0.3, "wax", 6)
		ins.flame(q + Vector3(0, 0.5, 0), 0.18, 0.32)


# --- Roof stair, bridge and belvedere ---------------------------------------------------

func _roof_stair() -> void:
	var x0 := 24.2
	var x1 := 27.6
	# climbs from the front of the keep to its back right corner
	_push(Vector3.ZERO, -90.0)      # local +x is +z, local +z is -x
	_flight(12.0, U, 34.5, U + ROOF, -x1, -x0, U - 0.5, stone)
	_pop()
	# The landing's block has a way through it. Who steps off the stair on the keep's side drops into the gap
	# between the two, shut by the keep's tower in front and, without this, by the block behind.
	var way := 22.5
	var half := 1.2
	tm.box(Vector3((20.0 + way - half) * 0.5, U + ROOF * 0.5, 36.5), Vector3(way - half - 20.0, ROOF, 4.0), stone)
	tm.box(Vector3((way + half + x1) * 0.5, U + ROOF * 0.5, 36.5), Vector3(x1 - way - half, ROOF, 4.0), stone)
	_push(Vector3(way, U, 34.5))
	_arch_wall(tm, half, 2.4, 1.3, ROOF, 0.0, 4.0, stone, trim)
	_solid(Vector3(0, (3.3 + ROOF) * 0.5, 2.0), Vector3(half * 2.0, ROOF - 3.3, 4.0))
	_arch_trim(tm, half, 2.4, 1.3, 0.0, 0.32, 0.0, 0.16, trim)
	_pop()
	_push(Vector3(way, U, 38.5), 180.0)
	_arch_trim(tm, half, 2.4, 1.3, 0.0, 0.32, 0.0, 0.16, trim)
	_pop()
	tm.box(Vector3((20.0 + x1) * 0.5, U + ROOF + 0.02, 36.5), Vector3(x1 - 20.0, 0.06, 4.0), "inlay_" + theme, Vector3.ZERO, false)
	# solid stone between the stair and the keep, with arches drawn on it
	_push(Vector3(x1, 0, 23.0), _facing(Vector2(1, 0)))
	for k in 3:
		fd.push_at(Vector3(-2.0 + k * 5.6, 0, 0))
		_arch_trim(fd, 1.5, U + 1.2 + k * 3.0, 2.2, U, 0.35, 0.0, 0.16, trim, 5, false, 0.3)
		fd.pop()
	_pop()
	# back rail of the landing
	tm.box(Vector3((22.0 + x1) * 0.5, U + ROOF + 0.55, 38.3), Vector3(x1 - 22.0, 1.1, 0.4), trim)


func _belvedere() -> void:
	var p := BELVEDERE
	var r := 5.6
	var y := U + ROOF
	var sides := 16
	# the shaft
	tm.lathe(p, [Vector2(r + 1.2, U - 1.0), Vector2(r + 1.0, U), Vector2(r + 0.2, U + 4.0), Vector2(r + 0.35, U + 4.3), Vector2(r + 0.35, U + 4.7), Vector2(r, U + 5.0), Vector2(r, y - 2.6)], sides, stone)
	tm.lathe(p, [Vector2(r + 0.06, y - 4.0), Vector2(r + 0.06, y - 2.2)], sides, "friezebig_" + theme)
	for lip: Array in [[r - 0.2, r + 0.06, y - 4.0], [r + 0.06, r - 0.2, y - 2.2]]:
		tm.lathe(p, [Vector2(lip[0], lip[2]), Vector2(lip[1], lip[2])], sides, stone)
	tm.lathe(p, [Vector2(r, y - 2.3), Vector2(r + 1.1, y - 0.9), Vector2(r + 1.1, y - 0.3), Vector2(r + 1.25, y - 0.2), Vector2(r + 1.25, y), Vector2(r + 1.1, y + 0.0)], sides, trim)
	_solid_round(p, r + 1.1, U - 1.0, y)
	_disc(tm, p + Vector3(0, y + 0.02, 0), r + 1.1, "inlay_" + theme, 24)
	for k in 6:
		_on_round(p, r, TAU * k / 6)
		_lancet(Vector3(0, U + 5.8, 0), 0.9, 2.6)
		_pop()
	# a ring of columns, open on every side, with a rail between
	var ruined: bool = theme == "vale"
	var way_in := atan2(36.5 - p.z, 27.6 - p.x)     # where the bridge comes in: between two columns, no rail
	for k in 10:
		var a := way_in + TAU * (k + 0.5) / 10
		var q := p + Vector3(cos(a), 0, sin(a)) * (r + 0.4) + Vector3(0, y, 0)
		if ruined and k in [1, 2, 7]:
			_column(tm, q, 0.36, rng.randf_range(1.6, 3.0), true)
		else:
			_column(tm, q, 0.36, 5.2)
		_solid_round(q, 0.42, 0.0, 5.2)
		var a2 := way_in + TAU * (k + 1.0) / 10
		if absf(angle_difference(a2, way_in)) > 0.3:
			var m := p + Vector3(cos(a2), 0, sin(a2)) * (r + 0.32) + Vector3(0, y + 0.55, 0)
			tm.box(m, Vector3(0.35, 1.1, 3.1), trim, Vector3(0, -rad_to_deg(a2), 0))
	if not ruined:
		tm.lathe(p, [Vector2(r - 0.1, y + 5.2), Vector2(r + 0.9, y + 5.2), Vector2(r + 0.9, y + 6.0), Vector2(r + 1.2, y + 6.2), Vector2(r + 1.2, y + 6.5), Vector2(0, y + 6.5)], 20, trim)
		tm.lathe(p, [Vector2(0, y + 6.1), Vector2(r - 0.1, y + 5.2)], 20, "tiles_" + theme)   # its painted ceiling
		_roof(p + Vector3(0, y + 6.5, 0), r + 0.5, "spire" if th.roof in ["needle", "cap"] else String(th.roof))
	# the bridge from the roof stair's landing
	var bx := 27.6
	var ex := p.x - r - 0.4
	var bz := 36.5
	var dir := (Vector3(p.x, 0, p.z) - Vector3(bx, 0, bz))
	var from := Vector3(bx - 0.3, y, bz)
	var to := Vector3(p.x, y, p.z) - dir.normalized() * (r + 0.2)
	var len := from.distance_to(to)
	var yaw := rad_to_deg(atan2(-(to.z - from.z), to.x - from.x))
	_push((from + to) * 0.5, yaw)
	tm.box(Vector3(0, -0.35, 0), Vector3(len + 0.8, 0.7, 3.0), trim)
	_arch_wall(tm, len * 0.5, -5.0, 4.3, -0.6, -1.3, 1.3, stone, trim, 6)
	for sz: float in [-1.0, 1.0]:
		tm.box(Vector3(0, 0.5, sz * 1.35), Vector3(len, 1.0, 0.3), trim)
	_pop()
	_flames.append(Vector3(p.x + 2.4, y, p.z - 2.4))
	_garrison.append([Vector3(p.x + 1.0, y + 0.2, p.z + 2.0), true])
	# a chest for whoever climbs this far
	var spot := Marker3D.new()
	spot.position = Vector3(p.x + 3.6, y + 0.1, p.z + 1.2)
	spot.rotation.y = deg_to_rad(-90.0)
	spot.set_meta("loot_tier", 4)
	spot.add_to_group("loot_spots")
	_later.append(func() -> void:   # (drawn ahead, the castle has no node or turn yet)
		spot.set_meta("loot_yaw", _yaw - PI * 0.5)
		root.add_child(spot))


# --- The chapel ----------------------------------------------------------------------------

func _chapel() -> void:
	var x := -33.5
	var hw := 5.6
	var z0 := 17.0
	var z1 := 40.0
	var y := U
	var h := 9.0
	var zc := (z0 + z1) * 0.5
	var open := theme in ["vale", "mire"]      # the roof fell long ago
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(x + sx * (hw - 0.5), y + h * 0.5 - 0.3, zc), Vector3(1.0, h + 0.6, z1 - z0), stone)
		_push(Vector3(x + sx * hw, y, zc), _facing(Vector2(sx, 0)))
		for k in 4:
			_lancet(Vector3(-8.1 + k * 5.4, 2.4, 0), 1.4, 5.0, true)
		for k in 5:
			tm.box(Vector3(-10.8 + k * 5.4, 3.6, -0.45), Vector3(0.9, 8.0, 1.0), trim, Vector3.ZERO, false)
			_pinnacle(Vector3(-10.8 + k * 5.4, 7.4, -0.5), 0.75, 4.6)
		_band(tm, -11.5, 11.5, h - 1.0, 0.9, -0.06, "frieze_" + theme)
		_pop()
		_push(Vector3(x + sx * (hw - 1.0), y, zc), _facing(Vector2(-sx, 0)))
		for k in 4:
			_inner_window(Vector3(-8.1 + k * 5.4, 2.4, 0), 1.4, 5.0)
		_pop()
	tm.box(Vector3(x, y + h * 0.5 - 0.3, z1 - 0.5), Vector3(hw * 2.0, h + 0.6, 1.0), stone)
	# front
	_push(Vector3(x, y, z0))
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * (1.5 + (hw - 1.5) * 0.5), h * 0.5 - 0.3, 0.5), Vector3(hw - 1.5, h + 0.6, 1.0), stone)
		_pinnacle(Vector3(sx * hw, h - 1.0, 0.2), 1.3, 7.0)
	_arch_wall(tm, 1.5, 2.8, 2.0, h, 0.0, 1.0, stone, trim, 5)
	_solid(Vector3(0, (4.4 + h) * 0.5, 0.5), Vector3(3.0, h - 4.4, 1.0))
	_arch_trim(tm, 1.5, 2.8, 2.0, 0.0, 0.5, 0.0, 0.3, "frieze_" + theme, 5)
	_rose(Vector3(0, 7.0, 0), 1.35)
	_pop()
	# the steep roof, ridge along z
	var peak := h + 8.5
	for face: Array in [[z0, 0.0], [z1, 180.0]]:
		_push(Vector3(x, y, face[0]), face[1])
		if not open or face[1] == 0.0:
			var f := Vector3.FORWARD
			for back: float in [0.0, 1.0]:
				var nn: Vector3 = f if back == 0.0 else -f
				tm.tri(Vector3(-hw, h, back), Vector3(hw, h, back), Vector3(0, peak - 0.2, back), stone, [], [nn, nn, nn])
			_lancet(Vector3(0, h + 1.4, 0), 1.0, 3.4)
			for sx: float in [-1.0, 1.0]:
				var ang := rad_to_deg(atan2(peak - h, hw))
				tm.box(Vector3(sx * hw * 0.5, (h + peak) * 0.5, 0.3), Vector3(Vector2(hw, peak - h).length() + 0.3, 0.45, 1.5), trim, Vector3(0, 0, -sx * ang), false)
			_pinnacle(Vector3(0, peak - 0.4, 0.3), 0.7, 3.4)
		_pop()
	if not open:
		for sx: float in [-1.0, 1.0]:
			var nn: Vector3 = Vector3(sx * (peak - h), hw, 0).normalized()
			var len := Vector2(hw + 0.5, peak - h).length()
			var a := Vector3(x + sx * (hw + 0.6), y + h - 0.7, z0 + 0.4)
			var b := Vector3(x + sx * (hw + 0.6), y + h - 0.7, z1 - 0.4)
			var c := Vector3(x, y + peak, z1 - 0.4)
			var d := Vector3(x, y + peak, z0 + 0.4)
			tm.quad(a, b, c, d, "roofs_" + theme, [Vector2(0, 0), Vector2(z1 - z0, 0), Vector2(z1 - z0, len), Vector2(0, len)], [nn, nn, nn, nn])
			var dn := Vector3(0, -0.3, 0)
			ins.quad(a + dn, b + dn, c + dn, d + dn, "wood_dark", [], [-nn, -nn, -nn, -nn])
			var eave := Vector3(sx, 0, 0)
			tm.quad(a, b, b + dn, a + dn, trim, [], [eave, eave, eave, eave])
		for k in 6:
			var z := z0 + 2.0 + k * 3.8
			ins.box(Vector3(x, y + h + 0.1, z), Vector3(hw * 2.0 - 1.4, 0.35, 0.35), "timber", Vector3.ZERO, false)
	else:
		# bare ribs against the sky
		for k in 5:
			_push(Vector3(x, y, z0 + 2.4 + k * 4.6))
			if k != 2:
				_arch_trim(tm, hw - 0.9, h - 0.2, 7.4, h - 1.0, 0.5, 0.0, 0.5, trim, 6, true)
			_pop()
		_rubble(Vector3(x + 1.6, y, zc + 2.0), 4.0)
	# inside
	ins.box(Vector3(x, y + 0.04, zc), Vector3(hw * 2.0 - 2.0, 0.08, z1 - z0 - 1.0), "inlay_" + theme, Vector3.ZERO, false)
	TownFurniture.rug(ins, Vector3(x, y + 0.09, zc - 1.5), Vector2(1.8, 14.0), String(th.rug))
	for k in 4:
		for sx: float in [-1.0, 1.0]:
			TownFurniture.pew(ins, Vector3(x + sx * 2.7, y + 0.08, z0 + 5.0 + k * 2.6), 0.0, 2.6)      # toward the altar (+Z)
	tm.box(Vector3(x, y + 0.2, z1 - 3.2), Vector3(hw * 2.0 - 2.2, 0.4, 4.2), trim)
	ins.box(Vector3(x, y + 0.95, z1 - 2.4), Vector3(3.2, 1.1, 1.2), trim)
	_band(ins, x - 1.55, x + 1.55, y + 0.5, 0.9, z1 - 3.06, "frieze_" + theme)
	ins.box(Vector3(x, y + 1.56, z1 - 2.4), Vector3(3.5, 0.14, 1.4), dark, Vector3.ZERO, false)
	_guardian(Vector3(x, y + 0.4, z1 - 1.35), 0.0, 4.6, "ancient_statue", ins)
	for sx: float in [-1.0, 1.0]:
		TownFurniture.candle_ring(ins, Vector3(x + sx * 1.1, y + 1.65, z1 - 2.4), 0.25)
	_flames.append(Vector3(x + 3.2, y + 0.4, z1 - 3.0))
	_lights.append([Vector3(x, y + 4.0, z1 - 5.0), Color(1.0, 0.75, 0.5), 12.0])
	_garrison.append([Vector3(x, y + 0.3, z0 - 4.0), false])


# --- The crypt -------------------------------------------------------------------------------

func _crypt() -> void:
	var r := CRYPT
	var c := r.get_center()
	var h := U - 1.1
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	for w: Array in [[Vector3(x0 - 0.5, h * 0.5, c.y), Vector3(1.0, h, r.size.y)], [Vector3(x1 + 0.5, h * 0.5, c.y), Vector3(1.0, h, r.size.y)], [Vector3(c.x, h * 0.5, z1 + 0.5), Vector3(r.size.x, h, 1.0)]]:
		ins.box(w[0], w[1], dark)
	for sx: Array in [[x0, CRYPT_DOOR.x - 1.5], [CRYPT_DOOR.x + 1.5, x1]]:
		ins.box(Vector3((sx[0] + sx[1]) * 0.5, h * 0.5, z0 + 0.05), Vector3(sx[1] - sx[0], h, 0.1), stone, Vector3.ZERO, false)
	ins.box(Vector3(CRYPT_DOOR.x, 4.2, z0 + 0.05), Vector3(3.0, 1.4, 0.1), stone, Vector3.ZERO, false)
	ins.box(Vector3(c.x, 0.03, c.y), Vector3(r.size.x, 0.06, r.size.y), "inlay_" + theme, Vector3.ZERO, false)
	ins.box(Vector3(c.x, h - 0.05, c.y), Vector3(r.size.x, 0.1, r.size.y), stone, Vector3.ZERO, false)
	# low vaulting on squat columns, and the old lords along the walls
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			var p := Vector3(c.x + sx * 3.0, 0, z0 + 2.4 + k * 3.8)
			_column(ins, p, 0.42, 2.7)
			_solid_round(p, 0.5, 0.0, 2.8)
			_push(Vector3(c.x + sx * 5.0, 0, p.z))
			_arch_wall(ins, 1.7, 2.7, 1.75, h, -0.25, 0.25, trim, "", 4)
			_pop()
		for k in 2:
			var q := Vector3(c.x + sx * 5.4, 0, z0 + 4.2 + k * 4.0)
			_tomb(q)
	for k in 3:
		_push(Vector3(c.x, 0, z0 + 2.4 + k * 3.8))
		_arch_wall(ins, 2.7, 2.7, 2.1, h, -0.25, 0.25, trim, "", 5)
		_pop()
	_push(Vector3(c.x, 0, z1 - 0.02))
	_band(ins, -6.8, 6.8, 2.6, 0.9, 0.0, "frieze_" + theme)
	_pop()
	_weapon_rest(Vector3(c.x, 0, z1 - 2.6))


## What the hidden weapon stands on (castle_secret.gd lays it at PLINTH_TOP over this): three steps.
func _weapon_rest(at: Vector3) -> void:
	for k in 3:
		ins.lathe(at, [Vector2(2.3 - k * 0.45, k * 0.2), Vector2(2.3 - k * 0.45, 0.2 + k * 0.2), Vector2(0, 0.2 + k * 0.2)], 24, trim)
	_solid_round(at, 1.4, 0.0, 0.6)
	_solid_round(at, 2.3, 0.0, 0.2)


# --- The lower ward ----------------------------------------------------------------------------

func _ward() -> void:
	var c := Vector3(0, 0.02, -27)
	_arena(c)
	for k in 4:
		await Pace.rest("castle: ward piece")
		var a := TAU * (k + 0.5) / 4
		_brazier(c + Vector3(cos(a), 0, sin(a)) * 14.6)
	await Pace.rest("castle: ward piece")
	# who holds it now: a camp by the left wall, a well and stores by the right
	# (which wall, how deep in and how many depends on the castle)
	var way := -1.0 if theme in ["highlands", "ashen", "badlands"] else 1.0
	var deep: float = {"vale": 0.0, "highlands": -9.0, "frost": 5.0, "ashen": -5.0, "shimmer": -12.0, "badlands": 6.0, "mire": -3.0, "gale": 2.0}[theme]
	await _camp(way, deep)
	TownProps.well(tm, Vector3(29 * way, 0, -20 - deep * 0.7), func(_x: float, _z: float) -> float: return 0.0)
	await Pace.rest("castle: ward piece")
	for k in 7:
		var p := Vector3(rng.randf_range(35, 42) * way, 0, rng.randf_range(-24, -10) - deep * 0.6)
		if k % 2 == 0:
			TownFurniture.crate(tm, p, rng.randf_range(0.8, 1.3), rng.randf() * 90.0)
		else:
			TownFurniture.barrel(tm, p)
	await Pace.rest("castle: ward piece")
	for k in 6:
		tm.pot(POTS[k % POTS.size()], Vector3(rng.randf_range(38, 45) * way, 0, rng.randf_range(-16, -4)), rng.randi() % 9999, rng.randf_range(1.0, 1.6))
	await Pace.rest("castle: ward piece")
	_garrison.append([Vector3(-26, 0.2, -19), false])
	_garrison.append([Vector3(24, 0.2, -14), false])


## The round the lord fights on.
func _arena(c: Vector3) -> void:
	# the arena: a great inlaid round
	_disc(tm, c, 13.0, trim, 40)
	var grown: bool = theme in ["vale", "highlands", "mire"]      # nobody has weeded it since
	_disc(tm, c + Vector3(0, 0.015, 0), 12.2, "sod" if grown else "inlay_" + theme, 40)
	if grown:
		_disc(tm, c + Vector3(0, 0.022, 0), 8.6, "inlay_" + theme, 40)
	tm.lathe(c + Vector3(0, 0.03, 0), [Vector2(11.6, 0), Vector2(10.7, 0.004)], 40, "frieze_" + theme)
	tm.lathe(c + Vector3(0, 0.035, 0), [Vector2(3.6, 0), Vector2(2.9, 0.004)], 32, "frieze_" + theme)
	tm.box(Vector3(0, 0.012, -43.0), Vector3(7.0, 0.03, 9.0), "inlay_" + theme, Vector3.ZERO, false)


## Fire and shelter of whoever holds the lower ward.
func _camp(way: float, deep: float) -> void:
	TownProps.campfire(tm, Vector3(-30 * way, 0, -22 + deep))
	_lights.append([Vector3(-30 * way, 1.6, -22 + deep), Color(1.0, 0.6, 0.3), 13.0])
	await Pace.rest("castle: ward piece")
	TownProps.tent(tm, Vector3(-37.0 * way, 0, -18 + deep), 100.0 * way, String(th.banner), rng)
	await Pace.rest("castle: ward piece")
	if theme not in ["shimmer", "mire"]:
		TownProps.tent(tm, Vector3(-34.0 * way, 0, -11.5 + deep), 40.0 * way, String(th.banner), rng)
	await Pace.rest("castle: ward piece")


## Each region's own dressing.
func _region() -> void:
	var beds := _beds
	var trees: Array = th.trees
	await Pace.rest("castle: region")
	for k in beds.size():
		if trees.is_empty():
			break
		var p: Vector3 = beds[k]
		tm.lathe(p, [Vector2(2.3, 0), Vector2(2.3, 0.55), Vector2(2.45, 0.6), Vector2(2.45, 0.75), Vector2(1.95, 0.75), Vector2(1.95, 0.5)], 16, trim)
		tm.lathe(p, [Vector2(1.96, 0.5), Vector2(0, 0.62)], 16, "sod")
		_solid_round(p, 2.4, 0.0, 0.75)
		TownProps.tree(tm, p + Vector3(0, 0.5, 0), rng, trees[k % trees.size()], rng.randf_range(0.8, 1.05))
		for q in 3:
			TownProps.bush(tm, p + Vector3(rng.randf_range(-1.3, 1.3), 0.5, rng.randf_range(-1.3, 1.3)), rng, 0.5, "flowers" if theme != "frost" else "")
	var ivy := float(th.ivy)
	if ivy > 0.0:
		_ivy(int(26 * ivy))
	await Pace.rest("castle: region")
	match theme:
		"frost":
			for k in 22:
				var p := Vector3(rng.randf_range(-44, 44), 0, rng.randf_range(-42, -14))
				if Vector2(p.x, p.z + 27).length() > 14.0 and absf(p.x) > 5.0:
					tm.blob(p, Vector3(rng.randf_range(1.5, 3.6), rng.randf_range(0.2, 0.5), rng.randf_range(1.5, 3.2)), "snow_cap", 14, 5)
			_crystals([Vector3(-16, 0, -10), Vector3(16, 0, -10), Vector3(-41, 0, -30), Vector3(41, 0, -32)], ["ice"], 4.6)
		"ashen":
			# fire runs in channels down both sides of the ward
			for sx: float in [-1.0, 1.0]:
				_fissure(sx, -28.0, 26.0)
				_lights.append([Vector3(sx * 19.0, 1.6, -20), Color(1.0, 0.4, 0.12), 14.0])
				_lights.append([Vector3(sx * 19.0, 1.6, -36), Color(1.0, 0.4, 0.12), 14.0])
				_crystals([Vector3(sx * 24.0, 0, -39), Vector3(sx * 25.5, 0, -28), Vector3(sx * 23.5, 0, -16)], ["obsidian"], 5.5)
			for i in RING.size():
				if i == 7:
					continue
				var a: Vector2 = RING[i]
				var b: Vector2 = RING[(i + 1) % 8]
				var out := (a + b).normalized()
				for k in 5:     # seams of heat in the outer wall
					var q := a.lerp(b, rng.randf_range(0.2, 0.8))
					_push(_at(q, 0.0), _facing(((b - a).orthogonal() * signf((b - a).orthogonal().dot(out))).normalized()))
					var y := rng.randf_range(4.5, 8.5)
					fd.tube([Vector3(0, y, -2.02), Vector3(rng.randf_range(-0.4, 0.4), y + 1.0, -2.02), Vector3(rng.randf_range(-0.7, 0.7), y + 2.4, -2.02)], [0.03, 0.07, 0.02], "ember_seam", 4)
					_pop()
		"shimmer":
			_crystals([Vector3(-17, 0, -11), Vector3(18, 0, -13), Vector3(-40, 0, -30), Vector3(40, 0, -34), Vector3(-26, U, 12), Vector3(34, U, 20), Vector3(-20, 0, -44)], ["violet", "teal"], 5.0)
			_lights.append([Vector3(-17, 3.0, -11), Color(0.86, 0.74, 0.88), 12.0])
			_lights.append([Vector3(18, 3.0, -13), Color(0.70, 0.86, 0.82), 12.0])
		"badlands":
			for sx: float in [-1.0, 1.0]:
				_pool(Vector3(sx * 20.0, 0, -28), 4.4, 22.0)
				for k in 3:     # awnings along the walls
					_awning(Vector3(sx * 40.5, 0, -30 + k * 6.0 + 4.0), sx)
		"highlands", "mire", "gale":
			_pool(Vector3(-20.0, 0, -28), 5.0, 18.0)
			_pool(Vector3(20.0, 0, -28), 5.0, 18.0)
			for k in 14:
				var p := Vector3((1 if k % 2 == 0 else -1) * rng.randf_range(23.5, 31), 0, rng.randf_range(-42, -14))
				TownProps.rock(fd, p, rng, rng.randf_range(0.5, 1.3))
		"vale":
			for k in 10:
				var p := Vector3((1 if k % 2 == 0 else -1) * rng.randf_range(17, 30), 0, rng.randf_range(-42, -14))
				TownProps.bush(tm, p, rng, rng.randf_range(0.7, 1.3), "flowers")
			for k in 4:      # fallen columns of an older hall
				var p := Vector3((1 if k % 2 == 0 else -1) * rng.randf_range(19, 26), 0.5, -38 + k * 7.0)
				tm.push_at(p, rng.randf() * 180.0, Vector3(0, 0, 88))
				tm.lathe(Vector3(0, -2.4, 0), [Vector2(0.75, 0), Vector2(0.75, 0.4), Vector2(0.52, 0.7), Vector2(0.48, 4.6), Vector2(0, 4.6)], 12, trim)
				tm.add_shape(_box_shape(Vector3(1.0, 4.8, 1.0)), Transform3D.IDENTITY)
				tm.pop()


## The paving has split and the mountain's fire shows in the gap: a crooked
## crack, wide here and pinched shut there, with the flags heaved up beside it.
func _fissure(sx: float, zc: float, long: float) -> void:
	var n := 26
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for k in n + 1:
		var t := float(k) / n
		var z := zc + (t - 0.5) * long
		var mid := sx * 19.0 + 1.1 * sin(t * 9.0 + sx) + 0.45 * sin(t * 23.0)
		var w := (0.12 + 0.62 * absf(sin(t * 7.3 + sx * 0.8))) * sin(PI * clampf(t, 0.02, 0.98)) + 0.03
		left.append(Vector3(mid - w - rng.randf() * 0.12, 0.05, z))
		right.append(Vector3(mid + w + rng.randf() * 0.12, 0.05, z))
	var up := [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
	for k in n:
		tm.quad(left[k], left[k + 1], right[k + 1], right[k], "lava", [], up)
		for s: float in [-1.0, 1.0]:
			var e: Vector3 = left[k] if s < 0.0 else right[k]
			var size := Vector3(rng.randf_range(0.5, 1.15), rng.randf_range(0.22, 0.5), rng.randf_range(0.8, 1.3))
			Stones.block(tm, e + Vector3(s * size.x * 0.42, 0.06, 0.45), size, "basalt", Vector3(rng.randf_range(-7, 7), rng.randf_range(-24, 24), s * rng.randf_range(4, 17)), 3, 0.12)
	for k in 9:     # crust riding on it
		var q: Vector3 = left[2 + k * 2].lerp(right[2 + k * 2], rng.randf_range(0.3, 0.7))
		tm.blob(q + Vector3(0, 0.03, 0), Vector3(rng.randf_range(0.15, 0.4), 0.07, rng.randf_range(0.25, 0.5)), "basalt", 7, 4)


## Real ivy (Herbs) up the curtain walls: thick at the foot, thinning as it climbs, by preference along a buttress.
## Behind the leaves lies a dark patch of its shape, which is what is left of it from further than leaves are drawn.
func _ivy(n: int) -> void:
	var gaps: Array = th.gaps
	for k in n:
		var i := k * 3 % RING.size()      # every wall its share
		var a: Vector2 = RING[i]
		var b: Vector2 = RING[(i + 1) % RING.size()]
		var out := (b - a).orthogonal().normalized()
		if out.dot((a + b) * 0.5) < 0.0:
			out = -out
		var inside := k >= RING.size() and rng.randf() < 0.5 and not i in [0, 6]      # (the stairs to the walk are there)
		var half := a.distance_to(b) * 0.5
		var bays := maxi(int(half * 2.0 / 7.5), 1)
		var post := 0.0      # the buttress it climbs beside
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		if bays > 1 and i != 7:
			post = -half + rng.randi_range(1, bays - 1) * half * 2.0 / bays
		else:
			post = rng.randf_range(0.55, 0.8) * half * side
			if absf(post) < 15.0 and i == 7:
				continue
		_push(_at((a + b) * 0.5, 0.0), _facing(-out if inside else out))
		var top := rng.randf_range(6.5, WH * 0.92) * (0.4 if i in gaps else 1.0)
		var size := rng.randf_range(1.35, 1.8)
		var from := 0.0 if inside else 0.75      # where the buttress ends
		var y := 0.1
		var sway := rng.randf() * TAU
		var corner := rng.randf_range(0.2, 0.7)
		while y < top:
			var t := y / top
			var w := lerpf(3.2, 0.5, pow(t, 0.6)) * rng.randf_range(0.7, 1.2) + 0.9 * sin(sway + y * 0.9) * (1.0 - t * 0.6)
			var x := 0.25 * size + maxf(0.0, 0.8 * sin(sway * 2.0 + y * 0.7)) * minf(t * 3.0, 1.0)      # not along a ruler
			while true:
				_ivy_patch(post + side * (from + x + rng.randf_range(-0.12, 0.12) * size), y + rng.randf_range(-0.2, 0.2) * size, size * rng.randf_range(0.85, 1.1), inside, 0.0)
				x += 0.74 * size
				if x > w:
					break
			# young shoots feeling their way out over bare stone
			if rng.randf() < 0.6:
				var reach := x - 0.2 * size
				for q in rng.randi_range(1, 2):
					var small := size * rng.randf_range(0.3, 0.5) * (1.0 - 0.15 * q)
					_ivy_patch(post + side * (from + reach + rng.randf_range(0.0, 0.1)), y + size * 0.25 + q * small * 0.5, small, inside, 0.0)
					reach += small * 0.55
			if not inside and i != 7 and t < corner:      # round the corner onto the buttress
				_ivy_patch(post + side * (0.2 + 0.35 * sin(sway + y)), y, size * rng.randf_range(0.6, 0.85), false, 1.2)
				tm.herb("ivy_wall", Vector3(post + side * 0.78, y + 0.3, -T * 0.5 - 0.7), size * 0.8, side * PI * 0.5)
			y += 0.64 * size
		for q in 3:      # and up
			var small := size * (0.55 - 0.12 * q)
			_ivy_patch(post + side * (from + 0.3 * size + 0.25 * sin(sway + q)), y - 0.1 * size, small, inside, 0.0)
			y += small * 0.7
		_pop()


## One patch flat on the curtain wall, `stands_out` metres before it (on a buttress).
func _ivy_patch(x: float, y: float, size: float, inside: bool, stands_out: float) -> void:
	var z := -T * 0.5 - 0.02
	if not inside:
		if stands_out > 0.0:
			z -= maxf(stands_out, 0.25 + (3.4 - y) * 0.229)
		elif y < 3.2:
			z -= 0.25 + (3.4 - y) * 0.229      # the battered foot
		elif y < 4.0:
			z -= 0.42                          # the moulding
	var lean := 13.0 if not inside and y < 3.2 and z < -T * 0.5 - stands_out - 0.03 else 0.0
	tm.push_at(Vector3(x, y, z), 180.0, Vector3(-lean, 0, 0))
	# what is left of it from further away than its leaves are drawn
	var rim: Array[Vector3] = []
	for k in 14:
		var r := size * (rng.randf_range(0.34, 0.46) if k % 2 else rng.randf_range(0.22, 0.34))
		rim.append(Vector3(cos(TAU * k / 14.0) * r, sin(TAU * k / 14.0) * r, 0.05))
	for k in 14:
		tm.tri(Vector3(0, 0, 0.05), rim[k], rim[(k + 1) % 14], "ivy")
	tm.herb("ivy_wall", Vector3(0, 0, 0.05), size, 0.0)
	tm.pop()


func _crystals(spots: Array, palettes: Array, size: float) -> void:
	for p: Vector3 in spots:
		for j in 4:
			var out := Vector3.ZERO if j == 0 else Vector3(rng.randf_range(-0.75, 0.75), 0, rng.randf_range(-0.75, 0.75))
			var long := size * (1.0 if j == 0 else rng.randf_range(0.25, 0.62))
			Crystals.into_town_mesh(tm, p + out * 1.3 + Vector3(0, -0.4, 0), (Vector3.UP + out * 0.8).normalized(), long * 0.13, long, palettes[absi(int(p.x)) % palettes.size()], int(p.x * 31.0 + p.z * 7.0) + j)
		_solid_round(p, 1.5, 0.0, size * 0.6)


## A long still pool in a tiled basin.
func _pool(p: Vector3, w: float, d: float) -> void:
	for sx: float in [-1.0, 1.0]:
		tm.box(p + Vector3(sx * (w * 0.5 + 0.35), 0.25, 0), Vector3(0.7, 0.5, d + 1.4), trim)
		tm.box(p + Vector3(0, 0.25, sx * (d * 0.5 + 0.35)), Vector3(w, 0.5, 0.7), trim)
		var n := Vector3(-sx, 0, 0)
		tm.quad(p + Vector3(sx * w * 0.5, 0.0, -d * 0.5), p + Vector3(sx * w * 0.5, 0.0, d * 0.5), p + Vector3(sx * w * 0.5, 0.5, d * 0.5), p + Vector3(sx * w * 0.5, 0.5, -d * 0.5), "tiles_" + theme, [], [n, n, n, n])
	tm.box(p + Vector3(0, 0.03, 0), Vector3(w, 0.05, d), "tiles_" + theme, Vector3.ZERO, false)
	_later.append(func() -> void:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(w, d)
		mi.mesh = pm
		mi.name = "Pool"
		mi.position = p + Vector3(0, 0.38, 0)
		mi.material_override = ArtStyle.water()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 220.0
		root.add_child(mi))


func _awning(p: Vector3, sx: float) -> void:
	# lengths of old cloth sewn together, slack between the poles
	var n := int(absf(p.z))
	J.cloth(tm, 9, 6, ["cloth_rust", "cloth_oat", "cloth_brown"][n % 3], 2, Vector2(5.2, 3.9), func(u: float, v: float) -> Vector3:
		return p + Vector3(sx * lerpf(2.0, -1.7, v), 4.2 - 1.2 * v - 0.34 * sin(PI * v) * (0.6 + 0.4 * sin(u * 9.0 + n)) - 0.22 * absf(sin(u * PI)) * v, (u - 0.5) * 5.2))
	for z: float in [-2.45, 2.45]:
		tm.tube([p + Vector3(-sx * 1.75, -0.1, z), p + Vector3(-sx * 1.6, 1.5, z * 1.02), p + Vector3(-sx * 1.7, 3.12, z)], [0.09, 0.075, 0.06], "timber_old", 6)
		tm.tube([p + Vector3(-sx * 1.7, 3.05, z), p + Vector3(-sx * 2.3, 1.4, z * 1.1), p + Vector3(-sx * 2.7, 0.0, z * 1.15)], [0.015, 0.015, 0.015], "rope", 4)


# --- Small pieces --------------------------------------------------------------------------------

func _brazier(p: Vector3, m: TownMesh = null) -> void:
	var g := tm if m == null else m
	J.stamp(g, "castle_cresset/%d" % (absi(int(p.x + p.z)) % 2), Transform3D(Basis(Vector3.UP, p.x).scaled(Vector3.ONE * 1.22), p), 0, Street._draw_cresset.bind(absi(int(p.x + p.z)) % 2))
	_solid_round(p, 0.5, 0.0, 1.6)
	if th.lived or m == ins:
		g.flame(p + Vector3(0, 1.45, 0), 1.0, 1.5)
		if m == null:
			_lights.append([p + Vector3(0, 2.6, 0), Color(1.0, 0.6, 0.3), 12.0])


## A torch on a wall whose face looks along -side in x.
func _torch(p: Vector3, side: float) -> void:
	tm.box(p + Vector3(-side * 0.25, 0, 0), Vector3(0.6, 0.12, 0.12), "iron", Vector3.ZERO, false)
	tm.cyl(p + Vector3(-side * 0.5, -0.15, 0), 0.09, 0.6, "timber", 8, 0.14)
	tm.flame(p + Vector3(-side * 0.5, 0.42, 0), 0.4, 0.75)
	_lights.append([p + Vector3(-side * 0.8, 0.8, 0), Color(1.0, 0.62, 0.32), 10.0])


## An iron fire basket on an arm, out from a wall that faces -Z. It burns in the
## castle's own colour.
func _cresset(p: Vector3) -> void:
	# the arm is a beast's neck in wrought iron, holding the basket in its jaws
	tm.tube([p + Vector3(0, -0.95, 0.25), p + Vector3(0, -0.95, -0.35), p + Vector3(0, -0.55, -0.85), p + Vector3(0, -0.12, -1.1), p + Vector3(0, 0.05, -1.2)], [0.09, 0.075, 0.06, 0.055, 0.05], "iron_rust", 7)
	tm.tube([p + Vector3(0, -0.2, 0.2), p + Vector3(0, -0.28, -0.5), p + Vector3(0, -0.62, -0.72), p + Vector3(0, -0.82, -0.5), p + Vector3(0, -0.68, -0.34)], [0.05, 0.045, 0.04, 0.03, 0.015], "iron_rust", 6)
	var c := p + Vector3(0, 0.1, -1.2)
	tm.lathe(c, [Vector2(0.0, -0.10), Vector2(0.10, -0.06), Vector2(0.24, 0.03), Vector2(0.36, 0.18), Vector2(0.31, 0.18), Vector2(0.0, 0.08)], 12, "iron_rust")
	for k in 8:      # thorn leaves curling round the fire, no two bent alike
		var a := TAU * k / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		var up := 0.62 + 0.22 * absf(sin(k * 2.1))
		tm.tube([c + d * 0.32 + Vector3(0, 0.12, 0), c + d * 0.45 + Vector3(0, up * 0.55, 0), c + d * 0.38 + Vector3(0, up, 0), c + d * 0.52 + Vector3(0, up + 0.12, 0)], [0.03, 0.055, 0.03, 0.008], "iron_rust", 5)
	for k in 5:
		tm.blob(c + Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * 0.16 + Vector3(0, 0.2, 0), Vector3(0.12, 0.09, 0.12), "coal", 6, 4)
	tm.flame(c + Vector3(0, 0.14, 0), 0.85, 1.35, "flame_" + theme)
	_lights.append([c + Vector3(0, 1.0, -0.4), BeyondMats.LAMPS[theme], 15.0])


## A long banner hanging in front of a wall that faces -Z.
func _banner(top: Vector3, w: float, h: float, m: TownMesh = null) -> void:
	var g := tm if m == null else m
	var n := absi(int(top.x * 7.0 + top.y * 3.0 + w * 11.0))
	g.tube([top + Vector3(-w * 0.5 - 0.3, 0.10, -0.32), top + Vector3(0, 0.05, -0.33), top + Vector3(w * 0.5 + 0.3, 0.11, -0.32)], [0.055, 0.06, 0.05], "timber_old", 6)
	for sx: float in [-1.0, 1.0]:
		g.tube([top + Vector3(sx * w * 0.4, 0.22, 0.05), top + Vector3(sx * w * 0.4, 0.2, -0.36), top + Vector3(sx * w * 0.4, 0.02, -0.38)], [0.035, 0.03, 0.02], "iron_rust", 5)
	# woven in one piece, a border in it, the foot cut and long since frayed
	Street.gonfalon(g, top + Vector3(0, 0.02, -0.34), Vector3.LEFT, w, h * (1.0 + 0.08 * (n % 3)), String(th.banner), n, 1 + n % 3)


func _banner_in(top: Vector3, w: float, h: float) -> void:
	_banner(top, w, h, ins)


func _banner_round(p: Vector3, r: float, a: float, y: float, w: float, h: float) -> void:
	_on_round(p, r + 0.2, a)
	_banner(Vector3(0, y, 0), w, h)
	_pop()


## A broken block: jittered corners and worn edges, cheap enough to lie about
## in heaps (TownMesh.hewn is twenty times the triangles).
func _broken(c: Vector3, size: Vector3, mat: String, rot_deg := Vector3.ZERO, collide := false, _crumble := 0.0) -> void:
	fd.push(Transform3D(Basis.from_euler(rot_deg * PI / 180.0), c))
	var half := size * 0.5
	var corner := {}
	for x: int in [-1, 1]:
		for y: int in [-1, 1]:
			for z: int in [-1, 1]:
				corner[Vector3i(x, y, z)] = Vector3(x * half.x * rng.randf_range(0.74, 1.05), y * half.y * rng.randf_range(0.7, 1.05), z * half.z * rng.randf_range(0.74, 1.05))
	var worn := minf(size.x, minf(size.y, size.z)) * 0.14
	# each corner gives one point to each of its three faces, set in from the edge
	var on := func(k: Vector3i, axis: int) -> Vector3:
		var v: Vector3 = corner[k]
		for a in 3:
			if a != axis:
				v[a] -= k[a] * worn
		return v
	for axis in 3:
		var u := (axis + 1) % 3
		var w := (axis + 2) % 3
		for side: int in [-1, 1]:
			var ring := []
			for uw: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var k := Vector3i.ZERO
				k[axis] = side
				k[u] = uw.x
				k[w] = uw.y
				ring.append(on.call(k, axis))
			_out_quad(ring, mat)
		for p: int in [-1, 1]:      # the four edges that run along this axis
			for q: int in [-1, 1]:
				var k0 := Vector3i.ZERO
				k0[axis] = -1
				k0[u] = p
				k0[w] = q
				var k1 := k0
				k1[axis] = 1
				_out_quad([on.call(k0, u), on.call(k1, u), on.call(k1, w), on.call(k0, w)], mat)
	for k: Vector3i in corner:
		var a: Vector3 = on.call(k, 0)
		_out_quad([a, on.call(k, 1), on.call(k, 2), a], mat)
	if collide:
		fd.add_shape(_box_shape(size), Transform3D.IDENTITY)
	fd.pop()


## A flat four-sided face, turned to look away from the middle of its block.
func _out_quad(r: Array, mat: String) -> void:
	var mid: Vector3 = (r[0] + r[1] + r[2] + r[3]) * 0.25
	var n: Vector3 = (r[2] - r[0]).cross(r[1] - r[0]).normalized()
	if n.length() < 0.5:
		return
	if n.dot(mid) < 0.0:
		r = [r[3], r[2], r[1], r[0]]
		n = -n
	var side := absf(n.x) > absf(n.z)
	var uvs := r.map(func(v: Vector3) -> Vector2: return Vector2(v.x, v.z) if absf(n.y) > 0.7 else Vector2(v.z if side else v.x, -v.y))
	fd.quad(r[0], r[1], r[2], r[3], mat, uvs, [n, n, n, n])


func _rubble(c: Vector3, span: float) -> void:
	for k in int(span * 1.6) + 3:
		var a := rng.randf() * TAU
		var d := span * 0.5 * sqrt(rng.randf())
		var p := c + Vector3(cos(a) * d, 0, sin(a) * d * 0.7)
		var s := Vector3(rng.randf_range(0.6, 1.6), rng.randf_range(0.4, 1.0), rng.randf_range(0.6, 1.3)) * (1.2 - d / span)
		_broken(p + Vector3(0, s.y * 0.35, 0), s, stone, Vector3(rng.randf_range(-16, 16), rng.randf() * 180.0, rng.randf_range(-16, 16)), k % 3 == 0)

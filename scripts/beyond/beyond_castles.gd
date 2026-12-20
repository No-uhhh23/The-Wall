class_name BeyondCastles
extends RefCounted
## The castles of the land beyond, built in code with TownMesh (textured
## stone, slate and shingles, UVs in metres) and themed per region.
##
## Every castle has: a stone platform that levels the site, a ramp up to a
## gatehouse (flanking towers, arch, half-raised portcullis, open doors,
## banners), crenellated curtain walls with a walkable wall-walk reached by
## ramps, round corner towers with conical (or domed) roofs, and an enterable
## keep: a pillared great hall with a carpet, a throne on a dais, braziers,
## and a reliquary chest. A tall keep tower carries the silhouette from afar.
## The courtyard has a well, camp, carts, crates, a statue and region dressing
## (snow and icicles, ember seams, crystals breaking through, ivy, sand).
## Ruin (0..1) knocks holes in walls, breaks merlons and drops roofs.
##
## Each castle root gets metadata used by MobSpawner and later systems:
##   boss_spot (Vector3, courtyard arena), garrison_spots (Array[Vector3]),
##   chest_spot (Vector3), castle_theme (String).

## theme -> look. stone/dark/floor/roof are material keys (BeyondMats or TownMats).
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const THEMES := {
	"vale": {"stone": "stone_warm", "dark": "stone", "floor": "cobble", "hall": "floor_stone", "roof": "shingle_red",
		"banner": "cloth_red", "ruin": 0.35, "ivy": 0.7, "dome": false, "lived": false},
	"highlands": {"base": "stone_dark", "stone": "stone_moss", "dark": "stone_dark", "floor": "rubble", "hall": "floor_stone", "roof": "shingle_moss",
		"banner": "cloth_green", "ruin": 0.6, "ivy": 0.9, "dome": false, "lived": false},
	"frost": {"base": "stone_frost", "stone": "stone_frost", "dark": "stone_blue", "floor": "floor_frost", "hall": "floor_frost", "roof": "roof_ice",
		"banner": "cloth_blue", "ruin": 0.2, "ivy": 0.0, "dome": false, "lived": true, "snow": true},
	"ashen": {"base": "stone_black", "stone": "stone_black", "dark": "obsidian", "floor": "floor_black", "hall": "floor_black", "roof": "roof_rust",
		"banner": "cloth_crimson", "ruin": 0.25, "ivy": 0.0, "dome": false, "lived": true, "embers": true},
	"shimmer": {"base": "stone_lilac", "stone": "stone_lilac", "dark": "stone_blue", "floor": "floor_lilac", "hall": "marble", "roof": "shingle_plum",
		"banner": "cloth_purple", "ruin": 0.45, "ivy": 0.3, "dome": false, "lived": false, "crystals": true},
	"badlands": {"base": "stone_sand", "stone": "stone_sand", "dark": "sandstone_red", "floor": "sand_floor", "hall": "sand_floor", "roof": "roof_dome",
		"banner": "cloth_orange", "ruin": 0.3, "ivy": 0.0, "dome": true, "lived": true, "sand": true},
	"mire": {"base": "stone_mire", "stone": "stone_mire", "dark": "stone_dark", "floor": "rubble", "hall": "floor_stone", "roof": "shingle_moss",
		"banner": "cloth_green", "ruin": 0.55, "ivy": 1.0, "dome": false, "lived": false},
}

const T := 3.0          # curtain wall thickness

var tm := TownMesh.new()
var rng := RandomNumberGenerator.new()
var th: Dictionary
var ruin := 0.3
var H := 22.0           # half size of the curtain square
var WH := 11.0          # curtain wall height above the courtyard
var TR := 4.2           # corner tower radius
var root: Node3D
var gen: BeyondWorldGen
var _lights: Array = []           # [local pos, colour, range]
var _garrison: Array = []         # local positions
var _boss_spot := Vector3.ZERO
var _chest_spot := Vector3.ZERO


## Builds a castle under `node` (already placed at the site, rotated so the
## gate faces local -Z). Moves node.y to the levelled courtyard height.
static func build(node: Node3D, world: BeyondWorldGen, theme: String, seed_value: int) -> void:
	var c := BeyondCastles.new()
	c.root = node
	c.gen = world
	c.th = THEMES.get(theme, THEMES.vale)
	c.rng.seed = seed_value
	c.ruin = float(c.th.ruin)
	c.H = c.rng.randf_range(20.0, 25.0)
	c.WH = c.rng.randf_range(10.0, 12.5)
	c.TR = c.rng.randf_range(3.8, 4.6)
	await c._build()
	node.set_meta("castle_theme", theme)


## Ground height under a local point, relative to the castle floor.
func _ground(x: float, z: float) -> float:
	var w := root.global_transform * Vector3(x, 0, z)
	return gen.height_at(w.x, w.z) - root.global_position.y


func _build() -> void:
	# Level the site: the courtyard sits just above the highest ground under it.
	var top := -INF
	var low := INF
	var reach := H + 5.0
	for ix in range(-5, 6):
		await Pace.rest("castle: build")
		for iz in range(-5, 6):
			var w := root.global_transform * Vector3(ix * reach / 5.0, 0, iz * reach / 5.0)
			var h := gen.height_at(w.x, w.z)
			top = maxf(top, h)
			low = minf(low, h)
	root.position.y = top + 0.3
	var depth := (top + 0.3 - low) + 4.0
	await _platform(depth)
	await Pace.rest("castle: build")
	await _curtain()
	await Pace.rest("castle: build")
	await _corner_towers()
	await Pace.rest("castle: build")
	await _gatehouse()
	await Pace.rest("castle: build")
	await _keep()
	await Pace.rest("castle: build")
	await _wall_ramps()
	await Pace.rest("castle: build")
	await _courtyard()
	await Pace.rest("castle: build")
	await _dressing()
	await Pace.rest("castle: build")
	await BeyondMats.commit_paced(tm, root, "Castle")
	for l in _lights:
		await Pace.rest("castle: build")
		_add_light(l[0], l[1], l[2])
	var xf := root.global_transform
	root.set_meta("boss_spot", xf * _boss_spot)
	var g: Array = []
	for p in _garrison:
		await Pace.rest("castle: build")
		g.append(xf * (p as Vector3))
	root.set_meta("garrison_spots", g)
	root.set_meta("chest_spot", xf * _chest_spot)


# --- Platform and approach -------------------------------------------------

func _platform(depth: float) -> void:
	var w := H * 2.0 + 10.0
	# Battered base: wider and rougher toward the bottom.
	tm.box(Vector3(0, -depth * 0.5, 0), Vector3(w, depth, w), String(th.get("base", "stone_big")), Vector3.ZERO, true, 4)
	tm.box(Vector3(0, -depth + 1.2, 0), Vector3(w + 2.4, 2.4, w + 2.4), String(th.dark), Vector3.ZERO, false)
	tm.box(Vector3(0, -0.15, 0), Vector3(w, 0.3, w), String(th.floor), Vector3.ZERO, false)
	# A low parapet round the platform edge, except in front of the gate.
	for s in 4:
		await Pace.rest("castle: platform")
		tm.push_at(Vector3.ZERO, s * 90.0)
		var n := 8
		for i in n:
			var x0 := -w * 0.5 + (i + 0.5) * w / n
			if s == 0 and absf(x0) < 6.0:
				continue
			if rng.randf() < ruin * 0.3:
				continue
			tm.box(Vector3(x0, 0.5, -w * 0.5 + 0.4), Vector3(w / n - 0.4, 1.0, 0.8), String(th.stone))
		tm.pop()
	# Ramp from the gate down to the ground.
	var z_edge := -(H + 5.0)
	var drop := 0.0
	var run := 6.0
	for k in 3:
		await Pace.rest("castle: platform")
		run = maxf(6.0, drop * 1.9 + 2.0)
		drop = maxf(0.0, -_ground(0.0, z_edge - run))
	if drop > 0.4:
		var ang := atan2(drop, run)
		var hyp := sqrt(drop * drop + run * run)
		var mid := Vector3(0, -drop * 0.5 - 0.35, z_edge - run * 0.5)
		tm.box(mid, Vector3(6.5, 0.7, hyp + 0.6), String(th.floor), Vector3(-rad_to_deg(ang), 0, 0), true)
		for sx: float in [-1.0, 1.0]:
			tm.box(mid + Vector3(sx * 3.6, 0.35, 0), Vector3(0.7, 1.4, hyp + 0.6), String(th.stone), Vector3(-rad_to_deg(ang), 0, 0), true)
		# Support under the ramp so it never floats.
		tm.box(Vector3(0, -drop - 1.0, z_edge - run * 0.5), Vector3(6.4, maxf(drop * 2.0, 2.0), run), String(th.get("base", "stone_big")), Vector3.ZERO, false)
	# Two braziers at the foot of the ramp on castles that are still held.
	if th.lived:
		for sx: float in [-1.0, 1.0]:
			_brazier(Vector3(sx * 4.6, 0.0, -(H + 3.8)))


# --- Curtain walls ---------------------------------------------------------

func _curtain() -> void:
	for s in 4:
		await Pace.rest("castle: curtain")
		tm.push_at(Vector3.ZERO, s * 90.0)
		var x0 := -H + TR - 0.5
		var x1 := H - TR + 0.5
		var segs := int((x1 - x0) / 5.0)
		var seg_len := (x1 - x0) / segs
		for i in segs:
			var xa := x0 + i * seg_len
			var xc := xa + seg_len * 0.5
			if s == 0 and absf(xc) < 6.5:
				continue  # the gatehouse fills this
			var r := rng.randf()
			var landing := i == 0 and s % 2 == 1
			if landing:
				r = 1.0    # the wall stairs come up here: always whole
			if r < ruin * 0.22 and s != 0:
				_rubble(Vector3(xc, 0, -H), seg_len, true)
				# Leave a stub so the gap reads as broken, not missing.
				tm.box(Vector3(xc, 0.6, -H), Vector3(seg_len, 2.2, T), String(th.stone))
				continue
			var h := WH
			var broken := r < ruin * 0.55
			if broken:
				h = WH * rng.randf_range(0.5, 0.82)
			tm.box(Vector3(xc, h * 0.5 - 1.0, -H), Vector3(seg_len + 0.02, h + 2.0, T), String(th.stone))
			# Plinth course and a string course under the merlons.
			tm.box(Vector3(xc, 0.6, -H - T * 0.5 - 0.15), Vector3(seg_len + 0.02, 1.8, 0.5), String(th.dark), Vector3.ZERO, false)
			if broken:
				# Jagged top: a couple of uneven blocks and rubble at the foot.
				tm.box(Vector3(xa + seg_len * 0.3, h + 0.5, -H), Vector3(seg_len * 0.4, 1.0, T * 0.8), String(th.stone), Vector3(0, 0, rng.randf_range(-8, 8)), false)
				_rubble(Vector3(xc, 0, -H - T), seg_len * 0.6, false)
				continue
			tm.box(Vector3(xc, h - 0.55, -H - T * 0.5 - 0.12), Vector3(seg_len + 0.02, 0.45, 0.35), String(th.dark), Vector3.ZERO, false)
			_merlons(xa, xa + seg_len, h, -H - T * 0.5 + 0.35)
			# Low inner lip along the wall-walk, open where the stairs arrive.
			var lip_a := xa if not landing else _stair_top() + 0.1
			if xa + seg_len - lip_a > 0.3:
				tm.box(Vector3((lip_a + xa + seg_len) * 0.5, h + 0.25, -H + T * 0.5 - 0.15), Vector3(xa + seg_len - lip_a, 0.5, 0.3), String(th.stone))
			# Arrow slit in the outer face.
			if i % 2 == 1:
				tm.box(Vector3(xc, h * 0.55, -H - T * 0.5 - 0.02), Vector3(0.28, 1.6, 0.08), "void", Vector3.ZERO, false)
			if rng.randf() < 0.3:
				_garrison.append(tm.xf * Vector3(xc, h + 0.2, -H + 0.3))
		tm.pop()


func _merlons(xa: float, xb: float, h: float, z: float) -> void:
	var step := 1.7
	var n := int((xb - xa) / step)
	for k in n:
		if rng.randf() < ruin * 0.25:
			continue
		var x := xa + (k + 0.5) * (xb - xa) / n
		tm.box(Vector3(x, h + 0.7, z), Vector3(0.95, 1.4, 0.7), String(th.stone))
		if th.get("snow", false):
			tm.box(Vector3(x, h + 1.5, z), Vector3(1.05, 0.22, 0.8), "snow_cap", Vector3.ZERO, false)
			if rng.randf() < 0.5:
				_icicle(Vector3(x, h - 0.8, z - 0.4))


# --- Towers ----------------------------------------------------------------

func _corner_towers() -> void:
	for c in 4:
		await Pace.rest("castle: corner_towers")
		var p := Vector3((1 if c % 2 == 0 else -1) * H, 0, (1 if c < 2 else -1) * H)
		var broken := rng.randf() < ruin * 0.6
		var h := WH + rng.randf_range(5.0, 8.5)
		if broken:
			h = WH + rng.randf_range(-2.0, 2.0)
		_round_tower(p, TR, h, not broken, broken)


func _round_tower(p: Vector3, r: float, h: float, roof: bool, broken: bool) -> void:
	var stone := String(th.stone)
	# Battered foot, shaft, corbelled top.
	tm.lathe(p + Vector3(0, -3, 0), [Vector2(0, 0), Vector2(r + 0.9, 0), Vector2(r + 0.9, 2.0), Vector2(r + 0.1, 5.0),
		Vector2(r, h), Vector2(0, h)], 16, stone, Vector3.ZERO, true)
	if not broken:
		tm.lathe(p, [Vector2(r - 0.05, h - 0.9), Vector2(r + 0.6, h - 0.2), Vector2(r + 0.6, h + 0.3), Vector2(0, h + 0.3)], 16, String(th.dark))
		var n := int(TAU * (r + 0.3) / 1.8)
		for k in n:
			if rng.randf() < ruin * 0.2:
				continue
			var a := TAU * k / n
			var mp := p + Vector3(cos(a) * (r + 0.25), h + 1.0, sin(a) * (r + 0.25))
			tm.box(mp, Vector3(0.6, 1.4, 1.0), stone, Vector3(0, -rad_to_deg(a), 0), false)
	else:
		# Broken crown: a few teeth of different heights and rubble below.
		for k in 5:
			var a := rng.randf() * TAU
			tm.box(p + Vector3(cos(a) * r * 0.8, h + rng.randf_range(0.3, 2.5), sin(a) * r * 0.8), Vector3(1.4, rng.randf_range(1.0, 4.0), 1.2), stone, Vector3(0, -rad_to_deg(a), 0), false)
		_rubble(p + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)) * 2.0, r * 1.6, false)
	if roof:
		var rh := r * rng.randf_range(1.9, 2.6)
		if th.dome:
			tm.lathe(p + Vector3(0, h + 0.3, 0), _dome_profile(r + 0.4, rh * 0.6), 16, String(th.roof))
			tm.blob(p + Vector3(0, h + 0.3 + rh * 0.6 + 0.5, 0), Vector3(0.45, 0.8, 0.45), "brass", 8, 4)
		else:
			tm.cone_roof(p + Vector3(0, h + 0.3, 0), r + 0.3, rh, String(th.roof), 16, Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)), 0.45)
			tm.cyl(p + Vector3(0, h + rh + 0.1, 0), 0.06, 2.4, "iron", 6)
			tm.blob(p + Vector3(0, h + rh + 0.4, 0), Vector3(0.22, 0.22, 0.22), "gold", 6, 3)
			_pennant(p + Vector3(0, h + rh + 2.2, 0))
			if th.get("snow", false):
				tm.lathe(p + Vector3(0, h + 0.4, 0), [Vector2(r + 0.75, 0), Vector2(r + 0.4, 0.5), Vector2(r * 0.5, rh * 0.45), Vector2(0, rh * 0.5)], 16, "snow_cap")
	# Arrow slits round the shaft.
	for k in 4:
		var a := TAU * (k + 0.5) / 4.0 + rng.randf_range(-0.2, 0.2)
		var y := rng.randf_range(3.0, h - 3.0)
		tm.box(p + Vector3(cos(a) * (r + 0.02), y, sin(a) * (r + 0.02)), Vector3(0.1, 1.5, 0.3), "void", Vector3(0, -rad_to_deg(a), 0), false)


static func _dome_profile(r: float, h: float) -> Array:
	var prof := [Vector2(0, -0.2), Vector2(r + 0.3, -0.2), Vector2(r + 0.3, 0.2)]
	for k in range(1, 9):
		var a := PI * 0.5 * k / 8.0
		prof.append(Vector2(r * cos(a), 0.2 + h * sin(a)))
	return prof


# --- Gatehouse -------------------------------------------------------------

func _gatehouse() -> void:
	var gh := WH + 4.5
	var z := -H
	var stone := String(th.stone)
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("castle: gatehouse")
		var c := Vector3(sx * 5.6, gh * 0.5 - 1.0, z - 0.5)
		tm.box(c, Vector3(5.2, gh + 2.0, 8.0), stone)
		tm.box(Vector3(sx * 5.6, 0.7, z - 4.6), Vector3(5.6, 1.9, 0.6), String(th.dark), Vector3.ZERO, false)
		tm.box(Vector3(sx * 5.6, gh - 0.6, z - 4.62), Vector3(5.4, 0.45, 0.4), String(th.dark), Vector3.ZERO, false)
		# Merlons on the tower tops (front and sides).
		for k in 4:
			var x := sx * 5.6 + (k - 1.5) * 1.3
			tm.box(Vector3(x, gh + 0.7, z - 4.15), Vector3(0.85, 1.4, 0.7), stone)
		for k in 4:
			tm.box(Vector3(sx * 8.0, gh + 0.7, z - 3.2 + k * 2.2), Vector3(0.7, 1.4, 0.85), stone)
		# Window and slit.
		tm.box(Vector3(sx * 5.6, gh * 0.62, z - 4.52), Vector3(0.9, 1.8, 0.08), "window" if th.lived else "void", Vector3.ZERO, false)
		tm.box(Vector3(sx * 5.6, gh * 0.32, z - 4.52), Vector3(0.28, 1.6, 0.08), "void", Vector3.ZERO, false)
		# Long banner.
		_banner(Vector3(sx * 5.6, gh - 1.4, z - 4.75), 1.7, 6.5 if not (ruin > 0.4) else 4.2)
	# Over the passage: lintel block from 7.5 m up, arch ring below it.
	var top := 7.5
	tm.box(Vector3(0, (top + gh) * 0.5, z - 0.5), Vector3(6.1, gh - top, 8.0), stone)
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("castle: gatehouse")
		for k in 6:
			var x0 := sx * (k * 0.5)
			var x1 := sx * ((k + 1) * 0.5)
			var xm := (x0 + x1) * 0.5
			var ya := 4.5 + sqrt(maxf(0.0, 9.0 - xm * xm))
			if ya < top:
				tm.box(Vector3(xm, (ya + top) * 0.5, z - 0.5), Vector3(0.52, top - ya, 8.0), stone, Vector3.ZERO, false)
	for k in 11:
		await Pace.rest("castle: gatehouse")
		var a := PI * k / 10.0
		tm.box(Vector3(cos(a) * 3.25, 4.5 + sin(a) * 3.25, z - 4.55), Vector3(0.75, 0.9, 0.3), String(th.dark), Vector3(0, 0, rad_to_deg(a) - 90.0), false)
	# Machicolation gallery over the arch.
	tm.box(Vector3(0, gh - 0.4, z - 5.0), Vector3(6.2, 1.2, 1.2), String(th.dark), Vector3.ZERO, false)
	for k in 5:
		await Pace.rest("castle: gatehouse")
		tm.box(Vector3(-2.4 + k * 1.2, gh - 1.3, z - 5.0), Vector3(0.4, 0.8, 1.0), String(th.dark), Vector3.ZERO, false)
	# Portcullis, half raised: iron grid, spikes at the bottom.
	var pz := z - 2.6
	for k in 11:
		await Pace.rest("castle: gatehouse")
		var x := -2.75 + k * 0.55
		tm.box(Vector3(x, 7.0, pz), Vector3(0.13, 4.6, 0.13), "iron", Vector3.ZERO, false)
		tm.lathe(Vector3(x, 4.4, pz), [Vector2(0, 0), Vector2(0.09, 0.3), Vector2(0.0, 0.32)], 4, "iron")
	for k in 4:
		await Pace.rest("castle: gatehouse")
		tm.box(Vector3(0, 5.0 + k * 0.9, pz), Vector3(5.8, 0.13, 0.16), "iron", Vector3.ZERO, false)
	# Gate leaves swung open inward.
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("castle: gatehouse")
		tm.push_at(Vector3(sx * 2.95, 0, z + 2.5), sx * -105.0)
		tm.box(Vector3(-sx * 1.45, 3.1, 0), Vector3(2.9, 6.2, 0.28), "boards")
		for k in 3:
			tm.box(Vector3(-sx * 1.45, 1.0 + k * 2.1, -0.17), Vector3(2.8, 0.18, 0.06), "iron", Vector3.ZERO, false)
		tm.pop()
	# Torches/braziers inside the gate.
	if th.lived:
		for sx: float in [-1.0, 1.0]:
			_wall_torch(Vector3(sx * 3.0, 4.0, z + 3.4), Vector3(0, 0, 1))
	_garrison.append(Vector3(-5.6, gh + 0.2, z - 1.0))
	_garrison.append(Vector3(5.6, gh + 0.2, z - 1.0))
	_garrison.append(Vector3(0, 0.2, z + 6.0))


# --- Keep ------------------------------------------------------------------

func _keep() -> void:
	var kd := H * 0.85
	var kw := H * 1.15
	var kz := H - T * 0.5 - kd * 0.5 - 0.2       # centre of the keep
	var kh := rng.randf_range(15.0, 19.0)
	var wall := 1.6
	var hall_h := 8.5
	var stone := String(th.stone)
	var dark := String(th.dark)
	var front := kz - kd * 0.5
	var door_w := 3.6
	var door_h := 5.2
	# Walls (hollow at hall level, solid above).
	tm.box(Vector3(-kw * 0.5 + wall * 0.5, kh * 0.5 - 0.5, kz), Vector3(wall, kh + 1.0, kd), stone)
	tm.box(Vector3(kw * 0.5 - wall * 0.5, kh * 0.5 - 0.5, kz), Vector3(wall, kh + 1.0, kd), stone)
	tm.box(Vector3(0, kh * 0.5 - 0.5, kz + kd * 0.5 - wall * 0.5), Vector3(kw, kh + 1.0, wall), stone)
	var side_w := (kw - door_w) * 0.5
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("castle: keep")
		tm.box(Vector3(sx * (door_w * 0.5 + side_w * 0.5), kh * 0.5 - 0.5, front + wall * 0.5), Vector3(side_w, kh + 1.0, wall), stone)
	tm.box(Vector3(0, (door_h + kh) * 0.5, front + wall * 0.5), Vector3(door_w + 0.02, kh - door_h, wall), stone)
	# Upper storey: solid slab over the hall.
	tm.box(Vector3(0, (hall_h + kh) * 0.5, kz), Vector3(kw - wall * 2.0, kh - hall_h, kd - wall * 2.0), stone, Vector3.ZERO, true, 8)
	# Hall floor.
	tm.box(Vector3(0, 0.05, kz), Vector3(kw - wall * 2.0, 0.1, kd - wall * 2.0), String(th.hall), Vector3.ZERO, false)
	# Door: arched surround, steps, open double doors.
	for k in 9:
		await Pace.rest("castle: keep")
		var a := PI * k / 8.0
		tm.box(Vector3(cos(a) * (door_w * 0.5 + 0.3), door_h - 1.6 + sin(a) * 1.9, front - 0.1), Vector3(0.6, 0.7, 0.4), dark, Vector3(0, 0, rad_to_deg(a) - 90.0), false)
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("castle: keep")
		tm.box(Vector3(sx * (door_w * 0.5 + 0.35), (door_h - 1.6) * 0.5, front - 0.1), Vector3(0.6, door_h - 1.6, 0.4), dark, Vector3.ZERO, false)
		tm.push_at(Vector3(sx * door_w * 0.5, 0, front + wall + 0.1), sx * -100.0)
		tm.box(Vector3(-sx * door_w * 0.25, door_h * 0.45, 0), Vector3(door_w * 0.5, door_h * 0.9, 0.2), "wood_dark", Vector3.ZERO, false)
		tm.pop()
	tm.box(Vector3(0, 0.15, front - 1.0), Vector3(door_w + 2.0, 0.3, 1.6), dark)
	# Buttresses and windows on the outside.
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("castle: keep")
		for k in 3:
			var zz := front + kd * (0.2 + 0.3 * k)
			tm.box(Vector3(sx * (kw * 0.5 + 0.5), kh * 0.35, zz), Vector3(1.0, kh * 0.7, 1.4), dark)
		for k in 2:
			var zz := front + kd * (0.35 + 0.3 * k)
			tm.box(Vector3(sx * (kw * 0.5 + 0.02), 4.2, zz), Vector3(0.08, 2.8, 1.0), "void", Vector3.ZERO, false)
			tm.box(Vector3(sx * (kw * 0.5 + 0.02), kh - 4.0, zz), Vector3(0.08, 2.2, 0.9), "window" if th.lived else "void", Vector3.ZERO, false)
	for k in 3:
		await Pace.rest("castle: keep")
		tm.box(Vector3((k - 1) * kw * 0.3, kh - 4.0, front - 0.02), Vector3(0.9, 2.2, 0.08), "window" if th.lived else "void", Vector3.ZERO, false)
	# Roof: gable over the keep, or a broken crown on ruined ones.
	var roof_gone := rng.randf() < ruin * 0.7
	if roof_gone:
		tm.box(Vector3(0, kh + 0.1, kz), Vector3(kw, 0.2, kd), "rubble", Vector3.ZERO, false)
		for k in 7:
			tm.box(Vector3(rng.randf_range(-kw, kw) * 0.45, kh + 0.7, rng.randf_range(-kd, kd) * 0.45 + kz), Vector3(rng.randf_range(0.6, 2.0), rng.randf_range(0.5, 1.4), rng.randf_range(0.6, 2.0)), stone, Vector3(0, rng.randf() * 90.0, 0), false)
		_merlons_ring(Vector3(0, kh, kz), kw, kd)
	elif th.dome:
		_merlons_ring(Vector3(0, kh, kz), kw, kd)
		tm.lathe(Vector3(0, kh, kz), _dome_profile(minf(kw, kd) * 0.36, minf(kw, kd) * 0.3), 20, String(th.roof))
	else:
		tm.gable_roof(Vector3(0, 0, kz), kw - 0.4, kd - 0.4, kh, 0.95, String(th.roof), 0.5, 0.2, 0.15, 0.25, stone, true)
	# The tall keep tower at a back corner: the silhouette from afar.
	var tx := (kw * 0.5 - 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	var tz := kz + kd * 0.5 - 1.0
	var tower_h := kh + rng.randf_range(10.0, 15.0)
	_round_tower(Vector3(tx, 0, tz), 3.4, tower_h, true, false)
	# Front corner turrets.
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("castle: keep")
		var p := Vector3(sx * (kw * 0.5), kh - 3.0, front)
		tm.lathe(p, [Vector2(0, -2.0), Vector2(0.4, -2.0), Vector2(1.5, 0.0), Vector2(1.5, 5.0), Vector2(0, 5.0)], 10, stone)
		if not roof_gone:
			if th.dome:
				tm.lathe(p + Vector3(0, 5.0, 0), _dome_profile(1.6, 1.4), 10, String(th.roof))
			else:
				tm.cone_roof(p + Vector3(0, 5.0, 0), 1.6, 4.0, String(th.roof), 10)
	if th.get("snow", false) and not roof_gone and not th.dome:
		for sx: float in [-1.0, 1.0]:
			tm.box(Vector3(sx * kw * 0.2, kh + kd * 0.33, kz), Vector3(kw * 0.3, 0.25, kd * 0.4), "snow_cap", Vector3(0, 0, 0), false)
	await _hall(kz, kw - wall * 2.0, kd - wall * 2.0, hall_h, front + wall)


func _merlons_ring(c: Vector3, w: float, d: float) -> void:
	for s in 4:
		var along := w if s % 2 == 0 else d
		var n := int(along / 1.8)
		for k in n:
			if rng.randf() < ruin * 0.3:
				continue
			var t := -along * 0.5 + (k + 0.5) * along / n
			var p := Vector3(t, 0.7, -d * 0.5 + 0.35) if s == 0 else (Vector3(t, 0.7, d * 0.5 - 0.35) if s == 2 else (Vector3(-w * 0.5 + 0.35, 0.7, t) if s == 1 else Vector3(w * 0.5 - 0.35, 0.7, t)))
			tm.box(c + p, Vector3(0.9 if s % 2 == 0 else 0.7, 1.4, 0.7 if s % 2 == 0 else 0.9), String(th.stone))


## The great hall: pillars, carpet, dais and throne, braziers, banners, chest.
func _hall(kz: float, w: float, d: float, h: float, door_z: float) -> void:
	var back := kz + d * 0.5
	# Ceiling beams.
	for k in 4:
		await Pace.rest("castle: hall")
		tm.box(Vector3(0, h - 0.4, door_z + d * (0.15 + 0.23 * k)), Vector3(w, 0.5, 0.5), "timber", Vector3.ZERO, false)
	# Pillars in two rows.
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("castle: hall")
		for k in 3:
			var p := Vector3(sx * w * 0.27, 0, door_z + d * (0.22 + 0.26 * k))
			tm.lathe(p, [Vector2(0, 0), Vector2(0.75, 0), Vector2(0.75, 0.5), Vector2(0.5, 0.8), Vector2(0.45, h - 1.2), Vector2(0.75, h - 0.6), Vector2(0.75, h), Vector2(0, h)], 10, String(th.dark), Vector3.ZERO, true)
	# Carpet runner to the dais.
	tm.box(Vector3(0, 0.12, (door_z + back) * 0.5 - 1.0), Vector3(2.4, 0.04, d - 4.5), "rug_red", Vector3.ZERO, false)
	# Dais and throne.
	var dz := back - 2.2
	tm.box(Vector3(0, 0.3, dz), Vector3(w * 0.6, 0.6, 3.4), String(th.dark))
	tm.box(Vector3(0, 0.75, dz - 1.9), Vector3(w * 0.4, 0.3, 0.6), String(th.dark))
	tm.box(Vector3(0, 1.15, dz + 0.3), Vector3(1.6, 1.1, 1.2), String(th.stone))
	tm.box(Vector3(0, 2.7, dz + 0.85), Vector3(1.8, 3.6, 0.35), String(th.stone))
	tm.box(Vector3(0, 4.55, dz + 0.85), Vector3(0.9, 0.5, 0.36), "gold", Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("castle: hall")
		tm.box(Vector3(sx * 0.9, 1.9, dz + 0.3), Vector3(0.25, 0.4, 1.2), String(th.dark), Vector3.ZERO, false)
		_brazier(Vector3(sx * w * 0.24, 0.6, dz - 0.6))
		_banner(Vector3(sx * w * 0.32, h - 1.0, back - 0.05), 1.6, 5.0, true)
	# The reliquary chest before the throne.
	_chest_spot = Vector3(0, 0.6, dz - 2.6)
	_chest(_chest_spot)
	# Weapon racks and benches along the walls.
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("castle: hall")
		for k in 2:
			var z := door_z + d * (0.3 + 0.3 * k)
			tm.box(Vector3(sx * (w * 0.5 - 0.6), 0.45, z), Vector3(0.6, 0.9, 3.0), "wood_dark", Vector3.ZERO, false)
		var rz := door_z + d * 0.15
		tm.box(Vector3(sx * (w * 0.5 - 0.3), 1.6, rz), Vector3(0.2, 0.15, 2.4), "wood_dark", Vector3.ZERO, false)
		for k in 4:
			tm.box(Vector3(sx * (w * 0.5 - 0.45), 1.2, rz - 0.9 + k * 0.6), Vector3(0.06, 2.2, 0.12), "iron", Vector3(0, 0, sx * 8.0), false)
	# Bones of the last defenders.
	for k in 4:
		await Pace.rest("castle: hall")
		var p := Vector3(rng.randf_range(-w, w) * 0.35, 0.15, rng.randf_range(door_z + 2.0, back - 5.0))
		tm.blob(p, Vector3(0.35, 0.2, 0.3), "bone", 6, 3)
		tm.box(p + Vector3(0.5, -0.05, 0.2), Vector3(0.9, 0.08, 0.1), "bone", Vector3(0, rng.randf() * 180.0, 0), false)
	_garrison.append(Vector3(-w * 0.15, 0.2, (door_z + back) * 0.5))
	_garrison.append(Vector3(w * 0.15, 0.2, (door_z + back) * 0.5))
	_boss_spot = Vector3(0, 0.3, (-H + 6.0 + door_z - 2.0) * 0.5)


func _chest(p: Vector3) -> void:
	tm.box(p + Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 1.0), "wood_dark", Vector3.ZERO, true)
	tm.push(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), p + Vector3(0, 0.9, 0)))
	tm.cyl(Vector3(0, -0.8, 0), 0.5, 1.6, "wood_dark", 10)
	tm.pop()
	for k in 3:
		var x := -0.6 + k * 0.6
		tm.box(p + Vector3(x, 0.7, 0), Vector3(0.12, 1.42, 1.04), "gold", Vector3.ZERO, false)
	tm.box(p + Vector3(0, 0.75, -0.52), Vector3(0.3, 0.35, 0.06), "gold", Vector3.ZERO, false)
	# Light leaking from under the lid: something worth fighting for.
	tm.box(p + Vector3(0, 0.92, 0), Vector3(1.58, 0.05, 0.98), "relic", Vector3.ZERO, false)
	_lights.append([p + Vector3(0, 1.5, -0.8), Color(0.75, 0.5, 1.0), 6.0])


# --- Getting up on the walls -----------------------------------------------

## A flight runs up the inside of each side wall to a landing at its far end,
## level with the wall-walk. In wall space (wall along x at z = -H) it climbs
## from _stair_foot() down to _stair_top(), then is flat as far as the tower.
const STAIR_W := 2.4

func _stair_top() -> float:
	return -H + TR + 2.4


func _stair_foot() -> float:
	return _stair_top() + WH * 1.85


## Is this castle-local point on (or within `margin` of) a flight of stairs?
func _on_stairs(p: Vector3, margin: float) -> bool:
	var off := H - T * 0.5 - STAIR_W * 0.5
	if absf(absf(p.x) - off) > STAIR_W * 0.5 + margin:
		return false
	# The left wall's flight rises towards the back, the right wall's towards the gate.
	var along := -p.z if p.x < 0.0 else p.z
	return along < _stair_foot() + margin + 1.5    # and room to step onto it


func _wall_ramps() -> void:
	var out: Array = []
	for s: int in [1, 3]:
		await Pace.rest("castle: wall_ramps")
		tm.push_at(Vector3.ZERO, s * 90.0)
		var foot := _stair_foot()
		var top := _stair_top()
		var end := -H + TR - 0.6
		var zc := -H + T * 0.5 + STAIR_W * 0.5
		var steps := int(WH / 0.42)
		var rise := WH / steps
		var tread := (foot - top) / steps
		# Collision: one solid wedge through the middle of the treads.
		var wedge := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for z: float in [zc - STAIR_W * 0.5, zc + STAIR_W * 0.5]:
			for q: Vector2 in [Vector2(foot + tread * 0.5, 0), Vector2(top + tread * 0.5, WH), Vector2(end, WH), Vector2(end, -0.5), Vector2(foot + tread * 0.5, -0.5)]:
				pts.append(Vector3(q.x, q.y, z))
		wedge.points = pts
		tm.add_shape(wedge, Transform3D.IDENTITY)
		for k in steps:
			var x := foot - (k + 0.5) * tread
			var y := (k + 1) * rise
			tm.box(Vector3(x, y * 0.5, zc), Vector3(tread + 0.02, y, STAIR_W), String(th.stone), Vector3.ZERO, false)
			# A worn lighter nosing, so each step reads.
			tm.box(Vector3(x + tread * 0.5 - 0.06, y - 0.05, zc), Vector3(0.2, 0.12, STAIR_W + 0.08), String(th.dark), Vector3.ZERO, false)
		tm.box(Vector3((top + end) * 0.5, WH * 0.5, zc), Vector3(top - end, WH, STAIR_W), String(th.stone), Vector3.ZERO, false)
		out.append([tm.xf * Vector3(foot + 1.0, 0, zc), tm.xf * Vector3(top, WH, zc), tm.xf * Vector3(top - 1.0, WH, -H)])
		tm.pop()
	root.set_meta("stairs", out)    # local: foot, top step, on the wall


static func _box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


# --- Courtyard -------------------------------------------------------------

func _courtyard() -> void:
	var front := -H + T * 0.5
	var keep_front := H - T * 0.5 - H * 0.85 - 0.2
	# Well.
	var wp := Vector3(-H * 0.55, 0, (front + keep_front) * 0.5 + 2.0)
	tm.lathe(wp, [Vector2(0, 0), Vector2(1.5, 0), Vector2(1.5, 1.0), Vector2(1.2, 1.0), Vector2(1.2, 0.1), Vector2(0, 0.1)], 14, String(th.stone), Vector3.ZERO, true)
	tm.cyl(wp + Vector3(0, 0.15, 0), 1.18, 0.05, "void", 14)
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("castle: courtyard")
		tm.box(wp + Vector3(sx * 1.35, 1.9, 0), Vector3(0.22, 2.0, 0.22), "timber", Vector3.ZERO, false)
	tm.box(wp + Vector3(0, 2.9, 0), Vector3(3.0, 0.2, 0.2), "timber", Vector3.ZERO, false)
	tm.gable_roof(wp + Vector3(0, 0, 0), 3.0, 1.6, 3.1, 0.8, String(th.roof) if not th.dome else "shingle_wood", 0.2, 0.05, 0.05, 0.12, "", false)
	# A statue of the old lord on a plinth, facing the gate.
	var sp := Vector3(H * 0.5, 0, (front + keep_front) * 0.5)
	tm.box(sp + Vector3(0, 0.9, 0), Vector3(2.4, 1.8, 2.4), String(th.dark))
	if rng.randf() < 0.6 or ruin < 0.3:
		_statue(sp + Vector3(0, 1.8, 0))
	else:
		tm.blob(sp + Vector3(1.6, 0.5, -1.0), Vector3(0.8, 0.6, 1.4), String(th.stone), 6, 3)  # toppled
		tm.blob(sp + Vector3(-1.4, 0.4, 0.8), Vector3(0.5, 0.5, 0.5), String(th.stone), 6, 3)
	# Carts, crates and barrels against the walls.
	for k in 5:
		await Pace.rest("castle: courtyard")
		var side := -1.0 if k % 2 == 0 else 1.0
		var p := Vector3(side * (H - T * 0.5 - 1.2), 0, lerpf(front + 4.0, keep_front - 2.0, rng.randf()))
		if _on_stairs(p, 2.0):
			p.x = side * (H - T * 0.5 - 4.4)    # beside the flight, not on it
		_crates(p)
	_cart(Vector3(-H * 0.2, 0, front + 5.5), rng.randf_range(-30, 30))
	# A camp: whoever holds the castle now.
	var cp := Vector3(H * 0.15, 0, keep_front - 4.5)
	_campfire(cp)
	for k in 2:
		await Pace.rest("castle: courtyard")
		_tent(cp + Vector3((k - 0.5) * 9.0, 0, -2.5 + k * 1.0), rng.randf_range(-20, 20) + 90.0 * k)
	_garrison.append(cp + Vector3(2.5, 0.2, 1.5))
	_garrison.append(Vector3(-H * 0.4, 0.2, front + 8.0))


func _statue(p: Vector3) -> void:
	var s := String(th.stone)
	tm.box(p + Vector3(0, 1.1, 0), Vector3(0.8, 2.2, 0.5), s, Vector3.ZERO, false)       # legs/robe
	tm.box(p + Vector3(0, 2.7, 0), Vector3(1.2, 1.2, 0.6), s, Vector3.ZERO, false)       # chest
	tm.blob(p + Vector3(0, 3.65, 0), Vector3(0.36, 0.42, 0.38), s, 8, 5)                # head
	for sx: float in [-1.0, 1.0]:
		tm.blob(p + Vector3(sx * 0.75, 3.15, 0), Vector3(0.38, 0.32, 0.38), s, 6, 3)    # pauldrons
	tm.box(p + Vector3(0.55, 2.0, -0.45), Vector3(0.18, 3.6, 0.1), s, Vector3(0, 0, 0), false)  # sword point-down
	tm.box(p + Vector3(0.55, 3.0, -0.45), Vector3(0.8, 0.14, 0.14), s, Vector3.ZERO, false)
	tm.box(p + Vector3(-0.5, 2.4, -0.4), Vector3(0.9, 1.3, 0.12), s, Vector3.ZERO, false)  # shield
	tm.add_shape(_box_shape(Vector3(1.4, 4.0, 1.0)), Transform3D(Basis(), p + Vector3(0, 2.0, 0)))


func _crates(p: Vector3) -> void:
	for k in rng.randi_range(2, 4):
		var o := Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.5, 1.5))
		if rng.randf() < 0.5:
			var s := rng.randf_range(0.8, 1.2)
			tm.box(p + o + Vector3(0, s * 0.5, 0), Vector3(s, s, s), "boards", Vector3(0, rng.randf() * 90.0, 0), true)
		else:
			tm.lathe(p + o, [Vector2(0, 0), Vector2(0.42, 0), Vector2(0.5, 0.55), Vector2(0.42, 1.1), Vector2(0, 1.1)], 10, "wood", Vector3.ZERO, true)
			tm.lathe(p + o, [Vector2(0.47, 0.25), Vector2(0.49, 0.32)], 10, "iron")
			tm.lathe(p + o, [Vector2(0.49, 0.78), Vector2(0.47, 0.85)], 10, "iron")


func _cart(p: Vector3, yaw: float) -> void:
	tm.push_at(p, yaw)
	tm.box(Vector3(0, 1.0, 0), Vector3(2.0, 0.2, 3.2), "boards", Vector3.ZERO, true)
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * 1.0, 1.4, 0), Vector3(0.12, 0.6, 3.2), "boards", Vector3.ZERO, false)
		tm.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sx * 1.15, 0.6, 0.4)))
		tm.cyl(Vector3(0, -0.06, 0), 0.6, 0.12, "wood_dark", 12)
		tm.pop()
	tm.box(Vector3(0, 0.8, -2.4), Vector3(0.12, 0.12, 2.0), "timber", Vector3(-12, 0, 0), false)
	if not th.get("snow", false):
		tm.blob(Vector3(0, 1.5, 0.2), Vector3(0.9, 0.5, 1.3), "straw", 8, 4)
	tm.pop()


func _campfire(p: Vector3) -> void:
	for k in 8:
		var a := TAU * k / 8.0
		tm.blob(p + Vector3(cos(a), 0.1, sin(a)) * 1.0, Vector3(0.3, 0.2, 0.25), "stone_dark", 6, 3)
	for k in 3:
		tm.box(p + Vector3(0, 0.2, 0), Vector3(1.4, 0.18, 0.18), "timber", Vector3(0, k * 60.0, 0), false)
	if th.lived:
		tm.lathe(p + Vector3(0, 0.2, 0), [Vector2(0, 0), Vector2(0.45, 0), Vector2(0, 1.2)], 6, "fire")
		_lights.append([p + Vector3(0, 1.4, 0), Color(1.0, 0.6, 0.3), 12.0])
	else:
		tm.cyl(p + Vector3(0, 0.05, 0), 0.6, 0.06, "stone_dark", 8)  # cold ashes
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		tm.box(p + Vector3(cos(a) * 2.6, 0.25, sin(a) * 2.6), Vector3(1.8, 0.5, 0.5), "log", Vector3(0, -rad_to_deg(a) + 90.0, 0), false)


func _tent(p: Vector3, yaw: float) -> void:
	tm.push_at(p, yaw)
	var cloth := String(th.banner)
	var w := 3.0
	var d := 4.0
	var h := 2.6
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * w * 0.5, 0, -d * 0.5)
		var b := Vector3(sx * w * 0.5, 0, d * 0.5)
		var c := Vector3(0, h, d * 0.5)
		var dd := Vector3(0, h, -d * 0.5)
		tm.quad(a, b, c, dd, cloth, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		tm.quad(a, dd, c, b, cloth, [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)])
	tm.tri(Vector3(-w * 0.5, 0, d * 0.5), Vector3(w * 0.5, 0, d * 0.5), Vector3(0, h, d * 0.5), cloth)
	tm.box(Vector3(0, h * 0.5, -d * 0.5 - 0.05), Vector3(0.1, h + 0.3, 0.1), "timber", Vector3.ZERO, false)
	tm.box(Vector3(0, h * 0.5, d * 0.5 + 0.05), Vector3(0.1, h + 0.3, 0.1), "timber", Vector3.ZERO, false)
	tm.add_shape(_box_shape(Vector3(w, h * 0.7, d)), Transform3D(Basis(), Vector3(0, h * 0.35, 0)))
	tm.pop()


# --- Small pieces ----------------------------------------------------------

func _brazier(p: Vector3) -> void:
	tm.cyl(p, 0.12, 1.1, "iron", 6)
	tm.lathe(p + Vector3(0, 1.1, 0), [Vector2(0.1, 0), Vector2(0.6, 0.35), Vector2(0.65, 0.5), Vector2(0, 0.5)], 10, "iron")
	tm.lathe(p + Vector3(0, 1.5, 0), [Vector2(0, 0), Vector2(0.45, 0), Vector2(0.0, 1.0)], 6, "fire")
	_lights.append([p + Vector3(0, 2.4, 0), Color(1.0, 0.6, 0.3), 11.0])


func _wall_torch(p: Vector3, out: Vector3) -> void:
	tm.box(p - out * 0.15, Vector3(0.12, 0.7, 0.12), "iron", Vector3(-20, 0, 0), false)
	tm.lathe(p + out * 0.05 + Vector3(0, 0.4, 0), [Vector2(0, 0), Vector2(0.16, 0), Vector2(0, 0.45)], 5, "fire")
	_lights.append([p + out * 0.6 + Vector3(0, 0.6, 0), Color(1.0, 0.62, 0.32), 8.0])


func _banner(top: Vector3, w: float, h: float, inward: bool = false) -> void:
	var cloth := String(th.banner)
	var z := top.z
	var dz := 0.02 if not inward else -0.02
	var tip := 0.5
	tm.box(top + Vector3(0, 0.1, dz * 3.0), Vector3(w + 0.4, 0.12, 0.12), "iron", Vector3.ZERO, false)
	var a := top + Vector3(-w * 0.5, 0, dz)
	var b := top + Vector3(w * 0.5, 0, dz)
	var c := top + Vector3(w * 0.5, -h, dz)
	var d := top + Vector3(-w * 0.5, -h, dz)
	var m := top + Vector3(0, -h - tip, dz)
	tm.quad(a, b, c, d, cloth, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0.1), Vector2(0, 0.1)])
	tm.tri(d, c, m, cloth, [Vector2(0, 0.1), Vector2(1, 0.1), Vector2(0.5, 0)])
	# Back side so it reads from both directions.
	var back := Vector3(0, 0, dz * -2.0)
	tm.quad(a + back, d + back, c + back, b + back, cloth, [Vector2(0, 1), Vector2(0, 0.1), Vector2(1, 0.1), Vector2(1, 1)])
	# Emblem: a gold diamond.
	var e := top + Vector3(0, -h * 0.45, dz * 2.0)
	tm.quad(e + Vector3(0, 0.45, 0), e + Vector3(0.35, 0, 0), e + Vector3(0, -0.45, 0), e + Vector3(-0.35, 0, 0), "gold")


func _pennant(p: Vector3) -> void:
	var cloth := String(th.banner)
	tm.tri(p, p + Vector3(0, -0.6, 0), p + Vector3(1.8, -0.3, 0), cloth)
	tm.tri(p, p + Vector3(1.8, -0.3, 0), p + Vector3(0, -0.6, 0), cloth)


func _icicle(p: Vector3) -> void:
	tm.lathe(p, [Vector2(0, 0), Vector2(0.14, 0), Vector2(0, -rng.randf_range(0.6, 1.4))], 5, "ice_block")


func _rubble(c: Vector3, span: float, collide: bool) -> void:
	var n := int(span * 1.2) + 2
	for k in n:
		var p := c + Vector3(rng.randf_range(-span, span) * 0.5, 0, rng.randf_range(-2.5, 2.5))
		var s := Vector3(rng.randf_range(0.5, 1.4), rng.randf_range(0.35, 0.9), rng.randf_range(0.5, 1.2))
		if _on_stairs(tm.xf * p, 0.9):
			continue
		tm.box(p + Vector3(0, s.y * 0.4, 0), s, String(th.stone), Vector3(rng.randf_range(-15, 15), rng.randf() * 90.0, rng.randf_range(-15, 15)), collide and k % 3 == 0)


func _add_light(p: Vector3, col: Color, rng_m: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.light_energy = 1.6
	l.omni_range = rng_m
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 90.0
	l.distance_fade_length = 30.0
	root.add_child(l)


# --- Region dressing -------------------------------------------------------

func _dressing() -> void:
	# Ivy and moss climbing the outer walls.
	var ivy := float(th.ivy)
	if ivy > 0.0:
		for k in int(26 * ivy):
			var s := rng.randi() % 4
			tm.push_at(Vector3.ZERO, s * 90.0)
			var x := rng.randf_range(-H + TR, H - TR)
			var y := rng.randf_range(0.5, WH * 0.8)
			tm.blob(Vector3(x, y, -H - T * 0.5 - 0.1), Vector3(rng.randf_range(0.8, 2.2), rng.randf_range(1.0, 3.0), 0.45), "ivy", 7, 4)
			tm.pop()
	if th.get("snow", false):
		for k in 14:
			var p := Vector3(rng.randf_range(-H, H) * 0.85, 0, rng.randf_range(-H, H) * 0.85)
			var size := Vector3(rng.randf_range(1.5, 3.5), rng.randf_range(0.3, 0.7), rng.randf_range(1.5, 3.0))
			if not _on_stairs(p, 2.5):
				tm.blob(p, size, "snow_cap", 8, 3)
	if th.get("embers", false):
		# Glowing seams in the stone and lava channels either side of the ramp.
		for k in 24:
			var s := rng.randi() % 4
			tm.push_at(Vector3.ZERO, s * 90.0)
			var x := rng.randf_range(-H + TR, H - TR)
			var y := rng.randf_range(0.5, WH * 0.7)
			tm.box(Vector3(x, y, -H - T * 0.5 - 0.03), Vector3(0.08, rng.randf_range(1.0, 3.0), 0.05), "ember_seam", Vector3(0, 0, rng.randf_range(-35, 35)), false)
			tm.pop()
		for k in 6:
			var a := rng.randf() * TAU
			var p := Vector3(cos(a), 0, sin(a)) * (H + rng.randf_range(8.0, 16.0))
			p.y = _ground(p.x, p.z)
			tm.lathe(p + Vector3(0, -1.0, 0), [Vector2(0, 0), Vector2(1.2, 0), Vector2(0.0, rng.randf_range(5.0, 11.0))], 5, "obsidian", Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)))
	if th.get("crystals", false):
		for k in 9:
			var p := Vector3(rng.randf_range(-H, H) * 0.9, 0, rng.randf_range(-H, H) * 0.9)
			if absf(p.x) < 5.0 and p.z < 0.0 or _on_stairs(p, 4.0):
				continue
			for j in rng.randi_range(3, 5):
				var dir := Vector3(rng.randf_range(-0.6, 0.6), 1.0, rng.randf_range(-0.6, 0.6)).normalized()
				var len := rng.randf_range(2.5, 7.0)
				tm.push(Transform3D(Basis(Quaternion(Vector3.UP, dir)), p + Vector3(rng.randf_range(-1, 1), -0.5, rng.randf_range(-1, 1))))
				tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(len * 0.15, len * 0.1), Vector2(len * 0.15, len * 0.75), Vector2(0, len)], 6, "prism" if j % 2 == 0 else "prism_teal")
				tm.pop()
		_lights.append([Vector3(0, 4.0, 0), Color(0.7, 0.55, 1.0), 18.0])
	if th.get("sand", false):
		for k in 10:
			var s := rng.randi() % 4
			tm.push_at(Vector3.ZERO, s * 90.0)
			tm.blob(Vector3(rng.randf_range(-H, H) * 0.8, 0, -H - T * 0.5 - 1.5), Vector3(rng.randf_range(2.0, 4.5), rng.randf_range(0.6, 1.6), 2.2), "sand_plain", 8, 3)
			tm.pop()
		# An awning against the left wall, in front of the foot of the stairs.
		var x := -(H - T * 0.5)
		var z0 := -H + TR + 1.0
		var z1 := minf(-_stair_foot() - 1.5, z0 + 8.0)
		if z1 - z0 > 2.5:
			var a := Vector3(x, 4.2, z0)
			var b := Vector3(x, 4.2, z1)
			var c := Vector3(x + 3.0, 3.2, z1)
			var d := Vector3(x + 3.0, 3.2, z0)
			tm.quad(a, b, c, d, "cloth_stripe", [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
			tm.quad(a, d, c, b, "cloth_stripe", [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)])
			for z: float in [z0, z1]:
				tm.box(Vector3(x + 3.0, 1.6, z), Vector3(0.12, 3.2, 0.12), "timber", Vector3.ZERO, false)

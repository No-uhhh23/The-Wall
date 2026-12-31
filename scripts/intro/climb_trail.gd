class_name ClimbTrail
extends Node3D
## The last stretch of the mountain road, built at runtime on the cliff face
## under the outpost. The old road has mostly fallen away: what is left are
## ledges on ribs of rock, and between them whatever people have strung up
## since (rope bridges, plank walks, a fallen tree) or nothing but broken
## pillars to jump to. ClimbCourse builds those crossings from COURSE below.
##
## It hugs the cliff the vista draws (CliffVista.height_at) and puts its own
## sculpted rock face in front of it, so up close the climb has real rock,
## carved ledges, rope rails and lamps on the landings.
## The final leg tops out level with the plateau at `arrival`.
##
## Coordinates are global. The cliff edge is the plane z = cliff_z; "d" below
## is the distance out from it (+Z, over the drop). A place on the road is a
## leg i and s, the metres walked along it.

const ROAD_SHADER := preload("res://scenes/intro/materials/climb_road.gdshader")
const Wayside := preload("res://scripts/intro/climb_wayside.gd")
const TimberBag := preload("res://scripts/intro/timber_bag.gd")
const Screen := preload("res://scripts/intro/climb_screen.gd")

@export var legs := 7
@export var rise := 110.0 / 7.0          # metres climbed per leg
@export var leg_length := 84.0
@export var lane_width := 3.2
@export var lane_shift := 4.2     # how far out a leg starts after a hairpin
@export var cliff_z := 40.0
@export var rock_seed := 4242
## The sculpted rock covers the whole cliff under the plateau, x = -span..span.
@export var rock_half_span := 282.0

## Where the trail reaches the plateau (global). Set before adding to the tree.
var arrival := Vector3(-100, 0, 38)
var vista: Node = null            # CliffVista, optional

## Filled by build(): [{pos: Vector3, yaw: float}] one per leg start.
var checkpoints: Array = []
var start_point: Vector3
var start_yaw: float
var top_point: Vector3

## What lies between the ledges, leg by leg, in the order you meet it.
##   kind   "bridge" (rope), "walk" (planks on struts), "stones", "log"
##   gaps   boards missing: [metres from the start, metres wide]. A jump at
##          walking pace carries about 4.6 m, at a run over 8 m.
##   loose  boards that give way half a second after you step on them
##   bare   the side with no rope: 1 the drop, -1 the rock
##   mid    a pillar stands in the middle of the hole
##   (stones: as many pillars as the distance needs)
## Every number was checked by tests/climb_course_test.gd: run it after a change.
const COURSE := [
	[{"kind": "walk", "gaps": [[6.0, 2.4]]},
		{"kind": "bridge", "gaps": [[6.5, 3.0]]},
		{"kind": "stones"}],
	[{"kind": "bridge", "gaps": [[2.8, 3.0], [8.0, 2.8]]},
		{"kind": "stones"},
		{"kind": "walk", "gaps": [[2.4, 3.2], [7.6, 3.0]]}],
	[{"kind": "bridge", "gaps": [[5.0, 3.4]], "bare": 1},
		{"kind": "bridge", "gaps": [[3.0, 3.2], [11.4, 3.0]], "loose": [[7.4, 2.6]]},
		{"kind": "stones"}],
	[{"kind": "bridge", "gaps": [[3.0, 3.2], [8.8, 3.6]]},
		{"kind": "stones"},
		{"kind": "log"}],
	[{"kind": "bridge", "gaps": [[7.6, 3.2]], "loose": [[3.0, 2.6]], "bare": -1},
		{"kind": "bridge", "gaps": [[4.9, 8.8]], "mid": true},
		{"kind": "walk", "gaps": [[8.4, 3.2]], "loose": [[1.6, 2.6], [5.0, 2.4]]}],
	[{"kind": "bridge", "gaps": [[3.4, 3.4]], "loose": [[8.0, 2.4]]},
		{"kind": "bridge", "gaps": [[6.0, 3.2], [15.0, 3.6], [27.6, 3.4], [37.0, 3.4]], "loose": [[10.8, 2.8], [22.4, 2.8], [32.6, 2.8]], "bare": 1}],
	[{"kind": "bridge", "gaps": [[3.0, 3.4], [9.0, 3.6]], "bare": 1},
		{"kind": "stones"},
		{"kind": "walk", "gaps": [[2.8, 3.2]], "loose": [[7.4, 2.6]]}],
]
const RIB_SPACING := 28.0
const RIB_OUT := 6.5          # how far the ribs stand out from the face
const LEDGE_HALF := 5.5
const END_LEDGE := 9.0        # flat road at each end of a leg

var _legs: Array = []             # [{x0, dir, y0, y1, shift_at_start: bool}]
var _x_lo: float
var _x_hi: float
var _y0: float
var _noise := FastNoiseLite.new()
var _noise2 := FastNoiseLite.new()
var _noise3 := FastNoiseLite.new()
## Scenery anchors (set in _layout): the spring falls beside the trail, the
## town stream's falls (TownBuilder puts its lip at x = +140) and the warden
## statue carved into the cliff past the bottom camp.
var falls_x := 0.0
var falls_top := -34.0
var town_falls_x := 140.0
var statue_x := 0.0
var statue_base := 0.0
var _vd_grid: PackedFloat32Array
var _vd_x0: float
var _vd_y0: float
var _vd_nx: int
var _vd_ny: int
const VD_STEP := 4.0
const LANDING_DEPTH := 8.0
## How far out from cliff_z the middle of the Warden stands.
const NICHE_FOOT := 12.0
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

## Builds over several frames while a loading screen is up (see load_pace.gd).
signal built
var is_built := false

var _walk_faces := PackedVector3Array()   # collision triangles
var _plank_faces := PackedVector3Array()  # the timbered stretches, which sound hollow
var _wall_faces := PackedVector3Array()
## Filled by _layout(), per leg: [[s from, s to]] and COURSE entries with "s0", "s1".
var ledges: Array = []
var crossings: Array = []
## Where a fall puts you back: [{"u", "pos", "yaw"}], u = leg * leg_length + s.
var safe_spots: Array = []
var course: ClimbCourse
var wayside: Wayside


## The cliff's everyday face (Reach, "TownCliff") would stand in front of the road: it is away while the climb is here.
func _enter_tree() -> void:
	add_to_group(&"climb_trail")
	get_tree().call_group(&"town_cliff", "hide")


func _exit_tree() -> void:
	remove_from_group(&"climb_trail")
	get_tree().call_group(&"town_cliff", "show")


func _ready() -> void:
	await build()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_open_rail_gap()


func build() -> void:
	_noise.seed = rock_seed
	_noise.frequency = 0.05
	_noise.fractal_octaves = 4
	_noise2.seed = rock_seed + 1
	_noise2.noise_type = FastNoiseLite.TYPE_CELLULAR
	_noise2.frequency = 0.09
	_noise3.seed = rock_seed + 2
	_noise3.frequency = 0.02
	_layout()
	await _build_vista_grid()
	ClimbScenery.wet(Vector2(falls_x, falls_top), town_falls_x)
	_place_points()
	await Pace.rest("climb: layout")
	await _build_rock_face()
	await Pace.rest("climb: rock face")
	await _build_lanes()
	await Pace.rest("climb: lanes")
	await _build_props()
	await Pace.rest("climb: props")
	var scenery := ClimbScenery.new()   # held here while it builds over several frames
	await scenery.build(self)
	_build_collision()
	await Pace.rest("climb: collision")
	var screen := Screen.new()
	screen.name = "Screen"
	screen.edge_z = cliff_z
	add_child(screen)
	await screen.scan(get_parent(), [self, vista, get_parent().get_node_or_null("Player")])
	is_built = true
	built.emit()
	_below.clear()
	for n: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if n.visible and not course.hazards.is_ancestor_of(n) and (n.global_transform * n.get_aabb()).end.y < arrival.y - 3.0:
			_below.append(n)
		elif n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			_brink.append(n)
	var look := Timer.new()
	look.wait_time = 0.3
	look.timeout.connect(_rest_from_town)
	add_child(look)
	look.start()


## Whoever stands well inside the town cannot see down the cliff: until they come back to its edge,
## nothing below it is drawn, nor cast into the town's shadows.
var _below: Array[GeometryInstance3D] = []
var _brink: Array[GeometryInstance3D] = []      # what stands up over the edge: seen from the town, but casting nothing there
var _resting := false

func _rest_from_town() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var inland := cliff_z - cam.global_position.z
	var high := cam.global_position.y - arrival.y
	var rest := high > -1.0 and inland > 14.0 and high < inland * (0.14 if _resting else 0.12)
	if rest == _resting:
		return
	_resting = rest
	for n in _below:
		if is_instance_valid(n):
			n.visible = not rest
	for n in _brink:
		if is_instance_valid(n):
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if rest else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# ------------------------------------------------------------------ layout

func _layout() -> void:
	var last_dir := 1.0 if arrival.x - leg_length > -245.0 else -1.0
	# The top leg runs a little past the arrival so the way in is centred on it.
	var ax := arrival.x + last_dir * 2.5
	var x_far := ax - last_dir * leg_length
	_x_lo = minf(ax, x_far)
	_x_hi = maxf(ax, x_far)
	_y0 = arrival.y - legs * rise
	_legs.clear()
	for i in legs:
		var dir := last_dir * (1.0 if (legs - 1 - i) % 2 == 0 else -1.0)
		_legs.append({
			"x0": _x_lo if dir > 0 else _x_hi,
			"dir": dir,
			"y0": _y0 + i * rise,
			"y1": _y0 + (i + 1) * rise,
			"hairpin_start": i > 0,
		})
	# The spring comes down between the middle ribs, across the lower legs.
	falls_x = _x_lo + RIB_SPACING * 1.5
	ledges.clear()
	crossings.clear()
	for i in legs:
		var L: Dictionary = _legs[i]
		var parts := [[0.0, END_LEDGE]]
		for k in ([1, 2] if L["dir"] > 0.0 else [2, 1]):
			var sc: float = RIB_SPACING * k if L["dir"] > 0.0 else leg_length - RIB_SPACING * k
			var yl := lane_y(i, sc)
			if _rib_there(k, yl) < 0.5:
				continue
			sc = (_rib_x(k, yl) - L["x0"]) * L["dir"]
			parts.append([sc - LEDGE_HALF, sc + LEDGE_HALF])
		parts.append([leg_length - END_LEDGE, leg_length])
		ledges.append(parts)
		var between: Array = []
		for k in parts.size() - 1:
			var c: Dictionary = (COURSE[i % COURSE.size()][k] as Dictionary).duplicate(true)
			c["s0"] = parts[k][1]
			c["s1"] = parts[k + 1][0]
			between.append(c)
		crossings.append(between)
	statue_x = (_x_lo - 40.0) if last_dir > 0 else (_x_hi + 40.0)
	statue_base = _y0 - 6.0


## Start point and checkpoints (needs the vista grid).
func _place_points() -> void:
	checkpoints.clear()
	var dir0: float = _legs[0]["dir"]
	start_point = Vector3(_legs[0]["x0"] - dir0 * 9.0, _y0 + 0.2, 0)
	start_point.z = cliff_z + face_d(start_point.x, _y0) + 3.0
	start_yaw = -PI / 2 if dir0 > 0 else PI / 2   # Adventurer faces -Z at yaw 0
	for i in legs:
		var L: Dictionary = _legs[i]
		var x: float = L["x0"] + L["dir"] * 2.0
		checkpoints.append({"pos": Vector3(x, L["y0"] + 0.3, cliff_z + lane_mid_d(i, 2.0)), "yaw": -PI / 2 * L["dir"]})
	safe_spots = [{"u": -100.0, "pos": start_point, "yaw": start_yaw}]
	for i in legs:
		for part: Array in ledges[i]:
			# far enough along to see the crossing, far enough back to run at it
			var s: float = clampf(part[1] - 4.5, part[0] + 1.0, part[1])
			safe_spots.append({"u": i * leg_length + part[0], "pos": road(i, s) + Vector3(0, 0.25, 0), "yaw": -PI / 2 * _legs[i]["dir"]})
	top_point = Vector3(arrival.x, arrival.y, cliff_z - 2.0)


## Height of leg i at distance s along it: flat 4 m at each end, eased between.
func lane_y(i: int, s: float) -> float:
	var L: Dictionary = _legs[i]
	var t := clampf((s - 4.0) / (leg_length - 8.0), 0.0, 1.0)
	var f := lerpf(t, t * t * (3.0 - 2.0 * t), 0.5)
	return lerpf(L["y0"], L["y1"], f)


func lane_extra(i: int, s: float) -> float:
	if not _legs[i]["hairpin_start"]:
		return 0.0
	return lane_shift * (1.0 - smoothstep(16.0, 34.0, s))


func lane_x(i: int, s: float) -> float:
	return _legs[i]["x0"] + _legs[i]["dir"] * s


func lane_inner_d(i: int, s: float) -> float:
	var y := lane_y(i, s)
	# past the hairpin the road is back on rock: wider there, not off the wall
	return face_d(lane_x(i, s), y) - 0.3 + (lane_extra(i, s) if s < 18.0 else 0.0)


func lane_outer_d(i: int, s: float) -> float:
	var ragged := _noise.get_noise_2d(lane_x(i, s) * 7.0, i * 90.0) * 0.5
	return face_d(lane_x(i, s), lane_y(i, s)) - 0.3 + lane_extra(i, s) + lane_width + 0.3 + ragged


func lane_mid_d(i: int, s: float) -> float:
	return face_d(lane_x(i, s), lane_y(i, s)) - 0.15 + lane_extra(i, s) + lane_width * 0.5


## The crossing at s, or an empty dictionary on a ledge.
func crossing_at(i: int, s: float) -> Dictionary:
	for c: Dictionary in crossings[i]:
		if s > c["s0"] and s < c["s1"]:
			return c
	return {}


## The middle of the road (the deck, on a crossing).
func road(i: int, s: float) -> Vector3:
	var c := crossing_at(i, s)
	if c.is_empty():
		return Vector3(lane_x(i, s), lane_y(i, s), cliff_z + lane_mid_d(i, s))
	var t: float = (s - c["s0"]) / (c["s1"] - c["s0"])
	if not c.has("a"):      # asked for thousands of times while the rock is shaped
		c["a"] = Vector3(lane_x(i, c["s0"]), lane_y(i, c["s0"]), cliff_z + lane_mid_d(i, c["s0"]))
		c["b"] = Vector3(lane_x(i, c["s1"]), lane_y(i, c["s1"]), cliff_z + lane_mid_d(i, c["s1"]))
	var a: Vector3 = c["a"]
	var b: Vector3 = c["b"]
	return a.lerp(b, t) + Vector3(0, -sag_of(c) * 4.0 * t * (1.0 - t), 0)


static func sag_of(c: Dictionary) -> float:
	return (c["s1"] - c["s0"]) * (0.045 if c["kind"] == "bridge" else 0.0)


## Which leg a point stands on or hangs over, and how far along: (leg, s).
func locate(p: Vector3) -> Vector2:
	var best := Vector2(0, 0)
	var err := INF
	for i in legs:
		var s: float = (p.x - _legs[i]["x0"]) * _legs[i]["dir"]
		if s < (-18.0 if i == 0 else -6.0) or s > leg_length + 6.0:
			continue
		var q := road(i, clampf(s, 0.0, leg_length))
		# side by side at the hairpins: there the distance out decides
		var e := absf(p.y - q.y) + absf(p.z - q.z) * 0.35
		if e < err:
			err = e
			best = Vector2(i, s)
	return best


## The last ledge at or before a point of the road.
func safe_spot(at: Vector2) -> Dictionary:
	var u := at.x * leg_length + at.y
	var out: Dictionary = safe_spots[0]
	for spot: Dictionary in safe_spots:
		if spot["u"] <= u + 0.5:
			out = spot
	return out


# ------------------------------------------------------------- the cliff

## Where the vista's cliff surface is at (x, y), as distance out from cliff_z.
func vista_d(x: float, y: float) -> float:
	var gx := (x - _vd_x0) / VD_STEP
	var gy := (y - _vd_y0) / VD_STEP
	var ix := clampi(int(floor(gx)), 0, _vd_nx - 2)
	var iy := clampi(int(floor(gy)), 0, _vd_ny - 2)
	var fx := clampf(gx - ix, 0.0, 1.0)
	var fy := clampf(gy - iy, 0.0, 1.0)
	var a := _vd_grid[iy * _vd_nx + ix]
	var b := _vd_grid[iy * _vd_nx + ix + 1]
	var c := _vd_grid[(iy + 1) * _vd_nx + ix]
	var d := _vd_grid[(iy + 1) * _vd_nx + ix + 1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


func _vista_d_exact(x: float, y: float) -> float:
	if y >= -2.0:
		return 0.0
	if vista == null or not vista.has_method("height_at"):
		return pow(-y / 340.0, 1.0 / 0.55) * 95.0
	var lo := 0.0
	var hi := 160.0
	for _k in 16:
		var mid := (lo + hi) * 0.5
		if vista.height_at(x, mid) > y:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


func _build_vista_grid() -> void:
	_vd_x0 = -rock_half_span - 8.0
	_vd_y0 = _y0 - 75.0
	_vd_nx = int((rock_half_span + 8.0 - _vd_x0) / VD_STEP) + 2
	_vd_ny = int((arrival.y + 4.0 - _vd_y0) / VD_STEP) + 2
	_vd_grid.resize(_vd_nx * _vd_ny)
	for iy in _vd_ny:
		for ix in _vd_nx:
			_vd_grid[iy * _vd_nx + ix] = _vista_d_exact(_vd_x0 + ix * VD_STEP, _vd_y0 + iy * VD_STEP)
		await Pace.rest("climb: vista grid row")


## How far our rock stands proud of the vista cliff. Strata come from
## stretching the noise along x.
func _rock_off(x: float, y: float) -> float:
	var n := _noise.get_noise_2d(x * 0.55, y * 1.6) * 0.5 + 0.5
	var c := _noise2.get_noise_2d(x, y * 1.3) * 0.5 + 0.5
	# steadier where the ledges run, or its bulges hide what comes next
	var steady := 0.65 * smoothstep(_x_lo - 26.0, _x_lo - 8.0, x) * smoothstep(_x_hi + 26.0, _x_hi + 8.0, x)
	n = lerpf(n, 0.5, steady)
	c = lerpf(c, 0.5, steady)
	var off := 1.6 + 3.4 * n + 0.9 * c
	var edge := rock_half_span - absf(x)
	var taper := smoothstep(0.0, 25.0, edge) * smoothstep(_y0 - 68.0, _y0 - 40.0, y)
	var top := 1.0 - smoothstep(-7.0, -0.5, y - arrival.y)
	return lerpf(-1.5, off, taper) * top


func face_d(x: float, y: float) -> float:
	return vista_d(x, y) + _rock_off(x, y) + _ribs(x, y)


## Four ribs of rock carry the ledges (0 and 3 under the hairpins). The middle
## two wander a little on their way up, and one of them has broken off near the
## top: the longest bridge hangs there.
func _rib_x(k: int, y: float) -> float:
	var wander := 2.2 * sin(y * 0.11 + k * 2.1) if k == 1 or k == 2 else 0.0
	return _x_lo + RIB_SPACING * k + wander


func _rib_there(k: int, y: float) -> float:
	if k != 1:
		return 1.0
	return maxf(smoothstep(-31.0, -35.0, y - arrival.y), smoothstep(-16.0, -13.0, y - arrival.y))


func _ribs(x: float, y: float) -> float:
	if x < _x_lo - 36.0 or x > _x_hi + 36.0:
		return 0.0
	var m := 0.0
	for k in 4:
		var off := x - _rib_x(k, y)
		var w := 6.5
		var fade := 4.0
		if k == 0 or k == 3:      # the hairpins stand on these
			w = 9.5
			if (off < 0.0) == (k == 0):
				w = 17.0 + 2.5 * _noise.get_noise_2d(y * 1.3, k * 50.0)
				fade = 14.0
		m = maxf(m, smoothstep(w + fade, w, absf(off)) * _rib_there(k, y))
	return m * RIB_OUT * smoothstep(_y0 - 68.0, _y0 - 30.0, y) * (1.0 - smoothstep(-20.0, -3.0, y - arrival.y))


## Relief on top of the base face: vertical fluting, and strata that step
## back in shelves every few metres (moss and grass grow on them). Zero near
## the trail so the lanes keep their shape.
func rock_detail(x: float, y: float) -> float:
	var ridge := 1.0 - absf(_noise3.get_noise_2d(x * 2.2, y * 0.35))
	var flute := pow(ridge, 3.0) * 2.4
	var period := 7.5 + _noise3.get_noise_2d(x * 0.3, 900.0) * 3.5
	var t := (y + _noise.get_noise_2d(x * 0.4, 7.0) * 4.0 + _noise3.get_noise_2d(x * 1.5, y * 0.2) * 1.5) / period
	var s: float = t - floor(t)
	var amp := 0.5 + 1.4 * (_noise2.get_noise_2d(x * 0.3, floor(t) * 17.0) * 0.5 + 0.5)
	var shelf := smoothstep(0.0, 0.75, s) * (1.0 - smoothstep(0.86, 1.0, s)) * amp
	var buttress := maxf(0.0, _noise.get_noise_2d(x * 0.35, 300.0)) * 4.0
	var edge := rock_half_span - absf(x)
	var taper := smoothstep(0.0, 25.0, edge) * smoothstep(_y0 - 68.0, _y0 - 40.0, y)
	var top := 1.0 - smoothstep(-9.0, -1.5, y - arrival.y)
	# the road runs close by here: calmer rock, so nothing leans into the bridges
	var calm := 1.0 - 0.7 * smoothstep(_x_lo - 34.0, _x_lo - 20.0, x) * smoothstep(_x_hi + 34.0, _x_hi + 20.0, x)
	return (flute + shelf + buttress) * taper * top * calm * (1.0 - _trail_near(x, y))


## 1 on and around the trail (lanes, landings, headroom above them), 0 clear of it.
func _trail_near(x: float, y: float) -> float:
	if x < _x_lo - 30.0 or x > _x_hi + 30.0:
		return 0.0
	var m := 0.0
	for i in legs:
		var L: Dictionary = _legs[i]
		var s: float = (x - L["x0"]) * L["dir"]
		var lo := -20.0 if i == 0 else -9.0
		if s < lo or s > leg_length + 12.0:
			continue
		if y < L["y0"] - 4.0 or y > L["y1"] + 7.0:
			continue
		var yl := lane_y(i, clampf(s, 0.0, leg_length))
		var ky := smoothstep(yl - 4.0, yl - 1.5, y) * smoothstep(yl + 7.0, yl + 4.5, y)
		var kx := smoothstep(lo, lo + 4.0, s) * smoothstep(leg_length + 12.0, leg_length + 8.0, s)
		m = maxf(m, ky * kx)
	return m


## The rock face, carved back wherever a lane or landing passes. Returns
## (distance out from cliff_z, how sheltered the spot is 0..1).
func _rock_info(x: float, y: float) -> Vector2:
	var base := face_d(x, y)
	var det := rock_detail(x, y)
	var d := base + det
	var shelter := clampf(0.55 - det * 0.25, 0.0, 1.0) * 0.6
	if x >= _x_lo - 30.0 and x <= _x_hi + 30.0:
		for i in legs:
			var L: Dictionary = _legs[i]
			if y < L["y0"] - 12.0 or y > L["y1"] + 5.0:
				continue
			var s: float = (x - L["x0"]) * L["dir"]
			if s < (-16.0 if i == 0 else -5.0) or s > leg_length + 5.0:
				continue
			var sc := clampf(s, 0.0, leg_length)
			var yl := lane_y(i, sc)
			var c := crossing_at(i, sc)
			if not c.is_empty():
				# Nothing but air behind and under a crossing.
				var way := road(i, sc)
				if y > way.y - 4.0 and y < way.y + 4.0:
					var room := smoothstep(way.y - 4.0, way.y - 2.0, y) * smoothstep(way.y + 4.0, way.y + 3.0, y)
					room *= smoothstep(0.0, 2.0, minf(sc - c["s0"], c["s1"] - sc))
					d = lerpf(d, minf(d, maxf(way.z - cliff_z - 2.6, vista_d(x, y) + 0.3)), room)
				continue
			if y > yl + 4.2:
				continue
			if y < yl - 1.4:
				# A shoulder of rock under the ledge, so it does not hang in the air.
				var landing := (i == 0 and s < 0.0) or (s > leg_length and i < legs - 1)
				if s < 0.0 and i > 0:
					continue
				var deep := 10.5
				if i > 0 and s < 40.0:   # the leg below runs close under here
					deep = clampf(yl - lane_y(i - 1, clampf(leg_length - s, 0.0, leg_length)) - 5.0, 0.0, 10.5)
					if s < 18.0:
						continue
				# where the road breaks off the shoulder runs out under it like a corbel, not down like an axe
				if s > 0.0 and s < leg_length:
					var off := s - 18.0 if i > 0 else s
					for cr: Dictionary in crossings[i]:
						off = minf(off, maxf(cr["s0"] - s, s - cr["s1"]))
					deep *= lerpf(0.22, 1.0, clampf(off / 7.5 + 0.35 * _noise2.get_noise_2d(x * 3.0, i * 40.0), 0.0, 1.0))
				if deep > 1.0 and y > yl - 1.4 - deep:
					var under := pow(smoothstep(yl - 1.4 - deep, yl - 1.2, y), 1.4)
					var out := face_d(x, yl) - 0.5 + (LANDING_DEPTH if landing else lane_width + 0.3 + (lane_extra(i, sc) if s >= 18.0 else 0.0))
					d = lerpf(d, maxf(d, out), under)
				continue
			var inner := face_d(x, yl) - 0.3
			var k := smoothstep(yl + 4.2, yl + 2.8, y) * smoothstep(yl - 1.4, yl - 1.0, y)
			d = lerpf(d, minf(d, inner), k)
			shelter = maxf(shelter, k * 0.75)
		# Notch at the top where the trail steps onto the plateau.
		var ex := absf(x - top_point.x)
		if y > arrival.y - 3.0 and ex < 6.0:
			d = minf(d, lerpf(-0.5, d, smoothstep(3.0, 6.0, ex)))
	# Gullies the two waterfalls have worn into the face.
	for fx in [falls_x, town_falls_x]:
		var dx := absf(x - fx)
		if dx < 9.0 and y < (falls_top + 2.0 if fx == falls_x else 0.5):
			var g := smoothstep(9.0, 3.5, dx)
			d = lerpf(d, minf(d, vista_d(x, y) + 0.4 + dx * 0.12), g)
			shelter = maxf(shelter, g * 0.9)
	# The Smugglers' Shelf hangs west of the stream's falls and behind them
	# (SecretBuilder._shelf): the rock stays back from its steps.
	if y > -18.0:
		var by := x - town_falls_x
		var room := smoothstep(-30.0, -23.0, by) * smoothstep(17.0, 13.0, by) * smoothstep(-18.0, -13.0, y)
		d = lerpf(d, minf(d, vista_d(x, y) + 0.5), room)
	# The spring's cave mouth.
	# a brow of rock stands out over it, and the water comes from under that
	var cave := Vector2((x - falls_x) * 0.85, (y - falls_top - 1.6) * 1.15).length()
	if cave < 9.0:
		var free := 1.0 - _trail_near(x, y)
		var brow := smoothstep(9.0, 4.2, cave) * smoothstep(-2.5, 1.0, y - falls_top) * free
		d = lerpf(d, maxf(d, vista_d(x, y) + 5.2 + rock_detail(x, y) * 0.5 + 0.7 * _noise2.get_noise_2d(x * 3.0, y * 3.0)), brow)
		# a hollow the water has worn, sloping in round from its rim above the lip
		var mouth := smoothstep(4.4, 3.2, cave + 0.9 * _noise2.get_noise_2d(x * 4.0, y * 4.0 + 70.0))
		mouth = maxf(mouth, smoothstep(6.4, 2.4, cave + 1.1 * _noise2.get_noise_2d(x * 4.0, y * 4.0 + 70.0)) * smoothstep(-2.0, 1.0, y - falls_top - 1.6))
		d = lerpf(d, vista_d(x, y) + 1.7, mouth)
		# and in the middle of it the dark the water comes out of
		var core := smoothstep(3.1, 1.0, cave)
		d -= 1.3 * core
		shelter = maxf(shelter, maxf(mouth * 0.55, core * 0.95))
	# The Warden's niche, cut into a buttress: the rock stands out round it to
	# where the carved arch sits, and its back wall is upright.
	var nx := x - statue_x
	var ny := y - statue_base
	if nx > -30.0 and nx < 31.0 and ny > -32.0 and ny < 74.0:
		var w := smoothstep(-30.0, -18.0, nx) * smoothstep(31.0, 28.0, nx) * smoothstep(-32.0, -8.0, ny) * smoothstep(74.0, 62.0, ny)
		d = lerpf(d, maxf(NICHE_FOOT + 7.6 - 0.068 * maxf(ny, 0.0) + rock_detail(x, y) * 0.35, vista_d(x, y) + 1.0), w)
		var arch_top := 45.5 + sqrt(maxf(0.0, 169.0 - nx * nx))
		if ny > -3.0 and ny < arch_top + 2.0 and absf(nx) < 15.0:
			var kn := smoothstep(14.6, 13.0, absf(nx)) * smoothstep(arch_top + 1.0, arch_top - 0.6, ny) * smoothstep(-3.0, -2.0, ny)
			d = lerpf(d, maxf(vista_d(x, y) + 0.8, NICHE_FOOT - 3.6), kn)
			shelter = maxf(shelter, kn * 0.75)
	return Vector2(d, shelter)


func _rock_d(x: float, y: float) -> float:
	return _rock_info(x, y).x


func _build_rock_face() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := -rock_half_span
	var x1 := rock_half_span
	var y_bot := _y0 - 70.0
	var y_top := arrival.y + 0.05
	var nx := int((x1 - x0) / 1.5) + 1
	var ny := int((y_top - y_bot) / 1.0) + 1
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	pts.resize(nx * ny)
	cols.resize(nx * ny)
	for iy in ny:
		var y := lerpf(y_bot, y_top, float(iy) / (ny - 1))
		for ix in nx:
			var x := lerpf(x0, x1, float(ix) / (nx - 1))
			var info := _rock_info(x, y)
			# cut down where the town's stream runs out over the edge
			var open := 1.0 - smoothstep(3.6, 5.6, absf(x - town_falls_x))
			var yy := minf(y, lerpf(y, TownGround.WATER_Y - 0.15, open))
			pts[iy * nx + ix] = Vector3(x, yy, cliff_z + info.x)
			cols[iy * nx + ix] = Color(info.y, 0.5 + _noise2.get_noise_2d(x * 0.2, y * 0.2) * 0.4, 0)
		await Pace.rest("climb: rock face row")
	# Indexed grid: smooth normals without generate_normals' cost.
	var nrm := PackedVector3Array()
	nrm.resize(nx * ny)
	for iy in ny:
		for ix in nx:
			var l := pts[iy * nx + maxi(ix - 1, 0)]
			var r := pts[iy * nx + mini(ix + 1, nx - 1)]
			var dn := pts[maxi(iy - 1, 0) * nx + ix]
			var up := pts[mini(iy + 1, ny - 1) * nx + ix]
			nrm[iy * nx + ix] = (up - dn).cross(r - l).normalized() * -1.0
		await Pace.rest("climb: rock face normals")
	# In pieces, so that only those in the picture (and in each shadow's) are drawn.
	const ACROSS := 47
	const UP := 48
	for by in range(0, ny - 1, UP):
		for bx in range(0, nx - 1, ACROSS):
			var w := mini(ACROSS, nx - 1 - bx) + 1
			var h := mini(UP, ny - 1 - by) + 1
			var pv := PackedVector3Array()
			var pn := PackedVector3Array()
			var pc := PackedColorArray()
			for iy in h:
				var from := (by + iy) * nx + bx
				pv.append_array(pts.slice(from, from + w))
				pn.append_array(nrm.slice(from, from + w))
				pc.append_array(cols.slice(from, from + w))
			var idx := PackedInt32Array()
			for iy in h - 1:
				for ix in w - 1:
					var a := iy * w + ix
					idx.append_array([a, a + w, a + 1, a + w, a + w + 1, a + 1])
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = pv
			arr[Mesh.ARRAY_NORMAL] = pn
			arr[Mesh.ARRAY_COLOR] = pc
			arr[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mi := MeshInstance3D.new()
			mi.name = "RockFace%d_%d" % [bx / ACROSS, by / UP]
			mi.mesh = mesh
			mi.material_override = ClimbScenery.rock_material()
			add_child(mi)
		await Pace.rest("climb: rock face pieces")


# ------------------------------------------------------------------- lanes

func _build_lanes() -> void:
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := SurfaceTool.new()
	side.begin(Mesh.PRIMITIVE_TRIANGLES)
	side.set_smooth_group(-1)         # broken stone: every face its own
	var rails: Array = []     # [[a, b, height]] collision walls
	# Railings are separate runs (polylines of post feet). Rope and handrail
	# only ever join posts of the same run, so they never cross the path.
	var runs: Array = []
	var d0: float = _legs[0]["dir"]
	# The start ledge (built first so its railing leads into leg 0's).
	var carry := _landing(top, side, rails, _legs[0]["x0"], -d0, _y0, 15.0)

	var bag := TimberBag.new()
	bag.rng.seed = rock_seed + 5
	for i in legs:
		await Pace.rest("climb: lane")
		var L: Dictionary = _legs[i]
		for q in ledges[i].size():
			var part: Array = ledges[i][q]
			var before: Dictionary = crossings[i][q - 1] if q > 0 else {}
			var after: Dictionary = crossings[i][q] if q < crossings[i].size() else {}
			var hung: bool = q == 0 and i > 0       # out past the leg below: timber
			var outer := carry
			carry = PackedVector3Array()
			var inner := PackedVector3Array()
			if _roped(before):
				outer.append(ClimbCourse.post_foot(self, i, before, false, 1.0))
			var n := int(ceil((part[1] - part[0]) / 0.6))
			var prev_in := Vector3.ZERO
			var prev_out := Vector3.ZERO
			for k in n + 1:
				var s := lerpf(part[0], part[1], float(k) / n)
				var p_in := Vector3(lane_x(i, s), lane_y(i, s), cliff_z + lane_inner_d(i, s))
				var p_out := Vector3(p_in.x, p_in.y, cliff_z + lane_outer_d(i, s))
				if k > 0:
					if hung:
						_plank_faces.append_array([prev_in, p_in, p_out, prev_in, p_out, prev_out])
					else:
						_quad(top, prev_in, p_in, p_out, prev_out, Vector3.UP, true)
						_edge(side, prev_in, p_in, p_out, prev_out)
					rails.append([prev_out + Vector3(0, 0, -0.2), p_out + Vector3(0, 0, -0.2), 1.4])
					var exit_zone := i == legs - 1 and s > leg_length - 7.0
					if not exit_zone:
						rails.append([prev_in + Vector3(0, 0, 0.2), p_in + Vector3(0, 0, 0.2), 1.4 if hung else 3.0])
				# The railing stops short where the road has broken off.
				if s > part[0] + (0.9 if q > 0 else -1.0) and s < part[1] - (0.9 if not after.is_empty() else -1.0) and (outer.is_empty() or s > part[0] + 1.0):
					outer.append(p_out + Vector3(0, 0, -0.3))
				if hung and s < part[1] - 0.9:
					inner.append(p_in + Vector3(0, 0, 0.25))
				prev_in = p_in
				prev_out = p_out
			if _roped(after):
				outer.append(ClimbCourse.post_foot(self, i, after, true, 1.0))
				if hung:
					inner.append(ClimbCourse.post_foot(self, i, after, true, -1.0))
			if hung:
				_hung_deck(bag, i, part)
			else:
				for end: float in [part[0], part[1]]:
					_cut_through(side, i, end, -L["dir"] if end == part[0] else L["dir"])
					if end > 0.1 and end < leg_length - 0.1:
						_broken_end(side, i, end, -L["dir"] if end == part[0] else L["dir"])
			# The posts at a crossing's end already stand at the corners: close the
			# rest of the edge beside them (nobody should slip off next to a bridge).
			for c: Array in [[before, false], [after, true]]:
				if _roped(c[0]):
					var foot := ClimbCourse.post_foot(self, i, c[0], c[1], 1.0)
					var at := Vector3(foot.x, foot.y, cliff_z + lane_outer_d(i, c[0]["s0"] if c[1] else c[0]["s1"]) - 0.2)
					rails.append([foot, at, 1.4])
			if inner.size() > 1:
				runs.append(inner)
			# Landing at the far end of the leg (the hairpin); its railing carries
			# on into the next leg's outer railing.
			if q == ledges[i].size() - 1 and i < legs - 1:
				runs.append(outer)
				carry = _landing(top, side, rails, L["x0"] + L["dir"] * leg_length, L["dir"], L["y1"], 4.8)
			elif outer.size() > 1:
				runs.append(outer)
	bag.commit(self, "HungDecks")
	# End cap so the top leg cannot be walked off its far end.
	var last: Dictionary = _legs[legs - 1]
	var xe: float = last["x0"] + last["dir"] * (leg_length + 0.3)
	rails.append([Vector3(xe, arrival.y, cliff_z + 0.3), Vector3(xe, arrival.y, cliff_z + 6), 1.4])

	for pair: SurfaceTool in [top, side]:
		var st: SurfaceTool = pair
		var out: Array = []
		await Pace.on_worker(func() -> void:
			st.generate_normals()
			out.append(st.commit()), "climb: lane mesh")
		var mi := MeshInstance3D.new()
		mi.mesh = out[0]
		mi.material_override = ClimbScenery.rock_material(false)
		if st == top:
			mi.material_override = ClimbScenery.land_material(ROAD_SHADER)
		add_child(mi)

	for r in rails:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var h: float = r[2]
		_wall_faces.append_array([a, b, b + Vector3.UP * h, a, b + Vector3.UP * h, a + Vector3.UP * h])
	await _build_railings(runs)
	course = ClimbCourse.new()
	await course.build(self)


static func _roped(c: Dictionary) -> bool:
	return not c.is_empty() and (c["kind"] == "bridge" or c["kind"] == "walk")


## How the broken edge falls away below a point of the rim: first out a little, then back under.
## It has come away in blocks: every metre or so another one is missing, some deep.
func _rim_mid(p: Vector3) -> Vector3:
	var gone := _block(p, 1.7)
	return Vector3(0, -0.30 - 0.55 * gone, 0.10 + 0.34 * _noise.get_noise_2d(p.x * 9.0, p.y) - 0.30 * gone)


func _rim_low(p: Vector3) -> Vector3:
	var gone := _block(p, 1.7)
	var deep := _block(p + Vector3(400, 0, 0), 2.9)
	return Vector3(0, -0.95 - 1.9 * deep * deep - 0.5 * gone, -0.35 - 1.5 * absf(_noise.get_noise_2d(p.x * 6.0, p.y)) - 0.7 * (1.0 - deep))


## 0..1, the same over one block of stone about `wide` metres long, another over the next.
static func _block(p: Vector3, wide: float) -> float:
	var at := p.x / wide + p.y * 0.37 + 0.3 * sin(p.x * 1.1)
	var k := floorf(at)
	var a := fposmod(sin(k * 91.7) * 4371.3, 1.0)
	var b := fposmod(sin((k + 1.0) * 91.7) * 4371.3, 1.0)
	return lerpf(a, b, smoothstep(0.82, 1.0, at - k))


## The closed end of a landing: broken off, falling back under itself. `inner` and `outer` are its
## corners on top, `dir` the way it faces.
func _ragged_end(side: SurfaceTool, inner: Vector3, outer: Vector3, dir: float) -> void:
	var n := 9
	var rows: Array = []
	for r in 4:
		var row := PackedVector3Array()
		for k in n + 1:
			var p := inner.lerp(outer, float(k) / n)
			var gone := _block(Vector3(p.z, p.y, 0), 1.6)
			var out: float = 0.0 if r == 0 else [0.0, 0.30 - 0.35 * gone, -0.25 - 0.6 * gone, -1.7][r] + _noise.get_noise_2d(p.z * 13.0 + r * 31.0, p.y) * 0.5
			row.append(p + Vector3(dir * out, -[0.0, 0.30 + 0.4 * gone, 1.2 + 0.9 * gone, 2.6][r], 0))
		rows.append(row)
	for r in 3:
		for k in n:
			_quad(side, rows[r][k], rows[r][k + 1], rows[r + 1][k + 1], rows[r + 1][k], Vector3(dir, 0.1, 0))
	for k in n:
		_quad(side, rows[3][k], rows[3][k + 1], rows[3][k + 1] - Vector3(dir * 3.0, 0, 0), rows[3][k] - Vector3(dir * 3.0, 0, 0), Vector3.DOWN)


## The broken outer edge and the underside of a ledge.
func _edge(side: SurfaceTool, a_in: Vector3, b_in: Vector3, b_out: Vector3, a_out: Vector3) -> void:
	var da := _rim_mid(a_out)
	var db := _rim_mid(b_out)
	_quad(side, a_out, b_out, b_out + db, a_out + da, Vector3.BACK)
	var ea := _rim_low(a_out)
	var eb := _rim_low(b_out)
	_quad(side, a_out + da, b_out + db, b_out + eb, a_out + ea, Vector3.BACK)
	# underneath it has come away in lumps
	var pa := a_out + ea
	var pb := b_out + eb
	for k in range(1, 5):
		var f := k / 4.0
		var na := _under(a_in, a_out + ea, f)
		var nb := _under(b_in, b_out + eb, f)
		_quad(side, na, nb, pb, pa, Vector3.DOWN)
		pa = na
		pb = nb


func _under(p_in: Vector3, low: Vector3, f: float) -> Vector3:
	var p := low.lerp(p_in + Vector3.DOWN * 1.9, f)
	return p + Vector3(0, (0.55 - 1.25 * _block(Vector3(p.x, floorf(f * 4.0) * 9.0, 0), 1.3)) * sin(PI * f), 0)


## The rock of a ledge in section, behind its ragged end: without it one looks in under the road from the side.
func _cut_through(side: SurfaceTool, i: int, s: float, dir: float) -> void:
	var top := Vector3(lane_x(i, s), lane_y(i, s), cliff_z + lane_inner_d(i, s))
	var rim := Vector3(top.x, top.y, cliff_z + lane_outer_d(i, s))
	var low := _rim_low(rim)
	var under := top + Vector3.DOWN * 1.9
	_quad(side, top, rim, rim + _rim_mid(rim), under, Vector3(dir, 0, 0))
	_tri(side, under, rim + _rim_mid(rim), rim + low, Vector3(dir, 0, 0))


## Where the road broke off: a ragged face across its end, falling back under it.
func _broken_end(side: SurfaceTool, i: int, s: float, dir: float) -> void:
	var y := lane_y(i, s)
	var d0 := lane_inner_d(i, s)
	var d1 := lane_outer_d(i, s)
	var n := 6
	var rows: Array = []
	for r in 4:
		var row := PackedVector3Array()
		for k in n + 1:
			# the lower, the further back from the rim as well, so that its outer side is no flat cheek
			var d := lerpf(d0, d1 - [0.0, 0.05, 0.75, 1.7][r] * (0.75 + 0.5 * _block(Vector3(s, y + r * 7.0, 0), 1.0)), float(k) / n)
			var out: float = 0.0 if r == 0 else [0.0, 0.35, -0.2, -1.6][r] + _noise.get_noise_2d(d * 14.0 + r * 31.0, y * 3.0) * 0.6
			row.append(Vector3(lane_x(i, s) + dir * out, y - [0.0, 0.35, 0.95, 1.55][r], cliff_z + d))
		rows.append(row)
	for r in 3:
		for k in n:
			_quad(side, rows[r][k], rows[r][k + 1], rows[r + 1][k + 1], rows[r + 1][k], Vector3(dir, 0.1, 0))
	# It hangs lower than the road's underside: its back runs up into that, and its outer side is closed.
	var back := PackedVector3Array()
	var into: float = s - dir * float(_legs[i]["dir"]) * 2.6
	for k in n + 1:
		back.append(Vector3(lane_x(i, into), lane_y(i, into) - 1.3, cliff_z + lerpf(d0, minf(d1, lane_outer_d(i, into)) - 1.9, float(k) / n)))
	for k in n:
		_quad(side, rows[3][k], rows[3][k + 1], back[k + 1], back[k], Vector3(-dir, -1, 0))
	for c: Array in [[rows[0][n], rows[1][n], rows[2][n]], [rows[0][n], rows[2][n], rows[3][n]], [rows[0][n], rows[3][n], back[n]]]:
		_tri(side, c[0], c[1], c[2], Vector3.BACK)


## The first metres of a leg stand out past the leg below on beams.
func _hung_deck(bag: TimberBag, i: int, part: Array) -> void:
	var s: float = part[0] - 0.3
	var up := Vector3.UP
	while s < part[1] + 0.05:
		var w := bag.rng.randf_range(0.26, 0.38)
		var a := Vector3(lane_x(i, s), lane_y(i, s), cliff_z + lane_inner_d(i, s) - 0.1)
		var b := Vector3(a.x, a.y, cliff_z + lane_outer_d(i, s))
		bag.plank((a + b) * 0.5 + up * 0.03, (b - a).normalized().rotated(up, bag.rng.randf_range(-0.03, 0.03)), up,
			Vector3(a.distance_to(b), 0.07, w), ClimbCourse.wood(bag.rng))
		s += w + 0.03
	for f: float in [0.15, 0.85]:
		var ends: Array = []
		for e: float in [part[0] - 0.4, part[1] + 0.3]:
			ends.append(Vector3(lane_x(i, e), lane_y(i, e) - 0.2, cliff_z + lerpf(lane_inner_d(i, e), lane_outer_d(i, e), f)))
		bag.pole(ends[0], ends[1], 0.13, Color(0.34, 0.25, 0.17))
	# short legs down to the ledge below, longer ones where it falls away
	for k in 3:
		var e: float = lerpf(part[0] + 1.0, part[1] - 0.5, k / 2.0)
		var out := lane_outer_d(i, e) - 0.5
		var head := Vector3(lane_x(i, e), lane_y(i, e) - 0.2, cliff_z + out)
		bag.pole(Vector3(head.x, head.y - 5.0, cliff_z + face_d(head.x, head.y - 5.0) + 0.4), head, 0.15, Color(0.36, 0.27, 0.19))


## How deep a landing is at x: what is left of it, never cut straight.
func _landing_out(x: float, y: float) -> float:
	return LANDING_DEPTH - 0.5 + 0.8 * _noise.get_noise_2d(x * 5.0, y * 3.0) - 0.5 * _block(Vector3(x, y, 0), 2.6)


## A flat ledge past the end of a leg. dir points the way the leg was going.
## Returns its railing run: from the rock at the closed end, out and round
## the outer edge, back toward where the next leg leaves.
func _landing(top: SurfaceTool, side: SurfaceTool, rails: Array, x_end: float, dir: float, y: float, length: float) -> PackedVector3Array:
	var xa := x_end - dir * 0.5
	var xb := x_end + dir * length
	var n := maxi(2, int(length / 0.6))
	var prev_in := Vector3.ZERO
	var prev_out := Vector3.ZERO
	var edge := PackedVector3Array()
	for k in n + 1:
		var x := lerpf(xa, xb, float(k) / n)
		var din := face_d(x, y) - 0.3
		var p_in := Vector3(x, y, cliff_z + din)
		var depth := _landing_out(x, y)
		var p_out := Vector3(x, y, cliff_z + din + depth)
		if k > 0:
			_quad(top, prev_in, p_in, p_out, prev_out, Vector3.UP, true)
			_edge(side, prev_in, p_in, p_out, prev_out)
			rails.append([prev_out + Vector3(0, 0, -0.15), p_out + Vector3(0, 0, -0.15), 1.4])
			rails.append([prev_in + Vector3(0, 0, 0.2), p_in + Vector3(0, 0, 0.2), 3.0])
		edge.append(p_out + Vector3(0, 0, -0.25))
		prev_in = p_in
		prev_out = p_out
	# The end toward the leg, which is thinner than this ledge.
	var a_in := Vector3(xa, y, cliff_z + face_d(xa, y) - 0.3)
	var a_out := a_in + Vector3(0, 0, _landing_out(xa, y))
	_ragged_end(side, a_in, a_out, -dir)
	# Closed end.
	_ragged_end(side, prev_in, prev_out, dir)
	rails.append([prev_in, prev_out, 1.4])
	var run := PackedVector3Array()
	run.append(prev_in + Vector3(-dir * 0.25, 0, 0.35))
	for k in range(edge.size() - 1, -1, -1):
		var e := edge[k]
		if k == edge.size() - 1:
			e += Vector3(-dir * 0.25, 0, 0)
		run.append(e)
	return run


## Crooked posts with a hand-worn rail lashed to them, a sagging hemp rope
## below it, and now and then a small lantern on a hook.
func _build_railings(runs: Array) -> void:
	var bag := TimberBag.new()
	bag.rng.seed = rock_seed + 11
	var iron := SurfaceTool.new()
	iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lamps := TownMesh.new()
	var rng := bag.rng
	var count := 0
	for run in runs:
		await Pace.rest("climb: railing")
		if bag.v.size() > 9000:      # in stretches, so that only those in the picture are drawn
			bag.commit(self, "Railings")
			bag = TimberBag.new()
			bag.rng = rng
		var posts := _resample(run, 2.6)
		var prev_top := Vector3.ZERO
		var prev_foot := Vector3.ZERO
		for j in posts.size():
			var foot: Vector3 = posts[j]
			var tp := foot + Vector3(rng.randf_range(-0.06, 0.06), rng.randf_range(1.1, 1.24), rng.randf_range(-0.04, 0.08))
			bag.pole(foot + Vector3(0, -0.3, 0), tp + Vector3(0, 0.06, 0), 0.085, ClimbCourse.wood(rng, 0.75))
			bag.lash(tp + Vector3(0, -0.07, 0), Vector3.UP, 0.085, ClimbCourse.ROPE)
			if j > 0:
				bag.pole(prev_top + Vector3(0, -0.06, 0), tp + Vector3(0, -0.06, 0), 0.052, ClimbCourse.wood(rng, 0.9))
				bag.rope(prev_foot + Vector3(0, 0.62, 0), foot + Vector3(0, 0.62, 0), 0.14, 0.022, ClimbCourse.ROPE)
			count += 1
			if count % 9 == 4 and j > 0:
				_lantern(iron, lamps, tp)
			prev_top = tp
			prev_foot = foot
	bag.commit(self, "Railings")
	iron.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Hooks"
	mi.mesh = iron.commit()
	mi.material_override = ArtStyle.toon(Color(0.2, 0.19, 0.2), {"specular_strength": 0.4})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	lamps.commit(self, "RailLanterns", false)


## Even spacing along a polyline, keeping the sharp corners as posts.
func _resample(run: PackedVector3Array, spacing: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	if run.size() < 2:
		return out
	var pieces: Array = []
	var cur := PackedVector3Array([run[0]])
	for k in range(1, run.size()):
		cur.append(run[k])
		if k < run.size() - 1:
			var d0: Vector2 = Vector2(run[k].x - run[k - 1].x, run[k].z - run[k - 1].z).normalized()
			var d1: Vector2 = Vector2(run[k + 1].x - run[k].x, run[k + 1].z - run[k].z).normalized()
			if d0.dot(d1) < 0.8:
				pieces.append(cur)
				cur = PackedVector3Array([run[k]])
	pieces.append(cur)
	for piece in pieces:
		var total := 0.0
		for k in range(1, piece.size()):
			total += piece[k].distance_to(piece[k - 1])
		var n := maxi(1, int(round(total / spacing)))
		var seg := 0
		var acc := 0.0
		for j in n + 1:
			if j == 0 and out.size() > 0:
				continue
			var want := total * j / n
			while seg < piece.size() - 2 and acc + piece[seg + 1].distance_to(piece[seg]) < want:
				acc += piece[seg + 1].distance_to(piece[seg])
				seg += 1
			var l: float = piece[seg + 1].distance_to(piece[seg])
			out.append(piece[seg].lerp(piece[seg + 1], clampf((want - acc) / maxf(l, 0.001), 0.0, 1.0)))
	return out


func _lantern(iron: SurfaceTool, lamps: TownMesh, tp: Vector3) -> void:
	var hook := tp + Vector3(0, 0.05, 0.32)
	_beam(iron, tp + Vector3(0, 0.05, 0), hook, 0.035)
	TownFurniture.lantern(lamps, hook, "lantern", 0.8)


# ------------------------------------------------------------------- props

func _build_props() -> void:
	wayside = Wayside.new()      # held here while it builds over several frames
	await wayside.build(self)


# --------------------------------------------------------------- collision

## The outpost has a railing along the cliff edge. If a rail bar still blocks
## the top of the trail (no gap left for it yet), swap that bar's collider for
## two shorter ones that leave a 5 m opening. Posts and visuals are untouched.
func _open_rail_gap() -> void:
	var space := get_world_3d().direct_space_state
	for h in [0.6, 1.1, 1.5]:
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(top_point.x, arrival.y + h, cliff_z + 3.0), Vector3(top_point.x, arrival.y + h, cliff_z - 4.0))
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit["collider"] is not StaticBody3D:
			continue
		var body: StaticBody3D = hit["collider"]
		if body.get_parent() == self or body.is_ancestor_of(self):
			continue
		var owner_id := body.shape_find_owner(hit["shape"])
		var cs := body.shape_owner_get_owner(owner_id) as CollisionShape3D
		if cs == null or cs.shape is not BoxShape3D:
			continue
		var size: Vector3 = (cs.shape as BoxShape3D).size
		var xf := cs.global_transform
		var long_axis := 0 if size.x >= size.z else 2
		var length: float = size[long_axis]
		if length < 6.0 or size.y > 0.6:
			continue   # not a rail bar
		cs.disabled = true
		var axis: Vector3 = xf.basis[long_axis].normalized()
		var centre := xf.origin
		var gap_c: float = (Vector3(top_point.x, centre.y, top_point.z) - centre).dot(axis)
		var half := length * 0.5
		var gap := 2.5
		var b := StaticBody3D.new()
		b.name = "RailWithGap"
		add_child(b)
		for seg in [[-half, gap_c - gap], [gap_c + gap, half]]:
			var a: float = seg[0]
			var e: float = seg[1]
			if e - a < 0.2:
				continue
			var piece := CollisionShape3D.new()
			var box := BoxShape3D.new()
			var sz := size
			sz[long_axis] = e - a
			box.size = sz
			piece.shape = box
			b.add_child(piece)
			piece.global_transform = Transform3D(xf.basis.orthonormalized(), centre + axis * (a + e) * 0.5)

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "TrailBody"
	add_child(body)
	for part: Array in [[_walk_faces + _wall_faces, "=dirt"], [_plank_faces, "=bridge"]]:
		if (part[0] as PackedVector3Array).is_empty():
			continue
		var cs := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(part[0])
		cs.shape = shape
		TownMesh.Underfoot.tag(cs, part[1])
		body.add_child(cs)


# ----------------------------------------------------------------- helpers

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, facing: Vector3) -> void:
	# Godot front faces wind clockwise: normal = (c - a) x (b - a).
	if (c - a).cross(b - a).dot(facing) < 0.0:
		var t := b
		b = c
		c = t
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, facing: Vector3, walkable := false) -> void:
	_tri(st, a, b, c, facing)
	_tri(st, a, c, d, facing)
	if walkable:
		_walk_faces.append_array([a, b, c, a, c, d])


## A square beam between two points (for posts, ropes, struts).
func _beam(st: SurfaceTool, a: Vector3, b: Vector3, w: float) -> void:
	var axis := (b - a).normalized()
	var ref := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var u := axis.cross(ref).normalized() * w * 0.5
	var v := axis.cross(u).normalized() * w * 0.5
	var corners := [u + v, u - v, -u - v, -u + v]
	for k in 4:
		var c0: Vector3 = corners[k]
		var c1: Vector3 = corners[(k + 1) % 4]
		var out := (c0 + c1).normalized()
		_quad(st, a + c0, b + c0, b + c1, a + c1, out)

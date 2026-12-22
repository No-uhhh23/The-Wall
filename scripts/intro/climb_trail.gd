class_name ClimbTrail
extends Node3D
## The last stretch of the mountain road: a switchback ledge trail cut into
## the cliff face under the outpost, built at runtime.
##
## It hugs the cliff the vista draws (CliffVista.height_at) and puts its own
## sculpted rock face in front of it, so up close the climb has real rock,
## carved ledges, timber supports, rope rails and lamps on the landings.
## The final leg tops out level with the plateau at `arrival`.
##
## Coordinates are global. The cliff edge is the plane z = cliff_z; "d" below
## is the distance out from it (+Z, over the drop).

const Carving := preload("res://scripts/polish/carving.gd")
const K := preload("res://scripts/outpost/outpost_kit.gd")

@export var legs := 5
@export var rise := 22.0          # metres climbed per leg
@export var leg_length := 70.0
@export var lane_width := 3.2
@export var lane_shift := 3.6     # how far out a leg starts after a hairpin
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
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

## Builds over several frames while a loading screen is up (see load_pace.gd).
signal built
var is_built := false

var _walk_faces := PackedVector3Array()   # collision triangles
var _plank_faces := PackedVector3Array()  # the timbered stretches, which sound hollow
var _wall_faces := PackedVector3Array()
## Railing runs (post feet), kept for the scenery pass.
var rail_runs: Array = []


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
	is_built = true
	built.emit()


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
	falls_x = (_x_hi + 30.0) if last_dir > 0 else (_x_lo - 30.0)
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
		var inner := lane_inner_d(i, 2.0)
		checkpoints.append({"pos": Vector3(x, L["y0"] + 0.3, cliff_z + inner + lane_width * 0.5), "yaw": -PI / 2 * L["dir"]})
	var last: Dictionary = _legs[legs - 1]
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
	return lane_shift * (1.0 - smoothstep(8.0, 22.0, s))


func lane_x(i: int, s: float) -> float:
	return _legs[i]["x0"] + _legs[i]["dir"] * s


func lane_inner_d(i: int, s: float) -> float:
	var y := lane_y(i, s)
	return face_d(lane_x(i, s), y) - 0.3 + lane_extra(i, s)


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
	var off := 1.6 + 3.4 * n + 0.9 * c
	var edge := rock_half_span - absf(x)
	var taper := smoothstep(0.0, 25.0, edge) * smoothstep(_y0 - 68.0, _y0 - 40.0, y)
	var top := 1.0 - smoothstep(-7.0, -0.5, y - arrival.y)
	return lerpf(-1.5, off, taper) * top


func face_d(x: float, y: float) -> float:
	return vista_d(x, y) + _rock_off(x, y)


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
	return (flute + shelf + buttress) * taper * top * (1.0 - _trail_near(x, y))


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
		var yl := lane_y(i, clampf(s, 0.0, leg_length))
		var ky := smoothstep(yl - 5.0, yl - 2.0, y) * smoothstep(yl + 9.0, yl + 6.0, y)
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
			var s: float = (x - L["x0"]) * L["dir"]
			if s < -5.0 or s > leg_length + 5.0:
				continue
			var sc := clampf(s, 0.0, leg_length)
			var yl := lane_y(i, sc)
			if y < yl - 1.4 or y > yl + 4.2:
				continue
			var inner := face_d(x, yl) - 0.3 + (lane_extra(i, sc) if s >= 0.0 else 0.0)
			inner = minf(inner, face_d(x, yl) - 0.3)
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
	var cave := Vector2(x - falls_x, (y - falls_top - 2.5) * 1.25).length()
	if cave < 5.0:
		d = minf(d, lerpf(vista_d(x, y) - 2.0, d, smoothstep(2.5, 5.0, cave)))
		shelter = maxf(shelter, smoothstep(5.0, 2.0, cave))
	# The warden's niche: an arched recess the statue stands in.
	var nx := absf(x - statue_x)
	var arch_top := statue_base + 46.0 + sqrt(maxf(0.0, 144.0 - nx * nx)) * 0.9
	if nx < 14.0 and y > statue_base - 2.0 and y < arch_top:
		var kn := smoothstep(14.0, 11.5, nx) * smoothstep(arch_top, arch_top - 2.0, y)
		d = lerpf(d, minf(d, vista_d(x, y) - 1.0), kn)
		shelter = maxf(shelter, kn * 0.7)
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
	var idx := PackedInt32Array()
	for iy in ny - 1:
		for ix in nx - 1:
			var a := iy * nx + ix
			var b := a + 1
			var c := a + nx
			var d := c + 1
			idx.append_array([a, c, b, c, d, b])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "RockFace"
	mi.mesh = mesh
	mi.material_override = ClimbScenery.rock_material()
	add_child(mi)


# ------------------------------------------------------------------- lanes

func _build_lanes() -> void:
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := SurfaceTool.new()
	side.begin(Mesh.PRIMITIVE_TRIANGLES)
	var timber := SurfaceTool.new()
	timber.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rails: Array = []     # [[a, b, height]] collision walls
	# Railings are separate runs (polylines of post feet). Rope and handrail
	# only ever join posts of the same run, so they never cross the path.
	var runs: Array = []
	var d0: float = _legs[0]["dir"]
	# The start ledge (built first so its railing leads into leg 0's).
	var carry := _landing(top, side, rails, _legs[0]["x0"], -d0, _y0, 15.0)

	for i in legs:
		await Pace.rest("climb: lane")
		var L: Dictionary = _legs[i]
		var n := int(ceil(leg_length / 1.5))
		var prev_in := Vector3.ZERO
		var prev_out := Vector3.ZERO
		var outer := carry
		var inner := PackedVector3Array()
		for k in n + 1:
			var s := leg_length * k / n
			var x := lane_x(i, s)
			var y := lane_y(i, s)
			var din := lane_inner_d(i, s)
			var p_in := Vector3(x, y, cliff_z + din)
			var p_out := Vector3(x, y, cliff_z + din + lane_width + 0.3)
			var overhang := lane_extra(i, s) > 0.8
			if k > 0:
				if overhang:
					_planks(timber, prev_in, p_in, p_out, prev_out)
				else:
					_quad(top, prev_in, p_in, p_out, prev_out, Vector3.UP, true)
				_quad(side, prev_out, p_out, p_out + Vector3.DOWN, prev_out + Vector3.DOWN, Vector3.BACK)
				_quad(side, prev_in + Vector3.DOWN, p_in + Vector3.DOWN, p_out + Vector3.DOWN, prev_out + Vector3.DOWN, Vector3.DOWN)
				_quad(side, prev_in, p_in, p_in + Vector3.DOWN, prev_in + Vector3.DOWN, Vector3.FORWARD)
				# Rails: outer always, inner wall unless this is the exit at the top.
				rails.append([prev_out + Vector3(0, 0, -0.15), p_out + Vector3(0, 0, -0.15), 1.4])
				var exit_zone := i == legs - 1 and s > leg_length - 7.0
				if not exit_zone:
					rails.append([prev_in + Vector3(0, 0, 0.2), p_in + Vector3(0, 0, 0.2), 3.0])
				if overhang and k % 2 == 0:
					_strut(timber, p_in, p_out, x, y)
			# Skip the first post or two where the landing's run already reaches.
			if carry.is_empty() or s > 1.0:
				outer.append(p_out + Vector3(0, 0, -0.25))
			# Inner rail only where the lane hangs out over the drop on timber.
			if overhang:
				inner.append(p_in + Vector3(0, 0, 0.25))
			elif inner.size() > 1:
				runs.append(inner)
				inner = PackedVector3Array()
			prev_in = p_in
			prev_out = p_out
		if inner.size() > 1:
			runs.append(inner)
		runs.append(outer)
		carry = PackedVector3Array()
		# Landing at the far end of the leg (the hairpin); its railing carries
		# on into the next leg's outer railing.
		if i < legs - 1:
			carry = _landing(top, side, rails, L["x0"] + L["dir"] * leg_length, L["dir"], L["y1"], 4.8)
	# End cap so the top leg cannot be walked off its far end.
	var last: Dictionary = _legs[legs - 1]
	var xe: float = last["x0"] + last["dir"] * (leg_length + 0.3)
	rails.append([Vector3(xe, arrival.y, cliff_z + 0.3), Vector3(xe, arrival.y, cliff_z + 6), 1.4])

	for pair in [[top, "dirt_path", Color(0.52, 0.42, 0.30)], [side, "stone_wall", Color(0.58, 0.54, 0.48)], [timber, "wood", Color(0.55, 0.40, 0.26)]]:
		var st: SurfaceTool = pair[0]
		var out: Array = []
		await Pace.on_worker(func() -> void:
			st.generate_normals()
			out.append(st.commit()), "climb: lane mesh")
		var mi := MeshInstance3D.new()
		mi.mesh = out[0]
		mi.material_override = _mat(pair[1], pair[2])
		if pair[1] == "wood":
			mi.material_override = ArtStyle.toon(Color.WHITE, {"use_vertex_color": true, "paint_strength": 0.2, "paint_scale": 1.6})
		add_child(mi)

	for r in rails:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var h: float = r[2]
		_wall_faces.append_array([a, b, b + Vector3.UP * h, a, b + Vector3.UP * h, a + Vector3.UP * h])
	rail_runs = runs
	await _build_railings(runs)


## Deck planks across an overhanging stretch, each a slightly different
## shade, with a thin gap between them.
func _planks(st: SurfaceTool, a_in: Vector3, b_in: Vector3, b_out: Vector3, a_out: Vector3) -> void:
	var len := a_in.distance_to(b_in)
	var count := maxi(1, int(round(len / 0.42)))
	for j in count:
		var t0 := float(j) / count
		var t1 := (float(j) + 0.86) / count
		var shade := 0.82 + 0.18 * absf(sin((a_in.x + j) * 12.9898))
		st.set_color(Color(0.62 * shade, 0.45 * shade, 0.29 * shade))
		var p0 := a_in.lerp(b_in, t0) + Vector3(0, 0.03, 0)
		var p1 := a_in.lerp(b_in, t1) + Vector3(0, 0.03, 0)
		var q1 := a_out.lerp(b_out, t1) + Vector3(0, 0.03, 0)
		var q0 := a_out.lerp(b_out, t0) + Vector3(0, 0.03, 0)
		_tri(st, p0, p1, q1, Vector3.UP)
		_tri(st, p0, q1, q0, Vector3.UP)
	st.set_color(Color(0.34, 0.25, 0.17))
	_plank_faces.append_array([a_in, b_in, b_out, a_in, b_out, a_out])


## A flat ledge past the end of a leg. dir points the way the leg was going.
## Returns its railing run: from the rock at the closed end, out and round
## the outer edge, back toward where the next leg leaves.
func _landing(top: SurfaceTool, side: SurfaceTool, rails: Array, x_end: float, dir: float, y: float, length: float) -> PackedVector3Array:
	var xa := x_end - dir * 0.5
	var xb := x_end + dir * length
	var n := maxi(2, int(length / 1.5))
	var prev_in := Vector3.ZERO
	var prev_out := Vector3.ZERO
	var depth := lane_width * 2.0 + 0.9
	var edge := PackedVector3Array()
	for k in n + 1:
		var x := lerpf(xa, xb, float(k) / n)
		var din := face_d(x, y) - 0.3
		var p_in := Vector3(x, y, cliff_z + din)
		var p_out := Vector3(x, y, cliff_z + din + depth)
		if k > 0:
			_quad(top, prev_in, p_in, p_out, prev_out, Vector3.UP, true)
			_quad(side, prev_out, p_out, p_out + Vector3.DOWN * 2.5, prev_out + Vector3.DOWN * 2.5, Vector3.BACK)
			_quad(side, prev_in + Vector3.DOWN * 2.5, p_in + Vector3.DOWN * 2.5, p_out + Vector3.DOWN * 2.5, prev_out + Vector3.DOWN * 2.5, Vector3.DOWN)
			rails.append([prev_out + Vector3(0, 0, -0.15), p_out + Vector3(0, 0, -0.15), 1.4])
			rails.append([prev_in + Vector3(0, 0, 0.2), p_in + Vector3(0, 0, 0.2), 3.0])
		edge.append(p_out + Vector3(0, 0, -0.25))
		prev_in = p_in
		prev_out = p_out
	# Closed end.
	_quad(side, prev_in, prev_out, prev_out + Vector3.DOWN * 2.5, prev_in + Vector3.DOWN * 2.5, Vector3(dir, 0, 0))
	rails.append([prev_in, prev_out, 1.4])
	var run := PackedVector3Array()
	run.append(prev_in + Vector3(-dir * 0.25, 0, 0.35))
	for k in range(edge.size() - 1, -1, -1):
		var e := edge[k]
		if k == edge.size() - 1:
			e += Vector3(-dir * 0.25, 0, 0)
		run.append(e)
	# A buttress of rock under the ledge so it does not float.
	var mid := Vector3((xa + xb) * 0.5, y - 2.4, cliff_z + face_d((xa + xb) * 0.5, y) + depth * 0.45)
	var b := K.cyl(self, mid + Vector3(0, -5.0, 0), depth * 0.42, 10.0, "rock", false, depth * 0.55, 9)
	b.material_override = ClimbScenery.rock_material(false)
	b.scale = Vector3(absf(xb - xa) / depth * 0.9, 1.0, 1.0)
	return run


## A diagonal timber brace from the rock up under an overhanging lane.
func _strut(st: SurfaceTool, p_in: Vector3, p_out: Vector3, x: float, y: float) -> void:
	var foot := Vector3(x, y - 3.2, cliff_z + face_d(x, y - 3.2) + 0.2)
	var head := (p_in + p_out) * 0.5 + Vector3(0, -0.95, 0.6)
	st.set_color(Color(0.36, 0.27, 0.19))
	_beam(st, foot, head, 0.22)
	_beam(st, p_in + Vector3(0, -0.98, 0), p_out + Vector3(0, -0.98, 0), 0.18)


## Timber posts with a capped top, a hand-worn handrail post to post, a
## sagging hemp rope below it, and now and then a small lantern on a hook.
func _build_railings(runs: Array) -> void:
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rope := SurfaceTool.new()
	rope.begin(Mesh.PRIMITIVE_TRIANGLES)
	var iron := SurfaceTool.new()
	iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lamps := TownMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = rock_seed + 11
	var count := 0
	for run in runs:
		await Pace.rest("climb: railing")
		var posts := _resample(run, 2.6)
		var prev_top := Vector3.ZERO
		var prev_foot := Vector3.ZERO
		for j in posts.size():
			var foot: Vector3 = posts[j]
			var lean := Vector3(rng.randf_range(-0.035, 0.035), 0, rng.randf_range(-0.035, 0.035))
			var h := rng.randf_range(1.12, 1.2)
			var tp := foot + Vector3(0, h, 0) + lean
			_beam(wood, foot + Vector3(0, -0.2, 0), tp, 0.16)
			_beam(wood, tp, tp + Vector3(0, 0.07, 0), 0.21)
			if j > 0:
				_beam(wood, prev_top + Vector3(0, -0.05, 0), tp + Vector3(0, -0.05, 0), 0.1)
				_sag_rope(rope, prev_foot + Vector3(0, 0.62, 0), foot + Vector3(0, 0.62, 0), 0.16)
			count += 1
			if count % 9 == 4 and j > 0:
				_lantern(iron, lamps, tp)
			prev_top = tp
			prev_foot = foot
	for pair in [[wood, ArtStyle.toon(Color(0.36, 0.26, 0.18), {"paint_strength": 0.22, "paint_scale": 1.4})],
			[rope, ArtStyle.toon(Color(0.66, 0.54, 0.36), {"paint_strength": 0.15})],
			[iron, ArtStyle.toon(Color(0.2, 0.19, 0.2), {"specular_strength": 0.4})]]:
		var st: SurfaceTool = pair[0]
		var out: Array = []
		await Pace.on_worker(func() -> void:
			st.generate_normals()
			out.append(st.commit()), "climb: railing mesh")
		var mi := MeshInstance3D.new()
		mi.name = "Railings"
		mi.mesh = out[0]
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if pair[0] == wood else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


func _sag_rope(st: SurfaceTool, a: Vector3, b: Vector3, sag: float) -> void:
	var prev := a
	for k in range(1, 7):
		var t := k / 6.0
		var p := a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0)
		_beam(st, prev, p, 0.045)
		prev = p


func _lantern(iron: SurfaceTool, lamps: TownMesh, tp: Vector3) -> void:
	var hook := tp + Vector3(0, 0.05, 0.32)
	_beam(iron, tp + Vector3(0, 0.05, 0), hook, 0.035)
	TownFurniture.lantern(lamps, hook, "lantern", 0.8)


# ------------------------------------------------------------------- props

func _build_props() -> void:
	var g := Node3D.new()
	g.name = "Props"
	add_child(g)
	# The start ledge: a cold camp from last night.
	var dir0: float = _legs[0]["dir"]
	var camp := Vector3(start_point.x - dir0 * 3.5, _y0, start_point.z + 0.8)
	K.campfire(g, camp)
	K.crate(g, camp + Vector3(dir0 * 1.8, 0, -1.6), 0.7, 20.0)
	K.barrel(g, camp + Vector3(-dir0 * 2.0, 0, -1.9))
	await Pace.rest("climb: camp")
	# A cairn with a rusted blade: someone who did not make it.
	var cairn_leg := mini(2, legs - 1)
	var cs := leg_length * 0.62
	var cx := lane_x(cairn_leg, cs)
	var cy := lane_y(cairn_leg, cs)
	var cz := cliff_z + lane_inner_d(cairn_leg, cs) + 0.7
	for k in 5:
		var r := 0.55 - k * 0.09
		var st := K.sphere(g, Vector3(cx, cy + 0.25 + k * 0.32, cz), r, "rock", Vector3(1.2, 0.7, 1.0))
		st.material_override = _mat("rock", Color(0.47, 0.42, 0.37))
	var blade := K.box(g, Vector3(cx + 0.25, cy + 1.6, cz + 0.15), Vector3(0.08, 1.4, 0.22), "iron", Vector3(0, 30, 12), false)
	blade.material_override = _mat("iron", Color(0.45, 0.42, 0.4))
	await Pace.rest("climb: cairn")
	# Lamps on every landing, brighter towards the top.
	for i in legs - 1:
		var L: Dictionary = _legs[i]
		var xe: float = L["x0"] + L["dir"] * (leg_length + 2.6)
		var z := cliff_z + face_d(xe, L["y1"]) + 0.6
		await Pace.rest("climb: lamp")
		K.lamp(g, Vector3(xe, L["y1"], z), 2.6)
	await Pace.rest("climb: lamp")
	# A signpost at the bottom pointing up the trail.
	Carving.post(g, Vector3(_legs[0]["x0"] - dir0 * 1.0, _y0, cliff_z + face_d(_legs[0]["x0"], _y0) + 0.5), 0.0, "The Outpost\none last climb")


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


func _mat(key: String, fallback: Color) -> Material:
	var path := "res://art/materials/%s.tres" % key
	if ResourceLoader.exists(path):
		return load(path)
	return ArtStyle.toon(fallback)

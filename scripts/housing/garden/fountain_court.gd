extends Node3D
## The fountain court at the end of Lily's garden: through the round gate in the
## old end wall, between tall borders, to a paved round with the marble fountain
## in the middle and benches to sit on and look at it. Everything is in the
## home's own space (ApothecaryHome: +Z = out of the front door).
##
## The ground under it is levelled by the town (TownBuilder.COURT_AT). Change
## its place there and here together.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Garden := preload("res://scripts/housing/apothecary_garden.gd")
const GardenWall := preload("res://scripts/housing/garden_wall.gd")

const MIDDLE := Vector2(-13.0, -31.0)       # the fountain, in home space (x, z)
const RING := 5.06                          # the paving reaches this far out
const GATE := Vector2(Garden.GATE_X, Garden.GATE_Z)
const GATE_HALF := 1.55                     # half of the gap left in the end wall
## The wall round it, from the end wall's right part to its left end.
const OUTLINE := [Vector2(-4.6, -22.0), Vector2(-4.35, -25.2), Vector2(-4.75, -29.2), Vector2(-5.5, -33.4), Vector2(-7.8, -37.0),
	Vector2(-11.4, -39.1), Vector2(-15.6, -38.8), Vector2(-19.2, -36.3), Vector2(-21.2, -32.2), Vector2(-20.9, -27.8),
	Vector2(-18.3, -24.3), Vector2(-14.9, -22.6), Vector2(-12.0, -22.0)]

const ENTRY := 1.1161                       # which way the gate lies from the fountain (radians, from +X towards +Z)
const BENCHES := [ENTRY + PI, ENTRY + PI * 0.5 + 0.12, ENTRY - PI * 0.5 - 0.12]      # the first is the great one, opposite the gate
const LAMPS := [ENTRY - 0.32, ENTRY + 0.32, ENTRY + PI - 0.46, ENTRY + PI + 0.46]
const STONES := 6
const FLOOR_UP := 0.012                     # the pebbles' mesh over the ground
const SOIL_UP := 0.035
const Flora := preload("res://scripts/housing/garden/flora.gd")
const Fountain := preload("res://scripts/housing/garden/fountain.gd")
const Seat := preload("res://scripts/housing/garden/fountain_seat.gd")
const GardenLife := preload("res://scripts/housing/garden/garden_life.gd")

var home: Node3D
var town: Node3D
var line := PackedVector2Array()            # OUTLINE as a smooth curve
var fountain: Fountain
var _stone: ShaderMaterial
var _night: Array[Callable] = []            # told how dark it is, 0..1
var _was := -1.0


func setup(p_home: Node3D, p_town: Node3D) -> void:
	home = p_home
	town = p_town
	name = "FountainCourt"
	line = curve(OUTLINE, 0.9)


## Points about `step` apart on a smooth line through `ctrl`.
static func curve(ctrl: Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in ctrl.size() - 1:
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[i + 1]
		var p0: Vector2 = ctrl[i - 1] if i > 0 else p1 * 2.0 - p2
		var p3: Vector2 = ctrl[i + 2] if i + 2 < ctrl.size() else p2 * 2.0 - p1
		var n := maxi(1, int(round(p1.distance_to(p2) / step)))
		for k in n:
			out.append(p1.cubic_interpolate(p2, p0, p3, float(k) / n))
	out.append(ctrl[-1])
	return out


## Its part of the garden wall: called while the rest of the wall is laid.
func walls(tm: TownMesh, wall: GardenWall) -> void:
	wall.run_along(tm, line)


## Its part of the garden: the ground, the stone and the water, the trees over it.
func build() -> void:
	var mid := at(0.0, 0.0)
	var level := home.to_global(mid).y
	_stone = Fountain.marble("court")
	_stone.set_shader_parameter("ground_y", level)
	fountain = Fountain.new()
	fountain.position = mid + Vector3(0, 0.02, 0)
	fountain.rotation.y = -(ENTRY + 0.36)            # nobody walks in on a crane's back
	add_child(fountain)
	await fountain.build()
	_night.append(fountain.set_night)
	_floor(mid, level)
	_put("gate", [Transform3D(_facing(ENTRY), Vector3(GATE.x, _y(GATE.x, GATE.y), GATE.y))], 200.0)
	var seats: Array = []
	for a: float in BENCHES:
		seats.append(Transform3D(Basis(Vector3.UP, -a), mid + Vector3(0, 0.02, 0)))
	_put("bench", seats, 120.0)
	await Pace.rest("court: stone")
	_lamps()
	_collide(mid)
	_soil(mid)
	await Pace.rest("court: soil")
	var crowns := await _trees()
	_flowers()
	await Pace.rest("court: flowers")
	var life := GardenLife.new()
	life.setup(self)
	await life.build(crowns)
	_night.append(life.set_night)
	var tick := Timer.new()
	tick.wait_time = 2.0
	tick.autostart = true
	tick.timeout.connect(_dusk)
	add_child(tick)
	_dusk()
	Seat.new().setup(self)


## A spot `r` from the fountain's middle at angle a (from +X towards +Z), on the ground.
func at(a: float, r: float) -> Vector3:
	var x := MIDDLE.x + cos(a) * r
	var z := MIDDLE.y + sin(a) * r
	return Vector3(x, _y(x, z), z)


func _y(x: float, z: float) -> float:
	return home._gy(x, z)


static func _facing(a: float) -> Basis:          # +Z looks along angle a
	return Basis(Vector3.UP, PI * 0.5 - a)


## How far the garden wall is from the fountain at angle a.
func reach(a: float) -> float:
	var way := Vector2(cos(a), sin(a))
	var best := 9.0
	for i in line.size():
		var p := line[i]
		var q := line[(i + 1) % line.size()]
		var hit: Variant = Geometry2D.segment_intersects_segment(MIDDLE, MIDDLE + way * 14.0, p, q)
		if hit != null:
			best = MIDDLE.distance_to(hit)
	return best


## Carved pieces of the "court" sheet.
func _put(piece: String, where: Array, far: float, stone: Material = _stone) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true                    # (see Herbs.commit)
	mm.mesh = load(Fountain.MODELS + piece + ".res")
	mm.instance_count = where.size()
	for i in where.size():
		mm.set_instance_transform(i, where[i])
		mm.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new()
	mi.name = piece.capitalize()
	mi.multimesh = mm
	mi.material_override = stone
	mi.visibility_range_end = far
	add_child(mi)


func _floor(mid: Vector3, level: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/garden_paving.gdshader")
	mat.set_shader_parameter("normal_tex", load(Fountain.SHEETS + "paving_normal.webp"))
	mat.set_shader_parameter("mask_tex", load(Fountain.SHEETS + "paving_mask.webp"))
	mat.set_shader_parameter("centre", home.to_global(mid))
	_night.append(func(n: float) -> void: mat.set_shader_parameter("glow", smoothstep(0.25, 0.9, n)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = load(Fountain.MODELS + "paving.res")
	mm.instance_count = 8
	for k in 8:
		mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, -k * TAU / 8.0), mid + Vector3(0, FLOOR_UP, 0)))
		mm.set_instance_color(k, Color.WHITE)
	var mi := MultiMeshInstance3D.new()
	mi.name = "Pebbles"
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 140.0
	add_child(mi)
	for k in 12:
		var a := TAU * k / 12.0
		TownMesh.Underfoot.patch(self, Transform3D(Basis(Vector3.UP, -a), at(a, 4.0)), Vector2(1.1, 1.1), "stone")
	# stepping stones from the gate, a stride apart
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var way := (MIDDLE - GATE).normalized()
	var side := Vector2(-way.y, way.x)
	var kinds := [[], [], []]
	for i in STONES:
		var p := GATE + way * (0.72 + i * 0.78) + side * rng.randf_range(-0.07, 0.07)
		var turn := atan2(-way.x, -way.y) + rng.randf_range(-0.09, 0.09)
		var up := Vector3(_y(p.x - 0.4, p.y) - _y(p.x + 0.4, p.y), 0.8, _y(p.x, p.y - 0.4) - _y(p.x, p.y + 0.4)).normalized()
		var lie := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, turn)
		kinds[i % 3].append(Transform3D(lie.scaled(Vector3.ONE * rng.randf_range(0.94, 1.06)), Vector3(p.x, _y(p.x, p.y) + SOIL_UP - 0.022, p.y)))
		TownMesh.Underfoot.patch(self, Transform3D(Basis(Vector3.UP, turn), Vector3(p.x, _y(p.x, p.y), p.y)), Vector2(0.6, 0.4), "stone")
	var worn := _stone.duplicate() as ShaderMaterial       # feet have gone over them for years
	worn.set_shader_parameter("stone", Color(0.70, 0.66, 0.60))
	worn.set_shader_parameter("cloud", Color(0.58, 0.565, 0.54))
	for k in 3:
		_put("slab%d" % k, kinds[k], 60.0, worn)


## Four marble lilies with a light in them, two at the way in and two by the great bench.
func _lamps() -> void:
	var where: Array = []
	var glass := MultiMesh.new()
	glass.transform_format = MultiMesh.TRANSFORM_3D
	glass.use_colors = true
	var ball := SphereMesh.new()
	ball.radius = 0.085
	ball.height = 0.20
	ball.radial_segments = 20
	ball.rings = 12
	glass.mesh = ball
	glass.instance_count = LAMPS.size()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/garden_lamp.gdshader")
	var lights: Array[OmniLight3D] = []
	for i in LAMPS.size():
		var p := at(LAMPS[i], RING - 0.22) + Vector3(0, FLOOR_UP + 0.02, 0)
		where.append(Transform3D(Basis(Vector3.UP, i * 1.9), p))
		glass.set_instance_transform(i, Transform3D(Basis(), p + Vector3(0, 1.40, 0)))
		glass.set_instance_color(i, Color.WHITE)
		if i % 2 == 0:                       # (one light for a pair: the bill for each is the same however small)
			var q := (at(LAMPS[i], RING - 0.4) + at(LAMPS[i + 1], RING - 0.4)) * 0.5
			lights.append(TownFx.light(self, Vector3(q.x, p.y + 1.75, q.z), Color(1.0, 0.74, 0.42), 0.0, 7.0))
	_put("lamp", where, 90.0)
	var mi := MultiMeshInstance3D.new()
	mi.name = "LampGlass"
	mi.multimesh = glass
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 120.0
	add_child(mi)
	for l in lights:
		l.distance_fade_begin = 35.0
		l.distance_fade_length = 12.0
	_night.append(func(n: float) -> void:
		var on := smoothstep(0.2, 0.7, n)
		mat.set_shader_parameter("lit", on)
		for l in lights:
			l.visible = on > 0.01
			l.light_energy = 1.1 * on)


## Dug earth from the pebbles to the wall, and along the way in from the gate.
func _soil(mid: Vector3) -> void:
	const AROUND := 96
	const RINGS := 9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in AROUND + 1:
		var a := TAU * k / AROUND
		var far := reach(a) + 0.1
		for r in RINGS + 1:
			var t := float(r) / RINGS
			var p := at(a, lerpf(RING + 0.02, far, t))
			var off := way_off(p.x, p.z)
			var bed := smoothstep(0.45, 0.8, off)
			var hump := 0.05 * bed * smoothstep(0.0, 0.12, t) * (1.0 + 0.5 * sin(a * 23.0) * sin(t * 9.0))
			st.set_color(Color(bed, 0, 0, 1.0))
			st.add_vertex(p + Vector3(0, SOIL_UP + hump, 0))
	for k in AROUND:
		for r in RINGS:
			var i := k * (RINGS + 1) + r
			var j := i + RINGS + 1
			for q: int in [i, i + 1, j, i + 1, j + 1, j]:
				st.add_index(q)
	# and the trodden earth of the old path, on to the gate through the strip of lawn
	var from := (AROUND + 1) * (RINGS + 1)
	for r in 9:
		var z := lerpf(GATE.y - 0.25, GATE.y + 1.9, r / 8.0)
		for k in 9:
			var u := k / 4.0 - 1.0
			var x: float = Garden.path_x(z) + u * 1.12
			st.set_color(Color(0, 0, 0, clampf((1.0 - absf(u)) * 3.0, 0.0, 1.0) * clampf((8 - r) * 0.6, 0.0, 1.0)))
			st.add_vertex(Vector3(x, _y(x, z) + SOIL_UP + 0.003, z))
	for r in 8:
		for k in 8:
			var i := from + r * 9 + k
			for q: int in [i, i + 1, i + 9, i + 1, i + 10, i + 9]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Soil"
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = Garden.SOIL
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 120.0
	add_child(mi)


## How far a spot lies from the middle of the way in (gate to pebbles).
static func way_off(x: float, z: float) -> float:
	var p := Vector2(x, z)
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, GATE, MIDDLE))


## Two blossom trees lean in behind the great bench, shrubs in the corners.
func _trees() -> Array:
	var plants: Array = []
	var crowns: Array = []              # where blossom comes down from
	var back := ENTRY + PI
	for e: Array in [["blossom", back - 0.62, 7.1, 0.80], ["blossom", back + 0.55, 7.3, 0.92], ["flower_shrub", back - 1.55, 7.2, 0.9], ["flower_shrub", back + 1.45, 7.4, 1.0]]:
		var p := at(e[1], minf(e[2], reach(e[1]) - 0.8))
		plants.append([e[0], Transform3D(Basis(Vector3.UP, e[1] * 3.0).scaled(Vector3.ONE * float(e[3])), p - Vector3(0, 0.05, 0)), Color(0.96, 0.66, 0.74)])
		if e[0] == "blossom":
			crowns.append(p.lerp(at(0.0, 0.0), 0.22))      # (they lean in over the court)
	await TownProps.grow(self, plants, func(x: float, z: float) -> float: return _y(x, z))
	return crowns


## Borders all round: thyme spilling over the marble, then flowers rising to the
## wall, in the fountain's own colours: white, blush, lilac and blue.
func _flowers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1207
	var f: Flora = home.flora
	var reaches := PackedFloat32Array()
	for k in 180:
		reaches.append(reach(TAU * k / 180.0))
	var wall := func(x: float, z: float) -> float:
		return reaches[posmod(int(atan2(z - MIDDLE.y, x - MIDDLE.x) / TAU * 180.0), 180)]
	var spot := func(x: float, z: float) -> Variant:
		var r := MIDDLE.distance_to(Vector2(x, z))
		var far: float = wall.call(x, z)
		if r < RING + 0.10 or r > far - 0.38 or way_off(x, z) < 0.78:
			return null
		return Vector3(x, _y(x, z) + SOIL_UP + 0.03, z)
	var depth := func(x: float, z: float) -> float:
		var r := MIDDLE.distance_to(Vector2(x, z))
		var front := minf(r - RING, way_off(x, z) - 0.7)
		return clampf(front / maxf(float(wall.call(x, z)) - 0.4 - RING, 0.5), 0.0, 1.0)
	var box := Rect2(MIDDLE - Vector2(9.0, 9.2), Vector2(18.0, 18.2))
	f.plant(box, [[0.0, ["thyme", "violet", "thyme", "hosta"]], [0.20, ["lavender", "flax", "moonbell", "fern", "hosta", "allium"]],
		[0.46, ["rose", "moonbell", "rosebell", "allium", "hydrangea", "lavender"]], [0.70, ["delphinium", "rosebell", "hydrangea", "rose", "delphinium"]]], spot, depth, rng)
	f.fill(box, ["thyme", "hosta", "thyme", "violet", "fern"], spot, rng)
	# creeping thyme between the stepping stones
	var way := (MIDDLE - GATE).normalized()
	var side := Vector2(-way.y, way.x)
	for i in 34:
		var p := GATE + way * rng.randf_range(0.4, 4.9) + side * (rng.randf_range(0.40, 0.80) * (1.0 if i % 2 else -1.0))
		f.add("thyme", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 0.95)), Vector3(p.x, _y(p.x, p.y) + SOIL_UP, p.y)), Flora.tint("thyme", rng.randi(), rng))
	# roses climb the round gate from both feet, wisteria hangs over its top
	var g := Transform3D(_facing(ENTRY), Vector3(GATE.x, _y(GATE.x, GATE.y), GATE.y))
	for face: float in [1.0, -1.0]:
		for k in 17:
			var left := k % 2 == 0
			var a := lerpf(-0.62, 0.95 if left else 0.40, (k + rng.randf()) / 17.0)      # angle above the round's middle
			var r := 1.38 + rng.randf_range(0.30, 0.44)
			var out := Vector3(cos(a) * (-1.0 if left else 1.0), sin(a), 0)
			var b := Basis(Vector3.UP, 0.0 if face > 0.0 else PI) * Basis(Vector3.BACK, rng.randf() * TAU)
			f.add("ramble", g * Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.62, 0.92)), Vector3(0, 1.42, face * 0.245) + out * r), Flora.tint("ramble", k, rng))
		for k in 22:
			var a := lerpf(0.42, PI - 0.60, (k + rng.randf() * 0.8) / 22.0)
			if absf(a - PI * 0.5) < 0.24:             # the lily on the keystone stays in sight
				continue
			var p := Vector3(cos(a), sin(a), 0) * (1.38 + rng.randf_range(0.36, 0.48)) + Vector3(0, 1.42, face * rng.randf_range(0.20, 0.36))
			f.add("wisteria", g * Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.15)), p), Flora.tint("wisteria", k, rng))
	# and roses on the old wall, in handfuls
	for i in range(3, line.size() - 3, 2):
		var p := line[i]
		var inward := (MIDDLE - p).normalized()
		if rng.randf() < 0.25:
			continue
		for k in 3:
			var q := p + inward * 0.27 + Vector2(-inward.y, inward.x) * rng.randf_range(-0.5, 0.5)
			var b := Basis.looking_at(-Vector3(inward.x, 0.0, inward.y)) * Basis(Vector3.BACK, rng.randf() * TAU)
			f.add("ramble", Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)), Vector3(q.x, _y(q.x, q.y) + rng.randf_range(0.35, 0.95), q.y)), Flora.tint("ramble", i, rng))
	_night.append(Flora.set_night)


func _collide(mid: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Stone"
	add_child(body)
	for a: float in BENCHES:
		for k in 3:
			var b := a + (k - 1) * 0.175
			var seat := BoxShape3D.new()
			seat.size = Vector3(0.56, 0.47, 0.80)
			_shape(body, seat, Transform3D(Basis(Vector3.UP, -b), mid + Vector3(cos(b) * 4.26, 0.23, sin(b) * 4.26)))
			var rest := BoxShape3D.new()
			rest.size = Vector3(0.14, 0.45, 0.80)
			_shape(body, rest, Transform3D(Basis(Vector3.UP, -b), mid + Vector3(cos(b) * 4.55, 0.68, sin(b) * 4.55)))
	for a: float in LAMPS:
		var post := CylinderShape3D.new()
		post.radius = 0.13
		post.height = 1.6
		_shape(body, post, Transform3D(Basis(), at(a, RING - 0.22) + Vector3(0, 0.8, 0)))
	var g := Transform3D(_facing(ENTRY), Vector3(GATE.x, _y(GATE.x, GATE.y), GATE.y))
	for side: float in [-1.0, 1.0]:
		var foot := BoxShape3D.new()
		foot.size = Vector3(0.50, 1.3, 0.72)
		_shape(body, foot, g * Transform3D(Basis(), Vector3(side * 1.33, 0.6, 0)))


func _shape(body: StaticBody3D, s: Shape3D, where: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = s
	c.transform = where
	body.add_child(c)


func _dusk() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam and _was >= 0.0 and cam.global_position.distance_squared_to(home.to_global(at(0.0, 0.0))) > 160.0 * 160.0:
		return
	set_night(WorldTime.night_amount())


func set_night(n: float) -> void:
	if absf(n - _was) < 0.004:
		return
	_was = n
	for f in _night:
		f.call(n)

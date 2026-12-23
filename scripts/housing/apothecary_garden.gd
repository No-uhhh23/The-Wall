extends RefCounted
## The hand-made touches in Lily's walled garden (ApothecaryHome): a path that
## wanders, set with pebbles and stepping stones; a little mound of dark earth
## under every plant, as if each was dug in by hand; and the drystone wall
## dressed with flowers on its copes, trailing vines, ivy, pots, lanterns, a
## birdhouse and a fairy door. All in the home's own space (+Z = out the front).

const GardenWall := preload("res://scripts/housing/garden_wall.gd")
const SOIL := preload("res://art/shaders/garden_soil.gdshader")
const TOP := GardenWall.HIGH + 0.12     # the copes' top, above the ground
const SOIL_UP := 0.035                  # the dug ground and path lie this far over the terrain (ApothecaryHome._soil)


## Where the middle of the path is at depth z: from the back door in a lazy S
## through the beds to the round gate in the end wall (GATE_X, GATE_Z), and on
## in a straight line toward the fountain (scripts/housing/garden/fountain_court.gd).
const GATE_X := -8.6
const GATE_Z := -22.0
const DOOR_Z := -4.0
const AIM := 0.48                       # how far it goes aside for every metre on, at the gate


static func path_x(z: float) -> float:
	if z < GATE_Z:
		return GATE_X + (z - GATE_Z) * AIM
	var t := clampf((DOOR_Z - z) / (DOOR_Z - GATE_Z), 0.0, 1.0)
	return bezier_interpolate(0.0, 0.9, GATE_X + 6.0 * AIM, GATE_X, t)


## How far off the middle of the path a spot lies, measured across it.
static func path_off(x: float, z: float) -> float:
	var lean := (path_x(z + 0.1) - path_x(z - 0.1)) * 5.0
	return absf(x - path_x(z)) / sqrt(1.0 + lean * lean)


## A point `off` to the side of the path's middle at depth z (x, z).
static func beside_path(z: float, off: float) -> Vector2:
	var lean := (path_x(z + 0.1) - path_x(z - 0.1)) * 5.0
	return Vector2(path_x(z), z) + Vector2(1.0, -lean).normalized() * off


## The path: sculpted stepping stones down its middle (the wall's own stones,
## so they read as real rock), a kerb of rounded stones along both edges, and
## pebbles scattered and half sunk in between. All drawn with the wall.
static func pebbles(wall: GardenWall, gy: Callable, field: Rect2, half: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6061
	var z_end := field.end.y + 1.0
	# stepping stones, a stride apart, rocking a little off the line
	var z := z_end - 0.4
	while z > field.position.y - 1.1:
		var x := path_x(z) + rng.randf_range(-0.12, 0.12)
		var s := Vector3(rng.randf_range(0.5, 0.66), rng.randf_range(0.1, 0.13), rng.randf_range(0.4, 0.5))
		wall.lay("flat", Vector3(x, gy.call(x, z) + SOIL_UP + 0.005, z), s, rng.randf() * TAU, rng.randf_range(0.0, 0.25),
			Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.04, 0.04)))
		z -= rng.randf_range(0.66, 0.78)
	# kerb stones along both edges
	for side: float in [-1.0, 1.0]:
		z = field.position.y - 0.75                 # (as far as the round gate)
		while z < z_end:
			var p := beside_path(z, side * (half - 0.04) + rng.randf_range(-0.04, 0.04))
			var r := rng.randf_range(0.09, 0.15)
			wall.lay("round", Vector3(p.x, gy.call(p.x, p.y) + SOIL_UP - r * 0.15, p.y), Vector3(r * 1.25, r * 0.8, r), rng.randf() * TAU, rng.randf_range(0.0, 0.15))
			z += r * 1.45
	# pebbles in the packed earth between
	z = field.position.y - 0.75
	while z < z_end:
		var mid := path_x(z)
		for k in 7:
			var x := mid + rng.randf_range(-half + 0.15, half - 0.15)
			var zz := z + rng.randf_range(-0.2, 0.2)
			var r := rng.randf_range(0.025, 0.055)
			wall.lay("round", Vector3(x, gy.call(x, zz) + SOIL_UP - r * 0.2, zz), Vector3(r * 1.3, r * 0.7, r), rng.randf() * TAU, 0.0,
				Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)))
		z += 0.32


## A crumbly mound of dug earth under each plant (local positions, ground height).
static func mounds(home: Node3D, at: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3313
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _mound_mesh()
	mm.instance_count = at.size()
	for i in at.size():
		var s := rng.randf_range(0.13, 0.18)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * rng.randf_range(0.9, 1.25), s * rng.randf_range(0.4, 0.55), s))
		mm.set_instance_transform(i, Transform3D(b, at[i] - Vector3(0, 0.012, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Mounds"
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = SOIL
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 60.0
	home.add_child(mi)


## A lumpy dome, 1 across and 1 high, a skirt tucked under the ground.
static func _mound_mesh() -> ArrayMesh:
	const SIDES := 12
	const RINGS := 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for r in RINGS + 1:
		var t := float(r) / RINGS           # 0 at the skirt, 1 at the crown
		var row := []
		for s in SIDES:
			var a := TAU * s / SIDES
			var lump := 1.0 + 0.16 * sin(a * 3.0 + r * 1.7) + 0.1 * cos(a * 5.0 - r)
			var rad := cos(t * PI * 0.5) * lump
			var y := sin(t * PI * 0.5) * (0.9 + 0.15 * sin(a * 2.0 + 1.0)) - 0.15 * (1.0 - t) * (1.0 - t) * 2.0
			row.append(Vector3(cos(a) * rad, y, sin(a) * rad))
		rows.append(row)
	st.set_color(Color(1, 0, 0, 1))
	for r in RINGS:
		for s in SIDES:
			var a: Vector3 = rows[r][s]
			var b: Vector3 = rows[r][(s + 1) % SIDES]
			var c: Vector3 = rows[r + 1][(s + 1) % SIDES]
			var d: Vector3 = rows[r + 1][s]
			for v: Vector3 in [a, c, b, a, d, c]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Flowers along the copes, vines spilling over, ivy, pots and lanterns on the
## wall from a to b (x, z), on the garden side (side = +1/-1 across the run).
static func dress_wall(tm: TownMesh, gy: Callable, a: Vector2, b: Vector2, inside: float, rng: RandomNumberGenerator) -> void:
	var long := a.distance_to(b)
	var dir := (b - a) / long
	var across := Vector2(-dir.y, dir.x) * inside          # toward the garden
	var yaw := rad_to_deg(atan2(across.x, across.y))     # +Z of a herb faces the garden
	var d := 0.3
	var next_lamp := rng.randf_range(1.5, 3.0)
	while d < long - 0.3:
		var p := a + dir * d
		var top: float = gy.call(p.x, p.y) + TOP
		var roll := rng.randf()
		if roll < 0.45:
			for k in rng.randi_range(2, 4):          # a clump of flowers rooted in the copes
				var o := p + dir * rng.randf_range(-0.2, 0.2) + across.normalized() * rng.randf_range(-0.08, 0.08)
				tm.herb("flowers", Vector3(o.x, top - 0.04, o.y), rng.randf_range(0.35, 0.5), rng.randf() * TAU, Herbs_petal(rng))
		elif roll < 0.72:
			for side: float in [1.0, -1.0]:                  # vines hanging down both faces
				var o := p + across.normalized() * 0.2 * side
				tm.herb("trail", Vector3(o.x, top - 0.02, o.y), rng.randf_range(0.9, 1.3), deg_to_rad(yaw + (0.0 if side > 0 else 180.0)))
		elif roll < 0.84:
			var o := p + across.normalized() * 0.26                  # ivy on the garden face
			tm.herb("ivy", Vector3(o.x, gy.call(o.x, o.y) + 0.42, o.y), rng.randf_range(0.6, 0.8), deg_to_rad(yaw))
		elif roll < 0.94:
			var o := Vector3(p.x, top, p.y)                            # a clay pot on the copes
			tm.lathe(o, [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.1, 0.14), Vector2(0.11, 0.16), Vector2(0.095, 0.16),
				Vector2(0.0, 0.15)], 10, "clay")
			tm.herb("pot", o + Vector3(0, 0.14, 0), rng.randf_range(0.45, 0.6), rng.randf() * TAU)
		d += rng.randf_range(0.5, 0.85)
		if d > next_lamp:
			_lamp(tm, gy, a + dir * d, across.normalized(), rng)
			next_lamp = d + rng.randf_range(3.5, 5.0)


## A crook of iron on the wall with a little glass lantern on it.
static func _lamp(tm: TownMesh, gy: Callable, p: Vector2, across: Vector2, rng: RandomNumberGenerator) -> void:
	var top: float = gy.call(p.x, p.y) + TOP
	var base := Vector3(p.x, top, p.y)
	var out := Vector3(across.x, 0, across.y)
	tm.tube([base, base + Vector3(0, 0.45, 0), base + Vector3(0, 0.62, 0) + out * 0.08, base + Vector3(0, 0.6, 0) + out * 0.24],
		[0.014, 0.012, 0.011, 0.01], "iron", 5)
	var l := base + Vector3(0, 0.42, 0) + out * 0.26
	tm.box(l + Vector3(0, 0.08, 0), Vector3(0.1, 0.02, 0.1), "iron", Vector3.ZERO, false)
	tm.box(l, Vector3(0.075, 0.13, 0.075), ["lantern", "lantern_rose", "lantern"][rng.randi() % 3], Vector3.ZERO, false)
	tm.box(l - Vector3(0, 0.075, 0), Vector3(0.09, 0.02, 0.09), "iron", Vector3.ZERO, false)


## A birdhouse on a post, leaning a touch, with a round door and a perch.
static func birdhouse(tm: TownMesh, at: Vector3, yaw: float) -> void:
	tm.push_at(at, yaw)
	tm.box(Vector3(0, 0.75, 0), Vector3(0.07, 1.5, 0.07), "timber", Vector3(0, 0, 2.0), false)
	tm.box(Vector3(0, 1.62, 0), Vector3(0.24, 0.26, 0.22), "boards_blue", Vector3.ZERO, false)
	tm.box(Vector3(-0.08, 1.8, 0), Vector3(0.2, 0.025, 0.3), "shingle_red", Vector3(0, 0, 38), false)
	tm.box(Vector3(0.08, 1.8, 0), Vector3(0.2, 0.025, 0.3), "shingle_red", Vector3(0, 0, -38), false)
	tm.blob(Vector3(0, 1.63, 0.11), Vector3(0.035, 0.035, 0.008), "coal", 8, 3)
	tm.box(Vector3(0, 1.55, 0.14), Vector3(0.012, 0.012, 0.07), "timber", Vector3.ZERO, false)
	tm.pop()


## A tiny arched door at the foot of the wall, with a step and two toadstools.
static func fairy_door(tm: TownMesh, at: Vector3, yaw: float) -> void:
	tm.push_at(at, yaw)
	tm.box(Vector3(0, 0.11, 0.0), Vector3(0.18, 0.22, 0.03), "boards_red", Vector3.ZERO, false)
	tm.blob(Vector3(0, 0.22, 0.0), Vector3(0.09, 0.09, 0.015), "boards_red", 10, 4)
	tm.box(Vector3(0.05, 0.11, 0.02), Vector3(0.016, 0.016, 0.016), "brass", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.01, 0.07), Vector3(0.22, 0.02, 0.08), "stone_warm", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.07, 0.035), Vector3(0.04, 0.04, 0.02), "lantern", Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * 0.17, 0, 0.09)
		tm.cyl(p, 0.012, 0.06 + s * 0.015, "mushroom_stem", 6)
		tm.blob(p + Vector3(0, 0.065 + s * 0.015, 0), Vector3(0.035, 0.02, 0.035), "mushroom_cap", 8, 3)
	tm.pop()


static func Herbs_petal(rng: RandomNumberGenerator) -> Color:
	return preload("res://scripts/plants/herbs.gd").petal(rng)


## Real blades on the turf inside the garden wall (the town's grass leaves the
## yard bare): the town's own blade patches and grass shader, without its
## street mask, round the beds and along the walls.
static func grass(home: Node3D, town: Node3D, gy: Callable, yard: Rect2, field: Rect2, half: float, door_z: float) -> void:
	# its own material (the town's grass may not be built yet on a cached load)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scenes/outpost/materials/town_grass.gdshader")
	mat.set_shader_parameter("far_share", 1.0)
	mat.set_shader_parameter("flex", 0.2)
	mat.set_shader_parameter("flex_height", 0.3)
	mat.set_shader_parameter("push_ground", 1.0)
	mat.set_shader_parameter("mask_rect", Vector4(-100000.0, -100000.0, 1.0, 1.0))   # no street mask here
	var mesh: ArrayMesh = preload("res://scripts/plants/turf_mesh.gd").patch(60, 60, 1.0, 0.13, 0.34, 2, 5151)
	mesh.surface_set_material(0, mat)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7272
	var xfs: Array[Transform3D] = []
	var step := 0.42
	var z := yard.position.y + 0.45
	while z < yard.end.y + 2.2:
		var x := yard.position.x + 0.45
		while x < yard.end.x - 0.45:
			var px := x + rng.randf_range(-0.15, 0.15)
			var pz := z + rng.randf_range(-0.15, 0.15)
			x += step
			if field.grow(0.1).has_point(Vector2(px, pz)):
				continue
			if pz > field.end.y - 0.5 and path_off(px, pz) < half + 0.05:
				continue                                          # the path on to the back door
			if pz < field.position.y and path_off(px, pz) < half + 0.38:
				continue                                          # and on to the round gate (a patch is a metre wide)
			if pz > door_z - 0.3:
				continue                                          # under the house
			xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.15)),
				Vector3(px, gy.call(px, pz) - 0.01, pz)))
		z += step
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = "YardGrass"
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	home.add_child(mi)

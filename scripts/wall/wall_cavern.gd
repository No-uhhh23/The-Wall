class_name WallCavern
extends Node3D
## The great fissure in the Wall and the cavern behind it (Noah, Dec 20).
##
## One gaping crack splits the foot of the Wall (TheWall fissure_x: the face
## mesh leaves it open). Its slot runs back through the rock, its top sinking
## as it goes, and opens into a vast cavern. The 16 shafts beyond the Wall
## start as plain doorways cut into the cavern's walls (CarvedDoorway), the
## ones to easy lands near the fissure, the ones to harder lands further back.
##
## Local frame = the outpost's (OutpostBuilder adds this at its origin):
## the Wall's face is at z = FACE_Z, the cavern lies behind it (-z).
## Everything is a handful of meshes (crack, shell, floor, pillars) with the
## Wall's own rock material; collision is one body of trimesh shapes.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")

const FACE_Z := -300.0
const HW0 := 11.0            ## fissure half width at the foot
const TOP := 95.0            ## fissure height on the face
const CORR_END := -376.0     ## where the crack meets the cavern
const END_TOP := 30.0        ## crack height where it meets the cavern
const CENTRE := Vector3(0, 0, -478)
const RX := 100.0
const RZ := 103.0
const H := 62.0
const DOOR_GAP := 0.5        ## radians kept clear each side of the crack

var fx := 0.0                ## fissure x
var shape: WallShape         ## for the crack's centre line and width
var doors: Array = []        ## CarvedDoorway, in slot order

var _noise := FastNoiseLite.new()
var _door_angles: Array = []
var _body: StaticBody3D
var _rock: ShaderMaterial


## spawns: BeyondTravel spawn keys, easiest first. names: shaft names (same order).
func build(p_fx: float, p_shape: WallShape, spawns: Array, names: Array) -> void:
	fx = p_fx
	shape = p_shape
	_noise.seed = 4177
	_noise.frequency = 0.9
	_noise.fractal_octaves = 3
	_rock = TheWall.rock_material(Color(0.3, 0.28, 0.31), 1150.0)
	_body = StaticBody3D.new()
	_body.name = "Collision"
	add_child(_body)
	_plan_doors(spawns.size())
	_mesh("Crack", _crack_arrays())
	await Pace.rest("cavern: crack")
	_mesh("Shell", _shell_arrays())
	await Pace.rest("cavern: shell")
	_mesh("Floor", _floor_arrays(), _floor_mat())
	await Pace.rest("cavern: floor")
	_pillars()
	_lights()
	await Pace.rest("cavern: pillars")
	# Doorways: nearest the crack first, so spawns (easiest first) fill from the front.
	var slots: Array = range(_door_angles.size())
	slots.sort_custom(func(a, b) -> bool:
		return absf(angle_difference(_door_angles[a], PI / 2)) < absf(angle_difference(_door_angles[b], PI / 2)))
	for k in spawns.size():
		var ang: float = _door_angles[slots[k]]
		var p := wall_point(ang, 0.0) - Vector3(cos(ang) * RX, 0, sin(ang) * RZ).normalized() * 0.6
		p.y = floor_y(p.x, p.z)
		var d := CarvedDoorway.new()
		d.name = "Door%02d" % (k + 1)
		add_child(d)
		d.position = p
		var to_c := CENTRE - p
		d.rotation.y = atan2(to_c.x, to_c.z)   # +z faces the middle of the cavern
		await d.build(ShaftGate.region_for_spawn(spawns[k]), 4177 + k * 31, names[k],
			"to " + String(BeyondTravel.SPAWNS[spawns[k]]["title"]))
		doors.append(d)
		await Pace.rest("cavern: doorway")


# ------------------------------------------------------------------ shapes

func _rn(a: float, b: float) -> float:
	return _noise.get_noise_2d(a, b)


## Height of the cavern floor.
func floor_y(x: float, z: float) -> float:
	var inside := 1.0 - smoothstep(-0.25, 0.05, _ell(x, z) - 1.0)
	return 0.4 + 0.2 * _rn(x * 0.08, z * 0.08) * inside   # above the outpost's ground slab, which runs on under the Wall at y 0


func _ell(x: float, z: float) -> float:
	var dx := (x - CENTRE.x) / RX
	var dz := (z - CENTRE.z) / RZ
	return sqrt(dx * dx + dz * dz)


## A point on the cavern's wall/vault at azimuth a (pi/2 = toward the crack)
## and elevation e (0 floor, pi/2 crown).
func wall_point(a: float, e: float) -> Vector3:
	var amp := 0.05 * smoothstep(0.25, 0.55, absf(angle_difference(a, PI / 2)))
	for da: float in _door_angles:
		amp *= smoothstep(0.03, 0.08, absf(angle_difference(a, da)) + e * 0.12)
	var r := 1.0 + amp * _rn(cos(a) * 3.0 + e * 2.0, sin(a) * 3.0 + e * 1.3)
	var horiz := pow(maxf(cos(e), 0.0), 0.2) * r
	var y := sin(e) * H * (1.0 + 0.08 * _rn(a * 2.0, 40.0 + e))
	return Vector3(CENTRE.x + cos(a) * RX * horiz, y, CENTRE.z + sin(a) * RZ * horiz)


func _plan_doors(n: int) -> void:
	var span := TAU - DOOR_GAP * 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4177
	for i in n:
		var t := (i + 0.5) / n
		_door_angles.append(PI / 2 + DOOR_GAP + span * t + rng.randf_range(-0.04, 0.04))


## The crack: a tall slot through the rock, its top sinking from TOP at the
## face to END_TOP at the cavern, flaring at the cavern end.
func _crack_arrays() -> Array:
	var nu := 44
	var nz := 22
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for j in nz + 1:
		var t := float(j) / nz
		var z := lerpf(FACE_Z + 0.6, CORR_END, t)
		var ytop := lerpf(TOP, END_TOP, pow(t, 0.8))
		var flare := smoothstep(0.75, 1.0, t) * 4.0
		for i in nu + 1:
			var u := float(i) / nu
			var side := -1.0 if u < 0.5 else 1.0
			var k := 1.0 - absf(2.0 * u - 1.0)        # 0 at the foot, 1 at the top
			var y := ytop * pow(k, 1.25)
			var yf := y * TOP / ytop                   # same place on the face's profile
			var half := (shape.fissure_half(minf(yf, TOP - 0.01)) + 1.2 + flare) * (1.0 - smoothstep(0.92, 1.0, k))
			var x := shape.fissure_centre(yf) + side * half + 1.3 * _rn(y * 0.07, z * 0.07)
			verts.append(Vector3(x, y - 0.6 * (1.0 - smoothstep(0.0, 0.05, k)), z))
			uvs.append(Vector2(z, y))
	return _grid(verts, uvs, nu + 1, nz + 1, Vector3(fx, 0, -340), true)


## The cavern: walls rising almost upright, then a vault; open where the crack comes in.
func _shell_arrays() -> Array:
	var na := 314        # ~2 m quads, so the doorway holes stay inside their surrounds
	var ne := 30
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for j in ne + 1:
		var e := lerpf(-0.03, PI / 2, pow(float(j) / ne, 1.6))   # fine rows low down, where the doors are
		for i in na + 1:
			var a := TAU * float(i) / na
			verts.append(wall_point(a, e))
			uvs.append(Vector2(a * 100.0, e * H))
	var door_top := CarvedDoorway.SPRING + CarvedDoorway.HW + 0.1
	var door_half := CarvedDoorway.HW + 2.1
	var skip := func(c: Vector3) -> bool:
		if c.y < door_top:
			var ac := atan2((c.z - CENTRE.z) / RZ, (c.x - CENTRE.x) / RX)
			for da: float in _door_angles:
				if absf(angle_difference(ac, da)) * 101.0 < door_half:
					return true
		if c.z < CORR_END - 9.0 or c.y > END_TOP + 3.0:
			return false
		var yf := c.y * TOP / END_TOP
		return absf(c.x - shape.fissure_centre(yf)) < shape.fissure_half(minf(yf, TOP - 0.01)) + 4.0
	return _grid(verts, uvs, na + 1, ne + 1, CENTRE + Vector3(0, H * 0.3, 0), true, skip)


func _floor_arrays() -> Array:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var nx := 56
	var nz := 74
	for j in nz + 1:
		var z := lerpf(FACE_Z - 0.2, CENTRE.z - RZ - 12.0, float(j) / nz)
		for i in nx + 1:
			var x := lerpf(CENTRE.x - RX - 12.0, CENTRE.x + RX + 12.0, float(i) / nx)
			verts.append(Vector3(x, floor_y(x, z), z))
			uvs.append(Vector2(x, z) * 4.0)   # _grid quarters UVs; the stone shader wants metres
	return _grid(verts, uvs, nx + 1, nz + 1, Vector3(0, 50, -440), true)


## Cave floor: rough worn bedrock, dark silt and grit in the hollows, damp
## moss here and there (ancient_stone.gdshader, rock-cut style), not the
## Wall's cliff face.
func _floor_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ShaftGate.SHADER
	m.set_shader_parameter("style", 3)
	m.set_shader_parameter("base_color", Color(0.4, 0.36, 0.31))
	m.set_shader_parameter("groove_color", Color(0.14, 0.12, 0.1))
	m.set_shader_parameter("tint_variation", 0.22)
	m.set_shader_parameter("pigment_amount", 0.0)
	m.set_shader_parameter("relief", 1.6)
	m.set_shader_parameter("wear", 0.7)
	m.set_shader_parameter("crack_amount", 0.55)
	m.set_shader_parameter("moss_amount", 0.22)
	m.set_shader_parameter("moss_color", Color(0.2, 0.24, 0.14))
	m.set_shader_parameter("lichen_amount", 0.05)
	m.set_shader_parameter("cover_amount", 0.35)
	m.set_shader_parameter("cover_color", Color(0.3, 0.27, 0.23))   # silt and grit settled on top
	m.set_shader_parameter("streak_amount", 0.0)
	m.set_shader_parameter("glow_energy", 0.0)
	return m


## Index a grid of verts (row-major, w per row); faces turned toward `look`
## (inward = true) and smooth normals. skip(c) leaves a quad out.
func _grid(verts: PackedVector3Array, uvs: PackedVector2Array, w: int, h: int, look: Vector3, inward: bool, skip: Callable = Callable()) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in verts.size():
		st.set_uv(uvs[k] * 0.25)
		var shade := 0.75 + 0.25 * clampf(1.0 - verts[k].y / 70.0, 0.0, 1.0)
		st.set_color(Color(shade, shade * 0.97, shade))
		st.add_vertex(verts[k])
	# Pick the winding once from a quad near the middle.
	var m := (h / 2) * w + w / 2
	var a0 := verts[m]
	var n0 := (verts[m + w] - a0).cross(verts[m + 1] - a0)
	var flip := (n0.dot(look - a0) > 0.0) == inward   # true: (a, b, c) already faces the right way
	for j in h - 1:
		for i in w - 1:
			var a := j * w + i
			var b := a + 1
			var c := a + w
			var d := c + 1
			if skip.is_valid() and skip.call((verts[a] + verts[d]) * 0.5):
				continue
			if flip:
				st.add_index(a); st.add_index(b); st.add_index(c)
				st.add_index(b); st.add_index(d); st.add_index(c)
			else:
				st.add_index(a); st.add_index(c); st.add_index(b)
				st.add_index(b); st.add_index(c); st.add_index(d)
	st.generate_normals()
	return st.commit_to_arrays()


func _mesh(nm: String, arr: Array, mat: Material = null) -> void:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat if mat else _rock)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	add_child(mi)
	var cs := CollisionShape3D.new()
	var shp := ConcavePolygonShape3D.new()
	shp.set_faces(m.get_faces())
	shp.backface_collision = true
	cs.shape = shp
	_body.add_child(cs)


## A few great columns where the floor rose to meet the roof.
func _pillars() -> void:
	var spots := [Vector2(-38, -452), Vector2(44, -500), Vector2(-12, -540), Vector2(52, -428)]
	for k in spots.size():
		var c: Vector2 = spots[k]
		var verts := PackedVector3Array()
		var uvs := PackedVector2Array()
		var na := 18
		var ny := 14
		for j in ny + 1:
			var t := float(j) / ny
			var y := lerpf(-0.5, H + 4.0, t)
			# Wide feet and flared head, thin waist; lumpy all over.
			var r := lerpf(9.0, 7.5, t) - 4.2 * sin(PI * t) + 1.6 * sin(t * 9.0 + k)
			for i in na + 1:
				var a := TAU * float(i) / na
				var rr := r * (1.0 + 0.16 * _rn(cos(a) * 2.0 + k * 9.0, y * 0.06 + sin(a) * 2.0))
				verts.append(Vector3(c.x + cos(a) * rr, y, c.y + sin(a) * rr))
				uvs.append(Vector2(a * r, y))
		_mesh("Pillar%d" % k, _grid(verts, uvs, na + 1, ny + 1, Vector3(c.x, H * 0.5, c.y), false))


func _lights() -> void:
	for p: Vector3 in [Vector3(-46, 20, -430), Vector3(46, 20, -440), Vector3(-30, 24, -525), Vector3(34, 24, -540), Vector3(0, 16, -385)]:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(1.0, 0.82, 0.62)
		l.light_energy = 1.1
		l.omni_range = 70.0
		l.omni_attenuation = 1.4
		l.distance_fade_enabled = true
		l.distance_fade_begin = 160.0
		l.distance_fade_length = 40.0
		add_child(l)

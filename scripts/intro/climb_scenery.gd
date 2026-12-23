class_name ClimbScenery
extends RefCounted
## Everything around the intro climb that is not the trail itself: boulders
## and outcrops on the cliff, pines and bushes clinging to the shelves, grass
## and wildflowers along the path, two waterfalls, the Warden (a colossal
## hooded statue carved into the cliff beside the bottom camp), prayer flags
## on the hairpins, birds wheeling below and clouds drifting under your feet.
##
## Built once by ClimbTrail.build() into the trail node. Nothing here has
## collision except the Warden's plinth; it is all out of reach of the path.

const Carving := preload("res://scripts/polish/carving.gd")
const ROCK_SHADER := preload("res://scenes/intro/materials/climb_rock.gdshader")
const FALLS_SHADER := preload("res://scenes/intro/materials/climb_falls.gdshader")
const MIST_SHADER := preload("res://scenes/intro/materials/climb_mist.gdshader")
const BIRD_SHADER := preload("res://scenes/intro/materials/climb_bird.gdshader")

static var _rock_mat: ShaderMaterial
static var _rock_plain: ShaderMaterial

var t: ClimbTrail
var root: Node3D
var rng := RandomNumberGenerator.new()


static func rock_material(vertex_colors := true) -> ShaderMaterial:
	if vertex_colors:
		if _rock_mat == null:
			_rock_mat = ShaderMaterial.new()
			_rock_mat.shader = ROCK_SHADER
			_rock_mat.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
		return _rock_mat
	if _rock_plain == null:
		_rock_plain = ShaderMaterial.new()
		_rock_plain.shader = ROCK_SHADER
		_rock_plain.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
		_rock_plain.set_shader_parameter("use_vertex_color", false)
	return _rock_plain


const Pace := preload("res://scripts/ui/loading/load_pace.gd")


func build(trail: ClimbTrail) -> void:
	t = trail
	rng.seed = t.rock_seed + 77
	root = Node3D.new()
	root.name = "Scenery"
	t.add_child(root)
	await _boulders()
	await Pace.rest("climb: boulders")
	await _cliff_plants()
	await Pace.rest("climb: cliff plants")
	await _path_greenery()
	await Pace.rest("climb: greenery")
	_waterfall(t.falls_x, t.falls_top + 1.0, 3.0, 6.5)
	await Pace.rest("climb: falls")
	_waterfall(t.town_falls_x, -11.0, 5.0, 9.0)   # above that: stream_lip.gd
	await Pace.rest("climb: falls")
	_warden()
	await Pace.rest("climb: warden")
	_prayer_flags()
	await Pace.rest("climb: flags")
	_birds()
	_clouds()
	await Pace.rest("climb: flags, birds, clouds")


# ------------------------------------------------------------------ helpers

func _face_point(x: float, y: float) -> Vector3:
	return Vector3(x, y, t.cliff_z + t._rock_d(x, y))


func _face_normal(x: float, y: float) -> Vector3:
	var e := 1.2
	var l := _face_point(x - e, y)
	var r := _face_point(x + e, y)
	var d := _face_point(x, y - e)
	var u := _face_point(x, y + e)
	return (u - d).cross(r - l).normalized() * -1.0


## A clear spot on the cliff (not on or right over the trail).
func _clear(x: float, y: float) -> bool:
	return t._trail_near(x, y) < 0.05 and absf(x - t.statue_x) > 16.0 and absf(x - t.falls_x) > 8.0 and absf(x - t.town_falls_x) > 8.0


func _commit(st: SurfaceTool, mat: Material, name: String, shadows := true) -> MeshInstance3D:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = st.commit()
	mi.material_override = mat
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


func _multimesh(mesh: Mesh, xforms: Array, mat: Material, name: String, colors: Array = [], shadows := true) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = name
	mmi.multimesh = mm
	mmi.material_override = mat
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)


## Lumpy low-poly rock or puff, unit size, into st.
func _blob(st: SurfaceTool, c: Vector3, r: Vector3, lumps: float, seg := 9, rings := 6, flat_under := 1.0) -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = seg
	sm.rings = rings
	var arr := sm.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var ph := rng.randf() * 10.0
	var out := PackedVector3Array()
	out.resize(vs.size())
	for i in vs.size():
		var d := vs[i]
		var k := 1.0 + (sin(d.x * 3.1 + ph) * sin(d.y * 2.7 + ph * 1.3) * sin(d.z * 3.3 + ph * 0.7)) * lumps * 2.0
		k += (fposmod(sin(float(i) * 12.9898 + ph) * 43758.5, 1.0) - 0.5) * lumps * 0.5
		var under := flat_under if d.y < 0.0 else 1.0
		out[i] = c + Vector3(d.x * r.x, d.y * r.y * under, d.z * r.z) * k
	for i in range(0, ids.size(), 3):
		for j in [0, 2, 1]:
			st.add_vertex(out[ids[i + j]])


# ------------------------------------------------------------------ rocks

## A block fallen from the cliff: broken off along a few planes, its edges worn
## round, about `size` from the middle outward.
static func broken_rock(s: int, size: Vector3) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = s * 7919
	var bag = preload("res://scripts/wall/wall_relics.gd").Bag.new(s)
	var cuts: Array[Plane] = []
	for k in 9:
		var n := Vector3(r.randfn(), r.randfn() * 0.8, r.randfn()).normalized()
		cuts.append(Plane(n, r.randf_range(0.62, 0.95)))
	var form := func(d: Vector3) -> float:
		# a soft minimum over the cuts keeps the arrises from being knife edges
		var sum := exp(-9.0 * 1.12)
		for c in cuts:
			var along := d.dot(c.normal)
			if along > 0.05:
				sum += exp(-9.0 * c.d / along)
		var k := -log(sum) / 9.0
		return k * (1.0 + bag.noise.get_noise_3dv(d * 1.7) * 0.16 + bag.noise.get_noise_3dv(d * 5.0) * 0.05)
	var paint := func(_d: Vector3) -> Color:
		return Color(0.1, 0.5, 0.0)
	bag.lump(Vector3.ZERO, Basis.from_scale(size), form, paint, 26, 18)
	return bag.commit(true)


func _boulders() -> void:
	var variants: Array = []
	for v in 6:
		variants.append(broken_rock(v + 1, Vector3(1.0, rng.randf_range(0.6, 0.9), rng.randf_range(0.7, 1.0))))
		await Pace.rest("climb: boulders")
	var xf: Array = [[], [], [], [], [], []]
	var placed := 0
	var tries := 0
	while placed < 170 and tries < 3000:
		if tries % 100 == 0:
			await Pace.rest("climb: boulders")
		tries += 1
		# Denser around the trail, where the player looks most.
		var x := rng.randf_range(-260.0, 260.0) if rng.randf() < 0.45 else rng.randf_range(t._x_lo - 70.0, t._x_hi + 70.0)
		var y := rng.randf_range(t._y0 - 62.0, t.arrival.y - 5.0)
		if not _clear(x, y):
			continue
		var p := _face_point(x, y)
		var n := _face_normal(x, y)
		var s := rng.randf_range(1.2, 4.5) * (1.6 if rng.randf() < 0.15 else 1.0)
		# none may break through the turf up in the town, or sit in its falls
		if y + s * 1.6 > t.arrival.y - 1.0 or absf(x - t.town_falls_x) < 8.0 + s * 1.5:
			continue
		if not (_clear(x - s * 1.5, y) and _clear(x + s * 1.5, y) and _clear(x, y + s * 1.3) and _clear(x, y - s * 1.5)):
			continue   # none leaning into the road
		var b := Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
		b = b.scaled(Vector3(s * rng.randf_range(0.8, 1.5), s, s))
		xf[placed % 6].append(Transform3D(b, p + n * s * 0.25 + Vector3(0, s * 0.2, 0)))
		placed += 1
	for v in 6:
		_multimesh(variants[v], xf[v], rock_material(false), "Boulders%d" % v)


# ------------------------------------------------------------------ plants

func _foliage_mat(color: Color, tip: Color, h: float, wind := 0.08) -> Material:
	return ArtStyle.foliage(color, tip, {"tip_height": h, "canopy_center": Vector3(0, h * 0.55, 0), "sphere_normals": 0.4, "wind_strength": wind})


func _pine(h: float) -> Array:
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bend := Vector3(0, 0, h * 0.12)
	# Trunk: grows out from the rock, then turns up toward the light.
	var pts := [Vector3.ZERO, Vector3(0, h * 0.25, h * 0.1), Vector3(0, h * 0.6, h * 0.14), Vector3(0, h, h * 0.12)]
	for k in 3:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		_cone(bark, a, b, lerpf(0.06, 0.035, k / 3.0) * h, lerpf(0.045, 0.01, (k + 1) / 3.0) * h, 6)
	var tiers := rng.randi_range(4, 6)
	for k in tiers:
		var f := float(k) / (tiers - 1)
		var y := lerpf(h * 0.3, h * 0.92, f)
		var r := lerpf(h * 0.3, h * 0.07, f) * rng.randf_range(0.85, 1.1)
		var c := Vector3(0, y, bend.z) + Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1)) * h * 0.1
		var ring := 9
		var apex := c + Vector3(0, h * 0.16, 0)
		var pts2 := []
		for j in ring:
			var a := TAU * j / ring + rng.randf_range(-0.12, 0.12)
			var rr := r * rng.randf_range(0.75, 1.1)
			pts2.append(c + Vector3(cos(a) * rr, -h * 0.06 * rng.randf_range(0.6, 1.3), sin(a) * rr))
		for j in ring:
			st.add_vertex(apex)
			st.add_vertex(pts2[(j + 1) % ring])
			st.add_vertex(pts2[j])
			st.add_vertex(c - Vector3(0, h * 0.05, 0))
			st.add_vertex(pts2[j])
			st.add_vertex(pts2[(j + 1) % ring])
	bark.generate_normals()
	st.generate_normals()
	return [bark.commit(), st.commit()]


func _cone(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, sides: int) -> void:
	var axis := (b - a).normalized()
	var ref := Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var u := axis.cross(ref).normalized()
	var v := axis.cross(u).normalized()
	for k in sides:
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		st.add_vertex(a + d0 * ra)
		st.add_vertex(b + d1 * rb)
		st.add_vertex(b + d0 * rb)
		st.add_vertex(a + d0 * ra)
		st.add_vertex(a + d1 * ra)
		st.add_vertex(b + d1 * rb)


func _cliff_plants() -> void:
	# Pines and bushes on the shelves.
	var pines: Array = []
	for v in 3:
		pines.append(_pine(rng.randf_range(7.0, 10.0)))
	var pine_xf: Array = [[], [], []]
	var bush_st := SurfaceTool.new()
	bush_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bush_xf: Array = []
	var bush_col: Array = []
	var bush_mesh: Mesh
	_blob(bush_st, Vector3(0, 0.5, 0), Vector3(1.0, 0.75, 1.0), 0.22, 8, 5, 0.6)
	_blob(bush_st, Vector3(0.6, 0.35, 0.2), Vector3(0.6, 0.5, 0.6), 0.22, 7, 4, 0.6)
	bush_st.generate_normals()
	bush_mesh = bush_st.commit()
	var tries := 0
	var trees := 0
	var bushes := 0
	while (trees < 46 or bushes < 140) and tries < 9000:
		tries += 1
		if tries % 100 == 0:
			await Pace.rest("climb: cliff plants")
		var x := rng.randf_range(-265.0, 265.0) if rng.randf() < 0.5 else rng.randf_range(t._x_lo - 80.0, t._x_hi + 80.0)
		var y := rng.randf_range(t._y0 - 55.0, t.arrival.y - 6.0)
		if not _clear(x, y):
			continue
		var n := _face_normal(x, y)
		if n.y < 0.3:
			continue
		var p := _face_point(x, y) + Vector3(0, -0.2, -0.3)
		if trees < 46 and rng.randf() < 0.35 and _clear(x, y + 4.0) and _clear(x, y + 9.0) and _clear(x - 3.0, y + 3.0) and _clear(x + 3.0, y + 3.0):
			var s := rng.randf_range(0.55, 1.2)
			var b := Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)).scaled(Vector3.ONE * s)
			pine_xf[trees % 3].append(Transform3D(b, p))
			trees += 1
		elif bushes < 140:
			var s := rng.randf_range(0.6, 1.8)
			bush_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.8, s)), p))
			var autumn := rng.randf() < 0.22
			bush_col.append(Color(0.95, 0.55, 0.28) if autumn else Color(0.45, 0.62, 0.28).lerp(Color(0.32, 0.48, 0.26), rng.randf()))
			bushes += 1
	# A few pines by the camp and on the landings' outer corners.
	var d0: float = t._legs[0]["dir"]
	for k in 3:
		var x := t.start_point.x - d0 * (9.0 + k * 2.6)
		pine_xf[k % 3].append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.7, 1.0)), Vector3(x, t._y0 - 0.1, t.cliff_z + t.face_d(x, t._y0) + 0.6 + k * 0.4)))
	var bark := ArtStyle.toon(Color(0.36, 0.26, 0.18), {"paint_strength": 0.22, "paint_scale": 1.4})
	var needles := _foliage_mat(Color(0.20, 0.36, 0.24), Color(0.42, 0.58, 0.32), 9.0, 0.05)
	for v in 3:
		_multimesh(pines[v][0], pine_xf[v], bark, "PineTrunks%d" % v)
		_multimesh(pines[v][1], pine_xf[v], needles, "PineNeedles%d" % v)
	var bush_mat := ArtStyle.foliage(Color.WHITE, Color(1.35, 1.3, 1.1), {"use_vertex_color": true, "tip_height": 1.4, "canopy_center": Vector3(0, 0.4, 0), "sphere_normals": 0.6, "wind_strength": 0.05})
	_multimesh(bush_mesh, bush_xf, bush_mat, "Bushes", bush_col)


func _tuft_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 13:
		var a := TAU * k / 13.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var h := rng.randf_range(0.28, 0.6)
		var reach := rng.randf_range(0.08, 0.26)
		var side := Vector3(-sin(a), 0, cos(a)) * rng.randf_range(0.013, 0.02)
		var base := out * rng.randf_range(0.02, 0.10)
		var knee := base + out * reach * 0.35 + Vector3(0, h * 0.62, 0)
		var tip := base + out * reach + Vector3(0, h * rng.randf_range(0.85, 1.0), 0)
		for v: Vector3 in [base - side, knee - side * 0.8, base + side, base + side, knee - side * 0.8, knee + side * 0.8, knee - side * 0.8, tip, knee + side * 0.8]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _flower_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(0.35, 0.55, 0.25))
	_cone(st, Vector3.ZERO, Vector3(0, 0.34, 0), 0.012, 0.01, 4)
	st.set_color(Color.WHITE)
	var c := Vector3(0, 0.36, 0)
	for k in 5:
		var a := TAU * k / 5.0
		var a1 := a + 0.5
		var a2 := a - 0.5
		st.add_vertex(c)
		st.add_vertex(c + Vector3(cos(a2), 0.25, sin(a2)) * 0.09)
		st.add_vertex(c + Vector3(cos(a1), 0.25, sin(a1)) * 0.09)
	st.set_color(Color(1.0, 0.85, 0.3))
	_cone(st, c + Vector3(0, -0.01, 0), c + Vector3(0, 0.03, 0), 0.025, 0.015, 5)
	st.generate_normals()
	return st.commit()


func _path_greenery() -> void:
	var tufts: Array = []
	var tuft_col: Array = []
	var flowers: Array = []
	var flower_col: Array = []
	var petals := [Color(0.98, 0.96, 0.9), Color(1.0, 0.82, 0.3), Color(0.72, 0.55, 0.95), Color(0.95, 0.45, 0.4), Color(0.55, 0.75, 1.0)]
	# Along the foot of the rock on each leg, where feet do not wear it away.
	for i in t.legs:
		await Pace.rest("climb: greenery leg")
		var s := 0.5
		while s < t.leg_length:
			s += rng.randf_range(0.4, 1.1)
			var x: float = t.lane_x(i, s)
			var y: float = t.lane_y(i, s)
			var z: float = t.cliff_z + t.lane_inner_d(i, s) + rng.randf_range(0.15, 0.7)
			if (i > 0 and s < 12.0) or not t.crossing_at(i, s).is_empty() or not t.crossing_at(i, s - 0.8).is_empty() or not t.crossing_at(i, s + 0.8).is_empty():
				continue
			var sc := rng.randf_range(0.45, 0.95)
			tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, y, z)))
			tuft_col.append(Color(0.45, 0.6, 0.28).lerp(Color(0.7, 0.72, 0.35), rng.randf()))
			if rng.randf() < 0.3:
				flowers.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(x + rng.randf_range(-0.3, 0.3), y, z + rng.randf_range(-0.1, 0.4))))
				flower_col.append(petals[rng.randi() % petals.size()])
			# The odd tuft at the outer edge too, by the posts.
			if rng.randf() < 0.25:
				var zo: float = t.cliff_z + t.lane_outer_d(i, s) - rng.randf_range(0.15, 0.4)
				tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc * 0.8), Vector3(x, y, zo)))
				tuft_col.append(Color(0.5, 0.62, 0.3))
	# Shelves on the cliff: grass and flower meadows in miniature.
	var tries := 0
	while tries < 7000:
		tries += 1
		if tries % 100 == 0:
			await Pace.rest("climb: shelf greenery")
		var x := rng.randf_range(t._x_lo - 90.0, t._x_hi + 90.0) if rng.randf() < 0.7 else rng.randf_range(-260.0, 260.0)
		var y := rng.randf_range(t._y0 - 40.0, t.arrival.y - 4.0)
		if t._trail_near(x, y) > 0.05:
			continue
		var n := _face_normal(x, y)
		if n.y < 0.45:
			continue
		var p := _face_point(x, y) + Vector3(0, -0.05, 0)
		for k in 4:
			var q := p + Vector3(rng.randf_range(-1.2, 1.2), 0, 0)
			q.z = t.cliff_z + t._rock_d(q.x, q.y) - 0.1
			tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.0, 2.2)), q))
			tuft_col.append(Color(0.45, 0.6, 0.28).lerp(Color(0.72, 0.74, 0.36), rng.randf()))
		if rng.randf() < 0.35:
			flowers.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.6), p))
			flower_col.append(petals[rng.randi() % petals.size()])
	var grass := ArtStyle.foliage(Color(0.8, 0.85, 0.75), Color(1.08, 1.05, 0.85), {"use_vertex_color": true, "tip_height": 0.5, "canopy_center": Vector3(0, -2.0, 0), "sphere_normals": 0.6, "wind_strength": 0.18})
	_multimesh(_tuft_mesh(), tufts, grass, "Grass", tuft_col, false)
	var fl := ArtStyle.toon(Color.WHITE, {"use_vertex_color": true, "paint_strength": 0.05})
	_multimesh(_flower_mesh(), flowers, fl, "Flowers", flower_col, false)


# ---------------------------------------------------------------- water

## A ribbon of water down the cliff at x, from y_top to the haze below, with
## a second thinner veil in front and spray where it lands on the shelves.
func _waterfall(x: float, y_top: float, w0: float, w1: float) -> void:
	var y_bot: float = t._y0 - 72.0
	var mat := ShaderMaterial.new()
	mat.shader = FALLS_SHADER
	for layer in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.BACK)
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		var prev_v := 0.0
		var prev_a := 0.0
		var y := y_top
		var v := 0.0
		var first := true
		var out := 0.6 + layer * 0.9
		var wscale := 1.0 - layer * 0.35
		while y > y_bot:
			var f := (y_top - y) / (y_top - y_bot)
			var w := lerpf(w0, w1, sqrt(f)) * wscale * (1.0 + sin(y * 0.21 + layer) * 0.08)
			var zc := t.cliff_z + t._rock_d(x, y) + out + f * 2.0
			var xc := x + sin(y * 0.05 + layer * 2.0) * 0.8
			var l := Vector3(xc - w * 0.5, y, zc)
			var r := Vector3(xc + w * 0.5, y, zc)
			var a := smoothstep(0.0, 4.0, y_top - y) * (1.0 - smoothstep(0.75, 1.0, f)) * (0.9 - layer * 0.35)
			if not first:
				var c0 := Color(1, 1, 1, prev_a)
				var c1 := Color(1, 1, 1, a)
				for vx in [[prev_l, Vector2(0, prev_v), c0], [prev_r, Vector2(1, prev_v), c0], [r, Vector2(1, v), c1],
						[prev_l, Vector2(0, prev_v), c0], [r, Vector2(1, v), c1], [l, Vector2(0, v), c1]]:
					st.set_color(vx[2])
					st.set_uv(vx[1])
					st.add_vertex(vx[0])
			first = false
			prev_l = l
			prev_r = r
			prev_v = v
			prev_a = a
			y -= 2.0
			v += 2.0
		var mi := MeshInstance3D.new()
		mi.name = "Falls"
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	# Spray and mist where it strikes the shelves and at the bottom.
	for k in 4:
		var y := lerpf(y_top - 12.0, y_bot + 10.0, k / 3.0)
		var p := Vector3(x, y, t.cliff_z + t._rock_d(x, y) + 3.0)
		root.add_child(TownFx.motes(p, 3.0 + k, Color(0.95, 0.98, 1.0), 30))
		_mist_puff(p + Vector3(0, -2, 2), 10.0 + k * 4.0, 0.35)
	var lt := OmniLight3D.new()
	lt.position = Vector3(x, y_top - 1.5, t.cliff_z + t._rock_d(x, y_top) + 2.0)
	lt.light_color = Color(0.7, 0.9, 1.0)
	lt.light_energy = 0.6
	lt.omni_range = 12.0
	root.add_child(lt)


# --------------------------------------------------------------- the Warden

## A colossal hooded figure carved into the cliff, both hands on the pommel
## of a great sword planted at its feet. Moss on the shoulders and hood,
## two faint lights where its eyes should be. The climb starts at its feet
## and the switchbacks rise past its face.
func _warden() -> void:
	var sx: float = t.statue_x
	var by: float = t.statue_base
	var back: float = t.cliff_z + t.vista_d(sx, by + 24.0) - 1.0
	var o := Vector3(sx, by, back + 5.5)   # statue origin, centre of its feet
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face_out := Vector3(0, 0, 1)
	# Plinth: stepped blocks.
	_box(st, o + Vector3(0, -1.0, -1.0), Vector3(22, 6, 14))
	_box(st, o + Vector3(0, 2.6, -1.5), Vector3(18, 1.4, 11))
	# Robe: wide at the hem, folds running down, flattened front to back.
	var hem := 2.8
	var shoulder := 32.0
	var rings := 18
	var seg := 28
	var prev := []
	for r in rings + 1:
		var f := float(r) / rings
		var y := lerpf(hem, shoulder, f)
		var rad := lerpf(7.2, 4.4, pow(f, 0.8))
		var ring := []
		for k in seg + 1:
			var a := TAU * k / seg
			var fold := 1.0 + sin(a * 9.0 + y * 0.04) * 0.06 * (1.0 - f * 0.6) + sin(a * 4.0 + 1.3) * 0.03
			ring.append(o + Vector3(cos(a) * rad * fold, y, sin(a) * rad * fold * 0.62))
		if r > 0:
			for k in seg:
				_q(st, prev[k], prev[k + 1], ring[k + 1], ring[k])
		prev = ring
	# Shoulders and cloak hump.
	_blob(st, o + Vector3(0, shoulder + 0.5, -0.4), Vector3(6.0, 2.6, 3.4), 0.05, 12, 7)
	# Hood.
	var hc := o + Vector3(0, shoulder + 5.2, 0.4)
	_blob(st, hc, Vector3(3.6, 4.4, 3.6), 0.04, 14, 9)
	_blob(st, hc + Vector3(0, 2.6, -0.8), Vector3(2.2, 2.6, 2.4), 0.04, 10, 6)
	# Arms from the shoulders down to the hands on the pommel.
	var hands := o + Vector3(0, 23.0, 5.2)
	for sgn in [-1.0, 1.0]:
		var sh := o + Vector3(sgn * 5.2, shoulder - 0.5, 0.6)
		var el := o + Vector3(sgn * 5.6, 26.0, 3.2)
		_cone(st, sh, el, 1.7, 1.45, 10)
		_cone(st, el, hands + Vector3(sgn * 1.1, 0.4, 0), 1.45, 1.2, 10)
		_blob(st, el, Vector3(1.6, 1.6, 1.6), 0.03, 8, 5)
		_blob(st, hands + Vector3(sgn * 1.0, 0.3, 0.2), Vector3(1.35, 1.6, 1.3), 0.06, 8, 5)
	var mat := rock_material(false).duplicate() as ShaderMaterial
	mat.set_shader_parameter("stone_a", Color(0.70, 0.62, 0.52))
	mat.set_shader_parameter("stone_b", Color(0.62, 0.55, 0.47))
	mat.set_shader_parameter("stone_c", Color(0.76, 0.70, 0.60))
	mat.set_shader_parameter("stone_d", Color(0.56, 0.50, 0.44))
	mat.set_shader_parameter("band_scale", 0.12)
	mat.set_shader_parameter("streaks", 0.9)
	mat.set_shader_parameter("moss_amount", 0.45)
	_commit(st, mat, "Warden")
	# The sword: pommel above the hands, guard below, blade into the plinth.
	var sw := SurfaceTool.new()
	sw.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sc := o + Vector3(0, 0, 5.4)
	_blob(sw, sc + Vector3(0, 26.6, 0), Vector3(1.1, 1.1, 1.1), 0.02, 10, 6)
	_cone(sw, sc + Vector3(0, 20.6, 0), sc + Vector3(0, 25.8, 0), 0.6, 0.6, 8)
	_box(sw, sc + Vector3(0, 20.2, 0), Vector3(8.0, 1.0, 1.3))
	_box(sw, sc + Vector3(0, 19.4, 0), Vector3(2.4, 0.8, 1.0))
	# Blade: tapering, with a central ridge.
	var tip := sc + Vector3(0, 3.5, 0)
	var top := sc + Vector3(0, 19.0, 0)
	for sgn in [-1.0, 1.0]:
		_q(sw, top + Vector3(sgn * 1.1, 0, 0), top + Vector3(0, 0, 0.35), tip + Vector3(0, 0, 0.3), tip + Vector3(sgn * 0.8, 0, 0))
		_q(sw, top + Vector3(sgn * 1.1, 0, 0), tip + Vector3(sgn * 0.8, 0, 0), tip + Vector3(0, 0, -0.3), top + Vector3(0, 0, -0.35))
	var swm := mat.duplicate() as ShaderMaterial
	swm.set_shader_parameter("stone_a", Color(0.58, 0.60, 0.62))
	swm.set_shader_parameter("stone_b", Color(0.52, 0.55, 0.58))
	swm.set_shader_parameter("stone_c", Color(0.64, 0.66, 0.66))
	swm.set_shader_parameter("stone_d", Color(0.48, 0.50, 0.52))
	_commit(sw, swm, "WardenSword")
	# The dark inside of the hood, and two embers for eyes.
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_blob(dark, hc + Vector3(0, -0.4, 2.6), Vector3(2.3, 2.9, 1.3), 0.02, 12, 7)
	_commit(dark, ArtStyle.toon(Color(0.05, 0.05, 0.08), {"rim_strength": 0.0}), "WardenHood", false)
	var eyes := SurfaceTool.new()
	eyes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sgn in [-1.0, 1.0]:
		_blob(eyes, hc + Vector3(sgn * 0.85, 0.1, 3.75), Vector3(0.38, 0.22, 0.12), 0.0, 8, 5)
	_commit(eyes, ArtStyle.glow(Color(1.0, 0.78, 0.42), 5.0), "WardenEyes", false)
	var el := OmniLight3D.new()
	el.position = hc + Vector3(0, 0, 4.5)
	el.light_color = Color(1.0, 0.75, 0.4)
	el.light_energy = 1.2
	el.omni_range = 8.0
	root.add_child(el)
	# Braziers burning on the plinth's front corners.
	for sgn in [-1.0, 1.0]:
		var bp := o + Vector3(sgn * 8.5, 3.3, 4.2)
		var bst := SurfaceTool.new()
		bst.begin(Mesh.PRIMITIVE_TRIANGLES)
		_cone(bst, bp, bp + Vector3(0, 1.4, 0), 0.35, 0.25, 8)
		_cone(bst, bp + Vector3(0, 1.4, 0), bp + Vector3(0, 2.1, 0), 0.5, 1.0, 10)
		_commit(bst, ArtStyle.toon(Color(0.22, 0.2, 0.2), {"specular_strength": 0.5}), "Brazier")
		var fire := SurfaceTool.new()
		fire.begin(Mesh.PRIMITIVE_TRIANGLES)
		_blob(fire, bp + Vector3(0, 2.4, 0), Vector3(0.7, 0.9, 0.7), 0.15, 8, 5)
		_commit(fire, ArtStyle.glow(Color(1.0, 0.55, 0.2), 6.0), "BrazierFire", false)
		root.add_child(TownFx.motes(bp + Vector3(0, 3.2, 0), 0.8, Color(1.0, 0.6, 0.25), 24))
		var fl := OmniLight3D.new()
		fl.position = bp + Vector3(0, 3.0, 0.5)
		fl.light_color = Color(1.0, 0.6, 0.3)
		fl.light_energy = 2.2
		fl.omni_range = 16.0
		root.add_child(fl)
	var plinth := StaticBody3D.new()
	plinth.name = "WardenPlinth"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(22, 6, 14)
	cs.shape = bs
	cs.position = o + Vector3(0, -1.0, -1.0)
	plinth.add_child(cs)
	root.add_child(plinth)
	Carving.board(root, Transform3D(Basis(Vector3.RIGHT, -0.12), o + Vector3(0, 1.4, 5.9)), Vector3(6.4, 1.5, 0.4),
		"The Warden\nwho kept the road before the outpost", false, "slab", "stone_dark", 120.0)


func _box(st: SurfaceTool, c: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	var p := [c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z)]
	for f in [[4, 5, 6, 7], [1, 0, 3, 2], [5, 1, 2, 6], [0, 4, 7, 3], [7, 6, 2, 3], [0, 1, 5, 4]]:
		_q(st, p[f[0]], p[f[1]], p[f[2]], p[f[3]])


## Quad a-b-c-d counter-clockwise seen from outside.
func _q(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, c, b, a, d, c]:
		st.add_vertex(v)


# ---------------------------------------------------------------- flags

func _prayer_flags() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := [Color(0.75, 0.16, 0.16), Color(0.95, 0.75, 0.25), Color(0.2, 0.5, 0.65), Color(0.95, 0.92, 0.82), Color(0.3, 0.55, 0.3)]
	var line := SurfaceTool.new()
	line.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strings: Array = []
	for i in t.legs - 1:
		var L: Dictionary = t._legs[i]
		var xe: float = L["x0"] + L["dir"] * (t.leg_length + 2.6)
		var y1: float = L["y1"]
		var lamp := Vector3(xe, y1 + 2.5, t.cliff_z + t.face_d(xe, y1) + 0.6)
		var xr: float = xe - L["dir"] * 9.0
		var anchor := Vector3(xr, y1 + 9.0, t.cliff_z + t.face_d(xr, y1 + 9.0) + 0.2)
		strings.append([lamp + Vector3(0, 0.3, 0), anchor])
	# Over the camp at the bottom.
	var d0: float = t._legs[0]["dir"]
	var cx: float = t.start_point.x
	strings.append([Vector3(cx - d0 * 6.0, t._y0 + 5.0, t.cliff_z + t.face_d(cx - d0 * 6.0, t._y0 + 5.0) + 0.2),
		Vector3(cx + d0 * 4.0, t._y0 + 4.2, t.cliff_z + t.face_d(cx + d0 * 4.0, t._y0 + 4.2) + 0.2)])
	var n := 0
	for s in strings:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var count := int(a.distance_to(b) / 0.75)
		var sag := a.distance_to(b) * 0.08
		var prev := a
		for k in range(1, count + 1):
			var f := float(k) / count
			var p := a.lerp(b, f) + Vector3(0, -sag * 4.0 * f * (1.0 - f), 0)
			_cone(line, prev, p, 0.02, 0.02, 3)
			if k < count:
				var c: Color = cols[n % cols.size()]
				n += 1
				st.set_color(c)
				var along := (p - prev).normalized() * 0.28
				var p0 := p - along
				var p1 := p + along
				var tip := p + Vector3(0, -0.55, 0)
				for vx in [[p0, Vector2(0, 0)], [p1, Vector2(1, 0)], [tip, Vector2(0.5, 1)]]:
					st.set_uv(vx[1])
					st.add_vertex(vx[0])
			prev = p
	var cloth := ArtStyle.cloth(Color.WHITE, Color.WHITE, {"use_vertex_color": true, "trim_width": 0.0, "flutter": 0.18})
	var mi := _commit(st, cloth, "PrayerFlags", false)
	mi.material_override = cloth
	_commit(line, ArtStyle.toon(Color(0.6, 0.5, 0.36)), "FlagLines", false)


# ---------------------------------------------------------------- birds

class Flock extends Node3D:
	var speed := 0.12

	func _process(delta: float) -> void:
		rotate_y(speed * delta)


func _bird_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Body along -Z (forward), wings out along X.
	for v in [Vector3(0, 0, -0.6), Vector3(0.12, 0, 0.1), Vector3(-0.12, 0, 0.1),
			Vector3(-0.12, 0, 0.1), Vector3(0.12, 0, 0.1), Vector3(0, 0, 0.5),
			Vector3(0.1, 0, -0.2), Vector3(1.2, 0.05, 0.15), Vector3(0.1, 0, 0.2),
			Vector3(-0.1, 0, -0.2), Vector3(-0.1, 0, 0.2), Vector3(-1.2, 0.05, 0.15)]:
		st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _birds() -> void:
	var mid := (t._x_lo + t._x_hi) * 0.5
	var mesh := _bird_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = BIRD_SHADER
	for f in [[Vector3(mid - 10.0, t._y0 + 34.0, t.cliff_z + 55.0), 30.0, 7, 0.16],
			[Vector3(mid + 70.0, t._y0 - 18.0, t.cliff_z + 120.0), 55.0, 9, -0.09],
			[Vector3(t.falls_x, t.falls_top - 30.0, t.cliff_z + 40.0), 20.0, 5, 0.22],
			[Vector3(mid - 120.0, t._y0 + 70.0, t.cliff_z + 90.0), 40.0, 6, 0.12]]:
		var flock := Flock.new()
		flock.name = "Birds"
		flock.position = f[0]
		flock.speed = f[3]
		flock.rotation.y = rng.randf() * TAU
		root.add_child(flock)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = f[2]
		for k in f[2]:
			var a := rng.randf() * TAU
			var r: float = f[1] * rng.randf_range(0.8, 1.15)
			var pos := Vector3(cos(a) * r, rng.randf_range(-3.0, 3.0), sin(a) * r)
			# Face along the circle (direction of travel for +Y spin is -tangent).
			var fwd := Vector3(-sin(a), 0, cos(a)) * (-1.0 if f[3] > 0.0 else 1.0)
			var b := Basis.looking_at(fwd, Vector3.UP).rotated(fwd, 0.25 * signf(f[3])).scaled(Vector3.ONE * rng.randf_range(0.9, 1.4))
			mm.set_instance_transform(k, Transform3D(b, pos))
			mm.set_instance_custom_data(k, Color(rng.randf(), 0, 0, 0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flock.add_child(mmi)


# ---------------------------------------------------------------- clouds

var _mist_mat: ShaderMaterial
var _quad: QuadMesh


func _mist_puff(p: Vector3, size: float, density: float) -> void:
	if _mist_mat == null:
		_mist_mat = ShaderMaterial.new()
		_mist_mat.shader = MIST_SHADER
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	var m := _mist_mat
	if absf(density - 0.75) > 0.01:
		m = _mist_mat.duplicate()
		m.set_shader_parameter("density", density)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(size, size * 0.55, 1.0)
	mi.position = p
	root.add_child(mi)


func _clouds() -> void:
	var mid := (t._x_lo + t._x_hi) * 0.5
	# A sea of cloud under the bottom camp: the climb starts above the weather.
	for k in 34:
		var x := mid + rng.randf_range(-260.0, 260.0)
		var z := t.cliff_z + rng.randf_range(15.0, 190.0)
		var y: float = t._y0 - rng.randf_range(28.0, 60.0)
		_mist_puff(Vector3(x, y, z), rng.randf_range(45.0, 95.0), rng.randf_range(0.55, 0.85))
	# Thin wisps drifting against the face, mid climb.
	for k in 12:
		var x := mid + rng.randf_range(-150.0, 150.0)
		var y: float = rng.randf_range(t._y0 + 8.0, t.arrival.y - 30.0)
		var z := t.cliff_z + t._rock_d(x, y) + rng.randf_range(10.0, 30.0)
		_mist_puff(Vector3(x, y, z), rng.randf_range(18.0, 34.0), rng.randf_range(0.25, 0.4))

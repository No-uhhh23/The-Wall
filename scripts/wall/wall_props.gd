class_name WallProps
extends RefCounted
## Mesh and material helpers for the things on the Wall: swept tubes (ribs,
## horns, ropes, chains), stakes, bone, rusted iron, rags. All procedural.

static var _mats := {}


static func mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	match key:
		"bone":
			m = ArtStyle.toon(Color(0.6, 0.55, 0.46), {"paint_strength": 0.2, "paint_scale": 0.3,
				"shadow_tint": Color(0.32, 0.3, 0.45), "rim_strength": 0.15})
		"bone_old":
			m = ArtStyle.toon(Color(0.46, 0.42, 0.36), {"paint_strength": 0.25, "paint_scale": 0.25,
				"shadow_tint": Color(0.3, 0.28, 0.42)})
		"socket":
			m = ArtStyle.toon(Color(0.05, 0.04, 0.06), {"rim_strength": 0.0, "shadow_fill": 0.0})
		"rust":
			m = ArtStyle.toon(Color(0.46, 0.28, 0.19), {"paint_strength": 0.3, "paint_scale": 1.5,
				"specular_strength": 0.25, "specular_glossiness": 24.0})
		"iron":
			m = ArtStyle.toon(Color(0.22, 0.22, 0.25), {"paint_strength": 0.2, "paint_scale": 2.0,
				"specular_strength": 0.4, "specular_glossiness": 40.0})
		"rope":
			m = ArtStyle.toon(Color(0.42, 0.35, 0.25), {"paint_strength": 0.2, "paint_scale": 3.0})
		"wood_rot":
			m = ArtStyle.toon(Color(0.3, 0.24, 0.18), {"paint_strength": 0.3, "paint_scale": 1.2})
		"carcass":
			m = ArtStyle.toon(Color(0.24, 0.17, 0.17), {"paint_strength": 0.3, "paint_scale": 1.0,
				"specular_strength": 0.3, "specular_glossiness": 30.0, "shadow_tint": Color(0.35, 0.2, 0.3)})
		"rag":
			m = ArtStyle.cloth(Color(0.3, 0.26, 0.22), Color(0.2, 0.06, 0.06), {"flutter": 0.35, "flutter_speed": 3.2, "trim_width": 0.15})
		"rag_red":
			m = ArtStyle.cloth(Color(0.42, 0.1, 0.1), Color(0.15, 0.05, 0.05), {"flutter": 0.45, "flutter_speed": 3.6, "trim_width": 0.1})
		"rock_dark":
			m = ArtStyle.toon(Color(0.22, 0.21, 0.24), {"paint_strength": 0.2, "paint_scale": 0.4,
				"shadow_tint": Color(0.25, 0.27, 0.45)})
		_:
			m = ArtStyle.toon(Color(0.5, 0.5, 0.5))
	_mats[key] = m
	return m


## A tube swept along `pts` with radius `radii[i]` at each point.
## Returns mesh arrays for one surface.
static func tube_arrays(pts: PackedVector3Array, radii: PackedFloat32Array, sides: int = 8, cap: bool = true) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var n := pts.size()
	var prev_side := Vector3.UP
	for i in n:
		var t: Vector3
		if i == 0:
			t = pts[1] - pts[0]
		elif i == n - 1:
			t = pts[i] - pts[i - 1]
		else:
			t = pts[i + 1] - pts[i - 1]
		t = t.normalized()
		var side := prev_side - t * prev_side.dot(t)
		if side.length() < 0.01:
			side = Vector3.RIGHT - t * Vector3.RIGHT.dot(t)
		side = side.normalized()
		prev_side = side
		var up := t.cross(side)
		for s in sides:
			var a := TAU * s / sides
			var dir := side * cos(a) + up * sin(a)
			verts.append(pts[i] + dir * radii[i])
			norms.append(dir)
	for i in n - 1:
		for s in sides:
			var a := i * sides + s
			var b := i * sides + (s + 1) % sides
			var c := a + sides
			var d := b + sides
			idx.append_array([a, b, c, b, d, c])
	if cap:
		for end: int in [0, n - 1]:
			var center := verts.size()
			var t2: Vector3 = (pts[1] - pts[0]) if end == 0 else (pts[n - 1] - pts[n - 2])
			t2 = t2.normalized() * (-1.0 if end == 0 else 1.0)
			verts.append(pts[end])
			norms.append(t2)
			for s in sides:
				var a := end * sides + s
				var b := end * sides + (s + 1) % sides
				if end == 0:
					idx.append_array([center, b, a])
				else:
					idx.append_array([center, a, b])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


static func tube_mesh(pts: PackedVector3Array, radii: PackedFloat32Array, mat_key: String, sides: int = 8) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tube_arrays(pts, radii, sides))
	m.surface_set_material(0, mat(mat_key))
	return m


## Adds many tubes into one mesh (one draw call).
static func tubes_mesh(list: Array, mat_key: String, sides: int = 7) -> ArrayMesh:
	if list.is_empty():
		return ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for item in list:
		var arr := tube_arrays(item[0], item[1], sides)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in ids:
			st.set_normal(ns[i])
			st.add_vertex(vs[i])
	var m := st.commit()
	m.surface_set_material(0, mat(mat_key))
	return m


## Points along a curve: quadratic bezier a -> c with control b.
static func bezier(a: Vector3, b: Vector3, c: Vector3, steps: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in steps + 1:
		var t := float(i) / steps
		out.append(a.lerp(b, t).lerp(b.lerp(c, t), t))
	return out


## Radii tapering from r0 to r1 along n points.
static func taper(n: int, r0: float, r1: float, power: float = 1.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n:
		out.append(lerpf(r0, r1, pow(float(i) / maxf(n - 1, 1), power)))
	return out


## A hanging rope or chain: catenary-ish sag from a to b.
static func sag(a: Vector3, b: Vector3, droop: float, steps: int = 12) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in steps + 1:
		var t := float(i) / steps
		out.append(a.lerp(b, t) + Vector3.DOWN * droop * 4.0 * t * (1.0 - t))
	return out


static func mesh_instance(parent: Node, mesh: Mesh, xf: Transform3D, shadows: bool = true, mat_key: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xf
	if mat_key != "":
		mi.material_override = mat(mat_key)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func sphere(parent: Node, pos: Vector3, radius: float, scale: Vector3, mat_key: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 16
	sm.rings = 10
	var b := Basis.from_euler(rot * PI / 180.0) * Basis.from_scale(scale)
	return mesh_instance(parent, sm, Transform3D(b, pos), true, mat_key)


static func cone(parent: Node, pos: Vector3, r0: float, r1: float, length: float, dir: Vector3, mat_key: String, sides: int = 8) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.bottom_radius = r0
	cm.top_radius = r1
	cm.height = length
	cm.radial_segments = sides
	cm.rings = 1
	var y := dir.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var b := Basis(x, y, z)
	return mesh_instance(parent, cm, Transform3D(b, pos + y * length * 0.5), true, mat_key)


## Basis whose +Y points along dir.
static func basis_along(dir: Vector3, roll: float = 0.0) -> Basis:
	var y := dir.normalized()
	var ref := Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y)
	return Basis(x, y, z).rotated(y, roll)


## rock_mesh for things the size of a hill (the ridges beside the outpost).
## Same overall shape, but cut about every `cell` metres instead of into 8
## giant faces, with uneven ledges, upright ribs and broken relief measured in
## metres, so it does not read as a big rounded box.
static func crag_mesh(size: Vector3, rock_seed: int, roughness: float = 0.22, cell := 4.5) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = rock_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 2.2
	n.fractal_octaves = 3
	var rib := FastNoiseLite.new()   # in metres
	rib.seed = rock_seed + 77
	rib.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rib.frequency = 1.0 / 26.0
	rib.fractal_octaves = 3
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	bm.subdivide_width = clampi(int(size.x / cell), 4, 18)
	bm.subdivide_height = clampi(int(size.y / cell), 8, 40)
	bm.subdivide_depth = clampi(int(size.z / cell), 4, 18)
	var arr := bm.get_mesh_arrays()
	var src: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	# Weld the box's six sides, so normals run smoothly over its edges.
	var slot := {}
	var remap := PackedInt32Array()
	remap.resize(src.size())
	var verts := PackedVector3Array()
	var shift := rib.get_noise_1d(900.0) * 3.0
	for i in src.size():
		var v := src[i]
		var key := Vector3i((v * 10000.0).round())
		if slot.has(key):
			remap[i] = slot[key]
			continue
		slot[key] = verts.size()
		remap[i] = verts.size()
		var dir := v.normalized()
		var r := v.lerp(dir * 0.62, 0.45)
		var m := v * size
		var d := n.get_noise_3dv(v) * roughness
		# Ledges of uneven height; each one juts out by its own amount.
		var t := v.y * 7.0 + n.get_noise_2d(v.x, v.z) * 2.0 + rib.get_noise_2d(m.y * 0.6, 50.0) * 1.6 + shift
		d += (t - floorf(t) - 0.5) * (0.03 + 0.05 * absf(rib.get_noise_2d(floorf(t) * 90.0, m.x + m.z)))
		r *= 1.0 + d
		r.x *= lerpf(1.0, 0.7, clampf(v.y + 0.5, 0.0, 1.0))
		r.z *= lerpf(1.0, 0.8, clampf(v.y + 0.5, 0.0, 1.0))
		# Upright ribs and gullies, a few metres deep.
		var rb := 1.0 - absf(rib.get_noise_3d(m.x * 1.6, m.y * 0.35, m.z * 1.6)) * 2.2
		var out := Vector3(dir.x, 0.0, dir.z)
		verts.append(r * size + out * rb * minf(3.5, minf(size.x, size.z) * 0.12))
	var src_idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	for i in range(0, src_idx.size(), 3):
		var a := remap[src_idx[i]]
		var b := remap[src_idx[i + 1]]
		var c := remap[src_idx[i + 2]]
		src_idx[i] = a
		src_idx[i + 1] = b
		src_idx[i + 2] = c
		var fnm := (verts[c] - verts[a]).cross(verts[b] - verts[a])
		norms[a] += fnm
		norms[b] += fnm
		norms[c] += fnm
	for i in norms.size():
		norms[i] = norms[i].normalized()
	var out_arr := []
	out_arr.resize(Mesh.ARRAY_MAX)
	out_arr[Mesh.ARRAY_VERTEX] = verts
	out_arr[Mesh.ARRAY_NORMAL] = norms
	out_arr[Mesh.ARRAY_INDEX] = src_idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr)
	return mesh


## A craggy boulder/outcrop filling roughly a box of `size` (centred on the
## origin): a rounded box pushed in and out by noise, with horizontal strata
## and a few flat-cut facets so it reads as broken rock, not a blob.
static func rock_mesh(size: Vector3, rock_seed: int, roughness: float = 0.22) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = rock_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 2.2
	n.fractal_octaves = 3
	var cut := FastNoiseLite.new()
	cut.seed = rock_seed + 77
	cut.noise_type = FastNoiseLite.TYPE_CELLULAR
	cut.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	cut.frequency = 1.6
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	bm.subdivide_width = 7
	bm.subdivide_height = 9
	bm.subdivide_depth = 7
	var src: PackedVector3Array = bm.get_mesh_arrays()[Mesh.ARRAY_VERTEX]
	var src_idx: PackedInt32Array = bm.get_mesh_arrays()[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cache := {}
	for i in src_idx:
		var v: Vector3 = src[i]
		var key := v.snapped(Vector3.ONE * 0.001)
		var p: Vector3
		if cache.has(key):
			p = cache[key]
		else:
			var dir := v.normalized()
			# Rounded box: halfway between the cube and a sphere.
			var r := v.lerp(dir * 0.62, 0.45)
			var d := n.get_noise_3dv(v * 1.0) * roughness
			# Strata: little ledges up the height.
			d += (fposmod(v.y * 7.0 + n.get_noise_2d(v.x, v.z) * 2.0, 1.0) - 0.5) * 0.05
			# Flat-cut facets: snap the radius per cell.
			var c := cut.get_noise_3dv(v)
			r *= 1.0 + d + c * 0.08
			# Taper toward the top so outcrops lean into crags.
			r.x *= lerpf(1.0, 0.7, clampf(v.y + 0.5, 0.0, 1.0))
			r.z *= lerpf(1.0, 0.8, clampf(v.y + 0.5, 0.0, 1.0))
			p = r * size
			cache[key] = p
		st.add_vertex(p)
	st.index()
	st.generate_normals()
	return st.commit()

class_name SecretBuilder
extends RefCounted
## Builds the stone, rock and dressing of one hidden place with TownMesh (one
## mesh and one static body per place). Moving parts (chests, doors, lids,
## puzzle pieces) are made by SecretPlace; this returns where they go.
##
## Forms (SecretCatalog "form"):
##   grotto     a rock mound with a passage into a domed chamber ("deep":
##              a bigger cavern with stalagmites and two side chests). The mouth
##              is sealed per "seal": cracked (break it), illusory (walk
##              through the rock), falls (behind a waterfall), moon (opens at
##              night), open.
##   ring       a ruined round platform with a casket on a dais, ringed by the
##              puzzle pieces (braziers, bells, statues, runes).
##   spire      a rock pillar with footholds spiralling up to a nest.
##   buried     a cairn, a marker and a patch of dug earth.
##   vault      a big grotto with a carved facade, warden statues and seven
##              sigil sockets over a sealed door.
##   shelf      (outpost) steps down the cliff behind the stream's waterfall.
##   crack      (outpost) a crevice of fallen slabs at the foot of the Wall.
##   moonstone  (outpost) a tablet by the Moonwell that shows a chart at night.
##
## Local frame: the place root sits on the ground, the way in is along +Z.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
var tm := TownMesh.new()
var rng := RandomNumberGenerator.new()
var root: Node3D
var def: Dictionary
var th: Dictionary
var ground: Callable      # world (x, z) -> y
var probe: Callable       # world from, world to -> Vector3 hit or null (outpost only)
var anchors := {}
var _lights: Array = []   # [local pos, colour, range, energy]
var _noise := FastNoiseLite.new()


static func build(node: Node3D, place: Dictionary, ground_fn: Callable, seed_value: int, probe_fn: Callable = Callable()) -> Dictionary:
	var b := SecretBuilder.new()
	b.root = node
	b.def = place
	b.th = SecretCatalog.theme(place.get("theme", "vale"))
	b.ground = ground_fn
	b.probe = probe_fn
	b.rng.seed = seed_value
	b._noise.seed = seed_value
	b._noise.frequency = 0.35
	match String(place.form):
		"grotto":
			if place.get("deep", false):
				await b._grotto(7.6, 1.6, String(place.get("seal", "open")), true)
				await b._cavern_extras(Vector3(0, 0, -3.0), 7.6)
			else:
				await b._grotto(5.6, 1.35, String(place.get("seal", "open")))
		"ring": await b._ring()
		"spire": await b._spire()
		"buried": await b._buried()
		"vault": await b._vault()
		"shelf": await b._shelf()
		"crack": await b._crack()
		"moonstone": await b._moonstone()
	await Pace.rest("secret: shaped")
	SecretMats.commit(b.tm, node, "Stone", true)
	for l in b._lights:
		var light := OmniLight3D.new()
		light.position = l[0]
		light.light_color = l[1]
		light.omni_range = l[2]
		light.light_energy = l[3]
		light.distance_fade_enabled = true
		light.distance_fade_begin = 90.0
		light.distance_fade_length = 30.0
		node.add_child(light)
	return b.anchors


## Ground under a local point, relative to the root.
func _g(x: float, z: float) -> float:
	if not root.is_inside_tree():
		return 0.0 # the place was left mid-build; this work is thrown away
	var w := root.global_transform * Vector3(x, 0, z)
	return float(ground.call(w.x, w.z)) - root.global_position.y


func _rock(p: Vector3, s: Vector3, mat: String = "", rough := 0.3) -> void:
	_crag(p, s, mat if mat != "" else String(th.rock), rough)


## A block of rock: broken along a few planes, its edges worn round, bent by
## noise, the bottom a little flat. `rough` below 0.15 is a smooth mound.
func _crag(c: Vector3, r: Vector3, mat: String, rough := 0.3, sides := 18, rings := 12) -> void:
	var flat_y := -r.y * 0.6
	var cuts: Array[Plane] = []
	if rough >= 0.12:
		var seed_at := tm.xf * c
		for k in 8:
			var n := Vector3(_noise.get_noise_2d(seed_at.x * 3.0 + k * 31.0, seed_at.z * 3.0), _noise.get_noise_2d(seed_at.z * 3.0 + k * 47.0, seed_at.y * 3.0) * 0.8,
					_noise.get_noise_2d(seed_at.y * 3.0 - k * 59.0, seed_at.x * 3.0))
			if n.length() > 0.02:
				cuts.append(Plane(n.normalized(), 0.68 + 0.26 * absf(sin(seed_at.x * 1.7 + k * 2.4))))
	var pts := PackedVector3Array()
	for i in rings + 1:
		var phi := PI * float(i) / rings
		for j in sides:
			var a := TAU * j / sides
			var n := Vector3(sin(phi) * cos(a), cos(phi), sin(phi) * sin(a))
			var sum := exp(-9.0 * 1.1)
			for cut in cuts:
				var along := n.dot(cut.normal)
				if along > 0.05:
					sum += exp(-9.0 * cut.d / along)
			var k := 1.0 if cuts.is_empty() else -log(sum) / 9.0
			var q := n * r * k
			var w := tm.xf * (c + q)
			q *= 1.0 + _noise.get_noise_3dv(w * 0.3) * rough * 1.6 + _noise.get_noise_3dv(w * 1.3) * rough * 0.25
			if q.y < flat_y:
				q.y = flat_y + (q.y - flat_y) * 0.25
			pts.append(c + q)
	var nrm := PackedVector3Array()
	nrm.resize(pts.size())
	for i in rings + 1:
		for j in sides:
			var east := pts[i * sides + (j + 1) % sides] - pts[i * sides + posmod(j - 1, sides)]
			var south := pts[mini(i + 1, rings) * sides + j] - pts[maxi(i - 1, 0) * sides + j]
			var n := east.cross(south)
			if i == 0 or i == rings or n.length_squared() < 1e-10:
				n = Vector3(0, 1.0 if i < rings / 2 else -1.0, 0)
			elif n.dot(pts[i * sides + j] - c) < 0.0:
				n = -n
			nrm[i * sides + j] = n.normalized()
	for i in rings:
		for j in sides:
			var a := i * sides + j
			var b := i * sides + (j + 1) % sides
			tm.quad(pts[a], pts[b], pts[b + sides], pts[a + sides], mat, [], [nrm[a], nrm[b], nrm[b + sides], nrm[a + sides]])


func _ftri(a: Vector3, b: Vector3, d: Vector3, centre: Vector3, mat: String) -> void:
	var fn := (b - a).cross(d - a)
	if fn.length_squared() < 1e-10:
		return
	fn = fn.normalized()
	if fn.dot((a + b + d) / 3.0 - centre) < 0.0:
		fn = -fn
	tm.tri(a, b, d, mat, [], [fn, fn, fn])


func _shape_box(c: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var s := BoxShape3D.new()
	s.size = size
	tm.add_shape(s, Transform3D(Basis(Vector3.UP, yaw), c))


## A walkable slab from a to b (centres of its top edge ends), width w.
func _ramp(a: Vector3, b: Vector3, w: float, mat: String, thick := 0.5) -> void:
	var d := b - a
	var flat := Vector3(d.x, 0, d.z)
	var length := d.length()
	if length < 0.05:
		return
	var yaw := atan2(flat.x, flat.z)
	var pitch := -atan2(d.y, flat.length())
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var c := (a + b) * 0.5 - basis.y * thick * 0.5
	tm.push(Transform3D(basis, c))
	tm.box(Vector3.ZERO, Vector3(w, thick, length + 0.1), mat)
	tm.pop()


func _light(p: Vector3, energy := 1.6, rng_m := 10.0, col: Variant = null) -> void:
	_lights.append([p, col if col is Color else th.light, rng_m, energy])


## Small glowing sigil of six points round a centre, on a plane facing +Z.
func _glyph(c: Vector3, r: float, mat: String) -> void:
	tm.box(c, Vector3(r * 0.5, r * 0.5, 0.04), mat, Vector3(0, 0, 45), false)
	for k in 6:
		var a := TAU * k / 6.0
		tm.box(c + Vector3(cos(a) * r, sin(a) * r, 0), Vector3(r * 0.22, r * 0.22, 0.04), mat, Vector3.ZERO, false)


## A carved relief panel facing +Z: border, rows of figures, a glyph.
func _mural(c: Vector3, w: float, h: float) -> void:
	tm.box(c, Vector3(w, h, 0.5), "carved" if th.stone != "stone_black" else "carved_dark")
	tm.box(c + Vector3(0, h * 0.5 - 0.15, 0.2), Vector3(w + 0.3, 0.3, 0.7), String(th.stone))
	tm.box(c + Vector3(0, -h * 0.5 + 0.15, 0.2), Vector3(w + 0.3, 0.3, 0.7), String(th.stone))
	# a procession of little figures walking toward a wall
	var n := int(w / 0.55)
	for k in n:
		var x := -w * 0.5 + 0.35 + k * 0.55
		var fy := c.y - h * 0.18
		tm.box(Vector3(c.x + x, fy, c.z + 0.27), Vector3(0.16, 0.55, 0.05), String(th.stone), Vector3.ZERO, false)
		tm.blob(Vector3(c.x + x, fy + 0.38, c.z + 0.27), Vector3(0.1, 0.1, 0.05), String(th.stone), 6, 3)
	tm.box(Vector3(c.x + w * 0.5 - 0.3, c.y - h * 0.1, c.z + 0.27), Vector3(0.12, h * 0.6, 0.06), String(th.stone), Vector3.ZERO, false)
	_glyph(c + Vector3(0, h * 0.22, 0.27), 0.32, String(th.glow))


# --- Grotto ------------------------------------------------------------------

## Rock mound with an inner chamber of radius R round C = (0, 0, -3) and a
## passage along +Z of half-width hw. Anchors: chest, inner, mouth, approach.
func _grotto(R: float, hw: float, seal: String, big := false) -> void:
	var C := Vector3(0, 0, -3.0)
	var rock := String(th.rock)
	var mouth_z := C.z + R + 6.0
	var top := 5.2 if not big else 6.4
	# sit the floor on the highest ground under the chamber and passage
	var lift := -INF
	for k in 12:
		await Pace.rest("secret: grotto")
		var a := TAU * k / 12.0
		lift = maxf(lift, _g(C.x + sin(a) * (R + 0.5), C.z + cos(a) * (R + 0.5)))
	lift = maxf(lift, _g(0, mouth_z - 1.0))
	root.position.y += maxf(lift - 0.15, 0.0)
	# floor with a skirt down into the hill
	tm.cyl(C + Vector3(0, -4.0, 0), R + 0.9, 4.06, String(th.floor), 20, -1.0, true)
	tm.box(Vector3(0, -2.0 + 0.05, (C.z + R + mouth_z) * 0.5), Vector3(hw * 2.0 + 1.2, 4.0, mouth_z - C.z - R + 1.0), String(th.floor))
	# chamber walls: a ring of crags, gap at +Z
	var n := 16
	for k in n:
		await Pace.rest("secret: grotto")
		var a := TAU * k / n
		if absf(wrapf(a, -PI, PI)) < 0.42:
			continue
		var d := Vector3(sin(a), 0, cos(a))
		_rock(C + d * (R + 2.2) + Vector3(0, 2.2, 0), Vector3(rng.randf_range(2.6, 3.0), rng.randf_range(3.4, 3.9), rng.randf_range(2.2, 2.6)), "", 0.22)
		_shape_box(C + d * (R + 1.5) + Vector3(0, 3.0, 0), Vector3(3.6, 7.0, 2.2), a)
	# rock ceiling seen from inside
	for k in 7:
		await Pace.rest("secret: grotto")
		var a := TAU * k / 7.0
		var d := Vector3(sin(a), 0, cos(a)) * (0.0 if k == 0 else R * 0.6)
		_rock(C + d + Vector3(0, top + 1.6, 0), Vector3(3.6, 1.8, 3.6), rock, 0.2)
	# the hill over it all: one sweep of land with rock breaking through
	_crag(C + Vector3(0, top + 1.2, 0), Vector3(R + 1.6, 1.8, R + 1.6), rock, 0.12, 14, 8)
	await _knoll(C, R, top, mouth_z, hw)
	# passage: crags either side, a lintel of rock over it, hill on top
	var pz := C.z + R - 0.4
	var z := pz + 0.6
	while z < mouth_z + 0.5:
		await Pace.rest("secret: grotto")
		for sx in [-1.0, 1.0]:
			_crag(Vector3(sx * (hw + 2.0), 2.0, z), Vector3(2.2, 3.0, 1.9), _outcrop_mat() if z > mouth_z - 2.6 else rock, 0.3)
		if z < mouth_z - 1.6:   # the hill's face covers the last stretch
			_rock(Vector3(0, top - 0.7 + 1.5, z), Vector3(hw + 2.2, 1.6, 1.7), rock, 0.2)
		z += 2.4
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: grotto")
		_shape_box(Vector3(sx * (hw + 1.4), 2.5, (pz + mouth_z) * 0.5), Vector3(2.0, 5.0, mouth_z - pz + 1.0))
	# vegetation / snow on the mound
	await _mound_dressing(C, R, top)
	# carved door frame at the mouth (old, worn)
	var st := String(th.stone)
	var fz := mouth_z + 0.2
	if seal != "illusory" and seal != "sigils":
		# a worn portal of dressed stones: jambs laid block on block, a heavy
		# lintel, a capstone, every stone a little off true
		for sx in [-1.0, 1.0]:
			tm.push(Transform3D(Basis(Vector3.FORWARD, sx * -0.04), Vector3(sx * (hw + 0.45), 0, fz)))
			tm.hewn(Vector3(0, 1.85, 0), Vector3(0.95, 3.7, 1.05), st, Vector3.ZERO, false, 0.15)
			tm.box(Vector3(0, 2.3, 0.56), Vector3(0.36, 0.36, 0.04), String(th.glow), Vector3(0, 0, 45), false)
			tm.pop()
			tm.hewn(Vector3(sx * (hw + 0.45), 0.12, fz + 0.1), Vector3(1.3, 0.34, 1.35), st, Vector3(0, sx * 3.0, 0), false)
			_shape_box(Vector3(sx * (hw + 0.45), 1.85, fz), Vector3(0.95, 3.7, 1.05))
		tm.hewn(Vector3(0, 3.98, fz + 0.05), Vector3(hw * 2.0 + 2.6, 0.62, 1.25), st, Vector3(0, 0, 1.5), true)
		tm.hewn(Vector3(0, 4.55, fz - 0.2), Vector3(hw * 2.0 + 1.2, 0.5, 0.95), st, Vector3(0, 0, -2.0), false, 0.3)
		_glyph(Vector3(0, 3.98, fz + 0.72), 0.24, String(th.glow))
	# approach ramp down to the ground outside
	var gz := _g(0, mouth_z + 4.5)
	if gz < -0.25 and seal == "sigils":
		var steps := ceili(absf(gz) / 0.32)
		for k in steps:
			var y := -0.32 * (k + 1)
			tm.hewn(Vector3(rng.randf_range(-0.1, 0.1), y + 0.16 - 0.3, mouth_z + 2.9 + k * 0.62), Vector3(hw * 2.0 + 1.6 - k * 0.1, 0.6, 0.7), "ancient", Vector3(0, rng.randf_range(-1.5, 1.5), 0), true, 0.15)
	elif gz < -0.25:
		_ramp(Vector3(0, 0.05, mouth_z + 0.4), Vector3(0, gz + 0.05, mouth_z + 4.5 + absf(gz) * 1.2), hw * 2.0 + 0.6, String(th.stone if seal == "sigils" else th.floor))
	# inside
	await Pace.rest("secret: grotto")
	_mural(C + Vector3(0, 2.3, -R + 1.1), 3.6, 3.0)
	tm.box(C + Vector3(0, 0.28, -R + 2.8), Vector3(2.4, 0.56, 1.5), st)
	tm.box(C + Vector3(0, 0.6, -R + 2.8), Vector3(2.0, 0.08, 1.2), st)
	anchors["chest"] = Transform3D(Basis(), C + Vector3(0, 0.64, -R + 2.8))
	await _chamber_dressing(C, R)
	_light(C + Vector3(0, 3.2, 0.5), 1.7, R * 2.2)
	_light(C + Vector3(0, 1.6, -R + 3.8), 0.9, 5.0)
	anchors["inner"] = C
	anchors["mouth"] = Vector3(0, 0, mouth_z + 0.2)
	anchors["approach"] = Vector3(0, gz, mouth_z + 9.0)
	anchors["hw"] = hw
	anchors["top"] = top
	# illusory seal: rock that looks solid and isn't (no collision)
	if seal == "illusory":
		var fake := TownMesh.new()
		var old := tm
		tm = fake
		for sx in [-1.0, 0.0, 1.0]:
			_rock(Vector3(sx * hw * 0.9, 1.7 + absf(sx) * 0.3, mouth_z + 0.9), Vector3(hw * 0.95, 2.4, 1.1))
		_rock(Vector3(0, 3.6, mouth_z + 1.1), Vector3(hw + 1.2, 1.2, 1.2))
		if th.dress in ["mushrooms", "ivy", "mire", "heather"]:
			tm.blob(Vector3(0.3, 2.6, mouth_z + 1.9), Vector3(1.6, 1.4, 0.4), "ivy", 7, 4)
		await Pace.rest("secret: grotto")
		SecretMats.commit(fake, root, "Illusion", true)
		tm = old
	elif seal == "falls":
		_falls(Vector3(0, top + 3.6, mouth_z + 1.4), hw * 2.0 + 2.4, top + 3.6 - 0.05)
		tm.cyl(Vector3(0, -0.3, mouth_z + 3.0), 3.6, 0.34, "ice_block" if th.dress == "ice" else "spring", 16)


## The hill over a grotto: one continuous sweep of land, not a heap of
## blobs. A height field round the chamber that rises from just under the
## ground to a lumpy crown, ends in a rock face at the mouth (with the door
## left open), and uses the land's own material, so grass, dirt, rock on
## the steep parts and snow come from the terrain shader and the hill melts
## into the ground. Rock outcrops break through its flanks.
func _knoll(C: Vector3, R: float, top: float, mouth_z: float, hw: float) -> void:
	var peak := top + 5.4
	var rx := R + 15.0
	var rz_back := R + 14.0
	var rz_front := (mouth_z - C.z) * 1.9
	var step := 1.1
	var nx := int(ceil(rx * 2.0 / step)) + 1
	var z0 := C.z - rz_back - 0.5
	var nz := int(ceil((mouth_z + 0.3 - z0) / step)) + 1
	var hs := PackedFloat32Array()
	var ts := PackedFloat32Array()
	hs.resize(nx * nz)
	ts.resize(nx * nz)
	for j in nz:
		if j % 6 == 0:
			await Pace.rest("secret: knoll")
		for i in nx:
			var x := -rx + i * step
			var z := minf(z0 + j * step, mouth_z + 0.3)
			var dz := z - C.z
			var a := atan2(x, dz)
			var wob := 1.0 + 0.14 * _noise.get_noise_1d(a * 9.0) + 0.06 * _noise.get_noise_1d(a * 23.0 + 40.0)
			var t := Vector2(x / (rx * wob), dz / ((rz_front if dz > 0.0 else rz_back) * wob)).length()
			var f := 1.0 - smoothstep(0.12, 1.0, t)
			var gl := _g(x, z)
			var lump := _noise.get_noise_2d(x * 0.45 + 300.0, z * 0.45) * 1.2 + _noise.get_noise_2d(x * 1.7, z * 1.7 - 90.0) * 0.25
			var y := lerpf(gl - 0.6, peak, f) + lump * (4.0 * f * (1.0 - f) + 0.25 * f)
			# a ridge over the passage, so the door sits under a brow of hill
			if dz > R - 4.0:
				var brow := (1.0 - smoothstep(hw + 1.2, hw + 5.5, absf(x))) * smoothstep(R - 4.0, R - 1.0, dz)
				y = maxf(y, lerpf(y, top + 2.9 + lump * 0.4, brow))
			hs[j * nx + i] = y
			ts[j * nx + i] = t
	_knoll_grid = [hs, nx, nz, -rx, z0, step]
	var land: Material = SecretMats.land
	var gen = root.get("gen")
	var use_land := land != null and gen != null
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var faces := PackedVector3Array()
	var base := root.global_transform
	for j in nz:
		for i in nx:
			var x := -rx + i * step
			var z := minf(z0 + j * step, mouth_z + 0.3)
			var y := hs[j * nx + i]
			var l := hs[j * nx + maxi(i - 1, 0)]
			var r := hs[j * nx + mini(i + 1, nx - 1)]
			var d := hs[maxi(j - 1, 0) * nx + i]
			var u := hs[mini(j + 1, nz - 1) * nx + i]
			verts.append(Vector3(x, y, z))
			norms.append(Vector3(l - r, 2.0 * step, d - u).normalized())
			cols.append(_land_colour(gen, base * Vector3(x, y, z)))
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			if minf(minf(ts[a], ts[a + 1]), minf(ts[a + nx], ts[a + nx + 1])) > 1.04:
				continue
			for q in [a, a + 1, a + nx, a + 1, a + nx + 1, a + nx]:
				idx.append(q)
				faces.append(verts[q])
	# the face at the mouth: rock down to the ground, open over the door
	var fj := (nz - 1) * nx
	for i in nx - 1:
		var x0 := verts[fj + i].x
		var x1 := verts[fj + i + 1].x
		if ts[fj + i] > 1.04 and ts[fj + i + 1] > 1.04:
			continue
		var door := maxf(absf(x0), absf(x1)) < hw + 0.9 or (x0 < 0.0 and x1 > 0.0)
		var zf := mouth_z + 0.3
		var y0 := 4.7 if door else _g(x0, zf) - 0.4
		var y1 := 4.7 if door else _g(x1, zf) - 0.4
		var k := verts.size()
		for v in [verts[fj + i], verts[fj + i + 1], Vector3(x1, minf(y1, verts[fj + i + 1].y), zf), Vector3(x0, minf(y0, verts[fj + i].y), zf)]:
			verts.append(v)
			norms.append(Vector3(0, 0.15, 1).normalized())
			cols.append(_land_colour(gen, base * v))
		for q in [k, k + 1, k + 2, k, k + 2, k + 3]:
			idx.append(q)
			faces.append(verts[q])
	if use_land:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_INDEX] = idx   # already clockwise seen from above / in front
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, land)
		var mi := MeshInstance3D.new()
		mi.name = "Knoll"
		mi.mesh = am
		root.add_child(mi)
	else:
		var mound := String(th.get("mound", th.rock))
		for q in range(0, idx.size(), 3):
			tm.tri(verts[idx[q]], verts[idx[q + 1]], verts[idx[q + 2]], mound, [], [norms[idx[q]], norms[idx[q + 1]], norms[idx[q + 2]]])
	# its underside, in cave rock, for any gap between the chamber's crags
	var under := String(th.rock)
	for j in nz - 1:
		for i in nx - 1:
			var q := j * nx + i
			if ts[q] > 0.62:
				continue
			for tri in [[q, q + 1, q + nx], [q + 1, q + nx + 1, q + nx]]:
				tm.tri(verts[tri[0]], verts[tri[1]], verts[tri[2]], under, [], [-norms[tri[0]], -norms[tri[1]], -norms[tri[2]]])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	tm.add_shape(shape, Transform3D())
	await Pace.rest("secret: knoll")
	# rock breaking through: a few big outcrops on the flanks, a broken face
	# either side of the mouth, scree at the foot
	var out := _outcrop_mat()
	var n := 7 if R < 7.0 else 9
	for k in n:
		var a := TAU * (k + rng.randf_range(0.2, 0.8)) / n
		if absf(wrapf(a, -PI, PI)) < 0.7:
			continue
		var dist := rng.randf_range(0.45, 0.78)
		var p := C + Vector3(sin(a) * rx * dist, 0, cos(a) * rz_back * dist)
		p.y = _kh(p.x, p.z) - 0.4
		var sz := Vector3(rng.randf_range(1.6, 2.8), rng.randf_range(1.2, 2.4), rng.randf_range(1.5, 2.6))
		_crag(p, sz, out, 0.34)
		if rng.randf() < 0.6:
			var q := p + Vector3(rng.randf_range(-2.4, 2.4), 0, rng.randf_range(-2.4, 2.4))
			q.y = _kh(q.x, q.z) - 0.2
			_crag(q, sz * rng.randf_range(0.35, 0.55), out, 0.3, 12, 8)
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: knoll")
		for k in 3:
			var x: float = sx * (hw + 2.6 + k * 2.3 + rng.randf_range(-0.4, 0.4))
			var h := maxf(_kh(x, mouth_z - 0.5), 1.0)
			_crag(Vector3(x, h * 0.3, mouth_z - 0.3), Vector3(rng.randf_range(1.8, 2.4), h * 0.38 + 0.3, 1.3), out, 0.38, 14, 10)
		for k in 4:
			var q: Vector3 = Vector3(sx * rng.randf_range(hw + 1.6, hw + 7.0), 0, mouth_z + rng.randf_range(0.6, 2.4))
			q.y = _g(q.x, q.z)
			_crag(q, Vector3.ONE * rng.randf_range(0.3, 0.6), out, 0.3, 8, 6)


var _knoll_grid: Array = []


## Height of the knoll at local (x, z) (ground where there is none).
func _kh(x: float, z: float) -> float:
	if _knoll_grid.is_empty():
		return _g(x, z)
	var hs: PackedFloat32Array = _knoll_grid[0]
	var nx: int = _knoll_grid[1]
	var nz: int = _knoll_grid[2]
	var st: float = _knoll_grid[5]
	var fx := clampf((x - float(_knoll_grid[3])) / st, 0.0, nx - 1.001)
	var fz := clampf((z - float(_knoll_grid[4])) / st, 0.0, nz - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var a := lerpf(hs[j * nx + i], hs[j * nx + i + 1], tx)
	var b := lerpf(hs[(j + 1) * nx + i], hs[(j + 1) * nx + i + 1], tx)
	return maxf(lerpf(a, b, tz), _g(x, z))


## Vertex colour for the land shader on a plain mesh: grey = how snowy the
## generator made the ground there (white snow only where the land has it).
func _land_colour(gen, w: Vector3) -> Color:
	if gen == null:
		return Color(0, 0, 0, 1)
	var sz := BeyondWorldGen.SIZE
	var xi := clampi(int(round((w.x + BeyondWorldGen.HALF) / BeyondWorldGen.SPACING)), 0, sz - 1)
	var zi := clampi(int(round((w.z + BeyondWorldGen.HALF) / BeyondWorldGen.SPACING)), 0, sz - 1)
	var s := (zi * sz + xi) * 3
	var g: PackedByteArray = gen.ground
	if s + 2 >= g.size():
		return Color(0, 0, 0, 1)
	var m := minf(g[s], minf(g[s + 1], g[s + 2])) / 255.0
	return Color(m, m, m, 1.0)


## Rock that matches the land's own cliffs (photo-textured), or the theme's.
func _outcrop_mat() -> String:
	if SecretMats.land != null and NatureMats.available():
		return "nature_rock"
	return String(th.rock)


## Deep caves: stalagmites, hanging stalactites, rubble and two side niches
## with chests (anchors.side_chests, turned to face the middle).
func _cavern_extras(C: Vector3, R: float) -> void:
	var rock := String(th.rock)
	var glow := String(th.glow)
	var sides: Array = []
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: cavern_extras")
		var p := C + Vector3(sx * (R - 1.8), 0.05, 1.9)
		sides.append(Transform3D(Basis(Vector3.UP, -sx * PI * 0.5), p))
		# a low niche: rock shoulders either side and a slab over it
		_rock(p + Vector3(sx * 0.9, 1.0, -1.5), Vector3(1.0, 1.2, 0.8), rock, 0.25)
		_rock(p + Vector3(sx * 0.9, 1.0, 1.5), Vector3(1.0, 1.2, 0.8), rock, 0.25)
		_rock(p + Vector3(sx * 1.1, 2.3, 0.0), Vector3(1.2, 0.5, 2.0), rock, 0.2)
		tm.blob(p + Vector3(sx * 0.2, 1.3, 0.0), Vector3(0.05, 0.08, 0.05), glow, 5, 3)
		_light(p + Vector3(-sx * 0.6, 1.2, 0.0), 0.8, 4.5)
	anchors["side_chests"] = sides
	# stalagmites on the floor (kept off the path to the back chest), stalactites above
	for k in 14:
		await Pace.rest("secret: cavern_extras")
		var a := rng.randf() * TAU
		var r := rng.randf_range(R * 0.45, R - 0.8)
		var p := C + Vector3(sin(a) * r, 0, cos(a) * r)
		if absf(p.x) < 1.8 or (absf(p.x) > R - 3.2 and absf(p.z - (C.z + 1.9)) < 2.2):
			continue
		var h := rng.randf_range(0.7, 2.2)
		tm.lathe(p, [Vector2(0, 0), Vector2(h * 0.32, 0.05), Vector2(h * 0.12, h * 0.7), Vector2(0, h)], 6, rock)
		var sh := CylinderShape3D.new()
		sh.radius = h * 0.22
		sh.height = h
		tm.add_shape(sh, Transform3D(Basis(), p + Vector3(0, h * 0.5, 0)))
	for k in 12:
		await Pace.rest("secret: cavern_extras")
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, R - 1.2)
		var p := C + Vector3(sin(a) * r, 6.4 + 0.8, cos(a) * r)
		var h := rng.randf_range(0.6, 1.6)
		tm.lathe(p, [Vector2(0, 0), Vector2(h * 0.28, -0.05), Vector2(h * 0.1, -h * 0.7), Vector2(0, -h)], 6, rock)
	# crystals / mushrooms / embers in clumps by the walls, in the theme's light
	for k in 6:
		await Pace.rest("secret: cavern_extras")
		var a := PI * 0.5 + (k - 2.5) * 0.5 + (PI if k % 2 == 0 else 0.0)
		var p := C + Vector3(sin(a), 0, cos(a)) * (R - 0.9)
		tm.push(Transform3D(Basis(Quaternion(Vector3.UP, (Vector3.UP - Vector3(sin(a), 0, cos(a)) * 0.4).normalized())), p))
		tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.2, 0.1), Vector2(0.15, 0.7), Vector2(0, rng.randf_range(0.9, 1.5))], 6, glow)
		tm.pop()
	_light(C + Vector3(0, 4.0, -R * 0.4), 1.2, R * 1.6)


func _falls(top_centre: Vector3, width: float, height: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Falls"
	var q := QuadMesh.new()
	q.size = Vector2(width, height)
	mi.mesh = q
	mi.position = top_centre - Vector3(0, height * 0.5, 0)
	var sh := load("res://scenes/beyond/materials/beyond_falls.gdshader") as Shader
	if sh:
		var m := ShaderMaterial.new()
		m.shader = sh
		if th.dress == "ice":
			m.set_shader_parameter("water_color", Color(0.85, 0.95, 1.0))
			m.set_shader_parameter("deep_color", Color(0.55, 0.78, 0.95))
		mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var motes := CPUParticles3D.new()
	motes.position = Vector3(top_centre.x, 0.4, top_centre.z + 0.8)
	motes.amount = 40
	motes.lifetime = 2.2
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(width * 0.5, 0.3, 0.5)
	motes.direction = Vector3(0, 1, 0.4)
	motes.spread = 30.0
	motes.initial_velocity_min = 0.4
	motes.initial_velocity_max = 1.2
	motes.gravity = Vector3(0, -0.2, 0)
	motes.scale_amount_min = 0.25
	motes.scale_amount_max = 0.6
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	sm.radial_segments = 6
	sm.rings = 3
	motes.mesh = sm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.95, 0.98, 1.0, 0.35)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	motes.material_override = mm
	root.add_child(motes)


func _mound_dressing(C: Vector3, R: float, top: float) -> void:
	match String(th.dress):
		"ice":
			for k in 7:
				var a := rng.randf() * TAU
				var d := Vector3(sin(a), 0, cos(a))
				var p := C + d * rng.randf_range(R + 3.0, R + 6.5)
				p.y = _kh(p.x, p.z)
				tm.push(Transform3D(Basis(Quaternion(Vector3.UP, (Vector3.UP + d * 0.35).normalized())), p))
				tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.5, 0.2), Vector2(0.4, 1.8), Vector2(0, rng.randf_range(2.4, 4.0))], 6, "ice_block")
				tm.pop()
		"mushrooms", "mire":
			_shrubs(C, R, 5, "leaf_dark" if th.dress == "mushrooms" else "ivy")
			for k in 10:
				var a := rng.randf() * TAU
				var p := C + Vector3(sin(a), 0, cos(a)) * rng.randf_range(R + 4.0, R + 8.0)
				p.y = _kh(p.x, p.z)
				var s := rng.randf_range(0.4, 1.1)
				tm.cyl(p, s * 0.18, s * 1.1, "mushroom_stem", 6)
				tm.lathe(p + Vector3(0, s, 0), [Vector2(0, 0), Vector2(s * 0.7, 0), Vector2(s * 0.5, s * 0.3), Vector2(0, s * 0.45)], 8, "mushroom_glow" if th.dress == "mushrooms" else "mushroom_cap")
		"ivy", "heather":
			_shrubs(C, R, 9, "hedge" if th.dress == "ivy" else "leaf_autumn")
		"sand":
			for k in 6:
				var a := rng.randf() * TAU
				var p := C + Vector3(sin(a), 0, cos(a)) * rng.randf_range(R + 4.0, R + 7.0)
				p.y = _kh(p.x, p.z)
				tm.blob(p, Vector3(2.6, 0.7, 2.0), "sand_plain", 8, 3)
		"embers":
			for k in 8:
				var a := rng.randf() * TAU
				var d := Vector3(sin(a), 0, cos(a))
				var p := C + d * rng.randf_range(R + 4.0, R + 8.0)
				p.y = _kh(p.x, p.z)
				tm.push(Transform3D(Basis(Quaternion(Vector3.UP, (Vector3.UP + d * 0.25).normalized())), p))
				tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.6, 0.2), Vector2(0.35, 2.0), Vector2(0, rng.randf_range(3.0, 5.0))], 5, "obsidian")
				tm.pop()
			for k in 5:
				var q := C + Vector3(-R * 0.5 + k * R * 0.25, 0, -R * 0.3 + k * R * 0.15)
				q.y = _kh(q.x, q.z) + 0.02
				tm.box(q, Vector3(0.22, 0.05, R * 0.3), "ember_seam", Vector3(0, 30 + k * 9, 0), false)
		"crystals", "gold":
			for k in 6:
				var a := rng.randf() * TAU
				var d := Vector3(sin(a), 0, cos(a))
				var p := C + d * rng.randf_range(R + 3.0, R + 7.0)
				p.y = _kh(p.x, p.z)
				var cl := rng.randf_range(3.0, 4.6)
				CrystalCluster.into_town_mesh(tm, p, Vector3.UP + d * 0.4, 0.55, cl, CrystalCluster.palette_for("prism" if th.dress == "crystals" else "crystal"), int(p.x * 131.0 + p.z * 17.0))


## Low bushes bedded into the knoll's flanks and crown (never one big cap).
func _shrubs(C: Vector3, R: float, count: int, mat: String) -> void:
	for k in count:
		var a := TAU * (k + rng.randf_range(0.1, 0.9)) / count
		if absf(wrapf(a, -PI, PI)) < 0.5:
			continue
		var p := C + Vector3(sin(a), 0, cos(a)) * rng.randf_range(R * 0.4, R + 7.5)
		p.y = _kh(p.x, p.z) - 0.15
		var s := rng.randf_range(0.7, 1.3)
		tm.blob(p, Vector3(1.3, 0.75, 1.15) * s, mat, 8, 4)
		tm.blob(p + Vector3(rng.randf_range(-0.9, 0.9), 0.2, rng.randf_range(-0.9, 0.9)) * s, Vector3(0.8, 0.6, 0.75) * s, mat, 7, 4)


func _chamber_dressing(C: Vector3, R: float) -> void:
	var glow := String(th.glow)
	for k in 9:
		await Pace.rest("secret: chamber_dressing")
		var a := PI + (k - 4) * 0.42
		var d := Vector3(sin(a), 0, cos(a))
		var p := C + d * (R - 0.6)
		match String(th.dress):
			"mushrooms", "mire":
				var s := rng.randf_range(0.3, 0.7)
				tm.cyl(p, s * 0.16, s, "mushroom_stem", 6)
				tm.lathe(p + Vector3(0, s * 0.9, 0), [Vector2(0, 0), Vector2(s * 0.6, 0), Vector2(s * 0.45, s * 0.25), Vector2(0, s * 0.4)], 8, "mushroom_glow" if th.dress == "mushrooms" else "bog_glow")
			"ice", "crystals", "gold":
				var cl := rng.randf_range(1.0, 1.8)
				CrystalCluster.into_town_mesh(tm, p, Vector3.UP - d * 0.5, 0.22, cl, CrystalCluster.palette_for(glow if th.dress != "ice" else "crystal"), int(p.x * 131.0 + p.z * 17.0))
			"embers":
				tm.blob(p + Vector3(0, 0.15, 0), Vector3(0.5, 0.2, 0.5), "ember_seam", 6, 3)
			_:
				if k % 2 == 0:
					tm.cyl(p, 0.09, rng.randf_range(0.25, 0.5), "parchment", 6)
					tm.blob(p + Vector3(0, 0.55, 0), Vector3(0.05, 0.09, 0.05), glow, 5, 3)
	# urns and bones
	for k in 4:
		await Pace.rest("secret: chamber_dressing")
		var a := PI + (k - 1.5) * 0.9 + 0.45
		var p := C + Vector3(sin(a), 0, cos(a)) * (R - 1.4)
		tm.lathe(p, [Vector2(0.15, 0), Vector2(0.32, 0.25), Vector2(0.36, 0.5), Vector2(0.18, 0.8), Vector2(0.22, 0.9), Vector2(0, 0.92)], 9, String(th.stone) if k % 2 == 0 else "bronze")
	for k in 5:
		await Pace.rest("secret: chamber_dressing")
		var p := C + Vector3(rng.randf_range(-R * 0.6, R * 0.6), 0.08, rng.randf_range(-R * 0.3, R * 0.5))
		tm.box(p, Vector3(0.5, 0.08, 0.08), "bone", Vector3(0, rng.randf() * 180.0, 0), false)
	tm.blob(C + Vector3(R * 0.45, 0.18, -R * 0.4), Vector3(0.2, 0.2, 0.24), "bone", 7, 4)


# --- Ring --------------------------------------------------------------------

func _ring() -> void:
	var st := String(th.stone)
	var fl := String(th.floor)
	var lift := maxf(0.0, _max_ground(10.5)) 
	root.position.y += lift
	tm.cyl(Vector3(0, -4.0, 0), 10.0, 4.3, fl, 32, -1.0, true)
	tm.cyl(Vector3(0, -4.0, 0), 10.9, 4.1, st, 32, -1.0, true)
	# broken low wall
	for k in 24:
		await Pace.rest("secret: ring")
		var a := TAU * (k + 0.5) / 24.0
		if absf(wrapf(a, -PI, PI)) < 0.3 or rng.randf() < 0.22:
			continue
		var d := Vector3(sin(a), 0, cos(a))
		var h := rng.randf_range(0.5, 1.3)
		tm.box(d * 9.6 + Vector3(0, 0.3 + h * 0.5, 0), Vector3(2.4, h, 0.7), st, Vector3(0, rad_to_deg(a), 0))
		if rng.randf() < 0.35:
			tm.blob(d * 9.6 + Vector3(0, 0.3 + h + 0.1, 0), Vector3(1.0, 0.2, 0.4), "ivy" if th.dress in ["ivy", "mushrooms", "mire", "heather"] else st, 6, 3)
	# pillars, some broken
	for k in 6:
		await Pace.rest("secret: ring")
		var a := TAU * (k + 0.5) / 6.0 + 0.26
		var d := Vector3(sin(a), 0, cos(a))
		var h := rng.randf_range(2.2, 6.0)
		tm.cyl(d * 8.6 + Vector3(0, 0.3, 0), 0.6, h, st, 10, 0.52, true)
		tm.box(d * 8.6 + Vector3(0, 0.45, 0), Vector3(1.6, 0.3, 1.6), st)
		if h > 4.5:
			tm.box(d * 8.6 + Vector3(0, 0.3 + h + 0.18, 0), Vector3(1.5, 0.36, 1.5), st)
		else:
			# the rest of it lies on the ground outside
			var o := d * 13.0
			o.y = _g(o.x, o.z) + 0.5
			tm.push(Transform3D(Basis(Vector3.UP, a + rng.randf_range(0.9, 1.4)) * Basis(Vector3.FORWARD, PI * 0.5), o + Vector3(0, -0.15, 0)))
			tm.cyl(Vector3(0, -1.6, 0), 0.55, 3.2, st, 10)
			tm.pop()
	# dais
	tm.cyl(Vector3(0, 0.3, 0), 2.4, 0.35, st, 20, -1.0, true)
	tm.cyl(Vector3(0, 0.65, 0), 1.8, 0.3, st, 20, -1.0, true)
	anchors["casket"] = Transform3D(Basis(), Vector3(0, 0.95, 0))
	anchors["inner"] = Vector3.ZERO
	anchors["approach"] = Vector3(0, 0, 16.0)
	# the hint stone, just inside the gap, facing the dais
	tm.box(Vector3(0, 0.75, 7.6), Vector3(2.2, 0.9, 0.5), st, Vector3(-20, 0, 0))
	anchors["hint"] = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(20)), Vector3(0, 1.05, 7.35))
	var pz := []
	var n := {"braziers": 5, "bells": 4, "statues": 4, "runes": 5}.get(String(def.get("puzzle", "")), 0) as int
	for i in n:
		await Pace.rest("secret: ring")
		var a := TAU * (i + 0.5) / n + PI
		if def.get("puzzle", "") == "runes":
			a = TAU * (i + 0.3) / n + rng.randf_range(-0.2, 0.2)
			var r := rng.randf_range(15.0, 22.0)
			var p := Vector3(sin(a) * r, 0, cos(a) * r)
			p.y = _g(p.x, p.z)
			pz.append(p)
		else:
			pz.append(Vector3(sin(a) * 6.3, 0.3, cos(a) * 6.3))
	anchors["pieces"] = pz
	await _ring_dressing()
	_light(Vector3(0, 3.5, 0), 1.2, 14.0)


func _max_ground(r: float) -> float:
	var m := -INF
	for k in 12:
		var a := TAU * k / 12.0
		m = maxf(m, _g(sin(a) * r, cos(a) * r))
	return maxf(m, _g(0, 0)) - 0.3


func _ring_dressing() -> void:
	match String(th.dress):
		"mushrooms":
			for k in 16:
				var a := rng.randf() * TAU
				var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(11.5, 16.0)
				p.y = _g(p.x, p.z)
				var s := rng.randf_range(0.5, 1.6)
				tm.cyl(p, s * 0.18, s * 1.1, "mushroom_stem", 6)
				tm.lathe(p + Vector3(0, s, 0), [Vector2(0, 0), Vector2(s * 0.7, 0), Vector2(s * 0.5, s * 0.3), Vector2(0, s * 0.45)], 8, "mushroom_glow")
		"sand":
			for k in 10:
				var a := rng.randf() * TAU
				var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(9.0, 15.0)
				p.y = _g(p.x, p.z) - 0.25
				if p.length() > 10.8:
					_crag(p, Vector3(rng.randf_range(1.5, 2.6), 0.6, rng.randf_range(1.2, 2.2)), "sand_plain", 0.2, 8, 4)
			tm.cyl(Vector3(0, 0.95, 0), 0.12, 0.05, "brass", 8)
		"mire":
			for k in 4:
				var a := rng.randf() * TAU
				var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(12.0, 15.0)
				p.y = _g(p.x, p.z)
				tm.blob(p, Vector3(rng.randf_range(0.8, 1.4), 0.3, rng.randf_range(0.8, 1.4)), "stone_mire", 7, 3)
			for k in 18:
				var a := rng.randf() * TAU
				var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(11.0, 17.0)
				p.y = _g(p.x, p.z)
				tm.cyl(p, 0.05, rng.randf_range(1.0, 2.0), "straw", 4)
		"embers":
			for k in 10:
				var a := rng.randf() * TAU
				var d := Vector3(sin(a), 0, cos(a))
				var p := d * rng.randf_range(11.5, 25.0)
				p.y = _g(p.x, p.z)
				tm.push(Transform3D(Basis(Quaternion(Vector3.UP, (Vector3.UP + d * 0.2).normalized())), p))
				tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.7, 0.3), Vector2(0.4, 2.4), Vector2(0, rng.randf_range(3.0, 6.0))], 5, "obsidian")
				tm.pop()
			for k in 5:
				var a := TAU * k / 5.0 + 0.4
				tm.box(Vector3(sin(a) * 5.0, 0.32, cos(a) * 5.0), Vector3(0.18, 0.03, 6.0), "ember_seam", Vector3(0, rad_to_deg(a), 0), false)
		"crystals":
			for k in 7:
				var a := TAU * k / 7.0 + 0.2
				var d := Vector3(sin(a), 0, cos(a))
				var p := d * 12.5
				p.y = _g(p.x, p.z)
				tm.push(Transform3D(Basis(Quaternion(Vector3.UP, (Vector3.UP + d * 0.25).normalized())), p))
				tm.lathe(Vector3(0, -0.5, 0), [Vector2(0, 0), Vector2(0.8, 0.4), Vector2(0.7, 4.0), Vector2(0, rng.randf_range(5.0, 8.0))], 6, "prism" if k % 2 == 0 else "prism_teal", Vector3.ZERO, true)
				tm.pop()
		"heather":
			for k in 9:
				var a := TAU * k / 9.0
				var p := Vector3(sin(a), 0, cos(a)) * 11.6
				p.y = _g(p.x, p.z)
				tm.blob(p + Vector3(0, 0.6, 0), Vector3(0.8, 0.7, 0.8), String(th.stone), 7, 4)
			for k in 12:
				var a := rng.randf() * TAU
				var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(12.0, 17.0)
				p.y = _g(p.x, p.z) + 0.2
				tm.blob(p, Vector3(0.9, 0.45, 0.9), "hedge", 7, 3)


# --- Spire -------------------------------------------------------------------

func _spire() -> void:
	var rock := String(th.rock)
	var st := String(th.stone)
	var radius := func(y: float) -> float: return 4.6 - y * 0.09
	var y := -2.0
	while y < 16.5:
		await Pace.rest("secret: spire")
		var r: float = radius.call(y)
		_rock(Vector3(rng.randf_range(-0.5, 0.5), y + 1.6, rng.randf_range(-0.5, 0.5)), Vector3(r + 0.4, 2.6, r + 0.3), "", 0.25)
		y += 2.4
	var cs := CylinderShape3D.new()
	cs.radius = 3.9
	cs.height = 21.0
	tm.add_shape(cs, Transform3D(Basis(), Vector3(0, 9.5, 0)))
	# footholds spiralling up (a jump each; 0.75 m up, 0.45 m gap)
	var steps := 27
	for k in steps:
		await Pace.rest("secret: spire")
		var a := k * 0.4
		var sy := 0.45 + k * 0.75
		var r: float = radius.call(sy) + 1.15
		var d := Vector3(sin(a), 0, cos(a))
		tm.box(d * r + Vector3(0, sy - 0.22, 0), Vector3(2.0, 0.45, 1.8), st, Vector3(0, rad_to_deg(a), 0))
		tm.box(d * (r - 0.6) + Vector3(0, sy - 0.75, 0), Vector3(1.0, 0.7, 0.9), st, Vector3(0, rad_to_deg(a), 0), false)
	var top := 0.45 + steps * 0.75
	tm.cyl(Vector3(0, top - 0.7, 0), 3.8, 0.7, st, 18, -1.0, true)
	tm.cyl(Vector3(0, top - 1.6, 0), 3.4, 0.9, rock, 14)
	# the nest: twigs, bones and glints
	for k in 22:
		await Pace.rest("secret: spire")
		var a := TAU * k / 22.0
		var d := Vector3(sin(a), 0, cos(a))
		var p := d * rng.randf_range(2.2, 3.0) + Vector3(0, top + 0.2, 0)
		var t := Vector3(-d.z, 0, d.x)
		tm.tube([p - t * 0.9, p + Vector3(0, 0.25, 0), p + t * 0.9], [0.07, 0.09, 0.05], "wood_dark", 5)
	tm.blob(Vector3(0, top + 0.12, 0), Vector3(2.4, 0.2, 2.4), "straw", 10, 3)
	for k in 8:
		await Pace.rest("secret: spire")
		var a := rng.randf() * TAU
		tm.box(Vector3(sin(a), 0, cos(a)) * rng.randf_range(0.8, 2.0) + Vector3(0, top + 0.3, 0), Vector3(0.12, 0.04, 0.12), "gold_glint", Vector3(0, rng.randf() * 90.0, 0), false)
	tm.box(Vector3(1.4, top + 0.3, -0.6), Vector3(0.6, 0.08, 0.1), "bone", Vector3(0, 30, 0), false)
	anchors["chest"] = Transform3D(Basis(Vector3.UP, PI), Vector3(0, top + 0.05, -0.8))
	anchors["inner"] = Vector3(0, top, 0)
	anchors["approach"] = Vector3(0, 0, 10.0)
	if th.dress == "crystals":
		for k in 10:
			var a := rng.randf() * TAU
			var d := Vector3(sin(a), 0, cos(a))
			var cy := rng.randf_range(2.0, 18.0)
			var p: Vector3 = d * (float(radius.call(cy)) + 0.3) + Vector3(0, cy, 0)
			tm.push(Transform3D(Basis(Quaternion(Vector3.UP, (d + Vector3.UP * 0.6).normalized())), p))
			tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.4, 0.2), Vector2(0.3, 1.6), Vector2(0, 2.6)], 6, "prism" if k % 2 else "prism_teal")
			tm.pop()
	# fallen footholds at the foot
	for k in 3:
		await Pace.rest("secret: spire")
		var a := rng.randf() * TAU
		var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(6.0, 8.0)
		p.y = _g(p.x, p.z) + 0.15
		tm.box(p, Vector3(2.0, 0.45, 1.8), st, Vector3(rng.randf_range(-15, 15), rng.randf() * 180.0, rng.randf_range(-15, 15)), false)
	_light(Vector3(0, top + 1.5, 0), 1.0, 8.0)


# --- Buried ------------------------------------------------------------------

func _buried() -> void:
	var st := String(th.stone)
	var cp := Vector3(2.4, 0, -1.4)
	cp.y = _g(cp.x, cp.z)
	for k in 3:
		await Pace.rest("secret: buried")
		tm.blob(cp + Vector3(0, 0.25 + k * 0.42, 0), Vector3(0.75 - k * 0.15, 0.24, 0.65 - k * 0.12), String(th.rock), 7, 4)
	# marker: a leaning stake with a rag, or a crooked witch-stake with charms
	var mp := Vector3(-1.8, 0, -1.6)
	mp.y = _g(mp.x, mp.z)
	tm.push(Transform3D(Basis(Vector3.FORWARD, 0.16), mp))
	tm.cyl(Vector3(0, -0.3, 0), 0.08, 2.3, "wood_dark", 6, 0.06)
	tm.box(Vector3(0.18, 1.75, 0), Vector3(0.34, 0.5, 0.03), "cloth_red" if th.dress != "mire" else "cloth_green", Vector3(0, 0, 8), false)
	tm.pop()
	if th.dress == "mire":
		for k in 11:
			var a := TAU * k / 11.0
			var p := Vector3(sin(a), 0, cos(a)) * 3.2
			p.y = _g(p.x, p.z)
			var s := rng.randf_range(0.25, 0.5)
			tm.cyl(p, s * 0.18, s, "mushroom_stem", 6)
			tm.lathe(p + Vector3(0, s * 0.9, 0), [Vector2(0, 0), Vector2(s * 0.6, 0), Vector2(s * 0.45, s * 0.25), Vector2(0, s * 0.4)], 8, "mushroom_cap")
	else:
		for k in 7:
			var a := rng.randf() * TAU
			var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(3.0, 5.0)
			p.y = _g(p.x, p.z)
			tm.blob(p + Vector3(0, 0.15, 0), Vector3(0.4, 0.3, 0.35), st, 6, 3)
	# the dug patch
	var g0 := _g(0, 0)
	tm.blob(Vector3(0, g0 + 0.02, 0), Vector3(1.5, 0.18, 1.3), "earth", 10, 4)
	tm.blob(Vector3(0.9, g0 + 0.1, 0.8), Vector3(0.45, 0.22, 0.4), "earth", 7, 3)
	# an old spade, left behind
	tm.push(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(-1.0, g0 + 0.5, 1.0)))
	tm.cyl(Vector3(0, -0.6, 0), 0.03, 1.1, "wood", 5)
	tm.box(Vector3(0, -0.75, 0), Vector3(0.22, 0.3, 0.03), "iron", Vector3.ZERO, false)
	tm.pop()
	anchors["dig"] = Vector3(0, g0, 0)
	anchors["chest"] = Transform3D(Basis(), Vector3(0, g0 + 0.02, 0))
	anchors["inner"] = Vector3(0, g0, 0)
	anchors["approach"] = Vector3(0, 0, 8.0)


# --- Vault -------------------------------------------------------------------

func _vault() -> void:
	await _grotto(7.4, 1.8, "sigils", true)
	var mouth: Vector3 = anchors.mouth
	var st := String(th.stone)
	var hw: float = anchors.hw
	tm.push(Transform3D(Basis(), mouth))
	# threshold: worn flags, a step down at the front
	tm.hewn(Vector3(0, -0.12, 0.9), Vector3(7.4, 0.36, 1.6), "ancient", Vector3(0, 0, 0.6), true, 0.2)
	tm.hewn(Vector3(0.2, -0.38, 2.2), Vector3(6.2, 0.4, 1.1), "ancient", Vector3(0, 1.5, -0.8), true, 0.35)
	# pilasters either side of the door: stacked blocks, a capital, a plinth
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: vault")
		var x: float = sx * (hw + 0.75)
		tm.hewn(Vector3(x, 0.35, 0.25), Vector3(1.5, 0.7, 1.3), "ancient", Vector3.ZERO, true, 0.0)
		var y := 0.7
		var k := 0
		while y < 4.0:
			var hgt := rng.randf_range(0.62, 0.86)
			tm.hewn(Vector3(x + rng.randf_range(-0.04, 0.04), y + hgt * 0.5, 0.15), Vector3(1.15 if k % 2 == 0 else 1.05, hgt - 0.03, 1.0), "ancient", Vector3(0, rng.randf_range(-2, 2), rng.randf_range(-1.2, 1.2)), false)
			y += hgt
			k += 1
		tm.hewn(Vector3(x, 4.35, 0.25), Vector3(1.5, 0.5, 1.25), "ancient", Vector3(0, 0, sx * 1.5), false)
		_shape_box(Vector3(x, 2.2, 0.15), Vector3(1.2, 4.4, 1.0))
		# heavy buttress of rough slabs where the facade meets the hill
		var bx: float = sx * (hw + 3.9)
		tm.hewn(Vector3(bx, 1.4, -0.2), Vector3(2.0, 2.8, 1.6), "ancient", Vector3(0, sx * 4.0, sx * -2.0), true, 0.25)
		tm.hewn(Vector3(bx - sx * 0.2, 3.9, -0.35), Vector3(1.7, 2.2, 1.4), "ancient", Vector3(0, sx * -3.0, sx * 3.0), true, 0.4)
		tm.hewn(Vector3(bx - sx * 0.5, 5.6, -0.5), Vector3(1.3, 1.3, 1.2), "ancient", Vector3(rng.randf_range(-6, 6), 0, sx * 7.0), false, 0.5)
	# lintel over the door
	tm.hewn(Vector3(0, 4.7, 0.2), Vector3(hw * 2.0 + 0.9, 0.62, 1.05), "ancient", Vector3(0, 0, -0.8), true)
	# the arch: wedge stones round an ellipse, a big keystone at the top
	var ax := hw + 0.8
	var ay := 1.9
	var cy := 4.7
	var n := 11
	for k in n:
		var a0 := lerpf(-PI * 0.5, PI * 0.5, float(k) / n)
		var a1 := lerpf(-PI * 0.5, PI * 0.5, float(k + 1) / n)
		var am := (a0 + a1) * 0.5
		var p := Vector3(sin(am) * ax, cy + cos(am) * ay, 0.2)
		var tang := Vector2(cos(am) * ax, -sin(am) * ay).normalized()
		var roll := rad_to_deg(atan2(tang.y, tang.x))
		var key := k == n / 2
		var length := Vector2(sin(a1) * ax - sin(a0) * ax, cos(a1) * ay - cos(a0) * ay).length()
		tm.hewn(p, Vector3(length - 0.05, 0.95 if not key else 1.35, 1.0 if not key else 1.2), "ancient", Vector3(0, 0, roll), false)
	# tympanum: dark carved stone filling the arch, the Wardens' eye in it
	var fan := 12
	for k in fan:
		var a0 := lerpf(-PI * 0.5, PI * 0.5, float(k) / fan)
		var a1 := lerpf(-PI * 0.5, PI * 0.5, float(k + 1) / fan)
		tm.tri(Vector3(0, cy, -0.15), Vector3(sin(a0) * (ax - 0.3), cy + cos(a0) * (ay - 0.3), -0.15), Vector3(sin(a1) * (ax - 0.3), cy + cos(a1) * (ay - 0.3), -0.15), "carved_dark", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
	tm.blob(Vector3(0, cy + 0.75, -0.1), Vector3(0.62, 0.34, 0.08), "stone_dark", 10, 3)
	_glyph(Vector3(0, cy + 0.75, -0.0), 0.2, String(th.glow))
	# the seven sockets on the arch stones
	var sockets := []
	for k in SecretCatalog.SIGIL_COUNT:
		var a := lerpf(-1.1, 1.1, k / 6.0)
		var p := Vector3(sin(a) * ax, cy + cos(a) * ay, 0.72)
		tm.cyl(p - Vector3(0, 0, 0.1), 0.3, 0.16, "stone_dark", 10)
		tm.cyl(p - Vector3(0, 0, 0.14), 0.38, 0.06, String(th.glow) if k == 3 else "ancient_cut", 12)
		sockets.append(mouth + p + Vector3(0, 0, 0.06))
	anchors["sockets"] = sockets
	# cornice and a frieze of carved panels: the Wardens' march
	await Pace.rest("secret: vault")
	var top := cy + ay + 1.0
	tm.hewn(Vector3(0, top, 0.05), Vector3(hw * 2.0 + 8.2, 0.7, 1.3), "ancient", Vector3(0, 0, 0.7), true, 0.15)
	for k in 7:
		var x := (k - 3) * 1.55
		if absf(x) < 1.0:
			continue
		var py := top - 0.95 if absf(x) > ax + 0.6 else top + 0.75
		tm.box(Vector3(x, py, 0.05), Vector3(1.25, 0.95, 0.4), "carved_dark")
		tm.box(Vector3(x - 0.18, py - 0.08, 0.27), Vector3(0.16, 0.5, 0.05), "ancient_cut", Vector3.ZERO, false)
		tm.blob(Vector3(x - 0.18, py + 0.26, 0.27), Vector3(0.09, 0.1, 0.05), "ancient_cut", 6, 3)
		tm.box(Vector3(x + 0.18, py - 0.02, 0.27), Vector3(0.06, 0.66, 0.05), "ancient_cut", Vector3(0, 0, -8), false)
	tm.hewn(Vector3(0, top + 1.45, -0.25), Vector3(hw * 2.0 + 5.0, 0.6, 1.1), "ancient", Vector3(0, 0, -1.0), false, 0.3)
	# time: fallen stones, ivy down the face, moss in the joints
	for k in 4:
		var q := Vector3(rng.randf_range(-6.5, 6.5), 0, rng.randf_range(2.0, 4.5))
		if absf(q.x) < 2.2:
			q.x += signf(q.x + 0.01) * 2.4
		q.y = _g(q.x, q.z + mouth.z) - mouth.y + 0.2
		tm.hewn(q, Vector3(rng.randf_range(0.7, 1.1), rng.randf_range(0.45, 0.7), rng.randf_range(0.6, 0.9)), "ancient", Vector3(rng.randf_range(-20, 20), rng.randf() * 360.0, rng.randf_range(-25, 25)), false, 0.4)
	for sx in [-1.0, 1.0]:
		var ix: float = sx * rng.randf_range(hw + 2.4, hw + 4.0)
		tm.blob(Vector3(ix, top + 0.38, 0.2), Vector3(1.3, 0.22, 0.75), "cave_moss", 8, 3)
		tm.blob(Vector3(ix * 0.8, 0.75, 0.5), Vector3(0.6, 0.12, 0.5), "cave_moss", 7, 3)
	tm.pop()
	_light(mouth + Vector3(0, cy + 0.6, 1.6), 1.2, 6.0, Color(1.0, 0.8, 0.45))
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: vault")
		_warden_statue(mouth + Vector3(sx * (hw + 2.4), 0.0, 1.9), sx * -0.18, 5.2)
	# inside: two more statues and pillars
	var C: Vector3 = anchors.inner
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: vault")
		_warden_statue(C + Vector3(sx * 4.4, 0.0, -2.0), sx * -0.6, 3.6)
		tm.cyl(C + Vector3(sx * 3.2, 0, 2.6), 0.45, 5.6, st, 10, 0.4, true)
	for k in 14:
		await Pace.rest("secret: vault")
		var p := C + Vector3(rng.randf_range(-5, 5), 0.06, rng.randf_range(-4, 3))
		tm.box(p, Vector3(0.14, 0.04, 0.14), "gold_glint", Vector3(0, rng.randf() * 90.0, 0), false)
	_light(C + Vector3(0, 3.0, -4.0), 1.4, 9.0, Color(1.0, 0.8, 0.45))


func _warden_statue(p: Vector3, yaw: float, h: float) -> void:
	var st := String(th.stone)
	tm.push(Transform3D(Basis(Vector3.UP, yaw), p))
	var s := h / 5.6
	tm.box(Vector3(0, 0.35 * s, 0), Vector3(1.6, 0.7, 1.4) * s, st)
	tm.lathe(Vector3(0, 0.7 * s, 0), [Vector2(0.75, 0), Vector2(0.62, 1.6), Vector2(0.5, 3.0), Vector2(0.62, 3.4), Vector2(0.3, 3.7), Vector2(0, 3.75)].map(func(v): return v * s), 10, st)
	tm.blob(Vector3(0, 4.25 * s, 0), Vector3(0.36, 0.44, 0.38) * s, st, 8, 5)
	tm.lathe(Vector3(0, 4.35 * s, 0), [Vector2(0.44, 0), Vector2(0.4, 0.25), Vector2(0, 0.62)].map(func(v): return v * s), 8, st)
	# great sword held point-down in front
	tm.box(Vector3(0, 2.0 * s, 0.75 * s), Vector3(0.24, 3.0, 0.06) * s, st, Vector3.ZERO, false)
	tm.box(Vector3(0, 3.55 * s, 0.75 * s), Vector3(1.0, 0.16, 0.16) * s, st, Vector3.ZERO, false)
	tm.box(Vector3(0, 3.9 * s, 0.75 * s), Vector3(0.12, 0.6, 0.12) * s, st, Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		tm.tube([Vector3(sx * 0.62, 3.4, 0.1) * s, Vector3(sx * 0.55, 2.8, 0.5) * s, Vector3(sx * 0.14, 3.55, 0.75) * s], [0.2 * s, 0.17 * s, 0.13 * s], st, 6)
	tm.pop()
	var cs := CylinderShape3D.new()
	cs.radius = 0.8 * s
	cs.height = h
	tm.add_shape(cs, Transform3D(Basis(), p + Vector3(0, h * 0.5, 0)))


# --- Outpost: the Smugglers' Shelf ------------------------------------------

## Root at the stream's lip (x = 140). Steps run west under the lip, turn,
## and come back east to a ledge behind the waterfall.
func _shelf() -> void:
	var st := "stone_big"
	var rock := String(th.rock)
	var face := func(lx: float, ly: float) -> float:
		# local z of the cliff face at (lx, ly): probe from out over the drop
		var w := root.global_transform * Vector3(lx, ly, 30.0)
		var w2 := root.global_transform * Vector3(lx, ly, -12.0)
		var hit: Variant = probe.call(w, w2) if probe.is_valid() else null
		if hit is Vector3:
			return (root.global_transform.affine_inverse() * (hit as Vector3)).z
		return 0.0
	var pts := [Vector3(-3.8, -0.15, 0), Vector3(-17.5, -4.9, 0), Vector3(-21.5, -4.9, 0), Vector3(-21.5, -4.9, 0),
		Vector3(-6.5, -9.8, 0), Vector3(-2.0, -9.8, 0)]
	for i in pts.size():
		await Pace.rest("secret: shelf")
		var p: Vector3 = pts[i]
		var fz: float = maxf(face.call(p.x, p.y - 0.6), face.call(p.x, p.y - 2.5))
		pts[i] = Vector3(p.x, p.y, fz + (1.0 if i < 3 else 3.4))
	# flight one (under the lip, going west), landing, flight two (east, further out)
	_ramp(pts[0], pts[1], 1.7, st, 0.45)
	tm.box(Vector3(pts[2].x + 1.6, pts[2].y - 0.22, pts[2].z + 1.2), Vector3(4.6, 0.45, 4.2), st)
	_ramp(pts[3] + Vector3(1.6, 0, 2.4), pts[4], 1.7, st, 0.45)
	# corbels under the steps
	for t in [0.15, 0.5, 0.85]:
		await Pace.rest("secret: shelf")
		var c: Vector3 = (pts[0] as Vector3).lerp(pts[1], t)
		_rock(c + Vector3(0, -1.1, -0.2), Vector3(1.0, 0.9, 0.9), rock)
		var c2: Vector3 = (pts[3] as Vector3 + Vector3(1.6, 0, 2.4)).lerp(pts[4], t)
		_rock(c2 + Vector3(0, -1.2, -0.6), Vector3(1.1, 1.0, 1.6), rock)
	_rock(Vector3(pts[2].x + 1.6, pts[2].y - 1.6, pts[2].z + 0.8), Vector3(2.6, 1.6, 2.2), rock)
	# invisible kerb on the outer edges so nobody steps off by accident
	_kerb(pts[0] + Vector3(0, 0, 0.95), pts[1] + Vector3(0, 0, 0.95))
	_kerb(pts[3] + Vector3(1.6, 0, 2.4 + 0.95), pts[4] + Vector3(0, 0, 0.95))
	# the ledge behind the falls
	var lz: float = face.call(4.0, -10.4)
	var ledge := Vector3(4.0, -9.8, lz + 2.2)
	tm.box(ledge + Vector3(0, -0.3, 0), Vector3(15.0, 0.6, 4.4), st)
	_rock(ledge + Vector3(0, -1.8, 0.2), Vector3(7.8, 1.6, 2.6), rock)
	_kerb(ledge + Vector3(-7.4, 0, 2.1), ledge + Vector3(7.4, 0, 2.1))
	# overhang hood and side buttresses
	_rock(ledge + Vector3(0, 5.2, -1.3), Vector3(8.6, 1.5, 2.3), rock)   # (the stream falls clear of it: stream_lip.gd)
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: shelf")
		_rock(ledge + Vector3(sx * 8.2, 1.8, 0.0), Vector3(1.8, 3.6, 2.4), rock)
	# smugglers' things: crates, a barrel, rope, a lantern on a hook
	tm.box(ledge + Vector3(-4.6, 0.4, -1.0), Vector3(0.9, 0.8, 0.9), "boards", Vector3(0, 12, 0))
	tm.box(ledge + Vector3(-4.0, 1.2, -1.1), Vector3(0.7, 0.7, 0.7), "boards_grey", Vector3(0, -8, 0))
	tm.cyl(ledge + Vector3(-5.6, 0, 0.2), 0.42, 1.0, "wood_dark", 10, 0.38, true)
	tm.lathe(ledge + Vector3(5.2, 0.02, -0.8), [Vector2(0.5, 0), Vector2(0.55, 0.08), Vector2(0.3, 0.12), Vector2(0, 0.14)], 10, "straw")
	tm.cyl(ledge + Vector3(2.8, 2.6, -1.4), 0.04, 0.5, "iron", 5)
	tm.blob(ledge + Vector3(2.8, 2.35, -1.4), Vector3(0.14, 0.2, 0.14), "lantern", 6, 4)
	_light(ledge + Vector3(2.8, 2.2, -1.0), 1.4, 9.0)
	# a hiding boulder at the top of the steps
	_rock(pts[0] + Vector3(-1.8, 1.0, -1.8), Vector3(1.4, 1.1, 1.2), rock)
	anchors["chest"] = Transform3D(Basis(), ledge + Vector3(0.0, 0.0, -1.2))
	anchors["inner"] = ledge
	anchors["approach"] = Vector3(-2.0, 0.0, -6.0)
	anchors["start"] = pts[0]


func _kerb(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var c := (a + b) * 0.5 + Vector3(0, 0.6, 0)
	var s := BoxShape3D.new()
	s.size = Vector3(0.3, 1.4, Vector3(d.x, 0, d.z).length() + 0.4)
	var yaw := atan2(d.x, d.z)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -atan2(d.y, Vector3(d.x, 0, d.z).length()))
	tm.add_shape(s, Transform3D(basis, c))
	# a few rope posts to show the edge
	var n := int(d.length() / 3.0) + 1
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		tm.cyl(p + Vector3(0, -0.1, 0), 0.07, 1.0, "wood_dark", 5)
	for k in n:
		var p0 := a.lerp(b, float(k) / n) + Vector3(0, 0.82, 0)
		var p1 := a.lerp(b, float(k + 1) / n) + Vector3(0, 0.82, 0)
		tm.tube([p0, (p0 + p1) * 0.5 - Vector3(0, 0.15, 0), p1], [0.025, 0.025, 0.025], "straw", 4)


# --- Outpost: the Whispering Crack ------------------------------------------

## Root on the ground just in front of the Wall's face; local -Z is into the
## Wall. Two fallen slabs lean together into a crevice; inside, an altar and a
## carved tablet against the Wall itself.
func _crack() -> void:
	var st := "stone_dark"
	var C := Vector3(0, 0, -1.5)
	tm.cyl(C + Vector3(0, -2.0, 0), 3.6, 2.05, "flagstone", 14, -1.0, true)
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: crack")
		tm.push(Transform3D(Basis(Vector3.FORWARD, sx * 0.34), C + Vector3(sx * 3.2, 3.4, 0.6)))
		_crag(Vector3.ZERO, Vector3(1.15, 5.0, 4.3), "wall_rock", 0.26, 34, 30)
		_shape_box(Vector3.ZERO, Vector3(1.4, 8.0, 6.4))
		tm.pop()
		_crag(C + Vector3(sx * 5.0, 1.2, 1.4), Vector3(2.4, 2.2, 3.4), "wall_rock", 0.3, 30, 20)
		_shape_box(C + Vector3(sx * 5.0, 0.9, 1.4), Vector3(3.2, 2.8, 4.6))
		_crag(C + Vector3(sx * 3.2, 0.6, 4.5), Vector3(1.6, 1.2, 1.2), "wall_rock", 0.3, 26, 16)
		_shape_box(C + Vector3(sx * 3.2, 0.5, 4.5), Vector3(2.1, 1.7, 1.6))
	_crag(C + Vector3(0, 7.6, 0.3), Vector3(2.6, 1.0, 3.6), "wall_rock", 0.3, 28, 18)
	# back: a carved Warden tablet against the Wall
	tm.box(C + Vector3(0, 2.2, -2.7), Vector3(2.6, 3.4, 0.5), "carved_dark")
	_glyph(C + Vector3(0, 2.9, -2.43), 0.36, "rune")
	for k in 4:
		await Pace.rest("secret: crack")
		tm.box(C + Vector3(0, 1.6 - k * 0.28, -2.43), Vector3(1.8 - k * 0.2, 0.06, 0.03), "rune", Vector3.ZERO, false)
	# altar
	tm.box(C + Vector3(0, 0.5, -1.4), Vector3(1.4, 1.0, 0.9), st)
	tm.box(C + Vector3(0, 1.05, -1.4), Vector3(1.7, 0.12, 1.1), st)
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: crack")
		tm.cyl(C + Vector3(sx * 0.65, 1.11, -1.75), 0.06, 0.22, "parchment", 6)
		tm.blob(C + Vector3(sx * 0.65, 1.38, -1.75), Vector3(0.04, 0.07, 0.04), "candle", 5, 3)
	anchors["altar"] = C + Vector3(0, 1.12, -1.3)
	anchors["tablet"] = C + Vector3(0, 1.6, -2.2)
	anchors["inner"] = C
	anchors["approach"] = Vector3(0, 0, 8.0)
	_light(C + Vector3(0, 2.2, -0.6), 1.3, 7.0, Color(0.5, 0.78, 1.0))


# --- Outpost: the Moonwell stone ---------------------------------------------

func _moonstone() -> void:
	tm.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12)), Vector3(0, 0, 0)))
	tm.box(Vector3(0, 0.5, 0), Vector3(1.8, 1.1, 0.5), "stone_big")
	tm.pop()
	tm.blob(Vector3(0.9, 0.2, 0.3), Vector3(0.5, 0.3, 0.4), "stone_big", 6, 3)
	tm.blob(Vector3(-0.7, 0.15, 0.5), Vector3(0.3, 0.2, 0.3), "ivy", 6, 3)
	anchors["face"] = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12)), Vector3(0, 0.55, 0.26))
	anchors["inner"] = Vector3.ZERO
	anchors["approach"] = Vector3(0, 0, 4.0)

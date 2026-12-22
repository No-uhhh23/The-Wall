class_name WallCavern
extends Node3D
## The great fissure in the Wall and the caves behind it (Noah, Dec 20).
##
## One gaping crack splits the foot of the Wall (TheWall fissure_x: the face
## mesh leaves it open). Behind it the rock is a cave you wander through:
## winding tunnels between chambers, forks, a few dead ends. The 16 shafts
## start as plain doorways cut into the cave walls (CarvedDoorway): the easy
## lands near the crack, the hard ones deep in.
##
## The whole cave is one signed distance field (air < 0): the crack, chambers
## and winding tunnels as noisy shapes, cut by an uneven floor, minus a few
## rock columns, plus a short tunnel behind every doorway. It is meshed with
## surface nets on a worker (two grids: the tall crack, the low cave) into
## smooth rock, split into floor (upward faces, own material) and walls.
##
## Local frame = the outpost's (OutpostBuilder adds this at its origin): the
## Wall's face is at z = FACE_Z, the cave lies behind it (-z).

const Pace := preload("res://scripts/ui/loading/load_pace.gd")

const FACE_Z := -300.0
const HW0 := 11.0            ## fissure half width at the foot
const TOP := 95.0            ## fissure height on the face
const CRACK_END := -372.0    ## where the crack's slot gives way to the tunnels
const CELL := 2.5
const MOUTH_END := -313.0   ## where the modelled caves take over from the mouth
const DOOR_FACE := 0.7       ## the rock face lies this far behind a doorway's surround
const DOOR_TOP := 11.0       ## clear height before a doorway (its name stone ends at 9.4)

## Chambers: [centre, radii, doors]. Ordered from the crack inward; doors
## fill in this order, so the easy lands are nearest the crack.
const ROOMS := [
	[Vector3(0, 7, -392), Vector3(24, 12, 18), 2],     # first hall, behind the crack
	[Vector3(-58, 6, -420), Vector3(19, 10, 16), 3],   # west hall
	[Vector3(52, 7, -438), Vector3(22, 11, 17), 3],    # east hall
	[Vector3(-30, 6, -498), Vector3(16, 9, 18), 2],    # low gallery
	[Vector3(-96, 8, -505), Vector3(17, 12, 15), 2],   # far west, up a rise
	[Vector3(70, 9, -525), Vector3(20, 14, 18), 2],    # the deep hall
	[Vector3(10, 7, -590), Vector3(18, 10, 16), 2],    # the last chamber
]
## Tunnels: [room a, room b, radius]. Each winds between them.
const LINKS := [[0, 1, 6.5], [0, 2, 7.0], [1, 3, 6.0], [1, 4, 5.5], [2, 5, 6.5], [3, 6, 6.0], [5, 6, 5.5], [3, 2, 5.0]]
## Dead-end passages to wander into: [from room, toward].
const SPURS := [[4, Vector3(-120, 6, -560)], [2, Vector3(105, 6, -412)], [6, Vector3(-40, 5, -630)]]
## Rock columns left standing in the halls: [x, z, radius].
const COLUMNS := [[-6, -398, 3.2], [58, -446, 3.6], [74, -520, 3.0], [-62, -414, 2.6]]

var fx := 0.0
var shape: WallShape
var doors: Array = []

var _noise := FastNoiseLite.new()
var _caps: Array = []        # [a: Vector3, b: Vector3, r: float, bounds: AABB]
var _door_spots: Array = []  # [pos: Vector3, out: Vector3]
var _pads: Array = []        # doorways as the field sees them: [pos, out, bounds: AABB]
## For walk tests: the bends of each tunnel (Vector2i(room a, room b) ->
## points a..b, cave-local) and which room each doorway opens from.
var tunnels := {}
var door_rooms: Array[int] = []
var _body: StaticBody3D


## spawns: BeyondTravel spawn keys, easiest first. names: shaft names (same order).
func build(p_fx: float, p_shape: WallShape, spawns: Array, names: Array) -> void:
	plan(p_fx, p_shape, spawns.size())
	_body = StaticBody3D.new()
	_body.name = "Collision"
	add_child(_body)
	# The rock is the slow part (seconds): worked out once on all cores, then
	# read back from user://cache while nothing that shapes it changes.
	# Only the mouth is built here, so it stays one with the Wall's face; from
	# MOUTH_END inward the caves are modelled (CaveModel, tools/cave).
	var grids := [[Vector3(-22.5, -5, MOUTH_END - 4.0), Vector3i(18, 42, 11)]]
	var parts: Array = await Pace.cached("cavern_rock", _fingerprint(grids), func() -> Array:
		return grids.map(func(g: Array) -> Array: return _mesh_grid(g[0], g[1])), "cavern: rock")
	# Dark, wet cave rock (the Wall's pale veins made the way in look friendly).
	var rock := CaveDressing.wall_material()
	var ground := CaveDressing.floor_material()
	for k in parts.size():
		_add_mesh("Rock%d" % k, parts[k], rock, ground)   # same rock shader on both, the floor without jointed blocks
	await Pace.rest("cavern: meshes")
	var model := CaveModel.new()
	model.name = "Model"
	add_child(model)
	await model.build(_body)
	CaveDressing.dress(self)
	await Pace.rest("cavern: dressing")
	for k in mini(spawns.size(), _door_spots.size()):
		var spot: Array = _door_spots[k]
		var d := CarvedDoorway.new()
		d.name = "Door%02d" % (k + 1)
		add_child(d)
		d.position = spot[0]
		var out: Vector3 = spot[1]
		d.rotation.y = atan2(out.x, out.z)   # +z out of the doorway, into the cave
		await d.build(ShaftGate.region_for_spawn(spawns[k]), 4177 + k * 31, names[k],
			"to " + String(BeyondTravel.SPAWNS[spawns[k]]["title"]))
		doors.append(d)
		await Pace.rest("cavern: doorway")
	CaveDressing.shade_from_sun(self)


## Works out where the tunnels and the doorways go (no nodes yet).
func plan(p_fx: float, p_shape: WallShape, doorways: int) -> void:
	fx = p_fx
	shape = p_shape
	_noise.seed = 4177
	_noise.frequency = 0.07
	_noise.fractal_octaves = 3
	_plan_tunnels()
	_plan_doors(doorways)


# ------------------------------------------------------------------ the field

## Floor height: uneven everywhere, level with the outpost at the face.
## At the face it starts a little under the outpost ground, so the rock's
## edge never stands up as a lip (it was a 0.2 m, 65 degree ledge that
## stopped everyone walking into the fissure).
func floor_y(x: float, z: float) -> float:
	var ramp := smoothstep(FACE_Z, FACE_Z - 30.0, z)
	# Just under the outpost ground in front of the face, just over it inside
	# (no lip to trip on, and the grass doesn't show through the cave floor).
	var y := lerpf(-0.2, 0.1, smoothstep(FACE_Z + 2.0, FACE_Z - 2.0, z)) + ramp * (1.22 + 0.75 * _noise.get_noise_2d(x * 1.3, z * 1.3) + 0.35 * _noise.get_noise_2d(x * 5.0, z * 5.0))
	# Level before each doorway and along its passage, so no sill is buried.
	for pad: Array in _pads:
		var at: Vector3 = pad[0]
		var out: Vector3 = pad[1]
		var dx := x - at.x
		var dz := z - at.z
		if absf(dx) > 24.0 or absf(dz) > 24.0:
			continue
		var along := dx * out.x + dz * out.z
		var across := dx * out.z - dz * out.x
		var off := Vector2(maxf(absf(across) - 6.5, 0.0), along - clampf(along, -14.0, 6.0)).length()
		y = lerpf(at.y - 0.05, y, smoothstep(0.0, 6.0, off))
	return y


## The rock round a doorway: a flat face just behind the carved surround (the
## surround stands proud of it all round), clear air before it, and a square
## passage behind. Smooth, so the noise never eats into the carving.
func _door_field(p: Vector3, pad: Array) -> float:
	var at: Vector3 = pad[0]
	var out: Vector3 = pad[1]
	var r := p - at
	var along := r.x * out.x + r.z * out.z
	var across := absf(r.x * out.z - r.z * out.x)
	# Bay: from the face out into the cave, narrowing upward like a niche.
	var wide := 6.4 - maxf(r.y - 7.0, 0.0) * 0.35
	var bay := maxf(maxf(across - wide, r.y - DOOR_TOP), maxf(-DOOR_FACE - along, along - 7.0))
	var hall := maxf(maxf(across - 3.3, r.y - 7.2), maxf(-CarvedDoorway.DEPTH - 1.0 - along, along - 1.0))
	return minf(bay, hall)


static func _seg(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Signed distance to the rock: < 0 in the air of the cave.
func sdf(p: Vector3) -> float:
	var d := 1e9
	# The crack: a slot shaped like the hole in the face, its top sinking inward.
	if p.z > CRACK_END - 6.0:
		var t := clampf((FACE_Z - p.z) / (FACE_Z - CRACK_END), 0.0, 1.0)
		var top := lerpf(TOP, 26.0, pow(t, 0.8))
		var yf := clampf(p.y, 0.0, top) * TOP / top
		var half := shape.fissure_half(minf(yf, TOP - 0.01)) + 1.0
		d = maxf(absf(p.x - shape.fissure_centre(yf)) - half, p.y - top)
		d = maxf(d, p.z - (FACE_Z + 3.0))
		d = maxf(d, CRACK_END - 6.0 - p.z)
	for r: Array in ROOMS:
		var rad: Vector3 = r[1]
		var q: Vector3 = (p - (r[0] as Vector3)) / rad
		d = minf(d, (q.length() - 1.0) * minf(rad.x, rad.y))
	for c: Array in _caps:
		var bb: AABB = c[3]
		if bb.has_point(p):
			d = minf(d, _seg(p, c[0], c[1]) - float(c[2]))
	var door := 1e9
	for pad: Array in _pads:
		if (pad[2] as AABB).has_point(p):
			door = minf(door, _door_field(p, pad))
	# Deep in the rock: nothing near can cross the surface (noise is +-1.6,
	# a cell is 2.5 m), so skip the costly part. Most of the grid is here.
	if d > 4.5 and door > 4.5:
		return minf(d, door)
	# Rough walls.
	d += 1.6 * _noise.get_noise_3d(p.x, p.y * 1.4, p.z)
	d = minf(d, door)
	# The floor: nothing below it.
	d = maxf(d, floor_y(p.x, p.z) - p.y)
	for col: Array in COLUMNS:
		var r := float(col[2]) * (1.0 + 0.5 * smoothstep(4.0, 0.0, p.y) + 0.4 * smoothstep(10.0, 22.0, p.y))
		d = maxf(d, r - Vector2(p.x - float(col[0]), p.z - float(col[1])).length())
	return d


## A capsule of air, with the box beyond which it can't matter (see sdf()).
func _cap(a: Vector3, b: Vector3, r: float) -> void:
	var bb := AABB(a, Vector3.ZERO).expand(b).grow(r + 5.0)
	_caps.append([a, b, r, bb])


func _plan_tunnels() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4177
	_cap(Vector3(fx, 7, CRACK_END - 4.0), ROOMS[0][0], 9.0)   # from the crack into the first hall
	for l: Array in LINKS:
		tunnels[Vector2i(l[0], l[1])] = _wind(ROOMS[l[0]][0], ROOMS[l[1]][0], float(l[2]), rng)
	for s: Array in SPURS:
		_wind(ROOMS[s[0]][0], s[1], 4.5, rng)


## A tunnel that wanders between a and b in a few bends.
func _wind(a: Vector3, b: Vector3, r: float, rng: RandomNumberGenerator) -> PackedVector3Array:
	var pts := PackedVector3Array([a])
	var n := 4
	var side := Vector3(-(b - a).z, 0, (b - a).x).normalized()
	var prev := a
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		if i < n:
			p += side * rng.randf_range(-0.22, 0.22) * a.distance_to(b) + Vector3(0, rng.randf_range(-1.5, 2.5), 0)
		_cap(prev, p, r * rng.randf_range(0.85, 1.15))
		prev = p
		pts.append(p)
	return pts


## Doorways: in each room, march out from the middle until the rock, then cut
## a short tunnel behind each door into the field. Easy lands get the first.
func _plan_doors(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	# Doorway 0 (the first, lowest gate) is cut into the side of the crack
	# itself, the first thing you pass on the way in (Noah, Dec 21).
	if n > 0:
		for z: float in [-338.0, -346.0, -330.0, -354.0]:
			if not _door_spots.is_empty():
				break
			for sx: float in [-1.0, 1.0]:
				if _try_door(Vector3(shape.fissure_centre(2.5), 0, z), Vector3(sx, 0, 0), 0):
					break
	for pass_i in 4:
		for ri in ROOMS.size():
			var room: Array = ROOMS[ri]
			var c: Vector3 = room[0]
			var want := int(room[2]) if pass_i == 0 else 1
			var placed := 0
			var tries := 0
			while placed < want and tries < 30 and _door_spots.size() < n:
				tries += 1
				var dir := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
				if _try_door(Vector3(c.x, 0, c.z), dir, ri):
					placed += 1
	if _door_spots.size() < n:
		push_warning("WallCavern: only %d of %d doorways found room" % [_door_spots.size(), n])


## Walks from `from` along `dir` to the rock and cuts a doorway there if the
## rock behind is solid and no other doorway is near. True when placed.
func _try_door(from: Vector3, dir: Vector3, room: int) -> bool:
	var p := from
	var hit := false
	for step in 90:
		p += dir * 0.5
		p.y = floor_y(p.x, p.z) + 2.5
		if sdf(p) > 0.0:
			hit = true
			break
	if not hit:
		return false
	p -= dir * 1.2
	p.y = floor_y(p.x, p.z)
	# Solid rock behind (not a tunnel mouth), and not crowding another door.
	if sdf(p + dir * 6.0 + Vector3(0, 2.5, 0)) < 1.5:
		return false
	for s: Array in _door_spots:
		if (s[0] as Vector3).distance_to(p) < 12.0:
			return false
	# The carved face is flat and 9 m wide: rock all round the passage too.
	var side := Vector3(-dir.z, 0, dir.x)
	for q: Vector3 in [dir * 11.0, dir * 5.0 + side * 5.0, dir * 5.0 - side * 5.0]:
		if sdf(p + q + Vector3(0, 3.0, 0)) < 0.8:
			return false
	_door_spots.append([p, -dir])
	door_rooms.append(room)
	_pads.append([p, -dir, AABB(p - Vector3(16, 4, 16), Vector3(32, DOOR_TOP + 9.0, 32))])
	return true


# ------------------------------------------------------------------ meshing

## Bump when _mesh_grid or _add_mesh's input changes in a way the sdf samples
## below can't see, so the cached rock is built afresh.
const MESH_VERSION := 9


## What the cached rock depends on: the grids, the mesher's version and the
## rock itself, sampled at a few hundred fixed points.
func _fingerprint(grids: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var samples := PackedFloat32Array()
	for g: Array in grids:
		var size := Vector3(g[1]) * CELL
		for i in 400:
			samples.append(snappedf(sdf(g[0] + Vector3(rng.randf(), rng.randf(), rng.randf()) * size), 0.0001))
	return [MESH_VERSION, CELL, grids, samples]


## Surface nets over a grid (origin, cell counts) of CELL-sized cells.
## Returns [verts, normals, floor indices, wall indices].
## The distance field and the normals are shared out over the worker threads.
func _mesh_grid(o: Vector3, n: Vector3i) -> Array:
	var nx := n.x + 1
	var ny := n.y + 1
	var nz := n.z + 1
	var f := PackedFloat32Array()
	f.resize(nx * ny * nz)
	var slabs: Array = []   # one PackedFloat32Array per k, filled in parallel
	slabs.resize(nz)
	var fill := func(k: int) -> void:
		var row := PackedFloat32Array()
		row.resize(nx * ny)
		for j in ny:
			for i in nx:
				row[j * nx + i] = sdf(o + Vector3(i, j, k) * CELL)
		slabs[k] = row
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(fill, nz, -1, true, "cavern field"))
	for k in nz:
		var row: PackedFloat32Array = slabs[k]
		for q in row.size():
			f[k * nx * ny + q] = row[q]
	var vid := PackedInt32Array()
	vid.resize(n.x * n.y * n.z)
	vid.fill(-1)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var corners := [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0),
		Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1)]
	var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
	var vals := PackedFloat32Array()
	vals.resize(8)
	for k in n.z:
		for j in n.y:
			for i in n.x:
				var neg := 0
				for ci in 8:
					var cc: Vector3i = corners[ci]
					vals[ci] = f[((k + cc.z) * ny + j + cc.y) * nx + i + cc.x]
					if vals[ci] < 0.0:
						neg += 1
				if neg == 0 or neg == 8:
					continue
				var sum := Vector3.ZERO
				var cnt := 0
				for e: Array in edges:
					var va := vals[e[0]]
					var vb := vals[e[1]]
					if (va < 0.0) != (vb < 0.0):
						sum += Vector3(corners[e[0]]).lerp(Vector3(corners[e[1]]), va / (va - vb))
						cnt += 1
				var p := o + (Vector3(i, j, k) + sum / cnt) * CELL
				vid[(k * n.y + j) * n.x + i] = verts.size()
				verts.append(p)
				# Gradient from the cell's own corners (no extra field samples).
				norms.append(-Vector3(vals[1] - vals[0] + vals[3] - vals[2] + vals[5] - vals[4] + vals[7] - vals[6],
					vals[2] - vals[0] + vals[3] - vals[1] + vals[6] - vals[4] + vals[7] - vals[5],
					vals[4] - vals[0] + vals[5] - vals[1] + vals[6] - vals[2] + vals[7] - vals[3]).normalized())   # into the air
	var fl := PackedInt32Array()
	var wl := PackedInt32Array()
	# One quad per grid edge that crosses the surface, joining the 4 cells around it.
	for k in range(1, n.z):
		for j in range(1, n.y):
			for i in range(1, n.x):
				var v0 := f[(k * ny + j) * nx + i]
				for axis in 3:
					var v1 := f[((k + (1 if axis == 2 else 0)) * ny + j + (1 if axis == 1 else 0)) * nx + i + (1 if axis == 0 else 0)]
					if (v0 < 0.0) == (v1 < 0.0):
						continue
					var cells: Array
					match axis:
						0: cells = [Vector3i(i, j - 1, k - 1), Vector3i(i, j, k - 1), Vector3i(i, j, k), Vector3i(i, j - 1, k)]
						1: cells = [Vector3i(i - 1, j, k - 1), Vector3i(i - 1, j, k), Vector3i(i, j, k), Vector3i(i, j, k - 1)]
						_: cells = [Vector3i(i - 1, j - 1, k), Vector3i(i, j - 1, k), Vector3i(i, j, k), Vector3i(i - 1, j, k)]
					var q := PackedInt32Array()
					for c: Vector3i in cells:
						q.append(vid[(c.z * n.y + c.y) * n.x + c.x] if c.x < n.x and c.y < n.y and c.z < n.z else -1)
					if q.has(-1):
						continue
					for t: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
						var a: Vector3 = verts[t[0]]
						var want: Vector3 = norms[t[0]] + norms[t[1]] + norms[t[2]]
						var ids := PackedInt32Array(t)
						# Facing: the smoothed cell normals usually say which way the
						# air is, the grid edge always does. Where they disagree (folded
						# quads in tight creases) the triangle is emitted both ways, so
						# no face is culled into a hole.
						var gn := (verts[t[2]] - a).cross(verts[t[1]] - a)   # Godot's front face
						var air := Vector3(1 if axis == 0 else 0, 1 if axis == 1 else 0, 1 if axis == 2 else 0) * (-1.0 if v0 < 0.0 else 1.0)
						var by_cells := gn.dot(want) >= 0.0
						var by_edge := gn.dot(air) >= 0.0
						if not by_cells:
							ids = PackedInt32Array([t[0], t[2], t[1]])
						if by_cells != by_edge:
							ids.append_array(PackedInt32Array([ids[0], ids[2], ids[1]]))
						if want.normalized().y > 0.62:   # (packed arrays copy on assign: append in place)
							fl.append_array(ids)
						else:
							wl.append_array(ids)
	# Smooth normals: the per-cell gradient is coarse, and under toon light it
	# showed as a checkerboard of 2.5 m squares. Area-weighted face normals
	# shared by every vertex read as smooth rock.
	var acc := PackedVector3Array()
	acc.resize(verts.size())
	for list: PackedInt32Array in [fl, wl]:
		for t in range(0, list.size(), 3):
			var a := verts[list[t]]
			var fn := (verts[list[t + 2]] - a).cross(verts[list[t + 1]] - a)
			for e in 3:
				acc[list[t + e]] += fn
	for v in verts.size():
		if acc[v].length_squared() > 1e-8:
			norms[v] = acc[v].normalized()
	return [verts, norms, fl, wl]


func _add_mesh(nm: String, part: Array, rock: Material, floor_mat: Material) -> void:
	var m := ArrayMesh.new()
	var verts: PackedVector3Array = part[0]
	for s in 2:
		var idx: PackedInt32Array = part[2 + s]
		if idx.is_empty():
			continue
		var uv := PackedVector2Array()
		var col := PackedColorArray()
		for p: Vector3 in verts:
			uv.append(Vector2(p.x, p.z) if s == 0 else Vector2(p.x + p.z * 0.7, p.y + p.z * 0.3))
			var sh := 0.7 + 0.3 * clampf(1.0 - p.y / 30.0, 0.0, 1.0)
			col.append(Color(sh, sh * 0.97, sh))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = part[1]
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_INDEX] = idx
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(m.get_surface_count() - 1, floor_mat if s == 0 else rock)
	if m.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	# The rock faces inward, so the sun meets the back of the roof: cast from
	# both sides or daylight falls straight through onto the cave floor.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(mi)
	var cs := CollisionShape3D.new()
	var shp := ConcavePolygonShape3D.new()
	shp.set_faces(m.get_faces())
	shp.backface_collision = true
	cs.shape = shp
	_body.add_child(cs)


## Cave floor: rough worn bedrock, dark silt and grit in the hollows, damp
## moss here and there (ancient_stone.gdshader, rock-cut style).
func _floor_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ShaftGate.SHADER
	m.set_shader_parameter("style", 3)
	m.set_shader_parameter("base_color", Color(0.44, 0.4, 0.35))
	m.set_shader_parameter("groove_color", Color(0.07, 0.06, 0.05))
	m.set_shader_parameter("tint_variation", 0.0)
	m.set_shader_parameter("pigment_amount", 0.0)
	m.set_shader_parameter("relief", 1.6)
	m.set_shader_parameter("wear", 0.7)
	m.set_shader_parameter("crack_amount", 0.55)
	m.set_shader_parameter("moss_amount", 0.22)
	m.set_shader_parameter("moss_color", Color(0.2, 0.24, 0.14))
	m.set_shader_parameter("lichen_amount", 0.05)
	m.set_shader_parameter("cover_amount", 0.3)
	m.set_shader_parameter("cover_color", Color(0.22, 0.2, 0.17))
	m.set_shader_parameter("streak_amount", 0.0)
	m.set_shader_parameter("glow_energy", 0.0)
	return m


## Light in each chamber: a dim warm glow, and in a few a cold shaft falling
## from a crack in the roof (the strong lights the cave is read by).
const SHAFT_ROOMS := [0, 2, 4, 6]

func _lights() -> void:
	for ri in SHAFT_ROOMS:
		_shaft((ROOMS[ri][0] as Vector3), (ROOMS[ri][1] as Vector3).y)
	for r: Array in ROOMS:
		var l := OmniLight3D.new()
		l.position = (r[0] as Vector3) + Vector3(0, 3, 0)
		l.light_color = Color(1.0, 0.72, 0.48)
		l.light_energy = 3.2
		l.omni_range = 30.0
		l.omni_attenuation = 0.9
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.distance_fade_length = 30.0
		add_child(l)


func _shaft(c: Vector3, ry: float) -> void:
	var top := c + Vector3(0, ry * 0.85, 0)
	var h := top.y - floor_y(c.x, c.z)
	var sp := SpotLight3D.new()
	sp.position = top
	sp.rotation.x = -PI * 0.5
	sp.light_color = Color(0.78, 0.86, 1.0)
	sp.light_energy = 9.0
	sp.spot_range = h + 8.0
	sp.spot_angle = 20.0
	sp.spot_angle_attenuation = 0.6
	sp.distance_fade_enabled = true
	sp.distance_fade_begin = 90.0
	sp.distance_fade_length = 30.0
	add_child(sp)
	# The beam itself: a faint additive cone, brightest at the roof.
	var cone := CylinderMesh.new()
	cone.top_radius = 0.9
	cone.bottom_radius = 0.9 + tan(deg_to_rad(16.0)) * h
	cone.height = h
	cone.radial_segments = 20
	cone.cap_top = false
	cone.cap_bottom = false
	var m := ShaderMaterial.new()
	m.shader = BEAM
	cone.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = cone
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = top - Vector3(0, h * 0.5, 0)
	add_child(mi)


const BEAM := preload("res://scenes/wall/materials/cave_beam.gdshader")

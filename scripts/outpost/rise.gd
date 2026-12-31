@tool
class_name Rise
extends RefCounted
## The land climbing to the Wall (Noah, Dec 30: "the land between the edge of the
## main part of the town and the wall should start sloping up", so that the
## fissure stands on the horizon and the whole town can see you hike up to it).
## Nothing until the north end of the plaza; from there it steepens softly to
## GRADE (about 8 degrees), climbs steadily through the last houses and the
## Wallwood, and is level again for the last stretch, so everything at the foot
## of the Wall (the Wall, the fissure, the caves) is simply lifted by H.
##
## In town it is part of the lie of the land (town_levels.gd); north of that
## OutpostBuilder builds the Wallwood at y 0 and then bends it onto the climb
## (lift_tree); the Wall and the caves are placed H higher.

const GRADE := 0.145
const Z_START := -80.0    ## 0 south of here
const Z_STEADY := -120.0  ## GRADE from here ...
const Z_EASE := -252.0    ## ... to here
const Z_TOP := -276.0     ## H from here to the Wall
const H := GRADE * ((Z_START - Z_STEADY) * 0.5 + (Z_STEADY - Z_EASE) + (Z_EASE - Z_TOP) * 0.5)


static func at(z: float) -> float:
	if z >= Z_START:
		return 0.0
	var h := 0.0
	var u := Z_START - maxf(z, Z_STEADY)
	h += GRADE * u * u / (2.0 * (Z_START - Z_STEADY))
	h += GRADE * maxf(Z_STEADY - maxf(z, Z_EASE), 0.0)
	var v := clampf(Z_EASE - z, 0.0, Z_EASE - Z_TOP)
	h += GRADE * (v - v * v / (2.0 * (Z_EASE - Z_TOP)))
	return h


## Land of height `h` with the climb laid over it: whichever is higher, with a
## soft join, so a terrace runs into the hillside without a dip or a crease.
static func over(h: float, z: float) -> float:
	if z >= Z_START:
		return h
	var r := at(z)
	return pow(pow(maxf(h, 0.0), 4.0) + pow(r, 4.0), 0.25)


## How far something lying on the climb at z leans with it (radians about +X).
static func lean(z: float) -> float:
	return atan((at(z - 1.0) - at(z + 1.0)) * 0.5)


## The brook comes down the climb in pools and short rapids, not on a tilted
## sheet: its level at z (0 where it leaves the climb).
const POOL := 9.3        ## metres of the way down (along z) from one rapid to the next
const RAPID := 0.24      ## the share of that the water runs fast, at the upper end: the pools lie into the hill
const SPRING_FOOT := -173.0   ## north of the last rapid: the pool under the Moonwell's lip

static func brook(z: float) -> float:
	if z >= Z_START:
		return 0.0
	if z <= SPRING_FOOT:
		return at(SPRING_FOOT) + 0.36 * smoothstep(0.0, 2.5, SPRING_FOOT - z)
	var u := (Z_START - z) / POOL
	var k := floorf(u)
	var low := at(Z_START - k * POOL)
	var high := at(Z_START - (k + 1.0) * POOL)
	return lerpf(low, high, 0.25 * (u - k) + 0.75 * smoothstep(1.0 - RAPID, 1.0, u - k))


## 0 in the wood, 1 on the open heath that runs up the middle of the climb from
## the last houses to the fissure: nothing tall grows there, so the fissure's
## foot, the trail and whoever walks it can be seen from the town.
static func heath(x: float, z: float) -> float:
	if z > -140.0:
		return 0.0
	var side := signf(x) * 1.7
	var half := 25.0 + 5.0 * sin(z * 0.061 + side) + 3.0 * sin(z * 0.143 + side * 2.3) + 7.0 * smoothstep(-235.0, -285.0, z)
	return (1.0 - smoothstep(half, half + 17.0, absf(x))) * smoothstep(-140.0, -160.0, z)


## The lie of the land north of the ring road, over at(): long swells and hollows, and a shallow
## valley up the middle that runs to the fissure. Nothing at the road, nor before the fissure; to either
## side of it the land heaps up against the Wall, on what has come down from it.
static func _swell(x: float, z: float) -> float:
	var m := smoothstep(-200.0, -224.0, z) * (1.0 - smoothstep(-272.0, -290.0, z))
	var a := absf(x)
	var heap := 3.6 * smoothstep(17.0, 30.0, a) * (1.0 - smoothstep(66.0, 82.0, a)) * (0.62 + 0.38 * sin(x * 0.19 + 1.1))
	heap *= pow(smoothstep(-272.0, -295.0, z), 1.4)
	if m <= 0.0:
		return heap
	var side := smoothstep(6.0, 34.0, absf(x))
	var s := 1.2 * sin(x * 0.087 + z * 0.049 + 0.7) + 1.05 * sin(z * 0.118 - x * 0.036 + 2.1)
	s += 0.42 * sin(x * 0.27 + 1.3 * sin(z * 0.09)) * sin(z * 0.23 + 0.8)
	s += 0.5 * (absf(fposmod(z * 0.115 + 0.5 * sin(x * 0.11), 2.0) - 1.0) - 0.5)      # it climbs by steps and hollows, not up a ramp
	return m * (lerpf(0.85, 1.0, side) * s + lerpf(-0.6, 1.8, side)) + heap


## The same as the ground sheets draw it: flat between their corners (OutpostBuilder lays both on this
## grid), so that a trail or a stone put at this height never sinks through one.
const GRID := Vector2(2.5, 2.0)
const _COLS := 481      # x -600 to 600
const _ROWS := 53       # z -302 to -198
static var _grid := PackedFloat32Array()


static func swell(x: float, z: float) -> float:
	if z >= -200.0 or z <= -302.5:      # (behind that is the cave)
		return 0.0
	if _grid.is_empty():
		var g := PackedFloat32Array()
		g.resize(_COLS * _ROWS)
		for j in _ROWS:
			for i in _COLS:
				g[j * _COLS + i] = _swell(i * GRID.x - 600.0, j * GRID.y - 302.0)
		_grid = g
	var u := clampf((x + 600.0) / GRID.x, 0.0, _COLS - 1.001)
	var v := clampf((z + 302.0) / GRID.y, 0.0, _ROWS - 1.001)
	var k := int(v) * _COLS + int(u)
	u -= floorf(u)
	v -= floorf(v)
	var b := _grid[k + 1]
	var c := _grid[k + _COLS]
	if u + v <= 1.0:
		return _grid[k] * (1.0 - u - v) + b * u + c * v
	return _grid[k + _COLS + 1] * (u + v - 1.0) + c * (1.0 - u) + b * (1.0 - v)


## How much of the ground is stones that came down from the Wall: 0 turf, 1 scree.
## (turf_paint.gdshaderinc has the same sum as tp_scree(): change both together.)
static func scree(x: float, z: float) -> float:
	if z > -244.0:
		return 0.0
	var front := -289.0 + 31.0 * Rockfall.beside(x) + 16.0 * (1.0 - smoothstep(40.0, 84.0, absf(x))) + 12.0 * (0.5 + 0.28 * sin(x * 0.19 + 1.1) + 0.22 * sin(x * 0.083 + 2.0)) + 1.6 * sin(x * 0.71) + 0.8 * sin(x * 1.9 + z * 0.7)
	return (1.0 - smoothstep(front - 4.0, front + 2.5, z)) * maxf(smoothstep(11.5, 16.0, absf(x)), 0.8 * smoothstep(-261.0, -272.0, z + 2.0 * sin(x * 0.7)))


## The land north of the ring road.
static func north(x: float, z: float) -> float:
	return at(z) + swell(x, z)


## How it falls: metres of rise per metre toward +x and +z.
static func slope(x: float, z: float) -> Vector2:
	return Vector2(_swell(x + 0.5, z) - _swell(x - 0.5, z), _swell(x, z + 0.5) - _swell(x, z - 0.5) + at(z + 0.5) - at(z - 0.5))


## Puts everything under `root` that was built at y 0 onto the rise. Small
## things move whole (by the middle of their bounds); big merged meshes and
## trimesh colliders are bent vertex by vertex; MultiMesh instances move
## one by one. Doesn't move `root` itself.
static func lift_tree(root: Node) -> void:
	for c in root.get_children():
		_lift(c)


static func _lift(n: Node) -> void:
	if n.has_method(&"settle"):
		n.call(&"settle")
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var box := mi.global_transform * mi.get_aabb()
		if mi.mesh == null or maxf(box.size.x, box.size.z) < 14.0:
			_move(mi, box.get_center())
			return
		_bend_mesh(mi)
	elif n is MultiMeshInstance3D:
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm:
			var inv := mmi.global_transform.affine_inverse()
			for i in mm.instance_count:
				var xf := mmi.global_transform * mm.get_instance_transform(i)
				xf.origin.y += north(xf.origin.x, xf.origin.z)
				mm.set_instance_transform(i, inv * xf)
		return
	elif n is CollisionShape3D:
		var cs := n as CollisionShape3D
		if cs.shape is ConcavePolygonShape3D:
			var faces := (cs.shape as ConcavePolygonShape3D).get_faces()
			var xf := cs.global_transform
			var inv := xf.affine_inverse()
			for i in faces.size():
				var w := xf * faces[i]
				w.y += north(w.x, w.z)
				faces[i] = inv * w
			var shp := ConcavePolygonShape3D.new()
			shp.backface_collision = (cs.shape as ConcavePolygonShape3D).backface_collision
			shp.set_faces(faces)
			cs.shape = shp
		else:
			_move(cs, cs.global_position)
		return
	elif n is Node3D and not (n is CollisionObject3D) and n.get_child_count() == 0:
		_move(n as Node3D, (n as Node3D).global_position)   # lights, particles, sounds, markers
		return
	for c in n.get_children():
		_lift(c)


static func _move(n: Node3D, p: Vector3) -> void:
	var r := north(p.x, p.z)
	if r != 0.0:
		n.global_position.y += r


static func _bend_mesh(mi: MeshInstance3D, ground := false) -> void:
	var src := mi.mesh
	var out := ArrayMesh.new()
	var xf := mi.global_transform
	var inv := xf.affine_inverse()
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if ground else PackedVector3Array()
		for i in v.size():
			var w := xf * v[i]
			if ground:
				var d := slope(w.x, w.z)
				nrm[i] = Vector3(-d.x, 1.0, -d.y).normalized()
			w.y += north(w.x, w.z)
			v[i] = inv * w
		if ground:
			arr[Mesh.ARRAY_NORMAL] = nrm
		arr[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays((src as ArrayMesh).surface_get_primitive_type(s) if src is ArrayMesh else Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(s, src.surface_get_material(s))
	mi.mesh = out
	for c in mi.get_children():
		_lift(c)

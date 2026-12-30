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


## Puts everything under `root` that was built at y 0 onto the rise. Small
## things move whole (by the middle of their bounds); big merged meshes and
## trimesh colliders are bent vertex by vertex; MultiMesh instances move
## one by one. Doesn't move `root` itself.
static func lift_tree(root: Node) -> void:
	for c in root.get_children():
		_lift(c)


static func _lift(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var box := mi.global_transform * mi.get_aabb()
		if mi.mesh == null or box.size.z < 14.0:
			_move(mi, box.get_center().z)
			return
		_bend_mesh(mi)
	elif n is MultiMeshInstance3D:
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm:
			var inv := mmi.global_transform.affine_inverse()
			for i in mm.instance_count:
				var xf := mmi.global_transform * mm.get_instance_transform(i)
				xf.origin.y += at(xf.origin.z)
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
				w.y += at(w.z)
				faces[i] = inv * w
			var shp := ConcavePolygonShape3D.new()
			shp.backface_collision = (cs.shape as ConcavePolygonShape3D).backface_collision
			shp.set_faces(faces)
			cs.shape = shp
		else:
			_move(cs, cs.global_position.z)
		return
	elif n is Node3D and not (n is CollisionObject3D) and n.get_child_count() == 0:
		_move(n as Node3D, (n as Node3D).global_position.z)   # lights, particles, sounds, markers
		return
	for c in n.get_children():
		_lift(c)


static func _move(n: Node3D, z: float) -> void:
	var r := at(z)
	if r != 0.0:
		n.global_position.y += r


static func _bend_mesh(mi: MeshInstance3D) -> void:
	var src := mi.mesh
	var out := ArrayMesh.new()
	var xf := mi.global_transform
	var inv := xf.affine_inverse()
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var w := xf * v[i]
			w.y += at(w.z)
			v[i] = inv * w
		arr[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays((src as ArrayMesh).surface_get_primitive_type(s) if src is ArrayMesh else Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(s, src.surface_get_material(s))
	mi.mesh = out
	for c in mi.get_children():
		_lift(c)

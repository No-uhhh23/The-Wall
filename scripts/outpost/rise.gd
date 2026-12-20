class_name Rise
extends RefCounted
## The land rising toward the Wall (Noah, Dec 19: "the land going towards the
## wall should slope up a bit, so from the outpost you get a good view of the
## wall"). Level under the town; from just north of the ring road a soft
## S-curve climbs H metres (never steeper than about 7 degrees) through the
## Wallwood, then it is level again for the last stretch, so everything at the
## foot of the Wall (the Wall, the fissure, the caves) is lifted by H.
##
## OutpostBuilder builds the Wallwood at y 0 and then bends it onto the rise
## (lift_tree); the Wall and the caves are simply placed H higher.

const Z_START := -198.0   ## level (0) south of here: the town
const Z_TOP := -276.0     ## H from here to the Wall
const H := 7.0


static func at(z: float) -> float:
	return H * smoothstep(Z_START, Z_TOP, z)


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

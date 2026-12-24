extends RefCounted
## Gives a mesh put together in code what an imported model gets by itself: corners that touching triangles
## share, so each is worked out once and not up to six times, and coarser versions for the distance, which
## Godot then picks by how much of a difference they would make on the screen. Without them every leaf and
## every nail is drawn whole however far away, and once more for each distance of the sun's shadow.
##
## Pure work, safe on a worker; 30,000 triangles take 30 to 40 ms.


## Adds a surface made of loose triangles to `out`, with shared corners and (`coarser`) versions for afar.
## `least`: the share of its triangles a version must still have. Leaves are taken away one by one, so with
## few left a plant turns thin, which Godot's estimate of the difference does not see.
static func add_surface(out: ArrayMesh, arrays: Array, coarser := true, least := 0.0) -> void:
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.index()
	arrays = st.commit_to_arrays()
	var versions := {}
	if coarser:
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		im.generate_lods(60.0, 25.0, [])
		var enough := int(least * (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size())
		for k in im.get_surface_lod_count(0):
			var corners := im.get_surface_lod_indices(0, k)
			if corners.size() >= enough:
				versions[im.get_surface_lod_size(0, k)] = corners
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], versions)


## `mesh` again, material and name of every surface kept. `coarser`: which surfaces get versions for afar,
## the first so many, or one 0 or 1 for each. It reads the mesh back: on a worker, give Pace.on_worker `pump`.
static func of(mesh: ArrayMesh, coarser: Variant = 99) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		add_surface(out, mesh.surface_get_arrays(i), i < coarser if coarser is int else coarser[i] == 1)
		out.surface_set_material(i, mesh.surface_get_material(i))
		out.surface_set_name(i, mesh.surface_get_name(i))
	return out

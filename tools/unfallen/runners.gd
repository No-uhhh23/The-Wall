extends SceneTree
## Casts the nearest of those who ran as real bodies: people of the game and a
## courser caught mid-stride, each one plain mesh with levels of detail, facing +Z
## with its feet at 0, into models/beyond/unfallen/runner_N.res. Shown by
## scripts/beyond/unfallen/unfallen_runners.gd.
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tools/unfallen/runners.gd

const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const TO := "res://models/beyond/unfallen/runner_%d.res"
const PEOPLE := [["life", "female"], ["metal", "male"], ["water", "female"], ["shadow", "male"], ["life", "male"], ["water", "male"]]
const MOST := 9000        # triangles close by

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	rng.seed = 77
	var w := Node3D.new()
	root.add_child(w)
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	w.add_child(ground)
	var bodies: Array[Node3D] = []
	for i in PEOPLE.size():
		var a: Adventurer = load("res://scenes/characters/npc.tscn").instantiate()
		a.class_id = PEOPLE[i][0]
		a.sex = PEOPLE[i][1]
		w.add_child(a)
		a.position = Vector3(i * 6.0, 0.05, 0)
		for brain in ["NpcBrain", "NpcCombatBrain"]:
			if a.has_node(brain):
				a.get_node(brain).process_mode = Node.PROCESS_MODE_DISABLED
		Wardrobe.stranger(a, rng)
		a.rotation.y = PI
		bodies.append(a)
	var rig: Node3D = load("res://scripts/mounts/mount_rig.gd").new()
	w.add_child(rig)
	var look: Variant = MountCatalog.get_mount("courser").look
	rig.setup(look) if rig.has_method("setup") else rig.build(look)
	rig.rotation.y = PI
	rig.set("move_speed", 12.0)
	bodies.append(rig)
	for f in 100:
		for i in bodies.size():
			if bodies[i] is Adventurer:
				bodies[i].move_intent = Vector3(0, 0, 1)
				bodies[i].wants_sprint = true
			if f == 46 + (i * 17) % 50:
				bodies[i].process_mode = Node.PROCESS_MODE_DISABLED
		await physics_frame
		await process_frame
	for i in bodies.size():
		_cast(bodies[i], TO % i)
	OS.kill(OS.get_process_id())


func _cast(body: Node3D, path: String) -> void:
	var v := PackedVector3Array()          # three to a triangle
	var home := Transform3D(Basis.IDENTITY, body.global_position).affine_inverse()
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var mesh: Mesh = m.mesh
		if m.skin and m.get_node_or_null(m.skeleton) is Skeleton3D:
			mesh = m.bake_mesh_from_current_skeleton_pose()
		var at := home * m.global_transform
		for s in mesh.get_surface_count():
			if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var from := mesh.surface_get_arrays(s)
			var pts: PackedVector3Array = at * (from[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			if from[Mesh.ARRAY_INDEX] == null:
				v.append_array(pts)
			else:
				for i: int in from[Mesh.ARRAY_INDEX]:
					v.append(pts[i])
	# Where one stands does not matter for a cast: weld by place, then smooth.
	var welded := SurfaceTool.new()
	welded.begin(Mesh.PRIMITIVE_TRIANGLES)
	welded.set_smooth_group(0)
	var low := INF
	for p in v:
		low = minf(low, p.y)
	for p in v:
		welded.add_vertex((p - Vector3(0, low, 0)).snapped(Vector3.ONE * 0.0015))
	welded.index()
	welded.generate_normals()
	var a := welded.commit_to_arrays()
	var full: int = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	for l in im.get_surface_lod_count(0):
		var fewer := im.get_surface_lod_indices(0, l)
		if fewer.size() / 3 <= MOST:
			a[Mesh.ARRAY_INDEX] = fewer
			break
	# Drop what the lighter shape no longer uses.
	var lean := SurfaceTool.new()
	lean.create_from_arrays(a)
	lean.deindex()
	lean.index()
	var out := ImporterMesh.new()
	out.add_surface(Mesh.PRIMITIVE_TRIANGLES, lean.commit_to_arrays())
	out.generate_lods(60.0, 25.0, [])
	var res := out.get_mesh()
	print("RUNNER ", path, " ", full, " -> ", res.surface_get_array_index_len(0) / 3, " box ", res.get_aabb(), " saved ", ResourceSaver.save(res, path, ResourceSaver.FLAG_COMPRESS))

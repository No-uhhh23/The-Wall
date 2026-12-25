extends SceneTree
## Is a great rock at the rim solid where one sees it? Rays from above and from all sides meet the drawn mesh and its
## collision (tools/sculpt/bake_monuments.gd); where the collision lies more than a metre deeper, one walks into the rock.
##   godot --headless --path . --script res://tests/solid_rocks_test.gd [-- rim_dyke wonder_ship ...]      about 40 s

const DIR := "res://models/beyond/"
const FROM_ABOVE := 90      # rays along each side of the square
const MOST := 7.0           # per cent of the rays


func _initialize() -> void:
	_run.call_deferred()


func _body(faces: PackedVector3Array, layer: int) -> StaticBody3D:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.add_child(cs)
	root.add_child(body)
	return body


## How far along the ray the layer is met; INF for never.
func _far(from: Vector3, to: Vector3, layer: int) -> float:
	var hit := root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, layer))
	return from.distance_to(hit.position) if hit else INF


func _run() -> void:
	var names := Array(OS.get_cmdline_user_args())
	if names.is_empty():
		for f in DirAccess.get_files_at(DIR):
			if f.begins_with("rim_") and f.trim_suffix(".remap").ends_with("_shape.res"):
				names.append(f.trim_suffix(".remap").trim_suffix("_shape.res"))
	var bad := 0
	for n: String in names:
		var mesh := load(DIR + n + ".res") as Mesh
		var solid := (load(DIR + n + "_shape.res") as ConcavePolygonShape3D).get_faces()
		var seen := _body(mesh.get_faces(), 1)
		var felt := _body(solid, 2)
		await physics_frame
		await physics_frame
		var box := mesh.get_aabb()
		var mid := box.get_center()
		var wide := maxf(box.size.x, box.size.z)
		var slack := minf(1.0, wide * 0.05)
		var above := Vector2i.ZERO      # rays that met the mesh, rays that went into it
		for i in FROM_ABOVE:
			for k in FROM_ABOVE:
				var p := Vector3(mid.x + ((i + 0.5) / FROM_ABOVE - 0.5) * wide, box.end.y + 5.0, mid.z + ((k + 0.5) / FROM_ABOVE - 0.5) * wide)
				var d := _far(p, Vector3(p.x, 0.0, p.z), 1)
				if d < INF:
					above += Vector2i(1, int(_far(p, Vector3(p.x, box.position.y - 5.0, p.z), 2) > d + slack))
		var beside := Vector2i.ZERO
		for i in 120:
			for k in 12:
				var way := Vector3(cos(TAU * i / 120.0), 0, sin(TAU * i / 120.0)) * wide
				var p := Vector3(mid.x, box.end.y * (k + 0.5) / 14.0, mid.z)
				var d := _far(p + way, p - way, 1)
				if d < INF:
					beside += Vector2i(1, int(_far(p + way, p - way, 2) > d + slack * 2.0))
		var a := 100.0 * above.y / maxi(above.x, 1)
		var b := 100.0 * beside.y / maxi(beside.x, 1)
		var ok := a <= MOST and b <= MOST
		bad += int(not ok)
		print("%s  %-16s %5.1f m wide, %5d triangles: open from above %4.1f %%, from the side %4.1f %%" % ["ok  " if ok else "FAIL", n, wide, solid.size() / 3, a, b])
		seen.queue_free()
		felt.queue_free()
	print("SOLID ROCKS TEST: %s, %d rocks" % ["PASS" if bad == 0 else "%d FAILED" % bad, names.size()])
	OS.kill(OS.get_process_id())      # quit() can hang for minutes on some machines

extends SceneTree
## Every tree grows in all three detail levels; fields pick the near ones;
## hits shake the right trunk. godot --headless --path . --script res://tests/plants_test.gd

const PM := preload("res://scripts/plants/plant_mesh.gd")
const Field := preload("res://scripts/plants/plant_field.gd")
const Motion := preload("res://scripts/plants/plant_motion.gd")
var bad := 0


func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
	print(("PASS  " if c else "FAIL  ") + what)


## The corners of every triangle in turn.
static func _corners(m: ArrayMesh) -> PackedVector3Array:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	if a[Mesh.ARRAY_INDEX] == null:
		return v
	var out := PackedVector3Array()
	for i: int in a[Mesh.ARRAY_INDEX]:
		out.append(v[i])
	return out


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# The wild flowers beyond take their shapes from the garden's, whose triangles share corners.
	for kind in ["meadow", "daisy", "bells"]:
		var from: ArrayMesh = preload("res://scripts/plants/herbs.gd").mesh(kind, 0)
		ok(_corners(from) == _corners(PM.ground_from(from, true)), "%s keep their triangles as ground plants" % kind)
	for sp in PM.SPECIES:
		var tris := []
		for l in 3:
			var m: ArrayMesh = PM.lod(sp, 0, l, false)
			var t := 0
			for s in m.get_surface_count():
				t += m.surface_get_array_index_len(s) / 3
			tris.append(t)
		ok(tris[0] > tris[1] and tris[1] >= tris[2] and tris[2] > 0 and tris[0] < 6000, "%s triangles %s" % [sp, tris])
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 2, 0)
	cam.make_current()
	var f := Field.new()
	root.add_child(f)
	for i in 400:
		f.add("oak", Transform3D(Basis(), Vector3((i % 20) * 12 - 114, 0, (i / 20) * 12 - 114)), Color(0.4, 0.5, 0.2))
	f.finish()
	await process_frame
	var t0 := Time.get_ticks_usec()
	f.follow(Vector3(6, 0, 6))
	ok(Time.get_ticks_usec() - t0 < 30000, "picking near trees: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var near := 0
	for k in f._near:
		if k.ends_with("/0"):
			near += f._near[k].multimesh.visible_instance_count
	ok(near > 10 and near < 80, "%d trees in full detail" % near)
	ok(f.trunks_near(Vector3(6.5, 1, 6), 1.0).size() == 1, "finds the trunk beside you")
	Motion.impact(Vector3(6.3, 1.5, 6), Vector3(1, 0, 0), 1.0)
	for i in 6:
		await process_frame
	ok(Motion._me.lean_of(6, 6) > 0.0, "an arrow makes it lean")
	print("plants_test: %d failed" % bad)
	quit(1 if bad else 0)

extends SceneTree
## Cuts the heads of the bosses out of their sculpted bodies (models/mobs/<id>.res)
## for the trophy wall at home (scripts/housing/trophies.gd): models/trophies/<id>.res.
## Run again when a boss has been remade:
##   godot --headless --path . --script res://tests/bake_trophies.gd

const Trophies := preload("res://scripts/housing/trophies.gd")
const HEAD := ["head", "jaw", "face", "mouth", "ear_l", "ear_r", "frill_l", "frill_r"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	load("res://scripts/bosses/boss_look.gd").build_now = true
	DirAccess.make_dir_recursive_absolute("res://models/trophies")
	for id: String in Trophies.HEADS:
		var body: ArrayMesh = load("res://models/mobs/%s.res" % id)
		var out := cut(body, float(Trophies.HEADS[id].get("neck", 0.0)))
		worn(StringName(id), out)
		var err := ResourceSaver.save(out, "res://models/trophies/%s.res" % id, ResourceSaver.FLAG_COMPRESS)
		var n := 0
		for i in out.get_surface_count():
			n += out.surface_get_array_len(i)
		print("%-14s %s  %d points, %s" % [id, "ok" if err == OK else "FAIL", n, out.get_aabb()])
	OS.kill(OS.get_process_id())


## The head alone, its joint at the origin, looking along -Z. `neck` metres of what
## it sits on come along.
static func cut(body: ArrayMesh, neck: float) -> ArrayMesh:
	var bones := {}
	var joint := Vector3.ZERO
	var piv: Array = body.get_meta("pivots")
	for i in piv.size():
		if piv[i][0] in HEAD:
			bones[i] = true
		if piv[i][0] in ["head", "face"]:
			joint = Vector3(piv[i][2][0], piv[i][2][1], piv[i][2][2])
	var out := ArrayMesh.new()
	for s in body.get_surface_count():
		var a := body.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var in_head := PackedByteArray()
		in_head.resize(v.size())
		for i in v.size():
			var on := 0.0
			for k in 4:
				if bones.has(b[i * 4 + k]):
					on += w[i * 4 + k]
			in_head[i] = 1 if on > 0.5 or v[i].distance_to(joint) < neck else 0
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
		var got := 0
		for t in range(0, ix.size(), 3):
			if in_head[ix[t]] + in_head[ix[t + 1]] + in_head[ix[t + 2]] < 3:
				continue
			for k in 3:
				var i := ix[t + k]
				if not c.is_empty():
					st.set_color(c[i])
				if not uv.is_empty():
					st.set_uv(uv[i])
				if not uv2.is_empty():
					st.set_uv2(uv2[i])
				st.set_normal(n[i])
				st.add_vertex(v[i] - joint)
			got += 1
		if got == 0:
			continue
		st.index()
		st.commit(out)
		out.surface_set_name(out.get_surface_count() - 1, body.surface_get_name(s))
	return out


## What it wore on its head (BossLook): crown, helm, beard, horns. One surface for
## each of BossLook's materials, named "look_<material>".
func worn(id: StringName, out: ArrayMesh) -> void:
	var m := Mob.create(id, 10)
	m.ai_enabled = false
	m.set_physics_process(false)
	root.add_child(m)
	var look: Node3D = m.rig.find_child("BossLook", true, false)
	var head: Node3D = m.rig.pivots.get("head", m.rig.pivots.get("face"))
	if look == null or head == null:
		m.free()
		return
	var mine := {}
	for mi: MeshInstance3D in head.find_children("*", "MeshInstance3D", true, false):
		var key: Variant = look._mats.find_key(mi.material_override)
		if key == null or not mi.visible:      # invisible: what grows later in the fight
			continue
		if not mine.has(key):
			mine[key] = SurfaceTool.new()
			(mine[key] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
		var at := Transform3D()
		var n: Node3D = mi
		while n != head:
			at = n.transform * at
			n = n.get_parent()
		(mine[key] as SurfaceTool).append_from(mi.mesh, 0, at)
	for key: String in mine:
		(mine[key] as SurfaceTool).commit(out)
		out.surface_set_name(out.get_surface_count() - 1, "look_" + key)
	m.free()

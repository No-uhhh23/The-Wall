extends SceneTree
## Makes game meshes of what tools/rim/carve_cliffs.py carved, coarser ones for afar included:
##   godot --headless --path . --script res://tools/rim/pack_cliffs.gd -- <folder>
## Writes scripts/beyond/rim/rock/<bx>_<bz>.res.

const OUT := "res://scripts/beyond/rim/rock/"

var made := []
var edge := BeyondRim.new()


func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(OUT)
	var names := Array(DirAccess.get_files_at(dir)).filter(func(n: String) -> bool: return n.ends_with(".bin"))
	for old in DirAccess.get_files_at(OUT):
		if not names.has(old.get_basename() + ".bin"):
			DirAccess.remove_absolute(OUT + old)
	made.resize(names.size())
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(k: int) -> void: made[k] = _pack(dir, names[k]), names.size(), -1, true, "rock"))
	for k in names.size():          # saving talks to the renderer: main thread only
		var mesh: ArrayMesh = made[k].get_mesh()
		mesh.set_meta("solid", made[k].get_meta("solid"))
		ResourceSaver.save(mesh, OUT + names[k].get_basename() + ".res", ResourceSaver.FLAG_COMPRESS)
	print("packed ", names.size())
	OS.kill(OS.get_process_id())


func _pack(dir: String, file: String) -> ImporterMesh:
	var f := FileAccess.open(dir.path_join(file), FileAccess.READ)
	var n := f.get_32()
	var t := f.get_32()
	var pos := f.get_buffer(n * 12).to_vector3_array()
	var norm := f.get_buffer(n * 12).to_vector3_array()
	var light := f.get_buffer(n * 4).to_float32_array()
	var plain := f.get_buffer(n * 4).to_float32_array()       # 1: hardly any beds
	var region := f.get_buffer(n)
	var idx := f.get_buffer(t * 12).to_int32_array()
	var hard := f.get_buffer(t)
	var faces := PackedVector3Array()
	for k in t:
		if hard[k]:
			faces.append_array([pos[idx[k * 3]], pos[idx[k * 3 + 1]], pos[idx[k * 3 + 2]]])
	var wobble := FastNoiseLite.new()
	wobble.frequency = 0.02
	var part := file.get_basename().split("_")
	var o := Vector2(-5632 + int(part[0]) * 512, -7680 + int(part[1]) * 512)
	var cols := PackedColorArray()
	for i in n:
		var c: Color = BeyondRim.colours(region[i], pos[i].y, wobble.get_noise_2d(o.x + pos[i].x, o.y + pos[i].z))[0]
		cols.append(Color(light[i], plain[i], 1.0 if edge.inside_by(o.x + pos[i].x, o.y + pos[i].z) < 3.0 else 0.0, minf(c.r, minf(c.g, c.b)) * 0.5))       # alpha: snow cover, as on the ground
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = norm
	a[Mesh.ARRAY_COLOR] = cols
	a[Mesh.ARRAY_INDEX] = idx
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "rock", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	im.generate_lods(180.0, 60.0, [])
	im.set_meta("solid", faces)      # what can be bumped into, three corners a triangle
	return im

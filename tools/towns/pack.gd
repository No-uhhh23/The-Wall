extends SceneTree
## Turns build.py's output into models/towns/<town>.scn (a mesh per piece, with
## levels of detail and the ground to stand on) and <town>.res (flames, lamps,
## doors, signs, spots). tools/towns/build.py says how to run it.

const Tag := preload("res://scripts/polish/underfoot_tag.gd")
const TIERS := {"far": [0.0, 0.0], "floor": [0.0, 0.0], "near": [72.0, 8.0], "in": [44.0, 0.0]}      # how far each can be seen (0: always)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var dir := a[0]
	var town := a[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://models/towns"))
	var head: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "/town_mesh.json"))
	var f := FileAccess.open(dir + "/town.bin", FileAccess.READ)
	var root := Node3D.new()
	root.name = town.capitalize()
	var tris := 0
	var own := {}
	for h: Dictionary in head:
		var n := int(h.v)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		arr[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		arr[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		var c := f.get_buffer(n * 4)
		var cols := PackedColorArray()
		cols.resize(n)
		for i in n:
			cols[i] = Color8(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3])
		arr[Mesh.ARRAY_COLOR] = cols
		for k in 3:
			arr[Mesh.ARRAY_CUSTOM0 + k] = f.get_buffer(n * 4)
		arr[Mesh.ARRAY_INDEX] = f.get_buffer(int(h.i) * 4).to_int32_array()
		tris += int(h.i) / 3
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, h.surf, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		if n > 200:
			im.generate_lods(60.0, 25.0, [])
		if "--lods" in a:
			print(h.group, " ", int(h.i) / 3, " ", range(im.get_surface_lod_count(0)).map(func(q: int) -> String: return "%d@%.3f" % [im.get_surface_lod_indices(0, q).size() / 3, im.get_surface_lod_size(0, q)]))
		var mi := MeshInstance3D.new()
		mi.mesh = im.get_mesh()
		mi.set_meta("surf", h.surf)
		var part: String = h.group
		var tier := part.get_slice("|", 1) if "|" in part else "far"
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if tier == "far" and not h.own and h.surf != "leaf":
			_shade(root, im, arr, mi, part)
		mi.visibility_range_end = TIERS[tier][0]
		mi.name = part.replace("|", "_").replace("+", "_") + ("" if h.surf == "solid" else "_" + String(h.surf))
		var at: Node3D = root
		if h.own:
			if not own.has(part):
				var p := Node3D.new()
				p.name = part
				var m: Array = h.frame
				p.transform = Transform3D(Vector3(m[0], m[1], m[2]), Vector3(m[3], m[4], m[5]), Vector3(m[6], m[7], m[8]), Vector3(m[9], m[10], m[11]))
				root.add_child(p)
				p.owner = root
				own[part] = p
			at = own[part]
			mi.name = String(h.surf).capitalize()
		at.add_child(mi)
		mi.owner = root
	_solid(dir, root)
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/town.json"))
	root.set_meta("plan", info)
	var ps := PackedScene.new()
	ps.pack(root)
	print(town, " ", tris, " triangles, in the shadows ", shade_tris, ", saved: ", ResourceSaver.save(ps, "res://models/towns/%s.scn" % town, ResourceSaver.FLAG_COMPRESS))
	OS.kill(OS.get_process_id())


## The sun's shadow comes from a coarser copy: nobody sees which strand threw it.
func _shade(root: Node3D, im: ImporterMesh, arr: Array, of: MeshInstance3D, part: String) -> void:
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for q in im.get_surface_lod_count(0):
		if im.get_surface_lod_size(0, q) < 0.5:
			idx = im.get_surface_lod_indices(0, q)
	var all: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var at := {}
	var pts := PackedVector3Array()
	var out := PackedInt32Array()
	for i in idx:
		var k := all[i].snapped(Vector3.ONE * 0.002)
		if not at.has(k):
			at[k] = pts.size()
			pts.append(all[i])
		out.append(at[k])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pts
	a[Mesh.ARRAY_INDEX] = out
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	var s := MeshInstance3D.new()
	s.name = "Shade_" + part.replace("|", "_").replace("+", "_") + ("" if String(of.get_meta("surf")) == "solid" else "_" + String(of.get_meta("surf")))
	s.mesh = m
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	s.set_meta("shade", true)
	root.add_child(s)
	s.owner = root
	shade_tris += out.size() / 3


var shade_tris := 0


func _solid(dir: String, root: Node3D) -> void:
	var f := FileAccess.open(dir + "/solid.bin", FileAccess.READ)
	var bodies := {}
	for h: Array in JSON.parse_string(FileAccess.get_file_as_string(dir + "/solid.json")):
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true      # floors are floors whichever way their faces were wound
		shape.set_faces(f.get_buffer(int(h[1]) * 36).to_vector3_array())
		if not bodies.has(h[0]):
			var b := StaticBody3D.new()
			b.name = "Solid" + String(h[0]).capitalize()
			root.add_child(b)
			b.owner = root
			bodies[h[0]] = b
		var cs := CollisionShape3D.new()
		cs.shape = shape
		Tag.tag(cs, "=" + String(h[0]))
		bodies[h[0]].add_child(cs, true)
		cs.owner = root

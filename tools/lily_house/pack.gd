extends SceneTree
## Turns bake.py's output into models/lily/ground.scn, upper.scn (one MeshInstance3D
## per piece, with levels of detail) and house.json (lamps, flames, spots, boxes).
## Run: godot --headless --path . --script res://tools/lily_house/pack.gd -- /tmp/lily_bake
## Another house: ... -- /tmp/ember_bake emberforge   (into models/emberforge/, its room pictures too)

const MATS := {"solid": "house", "leaf": "leaf", "glass": "glass", "picture": "picture"}


var _into := "res://models/lily/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0]
	var pictures := "res://art/lily/"
	if args.size() > 1:
		_into = "res://models/%s/" % args[1]
		pictures = _into
		DirAccess.make_dir_recursive_absolute(_into)
	var floors: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "/house.json")).keys()
	for floor: String in floors:
		_floor(dir, floor)
		DirAccess.copy_absolute(dir + "/room_%s.png" % floor, ProjectSettings.globalize_path(pictures + "room_%s.png" % floor))
	DirAccess.copy_absolute(dir + "/house.json", ProjectSettings.globalize_path(_into + "house.json"))
	OS.kill(OS.get_process_id())      # (a plain quit can hang here with nothing to draw on)


func _floor(dir: String, floor: String) -> void:
	var head: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "/%s.json" % floor))
	var f := FileAccess.open(dir + "/%s.bin" % floor, FileAccess.READ)
	var root := Node3D.new()
	root.name = floor.capitalize()
	var nodes := {}
	var tris := 0
	for h: Dictionary in head:
		var n := int(h.v)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		var c := f.get_buffer(n * 4)
		var cols := PackedColorArray()
		cols.resize(n)
		for i in n:
			cols[i] = Color8(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3])
		a[Mesh.ARRAY_COLOR] = cols
		for k in 3:
			a[Mesh.ARRAY_CUSTOM0 + k] = f.get_buffer(n * 4)
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(h.i) * 4).to_int32_array()
		tris += int(h.i) / 3
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, h.surf, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		if h.surf in ["solid", "leaf"] and n > 200:
			im.generate_lods(60.0, 25.0, [])
		var mi := MeshInstance3D.new()
		mi.mesh = im.get_mesh()
		mi.mesh.resource_name = "%s_%s" % [h.group, h.surf]
		mi.set_meta("surf", h.surf)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var at: Node3D = root
		if h.frame != null:
			if not nodes.has(h.group):
				var p := Node3D.new()
				p.name = h.group
				var m: Array = h.frame
				p.transform = Transform3D(Vector3(m[0], m[1], m[2]), Vector3(m[3], m[4], m[5]), Vector3(m[6], m[7], m[8]), Vector3(m[9], m[10], m[11]))
				root.add_child(p)
				p.owner = root
				nodes[h.group] = p
			at = nodes[h.group]
			mi.name = String(h.surf).capitalize()
		else:
			mi.name = "%s_%s" % [h.group, h.surf]
		at.add_child(mi)
		mi.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	print(floor, " ", tris, " triangles, saved: ", ResourceSaver.save(ps, _into + "%s.scn" % floor, ResourceSaver.FLAG_COMPRESS))

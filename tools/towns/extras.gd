extends SceneTree
## Makes models/towns/extras.res from the finished towns: the names on their
## signs ready cut (done while somebody plays, it stopped the game for a quarter
## of a second), and the window panes of every room (and shells outside), which
## stay in the wall when the room behind them is put away.
##   godot --headless --path . --script res://tools/towns/extras.gd      (after pack.gd)

const Carving := preload("res://scripts/polish/carving.gd")
const TownBody := preload("res://scripts/beyond/towns/town_body.gd")
const PARCHMENT := 17           # Stillreed's windows: only what is lit from behind
const STAYS := [22, 23]         # coral (the shells on a hull) and panes, as numbered in tools/towns/textures.py


func _initialize() -> void:
	var letters := {}
	var panes := {}
	for id: String in BeyondTowns.TOWNS:
		var model := (load("res://models/towns/%s.scn" % id) as PackedScene).instantiate()
		for s: Dictionary in model.get_meta("plan").signs:
			for line: String in String(s.text).split("\n"):
				letters[Carving.key(line.to_upper(), true)] = Carving._letters(line.to_upper(), true)
				for kind: String in ["|far", "|afar"]:
					letters[line.to_upper() + kind] = Carving._meshes[line.to_upper() + kind]
		panes[id] = {}
		for mi in model.get_children():
			if mi is MeshInstance3D and String(mi.name).contains("_in") and mi.get_meta("surf", "") == "solid":
				_panes(mi, panes[id])
		for house: String in panes[id]:
			var im: ImporterMesh = panes[id][house]
			im.generate_lods(60.0, 25.0, [])
			panes[id][house] = im.get_mesh()
			print("  ", id, " ", house, " ", panes[id][house].surface_get_array_index_len(0) / 3, " triangles that stay")
		model.free()
	var out := Resource.new()
	out.set_meta("letters", letters)
	out.set_meta("panes", panes)
	print("letters: ", letters.size(), " saved ", ResourceSaver.save(out, "res://models/towns/extras.res", ResourceSaver.FLAG_COMPRESS))
	OS.kill(OS.get_process_id())


func _panes(mi: MeshInstance3D, into: Dictionary) -> void:
	var all := mi.mesh.surface_get_arrays(0)
	var cols: PackedColorArray = all[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = all[Mesh.ARRAY_INDEX]
	var glow: PackedByteArray = all[Mesh.ARRAY_CUSTOM2]
	var new := {}
	var keep := PackedInt32Array()
	var from := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var layer := roundi(cols[idx[t]].a * 255.0)
		if not layer in STAYS and not (layer == PARCHMENT and glow[idx[t] * 4] > 40):
			continue
		for k in 3:
			var i := idx[t + k]
			if not new.has(i):
				new[i] = from.size()
				from.append(i)
			keep.append(new[i])
	if keep.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	for c: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
		var a: Variant = all[c].duplicate()
		a.resize(from.size())
		for n in from.size():
			a[n] = all[c][from[n]]
		arr[c] = a
	for c: int in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2]:
		var a := PackedByteArray()
		for i in from:
			a.append_array((all[c] as PackedByteArray).slice(i * 4, i * 4 + 4))
		arr[c] = a
	arr[Mesh.ARRAY_INDEX] = keep
	var house := TownBody._house_of(mi.name)
	var mesh: ImporterMesh = into.get(house, ImporterMesh.new())
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	into[house] = mesh

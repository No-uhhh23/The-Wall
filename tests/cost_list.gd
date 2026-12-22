extends SceneTree
## What each person, monster, mount, weapon and loot bag weighs, headless: triangles
## near and at the coarsest level, draws, lights, particles, scripts running per frame.
##   godot --headless --path . --script res://tests/cost_list.gd [-- --only=people,mobs,mounts,weapons --surfaces]

var _only := PackedStringArray(["people", "mobs", "mounts", "weapons"])
var _surfaces := false
var _stage: Node3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7).split(",")
		if a == "--surfaces":
			_surfaces = true
	_run.call_deferred()


func _run() -> void:
	_stage = Node3D.new()
	root.add_child(_stage)
	print("%-44s %8s %8s %6s %6s %5s %5s %5s" % ["what", "tris", "far", "draws", "nodes", "light", "parts", "procs"])
	if "people" in _only:
		await _people()
	if "mobs" in _only:
		await _mobs()
	if "mounts" in _only:
		await _mounts()
	if "weapons" in _only:
		await _weapons()
	quit()


func _people() -> void:
	var wardrobe: Script = load("res://scripts/characters/wardrobe.gd")
	for key: String in PeopleRoster.REGULARS:
		var who: Dictionary = PeopleRoster.REGULARS[key]
		var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
		a.display_name = who.name
		a.class_id = who.cls
		a.sex = who.sex
		a.set_meta("people_key", key)
		_stage.add_child(a)
		wardrobe.regular(a, key)
		await _settle()
		_row(String(who.name), a)
		a.free()


func _mobs() -> void:
	for id: StringName in MobCatalog.ids():
		var mob := Mob.create(id, 1)
		_stage.add_child(mob)
		await _settle()
		_row(String(id), mob)
		mob.free()


func _mounts() -> void:
	for look: Dictionary in load("res://scripts/mounts/mount_catalog.gd").MOUNTS:
		var rig: Node3D = load("res://scripts/mounts/mount_rig.gd").new()
		_stage.add_child(rig)
		rig.setup(look)
		await _settle()
		_row(String(look.id), rig)
		rig.free()


func _weapons() -> void:
	for id in ItemCatalog.ids_by_kind("weapon"):
		var n := WeaponBuilder.build(ItemCatalog.get_item(id))
		_stage.add_child(n)
		_row(id, n)
		n.free()


func _settle() -> void:
	for k in 8:
		await process_frame


func _row(what: String, top: Node) -> void:
	var near := 0
	var far := 0
	var draws := 0
	var nodes := 0
	var lights := 0
	var parts := 0
	var procs := 0
	var lines := []
	var list: Array[Node] = [top]
	list.append_array(top.find_children("*", "", true, false))
	for n in list:
		nodes += 1
		if n.is_processing() or n.is_physics_processing():
			procs += 1
		if n is Light3D:
			lights += 1
		if n is GPUParticles3D or n is CPUParticles3D:
			parts += 1
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var own_near := 0
		var own_far := 0
		var own_draws := 0
		for s in mi.mesh.get_surface_count():
			var d := RenderingServer.mesh_get_surface(mi.mesh.get_rid(), s)
			var idx := int(d.get("index_count", 0))
			var tris := (idx if idx > 0 else int(d.get("vertex_count", 0))) / 3
			var low := tris
			for l: Dictionary in d.get("lods", []):
				low = mini(low, (l.index_data as PackedByteArray).size() / (2 if int(d.vertex_count) <= 65536 else 4) / 3)
			var passes := 0
			var m: Material = mi.get_active_material(s)
			while m:
				passes += 1
				m = m.next_pass
			own_near += tris * maxi(passes, 1)
			own_far += low * maxi(passes, 1)
			own_draws += maxi(passes, 1)
		near += own_near
		far += own_far
		draws += own_draws
		lines.append([own_near, "    %-42s %8d %8d %4d  shadow %d" % [String(top.get_path_to(mi)).right(42), own_near, own_far, own_draws, mi.cast_shadow]])
	print("%-44s %8d %8d %6d %6d %5d %5d %5d" % [what, near, far, draws, nodes, lights, parts, procs])
	if _surfaces:
		lines.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for l: Array in lines.slice(0, 14):
			print(l[1])

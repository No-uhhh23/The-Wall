extends SceneTree
## Renders inside the town's shops and houses, and the market stalls, to check
## the props TownDressing / TownWares put there (fast: no full town).
## Run: godot --path . --script res://tests/interior_shots.gd [-- kind1,kind2]
## Saves JPGs to user://shots/int_<kind>_<n>.jpg. Needs a renderer, not --headless.

## Sizes copied from TownBuilder._building_specs (the ones that shape the room).
const SPECS := [
	{"kind": "home", "w": 8, "d": 7, "floors": 2},
	{"kind": "home", "trade": "upstairs", "w": 10.5, "d": 8, "floors": 2, "stairs": true},
	{"kind": "shop", "trade": "fletcher", "goods": "goods", "w": 8, "d": 7, "floors": 1, "porch": true},
	{"kind": "shop", "trade": "scribe", "goods": "books", "w": 8.5, "d": 7.5, "floors": 2},
	{"kind": "tavern", "w": 12, "d": 9, "floors": 2},
	{"kind": "inn", "w": 14, "d": 11, "floors": 3, "stairs": true},
	{"kind": "smithy", "w": 11, "d": 9, "floors": 1, "h1": 4.6},
	{"kind": "armory", "w": 10, "d": 8, "floors": 2},
	{"kind": "runesmith", "w": 9, "d": 8, "floors": 2},
	{"kind": "apothecary", "w": 7.5, "d": 7.5, "floors": 3},
	{"kind": "apothecary", "trade": "lily", "w": 9.5, "d": 8.0, "floors": 2, "h1": 3.8, "hu": 2.9, "back_door": true, "stairs": true, "stairs_side": true},
	{"kind": "bunkhouse", "w": 14, "d": 7, "floors": 1},
	{"kind": "bath", "w": 12, "d": 10, "floors": 1, "h1": 4.4},
	{"kind": "vault", "w": 11, "d": 9, "floors": 1, "h1": 5.0},
	{"kind": "stash", "w": 9, "d": 8, "floors": 1},
	{"kind": "chapel", "w": 9, "d": 13, "floors": 1, "h1": 6.0},
	{"kind": "warden", "w": 9, "d": 7, "floors": 2},
	{"kind": "exchange", "w": 17, "d": 11, "floors": 1, "h1": 5.6},
	{"kind": "bakery", "w": 9, "d": 7.5, "floors": 2},
	{"kind": "tailor", "w": 8, "d": 8, "floors": 2},
	{"kind": "stable", "w": 14, "d": 8, "floors": 1},
	{"kind": "cartographer", "w": 5.5, "round": true, "floors": 4, "h1": 4.0, "hu": 3.4},
]

const WARES := ["plate", "blades", "loot", "relics", "maps", "brews", "furs", "gems", "bolts", "charms", "rations", "rope", "cloth", "shields"]


func _initialize() -> void:
	await process_frame   # nothing is inside the tree before the first frame
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		only.append_array(a.split(","))
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(800, 800)
	ground.mesh = pm
	ground.material_override = TownMats.get_mat("cobble")
	world.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 78.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	DirAccess.make_dir_recursive_absolute("user://shots")
	var shots := []   # [name, from, to]
	var x := 0.0
	for s: Dictionary in SPECS:
		var name: String = s.get("trade", s.kind)
		if not only.is_empty() and not (name in only):
			continue
		var d := s.duplicate()
		d.name = "B_" + name
		d.pos = Vector3(x, 0, 0)
		d.yaw = 0.0
		d.seed = hash(name)
		d.title = ""
		var r: Dictionary = await TownBuilding.build(world, d)
		if name == "lily":
			preload("res://scripts/housing/apothecary_whimsy.gd").dress(r.node, 0.0)
		var surfaces := 0
		var tris := 0
		for mi: MeshInstance3D in r.node.find_children("*", "MeshInstance3D", true, false):
			if not (mi.mesh is ArrayMesh):
				continue
			for k in (mi.mesh.get_surface_count() if mi.mesh else 0):
				surfaces += 1
				tris += (mi.mesh.surface_get_array_index_len(k) if mi.mesh.surface_get_array_index_len(k) > 0 else mi.mesh.surface_get_array_len(k)) / 3
		print("BUILDING %-13s %3d surfaces %7d triangles" % [name, surfaces, tris])
		var hw: float = d.w / 2.0
		var hd: float = d.get("d", d.w) / 2.0
		if d.get("round", false):
			hw *= 0.55
			hd *= 0.55
		var o := Vector3(x, 0, 0)
		shots.append([name + "_1", o + Vector3(hw - 0.7, 1.75, hd - 0.7), o + Vector3(-hw * 0.6, 0.9, -hd * 0.6)])
		shots.append([name + "_2", o + Vector3(-hw + 0.7, 1.75, hd - 0.7), o + Vector3(hw * 0.6, 0.9, -hd * 0.6)])
		shots.append([name + "_3", o + Vector3(0.3, 2.0, -hd + 1.6), o + Vector3(-0.3, 0.8, hd)])
		if d.get("stairs_side", false):
			var up2: float = d.get("h1", 3.2) + 0.15
			shots.append([name + "_stair", o + Vector3(-hw + 0.8, 1.7, hd - 0.6), o + Vector3(hw - 1.0, 1.6, -hd * 0.5)])
			shots.append([name + "_bed", o + Vector3(-1.4, up2 + 1.6, -hd + 0.6), o + Vector3(-hw, up2 + 0.3, hd)])
			shots.append([name + "_sit", o + Vector3(hw - 0.9, up2 + 1.8, -hd + 0.5), o + Vector3(-0.5, up2 + 0.3, hd * 0.5)])
			shots.append([name + "_land", o + Vector3(-hw + 0.8, up2 + 1.7, hd - 0.4), o + Vector3(hw - 0.7, up2 + 0.4, -hd + 0.6)])
		elif d.get("stairs", false):
			var up: float = d.get("h1", 3.2) + 0.15
			shots.append([name + "_4", o + Vector3(hw - 0.5, up + 1.8, hd * 0.1), o + Vector3(-hw * 0.5, up + 0.5, hd)])
			shots.append([name + "_5", o + Vector3(-hw * 0.3, up + 1.8, hd * 0.7), o + Vector3(hw, up + 0.4, hd * 0.6)])
			shots.append([name + "_6", o + Vector3(hw - 0.5, up + 1.8, hd * 0.8), o + Vector3(-hw, up + 0.3, 0.0)])
		x += 40.0
	if only.is_empty() or "stalls" in only:
		for i in WARES.size():
			var p := Vector3(-60.0 - i * 7.0, 0, 30)
			var tm := TownMesh.new()
			var rng := RandomNumberGenerator.new()
			rng.seed = i
			TownProps.stall(tm, p, 0.0, "cloth_red", WARES[i], rng)
			tm.commit(world, "Stall_" + WARES[i])
			shots.append(["stall_" + WARES[i], p + Vector3(1.0, 2.0, 4.2), p + Vector3(0, 1.2, 0)])
	for i in 4:
		await process_frame
	for sh in shots:
		cam.make_current()
		cam.global_position = sh[1]
		cam.look_at(sh[2])
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var p := "user://shots/int_%s.jpg" % sh[0]
		img.save_jpg(p, 0.85)
		print("saved ", ProjectSettings.globalize_path(p))
	quit()

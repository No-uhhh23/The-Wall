extends SceneTree
## Renders the loot lights (LootBag "light") as they grow out of a body, the
## rarity colours side by side, and your own fallen pack near and far. Saves
## user://shots/loot_light_*.png. Needs a renderer (not --headless).
## Run: godot --audio-driver Dummy --path . --fixed-fps 30 --resolution 1280x720 --script res://tests/loot_light_shots.gd [-- --env=golden_hour]

var world: Node3D
var cam: Camera3D


func _initialize() -> void:
	await process_frame
	var env_name := "beyond_day"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--env="):
			env_name = a.substr(6)
	SaveGame.new_game("warrior", "male")
	PlayerData.ensure_started()
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment(env_name)
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	ground.material_override = load("res://art/materials/ground_grass.tres")
	world.add_child(ground)
	cam = Camera3D.new()
	cam.fov = 50
	cam.far = 800
	world.add_child(cam)
	ArtStyle.add_post(cam)
	DirAccess.make_dir_recursive_absolute("user://shots")

	# 1. A body, and the light growing out of it.
	var body := _body(Vector3.ZERO)
	var bag := LootBag.new()
	bag.items = [{"id": "wolf_pelt", "count": 1}]
	bag.gold = 12
	world.add_child(bag)
	bag.global_position = Vector3.ZERO
	cam.look_at_from_position(Vector3(2.6, 1.7, 4.2), Vector3(0, 1.0, 0))
	var marks := [0.45, 0.8, 1.2, 1.7, 2.6]
	var done := 0
	for m in marks:
		while done < int(m * 30.0):   # run with --fixed-fps 30
			await process_frame
			done += 1
		await _save("loot_light_grow_%03d" % int(m * 100))
	# taking it
	bag._vanish()
	for i in 12:
		await process_frame
	await _save("loot_light_taken")
	body.queue_free()

	# 2. Gold, rare, epic, legendary side by side (rarity from the contents).
	var ids := _ids_by_rarity()
	var x := -6.0
	for r in ["common", "uncommon", "rare", "epic", "legendary"]:
		_body(Vector3(x, 0, 0))
		var b := LootBag.new()
		b.items = [{"id": ids.get(r, "wolf_pelt"), "count": 1}]
		b.appear_delay = 0.0
		b.appear_time = 0.05
		world.add_child(b)
		b.global_position = Vector3(x, 0, 0)
		x += 3.0
	var gear := LootBag.new()      # and something better than what is worn: an arrow under its diamonds
	for id: String in ItemCatalog.ids_where("rarity", "epic"):
		if GearCompare.beats_worn(StringName(id)):
			gear.items = [{"id": id, "count": 1}]
			break
	gear.appear_delay = 0.0
	gear.appear_time = 0.05
	world.add_child(gear)
	gear.global_position = Vector3(-7.5, 0, -1.5)
	for i in 30:
		await process_frame
	cam.look_at_from_position(Vector3(0, 3.2, 9.5), Vector3(0, 1.0, 0))
	await _save("loot_light_rarities")
	cam.look_at_from_position(Vector3(0, 6.0, 30.0), Vector3(0, 1.0, 0))
	await _save("loot_light_rarities_far")

	# 3. Your fallen pack.
	var fp := LootBag.new()
	fp.items = [{"id": "wolf_pelt", "count": 3}]
	fp.gold = 80
	fp.dropped_by_local_player = true
	fp.owner_name = "You"
	fp.appear_delay = 0.0
	fp.appear_time = 0.05
	world.add_child(fp)
	fp.global_position = Vector3(0, 0, -14)
	for i in 30:
		await process_frame
	cam.look_at_from_position(Vector3(2.2, 1.6, -10.8), Vector3(0, 0.6, -14))
	await _save("loot_light_fallen_near")
	cam.look_at_from_position(Vector3(10, 4, 50), Vector3(0, 8, -14))
	await _save("loot_light_fallen_far")
	print("loot_light_shots done")
	quit()


func _ids_by_rarity() -> Dictionary:
	var out := {}
	for id in LootCatalog.ITEMS.keys():
		var r := str(PlayerData.item(StringName(id)).get("rarity", ""))
		if r != "" and not out.has(r):
			out[r] = String(id)
	return out


## A stand-in fallen body: a dark lying capsule.
func _body(at: Vector3) -> Node3D:
	var mi := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = 0.32
	c.height = 1.6
	mi.mesh = c
	mi.rotation = Vector3(0, 0.4, PI * 0.5)
	mi.material_override = ArtStyle.toon(Color(0.32, 0.26, 0.24), {"outline": true})
	world.add_child(mi)
	mi.global_position = at + Vector3(0, 0.3, 0)
	return mi


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://shots/%s.png" % name)

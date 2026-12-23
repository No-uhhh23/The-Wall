extends SceneTree
## Pictures of the weapon slots, the closed rows of the pack, the harness and
## pack pages of the trade screen and the weapon row over the health bar:
## user://shots/outfits_*.png. About a minute in the cloud.
##   godot --audio-driver Dummy --path . --script res://tests/outfits_shots.gd

const Outfitting := preload("res://scripts/items/outfitting.gd")


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	root.get_texture().get_image().save_png("user://shots/outfits_%s.png" % what)
	print("saved ", what)


func _give(id: StringName, set_index := -1) -> void:
	PlayerData.add_item(id)
	if set_index >= 0:
		PlayerData.equip(PlayerData.bag.size() - 1, set_index)


func _run() -> void:
	SaveGame.new_game("water", "female")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	var holder := Node.new()
	root.add_child(holder)
	current_scene = holder
	var back := ColorRect.new()
	back.color = Color(0.3, 0.34, 0.3)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(back)
	if "hud" in OS.get_cmdline_user_args():
		back.hide()
		PlayerData.outfits = {"arms": 2, "pack": 1}
		PlayerData.fit_outfits()
		await _worn(holder)
		quit()
		return
	PlayerData.add_gold(700)
	for e in [[&"boar_hide", 6], [&"shimmer_shard", 3], [&"stalker_pelt", 2], [&"minor_tonic", 3]]:
		PlayerData.add_item(e[0], e[1])
	var menu := GameMenu.new()
	holder.add_child(menu)
	await _frames(20)
	menu.open("inventory")
	await _frames(20)
	var inv = menu._get_tab("inventory")
	inv._on_slot_selected(inv._set_slots[1].main_hand)
	await _frames(12)
	await _shot("bag_start")

	PlayerData.outfits = {"arms": 2, "pack": 1}
	PlayerData.fit_outfits()
	for e in [[&"arming_sword", 0], [&"heater_shield", 0], [&"yew_longbow", 1]]:
		_give(e[0], e[1])
	_give(&"iron_greatsword")
	await _frames(12)
	inv._on_slot_selected(inv._grid.get_child(PlayerData.bag.size() - 1))
	await _frames(12)
	await _shot("bag_slots")
	inv._on_slot_selected(inv._set_slots[1].main_hand)
	await _frames(12)
	await _shot("bag_slot_two")
	for s in inv._grid.get_children():
		if s.locked:
			inv._on_slot_selected(s)
			s.grab_focus()
			(inv._grid.get_parent().get_parent() as ScrollContainer).ensure_control_visible(s)
			break
	await _frames(12)
	await _shot("bag_pack_row")
	menu.close()
	await _frames(20)

	var shop := ShopMenu.new()
	holder.add_child(shop)
	for id in ["stall_furs", "stall_rope"]:
		shop.open(ShopCatalog.get_shop(id))
		shop._set_forging(true)
		await _frames(20)
		shop._select("outfit", Outfitting.level(ShopCatalog.get_shop(id).outfits), &"")
		await _frames(10)
		await _shot(id)
		shop.close()
		await _frames(20)
	back.hide()
	await _worn(holder)
	quit()


## The lower edge of the screen with everything on it: `-- hud`, at 1080p, 4K and
## with the interface at its largest. Nothing may lie on anything else.
func _hud(cam: Camera3D, player: Node3D) -> void:
	var at := player.global_position + Vector3(0, 1.0, 0)
	cam.current = true
	cam.look_at_from_position(at + player.global_basis * Vector3(-1.5, 0.35, 3.2), at)
	PlayerData.equipment = {"main_hand": &"arming_sword", "off_hand": &"heater_shield"}
	PlayerData.weapon_sets = [{}, {"main_hand": &"yew_longbow"}, {"main_hand": &"iron_maul"}]
	PlayerData.notifier.changed.emit("equipment")
	GameMenu.sync_equipment(player)
	var at_slot := 0
	for n: Dictionary in SkillTreeData.trees()[0].nodes:
		if n.has("ability") and at_slot < 4:
			PlayerData.ability_slots[at_slot] = StringName(n.id)
			at_slot += 1
	PlayerData.carried_xp = 340
	SkillRuntime.beyond = true
	PlayerData.notifier.changed.emit("skills")
	for v in [["1080", Vector2i(1920, 1080), 1.0], ["4k", Vector2i(3840, 2160), 1.0], ["1080_big", Vector2i(1920, 1080), 1.5]]:
		root.size = v[1]
		root.content_scale_factor = v[2]
		await _frames(12)
		await _shot("hud_%s" % v[0])


## The body from behind: put away (left), in hand (right), with cloak and in
## armour, and the row of weapons over the health bar.
func _worn(holder: Node) -> void:
	var world := Node3D.new()
	holder.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	plane.mesh.size = Vector2(40, 40)
	plane.material_override = load("res://art/materials/ground_grass.tres")
	ground.add_child(plane)
	world.add_child(ground)
	var player: CharacterBody3D = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(player)
	Combatant.attach(player)
	await _frames(20)
	WeaponSwap.of(player)
	var cam := Camera3D.new()
	cam.fov = 34
	world.add_child(cam)
	if "hud" in OS.get_cmdline_user_args():
		await _hud(cam, player)
		return
	var kits := [
		["sword_bow", {"main_hand": &"arming_sword", "off_hand": &"heater_shield"}, {"main_hand": &"yew_longbow"}, {}],
		["bow_sword", {"main_hand": &"yew_longbow"}, {"main_hand": &"arming_sword", "off_hand": &"heater_shield"}, {"main_hand": &"iron_maul"}],
		["maul_wand", {"main_hand": &"birch_wand"}, {"main_hand": &"iron_maul"}, {"main_hand": &"light_crossbow"}],
	]
	for armoured in [false, true]:
		for kit in kits:
			PlayerData.active_set = 0
			PlayerData.equipment = kit[1].duplicate()
			if armoured:
				PlayerData.equipment["chest"] = &"wallwarden_chest"
				PlayerData.equipment["legs"] = &"wallwarden_legs"
			PlayerData.weapon_sets = [{}, kit[2].duplicate(), kit[3].duplicate()]
			PlayerData.notifier.changed.emit("equipment")
			GameMenu.sync_equipment(player)
			for drawn in [false, true]:
				Equipment.of(player).set_drawn(drawn)
				await _frames(50)
				var at := player.global_position + Vector3(0, 1.0, 0)
				cam.current = true
				cam.look_at_from_position(at + player.global_basis * Vector3(-1.5, 0.35, 3.2), at)
				await _frames(3)
				await _shot("worn_%s_%s_%s" % [kit[0], "armour" if armoured else "cloak", "hand" if drawn else "away"])

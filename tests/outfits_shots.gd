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
	quit()

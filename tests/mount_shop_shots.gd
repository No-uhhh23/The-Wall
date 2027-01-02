extends SceneTree
## Pictures of the Stables screen as the player sees it, without the town.
##   OUT=<folder> godot --path . --resolution 1600x900 --script res://tests/mount_shop_shots.gd -- drake,griffin [whole,head,face,profile,feet,back,side]
## All mounts are owned, so the hidden ones show too. Needs a renderer.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var ids: Array = MountCatalog.MOUNTS.map(func(m: Dictionary) -> String: return m.id)
	SaveGame.extra["mounts"] = {"owned": ids.filter(func(i: String) -> bool: return MountCatalog.get_mount(i).get("hidden", false)), "active": ""}
	PlayerData.gold = 5000
	var shop := MountShop.new()
	root.add_child(shop)
	shop.open()
	for i in 3:
		await process_frame
	var views := args[1].split(",") if args.size() > 1 else PackedStringArray(["whole"])
	for id in (args[0].split(",") if args.size() > 0 and args[0] != "all" else PackedStringArray(ids)):
		shop.select(id)
		var s := shop._scene
		while s.shown != id:
			await process_frame
		s._mix = 0.999
		for v in views:
			s._close_to = 0.0 if v in ["whole", "back"] else (1.0 if v != "side" else 0.3)
			if v == "saddle":
				s._close_to = 0.72
			s._rise_to = {"head": 1.0, "face": 1.0, "profile": 1.0, "feet": 0.0, "saddle": 0.42}.get(v, 0.62)
			s._close = s._close_to
			s._rise = s._rise_to
			s._table.rotation.y = deg_to_rad({"whole": -128.0, "head": -140.0, "face": -172.0, "profile": -95.0, "feet": -150.0, "back": 50.0, "side": -90.0, "saddle": -75.0}.get(v, -128.0))
			s._idle = 0.0
			s._eye = Vector3.INF
			for i in 40:
				s.rig._process(0.03)
			for i in 5:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/shop_%s_%s.jpg" % [OS.get_environment("OUT"), id, v], 0.92)
	OS.kill(OS.get_process_id())

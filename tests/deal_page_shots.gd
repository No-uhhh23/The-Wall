extends SceneTree
## The pages for dealing with the other player (scripts/net/trade_panel.gd, shelf_panel.gd), without a second game.
##   XDG_DATA_HOME=$(mktemp -d) xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1920x1080 \
##     --path . --script res://tests/deal_page_shots.gd -- OUT_DIR


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var out := OS.get_cmdline_user_args()[0]
	var net := root.get_node("Together")
	var data: GDScript = load("res://scripts/ui/menus/player_data.gd")
	var land := ColorRect.new()
	land.color = Color(0.36, 0.42, 0.33)
	land.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(land)
	data.started = true
	data.gold = 480
	for e: Array in [["arming_sword", 1], ["boar_hide", 9], ["hearthbread", 4], ["mending_draught", 3], ["mending_draught@3", 1], ["wallwarden_chest", 1], ["argent_oath", 1]]:
		data.add_item(StringName(e[0]), e[1])
	net.friend = {"name": "Lily", "class_id": "apothecary", "sex": "female", "features": {}}
	net.joined = true
	net.set_process(false)
	var t: Node = net.trade
	t._begin()
	t.lay(&"boar_hide", 4)
	t.lay(&"arming_sword", 1)
	t.lay_gold(110)
	t.hear(["pile", 7, {"items": {"mending_draught@2": 2, "hearthbread": 1}, "gold": 25}])
	t.hear(["agree", 7, t._turn])
	await _shot(out + "/trade.png")
	t._end()
	net.shelf.stock = {"mending_draught": [3, 30], "mending_draught@3": [1, 48], "venomward": [2, 0]}
	net.shelf.visit()
	await _shot(out + "/shelf.png")
	OS.kill(OS.get_process_id())


func _shot(to: String) -> void:
	for i in 15:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(to)

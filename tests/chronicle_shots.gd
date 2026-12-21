extends SceneTree
## Pictures of the homecoming card and the Chronicle page (needs a renderer):
##   xvfb-run godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/chronicle_shots.gd -- --out=/tmp/shots
## Fills the Chronicle with a sample story first (in memory only).

var out := "user://shots"


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	SaveGame.extra = {}
	PlayerData.ensure_started()
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.3, 0.28)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	# A sample story.
	Chronicle.start_trip("amber_meadow")
	var m := Mob.new()
	m.display_name = "Thornback Boar"
	for i in 7:
		Chronicle.note_kill(m)
	m.is_boss = true
	m.display_name = "The Hollow King"
	Chronicle.note_kill(m)
	for id in PlayerData.SAMPLE_ITEMS.keys().slice(0, 8):
		PlayerData.add_item(id, 1 + randi() % 2)
	PlayerData.add_gold(84)
	Chronicle.trip.walked = 2300.0
	Chronicle.add("walked", 2300.0)
	Chronicle.trip.start_msec -= 17 * 60 * 1000
	Chronicle.end_trip_home()
	Chronicle.data().stats["streak"] = 4
	Chronicle.pending_card.streak = 4
	var card: CanvasLayer = load("res://scripts/chronicle/homecoming_card.gd").new()
	card.set("trip", Chronicle.pending_card)
	root.add_child(card)
	var toast: Node = load("res://scripts/chronicle/chronicle_toast.gd").new()
	root.add_child(toast)
	Chronicle._toast = toast
	await create_timer(2.6).timeout
	Chronicle.award("walk_10k")
	await create_timer(1.0).timeout
	_shot("chronicle_card")
	for n in card.find_children("*", "Control", true, false):
		if (n as Control).size.x > 420:
			print("wide: ", n.get_class(), " ", n.get("text"), " ", (n as Control).size)
	card.queue_free()
	var menu := GameMenu.new()
	root.add_child(menu)
	for i in 20:
		await process_frame
	Chronicle.wear_title("boss")
	menu.open("chronicle")
	await create_timer(1.5).timeout
	_shot("chronicle_page")
	menu.close()
	await create_timer(0.6).timeout
	var game: CanvasLayer = load("res://scripts/chronicle/wallbones.gd").new()
	root.add_child(game)
	await process_frame
	PlayerData.gold = 120
	game.call("open")
	await game.call("_start", 20)
	game.set("_marked", [false, true, false, false, true])
	game.call("_show")
	await create_timer(0.5).timeout
	_shot("wallbones")
	quit()


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_jpg("%s/%s.jpg" % [out, name], 0.88)
	print("saved ", name)

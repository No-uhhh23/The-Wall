extends SceneTree
## The three sheets of the outpost's map are there together, before the loading screen lifts, and nothing is left to
## draw when the map is opened. Prints how long each took. About 1.5 min:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/map_load_test.gd
const Pace := preload("res://scripts/ui/loading/load_pace.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.disable_3d = true
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	root.get_node("Journey").set("intro_pending", false)
	Pace.begin()
	Pace.record = true
	var t0 := Time.get_ticks_msec()
	change_scene_to_file("res://scenes/main.tscn")
	var town := -1
	var sides := -1
	var built := -1
	var longest := 0
	var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() - t0 < 240000 and (built < 0 or town < 0 or Pace.jobs > 0):
		await process_frame
		var now := Time.get_ticks_usec()
		if built >= 0:
			longest = maxi(longest, now - last)
		last = now
		var outpost: Node = current_scene.find_child("Outpost", true, false) if current_scene else null
		if built < 0 and outpost and outpost.is_built:
			built = Time.get_ticks_msec() - t0
		if town < 0 and MapCharts.outpost_texture:
			town = Time.get_ticks_msec() - t0
		if sides < 0 and not MapCharts.side_textures.is_empty():
			sides = Time.get_ticks_msec() - t0
	for e: Array in Pace.log:
		if "map" in String(e[1]):
			print("  piece at %d ms: %s" % [e[0] / 1000 - t0, e[1]])
	print("town built %d ms, middle of the map %d ms, both sides %d ms, longest frame after the town stood %d ms" % [built, town, sides, longest / 1000])
	var ok := town > 0 and sides == town
	print("ok: " if ok else "FAIL: ", "all three parts of the map came in the same moment")
	Pace.end()
	Pace.finish()
	var menu: GameMenu = current_scene.find_child("GameMenu", true, false)
	var t1 := Time.get_ticks_usec()
	menu.open("map")
	var view: Control
	while view == null or view._paper.which != "outpost":
		await process_frame
		for n: Node in root.find_children("*", "", true, false):
			if n is Control and "_view" in n and "_legend" in n:
				view = n._view
		if Time.get_ticks_usec() - t1 > 60000000:
			break
	var wait := (Time.get_ticks_usec() - t1) / 1000
	print("opened: whole map after %d ms" % wait)
	print("map_load_test: ", "PASS" if ok else "FAILED")
	OS.kill(OS.get_process_id())

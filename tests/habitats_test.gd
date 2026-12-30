extends SceneTree
## The Creatures page tells what a creature drops after the first kill, and the map shows where one you have met lives.
##   godot --headless --path . --script res://tests/habitats_test.gd
## With a renderer it can save pictures:
##   xvfb-run -s "-screen 0 1920x1080x24" godot --audio-driver Dummy --rendering-driver opengl3 --path . \
##     --resolution 1920x1080 --script res://tests/habitats_test.gd -- OUTDIR

const Log := preload("res://scripts/polish/beast_log.gd")
var bad := 0
var out := ""


func _check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
	print("%s   %s" % ["ok  " if ok else "FAIL", what])


func _texts(n: Node) -> String:
	var all := ""
	for l in n.find_children("*", "Label", true, false) + n.find_children("*", "Button", true, false):
		if not l.is_queued_for_deletion():
			all += l.text + "\n"
	return all


func _shot(name: String) -> void:
	if out == "":
		return
	for i in 14:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
		DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _run() -> void:
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	var stage := Control.new()
	root.add_child(stage)
	current_scene = stage
	var menu := GameMenu.new()
	stage.add_child(menu)
	await process_frame

	# Every creature has somewhere to be.
	var began := Time.get_ticks_msec()
	while MapCharts.beyond() == null and Time.get_ticks_msec() - began < 280000:
		await process_frame
	print("chart ready after %d ms" % (Time.get_ticks_msec() - began))
	_check(MapCharts.life != null, "the chart knows which land lies where")
	if MapCharts.life == null:
		quit(1)
		return
	var slowest := 0
	for id: StringName in MobCatalog.ids():
		if not Habitats.has_place(id):
			_check(Habitats.note(id) != "", "%s says why it has no place" % id)
			continue
		var t := Time.get_ticks_usec()
		var m := Habitats.mask(id)
		slowest = maxi(slowest, Time.get_ticks_usec() - t)
		var cells := 0
		for v in m.get_data():
			cells += 1 if v > 0 else 0
		_check(cells > 20, "%s is on the map: %d cells, %s %s" % [id, cells, Habitats.places(id).map(func(p: Array) -> String: return "%s %.2f" % [p[0], p[1]]), Habitats.dens(id).size()])
	print("slowest mask %d us" % slowest)

	# Whoever stands on a cell is a creature the spawner would put there.
	var off := 0
	for id: StringName in [&"rimefang_wolf", &"dune_stinger", &"hush_elk"]:
		var d: Dictionary = MobCatalog.MOBS[id]
		var m := Habitats.mask(id).get_data()
		var life := MapCharts.life.get_data()
		for i in m.size():
			var c := life[i] % Habitats.BRINK
			if m[i] > 0 and c >= 1 and c < Habitats.LANDS_FROM and not (c - 1) in d.biomes:
				off += 1
	_check(off == 0, "nothing is coloured in a region its creature does not live in")

	# The page: not met, met, felled.
	menu.open("creatures")
	var page: Control = menu._get_tab("creatures")
	page._selected = "bramble_bear"
	page._show_detail()
	_check(not "Show on map" in _texts(page._detail) and not "DROPS" in _texts(page._detail), "not met: neither drops nor map")
	Log.note("bramble_bear", "seen")
	page.refresh()
	await process_frame
	_check("Show on map" in _texts(page._detail), "met: it can be shown on the map")
	_check("Fell one to learn" in _texts(page._detail) and not "Bramble Pelt" in _texts(page._detail), "met: its drops are still unknown")
	Log.note("bramble_bear", "killed")
	page.refresh()
	await process_frame
	var said := _texts(page._detail)
	for l: Array in MobCatalog.MOBS[&"bramble_bear"].loot:
		_check(String(PlayerData.item(StringName(l[0])).name) in said, "felled one: it drops %s" % l[0])
	for id: StringName in MobCatalog.ids():
		for l: Array in page.drops_of(MobCatalog.get_def(id)):
			if String(PlayerData.item(StringName(l[0])).get("name", "Unknown item")) == "Unknown item":
				_check(false, "%s drops something without a name: %s" % [id, l[0]])
	await _shot("1_drops")
	page._detail.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Show on map")[0].pressed.emit()
	await process_frame
	await process_frame
	var map: Control = menu._get_tab("map")
	_check(menu.current == "map" and map._mode == "beyond" and map._view._wash.visible, "the button opens the map with its country on it")
	_check("Bramblehide Bear" in _texts(map) and "The Deepwood" in _texts(map), "the map names it and its regions")
	_check(not map._view.pins.any(func(p: Dictionary) -> bool: return p.kind == "spawn" and not BeyondTravel.SPAWNS.keys().any(func(k: StringName) -> bool: return GateLocks.is_open(k) and BeyondTravel.SPAWNS[k].title == p.name)), "no gate that isn't open is drawn")
	await _shot("2_bear")
	if out != "":
		for id: String in ["rimefang_wolf", "hoarback_mammoth", "revenant", "ashmaw", "cloud_ray", "mossling"]:
			map.show_habitat(id)
			await _shot("3_" + id)
		for id: String in ["hollow_king", "filch", "ooze_droplet", "slag_golem"]:
			Log.note(id, "seen")
			Log.note(id, "killed")
			menu.show_tab("creatures")
			page._selected = id
			page._show_detail()
			await _shot("4_" + id)
		menu.show_tab("map")
		map.show_habitat("bramble_bear")
	_check(map.step_back() and menu.current == "creatures", "back leads to the creatures page")
	menu.show_tab("map")
	await process_frame
	_check(not map._view._wash.visible and map.back_word() == "Close", "the map opened by itself is the plain map")
	print("habitats_test: ", "PASS" if bad == 0 else "%d FAILED" % bad)
	OS.kill(OS.get_process_id())

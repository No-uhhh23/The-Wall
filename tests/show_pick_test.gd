extends SceneTree
## The page on which you choose what hangs on a board at home, or stands on a stand or plinth (scripts/housing/show_pick.gd):
## it fits on the screen at every interface size, rows are low, the thing hangs there, every way out works. And the talk
## box: a question with a picture or with many answers stays on the screen.
##   godot --headless --path . --script res://tests/show_pick_test.gd          10 s
## Pictures: xvfb-run -a godot --rendering-driver vulkan --resolution 1920x1080 ... -- --shots=<folder>

var fails := 0
var shots := ""
var got: Variant = null


func _ok(cond: bool, what: String) -> void:
	fails += int(not cond)
	print(("ok    " if cond else "FAIL  ") + what)


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(called: String) -> void:
	if shots != "":
		await _frames(12)
		root.get_texture().get_image().save_png(shots.path_join(called + ".png"))


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		root.push_input(ev)


func _open(page: CanvasLayer, kind: String, ids: Array) -> void:
	got = null
	got = await page.ask(kind, 1, ids)


func _inside(c: Control) -> bool:
	return Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(0.5).encloses(c.get_global_rect())


func _run() -> void:
	SaveGame.new_game("metal", "male")
	PlayerData.started = false
	PlayerData.ensure_started()
	var Page: GDScript = load("res://scripts/housing/show_pick.gd")
	var arms: Array = []
	var sorts := {}
	for id: String in ItemCatalog.ids_by_kind("weapon"):      # one of every sort, and some more to scroll
		var sort: String = ItemCatalog.get_item(id).weapon_type
		if int(sorts.get(sort, 0)) < 2:
			sorts[sort] = int(sorts.get(sort, 0)) + 1
			arms.append(StringName(id))
	var suits := Array(ItemCatalog.ids_by_kind("armor")).slice(0, 4).map(func(s: String) -> StringName: return StringName(s))
	var keeps := PlayerData.SAMPLE_ITEMS.keys().filter(func(s: Variant) -> bool: return Homestead.fits("relics", StringName(s))).slice(0, 5)
	for size: float in ([1.0, 1.5] if shots == "" else [1.0]):
		root.content_scale_factor = size
		for kind: String in (["weapons", "armor", "relics"] if shots == "" else ["weapons", "armor"]):
			var ids: Array = {"weapons": arms, "armor": suits, "relics": keeps}[kind]
			if ids.is_empty():
				_ok(false, "something to show: " + kind)
				continue
			var page: CanvasLayer = Page.new()
			root.add_child(page)
			_open(page, kind, ids)
			await _frames(8)
			_ok(page.is_open and OneMenu.opened(self).has(page), "%s x%.1f: open, and known to OneMenu" % [kind, size])
			_ok(_inside(page._list.get_parent().get_parent().get_parent().get_parent()), "the page is on the screen")
			_ok(page._list.get_child(0).size.y <= 60.0, "low rows (%d)" % page._list.get_child(0).size.y)
			for i: int in ([0, 12, 33] if shots != "" and kind == "weapons" else range(mini(3, ids.size()))):
				page._list.get_child(i).grab_focus()
				await _frames(6)
				_ok(page._at == i and page._things.has(ids[i]) and page._things[ids[i]].get_child_count() > 0, "stands there: %s" % ids[i])
				_ok(_inside(page._no), "the buttons are on the screen")
				if shots != "":
					await _shot("%s_%d" % [kind, i])
			if kind == "weapons":
				page._list.get_child(1).grab_focus()
				_key(KEY_ENTER)
				await _frames(2)
				_ok(got == ids[1] and not page.is_open, "Enter hangs it up")
			else:
				_key(KEY_ESCAPE)
				await _frames(2)
				_ok(got == &"" and not page.is_open, "Esc: nothing")
			page.queue_free()
			await _frames(2)
		var box: CanvasLayer = load("res://scripts/intro/dialogue_box.gd").new()
		root.add_child(box)
		await _frames(2)
		var tall: Texture2D = load(ItemCatalog.get_item(arms[0]).icon)
		box.ask("", "A question whose answers carry a large picture, and which is itself rather long, so that it takes two lines at least, whatever the size of the letters.",
				["One", "Two", "Three", "Four", "Five", "Six", "More", "Not now"], {0: tall})
		await _frames(4)
		_ok(box._choices.get_child(0).size.y < 50.0, "a picture in an answer is small (%d)" % box._choices.get_child(0).size.y)
		_ok(box.top() >= 0.0, "the talk box ends below the top of the screen (%d)" % box.top())
		await _shot("talk")
		box.queue_free()
		await _frames(2)
	print("show_pick_test: %d failed" % fails)
	quit(mini(fails, 1))

extends SceneTree
## The interface size reaches the letters of every full page: at 1.5 none is drawn smaller than 26 px on a 1080-line screen
## (18 at 1.0), nothing is off the screen, cut by its box or lying on another word; a full bag, long names, three shapes
## of screen; and it follows the slider with the page open. Drawn letters (skill tree, map) are not seen by this: look.
##   XDG_DATA_HOME=/tmp/x godot --headless --path . --script res://tests/letters_test.gd
##   -- --shots=/tmp/dir (needs a renderer)   -- --list=/tmp/file (where everything stands at 1.0, to compare two versions)

const PAGES := {
	"stables": "res://scripts/mounts/mount_shop.gd",
	"songbook": "res://scripts/essentials/songbook_menu.gd",
	"keys and accessibility": "res://scripts/essentials/essentials_panel.gd",
	"Wallbones": "res://scripts/chronicle/wallbones.gd",
	"potion book": "res://scripts/alchemy/alchemy_menu.gd",
}
const SCENES := {"title": "res://scenes/ui/title_menu.tscn", "class select": "res://scenes/ui/character_select.tscn"}
const TABS := ["inventory", "quests", "skills", "map", "creatures", "chronicle", "friends", "settings"]
const SHAPES := [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(1440, 1080)]

var _fails := 0
var _shots := ""
var _list: FileAccess
var _shape := Vector2i.ZERO
var _scale := 1.0


func _initialize() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
			RenderingServer.render_loop_enabled = false      # only the kept pictures are drawn
		if a.begins_with("--list="):
			_list = FileAccess.open(a.substr(7), FileAccess.WRITE)
	SaveGame.new_game("apothecary", "female", "Maximiliana the Elder")
	PlayerData.started = false
	PlayerData.ensure_started()
	PlayerData.add_gold(1234567)
	PlayerData.level = 23
	PlayerData.skill_points = 12
	PlayerData.carried_xp = 1800
	var n := 0
	for id: StringName in ItemCatalog.all_ids():
		if n < 60 and String(ItemCatalog.get_item(id).name).length() > 18:
			PlayerData.bag.append({"id": id, "count": 1})
			n += 1
	for shape: Vector2i in SHAPES:
		_shape = shape
		root.size = shape
		var place := Node3D.new()
		root.add_child(place)
		current_scene = place
		await _wait(3)
		var menu := GameMenu.new()
		place.add_child(menu)
		await _wait(3)
		for tab: String in TABS:
			root.content_scale_factor = 1.0
			menu.open(tab)
			await _wait(25)
			if tab == "inventory":
				menu._tabs.inventory._selected_role = "bag"
				menu._tabs.inventory._selected_key = PlayerData.bag.size() - 1
				menu._tabs.inventory.refresh()
			await _both(tab, menu._root)
			if tab == "skills":
				var page: Control = menu._tabs.skills
				var stars: Control = page._canvas
				if page._sky.get_v_scroll_bar().max_value > page._sky.size.y + 40.0:      # reading by mouse leaves the page where it is
					page._sky.scroll_vertical = 40
					for star: StringName in stars._pos:
						stars.hovered.emit(star)
						await _wait(2)
						if page._sky.scroll_vertical != 40:
							_fails += 1
							print("FAIL  the tree jumped to ", page._sky.scroll_vertical, " at ", star)
							break
				for star: StringName in stars._pos:      # every star comes into view when it is walked to, with its name
					stars._set_hover(star)
					await _wait(3)
					var y: float = stars._pos[star].y - page._sky.scroll_vertical
					if y < 24.0 or y > page._sky.size.y - 55.0:
						_fails += 1
						print("FAIL  star out of view at 1.5: ", star, " ", y, " of ", page._sky.size.y, " scrolled ", page._sky.scroll_vertical, " of ", page._sky.get_v_scroll_bar().max_value, " fs ", stars._fs, " scale ", root.content_scale_factor)
				menu._tabs.skills._on_mastery = true
				menu._tabs.skills.refresh()
				await _both("mastery", menu._root)
		menu.queue_free()
		for what: String in PAGES:
			root.content_scale_factor = 1.0
			var page: CanvasLayer = load(PAGES[what]).new()
			place.add_child(page)
			await _wait(3)
			if what == "potion book":
				page._open_book()
			elif what == "songbook":      # opens only at the stand
				while not page._to_come.is_empty():
					page._next_row()
				page._refresh()
				page._root.visible = true
			else:
				page.open()
			await _wait(25)
			await _both(what, page._root)
			page.queue_free()
			await _wait(2)
		for what: String in SCENES:
			root.content_scale_factor = 1.0
			change_scene_to_file(SCENES[what])
			await _wait(60)
			await _both(what, current_scene.get("_page") if what == "class select" else current_scene.get("_ui"))
	print("RESULT LETTERS ", "PASS" if _fails == 0 else "FAILED %d" % _fails)
	OS.kill(OS.get_process_id())


## At 1.0, and then at 1.5 with the page open.
func _both(what: String, page: Control) -> void:
	for scale: float in [1.0, 1.5]:
		_scale = scale
		root.content_scale_factor = scale
		await _wait(10)
		_look(what, page)
		if _shots != "":
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/%s_%d_%d.jpg" % [_shots, what.replace(" ", "_"), _shape.x, roundi(scale * 10)], 0.9)


func _look(what: String, page: Control) -> void:
	var view := page.get_viewport_rect().grow(1.5)
	var seen: Array = []
	var small: PackedStringArray = []
	var off: PackedStringArray = []
	var over: PackedStringArray = []
	var px := roundf(26.0 * _scale / 1.5) if _scale > 1.0 else 18.0
	for c: Control in page.find_children("*", "Control", true, false):
		var words := ""
		if c is RichTextLabel:
			words = c.get_parsed_text()
		elif c is Label or c is Button or c is LineEdit:
			words = c.text
		if c is Label and c.get_parent() is Button:
			continue      # part of the button
		if words.strip_edges() == "" or not c.is_visible_in_tree() or c.size.x < 1.0:
			continue
		var xf := c.get_global_transform_with_canvas()
		var letters := c.get_theme_font_size("normal_font_size" if c is RichTextLabel else "font_size")
		var tall := letters * (root.get_final_transform() * xf).get_scale().y * 1080.0 / minf(_shape.y, _shape.x * 9.0 / 16.0)
		if tall < px - 0.6:
			small.append("%s (%.0f)" % [words.left(16), tall])
		var r := xf * Rect2(Vector2.ZERO, c.size)
		if _list and _scale == 1.0:
			_list.store_line("%s %s %s %d | %s" % [what, _shape, Rect2i(r), letters, words.left(20)])
		var box := _box_of(c, page)
		var wide: bool = c is Label and c.autowrap_mode == TextServer.AUTOWRAP_OFF and (c as Label).get_minimum_size().x > c.size.x + 1.5
		if box:
			var br := (box.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, box.size)).grow(1.5)
			if r.position.x < br.position.x or r.end.x > br.end.x:
				wide = true
			if not br.intersects(r):
				continue
			r = r.intersection(br)
		if wide or not view.encloses(r):
			off.append(words.left(18))
		if not c is Button:
			for s: Array in seen:
				if (s[0] as Rect2).grow(-3.0).intersects(r.grow(-3.0)):
					over.append("%s / %s" % [words.left(14), s[1]])
		seen.append([r, words.left(14)])
	var good := seen.size() > 3 and small.is_empty() and off.is_empty() and over.is_empty()
	_fails += 0 if good else 1
	print("ok    " if good else "FAIL  ", what, " %s at %.1f: %d words" % [_shape, _scale, seen.size()],
			"" if small.is_empty() else ", small: " + ", ".join(small.slice(0, 5)), "" if off.is_empty() else ", cut: " + ", ".join(off.slice(0, 5)),
			"" if over.is_empty() else ", one on the other: " + ", ".join(over.slice(0, 4)))


func _box_of(c: Node, page: Node) -> ScrollContainer:
	while c != page:
		if c is ScrollContainer:
			return c
		c = c.get_parent()
	return null

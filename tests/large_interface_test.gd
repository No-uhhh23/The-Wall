extends SceneTree
## Every full page at the largest interface size on a small screen (1.5, as on 1280x720): no word, button or slider
## may lie off the screen, or nobody can use it, not even to make the interface smaller again. Seconds, headless.
##   XDG_DATA_HOME=/tmp/x godot --headless --path . --script res://tests/large_interface_test.gd
## A new full page: UiTheme.keep_fit(its root) after add_child, and a line in PAGES.

const PAGES := {
	"stables": "res://scripts/mounts/mount_shop.gd",
	"songbook": "res://scripts/essentials/songbook_menu.gd",
	"keys and accessibility": "res://scripts/essentials/essentials_panel.gd",
	"Wallbones": "res://scripts/chronicle/wallbones.gd",
	"potion book": "res://scripts/alchemy/alchemy_menu.gd",
}
const SCENES := {"title": "res://scenes/ui/title_menu.tscn", "class select": "res://scenes/ui/character_select.tscn"}
const TABS := ["inventory", "quests", "skills", "map", "creatures", "chronicle", "friends", "settings"]

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE      # headless has no window: a 16:9 page all the same
	root.content_scale_factor = 1.5
	SaveGame.new_game("apothecary", "female", "Lily")
	PlayerData.started = false
	PlayerData.ensure_started()
	var place := Node3D.new()
	root.add_child(place)
	current_scene = place
	await _wait(3)
	for what: String in PAGES:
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
		await _wait(30)
		_look(what, page._root)
		page.queue_free()
		await _wait(2)
	var menu := GameMenu.new()
	place.add_child(menu)
	await _wait(3)
	for tab: String in TABS:
		menu.open(tab)
		await _wait(30)
		_look("menu, " + tab, menu._root)
	for what: String in SCENES:
		change_scene_to_file(SCENES[what])
		await _wait(40)
		_look(what, current_scene.get("_page") if what == "class select" else current_scene.get("_ui"))
	print("LARGE INTERFACE ", "PASS" if _fails == 0 else "FAILED %d" % _fails)
	OS.kill(OS.get_process_id())


func _look(what: String, page: Control) -> void:
	var view := page.get_viewport_rect().grow(1.5)
	var seen := 0
	var off: PackedStringArray = []
	for c: Control in page.find_children("*", "Control", true, false):
		if not (c is Label or c is BaseButton or c is Slider) or not c.is_visible_in_tree() or c.size.x < 1.0 or _scrolls(c, page):
			continue
		seen += 1
		if not view.encloses(c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)):
			off.append(str(c.get("text") if c.get("text") != null else c.name))
	var good := seen > 3 and off.is_empty()
	_fails += 0 if good else 1
	print("ok    " if good else "FAIL  ", what, ": %d seen, off the screen: %s" % [seen, ", ".join(off.slice(0, 6))])


func _scrolls(c: Node, page: Node) -> bool:
	while c != page:
		if c is ScrollContainer:
			return true
		c = c.get_parent()
	return false

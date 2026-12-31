extends MenuTab
## Settings: the start menu's SettingsPanel (shared, so options live in one
## place) when it exists, the controls at a glance, and the way out.

var _lost: Label
var _holder: Control
var _net: Node
var _net_word: Label
var _net_button: Button


func _ready() -> void:
	var row := UiTheme.hbox(26)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(row)

	var left := UiTheme.vbox(10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	_lost = UiTheme.label("Controller lost. The world waits.")
	_lost.add_theme_font_override("font", UiTheme.font("heading_bold"))
	_lost.add_theme_font_size_override("font_size", 26)
	_lost.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	_lost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lost.hide()
	left.add_child(_lost)
	var panel_script := _global_script(&"SettingsPanel")
	if panel_script:
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		left.add_child(scroll)
		var p: Control = panel_script.new()
		# It keeps its own TitleTheme: same palette, and it styles sliders,
		# checkboxes and drop-downs that UiTheme does not.
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if "embedded" in p:
			p.embedded = true
		if p.has_signal("closed"):
			p.closed.connect(func(): menu.close())
		scroll.add_child(p)
		_holder = p
	else:
		left.add_child(section("Options"))
		_holder = UiTheme.panel("Card")
		_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left.add_child(_holder)
		var l := UiTheme.label("Options arrive with the start menu.", "Italic")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_holder.add_child(l)

	var right := UiTheme.vbox(10)
	right.custom_minimum_size.x = 300
	row.add_child(right)
	right.add_child(section("Controls"))
	var grid := GridContainer.new()
	grid.columns = 4   # two pairs a row: in one column Quit fell off the screen
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 5)
	for k in [["{move}", "Move"], ["{sprint}", "Sprint"], ["{jump}", "Jump"], ["{look}", "Look"],
			["{menu_inventory}", "Inventory"], ["{menu_quests}", "Quests"], ["{menu_skills}", "Skills"], ["{menu_map}", "Map"], ["{menu_creatures}", "Creatures"],
			["{menu_chronicle}", "Chronicle"], ["{menu_friends}", "Friends"], ["{pages}", "Switch tab"], ["1 - 8", "Go to page"],
			["{menu}", "Menu"]]:
		var cap := UiTheme.label("", "KeyCap")
		Controls.say(cap, k[0])
		cap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		grid.add_child(cap)
		grid.add_child(UiTheme.label(k[1], "Caption"))
	right.add_child(grid)
	right.add_child(UiTheme.spacer())
	_build_together(right)
	right.add_child(section("Leave"))
	right.add_child(UiTheme.label("The world waits while you are here.", "Italic"))
	var resume := UiTheme.button("RETURN TO THE GAME", "PrimaryButton")
	resume.pressed.connect(func(): menu.close())
	right.add_child(resume)
	var title_scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if title_scene != "" and get_tree().current_scene and title_scene != get_tree().current_scene.scene_file_path:
		var to_title := UiTheme.button("RETURN TO TITLE", "GhostButton")
		to_title.pressed.connect(func():
			menu.leaving = true       # the world stays still until the curtain has it
			menu.close()
			var flow := _global_script(&"GameFlow")
			if flow:
				flow.call("to_title", get_tree())
			else:
				get_tree().change_scene_to_file(title_scene))
		right.add_child(to_title)
	var quit := UiTheme.button("QUIT THE GAME", "GhostButton")
	quit.pressed.connect(func(): LoadingScreen.quit_safely(get_tree()))
	right.add_child(quit)


## Your world, open to somebody on the same Wi-Fi or not; or whose world you are in.
func _build_together(to: Control) -> void:
	_net = get_node_or_null("/root/Together")
	if _net == null:
		return
	to.add_child(section("Play together"))
	_net_word = UiTheme.label("", "Italic", true)
	to.add_child(_net_word)
	_net_button = UiTheme.button("", "GhostButton")
	to.add_child(_net_button)
	_net_button.pressed.connect(func() -> void:
		if _net.role == 0:
			_net.open_world()
		else:
			_net.close("You are alone in your world again."))
	_net.changed.connect(_show_together)
	_show_together()


func _show_together() -> void:
	_net_word.text = _net.news if _net.news != "" else "Only you are in this world."
	_net_button.text = ["OPEN MY WORLD TO THE WI-FI", "CLOSE MY WORLD", "LEAVE THEIR WORLD"][_net.role]


## The controller dropped out: the page came by itself and says why.
func say_pad_lost(lost: bool) -> void:
	_lost.visible = lost


static func _global_script(n: StringName) -> Script:
	for c in ProjectSettings.get_global_class_list():
		if c["class"] == n:
			return load(c["path"])
	return null

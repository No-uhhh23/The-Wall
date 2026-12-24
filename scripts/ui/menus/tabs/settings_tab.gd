extends MenuTab
## Settings: the start menu's SettingsPanel (shared, so options live in one
## place) when it exists, the controls at a glance, and the way out.

var _holder: Control


func _ready() -> void:
	var row := UiTheme.hbox(26)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(row)

	var left := UiTheme.vbox(10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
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
			["{menu_chronicle}", "Chronicle"], ["{menu_friends}", "Friends"], ["{pages}", "Switch tab"], ["1 - 8", "Jump to page"],
			["{menu}", "This menu"]]:
		var cap := UiTheme.label("", "KeyCap")
		Controls.say(cap, k[0])
		cap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		grid.add_child(cap)
		grid.add_child(UiTheme.label(k[1], "Caption"))
	right.add_child(grid)
	var people := get_node_or_null("/root/People")
	if people:
		# Voices for everyone who talks (scripts/people/people_voice.gd).
		right.add_child(section("Voices"))
		var vo := OptionButton.new()
		var modes: Array = PeopleVoice.MODES
		for i in modes.size():
			vo.add_item(PeopleVoice.MODE_NAMES[modes[i]], i)
			if modes[i] == "spoken" and not people.voice.can_speak():
				vo.set_item_text(i, PeopleVoice.MODE_NAMES[modes[i]] + " (none installed)")
		vo.selected = maxi(modes.find(people.voice.mode), 0)
		vo.item_selected.connect(func(i: int): people.voice.set_mode(modes[i]); people.voice.speak("Odric", "Like this, then."))
		right.add_child(vo)
		var vrow := UiTheme.hbox(10)
		right.add_child(vrow)
		vrow.add_child(UiTheme.label("Volume", "Caption"))
		var vs := HSlider.new()
		vs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		vs.min_value = 0.0
		vs.max_value = 1.0
		vs.step = 0.05
		vs.value = people.voice.volume
		var vpct := UiTheme.label("%d%%" % roundi(vs.value * 100.0), "StatValue")
		vpct.custom_minimum_size.x = 48
		vpct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vs.value_changed.connect(func(v: float):
			people.voice.set_volume(v)
			vpct.text = "%d%%" % roundi(v * 100.0))
		vrow.add_child(vs)
		vrow.add_child(vpct)
	right.add_child(UiTheme.spacer())
	right.add_child(section("Leave"))
	var resume := UiTheme.button("RETURN TO THE GAME", "PrimaryButton")
	resume.pressed.connect(func(): menu.close())
	right.add_child(resume)
	var title_scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if title_scene != "" and get_tree().current_scene and title_scene != get_tree().current_scene.scene_file_path:
		var to_title := UiTheme.button("RETURN TO TITLE", "GhostButton")
		to_title.pressed.connect(func():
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


static func _global_script(n: StringName) -> Script:
	for c in ProjectSettings.get_global_class_list():
		if c["class"] == n:
			return load(c["path"])
	return null

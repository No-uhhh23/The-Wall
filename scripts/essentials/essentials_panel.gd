class_name EssentialsPanel
extends CanvasLayer
## "Keys & accessibility": the screen behind the button Essentials adds to
## the Settings panel (title screen and in-game). Two pages:
##   Keys          - rebind every action (keyboard / mouse), see the
##                   controller buttons, restore defaults.
##   Accessibility - UI size, colour-blind filter, high-contrast HUD, toggle
##                   instead of hold, controller look, vibration, compass,
##                   tips, autosave, dynamic music.
## Saved in user://essentials.cfg (EssentialsSettings).

signal closed

var is_open := false

var _root: Control
var _pages: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _capture_action := ""
var _capture_button: Button
var _note: Label
var _key_buttons: Dictionary = {}


func _init() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_ui")


func _ready() -> void:
	_build()
	_root.visible = false


func open(page := "Keys") -> void:
	if not is_open:
		UiSfx.play("open")
		_root.modulate.a = 0.0
		_root.create_tween().tween_property(_root, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_SINE)
	is_open = true
	_root.visible = true
	_refresh_keys()
	_show(page)
	_tab_buttons[page].grab_focus.call_deferred()


func close() -> void:
	if not is_open:
		return
	_capture_action = ""
	is_open = false
	_root.visible = false
	UiSfx.play("close")
	EssentialsSettings.save()
	closed.emit()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if _capture_action != "":
		if event is InputEventKey and event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			if event.physical_keycode == KEY_ESCAPE:
				_end_capture("Kept the old key.")
				return
			_finish_capture(event)
		elif event is InputEventMouseButton and event.pressed:
			get_viewport().set_input_as_handled()
			_finish_capture(event)
		return
	if (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]):
		get_viewport().set_input_as_handled()
		close()


# --- Keys ---------------------------------------------------------------------

func _start_capture(action: String, b: Button) -> void:
	_capture_action = action
	_capture_button = b
	b.text = "Press a key or mouse button..."
	_say("Press the new key for \"%s\". Esc keeps the old one." % Controls.info(action)[1], true)


func _finish_capture(ev: InputEvent) -> void:
	var action := _capture_action
	# Ignore the click that started the capture.
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and _capture_button and _capture_button.get_global_rect().has_point(_capture_button.get_global_mouse_position()) and Engine.get_process_frames() - int(_capture_button.get_meta("frame", 0)) < 2:
		return
	var clash := Controls.conflicts(action, ev)
	Controls.rebind(action, ev)
	_end_capture("Now %s." % Controls.event_text(ev) + ("  Also used for: %s." % ", ".join(clash) if not clash.is_empty() else ""), clash.is_empty())


func _end_capture(msg: String, good := true) -> void:
	_capture_action = ""
	_capture_button = null
	_refresh_keys()
	_say(msg, good)


func _refresh_keys() -> void:
	for a in _key_buttons:
		(_key_buttons[a] as Button).text = Controls.binding_text(a)


# --- Build --------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	UiTheme.keep_fit(_root, Vector2(900, 648))
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.035, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var card := UiTheme.panel("Glass")
	card.custom_minimum_size = Vector2(860, 620)
	center.add_child(card)
	var v := UiTheme.vbox(10)
	card.add_child(v)
	var head := UiTheme.label("KEYS & ACCESSIBILITY", "HeadingLarge")
	head.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var tabs := UiTheme.hbox(6)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	var group := ButtonGroup.new()
	for name in ["Keys", "Accessibility"]:
		var b := UiTheme.button(name, "TabButton")
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(180, 40)
		b.pressed.connect(_show.bind(name))
		tabs.add_child(b)
		_tab_buttons[name] = b
	v.add_child(tabs)
	v.add_child(UiTheme.divider())
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(stack)
	_pages["Keys"] = _keys_page(stack)
	_pages["Accessibility"] = _access_page(stack)
	v.add_child(UiTheme.divider())
	var foot := UiTheme.hbox(12)
	_note = UiTheme.label("", "Caption")
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_note)
	var back := UiTheme.button("Back", "PrimaryButton")
	back.custom_minimum_size.x = 150
	back.pressed.connect(close)
	foot.add_child(back)
	v.add_child(foot)


func _show(name: String) -> void:
	for k in _pages:
		_pages[k].visible = k == name
	_tab_buttons[name].button_pressed = true


func _scroll_page(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	parent.add_child(scroll)
	var list := UiTheme.vbox(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(UiTheme.off_bar(list))
	return list


func _keys_page(parent: Control) -> Control:
	var list := _scroll_page(parent)
	var section := ""
	for a in Controls.ACTIONS:
		if a[2] != section:
			section = a[2]
			var s := UiTheme.label(section.to_upper(), "Subheading")
			list.add_child(s)
		var row := UiTheme.hbox(12)
		var l := UiTheme.label(a[1], "")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := UiTheme.button("", "GhostButton")
		b.custom_minimum_size = Vector2(250, 34)
		var action: String = a[0]
		b.pressed.connect(func():
			b.set_meta("frame", Engine.get_process_frames())
			_start_capture(action, b))
		row.add_child(b)
		_key_buttons[action] = b
		var pad := UiTheme.label(Controls.pad_text(action), "Caption")
		pad.custom_minimum_size.x = 150
		row.add_child(pad)
		list.add_child(row)
	var reset := UiTheme.button("Restore default keys", "GhostButton")
	reset.pressed.connect(func():
		Controls.reset_all()
		_refresh_keys()
		_say("Keys are back to the defaults.", true))
	list.add_child(UiTheme.spacer(8))
	list.add_child(reset)
	list.get_parent().get_parent().name = "KeysPage"
	return list.get_parent().get_parent()


func _access_page(parent: Control) -> Control:
	var list := _scroll_page(parent)
	_heading(list, "Seeing")
	_slider(list, "ui_scale", "Interface size", 0.8, 1.5, 0.05)
	_option(list, "colorblind", "Colour-blind filter", EssentialsSettings.COLORBLIND_MODES)
	_slider(list, "colorblind_strength", "Filter strength", 0.0, 1.0, 0.05)
	_check(list, "text_contrast", "Darker backing behind HUD text")
	_heading(list, "Playing")
	_check(list, "toggle_sprint", "Sprint: tap to toggle instead of hold")
	_check(list, "toggle_block", "Block / aim: tap to toggle instead of hold")
	_slider(list, "stick_look_speed", "Controller look speed", 0.3, 2.5, 0.05)
	_check(list, "stick_invert_y", "Invert controller vertical look")
	_check(list, "vibration", "Controller vibration")
	_heading(list, "Help")
	_check(list, "compass", "Compass and markers")
	_check(list, "minimap", "Round minimap")
	_check(list, CalmFade.KEY, "Fade health and ability bars when nothing is happening")
	_check(list, "quests_hidden", "Hide quests and their markers")
	_check(list, "tips", "First-time tips")
	var again := UiTheme.button("Show all tips again", "GhostButton")
	again.pressed.connect(func():
		Tips.reset()
		_say("Tips will show again as things happen.", true))
	list.add_child(again)
	_option(list, "autosave_minutes", "Autosave in the outpost", ["Off", "Every 2 minutes", "Every 3 minutes", "Every 5 minutes", "Every 10 minutes"], [0, 2, 3, 5, 10])
	_check(list, "dynamic_music", "Music follows the action")
	list.get_parent().get_parent().name = "AccessPage"
	return list.get_parent().get_parent()


func _heading(list: Control, text: String) -> void:
	var s := UiTheme.label(text.to_upper(), "Subheading")
	list.add_child(s)


func _row(list: Control, text: String) -> HBoxContainer:
	var row := UiTheme.hbox(12)
	var l := UiTheme.label(text, "")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	list.add_child(row)
	return row


func _check(list: Control, key: String, text: String) -> void:
	var row := _row(list, text)
	var c := CheckBox.new()
	c.button_pressed = bool(EssentialsSettings.get_value(key))
	c.text = "On" if c.button_pressed else "Off"
	c.toggled.connect(func(on: bool):
		c.text = "On" if on else "Off"
		EssentialsSettings.set_value(key, on))
	EssentialsSettings.changed().connect(func(k: String, v: Variant):     # changed by its own key
		if k == key and c.button_pressed != bool(v):
			c.set_pressed_no_signal(bool(v))
			c.text = "On" if v else "Off")
	row.add_child(c)


func _slider(list: Control, key: String, text: String, lo: float, hi: float, step: float) -> void:
	var row := _row(list, text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size = Vector2(260, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value = float(EssentialsSettings.get_value(key))
	var val := UiTheme.label("%d%%" % int(round(s.value * 100)), "StatValue")
	val.custom_minimum_size.x = 64
	s.value_changed.connect(func(x: float):
		val.text = "%d%%" % int(round(x * 100))
		if key != "ui_scale":
			EssentialsSettings.set_value(key, x))
	# Interface size applies on release, so the slider doesn't jump under the mouse.
	if key == "ui_scale":
		s.drag_ended.connect(func(_changed: bool): EssentialsSettings.set_value(key, s.value))
		s.focus_exited.connect(func(): EssentialsSettings.set_value(key, s.value))
	row.add_child(s)
	row.add_child(val)


func _option(list: Control, key: String, text: String, names: Array, values: Array = []) -> void:
	var row := _row(list, text)
	var o := OptionButton.new()
	for n in names:
		o.add_item(n)
	o.custom_minimum_size.x = 300
	var cur: Variant = EssentialsSettings.get_value(key)
	o.selected = values.find(int(cur)) if not values.is_empty() else int(cur)
	if o.selected < 0:
		o.selected = 0
	o.item_selected.connect(func(i: int):
		EssentialsSettings.set_value(key, values[i] if not values.is_empty() else i))
	row.add_child(o)


func _say(text: String, good: bool) -> void:
	_note.text = text
	_note.add_theme_color_override("font_color", UiTheme.C.good.lerp(UiTheme.C.ivory, 0.3) if good else UiTheme.C.bad)

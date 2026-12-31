class_name SettingsPanel
extends PanelContainer
## Options screen: Audio, Display and Controls tabs. Changes apply live
## through GameSettings and are written to disk when the panel closes.
## Reusable: the title screen and the in-game pause menu both instance it.
##
##   var p := SettingsPanel.new()
##   p.closed.connect(func(): p.queue_free())
##   add_child(p)

signal closed

## Off when a parent already provides a theme (e.g. the shared UiTheme).
@export var apply_own_theme := true
## Inside the in-game menu: no own heading or Back button (the menu has its
## page title and its own way out), flat glass background, and the page
## buttons and footer wear the menu's UiTheme so it matches every other tab.
@export var embedded := false

const ROW_LABEL_WIDTH := 250.0
## Said when the voices are changed, so that you hear what you chose. A recorded line, or it stays silent.
const SAMPLE := ["Odric", "Mind how you go."]
const HEARD := {                       # what a sound bar plays once it rests
	"master_volume": ["res://audio/combat/hit_slash_1.wav", &"Master"],
	"sfx_volume": ["res://audio/combat/hit_slash_1.wav", &"SFX"],
	"ambience_volume": ["res://audio/wonders/bird_sing.ogg", &"Ambience"],
}
var _heard: AudioStreamPlayer

var _pages: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _controls: Dictionary = {}  # key -> control, for refresh after reset
var _first_focus: Control
var _scroll: ScrollContainer


func _ready() -> void:
	if apply_own_theme:
		theme = TitleTheme.get_theme()
	custom_minimum_size = Vector2(560, 420) if embedded else Vector2(760, 640)
	if embedded:
		_letters_changed()
		var bg: StyleBox = UiTheme.get_theme().get_stylebox("panel", "Card").duplicate()
		bg.content_margin_left = 28
		bg.content_margin_right = 28
		bg.content_margin_top = 20
		bg.content_margin_bottom = 20
		add_theme_stylebox_override("panel", bg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)

	var heading := Label.new()
	heading.theme_type_variation = &"HeadingLabel"
	heading.text = "Settings"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.visible = not embedded
	v.add_child(heading)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 6)
	v.add_child(tabs)
	var group := ButtonGroup.new()
	for name in ["Audio", "Display", "Controls"]:
		var b := Button.new()
		b.text = name
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(150, 42)
		if embedded:
			UiTheme.wear(b)
			b.theme_type_variation = &"ChipButton"
			b.custom_minimum_size = Vector2(130, 36)
		b.pressed.connect(_show_page.bind(name))
		tabs.add_child(b)
		_tab_buttons[name] = b
	v.add_child(HSeparator.new())

	# A page longer than the panel scrolls: its last rows used to lie under the buttons below.
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	v.add_child(_scroll)
	var stack := MarginContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("margin_right", 12)
	_scroll.add_child(stack)
	_pages["Audio"] = _page(stack, [
		["slider", "master_volume", "Master volume", 0.0, 1.0, 0.01, "pct"],
		["slider", "music_volume", "Music", 0.0, 1.0, 0.01, "pct"],
		["slider", "sfx_volume", "Effects", 0.0, 1.0, 0.01, "pct"],
		["slider", "ambience_volume", "Ambience", 0.0, 1.0, 0.01, "pct"],
		["slider", "speaker_delay", "Wireless speaker delay (footsteps)", 0.0, 0.3, 0.01, "ms"],
	] + _voice_rows())
	_pages["Display"] = _page(stack, [
		["option", "window_mode", "Window", GameSettings.WINDOW_MODES, "F11"],
		["slider", "brightness", "Brightness", Brightness.LOWEST, Brightness.HIGHEST, 0.05, "pct"],
		["option", "fps_limit", "Frame rate limit", GameSettings.FPS_LIMITS.map(
				func(f: int) -> String: return "Unlimited" if f == 0 else "%d fps" % f), "", "vsync", "Vertical sync"],
		["slider", "render_scale", "Render scale", 0.5, 1.0, 0.05, "pct"],
		["option", "render_cap", "Render resolution cap", GameSettings.RENDER_CAP_NAMES],
		["option", "upscaler", "Upscaling", GameSettings.UPSCALER_NAMES],
		["option", "ao_quality", "Ambient occlusion", GameSettings.AO_QUALITY_NAMES],
	])
	_pages["Controls"] = _page(stack, [
		["slider", "mouse_sensitivity", "Mouse sensitivity", 0.2, 3.0, 0.05, "x"],
		["check", "invert_y", "Invert vertical look"],
		["slider", "fov", "Field of view", 55.0, 100.0, 1.0, "deg"],
		["check", "camera_shake", "Camera shake on hits"],
		["check", "talk_camera", "Show faces in conversations"],
		["check", "aim_first_person", "First-person view when aiming (V switches)"],
		["slider", "aim_zoom", "Aim zoom", 1.0, 2.5, 0.05, "x"],
	])

	v.add_child(HSeparator.new())
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	v.add_child(footer)
	var reset := Button.new()
	reset.text = "Restore defaults"
	reset.pressed.connect(_on_reset)
	if embedded:
		UiTheme.wear(reset)
		reset.theme_type_variation = &"GhostButton"
		reset.text = "RESTORE DEFAULTS"
	footer.add_child(reset)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(gap)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size.x = 160
	back.pressed.connect(close)
	back.visible = not embedded
	footer.add_child(back)

	GameSettings.changed().connect(_on_changed)
	_tab_buttons["Audio"].button_pressed = true
	_show_page("Audio")
	if not embedded:
		_tab_buttons["Audio"].grab_focus.call_deferred()


## F11 may switch the window while this is open.
func _on_changed(key: String, _value: Variant) -> void:
	if key == "window_mode":
		_controls[key].selected = _option_index(key)


func close() -> void:
	GameSettings.save()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or embedded:
		return   # embedded: the game menu owns Esc and Q / E
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode in [KEY_Q, KEY_E]:
		var names := ["Audio", "Display", "Controls"]
		var cur := 0
		for i in names.size():
			if _pages[names[i]].visible:
				cur = i
		var nxt: String = names[wrapi(cur + (1 if event.physical_keycode == KEY_E else -1), 0, 3)]
		_tab_buttons[nxt].button_pressed = true
		_show_page(nxt)


## Voices are kept by PeopleVoice, not by GameSettings: the same two rows, another place.
func _voice() -> Node:
	var people := get_node_or_null(^"/root/People")
	return people.voice if people else null


func _voice_rows() -> Array:
	var v := _voice()
	if v == null:
		return []
	var names: Array = v.MODES.map(func(m: String) -> String:
		return v.MODE_NAMES[m] + (" (none installed)" if m == "spoken" and not v.can_speak() else ""))
	return [["slider", "voice_volume", "Voices", 0.0, 1.0, 0.01, "pct"], ["option", "voice_mode", "Speech", names]]


func _value(key: String) -> Variant:
	match key:
		"voice_volume": return _voice().volume
		"voice_mode": return maxi(_voice().MODES.find(_voice().mode), 0)
	return GameSettings.get_value(key)


func _put(key: String, to: Variant) -> void:
	match key:
		"voice_volume": _voice().set_volume(to)
		"voice_mode":
			_voice().set_mode(_voice().MODES[to])
			_voice().speak(SAMPLE[0], SAMPLE[1])
		_: GameSettings.set_value(key, to)


## In the game's menu it wears the menu's look; only the ticks and the sliders' knobs stay the title's.
func _letters_changed() -> void:
	if embedded and apply_own_theme:
		theme = TitleTheme.get_theme().duplicate()
		theme.merge_with(UiTheme.get_theme(UiTheme.least(self)))


func _show_page(name: String) -> void:
	for k in _pages:
		_pages[k].visible = k == name
	_scroll.scroll_vertical = 0
	# Down from any page button goes to the first row; the engine picks the nearest and skipped one in the game's menu.
	var first := (_pages[name] as Control).find_next_valid_focus()
	if first and _pages[name].is_ancestor_of(first):
		for b: Button in _tab_buttons.values():
			b.focus_neighbor_bottom = b.get_path_to(first)


func _page(parent: Control, rows: Array) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14 if rows.size() < 7 else 4)
	parent.add_child(page)
	for r in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		row.custom_minimum_size.y = 36
		page.add_child(row)
		var l := Label.new()
		l.text = r[2]
		l.custom_minimum_size.x = ROW_LABEL_WIDTH
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
		var key: String = r[1]
		match r[0]:
			"slider":
				_slider_row(row, key, r[3], r[4], r[5], r[6])
			"check":
				var c := CheckBox.new()
				c.button_pressed = GameSettings.get_value(key)
				row.add_child(c)
				var state := Label.new()
				state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				state.add_theme_color_override("font_color", TitleTheme.IVORY_DIM)
				state.text = "On" if c.button_pressed else "Off"
				row.add_child(state)
				c.toggled.connect(func(on: bool) -> void:
					state.text = "On" if on else "Off"
					GameSettings.set_value(key, on))
				_controls[key] = c
			"option":
				var o := OptionButton.new()
				for item in r[3]:
					o.add_item(str(item))
				o.custom_minimum_size.x = 300
				o.selected = _option_index(key)
				o.item_selected.connect(func(i: int) -> void:
					_put(key, GameSettings.FPS_LIMITS[i] if key == "fps_limit" else i))
				row.add_child(o)
				_controls[key] = o
				if r.size() > 6:      # an on and off that belongs to it, in the same row
					o.custom_minimum_size.x = 200
					var also := CheckBox.new()
					also.text = r[6]
					also.button_pressed = GameSettings.get_value(r[5])
					also.toggled.connect(func(on: bool) -> void: GameSettings.set_value(r[5], on))
					row.add_child(also)
					_controls[r[5]] = also
				elif r.size() > 4:      # the key that does the same
					var by_key := Label.new()
					by_key.text = r[4]
					by_key.add_theme_color_override("font_color", TitleTheme.IVORY_DIM)
					row.add_child(by_key)
	return page


## Three moons in the dark, drawn with the curve the picture gets: the setting is
## right where the first can only just be made out. The title has no 3D picture to judge by.
func _night_sample(s: HSlider) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(132, 44)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color.BLACK)
		for i in 3:
			var v := pow([9.0, 24.0, 60.0][i] / 255.0, 1.0 / s.value)
			var at := Vector2(c.size.x * (0.5 + i) / 3.0, c.size.y * 0.5)
			c.draw_circle(at, 16.0, Color(v * 0.85, v * 0.92, v), true, -1.0, true)
			c.draw_circle(at + Vector2(8, -4), 14.0, Color.BLACK, true, -1.0, true))
	s.value_changed.connect(func(_x: float) -> void: c.queue_redraw())
	return c


func _slider_row(row: HBoxContainer, key: String, lo: float, hi: float, step: float, fmt: String) -> void:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size.y = 24
	s.value = _value(key)
	if key == "brightness":
		var under := VBoxContainer.new()
		under.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		under.add_theme_constant_override("separation", -2)
		row.add_child(under)
		under.add_child(s)
		var how := Label.new()
		how.text = "The first moon should barely show"
		how.add_theme_font_size_override("font_size", 14)
		how.add_theme_color_override("font_color", TitleTheme.IVORY_DIM)
		under.add_child(how)
	else:
		row.add_child(s)
	var val := Label.new()
	val.custom_minimum_size.x = 80 if key != "brightness" else 50
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.add_theme_color_override("font_color", TitleTheme.GOLD)
	row.add_child(val)
	var show := func(x: float) -> void:
		match fmt:
			"pct": val.text = "%d%%" % roundi(x * 100.0)
			"deg": val.text = "%d°" % roundi(x)
			"ms": val.text = "%d ms" % roundi(x * 1000.0)
			_: val.text = "%.2f×" % x
	show.call(s.value)
	s.value_changed.connect(func(x: float) -> void:
		show.call(x)
		_put(key, x))
	if key == "brightness":
		row.add_child(_night_sample(s))
	if key == "voice_volume" or HEARD.has(key):
		# Heard once the bar rests, whether moved by mouse, keys or pad.
		var rest := Timer.new()
		rest.one_shot = true
		rest.wait_time = 0.35
		s.add_child(rest)
		rest.timeout.connect(_let_hear.bind(key))
		s.value_changed.connect(func(_x: float) -> void:
			if s.has_focus():      # not for "Restore defaults"
				rest.start())
	_controls[key] = s


## What the bar just set: the world is held still behind this page, so its own sounds can't tell.
func _let_hear(key: String) -> void:
	if key == "voice_volume":
		_voice().speak(SAMPLE[0], SAMPLE[1])
		return
	if _heard == null:
		_heard = AudioStreamPlayer.new()
		add_child(_heard)
	_heard.stream = load(HEARD[key][0])
	_heard.bus = HEARD[key][1] if AudioServer.get_bus_index(HEARD[key][1]) >= 0 else &"Master"
	_heard.play()


func _option_index(key: String) -> int:
	var v: Variant = _value(key)
	if key == "fps_limit":
		return maxi(GameSettings.FPS_LIMITS.find(int(v)), 0)
	return int(v)


func _on_reset() -> void:
	GameSettings.reset_to_defaults()
	if _voice():
		_voice().set_mode(_voice().FIRST_MODE)
		_voice().set_volume(_voice().FIRST_VOLUME)
	for key in _controls:
		var c: Control = _controls[key]
		if c is HSlider:
			c.set_value_no_signal(_value(key))
			c.value_changed.emit(c.value)
		elif c is CheckBox:
			c.button_pressed = GameSettings.get_value(key)
		elif c is OptionButton:
			c.selected = _option_index(key)

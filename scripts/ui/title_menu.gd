extends Node3D
## Title screen: the project's main scene. A living backdrop (TitleBackdrop:
## dusk, the Wall looming, mist and embers) with the menu on the left.
##
##   Continue      -> the character played last (only when a save exists)
##   Load Journey  -> SavesPanel: every character, to play or erase
##   New Journey   -> class select; takes a free save slot, replaces nothing
##   Play Together -> TogetherPanel: open a world to the Wi-Fi or join one, then pick a character
##   Settings      -> SettingsPanel
##   Quit
##
## Keyboard, mouse and gamepad all work: hovering an entry focuses it, so the
## gold marker always shows the current choice.

const SavesPanel := preload("res://scripts/ui/saves_panel.gd")
const TogetherPanel := preload("res://scripts/net/together_panel.gd")
const FOOT := 76.0       # the version and the keys, and air over them
const VERSION_TEXT := "Prototype  ·  December 2026"

var _ui: Control
var _menu: VBoxContainer
var _entries: Array[Button] = []
var _fade: ColorRect
var _overlay: Control
var _busy := false
var _last_focus: Control
@onready var _net: Node = get_node("/root/Together")


func _ready() -> void:
	if TownAhead.is_copy():
		return
	TownAhead.begin(get_tree())
	GameSettings.load_and_apply()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	WorldHold.let_go()
	_net.close()      # back here is out of everybody's world
	var backdrop := TitleBackdrop.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)
	_build_ui()
	_fit.call_deferred()
	get_viewport().size_changed.connect(_fit)
	_intro_animation()


# --- layout -----------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.theme = TitleTheme.get_theme()
	layer.add_child(_ui)

	# Darken the left side and the bottom so the text always reads.
	_ui.add_child(_shade(Vector2(0, 0.5), Vector2(1, 0.5), 0.0, 0.55, 0.6))
	_ui.add_child(_shade(Vector2(0.5, 1), Vector2(0.5, 0), 0.75, 1.0, 0.4))

	var col := VBoxContainer.new()
	col.name = "Column"
	col.anchor_top = 0.0
	col.anchor_bottom = 1.0
	col.offset_left = 110
	col.offset_right = 760
	col.offset_top = 0
	col.offset_bottom = 0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	_ui.add_child(col)

	var kicker := Label.new()
	kicker.text = "BEYOND THE OUTPOST"
	kicker.add_theme_font_override("font", TitleTheme.font("heading"))
	UiTheme.letters(kicker, 17)
	kicker.add_theme_color_override("font_color", TitleTheme.GOLD)
	kicker.add_theme_constant_override("line_spacing", 0)
	col.add_child(kicker)

	var title := Label.new()
	title.name = "Title"
	title.text = "THE WALL"
	title.add_theme_font_override("font", TitleTheme.font("heading_bold"))
	UiTheme.letters(title, 112)
	title.add_theme_color_override("font_color", TitleTheme.IVORY)
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.06, 0.7))
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_y", 6)
	title.add_theme_constant_override("shadow_outline_size", 16)
	col.add_child(title)

	col.add_child(_rule(520))

	var tag := Label.new()
	tag.text = "Cross it. Take what you can. Come back alive."
	tag.add_theme_font_override("font", TitleTheme.font("italic"))
	UiTheme.letters(tag, 26)
	tag.add_theme_color_override("font_color", TitleTheme.IVORY_DIM)
	col.add_child(tag)

	var gap := Control.new()
	gap.custom_minimum_size.y = 64
	col.add_child(gap)

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 6)
	col.add_child(_menu)
	_fill_menu()

	var bottom_gap := Control.new()
	bottom_gap.custom_minimum_size.y = 40
	col.add_child(bottom_gap)

	var version := Label.new()
	version.theme_type_variation = &"HintLabel"
	version.text = VERSION_TEXT
	UiTheme.letters(version, 16)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	version.offset_left = 110
	version.offset_top = -52
	_ui.add_child(version)

	var hint := Label.new()
	hint.theme_type_variation = &"HintLabel"
	Controls.say(hint, "{up_down}  choose      {pick}  select      {close}  back")
	UiTheme.letters(hint, 16)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -520
	hint.offset_right = -48
	hint.offset_top = -52
	_ui.add_child(hint)

	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.015, 0.03, 1.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade)


## The largest interface on a small screen: the page shrinks until every entry is on it, clear of the lines at the foot.
func _fit() -> void:
	UiTheme.fit(_ui, Vector2(760, (_ui.get_node("Column") as Control).get_combined_minimum_size().y + FOOT))


## Builds the entries; again after a character was erased.
func _fill_menu() -> void:
	for c in _menu.get_children():
		_menu.remove_child(c)
		c.queue_free()
	_entries.clear()
	_last_focus = null
	_fit.call_deferred()
	var saves := SaveGame.list()
	var readable := saves.filter(func(s: Dictionary) -> bool: return s.ok)
	if not readable.is_empty():
		_add_entry("Continue", _on_continue, SaveGame.summary(readable[0]))
	if not saves.is_empty():
		_add_entry("Load Journey", _on_load_journey)
	_add_entry("New Journey", _on_new_journey,
			"" if not saves.is_empty() else "Climb to the outpost beneath the Wall.")
	_add_entry("Play Together", _on_together)
	_add_entry("Settings", _on_settings)
	if not OS.has_feature("web"):
		_add_entry("Quit", _on_quit)
	# Wrap focus top <-> bottom.
	if _entries.size() > 1:
		_entries[0].focus_neighbor_top = _entries[0].get_path_to(_entries[-1])
		_entries[-1].focus_neighbor_bottom = _entries[-1].get_path_to(_entries[0])


func _add_entry(text: String, action: Callable, sub: String = "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	_menu.add_child(row)

	var marker := TextureRect.new()
	marker.texture = TitleTheme._diamond(14, true)
	marker.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	marker.custom_minimum_size = Vector2(0, 0)
	marker.modulate.a = 0.0
	marker.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	marker.custom_minimum_size.y = 46
	row.add_child(marker)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", -6)
	row.add_child(stack)
	var b := Button.new()
	b.theme_type_variation = &"MenuEntry"
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.flat = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stack.add_child(b)
	var sub_label: Label = null
	if sub != "":
		sub_label = Label.new()
		sub_label.text = sub
		sub_label.add_theme_font_override("font", TitleTheme.font("italic"))
		UiTheme.letters(sub_label, 19)
		sub_label.add_theme_color_override("font_color", TitleTheme.IVORY_DIM)
		# It lies over the town's lights: a soft dark halo keeps it readable.
		sub_label.add_theme_color_override("font_shadow_color", Color(0.04, 0.02, 0.08, 0.95))
		sub_label.add_theme_constant_override("shadow_offset_x", 0)
		sub_label.add_theme_constant_override("shadow_offset_y", 0)
		sub_label.add_theme_constant_override("shadow_outline_size", 14)
		sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(sub_label)

	b.mouse_entered.connect(func() -> void:
		if not _busy and _overlay == null:
			b.grab_focus())
	b.focus_entered.connect(func() -> void:
		_last_focus = b
		_tween_marker(marker, 30.0, 1.0)
		if sub_label:
			sub_label.add_theme_color_override("font_color", TitleTheme.IVORY))
	b.focus_exited.connect(func() -> void:
		_tween_marker(marker, 0.0, 0.0)
		if sub_label:
			sub_label.add_theme_color_override("font_color", TitleTheme.IVORY_DIM))
	b.pressed.connect(func() -> void:
		if not _busy and _overlay == null:
			action.call())
	_entries.append(b)


func _tween_marker(marker: TextureRect, width: float, alpha: float) -> void:
	var tw := marker.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(marker, "custom_minimum_size:x", width, 0.22)
	tw.tween_property(marker, "modulate:a", alpha, 0.22)


func _shade(from: Vector2, to: Vector2, start: float, end: float, strength: float) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.02, 0.05, strength))
	g.set_color(1, Color(0.03, 0.02, 0.05, 0.0))
	g.set_offset(0, start)
	g.set_offset(1, end)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = from
	tex.fill_to = to
	tex.width = 256
	tex.height = 256
	var r := TextureRect.new()
	r.texture = tex
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Thin gold rule with a diamond in the middle, like a book's chapter mark.
func _rule(width: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, 34)
	c.draw.connect(func() -> void:
		var y := c.size.y * 0.5
		var mid := 26.0
		var gold := Color(TitleTheme.GOLD, 0.85)
		c.draw_line(Vector2(0, y), Vector2(mid - 12, y), gold, 1.5, true)
		c.draw_line(Vector2(mid + 12, y), Vector2(width, y), Color(gold, 0.0) if false else gold, 1.0, true)
		var d := PackedVector2Array([Vector2(mid, y - 7), Vector2(mid + 7, y), Vector2(mid, y + 7), Vector2(mid - 7, y)])
		c.draw_colored_polygon(d, TitleTheme.GOLD_BRIGHT)
		c.draw_circle(Vector2(width, y), 2.0, gold))
	return c


func _intro_animation() -> void:
	var col: Control = _ui.get_node("Column")
	col.modulate.a = 0.0
	var tw := create_tween()
	_intro_tween = tw
	tw.tween_property(_fade, "color:a", 0.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(col, "modulate:a", 1.0, 1.4).set_delay(0.7)
	tw.tween_callback(func() -> void:
		if _entries.size() > 0 and _overlay == null:
			_entries[0].grab_focus())


# --- actions ----------------------------------------------------------------

func _on_continue() -> void:
	if _game_scripts_ok():
		_play(SaveGame.latest_slot())


func _play(slot: int) -> void:
	_leave(func() -> void:
		if not GameFlow.continue_game(get_tree(), slot):
			get_tree().change_scene_to_file(GameFlow.CHARACTER_SELECT))


func _on_new_journey() -> void:
	if not _game_scripts_ok():
		return
	if SaveGame.first_free_slot() < 0:
		_open_saves("Every place is taken. Erase a traveller to make room for a new one.")
	else:
		_leave(func() -> void: get_tree().change_scene_to_file(GameFlow.CHARACTER_SELECT))


## Every class_name on disk must be in Godot's script list. When files change
## on disk (a git pull) while Godot hasn't rescanned, that list is stale, the
## outpost script fails to compile, no ground gets built and the player falls
## forever. Stop here instead and say how to fix it. Only checked when run from
## the project folder (exports bake the list in).
func _stale_classes() -> PackedStringArray:
	var missing := PackedStringArray()
	if not OS.has_feature("editor"):
		return missing
	var known := {}
	for c: Dictionary in ProjectSettings.get_global_class_list():
		known[String(c["class"])] = true
	var dirs := ["res://scripts"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(d):
			dirs.append(d.path_join(sub))
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".gd"):
				continue
			var fa := FileAccess.open(d.path_join(f), FileAccess.READ)
			if fa == null:
				continue
			for i in 6:
				var line := fa.get_line()
				if line.begins_with("class_name "):
					var cname := line.trim_prefix("class_name ").get_slice(" ", 0).strip_edges()
					if not known.has(cname):
						missing.append(cname)
					break
	return missing


func _game_scripts_ok() -> bool:
	var missing := _stale_classes()
	if not missing.is_empty():
		push_error("Title: Godot's script list is stale (missing %s); not starting the game." % ", ".join(missing))
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(680, 0)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 16)
		panel.add_child(v)
		var h := Label.new()
		h.theme_type_variation = &"HeadingLabel"
		h.text = "The game files changed"
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(h)
		var body := Label.new()
		body.text = "Godot hasn't picked up the latest files yet, so the world can't be built.\nOpen the project in the Godot editor and let it finish importing\n(or use Project > Reload Current Project), then play again."
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_theme_color_override("font_color", TitleTheme.IVORY_DIM)
		v.add_child(body)
		var ok := Button.new()
		ok.text = "Back"
		ok.custom_minimum_size = Vector2(230, 48)
		ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ok.pressed.connect(_close_overlay)
		v.add_child(ok)
		_open_overlay(panel)
		ok.grab_focus.call_deferred()
		return false
	return true


## Two people in one world, over the same Wi-Fi (scripts/net/together.gd).
func _on_together() -> void:
	if not _game_scripts_ok():
		return
	var p := TogetherPanel.new()
	_open_overlay(p)
	p.closed.connect(func() -> void:
		_net.close()
		_close_overlay())
	p.open_mine.connect(func() -> void:
		var why: String = _net.open_world()
		if why != "":
			p._word.text = why
		else:
			_pick_for("Whose world will you open?"))
	p.arrived.connect(func() -> void: _pick_for("Who goes to %s's world? Everything they find and carry stays theirs." % _net.host_name))


## Continue asks nothing, so this list comes even with one character; without any, straight to a new one.
func _pick_for(note: String) -> void:
	if SaveGame.list().is_empty():
		_close_overlay()
		_on_new_journey()
	else:
		_open_saves(note)


func _on_settings() -> void:
	var p := SettingsPanel.new()
	p.apply_own_theme = false
	_open_overlay(p)
	p.closed.connect(_close_overlay)


func _on_quit() -> void:
	_busy = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.6)
	tw.tween_callback(LoadingScreen.quit_safely.bind(get_tree()))


## Every character on disk: play one, erase one, or start another.
func _on_load_journey() -> void:
	_open_saves("")


func _open_saves(note: String) -> void:
	var p := SavesPanel.new()
	p.note = note
	_open_overlay(p)
	p.closed.connect(func() -> void:
		_net.close()
		_close_overlay())
	p.changed.connect(_fill_menu)
	p.picked.connect(func(slot: int) -> void:
		if not _game_scripts_ok():   # replaces this panel with what to do about it
			return
		_close_overlay()
		_play(slot))
	p.new_journey.connect(func() -> void:
		_close_overlay()
		_on_new_journey())


func _open_overlay(content: Control) -> void:
	_close_overlay()
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.04, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	center.add_child(content)
	_ui.add_child(_overlay)
	_ui.move_child(_overlay, _fade.get_index())
	_overlay.modulate.a = 0.0
	content.pivot_offset = content.get_combined_minimum_size() * 0.5
	content.scale = Vector2(0.97, 0.97)
	var tw := _overlay.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_overlay, "modulate:a", 1.0, 0.2)
	tw.tween_property(content, "scale", Vector2.ONE, 0.25)


func _close_overlay() -> void:
	if _overlay == null:
		return
	var o := _overlay
	_overlay = null
	var tw := o.create_tween()
	tw.tween_property(o, "modulate:a", 0.0, 0.15)
	tw.tween_callback(o.queue_free)
	if _last_focus and is_instance_valid(_last_focus):
		_last_focus.grab_focus()
	elif not _entries.is_empty():
		_entries[0].grab_focus()


## Fade to black, then run the scene change.
func _leave(then: Callable) -> void:
	_busy = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(then)


var _intro_tween: Tween


func _unhandled_input(event: InputEvent) -> void:
	# A key or click during the opening fade jumps straight to the menu.
	if _intro_tween and _intro_tween.is_running() and event.is_pressed() and not event.is_echo() \
			and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		_intro_tween.custom_step(10.0)
		_intro_tween = null
		get_viewport().set_input_as_handled()
		return
	if _overlay and event.is_action_pressed("ui_cancel"):
		# The settings panel handles its own Esc (to save); dialogs close here.
		if not (_overlay.find_children("*", "SettingsPanel", true, false).size() > 0):
			get_viewport().set_input_as_handled()
			_net.close()      # as the buttons of these dialogs do
			_close_overlay()
	elif _overlay == null and not _busy and event is InputEventKey and event.pressed:
		# Any key before focus lands (during the fade-in) picks the first entry.
		if get_viewport().gui_get_focus_owner() == null and not _entries.is_empty():
			_entries[0].grab_focus()

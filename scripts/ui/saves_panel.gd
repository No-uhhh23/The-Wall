extends PanelContainer
## The list of characters on the title screen: one row per save, newest first,
## with an Erase button that asks before it forgets anyone. Only looks at the
## files (SaveGame.list()); the title screen does the loading.
##
## No class_name on purpose: preload it, so a Godot editor that hasn't
## rescanned after a pull can still open the title screen.

signal picked(slot: int)
signal new_journey
signal changed       # a save was erased
signal closed

## A line under the heading, e.g. why the list was opened.
var note := ""

var _asking := false


func _ready() -> void:
	custom_minimum_size = Vector2(860, 0)
	_show_list()


func _show_list() -> void:
	_asking = false
	var saves := SaveGame.list()
	var v := _page()
	v.add_child(_heading("Your Journeys"))
	var sub := _text(note if note != "" else "%d of %d places taken" % [saves.size(), SaveGame.MAX_SLOTS])
	v.add_child(sub)
	v.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	# As tall as the rows, but the heading and buttons always stay on screen.
	var wanted := saves.size() * 122.0 - 10.0
	var room := get_viewport_rect().size.y / get_global_transform_with_canvas().get_scale().y - 370.0      # the page may be shrunk (UiTheme.fit)
	scroll.custom_minimum_size.y = minf(wanted, room)
	v.add_child(scroll)
	var beside := MarginContainer.new()   # keeps the rows clear of the scroll bar
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beside.add_theme_constant_override("margin_right", 18 if wanted > room else 0)
	scroll.add_child(beside)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 10)
	beside.add_child(rows)
	var first: Button = null
	for s in saves:
		var b := _row(rows, s)
		if first == null and s.ok:
			first = b

	v.add_child(HSeparator.new())
	var foot := _button_row(v)
	var back := _button(foot, "Back", func() -> void: closed.emit())
	if SaveGame.first_free_slot() >= 0:
		_button(foot, "New Journey", func() -> void: new_journey.emit())
	(first if first else back).grab_focus.call_deferred()


func _row(parent: Control, s: Dictionary) -> Button:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	parent.add_child(line)

	var play := Button.new()
	play.name = "Play%d" % s.slot
	play.custom_minimum_size.y = 112
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.disabled = not s.ok
	play.pressed.connect(func() -> void: picked.emit(s.slot))
	line.add_child(play)

	var accent := ColorRect.new()
	accent.color = ClassCatalog.get_info(s.class_id).get("accent", TitleTheme.GOLD) if s.ok else TitleTheme.MUTED
	accent.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	accent.offset_right = 5
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play.add_child(accent)

	var words := VBoxContainer.new()
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.offset_left = 26
	words.offset_right = -20
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play.add_child(words)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(top)
	var who := Label.new()
	who.text = SaveGame.title(s) if s.ok else "Unreadable save"
	who.add_theme_font_override("font", TitleTheme.font("heading"))
	who.add_theme_font_size_override("font_size", 26)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(who)
	if s.ok:
		var level := Label.new()
		level.text = "Level %d" % int((s.extra.get("player_data", {}) as Dictionary).get("level", 1))
		level.add_theme_color_override("font_color", TitleTheme.GOLD_BRIGHT)
		top.add_child(level)
	words.add_child(_line(_chapter(s) if s.ok else "The file save_%d.cfg is damaged." % s.slot, TitleTheme.IVORY_DIM))
	if s.ok:
		words.add_child(_line(SaveGame.details(s), TitleTheme.MUTED))

	var erase := Button.new()
	erase.name = "Erase%d" % s.slot
	erase.text = "Erase"
	erase.theme_type_variation = &"DangerButton"
	erase.custom_minimum_size.x = 110
	erase.pressed.connect(_ask_erase.bind(s))
	line.add_child(erase)
	return play


## Where the character stands in the story.
func _chapter(s: Dictionary) -> String:
	if not s.intro_done:
		match SaveGame.intro_stage(s.extra):
			"greet":
				return "At the top of the cliff"
			"tour":
				return "Being shown around the outpost"
			"inn", "bed":
				return "On the way to a bed at the inn"
		return "On the climb to the outpost"
	var journey: Dictionary = s.extra.get("journey", {})
	var quests: Dictionary = journey.get("quests", {})
	for id: String in quests:
		var def := MainQuest.def(StringName(id))
		if not def.is_empty() and quests[id].get("state", "") != "done":
			return "%s: %s" % [def.chapter, quests[id].get("title", def.title)]
	if (journey.get("flags", {}) as Dictionary).get("act3_done", false):
		return "The story is told"
	return "At the outpost"


func _ask_erase(s: Dictionary) -> void:
	_asking = true
	var v := _page()
	v.add_child(_heading("Erase this traveller?"))
	v.add_child(_text("%s\nThis can't be undone." % (SaveGame.summary(s) if s.ok else "Unreadable save")))
	v.add_child(HSeparator.new())
	var foot := _button_row(v)
	var keep := _button(foot, "Keep", _show_list)
	var gone := _button(foot, "Erase", func() -> void:
		SaveGame.erase(s.slot)
		note = ""
		changed.emit()
		if SaveGame.list().is_empty():
			closed.emit()
		else:
			_show_list())
	gone.theme_type_variation = &"DangerButton"
	keep.grab_focus.call_deferred()


# --- pieces -----------------------------------------------------------------

## Clears the panel for its next page.
func _page() -> VBoxContainer:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	reset_size.call_deferred()
	return v


func _heading(text: String) -> Label:
	var h := Label.new()
	h.theme_type_variation = &"HeadingLabel"
	h.text = text
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return h


func _text(text: String) -> Label:
	var l := _line(text, TitleTheme.IVORY_DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	return l


func _line(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 19)
	l.add_theme_color_override("font_color", color)
	return l


func _button_row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	return row


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(230, 48)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _unhandled_input(event: InputEvent) -> void:
	# Esc on the question goes back to the list; on the list the title closes it.
	if _asking and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_show_list()

extends MenuTab
## Quests: a list on the left grouped by kind (the main story, Outpost
## errands, bounties from the Warden's Gate, finished ones), the chosen quest
## told in full on the right with objectives and rewards. With a larger
## interface than the menu has room for, the menu shrinks; this page grows by
## as much again and shows the list and the chosen quest one at a time.

const GROUPS := [["main", "The Crossing"], ["outpost", "Outpost Errands"], ["side", "Favours and Errands"], ["bounty", "Bounties"], ["contract", "Notice Board"]]

var _selected: StringName = &""
var _list: VBoxContainer
var _detail: VBoxContainer
var _show_done := false
const ROOM_FOR_TWO := 900.0
var _row: HBoxContainer
var _left: Control
var _card: Control
var _back: Button
var _list_scroll: ScrollContainer
var _scroll: ScrollContainer      # the chosen quest's
var _narrow := false              # one at a time
var _reading := false             # and this one is the quest
var _away: Button        # quests off the screen while you explore


func _ready() -> void:
	var row := UiTheme.hbox(26)
	add_child(row)
	_row = row
	resized.connect(_fit)
	get_viewport().size_changed.connect(_fit, CONNECT_DEFERRED)      # after the menu itself

	var left := UiTheme.vbox(10)
	left.custom_minimum_size.x = 340
	row.add_child(left)
	_left = left
	var head := UiTheme.hbox(8)
	var s := section("Journal")
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(s)
	_away = UiTheme.button("", "ChipButton")
	_away.focus_mode = Control.FOCUS_NONE
	_away.pressed.connect(func(): QuestCorner.put_away(not QuestCorner.hidden()))
	head.add_child(_away)
	EssentialsSettings.changed().connect(func(k: String, _v: Variant):
		if k == "quests_hidden":
			refresh())
	var done := UiTheme.button("COMPLETED", "ChipButton")
	done.toggle_mode = true
	done.focus_mode = Control.FOCUS_NONE
	done.toggled.connect(func(on): _show_done = on; refresh())
	head.add_child(done)
	left.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	left.add_child(scroll)
	_list_scroll = scroll
	_list = UiTheme.vbox(2)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var card := UiTheme.panel("Card")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(card)
	_card = card
	var m := MarginContainer.new()
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 26)
	m.add_theme_constant_override("margin_top", 14)
	card.add_child(m)
	var dscroll := ScrollContainer.new()
	dscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dscroll.follow_focus = true
	_scroll = dscroll
	var told := UiTheme.vbox(14)
	m.add_child(told)
	_back = UiTheme.button("ALL QUESTS", "ChipButton")
	Controls.say_on(_back, "{close}   ALL QUESTS")
	_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_back.pressed.connect(_read.bind(false))
	_back.gui_input.connect(_read_on)
	told.add_child(_back)
	told.add_child(dscroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 18)
	pad.add_theme_constant_override("margin_bottom", 12)
	dscroll.add_child(pad)
	_detail = UiTheme.vbox(10)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(_detail)
	# It grows as a whole (`_fit`), so its small letters need no floor of their own.
	_row.set_meta(&"least", roundi(UiTheme.LEAST))
	UiTheme.wear(_row)
	_row.minimum_size_changed.connect(_fit)      # what was too wide for a moment comes back in
	_fit()


## As large as the interface setting says, whatever the menu around it has had to shrink to.
func _fit() -> void:
	var k := clampf(menu._root.scale.x, 0.3, 1.0) if menu and menu._root else 1.0
	_row.scale = Vector2.ONE / k
	_row.size = size * k
	_narrow = size.x * k < ROOM_FOR_TWO
	_arrange()


func _arrange() -> void:
	_left.visible = not (_narrow and _reading)
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _narrow else Control.SIZE_FILL
	_card.visible = not _narrow or _reading
	_back.visible = _narrow


## One at a time: the chosen quest, or the list again.
func _read(on: bool) -> void:
	_reading = on
	_arrange()
	if not _narrow:
		return
	_scroll.scroll_vertical = 0
	if on:
		_back.grab_focus()
	else:
		_to_row()
	if is_visible_in_tree():
		menu._refresh_hints()


func _to_row() -> void:
	if _chosen_row():
		_chosen_row().grab_focus()


func _chosen_row() -> Control:
	for b: Control in _list.get_children():
		if b is Button and not b.is_queued_for_deletion() and b.button_pressed:
			return b
	return null


func first_focus() -> Control:
	return _back if _narrow and _reading else _chosen_row()


func step_back() -> bool:
	if back_word() == "Close":
		return false
	_read(false)
	return true


func back_word() -> String:
	return "All quests" if _narrow and _reading and _several() else "Close"


func _several() -> bool:
	return PlayerData.quests.filter(func(q: Dictionary) -> bool: return (q.state == "done") == _show_done).size() > 1


## Down turns the text before it goes on to the buttons under it.
func _read_on(event: InputEvent) -> void:
	var bar := _scroll.get_v_scroll_bar()
	var by := 70 if event.is_action_pressed("ui_down", true) else (-70 if event.is_action_pressed("ui_up", true) else 0)
	if by > 0 and _scroll.scroll_vertical < bar.max_value - bar.page - 1.0 or by < 0 and _scroll.scroll_vertical > 0:
		_scroll.scroll_vertical += by
		_back.accept_event()


## With one quest there is nothing to choose from: straight to what it says.
func on_shown() -> void:
	_reading = PlayerData.quests.size() == 1 and not _show_done
	_fit()
	refresh()
	_list_scroll.scroll_vertical = 0
	await get_tree().process_frame      # once everything has its place
	await get_tree().process_frame
	if _chosen_row() and is_visible_in_tree():
		_list_scroll.ensure_control_visible(_chosen_row())


func hints() -> Array:
	var read: Array = [["A" if Controls.on_pad else "Click", "Read"]] if not (_narrow and _reading) else []
	return read + ([] if Controls.on_pad else [["T", "Track"]]) + [["{%s}" % QuestCorner.ACTION, "Hide / show on screen"]]


func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(QuestCorner.ACTION) and not event.is_echo():
		QuestCorner.put_away(not QuestCorner.hidden())
		get_viewport().set_input_as_handled()
		return
	if is_visible_in_tree() and event.pressed and not event.echo and event.physical_keycode == KEY_T and _selected != &"":
		_track(_selected)
		get_viewport().set_input_as_handled()


## Tracking one means you want to see it again, so quests come back on screen.
func _track(id: StringName) -> void:
	PlayerData.tracked_quest = &"" if PlayerData.tracked_quest == id else id
	if PlayerData.tracked_quest != &"":
		QuestCorner.put_away(false)
	PlayerData.notifier.changed.emit("quests")


func refresh() -> void:
	if _list == null:
		return
	_away.text = "SHOW ON SCREEN" if QuestCorner.hidden() else "HIDE FROM SCREEN"
	var on := get_viewport().gui_get_focus_owner()
	var was_row := on != null and _list.is_ancestor_of(on)
	var was_track := on != null and on.name.begins_with("Track") and _detail.is_ancestor_of(on)
	for c in _list.get_children():
		c.queue_free()
	var visible_quests: Array = PlayerData.quests.filter(func(q): return (q.state == "done") == _show_done)
	if _selected == &"" or not visible_quests.any(func(q): return q.id == _selected):
		_selected = PlayerData.tracked_quest if visible_quests.any(func(q): return q.id == PlayerData.tracked_quest) else \
				(visible_quests[0].id if not visible_quests.is_empty() else &"")
	var group := ButtonGroup.new()
	for g in GROUPS:
		var qs: Array = visible_quests.filter(func(q): return q.category == g[0])
		if qs.is_empty():
			continue
		var gl := UiTheme.label(g[1].to_upper(), "Subheading")
		gl.add_theme_color_override("font_color", UiTheme.C.dim)
		_list.add_child(UiTheme.spacer(6))
		_list.add_child(gl)
		for q in qs:
			_list.add_child(_quest_row(q, group))
	if visible_quests.is_empty():
		_list.add_child(UiTheme.spacer(20))
		_list.add_child(UiTheme.label("Nothing here yet." if _show_done else "No quests. Ask around the Outpost.", "Italic"))
	_show_detail(PlayerData.get_quest(_selected))
	if was_row:      # what was in your hand is there again
		_to_row()
	elif was_track:
		for b: Control in _detail.find_children("Track*", "Button", true, false):
			if not b.is_queued_for_deletion():
				b.grab_focus()


func _quest_row(q: Dictionary, group: ButtonGroup) -> Control:
	var b := Button.new()
	b.theme_type_variation = "ListButton"
	b.toggle_mode = true
	b.button_group = group
	b.button_pressed = q.id == _selected
	b.custom_minimum_size.y = 54
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): _selected = q.id; _show_detail(q); _read(true))
	var inner := UiTheme.hbox(12)
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 12
	inner.offset_right = -10
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mark := Marker.new()
	mark.tracked = q.id == PlayerData.tracked_quest
	mark.main = q.category == "main"
	mark.custom_minimum_size = Vector2(14, 14)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(mark)
	var text := UiTheme.vbox(0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := UiTheme.label(q.title, "")
	UiTheme.letters(t, 17)
	t.add_theme_color_override("font_color", UiTheme.C.ivory if q.state != "done" else UiTheme.C.faint)
	text.add_child(t)
	var sub := UiTheme.label(q.location, "Muted")
	UiTheme.letters(sub, 13)
	text.add_child(sub)
	inner.add_child(text)
	var prog := UiTheme.label(_progress_text(q), "Caption")
	prog.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(prog)
	for c in inner.find_children("*", "Control", true, false):
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(inner)
	return b


static func _progress_text(q: Dictionary) -> String:
	var done := 0
	for o in q.objectives:
		if o.progress >= o.get("goal", 1):
			done += 1
	return "%d/%d" % [done, q.objectives.size()]


func _show_detail(q: Dictionary) -> void:
	for c in _detail.get_children():
		c.queue_free()
	if q.is_empty():
		return
	var cat: String = {"main": "THE CROSSING", "outpost": "OUTPOST ERRAND", "bounty": "BOUNTY", "side": "SIDE QUEST", "contract": "CONTRACT"}.get(q.category, "")
	var kicker := UiTheme.label(cat, "Subheading")
	kicker.add_theme_color_override("font_color", UiTheme.C.crimson_bright if q.category == "main" else UiTheme.C.gold)
	_detail.add_child(kicker)
	_detail.add_child(UiTheme.label(q.title, "HeadingLarge", true))
	var who := UiTheme.label("%s   ·   %s" % [q.giver, q.location], "Caption")
	_detail.add_child(who)
	var danger: Dictionary = {} if q.state != "active" else SideQuests.danger(q.id) if SideQuests.is_side(q.id) else MainQuest.danger(q.id)
	if not danger.is_empty():
		var told := "%s.  %s." % [QuestDanger.words(danger), QuestDanger.road(danger)]
		if danger.get("own", false):      # MainQuest.danger: your crown's castle
			told = "The way there: %s" % told
		var how := UiTheme.label(told, "", true)
		how.add_theme_color_override("font_color", UiTheme.C.bad if danger.level > PlayerData.level + QuestDanger.HARD else UiTheme.C.gold)
		_detail.add_child(how)
		if danger.get("own", false):
			var guards := UiTheme.label("The castle's guards: no stronger than you, until you have the Sigil.", "", true)
			guards.add_theme_color_override("font_color", UiTheme.C.gold)
			_detail.add_child(guards)
	_detail.add_child(UiTheme.divider(false))

	var desc := UiTheme.label(q.description, "Italic", true)
	UiTheme.letters(desc, 17)
	desc.add_theme_color_override("font_color", UiTheme.C.text)
	_detail.add_child(desc)

	_detail.add_child(UiTheme.spacer(4))
	_detail.add_child(UiTheme.label("OBJECTIVES", "Subheading"))
	var first_open := true
	for o in q.objectives:
		var goal: int = o.get("goal", 1)
		var done: bool = o.progress >= goal
		var line := UiTheme.hbox(12)
		var box := Check.new()
		box.done = done
		box.current = not done and first_open
		box.custom_minimum_size = Vector2(16, 22)
		line.add_child(box)
		var t := UiTheme.label(o.text, "", true)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_color_override("font_color", UiTheme.C.faint if done else (UiTheme.C.ivory if box.current else UiTheme.C.text))
		line.add_child(t)
		if goal > 1:
			var p := UiTheme.label("%d / %d" % [o.progress, goal], "Caption")
			line.add_child(p)
		_detail.add_child(line)
		if not done:
			first_open = false

	var r: Dictionary = q.rewards
	if not r.is_empty():
		_detail.add_child(UiTheme.spacer(6))
		_detail.add_child(UiTheme.label("REWARDS", "Subheading"))
		var rr := UiTheme.hbox(18)
		if int(r.get("gold", 0)) > 0:
			rr.add_child(UiTheme.gold_amount(int(r.gold), 17))
		if int(r.get("xp", 0)) > 0:
			var xp := UiTheme.label("%d experience" % int(r.xp), "StatValue")
			rr.add_child(xp)
		for id in r.get("items", []):
			var it := PlayerData.item(id)
			var ih := UiTheme.hbox(6)
			var g := ItemGlyph.new()
			g.item = it
			g.custom_minimum_size = Vector2(22, 22)
			ih.add_child(g)
			var l := UiTheme.label(it.name, "StatValue")
			l.add_theme_color_override("font_color", UiTheme.rarity_color(it.rarity))
			ih.add_child(l)
			rr.add_child(ih)
		_detail.add_child(rr)

	if q.state != "done":
		_detail.add_child(UiTheme.spacer(10))
		var actions := UiTheme.hbox(10)
		var tracked: bool = PlayerData.tracked_quest == q.id
		var track := UiTheme.button("TRACKED" if tracked else "TRACK", "PrimaryButton" if not tracked else "GhostButton")
		track.name = "Track"
		track.pressed.connect(_track.bind(q.id))
		actions.add_child(track)
		if SideQuests.is_side(q.id):
			var tip := UiTheme.button("HINT", "GhostButton")
			tip.pressed.connect(func():
				SideQuests.ask_hint(q.id)
				tip.text = SideQuests.hint(q.id)
				tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL)
			actions.add_child(tip)
			var drop := UiTheme.button("ABANDON", "GhostButton")
			drop.pressed.connect(func(): SideQuests.abandon(q.id))
			actions.add_child(drop)
		_detail.add_child(actions)


## Diamond beside a quest: filled crimson for the main story, gold ring when
## tracked.
class Marker extends Control:
	var tracked := false
	var main := false

	func _draw() -> void:
		var c := size * 0.5
		var col: Color = UiTheme.C.crimson_bright if main else UiTheme.C.gold
		if tracked:
			UiTheme.draw_diamond(self, c, 6.5, UiTheme.C.gold_bright, false, 1.2)
		UiTheme.draw_diamond(self, c, 3.5, col if tracked or main else Color(col, 0.45))


class Check extends Control:
	var done := false
	var current := false

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 12)
		if done:
			UiTheme.draw_diamond(self, c, 6.0, UiTheme.C.gold)
			draw_polyline(PackedVector2Array([c + Vector2(-3, 0), c + Vector2(-0.8, 2.4), c + Vector2(3.2, -2.6)]),
					UiTheme.C.ink, 1.6, true)
		else:
			UiTheme.draw_diamond(self, c, 6.0, UiTheme.C.gold_bright if current else Color(UiTheme.C.gold, 0.5), false, 1.2)
			if current:
				UiTheme.draw_diamond(self, c, 2.0, UiTheme.C.gold_bright)

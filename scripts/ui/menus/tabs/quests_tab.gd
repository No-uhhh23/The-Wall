extends MenuTab
## Quests: a list on the left grouped by kind (the main story, Outpost
## errands, bounties from the Warden's Gate, finished ones), the chosen quest
## told in full on the right with objectives and rewards.

const GROUPS := [["main", "The Crossing"], ["outpost", "Outpost Errands"], ["side", "Favours and Errands"], ["bounty", "Bounties"], ["contract", "Notice Board"]]

var _selected: StringName = &""
var _list: VBoxContainer
var _detail: VBoxContainer
var _show_done := false
var _away: Button        # quests off the screen while you explore


func _ready() -> void:
	var row := UiTheme.hbox(26)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(row)

	var left := UiTheme.vbox(10)
	left.custom_minimum_size.x = 340
	row.add_child(left)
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
	left.add_child(scroll)
	_list = UiTheme.vbox(2)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var card := UiTheme.panel("Card")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(card)
	var m := MarginContainer.new()
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 26)
	m.add_theme_constant_override("margin_top", 14)
	card.add_child(m)
	var dscroll := ScrollContainer.new()
	dscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	m.add_child(dscroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 18)
	pad.add_theme_constant_override("margin_bottom", 12)
	dscroll.add_child(pad)
	_detail = UiTheme.vbox(10)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(_detail)


func hints() -> Array:
	return [["Click", "Read"], ["T", "Track"], [Controls.binding_text(QuestCorner.ACTION).split(" / ")[0], "Hide / show on screen"]]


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


func _quest_row(q: Dictionary, group: ButtonGroup) -> Control:
	var b := Button.new()
	b.theme_type_variation = "ListButton"
	b.toggle_mode = true
	b.button_group = group
	b.button_pressed = q.id == _selected
	b.custom_minimum_size.y = 54
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): _selected = q.id; _show_detail(q))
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
	t.add_theme_font_size_override("font_size", 17)
	t.add_theme_color_override("font_color", UiTheme.C.ivory if q.state != "done" else UiTheme.C.faint)
	text.add_child(t)
	var sub := UiTheme.label(q.location, "Muted")
	sub.add_theme_font_size_override("font_size", 13)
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
	_detail.add_child(UiTheme.divider(false))

	var desc := UiTheme.label(q.description, "Italic", true)
	desc.add_theme_font_size_override("font_size", 17)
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

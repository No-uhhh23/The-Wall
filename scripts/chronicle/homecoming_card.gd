extends CanvasLayer
## The homecoming tally: shown once the outpost has loaded after a trip you
## survived. What you brought home, what it is worth, records and streaks.
## Sits on the right, takes no input and fades by itself (Enter fades it now).

const STAY := 16.0
const MAX_LINES := 5
const BODY := 15

var trip: Dictionary = {}
var _panel: PanelContainer
var _closing := false


func _ready() -> void:
	layer = 44
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	_panel = UiTheme.panel("Card")
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -330
	_panel.offset_right = -24
	_panel.modulate.a = 0.0
	root.add_child(_panel)
	_panel.add_child(_build())
	_show.call_deferred()


func _build() -> VBoxContainer:
	var v := UiTheme.vbox(3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := UiTheme.label("HOME ALIVE", "Heading")
	head.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	v.add_child(head)
	var mins := int(float(trip.get("secs", 0)) / 60.0)
	v.add_child(UiTheme.label("Back through %s after %s." % [Chronicle.gate_title(String(trip.get("gate", ""))),
			"%d minute%s" % [mins, "" if mins == 1 else "s"] if mins > 0 else "less than a minute"], "Italic", true))
	v.add_child(UiTheme.divider(false))
	var bits: Array = []
	if int(trip.get("kills", 0)) > 0:
		bits.append("%d felled" % int(trip.kills))
	if float(trip.get("walked", 0)) >= 50.0:
		bits.append("%.1f km walked" % (float(trip.walked) / 1000.0))
	if not bits.is_empty():
		v.add_child(UiTheme.label(" · ".join(bits), "Muted"))
	for b in trip.get("bosses", []):
		var l := UiTheme.label("Boss felled: %s" % b, "")
		l.add_theme_color_override("font_color", UiTheme.C.crimson_bright)
		v.add_child(l)
	var found: Array = trip.get("found", [])
	v.add_child(UiTheme.label("BROUGHT HOME", "Subheading"))
	if found.is_empty() and int(trip.get("gold", 0)) <= 0:
		v.add_child(UiTheme.label("Nothing but stories. Sometimes that is enough.", "Muted", true))
	for i in mini(found.size(), MAX_LINES):
		var f: Dictionary = found[i]
		var row := UiTheme.hbox(8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var name := UiTheme.label("%s%s" % [f.name, "  ×%d" % f.count if int(f.count) > 1 else ""])
		name.add_theme_color_override("font_color", UiTheme.rarity_color(String(f.rarity)))
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.clip_text = true
		row.add_child(name)
		row.add_child(UiTheme.pips(String(f.rarity)))
		row.add_child(UiTheme.label("%s g" % Chronicle.format_stat(f.value, "n"), "Muted"))
		v.add_child(row)
	if found.size() > MAX_LINES:
		var rest := 0
		for i in range(MAX_LINES, found.size()):
			rest += int(found[i].count)
		v.add_child(UiTheme.label("… and %d more" % rest, "Muted"))
	if int(trip.get("gold", 0)) > 0:
		var g := UiTheme.label("+%s gold in your purse" % Chronicle.format_stat(trip.gold, "n"))
		g.add_theme_color_override("font_color", UiTheme.C.gold)
		v.add_child(g)
	v.add_child(UiTheme.divider(false))
	var total := UiTheme.label("Haul worth %s" % Chronicle.format_stat(float(trip.get("value", 0)), "gold"), "Heading")
	total.add_theme_color_override("font_color", UiTheme.C.ivory)
	v.add_child(total)
	if trip.get("record", false):
		var rec := UiTheme.label("Your best haul yet!", "Subheading")
		rec.add_theme_color_override("font_color", UiTheme.C.crimson_bright)
		v.add_child(rec)
	var streak := int(trip.get("streak", 0))
	if streak >= 2:
		v.add_child(UiTheme.label("Homecoming streak: %d in a row" % streak, "Italic"))
	var deeds: Array = trip.get("deeds", [])
	if not deeds.is_empty():
		var names: Array = []
		for id in deeds:
			if Chronicle.DEEDS.has(id):
				names.append(Chronicle.DEEDS[id][0])
		var d := UiTheme.label("Deeds: " + ", ".join(names), "", true)
		d.add_theme_color_override("font_color", UiTheme.C.gold)
		v.add_child(d)
	var hint := UiTheme.label("Your whole story is in the Chronicle (%s)." % Controls.key("menu_chronicle"), "Muted")
	v.add_child(hint)
	for l in v.find_children("*", "Label", true, false):
		var lab := l as Label
		if lab != head and lab.theme_type_variation in ["", "Italic", "Muted"]:
			lab.add_theme_font_size_override("font_size", BODY if lab != hint else 12)
	total.add_theme_font_size_override("font_size", 19)
	return v


func _show() -> void:
	await get_tree().create_timer(1.8, false).timeout   # let the loading curtain lift
	if not is_inside_tree():
		return
	UiSfx.play("open", 0.9)
	Minimap.veil(get_tree(), true)   # the quest trackers sit where this card opens
	# Under the minimap, unless a long tally needs the room.
	var room := _panel.get_viewport_rect().size
	_panel.position.y = maxf(minf(Minimap.bottom(room.x), room.y - _panel.size.y - 24.0), 20.0)
	var tw := create_tween()
	_panel.position.x += 40.0
	tw.set_parallel(true)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.5)
	tw.tween_property(_panel, "position:x", _panel.position.x - 40.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(STAY, false).timeout
	close()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and _panel.modulate.a > 0.5:
		Controls.spend()
		close()


func close() -> void:
	if _closing or not is_inside_tree():
		return
	_closing = true
	Minimap.veil(get_tree(), false)
	var tw := create_tween()
	tw.tween_property(_panel, "modulate:a", 0.0, 0.7)
	tw.tween_callback(queue_free)

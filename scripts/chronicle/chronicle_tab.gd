extends MenuTab
## The Chronicle page (U): the title you wear, the Ledger of lifetime numbers,
## your last trips, and every Deed (earned ones in gold).

var _title_pick: OptionButton
var _ledger: GridContainer
var _trips: VBoxContainer
var _deeds: VBoxContainer
var _count: Label
var _title_ids: Array = []
## The page keeps what it built and changes only what is new: made afresh each time it was the slowest page to open.
var _numbers := {}      # ledger key -> its Label
var _cards := {}        # deed -> its card
var _card_got := {}     # deed -> whether that card shows it as earned
var _trips_shown: Variant = null


func _ready() -> void:
	var row := UiTheme.hbox(28)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(row)

	var left := UiTheme.vbox(10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.1
	row.add_child(left)
	var wear := UiTheme.hbox(12)
	wear.add_child(UiTheme.label("Title you wear", "Subheading"))
	_title_pick = OptionButton.new()
	_title_pick.custom_minimum_size.x = 260
	_title_pick.item_selected.connect(_on_title_picked)
	wear.add_child(_title_pick)
	left.add_child(wear)
	var ls := section("The Ledger")
	left.add_child(ls)
	_ledger = GridContainer.new()
	_ledger.columns = 4
	_ledger.add_theme_constant_override("h_separation", 24)
	_ledger.add_theme_constant_override("v_separation", 4)
	left.add_child(_ledger)
	left.add_child(section("Last trips"))
	var tscroll := ScrollContainer.new()
	tscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(tscroll)
	_trips = UiTheme.vbox(3)
	_trips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tscroll.add_child(_trips)

	var right := UiTheme.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	_count = UiTheme.label("", "Subheading")
	right.add_child(_count)
	right.add_child(UiTheme.divider(false))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_deeds = UiTheme.vbox(6)
	_deeds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_deeds)


func hints() -> Array:
	return [["Click", "Wear a title (shown under your name)"]]


func refresh() -> void:
	if _ledger == null:
		return
	Chronicle.check_levels()
	_fill_titles()
	for e in Chronicle.LEDGER:
		var key: String = e[0]
		if not _numbers.has(key):
			var k := UiTheme.label(e[1], "Muted")
			k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_ledger.add_child(k)
			var l := UiTheme.label("", "StatValue")
			l.custom_minimum_size.x = 120
			_ledger.add_child(l)
			_numbers[key] = l
		_numbers[key].text = Chronicle.format_stat(Chronicle.stat(key), e[2])
	var trips: Array = Chronicle.data().trips
	if trips != _trips_shown:
		_trips_shown = trips.duplicate(true)
		_fill_trips(trips)
	_count.text = "DEEDS  %d / %d" % [Chronicle.deed_count(), Chronicle.DEEDS.size()]
	var at := 0
	for id in Chronicle.DEEDS:
		var got := Chronicle.has_deed(id)
		if not _cards.has(id) or _card_got[id] != got:
			if _cards.has(id):
				_deeds.remove_child(_cards[id])
				_cards[id].queue_free()
			_cards[id] = _deed_card(id)
			_card_got[id] = got
			_deeds.add_child(_cards[id])
			_deeds.move_child(_cards[id], at)
		at += 1


func _fill_trips(trips: Array) -> void:
	for c in _trips.get_children():
		c.queue_free()
	if trips.is_empty():
		_trips.add_child(UiTheme.label("No trips yet. The shafts are in the cavern at the foot of the Wall.", "Muted", true))
	for t in trips:
		var mins := int(float(t.get("secs", 0)) / 60.0)
		var text := "%s · %d min · %d felled · " % [Chronicle.gate_title(String(t.get("gate", ""))), mins, int(t.get("kills", 0))]
		var l: Label
		if t.get("dead", false):
			l = UiTheme.label(text + "fell", "")
			l.add_theme_color_override("font_color", UiTheme.C.bad)
		else:
			l = UiTheme.label(text + "home with %s" % Chronicle.format_stat(float(t.get("value", 0)), "gold"), "")
		_trips.add_child(l)


func _deed_card(id: String) -> Control:
	var d: Array = Chronicle.DEEDS[id]
	var got := Chronicle.has_deed(id)
	var card := UiTheme.panel("Inset")
	var v := UiTheme.vbox(1)
	card.add_child(v)
	var name := UiTheme.label(("✦ " if got else "") + d[0], "Heading" if got else "")
	UiTheme.letters(name, 18)
	name.add_theme_color_override("font_color", UiTheme.C.gold_bright if got else UiTheme.C.dim)
	v.add_child(name)
	v.add_child(UiTheme.label(d[1], "Muted", true))
	if d[2] != "":
		var t := UiTheme.label("Title: %s" % d[2], "Italic")
		t.add_theme_color_override("font_color", UiTheme.C.ivory if got else UiTheme.C.faint)
		v.add_child(t)
	if not got:
		card.self_modulate.a = 0.7      # the card, not its words
	return card


func _fill_titles() -> void:
	_title_pick.clear()
	_title_ids = [""]
	_title_pick.add_item("None")
	var worn: String = Chronicle.data().get("title", "")
	for id in Chronicle.DEEDS:
		if Chronicle.has_deed(id) and Chronicle.DEEDS[id][2] != "":
			_title_ids.append(id)
			_title_pick.add_item(Chronicle.DEEDS[id][2])
	_title_pick.select(maxi(_title_ids.find(worn), 0))


func _on_title_picked(index: int) -> void:
	if index >= 0 and index < _title_ids.size():
		Chronicle.wear_title(_title_ids[index])
		if menu and menu.has_method("refresh_header"):
			menu.call("refresh_header")

extends CanvasLayer
## Before a duel in the ring: which of your weapons? A low panel, so you see the ring, the other and the people coming in.
## Click or arrows and Enter (or the pad); Esc keeps what you hold.
##   var i: int = await pick.ask([{"id": &"..."}, ...], "Pell")      # 0 = the first, the one in your hand

signal chosen(index: int)

var is_open := false             # for the menus ("modal_ui")
var _arms: Array = []
var _slots: Array[ItemSlot] = []
var _at := 0
var _name: Label
var _kind: Label
var _mouse := Input.MOUSE_MODE_CAPTURED


func _init() -> void:
	layer = 30
	add_to_group("modal_ui")


func ask(arms: Array, against: String) -> int:
	_arms = arms
	is_open = true
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build(against)
	_select(0)
	_slots[0].grab_focus.call_deferred()
	var i: int = await chosen
	return i


func _exit_tree() -> void:
	_close()


func _close() -> void:
	if not is_open:
		return
	is_open = false
	Input.mouse_mode = _mouse
	ShopMenu.closed_frame = Engine.get_process_frames()      # the menu stays shut this frame


func _done(i: int) -> void:
	if is_open:
		_close()
		UiSfx.play("equip")
		chosen.emit(i)


func _input(event: InputEvent) -> void:
	if is_open and Controls.leaves(event):
		get_viewport().set_input_as_handled()
		_done(0)


func _select(i: int) -> void:
	_at = i
	for k in _slots.size():
		_slots[k].is_selected = k == i
	var it := PlayerData.item(_arms[i].id)
	_name.text = it.name
	_name.add_theme_color_override("font_color", UiTheme.rarity_color(it.rarity).lerp(UiTheme.C.ivory, 0.25))
	var words: Array[String] = [str(it.rarity).capitalize(), str(it.get("weapon_type", "")).capitalize()]
	if it.get("two_handed", false):
		words.append("Two hands")
	var harm := float(it.get("stats", {}).get("damage", 0.0))
	if harm > 0.0:
		words.append("%d damage" % roundi(harm))
	if i == 0:
		words.append("In your hand")
	_kind.text = "  ·  ".join(words)


func _build(against: String) -> void:
	var page := Control.new()
	page.theme = UiTheme.get_theme()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	UiTheme.keep_fit(page)
	var low := VBoxContainer.new()
	low.set_anchors_preset(Control.PRESET_FULL_RECT)
	low.offset_bottom = -26
	low.alignment = BoxContainer.ALIGNMENT_END
	low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(low)
	var panel := UiTheme.panel()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	low.add_child(panel)
	var v := UiTheme.vbox(8)
	panel.add_child(v)
	var title := UiTheme.label("Choose your weapon", "Heading")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var who := UiTheme.label("Duel with %s" % against, "Caption")
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(who)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var across := clampi(_arms.size(), 5, 10)
	scroll.custom_minimum_size = Vector2(across * 70 + 12, mini(ceili(_arms.size() / float(across)), 2) * 70)
	v.add_child(scroll)
	var mid := CenterContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(mid)
	var grid := GridContainer.new()
	grid.columns = mini(across, _arms.size())
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	mid.add_child(grid)
	for i in _arms.size():
		var s := ItemSlot.new()
		s.custom_minimum_size = Vector2(64, 64)
		s.set_item(PlayerData.item(_arms[i].id))
		s.selected.connect(func(_s: ItemSlot) -> void: _select(i))
		s.focus_entered.connect(_select.bind(i))
		s.activated.connect(func(_s: ItemSlot) -> void: _done(i))
		grid.add_child(s)
		_slots.append(s)
	_name = UiTheme.label("", "Subheading")
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_name)
	_kind = UiTheme.label("", "Caption")
	_kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_kind)
	var fight := UiTheme.button("Fight with this", "PrimaryButton")
	fight.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fight.pressed.connect(func() -> void: _done(_at))
	v.add_child(fight)

class_name StashMenu
extends CanvasLayer
## The storage screen: your pack on the left, the store on the right, gold
## in the middle. Same glass and gold as the shops. Works for your rented
## space at the Stash House (Stash.STASH) and your storage at home
## (Stash.HOME, on your plot of land).
##
##     await stash_menu.visit()             # the Stash House; returns when closed
##     await stash_menu.visit(Stash.HOME)   # your own storage
##     await stash_menu.visit(Stash.LILY)   # the chest in Lily's bedroom
##
## Click (or Enter) moves one, Shift moves the whole stack, right-click too.
## "Store all loot" and the gold buttons are one-click. Esc / E / Tab leave.

signal closed

const BACKDROP_SHADER := "res://scenes/ui/menus/menu_backdrop.gdshader"

var is_open := false
## Which store is showing (Stash.STASH or Stash.HOME).
var where := Stash.STASH

var _root: Control
var _backdrop: ColorRect
var _sheet: Control
var _pack: VBoxContainer
var _stash: VBoxContainer
var _pack_caption: Label
var _stash_caption: Label
var _purse_box: HBoxContainer
var _vault_box: HBoxContainer
var _risk: Label
var _title: Label
var _subtitle: Label
var _store_heading: Label
var _lease: Label
var _note: Label
var _note_tween: Tween
var _tween: Tween
var _controller: Node
var _saved_mouse := Input.MOUSE_MODE_CAPTURED
var _focus_key := ""


func _init() -> void:
	layer = 52
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_ui")


func _ready() -> void:
	_build()
	_yours = RowList.new(_pack)
	_kept = RowList.new(_stash)
	_root.visible = false
	get_viewport().size_changed.connect(func() -> void:
		if is_open:
			_fit())
	PlayerData.notifier.changed.connect(func(_s: String) -> void: _queue_refresh())


## One rebuild per frame, however many things changed.
func _queue_refresh() -> void:
	if not is_open or _refresh_queued:
		return
	_refresh_queued = true
	(func() -> void:
		_refresh_queued = false
		_refresh()).call_deferred()


var _refresh_queued := false
var _many := {"pack": false, "stash": false}      # whether the piles came folded, settled on opening
var _yours: RowList
var _margins: MarginContainer
var _body: HBoxContainer
var _tabs: HBoxContainer          # a large interface: both lists, or the gold between them
var _on_gold := false
var _tab_hint: Control
var _clear_of_bar: MarginContainer
var _loot_button: Button
var _wide_hints: Array[Control] = []
var _kept: RowList
var _opening := 0              # on opening your side comes a frame later, what is in the chest another


func visit(p_where := Stash.STASH) -> void:
	open(p_where)
	await closed


func open(p_where := Stash.STASH) -> void:
	PlayerData.ensure_started()
	if is_open:
		return
	where = p_where
	is_open = true
	_many = {"pack": PlayerData.bag.size() > ItemPiles.MANY, "stash": Stash.used(where) > ItemPiles.MANY}
	_set_titles()
	_saved_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hold_player(true)
	_root.visible = true
	_on_gold = false
	_fit()
	_animate(true)
	UiSfx.play("open")
	_note.text = ""
	_opening = 2
	set_process(true)


func close() -> void:
	if not is_open:
		return
	is_open = false
	ShopMenu.closed_frame = Engine.get_process_frames()   # same guard the GameMenu checks
	_hold_player(false)
	Input.mouse_mode = _saved_mouse
	_animate(false)
	UiSfx.play("close")
	var journey := get_node_or_null("/root/Journey")
	if SaveGame.loaded and journey:
		journey.add_gold(0)    # mirrors gold into SaveGame and writes the save
	else:
		PlayerData.save(false)
	closed.emit()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_ESCAPE, KEY_E, KEY_TAB]:
			close()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_U and _tabs.visible:
			_turn(not _on_gold)
			get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed and _tabs.visible and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_turn(event.button_index == JOY_BUTTON_RIGHT_SHOULDER)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]:
		close()
		get_viewport().set_input_as_handled()


# --- A large interface ------------------------------------------------------

func _turn(to_gold: bool) -> void:
	_on_gold = to_gold
	_fit()
	if to_gold:
		_loot_button.grab_focus()
	else:
		_focus_first()


func _fit() -> void:
	var narrow := _root.get_viewport_rect().size.x < ShopMenu.ROOM_FOR_THREE
	for side in ["left", "right"]:
		_margins.add_theme_constant_override("margin_" + side, 20 if narrow else 26)
	_margins.add_theme_constant_override("margin_top", 0)
	_margins.add_theme_constant_override("margin_bottom", 8 if narrow else 14)
	_subtitle.visible = not narrow
	_clear_of_bar.add_theme_constant_override("margin_right", 16 if narrow else 0)
	_tabs.visible = narrow
	_tab_hint.visible = narrow
	for c in _wide_hints:
		c.visible = not narrow
	_body.get_child(0).visible = not (narrow and _on_gold)
	_body.get_child(1).visible = not narrow or _on_gold
	_body.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_FILL
	_body.get_child(2).visible = not (narrow and _on_gold)
	for i in 2:
		_tabs.get_child(i).set_pressed_no_signal((i == 1) == _on_gold)


# --- Moving things ----------------------------------------------------------

func _move(side: String, index: int, whole: bool) -> void:
	var err := ""
	if side == "pack":
		var e: Dictionary = PlayerData.bag[index]
		var it := PlayerData.item(e.id)
		err = Stash.deposit(index, int(e.count) if whole else 1, where)
		if err == "":
			_say("Stored %s." % it.name, true)
	else:
		var e: Dictionary = Stash.items(where)[index]
		var it := PlayerData.item(StringName(e.id))
		err = Stash.withdraw(index, int(e.count) if whole else 1, where)
		if err == "":
			_say("Took %s." % it.name, true)
	if err != "":
		_say(err, false)
	_focus_key = "%s:%d" % [side, (_yours if side == "pack" else _kept).place_of(side, index)]
	_queue_refresh()


## A whole pile over to the other side.
func _move_pile(side: String, pile: String) -> void:
	var n := Stash.deposit_pile(pile, where) if side == "pack" else Stash.withdraw_pile(pile, where)
	var what: String = String(ItemPiles.NAMES[pile]).to_lower()
	if n > 0:
		var left := ItemPiles.sort(PlayerData.bag if side == "pack" else Stash.items(where)).any(func(p: Dictionary) -> bool: return p.pile == pile)
		_say("%s %d from %s.%s" % ["Stored" if side == "pack" else "Took", n, what, " The rest stays where it is." if left else ""], true)
	else:
		var no := Stash.access_error(where)
		_say(no if no != "" else "Nothing could be moved: favourites stay, or there is no room.", false)
	_queue_refresh()


func _fold(side: String, pile: String) -> void:
	ItemPiles.fold(side, pile, _many[side])
	UiSfx.play("click")
	_queue_refresh()


func _store_loot() -> void:
	var n := Stash.deposit_all_loot(where)
	_say("Stored %d piece%s of loot." % [n, "" if n == 1 else "s"] if n > 0 else "No loot in your pack.", n > 0)
	_queue_refresh()


func _gold(store: bool, amount: int) -> void:
	var err := Stash.deposit_gold(amount, where) if store else Stash.withdraw_gold(amount, where)
	_say(err if err != "" else ("Gold stored." if store else "Gold taken."), err == "")
	_queue_refresh()


# --- Drawing ----------------------------------------------------------------

func _refresh() -> void:
	if not is_open:
		return
	_piles(_yours, "pack", PlayerData.bag)
	if PlayerData.bag.is_empty():
		_yours.other(_empty.bind("Your pack is empty."))
	_yours.lay()
	if _opening == 0:
		_refresh_kept()
	set_process(true)
	_pack_caption.text = "%d / %d" % [PlayerData.bag.size(), PlayerData.bag_capacity]
	_stash_caption.text = "%d / %d" % [Stash.used(where), Stash.capacity(where)]
	_set_gold(_purse_box, PlayerData.gold)
	_set_gold(_vault_box, Stash.gold(where))
	match where:
		Stash.STASH: _lease.text = StorehouseLease.status_text()
		Stash.WAKE: _lease.text = "Your own chest in Candlewake. Nobody here steals. It's too dark out for it."
		Stash.LILY: _lease.text = "Your own chest, at home. It costs nothing and nobody else has the key."
		_: _lease.text = Homestead.status_text()
	_risk.text = "If you fall beyond the Wall you drop your pack and purse, worth about %d gold now. Worn gear stays on you." % Stash.at_risk_value()
	if _focus_key != "":
		var key := _focus_key
		_focus_key = ""
		_refocus.call_deferred(key)


func _refresh_kept() -> void:
	_opening = 0
	var list := Stash.items(where)
	_piles(_kept, "stash", list)
	if list.is_empty():
		_kept.other(_empty.bind("Nothing stored yet. Leave here what you can't afford to lose."))
	_kept.lay()


func _refocus(key: String) -> void:
	var parts := key.split(":")
	var list := _yours if parts[0] == "pack" else _kept
	list.focus_place(int(parts[1]))


func _focus_first() -> void:
	for list: RowList in [_yours, _kept]:
		if list.focus_place(0):
			return


func _piles(list: RowList, side: String, goods: Array) -> void:
	for p: Dictionary in ItemPiles.sort(goods):
		var open := ItemPiles.is_open(side, p.pile, _many[side])
		list.heading(p.pile, [open, p.entries.map(func(e: Array) -> Array: return [e[1].id, e[2], PlayerData.is_new(e[1].id)])], _heading.bind(side, p.pile, p.entries, open))
		if open:
			for e: Array in p.entries:
				_line(list, side, e[0], e[1], e[2])


func _heading(side: String, pile: String, entries: Array, open: bool) -> Button:
	var h := ItemPiles.Heading.new()
	h.show_pile(pile, entries, open, 4)
	h.add_action("STORE ALL" if side == "pack" else "TAKE ALL", _move_pile.bind(side, pile))
	h.pressed.connect(func() -> void:
		if Input.is_key_pressed(KEY_SHIFT):
			_move_pile(side, pile)
		else:
			_fold(side, pile))
	h.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT) \
				or (ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_X):
			_move_pile(side, pile))
	return h


func _line(list: RowList, side: String, index: int, it: Dictionary, count: int) -> void:
	list.row(side, index, it.id, [it.name, count, it.get("value", 0), PlayerData.is_favorite(it.id), GearCompare.beats_worn(it.id)], _row.bind(side, it, count))


func _process(_delta: float) -> void:
	_yours.take_down()
	_kept.take_down()
	if is_open and not RowList.laid_now():
		if _opening == 2:
			_opening = 1
			_refresh()
			_focus_first()
			return
		if _opening == 1:
			_refresh_kept()
			if PlayerData.bag.is_empty():
				_focus_first()
			return
		RowList.build([_yours, _kept], 3.0)
	if not is_open or not (_yours.busy() or _kept.busy()):
		set_process(false)


func _set_gold(box: HBoxContainer, amount: int) -> void:
	for c in box.get_children():
		c.queue_free()
	box.add_child(UiTheme.gold_amount(amount, 22))


func _row(side: String, it: Dictionary, count: int) -> Button:
	var b := Button.new()
	b.theme_type_variation = "ListButton"
	b.custom_minimum_size = Vector2(0, 50)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = it.get("description", "")
	var h := UiTheme.hbox(10)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -10
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var g := ItemGlyph.new()
	g.item = it
	g.custom_minimum_size = Vector2(36, 36)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.mark(it.id)
	h.add_child(g)
	var names := UiTheme.vbox(-2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := UiTheme.label(it.name + ("  x%d" % count if count > 1 else ""), "")
	nm.add_theme_color_override("font_color", UiTheme.rarity_color(it.get("rarity", "common")).lerp(UiTheme.C.ivory, 0.3))
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.add_child(nm)
	var sub := UiTheme.label(String(it.get("kind", "")).capitalize() + ("  -  worth %d" % int(it.get("value", 0)) if int(it.get("value", 0)) > 0 else ""), "Caption")
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.add_child(sub)
	h.add_child(names)
	var arrow := UiTheme.label("store  >" if side == "pack" else "<  take", "Caption")
	arrow.add_theme_color_override("font_color", UiTheme.C.gold)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(arrow)
	b.pressed.connect(func(): _move(side, b.get_meta("index"), Input.is_key_pressed(KEY_SHIFT)))
	b.mouse_entered.connect(b.grab_focus)      # so the star key means the row under the mouse
	b.gui_input.connect(func(ev: InputEvent):
		if PlayerData.is_favorite_key(ev):
			_focus_key = "%s:%d" % [side, (_yours if side == "pack" else _kept).place_of(side, b.get_meta("index"))]
			PlayerData.toggle_favorite(it.id)
			_queue_refresh()
			get_viewport().set_input_as_handled()
			return
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			_move(side, b.get_meta("index"), true)
		elif ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_X:
			_move(side, b.get_meta("index"), true))
	return b


func _empty(text: String) -> Label:
	var l := UiTheme.label(text, "Italic", true)
	l.add_theme_color_override("font_color", UiTheme.C.dim)
	return l


func _say(text: String, good: bool) -> void:
	_note.text = text
	_note.add_theme_color_override("font_color", UiTheme.C.good.lerp(UiTheme.C.ivory, 0.3) if good else UiTheme.C.bad)
	if _note_tween:
		_note_tween.kill()
	_note.modulate.a = 1.0
	_note_tween = create_tween()
	_note_tween.tween_interval(2.4)
	_note_tween.tween_property(_note, "modulate:a", 0.0, 0.6)


func _hold_player(hold: bool) -> void:
	if _controller == null or not is_instance_valid(_controller):
		var scene := get_tree().current_scene
		_controller = scene.find_child("PlayerController", true, false) if scene else null
	if _controller == null:
		return
	_controller.process_mode = Node.PROCESS_MODE_DISABLED if hold else Node.PROCESS_MODE_INHERIT
	var body = _controller.get_parent()
	if hold and body:
		if "move_intent" in body:
			body.move_intent = Vector3.ZERO
		if "wants_sprint" in body:
			body.wants_sprint = false


func _animate(showing: bool) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var mat := _backdrop.material as ShaderMaterial
	if showing:
		_sheet.modulate.a = 0.0
		_sheet.position.y = 14
		if mat:
			mat.set_shader_parameter("fade", 0.0)
			_tween.tween_method(func(v): mat.set_shader_parameter("fade", v), 0.0, 1.0, 0.26)
		_tween.tween_property(_sheet, "modulate:a", 1.0, 0.22)
		_tween.tween_property(_sheet, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	else:
		_tween.tween_property(_sheet, "modulate:a", 0.0, 0.15)
		if mat:
			_tween.tween_method(func(v): mat.set_shader_parameter("fade", v), 1.0, 0.0, 0.2)
		_tween.chain().tween_callback(func(): _root.visible = is_open)


func _build() -> void:
	_root = Control.new()
	_root.name = "StashRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	add_child(_root)

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(BACKDROP_SHADER):
		var mat := ShaderMaterial.new()
		mat.shader = load(BACKDROP_SHADER)
		_backdrop.material = mat
	else:
		_backdrop.color = Color(0.02, 0.02, 0.04, 0.8)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_backdrop)

	_sheet = Control.new()
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_sheet)

	var m := MarginContainer.new()
	_margins = m
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 26)
	m.add_theme_constant_override("margin_top", 0)
	m.add_theme_constant_override("margin_bottom", 14)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(m)
	var col := UiTheme.vbox(14)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(col)

	var who := UiTheme.vbox(0)
	_title = UiTheme.label("THE STASH HOUSE", "HeadingLarge")
	_title.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	who.add_child(_title)
	_subtitle = UiTheme.label("", "Italic")
	_subtitle.add_theme_color_override("font_color", UiTheme.C.dim)
	who.add_child(_subtitle)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UiTheme.hbox(16)
	head.add_child(who)
	_tabs = UiTheme.hbox(6)
	var group := ButtonGroup.new()
	for t in [["THINGS", false], ["GOLD", true]]:
		var tb := UiTheme.button(t[0], "GhostButton")
		tb.toggle_mode = true
		tb.button_group = group
		tb.focus_mode = Control.FOCUS_NONE
		var gold: bool = t[1]
		tb.pressed.connect(func(): _turn(gold))
		_tabs.add_child(tb)
	_tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_tabs)
	var bar := UiTheme.panel("TopBar")      # along the top of the screen, like the names of the pages in the game menu
	bar.add_child(head)
	col.add_child(bar)

	var body := UiTheme.hbox(18)
	_body = body
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	_pack_caption = UiTheme.label("", "Caption")
	_pack = _list_panel(body, "Your pack", _pack_caption)

	var mid := UiTheme.panel("Card")
	mid.custom_minimum_size.x = 330
	body.add_child(mid)
	var mid_scroll := ScrollContainer.new()
	mid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mid_scroll.follow_focus = true
	mid.add_child(mid_scroll)
	var mv := UiTheme.vbox(10)
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clear_of_bar = MarginContainer.new()
	_clear_of_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clear_of_bar.add_child(mv)
	mid_scroll.add_child(_clear_of_bar)
	mv.add_child(UiTheme.label("GOLD", "Subheading"))
	mv.add_child(UiTheme.divider(false))
	var g1 := UiTheme.hbox(8)
	g1.add_child(UiTheme.label("In your purse", ""))
	g1.add_child(UiTheme.spacer())
	_purse_box = UiTheme.hbox(4)
	g1.add_child(_purse_box)
	mv.add_child(g1)
	var g2 := UiTheme.hbox(8)
	g2.add_child(UiTheme.label("Stored here", ""))
	g2.add_child(UiTheme.spacer())
	_vault_box = UiTheme.hbox(4)
	g2.add_child(_vault_box)
	mv.add_child(g2)
	var gb := GridContainer.new()
	gb.columns = 2
	gb.add_theme_constant_override("h_separation", 8)
	gb.add_theme_constant_override("v_separation", 8)
	for spec in [["Store 10", true, 10], ["Take 10", false, 10], ["Store 100", true, 100], ["Take 100", false, 100],
			["Store all", true, 1 << 30], ["Take all", false, 1 << 30]]:
		var b := UiTheme.button(spec[0], "GhostButton")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_gold.bind(spec[1], spec[2]))
		gb.add_child(b)
	mv.add_child(gb)
	mv.add_child(UiTheme.spacer(6))
	var loot := UiTheme.button("Store all loot", "PrimaryButton")
	loot.pressed.connect(_store_loot)
	_loot_button = loot
	mv.add_child(loot)
	mv.add_child(UiTheme.spacer(6))
	_risk = UiTheme.label("", "Caption", true)
	mv.add_child(_risk)
	mv.add_child(UiTheme.spacer(4))
	_lease = UiTheme.label("", "Caption", true)
	_lease.add_theme_color_override("font_color", UiTheme.C.gold)
	mv.add_child(_lease)

	_stash_caption = UiTheme.label("", "Caption")
	_stash = _list_panel(body, "Your stash", _stash_caption)
	_store_heading = _stash.get_parent().get_parent().get_child(0).get_child(0) as Label

	var foot := UiTheme.hbox(18)
	_note = UiTheme.label("", "")
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foot.add_child(_note)
	_tab_hint = UiTheme.key_hint("U", "Turn the page")
	foot.add_child(_tab_hint)
	for h in [["{move_one}", "Move one"], ["{move_all}", "Whole stack"], ["{favorite}", "Favourite"], ["{close}", "Leave"]]:
		var hint := UiTheme.key_hint(h[0], h[1])
		foot.add_child(hint)
		if h[0] in ["{move_all}", "{favorite}"]:
			_wide_hints.append(hint)
	col.add_child(foot)


func _set_titles() -> void:
	if where == Stash.HOME:
		var info := Homestead.plot_info()
		_title.text = Homestead.manor_name().to_upper() if not info.is_empty() else "FROM YOUR OLD PLOT"
		_subtitle.text = "Your own walls, your own lock. No rent, and nothing here leaves town."
		_store_heading.text = "YOUR TRUNK"
	elif where.begins_with("manor/"):
		var parts := where.split("/")
		_title.text = Homestead.manor_name().to_upper()
		_subtitle.text = "Your own walls, your own lock. No rent, and nothing here leaves town."
		_store_heading.text = "%s, CHEST %d" % [String(Homestead.ROOMS[Homestead.room(parts[1]).kind].name).to_upper(), int(parts[2]) + 1]
	elif where == Stash.WAKE:
		_title.text = "YOUR HOUSE IN CANDLEWAKE"
		_subtitle.text = "The step is swept and the candle is lit. What you leave here is here when you come back."
		_store_heading.text = "YOUR CHEST"
	elif where == Stash.LILY:
		_title.text = "LILY'S CHEST"
		_subtitle.text = "Lavender in the lining. What you leave here is here when you come home."
		_store_heading.text = "YOUR CHEST"
	else:
		_title.text = "THE STASH HOUSE"
		_subtitle.text = "What you leave here stays safe. What you carry beyond the Wall does not."
		_store_heading.text = "YOUR %s" % String(StorehouseLease.tier_info().get("name", "stash")).to_upper()


func _list_panel(parent: Control, heading: String, caption: Label) -> VBoxContainer:
	var p := UiTheme.panel("Card")
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := UiTheme.vbox(6)
	p.add_child(v)
	var hrow := UiTheme.hbox(8)
	var hl := UiTheme.label(heading.to_upper(), "Subheading")
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(hl)
	hrow.add_child(caption)
	v.add_child(hrow)
	v.add_child(UiTheme.divider(false))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	v.add_child(scroll)
	var list := UiTheme.vbox(3)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list

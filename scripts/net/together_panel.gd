extends PanelContainer
## The title screen's page for playing with somebody on the same Wi-Fi: open your own world, or walk into one that
## is open. It only finds and knocks; the title screen then lets you pick who goes.

signal open_mine             # play your own world, open to the other
signal arrived               # the door of somebody's world is open: pick a character
signal closed

const TogetherScript := preload("res://scripts/net/together.gd")

var _net: TogetherScript
var _list: VBoxContainer
var _word: Label
var _typed: LineEdit
var _knock: Button
var _mine: Button


func _ready() -> void:
	_net = get_node("/root/Together")
	custom_minimum_size = Vector2(860, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	var h := Label.new()
	h.theme_type_variation = &"HeadingLabel"
	h.text = "Play Together"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(h)
	var how := _text("Both computers must be on the same Wi-Fi. One opens a world, the other joins it.")
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(how)
	v.add_child(HSeparator.new())
	_mine = _button(v, "Open my world", func() -> void: open_mine.emit())
	v.add_child(_text("You play as usual, and the other can come in at any time. If Windows asks about the network, choose Allow."))
	v.add_child(HSeparator.new())
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	v.add_child(_list)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	_typed = LineEdit.new()
	_typed.placeholder_text = "Not in the list? Type its address, like 192.168.1.20"
	_typed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_typed.custom_minimum_size.y = 48
	_typed.text_submitted.connect(func(_t: String) -> void: _join(_typed.text))
	var box := TitleTheme._box(Color(0, 0, 0, 0.35), Color(TitleTheme.GOLD, 0.45))
	box.content_margin_left = 12
	_typed.add_theme_stylebox_override("normal", box)
	var lit := TitleTheme._box(Color(0, 0, 0, 0), TitleTheme.GOLD_BRIGHT)
	_typed.add_theme_stylebox_override("focus", lit)
	_typed.add_theme_color_override("font_color", TitleTheme.IVORY)
	row.add_child(_typed)
	_knock = _button(row, "Join", func() -> void: _join(_typed.text))
	_knock.custom_minimum_size.x = 140
	_word = _text("")
	_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_word)
	v.add_child(HSeparator.new())
	var back := _button(v, "Back", func() -> void: closed.emit())
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_net.close()
	_net.look_for_worlds(true)
	_net.changed.connect(_refresh)
	_refresh()
	_mine.grab_focus.call_deferred()


func _exit_tree() -> void:
	_net.changed.disconnect(_refresh)
	_net.look_for_worlds(false)


func _join(address: String) -> void:
	if address.strip_edges() == "" or _net.role != TogetherScript.Role.ALONE:
		return
	_net.look_for_worlds(false)
	_net.join(address)


func _refresh() -> void:
	if _net.role == TogetherScript.Role.GUEST and _net.joined:
		arrived.emit()
		return
	if _net.failed and _net.role == TogetherScript.Role.ALONE and not _net._looking:      # once more round the Wi-Fi
		var why := _net.news
		_net.look_for_worlds(true)
		_word.text = why
	elif _net.role == TogetherScript.Role.GUEST:
		_word.text = _net.news
	var knocking := _net.role == TogetherScript.Role.GUEST
	_knock.disabled = knocking
	_mine.disabled = knocking
	var had := get_viewport().gui_get_focus_owner()
	var on: String = had.get_meta("address", "") if had else ""
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if knocking:
		return
	if _net.found.is_empty():
		_list.add_child(_text("Looking for open worlds on this Wi-Fi..."))
	for a: String in _net.found:
		var w: Dictionary = _net.found[a]
		var b := _button(_list, "Join %s's world%s%s" % [w.name, "  ·  on %s" % w.computer if w.computer != "" else "", "  ·  has a guest already" if w.busy else ""], _join.bind(a))
		b.set_meta("address", a)
		b.disabled = w.busy
		if a == on:
			b.grab_focus()


func _text(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 800
	UiTheme.letters(l, 19)
	l.add_theme_color_override("font_color", TitleTheme.IVORY_DIM)
	return l


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(230, 48)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

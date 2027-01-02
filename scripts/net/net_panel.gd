extends CanvasLayer
## What the pages for dealing with the other player share (trade_panel.gd, shelf_panel.gd): a card over the world, which
## goes on meanwhile, your hands off the controls while it is up, and lists of things with a button or two.

var net: Node                # Together
var is_open := true          # for the other menus ("modal_ui")

var _root: Control
var _heads: Array[Label] = []
var _controller: Node
var _was_mode := Node.PROCESS_MODE_INHERIT
var _mouse := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_ui")
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var me: Adventurer = net._me()
	_controller = me.get_node_or_null("PlayerController") if me else null
	if _controller:
		_was_mode = _controller.process_mode
		_controller.process_mode = Node.PROCESS_MODE_DISABLED
		me.move_intent = Vector3.ZERO
	UiSfx.play("open")


func leave() -> void:
	if not is_open:
		return
	is_open = false
	if is_instance_valid(_controller):
		_controller.process_mode = _was_mode
	Input.mouse_mode = _mouse
	queue_free()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func card(title: String) -> VBoxContainer:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	UiTheme.keep_fit(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.015, 0.03, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var c := UiTheme.panel("Glass")
	c.custom_minimum_size = Vector2(940, 600)
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(c)
	var v := UiTheme.vbox(10)
	c.add_child(v)
	v.add_child(UiTheme.label(title, "HeadingLarge"))
	v.add_child(UiTheme.divider())
	return v


func column(to: Control, title: String) -> VBoxContainer:
	var v := UiTheme.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_stretch_ratio = 1.25 if _heads.is_empty() else 1.0
	to.add_child(v)
	var h := UiTheme.label(title, "Heading")
	v.add_child(h)
	_heads.append(h)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	v.add_child(scroll)
	var beside := MarginContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beside.add_theme_constant_override("margin_right", 12)
	for edge: String in ["margin_left", "margin_top"]:
		beside.add_theme_constant_override(edge, 3)      # room for the line round a lit button
	scroll.add_child(beside)
	var list := UiTheme.vbox(4)
	beside.add_child(list)
	return list


func button(to: Control, text: String, does: Callable, kind := "", named := "") -> Button:
	var b := UiTheme.button(text, kind) if kind != "" else UiTheme.button(text)
	if named != "":
		b.name = named
	b.pressed.connect(does)
	to.add_child(b)
	return b


## The button the cursor or the pad is on, by name, so that it stays there when the lists are written anew.
func lit_now() -> String:
	var lit := get_viewport().gui_get_focus_owner()
	return String(lit.name) if lit and _root.is_ancestor_of(lit) else ""


func light(named: String, otherwise: Control) -> void:
	var again := _root.find_child(named, true, false) as Control if named != "" else null
	(again if again else otherwise).grab_focus()


func thing(to: Control, id: StringName, count: int, what := "", does := Callable(), whole := true) -> void:
	var it := PlayerData.item(id)
	var row := UiTheme.hbox(6)
	to.add_child(row)
	var name_ := UiTheme.label("%s%s" % [it.name, " x%d" % count if count > 1 else ""], "", true)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_.add_theme_color_override("font_color", UiTheme.rarity_color(it.rarity))
	name_.tooltip_text = "%s. %s" % [String(it.rarity).capitalize(), it.description]
	name_.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(UiTheme.pips(it.rarity))
	row.add_child(name_)
	if what == "":
		return
	var key := String(id).validate_node_name()
	button(row, what, func() -> void: does.call(false), "GhostButton", "One_%s_%s" % [what.left(4), key])
	if count > 1 and whole:
		button(row, "All", func() -> void: does.call(true), "GhostButton", "All_%s_%s" % [what.left(4), key])

class_name DialogueBox
extends CanvasLayer
## Talking heads without the heads: a warm bottom panel with a name plate,
## typewriter text and optional choices. Freezes the player while open.
##
##   await box.say([["Brannoc", "Welcome."], ["Brannoc", "Stay close."]])
##   var pick: int = await box.ask("Brannoc", "Well?", ["Show me around", "A bed, please"])
##
## E, Enter, Space or a click advances; 1-4 or a click picks a choice.

signal _advanced
## Each line as it appears (People's voices listen to this).
signal line_shown(who: String, text: String)
signal box_closed
signal _picked(index: int)

const CHARS_PER_SEC := 55.0
const LEAVING: Array[String] = ["goodbye", "farewell", "never mind", "not now", "not yet", "leave it", "nothing", "another time"]      # a last answer Esc may give
const NAME_COLORS := {
	"you": Color(0.78, 0.86, 1.0),
}

var player: Node   # Adventurer, frozen while the box is open
var is_open := false

var _root: Control
var _panel: PanelContainer
var _name_plate: PanelContainer
var _name_label: Label
var _text: RichTextLabel
var _hint: Control
var _choices: VBoxContainer
var _typing: Tween
var _view: TalkView
var _waiting_choice := false
## Held open: the panel and the player stay put between calls, for a scene that
## runs over many of them. show_panel() hides it for a moment; let go to close.
var held := false:
	set(on):
		held = on
		if not on and is_open:
			_close()
## The bars, compass and clock (group HUD_GROUP) step aside while someone speaks.
const HUD_GROUP := &"hud_layers"
static var speaking := 0        # boxes open right now
var _hushed: Array[CanvasLayer] = []
var _hush := false
var _prev_mouse := Input.MOUSE_MODE_CAPTURED


func _init() -> void:
	layer = 20
	add_to_group("dialogue_boxes")


func _ready() -> void:
	_build()
	_root.visible = false
	_view = TalkView.new()
	_view.box = self
	add_child(_view)


## Shows lines one after another. Each line is [who, text]; who "" = narration. A third entry is a thing (Node3D) the
## words are about: the view goes to it, and stays until a line without one is somebody's.
func say(lines: Array) -> void:
	_open()
	for i in lines.size():
		var line: Array = lines[i]
		_view.line(line[0], lines.size() if i == 0 else 1, line[2] if line.size() > 2 else null, lines.size() - 1 - i, i == 0)
		_show_line(line[0], line[1])
		await _advanced
	_close()


## Shows one line with choices; returns the index picked. `icons`: a small
## picture before some of the choices (index -> Texture2D). `thing`: what the question is about, as in say().
func ask(who: String, text: String, options: Array, icons := {}, thing: Node3D = null, note := "") -> int:
	_open()
	_view.line(who, 2, thing)
	_show_line(who, text)
	if note != "":      # not said by anybody: what you should know before you answer
		_text.append_text("\n[font_size=18]%s[/font_size]" % note)
	_finish_typing()
	_waiting_choice = true
	_hint.modulate.a = 0.0
	for c in _choices.get_children():
		c.queue_free()
	for i in options.size():
		var b := Button.new()
		b.text = options[i] if Controls.on_pad else "%d.  %s" % [i + 1, options[i]]
		if i > 0 and i == options.size() - 1 and LEAVING.any(func(w: String) -> bool: return String(options[i]).to_lower().begins_with(w)):
			b.set_meta(&"leaves", true)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_ALL
		_style_choice(b)
		if icons.has(i):
			b.icon = icons[i]
		b.pressed.connect(func() -> void: _picked.emit(i))
		_choices.add_child(b)
	_choices.visible = true
	_hint.visible = false
	_text.custom_minimum_size.y = 34.0      # the answers need the room
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(_choices.get_child(0) as Button).grab_focus.call_deferred()
	var idx: int = await _picked
	_waiting_choice = false
	_choices.visible = false
	_hint.visible = true
	_text.custom_minimum_size.y = 74.0
	for c in _choices.get_children():
		c.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_close()
	return idx


func _input(event: InputEvent) -> void:
	if not is_open or OneMenu.covers(self):      # the page over it is left first
		return
	if _waiting_choice:
		if event is InputEventKey and event.pressed and not event.echo:
			var n: int = event.keycode - KEY_1
			if n >= 0 and n < _choices.get_child_count():
				get_viewport().set_input_as_handled()
				_picked.emit(n)
				return
		if Controls.leaves(event):
			get_viewport().set_input_as_handled()
			var last := _choices.get_child_count() - 1
			if last > 0 and (_choices.get_child(last) as Button).has_meta(&"leaves"):
				_picked.emit(last)
		return
	var go := false
	if Controls.leaves(event):
		go = true
	elif event is InputEventKey and event.pressed and not event.echo:
		go = event.is_action("interact") or event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		go = true
	elif event is InputEventJoypadButton and event.pressed:
		go = event.is_action("interact") or event.button_index == JOY_BUTTON_A
	if not go:
		return
	get_viewport().set_input_as_handled()
	if _typing and _typing.is_running():
		_finish_typing()
	else:
		_advanced.emit()


func show_panel(on: bool) -> void:
	_root.visible = on and is_open


func _open() -> void:
	if is_open:
		_root.visible = true
		return
	is_open = true
	hush_hud(true)
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.18)
	_set_player_frozen(true)


func _close() -> void:
	if held:
		return
	is_open = false
	Controls.spend()
	hush_hud(false)
	box_closed.emit()
	_root.visible = false
	_view.done()
	_set_player_frozen(false)


func hush_hud(on: bool) -> void:
	if on == _hush:
		return
	_hush = on
	speaking += 1 if on else -1
	if on:
		for l: CanvasLayer in get_tree().get_nodes_in_group(HUD_GROUP):
			if l.visible:
				l.visible = false
				_hushed.append(l)
	else:
		for l in _hushed:
			if is_instance_valid(l):
				l.visible = true
		_hushed.clear()


func _exit_tree() -> void:
	hush_hud(false)


func _set_player_frozen(frozen: bool) -> void:
	if not is_instance_valid(player):
		return
	var ctl := player.get_node_or_null("PlayerController")
	if ctl:
		ctl.set_physics_process(not frozen)
	if frozen:
		player.move_intent = Vector3.ZERO
		player.wants_sprint = false


func _show_line(who: String, text: String) -> void:
	_name_plate.visible = who != ""
	_place_name_plate.call_deferred()
	_name_label.text = who.to_upper()
	_name_label.add_theme_color_override("font_color", NAME_COLORS.get(who.to_lower(), Color(0.98, 0.8, 0.45)))
	_text.text = text if who != "" else "[i]%s[/i]" % text
	_text.visible_characters = 0
	_hint.modulate.a = 0.0
	if _typing:
		_typing.kill()
	var n := _text.get_total_character_count()
	_typing = create_tween()
	_typing.tween_property(_text, "visible_characters", n, n / CHARS_PER_SEC)
	_typing.finished.connect(func() -> void: _hint.modulate.a = 0.0 if _waiting_choice else 1.0)
	line_shown.emit(who, text)


func _finish_typing() -> void:
	if _typing:
		_typing.kill()
	_text.visible_characters = -1
	_hint.modulate.a = 0.0 if _waiting_choice else 1.0


## Is the view on this thing now?
func shows(thing: Node) -> bool:
	return is_open and _view.on and _view._who == thing


## Where the box begins, from the top of the picture.
func top() -> float:
	return _panel.get_global_rect().position.y if _root.visible else get_viewport().get_visible_rect().size.y


# --------------------------------------------------------------------- look

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -470
	_panel.offset_right = 470
	_panel.offset_top = -210
	_panel.offset_bottom = -36
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.065, 0.06, 0.93)
	sb.border_color = Color(0.78, 0.6, 0.32, 0.9)
	sb.set_border_width_all(2)
	sb.border_width_top = 3
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 14
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 26
	sb.content_margin_bottom = 18
	_panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_panel.add_child(col)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(860, 74)
	_text.add_theme_font_size_override("normal_font_size", 23)
	_text.add_theme_font_override("italics_font", UiTheme.font("italic"))
	_text.add_theme_font_size_override("italics_font_size", 23)
	_text.add_theme_color_override("default_color", Color(0.96, 0.92, 0.84))
	_text.add_theme_constant_override("line_separation", 4)
	col.add_child(_text)

	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 6)
	_choices.visible = false
	col.add_child(_choices)

	_hint = UiTheme.key_hint("{interact}", "continue")
	_hint.theme = UiTheme.get_theme()
	(_hint as HBoxContainer).alignment = BoxContainer.ALIGNMENT_END
	col.add_child(_hint)

	_name_plate = PanelContainer.new()
	var nb := StyleBoxFlat.new()
	nb.bg_color = Color(0.32, 0.12, 0.09, 0.97)
	nb.border_color = Color(0.85, 0.66, 0.36)
	nb.set_border_width_all(2)
	nb.set_corner_radius_all(6)
	nb.content_margin_left = 16
	nb.content_margin_right = 16
	nb.content_margin_top = 4
	nb.content_margin_bottom = 4
	_name_plate.add_theme_stylebox_override("panel", nb)
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 18)
	_name_plate.add_child(_name_label)
	_root.add_child(_name_plate)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_panel.resized.connect(_place_name_plate)
	_panel.item_rect_changed.connect(_place_name_plate)


## With a large interface the picture is fewer points wide than the box likes to be.
func _fit() -> void:
	var half := minf(470.0, _root.get_viewport_rect().size.x * 0.5 - 16.0)
	_text.custom_minimum_size.x = half * 2.0 - 80.0
	_panel.offset_left = -half
	_panel.offset_right = half


func _place_name_plate() -> void:
	_name_plate.position = _panel.get_global_rect().position + Vector2(26, -18)


func _style_choice(b: Button) -> void:
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_constant_override("icon_max_width", 34)      # a small sign, however large the picture
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.16, 0.13, 0.11, 0.9)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 14
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var hover := normal.duplicate()
	hover.bg_color = Color(0.42, 0.24, 0.14, 0.95)
	hover.border_color = Color(0.9, 0.7, 0.4)
	hover.border_width_left = 3
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_color_override("font_color", Color(0.93, 0.88, 0.8))
	b.add_theme_color_override("font_hover_color", Color(1, 0.92, 0.7))
	b.add_theme_color_override("font_focus_color", Color(1, 0.92, 0.7))

extends Node3D
## Character select: pick a class, a name and what the character looks like,
## see it in its homeland (select_stage.gd), then set out. Built in code.
##
## Everything on screen takes focus, so mouse, arrow keys and gamepad all work:
## up/down through the classes picks them, right goes to the looks. Drag or the
## right stick turns the character, the wheel moves closer. Working on hair,
## eyes, skin or beard brings the camera to the face by itself.
##
## The choice goes to GameFlow.begin_new_game(), which saves it in the slot
## (SaveGame.char_name, SaveGame.features). Lily (Apothecary) always keeps her
## own name, look and outfit.

const Stage := preload("res://scripts/ui/select_stage.gd")
const Body := preload("res://scripts/characters/vrm_body.gd")
const NAME_MAX := 18
const LEFT := 344.0
## The page needs this much room; where the interface is set larger than fits, the whole page shrinks to it.
const ROOM := Vector2(1060, 648)
## Offered to the player on top of what townsfolk draw from (VrmBody).
const MORE_EYES := [Color(0.95, 0.3, 0.28), Color(0.3, 0.9, 0.88)]
const MORE_SKIN := [Color(0.95, 0.855, 0.76), Color(0.885, 0.74, 0.605)]
const HEIGHT := Vector2(0.94, 1.05)
## What each class shows before the player touches anything: hair colour and eye
## colour (indexes), and hairstyle for [male, female].
const FIRST_LOOK := {
	"shadow": {"hair": 0, "eyes": 5, "style": [4, 1]},
	"life": {"hair": 4, "eyes": 1, "style": [9, 3]},
	"metal": {"hair": 8, "eyes": 3, "style": [5, 0]},
	"water": {"hair": 11, "eyes": 0, "style": [7, 2]},
	"dragon": {"hair": 16, "eyes": 4, "style": [10, 4]},
}
const NAMES := ["Aldric", "Bram", "Caspian", "Corvin", "Dorian", "Emeric", "Fenn", "Garrick", "Halden", "Isen",
	"Joran", "Kestrel", "Leoric", "Marek", "Orrin", "Percival", "Quill", "Rowan", "Soren", "Thane", "Ulric", "Varek",
	"Wren", "Yorick", "Aria", "Brielle", "Calla", "Delphine", "Elowen", "Freya", "Gwen", "Hespera", "Isolde", "Junia",
	"Kaida", "Liora", "Maeve", "Nyx", "Ondine", "Petra", "Rhea", "Seren", "Thalia", "Una", "Vesna", "Willa", "Ysolde", "Zephyr"]

var _class_index := 0
var _sex := "male"
## What the player chose, kept while they try other classes. Hairstyles are per
## sex: {"male": 3}. Anything missing comes from FIRST_LOOK.
var _picked := {}
var _styles := {}

var _stage: Node3D
var _look: CharacterLook
var _turntable: Node3D
var _cam: Camera3D
var _yaw := 0.0            # added by dragging
var _t := 0.0
var _dragging := false
var _close := 0.0          # 0 whole figure .. 1 face
var _close_goal := 0.0
var _head_y := 1.6
var _dirty := false

var _class_buttons: Array[Button] = []
var _sex_buttons: Dictionary = {}
var _title: Label
var _tagline: Label
var _desc: Label
var _fights: Label
var _born: Label
var _powers: Array[Button] = []
var _shown_power := -1          # the power under the pointer or the focus, explained in place of the class
var _page: Control
var _in_classes := false        # the focus is on a class, and was before this move
var _from_classes := false
var _name: LineEdit
var _dice: Button
var _panel_style: StyleBoxFlat
var _begin: Button
var _back: Button
var _features: VBoxContainer   # hidden for Lily
var _hers: Label               # shown instead
var _style_value: Label
var _beard_value: Label
var _beard_row: Control
var _swatches := {}            # key -> [Button]
var _height: HSlider


func _ready() -> void:
	_class_index = maxi(ClassCatalog.IDS.find(PlayerChoice.class_id), 0)
	_sex = PlayerChoice.sex
	_stage = Stage.new()
	add_child(_stage)
	_turntable = Node3D.new()
	add_child(_turntable)
	_look = CharacterLook.new()
	_look.is_lily = true
	_apply_look()
	_look.rebuilt.connect(_on_rebuilt)
	_turntable.add_child(_look)
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	_build_ui()
	_refresh()
	get_viewport().gui_focus_changed.connect(func(n: Control) -> void:
		_from_classes = _in_classes
		_in_classes = n in _class_buttons)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_class_buttons[_class_index].grab_focus.call_deferred()


# --- the picture ------------------------------------------------------------

func _process(delta: float) -> void:
	if _dirty:
		_dirty = false
		_apply_look()
		_look.rebuild()
	_t += delta
	var stick := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	if absf(stick) > 0.2:
		_yaw += stick * 2.6 * delta
	_close = lerpf(_close, _close_goal, 1.0 - exp(-5.0 * delta))
	# stands three-quarters to us and sways a little, so the cloak shows
	_turntable.rotation.y = _yaw + lerpf(0.42 + sin(_t * 0.45) * 0.28, 0.28 + sin(_t * 0.45) * 0.1, _close)
	var eye := Vector3(0.0, 1.3, -4.75).lerp(Vector3(0.0, _head_y + 0.04, -1.65), _close)
	var at := Vector3(0.0, 0.9, 0.0).lerp(Vector3(0.0, _head_y + 0.03, 0.0), _close)
	_cam.fov = 34.0
	_cam.look_at_from_position(eye, at)
	_stage.closeness = _close


func _on_rebuilt() -> void:
	var head := _look.get_slot("head")
	if head:
		_head_y = (_look.position.y + (_look._xf[head] as Transform3D).origin.y * _look.scale.y) + 0.1


# --- layout -----------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_page)
	# Dusk down the left side, so the words hold over a bright sky or snow.
	var dusk := TextureRect.new()
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	ramp.colors = PackedColorArray([Color(TitleTheme.INK, 0.84), Color(TitleTheme.INK, 0.66), Color(TitleTheme.INK, 0.0)])
	var shade := GradientTexture2D.new()
	shade.gradient = ramp
	shade.width = 128
	shade.height = 4
	dusk.texture = shade
	dusk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dusk.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	dusk.offset_right = LEFT + 156.0
	dusk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(dusk)
	var page := MarginContainer.new()
	page.theme = TitleTheme.get_theme()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		page.add_theme_constant_override("margin_" + side, 32)
	page.add_theme_constant_override("margin_top", 22)
	page.add_theme_constant_override("margin_bottom", 20)
	_page.add_child(page)
	var cols := HBoxContainer.new()
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(cols)
	_build_classes(cols)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_child(gap)
	_build_looks(cols)


func _fit() -> void:
	UiTheme.fit(_page, ROOM)


## Left: the classes, and the chosen one in words.
func _build_classes(parent: Control) -> void:
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = LEFT
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_theme_constant_override("separation", 4)
	parent.add_child(left)
	var heading := Label.new()
	heading.theme_type_variation = &"HeadingLabel"
	heading.text = "Who are you?"
	heading.add_theme_font_size_override("font_size", 26)
	left.add_child(heading)
	var group := ButtonGroup.new()
	for i in ClassCatalog.IDS.size():
		var info := ClassCatalog.get_info(ClassCatalog.IDS[i])
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.text = info.name
		b.custom_minimum_size = Vector2(268, 31)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", TitleTheme.font("heading"))
		b.add_theme_font_size_override("font_size", 18)
		_style_class_button(b, info.accent)
		var el := Label.new()
		el.text = info.element
		el.add_theme_font_override("font", TitleTheme.font("italic"))
		el.add_theme_font_size_override("font_size", 16)
		el.add_theme_color_override("font_color", (info.accent as Color).lerp(TitleTheme.IVORY, 0.25))
		el.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		el.offset_right = -14
		el.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(el)
		b.pressed.connect(func() -> void:
			_select_class(i)
			b.grab_focus())
		b.focus_entered.connect(_on_class_focus.bind(i))
		left.add_child(b)
		_class_buttons.append(b)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(spacer)
	_title = _words(left, "heading", 30, TitleTheme.IVORY)
	_tagline = _words(left, "italic", 19, TitleTheme.GOLD_BRIGHT)
	var told := VBoxContainer.new()      # keeps its height, so nothing below moves when a power is explained here
	told.custom_minimum_size.y = 128
	told.mouse_filter = Control.MOUSE_FILTER_IGNORE
	told.add_theme_constant_override("separation", 1)
	left.add_child(told)
	_desc = _words(told, "body", 16, TitleTheme.IVORY_DIM)
	_fights = _words(told, "body", 16, TitleTheme.IVORY)
	_born = _words(told, "body", 15, TitleTheme.GOLD_BRIGHT)
	for l: Label in [_desc, _fights, _born]:
		l.add_theme_constant_override("line_spacing", -3)
	for i in 3:
		_powers.append(_power(left, i))
	for i in _class_buttons.size():
		_class_buttons[i].focus_neighbor_right = _class_buttons[i].get_path_to(_powers[0])
	_class_buttons[-1].focus_neighbor_bottom = _class_buttons[-1].get_path_to(_powers[0])


## One of the three powers: its sign from the skill tree, its name, a few words, and the level it opens at.
func _power(parent: Control, i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(LEFT, 41)
	b.focus_mode = Control.FOCUS_ALL
	var plain := StyleBoxFlat.new()
	plain.bg_color = Color(TitleTheme.INK, 0.5)
	plain.set_corner_radius_all(3)
	var lit := plain.duplicate()
	lit.bg_color = Color(TitleTheme.MIDNIGHT, 0.85)
	for s in ["normal", "pressed"]:
		b.add_theme_stylebox_override(s, plain)
	b.add_theme_stylebox_override("hover", lit)
	var sign_ := Control.new()
	sign_.name = "Sign"
	sign_.position = Vector2(4, 3)
	sign_.size = Vector2(36, 36)
	sign_.draw.connect(func() -> void:
		var accent: Color = ClassCatalog.get_info(_class_id()).accent
		sign_.draw_circle(Vector2(18, 18), 17.0, Color(accent.r * 0.2, accent.g * 0.2, accent.b * 0.2, 0.95))
		sign_.draw_arc(Vector2(18, 18), 17.0, 0.0, TAU, 40, Color(accent, 0.8), 1.5, true)
		SkillGlyph.draw(sign_, Vector2(18, 18), 11.0, String(ClassCatalog.powers(_class_id())[i].id), accent.lerp(Color.WHITE, 0.45)))
	b.add_child(sign_)
	var made := {}
	for part: Array in [["Name", "heading", 15, TitleTheme.IVORY, 1.0, 20.0], ["Short", "body", 15, TitleTheme.IVORY_DIM, 19.0, 40.0]]:
		var l := _words(b, part[1], part[2], part[3])
		l.name = part[0]
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.position = Vector2(50, part[4])
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		made[part[0]] = l
	var level := _words(b, "italic", 15, TitleTheme.GOLD)
	level.name = "Level"
	level.autowrap_mode = TextServer.AUTOWRAP_OFF
	level.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	level.offset_right = -10
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sign_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	b.focus_entered.connect(_explain.bind(i))
	b.mouse_entered.connect(_explain.bind(i))
	b.pressed.connect(_explain.bind(i))
	for s: Signal in [b.focus_exited, b.mouse_exited]:
		s.connect(func() -> void: _explain(_powers.find(get_viewport().gui_get_focus_owner())))
	return b


## A power in full, where the class was told; -1: the class again.
func _explain(i: int) -> void:
	_shown_power = i
	var info := ClassCatalog.get_info(_class_id())
	if i < 0:
		_desc.text = info.description
		_fights.text = info.fights
		_desc.add_theme_color_override("font_color", TitleTheme.IVORY_DIM)
		_born.text = "Born with: " + ClassCatalog.born_with(_class_id()) + "."
		return
	_look_at_face(false)
	var n: Dictionary = ClassCatalog.powers(_class_id())[i]
	_desc.text = n.name
	_desc.add_theme_color_override("font_color", TitleTheme.GOLD_BRIGHT)
	_fights.text = RegEx.create_from_string("(\\d) (m|s)\\b").sub(n.text, "$1\u00a0$2", true)      # a number keeps its unit
	_born.text = "Yours to learn from level %d." % ClassSkillTrees.ROW_LEVEL[n.row]


## Right: name, body and features, and the way on.
func _build_looks(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 322
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(TitleTheme.INK, 0.84)
	_panel_style.set_corner_radius_all(3)
	_panel_style.set_border_width_all(1)
	_panel_style.shadow_color = Color(0, 0, 0, 0.4)
	_panel_style.shadow_size = 16
	_panel_style.content_margin_left = 22
	_panel_style.content_margin_right = 22
	_panel_style.content_margin_top = 11
	_panel_style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", _panel_style)
	parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)

	_section(v, "Name")
	var row := _row(v)
	_name = LineEdit.new()
	_name.max_length = NAME_MAX
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.custom_minimum_size.y = 38
	_name.add_theme_font_size_override("font_size", 20)
	_name.add_theme_color_override("font_color", TitleTheme.IVORY)
	_name.add_theme_color_override("font_uneditable_color", TitleTheme.IVORY_DIM)
	_name.add_theme_color_override("font_placeholder_color", Color(TitleTheme.MUTED, 0.9))
	_name.add_theme_color_override("caret_color", TitleTheme.GOLD_BRIGHT)
	var box := TitleTheme._box(Color(0, 0, 0, 0.35), Color(TitleTheme.GOLD, 0.45))
	box.content_margin_left = 12
	_name.add_theme_stylebox_override("normal", box)
	_name.add_theme_stylebox_override("read_only", box)
	var lit := TitleTheme._box(Color(0, 0, 0, 0), TitleTheme.GOLD_BRIGHT)
	_name.add_theme_stylebox_override("focus", lit)
	_name.text_submitted.connect(func(_s: String) -> void: _begin.grab_focus())
	row.add_child(_name)
	_dice = _small(row, "Suggest", func() -> void:
		var was := _name.text
		while _name.text == was:
			_name.text = NAMES.pick_random())

	_section(v, "Body")
	row = _row(v)
	var sex_group := ButtonGroup.new()
	for s: String in ClassCatalog.SEXES:
		var b := _small(row, s.capitalize(), _select_sex.bind(s))
		b.toggle_mode = true
		b.button_group = sex_group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_entered.connect(_look_at_face.bind(false))
		_sex_buttons[s] = b

	_features = VBoxContainer.new()
	_features.add_theme_constant_override("separation", 3)
	v.add_child(_features)
	_style_value = _stepper(_features, "Hair", _step_style)
	_swatch_row(_features, "hair_color", Body.HAIR, 10)
	_beard_value = _stepper(_features, "Beard", _step_beard)
	_beard_row = _beard_value.get_parent()
	_section(_features, "Eyes")
	_swatch_row(_features, "eye_color", Body.EYES + MORE_EYES, 10)
	_section(_features, "Skin")
	_swatch_row(_features, "skin", _skins(), 10)
	var tall := _row(_features)
	var tl := _section(tall, "Height")
	tl.custom_minimum_size.x = 74
	_height = HSlider.new()
	_height.min_value = HEIGHT.x
	_height.max_value = HEIGHT.y
	_height.step = 0.01
	_height.value = 1.0
	_height.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_height.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_height.value_changed.connect(_on_height)
	_height.focus_entered.connect(_look_at_face.bind(false))
	tall.add_child(_height)
	var mix := _small(_features, "Surprise me", _randomize)
	mix.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_hers = _words(v, "italic", 18, TitleTheme.IVORY_DIM)
	_hers.text = "Lily is her own person: her name, her face and her dress are hers alone."

	var keep := _words(v, "italic", 15, TitleTheme.IVORY_DIM)
	keep.add_theme_constant_override("line_spacing", -4)
	keep.text = "You stay who you choose for this whole journey. Another journey can be somebody else."
	v.add_child(HSeparator.new())
	_begin = Button.new()
	_begin.custom_minimum_size.y = 46
	_begin.add_theme_font_override("font", TitleTheme.font("heading"))
	_begin.add_theme_font_size_override("font_size", 20)
	_begin.pressed.connect(_start_game)
	_begin.focus_entered.connect(_look_at_face.bind(false))
	v.add_child(_begin)
	_back = _small(v, "Back", func() -> void: GameFlow.to_title(get_tree()))


# --- pieces -----------------------------------------------------------------

func _words(parent: Control, kind: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", TitleTheme.font(kind))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("outline_size", 5)
	parent.add_child(l)
	return l


func _section(parent: Control, text: String) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"SectionLabel"
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	parent.add_child(l)
	return l


func _row(parent: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	return h


func _small(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 34
	b.add_theme_font_size_override("font_size", 17)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBoxFlat = TitleTheme.get_theme().get_stylebox(s, "Button").duplicate()
		box.content_margin_left = 12
		box.content_margin_right = 12
		box.content_margin_top = 3
		box.content_margin_bottom = 3
		b.add_theme_stylebox_override(s, box)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## "Hair   <  Swept back  >". Returns the label in the middle.
func _stepper(parent: Control, title: String, step: Callable) -> Label:
	var row := _row(parent)
	var t := _section(row, title)
	t.custom_minimum_size.x = 60
	var less := _small(row, "‹", step.bind(-1))
	var l := Label.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 18)
	row.add_child(l)
	var more := _small(row, "›", step.bind(1))
	for b in [less, more]:
		b.custom_minimum_size.x = 34
		b.focus_entered.connect(_look_at_face.bind(true))
	return l


## Every tone on offer, light to dark, down to the deepest one people have.
func _skins() -> Array:
	var out := []
	for c: Color in Body.SKIN + MORE_SKIN:
		c = Body.limit_skin(c)
		if not c in out:
			out.append(c)
	out.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() > b.get_luminance())
	return out


func _swatch_row(parent: Control, key: String, colors: Array, per_row: int) -> void:
	var grid := GridContainer.new()
	grid.columns = per_row
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	parent.add_child(grid)
	var group := ButtonGroup.new()
	var made: Array[Button] = []
	for c: Color in colors:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(24, 22)
		# skin is a tint over a light texture: show about what comes out
		var shown := c * Color(1.0, 0.86, 0.78) if key == "skin" else c
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			var s := StyleBoxFlat.new()
			s.bg_color = shown
			s.set_corner_radius_all(3)
			var on: bool = state in ["pressed", "hover_pressed"]
			s.set_border_width_all(2 if state != "normal" else 1)
			s.border_color = TitleTheme.GOLD_BRIGHT if on else (TitleTheme.IVORY if state != "normal" else Color(0, 0, 0, 0.6))
			if state == "focus":
				s.draw_center = false
				s.set_expand_margin_all(2)
			b.add_theme_stylebox_override(state, s)
		b.pressed.connect(func() -> void:
			_picked[key] = c
			_look_at_face(true)
			_changed())
		b.focus_entered.connect(_look_at_face.bind(true))
		grid.add_child(b)
		made.append(b)
	_swatches[key] = [made, colors]


func _style_class_button(b: Button, accent: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(TitleTheme.INK, 0.55)
	normal.set_corner_radius_all(2)
	normal.border_width_left = 3
	normal.border_color = Color(accent, 0.55)
	normal.content_margin_left = 16
	var hover := normal.duplicate()
	hover.bg_color = Color(TitleTheme.MIDNIGHT, 0.8)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.28, 0.9)
	pressed.border_color = accent
	pressed.set_border_width_all(1)
	pressed.border_width_left = 6
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)


# --- choices ----------------------------------------------------------------

func _class_id() -> String:
	return ClassCatalog.IDS[_class_index]


func _is_lily() -> bool:
	return ClassCatalog.get_info(_class_id()).has("vrm")


## The full set of features for this class and body: what was picked, over
## FIRST_LOOK. This is what gets saved. Empty for Lily.
func features() -> Dictionary:
	if _is_lily():
		return {}
	var first: Dictionary = FIRST_LOOK.get(_class_id(), FIRST_LOOK["shadow"])
	var out := {
		"hair_style": _styles.get(_sex, first.style[0 if _sex == "male" else 1]),
		"hair_color": Body.HAIR[first.hair], "eye_color": Body.EYES[first.eyes], "skin": Body.SKIN[1],
		"height": 1.0,
	}
	if _sex == "male":
		out["beard"] = 0
	for k: String in _picked:
		if k != "beard" or _sex == "male":
			out[k] = _picked[k]
	return out


## Coming back from the looks or the powers by keys or pad never changes who you are: only moves among the classes do, or a click.
func _on_class_focus(i: int) -> void:
	if _from_classes or i == _class_index or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_select_class(i)
	else:
		_class_buttons[_class_index].grab_focus.call_deferred()


func _select_class(i: int) -> void:
	i = wrapi(i, 0, ClassCatalog.IDS.size())
	if i == _class_index and _title.text != "":
		_look_at_face(false)
		return
	_class_index = i
	_look_at_face(false)
	_refresh()


func _select_sex(s: String) -> void:
	_sex = s
	_look_at_face(false)
	_refresh()


func _step_style(by: int) -> void:
	_styles[_sex] = wrapi(int(features().hair_style) + by, 0, Body.HAIR_STYLES[_sex].size())
	_look_at_face(true)
	_changed()


func _step_beard(by: int) -> void:
	_picked["beard"] = wrapi(int(features().beard) + by, 0, Body.BEARDS.size())
	_look_at_face(true)
	_changed()


func _on_height(value: float) -> void:
	_picked["height"] = value
	_look.scale = Vector3.ONE * value * float(_look._d.get("size", 1.0))   # as VrmBody.vary does
	_on_rebuilt()


func _randomize() -> void:
	_styles[_sex] = randi() % int(Body.HAIR_STYLES[_sex].size())
	for k: String in _swatches:
		_picked[k] = (_swatches[k][1] as Array).pick_random()
	_picked["beard"] = randi_range(1, Body.BEARDS.size() - 1) if randf() < 0.5 else 0
	_picked["height"] = snappedf(randf_range(HEIGHT.x, HEIGHT.y), 0.01)
	_look_at_face(true)
	_changed()


func _look_at_face(on: bool) -> void:
	_close_goal = 1.0 if on else 0.0
	if on:
		_yaw = wrapf(_yaw, -PI, PI) * (1.0 if absf(wrapf(_yaw, -PI, PI)) < 0.9 else 0.0)


## Something about the look changed: show it (once per frame at most).
func _changed() -> void:
	_dirty = true
	_show_choices()


func _apply_look() -> void:
	_look.class_id = _class_id()
	_look.sex = _sex
	_look.features = features()
	_look._dirty = false   # rebuild() is called here, not by the setters


func _refresh() -> void:
	var info := ClassCatalog.get_info(_class_id())
	var only: String = info.get("only_sex", "")
	if only != "":
		_sex = only   # Apothecary is Lily: one body only
	for k: String in _sex_buttons:
		(_sex_buttons[k] as Button).disabled = only != "" and k != only
	_class_buttons[_class_index].button_pressed = true
	_sex_buttons[_sex].button_pressed = true
	_title.text = info.name
	_title.add_theme_color_override("font_color", (info.accent as Color).lerp(Color.WHITE, 0.55))
	_tagline.text = info.tagline
	_explain(-1)
	var powers := ClassCatalog.powers(_class_id())
	for i in _powers.size():
		var b := _powers[i]
		b.get_node("Name").text = powers[i].name
		b.get_node("Short").text = ClassCatalog.IN_SHORT[powers[i].id]
		b.get_node("Level").text = "level %d" % ClassSkillTrees.ROW_LEVEL[powers[i].row]
		b.get_node("Sign").queue_redraw()
		b.focus_neighbor_left = b.get_path_to(_class_buttons[_class_index])
		b.focus_neighbor_right = b.get_path_to(_begin)
	_powers[0].focus_neighbor_top = _powers[0].get_path_to(_class_buttons[_class_index])
	_powers[-1].focus_neighbor_bottom = NodePath(".")
	for b: Button in [_begin, _back]:
		b.focus_neighbor_left = b.get_path_to(_powers[-1])
	_back.focus_neighbor_bottom = NodePath(".")
	_panel_style.border_color = Color(info.accent, 0.6)
	var lily := _is_lily()
	if lily and _name.editable:
		_name.set_meta("typed", _name.text)
		_name.text = info.names.female
	elif not lily and not _name.editable:
		_name.text = _name.get_meta("typed", "")
	_name.editable = not lily
	_name.focus_mode = Control.FOCUS_NONE if lily else Control.FOCUS_ALL
	_dice.disabled = lily
	_name.placeholder_text = "Choose a name"
	_features.visible = not lily
	_hers.visible = lily
	_begin.text = "Go Home" if ClassCatalog.starts_in_town(_class_id()) else "Begin the Climb"
	_stage.set_accent(info.accent)
	_stage.show_class(_class_id())
	_changed()


func _show_choices() -> void:
	if _is_lily():
		return
	var f := features()
	_style_value.text = Body.HAIR_NAMES[_sex][f.hair_style]
	_beard_row.visible = _sex == "male"
	if _sex == "male":
		_beard_value.text = Body.BEARD_NAMES[f.beard]
	for k: String in _swatches:
		var at := (_swatches[k][1] as Array).find(f[k])
		if at >= 0:
			_swatches[k][0][at].button_pressed = true
	_height.set_value_no_signal(f.height)


func _start_game() -> void:
	# Starts the save and goes on to the intro (or the outpost). See GameFlow.
	_begin.disabled = true
	GameFlow.begin_new_game(get_tree(), _class_id(), _sex, _name.text, features())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_dragging = event.pressed
				if event.pressed:   # a click on the picture is done typing
					_name.release_focus()
			MOUSE_BUTTON_WHEEL_UP:
				_close_goal = minf(_close_goal + 0.2, 1.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				_close_goal = maxf(_close_goal - 0.2, 0.0)
	elif event is InputEventMouseMotion and _dragging:
		_yaw += event.relative.x * 0.01
	elif event.is_action_pressed("ui_cancel"):
		GameFlow.to_title(get_tree())

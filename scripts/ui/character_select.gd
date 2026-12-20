extends Node3D
## Character select: pick one of five classes and male or female, see it on
## a turntable, then enter the outpost. Built in code so other threads can
## restyle it without fighting a big .tscn.
##
## Keys: Left/Right (A/D) class, Up/Down (W/S) or Tab body, Enter to begin,
## drag with the mouse to turn the preview.

const GAME_SCENE := "res://scenes/main.tscn"

var _class_index := 0
var _sex := "male"
var _look: CharacterLook
var _turntable: Node3D
var _spin := 0.0
var _dragging := false
var _rim_light: OmniLight3D

var _class_buttons: Array[Button] = []
var _sex_buttons: Dictionary = {}
var _title: Label
var _element: Label
var _tagline: Label
var _desc: Label
var _cloak_title: Label
var _cloak_desc: Label
var _panel_style: StyleBoxFlat
var _begin: Button


func _ready() -> void:
	_class_index = maxi(ClassCatalog.IDS.find(PlayerChoice.class_id), 0)
	_sex = PlayerChoice.sex
	_build_stage()
	_build_ui()
	_refresh()


# --- 3D stage ---------------------------------------------------------------

func _build_stage() -> void:
	var env := WorldEnvironment.new()
	var e: Environment
	if ResourceLoader.exists("res://art/lighting/env_golden_hour.tres"):
		e = (ArtStyle.environment("golden_hour") as Environment).duplicate()
	else:
		e = Environment.new()
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.08, 0.07, 0.1)
	e.glow_enabled = true
	e.glow_intensity = 0.7
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 160, 0)
	sun.light_energy = 1.3
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.shadow_enabled = true
	add_child(sun)
	_rim_light = OmniLight3D.new()
	_rim_light.position = Vector3(0.6, 1.9, 1.6)
	_rim_light.omni_range = 5.0
	_rim_light.light_energy = 2.5
	add_child(_rim_light)

	# A round stone plinth to stand on.
	var plinth := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.85
	cyl.bottom_radius = 0.95
	cyl.height = 0.2
	plinth.mesh = cyl
	plinth.position.y = -0.1
	plinth.material_override = load("res://art/materials/stone_wall.tres") \
			if ResourceLoader.exists("res://art/materials/stone_wall.tres") else null
	add_child(plinth)
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_mesh.mesh = pm
	floor_mesh.position.y = -0.2
	floor_mesh.material_override = load("res://art/materials/ground_grass.tres") \
			if ResourceLoader.exists("res://art/materials/ground_grass.tres") else null
	add_child(floor_mesh)

	_turntable = Node3D.new()
	_turntable.rotation.y = 0.5  # three-quarter view of the front
	add_child(_turntable)
	_look = CharacterLook.new()
	_turntable.add_child(_look)

	var cam := Camera3D.new()
	cam.fov = 38
	add_child(cam)
	cam.look_at_from_position(Vector3(-0.55, 1.35, -4.2), Vector3(-0.55, 0.95, 0))
	cam.current = true


func _process(delta: float) -> void:
	if not _dragging:
		_spin = lerpf(_spin, 0.25, 1.0 - exp(-2.0 * delta))
	_turntable.rotation.y += _spin * delta


# --- UI ---------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var rootc := Control.new()
	rootc.set_anchors_preset(Control.PRESET_FULL_RECT)
	rootc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rootc)

	var heading := Label.new()
	heading.text = "CHOOSE YOUR FORM"
	heading.add_theme_font_size_override("font_size", 34)
	heading.add_theme_color_override("font_color", Color(0.96, 0.9, 0.75))
	heading.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.12))
	heading.add_theme_constant_override("outline_size", 8)
	heading.set_anchors_preset(Control.PRESET_CENTER_TOP)
	heading.position = Vector2(-200, 24)
	heading.size = Vector2(400, 50)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rootc.add_child(heading)

	# Left: the five classes.
	var left := VBoxContainer.new()
	left.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	left.position = Vector2(36, -250)
	left.size = Vector2(250, 500)
	left.add_theme_constant_override("separation", 10)
	rootc.add_child(left)
	var group := ButtonGroup.new()
	for i in ClassCatalog.IDS.size():
		var info := ClassCatalog.get_info(ClassCatalog.IDS[i])
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.text = "%s\n%s" % [info.name, info.element.to_upper()]
		b.custom_minimum_size = Vector2(250, 66)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 20)
		_style_button(b, info.accent)
		b.pressed.connect(_select_class.bind(i))
		left.add_child(b)
		_class_buttons.append(b)

	# Right: details, body choice and begin.
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	panel.position = Vector2(-416, -260)
	panel.size = Vector2(380, 520)
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.07, 0.06, 0.1, 0.82)
	_panel_style.set_corner_radius_all(14)
	_panel_style.set_border_width_all(2)
	_panel_style.content_margin_left = 24
	_panel_style.content_margin_right = 24
	_panel_style.content_margin_top = 20
	_panel_style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", _panel_style)
	rootc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	_title = _label(v, 36, Color(0.97, 0.94, 0.86))
	_element = _label(v, 16, Color(1, 1, 1))
	_tagline = _label(v, 18, Color(0.85, 0.82, 0.76))
	_tagline.add_theme_constant_override("line_spacing", 2)
	_desc = _label(v, 16, Color(0.8, 0.79, 0.76))
	v.add_child(HSeparator.new())
	_cloak_title = _label(v, 20, Color(0.97, 0.88, 0.62))
	_cloak_desc = _label(v, 15, Color(0.78, 0.76, 0.72))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	var body_label := _label(v, 14, Color(0.7, 0.68, 0.64))
	body_label.text = "BODY"
	var sex_row := HBoxContainer.new()
	sex_row.add_theme_constant_override("separation", 8)
	v.add_child(sex_row)
	var sex_group := ButtonGroup.new()
	for s in ClassCatalog.SEXES:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = sex_group
		b.text = s.capitalize()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 44
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_select_sex.bind(s))
		sex_row.add_child(b)
		_sex_buttons[s] = b

	_begin = Button.new()
	_begin.text = "Enter the Outpost"
	_begin.custom_minimum_size.y = 56
	_begin.add_theme_font_size_override("font_size", 22)
	_begin.pressed.connect(_start_game)
	v.add_child(_begin)

	var hint := Label.new()
	hint.text = "←/→ class    ↑/↓ body    drag to turn    Enter to begin"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85, 0.8))
	hint.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.12))
	hint.add_theme_constant_override("outline_size", 6)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.position = Vector2(-300, -44)
	hint.size = Vector2(600, 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rootc.add_child(hint)


func _label(parent: Control, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _style_button(b: Button, accent: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.07, 0.06, 0.1, 0.75)
	normal.set_corner_radius_all(10)
	normal.border_width_left = 5
	normal.border_color = accent.darkened(0.35)
	normal.content_margin_left = 18
	var hover := normal.duplicate()
	hover.bg_color = Color(0.12, 0.1, 0.16, 0.85)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(accent.r * 0.3, accent.g * 0.3, accent.b * 0.3, 0.92)
	pressed.border_color = accent
	pressed.set_border_width_all(2)
	pressed.border_width_left = 8
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_color", Color(0.85, 0.83, 0.8))


# --- state ------------------------------------------------------------------

func _select_class(i: int) -> void:
	_class_index = wrapi(i, 0, ClassCatalog.IDS.size())
	_refresh()


func _select_sex(s: String) -> void:
	_sex = s
	_refresh()


func _refresh() -> void:
	var id: String = ClassCatalog.IDS[_class_index]
	var info := ClassCatalog.get_info(id)
	var only: String = info.get("only_sex", "")
	if only != "":
		_sex = only   # Apothecary is Lily: one body only
	for k: String in _sex_buttons:
		(_sex_buttons[k] as Button).disabled = only != "" and k != only
	_look.is_lily = true
	_look.class_id = id
	_look.sex = _sex
	_class_buttons[_class_index].button_pressed = true
	_sex_buttons[_sex].button_pressed = true
	var who: String = info.get("names", {}).get(_sex, "")
	_title.text = "%s, the %s" % [who, info.name] if who != "" else info.name
	_element.text = "%s CLASS" % String(info.element).to_upper()
	_element.add_theme_color_override("font_color", info.accent)
	_tagline.text = info.tagline
	_desc.text = info.description
	_cloak_title.text = "Starter cloak: %s" % info.cloak_name
	_cloak_desc.text = info.cloak_description
	_panel_style.border_color = Color(info.accent, 0.7)
	_rim_light.light_color = info.accent


func _start_game() -> void:
	PlayerChoice.class_id = ClassCatalog.IDS[_class_index]
	PlayerChoice.sex = _sex
	PlayerChoice.chosen = true
	# Starts the save and goes on to the intro (or the outpost). See GameFlow.
	GameFlow.begin_new_game(get_tree(), PlayerChoice.class_id, _sex)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if _dragging:
			_spin = 0.0
	elif event is InputEventMouseMotion and _dragging:
		_turntable.rotation.y += event.relative.x * 0.01
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_LEFT, KEY_A:
				_select_class(_class_index - 1)
			KEY_RIGHT, KEY_D:
				_select_class(_class_index + 1)
			KEY_UP, KEY_DOWN, KEY_W, KEY_S, KEY_TAB:
				_select_sex("female" if _sex == "male" else "male")
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_start_game()
			KEY_ESCAPE:
				GameFlow.to_title(get_tree())

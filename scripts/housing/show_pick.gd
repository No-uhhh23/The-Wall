extends CanvasLayer
## What shall hang on this board, or stand on this stand or plinth? What fits in the bag as a short list, and the chosen
## thing up close on the very spot it goes to. Drag to look from the side, the wheel (or the right stick) goes closer.
##   var id: StringName = await pick.ask("weapons", place, ids, standing_there)      # &"" = nothing

signal chosen(id: StringName)

const Rooms := preload("res://scripts/housing/manor_rooms.gd")
const Dress := preload("res://scripts/housing/manor_dress.gd")
const WORDS := {      # heading, button
	"weapons": ["HANG UP A WEAPON", "Hang it here"],
	"armor": ["PUT UP A PIECE", "Put it here"],
	"relics": ["PUT ONE ON SHOW", "Put it here"],
}
const VIEW := {"weapons": [1.62, 2.16], "armor": [1.05, 2.15], "relics": [1.22, 1.15]}      # the middle of the picture over the floor, its height (m): all of the spot
const LEAST := {"weapons": 1.5, "armor": 1.05, "relics": 1.15}      # a small thing is seen from nearer by: a picture this high at least
const FOV := 26.0
const SIDE := 1.0            # how far round one may look (radians)
const PIXELS := 1500.0       # the picture is never drawn larger than this either way

var is_open := false         # for the menus ("modal_ui")
var _kind := ""
var _place := 0
var _ids: Array = []
var _there: Array = []
var _at := -1
var _mouse := Input.MOUSE_MODE_CAPTURED
var _controller: Node
var _list: VBoxContainer
var _name: Label
var _sort: Label
var _words: Label
var _stats: GridContainer
var _picture: TextureRect
var _no: Button
var _view: SubViewport
var _cam: Camera3D
var _things := {}            # id -> Node3D on the spot
var _body: CharacterLook
var _due := 0                # frames until the chosen thing is built: running down the list doesn't wait for each
var _turn := Vector2.ZERO
var _aim := Vector2(0.16, 0.05)
var _frame := Vector2.ZERO    # middle and height of the picture now
var _frame_aim := Vector2.ZERO
var _near := 1.0
var _near_aim := 1.0


func _init() -> void:
	layer = 52
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_ui")


func ask(kind: String, place: int, ids: Array, there := []) -> StringName:
	_kind = kind
	_place = place
	_ids = ids
	_there = there
	is_open = true
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hold(true)
	_build()
	_stage()
	_picture.resized.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	UiSfx.play("open")
	(_list.get_child(0) as Button).grab_focus()
	_select(0)
	return await chosen


func close() -> void:
	_done(&"")


func _done(id: StringName) -> void:
	if not is_open:
		return
	_free()
	UiSfx.play("close" if id == &"" else "equip")
	chosen.emit(id)


func _free() -> void:
	is_open = false
	_hold(false)
	Input.mouse_mode = _mouse
	ShopMenu.closed_frame = Engine.get_process_frames()      # the menu stays shut this frame
	Controls.spend()


func _exit_tree() -> void:
	if is_open:
		_free()


func _hold(on: bool) -> void:
	if on:
		var scene := get_tree().current_scene
		_controller = scene.find_child("PlayerController", true, false) if scene else null
	if not is_instance_valid(_controller):
		return
	_controller.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	var who := _controller.get_parent()
	if on and "move_intent" in who:
		who.move_intent = Vector3.ZERO
		who.wants_sprint = false


func _input(event: InputEvent) -> void:
	if is_open and (Controls.leaves(event) or (event.is_pressed() and not event.is_echo() and event is InputEventKey and event.is_action("interact"))):
		get_viewport().set_input_as_handled()
		close()
	elif is_open and event.is_action_pressed("ui_accept") and get_viewport().gui_get_focus_owner() in _list.get_children():
		get_viewport().set_input_as_handled()
		_done(_ids[_at])


func _process(delta: float) -> void:
	if not is_open:
		return
	if _due > 0:
		_due -= 1
		if _due == 0:
			_put_there(_ids[_at])
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if absf(stick.x) > 0.2:
		_aim.x = clampf(_aim.x + stick.x * delta * 1.4, -SIDE, SIDE)
	if absf(stick.y) > 0.2:
		_near_aim = clampf(_near_aim + stick.y * delta, 0.4, 1.0)
	var k := 1.0 - exp(-9.0 * delta)
	_turn = _turn.lerp(_aim, k)
	_near = lerpf(_near, _near_aim, k)
	_frame = _frame.lerp(_frame_aim, k)
	_look()


func _look() -> void:
	var mid := Vector3(0, _frame.x, 0.08)
	var far: float = _frame.y * 0.5 / tan(deg_to_rad(FOV) * 0.5) * _near
	_cam.look_at_from_position(mid + Basis(Vector3.UP, _turn.x) * Basis(Vector3.RIGHT, -_turn.y) * Vector3(0, 0, far), mid)


func _on_picture(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_aim = Vector2(clampf(_aim.x - event.relative.x * 0.006, -SIDE, SIDE), clampf(_aim.y + event.relative.y * 0.004, -0.25, 0.6))
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_near_aim = clampf(_near_aim * (0.88 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.14), 0.4, 1.0)
		_picture.accept_event()


# ---------------------------------------------------------------- what is chosen

func _select(i: int) -> void:
	if i == _at:
		return
	_at = i
	for b: Button in _list.get_children():
		b.set_pressed_no_signal(b.get_index() == i)
	var it := PlayerData.item(_ids[i])
	_name.text = it.name
	_name.add_theme_color_override("font_color", UiTheme.rarity_color(it.get("rarity", "common")).lerp(UiTheme.C.ivory, 0.25))
	_sort.text = _line(it)
	_words.text = it.get("description", "")
	for c in _stats.get_children():
		_stats.remove_child(c)
		c.queue_free()
	var stats: Dictionary = it.get("stats", {})
	for key: String in stats:
		if not (stats[key] is float or stats[key] is int) or is_zero_approx(stats[key]):
			continue
		_stats.add_child(UiTheme.label(PlayerData.STAT_NAMES.get(key, key.capitalize()), "Caption"))
		_stats.add_child(UiTheme.label(ShopMenu.InventoryTab._fmt(key, stats[key]), "StatValue"))
	_due = 1 if _things.has(_ids[i]) else 3


static func _line(it: Dictionary) -> String:
	var words: Array[String] = [str(it.get("rarity", "common")).capitalize()]
	var sort := str(it.get("weapon_type", ""))
	if sort == "":
		sort = str(it.get("slot", ""))
	if sort != "":
		words.append(sort.replace("_", " ").capitalize())
	if it.get("two_handed", false):
		words.append("Two hands")
	return "  ·  ".join(words)


func _put_there(id: StringName) -> void:
	if not _things.has(id):
		var on := Node3D.new()
		_view.add_child(on)
		if _kind == "armor" and _body == null:
			var fitting := Node3D.new()
			_view.add_child(fitting)
			_body = Rooms._body(fitting)
		for n: Node3D in Rooms._things(_kind, _there + [String(id)], _body):
			on.add_child(n)
		_things[id] = on
	for other: StringName in _things:
		_things[other].visible = other == id
	_frame_aim = Vector2(VIEW[_kind][0], VIEW[_kind][1])
	var box := ItemVisuals.bounds(_things[id])
	var tall := maxf(maxf(box.size.y, box.size.x * 1.1) * 1.3, LEAST[_kind])
	if tall < _frame_aim.y:
		_frame_aim = Vector2(box.get_center().y, tall)


# ---------------------------------------------------------------- the spot, as it is in the room

func _stage() -> void:
	var tm := TownMesh.new()
	var look: Array = Rooms.LOOK[_kind]
	var back: float = -Rooms.SPACING[_kind][1]      # the wall, seen from where the thing stands
	tm.box(Vector3(0, 1.9, back - 0.1), Vector3(9, 3.8, 0.2), look[0], Vector3.ZERO, false)
	tm.box(Vector3(0, 0.09, back + 0.02), Vector3(9, 0.18, 0.05), look[1], Vector3.ZERO, false)
	tm.box(Vector3(0, -0.05, back + 2.2), Vector3(9, 0.1, 4.4), look[2], Vector3.ZERO, false)
	match _kind:
		"weapons":
			for k in [-1, 0, 1]:      # and the boards beside it
				tm.push_at(Vector3(k * Rooms.SPACING.weapons[0], 0, 0))
				Dress.draw_board(tm, _place + k + 2)
				tm.pop()
		"armor": Dress.draw_stand(tm)
		"relics": Dress.draw_plinth(tm, _place)
	tm.commit(_view, "Spot")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.04, 0.035)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.68, 0.66)
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	_view.add_child(env)
	var lamp := SpotLight3D.new()      # from the left and above, so the thing throws its shadow on the board
	lamp.light_color = Color(1.0, 0.88, 0.7)
	lamp.light_energy = 2.6
	lamp.spot_range = 9.0
	lamp.spot_angle = 38.0
	lamp.spot_angle_attenuation = 0.6
	lamp.shadow_enabled = true
	_view.add_child(lamp)
	lamp.look_at_from_position(Vector3(-1.5, 3.5, 2.7), Vector3(0, VIEW[_kind][0], 0))
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.7, 0.8, 1.0)
	fill.light_energy = 0.35
	fill.omni_range = 7.0
	fill.position = Vector3(2.2, 1.6, 2.6)
	_view.add_child(fill)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.near = 0.1
	_cam.far = 20.0
	_view.add_child(_cam)
	_cam.current = true
	_frame_aim = Vector2(VIEW[_kind][0], VIEW[_kind][1])
	_frame = _frame_aim
	_look()


# ---------------------------------------------------------------- the page

## One point of the picture for every point of the screen: sharp, however large the window.
func _fit() -> void:
	(func() -> void:
		if not is_open or _picture.size.x < 1.0:
			return
		var px := (_picture.size * _picture.get_global_transform_with_canvas().get_scale() * get_viewport().get_screen_transform().get_scale())
		_view.size = Vector2i((px * minf(1.0, PIXELS / maxf(px.x, px.y))).ceil().max(Vector2(64, 64)))).call_deferred()


func _build() -> void:
	var page := Control.new()
	page.theme = UiTheme.get_theme()
	add_child(page)
	UiTheme.keep_fit(page)
	var dark := ColorRect.new()
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load(ShopMenu.BACKDROP_SHADER)
	dark.material = mat
	page.add_child(dark)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(mid)
	var panel := UiTheme.panel()
	mid.add_child(panel)
	var all := UiTheme.vbox(10)
	panel.add_child(all)
	all.add_child(UiTheme.label(WORDS[_kind][0], "HeadingLarge"))
	var row := UiTheme.hbox(18)
	all.add_child(row)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size = Vector2(316, 460)
	row.add_child(scroll)
	_list = UiTheme.vbox(3)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var clear := MarginContainer.new()      # of the scroll bar
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.add_theme_constant_override("margin_right", 10)
	clear.add_theme_constant_override("margin_left", 3)
	clear.add_theme_constant_override("margin_top", 3)
	clear.add_theme_constant_override("margin_bottom", 3)
	clear.add_child(_list)
	scroll.add_child(clear)
	for i in _ids.size():
		_list.add_child(_row(i))

	var frame := UiTheme.panel("Inset")
	row.add_child(frame)
	_picture = TextureRect.new()
	_picture.custom_minimum_size = Vector2(400, 444)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_picture.gui_input.connect(_on_picture)
	frame.add_child(_picture)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_picture.add_child(_view)
	_picture.texture = _view.get_texture()

	var side := UiTheme.vbox(6)
	side.custom_minimum_size.x = 250
	row.add_child(side)
	_name = UiTheme.label("", "Heading", true)
	side.add_child(_name)
	_sort = UiTheme.label("", "Caption", true)
	side.add_child(_sort)
	side.add_child(UiTheme.divider(false))
	var long := ScrollContainer.new()      # many words or numbers never make the page taller
	long.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	long.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(long)
	var told := UiTheme.vbox(6)
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	long.add_child(told)
	_words = UiTheme.label("", "", true)
	told.add_child(_words)
	_stats = GridContainer.new()
	_stats.columns = 2
	_stats.add_theme_constant_override("h_separation", 16)
	_stats.add_theme_constant_override("v_separation", 0)
	told.add_child(_stats)
	_no = UiTheme.button("Not now")
	var yes := UiTheme.button(WORDS[_kind][1], "PrimaryButton")
	yes.custom_minimum_size.y = 42
	yes.pressed.connect(func() -> void: _done(_ids[_at]))
	side.add_child(yes)
	_no.pressed.connect(close)
	side.add_child(_no)

	var hints := UiTheme.hbox(20)
	if Controls.on_pad:
		for h: Array in [["A", WORDS[_kind][1].to_lower()], ["RS", "look closer"], ["B", "not now"]]:
			hints.add_child(UiTheme.key_hint(h[0], h[1]))
	else:
		for h: Array in [["Enter", WORDS[_kind][1].to_lower()], ["Drag", "look from the side"], ["Wheel", "look closer"], ["Esc", "not now"]]:
			hints.add_child(UiTheme.key_hint(h[0], h[1]))
	all.add_child(hints)


func _row(i: int) -> Button:
	var it := PlayerData.item(_ids[i])
	var b := UiTheme.button("", "ListButton")
	b.toggle_mode = true
	b.custom_minimum_size.y = 54
	b.focus_entered.connect(_select.bind(i))
	b.pressed.connect(func() -> void:
		_select(i)
		b.set_pressed_no_signal(true))
	b.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
			b.accept_event()
			_done(_ids[i]))
	var line := UiTheme.hbox(12)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(line)
	var pic := ItemGlyph.new()
	pic.custom_minimum_size = Vector2(42, 42)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pic.item = it
	pic.starred = PlayerData.is_favorite(_ids[i])
	line.add_child(pic)
	var words := UiTheme.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(words)
	var called := UiTheme.label(it.name)
	called.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(called)
	words.add_child(UiTheme.label(_line(it), "Caption"))
	return b

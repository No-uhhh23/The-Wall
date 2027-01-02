class_name MountShop
extends CanvasLayer
## The Stables screen: the chosen mount over the whole screen, in its own
## country (MountStage), every mount in a list on the left, and its speeds,
## ability and price with Buy / Take this one at the lower right. Drag or the
## right stick turns it, the wheel or the stick comes closer. MountStable opens
## it when you talk to the stablemaster.
##
##     var shop := MountShop.new(); add_child(shop); await shop.open()

signal closed

const MountStage := preload("res://scripts/mounts/mount_stage.gd")

const HINT := "Drag to turn it. Roll the wheel to come closer."

var is_open := false
var selected := ""

var _root: Control
var _list: VBoxContainer
var _name: Label
var _tag: Label
var _blurb: Label
var _stats: GridContainer
var _gold: Label
var _note: Label
var _buy: Button
var _view: SubViewportContainer
var _hint: Control             # goes once the player has had a hand on the animal
var _stage: SubViewport
var _scene: MountStage
var _preview: MountRig:
	get: return _scene.rig
var _dragging := false
var _saved_mouse := Input.MOUSE_MODE_CAPTURED
var _controller: Node


func _ready() -> void:
	layer = 30
	add_to_group("modal_ui")
	_build()
	_root.visible = false


## Shows the screen and waits until it is closed.
func open() -> void:
	if is_open:
		return
	is_open = true
	_saved_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hold_player(true)
	_refill()
	var first := MountCatalog.active_id()
	if first == "":
		first = String(MountCatalog.MOUNTS[0].id)
	select(first)
	_root.visible = true
	_view.visible = true
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for c: Control in [_root, _view]:
		c.modulate.a = 0.0
		create_tween().tween_property(c, "modulate:a", 1.0, 0.25)
	_rest_the_town.call_deferred()
	for b: Button in _list.get_children():
		if b.get_meta("id") == first:
			b.grab_focus.call_deferred()
	await closed


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	_view.visible = false
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_dragging = false
	_town_rests(false)
	_hold_player(false)
	Input.mouse_mode = _saved_mouse
	ShopMenu.closed_frame = Engine.get_process_frames()   # GameMenu stays shut this frame
	closed.emit()


func _input(event: InputEvent) -> void:
	if is_open and (Controls.leaves(event) or (event is InputEventKey and event.is_action_pressed("interact"))):
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	if not is_open:
		return
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if absf(stick.x) > 0.2:
		_scene.turn(stick.x * 2.4 * delta * 60.0)
	if absf(stick.y) > 0.2:
		_scene.zoom(-stick.y * delta * 0.9)


## The player's hand on the animal: drag to turn it (and, close by, to look higher or lower), wheel to come nearer.
func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _hint.modulate.a == 1.0:
		create_tween().tween_property(_hint, "modulate:a", 0.0, 0.8)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scene.zoom(0.14)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scene.zoom(-0.14)
	elif event is InputEventMouseMotion and _dragging:
		_scene.turn(event.relative.x * 0.45)
		_scene.lift(event.relative.y * 0.0035)


## Nothing of the town can be seen behind this screen, so it need not be drawn: all the
## graphics card has goes into the animal.
func _rest_the_town() -> void:
	await get_tree().create_timer(0.3).timeout
	if is_open:
		_town_rests(true)


func _town_rests(rest: bool) -> void:
	if is_inside_tree():
		get_viewport().disable_3d = rest


func _exit_tree() -> void:
	if is_open:
		get_viewport().disable_3d = false


## Shows one mount on the stage.
func _to_view(b: Control) -> void:
	var scroll := _list.get_parent() as ScrollContainer
	if is_instance_valid(b) and scroll.is_ancestor_of(b):
		scroll.ensure_control_visible(b)


func select(id: String) -> void:
	var m := MountCatalog.get_mount(id)
	if m.is_empty():
		return
	selected = id
	for b: Button in _list.get_children():
		b.set_pressed_no_signal(b.get_meta("id") == id)
		if b.get_meta("id") == id and b.is_inside_tree():
			_to_view.call_deferred(b)
	_name.text = m.name
	_tag.text = m.get("tag", "")
	_blurb.text = m.blurb
	for c in _stats.get_children():
		c.queue_free()
	_stat("Walk", "%d m/s" % int(m.walk), float(m.walk) / 12.0)
	_stat("Gallop", "%d m/s" % int(m.gallop), float(m.gallop) / 32.0)
	_stat("Jump", "%.1f" % float(m.jump), float(m.jump) / 10.0)
	match String(m.get("ability", "")):
		"fly":
			var f: Dictionary = m.get("fly", {})
			_stat("Flight", "%d m/s" % int(f.get("boost", 28)), float(f.get("boost", 28)) / 42.0)
		"climb":
			_stat("Climbs", "cliffs, walls", 1.0)
		"surefoot":
			_stat("Slopes", "very steep", 0.85)
	_gold.text = "You have %d gold" % PlayerData.gold
	_note.text = ""
	if MountCatalog.owns(id):
		_buy.text = "Riding this one" if id == MountCatalog.active_id() else "Take this one"
		_buy.disabled = id == MountCatalog.active_id()
	else:
		_buy.text = "Buy for %d gold" % int(m.price)
		_buy.disabled = PlayerData.gold < int(m.price)
		if _buy.disabled:
			_note.text = "You need %d more gold." % (int(m.price) - PlayerData.gold)
	_scene.show_mount(m)
	var all := MountCatalog.on_show()
	var at := all.find(m)
	_scene.ahead = [all[(at + 1) % all.size()], all[at - 1]]


func _on_buy() -> void:
	if MountCatalog.owns(selected):
		MountCatalog.set_active(selected)
		_note.text = "It'll be waiting by the arch."
	else:
		var why := MountCatalog.buy(selected)
		if why != "":
			_note.text = why
			return
	_refill()
	select(selected)
	_note.text = "Yours. It waits by the arch beyond the Wall, and comes in town when you whistle."


# ------------------------------------------------------------------ building

func _build() -> void:
	_view = SubViewportContainer.new()
	_view.stretch = true
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_view.gui_input.connect(_on_view_input)
	_view.visible = false
	add_child(_view)
	_stage = SubViewport.new()
	_stage.own_world_3d = true
	_stage.msaa_3d = Viewport.MSAA_4X
	_stage.scaling_3d_scale = 1.5      # drawn finer than the screen: one animal and a painting cost little
	_stage.positional_shadow_atlas_size = 0
	_stage.handle_input_locally = false
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.add_child(_stage)
	_scene = MountStage.new()
	_scene.aside = 0.14
	_scene.above = 0.14
	_stage.add_child(_scene)

	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	UiTheme.keep_fit(_root)

	var left := UiTheme.panel("Glass")
	left.anchor_bottom = 1.0
	left.offset_left = 20
	left.offset_top = 20
	left.offset_right = 320
	left.offset_bottom = -20
	_root.add_child(left)
	var col := UiTheme.vbox(8)
	left.add_child(col)
	col.add_child(UiTheme.label("The Stables", "HeadingLarge"))
	_gold = UiTheme.label("", "StatValue")
	col.add_child(_gold)
	col.add_child(UiTheme.divider())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	col.add_child(scroll)
	_list = UiTheme.vbox(6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var x := UiTheme.button("", "GhostButton")
	Controls.say_on(x, "Close  ({close})")
	x.pressed.connect(close)
	var corner := _plate(x)
	corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	var card := UiTheme.panel("Glass")
	card.anchor_left = 1.0
	card.anchor_right = 1.0
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = -752
	card.offset_right = -20
	card.offset_top = -20
	card.offset_bottom = -20
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(card)
	var info := UiTheme.hbox(20)
	card.add_child(info)
	var words := UiTheme.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(words)
	_name = UiTheme.label("", "Heading")
	words.add_child(_name)
	_tag = UiTheme.label("", "Subheading", true)
	words.add_child(_tag)
	_blurb = UiTheme.label("", "", true)
	_blurb.custom_minimum_size = Vector2(262, 0)
	words.add_child(_blurb)
	_stats = GridContainer.new()
	_stats.columns = 3
	_stats.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stats.add_theme_constant_override("h_separation", 8)
	_stats.add_theme_constant_override("v_separation", 2)
	info.add_child(_stats)
	var act := UiTheme.vbox(6)
	act.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_child(act)
	_buy = UiTheme.button("Buy", "PrimaryButton")
	_buy.custom_minimum_size = Vector2(176, 42)
	_buy.pressed.connect(_on_buy)
	act.add_child(_buy)
	_note = UiTheme.label("", "Muted", true)
	_note.custom_minimum_size = Vector2(176, 0)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	act.add_child(_note)
	var hint := UiTheme.label(HINT, "Muted")
	_hint = _plate(hint, 10)
	_hint.position = Vector2(400, 20)


## A dark ground under what stands on the painting, so it can be read over any sky.
func _plate(c: Control, pad := 0) -> PanelContainer:
	var p := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.03, 0.03, 0.06, 0.62)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(pad)
	p.add_theme_stylebox_override("panel", box)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(c)
	_root.add_child(p)
	return p


func _refill() -> void:
	for c in _list.get_children():
		c.queue_free()
		_list.remove_child(c)
	for m in MountCatalog.on_show():
		var owned := MountCatalog.owns(m.id)
		var right := "riding" if m.id == MountCatalog.active_id() else ("yours" if owned else "%d g" % int(m.price))
		var b := UiTheme.button("%s\n%s  ·  %s" % [m.name, m.get("tag", ""), right], "ListButton")
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(250, 46)
		b.set_meta("id", m.id)
		var id: String = m.id
		b.pressed.connect(func() -> void: select(id))
		b.focus_entered.connect(func() -> void:
			if id != selected:
				select(id))
		_list.add_child(b)


func _stat(label: String, value: String, fill: float) -> void:
	_stats.add_child(UiTheme.label(label, "Caption"))
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = clampf(fill, 0.04, 1.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(56, 8)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stats.add_child(bar)
	_stats.add_child(UiTheme.label(value, "StatValue"))


func _hold_player(hold: bool) -> void:
	if _controller == null or not is_instance_valid(_controller):
		var scene := get_tree().current_scene
		_controller = scene.find_child("PlayerController", true, false) if scene else null
	if _controller == null:
		return
	_controller.process_mode = Node.PROCESS_MODE_DISABLED if hold else Node.PROCESS_MODE_INHERIT
	var body = _controller.get_parent()
	if hold and body and "move_intent" in body:
		body.move_intent = Vector3.ZERO
		body.wants_sprint = false

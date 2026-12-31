class_name MountShop
extends CanvasLayer
## The Stables screen: every mount on the left, the chosen one turning slowly
## on a lit stage on the right with its speeds, ability and price, and Buy /
## Take this one. MountStable opens it when you talk to the stablemaster.
##
##     var shop := MountShop.new(); add_child(shop); await shop.open()

signal closed

const STAGE_SIZE := Vector2i(620, 420)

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
var _stage: SubViewport
var _turntable: Node3D
var _preview: MountRig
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
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.18)
	await closed


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	_hold_player(false)
	Input.mouse_mode = _saved_mouse
	ShopMenu.closed_frame = Engine.get_process_frames()   # GameMenu stays shut this frame
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and (Controls.leaves(event) or (event is InputEventKey and event.is_action_pressed("interact"))):
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	if is_open and _turntable:
		_turntable.rotation.y += delta * 0.45


## Shows one mount on the stage.
func select(id: String) -> void:
	var m := MountCatalog.get_mount(id)
	if m.is_empty():
		return
	selected = id
	for b: Button in _list.get_children():
		b.set_pressed_no_signal(b.get_meta("id") == id)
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
			_stat("Climbs", "cliffs and walls", 1.0)
		"surefoot":
			_stat("Slopes", "very steep", 0.85)
	_gold.text = "You have %d gold" % PlayerData.gold
	_note.text = ""
	if MountCatalog.owns(id):
		_buy.text = "Riding this one" if id == MountCatalog.active_id() else "Take this one beyond the Wall"
		_buy.disabled = id == MountCatalog.active_id()
	else:
		_buy.text = "Buy for %d gold" % int(m.price)
		_buy.disabled = PlayerData.gold < int(m.price)
		if _buy.disabled:
			_note.text = "You need %d more gold." % (int(m.price) - PlayerData.gold)
	_show_preview(m)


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
	_note.text = "Yours. It'll be waiting by the arch when you come out beyond the Wall."


# ------------------------------------------------------------------ building

func _build() -> void:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	UiTheme.keep_fit(_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load(GameMenu.BACKDROP_SHADER)
	dim.material = mat
	_root.add_child(dim)

	# Laid out like every counter: a bar along the top, framed panels under it.
	var sheet := MarginContainer.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "bottom"]:
		sheet.add_theme_constant_override("margin_" + side, 26)
	_root.add_child(sheet)
	var outer := UiTheme.vbox(16)
	sheet.add_child(outer)
	var bar := UiTheme.panel("TopBar")
	outer.add_child(bar)
	var head := UiTheme.hbox(16)
	bar.add_child(head)
	var who := UiTheme.vbox(0)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UiTheme.label("THE STABLES", "HeadingLarge")
	title.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	who.add_child(title)
	who.add_child(UiTheme.label("Bess Hale sends your mount through after you: it waits by the arch on the far side of whichever shaft you take.", "Italic", true))
	head.add_child(who)
	_gold = UiTheme.label("", "StatValue")
	_gold.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_gold.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	head.add_child(_gold)
	var x := UiTheme.button("", "GhostButton")
	Controls.say_on(x, "Close  ({close})")
	x.pressed.connect(close)
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(x)

	var row := UiTheme.hbox(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(330, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var shelf := UiTheme.panel("Card")
	shelf.add_child(scroll)
	row.add_child(shelf)
	_list = UiTheme.vbox(6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(UiTheme.off_bar(_list))

	var right := UiTheme.vbox(8)
	var card := UiTheme.panel("Card")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(right)
	row.add_child(card)
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(STAGE_SIZE.x, 300)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(frame)
	_stage = SubViewport.new()
	_stage.size = STAGE_SIZE
	_stage.own_world_3d = true
	_stage.transparent_bg = false
	_stage.msaa_3d = Viewport.MSAA_4X
	_stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	frame.add_child(_stage)
	_build_stage()

	var info := UiTheme.hbox(18)
	right.add_child(info)
	var words := UiTheme.vbox(4)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(words)
	_name = UiTheme.label("", "Heading")
	_name.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	words.add_child(_name)
	_tag = UiTheme.label("", "Subheading")
	words.add_child(_tag)
	_blurb = UiTheme.label("", "", true)
	_blurb.custom_minimum_size = Vector2(320, 0)
	words.add_child(_blurb)
	_stats = GridContainer.new()
	_stats.columns = 3
	_stats.add_theme_constant_override("h_separation", 10)
	info.add_child(_stats)
	var act := UiTheme.hbox(12)
	right.add_child(act)
	_note = UiTheme.label("", "Muted", true)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act.add_child(_note)
	_buy = UiTheme.button("Buy", "PrimaryButton")
	_buy.custom_minimum_size = Vector2(300, 44)
	_buy.pressed.connect(_on_buy)
	act.add_child(_buy)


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
		b.custom_minimum_size = Vector2(300, 52)
		b.set_meta("id", m.id)
		var id: String = m.id
		b.pressed.connect(func() -> void: select(id))
		_list.add_child(b)


func _stat(label: String, value: String, fill: float) -> void:
	_stats.add_child(UiTheme.label(label, "Caption"))
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = clampf(fill, 0.04, 1.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(110, 10)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stats.add_child(bar)
	_stats.add_child(UiTheme.label(value, "StatValue"))


func _build_stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.050, 0.038, 0.095)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.52, 0.5)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	env.environment = e
	_stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_energy = 1.3
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = true
	_stage.add_child(sun)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-3, 3, -4)
	rim.light_color = Color(0.55, 0.7, 1.0)
	rim.light_energy = 1.6
	rim.omni_range = 12.0
	_stage.add_child(rim)
	var floor_mi := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 3.2
	disc.bottom_radius = 3.4
	disc.height = 0.15
	floor_mi.mesh = disc
	floor_mi.position.y = -0.075
	floor_mi.material_override = ArtStyle.toon(Color(0.33, 0.27, 0.2), {"paint_strength": 0.3})
	_stage.add_child(floor_mi)
	_turntable = Node3D.new()
	_turntable.rotation.y = 0.9
	_stage.add_child(_turntable)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.0, 6.2)
	cam.fov = 40.0
	cam.current = true
	_stage.add_child(cam)
	cam.look_at(Vector3(0, 1.0, 0))


func _show_preview(m: Dictionary) -> void:
	if _preview:
		_preview.queue_free()
	_preview = MountRig.new()
	_turntable.add_child(_preview)
	_preview.setup(m.look)
	# Frame big animals (and wings) smaller so they fit the stage.
	var reach := _preview.half_size.z * 2.0
	var fit := clampf(3.4 / maxf(reach, 0.1), 0.6, 1.3)
	_preview.scale = Vector3.ONE * _preview.size * fit
	_preview.set("size", _preview.size * fit)
	if String(m.get("ability", "")) == "fly":
		_preview.fly = 0.0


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

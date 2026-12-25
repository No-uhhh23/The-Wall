extends CanvasLayer
## The notice board up close: wanted posters with a likeness drawn from the
## rogue themselves, and the day's plain jobs pinned beside them.

signal closed

const Bounty := preload("res://scripts/quests/bounty_data.gd")
const Contracts := preload("res://scripts/quests/contract_gen.gd")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const ADVENTURER := "res://scenes/characters/adventurer.tscn"
const INK := Color(0.2, 0.12, 0.07)
const PAPER := Color(0.87, 0.79, 0.61)

const PRINT := """shader_type canvas_item;
// A cheap woodcut: the photo turned to brown ink on the poster's paper.
uniform vec3 ink : source_color = vec3(0.2, 0.12, 0.07);
uniform vec3 paper : source_color = vec3(0.87, 0.79, 0.61);
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float lines = 0.5 + 0.5 * sin((UV.x * 0.6 + UV.y) * 420.0);
	float v = smoothstep(0.0, 0.9, l + (lines - 0.5) * 0.22);
	COLOR = vec4(mix(ink, paper, mix(1.0, v, c.a)), 1.0);
}"""

var is_open := false
var _root: Control
var _row: HBoxContainer
var _jobs: VBoxContainer
var _wood: PanelContainer
var _player: Node
var _mouse := Input.MOUSE_MODE_CAPTURED


func _init() -> void:
	layer = 51
	add_to_group("modal_ui")


func _ready() -> void:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.02, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var mid := Control.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(mid)
	var wood := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.25, 0.16, 0.1)
	sb.border_color = Color(0.14, 0.085, 0.05)
	sb.set_border_width_all(12)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(30)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 24
	wood.add_theme_stylebox_override("panel", sb)
	mid.add_child(wood)
	_wood = wood
	# Shrinks to fit small windows.
	var fit := func() -> void:
		var room := _root.size * 0.96
		wood.position = (_root.size - wood.size) * 0.5
		wood.pivot_offset = wood.size * 0.5
		wood.scale = Vector2.ONE * minf(1.0, minf(room.x / wood.size.x, room.y / wood.size.y))
	wood.resized.connect(fit)
	_root.resized.connect(fit)
	var col := UiTheme.vbox(18)
	wood.add_child(col)
	var head := UiTheme.hbox(20)
	var t := UiTheme.label("The Notice Board", "HeadingLarge")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var leave := UiTheme.button("", "GhostButton")
	Controls.say_on(leave, "LEAVE  ({close})")
	leave.pressed.connect(close)
	head.add_child(leave)
	col.add_child(head)
	var body := UiTheme.hbox(22)
	col.add_child(body)
	_row = UiTheme.hbox(18)
	body.add_child(_row)
	_jobs = UiTheme.vbox(12)
	body.add_child(_jobs)
	_root.visible = false


func read(player: Node) -> void:
	_player = player
	is_open = true
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_freeze(true)
	_fill()
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.15)
	await closed


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	_freeze(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for c in _row.get_children() + _jobs.get_children():
		c.queue_free()
	closed.emit()


func _freeze(on: bool) -> void:
	var ctl := _player.get_node_or_null("PlayerController") if is_instance_valid(_player) else null
	if ctl:
		ctl.set_physics_process(not on)
	if on and is_instance_valid(_player):
		_player.move_intent = Vector3.ZERO
		_player.wants_sprint = false


func _input(event: InputEvent) -> void:
	if is_open and (Controls.leaves(event) or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E)):
		get_viewport().set_input_as_handled()
		close()


## Up to three posters: ones you've taken first, then the next you may take.
static func posters() -> Array:
	var mine: Array = []
	var open: Array = []
	var locked: Array = []
	for key in Bounty.ROGUES:
		var id := Bounty.quest_id(key)
		var s: String = SideQuests.state(id).get("state", "")
		if s == "active":
			mine.append(key)
		elif s == "":
			(open if SideQuests.unlocked(id) else locked).append(key)
	return (mine + open + locked).slice(0, 3)


func _fill() -> void:
	for c in _row.get_children() + _jobs.get_children():
		c.queue_free()
	var keys := posters()
	for i in keys.size():
		_row.add_child(_poster(keys[i], i))
	_settle.call_deferred()
	if keys.is_empty():
		_row.add_child(UiTheme.label("Every poster has been torn down. That was you.", "Italic"))
	_jobs.add_child(UiTheme.label("TODAY'S JOBS", "Subheading"))
	for id in Contracts.ids(WorldTime.day()):
		_jobs.add_child(_job(id))


## Wrapped text only knows its height a frame later: shrink everything to fit then.
func _settle() -> void:
	for round in 2:
		await get_tree().process_frame
		for pin in _row.get_children() + _jobs.get_children():
			if not pin.is_queued_for_deletion() and pin.get_child_count() > 0 and pin.get_child(0) is PanelContainer:
				(pin.get_child(0) as PanelContainer).reset_size()
		await get_tree().process_frame
		_wood.reset_size()


func _sheet(tilt: float, width: float) -> Array:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = PAPER.darkened(0.25)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(16)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 7
	sb.shadow_offset = Vector2(3, 5)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size.x = width
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var pin := Control.new()      # containers straighten their children; this one doesn't
	pin.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pin.add_child(p)
	p.resized.connect(func() -> void:
		p.pivot_offset = Vector2(p.size.x * 0.5, 0)
		p.rotation = tilt
		pin.custom_minimum_size = p.size)
	var v := UiTheme.vbox(5)
	p.add_child(v)
	return [pin, v]


func _ink(text: String, size: int, wrap := true, kind := "") -> Label:
	var l := UiTheme.label(text, kind, wrap)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _take(id: StringName, box: Control) -> void:
	var s: String = SideQuests.state(id).get("state", "")
	if s != "":
		box.add_child(_ink("TAKEN" if s == "active" else "DONE", 18, false))
		return
	if not SideQuests.unlocked(id):
		var need: Dictionary = SideQuests.def(id).get("need", {})
		var more := int(need.get("fates", 0)) - SideQuests.fates().size()
		box.add_child(_ink("Level %d needed" % need.level if PlayerData.level < int(need.level) else "After %d more bounties" % more, 15, false))
		return
	var b := UiTheme.button("TAKE IT", "PrimaryButton")
	b.pressed.connect(func() -> void:
		SideQuests.accept(id)
		_fill())
	box.add_child(b)


func _poster(key: String, i: int) -> Control:
	var r: Dictionary = Bounty.ROGUES[key]
	var id := Bounty.quest_id(key)
	var sh := _sheet([-0.014, 0.01, -0.006][i % 3], 300)
	var v: VBoxContainer = sh[1]
	v.add_child(_ink("WANTED", 34, false, "HeadingLarge"))
	v.add_child(_portrait(r))
	v.add_child(_ink("YOU" if r.get("you", false) else r.name, 22))
	v.add_child(_ink(r.epithet if not r.get("you", false) else "yes, you", 15))
	v.add_child(_ink(SideQuests.fmt(r.crime), 14))
	v.add_child(_ink("“%s”" % r.look, 14))
	var pay := SideQuests.rewards(id)
	v.add_child(_ink("%d GOLD   ·   alive, %d" % [pay.gold, int(pay.gold * 1.25)], 18, false))
	v.add_child(_ink("Last seen: %s" % r.place, 14, false))
	_take(id, v)
	return sh[0]


func _job(id: StringName) -> Control:
	var d := SideQuests.def(id)
	var sh := _sheet(0.0, 310)
	var v: VBoxContainer = sh[1]
	v.add_child(_ink(d.title, 19))
	v.add_child(_ink(d.summary, 14))
	var pay := SideQuests.rewards(id)
	v.add_child(_ink("%d gold   ·   %s" % [pay.gold, d.place], 15, false))
	_take(id, v)
	return sh[0]


## The rogue, dressed, in a little world of their own, printed as a woodcut.
func _portrait(r: Dictionary) -> Control:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(360, 300)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new()
	cam.fov = 17.0
	cam.position = Vector3(0.5, 1.62, -2.1)
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, PI + 0.9, 0)
	sun.light_energy = 1.7
	vp.add_child(sun)
	var a: Adventurer = load(ADVENTURER).instantiate()
	a.display_name = r.name
	a.class_id = SaveGame.class_id if r.get("you", false) else r.cls
	a.sex = SaveGame.sex if r.get("you", false) else r.sex
	if r.get("you", false):
		a.ready.connect(func() -> void:
			a.look.features = SaveGame.features
			a.look.rebuild(), CONNECT_ONE_SHOT)
	vp.add_child(a)
	a.remove_from_group("damageable")
	a.remove_from_group("players")
	a.ready.connect(func() -> void:
		a.position = Vector3.ZERO
		a.set_physics_process(false)
		for c in a.get_children():
			c.set_physics_process(false))
	for l in a.find_children("*", "Label3D", true, false):
		l.modulate.a = 0.0
		l.outline_modulate.a = 0.0
	var kit: Array = r.kit if not r.get("you", false) else ["traveler_chest"]
	Wardrobe._put_on(a, PackedStringArray(kit))
	var tr := TextureRect.new()
	tr.texture = vp.get_texture()
	tr.custom_minimum_size = Vector2(250, 190)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = PRINT
	m.shader = sh
	tr.material = m
	tr.add_child(vp)
	cam.look_at.call_deferred(Vector3(0, 1.62, 0))
	# Still once the clothes are on: a poster doesn't breathe.
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		if is_instance_valid(vp):
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			a.process_mode = Node.PROCESS_MODE_DISABLED)
	return tr

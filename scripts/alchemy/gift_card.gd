extends CanvasLayer
## A moment for something handed over the counter: the thing itself in a pool of
## light, its name, what it does. Any key goes on.
##   await GiftCard.show_item(self, "moonglaive", "A gift from Isolde Fenn")

const Sfx := preload("res://scripts/alchemy/alchemy_sfx.gd")

signal done

var is_open := true        # for the other menus ("modal_ui")

var _root: Control
var _rays: Control
var _t := 0.0


static func show_item(under: Node, id: String, from: String) -> void:
	var card: CanvasLayer = load("res://scripts/alchemy/gift_card.gd").new()
	under.add_child(card)
	card._build(PlayerData.item(StringName(id)), from)
	await card.done
	card.queue_free()


func _init() -> void:
	layer = 54
	add_to_group("modal_ui")


func _build(it: Dictionary, from: String) -> void:
	var col: Color = UiTheme.rarity_color(it.rarity)
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	UiTheme.keep_fit(_root, Vector2(760, 560))
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.05, 0.78)
	_root.add_child(dim)
	_rays = Control.new()
	_rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.draw.connect(_draw_rays.bind(col))
	_root.add_child(_rays)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(mid)
	var v := UiTheme.vbox(8)
	v.custom_minimum_size.x = 520
	mid.add_child(v)
	var parts: Array = []
	var a := UiTheme.label(from, "Italic")
	var g := ItemGlyph.new()
	g.item = it
	g.custom_minimum_size = Vector2(230, 230)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.name = "Glyph"
	UiTheme.letters(a, 24)
	var n := UiTheme.label(it.name, "HeadingLarge")
	n.add_theme_color_override("font_color", col.lightened(0.2))
	var r := UiTheme.label("%s  -  worth about %d gold" % [String(it.rarity).capitalize(), int(it.value)], "Caption")
	var d := UiTheme.label(it.get("description", ""), "Italic", true)
	var h := UiTheme.label(Controls.fill("In your bag.   {Click} to go on"), "Caption")
	parts = [a, g, n, r, d, h]
	for p: Control in parts:
		if p is Label:
			p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			p.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.05, 0.9))
			p.add_theme_constant_override("outline_size", 6)
			if p != n:
				p.add_theme_color_override("font_color", Color(0.97, 0.93, 0.84))
		v.add_child(p)
		p.modulate.a = 0.0
	var tw := create_tween()
	for p: Control in parts:
		tw.tween_property(p, "modulate:a", 1.0, 0.22)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.25)
	Sfx.play(self, "wonder", 1.0, -7.0)


func _process(delta: float) -> void:
	_t += delta
	_rays.queue_redraw()


func _draw_rays(col: Color) -> void:
	var c := _rays.size * Vector2(0.5, 0.42)
	var big := _rays.size.y * 0.42 * minf(1.0, _t * 2.0)
	for i in 14:
		var a := i * TAU / 14.0 + _t * 0.12
		var w := 0.06 + 0.03 * sin(_t * 0.9 + i * 1.7)
		_rays.draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - w) * big, c + Vector2.from_angle(a + w) * big]),
			PackedColorArray([Color(col.lightened(0.3), 0.3), Color(col, 0.0), Color(col, 0.0)]))


func _input(ev: InputEvent) -> void:
	var go: bool = ev.is_pressed() and not ev.is_echo() and (ev is InputEventKey or ev is InputEventJoypadButton or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT))
	if ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
	if go and _t > 0.7:
		set_process_input(false)
		done.emit()

class_name PeopleHud
extends CanvasLayer
## Small bits of screen for the people system: a notice card (who now likes
## or hates you, thefts, companions) and captions for what people say.

var _card: PanelContainer
var _text: Label
var _queue: Array = []
var _showing := false


func _init() -> void:
	layer = 14


func _ready() -> void:
	_card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.07, 0.06, 0.86)
	sb.border_color = Color(0.85, 0.66, 0.36, 0.8)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_card.add_theme_stylebox_override("panel", sb)
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.anchor_top = 0.0
	_card.offset_top = 92
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.custom_minimum_size = Vector2(420, 0)
	_card.modulate.a = 0.0
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.custom_minimum_size = Vector2(420, 0)
	_text.add_theme_font_size_override("font_size", 19)
	_text.add_theme_color_override("font_color", Color(0.96, 0.9, 0.78))
	_card.add_child(_text)


func notice(text: String, seconds := 4.5) -> void:
	_queue.append([text, seconds])
	if not _showing:
		_next()


func _next() -> void:
	if _queue.is_empty():
		_showing = false
		return
	_showing = true
	var item: Array = _queue.pop_front()
	_text.text = item[0]
	var tw := create_tween()
	tw.tween_property(_card, "modulate:a", 1.0, 0.25)
	tw.tween_interval(item[1])
	tw.tween_property(_card, "modulate:a", 0.0, 0.5)
	tw.finished.connect(_next)


## What somebody near you just said, as a caption at the foot of the screen
## (no words hang in the air). Out of earshot it is not shown.
const EARSHOT := 28.0
static var last_caption := ""       # tests: the last thing said, heard or not
static var _captions: VBoxContainer


static func bubble(node: Node3D, text: String, seconds := 3.2) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	var who := String(node.get("display_name")) if node.get("display_name") != null else ""
	last_caption = "%s: %s" % [who, text]
	var cam := node.get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(node.global_position) > EARSHOT:
		return
	if not is_instance_valid(_captions):
		var layer := CanvasLayer.new()
		layer.name = "Captions"
		layer.layer = 13
		node.get_tree().root.add_child(layer)
		_captions = VBoxContainer.new()
		_captions.anchor_left = 0.5
		_captions.anchor_right = 0.5
		_captions.anchor_top = 1.0
		_captions.anchor_bottom = 1.0
		_captions.offset_left = -330.0
		_captions.offset_right = 330.0
		_captions.offset_top = -300.0
		_captions.offset_bottom = -212.0
		_captions.alignment = BoxContainer.ALIGNMENT_END
		_captions.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_captions)
	var key := str(node.get_instance_id())
	for c in _captions.get_children():
		if c.name == key or _captions.get_child_count() > 2 and c.get_index() == 0:
			_captions.remove_child(c)
			c.queue_free()
	var l := RichTextLabel.new()
	l.name = key
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("normal_font_size", 20)
	l.add_theme_color_override("default_color", Color(1.0, 0.96, 0.86))
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	l.text = "[center][color=#e3b566]%s[/color]   %s[/center]" % [who.replace("[", ""), text.replace("[", "(")]
	_captions.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(seconds)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)

class_name PeopleHud
extends CanvasLayer
## Small bits of screen for the people system: a notice card (who now likes
## or hates you, thefts, companions) and speech bubbles over heads.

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


## A line over someone's head for a few seconds.
static func bubble(node: Node3D, text: String, seconds := 3.2) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	var old := node.get_node_or_null("SpeechBubble")
	if old:
		old.queue_free()
	var l := Label3D.new()
	l.name = "SpeechBubble"
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	l.fixed_size = false
	l.pixel_size = 0.004
	l.font_size = 40
	l.outline_size = 10
	l.width = 900.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate = Color(1.0, 0.96, 0.86)
	l.outline_modulate = Color(0.08, 0.05, 0.04, 0.9)
	l.position = Vector3(0, 2.55, 0)
	node.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(seconds)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)

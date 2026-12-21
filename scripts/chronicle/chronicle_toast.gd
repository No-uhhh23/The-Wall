extends CanvasLayer
## A small gold banner at the top of the screen when you earn a deed.
## Queued, one at a time, ~4 s each. Never takes input.

const SHOW := 4.2

var _queue: Array = []
var _busy := false
var _panel: PanelContainer
var _title: Label
var _body: Label


func _ready() -> void:
	layer = 45
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	_panel = UiTheme.panel("Card")
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.offset_left = -240
	_panel.offset_right = 240
	_panel.offset_top = 92
	_panel.modulate.a = 0.0
	root.add_child(_panel)
	var v := UiTheme.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(v)
	var kicker := UiTheme.label("DEED EARNED", "Subheading")
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(kicker)
	_title = UiTheme.label("", "Heading")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	v.add_child(_title)
	_body = UiTheme.label("", "Italic", true)
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_body)


func show_deed(id: String) -> void:
	if not Chronicle.DEEDS.has(id):
		return
	_queue.append(id)
	if not _busy:
		_next()


func _next() -> void:
	if _queue.is_empty() or not is_inside_tree():
		_busy = false
		return
	_busy = true
	var d: Array = Chronicle.DEEDS[_queue.pop_front()]
	_title.text = d[0]
	_body.text = d[1] + ("\nTitle earned: %s" % d[2] if d[2] != "" else "")
	UiSfx.play("coin", 0.8)
	var tw := create_tween()
	_panel.position.y = 70.0
	tw.set_parallel(true)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.35)
	tw.tween_property(_panel, "position:y", 92.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(SHOW)
	tw.chain().tween_property(_panel, "modulate:a", 0.0, 0.5)
	tw.chain().tween_interval(0.25)
	tw.chain().tween_callback(_next)

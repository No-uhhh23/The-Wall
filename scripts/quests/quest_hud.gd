extends CanvasLayer
## What side quests draw on screen in both worlds: its part of the
## quest corner, notices, an
## "E" prompt (beyond the Wall) and one marker in the world, kept in sea-green
## so it never looks like the main story's gold.

const COLOR := Color(0.55, 0.95, 0.82)

var scene: Node           # the outpost or the land beyond, set before adding this
var marker: Label3D
var prompt: Label
var _part: QuestCorner.Part
var _note: Label
var _notes: Array = []
var _showing := false


func _ready() -> void:
	layer = 9
	_part = QuestCorner.of(scene).part(COLOR)
	_note = _label(21, Color(0.85, 1.0, 0.94), HORIZONTAL_ALIGNMENT_CENTER)
	_place(_note, 0.0, 215)
	_note.modulate.a = 0.0
	prompt = _label(22, Color(1, 0.93, 0.78), HORIZONTAL_ALIGNMENT_CENTER)
	_place(prompt, 1.0, -190)
	prompt.visible = false
	marker = Label3D.new()
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.no_depth_test = true
	marker.fixed_size = true
	marker.pixel_size = 0.0008
	marker.font_size = 30
	marker.outline_size = 10
	marker.modulate = COLOR
	marker.outline_modulate = Color(0.02, 0.09, 0.08, 0.9)
	marker.render_priority = 10
	marker.visible = false
	SideQuests.said.connect(note)


func _label(size: int, color: Color, align: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.05, 0.75))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _place(l: Label, anchor_y: float, y: float) -> void:
	l.anchor_left = 0.5
	l.anchor_right = 0.5
	l.anchor_top = anchor_y
	l.anchor_bottom = anchor_y
	l.offset_left = -420
	l.offset_right = 420
	l.offset_top = y
	l.offset_bottom = y + 34
	add_child(l)


func note(text: String) -> void:
	_notes.append(text)
	if _showing:
		return
	_showing = true
	while not _notes.is_empty():
		_note.text = _notes.pop_front()
		var tw := create_tween()
		tw.tween_property(_note, "modulate:a", 1.0, 0.25)
		tw.tween_interval(3.2)
		tw.tween_property(_note, "modulate:a", 0.0, 0.5)
		await tw.finished
	_showing = false


## Puts the marker over `at` (INF hides it) and fills in the tracker.
func point(at: Vector3, label: String, eye: Vector3) -> void:
	var id := SideQuests.tracked()
	var st := SideQuests.step(id) if id != &"" else {}
	if st.is_empty() or not visible:
		_part.put("", "")
	else:
		var s := SideQuests.state(id)
		var g := SideQuests.goal(st)
		var words: String = st.text + ("  (%d/%d)" % [s.n, g] if g > 1 else "")
		if float(s.t) >= 0.0:
			words += "\n%d:%02d left" % [int(s.t) / 60, int(s.t) % 60]
		_part.put(SideQuests.def(id).title, words)
	if QuestCorner.hidden() or not at.is_finite() or st.is_empty() or not SideQuests.shows_marker(id):
		marker.visible = false
		marker.remove_from_group("compass_markers")
		return
	if not marker.visible:
		marker.visible = true
		marker.set_meta("compass_kind", "pin")
		marker.add_to_group("compass_markers")
	marker.set_meta("compass_label", label)
	marker.set_meta("compass_at", at)      # far off, the arrow itself floats much nearer
	var d := eye.distance_to(at)
	marker.global_position = at + Vector3(0, 3.0, 0) if d < 400.0 else eye + (at - eye).normalized() * 400.0 + Vector3(0, 36, 0)
	marker.text = "◇"

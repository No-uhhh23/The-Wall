extends CanvasLayer
## What side quests draw on screen in both worlds: its part of the
## quest corner, notices, an
## "E" prompt (beyond the Wall) and one marker in the world, kept in sea-green
## so it never looks like the main story's gold.

const COLOR := Color(0.55, 0.95, 0.82)

var scene: Node           # the outpost or the land beyond, set before adding this
var marker: Label3D
var _part: QuestCorner.Part


func _ready() -> void:
	layer = 9
	add_to_group(DeathCard.ASIDE)
	_part = QuestCorner.of(scene).part(COLOR)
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


func note(text: String, sound := &"") -> void:
	Notices.tell(text, 0.0, "", sound)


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
		marker.set_meta("compass_kind", "side")
		marker.add_to_group("compass_markers")
	marker.set_meta("compass_label", label)
	marker.set_meta("compass_at", at)      # far off, the arrow itself floats much nearer
	var d := eye.distance_to(at)
	marker.global_position = at + Vector3(0, 3.0, 0) if d < 400.0 else eye + (at - eye).normalized() * 400.0 + Vector3(0, 36, 0)
	marker.text = "◇"

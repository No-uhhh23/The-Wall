class_name QuestCorner
extends CanvasLayer
## The one small panel under the minimap that tells you what your quests want:
## the main story in gold, the tracked side quest in sea-green, and in its
## corner the key that puts all of it away (Z, or left on the D-pad).
##
## Put away means everything quests draw while you walk about: this text, the
## arrows in the world, the marks on the compass and minimap, the "!" and "?"
## over people and the chapter titles. Quests themselves carry on, and the
## Journal still lists them. The choice is EssentialsSettings "quests_hidden".
##
##     var part := QuestCorner.of(scene).part(Color.GOLD, true)
##     part.put("What the Wall Remembers", "Show the lantern to Ilse Vane")
##     if QuestCorner.hidden(): ...     # for anything else that marks a quest

const ACTION := "toggle_quests"
const WIDTH := 250.0

var _panel: PanelContainer
var _col: VBoxContainer
var _parts: VBoxContainer
var _key: Label
var _what: Label
var _plate: StyleBoxFlat
var _t := 0.0
var _duel := false
var _wide := WIDTH


static func hidden() -> bool:
	return EssentialsSettings.get_value("quests_hidden")


static func put_away(on: bool) -> void:
	if on == hidden():
		return
	EssentialsSettings.set_value("quests_hidden", on)
	EssentialsSettings.save()


## The scene's corner, made the first time somebody asks for it.
static func of(scene: Node) -> QuestCorner:
	if scene.has_meta("quest_corner"):
		return scene.get_meta("quest_corner")
	var c := QuestCorner.new()
	c.name = "QuestCorner"
	scene.set_meta("quest_corner", c)
	scene.add_child.call_deferred(c)     # the scene may still be adding its own
	return c


func _init() -> void:
	layer = 9
	add_to_group(DialogueBox.HUD_GROUP)
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -20
	_panel.offset_right = -20
	_panel.offset_top = 20
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate = StyleBoxFlat.new()
	_plate.set_corner_radius_all(5)
	_plate.content_margin_left = 12
	_plate.content_margin_right = 10
	_plate.content_margin_top = 7
	_plate.content_margin_bottom = 7
	_panel.add_theme_stylebox_override("panel", _plate)
	add_child(_panel)
	_col = UiTheme.vbox(6)
	_panel.add_child(_col)
	_parts = UiTheme.vbox(8)
	_col.add_child(_parts)
	var foot := UiTheme.hbox(6)
	_col.add_child(foot)
	foot.alignment = BoxContainer.ALIGNMENT_END
	var hint := UiTheme.key_hint("{%s}" % ACTION, "Hide quests")
	_key = hint.get_child(0)
	_what = hint.get_child(1)
	_what.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.04, 0.7))   # it stands bare when quests are away
	_what.add_theme_color_override("font_color", UiTheme.C.ivory)
	_what.add_theme_constant_override("outline_size", 5)
	foot.add_child(hint)
	for c: Control in _panel.find_children("*", "Control", true, false):
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	Minimap.sit_below(_panel)
	get_viewport().size_changed.connect(_fit)
	_fit()
	EssentialsSettings.changed().connect(_on_setting)
	_refresh()


## Narrower where a large interface leaves little beside the ability slots at the bottom.
func _fit() -> void:
	var beside := _panel.get_viewport_rect().size.x * 0.5 - (SkillBar.SLOT * 4 + SkillBar.GAP * 3 + 16) * 0.5
	_wide = clampf(beside - 20.0 - 24.0 - 12.0, 160.0, WIDTH)       # its margins, and air between
	for p: Part in _parts.get_children():
		p.title.custom_minimum_size.x = _wide
		p.text.custom_minimum_size.x = _wide
	_pin()


## Holds the panel by its right edge: it grows and shrinks to the left. (Never
## reset_size() here, that holds the left edge and leaves the key adrift.) Put
## away, only the key is left: centred under the minimap, or up against the edge
## of the screen where the minimap is switched off.
func _pin() -> void:
	var edge := -20.0
	var under_map: bool = hidden() and EssentialsSettings.get_value("minimap")
	if under_map:
		edge = -Minimap.MARGIN - Minimap.SIZE * 0.5
	elif hidden():
		edge = -8.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH if under_map else Control.GROW_DIRECTION_BEGIN
	_panel.offset_right = edge
	_panel.offset_left = edge
	_panel.offset_bottom = _panel.offset_top


## How far down the screen it reaches.
func ends() -> float:
	return _panel.get_global_rect().end.y if visible and _panel.is_visible_in_tree() else 0.0


func _on_setting(key: String, _v: Variant) -> void:
	if key in ["quests_hidden", "text_contrast", "bindings", "minimap"]:
		_refresh()


## A heading with a line of text under it. The story's comes first.
func part(color: Color, first := false) -> Part:
	var p := Part.new()
	p.add_theme_constant_override("separation", 1)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.title = _line(12, color)
	p.text = _line(15, Color(0.95, 0.93, 0.88))
	for l: Label in [p.title, p.text]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = _wide
		p.add_child(l)
	p.visible = false
	p.visibility_changed.connect(_refresh)
	_parts.add_child(p)
	if first:
		_parts.move_child(p, 0)
	return p


func _line(size: int, color: Color) -> Label:
	var l := UiTheme.label("", "")
	l.add_theme_font_override("font", UiTheme.font("body_bold"))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.04, 0.6))
	l.add_theme_constant_override("outline_size", 4)
	return l


func _refresh() -> void:
	var away := hidden()
	var any := false
	for p: Part in _parts.get_children():
		any = any or p.visible
	_parts.visible = any and not away
	_panel.visible = any or away
	var strong: bool = EssentialsSettings.get_value("text_contrast")
	_plate.bg_color = Color(0.05, 0.045, 0.06, 0.0 if away else (0.85 if strong else 0.42))
	_plate.border_color = Color(UiTheme.C.gold, 0.55)
	_plate.border_width_left = 0 if away else 2
	_plate.content_margin_left = 0 if away else 12
	_plate.content_margin_right = 0 if away else 10
	_pin()
	_key.text = key_text()
	_what.text = "Quests" if away else "Hide quests"
	_key.get_parent().modulate.a = 0.8 if away else 1.0


static func key_text() -> String:
	return Controls.key(ACTION)


var _shown_for := 0.0       # seconds the box is still up while the screen keeps quiet (RoadQuiet)


## On the climb: up for a moment, then gone again.
func show_for(seconds: float) -> void:
	_shown_for = maxf(_shown_for, seconds)


func _process(delta: float) -> void:
	_duel = _duel_offered()
	_shown_for = maxf(_shown_for - delta, 0.0)
	_panel.modulate.a = move_toward(_panel.modulate.a, 0.0 if Notices.crowded(_panel) or _resting() else 1.0, delta * 4.0)
	_t -= delta
	if _t <= 0.0:       # a key bound anew, a controller picked up
		_t = 0.5
		var k := key_text()
		if _key.text != k:
			_key.text = k


func _resting() -> bool:
	return RoadQuiet.on and _shown_for <= 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(ACTION) or event.is_echo() or not visible:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	for n in get_tree().get_nodes_in_group("modal_ui"):
		if n.get("is_open"):
			return
	if event is InputEventJoypadButton and _duel:
		return          # left on the D-pad accepts the duel then
	get_viewport().set_input_as_handled()
	if _resting() and not hidden():      # not away, only out of sight: the key brings it
		show_for(6.0)
		return
	put_away(not hidden())
	if not hidden():
		show_for(6.0)
	UiSfx.play("close" if hidden() else "open")


## Looked at every frame, because accepting takes the offer away at once.
func _duel_offered() -> bool:
	var e := get_node_or_null("/root/Essentials")
	var h: Variant = e.get("hud") if e else null
	return is_instance_valid(h) and is_instance_valid(h.player) and not Combat.pending_offer_for(h.player).is_empty()


class Part extends VBoxContainer:
	var title: Label
	var text: Label

	## An empty text takes the part off the panel.
	func put(heading: String, words: String) -> void:
		title.text = heading.to_upper()
		text.text = words
		visible = words != ""

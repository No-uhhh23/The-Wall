extends CanvasLayer
## The boss's health at the top of the screen: name, a bar with a notch at
## every stage, its poise in gold underneath, what you know of it, and a word when it is open to punish or changes stage.
## Only the nearest fight shows.

const VitalBar := preload("res://scripts/ui/vital_bar.gd")
const W := 600.0
const TOP := 54.0            # under the compass, where any foe's bar is
const CRIMSON := Color(0.74, 0.10, 0.13)
const STONE := Color(0.53, 0.38, 0.42)
const GOLD := Color(0.85, 0.66, 0.3)
const INK := Color(0.1, 0.07, 0.12)

var fight: Node
var marks: Array[ColorRect] = []     # one notch per stage after the first
var _box: Control
var _fill: VitalBar
var _poise: VitalBar
var _known: Label
var _state: Label
var _stone := false
var _banner: Label
var _pips: Array[ColorRect] = []
var _wanted := false
var _check_t := 0.0
static var _showing: Node


func _ready() -> void:
	name = "BossFightBar"
	layer = 5
	add_to_group(DeathCard.ASIDE)
	_box = Control.new()
	_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_box.position = Vector2(-W * 0.5, TOP)
	_box.size = Vector2(W, 80)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.modulate.a = 0.0
	add_child(_box)
	_label(String(fight.mob.display_name), 24, Color(1.0, 0.88, 0.62), 0.0)
	_fill = _bar(CRIMSON, W, 26, 20, 29.0)
	_poise = _bar(Color(0.86, 0.60, 0.16), W * 0.6, 13, 10, 55.0)
	var stages: Array = fight.data.stages
	for i in range(1, stages.size()):
		marks.append(_rect(GOLD, Vector2(W * float(stages[i].at) - 1.0, 35), Vector2(2, 14)))
	for i in stages.size():
		var pip := _rect(GOLD, Vector2(W + 14 + i * 14, 38.5), Vector2(7, 7))
		pip.pivot_offset = Vector2(3.5, 3.5)
		pip.rotation = PI * 0.25
		_pips.append(pip)
	_known = _label("", 15, Color(ArtStyle.PALETTE.ivory, 0.85), 67.0)
	_state = _label("", 16, GOLD, 90.0)
	_banner = _label("", 30, Color(1.0, 0.9, 0.7), 112.0)
	_banner.modulate.a = 0.0
	get_viewport().size_changed.connect(_fit)
	_fit()


## Shorter where the picture is few points wide (a large interface size), so the minimap keeps its place. The words stay.
func _fit() -> void:
	var picture := _box.get_viewport_rect().size.x
	var w := W if W <= picture * 0.53 else picture * 0.41
	for e: Array in [[_fill, w], [_poise, w * 0.6]]:
		var b: Control = e[0]
		b.custom_minimum_size.x = e[1]
		b.size.x = e[1]
		b.position.x = (W - float(e[1])) * 0.5
	var stages: Array = fight.data.stages
	for i in marks.size():
		marks[i].position.x = (W - w) * 0.5 + w * float(stages[i + 1].at) - 1.0
	for i in _pips.size():
		_pips[i].position.x = (W + w) * 0.5 + 14.0 + i * 14.0


func _label(text: String, font: int, col: Color, y: float) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	l.size = Vector2(W, font + 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", UiTheme.font("heading_bold"))
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 6)
	_box.add_child(l)
	return l


func _bar(col: Color, w: float, h: float, frame_h: float, y: float) -> VitalBar:
	var b := VitalBar.new()
	b.setup(col, w, h, frame_h, false, 0.0, 3.0 if h > 20 else 2.2)
	b.position = Vector2((W - w) * 0.5, y)
	b.size = b.custom_minimum_size
	_box.add_child(b)
	return b


func _rect(col: Color, at: Vector2, size: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.position = at
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(r)
	return r


func open() -> void:
	_wanted = true
	set_process(true)


func close() -> void:
	_wanted = false
	if _showing == self:
		_showing = null


## The boss at the top of the screen now, and what of the screen that takes.
static func on_top() -> Mob:
	return _showing.fight.mob if is_instance_valid(_showing) and _showing.visible and is_instance_valid(_showing.fight) else null


static func rect() -> Rect2:
	var r: Rect2 = _showing._box.get_global_rect()
	var bar: Rect2 = _showing._fill.get_global_rect()
	return Rect2(bar.position.x, 0, bar.size.x + 50.0, r.position.y + (70.0 + (22.0 if _showing._state.text != "" else 0.0) + (20.0 if _showing._known.text != "" else 0.0)))


func is_shown() -> bool:
	return _showing == self and visible


## Text under the bar for a moment (a stage's name).
func announce(text: String) -> void:
	if text == "":
		return
	_banner.text = text
	var tw := _banner.create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.3)
	tw.tween_interval(1.8)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.6)


func distance() -> float:
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and Combat.is_local_player(p):
			return (p as Node3D).global_position.distance_to(fight.mob.global_position)
	return INF


func _process(delta: float) -> void:
	_check_t -= delta
	if _wanted and _check_t <= 0.0:
		_check_t = 0.3
		var d := distance()
		if d > 75.0:
			if _showing == self:
				_showing = null
		elif not is_instance_valid(_showing) or (_showing != self and d + 3.0 < _showing.distance()):
			_showing = self
	_box.modulate.a = move_toward(_box.modulate.a, 1.0 if _wanted and _showing == self else 0.0, delta * 2.5)
	visible = _box.modulate.a > 0.01
	if not visible:
		if not _wanted:
			set_process(false)
		return
	var mob: Mob = fight.mob
	_fill.value = mob.health / maxf(mob.max_health, 1.0)
	var known := CombatDepth.known_line(mob)
	if _known.text != known:
		_known.text = known
	_state.position.y = 90.0 if known != "" else 68.0
	_poise.value = clampf(mob._poise / maxf(float(mob.def.get("poise", 1.0)), 1.0), 0.0, 1.0)
	for i in _pips.size():
		_pips[i].color = GOLD if i < _pips.size() - int(fight.stage) + 1 else Color(INK, 0.8)
	var word := ""
	if fight.in_transition():
		word = "Unbreakable"
	elif mob.state == Mob.State.STAGGER:
		word = "Broken"
	elif fight.is_open():
		word = "Open"
	if _state.text != word:
		_state.text = word
	if _stone != bool(fight.in_transition()):
		_stone = not _stone
		_fill.material.set_shader_parameter("fill_color", STONE if _stone else CRIMSON)

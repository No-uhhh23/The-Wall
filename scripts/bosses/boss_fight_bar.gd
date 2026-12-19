extends CanvasLayer
## The boss's health at the top of the screen: name, a bar with a notch at
## every stage, a pale ghost of what you just took, its poise in gold
## underneath, and a word when it is open to punish or changes stage.
## Only the nearest fight shows.

const W := 720.0
const CRIMSON := Color(0.62, 0.08, 0.12)
const STONE := Color(0.53, 0.38, 0.42)
const GOLD := Color(0.85, 0.66, 0.3)
const INK := Color(0.1, 0.07, 0.12)

var fight: Node
var marks: Array[ColorRect] = []     # one notch per stage after the first
var _box: Control
var _fill: ColorRect
var _ghost: ColorRect
var _poise: ColorRect
var _state: Label
var _banner: Label
var _pips: Array[ColorRect] = []
var _wanted := false
var _check_t := 0.0
static var _showing: Node


func _ready() -> void:
	name = "BossFightBar"
	layer = 5
	_box = Control.new()
	_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_box.position = Vector2(-W * 0.5, 88)   # under the compass and its labels
	_box.size = Vector2(W, 80)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.modulate.a = 0.0
	add_child(_box)
	_label(String(fight.mob.display_name), 24, Color(1.0, 0.88, 0.62), 0.0)
	_rect(GOLD, Vector2(-3, 33), Vector2(W + 6, 18))
	_rect(INK, Vector2(0, 36), Vector2(W, 12))
	_ghost = _rect(Color(0.95, 0.86, 0.7), Vector2(0, 36), Vector2(W, 12))
	_fill = _rect(CRIMSON, Vector2(0, 36), Vector2(W, 12))
	_rect(INK, Vector2(0, 53), Vector2(W, 4))
	_poise = _rect(GOLD, Vector2(0, 53), Vector2(W, 4))
	var stages: Array = fight.data.stages
	for i in range(1, stages.size()):
		marks.append(_rect(GOLD, Vector2(W * float(stages[i].at) - 1.5, 32), Vector2(3, 20)))
	for i in stages.size():
		_pips.append(_rect(GOLD, Vector2(W + 14 + i * 14, 38), Vector2(8, 8)))
	_state = _label("", 15, GOLD, 58.0)
	_banner = _label("", 30, Color(1.0, 0.9, 0.7), 92.0)
	_banner.modulate.a = 0.0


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
	var f := clampf(mob.health / maxf(mob.max_health, 1.0), 0.0, 1.0) * W
	_fill.size.x = f
	_ghost.size.x = maxf(f, move_toward(_ghost.size.x, f, delta * W * 0.28))
	_poise.size.x = W * clampf(mob._poise / maxf(float(mob.def.get("poise", 1.0)), 1.0), 0.0, 1.0)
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
	_fill.color = STONE if fight.in_transition() else CRIMSON

extends ColorRect
## A forged HUD bar (art/shaders/vital_bar.gdshader). Set `value` (0..1) as often
## as you like: a blow flashes and leaves a pale trail that drains after a beat,
## healing shows where it is going and fills up to it, and with `warn_below`
## it pulses when little is left.
## No class_name on purpose: preload it.

const SH := preload("res://art/shaders/vital_bar.gdshader")

var value := 1.0: set = set_value
var warn_below := 0.0
var warning := 0.0               ## 0..1, for whoever wants to join in

var _m := ShaderMaterial.new()
var _shown := 1.0
var _trail := 1.0
var _hold := 0.0
var _hit := 0.0
var _beat := 0.0
var _fresh := true


func setup(fill: Color, w: float, h: float, frame_h: float, gem := false, notches := 4.0, rim := 3.0) -> void:
	_m.shader = SH
	material = _m
	custom_minimum_size = Vector2(w, h)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for e: Array in [["fill_color", fill], ["half_h", frame_h * 0.5], ["gem", 1.0 if gem else 0.0], ["notches", notches], ["rim", rim], ["size", Vector2(w, h)]]:
		_m.set_shader_parameter(e[0], e[1])
	resized.connect(func() -> void: _m.set_shader_parameter("size", size))


## The next value is shown at once, with no flash (a new target).
func forget() -> void:
	_fresh = true


func set_value(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if _fresh:
		_fresh = false
		_shown = v
		_trail = v
	elif value - v > 0.012:
		_hold = 0.45
		_hit = 1.0
		_trail = maxf(_trail, _shown)
	value = v


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var healing := value > _shown + 0.001
	if healing:
		_shown = minf(value, _shown + maxf((value - _shown) * 5.0, 0.04) * delta)
		_trail = value
		_hold = 0.0
	else:
		_shown = maxf(value, _shown - maxf((_shown - value) * 22.0, 0.2) * delta)
		_hold -= delta
		if _hold <= 0.0:
			_trail = maxf(_shown, _trail - maxf((_trail - _shown) * 4.0, 0.12) * delta)
	_hit = maxf(0.0, _hit - delta * 3.5)
	var low := warn_below > 0.0 and value < warn_below and value > 0.0
	_beat = fmod(_beat + delta * lerpf(1.6, 1.0, value / maxf(warn_below, 0.01)), 1.0) if low else 0.0
	# a heart's two beats, then rest
	var pulse := exp(-pow((_beat - 0.15) / 0.07, 2.0)) + 0.7 * exp(-pow((_beat - 0.38) / 0.08, 2.0))
	warning = move_toward(warning, (0.25 + 0.75 * minf(pulse, 1.0)) if low else 0.0, delta * 6.0)
	var now := [_shown, _trail, 1.0 if healing else 0.0, _hit, warning]
	if now == _given:
		return
	_given = now
	for i in NAMES.size():
		_m.set_shader_parameter(NAMES[i], now[i])


const NAMES: Array[StringName] = [&"value", &"trail", &"healing", &"hit", &"warn"]
var _given := []

extends CanvasLayer
## The bar the town quests draw while you must be quiet or keep to the light,
## the dark closing in from the edges of the screen, and the black of a blink.

const VIGNETTE := "shader_type canvas_item;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.25, 1.0);
	float wave = sin(atan(p.y, p.x) * 7.0 + TIME * 0.7) * 0.025 + sin(atan(p.y, p.x) * 13.0 - TIME * 1.1) * 0.015;
	float r = length(p) + wave;
	float edge = mix(0.95, 0.10, amount);
	COLOR = vec4(0.012, 0.010, 0.022, smoothstep(edge, edge + 0.32, r) * min(amount * 1.6, 0.97));
}"

var value := 0.0            # what the bar shows (tests read it)
var _box: Control
var _fill: ColorRect
var _label: Label
var _dark: ColorRect
var _black: ColorRect


func _ready() -> void:
	layer = 8
	add_to_group(DeathCard.ASIDE)
	_dark = _cover(Color.WHITE)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = VIGNETTE
	_dark.material = m
	_dark.visible = false
	_box = Control.new()
	_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_box.position = Vector2(-150, -270)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_label = Label.new()
	_label.size = Vector2(300, 28)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 17)
	_label.add_theme_color_override("font_color", Color(0.93, 0.94, 0.88))
	_label.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.05, 0.85))
	_label.add_theme_constant_override("outline_size", 6)
	_box.add_child(_label)
	var back := ColorRect.new()
	back.color = Color(0.03, 0.05, 0.06, 0.65)
	back.position = Vector2(0, 32)
	back.size = Vector2(300, 8)
	_box.add_child(back)
	_fill = ColorRect.new()
	_fill.position = Vector2(1, 33)
	_fill.size = Vector2(0, 6)
	_box.add_child(_fill)
	_box.visible = false
	_black = _cover(Color(0.01, 0.01, 0.015))
	_black.modulate.a = 0.0


func _cover(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func bar(text: String, to: float, color: Color) -> void:
	value = to
	_box.visible = true
	_label.text = text
	_fill.size.x = 298.0 * clampf(to, 0.0, 1.0)
	_fill.color = color


func hide_bar() -> void:
	value = 0.0
	_box.visible = false


func dark(amount: float) -> void:
	_dark.visible = amount > 0.01
	(_dark.material as ShaderMaterial).set_shader_parameter("amount", clampf(amount, 0.0, 1.0))


## Eyes shut, `f` happens, eyes open.
func blink(f: Callable, slow := 0.35) -> void:
	var tw := create_tween()
	tw.tween_property(_black, "modulate:a", 1.0, slow)
	await tw.finished
	f.call()
	await get_tree().create_timer(0.25, false).timeout
	var back := create_tween()
	back.tween_property(_black, "modulate:a", 0.0, slow * 1.6)
	await back.finished

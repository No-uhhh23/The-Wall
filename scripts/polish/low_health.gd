extends CanvasLayer
## Under 30% health the edges of the view darken to crimson and you hear your
## heart; the lower you are the faster it goes. Eases off as you heal.
## Slow and soft on purpose: it never flashes.

const Foley := preload("res://scripts/polish/foley.gd")
const FROM := 0.3
const SHADER := """shader_type canvas_item;
uniform float power = 0.0;
uniform float beat = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.75, 1.95);
	float edge = smoothstep(0.48 - beat * 0.05, 1.12, length(p));
	COLOR = vec4(mix(vec3(0.42, 0.015, 0.03), vec3(0.06, 0.0, 0.01), edge), edge * power * (0.72 + beat * 0.2));
}"""

var player: Node3D
var power := 0.0
var _mat := ShaderMaterial.new()
var _rect := ColorRect.new()
var _beat := 1.0      # seconds since the last beat
var _snd := AudioStreamPlayer.new()


func _ready() -> void:
	layer = -1        # under every HUD
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	_rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	add_child(_rect)
	_snd.bus = Foley.bus()
	add_child(_snd)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var h := Combat.health_of(player)
	var want := 0.0
	if h and not Combat.is_dead(player):
		want = clampf((FROM - h.ratio()) / FROM, 0.0, 1.0)
		if want > 0.0:
			want = 0.35 + want * 0.65
	power = move_toward(power, want, delta * 0.9)
	_rect.visible = power > 0.005
	if not _rect.visible:
		return
	_beat += delta
	if _beat > lerpf(1.25, 0.72, power):
		_beat = 0.0
		if DisplayServer.get_name() != "headless":
			_snd.stream = Foley.stream("heart")
			_snd.volume_db = lerpf(-16.0, -5.0, power)
			_snd.play()
	_mat.set_shader_parameter("power", power)
	_mat.set_shader_parameter("beat", exp(-_beat * 5.0) * smoothstep(0.0, 0.08, _beat))

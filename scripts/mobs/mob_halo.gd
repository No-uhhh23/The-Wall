class_name MobHalo
extends MeshInstance3D
## Light round something a creature carries (the False Lamp's lantern, the moon
## a Moon Otter holds in its mouth): one flat, always turned to you, that glows
## after dark and is seen from far off. No real light: it costs one small draw.
## The catalog says {"halo": {"size": metres, "far": metres, "day": 0..1}}, the
## sculpt where it sits. `flare` (0..1) lets an attack throw it wide open.

const SHADER := "
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 color : source_color;
uniform float power = 1.0;
uniform float near_size = 1.0;
varying float far;
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	far = distance(at, CAMERA_POSITION_WORLD);
	// from afar it keeps the size of a star instead of shrinking to nothing
	float s = near_size * (1.0 + far * 0.022);
	vec3 pull = normalize(CAMERA_POSITION_WORLD - at) * min(near_size * 0.35, far * 0.3);
	vec3 p = at + pull + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float soft = max(1.0 - r, 0.0);
	ALBEDO = color * (soft * soft * soft * 0.75 + exp(-r * r * 90.0) * 0.8) * power;
}"

const PAINTED := "
shader_type spatial;
render_mode unshaded;
void fragment() { ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(1.7)) * 1.05; }"

static var _painted: ShaderMaterial
static var _shader: Shader
static var _quad: QuadMesh

var flare := 0.0
var rig: MobRig
var _mat := ShaderMaterial.new()
var _power := 0.0
var _day := 0.15
var _strength := 1.0
var _t := randf() * 9.0


static func on(to: MobRig, at: Vector3, bone: Node3D) -> MobHalo:
	var c: Dictionary = to.def.get("halo", {})
	if c.is_empty():
		return null
	var h := lamp(bone, at, to.def.colors.glow, c)
	if h != null:
		h.rig = to
	return h


## The same light for a thing that is no creature (RimHomes).
static func lamp(bone: Node3D, at: Vector3, color: Color, c: Dictionary) -> MobHalo:
	if DisplayServer.get_name() == "headless":
		return null
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE * 2.0
	var h := MobHalo.new()
	h.name = "Halo"
	h.mesh = _quad
	h.position = at
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.custom_aabb = AABB(Vector3.ONE * -6.0, Vector3.ONE * 12.0)
	h.visibility_range_end = float(c.get("far", 120.0))
	h.visibility_range_end_margin = 15.0
	h.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	h._day = float(c.get("day", 0.15))
	h._strength = float(c.get("strength", 1.0))
	h._mat.shader = _shader
	h._mat.set_shader_parameter("color", color)
	h._mat.set_shader_parameter("near_size", float(c.get("size", 1.0)))
	h.material_override = h._mat
	bone.add_child(h)
	return h


## A thing that shines by itself and has a face (the otter's moon).
static func painted() -> ShaderMaterial:
	if _painted == null:
		_painted = ShaderMaterial.new()
		_painted.shader = Shader.new()
		_painted.shader.code = PAINTED
	return _painted


func _process(delta: float) -> void:
	_t += delta
	var dead := rig != null and rig.dead
	var want := 0.0 if dead else lerpf(_day, 1.0, WorldTime.night_amount())
	want *= 0.92 + 0.05 * sin(_t * 7.0) + 0.03 * sin(_t * 17.3)
	_power = lerpf(_power, want, 1.0 - exp(-delta * (3.0 if dead else 6.0)))
	_mat.set_shader_parameter("power", (_power + flare * 2.2) * _strength)
	visible = _power + flare > 0.01

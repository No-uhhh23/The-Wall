shader_type spatial;
// The Duel Ring's floor (tools/duel/ring.py): the seal with its two dragons, or, with RING, the band of words and the
// steps round it. look = paint and, in alpha, where fire can run; lean = how the stone leans along x (upper half) and z
// (lower half); flow = when the fire gets there. duel_arena.gd moves `wave` and `power`.
render_mode cull_back;
#include "res://art/shaders/include/style_noise.gdshaderinc"
global uniform float night_amount;
global uniform vec2 rain_wet;
uniform sampler2D look : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lean : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flow : filter_linear;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;      // the dressed face of a stone, close by
uniform bool steps = false;
uniform vec2 size = vec2(17.3, 4.85);      // metres to the whole picture, along and out
uniform float wave = 0.0;       // how far the fire has come, 0 .. 1 over the seal, 1 .. 2 over the ring and up the steps
uniform float power = 0.0;      // how hard it burns
varying vec3 v_p;
varying vec3 v_w;      // the same, as the town lies
#include "res://art/shaders/include/duel_light.gdshaderinc"

void vertex() {
	v_p = VERTEX;
	v_w = mat3(MODEL_MATRIX) * VERTEX;
	v_shape = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float soft(vec2 p) { return sn_noise(p); }

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec2 uv = UV;
	vec2 dx = dFdx(uv), dy = dFdy(uv);
	float v = steps ? clamp(uv.y, 0.002, 0.998) : uv.y;
	vec4 c = textureGrad(look, vec2(uv.x, v), dx, dy);
	vec2 half_ = vec2(1.0, 0.5);
	vec2 a = vec2(textureGrad(lean, vec2(uv.x, v * 0.5), dx * half_, dy * half_).r, textureGrad(lean, vec2(uv.x, v * 0.5 + 0.5), dx * half_, dy * half_).r);
	a = (a - 0.502) * 3.2;
	float far = length(VERTEX);
	float near = 1.0 - smoothstep(3.0, 11.0, far);
	vec4 g = near > 0.0 ? texture(grain, steps ? uv * size * 0.62 : v_p.xz * 0.62) : vec4(0.5, 0.5, 0.5, 0.8);
	vec2 fine = (g.xy - 0.5) * vec2(1.0, -1.0) * near * 0.6;
	vec3 n;
	if (steps) {
		vec2 o = normalize(v_p.xz);
		vec3 body = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
		body = normalize(body * mat3(MODEL_MATRIX));      // the stands are turned copies
		vec3 along = vec3(-o.y, 0.0, o.x);
		if (abs(dot(along, body)) > 0.8) along = vec3(o.x, 0.0, o.y);      // the end of a bank of seats
		vec3 on = normalize(cross(body, along));      // over the treads outward, up the fronts, down the back
		n = normalize(mat3(MODEL_MATRIX) * (body - along * (a.x * 1.7 + fine.x) - on * (a.y * 1.7 + fine.y)));
	} else {
		n = normalize(vec3(-a.x * 1.9 - fine.x, 1.0, -a.y * 1.9 - fine.y));
	}
	NORMAL = normalize(mat3(VIEW_MATRIX) * (steps ? n : mat3(MODEL_MATRIX) * n));
	vec3 col = c.rgb * mix(1.0, 0.72 + 0.56 * g.z, near * 0.45) * mix(1.0, 0.55 + 0.5 * g.a, near * 0.5);
	col *= mix(1.0, 0.60, smoothstep(0.16, 0.55, dot(c.rgb, vec3(0.33))));      // the pale dragon is old bone, not chalk
	float wet = rain_wet.x;
	col *= mix(1.0, 0.60, wet);
	float bright = dot(c.rgb, vec3(0.33));
	v_gloss = mix(0.16 * smoothstep(0.10, 0.5, 1.0 - bright), 0.85, wet);

	// ---- fire under the stone
	float when = steps ? 1.0 : texture(flow, uv).r * 0.95;
	float r = length(v_p.xz);
	if (steps) {
		float turn = abs(atan(v_p.x, abs(v_p.z))) / 1.5708;      // from the ends where the two stand, round to the gaps
		when += r < 9.5 ? 0.06 + 0.50 * turn : 0.55 + min(0.42 * (r - 9.5) / 3.0, 0.43);
	}
	float cold = steps ? smoothstep(0.35, -0.35, v_w.z / max(length(v_w.xz), 0.1) * 2.0) : texture(flow, uv).g;      // the pale dragon burns gold, the black one cold
	cold = mix(0.5, cold, smoothstep(0.3, 1.1, r));
	float here = smoothstep(0.0, 0.05, wave - when);
	float front = exp(-pow((wave - when) / 0.05, 2.0)) * step(0.001, wave) * step(wave, 1.999);
	float t = mod(TIME, 1000.0);
	float live = 0.55 + 0.75 * soft(v_p.xz * 1.7 + vec2(t * 0.35, -t * 0.22)) * (0.6 + 0.8 * soft(v_p.xz * 7.0 - vec2(t * 0.9, t * 0.6)));
	float coal = soft(v_p.xz * 5.0 + 9.0);
	float torn = soft(v_p.xz * 2.3 + 31.0) * 0.6 + soft(v_p.xz * 9.0 - 7.0) * 0.4;      // no line burns evenly: here a thread, there a pool, there nothing
	float cut = c.a * smoothstep(0.02, 0.5, c.a - 0.26 * smoothstep(0.45, 0.22, torn)) * mix(0.80, 1.45, smoothstep(0.3, 0.7, torn));
	float idle = mix(0.010, 0.16, night_amount) * smoothstep(0.28, 0.75, soft(v_p.xz * 0.55 + vec2(t * 0.045, 0.0))) * smoothstep(0.25, 0.7, coal + 0.25);
	float burn = idle + here * power * live + front * max(power, 0.3) * 2.2;
	float core = smoothstep(0.35, 0.95, cut);
	vec3 heat = mix(vec3(0.85, 0.10, 0.012), vec3(1.0, 0.36, 0.055), smoothstep(0.15, 0.6, cut * (0.5 + burn)));
	heat = mix(heat, vec3(1.0, 0.72, 0.30), core * smoothstep(0.5, 1.4, burn * (0.6 + 0.6 * coal)));
	vec3 ice = mix(vec3(0.012, 0.09, 0.75), vec3(0.05, 0.36, 1.0), smoothstep(0.15, 0.6, cut * (0.5 + burn)));
	ice = mix(ice, vec3(0.42, 0.82, 1.0), core * smoothstep(0.5, 1.4, burn * (0.6 + 0.6 * coal)));
	heat = mix(heat, ice, cold);
	float hot = cut * cut * (3.0 - 2.0 * cut);
	// its light on the stone beside it: the same picture, blurred
	float halo = textureLod(look, vec2(uv.x, v), 4.5).a * 0.55 + textureLod(look, vec2(uv.x, v), 6.0).a * 0.6;
	EMISSION = heat * hot * burn * 4.4 + mix(vec3(1.0, 0.30, 0.05), vec3(0.06, 0.34, 1.0), cold) * halo * burn * (0.35 + 0.9 * torn) * (0.25 + col * 2.6) * 1.35;
	ALBEDO = col * (1.0 - 0.55 * hot);
	ROUGHNESS = mix(0.92, 0.45, wet);
	SPECULAR = mix(0.12, 0.5, wet);
	}
}

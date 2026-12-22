shader_type spatial;
// The Wall: boss bodies. Same soft toon light as toon_soft, with vertex
// colours, painterly breakup in the part's own space (so it never swims on a
// moving boss), and glowing cracks: vertex alpha says where cracks may open,
// `heat` (0 calm .. 3 raging) says how far, so a boss visibly splits open as
// its fight goes on. `flare` is the tell: the whole crack network lights up
// in `flare_color` while a blow winds up.
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/dark_floor.gdshaderinc"

group_uniforms surface;
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 16.0) = 0.0;
uniform float paint_strength : hint_range(0.0, 1.0) = 0.2;
// Noise per unit in part space (bosses are built at size 1, then scaled).
uniform float paint_scale : hint_range(0.01, 60.0) = 7.0;
// Long scratches and pits: 0 for skin, ~0.5 for metal.
uniform float wear : hint_range(0.0, 1.0) = 0.0;
group_uniforms cracks;
uniform vec4 crack_color : source_color = vec4(1.0, 0.5, 0.15, 1.0);
uniform float crack_scale : hint_range(0.5, 40.0) = 6.0;
uniform float heat : hint_range(0.0, 4.0) = 0.4;
uniform vec4 flare_color : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform float flare : hint_range(0.0, 2.0) = 0.0;
group_uniforms;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_obj;
varying vec3 v_obj_n;

void vertex() {
	v_obj = VERTEX;
	v_obj_n = NORMAL;
}

void fragment() {
	vec3 c = dark_floor(base_color.rgb * COLOR.rgb, 0.12);
	vec3 an = normalize(v_obj_n);
	float n = sn_triplanar(v_obj * paint_scale, an);
	v_paint = n;
	float k = (n - 0.5) * 2.0 * paint_strength;
	c *= 1.0 + k;
	c = mix(c, c * vec3(1.06, 1.0, 0.9), clamp(k, -1.0, 1.0));
	if (wear > 0.0) {
		float pit = sn_noise(v_obj.xy * 38.0 + v_obj.z * 23.0);
		float scratch = sn_noise(vec2(v_obj.x * 90.0 + v_obj.z * 70.0, v_obj.y * 7.0));
		c *= 1.0 - wear * 0.45 * smoothstep(0.62, 0.8, pit);
		c += wear * 0.10 * smoothstep(0.78, 0.92, scratch);
	}
	vec3 emit = emission_color.rgb * emission_energy;
	float mask = COLOR.a;
	if (mask > 0.01) {
		// Cracks follow the zero line of two noises: thin, branching, closed.
		vec3 q = v_obj * crack_scale;
		float a = sn_triplanar(q, an) - 0.5;
		float b = sn_triplanar(q * 1.9 + 7.3, an) - 0.5;
		float line = min(abs(a), abs(b) * 1.6);
		float width = mask * (0.010 + 0.013 * min(heat, 2.0) + 0.006 * flare);
		float crack = 1.0 - smoothstep(width * 0.45, width, line);
		float halo = (1.0 - smoothstep(width, width * 4.0, line)) * 0.16;
		float pulse = 0.85 + 0.15 * sin(TIME * 2.4 + v_obj.y * 5.0);
		vec3 hot = mix(crack_color.rgb, flare_color.rgb, clamp(flare, 0.0, 1.0) * 0.7);
		float power = heat * 1.0 + flare * 0.7;
		c = mix(c, c * 0.3, crack * step(power, 0.25));
		emit += hot * (crack * 1.6 + halo) * power * pulse * mask;
	}
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	emit += moon_fill(c, dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
	EMISSION = emit;
}

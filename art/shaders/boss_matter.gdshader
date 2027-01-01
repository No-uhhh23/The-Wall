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
// 0 alive .. 1 dying: emission_color only shows in seams that tear open.
uniform float burst : hint_range(0.0, 1.0) = 0.0;
uniform float paint_strength : hint_range(0.0, 1.0) = 0.2;
// Noise per unit in part space (bosses are built at size 1, then scaled).
uniform float paint_scale : hint_range(0.01, 60.0) = 7.0;
// Long scratches and pits: 0 for skin, ~0.5 for metal.
uniform float wear : hint_range(0.0, 1.0) = 0.0;
// 0 stone, bark, horn  1 forged metal  2 ice and glass.
uniform int matter = 0;
group_uniforms cracks;
uniform vec4 crack_color : source_color = vec4(1.0, 0.5, 0.15, 1.0);
uniform float crack_scale : hint_range(0.5, 40.0) = 6.0;
uniform float heat : hint_range(0.0, 4.0) = 0.4;
uniform vec4 flare_color : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform float flare : hint_range(0.0, 2.0) = 0.0;
group_uniforms;

#define TOON_GLOSS
#define TOON_SHEEN
#define TOON_RIM_BODY
#define TOON_SELF_SHADE v_body
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_obj;
varying vec3 v_obj_n;

void vertex() {
	v_obj = VERTEX;
	v_obj_n = NORMAL;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 c = dark_floor(base_color.rgb * COLOR.rgb, matter == 1 ? 0.07 : 0.10);
	vec3 an = normalize(v_obj_n);
	float n = sn_triplanar(v_obj * paint_scale, an);
	float k = (n - 0.5) * 2.0 * paint_strength;
	float near = 1.0 - smoothstep(12.0, 30.0, length(VERTEX));
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float h = n;            // relief
	float depth = 0.012;
	v_gloss = 0.05;
	v_tight = 9.0;
	c *= 1.0 + k;
	if (matter == 1) {
		// Beaten by hand: shallow hammer marks, pits where the rust got in, and
		// bare bright scratches where something hit it.
		float beat = sn_triplanar(v_obj * 21.0, an);
		float old = smoothstep(0.52, 0.74, sn_triplanar(v_obj * 5.0 + 3.0, an));
		float pit = smoothstep(0.60, 0.78, sn_noise(v_obj.xy * 47.0 + v_obj.z * 29.0));
		float scratch = smoothstep(0.84, 0.94, sn_noise(vec2(v_obj.x * 95.0 + v_obj.z * 70.0, v_obj.y * 9.0)));
		float lum = dot(c, vec3(0.3, 0.6, 0.1));
		c *= 0.72 + 0.42 * beat;
		c = mix(c, vec3(0.105, 0.058, 0.034) + c * 0.35, wear * old * (0.45 + 0.55 * pit));
		c *= 1.0 - wear * 0.55 * pit;
		c += (0.06 + lum * 0.35) * scratch * wear * near;
		h = beat * 0.7 - pit * 0.3;
		depth = 0.010;
		v_gloss = (1.0 - 0.75 * old) * (1.0 - pit);
		v_tight = 38.0;
	} else if (matter == 2) {
		// You look into it: dark and deep where it faces you, milky where it
		// thins out at the edge, with old cracks and bubbles hanging inside.
		vec3 inside = v_obj * 7.0 - VIEW * 0.55;
		float veil = sn_triplanar(inside, an);
		float seam = 1.0 - smoothstep(0.0, 0.045, abs(sn_triplanar(inside * 0.7 + 9.0, an) - 0.5));
		float thin = pow(1.0 - facing, 1.6);
		float lum = dot(c, vec3(0.3, 0.6, 0.1));
		c = mix(c * c * 0.75, c, 0.30 + 0.55 * thin + 0.30 * smoothstep(0.45, 0.8, veil));
		c = mix(c, mix(c, vec3(0.80, 0.86, 0.90), 0.6) * (0.55 + lum), seam * 0.45 + 0.35 * thin);
		h = 0.5;
		v_gloss = 1.0;
		v_tight = 80.0;
	} else {
		float grain = sn_triplanar(v_obj * 30.0, an);
		c *= 0.80 + 0.40 * mix(0.5, grain, near);
		c *= vec3(1.0) + vec3(0.16, 0.02, -0.14) * (sn_triplanar(v_obj * 2.6 + 5.0, an) - 0.5);
		h = n * 0.6 + grain * 0.4;
	}
	v_paint = n;
	v_body = NORMAL;
	if (near > 0.01) {
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		float hs = h * depth * near;
		vec3 r1 = cross(dpy, NORMAL);
		vec3 r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		vec3 slope = sign(det) * (dFdx(hs) * r1 + dFdy(hs) * r2);
		slope *= smoothstep(0.05, 0.45, dot(NORMAL, VIEW));      // seen edge-on a hair is thinner than a pixel, and only flickers
		NORMAL = normalize(abs(det) * NORMAL - sn_tilt(slope, det));
	}
	vec3 emit = emission_color.rgb * emission_energy;
	if (burst > 0.001) {
		// Dying: the light breaks out along seams that widen and run together. What
		// lies between them stays stone, iron and shadow.
		vec3 bq = v_obj * paint_scale * 0.45;
		float seam = abs(sn_triplanar(bq, an) - 0.5);
		float where = smoothstep(0.38, 0.66, sn_triplanar(bq * 0.37 + 21.0, an) + 0.10 * burst);
		float open_to = 0.003 + 0.042 * burst * burst * where;
		float core = (1.0 - smoothstep(open_to * 0.3, open_to, seam)) * where;
		emit *= core * core * 1.2 + 0.16 * where * exp(-seam * 16.0) * burst;
		c *= 1.0 - 0.45 * burst * (1.0 - core);
	}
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
	EMISSION = emit;
}      // FIRST_PASS
}

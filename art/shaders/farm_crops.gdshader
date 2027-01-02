shader_type spatial;
// The Wall: what the farms outside the town grow (scripts/outpost/reach/places/farm_crops.gd). Nobody has seen these
// plants elsewhere: gourds that float, leaves like sails, grain with ribbons for ears, roots like upturned boats.
// COLOR = the plant's own colour; its alpha = how much of the instance's dye goes in.
// UV = (along the leaf or the skin, how loosely this part hangs).
// UV2.x = metres this part swings with the whole plant. UV2.y = metres out along a ribbon: laid downwind here.
render_mode cull_disabled, depth_draw_opaque, world_vertex_coords;

#include "res://art/shaders/include/plant_motion.gdshaderinc"
#include "res://art/shaders/include/plant_wake.gdshaderinc"
#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

uniform float mottle = 0.5;        // blotches on the skin
uniform float veins = 0.0;         // ribs of a big leaf, across UV.x
uniform float sheer = 0.0;          // thin as a flag: both sides take the same light
uniform float rough = 0.0;          // skin of a root: wrinkles, pores, earth still clinging low down
uniform float supple = 1.0;        // how far it gives way to whoever walks through

varying vec3 v_col;
varying vec3 v_nrm;
varying vec3 v_at;
varying float v_along;
varying float v_loose;
varying vec2 v_out;      // metres out along a ribbon, metres above the foot

vec3 to_linear(vec3 c) {
	return pow(c, vec3(2.2));
}

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 c = to_linear(COLOR.rgb);
	v_col = mix(c, c * to_linear(INSTANCE_CUSTOM.rgb) * 1.35, COLOR.a);
	v_nrm = NORMAL;
	v_along = UV.x;
	v_loose = UV.y;
	v_out = vec2(UV2.y, VERTEX.y - foot.y);
	v_at = VERTEX - foot + fract(foot.zxz * 0.173) * 40.0;
	float t = plant_wind.w;
	float g = plant_gust(foot.xz) * plant_wind.z;
	float own = fract(dot(foot.xz, vec2(0.317, 0.731))) * 6.2832;
	vec3 w = vec3(plant_wind.x, 0.0, plant_wind.y);
	vec3 across = vec3(-plant_wind.y, 0.0, plant_wind.x);
	vec3 lean = w;      // the flags veer, but what they hang on leans with its plant
	vec3 lean2 = across;
	if (UV2.y > 0.0) {
		float veer = (own - 3.1416) * 0.16;      // no two fly quite the same way
		w = vec3(w.x * cos(veer) - w.z * sin(veer), 0.0, w.x * sin(veer) + w.z * cos(veer));
		across = vec3(-w.z, 0.0, w.x);
		// a ribbon: it runs out downwind from where it is tied, in waves that grow toward its end
		float d = UV2.y;
		float beat = d * 9.0 - t * (4.2 + 2.0 * g) + own + dot(foot.xz, w.xz) * 0.6;
		float droop = mix(0.95, 0.35, clamp(g * 1.4, 0.0, 1.0));
		VERTEX += w * d * (1.0 - 0.18 * droop) - vec3(0.0, d * d * droop, 0.0);
		VERTEX += across * sin(beat) * 0.13 * d + vec3(0.0, sin(beat * 0.7 + 1.3) * 0.11 * d, 0.0);
		float half_ = UV.x - 1.0;      // hollow along its rib, and rolled at the fly
		VERTEX += across * (half_ * half_ * (0.018 + 0.16 * d) - 0.05 * d * sin(d * 7.0 + own));
		v_nrm = normalize(across * (0.7 - 0.34 * half_) + w * (cos(beat) * -0.38 - 0.22 * half_) + vec3(0.0, 0.80, 0.0));      // (mostly its plant's light: each leaf with its own made stripes)
	}
	// the whole plant leans and comes back, each on its own beat
	VERTEX += (lean * (0.30 + 0.75 * g + 0.25 * sin(t * 0.9 + own)) + lean2 * 0.34 * sin(t * 0.63 + own * 1.7)) * UV2.x
			+ vec3(0.0, (sin(t * 0.8 + own * 2.3) * 0.16 - 0.10 * g) * UV2.x, 0.0);
	float ph = dot(v_at, vec3(5.1, 3.7, 4.3));
	VERTEX += vec3(sin(t * 3.1 + ph), sin(t * 2.6 + ph * 1.3) * 0.6, cos(t * 2.8 + ph)) * 0.008 * UV.y * (0.4 + g);
	VERTEX = wake_bend(VERTEX, foot, wake_lean(foot) * supple, 2.0);
}

void fragment() {
	vec3 c = v_col;
	float blot = sn_noise(v_at.xy * 7.0 + v_at.z * 5.0) * 0.6 + sn_noise(v_at.zy * 19.0 + v_at.x * 11.0) * 0.4;
	float fine = sheer > 0.5 ? 0.5 : sn_noise(v_at.xz * 61.0 + v_at.y * 47.0);
	c *= mix(1.0, 0.62 + 0.76 * blot, mottle) * (0.93 + 0.14 * fine);
	c = mix(c, c * vec3(1.16, 0.92, 0.66), smoothstep(0.62, 0.8, blot) * mottle * 0.8);      // sun-scald
	if (veins > 0.0 && (rough < 0.5 || v_loose > 0.1)) {
		float r = abs(fract(v_along * 9.0) - 0.5) * 2.0;
		c *= 1.0 - veins * 0.30 * smoothstep(0.72, 0.98, r);
		c *= 1.0 - veins * 0.12 * smoothstep(0.5, 0.75, sn_noise(vec2(v_along * 70.0, v_at.y * 9.0)));
	}
	float px = max(length(dFdx(v_at)), length(dFdy(v_at)));
	float near = 1.0 - smoothstep(0.003, 0.014, px);
	if (sheer > 0.5 && v_out.x > 0.0) {      // a flag: veins running out to its fly, thin patches, a dry and ragged hem
		float s = v_along - 1.0;      // -1 .. 1 across it
		float fan = s * 5.5 + 0.5 * sin(v_out.x * 9.0 + s * 3.0);
		float vein = abs(fract(fan) - 0.5) * 2.0;
		c *= 1.0 - 0.26 * smoothstep(0.66, 0.97, vein) * near;
		c *= 1.0 + near * (0.30 * smoothstep(0.075, 0.03, abs(s)) - 0.42 * smoothstep(0.05, 0.0, abs(s - 0.10)));      // the rib stands up: lit along its back, dark beside it
		float thread = sn_noise(vec2(s * 21.0 + 1.5 * sin(v_out.x * 5.0), v_out.x * 2.2));
		c *= 0.86 + 0.28 * mix(0.5, thread, near * 0.6);
		float thin = smoothstep(0.60, 0.78, sn_noise(vec2(s * 2.4 + fract(v_at.x) * 9.0, v_out.x * 11.0) + 5.0));
		c = mix(c, c * vec3(1.45, 1.22, 0.98), thin * 0.16);
		float hem = smoothstep(0.70, 1.0, abs(s) + 0.5 * (sn_noise(vec2(v_out.x * 46.0, s * 3.0 + v_at.z)) - 0.5));
		c = mix(c, vec3(0.115, 0.066, 0.046), hem * 0.55);
	}
	if (rough > 0.0) {
		float wrinkle = sn_noise(vec2(v_at.z * 62.0 + 5.0 * sn_noise(v_at.xy * 11.0), v_at.x * 9.0 + v_at.y * 9.0));
		float pore = sn_noise(v_at.xz * 140.0 + v_at.y * 120.0);
		float body = 1.0 - smoothstep(0.24, 0.42, v_out.y);
		c *= 1.0 - rough * near * body * (0.34 * smoothstep(0.52, 0.74, wrinkle) + 0.22 * smoothstep(0.60, 0.75, pore));
		float clod = sn_noise(v_at.xz * 21.0 + v_at.y * 17.0) * 0.6 + pore * 0.4;
		c = mix(c, vec3(0.060, 0.030, 0.015) * (0.6 + 0.9 * clod), rough * smoothstep(0.20, 0.02, v_out.y + (clod - 0.5) * 0.24) * 0.85);
		c *= 1.0 - 0.30 * rough * near * smoothstep(0.55, 0.72, sn_noise(v_at.xy * 52.0 + v_at.z * 47.0));      // flecks up the stems
		if (v_loose < 0.1) {      // skin of the prow and the ribs: wrinkled across, as an elephant's trunk is, and scabbed
			float fold = sn_noise(vec2(v_at.y * 95.0 + 3.0 * sn_noise(v_at.xz * 30.0 + v_at.y * 20.0), (v_at.x + v_at.z) * 14.0));
			c *= 1.0 - 0.30 * near * smoothstep(0.50, 0.78, fold);
			c = mix(c, vec3(0.20, 0.135, 0.085), 0.55 * near * smoothstep(0.64, 0.76, sn_noise(v_at.xz * 33.0 + v_at.y * vec2(29.0, 41.0) + 8.0)));
		}
	}
	v_paint = blot;
	ALBEDO = c;
	NORMAL = normalize((VIEW_MATRIX * vec4(v_nrm, 0.0)).xyz);
	if (!FRONT_FACING && sheer < 0.5) NORMAL = mix(NORMAL, -NORMAL, 0.55);
	NORMAL = normalize(NORMAL);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

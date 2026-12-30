shader_type spatial;
render_mode fog_disabled, cull_disabled;
// Trees of the forests below, drawn only while someone looks through a lens, and
// the woods on the floating islands.
// Mesh COLOR: r = shade in the crown, g = 1 leaf / 0 bark. INSTANCE_CUSTOM = tint.

#include "res://scenes/vista/materials/vista_common.gdshaderinc"
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

uniform vec2 reach = vec2(8500.0, 10000.0);

varying vec3 wp;
varying vec3 wn;
varying flat vec3 tint;
varying vec2 kind;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	kind = COLOR.rg;
	tint = INSTANCE_CUSTOM.rgb;
	float far = 1.0 - smoothstep(reach.x, reach.y, distance(foot, CAMERA_POSITION_WORLD));
	VERTEX *= vec3(1.0, far, 1.0) * step(0.02, far);
	VERTEX.x += sin(TIME * 0.9 + foot.x * 0.011 + foot.z * 0.017) * 0.012 * VERTEX.y;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float boughs(vec3 p) {
	return texture(cloud_noise, vec2(p.x + p.z * 0.73, p.y + (p.z - p.x) * 0.31) / 17.0).r;
}

void fragment() {
	bool is_leaf = kind.y > 0.5;
	vec3 n = normalize(wn);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - wp);
	float px = length(fwidth(wp));
	float seen = 1.0 - smoothstep(1.2, 5.0, px);      // a bough is some two metres wide
	float b = boughs(wp);
	if (is_leaf) {
		// The crown frays into twigs at its outline instead of ending on a polygon's edge.
		float rim = 1.0 - abs(dot(n, to_eye));
		if (b < 0.5 * smoothstep(0.35, 0.95, rim) * seen + 0.08) {
			discard;
		}
		// Boughs: each lump of leaves turns its own way.
		vec3 tilt = vec3(b - boughs(wp + vec3(1.1, 0.0, 0.0)), b - boughs(wp + vec3(0.0, 1.1, 0.0)), b - boughs(wp + vec3(0.0, 0.0, 1.1)));
		n = normalize(n + tilt * 5.0 * seen);
	}
	vec3 leaf = pow(tint, vec3(2.2)) * 1.9;
	float sun = smoothstep(-0.25, 0.8, dot(n, normalize(sun_dir)));
	// Blue-green in its own shade, yellower where the sun goes through.
	leaf *= mix(vec3(0.34, 0.46, 0.52), vec3(0.98, 0.90, 0.66), sun);
	leaf *= mix(1.0, 0.45 + 1.1 * b, 0.4 + 0.6 * seen);
	vec3 c = mix(vec3(0.05, 0.035, 0.022), leaf, step(0.5, kind.y)) * mix(0.35, 1.2, kind.x);
	float h = vista_haze(wp, CAMERA_POSITION_WORLD);
	v_paint = b;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c * vista_cloud_shadow(wp, TIME) * (1.0 - h);
	EMISSION = haze_color * h;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}

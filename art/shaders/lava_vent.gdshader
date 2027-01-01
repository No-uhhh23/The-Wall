shader_type spatial;
// The Wall: a lava vent (BeyondFeatures.lava_vent). One skin of slag; where
// the vertex colour says it is hot the crust breaks into drifting plates and
// the melt shows between them, brightest where it is freshest.
// COLOR.r = heat, g = way down from the crater, b = in a stream.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/terrain_common.gdshaderinc"

uniform float speed = 0.05;
uniform float power = 2.4;
varying vec3 v_w;
varying vec3 v_n;
varying vec3 v_o;
varying vec4 v_c;
varying flat float v_seed;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_o = VERTEX;
	v_c = COLOR;
	v_seed = fract(dot(MODEL_MATRIX[3].xyz, vec3(0.731, 0.113, 0.417)));
}

vec3 melt(float t) {
	// dull red, orange, yellow; never white
	vec3 c = mix(vec3(0.16, 0.008, 0.002), vec3(0.95, 0.13, 0.012), smoothstep(0.05, 0.45, t));
	return mix(c, vec3(1.0, 0.46, 0.08), smoothstep(0.45, 1.0, t));
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_n);
	float dist = length(VERTEX);
	float detail = 1.0 - smoothstep(45.0, 90.0, dist);
	Surf r = rock_tri(L_BASALT, v_w, dFdx(v_w), dFdy(v_w), n, 2.3, vec2(v_seed * 31.0), detail, 1.5);
	vec4 big = noise4(v_w.xz + v_w.y * 0.7, 7.0);
	vec4 mid = noise4(v_w.xz * 1.1 + v_w.y * 0.9, 2.1);
	float grey = dot(r.albedo, vec3(0.333));
	vec3 slag = mix(vec3(grey), r.albedo, 0.35) * mix(vec3(0.50, 0.48, 0.50), vec3(0.85, 0.60, 0.48), smoothstep(0.45, 0.75, big.g));
	// ash settles on what lies flat, sulphur crusts the lip
	vec3 ash = texture(albedo_height, vec3(v_w.xz / 3.0, float(L_ASH))).rgb * GROUND_TINT[5];
	float down = v_c.g;
	float settle = smoothstep(0.55, 0.95, n.y + (big.g - 0.5) * 0.7) * smoothstep(0.45, 0.9, down);
	// the foot runs out into the ground it stands on, in tongues
	settle = max(settle, smoothstep(0.52, 0.72, down + (mid.r - 0.5) * 0.22 + (big.b - 0.5) * 0.25));
	// the ground round it is burnt black, and greys out to ash at the edge
	float burnt = smoothstep(0.42, 0.62, down) * (1.0 - smoothstep(0.74, 0.96, down + (mid.b - 0.5) * 0.3));
	slag = mix(slag, ash * mix(vec3(1.0), vec3(0.24, 0.20, 0.20), burnt), settle * (1.0 - v_c.b * 0.8));
	slag = mix(slag, vec3(0.55, 0.42, 0.14), smoothstep(0.56, 0.74, mid.r) * (1.0 - smoothstep(0.24, 0.42, down)) * 0.55);

	// the melt: plates of skin drift down the stream, or turn slowly in the pool
	vec2 radial = normalize(v_o.xz + 1e-4);
	float rho = length(v_o.xz);
	float t = TIME * speed;
	float across = atan(v_o.z, v_o.x);
	vec2 uv = v_c.b > 0.35 ? vec2(across * rho * 0.42, rho * 0.30 - t * 3.0) : v_o.xz * 0.30 + vec2(sin(t), cos(t * 0.8)) * 0.35;
	uv += (mid.gb - 0.5) * 0.16;
	vec4 p1 = texture(noise_tex, uv * 0.42 + v_seed);
	vec4 p2 = texture(noise_tex, uv * 1.10 - v_seed);
	float seam = 1.0 - smoothstep(0.0, 0.16, abs(p1.g - 0.5) * 0.9 + abs(p2.r - 0.5) * 0.55);
	float plates = smoothstep(0.32, 0.62, p2.g * 0.55 + p1.b * 0.45);
	float edge = v_c.r + (mid.b - 0.5) * 0.35 + (r.height - 0.5) * 0.25;
	float hot = smoothstep(0.34, 0.62, edge);
	float fresh = v_c.r * (1.0 - 0.75 * smoothstep(0.35, 1.0, down));
	float temp = clamp(fresh * (1.0 - plates * 0.72) + seam * 0.55, 0.0, 1.0) * hot;
	// cracks in the cold crust near a stream still show red
	float vein = 1.0 - smoothstep(0.0, 0.035, abs(mid.g - 0.5));
	float near_heat = smoothstep(0.02, 0.35, v_c.r) * (1.0 - hot);
	float lip = (1.0 - smoothstep(0.22, 0.42, down)) * smoothstep(0.5, 0.62, big.b) * (1.0 - hot);
	temp = max(temp, vein * max(near_heat * 0.7, lip * 0.5));

	vec3 crust = vec3(0.035, 0.028, 0.03) + slag * 0.12;
	ALBEDO = mix(slag, crust, hot);
	float breathe = 0.9 + 0.1 * sin(TIME * 0.9 + v_seed * 20.0 + rho);
	EMISSION = melt(temp) * smoothstep(0.03, 0.2, temp) * power * breathe * (0.35 + temp);
	// the pool lights the inside of the lip
	EMISSION += vec3(0.9, 0.16, 0.02) * 0.35 * (1.0 - smoothstep(0.12, 0.25, down)) * (1.0 - hot);
	ROUGHNESS = mix(clamp(r.rough, 0.5, 1.0), 0.45, hot);
	SPECULAR = 0.35;
	AO = mix(0.45, 1.0, r.height);
	AO_LIGHT_AFFECT = 0.4;
	NORMAL = normalize((VIEW_MATRIX * vec4(r.n, 0.0)).xyz);
}      // FIRST_PASS
}

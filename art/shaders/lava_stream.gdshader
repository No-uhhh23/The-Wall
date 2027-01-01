shader_type spatial;
// Lava streams on the flanks of the Cinder Horn (rim_crater.gd). One skin: banks of slag, and between
// them melt that drags its cooling crust along. COLOR.r = how much of the bed lies open (it closes from the banks inwards), g = way down, b = 0 middle .. 0.43 where the bank begins .. 1 its outer foot.
// UV in metres: across, along.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/terrain_common.gdshaderinc"

varying vec3 v_w;
varying vec3 v_n;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = NORMAL;
	// From afar the land is drawn coarser and would swallow it: lean towards the eye.
	vec3 to = CAMERA_POSITION_WORLD - v_w;
	float d = length(to);
	VERTEX += to / d * max(d - 150.0, 0.0) * 0.022;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float dist = length(VERTEX);
	vec3 n = normalize(v_n);
	float detail = 1.0 - smoothstep(60.0, 120.0, dist);
	Surf r = rock_tri(L_BASALT, v_w, dFdx(v_w), dFdy(v_w), n, 3.0, vec2(3.0), detail, 1.6);
	float l = dot(r.albedo, vec3(0.333));
	vec4 mid = noise4(v_w.xz, 9.0);
	vec3 slag = mix(vec3(0.045, 0.052, 0.062), vec3(0.125, 0.140, 0.160), mid.g) * (0.3 + l * 3.0);
	// It runs fastest in the middle, so the skin is drawn out into long bows.
	float t = TIME * 0.9;
	vec2 uv = vec2(UV.x * 0.16, UV.y * 0.055 - t * 0.05 + COLOR.b * COLOR.b * 3.6);
	vec4 a = texture(noise_tex, uv * 0.8);
	vec4 b = texture(noise_tex, uv * 2.3 + 0.37);
	float skin = smoothstep(0.30, 0.50, a.g * 0.6 + b.r * 0.4 + COLOR.g * 0.22 + 0.05);
	float seam = 1.0 - smoothstep(0.0, 0.05, abs(a.r - 0.5) * 0.8 + abs(b.g - 0.5) * 0.25);
	// Crust grows in from the banks: the open lane narrows to a point and breaks up, it is never cut off square.
	float lane = 0.43 * COLOR.r + (a.b - 0.5) * 0.10 + (mid.b - 0.5) * 0.10 * COLOR.r - 0.02;
	float hot = smoothstep(0.0, 0.055, lane - COLOR.b) * smoothstep(0.05, 0.2, COLOR.r);
	float shear = smoothstep(0.13, 0.03, lane - COLOR.b) * step(0.0, lane - COLOR.b);       // torn open along the banks
	float temp = hot * clamp((1.0 - skin * 0.85) * (1.05 - COLOR.g * 0.75) + seam * 0.5 + shear * 0.35, 0.0, 1.2);
	// red still shows in the cracks of what has closed over
	float crack = 1.0 - smoothstep(0.0, 0.028, abs(mid.r - 0.5));
	temp = max(temp, crack * 0.45 * smoothstep(0.66, 0.42, COLOR.b));
	ALBEDO = mix(slag, vec3(0.03, 0.022, 0.024) + slag * 0.2, hot);
	vec3 melt = mix(vec3(0.20, 0.010, 0.002), vec3(1.0, 0.16, 0.012), smoothstep(0.05, 0.50, temp));
	melt = mix(melt, vec3(1.0, 0.56, 0.12), smoothstep(0.55, 1.15, temp));
	EMISSION = melt * smoothstep(0.03, 0.18, temp) * (0.45 + 1.7 * temp * temp) * mix(1.0, 0.38, smoothstep(80.0, 420.0, dist)) * mix(1.0, 0.45, COLOR.g);
	EMISSION += vec3(0.9, 0.17, 0.02) * 0.10 * smoothstep(0.62, 0.42, COLOR.b) * smoothstep(0.0, 0.3, COLOR.r);   // light on the banks
	ROUGHNESS = mix(clamp(r.rough, 0.55, 1.0), 0.45, hot);
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(r.n, 0.0)).xyz);
}      // FIRST_PASS
}

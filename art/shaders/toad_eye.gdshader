shader_type spatial;
// The eye of the toad in Mirefen (gate_sights.gd `_wake`): a wet ball of old gold, a slot for a pupil, awake. It looks along -z.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"

varying vec3 v_d;

void vertex() {
	v_d = normalize(VERTEX);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 d = normalize(v_d);
	float slow = sn_noise(vec2(TIME * 0.11, 3.0));
	vec2 e = d.xy - vec2(0.10 * (slow - 0.5), -0.13);
	float r = length(e);
	float a = atan(e.y, e.x);
	float narrow = 0.105 + 0.05 * sn_noise(vec2(TIME * 0.23, 9.0));      // it tightens and widens a little
	float slot = smoothstep(0.08, -0.05, length(e / vec2(0.56, narrow)) - 1.0);
	float rays = sn_noise(vec2(a * 22.0, r * 5.0)) * 0.5 + sn_noise(vec2(a * 57.0, r * 11.0 + 7.0)) * 0.5;
	float iris = (1.0 - smoothstep(0.74, 0.86, r)) * step(d.z, 0.0);
	vec3 gold = mix(vec3(0.26, 0.10, 0.015), vec3(0.95, 0.52, 0.07), smoothstep(0.20, 0.90, rays)) * (1.15 - 0.85 * r);
	gold += vec3(1.0, 0.85, 0.35) * smoothstep(0.10, 0.0, abs(length(e / vec2(0.56, narrow)) - 1.10)) * 0.35;      // a bright rim about the slot
	float warts = sn_noise(d.xy * 13.0 + d.z * 7.0) * 0.6 + sn_noise(d.xy * 31.0 + d.z * 11.0) * 0.4;
	vec3 skin = vec3(0.120, 0.105, 0.045) * smoothstep(0.15, 0.80, warts) * (0.45 + 0.75 * max(d.y, 0.0));
	float fleck = smoothstep(0.62, 0.72, sn_noise(d.xy * 9.0 + 4.0));
	float lid = smoothstep(0.34, 0.42, d.y - 0.30 * d.x * d.x + 0.05 * sn_noise(vec2(d.x * 7.0, 2.0)));      // a heavy lid hangs over it, and one lies under
	lid = max(lid, smoothstep(-0.40, -0.45, d.y + 0.25 * d.x * d.x));
	iris *= 1.0 - lid;
	gold *= mix(1.0, 0.22, smoothstep(-0.10, 0.22, d.y));      // in its shade
	vec3 c = mix(skin, gold * (1.0 - 0.45 * fleck), iris) * (1.0 - slot * iris);
	ALBEDO = c * 0.6;
	EMISSION = gold * iris * (1.0 - slot) * (1.0 - 0.5 * fleck) * 0.26;
	EMISSION += vec3(1.0, 0.95, 0.82) * smoothstep(0.075, 0.045, length((d.xy - vec2(-0.24, 0.0)) * vec2(1.0, 1.5))) * (1.0 - lid) * 0.9;      // wet
	ROUGHNESS = mix(mix(0.10, 0.45, slot), 0.85, lid);
	SPECULAR = mix(0.6, 0.12, max(lid, slot));
}      // FIRST_PASS
}

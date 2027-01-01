// Body shared by plant_bark.gdshader and plant_bark_toon.gdshader: trunks,
// branches, roots and logs with photo bark. One colour and one normal read.
// UV.x = repeats around the trunk, UV.y = metres along it. UV2 and CUSTOM0.g
// as in plant_card_body. CUSTOM0.a > 0: where a limb or root leaves the trunk. By that much it
// wears the trunk's bark, whose UV is then in UV2 (it holds still there): PlantMesh._join.

#include "res://art/shaders/include/plant_motion.gdshaderinc"

uniform sampler2DArray normal_rough : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://art/shaders/include/plant_bark_look.gdshaderinc"

varying vec4 v_info;   // height over the foot, ao, seed, how much of the trunk's bark
varying vec2 v_trunk;  // the trunk's UV there

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 fade = plant_lod(origin);
	// Roots lie on the slope the tree stands on (PlantField.ground).
	vec2 off = VERTEX.xz - origin.xz;
	float low = 1.0 - smoothstep(0.8, 2.2, VERTEX.y - origin.y);
	if (low > 0.0) {
		vec2 part = abs(off) / max(length(off), 1e-2);      // exact on an even slope, whichever way a root runs
		float rise = part.x * (off.x > 0.0 ? INSTANCE_CUSTOM.x : INSTANCE_CUSTOM.y) + part.y * (off.y > 0.0 ? INSTANCE_CUSTOM.z : INSTANCE_CUSTOM.w);
		VERTEX.y += clamp(rise, -1.2, 1.2) * length(off) * low;
	}
	v_info = vec4(VERTEX.y - origin.y, CUSTOM0.g, fract(dot(origin.xz, vec2(0.371, 0.593))), CUSTOM0.a);
	v_trunk = UV2;
	// Bark swaps mid-way through the leaves' hand-over, so one LOD always shows.
	if (fade.x <= 0.5 || fade.y < 0.5) {
		VERTEX = origin;
	} else {
		VERTEX = plant_move(VERTEX, origin, length(MODEL_MATRIX[1].xyz), UV2.x, CUSTOM0.a > 0.0 ? 0.0 : UV2.y, 0.0);
	}
}

// The bark's bumps, laid the way the bark runs here, whichever way the limb points.
// ux, uy: how its UV changes over the screen.
vec3 bark_bumps(vec2 xy, vec2 ux, vec2 uy, vec3 px, vec3 py) {
	vec3 tx = px * ux.x + py * uy.x;
	vec3 ty = px * ux.y + py * uy.y;
	float far = max(dot(tx, tx), dot(ty, ty));
	return far > 0.0 ? (tx * xy.x - ty * xy.y) * inversesqrt(far) : vec3(0.0);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec2 uv = vec2(UV.x, -UV.y / tile) + vec2(v_info.z * 3.0, v_info.z * 7.0);
	vec2 uv_t = vec2(v_trunk.x, -v_trunk.y / tile) + vec2(v_info.z * 3.0, v_info.z * 7.0);
	vec2 dx = dFdx(uv_t);
	vec2 dy = dFdy(uv_t);
	vec4 a = texture(albedo_height, vec3(uv, float(layer)));
	vec2 look = UV;
	float hold = 0.0;
	if (v_info.w > 0.02) {
		// The higher of the two barks wins, so they grow through each other instead of fading.
		vec4 b = textureGrad(albedo_height, vec3(uv_t, float(layer)), dx, dy);
		hold = smoothstep(0.3, 0.7, v_info.w + (b.a - a.a) * 0.5 * (1.0 - abs(v_info.w * 2.0 - 1.0)));
		a = mix(a, b, hold);
		look = hold > 0.5 ? v_trunk : UV;
	}
	vec3 nn = NORMAL;
	float detail = 1.0 - smoothstep(detail_end * 0.6, detail_end, length(VERTEX));
	float rough = 0.9;
	if (detail > 0.0) {
		vec4 t = texture(normal_rough, vec3(uv, float(layer)));
		vec3 px = cross(dFdy(VERTEX), nn);
		vec3 py = cross(nn, dFdx(VERTEX));
		float flip = dot(cross(dFdx(VERTEX), dFdy(VERTEX)), nn) < 0.0 ? -1.0 : 1.0;
		vec3 bump = bark_bumps(t.rg * 2.0 - 1.0, dFdx(uv), dFdy(uv), px, py);
		if (hold > 0.0) {
			vec4 t2 = textureGrad(normal_rough, vec3(uv_t, float(layer)), dx, dy);
			bump = mix(bump, bark_bumps(t2.rg * 2.0 - 1.0, dx, dy, px, py), hold);
			t.b = mix(t.b, t2.b, hold);
		}
		// paper bark is smooth
		nn = normalize(nn + bump * flip * detail * 1.2 * (1.0 - 0.65 * birch * smoothstep(0.3, 1.1, v_info.x)));
		rough = mix(0.9, t.b, detail);
	}
	float m;
	vec3 c = bark_color(a, look, v_info.xyz, COLOR.rgb, (INV_VIEW_MATRIX * vec4(nn, 0.0)).xyz, detail, m);
	float ao = v_info.y * mix(0.6, 1.0, a.a);
	ALBEDO = c;
	NORMAL = nn;
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(rough, 0.95, m);
#ifdef PLANT_TOON
	SPECULAR = 0.0;
	v_paint = a.a;
#else
	SPECULAR = 0.3;
#endif
}      // FIRST_PASS
}

// Body shared by plant_bark.gdshader and plant_bark_toon.gdshader: trunks,
// branches, roots and logs with photo bark. One colour and one normal read.
// UV.x = repeats around the trunk, UV.y = metres along it. UV2 and CUSTOM0.g
// as in plant_card_body.

#include "res://art/shaders/include/plant_motion.gdshaderinc"

uniform sampler2DArray normal_rough : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://art/shaders/include/plant_bark_look.gdshaderinc"

varying vec4 v_info;   // height over the foot, ao, seed, shown

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 fade = plant_lod(origin);
	// Roots lie on the slope the tree stands on (PlantField.ground).
	vec2 off = VERTEX.xz - origin.xz;
	float low = 1.0 - smoothstep(0.8, 2.2, VERTEX.y - origin.y);
	if (low > 0.0) {
		vec2 part = off * off / max(dot(off, off), 1e-4);
		float rise = part.x * (off.x > 0.0 ? INSTANCE_CUSTOM.x : INSTANCE_CUSTOM.y) + part.y * (off.y > 0.0 ? INSTANCE_CUSTOM.z : INSTANCE_CUSTOM.w);
		VERTEX.y += clamp(rise, -1.2, 1.2) * length(off) * low;
	}
	v_info = vec4(VERTEX.y - origin.y, CUSTOM0.g, fract(dot(origin.xz, vec2(0.371, 0.593))), 1.0);
	// Bark swaps mid-way through the leaves' hand-over, so one LOD always shows.
	if (fade.x <= 0.5 || fade.y < 0.5) {
		VERTEX = origin;
	} else {
		VERTEX = plant_move(VERTEX, origin, length(MODEL_MATRIX[1].xyz), UV2.x, UV2.y, 0.0);
	}
}

void fragment() {
	vec2 uv = vec2(UV.x, -UV.y / tile) + vec2(v_info.z * 3.0, v_info.z * 7.0);
	vec4 a = texture(albedo_height, vec3(uv, float(layer)));
	vec3 nn = NORMAL;
	float detail = 1.0 - smoothstep(detail_end * 0.6, detail_end, length(VERTEX));
	float rough = 0.9;
	if (detail > 0.0) {
		vec4 t = texture(normal_rough, vec3(uv, float(layer)));
		vec2 xy = (t.rg * 2.0 - 1.0) * detail * 1.2;
		// Which way the bark runs here, whichever way the limb points.
		vec3 px = cross(dFdy(VERTEX), nn);
		vec3 py = cross(nn, dFdx(VERTEX));
		vec2 ux = dFdx(uv);
		vec2 uy = dFdy(uv);
		vec3 tx = px * ux.x + py * uy.x;
		vec3 ty = px * ux.y + py * uy.y;
		float far = max(dot(tx, tx), dot(ty, ty));
		xy *= 1.0 - 0.65 * birch * smoothstep(0.3, 1.1, v_info.x);   // paper bark is smooth
		if (far > 0.0) {
			nn = normalize(nn + (tx * xy.x - ty * xy.y) * inversesqrt(far) * (dot(cross(dFdx(VERTEX), dFdy(VERTEX)), nn) < 0.0 ? -1.0 : 1.0));
		}
		rough = mix(0.9, t.b, detail);
	}
	float m;
	vec3 c = bark_color(a, UV, v_info.xyz, COLOR.rgb, (INV_VIEW_MATRIX * vec4(nn, 0.0)).xyz, detail, m);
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
}

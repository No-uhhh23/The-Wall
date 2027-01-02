shader_type spatial;
// The Wall's face on the outpost's side, its foot (tools/wall/carve_foot.py) and the ridges beside the town.
// Same soft toon light as the rest of the game (toon_lighting include), but darker, colder and wetter: vertex
// colours carry the painted story (wet streaks, pale fresh rock inside the claw gouges), COLOR.a how open the
// place lies to the sky. The grain is the same rock as in the land's cliffs, laid on at three sizes that take
// over from each other with distance, one read of one picture (wall_grain) for each. (The side toward the land beyond has wall_rock.gdshader.)
render_mode cull_back, depth_draw_opaque;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// Of the mesh's own small bumps, how much is ironed out: a low sun drew them as flames up the far side, whose
// points stand 7 m and more apart. The rock's grain gives the face its edges instead.
uniform float iron : hint_range(0.0, 1.0) = 0.0;
// The splinters round the fissure: stone split along its grain, which runs along UV.y (tools/wall/shards.py).
uniform float split : hint_range(0.0, 1.0) = 0.0;
uniform sampler2DArray scan_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;      // the cave's photo scans, layer 1: cracked slate
uniform sampler2DArray scan_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slate_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;      // tools/wall/slate_tex.py
#include "res://art/shaders/include/wall_look.gdshaderinc"
#define TOON_THIN   // rough rock in a wide soft band: no weave shows, and its own shade would only sharpen the grit
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_local;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_local = VERTEX;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 flat_n = normalize(v_world_normal);
	if (iron > 0.0) {
		vec3 outward = vec3(-face_dir.y, 0.0, face_dir.x);
		flat_n = normalize(mix(flat_n, outward * (dot(flat_n, outward) < 0.0 ? -1.0 : 1.0), iron));
	}
	// Who stands at the way in sees dim stone where from the town there is only the dark.
	vec4 painted = COLOR;
	painted.rgb = mix(painted.rgb, max(painted.rgb, vec3(0.105, 0.101, 0.101)), 1.0 - smoothstep(22.0, 60.0, length(VERTEX)));
	WallLook r = wall_look(v_world_pos, flat_n, v_local.y, painted, length(VERTEX), CAMERA_POSITION_WORLD);
	v_paint = r.paint;
	if (split <= 0.0) {      // the older rock darkens toward the pillars of the fissure, so that they stand in it and not on it
		float x = abs(v_world_pos.x) + (texture(noise_tex, v_world_pos.xy / 210.0).g - 0.5) * 160.0;
		float d = 1.0 - 0.45 * smoothstep(280.0, 370.0, x) * (1.0 - smoothstep(380.0, 1000.0, x));
		r.albedo *= d;
		r.emission *= d;
	}
	if (split > 0.0) {
		// Flat chipped facets and open cracks, once small for who stands before it and once great for who looks from the town.
		float far = smoothstep(50.0, 170.0, length(VERTEX));
		vec4 b = texture(slate_tex, UV.yx / vec2(61.0, 47.0) + 0.31);
		float near = 1.0 - smoothstep(18.0, 70.0, length(VERTEX));
		const vec3 MEAN = vec3(0.227, 0.199, 0.181);
		vec3 g = texture(scan_tex, vec3(UV / 27.0, 1.0)).rgb / MEAN;
		vec3 e = mix(vec3(1.0), texture(scan_tex, vec3(UV / 7.3 + 0.37, 1.0)).rgb / MEAN, mix(0.85, 1.0, near));      // small breaks: from afar they tell how big it all is
		g = mix(vec3(1.0), g, 0.58); e = mix(vec3(1.0), e, 0.7);      // broad calm planes, not bark
		float gl = dot(g, vec3(0.3, 0.5, 0.2)), el = dot(e, vec3(0.3, 0.5, 0.2));
		float k = 0.92 * pow(gl, 1.25 - 0.25 * far) * mix(1.0, el, 0.75) * mix(0.86, 1.14, b.r) * mix(0.55, 1.0, b.g);
		// Every pillar is cracked across into smaller blocks, each a shade of its own: they give the great face its size.
		// (No brickwork: beds of every height, cracks that wander, and many that never opened.)
		vec2 cu = UV + (b.ab - 0.5) * 9.0 + vec2(1.6 * sin(UV.y * 0.31), 2.2 * sin(UV.x * 0.23 + UV.y * 0.05));
		float beds = cu.y / 17.0 + 0.30 * sin(cu.y * 0.19) + 0.17 * sin(cu.y * 0.43 + 1.3);
		float row = floor(beds), bed = fract(beds), odd = fract(sin(row * 12.9898) * 43758.5453);
		float cx = cu.x / mix(8.0, 16.0, odd) + odd * 7.0;
		float own = fract(sin(dot(vec2(floor(cx), row), vec2(39.346, 11.135))) * 24634.6345);
		float over = fract(sin((floor(beds + 0.5)) * 78.233 + floor(UV.x / 90.0)) * 24634.63), side = fract(sin(dot(vec2(floor(cx + 0.5), row), vec2(12.99, 78.23))) * 43758.55);
		vec2 ce = vec2(min(fract(cx), 1.0 - fract(cx)) * mix(8.0, 16.0, odd), min(bed, 1.0 - bed) * 17.0);
		vec2 wide = max(vec2(0.11, 0.18), fwidth(UV) * 0.9) * mix(0.9, 2.1, b.r);
		vec2 open = (1.0 - smoothstep(wide, wide * 2.8, ce)) * vec2(0.7 * step(0.4, side), 0.9 * smoothstep(0.15, 0.45, over)) * min(vec2(1.0), 0.6 / wide);
		k *= mix(0.82, 1.14, own) * (1.0 - max(open.x, open.y) * mix(0.55, 1.0, b.g));
		// Ochre where the stone broke lately, dark and wet where water comes down.
		vec3 hue = mix(vec3(0.90, 0.97, 1.03), mix(vec3(1.28, 1.04, 0.74), vec3(1.12, 1.02, 0.88), far), smoothstep(0.50, 0.72, b.r));
		hue *= mix(1.0, 0.50, smoothstep(0.54, 0.70, texture(noise_tex, vec2(v_world_pos.x * 0.017, v_world_pos.y * 0.0016)).r));
		hue *= mix(vec3(1.0), g / max(gl, 0.05), 0.5);
		r.albedo *= mix(vec3(1.0), hue, split);
		r.emission *= mix(vec3(1.0), hue, split);
		// It mostly lies in the Wall's own shade: the sky's light from the upper left picks out its planes.
		k *= 0.50 + 1.05 * smoothstep(-0.4, 1.0, dot(flat_n, vec3(-0.45, 0.62, 0.64)));
		// Shadows of the storm's clouds drift over the great face.
		k *= mix(0.74, 1.04, smoothstep(0.38, 0.60, texture(noise_tex, v_world_pos.xy * vec2(0.00085, 0.0011) + vec2(TIME * 0.0011, 0.0)).g));
		k *= mix(2.6, 1.0, smoothstep(55.0, 130.0, length(VERTEX)));      // close by one's eyes grow used to the shade
		r.albedo *= mix(1.0, k, split);
		r.emission *= mix(1.0, k, split);
		// The facets' tilt, along the slab's own directions.
		vec3 px = dFdx(v_world_pos), py = dFdy(v_world_pos);
		vec2 ux = dFdx(UV), uy = dFdy(UV);
		vec3 across = cross(py, flat_n) * ux.x + cross(flat_n, px) * uy.x, along = cross(py, flat_n) * ux.y + cross(flat_n, px) * uy.y;
		float s = inversesqrt(max(max(dot(across, across), dot(along, along)), 1e-12)) * sign(dot(cross(px, py), flat_n));
		vec2 tilt = (texture(scan_relief, vec3(UV / 27.0, 1.0)).xy - 0.5) * 1.1 + (b.ab - 0.5) * 0.7 + (texture(scan_relief, vec3(UV / 7.3 + 0.37, 1.0)).xy - 0.5) * 0.8 * near;
		r.normal = normalize(mix(r.normal, flat_n, 0.55 * split) + (across * tilt.x - along * tilt.y) * s * 1.7 * split);
	}
	// Inside the maw (black in COLOR) there is rock to be seen from close by, and less of it from afar.
	float seen = mix(1.0, smoothstep(0.003, 0.012, max(COLOR.r, COLOR.b)), smoothstep(20.0, 80.0, length(VERTEX)));
	float eyes = mix(1.0, mix(mix(1.0, 1.25, split), 1.0, smoothstep(0.0, 0.05, max(COLOR.r, COLOR.b))), 1.0 - smoothstep(18.0, 62.0, length(VERTEX)));      // close by one's eyes grow used to it
	seen *= eyes;
	// The dark inside is cold and green from afar; close by it is the same grey stone as the cave's edge.
	float greyer = 0.75 * (1.0 - smoothstep(18.0, 62.0, length(VERTEX))) * (1.0 - smoothstep(0.05, 0.14, max(COLOR.r, COLOR.b)));
	r.albedo = mix(r.albedo, dot(r.albedo, vec3(0.33)) * vec3(1.05, 1.0, 0.96), greyer);
	r.emission = mix(r.emission, dot(r.emission, vec3(0.33)) * vec3(1.05, 1.0, 0.96), greyer);
	ALBEDO = r.albedo * seen;
	NORMAL = normalize((VIEW_MATRIX * vec4(r.normal, 0.0)).xyz);
	EMISSION = r.emission * seen;
	AO = r.ao;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 0.75;
	SPECULAR = r.specular * min(seen, 1.0);
	r.fog.a *= mix(0.0, 1.0, smoothstep(0.004, 0.05, max(COLOR.r, COLOR.b)));      // haze would draw the dark pale, and the way in as a slit in it
	// The higher up, the more air and storm lies before it: that is how tall it is.
	r.fog.a = max(r.fog.a, 0.84 * split * smoothstep(70.0, 400.0, v_local.y) * smoothstep(90.0, 260.0, length(VERTEX)));
	FOG = r.fog;
}      // FIRST_PASS
}

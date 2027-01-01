// The Wall: how every plant moves. Shared by leaves, bark, ground plants and
// the outpost's grass, so trunk, branch and leaf stay joined and shadows and
// the depth pass (which run the same vertex code) always match.
//
// The globals are fed by scripts/plants/plant_motion.gd (project.godot,
// [shader_globals]). All positions are world space: shaders that use this
// need `render_mode world_vertex_coords`.

global uniform vec4 plant_viewer;   // xyz = camera, w = 1 when LOD switching is on
global uniform vec4 plant_wind;     // xy = direction, z = strength, w = time
global uniform vec4 plant_push0;    // xyz = feet of someone walking by, w = radius
global uniform vec4 plant_push1;
global uniform vec4 plant_push2;
global uniform vec4 plant_push3;
global uniform vec4 plant_push4;
global uniform vec4 plant_push5;
global uniform vec4 plant_hit0;     // xy = trunk x and z, z = leaf shake
global uniform vec4 plant_hit1;
global uniform vec4 plant_hit2;
global uniform vec4 plant_hit3;
global uniform vec4 plant_bend_a;   // spring offset of hit 0 (xy) and hit 1 (zw)
global uniform vec4 plant_bend_b;   // and of hit 2 and hit 3

group_uniforms plant_motion;
// This mesh shows between these distances from the camera (metres).
uniform vec2 lod_range = vec2(0.0, 100000.0);
// 0 = full motion, 1 = no leaf flutter, 2 = the trunk only.
uniform int motion_level = 0;
// How far the whole plant leans in the wind, and the height where it gets supple.
uniform float flex = 0.045;
uniform float flex_height = 6.0;
uniform float sway_speed = 1.0;
// 1 = low plants (the whole plant is pushed aside), 0 = trees (only branches are).
uniform float push_ground : hint_range(0.0, 1.0) = 0.0;
group_uniforms;

const float PLANT_BAND = 0.12;

// x = fade at the far end, y = fade at the near end (1 = fully shown).
vec2 plant_lod(vec3 origin) {
	if (plant_viewer.w < 0.5) {
		// No viewer (editor, menus): only the far mesh, which has no far limit.
		return vec2(lod_range.y > 90000.0 ? 1.0 : 0.0, 1.0);
	}
	float d = distance(origin, plant_viewer.xyz);
	float a = 1.0 - smoothstep(lod_range.y * (1.0 - PLANT_BAND), lod_range.y, d);
	float b = lod_range.x <= 0.0 ? 1.0 : smoothstep(lod_range.x * (1.0 - PLANT_BAND), lod_range.x, d);
	return vec2(a, b);
}

// 0..1, travels over the land with the wind.
float plant_gust(vec2 p) {
	vec2 dir = plant_wind.xy;
	float along = dot(p, dir);
	float across = dot(p, vec2(-dir.y, dir.x));
	float t = plant_wind.w;
	float g = 0.5 + 0.5 * sin(along * 0.05 - t * 0.6 + 1.6 * sin(across * 0.023 + t * 0.11));
	g *= 0.65 + 0.35 * sin(along * 0.017 - t * 0.21 + across * 0.011);
	return g * g;
}

// w = world position, origin = foot of the plant, size = its scale.
// phase and sway: which branch this is part of and how loosely it hangs
// (0 at the trunk, 1 at a twig's end). flutter: 1 on leaf tips.
vec3 plant_move(vec3 w, vec3 origin, float size, float phase, float sway, float flutter) {
	float h = max(w.y - origin.y, 0.0);
	float t = plant_wind.w;
	vec2 dir = plant_wind.xy;
	vec2 across = vec2(-dir.y, dir.x);
	float seed = fract(dot(origin.xz, vec2(0.1317, 0.1731))) * 6.2832;
	float gust = plant_gust(origin.xz);
	float force = plant_wind.z * (0.35 + 1.1 * gust);

	// 1. The trunk bends, more the higher up.
	float lever = h * h / (h + flex_height);
	vec2 lean = dir * force * (0.65 + 0.35 * sin(t * 1.15 * sway_speed + seed))
			+ across * force * 0.28 * sin(t * 0.83 * sway_speed + seed * 1.7);
	vec2 off = lean * flex * lever;

	// 2. Someone hit it: a damped spring, worked out on the CPU.
	float shake = 0.0;
	float hit_lever = h * h / (h + 6.0);
	vec4 hits[4] = { plant_hit0, plant_hit1, plant_hit2, plant_hit3 };
	vec2 bends[4] = { plant_bend_a.xy, plant_bend_a.zw, plant_bend_b.xy, plant_bend_b.zw };
	for (int i = 0; i < 4; i++) {
		vec2 q = abs(origin.xz - hits[i].xy);
		if (hits[i].w > 0.5 && q.x + q.y < 0.3) {
			off += bends[i] * hit_lever;
			shake = hits[i].z;
		}
	}

	vec3 p = w;
	if (motion_level < 2) {
		// 3. Branches swing on their own beat.
		float a = phase * 6.2832 + seed;
		float b = sway * size * force;
		p.y += b * 0.15 * sin(t * 2.1 + a);
		p.xz += dir * b * 0.13 * sin(t * 1.65 + a * 1.9) + across * b * 0.07 * sin(t * 2.4 + a * 1.3);
		p += vec3(sin(t * 31.0 + a), sin(t * 37.0 + a * 3.0), cos(t * 29.0 + a * 2.0)) * shake * sway * 0.07;
	}
	if (motion_level < 1 && flutter > 0.0) {
		// 4. Leaves tremble, hard in a gust or when the tree is struck.
		float k = flutter * size * (0.008 + 0.03 * gust * plant_wind.z + 0.04 * shake);
		p += k * vec3(sin(t * 7.3 + dot(w, vec3(3.1, 5.7, 4.3))),
				sin(t * 8.9 + dot(w, vec3(4.7, 2.9, 5.3))),
				cos(t * 6.7 + dot(w, vec3(5.9, 3.7, 2.3))));
	}
	p.xz += off;
	p.y -= dot(off, off) / (2.0 * max(h, 0.4));

	// 5. Plants give way to whoever walks or rides through them.
	float give = mix(sway * 0.8, min(h * 2.0, 1.0), push_ground);
	if (give > 0.0 && motion_level < 2 && plant_viewer.w > 0.5 && distance(origin.xz, plant_viewer.xz) < 60.0) {
		vec4 push[6] = { plant_push0, plant_push1, plant_push2, plant_push3, plant_push4, plant_push5 };
		for (int i = 0; i < 6; i++) {
			if (push[i].w <= 0.0) {
				continue;
			}
			vec2 away = p.xz - push[i].xz;
			float dist = length(away);
			float r = push[i].w;
			if (dist < r) {
				float dy = p.y - push[i].y;
				float f = (1.0 - dist / r) * give * (1.0 - smoothstep(r + 0.8, r + 2.0, dy)) * smoothstep(-2.0, -0.6, dy);
				// (softer near the middle, or a leaf with a corner on either side is torn into a big flat shard)
				p.xz += away / max(dist, r * 0.5) * f * r * 0.7;
				p.y -= f * h * 0.55 * push_ground;
			}
		}
	}
	return p;
}

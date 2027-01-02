shader_type spatial;
// What the western farms grow (scripts/outpost/reach/places/west_crops.gd): wickgourds, earleaf and bonegrain.
// Nothing that grows anywhere else: paper lanterns, listening leaves and a grain of bone.
// COLOR: the piece's own shade, a = how much light comes through it (on a pod: how brightly its wick smoulders by night).
// UV: along and across the piece, 0..1. UV2.x: 0 leaf, 1 papery pod, 2 stem, 3 bone, 4 wick, 5 ear; UV2.y: how much the wind takes it.
// INSTANCE_CUSTOM: lot, warmer or colder, how dry, how brightly it burns.
render_mode cull_disabled, depth_draw_opaque, world_vertex_coords;

#include "res://art/shaders/include/style_noise.gdshaderinc"

global uniform vec4 plant_wind;      // xy = direction, z = strength, w = time
global uniform float night_amount;
#include "res://art/shaders/include/plant_wake.gdshaderinc"

uniform float supple = 1.0;          // how low down it bends when pushed (1 / metres)
uniform float hung = 0.0;            // 1: cut and hung up to dry, no shade at its foot
uniform vec3 under : source_color = vec3(0.45, 0.47, 0.38);      // the back of a leaf

varying vec3 v_col;
varying vec3 v_nrm;
varying vec3 v_own;      // where on the plant, metres, before the wind
varying float v_through;
varying flat float v_kind;
varying flat vec4 v_lot;

float gust(vec2 p) {
	vec2 dir = plant_wind.xy;
	float along = dot(p, dir);
	float across = dot(p, vec2(-dir.y, dir.x));
	float t = plant_wind.w;
	float g = 0.5 + 0.5 * sin(along * 0.42 - t * 1.25 + 1.4 * sin(across * 0.31 + t * 0.23));
	g *= 0.6 + 0.4 * sin(along * 0.11 - t * 0.37 + across * 0.07);
	return g * g;
}

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	v_lot = INSTANCE_CUSTOM;
	v_kind = floor(UV2.x + 0.5);
	v_through = COLOR.a;
	v_own = VERTEX - foot + v_lot.x * 7.0;
	v_col = pow(COLOR.rgb, vec3(2.2)) * mix(vec3(0.86, 0.93, 1.02), vec3(1.14, 1.03, 0.90), v_lot.y);
	v_nrm = NORMAL;
	float t = plant_wind.w;
	float g = gust(foot.xz) * plant_wind.z;
	float h = max(VERTEX.y - foot.y, 0.0);
	float loose = UV2.y;
	float ph = dot(foot, vec3(1.7, 0.0, 2.3));
	vec3 p = VERTEX;
	p.xz += plant_wind.xy * loose * h * (0.02 + 0.13 * g) * (0.8 + 0.2 * sin(t * 1.9 + ph));
	p += vec3(sin(t * 2.3 + ph + h * 3.0), 0.0, cos(t * 2.0 + ph * 1.3 + h * 2.0)) * 0.006 * loose * (0.4 + 1.6 * g);
	VERTEX = wake_bend(p, foot, wake_lean(foot), supple);
}

// 1 on a thread of the paper
float threads(vec2 uv) {
	vec2 p = vec2(uv.y * 26.0, uv.x * 3.2);
	float a = sn_noise(p + 0.5 * sn_noise(p * 2.1));
	float b = sn_noise(p * vec2(2.3, 3.4) + 5.0);
	return max(1.0 - smoothstep(0.0, 0.07, abs(a - 0.5)), 0.6 * (1.0 - smoothstep(0.0, 0.07, abs(b - 0.5))));
}

// the veins of an ear fan out from its stalk and fork toward the rim. uv: flat on it, 0.5 and 0 at the stalk
vec2 veins(vec2 uv) {
	vec2 p = vec2(uv.x - 0.5, uv.y + 0.10);
	float r = length(p);
	float a = atan(p.x, p.y) + 0.10 * (sn_noise(uv * 5.0) - 0.5) * r * 3.0;
	float k = a * 2.6 + 0.5;
	float at = abs(fract(k) - 0.5);      // 0 on a main vein
	float main_ = 1.0 - smoothstep(0.012, 0.030, at * r);
	float side = abs(fract(r * 8.5 - at * 2.6 + 0.37 * floor(k)) - 0.5) * 2.0;
	float fork = smoothstep(0.84, 0.97, side);
	return vec2(main_, fork);
}

// how high the skin stands, metres
float skin(float kind, vec2 uv, vec3 o) {
	if (kind < 0.5) {      // a leaf: its rib and the net between its veins
		float av = abs(uv.y - 0.5) * 2.0;
		float vein = abs(fract(uv.x * 8.0 - av * 1.6) - 0.5) * 2.0;
		return -0.0016 * (1.0 - smoothstep(0.0, 0.09, av)) - 0.0010 * smoothstep(0.72, 1.0, vein) + 0.0012 * sn_noise(uv * vec2(46.0, 30.0));
	}
	if (kind < 1.5) {      // paper: threads that fork from stalk to mouth, hardly raised, and crumpled
		return 0.00045 * threads(uv) + 0.0045 * sn_fbm(uv * vec2(7.0, 16.0)) + 0.0006 * sn_noise(uv * vec2(70.0, 110.0));
	}
	if (kind < 2.5) {      // a stem, drawn out in strings
		return 0.0016 * sn_noise(vec2(uv.y * 16.0, uv.x * 7.0)) + 0.0011 * sn_noise(vec2(uv.y * 40.0, uv.x * 30.0));
	}
	if (kind < 3.5) {      // bone: pitted, and cracked along
		float pit = smoothstep(0.66, 0.84, sn_noise(o.xy * 420.0 + o.z * 310.0));
		float split = smoothstep(0.74, 0.80, sn_noise(vec2(uv.y * 9.0, o.y * 11.0)));
		return 0.0010 * sn_noise(o.xy * 90.0 + o.z * 70.0) - 0.0009 * pit - 0.0014 * split;
	}
	if (kind > 4.5) {      // an ear: soft, creased, its veins under the skin
		vec2 q = o.xy + o.z * 0.4;
		vec2 v = veins(uv);
		return 0.0010 * v.x + 0.0004 * v.y + 0.0028 * sn_noise(uv * vec2(26.0, 9.0)) * 0.5 + 0.0007 * sn_noise(q * 150.0);
	}
	return 0.0;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_nrm) * (FRONT_FACING ? 1.0 : -1.0);
	float px = max(length(fwidth(v_own)), 1e-5);
	float near = 1.0 - smoothstep(0.0014, 0.006, px);      // no needlework where nobody can see it
	vec3 c = v_col;
	float u = UV.x;
	float av = abs(UV.y - 0.5) * 2.0;
	float h = skin(v_kind, UV, v_own);
	if (near > 0.0) {      // the skin's own relief, leaned from its height
		vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 dx = dFdx(wp), dy = dFdy(wp);
		vec3 r1 = cross(dy, n), r2 = cross(n, dx);
		float det = dot(dx, r1);
		vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
		n = normalize(abs(det) * n - g * near * 0.8 + n * 1e-9);
	}
	float big = sn_fbm(v_own.xy * 5.0 + v_own.z * 4.0);
	float fine = sn_noise(v_own.xy * 60.0 + v_own.zx * 47.0);
	c *= 0.78 + 0.44 * big;
	vec3 glow = vec3(0.0);
	float through = v_through;
	float rough = 0.85;
	float shine = 0.25;
	if (v_kind < 0.5) {
		float rib = 1.0 - smoothstep(0.0, 0.10, av);
		float vein = smoothstep(0.78, 1.0, abs(fract(u * 8.0 - av * 1.6) - 0.5) * 2.0);
		if (!FRONT_FACING) { c = mix(c, pow(under, vec3(1.0)), 0.55); }
		c = mix(c, c * 1.5 + 0.012, (rib * 0.8 + vein * 0.35) * near);
		float burnt = smoothstep(0.74, 1.05, max(av, u) + (big - 0.5) * 0.9 + v_lot.z * 0.25);      // the rim dries first
		c = mix(c, vec3(0.165, 0.098, 0.042) * (0.7 + 0.6 * fine), burnt * 0.85);
		through *= 1.0 - burnt * 0.5;
	} else if (v_kind < 1.5) {
		float thread = threads(UV);
		c *= mix(1.0, 0.90 + 0.26 * thread, near);
		c = mix(c, c * vec3(0.55, 0.42, 0.36), smoothstep(0.55, 1.0, u) * 0.3 + (1.0 - smoothstep(0.0, 0.14, u)) * 0.5);
		float spot = smoothstep(0.60, 0.72, sn_noise(v_own.xy * 24.0 + v_own.z * 31.0)) * smoothstep(0.45, 0.62, big);
		c = mix(c, vec3(0.045, 0.030, 0.022), spot * 0.55);      // mildew
		if (!FRONT_FACING) { c *= 0.62; }
		float breath = 0.88 + 0.12 * sin(plant_wind.w * 0.5 + v_lot.x * 40.0);
		glow = vec3(1.0, 0.40, 0.11) * (0.10 + 1.25 * pow(smoothstep(0.0, 0.95, u), 1.7)) * (0.42 + 0.9 * (1.0 - thread * near)) * (0.5 + 0.9 * big) * v_lot.w * breath;
		glow *= night_amount * 0.62 * v_through;
		through = 0.7;
		rough = 0.68;
		shine = 0.35;
	} else if (v_kind < 2.5) {
		c *= 0.66 + 0.68 * sn_noise(vec2(UV.y * 16.0, v_own.y * 30.0));
	} else if (v_kind < 3.5) {
		float worn = smoothstep(0.52, 0.70, big + 0.12 * fine);
		c = mix(c, c * vec3(0.66, 0.50, 0.33), worn * 0.7);
		c = mix(c, c * 0.34, smoothstep(0.70, 0.84, sn_noise(v_own.xy * 420.0 + v_own.z * 310.0)) * 0.6 * near);
		c = mix(c, c * 0.30, smoothstep(0.74, 0.80, sn_noise(vec2(UV.y * 9.0, v_own.y * 11.0))) * 0.65 * near);
		rough = 0.62 + 0.25 * worn;
		shine = 0.4;
	} else if (v_kind < 4.5) {
		c *= 0.7 + 0.6 * sn_noise(v_own.xy * 130.0 + v_own.z * 90.0);
		rough = 0.5;
		glow = vec3(1.0, 0.33, 0.07) * night_amount * 2.6 * v_through * v_lot.w;
	} else {
		// FRONT: the hollow of the ear; BACK: grey felt. v_through: how far out from its middle
		u = v_through;
		through = FRONT_FACING ? 0.22 : 0.05;
		vec2 vv = veins(UV);
		if (!FRONT_FACING) {
			c = mix(under, c, 0.22) * (0.66 + 0.6 * big) * (0.82 + 0.36 * fine);
			c = mix(c, c * vec3(1.5, 1.45, 1.25), (vv.x * 0.8 + vv.y * 0.4) * near);
		} else {
			c = mix(c, c * vec3(0.66, 0.60, 0.50), (vv.x * 0.7 + vv.y * 0.4) * near);
			c = mix(c, under * 0.9, smoothstep(0.84, 0.99, u) * 0.45);
		}
		float nick = smoothstep(0.66, 0.92, 0.25 * (fine - 0.5) + sn_noise(v_own.xy * 17.0 + 4.0) + 0.25 * smoothstep(0.7, 1.0, u) - 0.12);
		c = mix(c, vec3(0.17, 0.095, 0.05) * (0.7 + 0.6 * fine), nick * 0.8);
		rough = 1.0;
		shine = 0.0;
	}
	c *= mix(0.55, 1.0, max(hung, smoothstep(0.0, 0.30, v_own.y - v_lot.x * 7.0)));      // little light gets down between the stalks
	ALBEDO = clamp(c, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = shine;
	BACKLIGHT = clamp(mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), 0.35) * through * 1.1, 0.0, 1.0);
	EMISSION = glow;
}      // FIRST_PASS
}

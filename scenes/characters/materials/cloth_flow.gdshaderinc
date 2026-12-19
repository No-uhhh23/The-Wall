// Cloth that flows: coat tails, skirts, capes, hoods and loose hair swing
// with the body's motion and the wind, ripple, and are pushed clear of the
// legs so a knee or thigh never shows through.
//
// ClothDriver (scripts/characters/anim/cloth_driver.gd) sets the instance
// uniforms each frame, in WORLD space so the cape (on the chest pivot) and
// skinned clothes (on the skeleton) read the same numbers:
//   cloth_swing   xyz: where a fully loose point is carried (metres), from a
//                 spring that trails the body's velocity and leans with the
//                 wind; w: flutter strength (speed + wind)
//   cloth_wind    xz: wind direction, y: gust phase, w: wind strength
//   cloth_hip/knee/ankle_l/r  leg joints; w = 1 while collision is on
// `hang` is 0 where the cloth is sewn on and 1 where it hangs freest.

instance uniform vec4 cloth_swing = vec4(0.0);
instance uniform vec4 cloth_wind = vec4(1.0, 0.0, 0.0, 0.6);
instance uniform vec4 cloth_hip_l = vec4(0.0);
instance uniform vec4 cloth_knee_l = vec4(0.0);
instance uniform vec4 cloth_ankle_l = vec4(0.0);
instance uniform vec4 cloth_hip_r = vec4(0.0);
instance uniform vec4 cloth_knee_r = vec4(0.0);
instance uniform vec4 cloth_ankle_r = vec4(0.0);

// Pushes p out of the capsule a-b of radius r.
vec3 cloth_clear(vec3 p, vec3 a, vec3 b, float r) {
	vec3 ab = b - a;
	float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-5), 0.0, 1.0);
	vec3 c = a + ab * t;
	vec3 d = p - c;
	float len = length(d);
	if (len >= r) {
		return p;
	}
	if (len < 1e-4) {
		return p;
	}
	return c + d * (r / len);
}

// v, n: model-space position and normal. Returns the moved model-space position.
vec3 cloth_flow(vec3 v, vec3 n, float hang, mat4 model, float t, float stiffness) {
	float h = clamp(hang, 0.0, 1.0);
	if (h <= 0.001) {
		return v;
	}
	vec3 wp = (model * vec4(v, 1.0)).xyz;
	vec3 wn = normalize(mat3(model) * n);
	float w = pow(h, 1.4) / max(stiffness, 0.2);

	// Carried by the swing; a hanging point that swings out also rises (it
	// keeps its length), so the hem moves on an arc, not a slide.
	vec3 s = cloth_swing.xyz * w;
	float reach = 0.25 + 0.9 * h;
	float out2 = dot(s.xz, s.xz);
	s.y += out2 / (2.0 * reach);

	// Ripples running down and across the cloth, faster with speed and wind.
	vec2 wd = cloth_wind.xz;
	float gust = 0.75 + 0.25 * sin(t * 0.9 + cloth_wind.y) + 0.15 * sin(t * 2.3 + wp.x * 0.3);
	float speed = 5.0 + 6.0 * cloth_swing.w;
	float phase = t * speed + dot(wp.xz, wd) * 7.0 + wp.y * 9.0;
	float ripple = sin(phase) * 0.6 + sin(phase * 1.7 + 1.3) * 0.4;
	s += wn * ripple * 0.022 * cloth_swing.w * w;
	// The wind itself leans the cloth downwind, more in gusts.
	s.xz += wd * cloth_wind.w * gust * 0.07 * w;
	wp += s;

	// Never through the legs.
	if (cloth_hip_l.w > 0.5) {
		float k = smoothstep(0.0, 0.12, h);
		vec3 q = wp;
		q = cloth_clear(q, cloth_hip_l.xyz, cloth_knee_l.xyz, 0.115);
		q = cloth_clear(q, cloth_knee_l.xyz, cloth_ankle_l.xyz, 0.085);
		q = cloth_clear(q, cloth_hip_r.xyz, cloth_knee_r.xyz, 0.115);
		q = cloth_clear(q, cloth_knee_r.xyz, cloth_ankle_r.xyz, 0.085);
		wp = mix(wp, q, k);
	}
	return (inverse(model) * vec4(wp, 1.0)).xyz;
}

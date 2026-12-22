void unpack(vec4 c, vec4 a, vec4 b, vec4 o) {
	v_layer = floor(c.a * 255.0 + 0.5);
	v_tint = pow(c.rgb * 2.0, vec3(2.2));
	v_lamps = a.rgb * a.rgb * LMAX;
	v_other = vec3(a.a * a.a, b.r * b.r, b.g * b.g) * LMAX;
	v_own = vec3(o.r, o.g, o.b * 2.0);
}

// The surface's own relief, without needing tangents in the mesh.
vec3 perturbed(vec3 n, vec3 p, vec2 uv, vec2 r) {
	vec3 dpx = dFdx(p);
	vec3 dpy = dFdy(p);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec3 ax = cross(dpy, n);
	vec3 ay = cross(n, dpx);
	vec3 t = ax * dx.x + ay * dy.x;
	vec3 b = ax * dx.y + ay * dy.y;
	float s = 1.0 / sqrt(max(max(dot(t, t), dot(b, b)), 1e-20));
	return normalize(n + (t * r.x + b * r.y) * s * 1.1);
}

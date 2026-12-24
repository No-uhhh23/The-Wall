// Land round the two squares only (terrain_pbr with rim_beds > 0): the great beds of rock in the rim's cliffs.
// c, n, rough: colour, world normal and roughness so far. p: world place. gn: the ground's own normal.
// nb, nm: wide and middling noise. wa, wb, wc: share of each of the twelve regions (4 a vec). snow: 0..1.
// carved: 1 on the modelled rock, whose shape brings its own ledges and joints. light: how open it lies to the sky.
void rim_cliff(inout vec3 c, inout vec3 n, inout float rough, vec3 p, vec3 gn, vec4 nb, vec4 nm, vec4 wa, vec4 wb, vec4 wc, float snow, float carved, float light, float plain) {
	float cliff = smoothstep(0.80, 0.55, gn.y) * max(smoothstep(4050.0, 4550.0, length(p.xz + vec2(0.0, 2048.0))), carved * 0.75);
	if (cliff > 0.01) {
		// The beds dip gently one way, swell and thin: the same lines as in tools/rim/carve_cliffs.py.
		float level = p.y + 64.0 * sin(p.x * 0.0047 + 1.3 * sin(p.z * 0.0031)) + 40.0 * sin(p.z * 0.0059 + p.x * 0.0026 + 1.0);
		float bed = (level + (nm.r - 0.5) * 4.0 + sin(level * 0.043) * 9.0 + sin(level * 0.017 + 2.0) * 12.0) / 27.0;
		float fine = 0.5 + 0.5 * sin(level * 1.7 + (nm.g - 0.5) * 5.0) * smoothstep(1.2, 0.3, fwidth(level));
		vec3 r = fract(sin(vec3(floor(bed)) * vec3(12.99, 78.23, 37.72)) * 4375.85);
		plain *= carved;
		float tone = mix(mix(0.40, 0.92, r.x * r.x), 0.60, plain * 0.8) * mix(0.90, 1.05, fine);
		float grey = dot(c, vec3(0.333));
		vec3 stone = mix(vec3(0.425, 0.422, 0.415) * (1.0 - 0.72 * wb.y) * (0.65 + 0.35 * clamp(grey / 0.22, 0.0, 2.0)), c, 0.18) * mix(vec3(1.06, 0.98, 0.89), vec3(0.95, 0.99, 1.02), r.y);
		// Rain washes the open faces pale and leaves the hollows dark and damp.
		tone *= mix(1.0, mix(0.38, 1.16, smoothstep(0.05, 0.80, light)) * mix(0.78, 1.12, smoothstep(0.35, 0.65, nm.b * 0.6 + nb.g * 0.4)), carved);
		c = mix(c, stone * tone, cliff * (1.0 - 0.4 * snow));
	}
	if (carved > 0.0) {
		// What gathers on a ledge: dust, moss where grass grows below, fading in from the back of it.
		float lies = smoothstep(0.62, 0.95, gn.y + (nm.g - 0.5) * 0.35) * (1.0 - snow) * carved;
		vec3 moss = mix(vec3(0.20, 0.19, 0.14), vec3(0.13, 0.17, 0.055), clamp(wa.x + wa.y + wb.x + wb.w, 0.0, 1.0));
		moss = mix(moss, vec3(0.30, 0.17, 0.10), clamp(wa.w, 0.0, 1.0));
		moss = mix(moss, vec3(0.075, 0.07, 0.07), clamp(wb.y + wc.z, 0.0, 1.0));
		moss = mix(moss, vec3(0.24, 0.15, 0.06), clamp(wc.x, 0.0, 1.0));
		c = mix(c, moss * mix(0.75, 1.3, nm.b), lies * 0.75);
	}
}

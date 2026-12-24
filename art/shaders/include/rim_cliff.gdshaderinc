// Land round the two squares only (terrain_pbr with rim_beds > 0): the great beds of rock in the rim's cliffs.
// c, n, rough: colour, world normal and roughness so far. p: world place. gn: the ground's own normal.
// nb, nm: wide and middling noise. wa, wb, wc: share of each of the twelve regions (4 a vec). snow: 0..1.
// carved: 1 on the modelled rock, whose shape brings its own ledges and joints. light: how open it lies to the sky.
void rim_cliff(inout vec3 c, inout vec3 n, inout float rough, vec3 p, vec3 gn, vec4 nb, vec4 nm, vec4 wa, vec4 wb, vec4 wc, float snow, float carved, float light) {
	float cliff = smoothstep(0.80, 0.55, gn.y) * max(smoothstep(4050.0, 4550.0, length(p.xz + vec2(0.0, 2048.0))), carved * 0.75);
	if (cliff > 0.01) {
		// The beds dip gently one way, swell and thin: the same lines as in tools/rim/carve_cliffs.py.
		float level = p.y + p.x * 0.055 - p.z * 0.035 + 15.0 * sin(p.x * 0.0061 + 1.3 * sin(p.z * 0.0043)) + 9.0 * sin(p.z * 0.0097 + p.x * 0.0038);
		float bed = (level + (nm.r - 0.5) * 4.0 + sin(level * 0.043) * 9.0 + sin(level * 0.017 + 2.0) * 12.0) / 27.0;
		float fine = 0.5 + 0.5 * sin(level * 1.7 + (nm.g - 0.5) * 5.0) * smoothstep(1.2, 0.3, fwidth(level));
		vec3 r = fract(sin(vec3(floor(bed)) * vec3(12.99, 78.23, 37.72)) * 4375.85);
		float tone = mix(0.40, 0.78, r.x * r.x) * mix(0.90, 1.05, fine);
		float grey = dot(c, vec3(0.333));
		vec3 stone = mix(vec3(0.46, 0.43, 0.40) * (1.0 - 0.72 * wb.y) * (0.65 + 0.35 * clamp(grey / 0.22, 0.0, 2.0)), c, 0.35) * mix(vec3(1.05, 0.96, 0.88), vec3(0.88, 0.95, 1.06), r.y);
		// Rain washes the open faces pale and leaves the hollows dark and damp.
		tone *= mix(1.0, mix(0.38, 1.10, smoothstep(0.10, 0.80, light)) * mix(0.78, 1.12, smoothstep(0.35, 0.65, nm.b * 0.6 + nb.g * 0.4)), carved);
		c = mix(c, stone * tone, cliff * (1.0 - 0.4 * snow));
	}
}

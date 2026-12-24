// Land round the two squares only (terrain_pbr with rim_beds > 0): the great beds of rock in the rim's cliffs.
// c, n, rough: colour, world normal and roughness so far. p: world place. gn: the ground's own normal.
// nb, nm: wide and middling noise. wa, wb, wc: share of each of the twelve regions (4 a vec). snow: 0..1.
void rim_cliff(inout vec3 c, inout vec3 n, inout float rough, vec3 p, vec3 gn, vec4 nb, vec4 nm, vec4 wa, vec4 wb, vec4 wc, float snow) {
	float cliff = smoothstep(0.80, 0.55, gn.y) * smoothstep(4050.0, 4550.0, length(p.xz + vec2(0.0, 2048.0)));
	if (cliff > 0.01) {
		// The beds dip gently one way, swell and thin, and carry finer beds inside them.
		float level = p.y + p.x * 0.055 - p.z * 0.035 + (nb.r - 0.5) * 34.0 + (nm.r - 0.5) * 3.0;
		float bed = (level + sin(level * 0.043) * 13.0 + sin(level * 0.017 + 2.0) * 19.0) / 27.0;
		float fine = 0.5 + 0.5 * sin(level * 1.7 + (nm.g - 0.5) * 5.0);
		float f = fract(bed);
		vec3 r = fract(sin(vec3(floor(bed)) * vec3(12.99, 78.23, 37.72)) * 4375.85);
		float tone = mix(0.46, 0.80, r.x) * mix(0.74, 1.0, smoothstep(0.0, 0.30, f)) * mix(1.0, 1.12, smoothstep(0.6, 0.95, f)) * mix(0.90, 1.05, fine);
		// One mountain under every region: dark earthy rock turns to its grey stone.
		float grey = dot(c, vec3(0.333));
		vec3 stone = mix(vec3(0.46, 0.43, 0.40) * (0.65 + 0.35 * clamp(grey / 0.22, 0.0, 2.0)), c, 0.35) * mix(vec3(1.05, 0.96, 0.88), vec3(0.88, 0.95, 1.06), r.y);
		// Joints break every bed upright, each at its own places.
		float along = dot(p.xz, normalize(vec2(-gn.z, gn.x) + 1e-4)) + (nm.g - 0.5) * 9.0;
		float jv = along / mix(11.0, 26.0, r.z) + r.y * 17.0;
		float joint = smoothstep(0.10, 0.02, abs(fract(jv) - 0.5)) * smoothstep(0.35, 0.6, fract(floor(jv) * 0.618 + r.x));
		float block = fract(sin(floor(jv + 0.5) * 12.7 + floor(bed) * 4.1) * 437.5);
		tone *= mix(1.0, 0.45, joint) * mix(0.84, 1.10, block);
		c = mix(c, stone * tone, cliff);
		// The top of a bed looks up, its foot hides under the one above.
		vec3 lean = vec3(0.0, smoothstep(0.66, 0.95, f) * 0.9 - smoothstep(0.28, 0.0, f) * 0.5, 0.0) + normalize(vec3(-gn.z, 0.0, gn.x) + 1e-4) * (block - 0.5) * 0.7;
		n = normalize(n + lean * cliff);
	}
}

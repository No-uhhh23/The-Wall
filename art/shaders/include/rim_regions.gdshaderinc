// Land round the two squares only (terrain_pbr with rim_beds > 0): tundra, black headlands, red desert, volcano slopes.
// c, n, rough: colour, world normal and roughness so far. p: world place. gn: the ground's own normal.
// nb, nm: wide and middling noise. wa, wb, wc: share of each of the twelve regions (4 a vec). snow: 0..1.
void rim_regions(inout vec3 c, inout vec3 n, inout float rough, vec3 p, vec3 gn, vec4 nb, vec4 nm, vec4 wa, vec4 wb, vec4 wc, float snow) {
	c *= mix(vec3(1.0), vec3(1.10, 0.66, 0.47), smoothstep(950.0, 600.0, distance(p.xz, vec2(3000.0, -4450.0))) * (1.0 - snow));
}

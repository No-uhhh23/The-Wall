shader_type spatial;
// The Leafmother's eyes (scripts/bosses/colossus/mother_body.gd): resin set in wood, the iris ringed like a cut trunk.
// The lids are part of the ball: `open` draws them apart. -Z looks out; `gaze` is where the iris is.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 amber : source_color = vec3(0.72, 0.27, 0.035);
uniform vec3 wood : source_color = vec3(0.30, 0.165, 0.08);
uniform vec3 gaze = vec3(0.0, 0.0, -1.0);
uniform float side = 1.0;      // +1: the nose is at -x
uniform float open : hint_range(0.0, 1.0) = 0.0;
uniform float glow : hint_range(0.0, 3.0) = 0.0;
varying vec3 v_p;
void vertex() { v_p = normalize(VERTEX); }
#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 p = normalize(v_p);
	vec3 g = normalize(gaze);
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), g));
	vec3 u = cross(g, r);
	vec2 q = vec2(dot(p, r), dot(p, u));
	float d = length(q);
	float a = atan(q.y, q.x);
	float ring = 0.5 + 0.5 * sin(d * 70.0 + sn_noise(vec2(a * 2.0, d * 9.0)) * 7.0);
	float fib = sn_noise(vec2(a * 16.0, d * 7.0));
	vec3 iris = mix(amber * vec3(0.10, 0.05, 0.03), amber * 0.7, smoothstep(0.60, 0.22, d)) * (0.45 + 0.45 * ring + 0.4 * fib);
	float pupil = smoothstep(0.17, 0.12, length(q * vec2(1.35, 0.95)));
	vec3 sap = mix(vec3(0.16, 0.085, 0.045), vec3(0.055, 0.030, 0.020), sn_fbm(p.xy * 6.0 + p.z));
	float in_ = smoothstep(0.66, 0.62, d);
	vec3 c = mix(sap, iris, in_);
	c *= 0.35;      // soot and dark resin; only the ring round the pupil burns
	c = mix(c, vec3(0.004), pupil);
	// The lids: grown wood, creased where they meet.
		float up_ = -0.06 + (0.25 - 0.80 * p.x * p.x) * open + 0.15 * p.x * side * open;      // drawn down to the nose: she means it
	float lo = -0.06 - (0.20 - 0.70 * p.x * p.x) * open;
	float lid = max(smoothstep(up_ - 0.012, up_ + 0.012, p.y), smoothstep(lo + 0.012, lo - 0.012, p.y));
	float edge = min(abs(p.y - up_), abs(p.y - lo));
	float grain = sn_noise(vec2(p.x * 3.0, p.y * 26.0 + sn_noise(p.xy * 4.0) * 5.0));
	vec3 w = wood * 0.55 * (0.25 + 1.1 * grain) * mix(0.15, 1.0, smoothstep(0.0, 0.12, edge)) * (0.45 + 0.55 * abs(sin(p.y * 34.0 + grain * 4.0)));
	float shade = mix(0.10, 1.0, smoothstep(0.0, 0.24, up_ - p.y)) * mix(0.25, 1.0, smoothstep(0.62, 0.15, abs(p.x)));      // deep under the brow
	ALBEDO = mix(c * shade, w, lid);
	ROUGHNESS = mix(0.26, 0.8, lid);
	SPECULAR = mix(0.35, 0.2, lid);
	float core = exp(-pow((d - 0.27) * 9.0, 2.0));      // it burns close round the pupil and dies out to the rim
	EMISSION = (amber * (0.10 + 0.25 * ring) * smoothstep(0.66, 0.25, d) + vec3(1.0, 0.56, 0.16) * core * (1.3 + 0.9 * fib)) * (1.0 - pupil) * (1.0 - lid) * shade * glow;
}
}

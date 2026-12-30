// Mist that lies on the land beyond the Wall: thick in the hollows, thin on the crowns, drifting in banks,
// bright towards the sun and cool away from it. Read by the full-screen pass (ground_mist.gdshader) and by
// the lakes, which are drawn after it. scripts/beyond/ground_mist.gd fills the numbers.
//
// The ray from the eye is cut in pieces that grow with distance; between two cuts the mist is worked out
// exactly (it thins evenly with height), so there are no bands and nothing has to be blurred or dithered.

group_uniforms mist;
uniform float mist_amount = 0.0;                     // 0 = none, and it costs nothing
uniform sampler2D mist_land : filter_linear, repeat_disable;      // the lie of the land, one height every 32 m or so
uniform sampler2D mist_noise : filter_linear_mipmap, repeat_enable;
uniform vec4 mist_square = vec4(-2048.0, -6144.0, 4096.0, 8192.0);      // where that map lies: x, z, width, length
uniform float mist_thin = 0.11;                      // how fast it thins with height, per metre
uniform float mist_banks : hint_range(0.0, 1.0) = 0.7;      // 0 = an even veil, 1 = banks with clear air between
uniform float mist_near = 14.0;                      // metres of clear air round you
uniform float mist_most = 0.86;                      // it never hides a thing completely
uniform vec3 mist_shade = vec3(0.3);                 // its colour away from the sun (linear, as bright as it is)
uniform vec3 mist_sun = vec3(0.0);                   // what the sun or the moon adds
uniform vec3 mist_sun_dir = vec3(0.0, 1.0, 0.0);
group_uniforms;

const float MIST_REACH = 1100.0;
const int MIST_CUTS = 9;

float mist_log(vec3 p) {
	vec2 uv = (p.xz - mist_square.xy) / mist_square.zw;
	float land = textureLod(mist_land, uv, 0.0).r;
	float h = max(p.y - max(land, 0.0), -9.0);
	vec4 n = textureLod(mist_noise, p.xz / 640.0 + TIME * vec2(0.0011, 0.0006), 0.0);
	float n2 = textureLod(mist_noise, p.zx / 173.0 - TIME * vec2(0.0031, -0.0014), 0.0).g;
	float bank = smoothstep(0.30, 0.68, n.r * 0.62 + n2 * 0.38);
	// (nothing past the two squares: the land round them has air of its own)
	vec2 rim = smoothstep(vec2(0.0), vec2(0.035, 0.0175), uv) * smoothstep(vec2(0.0), vec2(0.035, 0.0175), 1.0 - uv);
	return -h * mist_thin * (0.75 + 0.5 * n2) + log(mix(1.0, 0.04 + 1.5 * bank, mist_banks) * rim.x * rim.y + 1e-5);
}

// rgb: its colour; a: how much of what lies behind it is hidden.
vec4 ground_mist(vec3 eye, vec3 dir, float dist) {
	if (mist_amount <= 0.0) return vec4(0.0);
	float reach = min(dist, MIST_REACH);
	if (reach <= mist_near) return vec4(0.0);
	float t0 = mist_near;
	float e0 = mist_log(eye + dir * t0);
	float sum = 0.0;
	for (int i = 1; i <= MIST_CUTS; i++) {
		float f = float(i) / float(MIST_CUTS);
		float t1 = mix(mist_near, reach, f * f);
		float e1 = mist_log(eye + dir * t1);
		float d = e1 - e0;
		float mean = abs(d) > 0.01 ? (exp(e1) - exp(e0)) / d : exp(e0);
		sum += mean * (t1 - t0) * smoothstep(0.0, 120.0, (t0 + t1) * 0.5 - mist_near);
		t0 = t1;
		e0 = e1;
	}
	float a = (1.0 - exp(-sum * mist_amount)) * mist_most;
	float s = max(dot(dir, mist_sun_dir), 0.0);
	float s2 = s * s;
	vec3 c = mist_shade + mist_sun * (0.16 + 0.30 * s2 + 0.6 * s2 * s2 * s2 * s2);
	return vec4(c, a);
}

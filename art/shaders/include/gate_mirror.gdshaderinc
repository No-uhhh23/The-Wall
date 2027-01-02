// What stands on the screen above a piece of still water, found with one look at the picture and one at its depth, and
// the see-through bank of air behind a giant worked out again (gate_pool.gdshader, sign_mirror.gdshader).
uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_linear_mipmap;      // (the finishing pass has it with its smaller copies already)
uniform sampler2D behind : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 sky : source_color = vec3(0.4, 0.45, 0.5);      // where the mirror finds nothing
uniform vec4 giant = vec4(0.0);      // where it stands, and its size
uniform vec3 bank_at = vec3(0.0);    // the bank of air behind it (STAGE), as in sight_glow
uniform vec2 bank_half = vec2(0.0);
uniform vec3 bank_low : source_color = vec3(0.0);
uniform vec3 bank_high : source_color = vec3(0.0);
uniform float bank_thick = 0.0;
uniform float bank_calm = 0.0;
uniform vec4 disc = vec4(0.0);
uniform vec3 disc_light : source_color = vec3(1.0, 0.80, 0.50);
uniform float hour = 1.0;
uniform vec4 pour = vec4(0.0);      // what runs down the giant and shines (see-through too): beside its middle, half as wide, from, to (in its own size)
uniform vec3 pour_light : source_color = vec3(1.0, 0.42, 0.10);

// here: the point on the water, back: where the eye's ray goes from there.
vec3 in_the_mirror(vec3 here, vec3 back, vec3 camera, mat4 view_matrix, mat4 projection, mat4 inv_projection) {
	float far_ = length(here - camera);
	vec3 seen = sky * hour;
	float reach = max(distance(giant.xz, here.xz), 40.0);
	vec4 c = projection * view_matrix * vec4(here + back * reach, 1.0);
	bool open_ = true;
	if (c.w > 0.0) {
		vec2 uv = clamp(c.xy / c.w * 0.5 + 0.5, vec2(0.004), vec2(0.996));
		float d = textureLod(behind, uv, 0.0).r;
		vec4 s = inv_projection * vec4(uv * 2.0 - 1.0, d, 1.0);
		float away = d <= 0.0 ? 100000.0 : length(s.xyz / s.w);
		if (away > far_ + 5.0) {
			seen = textureLod(picture, uv, 2.2).rgb;      // rain a finger deep over rough stone never lies like glass: soft shapes, no lines
			open_ = away > distance(bank_at, camera);
		} else {
			seen *= 0.45;      // somebody stands between: dark in the mirror
			open_ = false;
		}
	}
	if (open_ && bank_thick > 0.0) {
		vec2 to = bank_at.xz - here.xz;
		vec2 dir = normalize(to);
		vec3 hit = here + back * length(to) / max(dot(back.xz, dir), 0.05);
		vec2 p = vec2(dot(hit.xz - bank_at.xz, vec2(-dir.y, dir.x)), bank_at.y - hit.y) / bank_half;
		float sheet = smoothstep(1.0, 0.70, abs(p.x)) * smoothstep(-1.0, -0.20, p.y);
		float soft = smoothstep(1.15, 0.25, length(vec2(p.x, max(-p.y, 0.0))));
		vec3 air = mix(bank_low, bank_high, smoothstep(0.62, -0.62, p.y) * bank_calm);
		if (disc.z > 0.0) {
			float from = length((p - disc.xy) * vec2(disc.w, 1.0)) / disc.z;
			air = mix(air, disc_light, 0.5 * exp(-max(from - 1.0, 0.0) * 0.85)) + disc_light * (1.3 * smoothstep(1.06, 0.94, from) + 0.35 * exp(-max(from - 1.0, 0.0) * 2.2));
		}
		seen = mix(seen, air * hour, bank_thick * mix(soft, sheet, bank_calm));
	}
	if (pour.y > 0.0) {
		vec2 to = giant.xz - here.xz;
		vec2 dir = normalize(to);
		vec3 hit = here + back * length(to) / max(dot(back.xz, dir), 0.05);
		float x = dot(hit.xz - giant.xz, vec2(-dir.y, dir.x)) / giant.w - pour.x;
		float y = (hit.y - giant.y) / giant.w;
		seen += pour_light * 1.6 * exp(-x * x / (pour.y * pour.y)) * smoothstep(pour.z - 0.05, pour.z, y) * smoothstep(pour.w + 0.05, pour.w, y) * (0.7 + 0.5 * sn_noise(vec2(x * 30.0, y * 4.0 + TIME * 0.3)));
	}
	return seen;
}

// How much of it the eye gets: almost nothing looking down, where the wet ground shows through, more the flatter one looks along it.
float glance_of(vec3 back) {
	return 0.03 + 0.52 * pow(1.0 - clamp(back.y, 0.0, 1.0), 3.5);
}

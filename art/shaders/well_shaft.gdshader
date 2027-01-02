shader_type spatial;
// The inside of a well (TownProps.well). A flat lid at street height, because neither the land nor the paving has a
// hole there: each pixel follows the eye down a round shaft of wet stone to dark water, so the depth shifts as one
// walks round it. UV = the way from the middle, 1 at the wall.
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform sampler2D face_paint : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float radius = 0.84;
uniform float water = 0.22;      // metres from the lid down to the water
uniform vec3 stone : source_color = vec3(0.43, 0.40, 0.345);
global uniform float night_amount;

#define TOON_NO_RIM
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_to;

void vertex() {
	v_to = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
}

// The wall at the angle of q, `down` metres under the lid.
vec3 wall(vec2 q, float down) {
	float a = atan(q.y, q.x) / TAU + 0.5;
	float row = floor(down / 0.27);
	float n = 11.0;
	vec2 b = vec2(a * n + 0.5 * mod(row, 2.0) + 0.3 * sn_noise(vec2(row * 3.1, 2.0)), down / 0.27);
	float id = fract(sin(mod(floor(b.x), n) * 12.9 + row * 78.2) * 437.5);
	vec2 e = min(fract(b), 1.0 - fract(b)) * vec2(TAU * radius / n, 0.27);
	float joint = smoothstep(0.004, 0.028, min(e.x, e.y) + 0.008 * (sn_noise(b * 9.0) - 0.5));
	float grain = textureLod(face_paint, vec2(a * 5.0, down * 1.1) + id, 1.0).g;
	vec3 c = stone * (0.55 + 0.5 * id) * (0.6 + 0.8 * grain);
	float wet = smoothstep(water - 0.45, water + 0.1, down + 0.25 * sn_noise(vec2(a * 14.0, down)));
	c = mix(c, vec3(0.035, 0.055, 0.022), smoothstep(0.45, 0.7, sn_noise(vec2(a * 26.0, down * 3.5)) * 0.7 + 0.3 * (1.0 - joint) + wet * 0.12));
	c *= mix(0.22, 1.0, joint) * (1.0 - 0.45 * wet);
	return c * exp(-max(down + 0.25, 0.0) * 1.15);      // light does not get far down
}

void fragment() {
	vec3 d = normalize(v_to);
	d.y = min(d.y, -0.05);
	vec2 p = UV * radius;
	// where the eye meets the round wall
	float a = dot(d.xz, d.xz);
	float h = dot(p, d.xz);
	float t = (-h + sqrt(max(h * h - a * (dot(p, p) - radius * radius), 0.0))) / max(a, 1e-4);
	float tw = water / -d.y;
	vec3 c;
	vec3 glow = vec3(0.0);
	if (t < tw) {
		c = wall(p + d.xz * t, -d.y * t);
	} else {
		vec2 q = p + d.xz * tw;
		// a drop falls now and then: rings go out and die at the wall
		float beat = TIME / 5.3;
		vec2 drop = (vec2(fract(sin(floor(beat) * 7.7) * 91.3), fract(sin(floor(beat) * 3.3) * 47.7)) - 0.5) * radius;
		float r = distance(q, drop);
		float age = fract(beat) * 5.3;
		float ring = sin((r - age * 0.55) * 34.0) * smoothstep(0.22, 0.0, abs(r - age * 0.55 + 0.1)) * exp(-age * 1.1);
		vec2 tilt = (vec2(sn_noise(q * 3.0 + TIME * 0.17), sn_noise(q.yx * 3.0 - TIME * 0.14 + 9.0)) - 0.5) * 0.10 + normalize(q - drop + 1e-4) * ring * 0.09;
		vec3 up = reflect(d, normalize(vec3(tilt.x, 1.0, tilt.y)));
		up.y = max(up.y, 0.05);
		float ua = max(dot(up.xz, up.xz), 1e-4);
		float uh = dot(q, up.xz);
		float ut = (-uh + sqrt(max(uh * uh - ua * (dot(q, q) - radius * radius), 0.0))) / ua;
		float top = water + 1.03;      // the coping over the water
		vec3 mirrored = up.y * ut > top ? vec3(0.30, 0.37, 0.44) * mix(1.0, 0.22, night_amount) : wall(q + up.xz * ut, water - up.y * ut) * 1.5;
		float fres = 0.10 + 0.90 * pow(1.0 - max(up.y, 0.0), 4.0);
		// what shows under it: the wall for a hand's breadth, then nothing
		vec3 under = refract(d, vec3(0.0, 1.0, 0.0), 0.75);
		float uaa = max(dot(under.xz, under.xz), 1e-4);
		float u2 = dot(q, under.xz);
		float td = (-u2 + sqrt(max(u2 * u2 - uaa * (dot(q, q) - radius * radius), 0.0))) / uaa;
		float deep = -under.y * td;
		c = vec3(0.006, 0.017, 0.019) + wall(q + under.xz * td, water + deep) * vec3(0.5, 0.9, 0.85) * exp(-td * 1.6);
		float rim = smoothstep(radius - 0.035, radius - 0.005, length(q));      // it wets the stone where it stands against it
		c *= 1.0 - 0.5 * rim;
		c = mix(c, mirrored, fres * 0.55);
		glow = mirrored * fres * 0.35;
	}
	v_paint = 0.5;
	ALBEDO = clamp(c, 0.0, 1.0);
	EMISSION = glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

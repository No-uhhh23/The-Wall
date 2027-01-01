shader_type spatial;
// The Wall: thrown clay pots (scripts/outpost/town/pottery.gd, which explains
// the vertex data). Bands of motifs, painted or carved, come from
// art/textures/stone/pottery_motifs.png; the glaze runs, crazes and chips here.
render_mode cull_back;

#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform sampler2D motifs : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform vec4 moss_color : source_color = vec4(0.34, 0.43, 0.17, 1.0);
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying flat vec4 v_me;       // number, glaze line, repeats, moss
varying flat vec3 v_paint_a;
varying flat vec3 v_paint_b;
varying flat vec3 v_glaze;
varying flat float v_code;
varying vec3 v_wn;
varying vec3 v_w;

void vertex() {
	v_me = CUSTOM0;
	v_paint_a = pow(CUSTOM1.rgb, vec3(2.2));
	v_glaze = pow(CUSTOM2.rgb, vec3(2.2));
	v_paint_b = pow(CUSTOM3.rgb, vec3(2.2));
	v_code = UV2.x;
	v_wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float id = v_me.x * 61.0;
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(5.0, 22.0, dist);
	// noise on a ring, so nothing has a seam at the back
	float a = UV.x * 6.28318;
	vec2 ring = vec2(cos(a), sin(a));
	float y = UV.y;
	vec3 clay = pow(COLOR.rgb, vec3(2.2));
	float n1 = sn_noise(ring * 1.3 + vec2(y * 4.0 + id, id * 1.7));
	float n2 = sn_noise(ring * 5.0 + vec2(id, y * 22.0));
	float n3 = sn_noise(ring * 21.0 + vec2(y * 90.0, id));
	vec3 c = clay;
	// the wheel's rings, grit in the clay, the dark side the fire licked
	float wheel = sn_noise(vec2(y * 95.0 + id, n1 * 0.6));
	c *= 0.90 + 0.14 * wheel * near + 0.10 * (n3 - 0.5) * near;
	c *= 0.82 + 0.30 * n2;
	c = mix(c, c * vec3(0.46, 0.42, 0.42), smoothstep(0.58, 0.86, n1) * 0.75);
	c = mix(c, c * vec3(1.14, 1.03, 0.90), smoothstep(0.5, 0.15, n1) * 0.5);

	float shine = 0.0;
	float height = wheel * 0.05 * near;
	if (v_code < 63.5) {
		float carved = step(31.5, v_code);
		float strip = floor(v_code - carved * 32.0 + 0.5);
		float rub = smoothstep(0.66, 0.80, n2 * 0.55 + n3 * 0.45 + (n1 - 0.5) * 0.35);       // where hands wore it off
		if (strip > 0.5) {
			vec2 flat_uv = vec2(UV.x * v_me.z, -UV2.y / 16.5);
			vec2 q = vec2(flat_uv.x, (strip + mix(0.985, 0.015, UV2.y)) / 16.0);
			vec4 m = textureGrad(motifs, q, dFdx(flat_uv), dFdy(flat_uv));
			float soft = 0.06 + 0.25 * smoothstep(6.0, 30.0, dist);
			float fig = smoothstep(0.5 - soft, 0.5 + soft, m.r + (n3 - 0.5) * 0.16);
			float two = smoothstep(0.5 - soft, 0.5 + soft, m.g + (n3 - 0.5) * 0.16);
			if (carved > 0.5) {
				// cut into the clay while it was wet, darkness rubbed in
				c = mix(c, c * 0.42, fig);
				c = mix(c, mix(c, v_paint_b, 0.75), two * (1.0 - rub));
				height -= m.r * 0.9 + m.g * 0.4;
			} else {
				float brush = 0.86 + 0.28 * sn_noise(vec2(UV.x * 130.0, y * 55.0 + id));
				c = mix(c, v_paint_a * brush, fig * (1.0 - rub * 0.85));
				c = mix(c, v_paint_b * brush, two * (1.0 - rub * 0.85));
			}
			// ruled lines close every band
			float rule = smoothstep(0.035, 0.02, min(UV2.y, 1.0 - UV2.y));
			c = mix(c, carved > 0.5 ? c * 0.5 : v_paint_a, rule * 0.8 * (1.0 - rub));
		}
		// the glaze: from the rim down to a wavering line, with runs that stopped in a bead
		if (v_me.y > 0.0) {
			float runs = sn_noise(vec2(UV.x * 17.0 + id, id));
			runs = max(runs, sn_noise(vec2((1.0 - UV.x) * 11.0 + id * 2.0, id)) * 0.8) * smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x);
			float line = v_me.y - pow(runs, 3.0) * v_me.y * 0.62 - 0.012 * n1;
			float g = smoothstep(line, line + 0.004 + fwidth(y), y);
			float bead = g * (1.0 - smoothstep(0.0, 0.035, y - line));
			float chip = smoothstep(0.70, 0.74, n2 * 0.5 + n3 * 0.5 - (1.0 - near) * 0.1);
			g *= 1.0 - chip;
			vec3 gl = v_glaze * (0.70 + 0.55 * n2) * (1.0 - bead * 0.35);
			gl = mix(gl, gl * vec3(1.25, 1.15, 0.9) + 0.02, smoothstep(0.5, 0.8, n1) * 0.6);
			float craze = abs(sn_noise(ring * 9.0 + vec2(y * 46.0, id)) - 0.5);
			gl *= 1.0 - 0.28 * (1.0 - smoothstep(0.0, 0.035, craze)) * near;
			c = mix(c, mix(gl, c * gl * 2.6, 0.38), g * 0.93);       // the drawing shows through
			shine = g;
			height = mix(height, height * 0.35 + bead * 0.5, g);
		}
	} else if (v_code < 64.5) {
		c = clay * (1.06 + 0.2 * (n3 - 0.5));                         // the lip, or a fresh break
	} else if (v_code < 65.5) {
		c *= 0.8;                                                      // inside
	} else {
		c = vec3(0.065, 0.042, 0.026) * (0.6 + 0.9 * n3);             // earth
	}
	// a crack from the rim on some
	if (fract(id * 3.7) > 0.45) {
		float at = fract(id * 1.9) * 0.8 + 0.1 + (sn_noise(vec2(y * 17.0, id)) - 0.5) * 0.10 + (sn_noise(vec2(y * 70.0, id)) - 0.5) * 0.02;
		float crack = (1.0 - smoothstep(0.0012, 0.0035 + fwidth(UV.x), abs(UV.x - at))) * smoothstep(0.35, 0.5, sn_noise(vec2(id * 3.0, y * 3.0)) + 0.15);
		c *= 1.0 - crack * 0.75;
	}
	// dust and splashes at the foot, moss where it stood still
	vec3 wn = normalize(v_wn);
	float foot = 1.0 - smoothstep(0.0, 0.16, y + (n2 - 0.5) * 0.12);
	c = mix(c, vec3(0.16, 0.125, 0.085) * (0.8 + 0.4 * n3), foot * 0.55);
	float m = v_me.w * 0.75 + foot * 0.30 * v_me.w + smoothstep(0.2, 0.9, wn.y) * 0.22 + (sn_fbm(v_w.xz * 3.0 + v_w.y * 2.3) - 0.5) * 1.1 + (n3 - 0.5) * 0.08;
	m = smoothstep(0.66, 0.80, m) * step(0.02, v_me.w);
	c = mix(c, moss_color.rgb * (0.55 + 0.7 * n3), m * 0.9);
	shine *= 1.0 - m;
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), 0.14);
	c *= mix(0.30, 1.0, COLOR.a);
	// light off the glaze: the sky along the sides, a soft window on the shoulder
	float fres = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 3.0);
	float spot = pow(max(dot(reflect(-VIEW, NORMAL), normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.40, 0.0)).xyz)), 0.0), 28.0);
	c += (vec3(0.55, 0.65, 0.75) * fres * 0.28 + vec3(1.0, 0.96, 0.88) * smoothstep(0.25, 0.75, spot) * 0.30) * shine;
	v_paint = n1;
	ALBEDO = clamp(c, 0.0, 1.0);

	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * 0.007 * (1.0 - smoothstep(6.0, 18.0, dist)), det));
	ROUGHNESS = mix(0.95, 0.3, shine);
	SPECULAR = 0.0;
}      // FIRST_PASS
}

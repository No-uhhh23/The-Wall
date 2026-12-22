shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
// A sea of clouds drifting between the cliff and the land below.
//
// The plane is only the lid of it: each pixel walks its view ray down through
// a slab `thickness` deep and looks at heaped cloud (a height field with frayed
// edges), so puffs have sides, tops and shaded bellies, and peaks stand in them.
// `steps`: more through a spyglass (CliffVista.set_lens).

#include "res://scenes/vista/materials/vista_common.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler3D billow_noise : repeat_enable, filter_linear_mipmap;
uniform float layer_coverage = 0.4;
uniform float layer_scale = 9000.0;
uniform float layer_height = -1050.0;    // the clouds' flat bottoms
uniform float thickness = 420.0;
uniform float opacity = 0.95;
uniform int steps = 10;
uniform float grain = 0.0;      // moves every frame when a temporal upscaler smooths it out
uniform vec3 lit_color : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 shade_color : source_color = vec3(0.58, 0.68, 0.88);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// How much cloud wants to be over a point, 0..1.
float cover(vec2 p, float lod) {
	vec2 uv = p / layer_scale + TIME * cloud_wind;
	float n = textureLod(cloud_noise, uv, lod).r * 0.62
		+ textureLod(cloud_noise, uv * 2.3 + vec2(0.37, 0.71) + TIME * cloud_wind, lod + 1.2).r * 0.26
		+ textureLod(cloud_noise, uv * 6.1 + vec2(0.11, 0.53), lod + 2.6).r * 0.12;
	return clamp((n - (1.0 - layer_coverage) + 0.03) / 0.26, 0.0, 1.0);
}

// Density at a point: a heap over the covered ground, billows eaten out of it.
// y = 0 at the flat bottom, 1 at the top of the slab.
float cloud(vec3 p, float y, float cov, float lod3) {
	float e = min(sqrt(cov) * 1.05 - y, y * 5.0 + 0.1);
	if (e <= 0.0) {
		return 0.0;
	}
	vec3 q = (p + vec3(TIME * 3.0, 0.0, TIME * 1.2)) / (thickness * 1.9);
	float n = textureLod(billow_noise, q, lod3).r;
	float d = clamp((n + e * 1.25 - 0.84) * 4.0, 0.0, 1.0);
	if (d > 0.0 && d < 1.0) {
		float w = textureLod(billow_noise, q.zxy * 4.3, lod3 + 2.1).g;
		d = clamp(d - (1.0 - w) * 0.55 * (1.0 - d), 0.0, 1.0);
	}
	return d;
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 dir = normalize(wp - cam);
	float down = max(-dir.y, 0.001);
	float t0 = max((cam.y - layer_height - thickness) / down, 0.0);
	float t1 = (cam.y - layer_height) / down;
	// stop at whatever stands in the clouds
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float solid = raw <= 0.0 ? 1e9 : length(v.xyz / v.w);
	t1 = min(min(t1, t0 + 6000.0), solid);
	float a = 0.0;
	vec3 light = vec3(0.0);
	if (t1 > t0 && steps > 0) {
		float len = (t1 - t0) / float(steps);
		// (an even scatter without rows: rows showed as stripes along the rims)
		vec3 h3 = fract(vec3(FRAGCOORD.xyx) * 0.1031);
		h3 += dot(h3, h3.yzx + 33.33);
		float jitter = fract((h3.x + h3.y) * h3.z + grain);
		// detail no finer than the pixel can carry
		float px = t0 * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
		float lod = max(log2(px * 512.0 / layer_scale), 0.0);
		float lod3 = max(log2(px * 64.0 / (thickness * 1.9)), 0.0);
		vec3 s = normalize(sun_dir);
		vec3 to_sun = normalize(vec3(s.x, max(s.y, 0.3), s.z)) * thickness * 0.16;
		// the sky's share stays cool, whatever the horizon's haze is
		vec3 sky = mix(vec3(dot(sky_light, vec3(0.3, 0.6, 0.1))), sky_light, 0.35);
		bool inside = false;
		int skins = 0;      // looked for at most twice a ray: it is the dear part
		for (int i = 0; i < steps; i++) {
			vec3 p = cam + dir * (t0 + (float(i) + jitter) * len);
			float y = (p.y - layer_height) / thickness;
			float cov = cover(p.xz, lod);
			if (cov <= 0.0) {
				inside = false;
				continue;
			}
			float d = cloud(p, y, cov, lod3);
			if (d > 0.01) {
				if (!inside && skins < 2) {
					skins++;
					// Find the skin of the cloud between this step and the last, so
					// neighbouring pixels agree on it instead of showing the steps.
					float lo = t0 + max(float(i) - 1.0 + jitter, 0.0) * len;
					float hi = t0 + (float(i) + jitter) * len;
					for (int k = 0; k < 5; k++) {
						float m = (lo + hi) * 0.5;
						vec3 pm = cam + dir * m;
						float ym = (pm.y - layer_height) / thickness;
						if (cloud(pm, ym, cover(pm.xz, lod), lod3) > 0.01) {
							hi = m;
						} else {
							lo = m;
						}
					}
					p = cam + dir * (hi + thickness * 0.03);
					y = (p.y - layer_height) / thickness;
					cov = cover(p.xz, lod);
					d = max(d, cloud(p, y, cov, lod3));
					inside = true;
				}
				float gone = 1.0 - exp(-d * d * len * 16.0 / thickness)      /* thin rims stay thin */;
				// one look toward the sun; the rest is guessed from the depth below the top
				float near = cloud(p + to_sun, y + to_sun.y / thickness, cov, lod3);
				float deep = max(sqrt(cov) - y, 0.0);
				float sunny = exp(-near * 1.5 - deep * 1.1);
				vec3 c = shade_color * sky * 1.15 * mix(0.45, 1.0, clamp(y * 1.3 + 0.1, 0.0, 1.0)) * (1.0 - 0.35 * near)
					+ lit_color * sun_light * sunny * 1.5;
				light += c * gone * (1.0 - a);
				a += gone * (1.0 - a);
				if (a > 0.97) {
					break;
				}
			} else {
				inside = false;
			}
		}
	}
	vec3 col = a > 0.0 ? light / a : vec3(0.0);
	vec3 at = cam + dir * t0;
	float h = vista_haze(at, cam);
	float grazing = smoothstep(0.03, 0.12, down);
	ALBEDO = mix(col, haze_color, h * 0.9);
	ALPHA = a * opacity * grazing * mix(1.0, 0.4, h);
}

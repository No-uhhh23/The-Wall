// Distant land below the cliff. Colours come from vertex data written by
// CliffVista (region ground colour, rock colour, snow line, glow); this
// shader adds slope rock, snow, forest patches, glowing veins, cloud
// shadows, soft wrapped light and its own aerial haze (scene fog is too
// thick for 20 km sight lines, so it is disabled here).

#include "res://scenes/vista/materials/vista_common.gdshaderinc"
#include "res://art/shaders/include/first_pass.gdshaderinc"
// Same soft toon lighting as the rest of the game (art/STYLE_GUIDE.md rule 9).
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 glow_color : source_color = vec3(0.35, 1.0, 0.85);
uniform float glow_strength = 1.6;
uniform vec3 snow_color : source_color = vec3(0.93, 0.96, 1.0);

#ifdef CUT_AWAY
// The coarse land leaves off where VistaFront's finer mesh takes over:
// x = distance from the cliff's middle, y = degrees off straight out. 0 = no cut.
uniform vec2 cut = vec2(0.0);
uniform vec2 cut_origin = vec2(0.0);
#endif

varying vec3 world_pos;
varying vec3 world_normal;
varying vec4 v_ground;
varying vec4 v_rock;
varying vec2 v_params;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	// Vertex colours are authored in sRGB; light in linear.
	v_ground = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
	v_rock = vec4(pow(CUSTOM0.rgb, vec3(2.2)), CUSTOM0.a);
	v_params = UV2;
}

// Detail noise without a visible repeat: two lookups turned against each
// other, at scales that never line up. The 1.4 keeps the original contrast.
// (One lookup repeated every 1.1 km: rows of identical forest patches and snow
// caps all the way to the horizon.)
float detail_free(vec2 p, float scale_m) {
	float a = texture(detail_noise, p / scale_m).r;
	float b = texture(detail_noise, vec2(0.62 * p.x - 0.78 * p.y, 0.78 * p.x + 0.62 * p.y) / (scale_m * 1.37) + 0.21).r;
	return clamp(0.5 + (a + b - 1.0) * 0.7, 0.0, 1.0);
}

// Photo ground and rock (the land beyond's own set), read at the size of crags.
uniform sampler2DArray ground_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray ground_nrm : filter_linear_mipmap, repeat_enable;
const float L_MEADOW = 9.0;
const float L_ROCK = 10.0;
const float L_RED = 11.0;
const float L_PALE = 14.0;

// Rock seen from the side it faces, so cliffs are not smeared top to bottom.
// Returns the photo's colour against its own average, and tips the normal.
vec3 rock_look(vec3 w, vec3 n, float layer, float m, float force, inout vec3 tip) {
	vec3 b = pow(abs(n), vec3(5.0));
	b = max(b - 0.04, vec3(0.0));
	b /= b.x + b.y + b.z;
	vec3 mean = textureLod(ground_tex, vec3(0.5, 0.5, layer), 10.0).rgb;
	vec3 c = vec3(0.0);
	vec2 ux = vec2(w.z, -w.y) / m;
	vec2 uy = w.xz / m;
	vec2 uz = vec2(w.x, -w.y) / m;
	// Gradients first: the lookups below sit in branches (most slopes need one or two).
	vec3 wx = dFdx(w) / m;
	vec3 wy = dFdy(w) / m;
	if (b.x > 0.0) {
		vec2 gx = vec2(wx.z, -wx.y);
		vec2 gy = vec2(wy.z, -wy.y);
		c += textureGrad(ground_tex, vec3(ux, layer), gx, gy).rgb * b.x;
		vec2 t = textureGrad(ground_nrm, vec3(ux, layer), gx, gy).xy * 2.0 - 1.0;
		tip += vec3(0.0, t.y, t.x) * b.x * force;
	}
	if (b.y > 0.0) {
		c += textureGrad(ground_tex, vec3(uy, layer), wx.xz, wy.xz).rgb * b.y;
		vec2 t = textureGrad(ground_nrm, vec3(uy, layer), wx.xz, wy.xz).xy * 2.0 - 1.0;
		tip += vec3(t.x, 0.0, -t.y) * b.y * force;
	}
	if (b.z > 0.0) {
		vec2 gx = vec2(wx.x, -wx.y);
		vec2 gy = vec2(wy.x, -wy.y);
		c += textureGrad(ground_tex, vec3(uz, layer), gx, gy).rgb * b.z;
		vec2 t = textureGrad(ground_nrm, vec3(uz, layer), gx, gy).xy * 2.0 - 1.0;
		tip += vec3(t.x, t.y, 0.0) * b.z * force;
	}
	return c / max(mean, vec3(0.01));
}

void fragment() {
#ifdef CUT_AWAY
	if (cut.x > 0.0) {
		vec2 q = world_pos.xz - cut_origin;
		if (dot(q, q) > cut.x * cut.x && abs(degrees(atan(q.x, q.y))) < cut.y) {
			discard;
		}
	}
	{
#else
	if (FIRST_PASS) {
		ROUGHNESS = 1.0;
		v_paint = 0.5;
	} else {
#endif
		vec3 n = normalize(world_normal);
		float slope = 1.0 - n.y;
		vec2 p = world_pos.xz;
		float d1 = detail_free(p, 1100.0);
		float d2 = detail_free(p + (d1 - 0.5) * 330.0, 210.0);
		float d3 = texture(detail_noise, (p + (d2 - 0.5) * 70.0) / 41.0).r;
		float detail = d1 * 0.5 + d2 * 0.3 + d3 * 0.2;

		vec3 g = v_ground.rgb * (0.82 + 0.36 * d2);
		float forest = v_ground.a * smoothstep(0.43, 0.52, d1 * 0.6 + d2 * 0.4)
			* (1.0 - smoothstep(0.12, 0.32, slope));

		float fp = length(fwidth(world_pos)) * 0.7;
		float away = length(world_pos - CAMERA_POSITION_WORLD);
		vec3 tip = vec3(0.0);
		float layer = v_rock.r > v_rock.b * 1.9 ? L_RED : (v_rock.b > v_rock.r * 1.25 ? L_PALE : L_ROCK);
		vec3 big = rock_look(world_pos + (d1 - 0.5) * 40.0, n, layer, 430.0, 1.5, tip);
		vec3 small = vec3(1.0);
		float see = 1.0 - smoothstep(2.0, 9.0, fp);
		if (see > 0.0) {
			small = mix(vec3(1.0), rock_look(world_pos + 31.0, n, layer, 97.0, 0.9 * see, tip), see);
		}
		float grit = dot(big * small, vec3(0.333));
		float rockiness = smoothstep(0.19, 0.50, slope + (detail - 0.5) * 0.62 + (1.0 - clamp(grit, 0.4, 1.6)) * 0.22 + v_params.y + (layer == L_RED ? 0.16 : 0.0));
		vec3 meadow = texture(ground_tex, vec3(p / 190.0, L_MEADOW)).rgb / max(textureLod(ground_tex, vec3(0.5, 0.5, L_MEADOW), 10.0).rgb, vec3(0.01));
		meadow *= mix(vec3(1.0), texture(ground_tex, vec3(p.yx / 43.0, L_MEADOW)).rgb / max(textureLod(ground_tex, vec3(0.5, 0.5, L_MEADOW), 10.0).rgb, vec3(0.01)), see);
		g *= mix(vec3(1.0), pow(meadow, vec3(1.7)), 0.85);
		// Sun-dried crowns, lusher hollows.
		g = mix(g, g * vec3(1.45, 1.12, 0.75), smoothstep(0.50, 0.75, d1) * v_ground.a * (1.0 - forest));
		if (forest > 0.01) {
			// A wood is crowns with the sun on one side and dark between them, not a dark stain.
			vec2 q = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86)) * p + (d2 - 0.5) * 60.0;
			vec2 s2 = normalize(sun_dir.xz + vec2(0.001));
			float top = texture(detail_noise, q / 165.0).r;
			float lee = texture(detail_noise, (q + mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86)) * s2 * 9.0) / 165.0).r;
			float crowns = 1.0 - smoothstep(5.0, 22.0, fp);
			float side = clamp(0.5 + (top - lee) * 4.5, 0.0, 1.0);
			vec3 leaf = mix(v_ground.rgb * vec3(0.26, 0.36, 0.30), v_ground.rgb * vec3(0.95, 0.92, 0.5), side * 0.75 + 0.35 * (top - 0.5));
			leaf *= mix(1.0, smoothstep(0.22, 0.48, top) * 0.75 + 0.35, 0.8);
			g = mix(g, mix(v_ground.rgb * vec3(0.44, 0.55, 0.38), leaf, crowns), forest);
		}
		vec3 r = v_rock.rgb * mix(vec3(1.0), pow(big * small, vec3(layer == L_RED ? 1.3 : 1.9)), 0.9) * (0.56 + 0.3 * d2);
		// Rock strata, strongest on the warm dry ranges.
		float strata = mix(0.04, 0.16, smoothstep(0.1, 0.4, v_rock.r - v_rock.b));
		r *= 1.0 - strata + strata * 2.0 * (0.5 + 0.5 * sin(world_pos.y * 0.07 + d2 * 6.0));
		// Thin soil: the steeper the turf or sand, the more of the stone's colour and grain in it.
		g = mix(g, mix(g, r, 0.55) * (0.6 + 0.4 * clamp(grit, 0.3, 1.6)), smoothstep(0.03, 0.24, slope));
		vec3 col = mix(g, r, rockiness);

		float snow = smoothstep(v_params.x - 70.0, v_params.x + 70.0, world_pos.y + (detail - 0.5) * 300.0)
			* (1.0 - smoothstep(0.17, 0.52, slope + (detail - 0.5) * 0.65 + (1.0 - clamp(grit, 0.4, 1.6)) * 0.25));
		col = mix(col, snow_color, snow);
		// Kilometres away single patches of snow and rock are smaller than a dot of the picture and
		// read as crumpled paper: let a far face settle to one calm colour, its shape kept by the light.
		vec3 calm = mix(v_rock.rgb * 0.75, snow_color * vec3(0.78, 0.86, 0.97), 0.62 * smoothstep(v_params.x - 420.0, v_params.x + 420.0, world_pos.y));
		col = mix(col, calm, 0.65 * smoothstep(1500.0, 7000.0, length(world_pos - CAMERA_POSITION_WORLD)) * smoothstep(v_params.x - 500.0, v_params.x, world_pos.y));

		// Thin glowing seams in exposed rock (Glimmerreach only, via v_rock.a).
		float vein = (1.0 - smoothstep(0.0, 0.008, abs(d1 - 0.5))) * smoothstep(0.55, 0.65, d2) * rockiness;
		float pulse = 0.65 + 0.35 * sin(TIME * 0.6 + d1 * 14.0);
		vec3 glow = glow_color * vein * v_rock.a * glow_strength * pulse * (1.0 - snow);

		n = normalize(n + tip * mix(0.25, 1.0, rockiness) * (1.0 - 0.6 * snow) * mix(1.0, 0.4, smoothstep(9000.0, 20000.0, away)));
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

		// Whole mountainsides turn from or to the sun, so ridges stand apart.
		col *= mix(0.48, 1.08, smoothstep(-0.15, 0.7, dot(normalize(world_normal), normalize(sun_dir))));
		float cloud = vista_cloud_shadow(world_pos, TIME);
		v_paint = d2;
		float h = vista_haze(world_pos, CAMERA_POSITION_WORLD);
		ALBEDO = col * cloud * (1.0 - h);
		EMISSION = haze_color * h + glow * (1.0 - h);
		ROUGHNESS = 1.0;
		SPECULAR = 0.15;
	}
}

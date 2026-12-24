shader_type spatial;
// What the wind tears off the Unfallen (tools/unfallen/wave.py, spray()): veils
// of spray standing up behind its crest, and a torn white fringe along its lip.
// UV.x along the crest in hundreds of metres, UV.y root to end. COLOR.r: 0 veil,
// 1 fringe. COLOR.g: which veil. COLOR.a: how thick.
// unfallen.gd gives it the same hour and air as the wave itself.
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float night = 0.0;
uniform float wet = 0.0;
uniform float flow_time = 0.0;
uniform vec3 haze_color = vec3(0.45, 0.60, 0.80);   // linear
uniform vec3 sky_top = vec3(0.10, 0.25, 0.60);
uniform vec3 sun_dir = vec3(0.0, 0.7, -0.7);
uniform vec3 sun_light = vec3(1.0);
uniform float haze_density = 0.00016;
uniform float haze_max = 0.62;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grey(vec3 c) { return dot(c, vec3(0.30, 0.55, 0.15)); }

void fragment() {
	vec3 to_eye = CAMERA_POSITION_WORLD - v_world;
	float dist = length(to_eye);
	vec3 v = to_eye / dist;
	float fringe = step(0.5, COLOR.r);
	vec2 uv = UV;
	float h = uv.y;
	// Veil: plumes that lean with the wind, thinning as they climb. It nearly stands still.
	vec2 q = vec2(uv.x + h * 0.35 + COLOR.g * 3.7, h);
	float broad = texture(noise_tex, vec2(q.x * 0.17 + flow_time * 0.0006, h * 0.10 + COLOR.g)).r;
	float plume = texture(noise_tex, vec2(q.x * 0.61 + flow_time * 0.0011, h * 0.33 - flow_time * 0.0016)).g;
	float fine = texture(noise_tex, vec2(q.x * 2.3 + flow_time * 0.002, h * 1.1 - flow_time * 0.004)).b;
	float mass = broad * 0.50 + plume * 0.34 + fine * 0.16;
	// Thick here, hardly there: of one even weight it was a straight white band down the wave's end.
	float soft = log2(float(textureSize(noise_tex, 0).x) / 14.0);      // the broad part of the noise only
	float gale = textureLod(noise_tex, vec2(uv.x * 0.21 + COLOR.g * 0.4 + h * 0.05, 0.6), soft).r * 0.6 + textureLod(noise_tex, vec2(uv.x * 0.47 + h * 0.09, 0.2 + COLOR.g * 0.3), soft).g * 0.4;
	float veil = smoothstep(0.20 + 0.20 * h, 0.44 + 0.20 * h, mass) * (1.0 - smoothstep(0.35, 1.0, h)) * smoothstep(0.0, 0.10, h) * 0.95 * mix(0.08, 1.0, smoothstep(0.42, 0.58, gale));
	// Fringe: whole at the lip, torn to threads and beads below it.
	float strand = texture(noise_tex, vec2(uv.x * 3.1 + h * 0.08, h * 0.22)).r * 0.55 + texture(noise_tex, vec2(uv.x * 8.3, h * 0.9 + 0.3)).g * 0.45;
	float torn = smoothstep(0.10 + 0.52 * h, 0.22 + 0.56 * h, strand) * smoothstep(0.0, 0.42, h + (strand - 0.5) * 0.5);
	// In places the lip is bare, in others it streams: seen from its end it was one straight white band.
	float gust = texture(noise_tex, vec2(uv.x * 0.43 + 0.2, h * 0.11)).g;
	torn *= mix(1.0, smoothstep(0.34, 0.62, gust + 0.10 * (1.0 - h)), smoothstep(400.0, 1200.0, dist));
	float a = mix(veil, torn * 0.96, fringe) * COLOR.a;

	// White water: as much of the sky's light as there is, hardly any of its blue.
	float bright = clamp(grey(sun_light), 0.0, 2.0);
	vec3 sky = haze_color * 0.7 + sky_top * 0.4;
	sky = mix(sky, vec3(grey(sky)), 0.65);
	float through = pow(clamp(dot(-v, sun_dir) * 0.5 + 0.5, 0.0, 1.0), 4.0);
	vec3 lit = vec3(0.96, 0.98, 1.0) * (sky * 0.95 + sun_light * (0.30 + 0.42 * through));
	lit += night * mix(vec3(0.10, 0.34, 0.33), vec3(0.42, 0.40, 0.28), h * 0.5) * mix(0.45, 0.55, fringe);

	float low = exp(-max(v_world.y, 0.0) / 260.0);
	float fog = min((1.0 - exp(-dist * haze_density * (1.0 + 1.6 * low))) * haze_max / 0.62 * 0.9, haze_max + 0.25 * low);
	vec3 air = haze_color * (1.0 + 0.35 * pow(clamp(dot(-v, sun_dir), 0.0, 1.0), 6.0) * bright);
	ALBEDO = mix(lit, air, clamp(fog * mix(0.8, 0.55, fringe), 0.0, 0.92));
	ALPHA = a * mix(smoothstep(250.0, 750.0, dist), smoothstep(3.0, 40.0, dist), fringe) * (1.0 - 0.3 * wet * (1.0 - fringe));
}

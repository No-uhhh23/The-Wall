shader_type spatial;
// One falling or flying speck of weather: a raindrop, a grain of sand, a
// snowflake, ash, a splinter of glass. Used by scripts/polish/weather_fx.gd.
// The quad's Y runs along the flight, so a speck coming straight at you is a
// point, not a bar. Nothing is drawn right in front of the camera, and a speck
// thinner than a pixel is drawn one pixel wide and fainter, so it never sparkles.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform vec2 size = vec2(0.01, 0.5);          // metres: across, along the flight
uniform vec3 light = vec3(1.0);               // colour of the light around (linear), set each frame
uniform float opacity = 1.0;
uniform float near_from = 1.5;                // invisible closer than this ...
uniform float near_to = 5.0;                  // ... whole from here on
uniform float min_pixels = 1.2;
uniform float flake : hint_range(0.0, 1.0) = 0.0;   // 0 = streak, 1 = ragged flake
uniform float gust_amount = 0.0;
uniform vec2 wind = vec2(1.0, 0.0);
uniform float gust_travel = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying float v_alpha;
varying float v_seed;

void vertex() {
	vec3 centre = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float s = length(MODEL_MATRIX[1].xyz);
	vec3 along = mat3(VIEW_MATRIX) * (MODEL_MATRIX[1].xyz / max(s, 0.0001));
	float dist = length(centre);
	vec3 to_eye = -centre / max(dist, 0.001);
	vec3 flat_dir = along - to_eye * dot(along, to_eye);
	float across_view = length(flat_dir);
	vec3 up = across_view > 0.02 ? flat_dir / across_view : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(up, to_eye));
	float px = size.x * s * PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5 / max(-centre.z, 0.05);
	px = abs(px);
	float widen = max(1.0, min_pixels / max(px, 0.001));
	float w = size.x * s * widen;
	float l = max(size.y * s * across_view, w);
	v_seed = INSTANCE_CUSTOM.z * 17.0;
	float life = smoothstep(0.0, 0.12, INSTANCE_CUSTOM.y) * (1.0 - smoothstep(0.85, 1.0, INSTANCE_CUSTOM.y));
	v_alpha = opacity * COLOR.a * life / widen * smoothstep(near_from, near_to, dist);
	if (gust_amount > 0.0) {
		vec2 p = MODEL_MATRIX[3].xz;
		float g = textureLod(noise_tex, vec2(dot(p, wind) - gust_travel, dot(p, vec2(-wind.y, wind.x))) / vec2(110.0, 160.0), 0.0).r;
		v_alpha *= mix(1.0, smoothstep(0.3, 0.7, g) * 1.5, gust_amount);
	}
	if (v_alpha < 0.004 || s < 0.001) {
		VERTEX = vec3(0.0, 0.0, 10.0);   // behind the camera: costs no pixels
	} else {
		VERTEX = centre + side * VERTEX.x * w + up * VERTEX.y * l;
	}
	NORMAL = to_eye;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float streak = (1.0 - p.x * p.x) * smoothstep(1.0, 0.1, abs(p.y));
	// Each flake squashed and nicked its own way.
	float turn = v_seed * 2.3;
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	q.x *= 1.15 + 0.5 * fract(v_seed * 3.7);
	float ang = atan(q.y, q.x);
	float edge = 0.86 + 0.06 * sin(ang * 3.0 + v_seed) + 0.05 * sin(ang * 7.0 - v_seed * 2.0);
	float flaked = 1.0 - smoothstep(edge - 0.45, edge, length(q));
	ALBEDO = COLOR.rgb * light;
	ALPHA = clamp(v_alpha * mix(streak, flaked, flake), 0.0, 1.0);
}

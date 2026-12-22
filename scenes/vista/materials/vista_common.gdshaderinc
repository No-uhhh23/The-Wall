// Shared by every material in the cliff vista. CliffVista sets these
// uniforms on each material at runtime so haze, sun and clouds agree.

uniform vec3 haze_color : source_color = vec3(0.70, 0.76, 0.86);
uniform float haze_density = 0.0001;
uniform float haze_max = 0.97;
uniform vec3 sun_dir = vec3(0.35, 0.7, 0.6);
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform float cloud_height = -1050.0;
uniform float cloud_scale = 9000.0;
uniform float cloud_coverage = 0.4;
// What light there is, for the unlit materials (clouds): the sun or moon, and the sky.
uniform vec3 sun_light = vec3(1.0);
uniform vec3 sky_light = vec3(1.0);
uniform vec2 cloud_wind = vec2(0.0016, 0.0007);

// Thicker low down in the valleys, thinner around the peaks, so ranges
// stack in lighter, bluer layers with distance.
float vista_haze(vec3 wp, vec3 cam) {
	float d = length(wp - cam);
	float thick = mix(1.2, 0.8, smoothstep(cloud_height - 1500.0, cloud_height, wp.y));
	// Power curve: clear for the first few km, then layers fade fast.
	return min(1.0 - exp(-pow(d * haze_density * thick, 2.2)), haze_max);
}

float vista_cloud_density(vec2 p, float coverage, float scale, float t) {
	vec2 uv = p / scale + t * cloud_wind;
	float n = texture(cloud_noise, uv).r * 0.62
		+ texture(cloud_noise, uv * 2.3 + vec2(0.37, 0.71) + t * cloud_wind).r * 0.26
		+ texture(cloud_noise, uv * 6.1 + vec2(0.11, 0.53)).r * 0.12;
	return smoothstep(1.0 - coverage, 1.0 - coverage + 0.14, n);
}

// 1.0 = in sunlight, lower = under a cloud of the main cloud layer.
float vista_cloud_shadow(vec3 wp, float t) {
	if (wp.y > cloud_height) {
		return 1.0;
	}
	vec3 s = normalize(sun_dir);
	float k = (cloud_height - wp.y) / max(s.y, 0.15);
	vec2 q = wp.xz + s.xz * k;
	return 1.0 - 0.55 * vista_cloud_density(q, cloud_coverage, cloud_scale, t);
}

shader_type canvas_item;
// The round minimap: a turning, inked look at the ground round the player.
// Outpost: the straight-down photograph with the cave plan (MiniCharts).
// Beyond: shaded, tinted and contoured right here from the land's own height
// grid, so it stays sharp up close without a second camera.

uniform sampler2D chart : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D trails : filter_linear, repeat_disable;
uniform sampler2D rim_chart : source_color, filter_linear, repeat_disable;   // a: 128 + metres inside the rim
uniform sampler2D rim_heights : filter_linear, repeat_disable;
uniform vec2 rim_pos = vec2(0.0);
uniform vec2 rim_size = vec2(1.0);
uniform bool land = false;          // false: photograph, true: height grid
uniform vec2 rect_pos = vec2(0.0);  // the chart's corner in the world (x, z)
uniform vec2 rect_size = vec2(1.0);
uniform vec2 centre = vec2(0.0);    // the player (x, z)
uniform float radius = 70.0;        // metres from the middle to the rim
uniform float turn = 0.0;           // camera yaw
uniform float grid = 4.0;           // metres between height samples
uniform float level = 1.0;          // brightens a photograph taken at night
// The sheet that lies next to this one (the town's beside the land's and the other way round): read where this one ends.
uniform sampler2D beside : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 beside_pos = vec2(0.0);
uniform vec2 beside_size = vec2(0.0);      // 0: there is none
uniform float beside_level = 1.0;
uniform bool out_of_town = false;          // `chart` is the land's sheet, `beside` the town's
const float TOWN_HALF = 271.0;             // where one sheet hands over to the next (both show the same there)

const vec3 PAPER = vec3(0.86, 0.78, 0.62);
const vec3 INK = vec3(0.22, 0.15, 0.11);

float h_at(vec2 w) {
	// Height samples sit on the grid's corners, texels on their middles.
	vec2 in_it = step(rect_pos, w) * step(w, rect_pos + rect_size);
	if (in_it.x * in_it.y < 0.5) {
		return texture(rim_heights, ((w - rim_pos) / 8.0 + 0.5) / vec2(textureSize(rim_heights, 0))).r;
	}
	vec2 n = vec2(textureSize(heights, 0));
	return texture(heights, ((w - rect_pos) / grid + 0.5) / n).r;
}

float line_at(float h, float step_m, float width) {
	float v = h / step_m;
	float w = max(fwidth(v), 0.0001);
	float d = abs(fract(v - 0.5) - 0.5) / w;
	return (1.0 - smoothstep(width - 0.5, width + 0.5, d)) * (1.0 - smoothstep(0.25, 0.6, w));
}

vec3 paint_land(vec2 w, vec2 uv) {
	float h = h_at(w);
	float e = grid * 1.5;
	vec3 n = normalize(vec3(h_at(w - vec2(e, 0.0)) - h_at(w + vec2(e, 0.0)), 2.0 * e,
			h_at(w - vec2(0.0, e)) - h_at(w + vec2(0.0, e))));
	float shade = clamp(dot(n, normalize(vec3(-0.6, 0.75, -0.5))), 0.0, 1.0);
	vec4 round_it = texture(rim_chart, (w - rim_pos) / rim_size);
	vec2 in_it = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	vec3 c = mix(round_it.rgb, texture(chart, uv).rgb, in_it.x * in_it.y);
	c = mix(c, c * 0.6, clamp((1.0 - n.y) * 2.0, 0.0, 1.0));
	c = mix(c, PAPER * (0.45 + 0.7 * dot(c, vec3(0.299, 0.587, 0.114))), 0.3);
	c *= 0.5 + 0.8 * shade;
	c = mix(c, INK, 0.28 * line_at(h, 10.0, 0.5));
	c = mix(c, INK, 0.35 * line_at(h, 50.0, 0.9));
	float t = texture(trails, uv).r * in_it.x * in_it.y;
	c = mix(c, vec3(0.93, 0.83, 0.62), smoothstep(0.25, 0.6, t) * 0.8);
	vec3 water = mix(vec3(0.36, 0.56, 0.6), vec3(0.14, 0.28, 0.38), clamp(-h / 25.0, 0.0, 1.0));
	float past = 128.0 - round_it.a * 255.0;       // metres past the rim: cliffs that sink into cloud
	c = mix(mix(water, c, smoothstep(-0.3, 0.3, h)), c, step(0.0, past));
	c = mix(c, INK, 0.7 * (1.0 - smoothstep(1.0, 3.5, abs(past))));
	return mix(c, vec3(0.86, 0.85, 0.82), smoothstep(8.0, 90.0, past));
}

// Past the sheet's edge its last strip is drawn again, mirrored: the Wall goes on as rock and the air past the mountain
// as air. Standing by the Wall you see some thirty metres over the sheet, and that was a black wedge.
vec2 fold(vec2 uv) {
	vec2 over = max(-uv, uv - 1.0);
	return mix(uv, mix(clamp(over, 0.0, 1.0), 1.0 - clamp(over, 0.0, 1.0), step(0.5, uv)), step(0.0, over));
}

vec3 paint_photo(sampler2D sheet, vec2 uv, float light) {
	vec2 px = 1.2 / vec2(textureSize(sheet, 0));
	vec3 c = texture(sheet, uv).rgb;
	vec3 dx = texture(sheet, uv + vec2(px.x, 0.0)).rgb - texture(sheet, uv - vec2(px.x, 0.0)).rgb;
	vec3 dy = texture(sheet, uv + vec2(0.0, px.y)).rgb - texture(sheet, uv - vec2(0.0, px.y)).rgb;
	float edge = clamp((abs(dot(dx, vec3(0.333))) + abs(dot(dy, vec3(0.333)))) * 2.5 * light, 0.0, 1.0);
	c = min(c * light, vec3(1.0));
	c = mix(c, PAPER * (0.4 + 0.75 * dot(c, vec3(0.299, 0.587, 0.114))), 0.3);
	return mix(c, INK, edge * 0.12);      // (the chart has its own ink)
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float s = sin(turn);
	float k = cos(turn);
	vec2 w = centre + vec2(q.x * k + q.y * s, -q.x * s + q.y * k) * radius;
	vec2 uv = (w - rect_pos) / rect_size;
	vec3 c;
	if (land) {
		c = paint_land(w, uv);
	} else {
		vec2 next = (w - beside_pos) / max(beside_size, vec2(1.0));
		bool there = beside_size.x > 0.0 && (abs(w.x) < TOWN_HALF) == out_of_town && next.x >= 0.0 && next.x <= 1.0;
		c = there ? paint_photo(beside, fold(next), beside_level) : paint_photo(chart, fold(uv), level);
	}
	c *= 1.0 - 0.45 * smoothstep(0.7, 1.0, r);
	float aa = fwidth(r);
	COLOR = vec4(c, 0.94 * (1.0 - smoothstep(1.0 - aa, 1.0, r)));
}

shader_type canvas_item;
// A bar of the HUD (scripts/ui/vital_bar.gd): a forged frame with pointed ends
// and an optional gem in a setting, an engraved channel, and a fill that
// moves like something alive. Everything is measured in pixels of the bar.
uniform vec2 size = vec2(300.0, 30.0);
uniform float half_h = 9.0;            // half the height of the frame
uniform float rim = 3.2;               // thickness of the metal
uniform float gem = 1.0;               // 1 = a gem in a setting at the left end
uniform vec4 fill_color : source_color = vec4(0.72, 0.12, 0.16, 1.0);
uniform vec4 metal_color : source_color = vec4(0.72, 0.55, 0.30, 1.0);
uniform float value = 1.0;
uniform float trail = 1.0;             // what was just lost, or is on its way back
uniform float healing = 0.0;
uniform float hit = 0.0;               // 1 right after a blow, fading
uniform float warn = 0.0;              // 1 = nearly gone
uniform float notches = 4.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// Long six-sided plate, a little waisted before its points.
float plate(vec2 p, vec2 b) {
	p = abs(p);
	float point = (p.x + p.y * 0.8 - b.x) * 0.78;
	return max(p.y - b.y, point);
}
float diamond(vec2 p, float r) {
	p = abs(p);
	return (p.x + p.y - r) * 0.7071 + 0.06 * min(p.x, p.y);   // sides hollowed a touch
}
// Metal with a rounded section: `t` 0 at the outer edge, 1 at the inner one.
vec3 metal(float t, vec2 n, vec2 px) {
	float slope = cos(clamp(t, 0.0, 1.0) * 3.14159);          // +1 outer side, -1 inner side
	float ham = noise(px * 0.42) * 0.6 + noise(px * 1.1 + 9.0) * 0.4;
	float lit = dot(n * slope, normalize(vec2(-0.35, -0.94)));
	float k = 0.50 + 0.42 * lit + (ham - 0.5) * 0.34;
	vec3 c = metal_color.rgb * k * 1.25;
	c += vec3(1.0, 0.90, 0.68) * pow(clamp(lit * 0.75 + ham * 0.35, 0.0, 1.0), 7.0) * 0.75;
	c = mix(c, vec3(0.10, 0.075, 0.07), smoothstep(0.62, 0.9, noise(px * 0.16 + 31.0)) * 0.35);   // old tarnish
	return c;
}
void over(inout vec4 under, vec3 c, float a) {
	under.rgb = mix(under.rgb, c, a / max(a + under.a * (1.0 - a), 1e-4));
	under.a = a + under.a * (1.0 - a);
}

void fragment() {
	vec2 px = UV * size;
	float aa = max(fwidth(px.y), 0.001);
	float gr = size.y * 0.5 - 1.5;
	float left = gem > 0.5 ? gr * 0.9 : 1.5;
	vec2 c = vec2((left + size.x - 1.5) * 0.5, size.y * 0.5);
	vec2 b = vec2((size.x - 1.5 - left) * 0.5, half_h);
	vec2 q = px - c;
	float d = plate(q, b);
	float e = 0.6;
	vec2 n = normalize(vec2(plate(q + vec2(e, 0), b) - plate(q - vec2(e, 0), b), plate(q + vec2(0, e), b) - plate(q - vec2(0, e), b)) + 1e-5);
	vec4 o = vec4(0.0);
	// soft shadow, so it reads over snow as well as over night; red when warning
	vec3 halo = mix(vec3(0.02, 0.015, 0.03), vec3(0.9, 0.08, 0.06), warn);
	over(o, halo, (1.0 - smoothstep(0.0, 4.5, d)) * (0.5 + 0.35 * warn));
	over(o, metal((-d) / rim, n, px), 1.0 - smoothstep(-aa * 0.5, aa * 0.5, d));
	// the channel
	float in_d = d + rim;
	float inside = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, in_d);
	float ih = half_h - rim;
	float y = clamp(q.y / ih, -1.0, 1.0);
	vec2 span = vec2(gem > 0.5 ? gr * 1.75 : left + rim + ih * 0.3, size.x - 1.5 - rim - ih * 0.3);
	float x = (px.x - span.x) / (span.y - span.x);
	vec3 ch = mix(vec3(0.035, 0.03, 0.05), vec3(0.11, 0.095, 0.13), y * 0.5 + 0.5);
	// fill: deep at the edges, a wet light along the top, slow currents
	float flow = noise(vec2(px.x * 0.045 - TIME * 0.35, y * 0.9 + TIME * 0.1)) * 0.6 + noise(vec2(px.x * 0.13 - TIME * 0.7, y * 1.7)) * 0.4;
	vec3 f = fill_color.rgb * (0.62 + 0.75 * flow) * (1.0 - 0.45 * y * y);
	f += (fill_color.rgb * 0.5 + 0.22) * exp(-pow((y + 0.48) / 0.20, 2.0)) * (0.45 + 0.4 * flow);
	f *= mix(0.78, 1.12, smoothstep(0.0, 1.0, x));
	f = mix(f, vec3(1.0, 0.32, 0.2), warn * 0.45);
	float edge = value + (noise(vec2(y * 1.6, TIME * 1.6)) - 0.5) * 0.008;
	float w = aa / (span.y - span.x);
	float on = (1.0 - smoothstep(edge - w, edge + w, x)) * step(0.0005, value);
	on = value > 0.998 ? 1.0 : on;
	float lost = (1.0 - smoothstep(trail - w, trail + w, x)) * (1.0 - on) * step(value + 0.001, trail);
	vec3 gone = mix(mix(vec3(0.86, 0.60, 0.36), vec3(1.0, 0.97, 0.9), hit), fill_color.rgb * 0.55 + 0.35, healing) * (1.0 - 0.3 * y * y);
	ch = mix(ch, gone, lost * 0.92);
	ch = mix(ch, f, on);
	ch += (fill_color.rgb * 0.6 + 0.4) * exp(-abs(x - value) * (span.y - span.x) * 0.45) * step(0.002, value) * step(value, 0.997) * 0.55 * on;
	ch += hit * 0.22 * on;
	// engraved notches, and the shade of the frame on the channel
	if (notches > 0.5) {
		float g = abs(fract(x * notches + 0.5) - 0.5) / notches * (span.y - span.x);
		float nt = (1.0 - smoothstep(0.35, 0.35 + aa, g)) * step(0.02, x) * step(x, 0.98) * smoothstep(0.15, 0.45, abs(y));
		ch *= 1.0 - 0.55 * nt;
	}
	ch *= mix(0.45, 1.0, smoothstep(0.0, 2.2, -in_d));
	over(o, ch, inside);
	// the gem
	if (gem > 0.5) {
		vec2 g = px - vec2(gr + 0.5, size.y * 0.5);
		float gd = diamond(g, gr);
		vec2 gn = normalize(sign(g) + 1e-4);
		over(o, vec3(0.02, 0.015, 0.03), (1.0 - smoothstep(0.0, 3.0, gd)) * 0.55);
		over(o, metal(-gd / (rim * 1.05), gn, px + 40.0), 1.0 - smoothstep(-aa * 0.5, aa * 0.5, gd));
		float sd = gd + rim * 1.05;
		// cut facets: a table in the middle, four sloping sides
		vec2 a = abs(g) / gr;
		float table = 1.0 - smoothstep(0.26, 0.30, a.x + a.y);
		float side = 0.5 - 0.5 * dot(gn, vec2(0.45, 0.89)) + 0.12 * sign(g.x * g.y);
		vec3 s = fill_color.rgb * (0.35 + 0.95 * side);
		s = mix(s, fill_color.rgb * (0.9 + 0.35 * sin(TIME * 1.3)) + 0.10, table * 0.75);
		s += vec3(1.0, 0.96, 0.9) * exp(-dot(g - vec2(-0.17, -0.24) * gr, g - vec2(-0.17, -0.24) * gr) / (gr * gr * 0.012)) * 0.8;
		s = mix(s, vec3(1.0, 0.3, 0.2), warn * 0.6) + hit * 0.35;
		s *= mix(0.5, 1.0, smoothstep(0.0, 1.8, -sd));
		over(o, s, 1.0 - smoothstep(-aa * 0.5, aa * 0.5, sd));
	}
	COLOR = vec4(o.rgb, o.a * COLOR.a);
}

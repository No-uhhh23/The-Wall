// The cave's baked light (see cave_rock.gdshader). The three colours are set
// by CaveModel: they flicker, breathe and follow the hour.
uniform vec3 lamp_light = vec3(1.0, 0.62, 0.30);
uniform vec3 sky_light = vec3(0.9, 0.95, 1.0);
uniform vec3 glow_light = vec3(1.0);
uniform vec3 dark = vec3(0.27, 0.33, 0.46);      // so nothing is ever plain black

varying vec3 v_light;
varying vec3 v_way;
varying float v_open;

vec3 unfold(vec2 e) {
	vec3 d = vec3(e, 1.0 - abs(e.x) - abs(e.y));
	float t = max(-d.z, 0.0);
	d.xy += mix(vec2(t), vec2(-t), step(vec2(0.0), d.xy));
	return normalize(d);
}

// (varyings may only be written in vertex() itself, so this is a macro)
// (the glow of crystals and fungus is paled a little: it tints the stone, it does not paint it)
#define LIGHT_IN v_light = mix(vec3(dot(CUSTOM0.rgb * CUSTOM0.rgb, vec3(0.3, 0.45, 0.25))), CUSTOM0.rgb * CUSTOM0.rgb, 0.55) * 7.0 * glow_light + CUSTOM0.a * CUSTOM0.a * 8.0 * lamp_light + CUSTOM1.x * CUSTOM1.x * 8.0 * sky_light; v_open = CUSTOM1.w; v_way = unfold(CUSTOM1.yz * 2.0 - 1.0);

vec3 baked(vec3 n, vec3 fine, vec3 way) {
	float turn = clamp((dot(fine, way) + 0.22) / (max(dot(n, way), 0.0) + 0.22), 0.0, 2.2);
	float m = max(v_light.r, max(v_light.g, v_light.b)) + 1e-4;
	float much = pow(m, 0.76) * 1.30;
	much /= 1.0 + 0.16 * much;      // right over a candle the stone was bleached
	return v_light / m * much * mix(1.0, turn, 0.9)      // (lifted: light carries further than it would)
		 + dark * mix(0.36, 0.72, v_open) * (0.75 + 0.25 * fine.y);
}

shader_type spatial;
// The Wall: the glass of every lantern (TownFurniture.lantern). A flame burns
// behind old amber glass: white-hot in the middle of the pane, deep at its edges.
#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
// (DayNight finds these two by name and turns the lamps up at dusk.)
uniform vec4 emission_color : source_color = vec4(1.0, 0.7, 0.35, 1.0);
uniform float emission_energy = 2.2;
varying vec3 v_w;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float seed = floor(v_w.x * 0.5) * 3.1 + floor(v_w.z * 0.5) * 7.7;
	float beat = 0.86 + 0.28 * (sn_noise(vec2(TIME * 2.1, seed)) - 0.5) + 0.12 * (sn_noise(vec2(TIME * 7.0, seed + 4.0)) - 0.5);
	float blown = sn_noise(v_w.xy * 14.0 + v_w.z * 11.0);       // ripples in the glass
	float core = pow(f, 5.0) * (0.85 + 0.3 * blown);
	vec3 deep = emission_color.rgb * emission_color.rgb;
	vec3 hot = mix(emission_color.rgb, vec3(1.0, 0.93, 0.78), 0.65);
	v_paint = 0.5;
	ALBEDO = emission_color.rgb * 0.25;
	EMISSION = (mix(deep * 0.30, emission_color.rgb * 0.62, smoothstep(0.15, 0.85, f)) + hot * core * 0.75) * emission_energy * beat;
	ROUGHNESS = 0.2;
	SPECULAR = 0.0;
}

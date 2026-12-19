shader_type spatial;
// The Wall: "water" class body. A see-through liquid shell: refracts what is
// behind it, flowing caustic bands inside, bright foamy rim at the edge,
// and a sharp toon glint. Transparent, so keep it on characters/props only.
render_mode blend_mix, cull_back, depth_draw_always;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

group_uniforms liquid;
uniform vec4 shallow_color : source_color = vec4(0.40, 0.80, 0.90, 1.0);
uniform vec4 deep_color : source_color = vec4(0.04, 0.22, 0.45, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.72;
uniform float refraction : hint_range(0.0, 0.2) = 0.035;
uniform float flow_scale = 4.0;
uniform float flow_speed = 0.6;
uniform vec4 foam_color : source_color = vec4(0.92, 0.98, 1.0, 1.0);
uniform float foam_width : hint_range(0.0, 1.0) = 0.25;
group_uniforms;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	float t = TIME * flow_speed;
	vec3 q = v_obj_pos * flow_scale;
	// Water runs downward over the body.
	float flow = sn_fbm(vec2(q.x + q.z, q.y + t * 2.0)) ;
	float caustic = smoothstep(0.55, 0.62, sn_noise(vec2(q.x * 1.7 - q.z, q.y * 1.7 + t * 3.0)));

	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 c = mix(shallow_color.rgb, deep_color.rgb, clamp(1.0 - fres * 1.4 + (flow - 0.5) * 0.4, 0.0, 1.0));
	c += vec3(0.25) * caustic;
	float foam = smoothstep(1.0 - foam_width, 1.0 - foam_width + 0.08, fres + (flow - 0.5) * 0.15);
	c = mix(c, foam_color.rgb, foam);

	vec2 offs = NORMAL.xy * refraction + (flow - 0.5) * refraction;
	vec3 behind = textureLod(screen_tex, SCREEN_UV - offs, 1.5).rgb;

	v_paint = flow;
	ALBEDO = mix(behind * shallow_color.rgb, c, opacity);
	ALPHA = 1.0;
	ROUGHNESS = 0.05;
	SPECULAR = 0.6;
	EMISSION = foam_color.rgb * caustic * 0.15;
}

// Light for the Duel Ring's sculpted stone and wood (duel_stone, duel_post). The town's two soft bands hide a relief this
// fine, so here the light falls evenly off over every scale; shade keeps the town's cool colour. Declares light().
//   v_shape: the shape under the relief, v_gloss: how wet or polished it is there
uniform vec3 shade_cool : source_color = vec3(0.30, 0.32, 0.52);
varying vec3 v_shape;
varying float v_gloss;

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float body = dot(v_shape, LIGHT);
	float shadow = LIGHT_IS_DIRECTIONAL ? smoothstep(0.28, 0.72, ATTENUATION) * smoothstep(-0.05, 0.22, body) : ATTENUATION;
	float lit = smoothstep(-0.10, 1.0, ndl) * 0.55 + clamp(ndl, 0.0, 1.0) * 0.62;
	lit = mix(lit, lit * lit * 1.25, 0.45);
	vec3 lc = LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += lc * (vec3(lit * shadow) + shade_cool * 0.20 * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION) * (1.0 - lit * shadow));
	float s = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), mix(14.0, 70.0, v_gloss));
	SPECULAR_LIGHT += lc * s * shadow * (0.045 + 0.70 * v_gloss);
}

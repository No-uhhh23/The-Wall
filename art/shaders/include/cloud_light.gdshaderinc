// How the sun falls on cloud (cloud_sea, cloud_puff): light bleeds round a head into its shade,
// and an edge between you and the sun glows. v_thin: 1 where there is little cloud.
varying float v_thin;

void light() {
	float n = dot(NORMAL, LIGHT);
	float lit = smoothstep(-0.35, 1.0, n);
	float toward = clamp(dot(-VIEW, LIGHT), 0.0, 1.0);
	float glow = pow(toward, 6.0) * (0.25 + 1.6 * v_thin) + 0.12 * toward * toward;
	vec3 sun = LIGHT_COLOR * ATTENUATION / PI;
#ifdef CLOUD_SHADE   // heads stand in each other's shade
	if (LIGHT_IS_DIRECTIONAL) sun *= CLOUD_SHADE((INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz);
#endif
	DIFFUSE_LIGHT += sun * (mix(lit, lit * lit, 0.65) * 1.05 + glow);
#ifdef BOW   // the rainbow stands 42 degrees round the point opposite the sun
	float a = degrees(acos(clamp(dot(VIEW, LIGHT), -1.0, 1.0)));
	vec3 band = exp(-pow((vec3(a) - vec3(42.4, 41.0, 39.4)) / 0.75, vec3(2.0)));
	SPECULAR_LIGHT += sun * band * BOW;
#endif
}

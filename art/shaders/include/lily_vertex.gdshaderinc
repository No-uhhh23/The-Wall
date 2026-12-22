// Inside vertex(): takes apart what bake.py packed into the points.
	v_layer = floor(COLOR.a * 255.0 + 0.5);
	v_tint = pow(COLOR.rgb * 2.0, vec3(v_layer == 4.0 ? 1.45 : 1.85));      // (2.2 in the bake: dark paint reads better a little lighter)
	v_lamps = CUSTOM0.rgb * CUSTOM0.rgb * LMAX;
	v_lamps = mix(vec3(dot(v_lamps, vec3(0.36, 0.48, 0.16))) * vec3(1.06, 1.0, 0.90), v_lamps, lamp_tone);      // eyes used to candlelight see its colours whiter
	v_lamps = pow(v_lamps + 0.0005, vec3(lamp_curve)) * lamp_gain;                                              // and the corners open up
	v_other = vec3(CUSTOM0.a * CUSTOM0.a, CUSTOM1.r * CUSTOM1.r, CUSTOM1.g * CUSTOM1.g) * LMAX;
	v_own = vec3(CUSTOM2.r, CUSTOM2.g, CUSTOM2.b * 2.0);
	v_way = (VIEW_MATRIX * MODEL_MATRIX * vec4(unoct(CUSTOM1.zw), 0.0)).xyz;

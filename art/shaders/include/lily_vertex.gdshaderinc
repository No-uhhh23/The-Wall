// Inside vertex(): takes apart what bake.py packed into the points.
	v_layer = floor(COLOR.a * 255.0 + 0.5);
	v_tint = pow(COLOR.rgb * 2.0, vec3(v_layer == 4.0 ? 1.45 : 1.85));      // (2.2 in the bake: dark paint reads better a little lighter)
	v_lamps = CUSTOM0.rgb * CUSTOM0.rgb * LMAX;
	v_lamps = mix(vec3(dot(v_lamps, vec3(0.36, 0.48, 0.16))) * vec3(1.06, 1.0, 0.90), v_lamps, lamp_tone);      // eyes used to candlelight see its colours whiter
	v_lamps = pow(v_lamps + 0.004, vec3(lamp_curve)) * lamp_gain;                                              // and the corners open up
	v_other = vec3(CUSTOM0.a * CUSTOM0.a, CUSTOM1.r * CUSTOM1.r, CUSTOM1.g * CUSTOM1.g) * LMAX;
	v_other.x = pow(v_other.x + 0.0003, sky_curve) * sky_gain;      // daylight finds its way round too
	v_own = vec3(CUSTOM2.r, CUSTOM2.g, CUSTOM2.b * 2.0);
	v_way = (VIEW_MATRIX * MODEL_MATRIX * vec4(unoct(CUSTOM1.zw), 0.0)).xyz;
	if (ceiling_day > 0.0) {      // upstairs: the painted sky turns with the real one
		float arch = 6.80 + 2.15 * (1.0 - pow(clamp(abs(VERTEX.z) / 4.1, 0.0, 1.0), 1.9));
		float on_it = step(abs(VERTEX.y - arch), 0.07);
		if (v_layer == 4.0) {
			vec3 day = mix(ceiling_low, ceiling_top, smoothstep(0.02, 0.85, (VERTEX.y - 6.8) / 2.15));
			v_tint = mix(v_tint, day * day, on_it * ceiling_day);
			v_own.x = mix(v_own.x, 0.16, on_it * ceiling_day);
		} else if (v_layer == 5.0) {      // paper clouds, white by day
			v_tint = mix(v_tint, mix(ceiling_low, vec3(1.0), 0.6) * 1.3, on_it * ceiling_day);
			v_own.x = mix(v_own.x, 0.10, on_it * ceiling_day);
		} else {
			v_own.x *= 1.0 - 0.96 * on_it * ceiling_day;
		}
	}

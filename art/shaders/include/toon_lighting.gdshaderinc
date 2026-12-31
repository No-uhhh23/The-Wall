// The Wall: shared soft toon lighting model.
//
// Include this in a spatial shader AFTER your own uniforms. It declares:
//   varying float v_paint;   // write 0..1 painterly noise to it in fragment()
//   void light()             // the lighting model
// Look: two soft bands (lit, half-tone) with a slightly ragged terminator,
// cool tinted shadows instead of grey, a warm sunward rim, and an optional
// crisp specular "brush stroke" highlight. Ambient light (sky) still comes
// from the WorldEnvironment, so shadow brightness is mostly set there.

group_uniforms toon_lighting;
// Moves the light/shadow line. Positive = more of the object is lit.
uniform float band_offset : hint_range(-1.0, 1.0) = 0.1;
// Width of the soft edge between light and shadow. BotW-soft is 0.05 to 0.15.
uniform float band_softness : hint_range(0.001, 0.5) = 0.08;
// Brightness of the second (half-tone) band, as a fraction of full light.
uniform float half_tone : hint_range(0.0, 1.0) = 0.45;
// Where the half-tone band starts (in N.L units, -1 to 0).
uniform float half_tone_start : hint_range(-1.0, 0.0) = -0.45;
// Noise pushes the terminator around so it reads painted, not computed.
uniform float band_jitter : hint_range(0.0, 0.5) = 0.08;
// Cool colour the light leaves behind in its own shadow.
uniform vec4 shadow_tint : source_color = vec4(0.30, 0.32, 0.52, 1.0);
uniform float shadow_fill : hint_range(0.0, 1.0) = 0.22;
// Softness of cast shadows (0 = hard).
uniform float cast_shadow_softness : hint_range(0.0, 0.5) = 0.2;
group_uniforms toon_specular;
uniform float specular_strength : hint_range(0.0, 3.0) = 0.0;
uniform float specular_glossiness : hint_range(1.0, 256.0) = 48.0;
uniform float specular_softness : hint_range(0.001, 0.5) = 0.12;
group_uniforms toon_rim;
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.82, 1.0);
uniform float rim_strength : hint_range(0.0, 3.0) = 0.2;
uniform float rim_width : hint_range(0.0, 1.0) = 0.18;
uniform float rim_softness : hint_range(0.001, 0.5) = 0.06;
// 1 = rim only on the sunlit side (BotW), 0 = rim all round (E33 drama).
uniform float rim_sun_bias : hint_range(0.0, 1.0) = 0.8;
group_uniforms toon_translucency;
// Light glowing through from behind: leaves, cloth, water, thin skin.
uniform float translucency : hint_range(0.0, 2.0) = 0.0;
uniform vec4 translucency_color : source_color = vec4(0.9, 1.0, 0.55, 1.0);
group_uniforms;

varying float v_paint;
#ifdef TOON_GLOSS   // the surface says how shiny it is, pixel by pixel
varying float v_gloss;
#endif
#ifdef TOON_SHEEN   // with TOON_GLOSS: how small the highlight is, 8 leather .. 90 wet or polished
varying float v_tight;
#endif
#ifdef TOON_RIM_BODY   // the shape under the relief, set in fragment() before NORMAL is bent
varying vec3 v_body;
#endif
#ifdef TOON_RIM_SOME   // only part of the surface has the rim: 1 = here, 0 = not
varying float v_rim;
#endif

void light() {
	float ndl = dot(NORMAL, LIGHT);
#ifdef TOON_THROUGH   // thin cloth in the open (0..1): the sun that falls on one side also lights the other
	if (LIGHT_IS_DIRECTIONAL) ndl = mix(ndl, abs(ndl), TOON_THROUGH);
#endif
	float x = ndl + band_offset + (v_paint - 0.5) * band_jitter;
	float lit = smoothstep(-band_softness, band_softness, x);
	float half_lit = smoothstep(half_tone_start - band_softness, half_tone_start + band_softness, x) * half_tone;
	float ramp = max(lit, half_lit);

	float dist_fade = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	float shadow = LIGHT_IS_DIRECTIONAL
		? smoothstep(0.5 - cast_shadow_softness - 0.001, 0.5 + cast_shadow_softness + 0.001, ATTENUATION)
		: ATTENUATION;
	// What faces away from the sun is in its own shade. The shadow map alone let the sun through there in a
	// weave of dots, most of all where light only grazes: walls at noon, helmets, statues, capes.
#ifdef TOON_SELF_SHADE   // people: by the shape of the body
	if (LIGHT_IS_DIRECTIONAL) shadow *= smoothstep(-0.5, -0.1, dot(TOON_SELF_SHADE, LIGHT));
#elif !defined(TOON_THIN)   // not for leaves and blades (they glow through), ground and rough rock
#ifdef TOON_SHAPE   // the shape under the relief, in view space
	float turned = dot(TOON_SHAPE, LIGHT);
#else
	float turned = ndl;
#endif
	if (LIGHT_IS_DIRECTIONAL) shadow *= smoothstep(0.02, 0.26, turned);
#endif
#ifdef TOON_THROUGH
	if (LIGHT_IS_DIRECTIONAL) shadow = max(shadow, 0.62 * TOON_THROUGH);
#endif
	float amount = ramp * shadow;

	vec3 lc = LIGHT_COLOR / PI;
	vec3 fill = shadow_tint.rgb * shadow_fill * dist_fade * (1.0 - amount);
	DIFFUSE_LIGHT += lc * (vec3(amount) + fill);

	// Light through thin surfaces, strongest when looking toward the light.
	if (translucency > 0.0) {
		float back = clamp(dot(VIEW, -LIGHT), 0.0, 1.0);
		back = back * back * clamp(-ndl + 0.3, 0.0, 1.0);
		DIFFUSE_LIGHT += lc * translucency_color.rgb * translucency * back * dist_fade;
	}

	vec3 spec = vec3(0.0);
	if (specular_strength > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
#ifdef TOON_SHEEN   // a sheen with a small bright heart: cut hard all round it reads as spilt white paint
		float s = pow(max(dot(NORMAL, h), 0.0), v_tight);
		s = (0.45 * s + 0.55 * smoothstep(0.55, 0.95, s)) * v_gloss;
#else
		float s = pow(max(dot(NORMAL, h), 0.0), specular_glossiness);
		s = smoothstep(0.5 - specular_softness, 0.5 + specular_softness, s);
#ifdef TOON_GLOSS
		s *= v_gloss;
#endif
#endif
		spec += vec3(s * specular_strength * amount);
	}
#ifndef TOON_NO_RIM   // ground: every blade and pebble would catch it
#ifdef TOON_RIM_BODY   // a rim on every hair and pore came out as rows of pale dots
	float rim = 1.0 - clamp(dot(v_body, VIEW), 0.0, 1.0);
#else
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
#endif
	rim = smoothstep(1.0 - rim_width - rim_softness, 1.0 - rim_width + rim_softness, rim);
	rim *= mix(dist_fade, amount, rim_sun_bias);
#ifdef TOON_RIM_SOME
	rim *= v_rim;
#endif
	spec += rim_color.rgb * rim * rim_strength;
#endif
	SPECULAR_LIGHT += lc * spec;
}

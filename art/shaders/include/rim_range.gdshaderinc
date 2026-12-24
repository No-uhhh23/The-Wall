// Land round the two squares only (terrain_pbr with rim_beds > 0): the mountains as one sees them from across a lake.
// Dark broken rock, snow where it can lie: in the gullies, on broad shoulders, never in level stripes.
// rim_lie (tools/rim/wear.py, 8 m a texel): r gully, g crest, b how much of a mountain it is, a how much sky it sees.
uniform sampler2D rim_lie : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;

// Joints at arm's length: upright and level, like the blocks the rock breaks into, each wide here and closed there.
// x: how dark, yz: which way its shaded side leans (along the face, up). u: along the face. All in metres.
vec3 joints(vec2 u, float fine) {
	vec4 w = texture(noise_tex, u / 14.0);
	u += (w.rg - 0.5) * vec2(1.6, 1.1) + (texture(noise_tex, u.yx / 2.3).rg - 0.5) * 0.16;
	float row = floor(u.y / 2.7);
	float wide = 3.2 + 3.0 * fract(sin(row * 12.99) * 4375.85);
	vec2 cell = vec2(u.x / wide + fract(sin(row * 78.23) * 4375.85), u.y / 2.7);
	vec2 d = (fract(cell) - 0.5) * vec2(wide, 2.7);
	d -= sign(d) * vec2(wide, 2.7) * 0.5;                 // metres to the nearest joint, with its side
	vec2 open = 0.075 * smoothstep(vec2(0.42, 0.50), vec2(0.68, 0.74), vec2(w.b, w.g));
	vec2 dark = smoothstep(open + fine, open * 0.35, abs(d)) * step(0.004, open);
	vec2 lip = smoothstep(open * 3.5 + fine, open, abs(d)) * step(0.004, open) * sign(d);
	return vec3(max(dark.x, dark.y), lip);
}

// Returns how open the place lies. wn: the land's normal, up: its steepness, blurred. white: the generator's share of snow.
float rim_range(inout vec3 c, inout vec3 n, inout float rough, vec3 p, vec3 dpx, vec3 dpy, vec3 wn, float up, vec4 nb, vec4 nm, vec4 wa, vec4 wb, vec4 wc, float white, float dist, float carved) {
	vec2 s = 1.0 / (world_size + land_texel);
	vec4 lie = textureGrad(rim_lie, (p.xz - world_min + land_texel * 0.5) * s, dpx.xz * s, dpy.xz * s);
	float hill = lie.b;
	if (hill < 0.02) return mix(1.0, lie.a, 0.6);
	// The rock photo a hundred metres wide: walls, clefts and slabs that still stand out from the far shore.
	int layer = wb.y > 0.5 || wc.z > 0.5 ? L_BASALT : L_PALEROCK;
	Surf mid_rock = rock_tri(layer, p, dpx, dpy, wn, mix(31.0, 19.0, carved), vec2(6.1, 2.9), 1.0 - smoothstep(300.0, 700.0, dist) * (1.0 - carved), 1.4 + carved);
	Surf far_rock = mid_rock;        // each of these is several photo lookups: only where it shows
	if (carved < 0.5 && dist > 40.0) far_rock = rock_tri(layer, p, dpx, dpy, wn, 118.0, vec2(1.7, 4.3), 1.0, 2.2);
	float rel = mix(mid_rock.height, far_rock.height, 0.6 * smoothstep(40.0, 140.0, dist));

	// Close by every border is ragged by the metre.
	vec4 frost = texture(noise_tex, (p.xz + p.y * vec2(0.8, -0.6)) / 9.0);
	float ragged = (frost.r + frost.g - 1.0) * (1.0 - smoothstep(150.0, 450.0, dist));

	float steep = smoothstep(0.80, 0.64, up + (rel - 0.5) * 0.14 + (nm.g - 0.5) * 0.08 - lie.g * 0.10 + ragged * 0.12);
	float rock = steep * hill;
	if (carved > 0.0) {
		// The modelled rock of the rim has beds and colour of its own (rim_cliff): here it gets cracks and rough grain.
		float crack = smoothstep(0.38, 0.18, mid_rock.height) * 0.65;
		// From afar its pebbles would cover the shape like a rough plaster.
		float grit = steep * mix(1.0, 0.45, smoothstep(90.0, 260.0, dist));
		c *= (1.0 - crack * steep) * mix(1.0, mix(0.68, 1.36, smoothstep(0.2, 0.8, mid_rock.height)), grit);
		n = normalize(n + ((mid_rock.n - wn * dot(mid_rock.n, wn)) * 1.2) * grit);
		rock = 0.0;
	}
	if (rock > 0.01) {
		vec3 stone = mix(vec3(0.110, 0.107, 0.106), vec3(0.172, 0.158, 0.144), smoothstep(0.30, 0.70, nb.b * 0.7 + nm.r * 0.3));
		stone = mix(stone, vec3(0.30, 0.125, 0.075), clamp(wa.w, 0.0, 1.0) * smoothstep(1900.0, 1150.0, distance(p.xz, vec2(2850.0, -4480.0))));
		stone = mix(stone, vec3(0.060, 0.058, 0.066), clamp(wb.y + wc.z, 0.0, 1.0));
		// Beds that stand on edge, each range tilted its own way.
		float dip = dot(p, vec3(0.62, 0.74, 0.26)) + (nb.r - 0.5) * 60.0 + (nm.r - 0.5) * 10.0;
		vec2 beds = texture(noise_tex, vec2(dip / 300.0, 0.41)).rg;
		stone *= 1.0 + (beds.r - 0.5) * 0.45 + (beds.g - 0.5) * 0.25;
		stone = mix(stone, stone * vec3(1.08, 0.99, 0.90), smoothstep(0.52, 0.66, beds.g));
		stone *= mix(0.38, 1.60, smoothstep(0.15, 0.85, rel)) * mix(0.85, 1.1, lie.g);
		// Close by the ground's own photo speaks, from afar the wide one.
		float own = dot(c, vec3(0.299, 0.587, 0.114));
		vec3 near_ = mix(c, stone * clamp(own / 0.22, 0.5, 1.8), 0.6);
		near_ = mix(near_, stone, smoothstep(0.32, 0.5, own));      // the flakes of the land's own snow line
		c = mix(c, mix(near_, stone, smoothstep(60.0, 420.0, dist)), rock);
		vec3 tilt = (far_rock.n - wn * dot(far_rock.n, wn)) * smoothstep(40.0, 260.0, dist) + (mid_rock.n - wn * dot(mid_rock.n, wn)) * 0.6;
		n = normalize(mix(n, wn, rock * smoothstep(120.0, 400.0, dist)) + tilt * rock);
		rough = mix(rough, 0.86, rock);
	}
	float at_hand = (1.0 - smoothstep(18.0, 60.0, dist)) * steep * hill;
	if (at_hand > 0.01) {
		// Within reach: grain, chips and hairline cracks.
		// The photo's light and dark carries it; its height is far too smooth. 0.14: how bright that photo is on average.
		Surf grain = rock_tri(L_ROCK, p, dpx, dpy, wn, 2.1, vec2(3.3, 8.1), 1.0, 2.6);
		c *= mix(1.0, clamp(dot(grain.albedo, vec3(0.299, 0.587, 0.114)) / 0.14, 0.35, 1.9), at_hand);
		n = normalize(n + (grain.n - wn * dot(grain.n, wn)) * at_hand * 1.4);
		bool east = abs(wn.x) > abs(wn.z);
		vec3 j = joints(vec2(east ? p.z : p.x, p.y), dist * 0.0015) * at_hand;
		c *= 1.0 - 0.8 * j.x;
		n = normalize(n - (east ? vec3(0.0, 0.0, j.y) : vec3(j.y, 0.0, 0.0)) * 0.7 - vec3(0.0, j.z * 0.7, 0.0));
	}
	// Snow: slides off faces and crests, gathers in the gullies, feathers out where the rock is rough.
	float cold = smoothstep(0.62, 0.90, white + (nb.b - 0.5) * 0.25 + lie.r * 0.22 - (1.0 - up) * 0.10);
	float holds = up + lie.r * 0.34 - lie.g * 0.16 + (0.5 - rel) * mix(0.08, 0.34, smoothstep(40.0, 260.0, dist)) + (nm.g - 0.5) * 0.12 + ragged * mix(0.04, 0.12, smoothstep(30.0, 120.0, dist));
	float soft = 0.22 * (1.0 - smoothstep(60.0, 300.0, dist));      // up close it thins out, no hard flakes
	float snow = smoothstep(0.735 - soft, 0.80 + soft, holds - carved * 0.06) * cold * hill;
	if (snow > 0.01) {
		vec3 fresh = mix(vec3(0.78, 0.82, 0.88), vec3(0.92, 0.92, 0.93), smoothstep(0.35, 0.85, lie.a + (nm.b - 0.5) * 0.3));
		fresh *= 1.0 + (frost.b - 0.5) * 0.16 + ragged * 0.12;
		c = mix(c, fresh, snow * 0.96);
		n = normalize(mix(n, wn, snow * 0.8));
		rough = mix(rough, 0.72, snow);
	}
	// Snow and pale rock all round throw light into the shade: close by no face is black.
	c *= 1.0 + 0.9 * rock * (1.0 - smoothstep(40.0, 220.0, dist));
	return mix(1.0, lie.a, 0.5 + 0.3 * smoothstep(40.0, 220.0, dist));
}

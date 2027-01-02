// Body shared by plant_card.gdshader (photo-lit, the land beyond) and
// plant_card_toon.gdshader (the outpost's toon light).
//
// Mesh data (scripts/plants/plant_mesh.gd):
//   UV       card coordinates          UV2      branch phase, branch sway
//   CUSTOM0  flutter, ao, layer / 16, accent colour / 8
//   NORMAL   points out of the crown, so a cloud of cards shades as one
//   COLOR    vertex colour x MultiMesh instance colour = leaf colour
// Layer 15 = plain geometry (grass blades): no texture read. An accent there marks petals: they take the
// MultiMesh's custom data as their colour, so one mesh serves every flower and its stem stays green.
//
// PLANT_WHOLE: a far tree drawn in one go (PlantMesh.whole). Layer 14 is its bark,
// with UV as in plant_bark_body. The mesh holds both shapes of the kind, and the
// alpha of the vertex and of the instance (1 or 0.5) say which one this tree is.

#include "res://art/shaders/include/plant_motion.gdshaderinc"

uniform sampler2DArray cards : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float brightness = 1.7;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.4;
uniform float leaf_glow : hint_range(0.0, 1.0) = 0.45;
// Leaves that shine by themselves (the Heart Tree). DayNight turns it up after dark.
uniform float emission_energy = 0.0;
uniform vec4 emission_color : source_color = vec4(1.0);
// Low plants shrink away between these distances instead of popping.
uniform vec2 shrink = vec2(90000.0, 100000.0);
#ifdef PLANT_WHOLE
#include "res://art/shaders/include/plant_bark_look.gdshaderinc"
varying float v_up;            // height over the foot
#endif

varying flat vec2 v_fade;
varying flat vec2 v_layer;     // texture layer, accent
varying vec3 v_out;            // crown normal, world space
varying vec2 v_shade;          // ao, per-plant hue
varying vec3 v_at;             // world position

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	v_fade = plant_lod(origin);
	v_layer = vec2(floor(CUSTOM0.b * 16.0 + 0.5), floor(CUSTOM0.a * 8.0 + 0.5));
	v_shade = vec2(CUSTOM0.g, fract(dot(origin.xz, vec2(0.371, 0.593))) - 0.5);
	if (v_layer.x > 14.5 && v_layer.y > 0.5) {
		COLOR.rgb *= INSTANCE_CUSTOM.rgb;
	}
	v_out = NORMAL;
	bool gone = v_fade.x * v_fade.y <= 0.0;   // another LOD draws this plant
	float flutter = CUSTOM0.r;
#ifdef PLANT_WHOLE
	v_up = VERTEX.y - origin.y;
	if (v_layer.x > 13.5) {
		// Bark swaps mid-way through the leaves' hand-over, so one LOD always shows.
		gone = v_fade.x <= 0.5 || v_fade.y < 0.5;
		v_fade = vec2(1.0);
		flutter = 0.0;
	}
	gone = gone || (COLOR.a > 0.3 && COLOR.a < 0.75);
#endif
	if (gone) {
		VERTEX = origin;
	} else {
		float size = length(MODEL_MATRIX[1].xyz);
		float rest = VERTEX.y - origin.y;
		VERTEX = plant_move(VERTEX, origin, size, UV2.x, UV2.y, flutter);
		float far = plant_viewer.w > 0.5 ? smoothstep(shrink.x, shrink.y, distance(origin, plant_viewer.xyz)) : 0.0;
		VERTEX = mix(VERTEX, origin, far);
		// Reeds taller than the eye stand small where the camera is right among them, or a few blades fill the picture.
		vec3 eye = CAMERA_POSITION_WORLD - origin;
		float beside = push_ground * (1.0 - smoothstep(1.4, 3.0, length(eye.xz))) * step(0.0, eye.y);
		if (beside > 0.0 && UV2.y > 0.01) {
			float whole = rest * 0.5 / UV2.y;      // (PlantMesh.ground_from: UV2.y runs from 0 at the foot to 0.5 at the top)
			VERTEX = mix(VERTEX, origin + (VERTEX - origin) * min(max(eye.y - 0.8, 0.6) / max(whole, 0.01), 1.0), beside);
		}
	}
	v_at = VERTEX;
}

vec3 accent_color(float i) {
	if (i < 0.5) { return vec3(0.16, 0.105, 0.065); }   // twig
	if (i < 1.5) { return vec3(0.95, 0.93, 0.88); }     // white
	if (i < 2.5) { return vec3(0.95, 0.62, 0.08); }     // yellow
	if (i < 3.5) { return vec3(0.42, 0.22, 0.85); }     // violet
	if (i < 4.5) { return vec3(0.80, 0.07, 0.05); }     // red
	if (i < 5.5) { return vec3(0.92, 0.42, 0.55); }     // pink
	if (i < 6.5) { return vec3(0.25, 0.85, 0.95); }     // glass blue
	return vec3(0.40, 0.17, 0.33);                      // heather
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
// (Its first run still cuts the holes; only the bark of the far trees has more to skip.)
void fragment() {
	vec3 card = cross(dFdx(v_at), dFdy(v_at));
	vec4 t = vec4(0.6, 0.0, 0.8, 1.0);
#ifdef PLANT_WHOLE
	bool bark = v_layer.x > 13.5;
	vec3 info = vec3(v_up, v_shade.x, v_shade.y + 0.5);
	vec4 rind = texture(albedo_height, vec3(vec2(UV.x, -UV.y / tile) + vec2(info.z * 3.0, info.z * 7.0), float(layer)));
	if (!bark) {
#else
	if (v_layer.x < 14.5) {
#endif
		t = texture(cards, vec3(UV, v_layer.x));
	}
	vec3 c = COLOR.rgb * t.r * brightness;
	// Hanging moss (layer 9) has a colour of its own: the tree's dark bark tint
	// is in COLOR too, and made it read as black paper.
	if (abs(v_layer.x - 9.0) < 0.5) {
		c = mix(vec3(0.13, 0.17, 0.07), vec3(0.36, 0.42, 0.20), t.b) * (0.55 + t.r);
	}
	c *= vec3(1.0 + v_shade.y * 0.16, 1.0, 1.0 - v_shade.y * 0.2);
	// White blossom keeps its shine near you only: across a valley a bush of it read as litter.
	float hush = v_layer.y > 0.5 && v_layer.y < 1.5 ? 1.0 - 0.7 * smoothstep(35.0, 120.0, length(VERTEX)) : 1.0;
	c = mix(c, accent_color(v_layer.y) * t.r * 1.5, t.g * hush);
	// Leaves deep in the crown sit in their neighbours' shade.
	float ao = v_shade.x * mix(0.62, 1.0, t.b);
	c *= mix(0.55, 1.0, ao);
	ALBEDO = clamp(c, 0.0, 1.0);
	EMISSION = ALBEDO * emission_color.rgb * emission_energy * mix(0.45, 1.0, t.b);
	// Undo the flip for back faces: both sides of a leaf card take the crown's light.
	NORMAL = normalize((VIEW_MATRIX * vec4(v_out, 0.0)).xyz);
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = 0.82;
	float a = t.a;
#ifdef PLANT_WHOLE
	float mossy = 0.0;
	if (bark && FIRST_PASS) {
		ROUGHNESS = 1.0;
	} else if (bark) {
		ALBEDO = bark_color(rind, UV, info, COLOR.rgb, normalize(v_out), 0.0, mossy);
		EMISSION = vec3(0.0);
		AO = v_shade.x * mix(0.6, 1.0, rind.a);
		ROUGHNESS = mix(0.9, 0.95, mossy);
	} else {
#else
	if (v_layer.x < 14.5) {
#endif
		// Seen along its edge a card is a smear, not leaves: let it thin out.
		float facing = abs(dot(normalize(card + 1e-9), normalize(v_at - CAMERA_POSITION_WORLD)));
		a *= smoothstep(0.04, 0.26, facing);
	}
	if (v_fade.x < 1.0 || v_fade.y < 1.0) {
		// Dithered hand-over between LODs: the two meshes use opposite halves.
		float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (n >= v_fade.x || n < 1.0 - v_fade.y) {
			a = 0.0;
		}
	}
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
#ifdef PLANT_TOON
	SPECULAR = 0.0;
	v_paint = t.r;
#ifdef PLANT_WHOLE
	v_paint = bark ? rind.a : t.r;
	v_rim = bark ? 1.0 : 0.0;
#endif
#else
	SPECULAR = 0.25;
	BACKLIGHT = ALBEDO * leaf_glow;
#ifdef PLANT_WHOLE
	if (bark) {
		SPECULAR = 0.3;
		BACKLIGHT = vec3(0.0);
	}
#endif
#endif
}

shader_type canvas_item;
// A trail on the chart of the land beyond (scripts/ui/menus/ink_chart.gd builds the ribbons). From afar a line of
// dashes; close by the worn way itself, as wide as it is, between two broken lines of ink.
// UV.x across -1..1, UV.y metres along; COLOR.rg the way across, COLOR.b 1 for a road and 0 for a path few still use.

uniform float mpp = 4.0;
uniform float ui = 1.0;
uniform bool under = false;      // the pale bed, laid down first
const vec3 INK = vec3(0.24, 0.12, 0.07);
varying float half_w;            // pixels
varying float road;
varying float afar;              // the whole land in view: one unbroken pale way, and the small paths left out

void vertex() {
	road = COLOR.b;
	float worn = mix(1.3, 2.2, road) / mpp;      // the way's own half width
	afar = smoothstep(2.8, 4.2, mpp * ui);
	half_w = max(worn, mix(1.25, 1.7, road) * ui) + (under ? 2.6 : 1.5) * ui;
	VERTEX += (COLOR.rg * 2.0 - 1.0) * 1.004 * UV.x * half_w * mpp;
}

float over(float px) { return 1.0 - smoothstep(-0.6, 0.6, px); }

void fragment() {
	float d = abs(UV.x) * half_w;      // pixels from the middle
	float worn = mix(1.3, 2.2, road) / mpp;
	float close_by = smoothstep(2.6, 5.0, worn / ui);
	float unit = exp2(ceil(log2(mpp * ui * 15.0)));
	float along = fract(UV.y / unit) * unit / mpp;      // pixels into the dash
	float dash = mix(0.26, 0.64, road) * unit / mpp;
	float body = mix(0.85, 1.3, road) * ui * mix(1.0, 0.72, smoothstep(5.0, 14.0, mpp * ui));
	float ends = min(along, dash - along);
	float ink = over(d - body * (0.82 + 0.18 * smoothstep(0.0, 3.0 * ui, ends))) * smoothstep(-0.6, 0.6, ends);
	float wob = sin(UV.y * 0.61) * 0.35 + sin(UV.y * 0.23 + 1.0) * 0.5;
	float gaps = smoothstep(-0.72, -0.5, sin(UV.y * 0.9) + sin(UV.y * 0.37 + 2.0) * 0.6);
	float edge = over(abs(d - worn - wob * 0.25 / mpp) - 0.62 * ui) * gaps;
	float ruts = over(abs(d - worn * 0.42) - 0.35 * ui) * road * smoothstep(0.1, 0.5, sin(UV.y * 1.7) + sin(UV.y * 0.6)) * 0.5;
	float way = mix(1.0, 1.55, road) * ui, kept = mix(1.0 - smoothstep(4.0, 7.0, mpp * ui), 1.0, road);
	float a;
	if (under) { a = mix(over(d - body - 1.5 * ui) * 0.50, over(d - worn) * 0.88, close_by); COLOR = mix(vec4(0.90, 0.81, 0.63, a), vec4(INK, over(d - way - 0.85 * ui) * 0.92 * kept), afar); }
	else COLOR = mix(vec4(INK, mix(ink * 0.95, max(edge * 0.8, ruts), close_by)), vec4(0.95, 0.87, 0.69, over(d - way) * kept), afar);
}

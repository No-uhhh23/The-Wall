shader_type canvas_item;
// The ring of letters and ticks of the compass, laid out flat once and slid along: what nears an end fades.

uniform float at = 0.0;       // where this node's own zero stands on the strip
uniform float middle = 280.0;

varying float x;

void vertex() {
	x = VERTEX.x + at;
}

void fragment() {
	COLOR.a *= clamp(1.0 - abs(x - middle) / middle, 0.0, 1.0);
}

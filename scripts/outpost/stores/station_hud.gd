extends Control
## What the hands' work in the stores says on the screen (anvil_hud.gd, guard_hud.gd):
## words with a dark rim, a ring that closes on a mark, the last judgement.

const GOLD := Color(1.0, 0.82, 0.45)
const PALE := Color(0.97, 0.93, 0.84)
const BAD := Color(1.0, 0.56, 0.42)

var station: CanvasLayer
var _head: Font
var _body: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head = UiTheme.font("heading")
	_body = UiTheme.font("body")
	visible = false


func _text(at: Vector2, s: String, px: int, col: Color, font: Font = null) -> void:
	font = font if font else _head
	var p := at - Vector2(font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, 0)
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(4, px / 5), Color(0.06, 0.035, 0.03, col.a * 0.8))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _shade(y0: float, y1: float, a0: float, a1: float) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]),
			PackedColorArray([Color(0.05, 0.03, 0.03, a0), Color(0.05, 0.03, 0.03, a0), Color(0.05, 0.03, 0.03, a1), Color(0.05, 0.03, 0.03, a1)]))


func _ready_to_draw() -> bool:
	return station != null and station.step != "" and is_instance_valid(station.cam)


## A ring closing on a mark: t 0 wide .. 1 closed; past 1 it is late.
func _closing(c: Vector2, k: float, t: float, col: Color) -> void:
	draw_arc(c, 24 * k, 0, TAU, 48, Color(0.05, 0.03, 0.03, 0.7), 7 * k, true)
	draw_arc(c, 24 * k, 0, TAU, 48, GOLD, 3 * k, true)
	var r := lerpf(120.0, 24.0, minf(t, 1.0)) - maxf(t - 1.0, 0.0) * 60.0
	draw_arc(c, maxf(r, 4.0) * k, 0, TAU, 64, Color(0.05, 0.03, 0.03, 0.6), 7 * k, true)
	draw_arc(c, maxf(r, 4.0) * k, 0, TAU, 64, col, 4 * k, true)


func _judge(k: float, mid: float) -> void:
	if station.judge == "" or station.judge_t >= 0.9:
		return
	var best: bool = station.judge in ["Clean", "Gold"]
	var a := 1.0 - smoothstep(0.5, 0.9, station.judge_t)
	_text(Vector2(mid, size.y * 0.30 - 16 * k * station.judge_t), station.judge, int((34 if best else 28) * k), Color(GOLD if best or station.judge == "Good" else BAD, a))

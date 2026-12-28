class_name ShadowPlay
extends Control
## The pictures of the prologue and of the first night: cut-paper shadows on a lamplit sheet, the
## way they are shown on winter evenings. Nothing is a photograph and nothing is loaded; every
## scene is drawn here in polygons, and the sheet over them (shadow_sheet.gdshader) softens what
## stands further from it, breathes with the lamp, and shows its weave.
##
##   play.show_scene(2)      # crosses over to picture 2 of the tale
##
## Pictures: 0 the slate at the fire, 1 the candle in the window, 2 the one who looks at it,
## 3 three weeks of road, 4 the path up the cliff, 5 the chalk. 6 is the dream.

const SHEET := preload("res://scenes/intro/materials/shadow_sheet.gdshader")
const W := 1600.0
const H := 900.0
## How dark each layer is: against the sheet, a little way off, far off. The alpha is how sharp.
const NEAR := Color(0.045, 0.030, 0.035)
const MID := Color(0.20, 0.125, 0.10)
const FAR := Color(0.42, 0.27, 0.17)
const HAZE := Color(0.64, 0.44, 0.27)

class Leaf extends Node2D:
	var draw_it: Callable
	func _draw() -> void:
		draw_it.call(self)

var picture := -1
var t := 0.0                  # seconds into this picture
var dream := false
var _view: SubViewport
var _far: Leaf
var _near: Leaf
var _light: Leaf
var _sheet: ShaderMaterial
var _curtain := 1.0           # 1 shut, 0 open


func _ready() -> void:
	add_to_group("shadow_play")            # the town is out of hearing meanwhile (OutpostSound)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.size = Vector2i(int(W), int(H))
	_view.disable_3d = true
	_view.msaa_2d = Viewport.MSAA_4X
	_view.transparent_bg = false
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var paper := ColorRect.new()
	paper.color = Color.WHITE
	paper.size = Vector2(W, H)
	_view.add_child(paper)
	_far = _leaf(_draw_far)
	_light = _leaf(_draw_light)
	_near = _leaf(_draw_near)
	var out := ColorRect.new()
	out.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet = ShaderMaterial.new()
	_sheet.shader = SHEET
	_sheet.set_shader_parameter("play", _view.get_texture())
	_sheet.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	out.material = _sheet
	add_child(out)


func _leaf(what: Callable) -> Leaf:
	var l := Leaf.new()
	l.draw_it = what
	_view.add_child(l)
	return l


## The lamp goes down, the figures are changed, the lamp comes up.
func show_scene(i: int, quick := false) -> void:
	if picture >= 0:
		await _lamp(1.0, 0.25 if quick else 0.7)
	picture = i
	t = 0.0
	dream = i == 6
	_sheet.set_shader_parameter("night", 1.0 if dream else 0.0)
	_redraw()
	await _lamp(0.0, 0.3 if quick else 1.1)


func go_dark(secs := 0.9) -> void:
	await _lamp(1.0, secs)


func _lamp(to: float, secs: float) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(v: float) -> void:
		_curtain = v
		_sheet.set_shader_parameter("dark", v), _curtain, to, secs)
	await tw.finished


func _process(delta: float) -> void:
	t += delta
	_redraw()


func _redraw() -> void:
	# closer to the window, and a little closer still while you watch
	var z := 1.0 if picture != 1 and picture != 2 else 1.50 + 0.10 * _ease(t, 12.0)
	for l: Leaf in [_far, _light, _near]:
		l.transform = Transform2D(0.0, Vector2.ONE * z, 0.0, Vector2(W, H) * 0.5 - Vector2(905, 440) * z)  if z > 1.0 else Transform2D()
		l.queue_redraw()
	_sheet.set_shader_parameter("lamp", _lamp_at())


func _lamp_at() -> Vector2:
	match picture:
		0: return Vector2(0.50, 0.70)
		1, 2: return ((_wick() - Vector2(905, 510)) * 1.55 + Vector2(W, H) * 0.5) / Vector2(W, H)
		3: return Vector2(lerpf(0.30, 0.62, _ease(t, 9.0)), 0.40)
		4: return Vector2(0.24, 0.30)
		5: return Vector2(0.36, 0.30)
	return Vector2(0.5, 0.32)


static func _ease(x: float, over: float) -> float:
	return smoothstep(0.0, 1.0, clampf(x / over, 0.0, 1.0))


# ------------------------------------------------------------------ cutting tools

static func _poly(l: Leaf, pts: PackedVector2Array, col: Color) -> void:
	if Geometry2D.triangulate_polygon(pts).is_empty():
		return
	l.draw_colored_polygon(pts, col)
	l.draw_polyline(pts, col, 1.2, true)


## A smooth outline through a few points (closed), then moved: `at`, size, turn, mirrored.
static func _cut(l: Leaf, pts: Array, col: Color, at := Vector2.ZERO, s := 1.0, turn := 0.0, flip := false, round_it := true) -> void:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		if not round_it:
			out.append(pts[i])
			continue
		for k in 5:
			out.append((pts[i] as Vector2).cubic_interpolate(pts[(i + 1) % n], pts[(i - 1 + n) % n], pts[(i + 2) % n], k / 5.0))
	for i in out.size():
		var p := out[i] * s
		if flip:
			p.x = -p.x
		out[i] = p.rotated(turn) + at
	_poly(l, out, col)


static func _limb(l: Leaf, a: Vector2, b: Vector2, wa: float, wb: float, col: Color) -> void:
	var n := (b - a).normalized().orthogonal()
	_poly(l, PackedVector2Array([a + n * wa, b + n * wb, b - n * wb, a - n * wa]), col)
	l.draw_circle(a, wa, col, true, -1.0, true)
	l.draw_circle(b, wb, col, true, -1.0, true)


## A ridge line: heights from two or three waves, cut down to the bottom of the sheet.
static func _ridge(l: Leaf, base: float, high: float, seed_f: float, shift: float, col: Color, rough := 1.0) -> void:
	var pts := PackedVector2Array()
	for i in 121:
		var x := W * i / 120.0
		var u := (x + shift) / W
		var y := sin(u * 5.1 + seed_f) * 0.45 + sin(u * 11.7 + seed_f * 2.3) * 0.26 * rough + sin(u * 29.0 + seed_f * 0.7) * 0.09 * rough + absf(sin(u * 17.0 + seed_f)) * 0.16 * rough
		pts.append(Vector2(x, base - high * (0.5 + y)))
	pts.append(Vector2(W, H + 10))
	pts.append(Vector2(0, H + 10))
	_poly(l, pts, col)


static func _pine(l: Leaf, at: Vector2, h: float, col: Color) -> void:
	_limb(l, at, at - Vector2(0, h * 0.9), h * 0.022, h * 0.008, col)
	for k in 6:
		var f := k / 6.0
		var y := at.y - h * (0.16 + 0.80 * f)
		var w := h * 0.24 * (1.0 - f) + h * 0.03
		_poly(l, PackedVector2Array([Vector2(at.x, y - h * 0.18), Vector2(at.x + w * 0.45, y - h * 0.03), Vector2(at.x + w, y + h * 0.045), Vector2(at.x + w * 0.3, y + h * 0.015),
			Vector2(at.x - w * 0.35, y + h * 0.02), Vector2(at.x - w * 0.92, y + h * 0.05), Vector2(at.x - w * 0.4, y - h * 0.03)]), col)


## The one the tale is about: a hood, a pack with a rolled blanket, a stick. `step` walks.
static func _wanderer(l: Leaf, at: Vector2, s: float, step: float, col: Color, stick := true) -> void:
	var bob := absf(sin(step)) * 3.0 * s
	var hip := at + Vector2(0, -92.0 * s - bob)
	for side in 2:
		var a := sin(step + PI * side)
		var lift := maxf(cos(step + PI * side), 0.0)
		var knee := hip + Vector2(a * 22.0 + 7.0 * lift + 3.0, 46.0 - lift * 7.0) * s
		var foot := at + Vector2(a * 38.0, -lift * 15.0) * s
		_limb(l, hip, knee, 10.0 * s, 7.0 * s, col)
		_limb(l, knee, foot, 7.0 * s, 4.6 * s, col)
		_limb(l, foot, foot + Vector2(14, 1.0 + lift * 5.0) * s, 5.0 * s, 3.6 * s, col)
	var sway := sin(step * 2.0) * 0.02
	_cut(l, [Vector2(-24, 34), Vector2(-17, -20), Vector2(-13, -62), Vector2(4, -72), Vector2(16, -54), Vector2(15, -12), Vector2(24, 30), Vector2(2, 26)], col, hip, s, 0.10 + sway)
	_cut(l, [Vector2(-13, -64), Vector2(-14, -84), Vector2(-9, -97), Vector2(4, -101), Vector2(13, -93), Vector2(17, -83), Vector2(12, -72), Vector2(4, -62)], col, hip, s, 0.12 + sway)
	_cut(l, [Vector2(-50, -8), Vector2(-54, -48), Vector2(-34, -64), Vector2(-14, -58), Vector2(-12, -6), Vector2(-30, 0)], col, hip, s, 0.12)
	_cut(l, [Vector2(-52, -66), Vector2(-46, -78), Vector2(-16, -76), Vector2(-10, -66), Vector2(-20, -58), Vector2(-46, -57)], col, hip, s, 0.12)
	if stick:
		var hand := hip + Vector2(30.0 + sin(step) * 6.0, -34.0) * s
		_limb(l, hip + Vector2(8, -58) * s, hand, 6.0 * s, 4.5 * s, col)
		var tip := at + Vector2(34.0 + sin(step) * 20.0, -maxf(cos(step), 0.0) * 9.0) * s
		_limb(l, hand + (hand - tip).normalized() * 36.0 * s, tip, 2.6 * s, 2.2 * s, col)


## Odric: long coat, a hat that has been rained on, a slate on his knee.
static func _old_man(l: Leaf, at: Vector2, s: float, col: Color, nod := 0.0, writing := 0.0) -> void:
	_cut(l, [Vector2(-46, 0), Vector2(-52, -52), Vector2(-40, -104), Vector2(-14, -122), Vector2(12, -112), Vector2(24, -76), Vector2(30, -50), Vector2(74, -46), Vector2(80, -34), Vector2(76, 0)], col, at, s)
	var neck := at + Vector2(0, -112) * s
	_cut(l, [Vector2(-16, 6), Vector2(-20, -22), Vector2(-6, -42), Vector2(12, -40), Vector2(20, -24), Vector2(27, -17), Vector2(20, -10), Vector2(24, 4), Vector2(16, 22), Vector2(8, 34), Vector2(0, 12)], col, neck, s, 0.12 + nod)
	_cut(l, [Vector2(-34, -28), Vector2(-14, -38), Vector2(-10, -56), Vector2(6, -60), Vector2(16, -44), Vector2(18, -36), Vector2(40, -27), Vector2(36, -22), Vector2(4, -30)], col, neck, s, 0.14 + nod)
	# the slate, tipped to the light, and the hand with the chalk
	_poly(l, PackedVector2Array([at + Vector2(48, -52) * s, at + Vector2(92, -96) * s, at + Vector2(98, -90) * s, at + Vector2(54, -45) * s]), col)
	var hand := at + Vector2(66 + writing * 9.0, -86 - writing * 9.0) * s
	_limb(l, at + Vector2(-6, -96) * s, at + Vector2(26, -62) * s, 11.0 * s, 8.0 * s, col)
	_limb(l, at + Vector2(26, -62) * s, hand, 8.0 * s, 5.0 * s, col)
	_limb(l, hand, hand + Vector2(9, 5) * s, 3.0 * s, 1.6 * s, col)


# --------------------------------------------------------------------- the pictures

func _draw_far(l: Leaf) -> void:
	match picture:
		0:
			_ridge(l, 560, 260, 1.3, 0, HAZE)
			_ridge(l, 640, 180, 4.1, 0, FAR, 0.6)
		1, 2:
			_window(l)
		3:
			var go := t * 46.0
			_sun(l)
			_ridge(l, 520, 230, 2.2, go * 0.25, HAZE)
			_ridge(l, 610, 170, 0.4, go * 0.7, FAR, 0.8)
			_ridge(l, 700, 110, 5.0, go * 1.4, MID, 0.4)
			for k in 26:      # the woods go by
				var x := fposmod(k * 173.0 - go * 2.1, W + 500.0) - 250.0
				_pine(l, Vector2(x, 716.0 + sin(k * 7.3) * 20.0), 90.0 + 60.0 * absf(sin(k * 3.7)), MID)
			_the_mountain(l)
		4:
			_ridge(l, 640, 210, 3.0, 0, HAZE)
			_ridge(l, 760, 120, 1.0, 0, FAR, 0.7)
			for k in 9:       # crows on the updraught
				var a := t * (0.28 + 0.02 * k) + k * 1.7
				var p := Vector2(430.0 + cos(a) * (150.0 + 12.0 * k), 330.0 + sin(a) * 60.0 - k * 16.0)
				var f := sin(t * 7.0 + k) * 6.0
				l.draw_polyline(PackedVector2Array([p + Vector2(-15, -f), p + Vector2(-6, -4), p, p + Vector2(6, -4), p + Vector2(15, -f)]), FAR, 3.0, true)
		5:
			_ridge(l, 700, 190, 0.2, 0, HAZE)
		6:
			_dream_sky(l)


## Three suns and three nights go over while they walk.
func _sun(l: Leaf) -> void:
	for k in 4:
		var f := (t - k * 2.6) / 3.4
		if f < -0.1 or f > 1.1:
			continue
		var p := Vector2(lerpf(150, 1240, f), 520.0 - sin(PI * clampf(f, 0.0, 1.0)) * 360.0)
		if k % 2 == 0:
			l.draw_circle(p, 58.0, Color(1.0, 0.97, 0.52), true, -1.0, true)
			for r in 16:
				var a := TAU * r / 16.0 + t * 0.1
				_poly(l, PackedVector2Array([p + Vector2.from_angle(a - 0.05) * 70.0, p + Vector2.from_angle(a) * 100.0, p + Vector2.from_angle(a + 0.05) * 70.0]), Color(1.0, 0.95, 0.50))
		else:
			l.draw_circle(p, 60.0, Color(1.0, 0.98, 0.58), true, -1.0, true)
			l.draw_circle(p + Vector2(27, -12), 55.0, Color.WHITE, true, -1.0, true)


## It comes up over the edge of the sheet, and it does not stop coming.
func _the_mountain(l: Leaf) -> void:
	var f := _ease(t - 1.5, 8.5)
	var x := lerpf(W + 420.0, 1090.0, f)
	var pts := PackedVector2Array([Vector2(x - 60, H)])
	var steps := [[0, 780], [34, 640], [22, 520], [70, 430], [62, 300], [120, 190], [110, 90], [170, -20]]
	for s: Array in steps:
		pts.append(Vector2(x + s[0], s[1] + 18.0))
		pts.append(Vector2(x + s[0] + 14.0, s[1]))
	pts.append(Vector2(W + 900, -20))
	pts.append(Vector2(W + 900, H))
	_poly(l, pts, MID)


## The window at home: panes, a deep sill, and the mountain a long way off in the middle of it.
func _window(l: Leaf) -> void:
	var c := Vector2(1090, 330)
	for k in 5:
		var m := 1.0 - k * 0.16
		_cut(l, [Vector2(-240, 200), Vector2(-150, 60), Vector2(-96, 30), Vector2(-40, -70), Vector2(4, -120), Vector2(30, -74), Vector2(84, -20), Vector2(140, 70), Vector2(250, 200)], HAZE.lerp(Color(0.80, 0.60, 0.40), k / 5.0), c + Vector2(20, 50 + k * 26), m)
	_ridge(l, 590, 70, 2.0, 0, FAR, 0.5)


func _draw_light(l: Leaf) -> void:
	match picture:
		0:
			_flame(l, Vector2(800, 716), 92.0, 0.0, 0.7)
			_flame(l, Vector2(772, 720), 58.0, -0.05, 1.7)
			_flame(l, Vector2(832, 720), 64.0, 0.06, 2.9)
			for k in 14:
				var f := fposmod(t * 0.30 + k * 0.371, 1.0)
				l.draw_circle(Vector2(800 + sin(k * 9.0 + t * 1.3) * (14.0 + 60.0 * f), 640.0 - f * 420.0), 3.4 * (1.0 - f), Color(1.0, 0.70, 0.30, 1.0 - f), true, -1.0, true)
		1:
			_flame(l, _wick(), 128.0, 1.15 * _ease(t - 1.6, 3.6), 0.0)
		2:
			_flame(l, _wick(), 128.0, 1.15 - 0.30 * exp(-maxf(t - 2.4, 0.0) * 1.2) * sin(maxf(t - 2.4, 0.0) * 5.0), 0.0)


func _wick() -> Vector2:
	return Vector2(800, 520)


## `over`: how far it lies over, in radians. 0 is how a flame ought to stand.
func _flame(l: Leaf, wick: Vector2, h: float, over: float, off: float) -> void:
	var quiver := sin(t * 9.0 + off * 7.0) * 0.012 + sin(t * 3.1 + off) * 0.02
	for layer: Array in [[1.0, Color(1.0, 0.52, 0.13)], [0.76, Color(1.0, 0.74, 0.30)], [0.46, Color(1.0, 0.94, 0.72)]]:
		var s: float = layer[0]
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		for i in 25:
			var f := i / 24.0
			var bend := (over + quiver) * f        # it rises a finger's breadth before it gives in
			var along := Vector2(sin(bend) , -cos(bend)) * h * s * f
			var side := Vector2(cos(bend), sin(bend)) * h * s * 0.19 * pow(sin(PI * pow(f, 0.62)), 0.9) * (1.0 - 0.25 * f)
			left.append(wick + along - side + Vector2(0, 5))
			right.append(wick + along + side + Vector2(0, 5))
		right.reverse()
		left.append_array(right)
		_poly(l, left, layer[1])


func _draw_near(l: Leaf) -> void:
	match picture:
		0:
			_fireside(l)
		1, 2:
			_indoors(l)
		3:
			_poly(l, PackedVector2Array([Vector2(0, 762), Vector2(300, 752), Vector2(640, 764), Vector2(1000, 754), Vector2(1330, 766), Vector2(W, 750), Vector2(W, H), Vector2(0, H)]), NEAR)
			for k in 40:
				var x := fposmod(k * 97.0 - t * 128.0, W + 200.0) - 100.0
				var h := 14.0 + 22.0 * absf(sin(k * 5.1))
				for b in 3:
					l.draw_line(Vector2(x + b * 5.0, 766), Vector2(x + b * 9.0 - 8.0, 760.0 - h * (1.0 - 0.2 * b)), NEAR, 2.4, true)
			if fposmod(t * 128.0 + 700.0, 2100.0) < 1900.0:     # a milestone
				var mx := 1700.0 - fposmod(t * 128.0 + 700.0, 2100.0)
				_cut(l, [Vector2(-20, 10), Vector2(-19, -50), Vector2(0, -66), Vector2(18, -50), Vector2(21, 10)], NEAR, Vector2(mx, 764))
			_wanderer(l, Vector2(620, 760), 1.45, t * 4.2, NEAR)
		4:
			_cliff(l)
		5:
			_slate(l)
		6:
			_sleeper(l)


func _fireside(l: Leaf) -> void:
	_poly(l, PackedVector2Array([Vector2(0, 752), Vector2(260, 742), Vector2(700, 750), Vector2(1100, 746), Vector2(W, 738), Vector2(W, H), Vector2(0, H)]), NEAR)
	for k in 5:
		var a := -0.5 + k * 0.25
		_limb(l, Vector2(800 + a * 130.0, 748), Vector2(800 - a * 60.0, 712), 9.0, 7.0, NEAR)
	_old_man(l, Vector2(560, 750), 1.75, NEAR, sin(t * 0.8) * 0.03, maxf(sin(t * 1.4), 0.0) if t > 2.2 else 0.0)
	# you, on the other side of it, hood back, holding your hands to the heat and talking
	var at := Vector2(1046, 750)
	var nod := sin(t * 1.9) * 0.05
	_cut(l, [Vector2(46, 0), Vector2(56, -56), Vector2(40, -112), Vector2(14, -128), Vector2(-10, -118), Vector2(-22, -78), Vector2(-34, -52), Vector2(-74, -48), Vector2(-82, -34), Vector2(-78, 0)], NEAR, at, 1.65)
	_cut(l, [Vector2(-13, 14), Vector2(-24, -4), Vector2(-20, -30), Vector2(0, -44), Vector2(20, -34), Vector2(24, -8), Vector2(16, 16)], NEAR, at + Vector2(-6, -214), 1.65, nod)
	_cut(l, [Vector2(-4, 18), Vector2(28, -22), Vector2(40, 6), Vector2(36, 34), Vector2(8, 36)], NEAR, at + Vector2(-6, -200), 1.65)
	var hands := at + Vector2(-134.0, -132.0 + sin(t * 1.9) * 9.0)
	_limb(l, at + Vector2(-16, -178), at + Vector2(-70, -118), 17.0, 13.0, NEAR)
	_limb(l, at + Vector2(-70, -118), hands, 13.0, 8.0, NEAR)
	for f in 4:
		_limb(l, hands, hands + Vector2(-19, -13 + f * 7), 4.0, 2.4, NEAR)
	# the pot, and what is behind them: his post, with the rope he plaits
	_limb(l, Vector2(300, 760), Vector2(312, 330), 16.0, 12.0, NEAR)
	_limb(l, Vector2(250, 372), Vector2(420, 356), 9.0, 7.0, NEAR)
	for k in 5:
		l.draw_arc(Vector2(396, 402), 36.0 + k * 5.0, -PI * 0.5 + 0.2, PI * 1.5 - 0.2, 40, NEAR, 5.0, true)
	_pine(l, Vector2(1420, 752), 520.0, NEAR)
	_pine(l, Vector2(1550, 760), 380.0, NEAR)
	_pine(l, Vector2(110, 760), 430.0, NEAR)


func _indoors(l: Leaf) -> void:
	# the frame: a room that is all shadow but for the window
	var a := Rect2(560, 120, 760, 486)
	l.draw_rect(Rect2(0, 0, W, a.position.y), NEAR)
	l.draw_rect(Rect2(0, 0, a.position.x, H), NEAR)
	l.draw_rect(Rect2(a.end.x, 0, W - a.end.x, H), NEAR)
	l.draw_rect(Rect2(0, a.end.y + 6, W, H), NEAR)
	_poly(l, PackedVector2Array([a.position, a.position + Vector2(90, 0), a.position + Vector2(30, 34), a.position + Vector2(0, 90)]), NEAR)
	_poly(l, PackedVector2Array([Vector2(a.end.x, a.position.y), Vector2(a.end.x - 90, a.position.y), Vector2(a.end.x - 30, a.position.y + 34), Vector2(a.end.x, a.position.y + 90)]), NEAR)
	l.draw_rect(Rect2(a.get_center().x - 8, a.position.y, 16, a.size.y), NEAR)
	l.draw_rect(Rect2(a.position.x, 332, a.size.x, 13), NEAR)
	l.draw_rect(Rect2(a.position.x - 40, a.end.y - 4, a.size.x + 80, 20), NEAR)
	# a curtain that does not stir
	for k in 6:
		var x := 1190.0 + k * 24.0
		_cut(l, [Vector2(0, 0), Vector2(15, 120), Vector2(10, 300), Vector2(22, 470), Vector2(-3, 474), Vector2(-7, 260), Vector2(-3, 100)], NEAR, Vector2(x, 116), 1.0, -0.02 * k)
	# the candle in its dish
	var w := _wick()
	l.draw_line(w + Vector2(0, 6), w + Vector2(1, -7), NEAR, 3.0, true)
	_cut(l, [Vector2(-14, 4), Vector2(-9, -2), Vector2(9, 0), Vector2(14, 6), Vector2(17, 34), Vector2(13, 80), Vector2(-14, 80), Vector2(-18, 48)], NEAR, w, 1.0)
	_poly(l, PackedVector2Array([w + Vector2(-50, 66), w + Vector2(50, 66), w + Vector2(34, 86), w + Vector2(-34, 86)]), NEAR)
	l.draw_arc(w + Vector2(-56, 68), 13.0, 0, TAU, 24, NEAR, 5.0, true)
	if picture == 2:
		# somebody sits down to look at it. They do not move it. They look where it points
		var up := 1.0 - _ease(t, 1.6)
		var at := Vector2(560.0 - up * 190.0, 640.0 + up * 60.0)
		var turn := 0.16 * _ease(t - 2.9, 1.6)
		for ring in 2:       # a rim of light on them, or they would be lost in the dark of the room
			var col := Color(1.0, 0.66, 0.34) if ring == 0 else NEAR
			var o := Vector2(3.0, -2.0) if ring == 0 else Vector2.ZERO
			_cut(l, [Vector2(-170, 320), Vector2(-150, 60), Vector2(-96, -20), Vector2(-28, -44), Vector2(40, -34), Vector2(104, 30), Vector2(130, 120), Vector2(150, 320)], col, at + o, 1.0)
			_cut(l, [Vector2(-52, 6), Vector2(-74, -60), Vector2(-60, -128), Vector2(0, -158), Vector2(50, -132), Vector2(64, -92), Vector2(80, -66), Vector2(66, -56), Vector2(68, -30), Vector2(56, -8), Vector2(26, -2), Vector2(22, 40), Vector2(-46, 40)], col, at + o + Vector2(4, -30), 1.0, -turn)
			_cut(l, [Vector2(-50, 30), Vector2(-96, -50), Vector2(-74, -146), Vector2(-4, -178), Vector2(44, -150), Vector2(16, -128), Vector2(-20, -90), Vector2(-28, -30)], col, at + o + Vector2(4, -30), 1.0, -turn)


## The path goes up in seven bends. It falls down; somebody the size of a thumb puts it back.
func _cliff(l: Leaf) -> void:
	var pts := PackedVector2Array([Vector2(W, H + 10), Vector2(560, H + 10)])
	for k in 15:
		pts.append(Vector2(620.0 + k * 9.0 + (24.0 if k % 2 else 0.0) + sin(k * 4.7) * 16.0, 850.0 - k * 48.0))
	pts.append(Vector2(770, 150))
	pts.append(Vector2(1010, 142))
	pts.append(Vector2(1100, 118))
	pts.append(Vector2(W, 100))
	_poly(l, pts, NEAR)
	var pale := Color(0.86, 0.60, 0.34)
	var y := 838.0
	var side := 0
	var last := Vector2(700, y)
	for i in 7:
		var a := Vector2(716.0 + i * 8.0 if side == 0 else 1310.0, y)
		var b := Vector2(1310.0 if side == 0 else 724.0 + i * 8.0, y - 94.0)
		if i == 0:
			last = a
		var n := 30
		for k in n:
			var f := (k + 0.5) / n
			var p := a.lerp(b, f)
			var sag := sin(fposmod(f * 3.0, 1.0) * PI) * 13.0
			p.y += sag
			var drop := 0.0
			var gone := i == 3 and k >= 11 and k < 20
			var turn := (b - a).angle()
			if gone:
				var when := 1.2 + (k - 11) * 0.13
				var back := 4.4 + (k - 11) * 0.30
				if t > when:
					drop = pow(t - when, 2.0) * 330.0
				if t > back:
					drop = 0.0
					p.y -= 24.0 * (1.0 - _ease(t - back, 0.16))
				turn += minf(drop, 500.0) * 0.012
			var d := Vector2.from_angle(turn) * 8.0
			if p.y + drop < H + 20.0:
				l.draw_line(p - d + Vector2(0, drop), p + d + Vector2(0, drop), pale, 5.0, true)
		for k in 16:
			var f := k / 15.0
			var p := a.lerp(b, f)
			l.draw_line(p + Vector2(0, sin(fposmod(f * 3.0, 1.0) * PI) * 13.0), p + Vector2(0, -21), pale.darkened(0.25), 2.0, true)
		l.draw_polyline(PackedVector2Array([a + Vector2(0, -21), a.lerp(b, 0.33) + Vector2(0, -19), a.lerp(b, 0.66) + Vector2(0, -19), b + Vector2(0, -21)]), pale.darkened(0.25), 2.0, true)
		if i == 3 and t > 3.8:       # the mender, with a plank on the shoulder
			var f := lerpf(0.10, 0.62, _ease(t - 3.8, 3.4))
			var p := a.lerp(b, f)
			_wanderer(l, p, 0.36, t * 9.0 if t < 7.2 else 0.0, pale, false)
			l.draw_line(p + Vector2(-20, -58), p + Vector2(20, -64), pale, 4.0, true)
		y -= 94.0 + 5.0
		side = 1 - side
	# the top: a gate of sorts, smoke, and an old man on a box with a slate
	_old_man(l, Vector2(872, 146), 0.62, NEAR, 0.0, maxf(sin(t * 2.0), 0.0))
	l.draw_rect(Rect2(828, 128, 60, 20), NEAR)
	_limb(l, Vector2(1020, 142), Vector2(1024, 40), 6.0, 5.0, NEAR)
	_limb(l, Vector2(1130, 122), Vector2(1126, 34), 6.0, 5.0, NEAR)
	_limb(l, Vector2(1004, 46), Vector2(1146, 38), 5.0, 5.0, NEAR)


## His slate, close to. Four strokes and one across, row under row. There is one place left.
func _slate(l: Leaf) -> void:
	var turn := -0.10
	var c := Vector2(1085, 440)
	var frame := [Vector2(-470, -330), Vector2(470, -330), Vector2(470, 330), Vector2(-470, 330)]
	_cut(l, frame, NEAR, c, 0.92, turn, false, false)
	var inner := [Vector2(-428, -288), Vector2(428, -288), Vector2(428, 288), Vector2(-428, 288)]
	_cut(l, inner, Color(0.10, 0.085, 0.095), c, 0.92, turn, false, false)
	var chalk := Color(0.93, 0.86, 0.74)
	var dice := RandomNumberGenerator.new()
	dice.seed = 71
	for r in 6:
		for g in 8:
			if r == 5 and g > 4:
				continue
			for k in 5:
				var o := Vector2(-380.0 + g * 98.0, -232.0 + r * 88.0)
				if r == 5 and g == 4 and k > 1:
					continue
				var a := o + Vector2(k * 13.0 + dice.randf_range(-2, 2), dice.randf_range(-5, 5))
				var b := a + Vector2(dice.randf_range(-3, 3), 50.0 + dice.randf_range(-5, 5))
				if k == 4:
					a = o + Vector2(-8, 42)
					b = o + Vector2(50, 9)
				l.draw_line(a.rotated(turn) * 0.92 + c, b.rotated(turn) * 0.92 + c, Color(chalk, dice.randf_range(0.40, 0.95)), 4.4, true)
				l.draw_line((a + Vector2(2, 1)).rotated(turn) * 0.92 + c, (b + Vector2(1, -2)).rotated(turn) * 0.92 + c, Color(chalk, 0.25), 7.5, true)
	# the knife goes down the chalk, and the dust comes away
	var beat := fposmod(t * 0.9, 1.0)
	var pull := smoothstep(0.15, 0.6, beat) * (1.0 - smoothstep(0.7, 1.0, beat))
	var tip := Vector2(470, 430)
	var butt := tip + Vector2(-66, 190)
	_limb(l, butt, tip + Vector2(-9, 26), 18.0, 16.0, NEAR)
	_limb(l, tip + Vector2(-9, 26), tip, 16.0, 6.5, NEAR)
	_limb(l, butt, tip + Vector2(-9, 26), 15.0, 13.0, Color(0.95, 0.89, 0.78))
	_limb(l, tip + Vector2(-9, 26), tip, 13.0, 3.5, Color(0.95, 0.89, 0.78))
	# one fist round the chalk, from below
	_cut(l, [Vector2(-330, 480), Vector2(-250, 250), Vector2(-160, 160), Vector2(-104, 128), Vector2(-74, 152), Vector2(-60, 250), Vector2(-140, 330), Vector2(-190, 480)], NEAR, tip)
	for g in 4:
		_limb(l, tip + Vector2(-104 - g * 5, 150 + g * 24), tip + Vector2(-20 - g * 5 - g * g * 2, 128 + g * 25), 18.0, 14.5, NEAR)
	_limb(l, tip + Vector2(-126, 160), tip + Vector2(-70, 84), 19.0, 12.0, NEAR)
	# the knife in the other, coming down along it
	var kn := tip + Vector2(-26, 6).lerp(Vector2(12, -62), 1.0 - pull)
	_cut(l, [Vector2(16, 30), Vector2(-24, 4), Vector2(-110, -58), Vector2(-132, -78), Vector2(-120, -96), Vector2(-96, -84), Vector2(-20, -30), Vector2(22, 12)], NEAR, kn, 1.0, 0.0, false, false)
	_limb(l, kn + Vector2(-116, -82), kn + Vector2(-216, -152), 17.0, 26.0, NEAR)
	for g in 4:
		_limb(l, kn + Vector2(-146 - g * 20, -74 - g * 14), kn + Vector2(-116 - g * 20, -112 - g * 14), 17.0, 15.0, NEAR)
	_limb(l, kn + Vector2(-128, -112), kn + Vector2(-86, -88), 12.0, 9.0, NEAR)
	_cut(l, [Vector2(-140, -130), Vector2(-250, -210), Vector2(-420, -300), Vector2(-520, -190), Vector2(-330, -110), Vector2(-226, -70), Vector2(-150, -60)], NEAR, kn)
	for g in 22:
		var f := fposmod(t * 0.55 + g * 0.137, 1.0)
		var from := tip + Vector2(6 + sin(g * 4.0) * 14.0, 20)
		l.draw_circle(from + Vector2(sin(g * 7.7) * 40.0 * f, f * f * 300.0), 2.6 * (1.0 - f * 0.6), Color(0.96, 0.90, 0.78, (1.0 - f) * 0.9), true, -1.0, true)


# ------------------------------------------------------------------------ the dream

## Breath: in for four seconds, out for five and a bit.
static func breath(at: float) -> float:
	var f := fposmod(at, 9.4) / 9.4
	return smoothstep(0.0, 0.43, f) * (1.0 - smoothstep(0.47, 1.0, f))


func _dream_sky(l: Leaf) -> void:
	var b := breath(t)
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	for k in 150:      # the stars shift when it moves
		var p := Vector2(dice.randf() * W, dice.randf() * 620.0)
		var s := dice.randf_range(0.8, 2.6)
		p.y -= b * 16.0 * s
		l.draw_circle(p, s * (0.8 + 0.3 * sin(t * dice.randf_range(0.6, 2.2) + k)), Color(0.10, 0.10, 0.12), true, -1.0, true)
	_hill(l, 540.0, 52.0, 0.0, Color(0.66, 0.59, 0.55), b)


## A long back, a shoulder, the start of a neck: or a ridge with pines on it.
func _hill(l: Leaf, base: float, rise: float, off: float, col: Color, b: float) -> void:
	var pts := PackedVector2Array()
	for i in 101:
		var u := i / 100.0
		var y := 190.0 * exp(-pow((u - 0.60 + off) / 0.20, 2.0)) + 120.0 * exp(-pow((u - 0.22 + off) / 0.13, 2.0)) + 70.0 * exp(-pow((u - 0.93 + off) / 0.08, 2.0)) + 9.0 * sin(u * 41.0) + 5.0 * sin(u * 87.0)
		pts.append(Vector2(u * W, base - y - b * rise * (0.4 + 0.8 * exp(-pow((u - 0.52) / 0.3, 2.0)))))
	for i in range(3, 98, 3):
		if absf(sin(i * 2.7)) > 0.42 and col.r < 0.5:
			_pine(l, pts[i] + Vector2(0, 8), 34.0 + 30.0 * absf(sin(i * 1.9)), col)
	pts.append(Vector2(W, H + 10))
	pts.append(Vector2(0, H + 10))
	_poly(l, pts, col)


func _sleeper(l: Leaf) -> void:
	var b := breath(t - 0.5)
	_hill(l, 690.0, 74.0, 0.03, Color(0.33, 0.27, 0.23), b)
	var y := 742.0 - breath(t - 0.9) * 60.0
	_poly(l, PackedVector2Array([Vector2(0, y + 74), Vector2(300, y + 46), Vector2(620, y + 24), Vector2(980, y + 8), Vector2(1280, y + 26), Vector2(W, y + 62), Vector2(W, H + 10), Vector2(0, H + 10)]), NEAR)
	for k in 90:
		var x := k * 18.0 + sin(k * 3.0) * 7.0
		var gy := y + 8.0 + pow(absf(x - 980.0) / 980.0, 1.4) * 66.0
		l.draw_line(Vector2(x, gy + 5.0), Vector2(x + 5.0 * sin(t * 0.7 + k * 0.3) + 3.0, gy - 11.0 - 9.0 * absf(sin(k * 1.7))), NEAR, 2.0, true)
	# you, on your back, one arm under your head, breathing along with it
	var at := Vector2(930, y + 6)
	var up := breath(t - 1.2) * 7.0
	_cut(l, [Vector2(-96, 6), Vector2(-90, -14), Vector2(-60, -22 - up), Vector2(-20, -20 - up * 0.6), Vector2(20, -14), Vector2(58, -36), Vector2(76, -34), Vector2(98, -6), Vector2(128, -12), Vector2(134, 4)], NEAR, at, 1.5)
	_cut(l, [Vector2(-22, 6), Vector2(-24, -14), Vector2(-8, -24), Vector2(10, -18), Vector2(15, -8), Vector2(10, 6)], NEAR, at + Vector2(-171, -6), 1.5)
	_limb(l, at + Vector2(-135, -12), at + Vector2(-222, -34), 9.0, 7.0, NEAR)
	_limb(l, at + Vector2(-222, -34), at + Vector2(-180, 4), 7.0, 7.0, NEAR)

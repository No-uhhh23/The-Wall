class_name EndingPlay
extends VisionPlay
## The three endings in the same cut paper as the visions, and each in its own light: the Dawn turns the crystal's blue
## to gold, the Warden's stays cold until the last picture, the way Home ends green.
## Told by StoryVision, a picture for every line (StoryVision.ending).

enum { FEED = 40, TREE, RISE, PALM, LID, BENCH, CARRY, FLOCK, CHEST, STAY, GRASS, SHRINE }

const LEAFY := Color(0.36, 0.66, 0.20)
const APPLE := Color(1.0, 0.52, 0.22)

var ending := "dawn"
var lying := 0                 # how many of the town sleep at the Shrine (LongSleep)
var _daylight := -1.0


func _redraw() -> void:
	super()
	var s := _daylight_now()
	if s != _daylight:
		_daylight = s
		_sheet.set_shader_parameter("sun", s)


## How much of the light is daylight.
func _daylight_now() -> float:
	match picture:
		FEED: return 0.85 * _ease(since - 2.6, 3.0)
		TREE: return 0.80
		RISE: return 0.35 if step == 0 else 0.35 + 0.35 * _then(1, 0.5, 4.0) + 0.20 * _then(2, 0.0, 3.0)
		BENCH: return 1.0
		FLOCK: return 0.12
		CHEST: return 0.80 * _then(1, 0.6, 2.4)
		STAY: return 0.70
		GRASS: return 0.75
		SHRINE: return 0.55 if ending != "warden" else 0.18
	return 0.0


func _lamp_at() -> Vector2:
	match picture:
		FEED: return Vector2(0.50, lerpf(0.62, 0.36, _ease(since - 2.6, 3.0)))
		TREE: return Vector2(0.30, 0.26)
		RISE: return Vector2(0.62, 0.42)
		PALM: return Vector2(lerpf(0.44, 0.74, _then(1, 0.3, 3.0)), lerpf(0.48, 0.60, _then(1, 0.3, 3.0)))
		LID: return Vector2(0.46, 0.40)
		BENCH: return Vector2(0.70, 0.22)
		CARRY: return Vector2(0.50, 0.34)
		FLOCK: return Vector2(lerpf(0.30, 0.66, _ease(since, 6.0)), 0.34)
		CHEST: return Vector2(0.50, 0.42)
		STAY: return Vector2(0.62, 0.34)
		GRASS: return Vector2(0.56, 0.30)
		SHRINE: return Vector2(0.50, 0.44)
	return super()


func _draw_far(l: Leaf) -> void:
	match picture:
		FEED, CARRY:
			_ridge(l, 640, 190, 2.2, 0, PALE)
			_ridge(l, 700, 90, 5.0, 0, MIST.lerp(PALE, 0.4), 0.7)
		TREE:
			_ridge(l, 420, 220, 3.9, 0, PALE)
		RISE:
			_ridge(l, 640, 170, 0.9, since * 9.0 if step == 2 else 0.0, PALE)
		PALM:
			_ridge(l, 640, 200, 1.4, 0, PALE)
		BENCH:
			_ridge(l, 560, 120, 4.1, 0, PALE)
		FLOCK:
			_ridge(l, 620, 150, 0.7, 0, PALE)
			_beast(l, Vector2(1290, 690), 0.92, MIST.lerp(BLUE, 0.45), 0.0, 0.0, 1.0, true)
		STAY:
			_ridge(l, 560, 160, 2.9, 0, PALE)
		GRASS:
			_ridge(l, 560, 110, 1.9, 0, PALE)
			_beast(l, Vector2(1130, 604), 0.66, MIST.lerp(BLUE, 0.25), 0.0, 0.0, 1.0, true)
			_town(l, Vector2(1130.0 - 150.0 * 0.66, 604.0 - 214.0 * 0.66), 0.34, MIST.lerp(BLUE, 0.6))
		SHRINE:
			_ridge(l, 520, 140, 3.0, 0, PALE)
		_:
			super(l)


func _draw_light(l: Leaf) -> void:
	match picture:
		FEED:
			_fed(l)
		TREE:
			_honey(l)
		CARRY:
			var c := _held()
			_heart(l, c, 0.62)
			for k in 5:
				var a := t * 0.8 + TAU * k / 5.0
				_shine(l, c + Vector2(cos(a) * 190.0, sin(a) * 62.0 - 8.0), 34.0, 0.95, CORE)
		FLOCK:
			_birds(l)
		CHEST:
			_shine(l, Vector2(800, 380), 900.0, 0.55 * _then(1, 0.6, 2.4))
		GRASS:
			_shine(l, Vector2(900, 250), 420.0, 0.5)
		BENCH:
			_shine(l, Vector2(1130, 170), 520.0, 0.75)
			_shine(l, Vector2(1130, 170), 130.0, 1.0, CORE)
		_:
			super(l)


func _draw_near(l: Leaf) -> void:
	match picture:
		FEED: _two_lift(l)
		TREE: _apple_tree(l)
		RISE: _wakes(l)
		PALM: _gives(l)
		LID: _child_asleep(l)
		BENCH: _in_the_sun(l)
		CARRY: _one_lifts(l)
		FLOCK: _down_the_mountain(l)
		CHEST: _in_the_chest(l)
		STAY: _looks_round(l)
		GRASS: _remembers(l)
		SHRINE: _at_the_shrine(l)
		_: super(l)


# ------------------------------------------------------------------ cutting tools

## One long tapering piece through many points, drawn in one go.
func _band(l: Leaf, pts: PackedVector2Array, wa: float, wb: float, col: Color) -> void:
	var out := PackedVector2Array()
	var idx := PackedInt32Array()
	var n := pts.size()
	for i in n:
		var side := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal() * lerpf(wa, wb, i / float(n - 1))
		out.append(pts[i] + side)
		out.append(pts[i] - side)
		if i > 0:
			var k := i * 2
			idx.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
	RenderingServer.canvas_item_add_triangle_array(l.get_canvas_item(), idx, out, PackedColorArray([col]))
	l.draw_circle(pts[0], wa, col, true, -1.0, true)


## The outpost, small, as it stands on a shoulder.
func _town(l: Leaf, at: Vector2, s: float, col: Color, lit := 1.0, tilt := 0.0) -> void:
	_cut(l, [Vector2(-128, 34), Vector2(-112, 2), Vector2(-50, -6), Vector2(40, -4), Vector2(112, 0), Vector2(130, 34)], col, at, s, tilt)
	var houses := [Vector3(-88, 26, 34), Vector3(-46, 32, 46), Vector3(2, 20, 92), Vector3(42, 34, 40), Vector3(88, 26, 30)]
	for h: Vector3 in houses:
		var w := h.y * 0.5
		_cut(l, [Vector2(h.x - w, 4), Vector2(h.x - w, -h.z), Vector2(h.x - w - 6, -h.z), Vector2(h.x, -h.z - 26 - h.y * 0.3), Vector2(h.x + w + 6, -h.z), Vector2(h.x + w, -h.z), Vector2(h.x + w, 4)], col, at, s, tilt, false, false)
	if lit <= 0.0:
		return
	for h: Vector3 in houses:
		var p := at + (Vector2(h.x, -h.z + 12.0) * s).rotated(tilt)
		_shine(l, p, 26.0 * s, 0.7 * lit)
		_cut(l, [Vector2(-5, -7), Vector2(5, -7), Vector2(5, 7), Vector2(-5, 7)], GOLD.lerp(col, 1.0 - lit), p, s, tilt, false, false)


## Somebody in a cloak, from the side; `up` lifts both hands, `bow` lowers the head.
func _cloaked(l: Leaf, at: Vector2, s: float, col: Color, flip: bool, up: float, bow := 0.0) -> Vector2:
	var e := -1.0 if flip else 1.0
	var air := breath(t * 1.1 + at.x) * 2.0
	_cut(l, [Vector2(-58, 10), Vector2(-50, -92), Vector2(-38, -178 - air), Vector2(-10, -208 - air), Vector2(18, -200 - air), Vector2(32, -160), Vector2(34, -80), Vector2(48, 10)], col, at, s, 0.0, flip)
	_cut(l, [Vector2(-24, 26), Vector2(-34, -6), Vector2(-26, -40), Vector2(2, -52), Vector2(22, -40), Vector2(26, -20), Vector2(34, -8), Vector2(25, 0), Vector2(22, 14), Vector2(8, 26)], col, at + Vector2(2.0 * e, -214.0 - air) * s, s, (0.10 - 0.30 * up + 0.5 * bow) * e, flip)
	var hand := at
	for side in 2:
		var o := side * 16.0
		var elbow := at + Vector2(e * lerpf(48.0, 66.0 - o, up), lerpf(-112.0, -206.0 - o, up)) * s
		hand = at + Vector2(e * lerpf(56.0, 98.0 - o, up), lerpf(-56.0, -292.0 - o, up)) * s
		_limb(l, at + Vector2(6.0 * e, -178) * s, elbow, 19.0 * s, 15.0 * s, col)
		_limb(l, elbow, hand, 15.0 * s, 8.0 * s, col)
		for f in 3:
			_limb(l, hand, hand + Vector2((10.0 + f * 5.0) * e, -18.0 + f * 8.0) * s, 4.4 * s, 2.4 * s, col)
	return hand


func _lantern(l: Leaf, at: Vector2, s: float, col: Color, lit: float) -> void:
	_cut(l, [Vector2(-13, 20), Vector2(-15, -10), Vector2(-7, -20), Vector2(7, -20), Vector2(15, -10), Vector2(13, 20)], col, at, s, 0.0, false, false)
	if lit > 0.0:
		_shine(l, at, 70.0 * s, 0.8 * lit)
		_cut(l, [Vector2(-8, 13), Vector2(-9, -8), Vector2(9, -8), Vector2(8, 13)], GOLD.lerp(col, 1.0 - lit), at, s, 0.0, false, false)


# ----------------------------------------------------------------- the Dawn

const BOWL := Vector2(800, 470)

func _fed(l: Leaf) -> void:
	var lit := _ease(since - 2.8, 1.6)
	if lit > 0.0:
		_shine(l, BOWL + Vector2(0, -90), 760.0 * lit, 0.9)
		for k in 12:
			var a := -PI * (k + 0.5) / 12.0 + sin(t * 0.4 + k) * 0.03
			var far := 1000.0 * lit
			_poly(l, PackedVector2Array([BOWL + Vector2(0, -80), BOWL + Vector2(0, -80) + Vector2.from_angle(a - 0.030) * far, BOWL + Vector2(0, -80) + Vector2.from_angle(a + 0.030) * far]), Color(GOLD, 0.30 * lit))
		for k in 5:
			_flame(l, BOWL + Vector2((k - 2) * 26.0, 0), (250.0 - absf(k - 2.0) * 46.0) * lit, (k - 2) * 0.12, k * 1.31)
	for k in 5:        # out of their hands, up, and in
		var go := _ease(since - 1.0 - k * 0.24, 1.9)
		if go >= 1.0:
			continue
		var from := Vector2(515.0 if k % 2 == 0 else 1085.0, 350.0 - k * 9.0)
		var p := from.lerp(BOWL + Vector2(0, -40), go) + Vector2(0, -190.0 * sin(PI * go))
		_shine(l, p, 74.0, 1.0)
		_shine(l, p, 26.0, 1.0, CORE)


func _two_lift(l: Leaf) -> void:
	_ground(l, FLOOR + 6.0, INK, 6.0)
	_cut(l, [Vector2(-120, 280), Vector2(-92, 236), Vector2(-52, 210), Vector2(-40, 70), Vector2(-66, 40), Vector2(-108, 20), Vector2(-128, -16), Vector2(-84, 2), Vector2(84, 2), Vector2(128, -16), Vector2(108, 20), Vector2(66, 40), Vector2(40, 70), Vector2(52, 210), Vector2(92, 236), Vector2(120, 280)], INK, BOWL, 1.0, 0.0, false, false)
	var up := _ease(since - 0.2, 1.5)
	_cloaked(l, Vector2(400, FLOOR + 20.0), 1.28, INK, false, up)
	_cloaked(l, Vector2(1200, FLOOR + 20.0), 1.22, INK, true, up)
	_lantern(l, Vector2(1262, FLOOR - 116.0), 1.5, INK.lerp(BLUE, 0.6), 1.0)       # Vesper, who never puts it down


## Slow as honey, down the hill from the left.
func _honey(l: Leaf) -> void:
	var front := _ease(since - 0.2, 4.6)
	for k in 5:
		var bed := PackedVector2Array()
		for i in 31:
			var f := i / 30.0 * front
			bed.append(Vector2(-30.0 + 1700.0 * f, _hillside(1700.0 * f) - 20.0 + (k - 2) * 15.0 + sin(f * 9.0 + k * 1.7 - t * 0.5) * 12.0))
		l.draw_polyline(bed, Color(GOLD, 0.45), 34.0, true)
		l.draw_polyline(bed, Color(CORE, 0.75), 5.0, true)
		_shine(l, bed[-1], 120.0, 0.8 * (1.0 - _ease(since - 4.0, 1.0)))


func _hillside(x: float) -> float:
	return 520.0 + 130.0 * smoothstep(0.0, 1500.0, x) + sin(x * 0.006) * 14.0


func _apple_tree(l: Leaf) -> void:
	var pts := PackedVector2Array()
	for i in 41:
		var x := W * i / 40.0
		pts.append(Vector2(x, _hillside(x) + 34.0))
	pts.append(Vector2(W, H + 10))
	pts.append(Vector2(0, H + 10))
	_poly(l, pts, INK)
	for a: Array in [[340.0, 0.50, 1.6], [1370.0, 0.56, 4.4], [900.0, 1.0, 2.6]]:
		_mossling(l, Vector2(a[0], _hillside(a[0]) + 44.0), a[1], since - a[2])


## A hummock with eyes. It shakes itself, stretches, and is a tree with apples on it.
func _mossling(l: Leaf, at: Vector2, s: float, when: float) -> void:
	var grow := _ease(when - 1.1, 2.4)
	var shake := sin(when * 26.0) * 0.10 * clampf(when, 0.0, 1.0) * (1.0 - _ease(when - 0.9, 0.6)) if when > 0.0 else sin(t * 1.6) * 0.012
	var tall := 1.0 + 0.30 * sin(PI * clampf((when - 0.7) / 1.4, 0.0, 1.0))
	var body := 1.0 - grow * 0.62
	var pts := []
	for i in 14:
		var a := PI + PI * i / 13.0
		pts.append(Vector2(cos(a) * 94.0 * body, sin(a) * 108.0 * tall * (1.0 - 0.45 * grow) + (7.0 if i % 2 else -7.0)))
	pts.append(Vector2(60.0 * body, 12))
	pts.append(Vector2(-60.0 * body, 12))
	_cut(l, pts, INK, at, s, shake)
	if grow > 0.0:
		var top := at + Vector2(10, -330.0 * grow) * s
		_limb(l, at + Vector2(0, -30) * s, at.lerp(top, 0.55) + Vector2(-8, 0) * s, 30.0 * s, 17.0 * s, INK)
		_limb(l, at.lerp(top, 0.55) + Vector2(-8, 0) * s, top, 17.0 * s, 9.0 * s, INK)
		for k in 7:
			var out := _ease(grow - 0.18 - k * 0.05, 0.55)
			if out <= 0.0:
				continue
			var a := -PI * 0.5 + (k - 3) * 0.44
			var foot := at.lerp(top, 0.50 + 0.07 * (k % 4))
			var end := foot + Vector2.from_angle(a) * (150.0 + 22.0 * (k % 3)) * out * s
			_limb(l, foot, end, 10.0 * s, 4.0 * s, INK)
			var sway := Vector2(sin(t * 1.1 + k) * 4.0, 0)
			_leaves(l, end + sway, (64.0 + 9.0 * (k % 2)) * out * s, k)
		var ripe := _ease(when - 3.2, 0.8)
		for k in 9:
			var a := -PI * 0.5 + (k - 4) * 0.36
			var p := at.lerp(top, 0.72) + Vector2.from_angle(a) * (128.0 + 44.0 * (k % 2)) * s
			var big := 13.0 * s * clampf(ripe * 9.0 - k, 0.0, 1.0)
			if big > 0.5:
				_shine(l, p, big * 2.6, 0.5)
				l.draw_circle(p, big, APPLE, true, -1.0, true)
	var open := 1.0 - _ease(when - 3.0, 0.7)       # the eyes go last
	for side in 2:
		if open > 0.05:
			l.draw_circle(at + (Vector2((-1.0 if side == 0 else 1.0) * 21.0, -60.0 * tall) * s).rotated(shake), 8.0 * s * open, CORE, true, -1.0, true)


func _leaves(l: Leaf, at: Vector2, r: float, k: int) -> void:
	var pts := []
	for i in 11:
		pts.append(Vector2.from_angle(TAU * i / 11.0) * r * (0.96 + 0.09 * sin(i * 2.3 + k * 1.7)))
	_cut(l, pts, INK.lerp(Color(0.10, 0.17, 0.06), 0.7), at, 1.0)


## What was a range of hills gets up, and carries the town along.
func _wakes(l: Leaf) -> void:
	var up := _then(1, 0.5, 4.2)
	var roll := _then(0, 1.0, 3.0)
	var quake := sin(t * 38.0) * 3.2 * (exp(-absf(since - 2.4) * 0.9) if step == 0 else 1.0 - up if step == 1 else 0.0)
	var walk := since * 1.5 if step == 2 else 0.0
	var s := lerpf(1.22, 0.92, _then(2, 0.0, 3.0))
	var at := Vector2(lerpf(700.0, 760.0, _then(2, 0.0, 6.0)) + quake, 716)
	var h := lerpf(64.0, 214.0, up) + (absf(sin(walk)) * 7.0 if step == 2 else 0.0)
	var col := BLUE.lerp(INK, 0.55)
	_beast(l, at, s, col, up, walk, lerpf(1.0, 0.35, up))
	_town(l, at + Vector2(146.0, -h - 176.0) * s, 0.86 * s, INK, 1.0, 0.03 * sin(walk) + 0.05 * sin(PI * up))
	var nod := sin(t * 0.7) * 5.0 + (sin(walk) * 8.0 if step == 2 else 0.0)
	var head := at + Vector2(lerpf(414.0, 428.0, up), lerpf(-54.0, -h - 168.0, up) + nod * up) * s
	var open := _ease(since - 3.0, 0.9) if step == 0 else 1.0
	_open_eye(l, head + Vector2(26, -14).rotated(0.10 * up) * s, 17.0 * s, open)
	if step == 0:       # it cracks along the back, and lets go of what lay on it
		for k in 6:
			var from := at + Vector2(-210.0 + k * 78.0, -112.0 - 22.0 * sin(k * 1.4)) * s
			var pts := PackedVector2Array([from])
			for i in 6:
				pts.append(pts[-1] + Vector2(sin(i * 3.0 + k * 2.0) * 17.0, 25.0) * roll)
			l.draw_polyline(pts, Color(GOLD, roll), 4.5, true)
	var loose := since - 1.4 if step == 0 else since + 1.6
	if step < 2:
		for k in 22:
			var f := loose - fposmod(k * 0.618, 1.0) * 3.4
			if f <= 0.0 or f > 1.5:
				continue
			var from := at + Vector2(-250.0 + fposmod(k * 137.0, 500.0), -150.0 - h * 0.6) * s
			_cut(l, [Vector2(-15, 6), Vector2(-8, -13), Vector2(9, -11), Vector2(16, 5), Vector2(2, 14)], col, from + Vector2(sin(k * 2.0) * 60.0 * f, 420.0 * f * f), 0.7 + 0.7 * absf(sin(k * 1.7)), f * 3.0 + k, false, false)
	_ground(l, FLOOR + 2.0, INK, 9.0, 0.6)
	if step == 2:
		var come := _ease(since, 1.6)
		_wanderer(l, Vector2(lerpf(1240.0, 1300.0, _ease(since, 6.0)), FLOOR + 18.0 + (1.0 - come) * 140.0), 0.62, since * 4.6, INK)


## An eye lit from within, `open` 0 to 1.
func _open_eye(l: Leaf, at: Vector2, r: float, open: float, turn := 0.0) -> void:
	if open <= 0.02:
		return
	_shine(l, at, r * 3.6, 0.75 * open)
	_cut(l, [Vector2(-1.5, 0.1), Vector2(-0.6, -0.8 * open), Vector2(0.5, -0.85 * open), Vector2(1.5, 0.0), Vector2(0.5, 0.75 * open), Vector2(-0.6, 0.75 * open)], CORE, at, r, turn)
	_limb(l, at + Vector2(0.1 * r, -0.5 * r * open), at + Vector2(0.1 * r, 0.5 * r * open), r * 0.16, r * 0.16, INK)


# --------------------------------------------------------------- the last Warden

## A palm on cold stone; then what was in you is in the stone, and runs down into the dark.
func _gives(l: Leaf) -> void:
	var gone := _then(1, 0.2, 1.8)
	var run := _then(1, 1.0, 4.6)
	var dim := 1.0 - _then(1, 4.4, 2.0)
	var palm := Vector2(838, 412)
	_cut(l, [Vector2(850, 780), Vector2(842, 640), Vector2(862, 520), Vector2(850, 430), Vector2(858, 330), Vector2(884, 230), Vector2(872, 130), Vector2(910, 30), Vector2(904, -20), Vector2(1620, -20), Vector2(1620, 780)], BLUE.lerp(MIST, 0.20), Vector2.ZERO, 1.0, 0.0, false, false)
	for k in 7:        # the courses of the rock
		var y := 60.0 + k * 108.0
		l.draw_polyline(PackedVector2Array([Vector2(880, y), Vector2(1040, y + 22.0 * sin(k * 2.0)), Vector2(1230, y - 14.0 + 20.0 * cos(k * 1.3)), Vector2(1610, y + 26.0 * sin(k * 1.1))]), BLUE.lerp(INK, 0.4), 5.0, true)
	if run > 0.0:
		for k in 9:
			var pts := PackedVector2Array([palm + Vector2(14, 0)])
			for i in 14:
				var f := (i + 1) / 14.0
				if f > run:
					break
				pts.append(palm + Vector2(14.0 + (90.0 + k * 78.0) * f + sin(f * 13.0 + k * 2.1) * 20.0, (k - 3.0) * 26.0 * sqrt(f) + 430.0 * f * f + cos(f * 17.0 + k) * 12.0))
			if pts.size() > 1:
				l.draw_polyline(pts, Color(GOLD, 0.35 * dim), 13.0, true)
				l.draw_polyline(pts, Color(CORE, dim), 3.4, true)
				_shine(l, pts[-1], 58.0, 0.9 * dim)
	_ground(l, FLOOR + 6.0, INK, 6.0)
	var at := Vector2(620, FLOOR + 24.0)
	var s := 1.62
	var lay := _ease(since - 0.4, 1.4) if step == 0 else 1.0
	_cut(l, [Vector2(-62, 10), Vector2(-54, -92), Vector2(-40, -180), Vector2(-10, -210), Vector2(20, -202), Vector2(36, -160), Vector2(38, -80), Vector2(50, 10)], INK, at, s, 0.045)
	_cut(l, [Vector2(-24, 26), Vector2(-34, -6), Vector2(-26, -40), Vector2(2, -52), Vector2(22, -40), Vector2(26, -20), Vector2(34, -8), Vector2(25, 0), Vector2(22, 14), Vector2(8, 26)], INK, at + Vector2(16, -214) * s, s, 0.16 + 0.34 * gone)
	var hand := (at + Vector2(74, -104) * s).lerp(palm, lay)
	var elbow := (at + Vector2(14, -170) * s).lerp(hand, 0.52) + Vector2(0, 30.0)
	_limb(l, at + Vector2(12, -178) * s, elbow, 31.0, 24.0, INK)
	_limb(l, elbow, hand + Vector2(-12, 14), 23.0, 13.0, INK)
	_cut(l, [Vector2(-16, 26), Vector2(-18, 0), Vector2(-9, -20), Vector2(8, -22), Vector2(12, 0), Vector2(9, 24)], INK, hand, 1.2)
	for f in 4:
		_limb(l, hand + Vector2(1.0 + f * 2.4, -16), hand + Vector2(7.0 + f * 1.6, -62.0 + f * 9.0), 6.4, 4.4, INK)
	# the spark: in the breast, along the arm, into the stone
	var breast := at + Vector2(2, -140) * s
	var p := breast.lerp(elbow, clampf(gone * 2.0, 0.0, 1.0)).lerp(hand, clampf(gone * 2.0 - 1.0, 0.0, 1.0))
	var strong := 1.0 - _ease(since - 1.9, 0.6) if step == 1 else 1.0
	_shine(l, p, 150.0, 0.75 * strong)
	_shine(l, p, 44.0, strong, CORE)


## The great eye, and the lid that comes down over it the way a tired child's does; then the quiet land under it.
func _child_asleep(l: Leaf) -> void:
	var c := Vector2(730, 372)
	var drift := since if step == 0 else 9.0
	var shut := 0.16 + 0.46 * _ease(drift - 0.8, 1.7) - 0.26 * _ease(drift - 2.7, 0.8) + 0.64 * _ease(drift - 3.5, 2.6)
	var air := breath(t * 0.9) * 5.0
	_cut(l, [Vector2(-40, 760), Vector2(-40, 190), Vector2(130, 108), Vector2(330, 72), Vector2(560, 96), Vector2(800, 78), Vector2(1010, 130), Vector2(1200, 230), Vector2(1390, 310), Vector2(1560, 420), Vector2(1610, 600), Vector2(1610, 760)], MIST, Vector2(0, -air), 1.0)
	_cut(l, [Vector2(-420, -34), Vector2(-250, -166), Vector2(-20, -206), Vector2(220, -160), Vector2(410, -46), Vector2(230, -108), Vector2(-10, -142), Vector2(-240, -104)], BLUE, c + Vector2(0, -air), 1.0)
	var above := PackedVector2Array()
	var below := PackedVector2Array()
	for i in 41:
		var u := i / 40.0 * 2.0 - 1.0
		above.append(c + Vector2(u * 318.0, -118.0 * pow(1.0 - u * u, 0.62)))
		below.append(c + Vector2(u * 318.0, 78.0 * (1.0 - u * u)))
	var ball := above.duplicate()
	for i in range(39, 0, -1):
		ball.append(below[i])
	var lit := 1.0 - 0.55 * shut
	if shut < 0.99:
		_shine(l, c + Vector2(0, -20), 520.0, 0.5 * lit)
		_poly(l, ball, Color(1.0, 0.86, 0.52).lerp(MIST, 0.25 * shut))
		var look := c + Vector2(12.0 * sin(t * 0.4), -16)
		l.draw_circle(look, 84.0, Color(0.93, 0.62, 0.26), true, -1.0, true)
		l.draw_circle(look, 66.0, Color(1.0, 0.76, 0.36), true, -1.0, true)
		_cut(l, [Vector2(0, -70), Vector2(20, 0), Vector2(0, 70), Vector2(-20, 0)], INK, look, 1.0)
		l.draw_circle(look + Vector2(-26, -30), 9.0, CORE, true, -1.0, true)
	var lid := PackedVector2Array()
	for i in 41:
		var u := i / 40.0 * 2.0 - 1.0
		lid.append(above[i] + Vector2(0, -16.0 * (1.0 - u * u)))
	for i in range(40, -1, -1):
		lid.append(above[i].lerp(below[i], shut) + Vector2(0, 1))
	_poly(l, lid, MIST.lerp(PALE, 0.12))
	for i in 40:
		var a := above[i].lerp(below[i], shut)
		var b := above[i + 1].lerp(below[i + 1], shut)
		var thick := sin(PI * i / 40.0)
		_limb(l, a, b, 3.0 + 9.0 * thick, 3.0 + 9.0 * sin(PI * (i + 1) / 40.0), INK)
		if i % 3 == 1:       # lashes of stone
			_limb(l, a, a + Vector2((i - 20) * 1.5, 34.0 * thick * (0.2 + 0.8 * shut)), 4.0, 1.4, INK)
	for k in 3:
		var fold := PackedVector2Array()
		for i in 31:
			var u := i / 30.0 * 2.0 - 1.0
			fold.append(c + Vector2(u * (320.0 - k * 30.0), 116.0 + k * 30.0 - (70.0 - k * 6.0) * u * u))
		l.draw_polyline(fold, BLUE.lerp(MIST, 0.25 + k * 0.22), 8.0 - k * 1.8, true)
	if step >= 1:        # the wild light stays wild over it; below, the windows go out one by one
		for k in 34:
			var x := fposmod(k * 211.0 + t * (14.0 + 9.0 * sin(k * 2.0)), W)
			var on := 0.5 + 0.5 * sin(t * 1.3 + k * 2.2)
			_shine(l, Vector2(x, 110.0 + fposmod(k * 97.0, 440.0) + sin(t * 0.7 + k) * 22.0), 26.0 + 22.0 * on, _then(1, 0.0, 2.0) * (0.35 + 0.65 * on), CORE)
	_ground(l, FLOOR - 18.0, INK, 12.0, 0.4)
	var rise := (1.0 - _then(1, 0.0, 1.8)) * 190.0
	if step >= 1:
		for k in 3:
			_town(l, Vector2([300.0, 860.0, 1330.0][k], FLOOR - 6.0 + rise), [0.86, 1.05, 0.8][k], INK, 1.0 - _then(1, 2.4 + k * 1.0, 1.0))


## An old man on a bench, and all the time there is.
func _in_the_sun(l: Leaf) -> void:
	var rest := _ease(since - 2.2, 3.4)
	# the eaves he sits under, a rose at the corner
	_poly(l, PackedVector2Array([Vector2(-10, 760), Vector2(-10, 90), Vector2(330, 150), Vector2(400, 214), Vector2(318, 206), Vector2(318, 760)]), INK.lerp(BLUE, 0.55))
	_cut(l, [Vector2(110, 300), Vector2(226, 300), Vector2(226, 470), Vector2(110, 470)], PALE, Vector2.ZERO, 1.0, 0.0, false, false)
	_limb(l, Vector2(168, 300), Vector2(168, 470), 5.0, 5.0, INK.lerp(BLUE, 0.55))
	_limb(l, Vector2(110, 382), Vector2(226, 382), 5.0, 5.0, INK.lerp(BLUE, 0.55))
	for k in 12:
		var p := Vector2(330.0 + sin(k * 1.9) * 26.0, 740.0 - k * 42.0)
		_limb(l, p, Vector2(330.0 + sin((k + 1) * 1.9) * 26.0, 740.0 - (k + 1) * 42.0), 5.0, 4.4, INK)
		_leaves(l, p + Vector2(cos(k * 2.0) * 20.0, 0), 17.0, k)
		if k % 3 == 1:
			l.draw_circle(p + Vector2(20, -8), 9.0, APPLE, true, -1.0, true)
	_ground(l, FLOOR + 2.0, INK, 5.0)
	var seat := Vector2(720, 560)
	for x: float in [-150.0, 170.0]:
		_limb(l, seat + Vector2(x, 0), seat + Vector2(x * 1.05, 176), 9.0, 9.0, INK)
		_limb(l, seat + Vector2(x, 0), seat + Vector2(x - 24, -148), 8.0, 7.0, INK)
	for y: float in [-138.0, -92.0]:
		_limb(l, seat + Vector2(-178, y), seat + Vector2(158, y), 9.0, 9.0, INK)
	_limb(l, seat + Vector2(-172, 0), seat + Vector2(196, 0), 11.0, 11.0, INK)
	var s := 1.55
	var air := breath(t * 0.9) * 2.4 * (1.0 - rest)
	_cut(l, [Vector2(-40, 4), Vector2(-50, -50), Vector2(-42, -104 - air), Vector2(-16, -124 - air), Vector2(12, -113 - air), Vector2(24, -76), Vector2(32, -42), Vector2(40, 4)], INK, seat, s, -0.10)
	for side in 2:
		var o := side * 20.0
		_limb(l, seat + Vector2(4, -14), seat + Vector2(118.0 + o, -20), 27.0, 21.0, INK)
		_limb(l, seat + Vector2(118.0 + o, -20), seat + Vector2(126.0 + o * 1.7, 160), 19.0, 13.0, INK)
		_limb(l, seat + Vector2(126.0 + o * 1.7, 164), seat + Vector2(164.0 + o * 1.7, 168), 12.0, 9.0, INK)
	_limb(l, seat + Vector2(-20, -158), seat + Vector2(24, -86), 19.0, 15.0, INK)
	_limb(l, seat + Vector2(24, -86), seat + Vector2(92, -46), 14.0, 9.0, INK)
	var nod := lerpf(-0.24, -0.02, rest)       # his face to the sun, and then a little lower
	var neck := seat + Vector2(-30, -178.0 - air * s)
	_cut(l, [Vector2(-16, 6), Vector2(-20, -22), Vector2(-6, -42), Vector2(12, -40), Vector2(20, -24), Vector2(28, -17), Vector2(21, -11), Vector2(24, -4), Vector2(20, 2), Vector2(26, 8), Vector2(18, 28), Vector2(8, 40), Vector2(0, 14)], INK, neck, s, nod)
	_cut(l, [Vector2(-36, -26), Vector2(-14, -38), Vector2(-10, -58), Vector2(6, -62), Vector2(16, -46), Vector2(18, -37), Vector2(42, -30), Vector2(38, -24), Vector2(4, -30)], INK, neck, s, nod)
	var smile := PackedVector2Array()
	for i in 7:
		smile.append(neck + (Vector2(11.0 + i * 2.0, 1.0 - 5.0 * absf(i / 6.0 - 0.35) + 2.0) * s).rotated(nod))
	l.draw_polyline(smile, GOLD, 2.6, true)
	l.draw_arc(neck + (Vector2(12, -18) * s).rotated(nod), 6.0, PI * 0.1, PI * 0.9, 8, GOLD, 2.4, true)
	_lantern(l, seat + Vector2(-122, -36), 1.4, INK, 1.0 - rest)
	# a bird comes, and finds nothing to be afraid of
	var come := _ease(since - 3.6, 1.8)
	if come > 0.0:
		var knee := seat + Vector2(134, -48)
		var p := (Vector2(1500, 120)).lerp(knee, come) + Vector2(0, -120.0 * sin(PI * come))
		_bird(l, p, 0.9, INK, 0.0 if come >= 1.0 else sin(t * 17.0), true)
	for k in 9:
		var f := fposmod(t * 0.07 + k * 0.618, 1.0)
		_cut(l, [Vector2(-8, 0), Vector2(0, -4), Vector2(8, 0), Vector2(0, 4)], LEAFY.lerp(INK, 0.4), Vector2(700.0 + k * 97.0 - f * 260.0 + sin(t + k) * 22.0, f * 740.0), 1.0, t + k)


func _bird(l: Leaf, at: Vector2, s: float, col: Color, flap: float, flip := false) -> void:
	_cut(l, [Vector2(-34, 6), Vector2(-14, -8), Vector2(8, -14), Vector2(20, -24), Vector2(32, -20), Vector2(42, -14), Vector2(31, -12), Vector2(22, 4), Vector2(0, 12)], col, at, s, 0.0, flip)
	if flap != 0.0:
		_cut(l, [Vector2(-10, -4), Vector2(-26, -4 - 46 * flap), Vector2(-6, -4 - 40 * flap), Vector2(12, -8)], col, at, s, 0.0, flip)


# ------------------------------------------------------------- the long way Home

func _held() -> Vector2:
	return Vector2(800, lerpf(500.0, 300.0, _ease(since - 0.6, 2.2)))


## Both arms under it, and up.
func _one_lifts(l: Leaf) -> void:
	_ground(l, FLOOR + 6.0, INK, 6.0)
	_cut(l, [Vector2(-300, 110), Vector2(-280, 40), Vector2(-200, 24), Vector2(-196, -10), Vector2(196, -10), Vector2(204, 24), Vector2(280, 40), Vector2(300, 110)], INK.lerp(BLUE, 0.45), Vector2(800, FLOOR - 60.0), 1.0, 0.0, false, false)
	var c := _held()
	var at := Vector2(800, FLOOR + 22.0)
	_cut(l, [Vector2(-104, 20), Vector2(-86, -90), Vector2(-62, -196), Vector2(-24, -226), Vector2(24, -226), Vector2(62, -196), Vector2(86, -90), Vector2(104, 20)], INK, at, 1.1)
	_cut(l, [Vector2(-24, 14), Vector2(-33, -22), Vector2(-16, -54), Vector2(16, -54), Vector2(33, -22), Vector2(24, 14)], INK, at + Vector2(0, -246), 1.1)
	for side in 2:
		var e := -1.0 if side == 0 else 1.0
		var hand := c + Vector2(e * 50.0, 46.0)
		var elbow := (at + Vector2(e * 60.0, -214)).lerp(hand, 0.5) + Vector2(e * 58.0, 18.0)
		_limb(l, at + Vector2(e * 50.0, -210), elbow, 23.0, 18.0, INK)
		_limb(l, elbow, hand, 17.0, 9.0, INK)
		for f in 4:
			_limb(l, hand, hand + Vector2(-e * (f * 7.0 - 4.0), -30.0 + f * 5.0), 5.4, 3.0, INK)


## The Sigil first, and five that turn when it turns.
func _path(f: float) -> Vector2:
	return Vector2(lerpf(-60.0, 1190.0, f), 170.0 + 380.0 * smoothstep(0.25, 1.0, f) - 150.0 * sin(PI * f) + sin(f * 9.0) * 34.0)


func _birds(l: Leaf) -> void:
	_shine(l, Vector2(1200, 590), 260.0, 0.6 * _ease(since - 5.0, 1.6))
	for k in 6:
		var f := clampf(since / 7.0, 0.0, 1.0) * 1.06 + 0.16 - (0.0 if k == 0 else 0.060 + 0.028 * ((k + 1) / 2))
		var here := 1.0 - smoothstep(0.88, 1.02, f)      # it takes them in, one after the other
		if f <= 0.0 or here <= 0.0:
			continue
		var off := Vector2(0, (0.0 if k == 0 else (24.0 + 22.0 * ((k + 1) / 2)) * (1.0 if k % 2 else -1.0)))
		var trail := PackedVector2Array()
		for i in 14:
			trail.append(_path(maxf(f - i * 0.012, 0.0)) + off)
		if trail[0].distance_to(trail[-1]) > 2.0:
			l.draw_polyline(trail, Color(GOLD, 0.35 * here), 5.0, true)
		var p := trail[0]
		var going := (_path(f + 0.01) - _path(f)).angle()
		_shine(l, p, 84.0 if k == 0 else 60.0, 0.9 * here)
		var flap := sin(t * 8.0 + k * 1.1)
		var big := 1.5 if k == 0 else 1.05
		for side in 2:
			var e := -1.0 if side == 0 else 1.0
			_cut(l, [Vector2(10, 0), Vector2(-2, e * 18), Vector2(-24 - 8 * flap, e * (38.0 + 10.0 * flap)), Vector2(-12, e * 12), Vector2(-20, 0)], Color(CORE, here), p, big, going, false, false)


func _down_the_mountain(l: Leaf) -> void:
	_cut(l, [Vector2(-20, 760), Vector2(-20, 380), Vector2(90, 402), Vector2(230, 470), Vector2(330, 540), Vector2(520, 604), Vector2(700, 668), Vector2(1000, 716), Vector2(1620, 722), Vector2(1620, 760)], INK.lerp(BLUE, 0.4), Vector2.ZERO, 1.0)
	for k in 6:
		_pine(l, Vector2(60.0 + k * 128.0, 430.0 + k * 58.0), 110.0 + 40.0 * absf(sin(k * 2.0)), INK.lerp(BLUE, 0.4))
	_ground(l, FLOOR + 6.0, INK, 9.0, 0.6)
	_wanderer(l, Vector2(lerpf(640.0, 1010.0, clampf(since / 7.0, 0.0, 1.0)), FLOOR + 20.0), 0.86, since * 4.4, INK)


## The inside of it: ribs like a nave, and what hangs where a heart should be.
func _in_the_chest(l: Leaf) -> void:
	var lit := _then(1, 0.6, 2.4)
	var air := breath(t * 0.9) * 0.022
	var c := Vector2(800, 380)
	for k in range(6, -1, -1):
		var f := k / 6.0
		var s := lerpf(1.42, 0.40, sqrt(f)) + air
		var col := INK.lerp(MIST, f * 0.85).lerp(GOLD, 0.34 * lit * f)
		for side in 2:
			var e := -1.0 if side == 0 else 1.0
			var rib := PackedVector2Array()
			for i in 26:
				var a := lerpf(0.98, -PI * 0.5, i / 25.0)
				rib.append(c + Vector2(e * cos(a) * 560.0, sin(a) * 430.0 + 40.0) * s)
			_band(l, rib, 30.0 * s, 15.0 * s, col)
		_cut(l, [Vector2(-44, -30), Vector2(0, 34), Vector2(44, -30), Vector2(20, -62), Vector2(-20, -62)], col, c + Vector2(0, -390) * s, s)
		if k == 3:
			var hang := c + Vector2(0, 6)
			if lit > 0.0:
				_heart(l, hang, 0.84 * lit + 0.2)
			else:
				_cut(l, [Vector2(0, -96), Vector2(38, -112), Vector2(78, -78), Vector2(86, -26), Vector2(54, 46), Vector2(0, 122), Vector2(-54, 46), Vector2(-86, -26), Vector2(-78, -78), Vector2(-38, -112)], BLUE.lerp(MIST, 0.4), hang, 0.9, 0.0, false, false)
			_limb(l, c + Vector2(0, -390) * s, hang + Vector2(0, -100), 6.0, 4.0, col)
	_ground(l, FLOOR - 10.0, INK, 7.0, 1.2)
	var in_f := _ease(since, 4.6) if step == 0 else 1.0
	var at := Vector2(800, lerpf(FLOOR + 60.0, FLOOR + 6.0, in_f))
	var s2 := lerpf(1.25, 0.74, in_f)
	_cut(l, [Vector2(-62, 20), Vector2(-54, -70), Vector2(-42, -146), Vector2(-18, -168), Vector2(18, -168), Vector2(42, -146), Vector2(54, -70), Vector2(62, 20)], INK, at, s2, sin(since * 5.0) * 0.02 * (1.0 - in_f))
	_cut(l, [Vector2(-22, 8), Vector2(-28, -22), Vector2(-14, -48), Vector2(14, -48), Vector2(28, -22), Vector2(22, 8)], INK, at + Vector2(0, -170) * s2, s2)
	var up := _then(1, 0.0, 0.8)
	for side in 2:
		var e := -1.0 if side == 0 else 1.0
		var hand := at + Vector2(e * lerpf(70.0, 52.0, up), lerpf(-150.0, -238.0, up)) * s2
		_limb(l, at + Vector2(e * 38.0, -146) * s2, hand, 15.0 * s2, 8.0 * s2, INK)
	var rise := _then(1, 0.1, 1.4)
	if rise < 1.0:      # the light you carry, and its five
		var p := (at + Vector2(0, -226) * s2).lerp(c, rise)
		_shine(l, p, 230.0, 0.8)
		_shine(l, p, 60.0, 1.0, CORE)
		for k in 5:
			var a := t * 1.1 + TAU * k / 5.0
			_shine(l, p + Vector2(cos(a) * 120.0, sin(a) * 44.0), 28.0, 0.95, CORE)


## All its eyes, one after the other; and they find the town.
func _looks_round(l: Leaf) -> void:
	var low := _ease(since - 5.0, 3.0)
	var air := breath(t * 0.9) * 6.0
	var col := BLUE.lerp(INK, 0.35)
	var head := Vector2(470, 400.0 + 46.0 * low - air)
	# neck, coming round from behind; the head laid towards the shoulder
	_limb(l, Vector2(-60, 780), Vector2(90, 560), 190.0, 150.0, col)
	_limb(l, Vector2(90, 560), head + Vector2(-120, 20), 150.0, 118.0, col)
	for k in 3:
		_cut(l, [Vector2(-8 - k * 14, -48 + k * 9), Vector2(-52 - k * 18, -74 + k * 9), Vector2(-108 - k * 14, -76 + k * 14), Vector2(-60 - k * 16, -56 + k * 12), Vector2(-26 - k * 14, -30 + k * 9)], col, head, 3.1, 0.10)
	_cut(l, [Vector2(-52, -24), Vector2(-26, -56), Vector2(18, -58), Vector2(62, -34), Vector2(116, -20), Vector2(140, -2), Vector2(134, 18), Vector2(84, 28), Vector2(20, 40), Vector2(-36, 36)], col, head, 3.1, 0.10)
	var line := PackedVector2Array()       # the mouth, and it is not a hard one
	for i in 13:
		var f := i / 12.0
		line.append(head + (Vector2(lerpf(50.0, 134.0, f), 12.0 + 7.0 * sin(PI * f) - 5.0 * f) * 3.1).rotated(0.10))
	l.draw_polyline(line, INK, 5.0, true)
	var eyes := [Vector3(16, -18, 1.0), Vector3(48, -14, 0.66), Vector3(-14, -20, 0.62), Vector3(32, -37, 0.52), Vector3(2, -41, 0.44)]
	for k in eyes.size():
		var e: Vector3 = eyes[k]
		var open := _ease(since - 0.7 - k * 0.55, 0.7) * (1.0 - 0.45 * low)
		if open > 0.02:
			_open_eye(l, head + (Vector2(e.x, e.y) * 3.1).rotated(0.10), 31.0 * e.z, open, 0.10)
	# the shoulder, and who lives on it
	_cut(l, [Vector2(820, 780), Vector2(880, 660), Vector2(1000, 580), Vector2(1140, 540), Vector2(1300, 534), Vector2(1460, 566), Vector2(1620, 640), Vector2(1620, 780)], INK, Vector2(0, -air * 0.6), 1.0)
	_town(l, Vector2(1220, 526.0 - air * 0.6), 1.55, INK)
	for k in 2:        # supper
		var from := Vector2([1155.0, 1292.0][k], 400.0 - air * 0.6)
		for i in 9:
			var f := fposmod(i / 9.0 + t * 0.06, 1.0)
			l.draw_circle(from + Vector2(sin(f * 7.0 + k + t * 0.4) * 16.0 * f + 30.0 * f, -190.0 * f), 7.0 + 16.0 * f, Color(MIST, 0.34 * (1.0 - f)), true, -1.0, true)
	_ground(l, FLOOR + 22.0, INK, 5.0)


## The colour goes through the grass like a wind.
func _remembers(l: Leaf) -> void:
	var front := lerpf(-200.0, 1900.0, _ease(since - 0.8, 5.4))
	for row in 4:          # a row is one piece: 200 blades cut one by one took longer than a frame
		var y := 610.0 + row * 44.0
		var old := MIST.lerp(INK, 0.25 + row * 0.25)
		var fresh := LEAFY.lerp(Color(0.10, 0.24, 0.07), row * 0.27)
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var idx := PackedInt32Array()
		for i in 33:           # the ground takes the colour too
			var x := W * i / 32.0
			var c := old.lerp(fresh, smoothstep(260.0, 0.0, x + row * 50.0 - front))
			pts.append(Vector2(x, y + sin(i * 0.7 + row * 2.0) * 9.0))
			pts.append(Vector2(x, H))
			cols.append(c)
			cols.append(c)
			if i > 0:
				var k := i * 2
				idx.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
		var blooms := []
		for i in 84:
			var x := W * (i + 0.5 * (row % 2)) / 83.0 + sin(i * 5.0 + row) * 8.0
			var k := smoothstep(260.0, 0.0, x + row * 50.0 - front)
			var gust := sin(t * 1.5 - x * 0.006 + row) * 13.0 + 34.0 * exp(-pow((x - front) / 150.0, 2.0))
			var tall := (30.0 + row * 13.0) * (0.75 + 0.5 * absf(sin(i * 2.3 + row))) * (0.82 + 0.34 * k)
			var foot := Vector2(x, y + 12.0)
			var c := old.lerp(fresh, k)
			var n := pts.size()
			pts.append_array([foot + Vector2(-5, 0), foot + Vector2(5, 0), foot + Vector2(gust * 0.4 - 3.0, -tall * 0.6), foot + Vector2(gust * 0.4 + 3.0, -tall * 0.55), foot + Vector2(gust, -tall)])
			for q in 5:
				cols.append(c)
			idx.append_array([n, n + 1, n + 2, n + 1, n + 3, n + 2, n + 2, n + 3, n + 4])
			if i % 9 == row * 2 and k > 0.6:
				blooms.append([foot + Vector2(gust, -tall - 4.0), (5.0 + row) * smoothstep(0.6, 1.0, k), CORE if i % 2 else APPLE])
		RenderingServer.canvas_item_add_triangle_array(l.get_canvas_item(), idx, pts, cols)
		for f: Array in blooms:
			l.draw_circle(f[0], f[1], f[2], true, -1.0, true)
	for k in 24:
		var p := Vector2(front - 40.0 - fposmod(k * 83.0, 420.0), 580.0 - fposmod(k * 61.0 + t * 30.0, 220.0))
		_shine(l, p, 13.0, 0.8 * (1.0 - _ease(since - 6.0, 1.5)), CORE)


# -------------------------------------------------------- those who sleep at the Shrine

## A roof on four posts, a row of beds, a candle to each. Who lies there and who sits up is LongSleep's to say.
func _at_the_shrine(l: Leaf) -> void:
	var dark := INK.lerp(BLUE, 0.85)
	_poly(l, PackedVector2Array([Vector2(150, 236), Vector2(420, 150), Vector2(800, 84), Vector2(1180, 150), Vector2(1450, 236), Vector2(1450, 262), Vector2(150, 262)]), dark)
	for x: float in [236.0, 1364.0]:
		_limb(l, Vector2(x, 250), Vector2(x, 740), 19.0, 23.0, dark)
		var e := 1.0 if x < 800.0 else -1.0
		_cut(l, [Vector2(0, -20), Vector2(150, -20), Vector2(96, 14), Vector2(44, 58), Vector2(14, 130), Vector2(0, 150)], dark, Vector2(x, 270), 1.0, 0.0, e < 0.0)
	for k in 9:        # the tooth of the eaves, and the five crowns over them
		_cut(l, [Vector2(-30, 0), Vector2(30, 0), Vector2(0, 30)], dark, Vector2(330.0 + k * 117.0, 258), 1.0, 0.0, false, false)
	for k in 5:
		_crown(l, k, Vector2(560.0 + k * 120.0, 224.0 - 22.0 * (1.0 - absf(k - 2.0) * 0.5)), 0.62, 0.0, MIST.lerp(GOLD, 0.3))
	_ground(l, FLOOR + 6.0, INK, 5.0)
	var n := clampi(lying, 1, 4)
	var alone := ending == "dawn" and lying <= 1
	if ending == "home":       # it bends down to them
		var down := _ease(since - 0.2, 2.6)
		var head := Vector2(390.0, lerpf(-260.0, 250.0, down))
		_limb(l, head + Vector2(-420, -420), head + Vector2(-60, -10), 120.0, 92.0, INK)
		_cut(l, [Vector2(-52, -24), Vector2(-26, -56), Vector2(18, -58), Vector2(62, -34), Vector2(116, -20), Vector2(140, -2), Vector2(134, 18), Vector2(84, 28), Vector2(20, 40), Vector2(-36, 36)], INK, head, 2.0, 0.42)
		_open_eye(l, head + (Vector2(22, -16) * 2.0).rotated(0.42), 20.0, 0.75, 0.42)
	for i in n:
		var at := Vector2(800.0 + (i - (n - 1) * 0.5) * 286.0, FLOOR + 4.0)
		var first := i == 0 and ending == "dawn"      # the one the Beacon was hungry for
		var wake := 0.0 if first else _ease(since - (3.6 if ending == "home" else 1.2) - i * 0.55, 1.8) if step == 0 else 1.0
		var out := 0.0
		if first:
			out = _ease(since - 1.8, 1.2) if alone else _then(1, 1.0, 1.2)
		_sleeper_bed(l, at, wake, 1.0 - out, i)
		if ending == "home":
			var f := _ease(since - 2.2 - i * 0.55, 1.8)
			if f > 0.0 and f < 1.0:
				var p := Vector2(600, 330).lerp(at + Vector2(-60, -120), f) + Vector2(0, -60.0 * sin(PI * f))
				_shine(l, p, 80.0, 1.0)
				_shine(l, p, 26.0, 1.0, CORE)


func _sleeper_bed(l: Leaf, at: Vector2, wake: float, candle: float, i: int) -> void:
	_cut(l, [Vector2(-112, 0), Vector2(-112, -62), Vector2(-100, -62), Vector2(-98, -44), Vector2(100, -44), Vector2(102, -52), Vector2(112, -52), Vector2(112, 0)], INK, at, 1.0, 0.0, false, false)
	_cut(l, [Vector2(-30, -40), Vector2(-16, -70), Vector2(30, -76), Vector2(66, -84), Vector2(98, -70), Vector2(104, -40)], INK, at, 1.0)        # knees under a blanket
	var hip := at + Vector2(-14, -56)
	var up := Vector2.from_angle(lerpf(PI + 0.06, PI * 1.5 - 0.14, wake))
	var air := breath(t * 1.1 + i) * 2.0
	_limb(l, hip, hip + up * 58.0, 21.0, 19.0 + air, INK)
	var head := hip + up * 86.0
	l.draw_circle(head, 18.0, INK, true, -1.0, true)
	_limb(l, head, head + up.rotated(1.9) * 21.0, 9.0, 3.0, INK)      # the nose tells which way they look
	if wake > 0.1:
		_limb(l, hip + up * 48.0, hip + Vector2(38, -26.0 - 26.0 * wake), 9.0, 6.0, INK)
	var stand := at + Vector2(-140, 0)
	_limb(l, stand, stand + Vector2(0, -98), 6.0, 5.0, INK)
	_limb(l, stand + Vector2(-13, -100), stand + Vector2(13, -100), 4.0, 4.0, INK)
	_limb(l, stand + Vector2(0, -100), stand + Vector2(0, -122), 5.5, 5.0, MIST)
	if candle > 0.02:
		_shine(l, stand + Vector2(0, -140), 92.0, 0.75 * candle)
		_flame(l, stand + Vector2(0, -124), 34.0 * candle, 0.0, i * 1.7)
	else:
		for k in 7:
			var f := fposmod(k / 7.0 + t * 0.10, 1.0)
			l.draw_circle(stand + Vector2(sin(f * 8.0 + t * 0.5) * 11.0 * f, -128.0 - 130.0 * f), 3.0 + 6.0 * f, Color(PALE, 0.5 * (1.0 - f)), true, -1.0, true)

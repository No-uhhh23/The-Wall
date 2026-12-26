class_name VisionPlay
extends ShadowPlay
## What the light remembers: the pictures of the visions beyond the Wall, cut from the same paper as
## the prologue's (ShadowPlay), but with the Beacon's crystal behind the sheet instead of a lamp.
## Deep blue, and pale gold only where the light itself is. Never a white screen.
##
##   await play.show_scene(VisionPlay.CROWNS)
##   play.beat(1)          # the next thing in the same picture happens
##
## Told by StoryVision; every picture can stand still for as long as its words need.

enum { CROWNS = 20, BLADE, FLOOD, PASS, EYES, SNOW, WALKS }

const INK := Color(0.030, 0.034, 0.046)
const BLUE := Color(0.20, 0.21, 0.24)
const MIST := Color(0.41, 0.42, 0.45)
const PALE := Color(0.64, 0.65, 0.67)
const GOLD := Color(1.0, 0.80, 0.42)
const CORE := Color(1.0, 0.95, 0.70)
const SNOWY := Color(0.93, 0.94, 0.95)
const FLOOR := 726.0           # the words stand under this

var step := 0                  # how far into the picture the words are
var since := 0.0               # seconds into this step
var _glow: Texture2D
var _dice := RandomNumberGenerator.new()


func _ready() -> void:
	super()
	_sheet.set_shader_parameter("crystal", 1.0)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.4, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	_glow = tex


func show_scene(i: int, quick := false) -> void:
	if picture >= 0:
		await _lamp(1.0, 0.2 if quick else 0.6)
	picture = i
	t = 0.0
	beat(0)
	_redraw()
	await _lamp(0.0, 0.3 if quick else 1.0)


func beat(n: int) -> void:
	step = n
	since = 0.0


func _process(delta: float) -> void:
	since += delta
	super(delta)


## How far something is that starts `wait` seconds into step `n`, and stays done in the steps after it.
func _then(n: int, wait: float, over: float) -> float:
	return 0.0 if step < n else 1.0 if step > n else _ease(since - wait, over)


func _lamp_at() -> Vector2:
	match picture:
		CROWNS: return Vector2(0.50, 0.50)
		BLADE: return Vector2(0.50, 0.66)
		FLOOD: return Vector2(0.60, 0.20)
		PASS: return Vector2(0.50, 0.24)
		EYES: return Vector2(0.46, 0.40)
		SNOW: return Vector2(0.42, 0.34)
		WALKS: return Vector2(lerpf(0.55, 0.92, _then(1, 0.0, 4.0)), 0.40)
	return Vector2(0.5, 0.4)


# ------------------------------------------------------------------ cutting tools

func _shine(l: Leaf, at: Vector2, r: float, strong := 1.0, col := GOLD) -> void:
	l.draw_texture_rect(_glow, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col, clampf(strong, 0.0, 1.0)))


func _ground(l: Leaf, y: float, col: Color, wave := 8.0, off := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 41:
		var x := W * i / 40.0
		pts.append(Vector2(x, y + sin(x * 0.0061 + off) * wave + sin(x * 0.017 + off * 2.0) * wave * 0.4))
	pts.append(Vector2(W, H + 10))
	pts.append(Vector2(0, H + 10))
	_poly(l, pts, col)


func _snowfall(l: Leaf, n: int, col: Color, slant := 26.0) -> void:
	for k in n:
		var fall := fposmod(t * (0.055 + 0.035 * absf(sin(k * 3.3))) + k * 0.618, 1.0)
		var x := fposmod(k * 211.7 + fall * slant * 6.0 + sin(t * 0.7 + k) * 14.0, W)
		l.draw_circle(Vector2(x, fall * 800.0 - 20.0), 2.0 + 2.6 * absf(sin(k * 1.9)), col)


## The heart: a cut crystal with a fire in it. `split` 0 whole, 1 in two.
func _heart(l: Leaf, c: Vector2, s: float, split := 0.0) -> void:
	var beat_now := pow(maxf(sin(t * 2.4), 0.0), 6.0) + 0.6 * pow(maxf(sin(t * 2.4 - 0.75), 0.0), 8.0)
	s *= 1.0 + beat_now * 0.035
	_shine(l, c, 430.0 * s, 0.62 + 0.25 * beat_now)
	_shine(l, c, 210.0 * s, 0.9)
	for k in 5:
		var over := (k - 2) * 0.17
		_flame(l, c + Vector2((k - 2) * 25.0, -36.0) * s, (150.0 + 42.0 * sin(k * 2.2 + 1.0)) * s, over, k * 1.31)
	var crack := [Vector2(0, -96), Vector2(-13, -52), Vector2(10, -14), Vector2(-9, 34), Vector2(6, 74), Vector2(0, 122)]
	for side in 2:
		var e := -1.0 if side == 0 else 1.0
		var o := c + Vector2(e * split * 22.0, split * 7.0) * s
		var turn := e * split * 0.09
		var outer := [Vector2(0, -96), Vector2(e * 38, -112), Vector2(e * 78, -78), Vector2(e * 86, -26), Vector2(e * 54, 46), Vector2(0, 122)]
		var half := outer.duplicate()
		for i in range(crack.size() - 2, 0, -1):
			half.append(crack[i])
		_cut(l, half, Color(1.0, 0.86, 0.52), o, s, turn, false, false)
		_cut(l, [Vector2(e * 38, -112), Vector2(e * 78, -78), Vector2(e * 86, -26), Vector2(e * 40, -44)], Color(1.0, 0.74, 0.34), o, s, turn, false, false)
		_cut(l, [Vector2(e * 86, -26), Vector2(e * 54, 46), Vector2(0, 122), Vector2(e * 40, -44)], Color(0.93, 0.62, 0.26), o, s, turn, false, false)
		_cut(l, [Vector2(e * 6, -80), Vector2(e * 38, -112), Vector2(e * 40, -44), Vector2(e * 14, 20)], CORE, o, s, turn, false, false)


## The marks of the five crowns, each cut its own way: dusk, thorn, frost, mere, wyrm.
func _crown(l: Leaf, which: int, at: Vector2, s: float, turn: float, col: Color) -> void:
	_cut(l, [Vector2(-34, 4), Vector2(-36, -12), Vector2(36, -12), Vector2(34, 4)], col, at, s, turn, false, false)
	match which:
		0:      # a moon lying on its back
			var pts := []
			for i in 13:
				var a := PI * i / 12.0
				pts.append(Vector2(cos(a) * 40.0, -34.0 + sin(a) * 28.0))
			for i in range(11, 0, -1):
				var a := PI * i / 12.0
				pts.append(Vector2(cos(a) * 34.0, -42.0 + sin(a) * 22.0))
			_cut(l, pts, col, at, s, turn, false, false)
			_cut(l, [Vector2(-5, -40), Vector2(0, -62), Vector2(5, -40), Vector2(0, -30)], col, at, s, turn, false, false)
		1:      # grown, not made
			for k in 5:
				var a := (k - 2) * 0.42
				var foot := Vector2((k - 2) * 14.0, -10)
				var top := foot + Vector2(sin(a), -cos(a)) * (56.0 - absf(k - 2.0) * 9.0)
				_cut(l, [foot + Vector2(-4, 0), foot.lerp(top, 0.5) + Vector2(-5, 0), top, foot.lerp(top, 0.5) + Vector2(3, 3), foot + Vector2(5, 0)], col, at, s, turn, false, false)
				var barb := foot.lerp(top, 0.55)
				_cut(l, [barb, barb + Vector2(17.0 if k % 2 else -17.0, -10), barb + Vector2(0, 8)], col, at, s, turn, false, false)
		2:      # ice
			for k in 7:
				var x := (k - 3) * 10.5
				var h := [30, 46, 38, 70, 40, 50, 28][k] as float
				_cut(l, [Vector2(x - 6, -8), Vector2(x - 3, -h * 0.7), Vector2(x, -h - 8), Vector2(x + 4, -h * 0.6), Vector2(x + 6, -8)], col, at, s, turn, false, false)
		3:      # three waves
			for k in 3:
				var x := (k - 1) * 23.0
				_cut(l, [Vector2(x - 13, -8), Vector2(x - 11, -34), Vector2(x + 2, -52), Vector2(x + 15, -44), Vector2(x + 14, -34), Vector2(x + 5, -36), Vector2(x + 6, -24), Vector2(x + 13, -8)], col, at, s, turn)
		4:      # horns
			for side in 2:
				var e := -1.0 if side == 0 else 1.0
				_cut(l, [Vector2(e * 12, -8), Vector2(e * 30, -32), Vector2(e * 32, -58), Vector2(e * 14, -82), Vector2(e * 46, -62), Vector2(e * 50, -32), Vector2(e * 34, -6)], col, at, s, turn)
			_cut(l, [Vector2(-9, -8), Vector2(0, -38), Vector2(9, -8)], col, at, s, turn, false, false)


## One of the five, from the side: a long robe, a hand held out. Looks to the right unless `flip`.
func _crowned(l: Leaf, which: int, at: Vector2, s: float, col: Color, flip: bool, lift: float) -> void:
	var e := -1.0 if flip else 1.0
	var bow := sin(t * 0.9 + which * 1.7) * 0.012
	_cut(l, [Vector2(-92, 10), Vector2(-74, -120), Vector2(-58, -236), Vector2(-30, -292), Vector2(6, -300), Vector2(34, -276), Vector2(40, -214), Vector2(44, -110), Vector2(74, 10)], col, at, s, 0.05 * e + bow, flip)
	_cut(l, [Vector2(-96, 12), Vector2(-150, 16), Vector2(-108, -30), Vector2(-70, -84), Vector2(-30, 8)], col, at, s, 0.0, flip)       # the train
	var head := at + Vector2(8.0 * e, -326.0) * s
	_cut(l, [Vector2(-22, 34), Vector2(-31, 2), Vector2(-24, -28), Vector2(2, -38), Vector2(24, -26), Vector2(29, -8), Vector2(39, 4), Vector2(29, 9), Vector2(28, 22), Vector2(12, 32), Vector2(12, 46)], col, head, s, 0.04 * e + bow, flip)
	_crown(l, which, head + Vector2(-1.0 * e, -26.0) * s, s * 0.86, -0.10 * e + bow, col)
	var hand := at + Vector2(e * lerpf(70.0, 176.0, lift), lerpf(-150.0, -262.0, lift) + sin(t * 1.3 + which) * 3.0) * s
	var elbow := at + Vector2(e * lerpf(48.0, 92.0, lift), lerpf(-188.0, -204.0, lift)) * s
	_limb(l, at + Vector2(14.0 * e, -266) * s, elbow, 25.0 * s, 20.0 * s, col)
	_limb(l, elbow, hand, 19.0 * s, 9.0 * s, col)
	_cut(l, [elbow, elbow.lerp(hand, 0.75), elbow.lerp(hand, 0.6) + Vector2(-4 * e, 62) * s, elbow + Vector2(-16 * e, 54) * s], col)   # the sleeve
	for f in 4:
		_limb(l, hand, hand + Vector2((25.0 - f * 2.0) * e, -13.0 + f * 7.5) * s, 4.6 * s, 2.4 * s, col)


## The fifth, across the fire from you: seen from the front, both hands round the light.
func _facing(l: Leaf, at: Vector2, s: float, col: Color, lift: float) -> void:
	_cut(l, [Vector2(-98, 170), Vector2(-78, -60), Vector2(-66, -210), Vector2(-34, -262), Vector2(34, -262), Vector2(66, -210), Vector2(78, -60), Vector2(98, 170)], col, at, s)
	_cut(l, [Vector2(-20, 34), Vector2(-28, 4), Vector2(-27, -20), Vector2(-14, -38), Vector2(14, -38), Vector2(27, -20), Vector2(28, 4), Vector2(20, 34), Vector2(0, 46)], col, at + Vector2(0, -292) * s, s)
	_crown(l, 2, at + Vector2(0, -320) * s, s * 0.9, 0.0, col)
	for side in 2:
		var e := -1.0 if side == 0 else 1.0
		var elbow := at + Vector2(e * lerpf(86.0, 142.0, lift), -140.0) * s
		var hand := at + Vector2(e * lerpf(60.0, 118.0, lift), lerpf(-60.0, -228.0, lift)) * s
		_limb(l, at + Vector2(e * 52.0, -226) * s, elbow, 24.0 * s, 22.0 * s, col)
		_limb(l, elbow, hand, 21.0 * s, 9.0 * s, col)
		for f in 4:
			_limb(l, hand, hand + Vector2(-e * (f * 5.0 - 2.0), -24.0 + f * 2.0) * s, 4.4 * s, 2.2 * s, col)


## What sleeps in the Wall, and the one that did not: a back like a range of hills, a long heavy head.
## `up` 0 lying down, 1 on its feet; `walk` in radians; `crag` how much stone has grown on it.
## `fade` turns the flesh to light and leaves the bones.
func _beast(l: Leaf, at: Vector2, s: float, col: Color, up: float, walk: float, crag: float, flip := false, fade := 0.0, bones := Color(0, 0, 0, 0)) -> void:
	var e := -1.0 if flip else 1.0
	var h := lerpf(64.0, 214.0, up)
	var air := breath(t * 1.3 + at.x) * lerpf(9.0, 5.0, up)
	var going := walk != 0.0
	h += absf(sin(walk)) * 7.0 if going else 0.0
	var flesh := col.lerp(Color(1.0, 0.90, 0.66), fade)
	var put := func(p: Vector2) -> Vector2: return at + Vector2(p.x * e, p.y) * s
	if fade < 1.0:
		# the legs away from us first, a shade paler
		var back := flesh.lerp(PALE, 0.22)
		for k in 4:
			var near := k >= 2
			var fore := k % 2 == 1
			var hip := Vector2((178.0 if fore else -176.0) + (26.0 if near else -10.0), -h + 4.0)
			var a := sin(walk + (PI if (k == 1 or k == 2) else 0.0) + (0.5 if fore else 0.0)) if going else 0.0
			var lift := maxf(cos(walk + (PI if (k == 1 or k == 2) else 0.0) + (0.5 if fore else 0.0)), 0.0) if going else 0.0
			var foot := Vector2(hip.x + lerpf(118.0 if fore else 92.0, 0.0, up) + a * 62.0, -14.0 - lift * 26.0)
			var knee := hip.lerp(foot, 0.52) + Vector2((-26.0 if fore else 30.0) * up, lerpf(-34.0 if not fore else -10.0, 0.0, up) - lift * 10.0)
			var c := flesh if near else back
			_limb(l, put.call(hip), put.call(knee), 50.0 * s, 31.0 * s, c)
			_limb(l, put.call(knee), put.call(foot), 31.0 * s, 25.0 * s, c)
			_limb(l, put.call(foot + Vector2(-8, 2)), put.call(foot + Vector2(34, 5)), 19.0 * s, 13.0 * s, c)
			for toe in 3:
				_limb(l, put.call(foot + Vector2(24 + toe * 9, 2 + toe)), put.call(foot + Vector2(44 + toe * 8, 11)), 8.0 * s, 3.0 * s, c)
		# the tail, laid along the ground or carried
		var last := Vector2(-236, -h - 30)
		for k in 7:
			var f := (k + 1) / 7.0
			var next := Vector2(-236.0 - 250.0 * f, lerpf(-h - 30.0, lerpf(-10.0, -96.0, up), sqrt(f)) + sin(t * 0.8 + k * 0.7) * 6.0 * up)
			_limb(l, put.call(last), put.call(next), lerpf(50.0, 4.0, f - 0.14) * s, lerpf(50.0, 4.0, f) * s, flesh)
			last = next
		_cut(l, [Vector2(-262, -4), Vector2(-240, -74), Vector2(-168, -116 - air), Vector2(-70, -112 - air), Vector2(20, -120 - air), Vector2(112, -160 - air), Vector2(188, -152 - air), Vector2(246, -92), Vector2(252, -26),
				Vector2(204, 36), Vector2(96, 44), Vector2(-20, 40), Vector2(-130, 46), Vector2(-226, 40)], flesh, at + Vector2(0, -h) * s, s, 0.0, flip)
	# neck and head
	var nod := sin(t * 0.7) * 5.0 + (sin(walk) * 8.0 if going else 0.0)
	var neck := Vector2(214, -h - 74)
	var head := Vector2(lerpf(414.0, 428.0, up), lerpf(-54.0, -h - 168.0, up) + nod * up)
	if fade < 1.0:
		var mid := neck.lerp(head, 0.5) + Vector2(0, lerpf(-34.0, 12.0, up))
		_limb(l, put.call(neck), put.call(mid), 74.0 * s, 53.0 * s, flesh)
		_limb(l, put.call(mid), put.call(head), 53.0 * s, 42.0 * s, flesh)
		_cut(l, [Vector2(-52, -24), Vector2(-26, -56), Vector2(18, -58), Vector2(62, -34), Vector2(116, -20), Vector2(140, -2), Vector2(134, 18), Vector2(84, 28), Vector2(20, 40), Vector2(-36, 36)], flesh, put.call(head), s, lerpf(0.0, 0.10, up) * e, flip)
		for k in 3:      # horns laid back along the neck
			_cut(l, [Vector2(-8 - k * 14, -48 + k * 9), Vector2(-52 - k * 18, -74 + k * 9), Vector2(-108 - k * 14, -76 + k * 14), Vector2(-60 - k * 16, -56 + k * 12), Vector2(-26 - k * 14, -30 + k * 9)], flesh, put.call(head), s, 0.0, flip)
	# the ridge of crags it wears
	if fade < 0.98:
		var spine := [Vector2(-236, -68), Vector2(-176, -112), Vector2(-112, -114), Vector2(-46, -112), Vector2(20, -118), Vector2(76, -140), Vector2(130, -158), Vector2(186, -150), Vector2(238, -112)]
		for k in spine.size():
			var q := (spine[k] as Vector2) + Vector2(0, -h - air * 0.8)
			var hi := (26.0 + 30.0 * absf(sin(k * 2.3 + 0.6))) * (0.55 + 1.25 * crag)
			var w := 20.0 + 26.0 * crag
			_cut(l, [q + Vector2(-w, 26), q + Vector2(-w * 0.5, -hi * 0.5), q + Vector2(-w * 0.22, -hi * 0.55), q + Vector2(2, -hi), q + Vector2(w * 0.4, -hi * 0.42), q + Vector2(w, 28)], flesh, at, s, 0.0, flip, false)
	if bones.a > 0.0:
		_ribs(l, at + Vector2(-20.0 * e, 0), s, bones, e)


## What is left of it: the ribs, standing in the snow.
func _ribs(l: Leaf, at: Vector2, s: float, col: Color, e := 1.0) -> void:
	for side in 2:
		var tone := col.lerp(MIST, 0.55) if side == 0 else col
		for k in 8:
			var x := -204.0 + k * 58.0 + (20.0 if side == 0 else 0.0)
			var tall := (196.0 + 104.0 * sin(PI * (k + 0.9) / 8.6)) * s * (0.93 if side == 0 else 1.0)
			var lean := lerpf(104.0, -58.0, k / 7.0) + (22.0 if side == 0 else -16.0)
			var last := at + Vector2(x * e * s, 14)
			for i in 9:
				var f := (i + 1) / 9.0
				var next := at + Vector2((x - 26.0 * sin(f * PI) * signf(lean) + lean * f * f) * e * s, 14.0 - tall * sin(f * PI * 0.5))
				_limb(l, last, next, lerpf(12.0, 2.0, f - 0.11) * s, lerpf(12.0, 2.0, f) * s, tone)
				last = next
	# the skull: horns, a long jaw let down
	var skull := at + Vector2(400.0 * e, -36) * s
	_cut(l, [Vector2(-62, 4), Vector2(-50, -40), Vector2(-14, -58), Vector2(34, -48), Vector2(84, -26), Vector2(150, -14), Vector2(168, 4), Vector2(120, 8), Vector2(60, 10), Vector2(-6, 18)], col, skull, s, 0.10 * e, e < 0.0)
	_cut(l, [Vector2(-40, 20), Vector2(-4, 30), Vector2(64, 30), Vector2(136, 36), Vector2(130, 50), Vector2(40, 54), Vector2(-46, 52)], col, skull, s, 0.0, e < 0.0)
	for k in 3:
		_cut(l, [Vector2(-22 - k * 14, -46 + k * 9), Vector2(-62 - k * 18, -84 + k * 9), Vector2(-122 - k * 14, -92 + k * 16), Vector2(-72 - k * 16, -60 + k * 12), Vector2(-36 - k * 14, -28 + k * 9)], col, skull, s, 0.0, e < 0.0)


## A Warden with a lantern on a staff. `kneel` 0 to 1.
func _warden(l: Leaf, at: Vector2, s: float, col: Color, flip: bool, kneel: float, n: int) -> void:
	var e := -1.0 if flip else 1.0
	var sway := sin(t * 1.1 + n * 0.9) * 0.02
	var low := lerpf(1.0, 0.66, kneel)
	_cut(l, [Vector2(-30, 4), Vector2(-24, -52 * low), Vector2(-16, -96 * low), Vector2(4, -106 * low), Vector2(18, -92 * low), Vector2(20, -50 * low), Vector2(26 + 14 * kneel, 4)], col, at, s, sway, flip)
	_cut(l, [Vector2(-15, 8), Vector2(-17, -12), Vector2(-6, -27), Vector2(8, -25), Vector2(17, -10), Vector2(12, 4), Vector2(4, 12)], col, at + Vector2(2.0 * e, -108.0 * low) * s, s, (0.22 * kneel - 0.10) * e + sway, flip)
	var top := at + Vector2(38.0 * e, -158.0 * lerpf(1.0, 0.84, kneel)) * s
	_limb(l, at + Vector2(6.0 * e, -84.0 * low) * s, at + Vector2(37.0 * e, -80.0 * low) * s, 7.0 * s, 4.5 * s, col)
	_limb(l, at + Vector2(37.0 * e, 4) * s, top, 2.6 * s, 2.4 * s, col)
	_limb(l, top, top + Vector2(17.0 * e, -3) * s, 2.4 * s, 2.0 * s, col)


func _lantern_of(at: Vector2, s: float, flip: bool, kneel: float) -> Vector2:
	return at + Vector2(55.0 * (-1.0 if flip else 1.0), -158.0 * lerpf(1.0, 0.84, kneel) + 14.0) * s


# --------------------------------------------------------------------- the pictures

func _draw_far(l: Leaf) -> void:
	match picture:
		CROWNS:
			_ridge(l, 610, 210, 3.3, 0, PALE)
			for k in 7:       # the hall they stand in: pillars, a long way up
				var x := 130.0 + k * 223.0
				_poly(l, PackedVector2Array([Vector2(x - 26, 760), Vector2(x - 19, 120), Vector2(x - 60, 40), Vector2(x - 74, -10), Vector2(x + 74, -10), Vector2(x + 60, 40), Vector2(x + 19, 120), Vector2(x + 26, 760)]), PALE.lerp(MIST, 0.45))
			_facing(l, Vector2(800, lerpf(900.0, 566.0, _then(1, 0.9, 2.0))), 1.02, MIST.lerp(BLUE, 0.45), _then(1, 2.0, 1.6))
		BLADE:
			_shatter_light(l)
		FLOOD:
			_ridge(l, 560, 190, 5.2, 0, PALE)
			_flood_mountain(l)
		PASS:
			_ridge(l, 520, 190, 2.7, 0, PALE)
			_snowfall(l, 50, SNOWY)
		EYES:
			_ridge(l, 330, 150, 1.1, 0, PALE)
		SNOW:
			_ridge(l, 520, 230, 0.7, 0, PALE)
			_ridge(l, 610, 150, 4.4, 0, MIST.lerp(PALE, 0.5), 0.7)
			_beast(l, Vector2(1270, 668), 0.74, MIST.lerp(BLUE, 0.35), 0.0, 0.0, 0.0, true)
		WALKS:
			_ridge(l, 540, 230, 0.7, 0, PALE)
			_ridge(l, 630, 130, 4.4, 0, MIST.lerp(PALE, 0.5), 0.7)
			_beast(l, Vector2(330, 676), 0.62, MIST.lerp(BLUE, 0.35), 0.0, 0.0, 1.0)     # the one that stayed


func _draw_light(l: Leaf) -> void:
	match picture:
		CROWNS:
			var c := Vector2(800, 478)
			_heart(l, c, 0.80 + 0.06 * _then(1, 0.0, 2.0))
			_reach(l, c)
		BLADE:
			var hit := _ease(since - 1.35, 0.12)
			_heart(l, Vector2(800, 610), 1.05, hit)
		FLOOD:
			_flood(l)
		SNOW:
			_ash(l, 1.0 - _then(1, 0.0, 2.0))
		WALKS:
			var on := _then(1, 0.0, 3.0)
			_shine(l, Vector2(1540, 430), 900.0, 0.95 * on * (1.0 - 0.45 * _then(2, 0.0, 2.0)))
			_shine(l, Vector2(1560, 430), 380.0, on * (1.0 - 0.6 * _then(2, 0.0, 2.0)))


func _draw_near(l: Leaf) -> void:
	match picture:
		CROWNS:
			_five(l)
		BLADE:
			_hands(l)
		FLOOD:
			_forgetting(l)
		PASS:
			_lies_down(l)
		EYES:
			_closing(l)
		SNOW:
			_two(l)
		WALKS:
			_one_goes(l)


# 1. five crowns round a burning heart

## Before the crowns come, the light reaches for you: ribbons of it, out of the picture and to your hands.
func _reach(l: Leaf, c: Vector2) -> void:
	var gone := _then(1, 0.0, 1.2)
	if gone >= 1.0:
		return
	var to := Vector2(812, 604)
	for k in 9:
		var grow := _ease(t - 0.5 - k * 0.16, 2.6)
		var side := (k - 4) / 4.0
		var pts := PackedVector2Array()
		for i in 25:
			var f := i / 24.0 * grow
			var p := c.lerp(to + Vector2(side * 66.0, 0), f)
			p += Vector2(side * 300.0 * sin(PI * f), -46.0 * sin(PI * f) + sin(f * 9.0 - t * 2.2 + k) * 15.0 * sin(PI * f))
			pts.append(p)
		l.draw_polyline(pts, Color(GOLD, 0.8 * (1.0 - gone)), 5.0, true)
		l.draw_polyline(pts, Color(CORE, 1.0 - gone), 2.0, true)
		_shine(l, pts[-1], 30.0, 0.9 * (1.0 - gone))


func _five(l: Leaf) -> void:
	_ground(l, FLOOR + 8.0, INK, 5.0)
	# you, from behind, both hands held out to it
	var gone := _then(1, 0.0, 1.4)
	if gone < 1.0:
		var at := Vector2(812, 760.0 + gone * 320.0)
		_cut(l, [Vector2(-62, 20), Vector2(-54, -70), Vector2(-44, -146), Vector2(-20, -168), Vector2(20, -168), Vector2(44, -146), Vector2(54, -70), Vector2(62, 20)], INK, at, 1.0)
		_cut(l, [Vector2(-24, 8), Vector2(-30, -22), Vector2(-14, -48), Vector2(14, -48), Vector2(30, -22), Vector2(24, 8)], INK, at + Vector2(0, -166), 1.0)
		for side in 2:
			var e := -1.0 if side == 0 else 1.0
			var up := _ease(t - 1.6, 1.8)
			var elbow := at + Vector2(e * 70.0, lerpf(-84.0, -112.0, up))
			var hand := at + Vector2(e * lerpf(66.0, 82.0, up), lerpf(-30.0, -184.0, up))
			_limb(l, at + Vector2(e * 38.0, -140), elbow, 16.0, 12.0, INK)
			_limb(l, elbow, hand, 12.0, 7.0, INK)
			for f in 4:
				_limb(l, hand, hand + Vector2(e * (f * 6.0 - 7.0), -19.0 + absf(f - 1.5) * 3.0), 3.6, 2.0, INK)
	for k in 4:
		var a := _then(1, 0.1 + k * 0.28, 1.7)
		if a <= 0.0:
			continue
		var x: float = [215, 1385, 520, 1080][k]
		var s: float = [1.42, 1.42, 1.08, 1.08][k]
		_crowned(l, [0, 4, 1, 3][k], Vector2(x, lerpf(1420.0, 780.0 if k < 2 else 744.0, a)), s, INK if k < 2 else INK.lerp(BLUE, 0.35), k % 2 == 1, _then(1, 1.4 + k * 0.2, 1.6) * (0.62 if k < 2 else 0.95))


# 2. five hands on one blade, and what it does

func _shatter_light(l: Leaf) -> void:
	var c := Vector2(800, 600)
	var hit := _ease(since - 1.35, 0.10)
	if hit <= 0.0:
		return
	var cry := maxf(0.35, exp(-maxf(since - 1.4, 0.0) * 0.55))
	for k in 30:
		var a := TAU * k / 30.0 + sin(k * 5.1) * 0.10
		var wide := (0.018 + 0.030 * absf(sin(k * 2.7))) * (0.8 + 0.3 * sin(t * 23.0 + k * 1.9))
		var far := lerpf(90.0, 780.0 + 380.0 * absf(sin(k * 1.3)), _ease(since - 1.35, 0.45))
		var jag := sin(t * 31.0 + k * 4.0) * 0.012 * cry
		_poly(l, PackedVector2Array([c + Vector2.from_angle(a - wide) * 60.0, c + Vector2.from_angle(a - wide + jag) * far, c + Vector2.from_angle(a + wide + jag) * far, c + Vector2.from_angle(a + wide) * 60.0]), Color(1.0, 0.88, 0.56, 0.30 + 0.50 * cry))


func _hands(l: Leaf) -> void:
	_ground(l, FLOOR + 14.0, INK, 4.0)
	var lift := _ease(since, 1.1) * 34.0
	var fall := pow(clampf((since - 1.2) / 0.17, 0.0, 1.0), 2.0)
	var shake := Vector2(sin(t * 47.0), cos(t * 39.0)) * 5.0 * exp(-maxf(since - 1.37, 0.0) * 1.6) * (1.0 if since > 1.37 else 0.0)
	var y := lerpf(-lift, 78.0, fall)
	var o := Vector2(800, 330.0 + y) + shake
	# the blade, its fuller, the guard, a grip long enough for five
	_cut(l, [Vector2(-27, 0), Vector2(-24, 200), Vector2(0, 262), Vector2(24, 200), Vector2(27, 0)], INK, o, 1.0, 0.0, false, false)
	_cut(l, [Vector2(-4, 16), Vector2(-3, 168), Vector2(3, 168), Vector2(4, 16)], MIST, o, 1.0, 0.0, false, false)
	_cut(l, [Vector2(-118, -16), Vector2(-126, 6), Vector2(-104, 14), Vector2(-40, 8), Vector2(0, 20), Vector2(40, 8), Vector2(104, 14), Vector2(126, 6), Vector2(118, -16), Vector2(40, -14), Vector2(-40, -14)], INK, o, 1.0, 0.0, false, false)
	_limb(l, o + Vector2(0, -10), o + Vector2(0, -262), 13.0, 11.0, INK)
	l.draw_circle(o + Vector2(0, -276), 23.0, INK, true, -1.0, true)
	for k in 5:
		var flip := k % 2 == 1
		var e := 1.0 if flip else -1.0
		var grip := o + Vector2(0, -36.0 - k * 50.0)
		var from: Vector2 = [Vector2(-60, 560), Vector2(1660, 520), Vector2(-60, 210), Vector2(1660, 160), Vector2(330, -130)][k]
		if k == 4:
			e = -1.0
		_arm(l, k, from, grip, e)


## One arm in from the edge and a fist round the grip; a rim of light keeps the five apart.
func _arm(l: Leaf, which: int, from: Vector2, grip: Vector2, e: float) -> void:
	var wrist := grip + Vector2(e * 50.0, 8.0) if which < 4 else grip + Vector2(-42, -34)
	var dir := (from - wrist).normalized()
	var n := dir.orthogonal()
	var ink := INK if which in [0, 3] else INK.lerp(BLUE, 0.42)      # two near, three further in
	for ring in 2:
		var col := MIST if ring == 0 else ink
		var g := 3.0 if ring == 0 else 0.0
		_limb(l, from, wrist + dir * 150.0, 82.0 + g, 47.0 + g, col)
		_limb(l, wrist + dir * 170.0, wrist, 34.0 + g, 17.0 + g, col)
		var cuff := wrist + dir * 128.0
		match which:
			0:      # dusk: a wide plain sleeve
				_poly(l, PackedVector2Array([cuff + n * (62 + g), cuff + dir * 200.0 + n * (70 + g), cuff + dir * 200.0 - n * (70 + g), cuff - n * (62 + g)]), col)
			1:      # wyrm: scales
				for k in 5:
					var q := cuff + dir * (k * 34.0 - 26.0)
					_poly(l, PackedVector2Array([q + n * (30 + g), q - dir * 30.0 + n * (64 + g), q + dir * 26.0 + n * (52 + g), q + dir * 26.0 - n * (52 + g), q - dir * 30.0 - n * (64 + g), q - n * (30 + g)]), col)
			2:      # thorn: a briar wound round it
				for k in 6:
					var q := cuff + dir * (k * 30.0 - 60.0)
					var u := 1.0 if k % 2 == 0 else -1.0
					_poly(l, PackedVector2Array([q - dir * 9.0 + n * u * 26.0, q + n * u * (66 + g) - dir * 8.0, q + dir * 11.0 + n * u * 26.0]), col)
			3:      # mere: a cuff that breaks like a wave
				for k in 4:
					var q := cuff + n * (k - 1.5) * 32.0
					_poly(l, PackedVector2Array([q + n * 18.0 + dir * 40.0, q - dir * (26 + g) + n * 8.0, q - dir * 10.0 - n * 8.0, q - n * 18.0 + dir * 40.0]), col)
				_limb(l, cuff + dir * 34.0, cuff + dir * 150.0, 62.0 + g, 70.0 + g, col)
			4:      # frost: fur
				for k in 9:
					var q := cuff + n * (k - 4) * 14.0
					_poly(l, PackedVector2Array([q + n * 10.0 + dir * 30.0, q - dir * (18.0 + 12.0 * absf(sin(k * 2.1)) + g), q - n * 10.0 + dir * 30.0]), col)
				_limb(l, cuff + dir * 30.0, cuff + dir * 190.0, 60.0 + g, 72.0 + g, col)
		_cut(l, [Vector2(58, -10), Vector2(40, -27), Vector2(8, -31), Vector2(-14, -20), Vector2(-14, 20), Vector2(8, 27), Vector2(38, 25), Vector2(58, 10)], col, grip, 1.0 + g * 0.03, 0.0, e < 0.0)
	for f in 4:        # the fingers, closed over it
		var a := grip + Vector2(e * 24.0, -17.0 + f * 11.5)
		var b := grip + Vector2(-e * (19.0 - absf(f - 1.4) * 2.0), -16.0 + f * 11.5)
		_limb(l, a, b, 7.6, 7.2, PALE)
		_limb(l, a, b, 5.4, 5.0, ink)
	_limb(l, grip + Vector2(e * 24.0, -20), grip + Vector2(-e * 4.0, -27), 7.0, 5.0, ink)


# 3. the light runs down the mountain like stars

const PEAK := Vector2(960, 150)

func _flood_mountain(l: Leaf) -> void:
	_cut(l, [Vector2(0, 760), Vector2(150, 640), Vector2(300, 575), Vector2(420, 480), Vector2(560, 430), Vector2(660, 330), Vector2(760, 300), Vector2(860, 200), Vector2(910, 185), PEAK, Vector2(1000, 196), Vector2(1080, 250), Vector2(1160, 350),
			Vector2(1270, 400), Vector2(1380, 520), Vector2(1500, 570), Vector2(1610, 660), Vector2(1610, 760)], MIST, Vector2.ZERO, 1.0, 0.0, false, false)


## Where stream `k` is after `f` of its way: seven of them, parting as they fall.
func _stream(k: int, f: float) -> Vector2:
	var out := (k - 3.0) / 3.0
	var x := PEAK.x + out * 780.0 * pow(f, 1.25) - 130.0 * f + sin(f * 11.0 + k * 1.9) * 34.0 * f
	return Vector2(x, lerpf(PEAK.y + 16.0, 770.0 + 20.0 * sin(k * 2.0), pow(f, 0.86)) + sin(f * 17.0 + k) * 8.0)


func _flood(l: Leaf) -> void:
	_shine(l, PEAK + Vector2(0, 6), 420.0, 0.8)
	_shine(l, PEAK + Vector2(0, 6), 130.0, 1.0)
	var front := _ease(since - 0.3, 5.2)
	for k in 7:
		var bed := PackedVector2Array()
		for i in 23:
			bed.append(_stream(k, front * i / 22.0))
		l.draw_polyline(bed, Color(GOLD, 0.26), 22.0, true)
		l.draw_polyline(bed, Color(GOLD, 0.42), 2.6, true)
		for i in 38:
			var f := fposmod(i / 38.0 + t * (0.10 + 0.02 * sin(i * 3.0 + k)), 1.0)
			if f > front:
				continue
			var p := _stream(k, f) + Vector2(sin(i * 7.0 + k), cos(i * 5.0)) * 30.0 * f
			_shine(l, p, 13.0 + 21.0 * absf(sin(i * 2.2 + k)) * (0.65 + 0.35 * sin(t * 5.0 + i * 2.0)), 1.0, CORE)
		_shine(l, bed[-1], 60.0, 0.9)


## A pine that forgets it is one: the stem winds up, the boughs turn into something with fingers.
func _odd_pine(l: Leaf, at: Vector2, h: float, odd: float, k: int, col: Color) -> void:
	if odd <= 0.02:
		_pine(l, at, h, col)
		return
	var e := 1.0 if k % 2 == 0 else -1.0
	var last := at
	var ang := -PI * 0.5
	var n := 12
	for i in n:
		var f := (i + 1.0) / n
		ang += e * odd * (0.10 + 0.62 * f * f) + sin(t * 1.4 + i * 0.8 + k) * 0.02 * odd
		var next := last + Vector2.from_angle(ang) * h * 0.92 / n
		_limb(l, last, next, h * lerpf(0.034, 0.010, f - 0.08), h * lerpf(0.034, 0.010, f), col)
		if i > 1:
			var w := h * 0.25 * (1.0 - f) + h * 0.05
			for side in 2:
				var u := -1.0 if side == 0 else 1.0
				var out := Vector2.from_angle(ang + u * lerpf(1.95, 1.15, odd)) * w
				_poly(l, PackedVector2Array([last - Vector2.from_angle(ang) * h * 0.03, last + out, last + Vector2.from_angle(ang) * h * lerpf(0.075, 0.02, odd)]), col)
				if odd > 0.4:      # a finger more
					_poly(l, PackedVector2Array([last + out * 0.6, last + out * 0.8 + Vector2.from_angle(ang + u * 0.2) * w * 0.6 * odd, last + out * 0.8]), col)
		last = next


func _forgetting(l: Leaf) -> void:
	_ground(l, FLOOR - 6.0, INK, 16.0, 1.0)
	for k in 15:
		var x := 40.0 + k * 109.0 + sin(k * 4.4) * 26.0
		if absf(x - 520.0) < 80.0 or absf(x - 1130.0) < 95.0:
			continue
		var when := 3.1 + absf(x - 900.0) / 900.0 * 1.6
		_odd_pine(l, Vector2(x, FLOOR + 12.0), 150.0 + 74.0 * absf(sin(k * 2.9)), _ease(since - when, 2.6), k, INK)
	_stag(l, Vector2(520, FLOOR + 2.0), 1.0, _ease(since - 3.6, 2.6))
	# somebody's house, that leans over to look
	var lean := _ease(since - 3.4, 2.8)
	var skew := func(p: Vector2) -> Vector2: return Vector2(1130.0 + p.x - p.y * 0.36 * lean + sin(p.y * 0.05) * 9.0 * lean, FLOOR + 8.0 + p.y * (1.0 + 0.35 * lean))
	_poly(l, PackedVector2Array([skew.call(Vector2(-62, 0)), skew.call(Vector2(-62, -40)), skew.call(Vector2(-60, -74)), skew.call(Vector2(-84, -70)), skew.call(Vector2(-40, -112)), skew.call(Vector2(0, -140)), skew.call(Vector2(44, -112)), skew.call(Vector2(84, -70)), skew.call(Vector2(60, -74)), skew.call(Vector2(62, -40)), skew.call(Vector2(62, 0))]), INK)
	_poly(l, PackedVector2Array([skew.call(Vector2(26, -112)), skew.call(Vector2(26, -160)), skew.call(Vector2(44, -160)), skew.call(Vector2(44, -100))]), INK)
	var pane := GOLD if lean < 0.5 else CORE
	_poly(l, PackedVector2Array([skew.call(Vector2(-22, -34)), skew.call(Vector2(-22, -58)), skew.call(Vector2(4, -58)), skew.call(Vector2(4, -34))]), Color(pane, 0.9))


## It lifts its head to look at the light, and then its antlers do not stop.
func _stag(l: Leaf, at: Vector2, s: float, odd: float) -> void:
	for k in 4:
		var x := [-46, -34, 30, 42][k] as float
		_limb(l, at + Vector2(x, -70) * s, at + Vector2(x + (7 if k < 2 else -2), -34) * s, 7.5 * s, 4.4 * s, INK)
		_limb(l, at + Vector2(x + (7 if k < 2 else -2), -34) * s, at + Vector2(x + 1, 4) * s, 4.4 * s, 3.4 * s, INK)
	_cut(l, [Vector2(-60, -66), Vector2(-62, -92), Vector2(-40, -106), Vector2(4, -102), Vector2(40, -110), Vector2(56, -90), Vector2(46, -66), Vector2(8, -58), Vector2(-34, -60)], INK, at, s)
	var up := _ease(since - 1.4, 0.9)
	var head := at + Vector2(lerpf(86, 72, up), lerpf(-104, -154, up)) * s
	_limb(l, at + Vector2(44, -92) * s, head, 17.0 * s, 9.0 * s, INK)
	_cut(l, [Vector2(-14, -8), Vector2(2, -14), Vector2(24, -4), Vector2(40, 4), Vector2(38, 11), Vector2(16, 11), Vector2(-8, 10)], INK, head, s, lerpf(0.5, -0.12, up))
	for side in 2:
		var e := -1.0 if side == 0 else 1.0
		_antler(l, head + Vector2(-4, -10) * s, -PI * 0.5 + e * 0.42 - 0.15, (32.0 + 26.0 * odd) * s, 4.6 * s, 2 if odd < 0.05 else 4, e, odd)


func _antler(l: Leaf, from: Vector2, a: float, long: float, thick: float, deep: int, e: float, odd: float) -> void:
	var grown := 1.0 if deep > 2 or odd < 0.05 else maxf(odd, 0.55)
	var to := from + Vector2.from_angle(a) * long * grown
	_limb(l, from, to, thick, thick * 0.66, INK)
	if deep <= 0:
		return
	_antler(l, to, a + e * 0.42, long * 0.72, thick * 0.66, deep - 1, e, odd)
	_antler(l, to, a - e * 0.52, long * 0.62, thick * 0.6, deep - 1, e, odd)


# 4. the giant lies down across the pass, and the Wardens sing

const SINGERS := 11

func _singer(k: int) -> Array:       # where, how big, looking left
	var u := (k - (SINGERS - 1) * 0.5) / ((SINGERS - 1) * 0.5)
	return [Vector2(800.0 + u * 560.0, FLOOR + 26.0 - 16.0 * u * u), 0.98 - 0.10 * absf(sin(k * 2.1)), u > 0.0]


## Their song: thin threads of light from the lanterns to what they sing to.
func _song(l: Leaf, to: Vector2, strong := 1.0) -> void:
	if strong <= 0.0:
		return
	var count := SINGERS if picture == PASS else 5
	for k in count:
		var a: Array = _singer(k) if picture == PASS else _kneeler(k)
		var from := _lantern_of(a[0], a[1], a[2], 0.0 if picture == PASS else 1.0)
		var grow := _ease(t - 0.8 - k * 0.12, 2.2) if picture == PASS else strong
		var pts := PackedVector2Array()
		var end := to + Vector2((from.x - to.x) * 0.55, 60.0 * absf(from.x - to.x) / 700.0)
		for i in 21:
			var f := i / 20.0 * grow
			var p := from.lerp(end, f)
			p.y -= sin(PI * f) * 46.0
			p += Vector2(cos(k * 1.3), 0.5) * sin(f * 21.0 - t * 4.2 + k) * 9.0 * sin(PI * f)
			pts.append(p)
		l.draw_polyline(pts, Color(GOLD, 0.62 * strong), 2.6, true)
		_shine(l, from, 74.0, 0.75)
		_shine(l, from, 22.0, 1.0, CORE)


func _lies_down(l: Leaf) -> void:
	var down := _ease(t - 0.9, 5.4)
	var up := 1.0 - down
	var crag := _ease(t - 4.6, 4.0)
	_beast(l, Vector2(690, 676), 1.16, BLUE, up, 0.0, crag)
	# the pass: a mountain's foot on either hand
	_cut(l, [Vector2(-10, 90), Vector2(60, 130), Vector2(96, 236), Vector2(150, 290), Vector2(168, 400), Vector2(236, 470), Vector2(262, 580), Vector2(340, 660), Vector2(370, 760), Vector2(-10, 760)], INK.lerp(BLUE, 0.45), Vector2.ZERO, 1.0, 0.0, false, false)
	_cut(l, [Vector2(1610, 40), Vector2(1540, 110), Vector2(1520, 220), Vector2(1452, 280), Vector2(1440, 410), Vector2(1370, 470), Vector2(1352, 590), Vector2(1270, 670), Vector2(1240, 760), Vector2(1610, 760)], INK.lerp(BLUE, 0.45), Vector2.ZERO, 1.0, 0.0, false, false)
	_ground(l, FLOOR - 2.0, INK, 9.0, 0.6)
	for k in SINGERS:
		var a := _singer(k)
		_warden(l, a[0], a[1], INK, a[2], 0.0, k)
	_song(l, Vector2(720, 560))
	if t > 3.8 and t < 7.5:       # what its weight lifts off the ground
		for k in 40:
			var f := clampf((t - 3.8 - k * 0.01) / 2.6, 0.0, 1.0)
			var side := -1.0 if k % 2 == 0 else 1.0
			l.draw_circle(Vector2(690.0 + side * (240.0 + k * 11.0 + f * 130.0), 680.0 - sin(f * PI) * (22.0 + 40.0 * absf(sin(k * 2.0)))), 3.0 + 9.0 * f, Color(MIST, 0.35 * (1.0 - f)))


# 5. the stone closes over its shut eyes

func _closing(l: Leaf) -> void:
	var c := Vector2(730, 392)
	var air := breath(t * 1.2) * 5.0 * (1.0 - _then(1, 0.0, 1.0))
	# the side of its face
	_cut(l, [Vector2(-40, 760), Vector2(-40, 210), Vector2(130, 128), Vector2(330, 92), Vector2(560, 116), Vector2(800, 98), Vector2(1010, 150), Vector2(1200, 250), Vector2(1390, 330), Vector2(1560, 440), Vector2(1610, 600), Vector2(1610, 760)], MIST, Vector2(0, -air), 1.0)
	# the brow, and the folds round the eye
	_cut(l, [Vector2(-420, -34), Vector2(-250, -166), Vector2(-20, -206), Vector2(220, -160), Vector2(410, -46), Vector2(230, -108), Vector2(-10, -142), Vector2(-240, -104)], BLUE, c + Vector2(0, -air), 1.0)
	for k in 4:
		var pts := PackedVector2Array()
		for i in 31:
			var u := i / 30.0 * 2.0 - 1.0
			pts.append(c + Vector2(u * (330.0 - k * 26.0), 34.0 + (92.0 + k * 34.0) * (1.0 - u * u) * 0.62 - k * -13.0 - air * 0.4 + absf(u) * -28.0))
		l.draw_polyline(pts, BLUE.lerp(MIST, k * 0.22), 9.0 - k * 1.6, true)
	# the lid, down; the line where the two meet
	var lid := PackedVector2Array()
	for i in 41:
		var u := i / 40.0 * 2.0 - 1.0
		lid.append(c + Vector2(u * 318.0, -112.0 * pow(1.0 - u * u, 0.62) - air * 0.7))
	for i in range(40, -1, -1):
		var u := i / 40.0 * 2.0 - 1.0
		lid.append(c + Vector2(u * 318.0, 60.0 * (1.0 - u * u) + air * 0.2))
	_poly(l, lid, MIST.lerp(PALE, 0.12))
	for i in 40:
		var u := i / 40.0 * 2.0 - 1.0
		var v := (i + 1) / 40.0 * 2.0 - 1.0
		var a := c + Vector2(u * 318.0, 60.0 * (1.0 - u * u) + air * 0.2)
		var b := c + Vector2(v * 318.0, 60.0 * (1.0 - v * v) + air * 0.2)
		_limb(l, a, b, 3.0 + 9.0 * (1.0 - u * u), 3.0 + 9.0 * (1.0 - v * v), INK)
	for k in 9:       # scales along the lid
		var u := (k - 4) / 5.0
		l.draw_arc(c + Vector2(u * 290.0, -34.0 * (1.0 - u * u) - air * 0.6), 44.0, PI * 0.16, PI * 0.84, 12, BLUE.lerp(MIST, 0.45), 3.6, true)
	_stones(l, c)
	if step >= 1:
		_snowfall(l, 110, SNOWY.lerp(MIST, 0.3), 12.0)
		_drift(l, _then(1, 1.0, 6.0))
	_ground(l, FLOOR + 30.0, INK, 6.0)


## The slabs, from every side, until the last one is in its place. Nothing shines between them.
func _stones(l: Leaf, c: Vector2) -> void:
	_dice.seed = 12
	var last := _then(1, 0.5, 1.3)       # what lies under the last of them, so that no chink is left
	if last > 0.0:
		_cut(l, [Vector2(-330, 10), Vector2(-250, -130), Vector2(-60, -190), Vector2(170, -160), Vector2(330, -40), Vector2(290, 110), Vector2(90, 180), Vector2(-190, 140)], INK.lerp(BLUE, 0.5), c + Vector2(0, (1.0 - last) * -620.0), 1.0, (1.0 - last) * 0.4, false, false)
	for ring in 3:
		var n: int = [17, 12, 7][ring]
		var r: float = [560.0, 330.0, 118.0][ring]
		for k in n:
			var a := TAU * (k + 0.5 * ring) / n + _dice.randf_range(-0.08, 0.08)
			var home := c + Vector2(cos(a) * r * 1.22, sin(a) * r * 0.66)
			var wait: float = [0.4, 1.7, 0.1][ring] + _dice.randf() * 1.7
			var come := _then(0, wait, 1.1) if ring < 2 else _then(1, wait * 0.8, 0.9)
			var turn := _dice.randf_range(-0.5, 0.5)
			var big := _dice.randf_range(0.94, 1.12) * ([232.0, 176.0, 150.0][ring] as float)
			var pts := []
			var sides := _dice.randi_range(5, 7)
			for i in sides:
				var q := TAU * i / sides + _dice.randf_range(-0.22, 0.22)
				pts.append(Vector2(cos(q) * 1.18, sin(q) * 0.86) * big * _dice.randf_range(0.80, 1.05))
			if come <= 0.0:
				continue
			var from := home + Vector2.from_angle(a) * Vector2(1.3, 0.9) * 760.0
			var at := from.lerp(home, come)
			if come < 1.0:
				turn += (1.0 - come) * 0.5
			_cut(l, pts, BLUE.lerp(MIST, 0.55), at + Vector2(-2, -4), 1.0, turn, false, false)
			_cut(l, pts, INK.lerp(BLUE, 0.66 + 0.12 * ring + 0.20 * sin(k * 2.0)), at, 0.965, turn, false, false)


## Snow, and then years of it: a bank against the foot of the stone, and pines that have had time to grow.
func _drift(l: Leaf, f: float) -> void:
	if f <= 0.0:
		return
	for row in 2:
		var top := lerpf(790.0, [610.0, 672.0][row] as float, f)
		var bank := PALE.lerp(MIST, 0.55 if row == 0 else 0.1)
		for k in 8:
			var x := 60.0 + k * 214.0 + row * 97.0 + sin(k * 3.0 + row) * 40.0
			var h := (120.0 + 90.0 * absf(sin(k * 2.0 + row))) * _ease(f - 0.30 - 0.05 * (k % 3), 0.6)
			if h > 4.0:
				_pine(l, Vector2(x, top + 34.0 + sin(x * 0.0061 + row * 2.4) * 22.0), h, BLUE if row == 0 else INK)
		_ground(l, top + 26.0, bank, 22.0, row * 2.4)


# 6. two of them in the snow; 7. one stays, one walks away

func _kneeler(k: int) -> Array:
	return [Vector2(150.0 + k * 74.0, FLOOR + 18.0 - absf(k - 2.0) * 4.0), 0.80 - 0.05 * (k % 2), false] if picture == SNOW \
			else [Vector2(120.0 + k * 80.0, FLOOR + 18.0 - absf(k - 2.0) * 4.0), 0.82 - 0.05 * (k % 2), false]


## What lies on the ground under the ribs lifts, and hangs.
func _ash(l: Leaf, strong: float) -> void:
	if strong <= 0.0:
		return
	for k in 90:
		var rise := _ease(t - 0.4 - 0.012 * k, 3.4)
		var p := Vector2(fposmod(k * 191.3, W), 742.0 - rise * (60.0 + fposmod(k * 77.7, 520.0)) + sin(t * 0.8 + k) * 7.0)
		_shine(l, p, 7.0 + 6.0 * absf(sin(k * 2.0)), strong * 0.8, CORE)


func _two(l: Leaf) -> void:
	_ground(l, FLOOR - 26.0, PALE.lerp(MIST, 0.3), 14.0, 2.0)
	var come := _then(1, 0.0, 2.6) if step < 2 else 1.0
	var kneel := _then(2, 0.0, 1.2)
	var bones := 1.0 - come
	if bones > 0.0:      # first only the ribs, as they stand there now
		_ribs(l, Vector2(700, 716), 1.0, INK.lerp(PALE, 1.0 - bones))
	if come > 0.0:
		_beast(l, Vector2(690, 700), 1.06, PALE.lerp(BLUE, come), 0.16 * (1.0 - _then(2, 2.2, 2.6)), 0.0, _then(2, 3.0, 3.0))
	_ground(l, FLOOR + 2.0, INK, 9.0, 0.6)
	for k in 5:
		var walk_in := _then(1, 1.2 + k * 0.2, 1.8) if step < 2 else 1.0
		if walk_in <= 0.0:
			continue
		var a := _kneeler(k)
		_warden(l, a[0] - Vector2((1.0 - walk_in) * 700.0, 0), a[1], INK, false, kneel, k)
	_song(l, Vector2(600, 600), _then(2, 0.6, 1.5))
	_snowfall(l, 90, SNOWY)


func _one_goes(l: Leaf) -> void:
	_ground(l, FLOOR - 26.0, PALE.lerp(MIST, 0.6), 14.0, 2.0)
	var up := _then(0, 1.2, 3.0)
	var away := _then(1, 0.0, 6.5)
	var apart := _then(1, 2.4, 4.2)
	var walk := since * 1.5 if step == 1 and away < 0.98 else 0.0
	var at := Vector2(lerpf(820.0, 1130.0, away), 706)
	if step < 2:
		_beast(l, at, lerpf(1.06, 0.98, away), BLUE.lerp(INK, 0.3), up, walk, 0.0, false, apart, Color(INK, 0.0) if apart < 0.35 else INK.lerp(CORE, 1.0 - _ease(apart - 0.35, 0.6)))
	else:
		_ribs(l, at + Vector2(-20, 0), 0.98, INK)
	if apart > 0.0 and step < 2 or step == 2 and since < 2.0:       # it goes off it like chaff
		for k in 80:
			var f := fposmod(t * 0.34 + k * 0.618, 1.0)
			if f > apart * 1.6 or step == 2 and f > 1.0 - since * 0.5:
				continue
			var from := at + Vector2(sin(k * 3.1) * 250.0, -150.0 - 110.0 * absf(sin(k * 1.7)))
			var p := from.lerp(Vector2(1580, 380.0 + sin(k * 2.0) * 170.0), f * f)
			_cut(l, [Vector2(-9, 3), Vector2(-2, -8), Vector2(9, -2), Vector2(3, 8)], GOLD.lerp(CORE, f), p, 1.35 - f, t * 2.0 + k, false, false)
	_ground(l, FLOOR + 2.0, INK, 9.0, 0.6)
	for k in 5:
		var a := _kneeler(k)
		var there := 1.0 - _then(2, 0.0, 1.5)
		if there > 0.0:
			_warden(l, a[0] + Vector2(0, (1.0 - there) * 170.0), a[1], INK, false, 1.0 - _then(1, 0.6, 1.0), k)
	_song(l, Vector2(720, 470), _then(0, 0.0, 1.0) * (1.0 - _then(1, 0.0, 1.4)))
	if step == 2:        # and you, small, in front of what is left
		_wanderer(l, Vector2(lerpf(520.0, 660.0, _ease(since, 3.6)), FLOOR + 14.0), 0.80, since * 4.4 if since < 3.2 else 0.0, INK, false)
	_snowfall(l, 90, SNOWY)

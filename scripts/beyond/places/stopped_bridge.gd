extends "res://scripts/beyond/places/stead.gd"
## The Bridge That Stopped: three arches out over the cloud toward nothing anyone has ever
## seen, and in the middle of the fourth the masons put down their tools. The mortar is
## still wet. If you lay a stone, somebody on the other side lays one too.

const WIDE := 7.0
const SPAN := 21.0       # from pier to pier
const PIER := 4.2
const FULL := 2          # arches that were finished
const DEEP := 120.0

var _stone_at := Vector3.ZERO
var _stones: Array = []
var _laid := -1.0
var _top := 0.0


func tint() -> Dictionary:
	return {"stone_a": Color(0.60, 0.59, 0.55), "stone_b": Color(0.46, 0.47, 0.47), "stone_c": Color(0.70, 0.67, 0.60)}


func draw() -> void:
	_top = k._span(Vector3(0, 0, -2), WIDE, 8.0).y + 0.6
	k.into(Vector3(0, _top, 0))
	var key := "stone_big_cut"
	var z := 4.0
	_ramp()
	for i in FULL + 1:      # piers: first against the cliff, then out of the cloud
		_pier(z + PIER * 0.5, i)
		if i < FULL:
			_arch(z + PIER, 1.0)
		z += PIER + SPAN
	var last := z - SPAN
	_arch(last, 0.43)
	_centring(last)
	# the way over it: flags as wide as a cart, worn in two lines
	var end := last + SPAN * 0.40
	var rows := int((end + 0.5) / 1.35)
	for i in rows:
		var zz := 0.0 + (i + 0.5) * (end / rows)
		for j in 4:
			if i > rows - 3 and (i + j) % 3 == 0:
				continue
			Kit.Stones.block(k.tm, Vector3((j - 1.5) * 1.55 + rng.randfn(0, 0.02), 0.0 + rng.randfn(0, 0.012), zz), Vector3(1.52, 0.26, end / rows * 0.985), "flagstone_cut" if false else "stone_big_cut", Vector3(rng.randfn(0, 0.4), rng.randfn(0, 0.5), rng.randfn(0, 0.4)), 2, 0.03)
	k._box_shape(Vector3(0, -0.4, end * 0.5), Vector3(WIDE, 1.0, end), "stone")
	# parapets, a mason's mark on every block, gone in places
	for sx: float in [-1.0, 1.0]:
		var n := int((end - 2.0) / 1.7)
		for i in n:
			var zz := 0.9 + i * 1.7
			if (sx < 0 and i in [13, 14]) or i > n - 3 + int(sx > 0):
				continue
			var h := 1.05 + rng.randf_range(-0.03, 0.05)
			Kit.Stones.block(k.tm, Vector3(sx * (WIDE * 0.5 - 0.28), h * 0.5 + 0.1, zz), Vector3(0.62, h, 1.66), key, Vector3(0, rng.randfn(0, 0.6), 0), 3, 0.04)
			Kit.Stones.block(k.tm, Vector3(sx * (WIDE * 0.5 - 0.28), h + 0.20, zz), Vector3(0.86, 0.24, 1.70), "stone_dark_cut", Vector3(0, rng.randfn(0, 0.6), 0), 3, 0.03)
		for q: Array in [[0.0, 13.0 * 1.7 + 0.05], [15.0 * 1.7 + 0.05, end - 3.4]]:
			var a: float = q[0] if sx < 0 or q[0] == 0.0 else 13.0 * 1.7
			k._box_shape(Vector3(sx * (WIDE * 0.5 - 0.28), 0.7, (a + float(q[1])) * 0.5), Vector3(0.7, 1.4, float(q[1]) - a), "stone")
	_gate_posts()
	_works(end)
	k.out()
	k.stones.heap(Vector2(-5.5, -4.5), 2.6, 20, 1.1, 0.4, 0.5)
	k.stones.pave(range(15).map(func(i: int) -> Vector2: return Vector2(0.9 * sin(i * 0.35), -7.5 - i * 1.2)), func(_t: float) -> float: return 4.4, func(t: float) -> float: return 0.1 + 0.6 * t, 1.3)


func _ramp() -> void:
	var low := k._g(0.0, -9.0) - _top
	for i in 8:
		var t := (i + 0.5) / 8.0
		for j in 4:
			Kit.Stones.block(k.tm, Vector3((j - 1.5) * 1.7, lerpf(low + 0.02, 0.0, t) - 0.12, lerpf(-9.0, 0.0, t)), Vector3(1.68, 0.36, 1.12), "stone_big_cut", Vector3(rng.randfn(0, 1) - rad_to_deg(atan2(-low, 9.0)), rng.randfn(0, 1.5), rng.randfn(0, 1)), 2, 0.04)
	var w := WIDE * 0.5
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(PackedVector3Array([Vector3(-w, low - 0.05, -9.4), Vector3(w, low - 0.05, -9.4), Vector3(w, 0.1, 0.1), Vector3(-w, low - 0.05, -9.4), Vector3(w, 0.1, 0.1), Vector3(-w, 0.1, 0.1)]))
	k.tm.add_shape(sh, Transform3D.IDENTITY, "stone")
	for sx: float in [-1.0, 1.0]:
		for i in 5:
			var t := i / 5.0
			Kit.Stones.block(k.tm, Vector3(sx * (w + 0.1), lerpf(low, 0.0, t) - 0.35, lerpf(-8.4, 0.6, t)), Vector3(0.8, 1.7, 1.95), "stone_dark_cut", Vector3(0, rng.randfn(0, 2), 0), 3, 0.06)


## A pier: courses to the springing, cutwaters like ships' bows, going down until the cloud has it.
func _pier(z: float, which: int) -> void:
	var key := "stone_big_cut"
	var deep := minf(DEEP, 26.0 if which == 0 else DEEP)
	var w := WIDE * 0.5 + 0.3
	var hp := PIER * 0.5
	k.tm.box(Vector3(0, -deep * 0.5 - 0.2, z), Vector3(WIDE + 0.1, deep, PIER - 0.5), "stone_dark", Vector3.ZERO, false)
	var y := -0.25
	var row := 0
	while y > -deep:
		var ch := rng.randf_range(0.75, 1.0) * (1.0 if y > -20.0 else (2.4 if y > -48.0 else 5.0))
		var grow := 0.012 * -y
		for sx: float in [-1.0, 1.0]:      # the two broad cheeks over the stream, now over cloud
			if y < -9.0:                    # a bow on each
				for e: float in [-1.0, 1.0]:
					k.tm.push(Transform3D(Basis(Vector3.UP, sx * e * 0.72), Vector3(sx * (w + 1.05 + grow), y - ch * 0.5, z + e * hp * 0.48)))
					Kit.Stones.block(k.tm, Vector3.ZERO, Vector3(0.9, ch - 0.03, PIER * 0.74 + grow), key, Vector3.ZERO, 2, 0.05)
					k.tm.pop()
				k.tm.box(Vector3(sx * (w + 0.5), y - ch * 0.5, z), Vector3(1.4, ch, PIER * 0.8), "stone_dark", Vector3.ZERO, false)
			else:
				var cut := 0.0 if row % 2 else 0.22
				Kit.Stones.block(k.tm, Vector3(sx * (w - 0.35), y - ch * 0.5, z - hp * 0.5 + cut * hp), Vector3(0.9, ch - 0.03, PIER * (0.5 + cut * 0.5)), key, Vector3.ZERO, 2, 0.05)
				Kit.Stones.block(k.tm, Vector3(sx * (w - 0.35), y - ch * 0.5, z + hp * 0.5 + cut * hp * 0.5), Vector3(0.9, ch - 0.03, PIER * (0.5 - cut * 0.5)), key, Vector3.ZERO, 2, 0.05)
		if y < -8.5:
			for e: float in [-1.0, 1.0]:      # the faces under the arches
				var x := -w + 0.4
				while x < w - 0.5:
					var l := minf(rng.randf_range(1.6, 2.6), w - 0.4 - x)
					Kit.Stones.block(k.tm, Vector3(x + l * 0.5, y - ch * 0.5, z + e * (hp - 0.30 + grow * 0.5)), Vector3(l - 0.03, ch - 0.03, 0.8), key, Vector3.ZERO, 2, 0.05)
					x += l
		y -= ch
		row += 1
	for e: float in [-1.0, 1.0]:      # imposts, where the arch begins
		Kit.Stones.block(k.tm, Vector3(0, -8.6, z + e * (hp + 0.02)), Vector3(WIDE + 0.9, 0.5, 0.7), "stone_dark_cut", Vector3.ZERO, 3, 0.04)
	if which > 0:      # a refuge on each side with one of them in it, looking ahead
		for sx: float in [-1.0, 1.0]:
			for s in 3:
				Kit.Stones.block(k.tm, Vector3(sx * (w + 0.35 + 0.42 * (2 - s) * 0.8), -0.5 - s * 0.55, z), Vector3(1.0 + (2 - s) * 0.5, 0.54, PIER * (0.95 - s * 0.13)), "stone_dark_cut", Vector3.ZERO, 3, 0.05)


## One arch from z on, `part` of it built (1 = whole).
func _arch(z: float, part: float) -> void:
	var r := SPAN * 0.5
	var spring := -8.4
	var rise := 7.0
	var w := WIDE * 0.5
	var n := 34
	var soffit := func(t: float) -> Vector3: return Vector3(0, spring + sin(PI * t) * rise, z + r - cos(PI * t) * r)
	var cnt := int(n * part)
	for i in n:
		var t0 := i / float(n)
		var t1 := (i + 1) / float(n)
		if part < 1.0 and i >= cnt:
			break
		var a: Vector3 = soffit.call(t0)
		var b: Vector3 = soffit.call(t1)
		var m := (a + b) * 0.5
		var out_ := Vector3(0, sin(PI * (t0 + t1) * 0.5) * r, -cos(PI * (t0 + t1) * 0.5) * rise).normalized()
		var along_ := (b - a).normalized()
		# the ring, two wedge stones thick on each face; the vault behind it plain
		var turn := Basis(Vector3.RIGHT, out_, Vector3.RIGHT.cross(out_))
		for sx: float in [-1.0, 1.0]:
			k.tm.push(Transform3D(turn, m + out_ * 0.52 + Vector3(sx * (w - 0.42), 0, 0)))
			Kit.Stones.block(k.tm, Vector3.ZERO, Vector3(1.0 + 0.10 * (i % 2), 1.04, a.distance_to(b) * 1.03), "stone_warm_cut" if i % 2 else "stone_big_cut", Vector3.ZERO, 3, 0.04)
			k.tm.pop()
		var nn := -out_
		k.tm.quad(a + Vector3(-w + 0.3, 0, 0), a + Vector3(w - 0.3, 0, 0), b + Vector3(w - 0.3, 0, 0), b + Vector3(-w + 0.3, 0, 0), "stone_big", [Vector2(0, t0 * 30), Vector2(WIDE, t0 * 30), Vector2(WIDE, t1 * 30), Vector2(0, t1 * 30)], [nn, nn, nn, nn])
		# spandrels: what lies between ring and roadway, stepped back where the work stopped
		var stop := -0.15
		if part < 1.0 and t0 > part * 0.62:
			stop = lerpf(-0.15, m.y + 0.6, smoothstep(part * 0.62, part, t0) * 0.55)
		var lo := minf(a.y, b.y) + 0.75 * out_.y
		if stop > lo:
			k.tm.box(Vector3(0, (lo + stop) * 0.5, m.z), Vector3(WIDE - 0.7, stop - lo, absf(b.z - a.z) + 0.02), "stone_dark", Vector3.ZERO, false)
		if t0 < 0.02 or t1 > 0.98:
			continue
	var y := -0.25      # the facing of the spandrels
	while y > spring:
		var ch := rng.randf_range(0.7, 0.95)
		var mid := y - ch * 0.5
		for sx: float in [-1.0, 1.0]:
			for half: float in [-1.0, 1.0]:
				if half > 0.0 and part < 1.0:
					continue
				var q := clampf((mid + 0.35 - spring - 1.0) / rise, 0.0, 1.0)      # how far in the ring lies at this height
				var reach := r - sqrt(maxf(1.0 - q * q, 0.0)) * r if q < 1.0 else r
				if q >= 0.985:
					reach = r if part == 1.0 else r * 2.0 * part * 0.72
				var x := 0.0
				while x < reach - 0.25:
					var l := minf(rng.randf_range(1.1, 2.1), reach - x)
					var zz := z + r + half * (r - x - l * 0.5)
					Kit.Stones.block(k.tm, Vector3(sx * (w - 0.36), mid, zz), Vector3(0.75, ch - 0.03, l - 0.03), "stone_big_cut", Vector3.ZERO, 2, 0.05)
					x += l
		y -= ch


## The wooden ribs the fourth arch was being laid on, still wedged, reaching out past the last stone.
func _centring(z: float) -> void:
	var r := SPAN * 0.5
	for x: float in [-2.6, 0.0, 2.6]:
		var pts := []
		for i in 11:
			var t := i / 10.0 * 0.62
			pts.append(Vector3(x, -8.75 + sin(PI * t) * 6.9, z + r - cos(PI * t) * (r - 0.25)))
		for i in 10:
			if x == 2.6 and i > 7:
				continue
			k.board(pts[i], pts[i + 1], 0.34, 0.16, Vector3.RIGHT, "timber_old")
		for i: int in [3, 5, 7, 9]:
			if x == 2.6 and i > 7:
				continue
			k.pole(Vector3(x, -9.6, z + 0.4), pts[i], 0.15, 0.12, "timber_old", null, 7, 0.01)
		for i: int in [4, 8]:
			k.pole(pts[i], pts[i - 3] - Vector3(0, 2.0, 0), 0.10, 0.09, "timber_old", null, 7, 0.01)
	for i in 22:
		var t := i / 21.0 * (0.56 if i % 5 else 0.60)
		var p := Vector3(0, -8.55 + sin(PI * t) * 6.9, z + r - cos(PI * t) * (r - 0.25))
		k.pole(p + Vector3(-3.3 - 0.2 * (i % 3), 0, 0), p + Vector3(3.3 + 0.3 * (i % 2) - (1.2 if i > 18 else 0.0), 0, 0), 0.09, 0.08, "timber_old", null, 6, 0.01)


func _gate_posts() -> void:
	for sx: float in [-1.0, 1.0]:
		var p := Vector3(sx * (WIDE * 0.5 + 0.5), 0, 0.4)
		for s in 5:
			Kit.Stones.block(k.tm, p + Vector3(0, -0.3 + s * 0.92, 0), Vector3(1.5 - s * 0.07, 0.90, 1.5 - s * 0.07), "stone_big_cut", Vector3(0, rng.randfn(0, 1), 0), 3, 0.05)
		Kit.Stones.block(k.tm, p + Vector3(0, 4.35, 0), Vector3(1.75, 0.35, 1.75), "stone_dark_cut", Vector3.ZERO, 3, 0.04)
		k._box_shape(p + Vector3(0, 1.8, 0), Vector3(1.5, 5.0, 1.5), "stone")


## What they left at the end: a hoist, a sledge of stones, a trough of mortar, bread and a jug.
func _works(end: float) -> void:
	var c := Vector3(-1.9, 0.13, end - 4.0)
	for q: Array in [[Vector3(-1.1, 0, -1.4), Vector3(0, 5.2, 0.9)], [Vector3(1.1, 0, -1.4), Vector3(0, 5.2, 0.9)], [Vector3(0, 0, 0.8), Vector3(0, 5.2, 0.9)]]:
		k.pole(c + (q[0] as Vector3), c + (q[1] as Vector3), 0.15, 0.11, "timber_old", null, 8, 0.01)
	k.pole(c + Vector3(0, 5.0, 0.0), c + Vector3(0.3, 5.6, 4.6), 0.13, 0.10, "timber_old", null, 8, 0.01)
	k.lashing(c + Vector3(0, 5.05, 0.8), Vector3.UP, 0.2)
	k.rope(c + Vector3(0.27, 5.5, 4.3), c + Vector3(0.27, 2.5, 4.3), 0.0, 0.03, "rope", false)
	k.rope(c + Vector3(0.27, 5.5, 4.3), c + Vector3(0, 1.0, -1.2), 0.1, 0.03, "rope", false)
	k.tm.tube([c + Vector3(-1.0, 0.95, -1.15), c + Vector3(1.0, 0.95, -1.15)], [0.13, 0.13], "rope", 10)
	Kit.Stones.block(k.tm, c + Vector3(0.27, 2.05, 4.3), Vector3(1.3, 0.75, 0.9), "stone_warm_cut", Vector3(3, 24, -4), 3, 0.04)
	for sg: float in [-1.0, 1.0]:
		k.rope(c + Vector3(0.27, 2.75, 4.3), c + Vector3(0.27 + sg * 0.55, 1.75, 4.3 - sg * 0.2), 0.0, 0.025, "rope", false)
	_stone_at = Vector3(1.5, 0.45, end - 0.4)
	var s := Vector3(2.0, 0.13, end - 5.0)
	for i in 7:
		Kit.Stones.block(k.tm, s + Vector3((i % 2) * 1.05 - 0.4, 0.38 + (i / 4) * 0.62, (i % 4) / 2 * 1.0 - 0.6), Vector3(0.98, 0.6, 0.92), "stone_warm_cut", Vector3(0, rng.randfn(0, 4), 0), 3, 0.04)
	k._box_shape(s + Vector3(0.1, 0.6, 0), Vector3(2.2, 1.3, 2.2), "stone")
	k.into(Vector3(0.6, 0.13, end - 3.1), 24.0)
	for sg: float in [-1.0, 1.0]:
		k.board(Vector3(-0.7, 0.16, sg * 0.36), Vector3(0.7, 0.16, sg * 0.36), 0.34, 0.05, Vector3(0, 0, sg), "timber_old")
		k.board(Vector3(sg * 0.7, 0.16, -0.36), Vector3(sg * 0.7, 0.16, 0.36), 0.34, 0.05, Vector3(sg, 0, 0), "timber_old")
	k.tm.box(Vector3(0, 0.17, 0), Vector3(1.36, 0.16, 0.68), "limewash", Vector3.ZERO, false)
	k.out()
	Kit.TownWares.hammer(k.fine, Vector3(1.15, 0.18, end - 2.2), 40.0)
	Kit.TownWares.bucket(k.fine, Vector3(-0.2, 0.13, end - 3.9), true)
	Kit.TownWares.wheelbarrow(k.fine, Vector3(0.3, 0.13, end - 7.4), 200.0, "stone")
	Kit.TownWares.round_loaf(k.fine, Vector3(-2.9, 1.43, end - 8.6), 0.9)
	Kit.TownWares.cheese(k.fine, Vector3(-2.95, 1.43, end - 8.1), 0.12, true)
	Kit.TownWares.jar(k.fine, Vector3(-2.95, 1.43, end - 9.2), "clay", 1.0)
	Kit.TownWares.cloak_on_peg(k.fine, c + Vector3(-1.0, 1.9, -1.15), 160.0, "cloth_slate")
	k.lantern_on(Vector3(3.05, 1.3, end - 9.0), Vector3(-0.5, 0, 0), 2.0)


func dress() -> void:
	for i in 2:      # the statues that look ahead: masons, not kings
		for sx: float in [-1.0, 1.0]:
			carved("wonder_onlooker%d" % ((i * 2 + int(sx > 0)) % 4), stone("mason", Color(0.58, 0.57, 0.52), Color(0.42, 0.43, 0.42), Color(0.36, 0.40, 0.24), 0.5, 0.8), Transform3D(Basis(Vector3.UP, PI + sx * 0.15).scaled(Vector3.ONE * 2.3), Vector3(sx * (WIDE * 0.5 + 0.55), _top - 0.22, 4.0 + (i + 1) * (PIER + SPAN) + PIER * 0.5)), 900.0)
	for i in 3:
		var n := piece("Laid%d" % i, Vector3((i - 1) * 1.6 + 0.6, _top - 0.02, _stone_at.z + 1.4 + 0.2 * (i % 2)), func() -> void:
			Kit.Stones.block(k.tm, Vector3.ZERO, Vector3(1.5, 0.6, 1.15), "stone_warm_cut", Vector3(0, rng.randfn(0, 3), 0), 3, 0.04), 200.0)
		n.visible = false
		_stones.append(n)
	use_spot(Vector3(_stone_at.x, _top + 0.6, _stone_at.z - 0.6), 2.4, func() -> String: return "" if _laid >= 0.0 and _laid < 7.0 or _stones.all(func(s: Node3D) -> bool: return s.visible) else "Lay a stone", func() -> void:
		_laid = 0.0
		for s: Node3D in _stones:
			if not s.visible:
				s.visible = true
				break
		sound("stone_drag", Vector3(0, _top, _stone_at.z), 2.0, 0.9, 50.0))


func tick(delta: float, _d: float) -> void:
	if _laid < 0.0 or _laid > 8.0:
		return
	var was := _laid
	_laid += delta
	if was < 1.3 and _laid >= 1.3:
		sound("stones_down", Vector3(0, _top, _stone_at.z), 0.0, 0.8, 60.0)
	for s: float in [4.2, 4.8, 5.4]:
		if was < s and _laid >= s:
			sound("chain_knock", Vector3(0, _top, _stone_at.z + 90.0), 4.0, 0.8, 400.0)
	if was < 6.2 and _laid >= 6.2:
		var n := _stones.filter(func(s: Node3D) -> bool: return s.visible).size()
		if n == 1:
			say("You wait for it to settle. Then, a long way out in the white, three knocks: a hammer, setting a stone.", 7.0)
		elif n == 2:
			say("Three knocks again, sooner this time. Whoever it is was listening for you.", 6.0)
		else:
			chest(Vector3(2.2, _top + 0.13, _stone_at.z - 8.5), 4, 150.0)
			say("Three knocks, and a pause, and one more. Behind you, where there was nothing, stands a mason's chest. The bridge is no longer than before. It only feels as if it were.", 8.0)

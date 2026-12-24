extends RefCounted
## What is left of the giants under the town: heads with a face of their own, the open hand,
## the pair of legs. town_ruins.gd says where each one stands.
## No class_name on purpose: preload it.

const J := preload("res://scripts/outpost/town/joinery.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const SKIN := "ancient_statue"
const PALE := "ancient_smooth"


static func _hump(x: float, w: float) -> float:
	return exp(-(x * x) / (w * w))


## Carved, not modelled: 1 inside, 0 outside, with an edge `soft` wide.
static func _in(x: float, edge: float, soft: float) -> float:
	return smoothstep(edge + soft, edge - soft, x)


## The skin of a head, middle between the ears, face toward +Z, half its height = 1.
## u: round it (0 = the face), v: up it. o: open (eyes 0 shut .. 1 wide), smile (-1 .. 1),
## stern (0 .. 1, brows drawn down), wide (of the jaw), old (0 .. 1, furrows), worn (0 .. 1)
static func skin(u: float, v: float, o: Dictionary, noise: FastNoiseLite) -> Vector3:
	var cv := cos(v)
	var p := Vector3(sin(u) * cv * 0.7, sin(v) * 1.0, cos(u) * cv * 0.82)
	p.x = signf(p.x) * 0.7 * pow(absf(p.x) / 0.7, 0.86)
	if p.y < 0.0:
		p.x *= 1.0 - (0.34 - 0.2 * float(o.get("wide", 0.5))) * p.y * p.y
		p.z *= 1.0 - 0.06 * p.y * p.y
	var front := smoothstep(-0.02, 0.4, cos(u) * cv)
	if front <= 0.0:
		return p * (1.0 + 0.01 * noise.get_noise_3dv(p * 4.0))
	var x := absf(p.x)
	var y := p.y
	var stern: float = o.get("stern", 0.0)
	var old: float = o.get("old", 0.0)
	var smile: float = o.get("smile", 0.0)
	var open: float = o.get("open", 0.0)
	var z := 0.0
	# the brow: a ledge with a clean lower edge, over a deep socket
	var by := 0.27 + 0.05 * sin(clampf((x - 0.06) / 0.5, 0.0, 1.0) * PI) - 0.09 * stern * _hump(x - 0.05, 0.16) - 0.05 * smoothstep(0.42, 0.6, x)
	z += 0.085 * _hump(y - by - 0.035, 0.05) * smoothstep(0.66, 0.5, x) * smoothstep(0.02, 0.09, x)
	var ex := x - 0.285
	var socket := smoothstep(0.31, 0.2, absf(ex)) * smoothstep(by + 0.012, by - 0.03, y) * smoothstep(-0.09, 0.06, y)
	z -= 0.13 * socket
	# the eye: a ball in it, lids over the ball
	var ey := y - 0.115 - 0.06 * ex
	var ball := maxf(0.0, 1.0 - pow(ex / 0.2, 2.0) - pow(ey / 0.115, 2.0))
	z += 0.135 * sqrt(ball)
	var arch := sqrt(maxf(0.0, 1.0 - pow(ex / 0.175, 2.0)))
	if absf(ex) < 0.175:
		var top := arch * (0.012 + 0.062 * open)
		var low := -arch * 0.05
		var inside := smoothstep(0.0, 0.02, top - ey) * smoothstep(0.0, 0.02, ey - low) * open
		z -= 0.035 * inside
		z += 0.022 * inside * _in(Vector2(ex, ey * 1.05 + 0.002).length(), 0.052, 0.012) * open       # the iris stands out of it
		z -= 0.05 * inside * _in(Vector2(ex, ey + 0.002).length(), 0.02, 0.01)
		if open < 0.5:      # shut: one deep line where the lids meet, hanging in the middle
			z -= 0.05 * _hump(ey + 0.045 * arch, 0.013) * smoothstep(0.0, 0.3, arch)
		z -= 0.03 * _hump(ey - 0.072 - 0.03 * arch, 0.014) * smoothstep(0.0, 0.3, arch)           # the fold above
	z -= 0.025 * old * _hump(ey + 0.12 + 0.05 * absf(ex), 0.02) * _in(absf(ex), 0.17, 0.05)              # bags
	# the nose: a wedge with a flat back, a round tip, wings
	var up := clampf((0.24 - y) / 0.44, 0.0, 1.0)
	var half := lerpf(0.05, 0.085, up)
	var under := smoothstep(-0.262, -0.215, y)
	z += lerpf(0.055, 0.25, pow(up, 0.85)) * _in(x, half, 0.045) * under * smoothstep(0.34, 0.2, y)
	z += 0.04 * _hump(x, 0.08) * _hump(y + 0.165, 0.06)
	z += 0.12 * _in(Vector2(x - 0.12, (y + 0.175) * 1.1).length(), 0.05, 0.035) * under
	z -= 0.09 * _in(Vector2((x - 0.07) * 0.9, (y + 0.262) * 1.6).length(), 0.028, 0.02)
	# cheeks, and the furrow from nose to mouth
	z += (0.05 + 0.05 * maxf(smile, 0.0)) * _hump(x - 0.4, 0.15) * _hump(y + 0.1 - 0.03 * smile, 0.12)
	var fx := 0.17 + 0.42 * clampf((-0.2 - y) / 0.4, 0.0, 1.0)
	z -= (0.02 + 0.03 * old + 0.03 * maxf(smile, 0.0)) * _hump(x - fx, 0.024) * smoothstep(-0.16, -0.23, y) * smoothstep(-0.55, -0.42, y)
	z -= 0.035 * _hump(x - 0.42, 0.1) * _hump(y + 0.42, 0.13)
	# the mouth
	var wide := 0.25 + 0.06 * absf(smile)
	var line := -0.44 - 0.03 * maxf(smile, 0.0) + 2.0 * smile * x * x + 0.018 * _hump(x, 0.05)
	var d := y - line
	var lips := smoothstep(wide, wide * 0.72, x)
	var tall := 0.075 * lips * (1.0 - 0.25 * _hump(x, 0.035))
	z += 0.035 * _hump(x, 0.26) * _hump(y + 0.44, 0.13)
	if lips > 0.0:
		z += 0.07 * lips * sqrt(maxf(0.0, 1.0 - pow((d - tall * 0.5) / (tall * 0.55 + 0.002), 2.0)))
		z += 0.085 * lips * sqrt(maxf(0.0, 1.0 - pow((d + tall * 0.6) / (tall * 0.68 + 0.002), 2.0)))
	z -= 0.055 * _hump(d, 0.013) * smoothstep(wide * 1.12, wide * 0.95, x)
	z -= 0.045 * _hump(x - wide * 1.04, 0.035) * _hump(d, 0.05)                 # corners
	z -= 0.025 * _hump(x, 0.028) * _hump(y + 0.325, 0.05)
	# chin
	z -= 0.045 * _hump(x, 0.17) * _hump(y + 0.625, 0.035)
	z += 0.09 * _hump(x, 0.17) * _hump(y + 0.77, 0.11)
	# furrows of an old forehead
	for k in 2:
		z -= 0.016 * old * _hump(y - 0.44 - k * 0.09 - 0.02 * cos(x * 7.0), 0.014) * _in(x, 0.36, 0.1)
	z -= 0.03 * stern * _hump(x - 0.045, 0.014) * _hump(y - 0.3, 0.06)
	p.z += z * front
	p.x += signf(p.x) * 0.03 * _hump(x - 0.5, 0.12) * _hump(y + 0.08, 0.1)
	var n := noise.get_noise_3dv(p * 5.0)
	return p * (1.0 + 0.008 * n)


## A whole head, `size` = half its height; see skin() for o. gone: a flake off one temple.
static func head(tm: TownMesh, size: float, o: Dictionary, seed_value: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.0
	var gone: float = o.get("gone", 0.0)
	var sx: float = o.get("gone_side", 1.0)
	J.sheet(tm, 132, 96, SKIN, Vector3.BACK, Vector2(4.4, 2.8) * size * 0.7, func(u: float, v: float) -> Vector3:
		var a := u * 2.0 - 1.0
		var yaw := PI * (0.34 * a + 0.66 * a * a * a)
		var lat := lerpf(-1.42, 1.42, v) if v > 0.0 and v < 1.0 else lerpf(-PI * 0.5, PI * 0.5, v)
		var p := skin(yaw, lat, o, noise)
		if gone > 0.0:
			# struck off along a flat: the way big stone breaks
			var way := Vector3(sx * 0.75, 0.5, 0.42).normalized()
			var over := p.dot(way) - (0.72 - gone * 0.2) - 0.05 * noise.get_noise_2d(p.y * 3.5, p.x * 3.5)
			if over > 0.0:
				p -= way * over * 0.88
		return p * size)
	for side: float in [-1.0, 1.0]:      # ears: a rim that curls in on itself, a lobe
		if o.get("no_ear", 0.0) == side:
			continue
		var at := Vector3(side * 0.655, 0.04, -0.06) * size
		var rim := []
		var thick := []
		for k in 13:
			var t := k / 12.0
			var a := lerpf(-0.7, 4.4, t)
			var r := lerpf(0.21, 0.13, t)
			rim.append(at + Vector3(side * (0.09 - 0.05 * t), sin(a) * r * 1.25, -cos(a) * r * 0.8 + 0.03) * size)
			thick.append(size * lerpf(0.045, 0.022, t))
		tm.tube(rim, thick, SKIN, 9)
		tm.blob(at + Vector3(side * 0.03, -0.02, 0.0) * size, Vector3(0.06, 0.2, 0.14) * size, SKIN, 12, 8)
		tm.blob(at + Vector3(side * 0.05, -0.25, 0.04) * size, Vector3(0.05, 0.07, 0.06) * size, SKIN, 10, 6)


## A lock of stone hair: a flat strand with three furrows along it, tapering to its tip.
static func lock(tm: TownMesh, pts: Array, r: float, seed_value: int, tip := 0.25) -> void:
	var path := Kit.curve(pts, 4)
	var n := path.size() - 1
	var ref := Vector3.RIGHT if absf((path[n] - path[0]).normalized().x) < 0.8 else Vector3.BACK
	J.sheet(tm, 14, n, SKIN, Vector3.LEFT, Vector2(r * 5.0, r * 12.0), func(u: float, v: float) -> Vector3:
		var k := roundi(v * n)
		var dir := (path[mini(k + 1, n)] - path[maxi(k - 1, 0)]).normalized()
		var side := dir.cross(ref).normalized()
		var up := side.cross(dir)
		var a := u * TAU
		var rad := r * lerpf(1.0, tip, v * v) * (1.0 - 0.95 * smoothstep(0.93, 1.0, v)) * (1.0 + 0.14 * cos(a * 7.0 + seed_value))
		return path[k] + (side * cos(a) * 0.85 + up * sin(a)) * rad)


## A hand, open, palm toward +Z, wrist at the origin and fingers up. `s` = from wrist to knuckles.
## curl: how far each finger bends (forefinger first, radians a joint), thumb: how far it stands off (0 .. 1),
## arm: how much forearm is left below the wrist, in hands. cut: fingers broken off (their share that is left).
static func hand(tm: TownMesh, s: float, curl: Array, thumb: float, arm: float, seed_value: int, left := [1.0, 1.0, 1.0, 1.0], flip := 1.0) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.0
	# [height, half across, half thick]
	var form := [[-arm, 0.36, 0.33], [-arm * 0.5, 0.33, 0.29], [-0.22, 0.27, 0.215], [0.0, 0.265, 0.185], [0.14, 0.33, 0.18], [0.35, 0.42, 0.185], [0.6, 0.45, 0.17], [0.84, 0.445, 0.145], [0.98, 0.4, 0.12], [1.06, 0.3, 0.07]]
	var size_at := func(y: float) -> Vector2:
		for k in form.size() - 1:
			if y <= form[k + 1][0]:
				var t := smoothstep(0.0, 1.0, (y - form[k][0]) / (form[k + 1][0] - form[k][0]))
				return Vector2(form[k][1], form[k][2]).lerp(Vector2(form[k + 1][1], form[k + 1][2]), t)
		return Vector2(0.3, 0.07)
	var skin_at := func(u: float, v: float) -> Vector3:
		var y := lerpf(-arm, 1.06, v)
		var g: Vector2 = size_at.call(y)
		var a := u * TAU
		var c := cos(a)
		var sn := sin(a)
		var x: float = signf(sn) * pow(absf(sn), 0.8) * g.x
		var z: float = signf(c) * pow(absf(c), 0.75) * g.y
		if c > 0.0:
			var f := smoothstep(0.0, 0.5, c)
			var z2 := 0.0
			z2 -= 0.09 * _hump(x + 0.02 * flip, 0.2) * _hump(y - 0.55, 0.22)                       # the hollow
			z2 += 0.1 * _hump(x - 0.24 * flip, 0.15) * _hump(y - 0.33, 0.24)                      # ball of the thumb
			z2 += 0.055 * _hump(x + 0.27 * flip, 0.13) * _hump(y - 0.36, 0.3)
			z2 += 0.045 * _hump(y - 0.88, 0.08) * (0.6 + 0.4 * cos(x * 26.0))                      # pads under the fingers
			for q: Array in [[0.0, 0.73, 0.35, 0.10], [0.02, 0.6, 0.3, -0.25]]:                      # lines of the heart and the head
				z2 -= 0.028 * _hump(y - q[1] - q[3] * x * flip, 0.013) * _in(absf(x), q[2], 0.05)
			z2 -= 0.03 * _hump(Vector2(x - 0.3 * flip, y - 0.3).length() - 0.27, 0.013) * smoothstep(0.1, 0.2, y) * smoothstep(0.72, 0.6, y)   # and of life
			z2 -= 0.03 * (_hump(y - 0.03, 0.012) + _hump(y + 0.02, 0.01))
			z2 += 0.025 * (_hump(x - 0.05, 0.03) + _hump(x + 0.05, 0.03)) * _hump(y + 0.2, 0.2)
			z += z2 * f
		else:
			for k in 4:
				var kx := (k - 1.5) * 0.215
				z -= 0.045 * _hump(x - kx, 0.07) * _hump(y - 0.95, 0.09) + 0.016 * _hump(x - kx * lerpf(0.3, 1.0, clampf(y, 0.0, 1.0)), 0.026) * smoothstep(0.1, 0.3, y) * smoothstep(1.0, 0.85, y)
		return Vector3(x, y, z) * s * (1.0 + 0.012 * noise.get_noise_3d(x * 5.0, y * 5.0, z * 5.0))
	J.sheet(tm, 56, 64, SKIN, Vector3.LEFT, Vector2(2.2, 1.0 + arm) * s, func(u: float, v: float) -> Vector3: return skin_at.call(u, v))
	J.sheet(tm, 56, 3, SKIN, Vector3.UP, Vector2(0.8, 0.4) * s, func(u: float, v: float) -> Vector3:
		return (skin_at.call(u, 1.0) as Vector3).lerp(Vector3(0, 1.07 * s, 0), v))
	var shapes := []
	for k in 4:
		var long: float = [0.86, 0.97, 0.9, 0.7][k]
		var x := (1.5 - k) * 0.215 * flip
		var from := Vector3(x, [0.97, 1.0, 0.98, 0.9][k], 0.0)
		var spread := (1.5 - k) * 0.075 * flip
		_finger(tm, s, from, Basis(Vector3.BACK, -spread), long, [0.115, 0.12, 0.115, 0.1][k], float(curl[k]), float(left[k]), seed_value + k, shapes)
	# the thumb comes off the side of the palm, turned toward the fingers
	var stand := Basis(Vector3.BACK, -flip * lerpf(0.35, 1.0, thumb)) * Basis(Vector3.UP, -flip * 0.9)
	_finger(tm, s, Vector3(0.27 * flip, 0.22, 0.06), stand, 0.92, 0.15, 0.16, 1.0, seed_value + 9, shapes, true)
	for q: Array in shapes:
		var cap := CapsuleShape3D.new()
		cap.radius = q[2]
		cap.height = (q[0] as Vector3).distance_to(q[1]) + q[2] * 2.0
		var up: Vector3 = ((q[1] as Vector3) - q[0]).normalized()
		tm.add_shape(cap, Transform3D(Basis(Quaternion(Vector3.UP, up)), ((q[0] as Vector3) + q[1]) * 0.5), "stone")
	var body := BoxShape3D.new()
	body.size = Vector3(0.84, 1.05, 0.28) * s
	tm.add_shape(body, Transform3D(Basis(), Vector3(0, 0.52 * s, 0)), "stone")
	if arm > 0.05:
		var fore := CylinderShape3D.new()
		fore.radius = 0.31 * s
		fore.height = arm * s
		tm.add_shape(fore, Transform3D(Basis(), Vector3(0, -arm * s * 0.5, 0)), "stone")


## One finger: three bones, thick at the joints, creased inside, a nail outside.
static func _finger(tm: TownMesh, s: float, from: Vector3, turn: Basis, long: float, r: float, curl: float, left: float, seed_value: int, shapes: Array, is_thumb := false) -> void:
	var share := [0.46, 0.3, 0.24] if not is_thumb else [0.42, 0.33, 0.25]
	var n := 30
	var path := PackedVector3Array()
	var p := from
	var bend := curl * 0.35
	path.append(p)
	var marks := [p]
	for k in n:
		var t := (k + 0.5) / n
		var at := 0.0
		bend = curl * 0.35
		for j in 2:
			at += share[j]
			bend += curl * smoothstep(at - 0.05, at + 0.05, t)
		p += turn * Vector3(0, cos(bend), sin(bend)) * long / n
		path.append(p)
		if k == int(n * 0.46) or k == int(n * 0.76) or k == n - 1:
			marks.append(p)
	var stop := int(n * left)
	var whole := stop >= n
	var ring := func(u: float, v: float) -> Vector3:
		var f := v * stop
		var i := mini(int(f), stop - 1)
		var c := path[i].lerp(path[i + 1], f - i)
		var dir := (path[mini(i + 2, n)] - path[maxi(i - 1, 0)]).normalized()
		var side := (turn * Vector3.RIGHT).normalized()
		var out := side.cross(dir).normalized()             # toward the palm
		var t := f / n
		var rad := r * lerpf(1.0, 0.8, t)
		for j: float in [share[0], share[0] + share[1]]:
			rad *= 1.0 + 0.1 * _hump(t - j, 0.045)
		if whole:
			rad *= sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, (t - 0.88) / 0.12), 2.4)))
		var a := u * TAU
		var inner := maxf(cos(a), 0.0)
		var g := 1.0
		for j: float in [0.06, share[0], share[0] + share[1]]:
			g -= 0.13 * _hump(t - j, 0.013) * inner
			g += 0.0 if inner > 0.0 else 0.05 * _hump(t - j, 0.04) * sin(t * 260.0) * -cos(a)
		g += 0.1 * inner * (_hump(t - 0.23, 0.12) + _hump(t - 0.62, 0.08) + _hump(t - 0.9, 0.07))
		if not whole and v > 0.97:
			g *= 0.9
		return (c + (side * sin(a) * 0.96 + out * cos(a)) * rad * g) * s
	J.sheet(tm, 18, 44, SKIN, Vector3.LEFT, Vector2(TAU * r, long * left) * s, ring)
	if whole:
		# the nail, set in its bed
		var tip := path[n - 2]
		var dir := (path[n] - path[n - 3]).normalized()
		var side := (turn * Vector3.RIGHT).normalized()
		var out := side.cross(dir).normalized()
		J.sheet(tm, 8, 8, PALE, (-out), Vector2(r * 1.3, r * 1.9) * s, func(u: float, v: float) -> Vector3:
			var a := (u - 0.5) * 1.9
			var w := r * 0.8 * sqrt(maxf(0.0, 1.0 - pow(absf(v * 2.0 - 1.0), 3.4) * 0.92))
			return (tip + dir * (v - 0.62) * r * 2.0 + side * sin(a) * w - out * (r * lerpf(0.84, 0.6, v) * (0.55 + 0.45 * cos(a)) + r * 0.055)) * s)
	else:      # a clean break, rough inside
		J.sheet(tm, 18, 3, PALE, path[stop] - path[stop - 1], Vector2(r, r) * s, func(u: float, v: float) -> Vector3:
			var e: Vector3 = ring.call(u, 1.0)
			return e.lerp(path[stop] * s, v) + (path[stop] - path[stop - 1]).normalized() * s * r * 0.5 * v * (0.6 + 0.6 * sin(u * 19.0)) )
	for k in marks.size() - 1:
		if float(k + 1) / 3.0 <= left + 0.2:
			shapes.append([marks[k] * s, marks[k + 1] * s, r * s * 0.95])


## The king in the sunken court: down to the shoulders in the floor, his crown a town wall
## with sixteen doors, one hand held to his ear. Origin: the floor under his chin.
static func king(tm: TownMesh, size: float, low: Callable) -> void:
	var r := J.dice(1616)
	tm.push(Transform3D(Basis.from_euler(Vector3(deg_to_rad(-5), 0, deg_to_rad(-9))), Vector3(0, size * 1.02, 0)))
	head(tm, size, {"stern": 0.25, "old": 0.9, "wide": 0.8, "smile": -0.12, "no_ear": 0.0}, 5)
	# the beard: five rows of locks, combed down and out over the floor
	for row in 3:
		var many: int = [11, 9, 7][row]
		for k in many:
			var a := (k - (many - 1) * 0.5) / ((many - 1) * 0.5)
			var side: float = a * [1.32, 0.95, 0.6][row]
			var from := Vector3(sin(side) * 0.62, [-0.42, -0.62, -0.72][row] - 0.2 * (1.0 - absf(a)) * (1.0 if row == 0 else 0.4) + 0.42 * absf(a) * absf(a) * (1.0 if row == 0 else 0.3), cos(side) * 0.66 + [0.0, 0.03, 0.1][row])
			var l: float = (1.0 - 0.35 * absf(a)) * r.randf_range(0.9, 1.1) * [0.62, 0.72, 0.8][row]
			var way := Vector3(sin(side) * 0.35, -1.0, cos(side) * 0.3)
			var sway := r.randf_range(0.05, 0.09) * (1.0 if k % 2 else -1.0)
			var across := Vector3(cos(side), 0, -sin(side))
			lock(tm, [from * size, (from + way * l * 0.33 + across * sway) * size, (from + way * l * 0.66 - across * sway) * size, (from + way * l + across * sway * 1.4 + Vector3(0, 0, 0.06)) * size], size * r.randf_range(0.085, 0.105), 60 + row * 20 + k, 0.35)
	# moustache
	for sx: float in [-1.0, 1.0]:
		lock(tm, [Vector3(sx * 0.02, -0.325, 0.99) * size, Vector3(sx * 0.16, -0.36, 0.95) * size, Vector3(sx * 0.32, -0.47, 0.8) * size, Vector3(sx * 0.4, -0.66, 0.7) * size, Vector3(sx * 0.35, -0.84, 0.75) * size], size * 0.07, 130 + int(sx), 0.3)
	# hair to the shoulders, from under the crown back
	for k in 19:
		var a := lerpf(1.18, TAU - 1.18, k / 18.0)
		var q := Vector3(sin(a) * 0.71, 0.4, cos(a) * 0.8)
		var side_on := absf(sin(a))
		var wave := 0.06 * (1.0 if k % 2 else -1.0)
		var across := Vector3(cos(a), 0, -sin(a))
		var out := Vector3(sin(a), 0, cos(a))
		lock(tm, [(q - out * 0.04) * size, (q + Vector3(0, -0.4, 0) + out * 0.08 + across * wave) * size, (q + Vector3(0, -0.85, 0) + out * 0.02 - across * wave) * size, (q + Vector3(0, -1.35, 0) + out * 0.12 * side_on + across * wave) * size],
			size * 0.14, 160 + k, 0.55)
	_wall_crown(tm, size)
	tm.pop()
	# shoulders under a mantle, just clear of the floor
	J.sheet(tm, 48, 14, SKIN, Vector3.UP, Vector2(5.0, 1.6) * size, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var t := v
		var reach := lerpf(1.0, 0.24, t)
		var fold := 0.035 * sin(a * 13.0 + 2.0 * sin(a * 3.0)) * (1.0 - t * 0.7)
		var y := lerpf(-0.35, 0.42, pow(t, 0.62)) + 0.12 * absf(sin(a)) * sin(t * PI)
		return Vector3(sin(a) * reach * 1.62, y + fold * 0.5, cos(a) * reach * 0.86 - 0.12) * size * (1.0 + fold))
	for e: Array in [[Vector3(0, 0.95, 0), 0.78], [Vector3(0, 1.45, 0), 0.72], [Vector3(0.7, 0, -0.1), 0.42], [Vector3(-0.7, 0, -0.1), 0.42]]:
		var ball := SphereShape3D.new()
		ball.radius = size * float(e[1])
		tm.add_shape(ball, Transform3D(Basis(), (e[0] as Vector3) * size), "stone")
	# the hand behind his ear, to hear it better
	tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(18)) * Basis(Vector3.RIGHT, deg_to_rad(6)) * Basis(Vector3.BACK, deg_to_rad(10)), Vector3(1.28, 0.28, -0.16) * size))
	hand(tm, size * 0.78, [0.5, 0.46, 0.44, 0.5], 0.1, 0.7, 77, [1.0, 1.0, 1.0, 0.6], -1.0)
	tm.pop()


## A crown that is a town wall: sixteen doors in it, battlements, four towers, a piece gone.
static func _wall_crown(tm: TownMesh, size: float) -> void:
	var at := func(a: float, y: float, out: float) -> Vector3:
		return Vector3(sin(a) * (0.74 + out), y, cos(a) * (0.83 + out)) * size
	var broken := func(a: float) -> float:        # how much is left standing there
		return 1.0 - 0.75 * smoothstep(0.42, 0.2, absf(wrapf(a - 5.35, -PI, PI)))
	var foot := 0.4
	var tall := 0.42
	# the band, inside and out, and its walk
	for ring: Array in [[0.03, 0.02, 1.0], [-0.06, 0.02, -1.0]]:
		J.sheet(tm, 64, 5, PALE, Vector3.LEFT, Vector2(4.8, tall) * size, func(u: float, v: float) -> Vector3:
			return at.call(u * TAU, foot + tall * v * broken.call(u * TAU), ring[0] + (0.05 if v < 0.15 and ring[2] > 0.0 else 0.0) + v * 0.05))
	J.sheet(tm, 64, 1, PALE, Vector3.UP, Vector2(4.8, 0.1) * size, func(u: float, v: float) -> Vector3:
		return at.call(u * TAU, foot + tall * broken.call(u * TAU), lerpf(-0.01, 0.08, v)))
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		var stand: float = broken.call(a)
		var face := Basis(Vector3.UP, atan2(sin(a) * 0.83, cos(a) * 0.74))
		tm.push(Transform3D(face, at.call(a, foot, 0.055)))
		if stand > 0.9:      # a door: jambs, a round head, dark inside
			var w := 0.062 * size
			var h := 0.2 * size
			var pts := [Vector3(-w, 0.05 * size, 0)]
			for j in 9:
				var b := PI - PI * j / 8.0
				pts.append(Vector3(cos(b) * w, h + sin(b) * w, 0.012 * size))
			pts.append(Vector3(w, 0.05 * size, 0))
			var thick := []
			thick.resize(pts.size())
			thick.fill(0.017 * size)
			tm.tube(pts, thick, PALE, 6)
			for j in range(1, pts.size() - 2):
				tm.tri(pts[0] + Vector3(0, 0, 0.006) * size, pts[j + 1] + Vector3(0, 0, -0.006) * size, pts[j] + Vector3(0, 0, -0.006) * size, "ancient_dark", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
		tm.pop()
	for k in 32:      # merlons
		var a := TAU * k / 32.0
		if k % 8 == 4 or broken.call(a) < 0.97 or k == 11:
			continue
		var face := Basis(Vector3.UP, atan2(sin(a) * 0.83, cos(a) * 0.74))
		tm.push(Transform3D(face, at.call(a, foot + tall, 0.035)))
		Stones.block(tm, Vector3(0, 0.045, 0) * size, Vector3(0.095, 0.11, 0.09) * size, "ancient_cut", Vector3.ZERO, 3, 0.03)
		tm.pop()
	for k in 4:      # towers
		var a := TAU * (k * 8 + 4) / 32.0
		if broken.call(a) < 0.9:
			continue
		var c: Vector3 = at.call(a, foot - 0.02, 0.05)
		J.turned(tm, c, [Vector2(0.0, 0.0), Vector2(0.125, 0.0), Vector2(0.115, 0.06), Vector2(0.105, 0.5), Vector2(0.135, 0.56), Vector2(0.135, 0.66), Vector2(0.1, 0.67), Vector2(0.0, 0.66)].map(func(q: Vector2) -> Vector2: return q * size), 16, PALE)
		for j in 5:
			var d := Vector3(sin(TAU * j / 5.0 + a), 0, cos(TAU * j / 5.0 + a))
			Stones.block(tm, c + (d * 0.115 + Vector3(0, 0.7, 0)) * size, Vector3(0.06, 0.09, 0.05) * size, "ancient_cut", Vector3(0, rad_to_deg(atan2(d.x, d.z)), 0), 2, 0.02)


## The smiling one, lying on her cheek where she fell: eyes wide, plaits, a wreath, the neck snapped.
## Origin: the middle of the head, already laid down by whoever calls.
static func smiler(tm: TownMesh, size: float) -> void:
	head(tm, size, {"open": 1.0, "smile": 0.6, "wide": 0.35}, 6)
	# hair parted in the middle and drawn back in ropes
	for sx: float in [-1.0, 1.0]:
		for k in 9:
			var t := k / 8.0
			var y := lerpf(0.98, 0.32, t)
			var z := lerpf(0.36, 0.42, t) if k < 6 else 0.36
			var x := lerpf(0.03, 0.62, sin(t * PI * 0.5))
			lock(tm, [Vector3(sx * x, y - 0.02, z) * size, Vector3(sx * (x * 0.75 + 0.2), y + 0.06 * (1.0 - t), z * 0.35) * size, Vector3(sx * 0.5 * (0.6 + 0.4 * t), lerpf(0.7, 0.2, t), -0.45) * size, Vector3(sx * 0.18, lerpf(0.4, -0.05, t), -0.86) * size],
				size * 0.105, 300 + k + int(sx) * 20, 0.8)
		# a plait before the ear
		var plait := Kit.curve([Vector3(sx * 0.66, 0.34, 0.2) * size, Vector3(sx * 0.74, -0.1, 0.24) * size, Vector3(sx * 0.62, -0.55, 0.26) * size, Vector3(sx * 0.5, -1.05, 0.2) * size], 7)
		for strand in 3:
			var pts := []
			var thick := []
			for k in plait.size():
				var b := k * 0.95 + strand * TAU / 3.0
				pts.append(plait[k] + Vector3(0.0, 0.02 * cos(b * 2.0), 0.055 * cos(b)) * size + Vector3(sx * 0.04 * sin(b * 2.0), 0, 0) * size)
				thick.append(size * 0.05)
			tm.tube(pts, thick, SKIN, 8)
		Stones.block(tm, Vector3(sx * 0.5, -1.05, 0.2) * size, Vector3(0.16, 0.1, 0.16) * size, "ancient_cut", Vector3.ZERO, 3, 0.03)
	# and down the back of her head
	for k in 15:
		var a := lerpf(1.5, TAU - 1.5, k / 14.0)
		var out := Vector3(sin(a) * 0.72, 0, cos(a) * 0.8)
		var across := Vector3(cos(a), 0, -sin(a)) * 0.05 * (1.0 if k % 2 else -1.0)
		lock(tm, [(out * 0.15 + Vector3(0, 0.99, 0)) * size, (out * 0.68 + Vector3(0, 0.74, 0) + across) * size, (out * 1.02 + Vector3(0, 0.2, 0) - across) * size, (out * 0.92 + Vector3(0, -0.35, 0) + across) * size, (out * 0.62 + Vector3(0, -0.72, 0)) * size],
			size * 0.17, 400 + k, 0.5)
	# wreath of leaves
	for k in 26:
		var a := lerpf(-1.7, 1.7, k / 25.0)
		var q := Vector3(sin(a) * 0.7, 0.62 + 0.03 * sin(k * 2.1), cos(a) * 0.72) * size
		var out := Vector3(sin(a), 0.25, cos(a)).normalized()
		var along := Vector3(cos(a), 0.45 if k % 2 else -0.45, -sin(a)).normalized()
		tm.push(Transform3D(Basis(along, out, along.cross(out)).orthonormalized(), q + out * 0.02 * size))
		J.sheet(tm, 8, 4, PALE, Vector3.UP, Vector2(0.3, 0.12) * size, func(u: float, v: float) -> Vector3:
			var w := 0.062 * sin(pow(u, 0.75) * PI)
			var e := v * 2.0 - 1.0
			return Vector3((u - 0.5) * 0.3, 0.035 * (1.0 - e * e) - 0.02 * _hump(e, 0.15) + 0.03 * u, e * w) * size, true)
		tm.pop()
	# the neck, and where it snapped
	var noise := FastNoiseLite.new()
	noise.seed = 4
	J.sheet(tm, 30, 12, SKIN, Vector3.LEFT, Vector2(2.6, 0.8) * size, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var end := -1.45 - 0.16 * sin(a * 2.0 + 0.6) - 0.1 * sin(a * 5.0)
		var y := lerpf(-0.5, end, v)
		var rad := lerpf(0.42, 0.4, v) + 0.03 * _hump(y + 1.12, 0.05)
		return Vector3(sin(a) * rad, y, cos(a) * rad - 0.12) * size)
	J.sheet(tm, 30, 6, "ancient_smooth", Vector3.DOWN, Vector2(0.8, 0.8) * size, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var end := -1.45 - 0.16 * sin(a * 2.0 + 0.6) - 0.1 * sin(a * 5.0)
		var rad := 0.4 * (1.0 - v)
		return Vector3(sin(a) * rad, lerpf(end, -1.5, v) + 0.12 * sin(v * PI) * noise.get_noise_2d(sin(a) * v * 90.0, cos(a) * v * 90.0) * 3.0, cos(a) * rad - 0.12) * size)
	for e: Array in [[Vector3(0, 0.15, -0.05), 0.78], [Vector3(0, -0.4, 0.05), 0.55], [Vector3(0, -1.0, -0.1), 0.42]]:
		var ball := SphereShape3D.new()
		ball.radius = size * float(e[1])
		tm.add_shape(ball, Transform3D(Basis(), (e[0] as Vector3) * size), "stone")

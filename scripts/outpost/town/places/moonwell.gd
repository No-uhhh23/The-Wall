extends RefCounted
## The Moonwell: a pool that somebody long ago set a broken moon over. The crescent stands in the far edge of the
## basin and the still water makes the other half of it. Round the rim go the moon's faces, dark to full to dark;
## on the low side the water slips out over a worn lip, and that is where the town's stream begins. The pale
## mushrooms grow, never where anyone planted them. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const AT := Vector2(68.0, -178.0)
const LIP := 1.12          # the low side (radians, x to z): the way the water leaves
const HORN := -PI / 2      # the far side, where the crescent stands


static func draw(tm: TownMesh, h: Callable) -> void:
	tm.push_at(TownBuilder.spring())
	_rim(tm)
	var low := func(x: float, z: float) -> float: return float(h.call(x, z)) - TownBuilder.spring().y      # over the well's own floor
	_floor(tm, low)
	_crescent(tm)
	_lip(tm, low)
	tm.pop()
	_mushrooms(tm, h)


static func _rim(tm: TownMesh) -> void:
	var r := J.dice(8300)
	tm.lathe(Vector3(0, -0.24, 0), [Vector2(0, -0.5), Vector2(4.3, -0.5), Vector2(4.4, 0.42), Vector2(3.95, 0.44), Vector2(3.9, 0.0), Vector2(0, 0.0)], 26, "stone_dark", Vector3.ZERO, true)
	var n := 24
	for k in n:
		var a := TAU * (k + 0.5) / n
		var out := Vector3(cos(a), 0, sin(a))
		var low := absf(wrapf(a - LIP, -PI, PI)) < 0.17
		var far := absf(wrapf(a - HORN, -PI, PI)) < 0.3
		var tall := 0.42 if low else (0.98 if far else r.randf_range(0.62, 0.74))
		var tang := TAU * 4.36 / n
		tm.push(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, r.randf_range(-0.12, -0.05)), out * 4.3))      # +X outward, each leaning out like a petal
		Stones.block(tm, Vector3(0, tall * 0.5 - 0.28, 0), Vector3(0.78, tall + 0.1, tang - 0.02), "ancient_cut", Vector3(r.randfn(0, 1.5), r.randfn(0, 1.5), 0), 6, 0.07, -0.12)
		if k % 3 == 1 and not low:      # a face of the moon, cut in the outer side
			var phase := float(k / 3) / 7.0      # 0 dark, .5 full, 1 dark
			tm.push(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.405, tall * 0.5 - 0.2, 0)))
			J.turned_flat(tm, Vector3.ZERO, 0.17, 0.02, "ancient_dark")
			_phase(tm, 0.145, phase)
			tm.pop()
		tm.pop()
	# a step to kneel on, all the way round but broken
	for k in 26:
		var a := TAU * (k + 0.2) / 26.0
		if absf(wrapf(a - LIP, -PI, PI)) < 0.36 or r.randf() < 0.1:
			continue
		Stones.block(tm, Vector3(cos(a) * 5.02, 0.02, sin(a) * 5.02), Vector3(0.72, 0.36, TAU * 5.02 / 26.0 - 0.03), "stone_big_cut" if r.randf() < 0.25 else "ancient_cut", Vector3(r.randfn(0, 2.0), -rad_to_deg(a) + r.randfn(0, 2.5), r.randfn(0, 2.0)), 4, 0.07)


## The lit part of the moon at one phase, as a flat inlay looking along +Z.
static func _phase(tm: TownMesh, rad: float, phase: float) -> void:
	var lit := 1.0 - absf(phase * 2.0 - 1.0)
	if lit < 0.06:
		return
	var way := 1.0 if phase <= 0.5 else -1.0
	var inner := 1.0 - 2.0 * lit
	var prev := []
	for k in 11:
		var a := lerpf(-PI / 2, PI / 2, k / 10.0)
		var x0 := cos(a) * rad * inner * way
		var x1 := cos(a) * rad * way
		var now := [Vector3(x0, sin(a) * rad, 0.024), Vector3(x1, sin(a) * rad, 0.024)]
		if k > 0:
			var f := [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK]
			if way > 0.0:
				tm.quad(prev[0], prev[1], now[1], now[0], "steel", [], f)
			else:
				tm.quad(prev[1], prev[0], now[0], now[1], "steel", [], f)
		prev = now


static func _floor(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(8320)
	for row in 4:      # moons lying in the ground: rings that are thick on one side and run out on the other
		var rad := 5.75 + row * 0.56
		var n := int(TAU * rad / 0.72)
		for k in n:
			var a := TAU * (k + 0.5 * (row % 2)) / n
			var near := 0.5 + 0.5 * cos(a - PI * 0.42)
			if near < 0.08 + row * 0.2 + r.randf_range(-0.08, 0.1):
				continue
			var p := Vector3(cos(a) * rad, 0, sin(a) * rad)
			p.y = float(h.call(AT.x + p.x, AT.y + p.z)) - 0.035 + r.randf_range(-0.015, 0.01)
			if p.y < -0.12:
				continue      # (the stream)
			Stones.block(tm, p, Vector3(0.53, 0.14, TAU * rad / n - 0.04), "ancient_cut" if (row + k / 9) % 3 else "stone_dark_cut", Vector3(r.randfn(0, 1.8), -rad_to_deg(a) + r.randfn(0, 2.5), r.randfn(0, 1.8)), 2, 0.08)


## One great curved stone, carved thin at its horns. One horn broke long ago and lies in the grass.
static func _crescent(tm: TownMesh) -> void:
	var big := 2.75
	var tip0 := -0.32 * PI
	var tip1 := 1.12 * PI
	tm.push(Transform3D(Basis(Vector3.UP, 0.05) * Basis(Vector3.BACK, 0.2) * Basis(Vector3.RIGHT, -0.04), Vector3(cos(HORN) * 4.25, 2.95, sin(HORN) * 4.25)))
	# drawn from the lower right horn, down round the belly, up to the left one
	var section := func(t: float) -> Array:
		var a := lerpf(-tip0 + PI * 0.02, -tip1 - PI * 0.0, t)
		var fat := pow(maxf(sin(PI * clampf(t * 0.94 + 0.0, 0.0, 1.0)), 0.0), 0.75)
		return [a, 0.13 + 0.88 * fat, 0.1 + 0.27 * fat]
	var skin := func(u: float, v: float) -> Vector3:
		var s: Array = section.call(u)
		var a: float = s[0]
		var q := TAU * v
		var cx := signf(cos(q)) * pow(absf(cos(q)), 0.62)
		var cz := signf(sin(q)) * pow(absf(sin(q)), 0.62)
		var chip := 1.0 + 0.045 * sin(u * 61.0 + q * 2.0) * sin(u * 23.0 + 1.0) + 0.03 * sin(q * 5.0 + u * 90.0)
		chip -= 0.12 * exp(-pow((u - 0.31) / 0.018, 2.0)) * maxf(cx, 0.0) + 0.16 * exp(-pow((u - 0.72) / 0.025, 2.0)) * maxf(-cx, 0.0)      # bites out of either edge
		var rad: float = big - s[1] * 0.5 + cx * s[1] * 0.5 * chip
		return Vector3(cos(a) * rad, sin(a) * rad, cz * s[2] * chip)
	J.sheet(tm, 64, 24, "ancient_statue", Vector3.BACK, Vector2(11.0, 2.4), skin, false)
	for e: float in [0.0, 1.0]:      # the ends closed: one worn to a point, one snapped off square and rough
		var s: Array = section.call(e)
		var c: Vector3 = Vector3(cos(s[0]), sin(s[0]), 0) * (big - s[1] * 0.5)
		var on: Vector3 = Vector3(-sin(s[0]), cos(s[0]), 0) * (1.0 if e == 0.0 else -1.0)
		J.sheet(tm, 24, 5, "ancient_statue", on, Vector2(1.0, 0.5), func(u: float, v: float) -> Vector3:
			var p: Vector3 = skin.call(e, u)
			var high := 0.36 * (1.0 - v * v) if e == 0.0 else (0.06 + 0.05 * sin(u * 20.0) * v) * (1.0 - pow(v, 6.0))
			return c.lerp(p, v) + on * high, true)
	# rows of small pits along its face, one for every night, and a silver vein let into it
	for k in 27:
		var t := 0.1 + 0.8 * k / 26.0
		var s: Array = section.call(t)
		var p: Vector3 = Vector3(cos(s[0]), sin(s[0]), 0) * (big - s[1] * 0.26)
		tm.push(Transform3D(Basis(), p + Vector3(0, 0, s[2] * 0.985)))
		J.turned_flat(tm, Vector3.ZERO, 0.035 + 0.03 * sin(PI * t), 0.014, "ancient_dark" if k % 7 else "steel")
		tm.pop()
	tm.pop()
	for s: float in [-1.0, 1.0]:      # the stones it is wedged between
		Stones.block(tm, Vector3(s * 0.95 + 0.4, 0.1, -4.95), Vector3(0.8, 0.95, 0.6), "ancient_cut", Vector3(-12, s * 9.0, s * 5.0), 6, 0.09, 0.2)      # (behind it: from the pool you see the whole foot)
		tm.herb("ivy", Vector3(s * 1.0 + 0.4, 0.5, -4.7), 0.9, s)
	tm.add_shape(TownMesh.box_shape(Vector3(4.6, 3.4, 0.7)), Transform3D(Basis(), Vector3(0, 1.7, -4.25)), "stone")


## Where the water leaves. The bank is walled up under the basin there, and the lip is worn to a shine.
static func _lip(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(8340)
	for row in 5:
		var y := -1.45 + row * 0.33
		for k in 19:
			var a := LIP + (k - 9 + 0.5 * (row % 2)) * 0.13
			var rad := 4.62 - row * 0.07 + r.randf_range(-0.05, 0.07)
			if float(h.call(AT.x + cos(a) * (rad + 0.5), AT.y + sin(a) * (rad + 0.5))) > y + 0.3:
				continue
			Stones.block(tm, Vector3(cos(a) * rad, y + 0.14, sin(a) * rad), Vector3(0.6, 0.33, 0.13 * rad - 0.02), "ancient_cut" if r.randf() < 0.6 else "stone_dark_cut", Vector3(r.randfn(0, 2), -rad_to_deg(a) + r.randfn(0, 3), r.randfn(0, 2)), 3, 0.1)
	tm.push(Transform3D(Basis(Vector3.UP, -LIP), Vector3(cos(LIP) * 4.55, 0.0, sin(LIP) * 4.55)))
	Stones.block(tm, Vector3(0.05, 0.05, 0), Vector3(1.25, 0.3, 1.5), "ancient_cut", Vector3(0, 0, -4), 6, 0.05)
	for s: float in [-1.0, 1.0]:      # what it falls between
		Stones.block(tm, Vector3(0.15, 0.22, s * 0.98), Vector3(1.0, 0.7, 0.62), "ancient_cut", Vector3(s * 5.0, s * 8.0, -3), 6, 0.1)
		Stones.block(tm, Vector3(0.95, -0.62, s * 1.55), Vector3(0.9, 0.7, 0.8), "stone_dark_cut", Vector3(6, s * 30.0, 8), 5, 0.13)
	Stones.block(tm, Vector3(1.0, -0.62, 0.15), Vector3(0.6, 0.24, 0.5), "stone_dark_cut", Vector3(4, 25, 5), 4, 0.13)
	tm.pop()
	for k in 9:
		var a := LIP + (0.34 + 0.1 * (k / 2)) * (1.0 if k % 2 else -1.0)
		var d := 5.0 + 0.45 * (k % 3)
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		p.y = float(h.call(AT.x + p.x, AT.y + p.z)) - 0.03
		if p.y > -0.4:
			tm.herb(["bells", "spikes", "daisy"][k % 3], p, r.randf_range(0.8, 1.15), a, Color(0.8, 0.86, 0.95))


## The fall itself: a thin sheet over the lip, in three strands.
static func finish(root: Node3D, _h: Callable) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Vector3(0, 0, 1)
	for f in 3:
		var z: float = [-0.36, 0.02, 0.4][f]
		var half: float = [0.2, 0.17, 0.24][f]
		var pts := []
		for i in 13:
			var t := i / 12.0
			var q := clampf((t - 0.42) / 0.58, 0.0, 1.0)
			pts.append([Vector3(-0.72 + 1.42 * minf(t / 0.42, 1.0) + 0.4 * q, 0.235 - 0.03 * minf(t / 0.42, 1.0) - 0.7 * q * q, z), half * (1.0 - 0.25 * q), t])
		for i in 12:
			var a: Array = pts[i]
			var b: Array = pts[i + 1]
			var v := [a[0] - side * a[1], a[0] + side * a[1], b[0] + side * b[1], b[0] - side * b[1]]
			for e: Array in [[v[0], 0.0, a[2]], [v[1], 1.0, a[2]], [v[2], 1.0, b[2]], [v[0], 0.0, a[2]], [v[2], 1.0, b[2]], [v[3], 0.0, b[2]]]:
				st.set_uv(Vector2(e[1], e[2]))
				st.set_uv2(Vector2(f, 0))
				st.set_normal(Vector3(0.6, 0.8, 0))
				st.add_vertex(e[0])
	var mi := MeshInstance3D.new()
	mi.name = "MoonwellFall"
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/spill.gdshader")
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	mi.transform = Transform3D(Basis(Vector3.UP, -LIP), Vector3(AT.x + cos(LIP) * 4.55, TownBuilder.spring().y, AT.y + sin(LIP) * 4.55))
	root.add_child(mi)


# ---------------------------------------------------------------- the mushrooms

## They come up in families: one old one gone flat and split, a few grown, a crowd of buttons at their feet.
static func _mushrooms(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(8360)
	var c := Vector3(AT.x, 0, AT.y)
	# families: [angle, distance, how many, how tall the old one is]
	for f: Array in [[0.42, 6.75, 9, 0.62], [1.9, 6.6, 6, 0.36], [2.12, 7.6, 11, 0.5], [2.62, 6.9, 7, 0.78], [3.6, 6.8, 8, 0.42], [4.35, 5.7, 5, 0.3], [5.15, 5.9, 10, 0.55], [5.75, 7.3, 4, 0.34]]:
		var at := c + Vector3(cos(f[0]) * f[1], 0, sin(f[0]) * f[1])
		for k in int(f[2]):
			var a := k * 2.4 + float(f[0])
			var d := 0.0 if k == 0 else 0.13 + 0.17 * sqrt(float(k)) * (0.6 + float(f[3]))
			var tall := float(f[3]) if k == 0 else float(f[3]) * (0.72 if k < 3 else r.randf_range(0.16, 0.42))
			var foot := Kit.on(h, at.x + cos(a) * d, at.z + sin(a) * d)
			if foot.y < TownBuilder.spring().y - 0.12:
				continue      # (in the stream)
			_mushroom(tm, foot, tall, r, 2 if k == 0 else (1 if k < 4 else 0), Vector3(cos(a), 0, sin(a)) * 0.3)
	# and brackets climbing the shaded side of two of the standing stones
	for q: Array in [[0, 0.5], [3, -0.6], [2, 0.4]]:
		var a := TAU * int(q[0]) / 7.0
		var foot := c + Vector3(cos(a), 0, sin(a)) * 6.2
		tm.push(Transform3D(Basis(Vector3.UP, PI / 2 - a), foot + Vector3(0, float(h.call(foot.x, foot.z)), 0)))
		for k in 5:
			var w := r.randf_range(0.12, 0.25)
			_bracket(tm, Vector3(float(q[1]) * 0.45 + r.randf_range(-0.16, 0.16), 0.35 + k * 0.23, 0.25), w)
		tm.pop()


## age 0: a button, still shut; 1: grown, its hem scalloped; 2: old, turned up at the edge and split
static func _mushroom(tm: TownMesh, p: Vector3, tall: float, r: RandomNumberGenerator, age: int, lean: Vector3) -> void:
	var top := p + Vector3(lean.x * tall, tall, lean.z * tall)
	var foot := tall * (0.085 if age else 0.14) + 0.012
	var mid := p + Vector3(lean.x * tall * 0.75, tall * 0.42, lean.z * tall * 0.75)
	tm.tube([p - Vector3(0, 0.06, 0), p + Vector3(0, tall * 0.07, 0), mid, top], [foot * 1.35, foot * 1.15, foot * 0.62, foot * 0.55], "mushroom_stem", 9)
	var wide := tall * ([0.26, 0.4, 0.52][age] as float) * r.randf_range(0.88, 1.14)
	var b := Basis(Quaternion(Vector3.UP, (Vector3.UP + lean * 0.9).normalized())) * Basis(Vector3.UP, r.randf() * TAU)
	tm.push(Transform3D(b, top))
	var lobes := 5 + r.randi() % 4
	var ph := r.randf() * TAU
	# [radius, height] from the crown down over the hem and back under to the stem
	var prof: Array = [
		[[0, 0.62], [0.42, 0.55], [0.78, 0.3], [0.98, -0.06], [0.98, -0.3], [0.8, -0.34], [0.35, -0.16]],
		[[0, 0.72], [0.3, 0.62], [0.6, 0.4], [0.86, 0.12], [1.0, -0.13], [0.95, -0.18], [0.5, 0.02], [0.12, 0.05]],
		[[0, 0.2], [0.25, 0.24], [0.55, 0.2], [0.85, 0.2], [1.05, 0.33], [1.03, 0.27], [0.6, 0.06], [0.1, -0.06]]][age]
	var sides := 20 if age else 10
	J.sheet(tm, sides, prof.size() - 1, "mushroom_pale", Vector3.UP, Vector2(TAU * wide, wide * 2.0), func(u: float, v: float) -> Vector3:
		var q: Array = prof[roundi(v * (prof.size() - 1))]
		var a := TAU * u
		var hem := clampf((float(q[0]) - 0.45) / 0.55, 0.0, 1.0)
		var wave := sin(a * lobes + ph) * hem * (0.0 if age == 0 else (0.05 if age == 1 else 0.13))
		var split := -0.22 * exp(-pow(wrapf(a - ph, -PI, PI) / 0.14, 2.0)) * hem if age == 2 else 0.0
		return Vector3(cos(a), 0, sin(a)) * wide * float(q[0]) * (1.0 + wave * 0.5 + split) + Vector3(0, wide * (float(q[1]) + wave), 0), false)
	if age == 1:      # what is left of the veil it broke out of
		var y := -tall * 0.24
		tm.lathe(Vector3(0, y, 0), [Vector2(foot * 0.6, 0.03 * tall), Vector2(foot * 1.5, -0.01 * tall), Vector2(foot * 1.35, -0.045 * tall), Vector2(foot * 0.6, 0.0)], 9, "mushroom_stem")
	tm.pop()


static func _bracket(tm: TownMesh, at: Vector3, w: float) -> void:
	J.sheet(tm, 10, 5, "mushroom_pale", Vector3.UP, Vector2(w * 3.0, w), func(u: float, v: float) -> Vector3:
		var a := PI * u
		var q: Array = [[0.0, 0.34], [0.55, 0.25], [0.95, 0.03], [1.0, -0.08], [0.7, -0.1], [0.0, -0.16]][roundi(v * 5.0)]
		var wave := 1.0 + 0.07 * sin(a * 6.0)
		return at + Vector3(cos(a) * w * float(q[0]) * wave, w * float(q[1]), sin(a) * w * 0.85 * float(q[0]) * wave), false)

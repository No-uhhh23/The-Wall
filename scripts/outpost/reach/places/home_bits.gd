extends RefCounted
## What the small homes outside the town share: panes of bottle glass, and a hearth of packed field stones.
##   HomeBits.pane(room, tm, middle, out, size, mend)    (worker) notes a pane in `room`'s "panes"; HomeBits.glaze(root, panes) lays them (main)
##   HomeBits.hearth(tm, at, back, top, seed)            a fireplace against a wall, its breast going up to whatever roof there is

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
## What is kept indoors is as old as the house, only dry: every piece of clean wood is darkened by hands and smoke.
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const HANDLED := {"wood": "cabin_wood", "timber_fresh": "cabin_wood", "log": "cabin_wood", "wood_dark": "cabin_wood_dark", "timber": "cabin_wood_dark", "timber_old": "cabin_wood_dark"}
const KEPT := {"iron": "cast_iron", "iron_rust": "cast_rust", "leather": "hide_worn"}
static func handle(tm: TownMesh) -> void:
	_become(tm, HANDLED)
	_become(tm, KEPT)


static func _become(tm: TownMesh, what: Dictionary) -> void:
	for key: String in what:
		if not tm._surfaces.has(key):
			continue
		var s := tm._surf(key)
		var to := tm._surf(what[key])
		for part: String in ["v", "n", "uv"]:
			to[part].append_array(s[part])
		tm._surfaces.erase(key)


## A light indoors. It casts shadows, or it shines through the floor onto the grass outside; and it is gone before they are.
static func light(root: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := TownFx.light(root, at, color, energy, reach)
	l.shadow_enabled = true
	l.shadow_bias = 0.05
	l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	l.distance_fade_begin = 17.0      # (each of the two redraws what stands near it when somebody moves there)
	l.distance_fade_length = 8.0
	l.distance_fade_shadow = 26.0
	return l


## The lamp of the house: a ship's lantern gone dull and brown.
static func lamp(tm: TownMesh, at: Vector3, s: float) -> void:
	var was := tm.aged
	tm.aged = {"iron": "iron_rust", "brass": "iron_rust"}
	F.lantern(tm, at, "lantern", s)
	tm.aged = was


const CLAY := "clay_joint"      ## what the stones inside are bedded in
const SOOT := "ancient_dark"

static var _glass: ShaderMaterial
static var _smoke: ShaderMaterial


## A thin smoke: a poor fire, and the wind of the open land takes it at once.
static func smoke(root: Node3D, at: Vector3) -> void:
	var s := TownFx.smoke(at)
	if _smoke == null:
		_smoke = s.mesh.surface_get_material(0).duplicate()
		_smoke.set_shader_parameter("full", 0.10)
		_smoke.set_shader_parameter("thick", 0.46)
		_smoke.set_shader_parameter("by_day", 1.3)
		_smoke.set_shader_parameter("wind", Vector2(4.6, 1.7))
	s.material_override = _smoke
	s.visibility_range_end = 220.0
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # or it lies on the gable in stripes
	s.extra_cull_margin = 3.0
	root.add_child(s)


static func pane(room: TownMesh, tm: TownMesh, mid: Vector3, out: Vector3, size: Vector2, mend := false) -> void:
	if not room.has_meta("panes"):
		room.set_meta("panes", [])
	var side := Vector3.UP.cross(out).normalized()
	room.get_meta("panes").append([tm.xf * Transform3D(Basis(side * size.x, Vector3.UP * size.y, out), mid), mend])


static func glaze(root: Node3D, panes: Array) -> void:
	if panes.is_empty():
		return
	if _glass == null:
		_glass = ShaderMaterial.new()
		_glass.shader = preload("res://art/shaders/home_pane.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = panes.size()
	var mid: Vector3 = (panes[0][0] as Transform3D).origin
	for k in panes.size():
		var t: Transform3D = panes[k][0]
		mm.set_instance_transform(k, Transform3D(t.basis, t.origin - mid))
		mm.set_instance_custom_data(k, Color(fposmod(k * 0.618, 1.0), 1.0 if panes[k][1] else 0.0, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Panes"
	mmi.multimesh = mm
	mmi.material_override = _glass
	mmi.position = mid
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 220.0
	root.add_child(mmi)


## at: on the floor, at the wall; it opens toward +Z. back(y) -> how far behind `at` the wall is up there (z, negative = behind),
## top: how high the front of the breast goes before it meets the roof.
static func hearth(tm: TownMesh, at: Vector3, back: Callable, top: float, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var keys := ["fieldstone", "fieldstone_dark", "fieldstone_pale", "fieldstone", "fieldstone_dark", "fieldstone"]
	tm.push_at(at)
	var deep := 0.60
	# its floor: three flags, and the sooty bed the fire lies on
	for e: Array in [[-0.52, 0.66], [0.10, 0.60], [0.62, 0.46]]:
		Stones.block(tm, Vector3(e[0], 0.015, deep + 0.10), Vector3(e[1], 0.10, 0.52 + r.randfn(0, 0.02)), keys[r.randi() % 3], Vector3(0, r.randfn(0, 2), 0), 4, 0.08)
	tm.box(Vector3(0, 0.03, 0.28), Vector3(0.92, 0.06, 0.62), SOOT, Vector3.ZERO, false)
	# one course: stones side by side over the front, each running back into the wall, in clay
	var course := func(x0: float, x1: float, y: float, high: float, z0: float, z1: float) -> void:
		tm.box(Vector3((x0 + x1) * 0.5, y + high * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0 - 0.034, high + 0.01, z1 - z0 - 0.034), CLAY, Vector3.ZERO, false)
		var x := x0
		while x < x1 - 0.02:
			var long := r.randf_range(0.20, 0.40)
			if x1 - x - long < 0.15:
				long = x1 - x
			Stones.block(tm, Vector3(x + long * 0.5, y + high * 0.5 + r.randfn(0, 0.004), z1 - 0.10 + r.randfn(0, 0.006)), Vector3(long - 0.010, high - 0.006, 0.20),
				keys[r.randi() % keys.size()], Vector3(r.randfn(0, 1.0), r.randfn(0, 1.2), r.randfn(0, 0.9)), 4, 0.040)
			x += long
		for side: float in [-1.0, 1.0]:      # and round both corners, back to the wall
			var z := z1 - 0.20
			while z > z0 + 0.02:
				var long := r.randf_range(0.17, 0.30)
				if z - long - z0 < 0.12:
					long = z - z0
				Stones.block(tm, Vector3((x0 + 0.08) if side < 0.0 else (x1 - 0.08), y + high * 0.5, z - long * 0.5), Vector3(long - 0.010, high - 0.006, 0.16), keys[r.randi() % keys.size()], Vector3(r.randfn(0, 0.8), 90.0 * side, r.randfn(0, 0.9)), 4, 0.040)
				z -= long
	var y := 0.0
	while y < 0.98:      # the two cheeks
		var high := minf(r.randf_range(0.15, 0.23), 0.99 - y)
		if 0.99 - y - high < 0.08:
			high = 0.99 - y
		course.call(-0.78, -0.46, y, high, back.call(y), deep)
		course.call(0.46, 0.78, y, high, back.call(y), deep)
		y += high
	# black behind the fire, and up into the flue
	J.sheet(tm, 6, 5, SOOT, Vector3.BACK, Vector2(1, 1), func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 0.98, v * 1.25, 0.17 + 0.12 * v * v))
	for s: float in [-1.0, 1.0]:
		tm.box(Vector3(s * 0.446, 0.5, 0.24), Vector3(0.020, 1.0, 0.46), SOOT, Vector3.ZERO, false)
	# one great stone over the opening, hung with a cloth against the smoke
	Stones.block(tm, Vector3(0.0, 1.11, deep * 0.5 + 0.03), Vector3(1.60, 0.25, deep + 0.06), "fieldstone_sooty", Vector3(0.6, 0, 0.5), 6, 0.06)
	y = 1.23
	var first := true
	keys[0] = "fieldstone_sooty"      # where the smoke has licked out
	keys[3] = "fieldstone_sooty"
	while y < top:
		var high := r.randf_range(0.16, 0.24)
		var w := lerpf(0.72, 0.47, smoothstep(1.2, minf(top, 2.5), y))
		course.call(-w, w, y, high, back.call(y), deep - 0.03)
		if first:      # the mantel: a hatch coaming, let in over the first course
			J.beam(tm, Vector3(-0.90, y + high + 0.02, deep * 0.5 + 0.10), Vector3(0.90, y + high + 0.035, deep * 0.5 + 0.10), 0.46, 0.065, "timber_old", seed_value + 3, {"arris": 0.014, "up": Vector3.UP})
			var on := y + high + 0.06
			W.candle(tm, Vector3(-0.70, on, deep - 0.02), 0.13)
			W.jar(tm, Vector3(0.66, on, deep - 0.04), "clay", 0.6)
			W.tankard(tm, Vector3(0.44, on, deep + 0.01), 30.0)
			tm.pot("jug", Vector3(-0.42, on, deep + 0.0), seed_value + 4, 0.34)
			y += 0.06
			first = false
			keys[0] = "fieldstone"
			keys[3] = "fieldstone_dark"
		y += high
	# the fire: dogs, logs, embers, and a pot on its chain
	for x: float in [-0.27, 0.27]:
		tm.tube([Vector3(x, 0.06, 0.10), Vector3(x, 0.17, 0.14), Vector3(x, 0.17, 0.46), Vector3(x, 0.24, 0.52), Vector3(x, 0.40, 0.53)], [0.014, 0.014, 0.014, 0.016, 0.013], SOOT, 7)
		tm.tube([Vector3(x, 0.17, 0.48), Vector3(x - 0.07, 0.06, 0.55)], [0.013, 0.013], SOOT, 6)
		tm.tube([Vector3(x, 0.17, 0.48), Vector3(x + 0.07, 0.06, 0.55)], [0.013, 0.013], SOOT, 6)
		tm.blob(Vector3(x, 0.41, 0.53), Vector3(0.026, 0.026, 0.026), SOOT, 8, 6)
	for e: Array in [[0.16, 0.235, 0.065], [0.34, 0.23, 0.060], [0.25, 0.335, 0.052]]:
		Kit.limb(tm, [Vector3(-0.38, float(e[1]) + r.randfn(0, 0.02), e[0]), Vector3(0, e[1], float(e[0]) + 0.01), Vector3(0.37, float(e[1]) + r.randfn(0, 0.02), float(e[0]) + r.randfn(0, 0.03))], e[2], float(e[2]) * 0.86, "wood_dark" if float(e[1]) < 0.3 else "timber_old", seed_value + 10 + int(float(e[1]) * 100.0), 9, 0.12, 0.2)
	for k in 26:
		tm.blob(Vector3(r.randfn(0, 0.19), 0.075, r.randf_range(0.10, 0.46)), Vector3(r.randf_range(0.02, 0.045), 0.022, r.randf_range(0.02, 0.04)), "fire" if k % 4 == 0 else SOOT, 6, 4)
	tm.flame(Vector3(0, 0.20, 0.26), 0.50, 0.52)
	tm.flame(Vector3(-0.17, 0.17, 0.32), 0.34, 0.38)
	tm.flame(Vector3(0.18, 0.17, 0.30), 0.36, 0.40)
	tm.add_shape(TownMesh.box_shape(Vector3(1.6, 2.6, deep + 0.1)), Transform3D(Basis(), Vector3(0, 1.3, deep * 0.5)), "stone")
	tm.pop()


## A basket that sits: lamplight alone leaves no dark where its curved foot meets the boards, and without it, it hovers.
static func basket(tm: TownMesh, p: Vector3, contents: String, r: RandomNumberGenerator, s := 1.0) -> void:
	tm.lathe(p + Vector3(0, 0.001, 0), [Vector2(0.158 * s, 0.0), Vector2(0.150 * s, 0.0035), Vector2(0.0, 0.0035)], 20, "ancient_dark")
	W.basket(tm, p - Vector3(0, 0.004, 0), contents, r, s)


## A cushion that has been sat on: stitched along its rim, sunk in the middle, creased where it folds. (Joinery.cushion draws in to a
## point above and below, and by lamplight that point is a star.) Same terms.
static func pad(tm: TownMesh, c: Vector3, size: Vector3, mat: String, seed_value: int, _puff := 0.4) -> void:
	var h := size * 0.5
	var ph := float(seed_value % 53)
	for s: float in [1.0, -1.0]:
		J.sheet(tm, 16, 16, mat, Vector3(0, s, 0), Vector2(size.x, size.z), func(u: float, v: float) -> Vector3:
			var x := u * 2.0 - 1.0
			var z := v * 2.0 - 1.0
			var rise := pow(maxf((1.0 - pow(absf(x), 3.2)) * (1.0 - pow(absf(z), 3.2)), 0.0), 0.42)
			var sunk := 0.26 * exp(-pow((x - 0.16 * sin(ph)) / 0.42, 2.0) - pow((z - 0.2 * cos(ph)) / 0.45, 2.0)) if s > 0.0 else 0.0
			var crease := 0.055 * sin(x * 7.0 + z * 4.0 + ph) * sin(z * 6.0 - x * 2.0 + ph * 1.7) + 0.05 * (1.0 - absf(x)) * sin(z * 13.0 + ph) * absf(z)
			var draw_in := 1.0 - 0.055 * (1.0 - absf(z)) * absf(x) - 0.012 * sin(z * 19.0 + ph) * absf(x)      # its corners stand out
			var draw_in2 := 1.0 - 0.055 * (1.0 - absf(x)) * absf(z) - 0.012 * sin(x * 21.0 + ph) * absf(z)
			return c + Vector3(x * h.x * draw_in, s * h.y * rise * (1.0 - sunk + crease), z * h.z * draw_in2))
	var seam := []
	for q in 41:      # a cord sewn round it
		var g := q / 40.0 * 4.0
		var k := int(g) % 4
		var f := (g - floorf(g)) * 2.0 - 1.0
		var x: float = [f, 1.0, -f, -1.0][k]
		var z: float = [-1.0, f, 1.0, -f][k]
		seam.append(c + Vector3(x * h.x * (1.0 - 0.055 * (1.0 - absf(z)) * absf(x)), 0.0, z * h.z * (1.0 - 0.055 * (1.0 - absf(x)) * absf(z))))
	tm.tube(seam, seam.map(func(_p: Vector3) -> float: return minf(0.007, h.y * 0.12)), mat, 5)


## Seed-houses of the pennon, threaded by their necks to dry for next year's rows; between them a curl of leaf that keeps the moth off.
static func strung(tm: TownMesh, top: Vector3, r: RandomNumberGenerator) -> void:
	var line := []
	for k in 9:
		line.append(top + Vector3(0.010 * sin(k * 1.7), -0.062 * k, 0.012 * cos(k * 1.3)))
	tm.tube(line, line.map(func(_p: Vector3) -> float: return 0.0035), "rope", 5)
	for k in range(1, 9):
		for s in 2:
			var a := k * 2.3 + s * PI + r.randfn(0, 0.3)
			var out := Vector3(cos(a), 0, sin(a))
			var at: Vector3 = line[k]
			if s == 1 and k % 3 == 0:
				var leaf := []
				for q in 6:
					leaf.append(at + out * (0.055 * sin(q * 0.55)) + Vector3(0, -0.016 * q, 0))
				tm.tube(leaf, [0.003, 0.010, 0.013, 0.011, 0.007, 0.002], "cloth_moss", 4)
				continue
			var s_ := r.randf_range(0.85, 1.25)
			tm.push(Transform3D(Basis(Quaternion(Vector3.DOWN, (out * 0.8 + Vector3.DOWN * 0.75).normalized())).scaled(Vector3.ONE * s_), at))
			tm.lathe(Vector3(0, -0.092, 0), [Vector2(0.0, 0.0), Vector2(0.006, 0.014), Vector2(0.016, 0.032), Vector2(0.021, 0.050), Vector2(0.018, 0.068), Vector2(0.008, 0.082), Vector2(0.005, 0.092)], 10, ["leather", "cloth_brown", "leather"][(k + s) % 3])
			for q in 4:
				var g := TAU * q / 4.0
				var o2 := Vector3(cos(g), 0, sin(g))
				tm.tube([o2 * 0.005 + Vector3(0, -0.004, 0), o2 * 0.022 + Vector3(0, -0.028, 0), o2 * 0.0245 + Vector3(0, -0.046, 0), o2 * 0.016 + Vector3(0, -0.068, 0), o2 * 0.002 + Vector3(0, -0.090, 0)], [0.0022, 0.0022, 0.0022, 0.002, 0.0015], "cloth_deep_wine", 4)
			tm.pop()

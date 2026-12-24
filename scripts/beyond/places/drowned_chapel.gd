extends "res://scripts/beyond/places/stead.gd"
## The Chapel in the Water: it slid off the shore one night with the lamps lit, and nobody
## has put them out. Stones to step on lead to the door. The bell is under the floor now,
## and still rings when its rope is pulled.

const W := 7.6
const L := 13.0
const H := 5.6
const TILT := Vector3(7.0, 0.0, -8.5)

var _seat := Transform3D.IDENTITY
var _lamps: Array = []
var _rope := Vector3.ZERO
var _rung := -1.0
var _glow: MeshInstance3D
var _mat: StandardMaterial3D


func tint() -> Dictionary:
	return {"stone_a": Color(0.47, 0.50, 0.47), "stone_b": Color(0.33, 0.38, 0.38), "stone_c": Color(0.58, 0.58, 0.52), "moss_color": Color(0.22, 0.30, 0.13)}


func draw() -> void:
	var sea: float = -k.at.origin.y      # where the water stands, in the place's own metres
	var c := Vector3(1.0, 0, -9.0)
	_seat = Transform3D(Basis(Vector3.UP, 0.30) * Kit.Loose.turned(TILT.x, 0, TILT.z), Vector3(c.x, sea - 1.15, c.z))
	k.tm.push(_seat)
	k.fine.push(_seat)
	var key := "stone_mire_cut"
	var hw := W * 0.5
	var hl := L * 0.5
	var o := {"key": key, "course": 0.52, "longest": 2.0, "foot": -2.6, "plinth": false}
	var gable := func(u: float) -> float: return H + 0.35 + maxf(0.0, (hw - absf(u - hw)) * 1.42)
	# the front, with a door too big for the house and a wheel of a window
	k.lay(W, Kit.along(Vector3(-hw, 0, hl), Vector3(hw, 0, hl)), 0.85, func(u: float) -> float: return gable.call(u) + 0.35, [[hw, 1.15, -3.0, 2.35, true], [hw, 0.85, 5.3, 5.31, true]], o)
	k.lay(W, Kit.along(Vector3(hw, 0, -hl), Vector3(-hw, 0, -hl)), 0.85, k.broken(W, [6.2, 7.4, 5.1, 6.6, 9.0, 10.0, 8.2, 6.4], 0.5), [[hw, 0.95, 1.7, 4.6, true]], o)
	var wins := []
	for i in 4:
		wins.append([2.0 + i * 3.0, 0.62, 1.6, 3.7, true])
	k.lay(L, Kit.along(Vector3(hw, 0, hl), Vector3(hw, 0, -hl)), 0.8, H, wins, o)
	k.lay(L, Kit.along(Vector3(-hw, 0, -hl), Vector3(-hw, 0, hl)), 0.8, k.broken(L, [3.2, 4.4, 4.9, H, H, H, H, H], 0.4), wins, o)
	for sx: float in [-1.0, 1.0]:      # buttresses, weed to the height the water used to reach
		for i in 5:
			var z := -hl + 0.5 + i * 3.0
			for s in 3:
				Kit.Stones.block(k.tm, Vector3(sx * (hw + 0.75 - s * 0.16), 0.2 + s * 1.45, z), Vector3(1.05 - s * 0.26, 1.45, 0.75), key, Vector3.ZERO, 3, 0.05)
			for s in 5:
				var p := Vector3(sx * (hw + 1.0), 0.95 + rng.randf() * 0.5, z + rng.randfn(0, 0.3))
				k.fine.tube([p, p + Vector3(sx * 0.08, -0.5, 0.02), p + Vector3(sx * 0.05, -1.1, 0.05)], [0.04, 0.03, 0.01], "kelp", 4)
	# what glass is left, and stone ribs of the great window behind the altar
	for i in 4:
		for sx: float in [-1.0, 1.0]:
			if (i == 1 and sx < 0) or (i == 3 and sx > 0):
				continue
			var z := -hl + 2.0 + i * 3.0
			k.tm.box(Vector3(sx * hw, 2.75, z), Vector3(0.05, 2.5, 1.2), ["window", "glass_amber", "glass_green", "window"][(i + int(sx > 0)) % 4], Vector3.ZERO, false)
			for e: float in [-0.32, 0.32]:
				k.tm.box(Vector3(sx * hw, 2.75, z + e), Vector3(0.09, 2.9, 0.05), "iron_rust", Vector3.ZERO, false)
			for e in 5:
				k.tm.box(Vector3(sx * hw, 1.75 + e * 0.52, z), Vector3(0.09, 0.04, 1.2), "iron_rust", Vector3.ZERO, false)
	for a in 8:
		var d := Vector3(cos(a * TAU / 8.0), sin(a * TAU / 8.0), 0)
		k.tm.tube([Vector3(0, 5.31, hl) + d * 0.18, Vector3(0, 5.31, hl) + d * 0.86], [0.08, 0.07], "stone_mire", 6)
	k.tm.lathe(Vector3(0, 5.31, hl - 0.06), [Vector2(0.24, 0), Vector2(0.24, 0.10)], 10, "stone_mire")
	k.tm.box(Vector3(0, 5.31, hl - 0.05), Vector3(1.75, 1.75, 0.04), "glass_amber", Vector3.ZERO, false)
	# the roof: half its slates, all its rafters
	k.tm.push(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO))
	k.roof(L, W, H, W * 0.70, 0.45, "slate", func(u: float, v: float) -> bool: return _gone(u, v), 0.16)
	k.tm.pop()
	for i in 7:
		var z := -hl + 1.0 + i * 1.85
		for sx: float in [-1.0, 1.0]:
			k.pole(Vector3(sx * (hw - 0.1), H - 0.1, z), Vector3(0, H + W * 0.70 - 0.35, z), 0.13, 0.11, "timber_old", null, 7, 0.01)
		k.pole(Vector3(-hw + 0.2, H + 0.55, z), Vector3(hw - 0.2, H + 0.55, z), 0.12, 0.12, "timber_old", null, 7, 0.01)
	# the bellcote on the front gable: an empty arch, a thorn tree growing in it
	for sx: float in [-1.0, 1.0]:
		k.tm.push(Transform3D(Basis(), Vector3(sx * 0.95, 10.9, hl)))
		for s in 4:
			Kit.Stones.block(k.tm, Vector3(0, s * 0.62, 0), Vector3(0.62, 0.60, 0.8), key, Vector3(0, rng.randfn(0, 2), 0), 3, 0.05)
		k.tm.pop()
	for i in 7:
		var a := PI * (i + 0.5) / 7.0
		k.tm.push(Transform3D(Basis(Vector3.BACK, a - PI * 0.5), Vector3(cos(a) * 0.98, 13.05 + sin(a) * 0.98, hl)))
		Kit.Stones.block(k.tm, Vector3.ZERO, Vector3(0.50, 0.55, 0.85), key, Vector3.ZERO, 3, 0.04)
		k.tm.pop()
	k.tm.box(Vector3(0, 14.9, hl), Vector3(0.14, 1.5, 0.14), "iron_rust", Vector3(0, 0, 9), false)
	k.tm.box(Vector3(-0.05, 15.1, hl), Vector3(0.75, 0.12, 0.12), "iron_rust", Vector3(0, 0, 9), false)
	k.fine.herb("bush", Vector3(0.1, 10.8, hl), 1.1, 0.4)
	# the floor: flags, drowned at the altar end, dry by the door; pews that floated and settled as they pleased
	k.tm.box(Vector3(0, -0.35, 0), Vector3(W - 0.6, 0.5, L - 0.6), "flagstone", Vector3.ZERO, false)
	k._box_shape(Vector3(0, -0.35, 0), Vector3(W, 0.5, L), "stone")
	for i in 5:
		for sx: float in [-1.0, 1.0]:
			if i == 2 and sx > 0:
				continue
			TownFurniture.pew(k.tm, Vector3(sx * 2.05, -0.05, 3.4 - i * 1.75), 180.0 + rng.randfn(0, 7.0), 2.3, "timber_old", "timber_old")
	k.tm.push(Transform3D(Basis.from_euler(Vector3(0.5, 0.9, 1.2)), Vector3(1.6, 1.4, 0.2)))
	TownFurniture.pew(k.tm, Vector3.ZERO, 0.0, 2.3, "timber_old", "timber_old")
	k.tm.pop()
	Kit.Stones.block(k.tm, Vector3(0, 0.45, -hl + 1.7), Vector3(2.5, 1.1, 1.0), "stone_warm_cut", Vector3.ZERO, 4, 0.03)
	TownFurniture.candle_ring(k.tm, Vector3(0, 6.0, -0.5), 1.0)
	k.rope(Vector3(0, 6.0, -0.5), Vector3(0, 9.6, -0.5), 0.0, 0.02)
	k.rope(Vector3(2.1, 8.0, hl - 1.3), Vector3(2.1, 0.7, hl - 1.3), 0.0, 0.03)
	_rope = _seat * Vector3(2.1, 1.1, hl - 1.3)
	k.fine.pop()
	k.tm.pop()
	# stepping stones from the shore, each a gravestone laid flat
	var door := _seat * Vector3(0, 0, hl + 1.0)
	var from := Vector3(-1.2, 0, 13.0)
	var sill := (_seat * Vector3(0, -0.05, L * 0.5 + 0.2)).y
	for i in 14:
		var t := i / 13.0
		var p := from.lerp(door, t) + Vector3(1.3 * sin(t * 5.0) * (1.0 - t), 0, 0)
		var g := k._g(p.x, p.z)
		var up := maxf(g + 0.06, lerpf(sea + 0.22, sill, smoothstep(0.62, 0.96, t)))      # the last ones go down under the water, in at the door
		var turn := Kit.Loose.turned(rng.randfn(0, 1.5), rng.randfn(0, 16), rng.randfn(0, 2))
		k.stones.put("flat", Vector3(p.x, up, p.z), Vector3(1.35, 0.32, 1.7), turn, 0.45, 0.5)
		k._box_shape(Vector3(p.x, up - 0.02, p.z), Vector3(1.4, 0.3, 1.75), "stone", turn)
		if up > g + 0.5:
			for s in int((up - g) / 0.55):
				k.stones.put("round", Vector3(p.x, up - 0.45 - s * 0.55, p.z), Vector3(1.3, 0.7, 1.3), Kit.Loose.turned(0, s * 70.0, 0), 0.8, 0.5)
	# the ones that still stand, on the shore and in the shallows, leaning after the house
	for i in 13:
		var p := Vector3(-9.5 + (i * 4.7) - floorf(i * 4.7 / 19.0) * 19.0, 0, 13.5 - (i % 4) * 3.3)
		if absf(p.x + 1.0) < 2.4:
			continue
		var g := k._g(p.x, p.z)
		k.stones.put("flat", Vector3(p.x, g + 0.45, p.z), Vector3(0.85, 0.24, 1.7), Kit.Loose.turned(90 + rng.randfn(6, 8), 8 + rng.randfn(0, 10), 0), 0.55, 0.4)
	k.stones.heap(Vector2(door.x + 5.5, door.z - 2.0), 2.6, 22, 1.1, 0.35, 0.7)
	k.weeds(Vector3(-1.0, 0, 9.0), 8.0, 16, ["spikes"])
	k.stones.pave(range(9).map(func(i: int) -> Vector2: return Vector2(-1.2 + 0.4 * sin(i * 0.8), 14.0 + i * 1.15)), func(_t: float) -> float: return 1.7, func(t: float) -> float: return 0.15 + 0.6 * t)


## Where the slates are off: u metres along the ridge, v the slope, its sign the side.
func _gone(u: float, v: float) -> bool:
	return v < -0.06 and absf(u - 2.6) < 2.4 + 0.6 * sin(v * 11.0)


func dress() -> void:
	# lamps on the floor of the lake, still burning, and the bell among them
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = Color(1.0, 0.74, 0.38)
	var ball := SphereMesh.new()
	ball.radius = 0.16
	ball.height = 0.42
	ball.radial_segments = 8
	ball.rings = 5
	var at := []
	for q: Vector3 in [Vector3(-1.2, 1.35, -4.3), Vector3(1.2, 1.35, -4.3), Vector3(0.0, 6.0, -0.5), Vector3(-3.0, 3.0, 5.4), Vector3(3.0, 3.0, 5.4)]:
		at.append(Transform3D(Basis(), _seat * q))
	var g := func(x: float, z: float) -> Vector3: return Vector3(x, minf(k._g(x, z) + 0.7, -global_position.y - 0.55), z)
	for q: Vector2 in [Vector2(-6, -8), Vector2(-7.5, -13), Vector2(7.5, -12), Vector2(-3, -19), Vector2(5, -19)]:
		at.append(Transform3D(Basis().scaled(Vector3.ONE * 1.5), g.call(q.x, q.y)))
	many(ball, _mat, at, 320.0)
	_lamps = [lamp(_seat * Vector3(0, 2.4, -3.9), Color(1.0, 0.70, 0.36), 2.4, 9.0), lamp(_seat * Vector3(0, 3.6, 3.0), Color(1.0, 0.70, 0.36), 1.8, 8.0), lamp(g.call(-6.8, -10.5) + Vector3(0, 0.8, 0), Color(0.55, 0.85, 0.70), 2.2, 9.0)]
	use_spot(_rope, 1.9, func() -> String: return "" if _rung >= 0.0 and _rung < 12.0 else "Pull the bell rope", func() -> void:
		var first := _rung < 0.0
		_rung = 0.0
		hear("hull_creak", _rope + Vector3(0, 5, 0), -4.0, 1.2, 40.0)
		if first:
			_first = true)
	chest(_seat * Vector3(-1.9, 0.0, -5.0), 3, 20.0)


var _first := false


func tick(delta: float, _d: float) -> void:
	if _lamps.is_empty() or _rung < 0.0 or _rung > 12.0:
		return
	var was := _rung
	_rung += delta
	for s: float in [1.2, 4.0, 6.8]:
		if was < s and _rung >= s:
			hear("ship_bell", Vector3(1, -6, -10), 2.0, 0.5, 140.0)
	var pulse := maxf(0.0, sin((_rung - 1.2) * TAU / 2.8)) * (1.0 - smoothstep(8.0, 11.0, _rung)) if _rung > 1.2 else 0.0
	_mat.albedo_color = Color(1.0, 0.74, 0.38) * (1.0 + 1.3 * pulse)
	_lamps[2].light_energy = 2.2 + 5.0 * pulse
	if _first and _rung > 7.4:
		_first = false
		say("It answers from under the floor. All the lamps on the bottom of the lake brighten with each stroke, a whole street of them, going down.", 7.0)

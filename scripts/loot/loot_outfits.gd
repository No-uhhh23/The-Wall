extends "res://scripts/loot/loot_smith.gd"
## The backpacks and harnesses of scripts/items/outfitting.gd, shaped for their
## pictures only: tests/loot_icons.gd (-- outfits) loads this, the game never does.

const LOOK := {
	"outfit_pack_1": {"hide": "#7a5434", "trim": "#4a2f1c", "roll": "#a8845a", "metal": "#8a8f98"},
	"outfit_pack_2": {"hide": "#4a474e", "trim": "#2b2a30", "roll": "#6e6678", "metal": "#b8bcc8", "pockets": true},
	"outfit_pack_3": {"hide": "#8d9aa6", "trim": "#4c545e", "roll": "#e4ecf4", "metal": "#c8d4e0", "pockets": true, "fur": "#eef4fa"},
	"outfit_pack_4": {"hide": "#5e3a2c", "trim": "#2e1e1a", "roll": "#a8683e", "metal": "#c89a4a", "pockets": true, "fur": "#4a2a20", "glow": "#ff8a3a"},
	"outfit_pack_5": {"hide": "#4a2f2a", "trim": "#2a1e1e", "roll": "#b89a62", "metal": "#e0b458", "pockets": true, "scales": "#8a3222", "glow": "#ffb04a"},
	"outfit_arms_1": {"hide": "#8e6c4a", "trim": "#5a3a22", "metal": "#8a8f98", "stone": "#b89cff"},
	"outfit_arms_2": {"hide": "#b08a58", "trim": "#4e3622", "metal": "#c89a4a", "stone": "#e8c070", "plates": 3},
	"outfit_arms_3": {"hide": "#4a5262", "trim": "#282d38", "metal": "#e0b458", "stone": "#8fd8ff", "plates": 5, "scales": "#a8cce4", "talons": true},
}

var look := {}


func make(_shape_name: String) -> void:
	look = LOOK[id]
	if id.contains("pack"):
		_pack()
	else:
		_harness()


func _hide(part := "hide", finish := "plain") -> String:
	return K(Color(look[part]), finish)


## Where the pack's skin is: u from foot to mouth, a round it (0 = the front).
func _pack_at(u: float, a: float) -> Vector3:
	var y := lerpf(-12.0, 11.5, u)
	var full := pow(sin(PI * clampf(u * 0.86 + 0.09, 0.0, 1.0)), 0.32)      # sags low, narrows to the mouth
	var w := (10.6 - 2.2 * u) * full
	var d := (6.4 - 1.6 * u) * full
	var c := cos(a)
	var s := sin(a)
	return Vector3(signf(s) * pow(absf(s), 0.62) * w, y, signf(c) * pow(absf(c), 0.62) * d)


func _pack() -> void:
	surf(_hide(), 26, 52, func(u: float, v: float) -> Vector3:
		var p := _pack_at(u, v * TAU)
		var out := Vector3(p.x * 0.4, 0, p.z).normalized()
		return p + out * (ns(p * 0.17) * 1.1 + sin(p.x * 0.8 + p.y * 0.55) * 0.14),
		func(u: float, v: float) -> float:
			var p := _pack_at(u, v * TAU)
			return 0.74 + 0.16 * u + 0.34 * ns(p * 0.24) - 0.22 * smoothstep(0.12, 0.0, u),
		{"wrap": true, "cap": true})
	# seams down the corners
	for s: float in [-1.0, 1.0]:
		var pts := []
		for i in 11:
			pts.append(_pack_at(lerpf(0.04, 0.97, i / 10.0), s * 0.86) * Vector3(1.02, 1, 1.04))
		tb(_hide("trim"), pts, 0.36, {"sides": 6})
	# carrying straps, showing behind each side
	for s: float in [-1.0, 1.0]:
		_belt([Vector3(s * 6.0, 11.0, -4.5), Vector3(s * 12.4, 7.0, -5.0), Vector3(s * 13.8, -1.0, -4.4), Vector3(s * 10.0, -10.0, -4.0)], 2.2)
	if look.get("pockets", false):
		for s: float in [-1.0, 1.0]:
			blob(_hide(), Vector3(s * 10.6, -5.2, 0.4), Vector3(2.9, 5.4, 4.0), 0.05, 1.2, 0.84, 14, 22)
			blob(_hide("trim"), Vector3(s * 10.9, -1.0, 0.5), Vector3(3.1, 2.0, 4.3), 0.04, 1.2, 0.9, 10, 20)
			ball(_hide("metal", "metal"), Vector3(s * 11.2, -2.3, 4.7), 0.55, 12)
	# the lid, over the mouth and down the front
	var lid := func(x: float, u: float) -> Vector3:
		var a := lerpf(-0.9, 1.0, u)
		var y := 12.6 - 1.4 * a * a if u < 0.5 else lerpf(12.6, -0.6 + 3.4 * pow(absf(x), 2.4), (u - 0.5) * 2.0)
		var wide := lerpf(9.6, 10.4, u)
		var z := lerpf(-5.4, 5.4, smoothstep(0.0, 0.55, u)) + 1.5 * smoothstep(0.5, 1.0, u)
		z -= pow(absf(x), 5.0) * 2.0 * smoothstep(0.4, 0.8, u)
		return Vector3(x * wide, y - pow(absf(x), 4.0) * 1.0 + ns(Vector3(x * 2.0, u * 3.0, 2.0)) * 0.7, z + 0.7)
	for under: bool in [false, true]:
		surf(_hide() if look.has("scales") else K(Color(look.hide).lightened(0.08)), 22, 26, func(u: float, v: float) -> Vector3:
			var p: Vector3 = lid.call(v * 2.0 - 1.0, u)
			return p - Vector3(0, 0.5, 0.5) if under else p,
			func(u: float, v: float) -> float:
				return 0.45 if under else 0.94 + 0.3 * ns(Vector3(v * 4.0, u * 6.0, 1.0)) - 0.14 * smoothstep(0.86, 1.0, absf(v * 2.0 - 1.0)),
			{"front": false, "flip": not under})
	var hem := []
	for i in 25:
		hem.append((lid.call(lerpf(-1.0, 1.0, i / 24.0), 1.0) as Vector3) + Vector3(0, 0, 0.1))
	tb(_hide("trim"), hem, 0.45, {"sides": 6, "steps": 2})
	if look.has("scales"):
		var key := K(Color(look.scales))
		for r in 6:
			for i in 8 - r % 2:
				var x := (i - (7 - r % 2) * 0.5) * 0.25
				var u := lerpf(0.56, 0.93, r / 5.0)
				var p: Vector3 = lid.call(clampf(x, -0.97, 0.97), u)
				leaf(key, p + Vector3(0, 1.4, 0.2 + (5 - r) * 0.04), Vector3(0, -1, 0.22), Vector3(0, 0.1, 1), 3.5, 2.7,
					{"n": 6, "fold": -0.1, "curl": 0.05, "w": [[0, 0.7], [0.4, 1.0], [0.75, 0.72], [1, 0.04]], "col": grey(rng.randf_range(0.72, 1.08))})
	if look.has("fur"):
		# a thick collar of fur along the hem of the lid
		for i in 150:
			var x := rng.randf_range(-1.0, 1.0)
			var p: Vector3 = lid.call(x, rng.randf_range(0.93, 1.0))
			leaf(_hide("fur", "fur"), p + Vector3(0, 0.4, 0.25), Vector3(x * 0.5 + rng.randf_range(-0.3, 0.3), -1.0, 0.35), Vector3(0, 0.2, 1), rng.randf_range(1.7, 2.9), 0.9,
				{"n": 3, "curl": -0.1, "fold": -0.15, "w": [[0, 0.5], [0.3, 1.0], [1, 0.02]], "col": grey(rng.randf_range(0.74, 1.06))})
	# two straps with buckles
	for s: float in [-1.0, 1.0]:
		var pts := []
		for i in 8:
			pts.append((lid.call(s * 0.46, lerpf(0.32, 1.0, i / 7.0)) as Vector3) + Vector3(0, 0.1, 0.55))
		pts.append((pts[-1] as Vector3) + Vector3(0, -4.4, 0.3))
		_belt(pts, 1.9, Vector3.BACK)
		_buckle((pts[7] as Vector3) + Vector3(0, -0.5, 0.75), 1.45)
	if look.has("glow"):
		cut(K(Color(look.glow), "lit"), lid.call(0.0, 0.9) + Vector3(0, 0, 0.8), Vector3(0, 0, 1), 1.5, 8)
		ring(_hide("metal", "metal"), lid.call(0.0, 0.9) + Vector3(0, 0, 0.8), Vector3(0, 0, 1), 1.65, 0.32, 8, 22)
	# the bedroll on top
	at(Vector3(0, 14.8, 0.6), turnm(0, 0, PI * 0.5), func():
		turn(_hide("roll"), 0.0, [[0.6, -11.0], [1.6, -11.3], [2.7, -11.1], [3.0, -10.4], [3.0, 0.0], [3.0, 10.4], [2.7, 11.1], [1.6, 11.3], [0.6, 11.0]], 24)
		for y: float in [-4.6, 4.6]:
			ring(_hide("trim"), Vector3(0, y, 0), UP, 3.08, 0.42, 8, 24))


## A strap: flat, `w` wide, its broad side toward `face`.
func _belt(pts: Array, w: float, face := Vector3.BACK, key := "") -> void:
	var path := line(pts, 6)
	var n := path.size() - 1
	surf(key if key != "" else _hide("trim"), n, 12, func(u: float, v: float) -> Vector3:
		var i := int(round(u * n))
		var tg := (path[mini(i + 1, n)] - path[maxi(i - 1, 0)]).normalized()
		var side := tg.cross(face).normalized()
		var up := side.cross(tg).normalized()
		var a := v * TAU
		return path[i] + side * clampf(cos(a) * 1.4, -1, 1) * w * 0.5 + up * clampf(sin(a) * 1.4, -1, 1) * 0.34,
		func(u: float, v: float) -> float: return (0.98 if absf(cos(v * TAU)) < 0.62 else 0.66) + 0.12 * ns(Vector3(u * 9.0, v, 3.0)),
		{"wrap": true, "cap": true})


func _buckle(c: Vector3, s: float, turned := 0.0) -> void:
	var m := _hide("metal", "metal")
	at(c, turnm(0, 0, turned), func():
		var q := [Vector3(-s, -s * 0.8, 0), Vector3(s, -s * 0.8, 0), Vector3(s, s * 0.8, 0), Vector3(-s, s * 0.8, 0)]
		for i in 4:
			tb(m, [q[i], q[(i + 1) % 4]], s * 0.2, {"sides": 8})
			ball(m, q[i], s * 0.24, 10)
		tb(m, [Vector3(0, s * 0.8, s * 0.1), Vector3(0, -s * 0.85, s * 0.3)], [[0, s * 0.17], [1, s * 0.1]], {"sides": 8}))


## Laid out as it is worn: two straps from the shoulders, crossed on the
## chest and held by a ring, over a belt with loops for the weapons.
func _harness() -> void:
	var key := _hide()
	for s: float in [-1.0, 1.0]:
		var z := 0.0 if s < 0.0 else 0.9
		# over the shoulder and down behind
		_belt([Vector3(s * 5.2, 12.5, -4.4), Vector3(s * 6.6, 14.6, -2.2), Vector3(s * 7.0, 13.6, 0.4 + z), Vector3(s * 4.4, 8.2, 1.8 + z), Vector3(0, 2.2, 2.4 + z), Vector3(s * -4.6, -4.2, 2.0 + z), Vector3(s * -8.2, -9.4, 0.6 + z)], 3.0, Vector3.BACK, key)
		# stitching along both edges
		for e: float in [-1.0, 1.0]:
			var path := line([Vector3(s * 7.0, 13.6, 0.9 + z), Vector3(s * 4.4, 8.2, 2.3 + z), Vector3(0, 2.2, 2.9 + z), Vector3(s * -4.6, -4.2, 2.5 + z), Vector3(s * -8.2, -9.4, 1.1 + z)], 6)
			for i in range(0, path.size() - 1):
				var tg := (path[i + 1] - path[i]).normalized()
				var side := tg.cross(Vector3.BACK).normalized() * e * 1.08
				tb(K(Color(look.hide).lightened(0.45)), [path[i] + side, path[i].lerp(path[i + 1], 0.55) + side], 0.13, {"sides": 5})
		_buckle(Vector3(s * 5.5, 10.4, 2.6 + z), 1.9, s * -0.5)
	# the belt
	_belt([Vector3(-12.0, -8.6, -4.5), Vector3(-12.6, -9.6, -0.5), Vector3(-7.0, -10.8, 2.6), Vector3(0, -11.2, 3.4), Vector3(7.0, -10.8, 2.6), Vector3(12.6, -9.6, -0.5), Vector3(12.0, -8.6, -4.5)], 3.6, Vector3.BACK, _hide("trim"))
	_buckle(Vector3(0, -11.2, 4.3), 2.4)
	# rings on the belt that take a scabbard
	for s: float in [-1.0, 1.0]:
		_belt([Vector3(s * 8.4, -9.0, 2.7), Vector3(s * 8.7, -13.0, 3.0)], 1.7, Vector3.BACK, key)
		ring(_hide("metal", "metal"), Vector3(s * 8.8, -15.2, 3.0), Vector3(0, 0, 1), 1.9, 0.4, 8, 24)
	# plates down the straps
	for i in int(look.get("plates", 0)):
		var t := (i + 0.5) / float(look.plates)
		for s: float in [-1.0, 1.0]:
			var c := Vector3(s * lerpf(-2.6, -7.0, t), lerpf(-1.6, -7.9, t), 2.6 + (0.9 if s > 0.0 else 0.0))
			if look.has("scales"):
				leaf(K(Color(look.scales), "gloss"), c + Vector3(s * 1.0, 1.6, 0.4), Vector3(-s * 0.62, -0.85, 0.15), Vector3(0, 0, 1), 4.0, 3.4,
					{"n": 5, "fold": -0.25, "curl": 0.1, "w": [[0, 0.7], [0.4, 1.0], [0.75, 0.7], [1, 0.04]], "col": grey(rng.randf_range(0.8, 1.05))})
			else:
				ball(_hide("metal", "metal"), c + Vector3(0, 0, 0.2), 0.95, 16, Vector3(1, 1, 0.6))
	if look.get("talons", false):
		for s: float in [-1.0, 1.0]:
			for k in 2:
				limb(K(Color("#2e2a26"), "gloss"), [Vector3(s * (8.2 + k * 2.0), 13.8 - k * 1.6, 0.6), Vector3(s * (10.6 + k * 2.0), 14.6 - k * 1.6, 1.8), Vector3(s * (12.2 + k * 1.8), 11.6 - k * 1.8, 2.8)], [[0, 1.0], [0.5, 0.75], [1, 0.05]], {"tone1": 1.3})
	# the ring where the straps cross, with its stone
	ring(_hide("metal", "metal"), Vector3(0, 2.2, 4.0), Vector3(0, 0, 1), 3.0, 0.62, 10, 30)
	at(Vector3(0, 2.2, 3.9), along(Vector3(0, 0, 1)), func():
		turn(_hide("metal", "hammered"), 0.0, [[0.0, -0.3], [2.7, -0.3], [2.7, 0.2], [0.0, 0.2]], 24))
	cut(K(Color(look.stone), "lit"), Vector3(0, 2.2, 4.3), Vector3(0, 0, 1), 2.3, 8)


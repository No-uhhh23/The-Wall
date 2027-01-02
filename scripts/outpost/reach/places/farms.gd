extends RefCounted
## The three farms of the long ground, west: who lives there, in what (steading.gd), and what they grow
## (west_crops.gd). West.draw_farm_* and finish_farm_* call it; tools/reach/bake_reach.gd paints its yards and paths.
##   farm_wicks  Wick Garth: wickgourds for the lanterns on the graves. Take one, leave what you can
##   farm_ears   the Listening Acre: earleaf, and a row of chairs that look at the Wall as well
##   farm_bones  Knucklefield: bonegrain, and a scarecrow in the coat of somebody who did not come back for it

const S := preload("res://scripts/outpost/reach/places/steading.gd")
const Crops := preload("res://scripts/outpost/reach/places/west_crops.gd")
const Sheds := preload("res://scripts/outpost/reach/places/farm_houses.gd")
const Kit := S.Kit
const J := S.J
const W := S.W

## homes: [kind, from the middle of the farm (x east, z toward the brink), where its door looks (degrees, 0 = +z), seed]
## fields: what west_crops.gd sets out; fence: which of their sides have hurdles (n e s w), gate: where one goes in
const FARMS := {
	"farm_wicks": {"quirk": [Vector2(8.6, -19.5), Vector2(0.5, -5.0)],
		"homes": [["mound", Vector2(-14.5, -4.0), 78.0, 3], ["croft", Vector2(13.5, -7.5), -62.0, 5], ["barn", Vector2(-5.5, -17.5), 4.0, 3]],
		"fields": [{"crop": "wickgourd", "at": Vector2(3.5, 10.0), "yaw": 7.0, "half": Vector2(10.0, 6.6), "seed": 11, "fence": "esw"}, {"crop": "earleaf", "at": Vector2(-14.5, 10.5), "yaw": -12.0, "half": Vector2(3.6, 4.4), "seed": 12, "fence": "w"}]},
	"farm_ears": {"quirk": [Vector2(-1.0, -18.6), Vector2(0.5, 4.0)],
		"homes": [["tree", Vector2(-13.0, 6.5), 62.0, 3], ["croft", Vector2(14.5, 6.0), -76.0, 8], ["byre", Vector2(15.5, -7.0), -84.0, 4]],
		"fields": [{"crop": "earleaf", "at": Vector2(-1.5, -10.0), "yaw": -6.0, "half": Vector2(10.5, 6.4), "seed": 21, "fence": "new"}, {"crop": "bonegrain", "at": Vector2(-17.5, -7.0), "yaw": 14.0, "half": Vector2(3.0, 4.2), "seed": 22, "fence": "w"}]},
	"farm_bones": {"quirk": [Vector2(5.0, -12.5), Vector2(-3.0, -8.0), Vector2(9.0, -18.0)],
		"homes": [["croft", Vector2(-15.0, -5.0), 70.0, 7], ["mound", Vector2(15.5, -2.5), -74.0, 6], ["barn", Vector2(-5.0, -18.5), -3.0, 7], ["byre", Vector2(16.5, -15.0), -48.0, 9]],
		"fields": [{"crop": "bonegrain", "at": Vector2(-2.5, 11.0), "yaw": -5.0, "half": Vector2(9.5, 6.2), "seed": 31, "fence": "esw"}, {"crop": "wickgourd", "at": Vector2(14.0, 11.5), "yaw": -14.0, "half": Vector2(3.4, 4.6), "seed": 32, "fence": "e"}]},
}


static func _plots(name: String) -> Array:
	var c := ReachPlaces.at(name)
	var out := []
	for f: Dictionary in FARMS[name].fields:
		var plot := Crops.PLOTS[f.crop].duplicate() as Dictionary
		plot.merge(f, true)
		plot.at = c + (f.at as Vector2)
		out.append(plot)
	return out


## Worn bare, for the tool: [x, z, half width] in the world, a stamp each.
static func worn(name: String) -> Array:
	var c := ReachPlaces.at(name)
	var out := []
	var yard := Vector2(0.5, -4.0 if name != "farm_ears" else 3.0)
	for k in 12:      # the yard, where everything is done
		var p := yard + Vector2.from_angle(k * 2.39996) * 1.7 * sqrt(float(k)) * Vector2(1.25, 0.8)
		out.append([c.x + p.x, c.y + p.y, 1.2 + 0.5 * (k % 3)])
	for f: Dictionary in FARMS[name].fields:      # and the strip they walk and turn on, round the field
		var half: Vector2 = f.half + Vector2(0.5, 0.5)
		var round := 4.0 * (half.x + half.y)
		for k in int(round / 0.9):
			var d := k * 0.9
			var q := Vector2(-half.x + d, -half.y) if d < half.x * 2.0 else Vector2(half.x, -half.y + d - half.x * 2.0) if d < (half.x + half.y) * 2.0 else Vector2(half.x - (d - (half.x + half.y) * 2.0), half.y) if d < half.x * 4.0 + half.y * 2.0 else Vector2(-half.x, half.y - (d - half.x * 4.0 - half.y * 2.0))
			if sin(k * 0.55 + float(f.seed)) + 0.6 * sin(k * 1.3) < -0.55:
				continue
			q = q.rotated(-deg_to_rad(f.yaw)) + (f.at as Vector2)
			out.append([c.x + q.x + 0.25 * sin(k * 2.1), c.y + q.y + 0.25 * cos(k * 1.7), 0.5 + 0.35 * absf(sin(k * 0.8))])
	for e: Array in FARMS[name].homes:
		var at: Vector2 = e[1]
		var look := Vector2(sin(deg_to_rad(e[2])), cos(deg_to_rad(e[2])))
		var reach: float = {"croft": 4.0, "mound": 4.6, "tree": 4.4, "barn": 3.4, "byre": 3.0}[e[0]]
		var door := at + look * reach
		for k in 4:
			out.append([c.x + door.x + sin(k * 2.0) * 0.7, c.y + door.y + cos(k * 2.0) * 0.5, 1.0])
		var n := int(door.distance_to(yard) / 0.9)
		for k in n:
			var t := float(k) / n
			var p := door.lerp(yard, t) + (yard - door).orthogonal().normalized() * sin(t * PI) * 0.9
			out.append([c.x + p.x, c.y + p.y, 0.5 + 0.12 * (k % 2)])
		if e[0] != "mound":      # and under its floor
			for k in 7:
				var p := at + Vector2.from_angle(k * 2.39996) * 0.85 * sqrt(float(k))
				out.append([c.x + p.x, c.y + p.y, 1.1])
	return out


## Inside a field or a house, where the land's own grass has no business.
static func tilled(p: Vector2, more := 0.0) -> bool:
	for name: String in FARMS:
		var c := ReachPlaces.at(name)
		if c.distance_squared_to(p) > 900.0:
			continue
		if name == "farm_bones" and (p - c - THRESH).length() < 2.0:
			return true
		for f: Dictionary in FARMS[name].fields:
			var q := (p - c - (f.at as Vector2)).rotated(deg_to_rad(f.yaw))
			if absf(q.x) < f.half.x + 0.35 + more and absf(q.y) < f.half.y + 0.25 + more:
				return true
		for q: Vector2 in FARMS[name].quirk:      # no boulders where they work and walk
			if more > 0.0 and p.distance_to(c + q) < 7.0:
				return true
		for e: Array in FARMS[name].homes:
			if p.distance_to(c + (e[1] as Vector2)) < {"croft": 4.2, "mound": 5.2, "tree": 4.0, "barn": 4.2, "byre": 2.9}[e[0]] + more * 0.4:
				return true
	return false


static func draw(name: String, tm: TownMesh, h: Callable) -> void:
	var c := ReachPlaces.at(name)
	var r := J.dice(hash(name) % 9973)
	for e: Array in FARMS[name].homes:
		S.draw(tm, h, c + (e[1] as Vector2), e[2], e[0], e[3])
	for plot: Dictionary in _plots(name):
		Crops.bed(tm, h, plot)
		Crops.growths(plot.crop)
		_fence(tm, h, plot)
	Crops.warm()
	match name:
		"farm_wicks": _offering(tm, h, c + Vector2(8.6, -19.5), r)
		"farm_ears": _listeners(tm, h, c + Vector2(-1.0, -18.6), r)
		"farm_bones":
			_scarecrow(tm, h, c + Vector2(3.4, 10.6), r)
			_threshing(tm, h, c + THRESH, r)
			_bone_gate(tm, h, c + GATE)


static func finish(name: String, root: Node3D, h: Callable) -> void:
	var c := ReachPlaces.at(name)
	for e: Array in FARMS[name].homes:
		S.finish(root, h, c + (e[1] as Vector2), e[2], e[0], e[3])
	for plot: Dictionary in _plots(name):
		Crops.plant(root, h, plot)
	if name == "farm_bones":
		var r := J.dice(77)
		var up := []
		for e: Array in [[Vector2(-10.4, -12.2), 8], [Vector2(-8.2, -10.4), 6], [Vector2(8.8, -10.2), 7]]:      # stooks: they lean on each other till they are dry
			for k: int in e[1]:
				var a := TAU * k / (e[1] as int) + r.randfn(0, 0.12)
				var out := Vector2.from_angle(a) * r.randf_range(0.34, 0.44)
				var p: Vector2 = c + e[0] + out
				up.append(Transform3D(Basis(Vector3(out.y, 0, -out.x).normalized(), -0.30 + r.randfn(0, 0.05)) * Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3.ONE * r.randf_range(1.0, 1.2)), Kit.on(h, p.x, p.y, -0.02)))
		for e: Array in [[Vector2(-0.75, 0.30), 0.3], [Vector2(-0.45, -0.25), 0.9], [Vector2(1.35, 0.55), 2.3]]:      # three down on the cloth, one of them not touched yet
			var p: Vector2 = c + THRESH + e[0]
			up.append(Transform3D(Basis(Vector3.UP, e[1]) * Basis(Vector3.BACK, PI * 0.5 - 0.06), Kit.on(h, p.x, p.y, 0.13)))
		for k in 7:      # and the best of the year, over the way in
			var t := (k + 0.5) / 7.0
			up.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, PI + r.randfn(0, 0.05)) * Basis.from_scale(Vector3.ONE * (0.62 + 0.34 * absf(t * 2.0 - 1.0) + r.randfn(0, 0.04))), _bow(h, c + GATE, t) + Vector3(0, 0.03, 0)))
		Crops.sheaves(root, up, 5)
	if name == "farm_wicks":
		var at := Kit.on(h, c.x + 8.6, c.y - 19.5, 0.0)
		Crops.garland(root, at + Vector3(-1.1, 1.62, 0.1), at + Vector3(1.1, 1.62, -0.1), 1)
		TownFx.light(root, at + Vector3(0, 1.2, 0.5), Color(1.0, 0.62, 0.32), 0.5, 4.5)


static func _fence(tm: TownMesh, h: Callable, plot: Dictionary) -> void:
	var half: Vector2 = plot.half + Vector2(0.85, 0.75)
	var turn := deg_to_rad(plot.yaw)
	var r := J.dice(plot.seed)
	for side: String in {"n": 0, "e": 0, "s": 0, "w": 0}:
		if not (plot.fence as String).contains(side):
			continue
		var ends: Array = {"n": [Vector2(-1, -1), Vector2(1, -1)], "s": [Vector2(1, 1), Vector2(-1, 1)], "e": [Vector2(1, -1), Vector2(1, 1)], "w": [Vector2(-1, 1), Vector2(-1, -1)]}[side]
		var a: Vector2 = ends[0] * half
		var b: Vector2 = ends[1] * half
		var n := maxi(1, roundi(a.distance_to(b) / 2.1))
		for k in n:
			var roll := r.randf()
			if roll < 0.10:      # one is missing, and nobody has got round to it
				continue
			var p := (a.lerp(b, (k + 0.03) / n) + Vector2(r.randfn(0, 0.06), r.randfn(0, 0.06))).rotated(-turn) + (plot.at as Vector2)
			var q := (a.lerp(b, (k + 0.97) / n) + Vector2(r.randfn(0, 0.06), r.randfn(0, 0.06))).rotated(-turn) + (plot.at as Vector2)
			var from := Kit.on(h, p.x, p.y, -0.02)
			var to := Kit.on(h, q.x, q.y, -0.02)
			if roll < 0.22:      # and one leans
				tm.push(Transform3D(Basis(), from) * Transform3D(Basis((to - from).normalized(), r.randf_range(-0.4, 0.4)), Vector3.ZERO) * Transform3D(Basis(), -from))
				Sheds._hurdle(tm, from, to, r.randf_range(0.62, 0.82), plot.seed * 7 + k + side.unicode_at(0))
				tm.pop()
			else:
				Sheds._hurdle(tm, from, to, r.randf_range(0.62, 0.90), plot.seed * 7 + k + side.unicode_at(0))
		for k in n * 5:      # the scythe doesn't reach in under them
			var p := (a.lerp(b, r.randf()) + Vector2(r.randfn(0, 0.16), r.randfn(0, 0.16))).rotated(-turn) + (plot.at as Vector2)
			tm.herb(["tussock", "meadow", "plume", "spikes", "daisy"][r.randi() % 5], Kit.on(h, p.x, p.y, -0.03), r.randf_range(0.45, 0.95), r.randf() * TAU, S.OAT)


## Wick Garth's table by the path: lanterns for whoever goes on to the graves, and a bowl for what one can spare.
static func _offering(tm: TownMesh, h: Callable, at: Vector2, r: RandomNumberGenerator) -> void:
	tm.push_at(Kit.on(h, at.x, at.y), 5)
	tm.weather()
	for sx: float in [-1.0, 1.0]:
		Kit.limb(tm, [Vector3(sx * 1.15, -0.25, -0.30), Vector3(sx * 1.13, 0.9, -0.27), Vector3(sx * 1.16, 1.98, -0.30)], 0.065, 0.05, "timber_old", 71 + int(sx), 9, 0.18, 0.6)
		Kit.limb(tm, [Vector3(sx * 1.05, -0.25, 0.30), Vector3(sx * 1.06, 0.4, 0.28), Vector3(sx * 1.05, 0.79, 0.27)], 0.05, 0.045, "timber_old", 75 + int(sx), 8, 0.18, 0.6)
		J.beam(tm, Vector3(sx * 1.08, 0.74, -0.36), Vector3(sx * 1.08, 0.76, 0.38), 0.07, 0.07, "timber_old", 78 + int(sx))
		Kit.limb(tm, [Vector3(sx * 1.13, 1.55, -0.28), Vector3(sx * 1.10, 1.78, -0.05), Vector3(sx * 1.12, 1.84, 0.42)], 0.04, 0.032, "timber_old", 81 + int(sx), 7, 0.14, 0.5)
	Kit.limb(tm, [Vector3(-1.32, 1.62, 0.02), Vector3(0, 1.64, 0.0), Vector3(1.32, 1.62, 0.02)], 0.035, 0.03, "timber_old", 90, 7, 0.14, 0.5)
	for sx: float in [-1.0, 1.0]:
		Kit.limb(tm, [Vector3(sx * 1.14, 1.60, -0.30), Vector3(sx * 1.14, 1.61, -0.12), Vector3(sx * 1.13, 1.60, 0.05)], 0.032, 0.03, "timber_old", 92 + int(sx), 7, 0.1, 0.4)
	for k in 3:
		J.plank(tm, Vector3(0.02 * k, 0.805, -0.24 + 0.245 * k), Vector3(2.5 - 0.06 * k, 0.04, 0.235), "weathered", 95 + k, {"arris": 0.01, "rough": 0.012, "rot": Vector3(0.4 * (k - 1), 0.5 * (k - 1), 0.3)})
	for k in 5:      # a lid of split boards against the rain
		J.plank(tm, Vector3(-1.16 + 0.58 * k, 2.02 - 0.012 * k, 0.03), Vector3(0.60, 0.028, 1.05), ["weathered", "weathered_dark"][k % 2], 101 + k, {"arris": 0.008, "rough": 0.014, "rot": Vector3(10.0 + r.randfn(0, 1.0), r.randfn(0, 1.5), r.randfn(0, 1.0))})
	tm.weather(false)
	tm.add_shape(TownMesh.box_shape(Vector3(2.5, 0.85, 0.75)), Transform3D(Basis(), Vector3(0, 0.42, 0)), "wood")
	S._stone(tm, Vector3(0.72, 0.84, 0.02), Vector3(0.46, 0.09, 0.34), Vector3(0, 12, 0), 4, "house_stone")
	W.jar(tm, Vector3(0.70, 0.88, 0.02), "clay", 0.9, false)
	W.coins(tm, Vector3(0.98, 0.83, 0.16), r, 1, "copper")
	W.candle(tm, Vector3(-0.95, 0.83, -0.18), 0.11, true)
	W.basket(tm, Vector3(-0.38, 0.0, 0.46), "", r, 1.2)
	W.skull(tm, Vector3(-0.60, 0.83, 0.10), 20, 0.8)
	W.folded_cloth(tm, Vector3(0.12, 0.83, -0.02), 8, r, 2)
	tm.pop()


## At the top of the Listening Acre: chairs out of five houses, all of them turned to the Wall. Somebody always sits there
## at dusk, in case.
static func _listeners(tm: TownMesh, h: Callable, at: Vector2, r: RandomNumberGenerator) -> void:
	for k in 5:
		var p := at + Vector2(-3.6 + k * 1.75 + r.randfn(0, 0.14), r.randfn(0, 0.22))
		tm.push(Transform3D(Basis(Vector3.UP, PI + r.randfn(0, 0.10)) * Basis(Vector3.RIGHT, r.randfn(0, 0.03)) * Basis(Vector3.BACK, r.randfn(0, 0.035)), Kit.on(h, p.x, p.y, -0.035)))
		match k:
			0, 3: S.F.chair(tm, Vector3.ZERO, 0)
			1: S.F.stool(tm, Vector3.ZERO)
			2:
				S._stone(tm, Vector3(0, 0.17, 0), Vector3(0.62, 0.46, 0.44), Vector3(2, 8, 1), 5)
				W.candle(tm, Vector3(0.52, 0.03, 0.1), 0.10, true)
			4:
				S.F.chair(tm, Vector3.ZERO, 0)
		tm.pop()
	var q := Kit.on(h, at.x + 4.9, at.y + 0.3)
	# an ear as tall as a child, cut from one plank by somebody who took it seriously
	tm.weather()
	tm.push(Transform3D(Basis(Vector3.UP, PI - 0.15) * Basis(Vector3.RIGHT, -0.06), q + Vector3(0, -0.2, 0)))
	Kit.limb(tm, [Vector3(0, 0, -0.07), Vector3(0.02, 0.6, -0.065), Vector3(0, 1.25, -0.07)], 0.055, 0.045, "timber_old", 131, 8, 0.16, 0.5)
	J.sheet(tm, 36, 12, "weathered", Vector3.BACK, Vector2(1.9, 0.5), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var ca := cos(a)
		var half := (0.33 if sin(a) > 0.0 else 0.25) * (1.0 - 0.42 * smoothstep(0.0, 0.7, -ca))
		var f := minf(v / 0.9, 1.0)
		var z := 0.05 - 0.05 * (1.0 - f * f) + 0.035 * exp(-pow((f - 0.86) / 0.10, 2.0)) + 0.028 * exp(-pow((f - 0.56) / 0.09, 2.0)) * smoothstep(-0.5, 0.2, cos(a - 0.9)) - 0.05 * exp(-pow(f / 0.16, 2.0))
		if v > 0.9:
			z = -0.05
		return Vector3(sin(a) * half * f, 1.12 + ca * (0.44 if ca > 0.0 else 0.50) * f, z), false)
	J.sheet(tm, 36, 4, "weathered", Vector3.FORWARD, Vector2(1.9, 0.5), func(u: float, v: float) -> Vector3:      # the back of the plank, axe marks and all
		var a := u * TAU
		var ca := cos(a)
		var half := (0.33 if sin(a) > 0.0 else 0.25) * (1.0 - 0.42 * smoothstep(0.0, 0.7, -ca))
		return Vector3(sin(a) * half * v, 1.12 + ca * (0.44 if ca > 0.0 else 0.50) * v, -0.05 - 0.02 * sqrt(1.0 - v * v) - 0.006 * sin(v * 9.0 + a * 4.0) * (1.0 - v)), false)
	tm.pop()
	tm.weather(false)
	tm.add_shape(TownMesh.box_shape(Vector3(0.5, 1.5, 0.2)), Transform3D(Basis(), q + Vector3(0, 0.75, 0)), "wood")


const THRESH := Vector2(-2.4, -12.4)
const GATE := Vector2(9.3, -18.5)

static func _bow(h: Callable, at: Vector2, t: float) -> Vector3:
	var p := at + Vector2(0.95, 0.32) * lerpf(-1.75, 1.75, t)
	return Vector3(p.x, h.call(at.x, at.y) + 2.72 + 0.42 * sin(t * PI) + 0.05 * sin(t * 9.0), p.y)


## Two crooked trunks and a bough bent over the way in, hung with the year's best bonegrain. Nobody here whistles under it.
static func _bone_gate(tm: TownMesh, h: Callable, at: Vector2) -> void:
	tm.weather()
	for s in 2:
		var top := _bow(h, at, float(s) * 0.94 + 0.03)
		var foot := Kit.on(h, top.x, top.z, -0.4)
		var lean := Vector3(0.10 if s == 0 else -0.16, 0, 0.07)
		Kit.limb(tm, [foot + lean, foot.lerp(top, 0.35) + lean * 1.3, foot.lerp(top, 0.7) - lean * 0.5, top + Vector3(0, 0.14, 0)], 0.115, 0.062, "weathered", 301 + s, 11, 0.22, 0.6)
		var fork := foot.lerp(top, 0.80) - lean * 0.3      # the stump of a bough, left to hang things on
		Kit.limb(tm, [fork, fork + Vector3(0.16 * (1 - 2 * s), 0.16, 0.20), fork + Vector3(0.22 * (1 - 2 * s), 0.36, 0.28)], 0.036, 0.018, "weathered", 311 + s, 7, 0.2, 0.6)
		for k in 3:
			var g := foot + Vector3(0, 0.4, 0) + Vector3.RIGHT.rotated(Vector3.UP, k * 2.2 + s) * 0.19
			S._stone(tm, g, Vector3(0.24, 0.20, 0.20), Vector3(k * 20, k * 70 + s * 40, 8), 3)
		tm.add_shape(TownMesh.box_shape(Vector3(0.22, 2.8, 0.22)), Transform3D(Basis(), foot + Vector3(0, 1.7, 0)), "wood")
	var arc := []
	for k in 6:
		arc.append(_bow(h, at, lerpf(-0.09, 1.10, k / 5.0)))
	Kit.limb(tm, arc, 0.058, 0.030, "weathered", 321, 9, 0.18, 0.5)
	tm.weather(false)
	for s in 2:      # lashed, many times over
		var p := _bow(h, at, float(s) * 0.94 + 0.03)
		for k in 5:
			var w := PackedVector3Array()
			for q in 9:
				var a := TAU * q / 8.0
				w.append(p + Vector3(cos(a) * 0.085, -0.05 + k * 0.022 + 0.05 * sin(a + k), sin(a) * 0.085))
			tm.tube(w, [0.009, 0.009, 0.009, 0.009, 0.009, 0.009, 0.009, 0.009, 0.009], "rope_old", 5)      # a thickness for every point


## Where they beat it out: an old cloth on the trodden ground, the flail left on it, kernels everywhere.
static func _threshing(tm: TownMesh, h: Callable, at: Vector2, r: RandomNumberGenerator) -> void:
	var n := FastNoiseLite.new()
	n.seed = 41
	J.sheet(tm, 64, 48, "canvas", Vector3.UP, Vector2(3.3, 2.5), func(u: float, v: float) -> Vector3:
		var p := Vector2((u - 0.5) * 3.3, (v - 0.5) * 2.5)
		p += Vector2(n.get_noise_2d(v * 90.0, 5.0), n.get_noise_2d(u * 90.0, 50.0)) * 0.22
		var hem := minf(minf(u, 1.0 - u) * 3.3, minf(v, 1.0 - v) * 2.5)
		var fold := 0.045 * exp(-pow((p.x * 0.5 + p.y * 0.9 - 0.75 + 0.1 * sin(p.x * 4.0)) / 0.05, 2.0)) + 0.038 * exp(-pow((p.x * 0.9 - p.y * 0.3 + 0.95 + 0.08 * sin(p.y * 5.0)) / 0.045, 2.0)) + 0.030 * pow(absf(n.get_noise_2d(p.x * 60.0 + p.y * 30.0, p.y * 22.0)), 0.7) + 0.05 * smoothstep(0.86, 1.0, u) * smoothstep(0.3, 0.9, v)
		var w := at + p.rotated(0.22)
		return Vector3(w.x, h.call(w.x, w.y) + 0.018 + fold * smoothstep(0.0, 0.10, hem), w.y), true)
	for k in 420:      # the kernels: thick in the middle, and some got away
		var p := Vector2(r.randfn(0.35, 0.42), r.randfn(-0.1, 0.34)) if k < 330 else Vector2(r.randfn(0, 1.5), r.randfn(0, 1.2))
		var w := at + p.rotated(0.22)
		var heap := 0.075 * exp(-(p - Vector2(0.35, -0.1)).length_squared() / 0.06)
		tm.blob(Vector3(w.x, h.call(w.x, w.y) + 0.026 + heap, w.y), Vector3(0.016, 0.011, 0.012) * r.randf_range(0.8, 1.3), "bone", 5, 3)
	var c := Kit.on(h, at.x, at.y, 0.03)
	Sheds._litter(tm, r, c, 2.2, 110)
	tm.tube([c + Vector3(-0.2, 0.03, 0.95), c + Vector3(0.5, 0.045, 0.80), c + Vector3(1.2, 0.035, 0.72)], [0.017, 0.0155, 0.017], "house_wood", 8)      # the flail
	tm.tube([c + Vector3(-0.28, 0.04, 0.90), c + Vector3(-0.55, 0.045, 0.66), c + Vector3(-0.78, 0.035, 0.42)], [0.021, 0.027, 0.023], "house_wood_dark", 8)
	tm.tube([c + Vector3(-0.2, 0.05, 0.95), c + Vector3(-0.25, 0.065, 0.95), c + Vector3(-0.28, 0.05, 0.90)], [0.008, 0.007, 0.008], "leather", 6)
	Sheds._sieve(tm, Kit.on(h, at.x + 1.95, at.y - 0.55, 0.01), 0.36, Vector3(3, 20, 0), r)
	W.sack(tm, Kit.on(h, at.x + 2.25, at.y + 0.35), 40, "hessian", 0.95, true)
	W.sack(tm, Kit.on(h, at.x + 2.70, at.y + 0.05), 200, "hessian", 1.1)


## A climber's coat and hat on two poles, arms out, looking up the way its owner went.
static func _scarecrow(tm: TownMesh, h: Callable, at: Vector2, r: RandomNumberGenerator) -> void:
	tm.push(Transform3D(Basis(Vector3.UP, PI + 0.25) * Basis(Vector3.BACK, 0.07), Kit.on(h, at.x, at.y)))
	tm.weather()
	Kit.limb(tm, [Vector3(0, -0.3, 0), Vector3(0.02, 1.0, 0.01), Vector3(0, 2.12, 0)], 0.045, 0.034, "timber_old", 141, 9, 0.16, 0.5)
	Kit.limb(tm, [Vector3(-0.82, 1.66, 0.0), Vector3(0, 1.60, 0.03), Vector3(0.84, 1.72, -0.02)], 0.032, 0.026, "timber_old", 142, 8, 0.14, 0.5)
	tm.weather(false)
	# the coat hangs from the shoulders, its hem long gone to threads
	for side: float in [-1.0, 1.0]:
		J.cloth(tm, 26, 16, "cloth_deep_rust", 0, Vector2(1.0, 1.1), func(u: float, v: float) -> Vector3:
			var a := lerpf(-0.15, PI * 0.5 + 0.12, u) if side > 0.0 else lerpf(PI + 0.15, PI * 0.5 - 0.12, u)
			var w := lerpf(0.10, 0.30, smoothstep(0.0, 0.18, v)) + 0.09 * v + 0.022 * sin(a * 9.0 + v * 3.0) * v
			var ragged := 0.07 * absf(sin(u * 23.0 + side)) + 0.05 * sin(u * 7.0)
			return Vector3(cos(a) * w, 1.70 - v * (1.02 - ragged) - 0.02 * absf(cos(a)), sin(a) * w * 0.62 + 0.03), "b")
		J.cloth(tm, 26, 16, "cloth_deep_rust", 0, Vector2(1.0, 1.1), func(u: float, v: float) -> Vector3:      # its back
			var a := lerpf(-0.12, -PI * 0.5 - 0.05, u) if side > 0.0 else lerpf(PI + 0.12, PI * 1.5 + 0.05, u)
			var w := lerpf(0.10, 0.30, smoothstep(0.0, 0.18, v)) + 0.09 * v + 0.022 * sin(a * 9.0 + v * 3.0) * v
			var ragged := 0.08 * absf(sin(u * 19.0 + side)) + 0.05 * sin(u * 6.0)
			return Vector3(cos(a) * w, 1.70 - v * (1.02 - ragged) - 0.02 * absf(cos(a)), sin(a) * w * 0.62 + 0.03), "b")
		J.cloth(tm, 18, 10, "cloth_deep_rust", 0, Vector2(0.6, 0.7), func(u: float, v: float) -> Vector3:      # a sleeve, empty from the elbow on
			var a := u * TAU
			var x := lerpf(0.13, 0.80, v)
			var w := lerpf(0.115, 0.085, v) + 0.012 * sin(a * 3.0 + v * 8.0)
			var drop := 0.10 * v * maxf(0.0, -sin(a)) + 0.05 * sin(v * PI)
			return Vector3(side * x, 1.635 + 0.07 * v * (1.0 if side > 0.0 else 0.6) + sin(a) * w - drop, 0.01 + cos(a) * w * 0.8), "b")
	# a head of sacking, its face a knot; his own hat; the rope he had over his shoulder
	J.cushion(tm, Vector3(0.01, 1.92, 0.03), Vector3(0.24, 0.27, 0.24), "hessian", 143, 0.5, 16, 12)
	tm.tube([Vector3(0.07, 1.785, 0.03), Vector3(0, 1.78, 0.10), Vector3(-0.07, 1.785, 0.03), Vector3(0, 1.79, -0.04), Vector3(0.07, 1.785, 0.03)], [0.011, 0.011, 0.011, 0.011, 0.011], "rope_old", 5)
	W.hat_on_peg(tm, Vector3(0.0, 2.10, -0.10), 0)
	tm.push(Transform3D(Basis(Vector3.BACK, 0.35), Vector3(0.10, 1.62, 0.20)))
	W.hanging_coil(tm, Vector3.ZERO, 0.19)
	tm.pop()
	for side: float in [-1.0, 1.0]:      # straw for hands
		for k in 16:
			var e := Vector3(side * 0.80, 1.69 if side > 0.0 else 1.66, 0.0)
			tm.tube([e, e + Vector3(side * r.randf_range(0.06, 0.12), r.randfn(0, 0.03), r.randfn(0, 0.03)), e + Vector3(side * r.randf_range(0.13, 0.24), r.randfn(-0.04, 0.05), r.randfn(0, 0.06))], [0.004, 0.0035, 0.002], "straw", 4)
	tm.add_shape(TownMesh.cyl_shape(0.15, 2.0), Transform3D(Basis(), Vector3(0, 1.0, 0)), "wood")
	tm.pop()

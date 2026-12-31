extends RefCounted
## What lies about where people work and mourn: at each post of ReachFolk the things of that work, on their free side, and
## at the places where many come, what they have left behind. Drawn with the place (Reach._place), so it costs no draw calls of its own.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Things := preload("res://scripts/outpost/reach/places/yard_things.gd")


static func draw(place: String, tm: TownMesh, h: Callable) -> void:
	for i in ReachFolk.POSTS.size():
		var post: Array = ReachFolk.POSTS[i]
		if post[0] == place:
			_round(tm, h, ReachFolk.spot(i), post, i)


static func _round(tm: TownMesh, h: Callable, spot: Transform3D, post: Array, i: int) -> void:
	var r := J.dice(8800 + i)
	var high := float(post[8]) > 0.0
	var hand := 1.0 if i % 2 else -1.0
	# a point beside them: x to their free side, z behind
	var by := func(x: float, z: float) -> Vector3:
		var p := spot * Vector3(x * hand, 0, z)
		return p if high else Kit.on(h, p.x, p.z)
	match String(post[3]):
		"hammer":
			_toolbox(tm, by.call(1.0, 0.35), r)
			if high:
				return
			W.bucket(tm, by.call(1.35, 1.1), false)
			Things.chips(tm, by.call(0.0, 0.0), 1.2, 40, 8960 + i)
		"saw":
			Things.chips(tm, by.call(0.0, 0.0), 1.1, 60, 8960 + i)
			for k in 4:      # lengths already cut
				var a: Vector3 = by.call(1.5 + 0.23 * (k % 3), 0.2) + Vector3(0, 0.12 + 0.2 * (k / 3), 0)
				Kit.limb(tm, [a, a + spot.basis.z * 0.8, a + spot.basis.z * 1.6], 0.12, 0.11, "timber", 8900 + i * 4 + k, 9, 0.03, 0.05)
		"wind", "fly":
			W.rope_coil(tm, by.call(0.9, 0.5), 0.36, 7)
			W.rope_coil(tm, by.call(1.6, 1.1), 0.28, 5)
			W.basket(tm, by.call(1.0, 1.7), "cloth", r, 1.2)
		"sew":
			W.basket(tm, by.call(0.9, 0.3), "cloth", r, 1.2)
			for k in 3:
				var a: Vector3 = by.call(1.7, -0.3 + k * 0.38) + Vector3(0, 0.15, 0)
				tm.tube([a, a + spot.basis.x * hand * 1.1], [0.15, 0.15], ["cloth_rust", "cloth_cream", "cloth_slate"][k], 12)
			F.stool(tm, by.call(0.5, 1.2))
		"stir":
			F.crate(tm, by.call(1.5, 0.4), 0.6, 20.0)
			W.bucket(tm, by.call(1.0, 1.0))
			W.sack(tm, by.call(1.9, 1.1), 40.0)
		"reach":
			for k in 5:
				W.sack(tm, by.call(1.1 + 0.55 * (k % 3), 0.2 + 0.5 * (k / 3)), k * 47.0)
		"sweep":
			W.basket(tm, by.call(1.2, 0.9), "herbs", r, 1.3)
			for k in 60:      # leaves swept together
				var a := k * 2.39996
				var p: Vector3 = by.call(-0.9 + cos(a) * 0.05 * sqrt(k) * 1.6, -0.9 + sin(a) * 0.05 * sqrt(k) * 1.6) + Vector3(0, 0.22 * maxf(0.0, 1.0 - k / 45.0) + 0.02, 0)
				var e := Vector3(cos(k * 1.7), 0.25 * sin(k * 3.1), sin(k * 1.7)) * 0.07
				var q := Vector3(-e.z, 0.02, e.x) * 0.6
				tm.tri(p - e, p + q, p + e, "leaf_autumn" if k % 3 else "leaf_gold", [], [])
				tm.tri(p - e, p + e, p - q, "leaf_autumn" if k % 3 else "leaf_gold", [], [])
		"marvel":
			if post[0] == "shipyard":
				_toolbox(tm, by.call(0.9, 0.2), r)
			else:
				W.basket(tm, by.call(0.7, 0.2), "apples", r, 1.2)
		"kneel":
			if post[4] == "A Reaper":
				for k in 3:      # corn cut and not yet bound
					var a: Vector3 = by.call(-0.8 + 0.8 * k, -0.95) + Vector3(0, 0.1, 0)
					tm.tube([a - spot.basis.x * 0.6, a, a + spot.basis.x * 0.6], [0.11, 0.07, 0.15], "straw", 8)
				W.bucket(tm, by.call(1.3, 0.8))
				return
			if post[4] == "A Sailmaker":
				W.basket(tm, by.call(0.9, 0.1), "cloth", r, 1.1)
				return
			for k in 5:
				W.candle(tm, by.call(-0.5 + 0.24 * k, -0.85 - 0.12 * (k % 2)), r.randf_range(0.08, 0.22), false)
			for k in 3:
				tm.herb(["daisy", "bells", "flowers"][k], by.call(0.35 + 0.22 * k, -0.8), 0.6, k * 2.0, Color(0.95, 0.9, 0.85))
			W.basket(tm, by.call(0.8, 0.35), "herbs", r, 0.9)
			if post[4] == "A Lantern-lighter":
				for k in 4:
					F.lantern(tm, by.call(1.0 + 0.4 * (k % 2), -0.5 + 0.45 * k), "lantern", 0.8)
		"mourn":
			for k in 4:
				tm.herb(["flowers", "bells", "daisy", "flowers"][k], by.call(-0.3 + 0.2 * k, -0.9), 0.6, k * 1.7, Color(0.95, 0.9, 0.85))
			W.candle(tm, by.call(0.6, -0.9), 0.2, false)


## A tray of tools: a mallet, two chisels, a wedge.
static func _toolbox(tm: TownMesh, at: Vector3, r: RandomNumberGenerator) -> void:
	tm.push_at(at, r.randf() * 360.0)
	J.plank(tm, Vector3(0, 0.05, 0), Vector3(0.34, 0.04, 0.72), "timber_old", 8950, {"arris": 0.01})
	for s: float in [-1.0, 1.0]:
		J.plank(tm, Vector3(s * 0.17, 0.13, 0), Vector3(0.03, 0.18, 0.72), "timber_old", 8951, {"arris": 0.008})
		J.plank(tm, Vector3(0, 0.18, s * 0.35), Vector3(0.34, 0.28, 0.03), "timber_old", 8952, {"arris": 0.008})
	tm.tube([Vector3(0, 0.34, -0.36), Vector3(0, 0.35, 0), Vector3(0, 0.34, 0.36)], [0.018, 0.018, 0.018], "timber", 7)
	tm.tube([Vector3(-0.08, 0.13, -0.25), Vector3(-0.06, 0.15, 0.16)], [0.016, 0.018], "timber", 7)
	tm.tube([Vector3(-0.12, 0.17, 0.2), Vector3(0.0, 0.17, 0.2)], [0.05, 0.05], "timber_old", 9)
	for k in 2:
		tm.tube([Vector3(0.05 + 0.05 * k, 0.12, -0.2), Vector3(0.05 + 0.05 * k, 0.13, 0.06), Vector3(0.05 + 0.05 * k, 0.13, 0.22)], [0.008, 0.012, 0.018], "iron_rust", 6)
	tm.pop()


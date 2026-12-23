extends Wonder
## The Same Letter: the tide has left a line of bottles, hundreds, some so old the
## glass has gone blind. There is a letter in each. Open one. Open another.

const MANY := 74
const LINES := ["\"I will leave this on the black beach, and one day somebody will open it.\"",
	"\"I will leave this on the black beach, and one day somebody will open it.\" The same hand. The same words.",
	"The same letter. This one adds: \"You have opened three.\"",
	"The same letter. This one adds: \"Please stop.\"",
	"The page is blank, and wet. The ink comes up slowly, while you hold it."]

var _read := 0
var _spots: Array = []


func build() -> void:
	var tide := 0.0
	for i in 60:
		if g(0, 8.0 - i * 0.3) + global_position.y < 0.45:
			tide = 8.0 - i * 0.3
			break
	var at: Array = [[], [], []]
	var notes: Array = []
	var good: Array = []
	for i in MANY:
		var x := rng.randf_range(-15.0, 15.0)
		x = signf(x) * pow(absf(x) / 15.0, 1.3) * 15.0
		var z := tide + sin(x * 0.35) * 0.9 + rng.randfn() * 0.55
		for k in 14:                                 # up or down the beach to the line the tide left
			z += clampf((0.42 - (g(x, z) + global_position.y)) * 2.0, -0.5, 0.5)
		z += rng.randfn() * 0.35
		var y := g(x, z)
		var s := rng.randf_range(0.85, 1.25)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.22, 0.10))
		if i % 9 == 0:
			b = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.2, 0.6))
		var xf := Transform3D(b.scaled(Vector3.ONE * s), Vector3(x, y + (0.022 if i % 9 else -0.07), z))
		(at[i % 3] as Array).append(xf)
		notes.append(xf * Transform3D(Basis(), Vector3(0.0, 0.03, 0.0)))
		if absf(x) < 8.0 and good.size() < 5 and good.all(func(q: Vector3) -> bool: return q.distance_to(xf.origin) > 1.7):
			good.append(xf.origin)
	for k in 3:
		many(load(DIR % "bottle"), look("bottle%d" % k, "wonder_bottle", {"tint": [Color(0.10, 0.22, 0.12), Color(0.22, 0.135, 0.045), Color(0.20, 0.28, 0.29)][k]}), at[k], 90.0)
	await breathe()
	tm.lathe(Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.017, 0.002), Vector2(0.018, 0.075), Vector2(0.016, 0.152), Vector2(0.013, 0.153), Vector2(0.012, 0.10), Vector2(0, 0.10)], 12, "cloth_cream")
	var roll := commit("Roll", null, 1.0)
	var mesh := roll.mesh
	roll.queue_free()
	many(mesh, look("letters", "wonder_ware", {"base": Color(0.55, 0.47, 0.33), "deep": Color(0.24, 0.18, 0.11), "high": Color(0.68, 0.61, 0.46), "spot": Color(0.42, 0.33, 0.20), "spots": 0.6, "grain": Vector3(30, 9, 30), "grain_amount": 0.4, "gloss": 0.05, "baked": 0.0}), notes, 60.0)
	for p: Vector3 in good:
		var spot := [false]
		use_spot(p + Vector3(0, 0.2, 0), 1.25, func() -> String: return "" if spot[0] else ("Open the bottle" if _read == 0 else "Open another"), func() -> void:
			spot[0] = true
			_open(p))
		_spots.append(spot)
	await boulders([[-7.5, 5.5, 1.1], [-8.6, 4.4, 0.6], [6.8, 6.6, 0.8]])
	chest(Vector3(-8.0, g(-8.0, 7.2), 7.2), 2, 2.6)


func _open(p: Vector3) -> void:
	sound("bottle_open", p, -3.0, rng.randf_range(0.9, 1.1), 18.0)
	_read += 1
	if _read == 3 and not memory().get("kept", false):
		keepsake(&"wonder_letter")
	else:
		say(LINES[mini(_read, LINES.size()) - 1], 6.0)


func rest() -> void:
	_read = 0
	for s: Array in _spots:
		s[0] = false

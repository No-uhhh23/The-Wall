extends Wonder
## The Long Table: split from one tree, laid for thirteen, in the middle of
## nowhere. Candles burn in the wind. Twelve chairs are pushed in and one is
## pulled out. Sit down and eat, and you are well again; and then the other
## twelve plates are empty, and the chairs have moved.

const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const HALF_LEN := 5.45
const TOP := 0.80

var _full := Node3D.new()        # the meal
var _eaten := Node3D.new()       # what is left of it
var _flames := Node3D.new()
var _chairs: Array = []          # {node, at, yaw}
var _sat := false
var _dark := 0.0
var _lamps: Array = []
var _murmur := 6.0


func build() -> void:
	var oak := look("oak", "wonder_ware", {"base": Color(0.36, 0.235, 0.135), "deep": Color(0.10, 0.06, 0.035), "high": Color(0.55, 0.41, 0.27), "spot": Color(0.27, 0.16, 0.085), "spots": 0.5, "grain": Vector3(1.6, 38.0, 38.0), "grain_amount": 0.75, "gloss": 0.24})
	var board := sculpt("board", oak, Transform3D(), null, 260.0)
	board.name = "Board"
	var s := BoxShape3D.new()
	s.size = Vector3(HALF_LEN * 2.0, TOP, 1.0)
	body_of(s, Transform3D(Basis(), Vector3(0, TOP * 0.5, 0)))
	var weave := {"grain": Vector3(170.0, 40.0, 170.0), "grain_amount": 0.5, "gloss": 0.08}
	var linen := look("linen", "wonder_ware", weave.merged({"base": Color(0.58, 0.52, 0.41), "deep": Color(0.36, 0.30, 0.22), "high": Color(0.66, 0.61, 0.50), "spot": Color(0.44, 0.36, 0.26), "spots": 0.35}))
	var madder := look("madder", "wonder_ware", weave.merged({"base": Color(0.27, 0.045, 0.04), "deep": Color(0.13, 0.02, 0.02), "high": Color(0.36, 0.10, 0.08), "spot": Color(0.19, 0.035, 0.03), "spots": 0.4}))
	_runner([1, 2, 3, 4])
	commit("Runner", null, 160.0).material_override = linen
	_runner([0, 5])
	commit("Hem", null, 160.0).material_override = madder
	await breathe()
	for n: Node3D in [_full, _eaten, _flames]:
		add_child(n)
	# Six a side, and one at the head: yours.
	var ash := look("chair", "wonder_ware", {"base": Color(0.31, 0.185, 0.10), "deep": Color(0.085, 0.045, 0.025), "high": Color(0.56, 0.39, 0.24), "grain": Vector3(46.0, 5.0, 46.0), "grain_amount": 0.7, "gloss": 0.36})
	for i in 13:
		var at: Vector3
		var yaw := 0.0
		if i == 12:
			at = Vector3(HALF_LEN + 0.95, 0, 0.12)
			yaw = -90.0
		else:
			var side := -1.0 if i % 2 == 0 else 1.0
			at = Vector3(-4.6 + (i / 2) * 1.72 + rng.randf_range(-0.1, 0.1), 0, side * 0.98)
			yaw = 180.0 if side > 0.0 else 0.0
		at.y = g(at.x, at.z)
		var c := Node3D.new()
		add_child(c)
		sculpt("chair_high" if i == 12 else "chair", ash, Transform3D(), c, 150.0)
		var seat := BoxShape3D.new()
		seat.size = Vector3(0.42, 0.5, 0.42)
		body_of(seat, Transform3D(Basis(), Vector3(0, 0.25, 0)), c)
		c.position = at
		c.rotation.y = deg_to_rad(yaw + rng.randf_range(-7.0, 7.0))
		_chairs.append({"node": c, "at": at, "yaw": c.rotation.y})
	await breathe()
	_meal()
	await breathe()
	_eaten.visible = false
	await _candles()
	commit("Candles", _flames, 160.0, false)
	await breathe()
	_tree()
	await breathe()
	use_spot(Vector3(HALF_LEN + 0.7, 1.0, 0.1), 2.2, func() -> String:
		return "" if _sat or _dark > 0.0 else "Sit down and eat", _eat)


## The place in front of chair i: on the board, turned to whoever sits there.
func _place(i: int) -> Transform3D:
	var c: Vector3 = _chairs[i].at
	var out := Vector3(1, 0, 0) if i == 12 else Vector3(0, 0, signf(c.z))
	var at := Vector3(HALF_LEN - 0.30, TOP, 0) if i == 12 else Vector3(c.x, TOP, signf(c.z) * 0.285)
	return Transform3D(Basis(out.cross(Vector3.UP).normalized() * -1.0, Vector3.UP, out), at)


## Many of one sculpt, in one draw.
func _many(what: String, mat: Material, at: Array, parent: Node3D) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load(DIR % what)
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.visibility_range_end = 90.0
	parent.add_child(mi)


func _meal() -> void:
	var clay := look("dish", "wonder_ware", {"base": Color(0.50, 0.44, 0.35), "deep": Color(0.20, 0.15, 0.11), "high": Color(0.62, 0.56, 0.46), "spot": Color(0.36, 0.29, 0.21), "spots": 0.45, "grain": Vector3.ONE * 60.0, "grain_amount": 0.25, "gloss": 0.55})
	var pewter := look("pewter", "wonder_ware", {"base": Color(0.42, 0.40, 0.37), "deep": Color(0.10, 0.09, 0.08), "high": Color(0.74, 0.71, 0.64), "grain": Vector3.ONE * 40.0, "grain_amount": 0.35, "gloss": 0.62, "metal": 0.2})
	var crust := look("crust", "wonder_ware", {"base": Color(0.60, 0.36, 0.14), "deep": Color(0.25, 0.11, 0.035), "high": Color(0.80, 0.62, 0.36), "spot": Color(0.42, 0.20, 0.06), "spots": 0.7, "grain": Vector3.ONE * 55.0, "grain_amount": 0.4, "gloss": 0.22})
	var skin := look("roast", "wonder_ware", {"base": Color(0.50, 0.215, 0.06), "deep": Color(0.14, 0.045, 0.015), "high": Color(0.72, 0.42, 0.16), "spot": Color(0.29, 0.095, 0.025), "spots": 0.8, "grain": Vector3.ONE * 48.0, "grain_amount": 0.45, "gloss": 0.66})
	var peel := look("fruit", "wonder_ware", {"base": Color(0.42, 0.055, 0.045), "deep": Color(0.10, 0.02, 0.03), "high": Color(0.62, 0.30, 0.12), "spot": Color(0.44, 0.36, 0.07), "spots": 0.9, "grain": Vector3.ONE * 70.0, "grain_amount": 0.2, "gloss": 0.62})
	var bone := look("bones", "wonder_ware", {"base": Color(0.62, 0.52, 0.38), "deep": Color(0.24, 0.13, 0.07), "high": Color(0.78, 0.71, 0.58), "spot": Color(0.40, 0.22, 0.11), "spots": 0.6, "grain": Vector3.ONE * 50.0, "grain_amount": 0.4, "gloss": 0.3})
	var turn := func(at: Vector3, yaw: float, size := 1.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at)
	var dishes: Array = []
	var cups: Array = []
	var fallen: Array = []
	var loaves: Array = []
	var pies: Array = []
	var fruits: Array = []
	var meats: Array = []
	var picked: Array = []
	for i in 13:
		var p := _place(i)
		dishes.append(p)
		cups.append(p * turn.call(Vector3(0.235, 0, -0.10), rng.randf() * TAU))
		var tipped := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 1.47)
		fallen.append(p * Transform3D(tipped, Vector3(0.24, 0.036, -0.10)))
		picked.append(p * turn.call(Vector3(0, 0.006, 0), rng.randf() * TAU))
		match i % 4:
			0: loaves.append(p * turn.call(Vector3(0, 0.014, 0), rng.randf() * TAU, 0.62))
			1: meats.append(p * turn.call(Vector3(0, 0.012, 0), rng.randf() * TAU, 0.42))
			2: pies.append(p * turn.call(Vector3(0, 0.013, 0), rng.randf() * TAU, 0.66))
			3: fruits.append(p * turn.call(Vector3(0, 0.013, 0), rng.randf() * TAU, 0.6))
	var y := TOP + 0.012
	var platters: Array = []
	for m: Array in [[-2.9, 0.4], [0.35, 2.7], [3.35, 1.2]]:
		meats.append(turn.call(Vector3(m[0], y + 0.03, 0.0), m[1], 1.25))
		platters.append(turn.call(Vector3(m[0], y, 0.0), m[1], 1.0) * Transform3D(Basis.from_scale(Vector3(1.75, 1.5, 2.2)), Vector3.ZERO))
	for m: Array in [[-1.55, 0.0], [2.05, 1.0]]:
		pies.append(turn.call(Vector3(m[0], y, 0.02), m[1], 1.15))
	for m: Array in [[-4.05, 0.7], [1.25, 0.3], [4.45, 2.0]]:
		fruits.append(turn.call(Vector3(m[0], y, 0.0), m[1], 1.15))
	for m: Array in [[-0.55, 0.5], [-0.50, 2.2], [2.75, 1.0], [-3.55, 2.6]]:
		loaves.append(turn.call(Vector3(m[0], y, -0.03 + 0.1 * float(m[0] == -0.5)), m[1], 1.0))
	_many("dish", clay, dishes, self)
	_many("fruit", peel, fruits, _full)
	_many("loaf", crust, loaves, _full)
	_many("pie", crust, pies, _full)
	_many("roast", skin, meats, _full)
	_many("goblet", pewter, cups, _full)
	_many("goblet", pewter, fallen, _eaten)
	_many("bones", bone, picked, _eaten)
	for p: Transform3D in platters:
		_many("bones", bone, [p.scaled_local(Vector3.ONE * 0.8)], _eaten)
	# Big platters: turned pewter, under the birds.
	for p: Transform3D in platters:
		tm.lathe(p.origin, [Vector2(0, 0.0), Vector2(0.17, 0.0), Vector2(0.24, 0.018), Vector2(0.30, 0.026), Vector2(0.305, 0.031), Vector2(0.24, 0.026), Vector2(0.17, 0.010), Vector2(0, 0.008)], 28, "steel")
	commit("Platters", null, 90.0).material_override = pewter


## A long cloth down the middle, creased, its ends hanging over the edge.
func _runner(strips: Array) -> void:
	const N := 60
	var prev: Array = []
	for i in N + 1:
		var x := lerpf(-HALF_LEN - 0.34, HALF_LEN + 0.34, float(i) / N)
		var over := maxf(absf(x) - HALF_LEN + 0.03, 0.0)
		var row: Array = []
		for k in 7:
			var z := (k - 3) * 0.066 + 0.02 * sin(x * 1.1)
			var y := TOP + 0.006 + 0.003 * sin(x * 13.0 + k * 1.7) + 0.003 * sin(x * 5.0 - k) - over * 1.3
			row.append(Vector3(signf(x) * (minf(absf(x), HALF_LEN + 0.01) + over * 0.10 + 0.035 * over * 3.0 * sin(k * 2.1)), y, z))
		if not prev.is_empty():
			for k: int in strips:
				tm.quad(prev[k + 1], row[k + 1], row[k], prev[k], "cloth_cream")
		prev = row


func _candles() -> void:
	var y := TOP + 0.012
	for x: float in [-4.9, -3.35, -2.1, -0.95, 0.85, 2.45, 3.95, 4.8]:
		await breathe()
		_candle(Vector3(x, y, rng.randf_range(-0.10, 0.10)), rng.randf_range(0.10, 0.24))
	for x: float in [-3.4, 0.2, 3.7]:
		_lamps.append(lamp(Vector3(x, TOP + 0.75, 0), Color(1.0, 0.68, 0.34), 1.5, 6.5, _flames))


## A pricket of beaten brass and a tallow candle that has run down one side.
func _candle(p: Vector3, h: float) -> void:
	tm.lathe(p, [Vector2(0, 0), Vector2(0.058, 0), Vector2(0.064, 0.006), Vector2(0.060, 0.011), Vector2(0.024, 0.013), Vector2(0.014, 0.024), Vector2(0.013, 0.042), Vector2(0.021, 0.048), Vector2(0.030, 0.056), Vector2(0.031, 0.062), Vector2(0, 0.060)], 20, "brass")
	var q := p + Vector3(0, 0.060, 0)
	tm.lathe(q, [Vector2(0.025, 0), Vector2(0.021, 0.008), Vector2(0.0195, h * 0.5), Vector2(0.0205, h - 0.008), Vector2(0.0175, h), Vector2(0.006, h - 0.007), Vector2(0, h - 0.008)], 16, "wax")
	for i in 4:                              # drips
		var a := rng.randf_range(-0.9, 0.9) + (PI if i == 3 else 0.0)
		var r := Vector3(cos(a), 0, sin(a)) * 0.0205
		var low := h * rng.randf_range(0.15, 0.7)
		tm.tube([q + r * 0.9 + Vector3(0, h - 0.004, 0), q + r + Vector3(0, (h + low) * 0.5, 0), q + r + Vector3(0, low, 0)], [0.0035, 0.0045, 0.0062], "wax", 6)
	tm.tube([q + Vector3(0, h - 0.01, 0), q + Vector3(0.002, h + 0.012, 0)], [0.0014, 0.0011], "coal", 4)
	tm.lathe(q + Vector3(0.002, h + 0.004, 0), [Vector2(0.001, 0), Vector2(0.0085, 0.009), Vector2(0.0095, 0.017), Vector2(0.006, 0.034), Vector2(0.0022, 0.050), Vector2(0, 0.060)], 10, "candle")


## An old tree leans over the table, lanterns in it.
func _tree() -> void:
	var at := Vector3(-3.4, 0, 6.6)
	at.y = g(at.x, at.z) - 0.1
	TownProps.grow(self, [["spreading", Transform3D(Basis(Vector3.UP, 1.1).scaled(Vector3.ONE * 1.45), at), Color(0.44, 0.52, 0.24)]])
	var c := CylinderShape3D.new()
	c.radius = 0.8
	c.height = 5.0
	body_of(c, Transform3D(Basis(), at + Vector3(0, 2.5, 0)))
	for l: Vector3 in [Vector3(-2.0, 3.1, 3.4), Vector3(-0.2, 3.5, 4.6), Vector3(-4.6, 2.9, 3.6), Vector3(-6.2, 3.3, 5.4)]:
		tm.tube([l + Vector3(rng.randf_range(-0.05, 0.05), 2.6, 0.05), l + Vector3(0, 1.2, 0), l + Vector3(0, 0.36, 0)], [0.008, 0.008, 0.008], "rope", 4)
		TownFurniture.lantern(tm, l, "lantern", 0.95)
	chest(Vector3(-4.1, g(-4.1, 8.6), 8.6), 1, PI)      # in the roots, behind the trunk
	commit("Lanterns", null, 200.0, false)
	_lamps.append(lamp(Vector3(-2.2, 2.9, 4.0), Color(1.0, 0.70, 0.38), 1.3, 8.0))


func _eat() -> void:
	_sat = true
	_dark = 3.4
	_flames.visible = false                   # every candle at once
	sound("table_hush", Vector3(0, 1.2, 0), -2.0, 1.0, 40.0)
	var h := Combat.health_of(player)
	if h:
		h.heal(99999.0)


func tick(delta: float, d: float) -> void:
	for l: OmniLight3D in _lamps:                 # candlelight is nothing next to the sun
		l.light_energy = lerpf(0.12, 1.3, night())
	if _dark > 0.0:
		var was := _dark
		_dark -= delta
		if was > 1.2 and _dark <= 1.2:        # in the dark, they ate
			_full.visible = false
			_eaten.visible = true
			for i in 12:
				var c: Dictionary = _chairs[i]
				var n: Node3D = c.node
				var back := Vector3(0, 0, signf(c.at.z)) * rng.randf_range(0.35, 0.8)
				n.position = c.at + back
				n.position.y = g(n.position.x, n.position.z)
				n.rotation.y = c.yaw + rng.randf_range(-0.9, 0.9)
		if _dark <= 0.0:
			_flames.visible = true
			if not keepsake(&"wonder_place_card"):
				say("Your plate is empty. So are the other twelve.", 6.0)
	_murmur -= delta
	if _murmur < 0.0 and d > 16.0 and d < 45.0:
		_murmur = rng.randf_range(8.0, 15.0)    # voices, cutlery; never when you are close
		sound("table_murmur", Vector3(0, 1.0, 0), -10.0, rng.randf_range(0.94, 1.05), 50.0)


## Next time, it is laid again.
func rest() -> void:
	if not _sat:
		return
	_sat = false
	_full.visible = true
	_eaten.visible = false
	for c: Dictionary in _chairs:
		(c.node as Node3D).position = c.at
		(c.node as Node3D).rotation.y = c.yaw

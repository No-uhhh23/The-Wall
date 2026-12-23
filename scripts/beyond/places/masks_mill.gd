extends BeyondPlace
## The Mill of Masks: a crooked mill that has never ground corn. Wooden faces
## hang from its sails, its walls and the posts round it. They face away from
## you, and then, when you look again, they do not. Put one on and you see who
## they belong to.

const Eye := Vector3(0, 13.2, -4.9)            # the hub of the sails
const KINDS := ["mask0", "mask1", "mask2"]

var _sails := Node3D.new()
var _faces: Array = []                  # {node, home, tilt}
var _crowd: Array[MeshInstance3D] = []
var _worn := -1.0
var _again := 0.0
var _tint: ColorRect
var _murmur := 5.0
var _wood: Array[ShaderMaterial] = []


func build() -> void:
	wake = 150.0
	for c: Array in [["maskwood_pale", Color(0.44, 0.34, 0.23), Color(0.58, 0.47, 0.33)], ["maskwood_red", Color(0.27, 0.085, 0.05), Color(0.46, 0.27, 0.16)], ["maskwood_dark", Color(0.13, 0.10, 0.085), Color(0.34, 0.26, 0.18)], ["maskwood_white", Color(0.52, 0.49, 0.42), Color(0.42, 0.33, 0.24)]]:
		_wood.append(look(c[0], "wonder_ware", {"base": c[1], "deep": (c[1] as Color).darkened(0.72), "high": c[2], "spot": (c[2] as Color).darkened(0.25), "spots": 0.35, "grain": Vector3(30.0, 3.0, 30.0), "grain_amount": 0.55, "gloss": 0.28}))
	_tower()
	put("Mill", 900.0)
	await breathe()
	_sail_frame()
	put("SailMesh", 900.0, _sails)
	await breathe()
	# On the sails: one to every other bar, looking out.
	for k in 4:
		for j in 6:
			await breathe()
			var turn := Basis(Vector3.BACK, TAU * k / 4.0 + 0.12)
			var at := turn * Vector3(1.05 + 0.28 * (j % 2), 2.7 + j * 1.25, -0.16)
			var m := _mask(at, 0.0, rng.randf_range(0.42, 0.60), _sails, true)
			m.rotation = Vector3(0, 0, rng.randf_range(-0.4, 0.4))
	await breathe()
	# On the tower's front.
	for i in 13:
		await breathe()
		var a := rng.randf_range(-1.25, 1.25)
		var h := 3.6 + i * 0.62
		var r := _r(h) + 0.10
		if absf(a) < 0.25 and h > 7.0:
			continue
		var p := Vector3(sin(a) * r, h, -cos(a) * r) + _bend(h)
		_mask(p, -a, rng.randf_range(0.36, 0.62), self, true)
	await breathe()
	await _posts()
	put("Posts", 260.0)
	var shade := stone("masks_crowd", Color(0.10, 0.09, 0.09), Color(0.06, 0.055, 0.06), Color(0.2, 0.15, 0.1), 0.1, 0.1)
	for i in 11:
		await breathe()
		var a := TAU * i / 11.0
		var n := sculpt("onlooker%d" % (i % 4), shade, Transform3D(Basis(Vector3.UP, PI - a), Vector3.ZERO), null, 120.0)
		var f := figure(KINDS[i % 3], _wood[i % 4], Transform3D(Basis.from_scale(Vector3.ONE * 0.185), Vector3(0, 1.66, -0.24)), false, n)
		f.visibility_range_end = 120.0
		n.visible = false
		_crowd.append(n)
	await breathe()
	lamp(Vector3(-1.6, 3.0, -5.6), Color(1.0, 0.62, 0.28), 1.6, 11.0)
	var c := Vector3(5.8, 0, 3.2)
	c.y = g(c.x, c.z)
	chest(c, 4, 1.2)
	await boulders([[-16, 13, 0.8], [-18, 11, 0.5], [21, 16, 1.0], [-27, -12, 0.7]])
	use_spot(Vector3(0, 1.3 + g(0, -10.5), -10.5), 2.6, func() -> String:
		return "Put on a mask" if _worn < 0.0 and _again <= 0.0 else "", _wear)


func _r(h: float) -> float:
	return lerpf(4.1, 2.7, clampf(h / 12.4, 0.0, 1.0)) + 0.10 * sin(h * 1.3)


func _bend(h: float) -> Vector3:
	return Vector3(0.95, 0, 0.0) * pow(clampf(h / 12.4, 0.0, 1.0), 2.0)


func _tower() -> void:
	var foot := g(0, 0)
	var prof: Array = [Vector2(4.75, -1.4), Vector2(4.65, 0.3), Vector2(4.35, 0.85)]
	for i in 12:
		prof.append(Vector2(_r(1.4 + i), 1.4 + i))
	tm.lathe(Vector3(0, foot, 0), prof, 26, "mill_wall", Vector3(1.05, 0, 0))
	var s := CylinderShape3D.new()
	s.radius = 3.9
	s.height = 14.0
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, foot + 6.0, 0)), "wood")
	for i in 11:                             # corner timbers, following the lean
		var a := TAU * i / 11.0 + 0.15
		var pts: Array = []
		for k in 8:
			var h := lerpf(0.2, 12.4, k / 7.0)
			pts.append(Vector3(sin(a) * (_r(h) + 0.02), foot + h, -cos(a) * (_r(h) + 0.02)) + _bend(h))
		beam(pts, 0.24, 0.20, "wreck_rib", Vector3(sin(a), 0, -cos(a)), 0.8)
	for h: float in [3.0, 7.6, 12.2]:
		var ring: Array = []
		for k in 27:
			var a := TAU * k / 26.0
			ring.append(Vector3(sin(a) * (_r(h) + 0.07), foot + h + rng.randf_range(-0.03, 0.03), -cos(a) * (_r(h) + 0.07)) + _bend(h))
		beam(ring, 0.16, 0.26, "wreck_rib")
	# A door too narrow, a step, a lantern.
	var z := -_r(1.3) - 0.24
	for i in 4:
		beam([Vector3(-0.36 + i * 0.24, foot + 0.35, z), Vector3(-0.36 + i * 0.24, foot + 2.7, z + 0.10)], 0.225, 0.08, "wreck_wood", Vector3.FORWARD)
	beam([Vector3(-0.62, foot, z), Vector3(-0.56, foot + 1.6, z), Vector3(-0.60, foot + 2.95, z + 0.1)], 0.24, 0.26, "wreck_rib", Vector3.RIGHT)
	beam([Vector3(0.62, foot, z), Vector3(0.66, foot + 1.4, z), Vector3(0.58, foot + 2.95, z + 0.1)], 0.24, 0.26, "wreck_rib", Vector3.RIGHT)
	beam([Vector3(-0.95, foot + 2.86, z), Vector3(0, foot + 2.98, z), Vector3(0.98, foot + 2.84, z)], 0.28, 0.26, "wreck_rib")
	beam([Vector3(-1.05, foot + 0.08, z - 0.45), Vector3(1.0, foot + 0.10, z - 0.4)], 0.75, 0.22, "wreck_wood")
	for w: Array in [[5.6, 0.75], [9.6, -0.6], [8.2, 2.5], [4.8, -2.2]]:
		var h: float = w[0]
		tm.push(Transform3D(Basis(Vector3.UP, -float(w[1])), Vector3(0, foot + h, 0) + _bend(h)))
		var r := _r(h)
		tm.box(Vector3(0, 0, -r), Vector3(0.62, 0.92, 0.10), "lantern" if h < 6.0 else "obsidian", Vector3.ZERO, false)
		for sd: float in [-1.0, 1.0]:
			beam([Vector3(sd * 0.38, -0.55, -r - 0.06), Vector3(sd * 0.36, 0.55, -r - 0.05)], 0.13, 0.13, "wreck_rib", Vector3.RIGHT)
			beam([Vector3(-0.50, sd * 0.53, -r - 0.06), Vector3(0.50, sd * 0.55, -r - 0.06)], 0.13, 0.14, "wreck_rib")
		beam([Vector3(0.02, -0.5, -r - 0.07), Vector3(-0.02, 0.5, -r - 0.07)], 0.05, 0.05, "wreck_rib", Vector3.RIGHT)
		tm.pop()
	# The cap, pulled down like a hat.
	var top := Vector3(0, foot + 12.35, 0) + _bend(12.4)
	tm.lathe(top, [Vector2(3.55, -0.42), Vector2(3.65, -0.28), Vector2(3.2, 0.35), Vector2(2.6, 1.5), Vector2(1.9, 2.8), Vector2(1.15, 4.1), Vector2(0.5, 5.3), Vector2(0.10, 6.3), Vector2(0.0, 6.4)], 22, "mill_roof", Vector3(0.7, 0, 1.5))
	tm.lathe(top, [Vector2(0.0, 0.3), Vector2(2.2, 0.2), Vector2(3.55, -0.42)], 22, "wreck_rib")
	beam([top + Vector3(-0.95, 0.85, 1.0), top + Vector3(-0.95, 0.85, -4.7)], 0.55, 0.55, "wreck_rib")
	add_child(_sails)
	_sails.position = Vector3(0, foot, 0) + Eye
	var tail: Array = [top + Vector3(-0.2, 0.3, 2.8), top + Vector3(-0.4, -4.5, 5.4), Vector3(0.4, g(0.4, 9.0) + 0.6, 9.0)]
	beam(tail, 0.24, 0.24, "wreck_rib")


func _sail_frame() -> void:
	tm.lathe(Vector3(0, 0, 0), [Vector2(0.0, -0.3), Vector2(0.42, -0.25), Vector2(0.5, 0.0), Vector2(0.42, 0.25), Vector2(0.0, 0.3)], 12, "wreck_iron")
	for k in 4:
		tm.push(Transform3D(Basis(Vector3.BACK, TAU * k / 4.0 + 0.12), Vector3.ZERO))
		beam([Vector3(0, 0.1, 0), Vector3(0.03, 5.0, 0), Vector3(-0.04, 10.3, 0.08)], 0.32, 0.28, "wreck_rib", Vector3.BACK, 0.5)
		for x: float in [0.62, 1.95]:
			beam([Vector3(x, 2.0, -0.04), Vector3(x + 0.05, 9.9, 0.04)], 0.08, 0.08, "wreck_rib", Vector3.BACK)
		for j in 13:
			var y := 2.1 + j * 0.62
			if rng.randf() < 0.88:
				beam([Vector3(-0.5, y, -0.05), Vector3(2.02, y + rng.randf_range(-0.05, 0.05), -0.05)], 0.065, 0.065, "wreck_rib", Vector3.BACK)
		for j in 5:                         # and rags of cloth
			var y := 2.4 + j * 1.6
			if rng.randf() < 0.7:
				var a := Vector3(0.64, y, 0.03)
				var b := Vector3(1.9, y + 0.05, 0.03)
				var c := Vector3(1.9 - rng.randf() * 0.7, y + 1.4, 0.10)
				var d := Vector3(0.70, y + 1.0 + rng.randf() * 0.5, 0.08)
				tm.quad(a, b, c, d, "wreck_sail", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
				tm.quad(a, b, c, d, "wreck_sail", [], [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])
		tm.pop()


func _mask(at: Vector3, yaw: float, size: float, parent: Node3D, fixed := false) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = at + (Vector3(0, g(0, 0), 0) if fixed and parent == self else Vector3.ZERO)
	n.rotation.y = yaw
	var f := figure(KINDS[rng.randi() % 3], _wood[rng.randi() % 4], Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(0, 0, -size * 0.25)), false, n)
	f.visibility_range_end = 240.0
	if not fixed:
		_faces.append({"node": n, "home": yaw, "swing": rng.randf() * TAU})
	return n


## Posts with crossbars, in no order; masks on cords from each arm.
func _posts() -> void:
	for i in 15:
		var a := 0.32 + (TAU - 0.64) * i / 14.0 + rng.randf_range(-0.10, 0.10)
		var r := rng.randf_range(12.5, 30.0)
		var p := Vector3(sin(a) * r, 0, -cos(a) * r)
		p.y = g(p.x, p.z)
		var tall := rng.randf_range(2.6, 4.4)
		var yaw := rng.randf() * PI
		var arm := Vector3(cos(yaw), 0, sin(yaw))
		var top := p + Vector3(rng.randf_range(-0.2, 0.2), tall, rng.randf_range(-0.2, 0.2))
		beam([p - Vector3(0, 0.5, 0), p.lerp(top, 0.5) + Vector3(0.05, 0, -0.03), top], 0.20, 0.18, "wreck_rib", Vector3.RIGHT, 0.7)
		var s := CylinderShape3D.new()
		s.radius = 0.15
		s.height = tall
		tm.add_shape(s, Transform3D(Basis(), p + Vector3(0, tall * 0.5, 0)), "wood")
		var half := rng.randf_range(0.7, 1.15)
		var y := top - Vector3(0, 0.30, 0)
		beam([y - arm * half + Vector3(0, rng.randf_range(-0.12, 0.05), 0), y, y + arm * half + Vector3(0, rng.randf_range(-0.05, 0.14), 0)], 0.12, 0.12, "wreck_rib")
		for sd: float in [-1.0, 1.0]:
			if rng.randf() < 0.2:
				continue
			var hook := y + arm * half * 0.82 * sd
			var cord := rng.randf_range(0.35, 1.0)
			var size := rng.randf_range(0.30, 0.48)
			tm.tube([hook, hook - Vector3(0, cord, 0)], [0.013, 0.013], "wreck_rope", 5)
			_mask(hook - Vector3(0, cord + size * 0.95, 0), rng.randf() * TAU, size, self)
		if i % 4 == 3:
			await breathe()


func _wear() -> void:
	_worn = 0.0
	_again = 40.0
	sound("table_hush", Vector3(0, 1.6, -9), 2.0, 0.7, 60.0)
	if _tint == null:
		var layer := CanvasLayer.new()
		layer.layer = 80
		_tint = ColorRect.new()
		_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/mask_holes.gdshader")
		_tint.material = m
		layer.add_child(_tint)
		add_child(layer)
	_tint.visible = true


func tick(delta: float, d: float) -> void:
	_sails.rotation.z = wrapf(_sails.rotation.z - delta * 0.16, -PI, PI)
	_again = maxf(0.0, _again - delta)
	var p := you()
	for it: Dictionary in _faces:
		var n: Node3D = it.node
		it.swing = float(it.swing) + delta * 0.9
		n.rotation.z = sin(it.swing) * 0.09
		if d < 60.0 and not in_view(n.global_position, 0.7):           # when you look again, it is looking at you
			var want := atan2(n.position.x - p.x, n.position.z - p.z)
			n.rotation.y = lerp_angle(n.rotation.y, want, minf(1.0, delta * 2.5))
	_murmur -= delta
	if _murmur < 0.0 and d < 60.0:
		_murmur = rng.randf_range(7.0, 14.0)
		sound("table_murmur" if _worn >= 0.0 or rng.randf() < 0.4 else "chain_knock", Eye, -8.0, rng.randf_range(0.6, 0.8), 70.0)
	if _worn < 0.0:
		return
	var was := _worn
	_worn += delta
	var on := clampf(_worn / 0.8, 0.0, 1.0) * clampf((13.0 - _worn) / 0.8, 0.0, 1.0)
	(_tint.material as ShaderMaterial).set_shader_parameter("on", on)
	if was < 0.8 and _worn >= 0.8:                      # they were here all along, all round you
		sound("table_murmur", p + Vector3(0, 1.6, 0), 3.0, 0.8, 40.0)
		for i in _crowd.size():
			var a := TAU * i / _crowd.size() + 0.2
			var r := 3.4 + 1.7 * float(i * 7 % 5) / 4.0
			var q := Vector3(p.x + sin(a) * r, 0, p.z - cos(a) * r)
			q.y = g(q.x, q.z)
			_crowd[i].position = q
			_crowd[i].rotation.y = PI - a
			_crowd[i].visible = true
	if _worn > 0.8 and _worn < 12.5:
		for n in _crowd:                                # and they step in
			var to := (p - n.position) * Vector3(1, 0, 1)
			if to.length() > 1.9:
				n.position += to.normalized() * delta * 0.13
	if was < 12.6 and _worn >= 12.6:
		for n in _crowd:
			n.visible = false
	if _worn > 13.0:
		_worn = -1.0
		_tint.visible = false
		if not keepsake(&"place_blank_mask"):
			say("You hang it back on its cord. It is still warm.")


func rest() -> void:
	_worn = -1.0
	if _tint:
		_tint.visible = false
	for n in _crowd:
		n.visible = false

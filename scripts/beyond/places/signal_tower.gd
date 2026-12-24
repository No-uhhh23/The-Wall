extends "res://scripts/beyond/places/stead.gd"
## The Long Arm: a signal tower with two arms that still ask the same question of the
## cloud, all day. Climb round it, light the basket, and for once somebody answers.

const TALL := 13.0
const R := 2.5

var _arms: Array = []
var _fire: Node3D
var _light: OmniLight3D
var _answer: MeshInstance3D
var _lit := -1.0
var _pose := 0
var _next := 3.0
const POSES := [[40.0, -50.0], [90.0, -20.0], [135.0, 45.0], [20.0, -110.0], [75.0, 75.0]]


func tint() -> Dictionary:
	return {"stone_a": Color(0.62, 0.60, 0.55), "stone_b": Color(0.47, 0.47, 0.46), "stone_c": Color(0.72, 0.69, 0.61)}


func draw() -> void:
	var key := "stone_big_cut"
	var foot := k._span(Vector3.ZERO, 8, 8).x - 0.7
	# the drum: a battered foot, then courses to the top, solid inside
	k.lay(TAU * 3.0, Kit.round_about(Vector3.ZERO, 3.0), 1.0, 1.15, [], {"key": key, "course": 0.55, "bend": 3.0, "foot": foot, "plinth": false})
	k.lay(TAU * R, Kit.round_about(Vector3.ZERO, R), 0.8, TALL, [[3.93, 0.55, -1.0, 2.3, true], [8.4, 0.22, 5.0, 6.3, true], [1.0, 0.22, 7.6, 8.9, true], [12.2, 0.22, 9.4, 10.6, true]], {"key": key, "course": 0.48, "bend": R, "foot": 0.6, "plinth": false})
	k.tm.lathe(Vector3.ZERO, [Vector2(R + 0.02, foot), Vector2(R + 0.02, TALL)], 20, "ancient_dark")
	# belts, a corbelled head, a parapet with one side gone
	for y: float in [4.1, 8.6]:
		for i in 22:
			var a := TAU * i / 22.0
			k.tm.push(Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a), 0, sin(a)) * (R + 0.42) + Vector3(0, y, 0)))
			Kit.Stones.block(k.tm, Vector3.ZERO, Vector3(0.76, 0.24, 0.24), "stone_dark_cut", Vector3.ZERO, 2, 0.05)
			k.tm.pop()
	for i in 18:
		var a := TAU * i / 18.0
		k.tm.push(Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a), 0, sin(a)) * (R + 0.45) + Vector3(0, TALL - 0.35, 0)))
		for j in 3:
			Kit.Stones.block(k.tm, Vector3(0, -0.34 * j, 0.30 - 0.20 * j), Vector3(0.42, 0.34, 0.95 - 0.22 * j), "stone_dark_cut", Vector3.ZERO, 2, 0.06)
		k.tm.pop()
	k.tm.lathe(Vector3.ZERO, [Vector2(0, TALL - 0.35), Vector2(3.75, TALL - 0.35), Vector2(3.8, TALL - 0.28), Vector2(3.8, TALL), Vector2(3.72, TALL + 0.05), Vector2(0, TALL + 0.05)], 26, "flagstone")
	k.tm.add_shape(TownMesh.cyl_shape(3.75, 0.4), Transform3D(Basis(), Vector3(0, TALL - 0.15, 0)), "stone")
	for i in 20:
		var a := TAU * i / 20.0
		if i in [5, 6, 13]:      # where the stair comes up, and where a storm got in
			continue
		k.tm.push(Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a), 0, sin(a)) * 3.55 + Vector3(0, TALL, 0)))
		var h := 1.15 if i % 2 else 0.72
		Kit.Stones.block(k.tm, Vector3(0, h * 0.5, 0), Vector3(1.08, h, 0.42), key, Vector3.ZERO, 3, 0.05)
		k.tm.pop()
		k._box_shape(Vector3(cos(a), 0, sin(a)) * 3.55 + Vector3(0, TALL + 0.6, 0), Vector3(1.0, 1.2, 0.4), "stone", Basis(Vector3.UP, -a + PI * 0.5))
	k.round_steps(Vector3.ZERO, R + 0.38, 1.35, 1.95 - 6.0, 6.0, k._g(3.55 * cos(1.95 - 6.0), 3.55 * sin(1.95 - 6.0)) + 0.05, TALL + 0.05, "stone_dark_cut", true, 0.95)
	# a door at the foot, shut and bleached, facing the way one comes
	var b := Basis(Vector3.UP, 0.0)
	k.tm.push(Transform3D(b, Vector3(0, 0.0, R + 0.16)))
	k.boarding(-0.66, 0.66, -0.2, 2.45, 0.0, "boards_grey", [], 0.0)
	for y: float in [0.6, 1.8]:
		k.tm.box(Vector3(0, y, 0.05), Vector3(1.0, 0.07, 0.03), "iron_rust", Vector3.ZERO, false)
	k.tm.pop()
	# the mast that carries the arms, stayed with rope to the parapet
	k.pole(Vector3(0, TALL - 0.2, 0), Vector3(0, TALL + 8.4, 0), 0.24, 0.15, "timber_old", null, 10, 0.008)
	k.pole_shape(Vector3(0, TALL, 0), Vector3(0, TALL + 4, 0), 0.25)
	for i in 4:
		var a := TAU * i / 4.0 + 0.6
		k.rope(Vector3(0, TALL + 5.4, 0), Vector3(cos(a) * 3.4, TALL + 0.8, sin(a) * 3.4), 0.08, 0.026)
	for y: float in [1.4, 6.9]:
		k.lashing(Vector3(0, TALL + y, 0), Vector3.UP, 0.26)
	k.ladder(Vector3(0.62, TALL, 0.25), Vector3(0.22, TALL + 6.0, 0.12), 0.42)
	k.flags.streamer(Vector3(0, TALL + 8.3, 0), Vector3(0.8, 0.05, 0.4), 3.4, 0.5, Kit.Flags.RUST, true)
	# cranks and lines that move the arms, worked from below
	k.into(Vector3(1.4, TALL + 0.05, -1.5), 25.0)
	for sx: float in [-0.35, 0.35]:
		k.pole(Vector3(sx, 0, 0), Vector3(sx, 1.0, 0), 0.07, 0.06, "timber_old", null, 7)
	k.tm.tube([Vector3(-0.5, 0.92, 0), Vector3(0.5, 0.92, 0)], [0.12, 0.12], "rope", 10)
	k.tm.tube([Vector3(0.5, 0.92, 0), Vector3(0.62, 0.92, 0), Vector3(0.64, 0.62, 0), Vector3(0.86, 0.60, 0)], [0.03, 0.03, 0.03, 0.035], "iron_rust", 6)
	k.out()
	# the fire basket, out over the edge on the cloud's side
	var f := Vector3(-2.2, TALL + 0.05, -1.7)
	for i in 3:
		var a := TAU * i / 3.0
		k.pole(f + Vector3(cos(a), 0, sin(a)) * 0.6, f + Vector3(cos(a) * 0.14, 1.5, sin(a) * 0.14), 0.06, 0.05, "timber_old", null, 7)
	for i in 10:
		var a := TAU * i / 10.0
		var d := Vector3(cos(a), 0, sin(a))
		k.tm.tube([f + d * 0.16 + Vector3(0, 1.38, 0), f + d * 0.40 + Vector3(0, 1.55, 0), f + d * 0.56 + Vector3(0, 1.9, 0), f + d * 0.66 + Vector3(0, 2.3, 0)], [0.035, 0.035, 0.03, 0.02], "iron_rust", 5)
	for y: Vector2 in [Vector2(1.62, 0.45), Vector2(2.1, 0.61)]:
		var ring := []
		for i in 15:
			ring.append(f + Vector3(cos(TAU * i / 14.0) * y.y, y.x, sin(TAU * i / 14.0) * y.y))
		k.tm.tube(ring, k._same(15, 0.03), "iron_rust", 5)
	for i in 9:
		var a := i * 2.4
		k.pole(f + Vector3(cos(a) * 0.32, 1.6 + i * 0.05, sin(a) * 0.32), f + Vector3(-cos(a) * 0.32, 1.72 + i * 0.05, -sin(a) * 0.3), 0.06, 0.05, "coal" if i % 3 else "pole_grey", null, 6)
	# at the foot: the keeper's lean-to, his woodpile, the board of signs
	k.cottage(k._at(-6.8, 4.4), 38.0, 4.4, 3.4, 2.2, {"key": "stone_dark_cut", "roof": "slate", "chimney": -1.3, "door": 0.7, "windows": [-0.9], "lit": false, "shutters": "shutter_slate"})
	k.into(k._at(4.6, 5.6), -28.0)
	for x: float in [-1.25, 1.25]:
		k.pole(Vector3(x, -0.6, 0), Vector3(x, 2.5, 0), 0.10, 0.08, "timber_old", null, 8)
	k.boarding(-1.2, 1.2, 0.75, 2.3, 0.06, "boards_grey", [], 0.0)
	for i in 10:      # the code: little mast-and-arms figures, one crossed out
		var c := Vector3(-0.95 + (i % 5) * 0.48, 1.95 - (i / 5) * 0.72, 0.105)
		k.fine.box(c, Vector3(0.028, 0.44, 0.012), "paint_cream", Vector3.ZERO, false)
		for s: float in [-1.0, 1.0]:
			var a := deg_to_rad(float((i * 53 + (40 if s > 0 else 0)) % 150) - 75.0)
			k.fine.box(c + Vector3(s * cos(a) * 0.09, 0.10 + sin(a) * 0.09, 0.004), Vector3(0.18, 0.035, 0.012), "paint_red" if s > 0 else "paint_cream", Vector3(0, 0, rad_to_deg(a) * s), false)
	k.out()
	for i in 26:
		var y := (i / 7) * 0.24
		var x := 4.0 + (i % 7) * 0.27
		k.pole(k._at(x, -3.2, y + 0.12), k._at(x, -4.5, y + 0.12), 0.115, 0.105, "log", null, 8, 0.01)
	k.stones.heap(Vector2(-3.8, -4.2), 2.2, 18, 0.95, 0.3, 0.4)
	k.stones.pave([Vector2(0.2, 5.2), Vector2(0.4, 6.4), Vector2(0.2, 7.6), Vector2(-0.3, 8.8), Vector2(-0.6, 10.0), Vector2(-0.4, 11.2), Vector2(0.2, 12.4), Vector2(0.8, 13.6)], func(_t: float) -> float: return 1.7, func(t: float) -> float: return 0.1 + 0.4 * t)


func _draw_arm() -> void:
	k.pole(Vector3(-1.3, 0, 0), Vector3(4.6, 0, 0), 0.085, 0.06, "timber_old", null, 7, 0.004)
	for i in 9:      # slats, so the wind goes through
		var x := 1.4 + i * 0.36
		k.board(Vector3(x, -0.46, 0.03), Vector3(x, 0.46, 0.03), 0.27, 0.04, Vector3(0, 0, 1), "shutter_clay" if i in [0, 1, 4, 5, 8] else "boards_grey")
	for y: float in [-0.38, 0.38]:
		k.board(Vector3(1.2, y, -0.02), Vector3(4.5, y, -0.02), 0.09, 0.05, Vector3(0, 0, 1), "timber_old")
	k.tm.box(Vector3(-1.2, 0, 0), Vector3(0.4, 0.44, 0.3), "iron_rust", Vector3.ZERO, false)
	TownFurniture.lantern(k.tm, Vector3(4.55, -0.12, 0), "lantern", 1.2)


func dress() -> void:
	for sx: float in [1.0, -1.0]:
		var n := piece("Arm%d" % int(sx + 1.0), Vector3(0, TALL + 6.7, 0.30 * sx), _draw_arm, 900.0)
		n.scale = Vector3.ONE * 1.3
		_arms.append(n)
	_arms[1].rotation.y = PI
	_set_pose(1.0)
	_fire = Node3D.new()
	_fire.position = Vector3(-2.2, TALL + 1.75, -1.7)
	add_child(_fire)
	var keep := k.tm
	k.tm = TownMesh.new()
	k.tm.flame(Vector3.ZERO, 1.7, 2.6)
	tm = k.tm
	k.tm = keep
	put("Flame", 1200.0, _fire)
	_fire.visible = false
	_light = lamp(_fire.position + Vector3(0, 1.4, 0), Color(1.0, 0.62, 0.3), 0.0, 22.0)
	_answer = MeshInstance3D.new()      # far out over the cloud, where nobody lives
	var ball := SphereMesh.new()
	ball.radius = 5.0
	ball.height = 10.0
	ball.radial_segments = 10
	ball.rings = 5
	_answer.mesh = ball
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.80, 0.50)
	glow.disable_fog = true
	_answer.material_override = glow
	_answer.visible = false
	add_child(_answer)
	_answer.global_position = global_position + Vector3(-900.0, 25.0 - global_position.y, 420.0)
	use_spot(_fire.position + Vector3(0.5, -0.4, 0.5), 2.4, func() -> String: return "" if _lit >= 0.0 else "Light the basket", func() -> void:
		_lit = 0.0
		_fire.visible = true
		_light.light_energy = 3.0
		sound("fire_lit", _fire.position, 2.0))
	chest(Vector3(1.9, TALL + 0.05, 1.6), 2, 220.0)


func _set_pose(t: float) -> void:
	for i in 2:
		var from: float = POSES[(_pose + POSES.size() - 1) % POSES.size()][i]
		var to: float = POSES[_pose][i]
		_arms[i].rotation.z = deg_to_rad(lerpf(from, to, smoothstep(0.0, 1.0, t)) - (0.0 if i == 0 else 0.0))


var _swing := 1.0


func tick(delta: float, _d: float) -> void:
	if _arms.is_empty() or _answer == null:
		return
	if _swing < 1.0:
		_swing = minf(1.0, _swing + delta * 0.45)
		_set_pose(_swing)
	else:
		_next -= delta
		if _next < 0.0:
			_next = 6.0 if _lit < 0.0 else 2.0
			_pose = (_pose + 1) % POSES.size()
			_swing = 0.0
			hear("hull_creak", Vector3(0, TALL + 6.0, 0), -6.0, 1.3, 90.0)
	if _lit >= 0.0 and _lit < 40.0:
		var was := _lit
		_lit += delta
		_answer.visible = _lit > 6.0 and (_lit > 16.0 or fmod(_lit - 6.0, 2.0) < 1.1)
		if was < 7.0 and _lit >= 7.0:
			say("Far out over the cloud, where the map has nothing, a light goes on. Off. On again. Somebody has been waiting for this.", 7.0)
			keepsake(&"place_long_arm")

extends BeyondPlace
## The Long Walk Up: people of ash in a line on the flank of the Cinder Horn, every one of them on the
## way up. Halfway there is a space, and a hand held out on either side of it. Take them, and the line
## takes one step. Whoever has got to the top is let go.

const SPACING := 3.7
const HEAD := 48.0                       # local z of the top end of the ridge they walk on
const LONG := 104
const COUNT := 23
const GAP := 11                          # nobody stands here
const STEP_SECONDS := 4.5
const POSES := ["shield", "trudge", "carry", "staff", "trudge", "child", "shield", "staff", "trudge", "carry", "ahead"]
const LAST := 3                          # so many have to be let go before it is over

var _ridge := PackedFloat32Array()
var _all: Array = []                     # {node, slot, sway}; slot 0 is the top
var _mat: ShaderMaterial
var _moving := -1.0
var _heat := 0.0
var _t := 0.0
var _gap := GAP
var _spot: SecretSpot
var _dust: CPUParticles3D
var _ash: CPUParticles3D
var _told := false
var _glow: OmniLight3D


## They keep to the back of the ridge, as anybody would. x of the line for every metre of z.
func _find_ridge() -> void:
	var raw := PackedFloat32Array()
	var x := 0.0
	var best := -INF
	for k in 81:                             # the highest place across, where the line begins
		var h := g(k * 0.5 - 20.0, HEAD)
		if h > best:
			best = h
			x = k * 0.5 - 20.0
	for k in LONG:
		var z := HEAD - k
		var pick := x
		best = -INF
		for q in range(-4, 5):
			var at := clampf(x + q * 0.35, -26.0, 26.0)
			var h := g(at, z) - absf(q) * 0.03
			if h > best:
				best = h
				pick = at
		x = pick
		raw.append(x)
	for k in LONG:                           # nobody walks in corners
		var sum := 0.0
		for q in range(-5, 6):
			sum += raw[clampi(k + q, 0, LONG - 1)]
		_ridge.append(sum / 11.0)


## Where the one in `slot` stands.
func _at(slot: float) -> Vector3:
	var z := HEAD - 6.0 - slot * SPACING
	var k := clampf(HEAD - z, 0.0, LONG - 1.001)
	var x := lerpf(_ridge[int(k)], _ridge[int(k) + 1], k - int(k))
	return Vector3(x, g(x, z), z)


func build() -> void:
	wake = 130.0
	_find_ridge()
	_mat = stone("ash_walk", Color(0.60, 0.66, 0.73), Color(0.46, 0.52, 0.59), Color(0.24, 0.28, 0.33), 0.12, 0.16)
	_mat.set_shader_parameter("cracked", 0.5)
	for i in COUNT:
		if i == GAP:
			continue
		var pose: String = "back" if i == GAP - 1 else "ahead" if i == GAP + 1 else "kneel" if i == COUNT - 1 else POSES[i % POSES.size()]
		if pose == "ahead" and i != GAP + 1:
			pose = "staff"
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		var mi := figure("ash_" + pose, _mat, Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.95, 1.05) * 1.18), Vector3.ZERO), false, b)
		mi.visibility_range_end = 700.0
		var c := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.34 if pose != "child" else 0.46
		cap.height = 1.8 if pose != "kneel" else 1.3
		c.shape = cap
		c.position.y = cap.height * 0.5
		b.add_child(c)
		add_child(b)
		_all.append({"node": b, "slot": i, "off": 0.0 if absi(i - GAP) < 2 else rng.randf_range(-0.55, 0.55), "turn": 0.0 if absi(i - GAP) < 2 else rng.randf_range(-0.22, 0.22),
			"near": 0.58 * signf(GAP - i) if absi(i - GAP) < 2 else 0.0})      # the two at the space stand close to it
		_put_at(_all[-1], float(i))
		await breathe()
	await _left_behind()
	put("Left", 160.0)
	await breathe()
	_ash = _flakes(70, 7.0, Vector3(9, 5, 45), Vector3(0.5, -0.25, 0.4))
	_ash.position = Vector3(0, g(0, 0) + 6.0, 0)
	_dust = _flakes(120, 2.6, Vector3(0.35, 0.9, 0.35), Vector3(0.3, 0.5, 1.6))
	_dust.one_shot = true
	_dust.emitting = false
	_dust.explosiveness = 0.75
	_glow = lamp(_at(GAP) + Vector3(0, 1.2, 0), Color(1.0, 0.45, 0.16), 0.0, 9.0)
	var by := _at(3.5)                       # beside the line, near its head
	by = Vector3(by.x - 2.6, g(by.x - 2.6, by.z) + 0.05, by.z)
	chest(by, 5, PI * 0.5)
	_spot = use_spot(_at(GAP) + Vector3(0, 1.0, 0), 1.9, func() -> String:
		return "Take their hands" if _moving < 0.0 and _done() < LAST else "", _take)


## What they put down on the way, and no longer needed.
func _left_behind() -> void:
	for i in 15:
		await breathe()
		var p := _at(rng.randf_range(0.0, COUNT + 1.0)) + Vector3((rng.randf_range(1.3, 3.4)) * (1.0 if i % 2 else -1.0), 0, 0)
		p.y = g(p.x, p.z)
		tm.pot(["jug", "bowl", "amphora"][i % 3], p - Vector3(0, 0.06, 0), 900 + i, rng.randf_range(0.7, 1.1), {"plant": ""}, rng.randf() * TAU)
	var stones: Array = []
	for k in 6:
		var p := _at(k * 4.0 + 1.0)
		stones.append([p.x + (4.5 + k % 3) * (1.0 if k % 2 else -1.0), p.z, 0.7 + 0.15 * (k % 4)])
	await boulders(stones)


func _flakes(n: int, life: float, box: Vector3, wind: Vector3) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = n
	c.lifetime = life
	c.preprocess = life
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = box
	c.direction = wind.normalized()
	c.spread = 25.0
	c.initial_velocity_min = wind.length() * 0.6
	c.initial_velocity_max = wind.length() * 1.3
	c.gravity = Vector3(0, -0.05, 0)
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.5
	var q := QuadMesh.new()
	q.size = Vector2(0.055, 0.055)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = mote()
	m.albedo_color = Color(0.62, 0.64, 0.68, 0.75)
	q.material = m
	c.mesh = q
	c.visibility_range_end = 90.0
	add_child(c)
	return c


func _done() -> int:
	return int(memory().get("let_go", 0))


func _put_at(one: Dictionary, slot: float, bob := 0.0) -> void:
	slot += float(one.near)
	var p := _at(slot)
	var up := _at(slot - 0.3)
	var way := up - _at(slot + 0.3)
	var node: Node3D = one.node
	p += Vector3(way.z, 0, -way.x).normalized() * float(one.off)
	node.position = Vector3(p.x, g(p.x, p.z) - 0.04, p.z)
	node.rotation = Vector3(-bob * 0.05, atan2(-way.x, -way.z) + float(one.turn), bob * 0.045)


func _take() -> void:
	if _moving >= 0.0 or _done() >= LAST:
		return
	_moving = 0.0
	sound("breath_in", _at(_gap) + Vector3.UP, 0.0, 0.7, 60.0)


func tick(delta: float, _d: float) -> void:
	_t += delta
	var p := you()
	if not _told and _moving < 0.0 and p.distance_to(_at(_gap)) < 7.0 and _done() < LAST:
		_told = true
		say("There is a space in the line. It is about your size.", 5.0)
	var warm := 0.0
	if _moving >= 0.0:
		var was := _moving
		_moving += delta / STEP_SECONDS
		warm = sin(clampf(_moving, 0.0, 1.0) * PI)
		# From the bottom of the line to the top, one after the other, each takes a step into the next one's place.
		for one: Dictionary in _all:
			var begin := 0.30 * (1.0 - float(one.slot) / COUNT)
			var f := smoothstep(begin, begin + 0.62, _moving)
			_put_at(one, float(one.slot) - f, sin(f * TAU) * (1.0 if int(one.slot) % 2 else -1.0))
		for beat: float in [0.12, 0.42]:
			if was < beat and _moving >= beat:
				sound("stone_drag", _at(_gap), -4.0, 0.6, 80.0)
				shake(0.12, 30.0)
		if _moving >= 1.0:
			_moving = -1.0
			_step_done()
	_heat = move_toward(_heat, warm, delta * 1.2)
	_mat.set_shader_parameter("heat", _heat)
	_glow.light_energy = _heat * 2.6
	_glow.visible = _heat > 0.01


func _step_done() -> void:
	var first: Dictionary = {}
	for one: Dictionary in _all:
		one.slot = int(one.slot) - 1
		if first.is_empty() or int(one.slot) < int(first.slot):
			first = one
	_gap -= 1
	_spot.position = _at(_gap) + Vector3(0, 1.0, 0)
	_glow.position = _at(_gap) + Vector3(0, 1.2, 0)
	# The one at the top goes to pieces, and the wind takes them on over the edge.
	var node: Node3D = first.node
	_dust.position = node.position + Vector3(0, 0.9, 0)
	_dust.restart()
	_dust.emitting = true
	_all.erase(first)
	node.queue_free()
	sound("breath_out", _dust.position, 2.0, 0.8, 90.0)
	memory()["let_go"] = _done() + 1
	match _done():
		1: say("The whole line has taken one step. Up at the front there is one fewer.", 6.0)
		2: say("Somebody behind you breathes out. They have been holding it for a long time.", 6.0)
		_:
			if not keepsake(&"place_ash_hand"):
				say("They will manage the rest of the way.", 5.0)


func rest() -> void:
	_mat.set_shader_parameter("heat", 0.0)

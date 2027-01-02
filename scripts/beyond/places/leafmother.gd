extends BeyondPlace
## The Leafmother: on a lone hill sits a woman as tall as a tower, or a tree
## that has spent a very long time trying to become one. Her eyes are shut and
## her hands are open. Come near and the eyes open. Put a fallen leaf in her
## hands and she breathes out, and is at peace until tomorrow. Strike her, or
## stand there too long with nothing for her, and she gets up as far as she can
## (the fight: scripts/bosses/colossus/mother_mob.gd; her body: mother_body.gd).
## memory(): felled = the day you beat her (she lies there till the next one),
## calm = the day you gave her a leaf, owed = her gift still waits for you.

const S := 7.4                         # metres to one unit of her body
const HEAD := 3.6
const NECK := Vector3(0, 27.4, -2.2)   # the middle of her head

const PlantMesh := preload("res://scripts/plants/plant_mesh.gd")
const Body := preload("res://scripts/bosses/colossus/mother_body.gd")

var mother: Body
var _seat: StaticBody3D
var _head: Node3D
var _leaves: Array[CPUParticles3D] = []
var _hold: OmniLight3D
var _breath := -1.0
var _calm := 0.0
var _t := 0.0

enum { ASLEEP, WATCHING, FIGHTING, FELLED }
const SEES := 27.0                     # metres from her middle: her eyes open
const CLOSE := 21.0                    # and here she loses patience
const PATIENCE := 7.0
const GIFT := &"mothers_heart"

var boss: Mob
var _is := ASLEEP
var _near := 0.0
var _bare := 1.0
var _storm: CPUParticles3D
var _storm_t := 0.0
var _gift_at: Node3D
var _fell_t := 0.0


func build() -> void:
	wake = 180.0
	mother = Body.new()
	add_child(mother)
	await mother.build(Body.meshes(), breathe)
	_head = mother.head
	_seat = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var solid := ConcavePolygonShape3D.new()
	solid.backface_collision = true
	solid.set_faces(Transform3D(Basis.from_scale(Vector3.ONE * S), Vector3.ZERO) * (load("res://models/bosses/mother_seat_shape.res") as ConcavePolygonShape3D).get_faces())
	shape.shape = solid
	_seat.add_child(shape)
	_seat.position.y = Body.LIFT
	add_child(_seat)
	await breathe()
	await _crown()
	await breathe()
	var tints := [Color(0.62, 0.30, 0.07), Color(0.72, 0.42, 0.10), Color(0.52, 0.17, 0.05), Color(0.70, 0.52, 0.16)]
	await PlantMesh.whole_ready("crown", true)
	var leafy: Array = []
	var bowed := Transform3D(Basis(Vector3.RIGHT, -0.30), NECK).affine_inverse()
	for i in 46:                              # her crown, open under the brow
		var y := 1.0 - 1.05 * (i + 0.5) / 46.0
		var a := i * 2.39996
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var at := NECK + Vector3(cos(a) * r * 14.5, 12.0 + y * 8.5, sin(a) * r * 11.5 + 5.0)
		if at.z < 5.0 and at.y < NECK.y + 13.0 - minf(at.z, 0.0) * 0.45:       # lifted well clear of her face
			continue
		leafy.append([bowed * Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(2.7, 4.0)), at), tints[i % 4]])
	mother.crown(leafy)
	await breathe()
	var field: Array = []
	for i in 26:                              # ferns and seedlings between her roots
		var a := rng.randf() * TAU
		var r := rng.randf_range(15.0, 25.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if p.z < -9.0 and absf(p.x) < 5.0:
			continue
		p.y = g(p.x, p.z)
		field.append(["fern", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.6)), p), tints[i % 4].lightened(0.1)])
	await TownProps.grow(self, field)
	for q: Vector3 in [Vector3(0, 30, 2), Vector3(0, 26, -10)]:
		_leaves.append(_fall(q, 90 if q.z > 0.0 else 150, q.z > 0.0))
	lamp(NECK + Vector3(-3.5, -4.5, -9.5), Color(1.0, 0.90, 0.78), 3.4, 17.0)       # the day coming back up off the leaves
	_hold = lamp(Vector3(0, 3.9, -13.6), Color(1.0, 0.78, 0.42), 0.9, 9.0)
	_offerings()
	put("Offerings", 160.0)
	var c := Vector3(-9.0, 0, 17.0)
	c.y = g(c.x, c.z)
	chest(c, 4, PI + 0.4)
	use_spot(Vector3(0, 1.4 + g(0, -17.5), -17.5), 3.4, func() -> String:
		return "Lay a fallen leaf in her hands" if _breath < 0.0 and _calm <= 0.0 and _is < FIGHTING else "", _lay)
	_storm = _fall(Vector3(0, 31, 0), 220, true)
	_storm.emitting = false
	_storm.preprocess = 0.0
	_storm.lifetime = 6.0
	_storm.direction = Vector3(0.3, -0.5, -1)
	_storm.initial_velocity_min = 3.0
	_storm.initial_velocity_max = 9.0
	_storm.gravity = Vector3(0, -2.2, 0)
	if int(memory().get("felled", -9)) == WorldTime.day():
		_lie_felled()
	elif memory().get("owed", false):
		_offer()


## Boughs growing on from the stumps on her head (in the head's own space).
func _crown() -> void:
	var st := mother.limbs()
	var n := 0
	for sd: float in [-1.0, 1.0]:
		for k in 7:
			var a := deg_to_rad(10.0 + k * 27.0)
			var d := Vector3(sin(a) * sd, 0, -cos(a))
			var foot := Vector3(d.x * 0.62, 1.22 + 0.08 * (k % 2), d.z * 0.66 + 0.16) * HEAD      # well inside the stump it grows from
			var pts: Array[Vector3] = [foot]
			var radii: Array[float] = [0.46]
			var way := (d * 0.75 + Vector3.UP).normalized()
			var turn := rng.randf_range(0.28, 0.5) * (1.0 if k % 2 else -1.0)      # every bough winds its own way
			var p := foot
			for j in 11:
				way = (way.rotated(d, turn * sin(j * 1.15 + k)) + Vector3(rng.randf_range(-0.16, 0.16), 0.07, rng.randf_range(-0.16, 0.16)) + d * 0.07).normalized()
				p += way * rng.randf_range(0.85, 1.25)
				pts.append(p)
				radii.append(0.05 + 0.40 * pow(1.0 - (j + 1) / 11.0, 1.15))
				if j > 1 and j % 2 == 0:
					var side := (way.cross(d + Vector3(0, 0.4, 0)).normalized() * (1.0 if j % 4 else -1.0) + way * 0.8).normalized()
					var long := rng.randf_range(2.0, 3.6)
					var r := radii[-1] * 0.72
					var arm: Array[Vector3] = [p - way * 0.15]
					for q in 5:
						side = (side + way * 0.10 + Vector3(rng.randf_range(-0.28, 0.28), 0.16, rng.randf_range(-0.28, 0.28))).normalized()
						arm.append(arm[-1] + side * long * 0.2)
					n = mother.limb(st, n, arm, [r, r * 0.85, r * 0.62, r * 0.42, r * 0.22, 0.015] as Array[float], 1.0, j, 7)
			n = mother.limb(st, n, pts, radii, 1.0, k)
			await breathe()
	mother.antlers(st.commit())


## Leaves in the air: a few always, a great many when she breathes.
func _fall(at: Vector3, count: int, always: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = count
	p.lifetime = 11.0 if always else 7.0
	p.preprocess = 8.0 if always else 0.0
	p.emitting = always
	p.one_shot = not always
	p.explosiveness = 0.0 if always else 0.55
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(13, 4, 11) if always else Vector3(2.5, 1.0, 1.0)
	p.direction = Vector3(0, -0.35, -1)
	p.spread = 40.0 if always else 34.0
	p.initial_velocity_min = 0.1 if always else 4.0
	p.initial_velocity_max = 0.6 if always else 11.0
	p.gravity = Vector3(0.25, -0.55, 0.1) if always else Vector3(0.4, -0.7, 0)
	p.damping_min = 0.0 if always else 1.0
	p.damping_max = 0.1 if always else 2.0
	p.particle_flag_rotate_y = true
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -130.0
	p.angular_velocity_max = 130.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	p.color_ramp = null
	var tint := Gradient.new()
	tint.set_color(0, Color(0.72, 0.25, 0.05))
	tint.set_color(1, Color(0.86, 0.60, 0.16))
	p.color_initial_ramp = tint
	p.mesh = _leaf()
	p.position = at
	p.visibility_range_end = 260.0
	add_child(p)
	return p


## One leaf, folded along its rib.
static func _leaf() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rib := [Vector3(0, 0, -0.17), Vector3(0, 0.012, -0.06), Vector3(0, 0.016, 0.05), Vector3(0, 0, 0.16)]
	for sd: float in [-1.0, 1.0]:
		var edge := [Vector3(sd * 0.075, 0.05, -0.05), Vector3(sd * 0.085, 0.055, 0.05)]
		for f: Array in [[rib[0], edge[0], rib[1]], [rib[1], edge[0], edge[1]], [rib[1], edge[1], rib[2]], [rib[2], edge[1], rib[3]]]:
			for v: Vector3 in f:
				st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.75
	st.set_material(m)
	return st.commit()


## People have been here: ribbons on a root, candles, bowls, small carved things.
func _offerings() -> void:
	for i in 15:
		var a := rng.randf_range(-1.15, 1.15)
		var r := rng.randf_range(17.5, 21.0)
		var p := Vector3(sin(a) * r, 0, -cos(a) * r)
		if absf(p.x) < 2.4:
			continue
		p.y = g(p.x, p.z)
		if i % 3 == 0:
			tm.pot(["bowl", "jug", "jar"][i % 9 / 3], p, 500 + i, rng.randf_range(0.7, 1.1), {"plant": "", "broken": 0.0}, rng.randf() * TAU)
		else:
			for k in rng.randi_range(2, 4):                    # candles, melted into each other
				var q := p + Vector3(rng.randf_range(-0.17, 0.17), 0, rng.randf_range(-0.17, 0.17))
				var h := rng.randf_range(0.09, 0.30)
				tm.lathe(q - Vector3(0, 0.03, 0), [Vector2(0.075, 0.0), Vector2(0.05, 0.04), Vector2(0.034, 0.07), Vector2(0.032, h), Vector2(0.026, h + 0.02), Vector2(0.0, h + 0.008)], 9, "tallow")
				if k < 2:
					tm.flame(q + Vector3(0, h - 0.02, 0), 0.05, 0.11)
	for q: Vector3 in [Vector3(-6.5, 0.6, -18.2), Vector3(7.2, 0.6, -17.4)]:
		lamp(q + Vector3(0, g(q.x, q.z), 0), Color(1.0, 0.72, 0.38), 0.9, 7.0)


func _lay() -> void:
	memory()["calm"] = WorldTime.day()
	_breath = 0.0
	_calm = 60.0
	sound("breath_in", NECK, 3.0, 0.5, 140.0)


func tick(delta: float, d: float) -> void:
	_t += delta
	_calm = maxf(0.0, _calm - delta)
	_leaves[1].global_transform = _head.global_transform * Transform3D(Basis(), Vector3(0, -1.4, -5.0))
	_leaves[0].emitting = _is != FELLED
	_storm_t -= delta
	_storm.emitting = _storm_t > 0.0
	match _is:
		FELLED:
			_fell_t += delta
			if int(memory().get("felled", -9)) != WorldTime.day() and d > 70.0:
				_grow_back()
		FIGHTING:
			if not is_instance_valid(boss):
				pass
			elif boss.state == Mob.State.IDLE:
				_settle()
		_:
			_dream(delta, d)
	mother.tick(delta)
	_hold.light_energy = (0.8 + 0.2 * sin(_t * 0.9)) * (1.0 if _is < FIGHTING else 0.0) + _glow_up * 3.0


var _glow_up := 0.0

## Asleep, or watching you.
func _dream(delta: float, d: float) -> void:
	var up := 0.0
	if _breath >= 0.0:
		var was := _breath
		_breath += delta
		up = smoothstep(0.0, 3.4, _breath) * (1.0 - smoothstep(3.8, 8.0, _breath))
		if was < 3.9 and _breath >= 3.9:
			sound("breath_out", NECK, 4.0, 0.5, 160.0)
			_leaves[1].restart()
			shake(0.10, 40.0)
			var h := Combat.health_of(player) if is_instance_valid(player) else null
			if h:
				h.heal(99999.0)
		if was < 7.5 and _breath >= 7.5:
			if not keepsake(&"place_last_leaf"):
				say("The air smells of rain and apples. Nothing hurts.")
		if _breath > 9.0:
			_breath = -1.0
	_glow_up = up
	mother.aim("nod", up * 0.16 + (-0.10 if _is == WATCHING else 0.0), 1.2)
	mother.aim("tilt", sin(_t * 0.21) * 0.010, 1.5)
	if d < 110.0 and not is_instance_valid(boss):
		_call_her()
	var calm: bool = _breath >= 0.0 or int(memory().get("calm", -9)) == WorldTime.day()
	var sees := d < SEES and not calm and is_instance_valid(player) and not Combat.is_dead(player)
	mother.look_at_point = player.global_position + Vector3(0, 1.5, 0) if sees else Vector3.INF
	if sees and _is == ASLEEP:
		_is = WATCHING
		_near = 0.0
		sound("breath_in", NECK, 2.0, 0.42, 140.0)
		sound("hull_creak", NECK, 0.0, 0.6, 120.0)
	elif not sees and _is == WATCHING and d > SEES + 4.0 or calm:
		_is = ASLEEP
	mother.aim("eyes", clampf(remap(d, SEES, CLOSE - 2.0, 0.35, 0.9), 0.3, 0.9) if _is == WATCHING else 0.0, 1.1)
	var at := you()
	mother.aim("turn", clampf(atan2(-at.x, -at.z), -0.4, 0.4) * 0.5 if _is == WATCHING and at.z < 0.0 else 0.0, 1.0)
	if _is == WATCHING and d < CLOSE:
		var was := _near
		_near += delta
		if was < 1.5 and _near >= 1.5:
			say("Her hands are empty. She is waiting for something.", 4.5)
		if _near > PATIENCE:
			rise(player)
	elif _is == WATCHING:
		_near = maxf(0.0, _near - delta * 0.5)


## The fighter in her: asleep it only waits to be struck.
func _call_her() -> void:
	boss = Mob.create(&"leafmother", EconomyBalance.boss_level(EconomyBalance.zone_t(Vector2(global_position.x, global_position.z))))
	boss.ai_enabled = false
	boss.set("body", mother)
	boss.set("place", self)
	var solid_ := _seat.duplicate() as StaticBody3D      # part of her while she lives, so that blows on the roots are blows on her
	add_child(boss)
	boss.position = Vector3(0, g(0, 0), 0)
	boss.home = boss.global_position
	solid_.top_level = true
	boss.add_child(solid_)
	solid_.global_transform = _seat.global_transform
	_seat.collision_layer = 0
	boss.remove_from_group("mobs")
	boss.died.connect(_on_died)
	_seat.set_meta("hers", solid_)


## Somebody struck her (mother_mob.gd).
func struck(by: Node) -> void:
	rise(by if by is Node3D else player)


func rise(at: Node3D) -> void:
	if _is >= FIGHTING or not is_instance_valid(boss):
		return
	_is = FIGHTING
	_breath = -1.0
	_glow_up = 0.0
	boss.add_to_group("mobs")
	boss.ai_enabled = true
	boss.target = at if boss._valid_target(at) else player
	boss._set_state(Mob.State.ALERT)
	boss._state_t = 3.2
	mother.aim("eyes", 1.0, 5.0)
	mother.aim("sap", 0.18, 1.2)
	cried()
	shake(0.45, 90.0)
	shed(3.0)
	sound("hull_creak", Vector3(0, 8, 0), 6.0, 0.45, 200.0)
	for i in 9:                                      # the roots tear loose all round her
		var a := i * TAU / 9.0 + 0.3
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(15.0, 19.0)
		p.y = g(p.x, p.z)
		_tear(p, 0.15 * i)


func _tear(p: Vector3, wait: float) -> void:
	await get_tree().create_timer(wait, false).timeout
	if is_inside_tree():
		MobFx.dust(self, to_global(p), Color(0.34, 0.27, 0.19), 2.6, 14)
		MobFx.spikes(self, to_global(p), 2.6, Color(0.45, 0.33, 0.2), "bough")


func cried() -> void:
	CombatSounds.play("nova", mother.eyes_at(), {"pitch": 0.5, "volume_db": 2.0})


func shed(seconds: float) -> void:
	_storm.global_position = mother.head.global_transform * Vector3(0, 6, 2)
	_storm_t = maxf(_storm_t, seconds)


## You left, or died: she sits back and sleeps.
func _settle() -> void:
	_is = ASLEEP
	_near = 0.0
	boss.ai_enabled = false
	boss.health = boss.max_health
	boss.remove_from_group("mobs")
	boss.rotation.y = 0.0
	for k: String in ["lean", "twist", "turn", "roll", "tilt", "nod", "sap", "ribs", "mask", "spill", "eyes"]:
		mother.aim(k, 0.0, 0.9)
	mother.rest_hands(0.9)
	mother.foliage(1.0)


func rest() -> void:
	if _is == FIGHTING and is_instance_valid(boss) and not boss.is_dead():
		_settle()
		mother.jump_to_goals()
	if is_instance_valid(boss) and not boss.is_dead():
		_let_go()


func _let_go() -> void:
	_seat.collision_layer = 1
	boss.queue_free()
	boss = null


# ------------------------------------------------------------------ beaten

func _on_died(_m: Mob) -> void:
	_is = FELLED
	_fell_t = 0.0
	memory()["felled"] = WorldTime.day()
	_seat.collision_layer = 1
	var hers = _seat.get_meta("hers")
	if is_instance_valid(hers):
		hers.queue_free()
	mother.look_at_point = Vector3.INF
	mother.aim("lean", 0.5, 1.6)
	mother.aim("nod", 0.25, 2.0)
	mother.aim("eyes", 1.0, 3.0)
	sound("hull_creak", Vector3(0, 12, 0), 8.0, 0.4, 220.0)
	shed(5.0)
	if not memory().get("gift", false):
		memory()["owed"] = true
	await _beat(1.5)
	memory()["side"] = boss._fall_side()
	_slump(1.15)
	await _beat(1.3)
	shake(0.7, 90.0)
	CombatSounds.play("slam", to_global(Vector3(0, 1, -14)), {"pitch": 0.45, "volume_db": 8.0})
	for i in 7:
		var p := Vector3(-12.0 + 4.0 * i, 0, -15.0 - 2.0 * (i % 2))
		p.y = g(p.x, p.z)
		MobFx.dust(self, to_global(p), Color(0.34, 0.27, 0.19), 3.2, 18)
	shed(3.0)
	for i in 24:
		await _beat(0.14)
		mother.foliage(1.0 - float(i + 1) / 24.0 * 0.94)
	if memory().get("owed", false):
		_offer()


func _beat(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _slump(eager: float) -> void:
	var k: float = memory().get("side", 1.0)
	for q: Array in [["lean", 2.06], ["nod", 0.50], ["tilt", -0.5 * k], ["twist", -0.62 * k], ["turn", 0.75 * k], ["roll", 0.16 * k], ["ribs", 1.0], ["spill", 0.0], ["eyes", 0.0], ["sap", 0.0], ["dead", 1.0]]:
		mother.aim(q[0], q[1], eager)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var at := Vector3(sd * 12.5, 0, -7.0) if sd == k else Vector3(sd * 13.0, 0, -13.0)
		at.y = g(at.x, at.z) + 1.3
		mother.hand(i, at, Basis(Vector3.UP, sd * -0.5) * Basis(Vector3.BACK, sd * 0.1), 0.45, eager * 1.4)      # palms up again


func _lie_felled() -> void:
	_is = FELLED
	_slump(2.0)
	mother.foliage(0.06)
	mother.jump_to_goals()
	if memory().get("owed", false):
		_offer()


func _grow_back() -> void:
	_is = ASLEEP
	for k: String in ["lean", "nod", "tilt", "twist", "turn", "roll", "ribs", "dead", "mask"]:
		mother.aim(k, 0.0)
	mother.rest_hands()
	mother.foliage(1.0)
	mother.jump_to_goals()


## Her gift: it stands in the ground before her until you take it.
func _offer() -> void:
	if is_instance_valid(_gift_at):
		return
	_gift_at = Node3D.new()
	add_child(_gift_at)
	var at := Vector3(0, 0, -21.0)
	at.y = g(at.x, at.z)
	_gift_at.position = at
	var w := WeaponBuilder.build(PlayerData.item(GIFT))
	_gift_at.add_child(w)
	w.scale = Vector3.ONE * 1.25
	w.position = Vector3(0, 0.34, 0)
	w.rotation = Vector3(0.16, 0.4, 0.10)
	var l := lamp(at + Vector3(0, 1.5, 0), Color(1.0, 0.62, 0.28), 1.3, 6.0)
	l.reparent(_gift_at)
	use_spot(at + Vector3(0, 1.0, 0), 2.6, func() -> String:
		return "Take what she leaves you" if is_instance_valid(_gift_at) and not _gift_at.is_queued_for_deletion() else "", _take)


func _take() -> void:
	if not is_instance_valid(_gift_at):
		return
	_gift_at.queue_free()
	memory()["owed"] = false
	memory()["gift"] = true
	PlayerData.add_item(GIFT)
	SecretSfx.play("solved", self, 0.9, -4.0)
	var it := PlayerData.item(GIFT)
	say("%s. %s" % [it.name, it.description], 8.0)


## For pictures (tests/place_shots.gd, --view=name:...:pose).
func show_as(pose: String) -> void:
	var m := mother
	m.look_at_point = player.global_position + Vector3(0, 1.5, 0)
	for k: String in m._v:
		m.aim(k, 0.0)
	m.rest_hands()
	m.foliage(1.0)
	match pose:
		"awake":
			m.aim("eyes", 1.0)
			m.aim("nod", -0.1)
		"raise":
			m.aim("eyes", 1.0); m.aim("sap", 0.5); m.aim("lean", 0.25); m.aim("twist", 0.25)
			m.hand(0, Vector3(5, 29, -15), m.held(Vector3(0, -0.9, -0.5), Vector3(0, 0.45, -1)), 0.35)
			m.hand(1, Vector3(-8, 1.9, -11), m.held(Vector3.DOWN, Vector3(-0.3, 0, -1)), 0.25)
		"slam":
			m.aim("eyes", 1.0); m.aim("sap", 0.5); m.aim("lean", 0.62)
			m.hand(0, Vector3(1.5, 1.1, -18), m.held(Vector3.DOWN, Vector3(0, 0, -1)), 0.03)
			m.hand(1, Vector3(-8, 1.9, -11), m.held(Vector3.DOWN, Vector3(-0.3, 0, -1)), 0.25)
		"fallen":
			m.aim("eyes", 0.35); m.aim("sap", 0.8); m.aim("lean", 2.02); m.aim("nod", 0.55); m.aim("tilt", -0.55); m.aim("twist", -0.62); m.aim("turn", 0.75); m.aim("roll", 0.16); m.aim("ribs", 1.0); m.aim("spill", 1.0)
			m.hand(0, Vector3(12.5, 1.3, -7), m.held(Vector3.DOWN, Vector3(0.4, 0, -1)), 0.1)
			m.hand(1, Vector3(-13, 1.3, -13), m.held(Vector3.DOWN, Vector3(-0.4, 0, -1)), 0.1)
		"split":
			m.aim("eyes", 1.0); m.aim("sap", 1.0); m.aim("lean", 0.45); m.aim("ribs", 1.0); m.aim("mask", 1.0); m.foliage(0.4)
			m.hand(0, Vector3(9, 15, -10), m.held(Vector3(-0.5, 0, -1), Vector3(0.3, 1, -0.2)), 0.45)
			m.hand(1, Vector3(-9, 15, -10), m.held(Vector3(0.5, 0, -1), Vector3(-0.3, 1, -0.2)), 0.45)
	m.jump_to_goals()

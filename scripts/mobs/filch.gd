extends Node3D
## The Filch: a small thief with a full sack. It comes to see what you carry, and
## the moment you look at it, come close or hit it, it runs. It loses coins as it
## goes, has to stop for breath, and after a while it digs itself in and is gone.
## Catch it first and the sack is yours: as good as a chest of this region.
##
## A child of its Mob, and the Mob's `brain`: Mob asks steer() for its speed and
## bonus_loot() for the sack. It never attacks.
## Test: tests/filch_test.gd

signal startled
signal got_away

enum {LURK, RUN, PUFF, DIG, GONE}

const LURK_TIME := 80.0          # nobody noticed: it goes off again
const KEEP_OFF := 13.0           # as near as it dares
const NOTICED := 34.0            # looked at from this far, it knows
const RUN_TIME := 8.0
const PUFF_TIME := 1.5
const RUNS := 3
const DIG_TIME := 2.4
const COIN_EVERY := 1.1

const Foley := preload("res://scripts/polish/foley.gd")
const Coins := preload("res://scripts/mobs/filch_coins.gd")
const Wares := preload("res://scripts/outpost/town/town_wares.gd")

static var _sack: Mesh

var mob: Mob
var player: Node3D
var phase := LURK
var _t := 0.0
var _runs := 0
var _bend := 0.0
var _bend_t := 0.0
var _seen_t := 0.0
var _look_t := 0.0
var _jingle_t := 2.0
var _coin_t := 0.0
var _coins: Coins
var _voice: AudioStreamPlayer3D


static func hang(m: Mob, who: Node3D) -> Node3D:
	var f: Node3D = load("res://scripts/mobs/filch.gd").new()
	f.name = "Filch"
	f.mob = m
	f.player = who
	m.brain = f
	m.ai_enabled = false
	m.add_child(f)
	return f


func _ready() -> void:
	while mob._built < 4:            # put straight into the world: a child is ready before its parent
		mob.build_next()
	var on := MeshInstance3D.new()
	on.name = "Sack"
	on.mesh = sack()
	on.visibility_range_end = 90.0
	(mob.rig.pivots["torso"] as Node3D).add_child(on)
	mob.damaged.connect(func(_a: float, _by: Node) -> void: startle())
	mob.died.connect(func(_m: Mob) -> void:
		phase = GONE
		_spill(5))
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = Foley.bus()
	_voice.unit_size = 6.0
	_voice.max_distance = 48.0
	add_child(_voice)
	_coins = Coins.new()
	_coins.name = "FilchCoins"
	_coins.player = player
	_coins.worth = 1 + mob.level / 8
	mob.add_sibling.call_deferred(_coins)


## The sack, tied shut over more than it holds, on a rope across the chest. In the
## space of the back, where it hangs.
static func sack() -> Mesh:
	if _sack == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var tm := TownMesh.new()
		tm.push(Transform3D(Basis.from_euler(Vector3(0.42, 0.6, 0.30)), Vector3(0.0, -0.08, 0.30)))
		Wares.sack(tm, Vector3.ZERO, 0.0, "sackcloth", 1.02)
		tm.pop()
		tm.tube([Vector3(0.06, 0.42, 0.24), Vector3(0.16, 0.45, 0.06), Vector3(0.14, 0.36, -0.14), Vector3(0.0, 0.22, -0.20),
			Vector3(-0.15, 0.10, -0.12), Vector3(-0.20, 0.06, 0.05), Vector3(-0.10, 0.12, 0.22)], [0.011, 0.011, 0.011, 0.011, 0.011, 0.011, 0.011], "rope", 6)
		for i in 5:              # the seam has given
			tm.push(Transform3D(Basis.from_euler(Vector3(1.2 + rng.randf() * 0.5, i * 1.3, 0.3)), Vector3(-0.05 + i * 0.022, 0.12 + (i % 2) * 0.03, 0.545 - absf(i - 2) * 0.008)))
			tm.cyl(Vector3.ZERO, 0.026, 0.007, "gold", 10)
			tm.pop()
		_sack = _take(tm)
	return _sack


static func _take(tm: TownMesh) -> Mesh:
	var holder := Node3D.new()
	var mi := tm.commit(holder, "Filch", false)
	var out := mi.mesh
	holder.free()
	return out


# ------------------------------------------------------------------ what it does

func steer(delta: float) -> Vector3:
	_t += delta
	if mob.state == Mob.State.STAGGER and mob._state_t > 0.0 or not is_instance_valid(player):
		return Vector3.ZERO
	var to := player.global_position - mob.global_position
	to.y = 0.0
	match phase:
		LURK:
			return _lurk(to, delta)
		RUN:
			return _run(to, delta)
		PUFF:
			if _t > PUFF_TIME:
				_next(RUN)
			return Vector3.ZERO
		DIG:
			mob._burrow_fx_t -= delta
			if mob._burrow_fx_t <= 0.0:
				mob._burrow_fx_t = 0.25
				MobFx.dust(mob._fx_root(), mob.global_position, mob._dust_color(), 0.5, 8)
			if _t > DIG_TIME:
				_vanish()
	return Vector3.ZERO


## Comes nearer by fits and starts, and stops to look.
func _lurk(to: Vector3, delta: float) -> Vector3:
	_jingle_t -= delta
	if _jingle_t <= 0.0 and mob.rig.move_speed > 0.8:
		_jingle_t = randf_range(1.8, 3.4)
		_jingle(-9.0)
	var d := to.length()
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.2
		_seen_t = _seen_t + 0.2 if d < NOTICED and _watched() else 0.0
	if d < KEEP_OFF * 0.75 or _seen_t > 0.9:
		startle()
		return Vector3.ZERO
	if _t > LURK_TIME or d > 140.0:
		_next(DIG)
		return Vector3.ZERO
	if d < KEEP_OFF or fmod(_t, 7.0) > 4.6:
		mob._face(player.global_position, delta, 5.0)
		return Vector3.ZERO
	return to.normalized() * float(mob.def.walk) * (1.6 if d > 32.0 else 1.0)


## In the middle of the picture, with nothing in between.
func _watched() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var at := mob.global_position + Vector3(0, 0.6, 0)
	if (-cam.global_basis.z).angle_to(at - cam.global_position) > 0.16:
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, at)
	q.exclude = [mob.get_rid(), (player as CollisionObject3D).get_rid()] if player is CollisionObject3D else [mob.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func startle() -> void:
	if phase != LURK or mob.is_dead():
		return
	mob._set_state(Mob.State.ALERT)       # its squeal (MobVoices)
	startled.emit()
	_jingle(-3.0)
	_next(RUN)


func _run(to: Vector3, delta: float) -> Vector3:
	var d := to.length()
	if _t > RUN_TIME:
		_runs += 1
		_next(PUFF if _runs < RUNS and d < 60.0 else DIG)
		return Vector3.ZERO
	_coin_t -= delta
	if _coin_t <= 0.0:
		_coin_t = COIN_EVERY * randf_range(0.7, 1.4)
		_spill(1)
		if randf() < 0.5:
			_jingle(-5.0)
	_bend_t -= delta
	if _bend_t <= 0.0:                         # a new zigzag, to ground it can run on
		_bend_t = randf_range(0.7, 1.4)
		var away := -to.normalized() if d > 0.1 else -mob.global_basis.z
		var best := -INF
		for i in 7:
			var a := (i - 3) * 0.42 + randf_range(-0.15, 0.15)
			var ahead := mob.global_position + away.rotated(Vector3.UP, a) * 9.0
			var worth := randf() * 0.5 - absf(a) * 0.25
			if Mob.Ways.has_land():
				worth += 0.0 if Mob.Ways.clear_walk(mob.global_position, ahead) else -4.0
				if float(Mob.Ways.height.call(ahead.x, ahead.z)) < BeyondWorldGen.SEA_LEVEL + 0.5:
					worth -= 9.0
			if worth > best:
				best = worth
				_bend = a
	var dir := (-to.normalized() if d > 0.1 else -mob.global_basis.z).rotated(Vector3.UP, _bend)
	return dir * float(mob.def.run) * lerpf(1.0, 0.86, _t / RUN_TIME)


func _next(p: int) -> void:
	phase = p
	_t = 0.0
	_bend_t = 0.0
	if p == DIG:
		mob.rig.play(&"smash", 0.4, 0.2, DIG_TIME, 0.2)


func _vanish() -> void:
	phase = GONE
	MobFx.dust(mob._fx_root(), mob.global_position, mob._dust_color(), 1.1, 24)
	got_away.emit()
	mob.queue_free()


func bonus_loot(rng: RandomNumberGenerator) -> Array:
	var theme := LootTables.theme_of_region(LootTables.region_at(mob))
	return LootTables.roll_cache(theme, tier(), rng)


## What the sack is worth, as a chest (LootTables).
func tier() -> int:
	return 1 if mob.level < 6 else 2 if mob.level < 15 else 3


func gold(rng: RandomNumberGenerator) -> int:
	return LootTables.cache_gold(tier(), rng)


func _spill(n: int) -> void:
	for i in n:
		var p := mob.global_position + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
		p.y = mob._ground_y(p) if mob.ground_height.is_valid() else p.y
		_coins.drop(p + Vector3(0, 0.02, 0))


func _jingle(db: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_voice.stream = Foley.stream("coins/coins_%d" % (randi() % 2))
	_voice.volume_db = db
	_voice.pitch_scale = randf_range(0.95, 1.12)
	_voice.play()

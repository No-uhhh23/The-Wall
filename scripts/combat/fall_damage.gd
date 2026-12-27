class_name FallDamage
extends RefCounted
## What a fall does to the player. Forgiving on purpose: hopping down a hill
## costs a little, only a real drop (DEADLY metres) kills, and nothing short of
## that ever takes the last bit of health.
##
## Adventurer calls before_move() and after_move() around its move_and_slide().
## Only the player has one: people and monsters don't look where they are going.
##
## What counts is how high above the ground you got, not how far down you
## travelled: a long leap down a slope stays close to it, a cliff does not. A
## slide down rock too steep to stand on counts by its steepness. Whatever slows
## a fall (the Unfallen, the Leap, a tide) makes the landing gentler by itself.
##
## Never hurts: water deep enough to swim in, landing from flight, the first
## landing after arriving or being moved somewhere, and the whole intro.

const SAFE := 4.5        # metres: a jump off a wall or a low roof is free
const DEADLY := 22.0     # metres
const CURVE := 1.6       # how gently it starts
const MOUNTED := 0.5     # an animal's legs take half of it
const LOOK_DOWN := 120.0
const MOVED := 15.0      # further than any skill leaps in one tick: moved there by the game

var body: Adventurer
## While true falls do nothing (the intro).
var off := false
## The player died of a fall, and this is how the death screen says it.
var killed_by_fall := false

var _footing := false            # has stood somewhere since arriving
var _stood := Vector3.ZERO       # the last place
var _height := 0.0               # most air under the feet in this fall
var _slid := 0.0
var _was := Vector3.INF
var _delta := 1.0 / 60.0
var _speed := 0.0
var _sank := 0.0


func _init(b: Adventurer) -> void:
	body = b


## The share of full health a fall of so many metres costs.
static func share(metres: float) -> float:
	return pow(clampf((metres - SAFE) / (DEADLY - SAFE), 0.0, 1.0), CURVE)


func before_move(delta: float) -> void:
	var p := body.global_position
	_speed = maxf(-body.velocity.y, 0.0)
	if _was.is_finite():
		if p.distance_to(_was) > MOVED:
			_footing = false
			_clear()
		elif not body.is_on_floor():
			# Wedged between rocks the speed grows although nobody falls.
			_speed = minf(_speed, maxf(_sank / _delta, 0.0) + body.get_gravity().length() * (delta + _delta))
	_was = p
	_delta = maxf(delta, 0.0001)


func after_move() -> void:
	var p := body.global_position
	_sank = _was.y - p.y
	_was = p
	if body.is_dead():
		return
	if body.swimming or Adventurer.water_level - p.y > Adventurer.SWIM_DEPTH - 0.25 or body.gravity_scale <= 0.0:
		_footing = true
		_stood = p
		_clear()
	elif body.is_on_floor():
		if _footing and _height > 0.0:
			_land(body.get_floor_normal().y)
		_footing = true
		_stood = p
		_clear()
	else:
		_height = maxf(_height, _air_below(p))
		if body.is_on_wall() and _sank > 0.0:
			_slid += _sank * (1.0 - clampf(body.get_wall_normal().y, 0.0, 1.0))


## Set down somewhere else by the game: whatever they fell so far is over.
func moved() -> void:
	_footing = false
	_was = Vector3.INF
	_clear()


func _clear() -> void:
	_height = 0.0
	_slid = 0.0


func _air_below(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.3, p + Vector3.DOWN * LOOK_DOWN, body.collision_mask, [body.get_rid()])
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	return LOOK_DOWN if hit.is_empty() else maxf(p.y - (hit.position as Vector3).y, 0.0)


func _land(flatness: float) -> void:
	var by_speed := _speed * _speed / (2.0 * maxf(body.get_gravity().length(), 0.1))
	var metres := minf(by_speed, _height + _slid) * (0.5 + 0.5 * flatness)
	if body.mount:
		metres *= MOUNTED
	hurt(metres)


## Takes what a fall of so many metres costs.
func hurt(metres: float) -> void:
	var part := share(metres)
	if off or part <= 0.0:
		return
	if part >= 1.0:
		kill()
		return
	var h := Combat.health_of(body)
	var info := {"type": "blunt", "true_damage": true, "min_health": 1.0, "heavy": part > 0.25, "source": "fall"}
	var dealt := h.take_damage(part * h.max_health, null, info)
	if dealt <= 0.0:
		return
	CombatFX.on_hit(body, null, dealt, info)
	CombatSounds.play_2d("hit_blunt")
	MobFx.dust(body.get_parent(), body.global_position + Vector3(0, 0.1, 0), Color(0.78, 0.74, 0.68), 0.5, 10)
	var input := body.get_node_or_null("PlayerCombatInput") as PlayerCombatInput
	if input:
		input.jolt(0.3 + part)
	if part > 0.25 and body.mount == null:
		Combat.combatant_of(body).stagger(0.5, Vector3.ZERO)


## A fall nobody walks away from. False if the player can't be hurt right now.
func kill() -> bool:
	var h := Combat.health_of(body)
	if off or h.invulnerable or h.dead:
		return false
	var duel := Combat.duel_of(body)
	if not duel.is_empty():
		Combat.end_duel(duel, duel.b if duel.a == body else duel.a, body)
	killed_by_fall = true
	h.revived.connect(func() -> void: killed_by_fall = false, CONNECT_ONE_SHOT)
	CombatSounds.play_2d("hit_blunt")
	h.take_damage(h.health + 1.0, null, {"type": "blunt", "true_damage": true, "heavy": true, "source": "fall"})
	return true


## Far below the town: did they go over the edge, or did the ground let them
## through (or was never there)? Only the first is their own doing.
func went_over_the_edge() -> bool:
	if not _footing:
		return false
	var p := body.global_position
	var at := Vector3(p.x, _stood.y, p.z)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 3.0, body.collision_mask, [body.get_rid()])
	return body.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## A fall in the outpost ends where nobody could fetch a pack from: it stays with its owner.
func keeps_pack() -> bool:
	var scene := body.get_tree().current_scene
	return killed_by_fall and scene != null and scene.get("outpost") is OutpostBuilder

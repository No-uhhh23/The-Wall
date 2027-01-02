class_name Mount
extends Node3D
## Your mount in the land beyond the Wall. (In the outpost: TownMount, which comes only when whistled for.)
##
## When you own one (MountCatalog), the beyond scene calls Mount.attach() and
## the animal waits beside the arch you walk out of: placed from the spawn
## marker (where you arrive, facing into the land; the arch stands behind
## you), not from the arch's own geometry, so the arch can change shape
## freely. Walk up and press E to ride, E again to get down. Shift gallops.
## H whistles it over when you have wandered off on foot; beside it, H strokes
## its neck.
##
## Any animal smells a hidden chest you have not found (HiddenStashes) from
## SCENT_RANGE: it pricks its ears, turns its head to it and gives a low call
## (MountSounds, on `sensed`). No marker and no words, only the once.
##
## Abilities (MountCatalog "ability"):
##   surefoot  walks up slopes to ~68 degrees (a horse stops at 45)
##   climb     runs straight up cliffs and walls: push into one to climb,
##             let go to drop off; it scrambles over the top
##   fly       hold Space in the air to take off. In the air: Space climbs,
##             Ctrl/C dives, moving forward follows the camera up or down,
##             Shift for full speed. Touch down to land.
##
## Riding keeps the player's own body as the thing that moves (so combat,
## the camera and the network split all keep working): the rider's speeds
## are swapped for the mount's, gravity is turned off while flying or
## climbing (Adventurer.gravity_scale), CharacterLook sits the body on the
## saddle and leans it with the animal, and the animal (MountRig) follows
## the rider and picks its gait from the rider's speed.
##
## Run the beyond scene with  -- --no-mount  to leave it at home.

const Arrival := preload("res://scripts/mounts/mount_arrival.gd")
const RIDE_RANGE := 3.6
## Where it may stand beside you: metres from you to its side, and how much slope it puts up with. Those from which you
## can get on without another step come first.
const PLACES: Array[Vector2] = [Vector2(2.2, 0.7), Vector2(3.1, 0.7), Vector2(2.2, 1.3), Vector2(3.1, 1.3), Vector2(5.0, 0.7), Vector2(5.0, 1.3)]
## Where it waits, in the spawn marker's space (x right, -z into the land,
## the way-back arch is behind you at about z = +7): off to your right, a
## step back toward the arch, so it is in view as you come out. The others
## are tried in order when something solid stands there.
const WAIT_SPOTS := [Vector3(3.6, 0, 1.2), Vector3(-3.6, 0, 1.2), Vector3(3.8, 0, -1.8),
	Vector3(-3.8, 0, -1.8), Vector3(2.8, 0, -4.8), Vector3(-2.8, 0, -4.8), Vector3(6.0, 0, -3.0)]
const WAIT_TURN := 0.5   # turned a little toward you
const CALL_DISTANCE := 7.0
## Where round somebody it may stand, from their right hand, backwards positive.
const ROUND := [0.0, 0.7, -0.7, PI, 1.4, -1.4, PI - 0.7, PI + 0.7]
const IN_VIEW := [-0.6, PI + 0.6, -0.2, PI + 0.2, 0.7, PI - 0.7, -1.4, 1.4]
const SCENT_RANGE := 60.0
const SCENT_CLOSE := 5.0     # you are standing on it: enough said
const PAT_TIME := 2.6

signal sensed
signal stroked
signal arrived               # it came when it was whistled for
const SUREFOOT_ANGLE := 68.0
## Highest a flyer goes above the ground under it.
const FLY_CEILING := 320.0

var info: Dictionary
var player: Adventurer
var gen: BeyondWorldGen
var rig: MountRig
var _within_reach := ""       # what E would take from the saddle just now
var rider: Adventurer = null

## State while ridden (read by tests and the HUD).
var flying := false
var climbing := false

var _ground := preload("res://scripts/mounts/mount_ground.gd").new()
var _firm := 1.0           # 1 on its feet .. 0 in the air
var _seat_y := 1.3          # top of the saddle above the ground, metres
var _half := Vector3(0.4, 0.8, 1.0)
var _body: StaticBody3D
var _saved := {}
var _yaw_prev := 0.0
var _fly_w := 0.0
var _climb_w := 0.0
var _climb_grace := 0.0
var _takeoff_hold := 0.0
var _land_t := 0.0
var _off_floor := 0.0
var _under_foot := false     # its body lets the player through until they have stepped away
var _arrival: Arrival
var _hud: CanvasLayer
var _hint: Label
var _scent_t := 0.0
var _pat_until := 0


## Called by the beyond scene once the world and the player exist.
static func attach(beyond: Node) -> Mount:
	if not MountCatalog.owns_any() or "--no-mount" in OS.get_cmdline_user_args():
		return null
	var m := Mount.new()
	m.name = "Mount"
	m.info = MountCatalog.active()
	m.player = beyond.get("player")
	m.gen = beyond.get("gen")
	beyond.add_child(m)
	var marker: Node3D = null
	var spawns := beyond.get_node_or_null("Spawns")
	var spawn_name = beyond.get("spawn_name")
	if spawns and spawn_name != null:
		marker = spawns.get_node_or_null(String(spawn_name)) as Node3D
	if marker:
		m.wait_at_arch(marker)
	elif m.player:
		m.call_to(m.player.global_position)
	m.toast(Controls.fill("%s is waiting by the arch.   {interact}  ride   ·   {call_mount}  whistle") % MountCatalog.called(m.info), 6.0)
	return m


## A hidden mount just given in (HiddenMounts.take): saddled, still lying where
## the fight ended (`where`: the monster's transform). It takes the place of the
## one you came with.
static func tamed(beyond: Node, id: String, where: Transform3D) -> Mount:
	var old := beyond.get_node_or_null("Mount") as Mount
	if old:
		if old.is_ridden():
			old.dismount()
		beyond.remove_child(old)
		old.queue_free()
	var m := Mount.new()
	m.name = "Mount"
	m.info = MountCatalog.get_mount(id)
	m.player = beyond.get("player")
	m.gen = beyond.get("gen")
	beyond.add_child(m)
	m.rotation.y = where.basis.get_euler().y
	var p := where.origin - m.basis.z * m.rig.middle
	m.global_position = Vector3(p.x, m.ground_y(p.x, p.z), p.z)
	m.rig.lie(1.0, true)
	return m


func get_up() -> void:
	rig.lie(0.0)
	toast(Controls.fill("{interact}  ride   ·   {call_mount}  whistle it over, wherever you are"), 7.0)


func _ready() -> void:
	process_priority = -5      # before the rider's look: it sits where the saddle is in this very picture
	# Between the player's controls (-10) and the body's move (0), so the
	# flight and climb forces land in the same tick as the keys.
	process_physics_priority = -5
	_ensure_input()
	_build()
	_build_hud()
	_arrival = Arrival.new(self)
	_arrival.none.connect(_just_there)


func ability() -> String:
	return String(info.get("ability", ""))


# ------------------------------------------------------------------ placing

## Stands it beside the arch that `marker` (a beyond spawn) comes out of.
## The arch's crag has shoulders and boulders of its own shape, so once the
## physics world has them it moves to the first of a few spots that is clear.
func wait_at_arch(marker: Node3D) -> void:
	_stand_at(marker, WAIT_SPOTS[0])
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(marker) or rider:
		return
	for spot: Vector3 in WAIT_SPOTS:
		_stand_at(marker, spot)
		if _is_clear():
			return
	_stand_at(marker, WAIT_SPOTS[0])


func _stand_at(marker: Node3D, spot: Vector3) -> void:
	var p := marker.global_transform * spot
	global_position = Vector3(p.x, ground_y(p.x, p.z), p.z)
	rotation = Vector3(0, marker.global_rotation.y + (WAIT_TURN if spot.x >= 0.0 else -WAIT_TURN), 0)


## Nothing solid where the animal stands (the arch, rocks, trees).
func _is_clear() -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(_half.x * 2.0, maxf(_half.y * 2.0 - 0.6, 0.4), _half.z * 2.0)
	q.shape = box
	q.transform = Transform3D(global_basis, global_position + global_basis * Vector3(0, _half.y + 0.3, rig.middle))
	var skip: Array[RID] = [_body.get_rid()]
	if player:
		skip.append(player.get_rid())
	q.exclude = skip
	return space.intersect_shape(q, 1).is_empty()


## Brings it to stand beside `at` (a whistle).
func call_to(at: Vector3) -> void:
	var side := Vector3.RIGHT
	if player:
		side = player.global_basis.x
		rotation.y = player.global_rotation.y
	global_position = _place_near(at, side, global_basis)
	rig.spawn_in()


## You whistled: it comes from out of your sight to stand beside you (MountArrival).
func whistle() -> void:
	if _arrival.busy():
		return
	var to := place_beside_you()
	if to.is_finite():
		rig.walk_speed = float(info.walk)
		rig.gallop_speed = float(info.gallop)
		_arrival.begin(to, your_view())
	else:
		_just_there()


## The way you look, which is the way it will stand.
func your_view() -> float:
	var cam := get_viewport().get_camera_3d()
	return cam.global_rotation.y if cam else player.global_rotation.y


## Where it would come to stand now, a little ahead so that you see it come, or INF where there is only the place you are in.
## `lead`: seconds, beside where you will be by then if you run on like this.
func place_beside_you(lead := 0.0) -> Vector3:
	var at := player.global_position
	if lead > 0.0:
		at += Vector3(player.velocity.x, 0, player.velocity.z) * lead
		at.y = ground_y(at.x, at.z, at.y)
		if absf(at.y - player.global_position.y) > 2.0 or not sees(player.global_position, at):
			return Vector3.INF
	var layers := [_under_foot, _body.collision_layer, _body.collision_mask]
	var to := _place_near(at, Vector3.RIGHT.rotated(Vector3.UP, your_view()), Basis(Vector3.UP, your_view()), IN_VIEW)
	var none := _under_foot
	_under_foot = layers[0]
	_body.collision_layer = layers[1]
	_body.collision_mask = layers[2]
	return Vector3.INF if none else to


## No free way to you: it stands there all at once, and nobody says that it ran.
func _just_there() -> void:
	call_to(player.global_position)
	toast("%s is here." % MountCatalog.called(info))


## At the end of its way. You may stand close: its body lets you through until you step off.
func stands_now() -> void:
	rig.move_speed = 0.0
	rig.turn_rate = 0.0
	rig.vert_speed = 0.0
	_under_foot = true
	arrived.emit()


## Room for the animal, seen from `at`: on the right if it can be, else round about, else on the
## way the player came. On a steep hill it stands closer to the ground. With no room anywhere it
## comes to stand where they are, and lets them through until they are up or have stepped away.
func _place_near(at: Vector3, side: Vector3, facing: Basis, turns := ROUND) -> Vector3:
	_under_foot = false
	_body.collision_layer = 1
	_body.collision_mask = 1
	for spot: Vector2 in PLACES:
		for turn: float in turns:
			var p := at + side.rotated(Vector3.UP, -turn) * (spot.x + _half.x)
			p.y = ground_y(p.x, p.z, at.y)
			if absf(p.y - at.y) >= 1.8 + spot.y or (spot.x < RIDE_RANGE and p.distance_to(at) > RIDE_RANGE + _half.x - 0.15):
				continue
			if _has_room(p, spot.y, facing) and sees(at, p):
				return p
	if player and player.way_back:
		for p in player.way_back.marks():
			if _has_room(p, 0.7, facing) and sees(at, p):
				return p
	_under_foot = true
	_body.collision_layer = 0
	_body.collision_mask = 0
	return at


## Nothing solid where the animal would stand. What is lower than `low` (stones, a slope) doesn't count.
func _has_room(p: Vector3, low: float, facing: Basis) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(_half.x * 2.0, maxf(_half.y * 2.0 - low, 0.4), _half.z * 2.0)
	q.shape = box
	q.transform = Transform3D(facing, p + facing * Vector3(0, low + box.size.y * 0.5, rig.middle))
	q.exclude = [_body.get_rid()] if player == null else [_body.get_rid(), player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## No wall between two places, at the height of a chest. People and animals don't count.
func sees(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.2, to + Vector3.UP * 1.2, player.collision_mask if player else 1)
	var skip: Array[RID] = [_body.get_rid()]
	if player:
		skip.append(player.get_rid())
	for i in 6:
		q.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return true
		if not hit.collider is CharacterBody3D:
			return false
		skip.append(hit.rid)
	return false


## `from`: somebody stands or floats at this height, and what they stand on (boards
## over a lake) is what is asked for, not the land far under it.
func ground_y(x: float, z: float, from := -INF) -> float:
	if gen:
		# A floor laid over the land (an arch's court, a bridge) counts.
		var land: float = gen.height_at(x, z)
		if is_inside_tree():
			var on := floor_hit(Vector3(x, maxf(land + 1.6, from + 1.3), z), Vector3(x, land + 0.02, z), 1)
			if on and (on.normal as Vector3).y > 0.75:
				return on.position.y
		return land
	if is_inside_tree():
		var hit := floor_hit(Vector3(x, minf(500.0, from + 1.3) if from > -INF else 500.0, z), Vector3(x, -500, z))      # not the roof over them
		if hit:
			return hit.position.y
	return global_position.y


## What lies below, past everybody who stands or lies there: a mount whose rider dies would else climb onto them.
func floor_hit(from: Vector3, to: Vector3, mask := 0xFFFFFFFF) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	var past: Array[RID] = []
	if _body:
		past.append(_body.get_rid())
	if rider is CollisionObject3D:
		past.append((rider as CollisionObject3D).get_rid())
	for i in 6:
		q.exclude = past
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or not (hit.collider is CharacterBody3D):
			return hit
		past.append(hit.rid)
	return {}


# ------------------------------------------------------------------ riding

## How much further back the camera stands than on foot: 1 for all but the great ones.
func camera_room() -> float:
	return 1.0 + clampf((_half.z - 1.15) * 0.45, 0.0, 0.7) if rig.kind == "beast" else 1.0


## Metres on the ground from the saddle to the animal's skin, towards `dir` (world): a long shape with round corners.
func edge(dir: Vector3) -> float:
	var yaw := rider.global_rotation.y if rider else global_rotation.y
	var d := dir.rotated(Vector3.UP, -yaw)
	var long := (_half.z - rig.middle + CHEST_OUT) if d.z < 0.0 else (_half.z + rig.middle)
	var x := absf(d.x) / _half.x
	var z := absf(d.z) / maxf(long, 0.3)
	return pow(x * x * x + z * z * z, -1.0 / 3.0) if x + z > 0.001 else 0.0


const CHEST_OUT := 0.3      # forelegs and neck stand out this far before the trunk

func seat_y() -> float:
	return _seat_y


func is_ridden() -> bool:
	return rider != null


func can_ride() -> bool:
	return rider == null and rig.lying() < 0.1 and player != null and is_instance_valid(player) and not player.is_dead() \
		and player.global_position.distance_to(global_position) < RIDE_RANGE + _half.x and sees(player.global_position, global_position)


## Near enough, and what the player looks at rather than somebody or something beside it.
func _meant() -> bool:
	return AimedAt.first(self, AimedAt.cost(player, global_position) if can_ride() else INF)


func ride(who: Adventurer = player) -> void:
	if rider or who == null:
		return
	_arrival.stop()
	MountVault.get_on(who, self)
	rider = who
	_saved = {"walk": who.walk_speed, "sprint": who.sprint_speed, "jump": who.jump_velocity,
		"accel": who.acceleration, "turn": who.turn_speed, "floor": who.floor_max_angle,
		"snap": who.floor_snap_length}
	who.mount = self
	_ground_speeds()
	who.jump_velocity = float(info.jump)
	who.acceleration = 24.0   # an animal's weight: a touch slower to get going and to stop
	who.turn_speed = 7.0
	who.floor_snap_length = 0.45      # downhill at a gallop the ground drops away faster than it falls
	if ability() == "surefoot":
		who.floor_max_angle = deg_to_rad(SUREFOOT_ANGLE)
	_body.collision_layer = 0
	_body.collision_mask = 0
	# Up where it stands, if a rider fits there; else it comes under them.
	var seat := Standing.rest(who, global_position, [_body.get_rid()])
	if seat.is_finite():
		who.global_position = Vector3(seat.x, maxf(who.global_position.y, seat.y) + 0.05, seat.z)
	who.velocity = Vector3.ZERO
	who.rotation.y = rotation.y
	if who.look:
		who.look.seat_height = _seat_height_for(who)
		who.look.seated = true
		who.look.placed()
		who.look._follow_smoothly()
		if who.look.vault == null:      # else once they sit
			rig.held_by(who.look)
	_yaw_prev = rotation.y
	flying = false
	climbing = false
	Notices.ask(self, "", "")
	_show_hint()


func dismount(step_off := true) -> void:
	if rider == null:
		return
	var who := rider
	rider = null
	flying = false
	climbing = false
	_fly_w = 0.0
	_climb_w = 0.0
	if is_instance_valid(who):
		var sat := who.look.global_transform if who.look else Transform3D()
		var hops := step_off and who.is_on_floor() and not who.is_dead() and not who.swimming
		who.mount = null
		who.walk_speed = _saved.get("walk", 5.0)
		who.sprint_speed = _saved.get("sprint", 9.0)
		who.jump_velocity = _saved.get("jump", 5.5)
		who.acceleration = _saved.get("accel", 30.0)
		who.turn_speed = _saved.get("turn", 10.0)
		who.floor_max_angle = _saved.get("floor", deg_to_rad(52.0))
		who.floor_snap_length = _saved.get("snap", 0.1)
		who.gravity_scale = 1.0
		if who.look:
			who.look.walk_speed = who.walk_speed
			who.look.run_speed = who.sprint_speed
			who.look.seat_height = 0.0
			who.look.seat_pitch = 0.0
			who.look.seat_roll = 0.0
			who.look.seat_shift = Vector3.ZERO
			who.look.rides = null
			who.look.seated = false
			MountVault.stop(who.look)
			rig.held_by(null)
		if step_off:
			var down := _step_off(who)
			_under_foot = not down.is_finite()      # no room round about: they stand where they sat
			if not _under_foot:
				who.global_position = down + Vector3.UP * 0.05
				if who.look:
					who.look.placed()
					if hops:
						MountVault.get_off(who, self, sat)
						who.look._follow_smoothly()
			who.velocity = Vector3.ZERO
	# If it was let go in the air or on a wall, it lands below.
	global_position.y = ground_y(global_position.x, global_position.z, global_position.y)
	rotation = Vector3(0, rotation.y, 0)
	rig.rotation = Vector3.ZERO
	rig.position = Vector3.ZERO
	rig.move_speed = 0.0
	rig.fly = 0.0
	rig.vert_speed = 0.0
	rig.airborne = false
	rig.set_process(true)
	_body.collision_layer = 0 if _under_foot else 1
	_body.collision_mask = 0 if _under_foot else 1
	_hint.visible = false


## Where a rider gets down: on the left, clear of the animal's flank, or on whichever side has room.
func _step_off(who: Adventurer) -> Vector3:
	var own: Array[RID] = [_body.get_rid()]
	for way: Vector3 in [Vector3.LEFT * (_half.x + 0.9), Vector3.RIGHT * (_half.x + 0.9), Vector3.BACK * (_half.z + 0.9), Vector3.FORWARD * (_half.z + 0.9)]:
		var p := global_position + global_basis * way
		if not sees(global_position, p):
			continue
		var to := Standing.ground(who, p, own, 3.0)
		if to.is_finite():
			return to
		if not who.is_on_floor() and Standing.fits(who, p, own):      # let go in the air
			return p
	return Vector3.INF


## The rider's own speeds changed while riding (Adventurer.set_foot_speeds):
## remembered for when they get down.
func keep_foot_speeds(walk: float, sprint: float) -> void:
	_saved["walk"] = walk
	_saved["sprint"] = sprint


func _ground_speeds() -> void:
	rider.walk_speed = float(info.walk)
	rider.sprint_speed = float(info.gallop)
	_sync_look_speeds()


func _air_speeds() -> void:
	var f: Dictionary = info.get("fly", {})
	rider.walk_speed = float(f.get("speed", 16.0))
	rider.sprint_speed = float(f.get("boost", 28.0))
	_sync_look_speeds()


func _sync_look_speeds() -> void:
	rig.walk_speed = rider.walk_speed
	rig.gallop_speed = rider.sprint_speed
	if rider.look:
		rider.look.walk_speed = rider.walk_speed
		rider.look.run_speed = rider.sprint_speed


## How high the rider's look sits so the hips rest on the saddle.
func _seat_height_for(who: Adventurer) -> float:
	var hip := 0.95
	if who.look and who.look.get("_d") is Dictionary:
		hip = float(who.look.get("_d").get("hip_y", hip)) * who.look.scale.y
	return _seat_y + 0.05 - hip


# ------------------------------------------------------------------ abilities

func _physics_process(delta: float) -> void:
	if _under_foot and (rider or player == null or player.global_position.distance_to(global_position) > _half.z + 0.8):
		_under_foot = false
		if rider == null:
			_body.collision_layer = 1
			_body.collision_mask = 1
	if rider == null:
		return
	if not is_instance_valid(rider) or rider.is_dead():
		dismount(false)
		return
	# No dodge rolls from the saddle (Ctrl is the dive key in the air).
	var cb := rider.get_node_or_null("Combatant")
	if cb and "want_dodge" in cb:
		cb.want_dodge = false
	match ability():
		"fly":
			_fly_step(delta)
		"climb":
			_climb_step(delta)


func _fly_step(delta: float) -> void:
	var f: Dictionary = info.get("fly", {})
	var climb_rate := float(f.get("climb", 9.0))
	var up_held := Input.is_action_pressed("jump") or rider.wants_rise
	var dive := Input.is_action_pressed("dodge")
	if not flying:
		# Hold Space after a jump (or when falling) to spread the wings.
		if not rider.is_on_floor() and up_held:
			_takeoff_hold += delta
			if _takeoff_hold > 0.12:
				take_off()
		else:
			_takeoff_hold = 0.0
		return
	var vy := 0.0
	if up_held:
		vy = climb_rate
	elif dive:
		vy = -climb_rate * 1.8
	else:
		# Forward flight follows the camera: look up to climb, down to dive.
		var push := rider.move_intent.length()
		var pitch := 0.0
		var ctl := rider.get_node_or_null("PlayerController")
		if ctl and "_pitch" in ctl:
			pitch = float(ctl._pitch) + 0.22   # the resting camera looks a little down
		var hs := Vector2(rider.velocity.x, rider.velocity.z).length()
		vy = clampf(sin(pitch) * hs * 1.2, -climb_rate * 2.0, climb_rate) * push
		vy += sin(Time.get_ticks_msec() * 0.002) * 0.4 * (1.0 - push)   # a hover's rise and fall
	var ground := ground_y(rider.global_position.x, rider.global_position.z)
	if rider.global_position.y > ground + FLY_CEILING:
		vy = minf(vy, -1.0)
	rider.velocity.y = lerpf(rider.velocity.y, vy, 1.0 - exp(-3.5 * delta))
	# Touch down: on the floor and not climbing away.
	if rider.is_on_floor() and not up_held:
		_land_t += delta
		if _land_t > 0.18:
			land()
	else:
		_land_t = 0.0


func take_off() -> void:
	if rider == null or ability() != "fly" or flying:
		return
	flying = true
	_land_t = 0.0
	_takeoff_hold = 0.0
	rider.gravity_scale = 0.0
	rider.velocity.y = maxf(rider.velocity.y, 4.0)
	_air_speeds()


func land() -> void:
	if not flying:
		return
	flying = false
	rider.gravity_scale = 1.0
	_ground_speeds()


func _climb_step(delta: float) -> void:
	var want := rider.move_intent
	want.y = 0.0
	var on_wall := rider.is_on_wall()
	var pressing := false
	if on_wall and want.length() > 0.2:
		var n := rider.get_wall_normal()
		var into := -Vector3(n.x, 0, n.z)
		if n.y < 0.8 and into.length() > 0.1 and want.normalized().dot(into.normalized()) > 0.25:
			pressing = true
	if pressing:
		_climb_grace = 0.25
		if not climbing:
			climbing = true
	elif climbing:
		_climb_grace -= delta
		if _climb_grace <= 0.0:
			climbing = false
			rider.gravity_scale = 1.0
			# Over the lip: a scramble up and forward onto the top.
			if want.length() > 0.2 and not rider.is_on_floor():
				rider.velocity.y = maxf(rider.velocity.y, 4.5)
	if climbing:
		rider.gravity_scale = 0.0
		var speed := float(info.get("climb_speed", 6.0))
		rider.velocity.y = speed * clampf(want.length(), 0.0, 1.0) * (1.5 if rider.wants_sprint else 1.0)


# ------------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	if rider and is_instance_valid(rider):
		_follow_rider(delta)
		_look_for_loot()
		_hint_gives_way()
	elif rider == null and _arrival.busy():
		var came := _arrival.is_coming()
		_arrival.step(delta)
		if _arrival.is_coming() and not came:
			_body.collision_layer = 0        # nobody is pushed by it on its way
			_body.collision_mask = 0
			toast("%s %s." % [MountCatalog.called(info), _arrival.words()])
		Notices.ask(self, "interact", "Ride %s" % info.name if _meant() else "")
	elif rider == null:
		rig.move_speed = 0.0
		rig.turn_rate = 0.0
		rig.fly = move_toward(rig.fly, 0.0, delta * 2.0)
		Notices.ask(self, "interact", "Ride %s" % info.name if _meant() else "")
	if rider == null:
		_on_its_own(delta)
	_scent_t -= delta
	if _scent_t <= 0.0:
		_scent_t = 0.5
		_sense()


## Twice a second: the nearest hidden chest still to be found.
func _sense() -> void:
	var secrets := get_node_or_null("/root/Secrets")
	var hidden: Variant = secrets.get("stashes") if secrets else null
	var best := Vector3.INF
	if hidden is HiddenStashes and is_instance_valid(hidden) and not flying:
		best = (hidden as HiddenStashes).nearest_hidden(global_position, SCENT_RANGE)
	var on := best != Vector3.INF and Vector2(best.x - global_position.x, best.z - global_position.z).length() > SCENT_CLOSE
	if on:
		var to := global_basis.orthonormalized().inverse() * (best - global_position)
		rig.scent_yaw = atan2(-to.x, -to.z)
		if not rig.scent:
			sensed.emit()
			var ess := get_node_or_null("/root/Essentials")
			if ess and is_instance_valid(ess.get("hud")):
				ess.hud.tip("mount_scent", Tips.title("mount_scent"), Tips.text("mount_scent"))
	rig.scent = on


## A hand along its neck. The animal leans into it.
func stroke() -> void:
	if Time.get_ticks_msec() < _pat_until or player.is_dead() or rig.lying() > 0.1:
		return
	_pat_until = Time.get_ticks_msec() + int(PAT_TIME * 1000.0)
	rig.pat(PAT_TIME)
	stroked.emit()
	var at := global_transform * Vector3(0, 0, rig.middle - _half.z * 0.9)
	var to := at - player.global_position
	if Vector2(to.x, to.z).length() > 0.2:
		var yaw := player.rotation.y + wrapf(atan2(-to.x, -to.z) - player.rotation.y, -PI, PI)
		create_tween().tween_property(player, "rotation:y", yaw, 0.35).set_trans(Tween.TRANS_SINE)
	var cb := player.get_node_or_null("Combatant") as Combatant
	for i in 4:
		if cb == null or not is_instance_valid(cb) or player.is_dead():
			return
		cb.gesture(PoseLibrary.pose("stroke_up" if i % 2 == 0 else "stroke_down"), PAT_TIME / 4.0 + 0.1)
		await get_tree().create_timer(PAT_TIME / 4.0, false).timeout
		if not is_inside_tree() or rider:
			return


## With nobody up: it stands and runs along the ground as it lies.
func _on_its_own(delta: float) -> void:
	if rig.lying() > 0.05:
		return
	_ground.step(self, 1.0 - clampf(rig.fly * 2.0, 0.0, 1.0), 0.0, _seat_y, delta)
	rig.basis = _ground.basis.scaled_local(rig.scale)
	rig.position = _ground.origin


## The height of what lies under a place, up to `room` metres above or below it: NAN for nothing, or a wall.
func floor_under(p: Vector3, room: float) -> float:
	var hit := floor_hit(p + Vector3.UP * room, p - Vector3.UP * room)
	return NAN if hit.is_empty() or (hit.normal as Vector3).y < 0.35 else (hit.position as Vector3).y


func _follow_rider(delta: float) -> void:
	# The rider's look is drawn between physics ticks; follow it, not the
	# stepped body, so the two never drift apart on a fast screen.
	var look := rider.look
	var at := rider.global_position
	var yaw := rider.global_rotation.y
	if look and is_instance_valid(look) and int(look.get("_ticks")) >= 2:
		var f := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
		var t: Transform3D = (look.get("_tick_prev") as Transform3D).interpolate_with(look.get("_tick_cur"), f)
		at = t.origin
		yaw = t.basis.get_euler().y
	global_position = at
	rotation = Vector3(0, yaw, 0)
	var hs := Vector2(rider.velocity.x, rider.velocity.z).length()
	_fly_w = move_toward(_fly_w, 1.0 if flying else 0.0, delta * 1.6)
	_climb_w = move_toward(_climb_w, 1.0 if climbing else 0.0, delta * 4.0)
	rig.move_speed = hs if not climbing else maxf(absf(rider.velocity.y), hs)
	rig.vert_speed = rider.velocity.y
	# A jump, not a bump in the road.
	_off_floor = 0.0 if rider.is_on_floor() or climbing else _off_floor + delta
	rig.airborne = _off_floor > 0.12 and not flying
	rig.fly = _fly_w
	rig.turn_rate = wrapf(yaw - _yaw_prev, -PI, PI) / maxf(delta, 0.001)
	_yaw_prev = yaw
	# Climbing: the animal turns nose-up against the wall, about the saddle,
	# and the rider leans forward with it.
	var climb_pitch := _climb_w * 1.25
	var s := Vector3(0, _seat_y, 0)
	var R := Basis(Vector3.RIGHT, climb_pitch)
	_firm = move_toward(_firm, 1.0 if _off_floor < 0.12 and _fly_w < 0.5 else 0.0, delta * (9.0 if _off_floor <= 0.0 else 5.0))
	_ground.step(self, _firm * (1.0 - _climb_w), 0.0 if flying or climbing or rider.swimming else rider.velocity.y, _seat_y, delta)
	rig.basis = (_ground.basis * R).scaled_local(rig.scale)        # turning it must not undo its size
	rig.position = _ground.origin + _ground.basis * (s - R * s)
	# The animal moves first, then its rider with it, in the same picture.
	rig.set_process(false)
	rig._process(delta)
	if look and is_instance_valid(look):
		if look.rides == null:
			look.rides = RiderMotion.new()
		look.rides.step(look, rig, rider.velocity, climb_pitch, delta, _ground)


## The nearest pack you could take without getting down (freed ones count
## until the frame ends, so one press never both takes and dismounts).
func _bag_in_reach() -> LootBag:
	return LootBag.meant_by(rider)


func _look_for_loot() -> void:
	_within_reach = ""
	var bag := _bag_in_reach()
	var secrets := get_node_or_null("/root/Secrets")
	if bag and not bag.is_queued_for_deletion():
		_within_reach = "Take %s" % (bag.title.to_lower() if bag.title == "A pack" else bag.title)
	elif secrets and is_instance_valid(secrets.get("_spot")):
		_within_reach = " "          # Secrets shows its own words
	Notices.ask(self, "loot_pickup", _within_reach.strip_edges())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if player and is_instance_valid(player) and player.look and player.look.vault:
			get_viewport().set_input_as_handled()      # one thing after the other
		elif rider:
			if _within_reach != "":
				# Loot first: whatever lies by the animal is taken from the saddle.
				var bag := _bag_in_reach()
				if bag and not bag.is_queued_for_deletion():
					bag.take(rider)
					get_viewport().set_input_as_handled()
				_within_reach = ""
				return    # a chest or a hidden thing: Secrets opens it
			if flying and not rider.is_on_floor():
				toast("Land first: touch down, then get off.")
			else:
				dismount()
			get_viewport().set_input_as_handled()
		elif _meant():
			ride()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("call_mount") and rider == null and player and is_instance_valid(player):
		if _arrival.busy():
			pass                             # it has heard you
		elif player.global_position.distance_to(global_position) > CALL_DISTANCE or not sees(player.global_position, global_position):
			whistle()
		else:
			stroke()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ building

func _build() -> void:
	rig = MountRig.new()
	rig.name = "Rig"
	add_child(rig)
	rig.setup(info.look)
	_seat_y = rig.seat_y
	_half = rig.half_size

	_body = StaticBody3D.new()
	_body.name = "Body"
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(_half.x * 2.0, _half.y * 2.0, _half.z * 2.0)
	cs.shape = box
	cs.position = Vector3(0, _half.y, rig.middle)
	_body.add_child(cs)
	add_child(_body)


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 5
	_hud.add_to_group(DeathCard.ASIDE)
	add_child(_hud)
	_hint = _label(17)
	_hint.anchor_top = 1.0      # over the skill slots, their XP bar and "Carrying ..."
	_hint.anchor_bottom = 1.0
	_hint.offset_top = -154
	_hint.offset_bottom = -126
	_hint.modulate = Color(1, 1, 1, 0.8)
	_hint.visible = false


func _show_hint() -> void:
	var t := "{interact}  get down    ·    {sprint}  gallop"
	match ability():
		"fly":
			t = "{interact}  get down    ·    {sprint}  gallop    ·    hold {jump} in the air  fly    ·    {jump} up  ·  {dodge} down  ·  the camera steers"
		"climb":
			t = "{interact}  get down    ·    {sprint}  gallop    ·    run into a cliff to climb it, let go to drop"
		"surefoot":
			t = "{interact}  get down    ·    {sprint}  gallop    ·    sure-footed: takes steep slopes"
	Controls.say(_hint, t)
	_hint.visible = true


## The keys for riding stand where other words to press or read may come: those go first, never one over the other.
func _hint_gives_way() -> void:
	var free := _within_reach == ""
	if free:
		var mine := Rect2(0.0, _hint.global_position.y, 100000.0, _hint.size.y)
		for box: Rect2 in Notices.taken():
			free = free and not box.intersects(mine)
	_hint.visible = free


func _label(size: int) -> Label:
	var l := Label.new()
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 0.94, 0.8))
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(l)
	return l


func toast(text: String, hold := 3.5) -> void:
	Notices.tell(text, hold)


## H whistles the mount over (rebindable like the rest in Controls).
static func _ensure_input() -> void:
	for pair in [["call_mount", KEY_H], ["interact", KEY_E], ["dodge", KEY_CTRL], ["jump", KEY_SPACE]]:
		if InputMap.has_action(pair[0]):
			continue
		InputMap.add_action(pair[0])
		var ev := InputEventKey.new()
		ev.physical_keycode = pair[1]
		InputMap.action_add_event(pair[0], ev)

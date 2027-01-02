class_name Adventurer
extends CharacterBody3D
## A body that walks, runs and jumps. It never reads the keyboard itself:
## a "brain" child (PlayerController for you, NpcBrain for NPCs, and later a
## network peer) fills in the intent fields below each frame. Keeping intent
## separate from movement is what will let online players drop in later.

const NameTags := preload("res://scripts/characters/name_tags.gd")
const Ways := preload("res://scripts/world/ways.gd")

## Physics layer 21: solid for everyone but the player. What keeps townspeople
## and companions back from the cliff (cliff_guard.gd) is on it.
const KEEP_BACK := 1 << 20
## Every person is on this layer too, and nothing else is. A zone that waits for people looks here only:
## one that looks at layer 1 is tested against every wall and floor inside it, in every physics tick.
const PERSON := 1 << 21

@export var display_name: String = "Adventurer"
## Rivals beyond the Wall show theirs after the name, as monsters do; 0: nobody asks.
var level := 0
## Their bar and name show as a monster's do (FightMarks). RivalSpawner says when.
var plate := false
@export var body_color: Color = Color(0.75, 0.55, 0.35)
@export var walk_speed: float = 5.0
@export var sprint_speed: float = 9.0
@export var jump_velocity: float = 5.5
@export var turn_speed: float = 10.0
@export var acceleration: float = 30.0
## Which of the five classes this body wears (see ClassCatalog). Empty or "random" means
## pick one at random, which is what NPC stand-ins do.
@export_enum("random", "shadow", "life", "metal", "water", "dragon", "apothecary") var class_id: String = ""
## "male", "female", or empty / "random".
@export_enum("random", "male", "female") var sex: String = ""
## The local player takes class and sex from the select screen (PlayerChoice).
@export var use_player_choice: bool = false

## The visible body. Equip armour through look.get_slot(...) later.
var look: CharacterLook

## Intent, written by whatever controls this body.
var move_intent: Vector3 = Vector3.ZERO   # world-space direction, length 0..1
var wants_jump: bool = false
var wants_sprint: bool = false
var clashed_ms := -10000        # when they last hurt a creature: it is heard (Mob.notices)
## The Mount being ridden, or null. It owns the speeds until you get down.
var mount: Node3D = null
var wants_rise: bool = false                # jump held: swim upward
## Mounts that fly or climb walls (scripts/mounts/) turn gravity off while they do.
var gravity_scale: float = 1.0

## Water surface height for the current scene (-INF = no swimmable water).
## The land beyond sets this to its sea level; the outpost has none.
static var water_level: float = -INF
static var lake_at := Callable()      # (x, z) -> its level there, where the water ends somewhere (beyond.gd)
## How high the water stands at a spot; -INF where there is none.
static func water_at(x: float, z: float) -> float:
	return water_level if lake_at.is_null() else lake_at.call(x, z)


const SWIM_DEPTH := 1.35    # feet this far under the surface = float, head above water
var swimming: bool = false

## True while inside the outpost. Combat code will check this later
## (no PvP here unless both players accept a duel).
var in_safe_zone: bool = false

## Combat hooks, written each frame by the Combatant child (scripts/combat/).
var move_scale: float = 1.0                 # 0 roots the body (strikes, staggers)
var door_drag := 1.0                        # below 1 while a door gives under their hand (DoorKeeper)
var push_velocity: Vector3 = Vector3.ZERO   # dodges, lunges, knockback
var push_weight: float = 0.0                # 1 = push_velocity replaces walking
var face_dir: Vector3 = Vector3.ZERO        # if set, face this instead of the walk direction

## Unstick (NPCs only): brains may set nav_goal to the point they walk toward;
## it is the last-resort teleport spot if the body stays stuck on a rock.
var nav_goal: Vector3 = Vector3.INF
## Never climbs a ledge and is never moved to get unstuck: whoever drives it finds the way (GuideBrain.mannered).
var composed := false
## Where they are going just now when nav_goal does not say (a fight, the one they follow). Set it again every tick.
var way_goal := Vector3.INF
var ways: Ways            # finds a way round slopes and rocks beyond the Wall
var _stuck_check_pos: Vector3
var _stuck_check_t: float = 0.0
var _stuck_time: float = 0.0
var _detour: Vector3 = Vector3.ZERO
var _detour_t: float = 0.0
var _detour_side := 1.0    # the way round that worked last, so they don't dither
var _next_climb := 0.0    # seconds until the next look for a ledge; see step_up
var _next_kerb := 0.0
var _step_top := INF      # height of the ledge they are stepping onto
var _step_t := 0.0
var _aside := Vector3.ZERO      # leaning round somebody in the way; see _give_way
var _aside_t := 0.0
var _is_npc: bool = true
## What falls do to the player; null for everybody else.
var fall: FallDamage
var way_back: WayBack         # the player's only

## Everybody with a body and a name, for their voice to find them (PeopleVoice.body_of).
const NAMED := &"named_people"

## Set before adding: the body is not there until look.build_in_steps() is done.
var built_in_steps := false
## Whose face, hair and beard (CharacterLook.variant); -1: whatever falls to them.
var face := -1

@onready var _mesh: MeshInstance3D = $Body
@onready var _name_label: Label3D = $NameLabel


func _ready() -> void:
	add_to_group(NAMED)
	if collision_layer & 1:
		collision_layer |= PERSON
	_name_label.text = display_name if level < 1 else plate_text()
	if has_node("PlayerController"):
		# You know who you are: nothing over your own head, ever.
		_name_label.text = ""
		_name_label.visible = false
	else:
		NameTags.add(_name_label)
	floor_max_angle = deg_to_rad(52.0)   # road banks and yards are walkable
	_setup_look()
	Combatant.attach(self)
	_is_npc = not use_player_choice and get_node_or_null("PlayerController") == null \
		and not get_children().any(func(c): return c is PlayerController)
	if not _is_npc:
		fall = FallDamage.new(self)
		way_back = WayBack.new(self)
	elif collision_mask & 1:
		collision_mask |= KEEP_BACK
	_stuck_check_pos = global_position


func plate_due() -> bool:
	return plate


func plate_text() -> String:
	return "%s  ·  Lv %d" % [display_name, level]


func plate_colour() -> Color:
	return Color(1.0, 0.95, 0.88)


## Makes `zone` notice people, and only people.
static func watch_for_people(zone: Area3D) -> void:
	zone.collision_layer = 0
	zone.collision_mask = PERSON
	zone.monitorable = false


## Whether the player could be watching this spot (walls between them don't count).
static func in_view(from: Node3D, p: Vector3, within := 45.0) -> bool:
	var cam := from.get_viewport().get_camera_3d()
	return cam != null and cam.global_position.distance_to(p) < within and cam.is_position_in_frustum(p + Vector3(0, 1.2, 0))


const NAME_NEAR := 6.0     # nearer than this a name stays the same size on the screen instead of growing


## CharacterLook tells how far the camera is.
func size_name(seen_from: float) -> void:
	var s := clampf(seen_from / NAME_NEAR, 0.08, 1.0)
	if absf(_name_label.scale.x - s) > 0.01:
		_name_label.scale = Vector3.ONE * s


## Swaps the placeholder capsule for the class body (CharacterLook).
## body_color is no longer used for the body; kept so old callers still work.
func _setup_look() -> void:
	if use_player_choice:
		class_id = PlayerChoice.class_id
		sex = PlayerChoice.sex
	if not ClassCatalog.is_valid(class_id):
		class_id = ClassCatalog.random_id()
	if sex != "male" and sex != "female":
		sex = ClassCatalog.random_sex()
	_mesh.visible = false
	if has_node("Visor"):
		$Visor.visible = false
	look = CharacterLook.new()
	look.name = "Look"
	look.age = float(get_meta(&"age", PeopleRoster.age_of(display_name)))
	look.is_lily = class_id == "apothecary" and (use_player_choice or display_name == "Lily")
	look.class_id = class_id
	look.sex = sex
	if use_player_choice:
		PlayerChoice.dress(look)
	elif has_meta("features"):   # somebody with a face of their own (scripts/romance/suitors.gd)
		look.features = get_meta("features")
	else:                        # a regular or somebody from the story, wherever they are met
		look.features = PeopleRoster.look_of(display_name)
		if look.features.has("garb"):
			look.set_garb(look.features.garb[0], look.features.garb[1])
			look.set_cloak_visible(false)      # a coat, not the class's cloak as well
		if look.features.has("cloak"):
			look.cloak_cut = look.features.cloak
			look.set_cloak_visible(true)
			look._covered["head"] = true       # the hood is up
			look.rebuilt.connect(_hood_up)
	look.walk_speed = walk_speed
	look.run_speed = sprint_speed
	look.in_steps = built_in_steps
	if face >= 0:
		look.variant = face
	add_child(look)


func _hood_up() -> void:
	var hood := Vesper.hood()
	hood.set_meta("look_part", true)
	look.get_slot("head").add_child(hood)
	var worn := look.get_node_or_null("VrmBody")
	if worn:
		worn.hairline(hood, 1.0, Vesper.LOCKS)
		for h: MeshInstance3D in hood.find_children("Hairline", "MeshInstance3D", true, false):
			var c: Color = look.features.hair_color      # the body is not dyed yet
			(h.material_override as ShaderMaterial).set_shader_parameter("recolor", Color(c, 0.92))
		worn.hood_shade(0.85)
	var dark := CharacterMaterials.finery_washed("vesper", Color(0.42, 0.40, 0.44))
	for g: Node in look.find_children("Garb", "MeshInstance3D", true, false):
		if (g as MeshInstance3D).material_override == CharacterMaterials.finery():
			(g as MeshInstance3D).material_override = dark
			Vesper.take_collar(g)


var _lod := 1             # people far from the camera move in fewer, longer steps
var _lod_t := 0
var _rest := 0
## Eight to forty metres off: every other tick they go on as in the one before, without
## asking what is in the way (that was the dearest part of a walk).
var _glides := false
var _glide := Vector3.ZERO


## How many ticks this person may skip. Walking a crowd was the biggest cost in
## the outpost after posing it.
func _physics_interval() -> int:
	if push_weight > 0.0 or swimming or is_dead():
		_glides = false
		return 1
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		_glides = false
		return 1
	var d2 := cam.global_position.distance_squared_to(global_position)
	_glides = false
	if look and look.resting:
		return 4 if d2 < 3600.0 else 6
	if d2 < 1600.0:
		_glides = d2 > 64.0 and not composed and is_calm()
		return 2 if _glides else 1
	return 2 if d2 < 6400.0 else 4


## Nobody has anything to push against in the air, neither the player nor a mount that isn't flying: from the moment the
## feet leave the ground until they touch it again they keep their speed and their direction. Wedged somewhere on the way,
## they may turn and get out. (Townspeople on foot only leave the ground to get unstuck: they still steer.)
## On foot the player has a little say on the way (Noah, Jan 2): AIR_CONTROL is the share of the take-off speed by which a
## jump can be bent aside or braked, 0 none, 1 all of it. It is never faster than it set out and never turns round.
const AIR_CONTROL := 0.3
const AIR_EASE := 0.25         # seconds until all of that is reached
var _leaping := false
var _leap := Vector3.ZERO
var _sprung := Vector3.ZERO    # the speed and direction of take-off; _leap is that, bent
var _flown := Vector3.ZERO     # the velocity the last tick of a leap ended with
var _thrown := false           # a dodge, a lunge or a blow moved them last
var _wedged := 0.0
var _aloft := 0.0


func _in_a_leap(target: Vector3, delta: float) -> bool:
	var aloft := (mount != null or fall != null) and not is_on_floor() and gravity_scale > 0.0 and not swimming and not is_stepping()
	if not aloft:
		_leaping = false
		_wedged = 0.0
		_aloft = 0.0
		_thrown = push_weight > 0.0
		_leap = Vector3.ZERO
		return false
	_aloft += delta
	if push_weight > 0.0:      # the push says where they go; a leap a swing cuts into goes on afterwards
		_flown = Vector3.INF
		if mount != null or _fighter == null or _fighter.state != Combatant.State.ATTACK:
			_thrown = true
			_leaping = false
			if mount:
				_aloft = 0.0
		return false
	if not _leaping and _aloft < 0.12 and velocity.y < 2.0:      # a bump in the road at a gallop, not a jump
		return false
	var level := Vector3(velocity.x, 0.0, velocity.z)
	if _leaping and mount == null and _flown.is_finite() and not level.is_equal_approx(Vector3(_flown.x, 0.0, _flown.z)):
		_leaping = false      # stopped, set down elsewhere or thrown by something outside this body
	if not _leaping:
		_leaping = true
		_wedged = 0.0
		_leap = level.limit_length(maxf(walk_speed, _leap.length())) if _thrown and mount == null else level      # a dodge over an edge is no catapult
		_sprung = _leap
	_thrown = false
	if _sprung.length() < 1.0 and target.length() > 1.0:      # from a stand, or up against a rock: where it first wants to go
		_leap = target * (1.0 if mount == null and _aloft < 0.15 else 0.5)      # the jump key a moment before the direction
		_sprung = _leap
	elif mount == null and target.length() > 1.0:
		var most := _sprung.length() * AIR_CONTROL
		_leap = _leap.move_toward((_sprung + (target - _sprung).limit_length(most)).limit_length(_sprung.length()), most / AIR_EASE * delta)
	if _wedged < 0.35:
		_wedged = _wedged + delta if get_real_velocity().length() < 0.6 else 0.0
	return _wedged < 0.35


## The way the player flies through the air, or zero on the ground and straight up.
func leap_way() -> Vector3:
	return _leap if _leaping and mount == null and _leap.length() > 1.0 else Vector3.ZERO


## Not fighting, falling, swimming, riding or dead.
func is_calm() -> bool:
	if push_weight > 0.0 or swimming or mount != null or velocity.y < -8.0:
		return false
	if _fighter == null:
		_fighter = get_node_or_null("Combatant")
	return _fighter == null or _fighter._nothing_doing()


var _fighter: Combatant


## Nothing left to turn to.
func _faces_there() -> bool:
	return face_dir.length_squared() <= 0.01 or absf(angle_difference(rotation.y, atan2(-face_dir.x, -face_dir.z))) < 0.01


func _physics_process(delta: float) -> void:
	if _is_npc:
		_lod_t += 1
		# Standing still on the ground: look for the floor again now and then.
		if move_intent == Vector3.ZERO and _clear_t <= 0.0 and push_weight <= 0.0 and not wants_jump and not swimming \
				and velocity.length_squared() < 0.0004 and is_on_floor() and _faces_there():
			_rest += 1
			if _rest % 12 != 0:
				return
		else:
			_rest = 0
			if _lod_t >= 1000000:
				_lod_t = 0
			if _glides and (push_weight > 0.0 or is_stepping() or not is_on_floor() or not is_calm()):
				_glides = false
				_lod = 1
			if _lod_t % _lod != 0:
				if _glides and _glide != Vector3.ZERO:
					global_position += _glide
				return
			if _lod_t % 12 == 0:
				_lod = _physics_interval()
			delta *= _lod
	var depth := water_level - global_position.y
	var springs := false
	swimming = depth > SWIM_DEPTH - 0.25 and not (is_on_floor() and depth < SWIM_DEPTH)
	if swimming:
		# Buoyancy: spring toward floating depth, heavily damped by the water.
		velocity.y += (depth - SWIM_DEPTH) * 14.0 * delta
		velocity.y = lerpf(velocity.y, 0.0, clampf(3.0 * delta, 0.0, 1.0))
		if wants_jump and move_scale > 0.0:   # stroke up / leap out onto a bank
			velocity.y = maxf(velocity.y, jump_velocity * 0.8)
		elif wants_rise and depth > SWIM_DEPTH + 0.1:
			velocity.y = maxf(velocity.y, 3.0)
	elif is_stepping():
		_rise(delta)
	elif not is_on_floor():
		velocity += get_gravity() * delta * gravity_scale
		if fall and _late_jump():
			velocity.y = jump_velocity
			_leaping = false
			springs = true
	elif (wants_jump or (fall and _early_jump())) and move_scale > 0.0:
		velocity.y = jump_velocity
		springs = fall != null and mount == null
		_jump_asked = -1000
		_footing = -1000
	elif fall:
		if move_scale <= 0.0:      # stunned, striking, dead: that press is spent
			_jump_asked = -1000
		_footing = Engine.get_physics_frames()
	wants_jump = false

	if _is_npc:
		if _clear_t > 0.0:
			_make_way(delta)
		else:
			_unstick(delta)
			_give_way(delta)
	var speed := (sprint_speed if wants_sprint else walk_speed) * move_scale
	if swimming:
		speed *= 0.5
	elif is_stepping():
		speed = minf(speed, STEP_PACE)
	speed *= door_drag
	var go := move_intent + _aside * move_intent.length()
	var target := go.limit_length(minf(move_intent.length(), 1.0)) * speed
	var quick := acceleration * (3.0 if door_drag < 1.0 else 1.0)
	if springs and target.length() > 1.0:      # the legs push off the way they are asked to, as the air lets them turn but little later
		velocity.x = target.x
		velocity.z = target.z
	if _in_a_leap(target, delta):       # off their feet they fly on the way they left the ground
		target = _leap
	velocity.x = move_toward(velocity.x, target.x, quick * delta)
	velocity.z = move_toward(velocity.z, target.z, quick * delta)
	if push_weight > 0.0:
		velocity.x = lerpf(velocity.x, push_velocity.x, push_weight)
		velocity.z = lerpf(velocity.z, push_velocity.z, push_weight)

	var facing := face_dir if face_dir.length_squared() > 0.01 else go * move_scale
	if _leaping and _wedged < 0.35 and (mount != null or face_dir.length_squared() <= 0.01):      # in a fight they still turn to strike
		facing = _leap if _leap.length() > 1.0 else Vector3.ZERO
	if facing.length_squared() > 0.01:
		var yaw := atan2(-facing.x, -facing.z)
		rotation.y = lerp_angle(rotation.y, yaw, clampf(turn_speed * delta, 0.0, 1.0))

	if _glides and _rest == 0:
		var from := global_position
		move_and_slide()
		_kerb(delta)
		_glide = global_position - from
		var along := Vector2(_glide.x, _glide.z).length()
		_glide.y = clampf(_glide.y, -along, along)
		if is_on_wall() or is_stepping():
			_glide = Vector3.ZERO
	elif _is_npc and _lod > 1 and _rest == 0:
		velocity *= _lod
		move_and_slide()
		velocity /= _lod
		_kerb(delta)
	elif fall:
		if _fighter == null:
			_fighter = get_node_or_null("Combatant")
		fall.before_move(delta)
		move_and_slide()
		if push_weight <= 0.0:
			_flown = velocity
		fall.after_move()
		way_back.after_move(delta)
	else:
		move_and_slide()
		if _is_npc:
			_kerb(delta)


## Jump presses are forgiven a little, for the player on foot: a moment too late,
## off an edge just left, still jumps; a moment too early is kept until the landing.
## In physics ticks, so a pause or a cutscene uses them up.
const LATE_JUMP := 7
const EARLY_JUMP := 9
var _footing := -1000        # the last tick with ground underfoot that was not left by jumping
var hands_on := -1000        # the last tick PlayerController ran: not in menus, talks and scenes
var _jump_asked := -1000     # the last press that could not be answered yet


## In the air: true if a press still counts as made from the edge. Keeps it for the landing if not.
func _late_jump() -> bool:
	var now := Engine.get_physics_frames()
	if not wants_jump or mount != null or gravity_scale <= 0.0:
		return false
	# Going up without having jumped: something else threw them, and that throw stays as it is.
	if now - _footing <= LATE_JUMP and velocity.y < 1.0 and move_scale > 0.0 and push_weight <= 0.0:
		_footing = -1000
		_jump_asked = -1000
		return true
	_jump_asked = now
	return false


## On the ground: true if jump was pressed just before getting there.
func _early_jump() -> bool:
	var now := Engine.get_physics_frames()
	return now - _jump_asked <= EARLY_JUMP and mount == null and hands_on == now


## Sets how fast this person walks and runs on their own feet (level, skills,
## buffs, rings). In the saddle the animal's speeds stay, and these wait for
## the moment they get down.
func set_foot_speeds(walk: float, sprint: float) -> void:
	if mount and is_instance_valid(mount):
		mount.keep_foot_speeds(walk, sprint)
		return
	walk_speed = walk
	sprint_speed = sprint


## Cheap stuck detection: if we try to walk but barely move, raycast for a free
## side and walk that way for a moment; after ~3 s teleport to nav_goal.
func _unstick(delta: float) -> void:
	if _on_my_way(delta):
		_detour_t = 0.0
		_stuck_time = 0.0
		_stuck_check_t = 0.0
		_stuck_check_pos = global_position
		return
	if _detour_t > 0.0:
		_detour_t -= delta
		move_intent = _detour
	if composed or move_intent.length_squared() <= 0.09 or move_scale <= 0.0 or push_weight > 0.0:
		_stuck_check_t = 0.0      # not walking: the watch starts with the first step, or it calls that step stuck
		_stuck_check_pos = global_position
		_stuck_time = 0.0
		_detour_t = 0.0
		return
	_stuck_check_t += delta
	if _stuck_check_t < 0.5:
		return
	var moved := Vector2(global_position.x - _stuck_check_pos.x, global_position.z - _stuck_check_pos.z).length()
	var expected := walk_speed * move_scale * _stuck_check_t
	_stuck_check_t = 0.0
	_stuck_check_pos = global_position
	if moved > expected * 0.25:
		_stuck_time = 0.0
		return
	_stuck_time += 0.5
	var spot := nav_goal if nav_goal.is_finite() else global_position + Vector3(move_intent.x, 0, move_intent.z).normalized() * 3.0
	# Moved on only when nobody sees them go or arrive; until then they keep looking for a way.
	if _stuck_time >= (12.0 if Ways.has_land() else 3.0) and not in_view(self, global_position) and not in_view(self, spot):
		spot = _free_ground(spot)
	else:
		spot = Vector3.INF
	if spot.is_finite():
		global_position = spot
		velocity = Vector3.ZERO
		_stuck_time = 0.0
		_detour_t = 0.0
		_stuck_check_pos = global_position
		return
	var fwd := Vector3(move_intent.x, 0, move_intent.z).normalized()
	var best := Vector3.ZERO
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.9
	for ang in [0.8, -0.8, 1.57, -1.57, 2.4, -2.4]:
		var d := fwd.rotated(Vector3.UP, ang * _detour_side)
		var q := PhysicsRayQueryParameters3D.create(from, from + d * 2.5)
		q.exclude = [get_rid()]
		q.collision_mask &= ~TownDoor.LAYER      # shut doors open for whoever walks up
		if space.intersect_ray(q).is_empty():
			best = d
			_detour_side *= signf(ang)
			break
	_detour = best if best != Vector3.ZERO else -fwd
	_detour_t = 0.6 + minf(_stuck_time, 3.0) * 0.3
	step_up(fwd)


## Beyond the Wall: true while they follow a way found for them (Ways), which then has set move_intent.
func _on_my_way(delta: float) -> bool:
	var goal := way_goal if way_goal.is_finite() else nav_goal
	way_goal = Vector3.INF
	if not Ways.has_land() or composed:
		return false
	if move_intent.length_squared() <= 0.01 or move_scale <= 0.0 or push_weight > 0.0 or mount != null:
		if ways and ways.is_busy() and move_scale > 0.0 and push_weight <= 0.0:
			ways.forget()
		return false
	if ways == null:
		ways = Ways.new(self)
	var wish := Vector3(move_intent.x, 0, move_intent.z)
	# Whoever sends them on without saying where to: well ahead, that way.
	if not goal.is_finite() or (not ways.is_busy() and wish.dot(goal - global_position) < 0.0):
		if _ahead == Vector3.INF or wish.normalized().dot((_ahead - global_position).normalized()) < 0.8 or global_position.distance_to(_ahead) < 4.0:
			_ahead = Ways.on_land(global_position, wish.normalized() * 24.0)
		goal = _ahead
	var go := ways.steer(goal, wish, (sprint_speed if wants_sprint else walk_speed), delta)
	if not ways.is_walking():
		return false
	move_intent = go
	if ways.is_indoors() and is_on_wall() and is_on_floor():
		step_up(go.normalized())      # a bench, a broken step: the map has them as walkable
	return true


var _ahead := Vector3.INF


## Climbing a slope too steep to walk.
func is_scrambling() -> bool:
	return ways != null and ways.is_scrambling()


func is_finding_way() -> bool:
	return ways != null and ways.is_busy()


## Ground near p with room to stand. Two people moved to the same spot would be
## wedged into each other and dropped there again and again. INF: no room.
func _free_ground(p: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var col := $CollisionShape3D as CollisionShape3D
	for i in 13:
		var at := p
		if i > 0:
			at += Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6.0) * (1.2 if i <= 6 else 2.4)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 3.0, collision_mask, [get_rid()]))
		if hit.is_empty() or hit.collider is CharacterBody3D or hit.normal.y < 0.7:
			continue
		at = hit.position + Vector3.UP * 0.1
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = col.shape
		q.transform = Transform3D(Basis.IDENTITY, at + col.position + Vector3.UP * 0.05)
		q.collision_mask = collision_mask
		q.exclude = [get_rid()]
		if space.intersect_shape(q, 1).is_empty():
			return at
	return Vector3.INF


const KERB := 0.55         # metres: up to this they step up without breaking stride
const CLIMB := 1.1         # the highest ledge a townsperson clambers onto
const RISE := 1.8          # metres a second going up
const STEP_PACE := 1.6     # and forward meanwhile


## Up onto a ledge (a kerb, a terrace) with ground to stand on behind it: a high
## step, never a jump. Against people, counters and walls nothing happens; they go round.
func step_up(dir: Vector3, highest := CLIMB) -> bool:
	if _next_climb > 0.0 or is_stepping() or not is_on_floor():
		return false
	_next_climb = 0.3
	var space := get_world_3d().direct_space_state
	var top := INF
	for reach: float in [0.7, 1.6]:
		var at := global_position + dir * reach
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * (highest + 0.2), at + Vector3.UP * 0.1, collision_mask, [get_rid()])
		q.hit_from_inside = true
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.collider is CharacterBody3D or hit.normal == Vector3.ZERO:
			return false
		var h: float = hit.position.y - global_position.y
		if h < 0.2 or h > highest or (top != INF and absf(h - top) > 0.4):
			return false
		if top == INF:
			top = h
	_step_top = global_position.y + top + 0.04
	_step_t = top / RISE + 0.7
	return true


func is_stepping() -> bool:
	return _step_top != INF


## How far the ledge still is above their feet, in metres.
func step_left() -> float:
	return maxf(_step_top - global_position.y, 0.0) if is_stepping() else 0.0


func _rise(delta: float) -> void:
	_step_t -= delta
	var left := _step_top - global_position.y
	if left < 0.06:      # as good as up: a moment for the feet to get over the edge
		_step_t = minf(_step_t, 0.18)
	if _step_t <= 0.0 or push_weight > 0.0 or move_intent == Vector3.ZERO or (left < 0.02 and is_on_floor()):
		_step_top = INF
		velocity.y = minf(velocity.y, 0.0)
		return
	# Off gently, slower towards the top, and level until the feet are over the edge.
	velocity.y = move_toward(velocity.y, 0.0 if left <= 0.0 else clampf(left * 10.0, 0.6, RISE), 16.0 * delta)


## Walked against a low step: up it at once, without stopping first.
func _kerb(delta: float) -> void:
	_next_climb -= delta
	_next_kerb -= delta
	if _next_kerb > 0.0 or composed or move_intent.length_squared() < 0.04 or push_weight > 0.0 or not is_on_wall() or not is_on_floor():
		return
	var dir := Vector3(move_intent.x, 0, move_intent.z).normalized()
	if get_wall_normal().dot(dir) < -0.4:
		_next_kerb = 0.3
		if not step_up(dir, KERB):
			_next_climb = 0.0      # leaves the higher look to whoever drives them


const PERSONAL := 0.95     # from the middle of one person to the middle of another, passing by


## Somebody in the way: lean to one side in good time and pass, instead of
## walking into them. Looks a few times a second, and only near the camera.
func _give_way(delta: float) -> void:
	_aside_t -= delta
	if _aside_t > 0.0:
		return
	_aside_t = 0.15 + randf() * 0.05
	_aside = Vector3.ZERO
	if (_lod > 1 and not _glides) or composed or is_stepping() or face_dir.length_squared() > 0.01 or move_intent.length_squared() < 0.04 or not is_calm():
		return
	var dir := Vector3(move_intent.x, 0, move_intent.z).normalized()
	var right := dir.cross(Vector3.UP)
	var near := 2.8
	var off := 0.0
	var facing_me := false
	for n in get_tree().get_nodes_in_group("players"):
		if n == self or not (n is CharacterBody3D):
			continue
		var rel: Vector3 = n.global_position - global_position
		var ahead := rel.dot(dir)
		if ahead < 0.0 or ahead > near or absf(rel.y) > 1.5:
			continue
		var side := rel.dot(right)
		if absf(side) < PERSONAL and (n as Node3D).is_visible_in_tree() \
				and not (nav_goal.is_finite() and n.global_position.distance_to(nav_goal) < PERSONAL):      # or they would circle whoever stands where they are going
			near = ahead
			off = side
			facing_me = (n as CharacterBody3D).velocity.dot(dir) < -0.5
	if near >= 2.8:
		return
	# Two who meet both keep right; round somebody standing, the shorter way.
	var way := 1.0 if facing_me and absf(off) < 0.5 else (-signf(off) if absf(off) > 0.05 else 1.0)
	for turn: float in [way, -way]:
		if _room(right * turn):
			_aside = right * turn * clampf((PERSONAL - off * -turn) / maxf(near, 0.7), 0.25, 1.4)
			return


var _clear_way: Array = []      # out of a doorway: the points to walk to; see DoorWay
var _clear_t := 0.0             # seconds they still keep out of it


## Walk there and wait, whatever else they were about; after `stay` seconds they go on with it.
## An empty way: stay out of the way a little longer.
func make_way(way: Array, stay: float) -> void:
	if not way.is_empty():
		_clear_way = way.duplicate()
		stay += 1.0      # to get there
	_clear_t = maxf(_clear_t, stay)


func is_making_way() -> bool:
	return _clear_t > 0.0


func _make_way(delta: float) -> void:
	_clear_t -= delta
	_aside = Vector3.ZERO
	_detour_t = 0.0
	_stuck_time = 0.0
	_stuck_check_t = 0.0
	_stuck_check_pos = global_position
	move_intent = Vector3.ZERO
	wants_sprint = false
	if not is_calm():
		_clear_t = 0.0
		return
	while not _clear_way.is_empty():
		var to: Vector3 = (_clear_way[0] - global_position) * Vector3(1, 0, 1)
		if to.length() > (0.3 if _clear_way.size() > 1 else 0.15):
			move_intent = to.normalized() * clampf(to.length() * 2.0, 0.35, 1.0)
			return
		_clear_way.remove_at(0)


## A step to that side: nothing in the way, and ground under it.
func _room(side: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.6
	var to := from + side * 1.1
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, collision_mask, [get_rid()])).is_empty() \
		and not space.intersect_ray(PhysicsRayQueryParameters3D.create(to, to + Vector3.DOWN * 1.4, collision_mask, [get_rid()])).is_empty()


func set_safe_zone(value: bool) -> void:
	in_safe_zone = value


## For code that hits things directly (e.g. mobs): goes through the combat
## rules, so the outpost peace, blocks and dodges still apply.
func take_damage(amount: float, source: Node = null, info: Dictionary = {}) -> void:
	Combat.deal_damage(source, self, amount, info)


func is_dead() -> bool:
	return Combat.is_dead(self)

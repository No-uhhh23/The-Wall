extends Adventurer
## The other player's body, as it is seen here (Together). It walks where they walk, a tenth of a second later, and
## strikes when they strike, but it decides nothing: no brain, no feeling for walls, and nothing here can hurt it or
## be hurt by it (Combat.AFAR). Townspeople step round it, doors open for it, and beyond the Wall monsters go for it
## (whether they hurt it is settled in its own game).
##
## The numbers of a state, as sent (look_at_me) and read (moved):
##   [msec, place, position, yaw, velocity, flags, mount id, mount position, mount yaw, aim point, gate they came by, share of health]

const SCENE := preload("res://scenes/characters/adventurer.tscn")
const FriendMount := preload("res://scripts/net/friend_mount.gd")
const GATE := 10
const LATE := 110.0          # msec behind them, so that there is always a next step to walk to
const AHEAD := 0.2           # s they go on at the same pace when nothing comes
const JUMP := 6.0            # m between two states: travel, not a step
const NAME_FULL := 60.0      # m: their name shows much further than a townsperson's
const NAME_GONE := 90.0
const BESIDE := 15.0         # m: nearer than this you see them; further off the compass and the map show where they are

const FLOOR := 1
const SWIMS := 2
const ARMED := 4
const GUARD := 8
const DRAWS := 16
const READY := 32
const DEAD := 64
const RIDES := 128
const FLIES := 256
const CLIMBS := 512
const HIDDEN := 1024
const DOWN := 2048
const HELPS := 4096
const UNSEEN := 8192

var _states: Array = []      # the last few, oldest first, checked
var _behind := INF           # msec between their clock and this one, at its quickest
var _wear := {}
var _fighter_: Combatant
var _animal: FriendMount
var _whole := false          # built and dressed
var life := 1.0              # share of their health
var _knees := ""             # the pose they are down on their knees in
var _tag: Label3D
var _roll := Vector3.ZERO
var _roll_t := 0.0


# ------------------------------------------------------------------ what is sent

static func look_at_me(me: Adventurer, scene: Node, place: int) -> Array:
	var c := Combat.combatant_of(me)
	var flags := 0
	if me.is_on_floor() or me.has_meta(&"planted"):
		flags |= FLOOR
	if me.swimming:
		flags |= SWIMS
	if me.is_dead():
		flags |= DEAD
	if not me.visible or (me.look and not me.look.visible):
		flags |= HIDDEN
	if c and c.state == Combatant.State.YIELD and c.begging:
		flags |= DOWN if me.has_meta(Combat.DOWN) else HELPS
	if me.has_meta(Combat.DOWN) or not me.is_in_group("players"):
		flags |= UNSEEN
	var aim: Variant = null
	if c and not c.arms_away():
		flags |= ARMED
		flags |= GUARD if c.want_block else 0
		flags |= DRAWS if c.state == Combatant.State.DRAW else 0
		flags |= READY if c.state == Combatant.State.READY else 0
		if c.uses_aim() and c.aim_point.is_finite():
			aim = c.aim_point
	var out := [Time.get_ticks_msec(), place, me.global_position, me.rotation.y, me.velocity, flags, "", Vector3.ZERO, 0.0, aim, ""]
	var m := scene.get_node_or_null("Mount") as Mount
	out.append(c.health.ratio() if c else 1.0)
	if m and m.is_inside_tree():
		out[6] = String(m.info.get("id", ""))
		out[7] = m.global_position
		out[8] = m.global_rotation.y
		if m.rider == me:
			out[5] |= RIDES | (FLIES if m.flying else 0) | (CLIMBS if m.climbing else 0)
	if place == 2:
		out[GATE] = String(scene.get("spawn_name"))
	return out


## [combat state, heavy, way of the roll, aim point]
static func deed_of(c: Combatant, what: int) -> Array:
	return [what, c._move.get("heavy", false) == true, c._dodge_vel, c.aim_point if c.aim_point.is_finite() else null]


static func worn_by(me: Adventurer) -> Dictionary:
	var kit := Equipment.of(me)
	var on := {}
	if not kit.is_lent():
		on = kit.get_all()
	var riding := me.mount as Mount
	return {"items": on, "ready": kit._ready_ids.duplicate(),
		"walk": snappedf(float(riding._saved.get("walk", 5.0)) if riding else me.walk_speed, 0.1),
		"run": snappedf(float(riding._saved.get("sprint", 9.0)) if riding else me.sprint_speed, 0.1)}


# ------------------------------------------------------------------ the body

static func make(scene: Node, who: Dictionary, worn: Dictionary) -> Adventurer:
	var a: Node = SCENE.instantiate()
	a.set_script(load("res://scripts/net/traveller.gd"))
	a.name = "Traveller"
	a.display_name = who.name
	a.class_id = who.class_id
	a.sex = who.sex
	a.face = PlayerChoice.variant()
	a.set_meta(&"age", 0.0)
	a.set_meta("features", who.features)
	a.set_meta(Combat.DOWN, true)
	a.set_meta(Combat.AFAR, true)
	a._wear = worn
	a.built_in_steps = true
	a.visible = false
	a.process_mode = Node.PROCESS_MODE_DISABLED
	a.position = Vector3(0, -2000, 0)
	scene.add_child(a)
	a._build()
	return a


func _ready() -> void:
	super()
	collision_layer = 0
	collision_mask = 0
	if class_id == "apothecary":
		look.is_lily = true
	NameTags._tags.erase(_name_label)      # its own rules: see _show_name
	_name_label.visible = false
	remove_from_group("damageable")        # no lock-on, no blow finds them
	add_to_group("friends")
	var brain := get_node_or_null("NpcCombatBrain")
	if brain:
		remove_child(brain)
		brain.queue_free()
	_fighter_ = Combat.combatant_of(self)
	_fighter_.health.regen_per_second = 0.0
	_tag = Label3D.new()
	_tag.text = display_name
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.font = _name_label.font
	_tag.font_size = 64
	_tag.outline_size = 18
	_tag.pixel_size = NameTags.TEXT_SIZE
	_tag.no_depth_test = false
	add_child(_tag)


## Out of sight, a piece a frame, like whoever stands behind a counter (OutpostMerchants._put_up).
func _build() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await look.build_in_steps()
	if not is_inside_tree():
		return
	_whole = true
	wear(_wear)
	for i in 6:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	process_mode = Node.PROCESS_MODE_INHERIT
	set_meta("compass_kind", "friend")
	set_meta("compass_label", display_name)


## Taken out of the world. The animal goes with them.
func leave() -> void:
	if is_instance_valid(_animal):
		if _animal.is_ridden():
			_animal.dismount(false)
		_animal.queue_free()
	queue_free()


func wear(worn: Dictionary) -> void:
	_wear = worn
	if not _whole:
		return
	if worn.get("walk") is float and worn.get("run") is float:
		var walk := clampf(worn.walk, 1.0, 20.0)
		var run := clampf(worn.run, 1.0, 30.0)
		if mount:
			mount.keep_foot_speeds(walk, run)
		else:
			walk_speed = walk
			sprint_speed = run
	var items: Dictionary = worn.items if worn.get("items") is Dictionary else {}
	var kit := Equipment.of(self)
	for slot: String in Equipment.SLOTS:
		var id := String(items[slot]) if items.get(slot) is String or items.get(slot) is StringName else ""
		if id != "" and not ItemCatalog.has_item(id):      # a thing this version of the game doesn't know
			id = ""
		if kit.get_item_id(slot) == id:
			continue
		if id == "":
			kit.unequip(slot)
		else:
			kit.equip(id)
	var waiting: Array = worn.ready if worn.get("ready") is Array else []
	kit.set_ready_weapons(waiting.filter(func(i: Variant) -> bool: return (i is String or i is StringName) and ItemCatalog.has_item(i)))


# ------------------------------------------------------------------ what comes in

static func _sound(s: Array) -> bool:
	return s.size() == 12 and s[11] is float and is_finite(s[11]) and s[0] is int and s[2] is Vector3 and s[2].is_finite() and s[3] is float and is_finite(s[3]) \
		and s[4] is Vector3 and s[4].is_finite() and s[5] is int and s[6] is String and s[7] is Vector3 and s[7].is_finite() \
		and s[8] is float and is_finite(s[8]) and (s[9] == null or (s[9] is Vector3 and s[9].is_finite()))


func moved(s: Array) -> void:
	if not _sound(s) or (not _states.is_empty() and s[0] <= _states[-1][0]):
		return
	var gap := float(Time.get_ticks_msec() - int(s[0]))
	_behind = minf(gap, _behind + 0.5)      # a slow packet doesn't count; a drifting clock does
	if not _states.is_empty() and (_states[-1][2] as Vector3).distance_to(s[2]) > JUMP:
		_states.clear()
	_states.append(s)
	if _states.size() > 24:
		_states.pop_front()


func deed(d: Array) -> void:
	if not _whole or d.size() != 4 or not d[0] is int or not d[2] is Vector3 or not d[2].is_finite() or _fighter_ == null or is_dead():
		return
	_fighter_.stamina = _fighter_.max_stamina
	_fighter_.mana = _fighter_.max_mana
	_fighter_.aim_point = d[3] if d[3] is Vector3 and d[3].is_finite() else Vector3.INF
	if d[0] == Combatant.State.DODGE:
		_fighter_.want_dodge = true
		_roll = (d[2] as Vector3).normalized()
		_roll_t = 0.25
	elif d[1] == true:
		_fighter_.want_heavy = true
	else:
		_fighter_.want_light = true


# ------------------------------------------------------------------ every tick

func _physics_process(delta: float) -> void:
	if _states.is_empty():
		return
	var now := Time.get_ticks_msec() - _behind - LATE
	while _states.size() > 2 and float(_states[1][0]) <= now:
		_states.pop_front()
	var a: Array = _states[0]
	var b: Array = _states[1] if _states.size() > 1 else a
	var at: Vector3 = a[2]
	var yaw: float = a[3]
	var v: Vector3 = a[4]
	var span := float(b[0] - a[0])
	if span > 0.0 and now < float(b[0]):
		var f := clampf((now - float(a[0])) / span, 0.0, 1.0)
		at = at.lerp(b[2], f)
		yaw = lerp_angle(yaw, b[3], f)
		v = v.lerp(b[4], f)
	else:      # nothing newer: a little further the same way, then they stand
		var more := maxf(now - float(b[0]), 0.0) / 1000.0
		at = (b[2] as Vector3) + (b[4] as Vector3) * Vector3(1, 0, 1) * minf(more, AHEAD)
		yaw = b[3]
		v = b[4] if more < AHEAD * 2.0 else Vector3.ZERO
	var flags: int = b[5]
	var jumped := visible and global_position.distance_to(at) > JUMP
	global_position = at
	rotation.y = yaw
	velocity = v
	move_intent = Vector3(v.x, 0, v.z).normalized() if Vector2(v.x, v.z).length() > 0.3 else Vector3.ZERO
	if _roll_t > 0.0:
		_roll_t -= delta
		move_intent = _roll
	swimming = flags & SWIMS != 0
	if flags & (FLOOR | SWIMS):
		set_meta(&"planted", true)      # feet on the ground, though nothing here says so (CharacterLook, PoseDriver)
	elif has_meta(&"planted"):
		remove_meta(&"planted")
	in_safe_zone = flags & ARMED == 0
	life = clampf(b[11], 0.0, 1.0)
	if flags & (UNSEEN | DEAD | HIDDEN) or b[1] != 2:      # no monster goes for them now
		set_meta(Combat.DOWN, true)
	elif has_meta(Combat.DOWN):
		remove_meta(Combat.DOWN)
	_fight(flags, b[9])
	_ride(b, flags)
	if jumped or not visible:
		reset_physics_interpolation()
		if look:
			look.placed()
	visible = flags & HIDDEN == 0


func _fight(flags: int, aim: Variant) -> void:
	if _fighter_ == null:
		return
	_fighter_.want_block = flags & GUARD != 0
	_fighter_.hold_attack = flags & DRAWS != 0
	_fighter_.hold_ready = flags & READY != 0
	if not _fighter_.hold_ready:
		_fighter_.ready_spent = false
	if aim is Vector3:
		_fighter_.aim_point = aim
	var dead := flags & DEAD != 0
	var knees := "" if dead else ("downed" if flags & DOWN else ("helps" if flags & HELPS else ""))
	if knees != _knees and _whole:
		_knees = knees
		_fighter_.kneel(knees != "", knees if knees != "" else "yield")
	if dead == is_dead():
		return
	# Only the picture of it: no pack is lost and nobody is told (Combat.on_death), that happened in their own game.
	_fighter_.health.dead = dead
	if dead:
		_fighter_._set_state(Combatant.State.DEAD)
		_fighter_._set_pose(CombatMoves.pose("fallen"), 9.0)
	else:
		_fighter_._on_revived()


## On their knees, and waiting for a hand.
func is_down() -> bool:
	return _knees == "downed"


func _ride(s: Array, flags: int) -> void:
	if is_instance_valid(_animal) and _animal.info.id != s[6]:
		if _animal.is_ridden():
			_animal.dismount(false)
		_animal.queue_free()
		_animal = null
	if s[6] == "" or MountCatalog.get_mount(s[6]).is_empty():
		return
	if not is_instance_valid(_animal):
		_animal = FriendMount.make(get_parent(), s[6], s[7], s[8])
	_animal.stands(s[7], s[8])
	var up := flags & RIDES != 0
	if up and not _animal.is_ridden():
		_animal.ride(self)
	elif not up and _animal.is_ridden():
		_animal.dismount()
	_animal.flying = flags & FLIES != 0
	_animal.climbing = flags & CLIMBS != 0


# ------------------------------------------------------------------ their name

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _tag == null or look == null:
		return
	var d := cam.global_position.distance_to(global_position)
	var off := d > BESIDE * (0.8 if is_in_group("compass_markers") else 1.0)
	if off != is_in_group("compass_markers"):
		if off:
			add_to_group("compass_markers")
		else:
			remove_from_group("compass_markers")
	var a := clampf((NAME_GONE - d) / (NAME_GONE - NAME_FULL), 0.0, 1.0)
	_tag.visible = a > 0.01
	if not _tag.visible:
		return
	_tag.modulate.a = a
	_tag.outline_modulate.a = a
	_tag.scale = Vector3.ONE * clampf(d / NAME_NEAR, 0.4, 6.0)      # the same size on the screen from 6 m to 36
	_tag.position.y = 2.15 * look.tall + look.saddle_lift() + 0.02 * minf(d, 40.0)


func size_name(_seen_from: float) -> void:
	pass

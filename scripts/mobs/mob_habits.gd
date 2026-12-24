class_name MobHabits
extends Node
## What an animal of the round land does when nobody fights it: keeps with its
## family, goes down to drink in the morning and evening while one keeps watch, runs from you, lies
## hidden, sits on a ledge, dives under. A child of its Mob. While one of these
## has hold of it, it is the monster's `brain` and steers it; otherwise the
## monster thinks for itself. RimLife hands them out.

const Ways := preload("res://scripts/world/ways.gd")

enum Mode { CALM, FLEE, LOOK, HIDDEN, PERCHED, DIVED, SAIL, FLOATS, DRINKS, VIGIL }

const TICK := 0.3
const HIDE_DEEP := {"snow": 0.56, "sand": 0.72, "shore": 0.34}
const DUST := {"snow": Color(0.86, 0.90, 0.96), "sand": Color(0.72, 0.42, 0.26), "shore": Color(0.45, 0.55, 0.55)}

var mob: Mob
var gen: BeyondWorldGen
var mode := Mode.CALM
var leader: Mob                  # null: it leads
var kin: Array = []              # everybody of its family, itself too
var slot := Vector3.ZERO         # where it keeps, seen from the leader
var origin := Vector3.ZERO
var young := false
var shy := false
var lurk := ""                   # "snow", "sand" or "shore"
var perch := false
var vigil := false               # a false lamp: stands at the water like a harbour light
var swims := false
var sail_at := -55.0             # rays: metres outside the brink
var sail_y := 0.0
var sail_way := 1.0

var _t := 0.0
var _mode_t := 0.0
var _way := Vector3.ZERO
var _who: Node3D
var _near := 9999.0             # how far off that one is
var _look := Vector3.ZERO        # drinking: toward the water; keeping watch: away from it
var _dry := 0.0                  # seconds until the herd is thirsty again
var _pasture_t := 0.0
var _shore := Vector3.INF
var _shore_asked := false
var _sat := 0.0
var _pool := Vector3.INF         # otters: deep water near their bank
var _drift := randf() * TAU
var nest := Vector3.INF          # the ledge of its own where a bird sits, or it sits on the ground


func _ready() -> void:
	mob = get_parent()
	_t = randf() * TICK
	_pasture_t = randf_range(6.0, 25.0)
	if mob.rig == null:      # added before its creature came into the world: that one has no body yet
		await mob.ready
	if lurk != "":
		_hide()
	elif perch:
		_enter(Mode.PERCHED)
	elif mode == Mode.SAIL:
		_enter(Mode.SAIL)
	elif vigil:
		origin = mob.home
		_enter(Mode.VIGIL)
	elif swims and _find_pool() and not young and randf() < 0.7:
		_float()


func bonus_loot(_rng: RandomNumberGenerator) -> Array:
	return []


func _physics_process(delta: float) -> void:
	if mob.state == Mob.State.DEAD:
		mob.brain = null
		mob.rig.perched = 0.0
		mob.rig.set_sink(0.0)
		set_physics_process(false)
		return
	_mode_t += delta
	if swims:
		mob.rig.afloat = move_toward(mob.rig.afloat, 1.0 if mode == Mode.FLOATS else 0.0, delta * 1.4)
		if mode == Mode.FLOATS:      # carried by the water, round and round a little
			_drift += delta * 0.16
			var at := _pool + slot * 0.35 + Vector3(cos(_drift), 0.0, sin(_drift)) * 2.4
			mob.global_position = Vector3(at.x, gen.SEA_LEVEL - 0.10 + 0.04 * sin(_mode_t * 1.1 + _drift), at.z)
			mob.rotation.y += delta * 0.10
			mob.velocity = Vector3.ZERO
	if perch:
		_sat = move_toward(_sat, 1.0 if mode == Mode.PERCHED and _down() < 1.0 else 0.0, delta * 2.2)
		mob.rig.perched = _sat
	if lurk != "" and mode != Mode.HIDDEN and mob.rig._sink > 0.0:
		mob.rig.set_sink(maxf(mob.rig._sink - delta * 3.4, 0.0))
	_t -= delta
	if _t <= 0.0:
		_t = TICK
		_tick()


func _tick() -> void:
	_who = null
	var near := 9999.0
	for h: Node3D in mob._hostiles():
		var d := h.global_position.distance_to(mob.global_position)
		if d < near and mob._valid_target(h):
			near = d
			_who = h
	_near = near
	var sees := float(mob.def.get("aggro", 12.0)) * Mob.sight_scale
	var hurt := mob._hurt_t < 0.7
	if hurt and mode != Mode.DIVED:
		for k in kin:
			if is_instance_valid(k) and k != mob and not k.is_dead():
				k.get_node("Habits").alarm(_who)
	match mode:
		Mode.CALM:
			if (shy or young) and (hurt or near < sees):
				_run()
			elif lurk != "" and near > 38.0 and mob.state == Mob.State.IDLE and Mob._flat(mob.global_position - mob.home).length() < 6.0:
				_hide()
			elif vigil and near > 70.0 and mob.state in [Mob.State.IDLE, Mob.State.WANDER]:
				_enter(Mode.VIGIL)
			elif perch and near > sees * 2.4 and mob.state in [Mob.State.IDLE, Mob.State.WANDER] and _mode_t > 8.0:
				_enter(Mode.PERCHED)
			else:
				_keep_together()
			mob.rig.graze_goal = 1.0 if _grazes(near, sees) else 0.0
		Mode.FLEE:
			if _who == null or near > sees * 2.6 or _mode_t > 12.0:
				_enter(Mode.LOOK)
			elif swims and gen.height_at(mob.global_position.x, mob.global_position.z) < -0.55:
				_enter(Mode.DIVED)
			else:
				_way = _away()
				if _way == Vector3.ZERO and near < 3.0:      # nowhere left: it turns and bites
					_enter(Mode.CALM)
					shy = false
					mob.target = _who
					mob._set_state(Mob.State.CHASE)
		Mode.LOOK:
			if _who and near < sees * 1.5:
				_run()
			elif _mode_t > 3.0:
				_enter(Mode.CALM)
		Mode.DRINKS:
			if hurt or near < sees * 1.15:
				alarm(_who)
				for k in kin:
					if is_instance_valid(k) and k != mob and not k.is_dead():
						k.get_node("Habits").alarm(_who)
			elif _mode_t > 75.0:
				_enter(Mode.CALM)
			else:      # now and then a head comes up
				mob.rig.graze_goal = 1.0 if leader and mob.velocity.length() < 0.3 and sin(_mode_t * 0.45 + slot.x) > -0.75 else 0.0
		Mode.VIGIL:
			if hurt or near < sees * 0.85:
				_enter(Mode.CALM)
				if _who:
					mob.startle_at(_who, 0.6)
		Mode.HIDDEN:
			if hurt or near < minf(sees * 0.72, 9.5):
				_spring()
		Mode.PERCHED:
			if hurt or near < sees * 1.15:
				alarm(_who)
				for k in kin:
					if is_instance_valid(k) and k != mob and not k.is_dead():
						k.get_node("Habits").alarm(_who)
		Mode.FLOATS:
			if hurt or near < sees:
				for k in kin:
					if is_instance_valid(k) and k != mob and not k.is_dead():
						k.get_node("Habits").alarm(_who)
				_enter(Mode.DIVED)
		Mode.DIVED:
			if near > 26.0 and _mode_t > 6.0 and _pool != Vector3.INF:
				_float()
			elif near > 34.0 and _mode_t > 6.0:
				mob.global_position = Vector3(origin.x, gen.height_at(origin.x, origin.z) + 0.2, origin.z)
				_enter(Mode.CALM)


## One of the family has been hurt, or has seen something.
func alarm(who: Node3D) -> void:
	if mob.is_dead():
		return
	match mode:
		Mode.PERCHED:
			_enter(Mode.CALM)
			mob.velocity = Vector3(randf_range(-2.0, 2.0), randf_range(4.0, 6.5), randf_range(-2.0, 2.0))
			mob.rig.play(&"alert", 0.1, 0.06, 0.3, 0.2)
		Mode.HIDDEN:
			_spring()
		Mode.FLOATS:
			_enter(Mode.DIVED)
		Mode.CALM, Mode.LOOK, Mode.DRINKS:
			if mode == Mode.DRINKS:
				_enter(Mode.CALM)
			if shy or young:
				_who = who
				_run()
			elif who and mob.state in [Mob.State.IDLE, Mob.State.WANDER] and mob._valid_target(who):
				mob.march = Vector3.INF
				mob.startle_at(who, randf_range(0.5, 1.0))


func _run() -> void:
	if _who == null:
		return
	_enter(Mode.FLEE)
	_way = _away()


## The best way off: straight from whoever comes, or round what is in the way.
## Young ones run for the far side of whoever leads.
func _away() -> Vector3:
	var at := mob.global_position
	if _who == null:
		return _way
	var off := Mob._flat(at - _who.global_position).normalized()
	if young and leader and is_instance_valid(leader) and not leader.is_dead() and not shy:
		var behind := Mob._flat(leader.global_position + Mob._flat(leader.global_position - _who.global_position).normalized() * 6.0 - at)
		return behind.normalized() if behind.length() > 1.5 else Vector3.ZERO
	var first := Vector3.ZERO
	var water := Vector3.ZERO
	var deepest := 0.3
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3]:
		var w := off.rotated(Vector3.UP, a)
		var p := at + w * 8.0
		if gen == null:
			return w
		var h := gen.height_at(p.x, p.z)
		if h < (-4.0 if swims else 0.2) or absf(h - at.y) > 5.5 or not gen.on_land(p.x, p.z, 25.0):
			continue
		if not swims:
			return w
		# a swimmer makes for the water, even slantwise past you
		var far_h := gen.height_at((at + w * 22.0).x, (at + w * 22.0).z)
		if absf(a) < 1.7 and minf(h, far_h) < deepest:
			deepest = minf(h, far_h)
			water = w
		if first == Vector3.ZERO:
			first = w
	return water if water != Vector3.ZERO else first


func _enter(m: Mode) -> void:
	if mode == Mode.DIVED and m != Mode.DIVED:
		mob.rig.visible = true
		mob.rig.spawn_in()
		mob.collision_layer = 1
		mob.add_to_group("damageable")
	mode = m
	_mode_t = 0.0
	var holds := m != Mode.CALM
	mob.brain = self if holds else null
	mob.ai_enabled = not holds
	if holds:
		mob.rig.graze_goal = 0.0
		mob.march = Vector3.INF
		mob._attack = {}
		mob.target = null
		mob._set_state(Mob.State.IDLE)
	match m:
		Mode.PERCHED:
			var a := randf() * TAU
			origin = nest if nest != Vector3.INF else mob.home + Vector3(cos(a), 0, sin(a)) * randf_range(0.5, 4.0)
		Mode.DIVED:
			MobFx.dust(mob._fx_root(), mob.global_position + Vector3.UP * 0.6, Color(0.75, 0.86, 0.90), 1.0, 14)
			mob.rig.visible = false
			mob.collision_layer = 0
			mob.remove_from_group("damageable")
			if mob._plate:
				mob._plate.visible = false


## Lies on its back in the lake, the moon on its chest.
func _float() -> void:
	mob.global_position = Vector3(_pool.x, gen.SEA_LEVEL, _pool.z) + slot * 0.35
	mob.home = mob.global_position
	_enter(Mode.FLOATS)


## Deep water within reach of where it lives.
func _find_pool() -> bool:
	for r: float in [10.0, 18.0, 28.0, 40.0]:
		for i in 10:
			var a := TAU * i / 10.0 + r
			var p := origin + Vector3(cos(a), 0, sin(a)) * r
			if gen.height_at(p.x, p.z) < -1.2 and gen.on_land(p.x, p.z, 25.0):
				_pool = Vector3(p.x, 0.0, p.z)
				return true
	return false


func _hide() -> void:
	_enter(Mode.HIDDEN)
	mob.rig.set_sink(float(HIDE_DEEP[lurk]))
	mob.rig.graze_goal = 0.0


## Breaks cover: snow or sand flies, and it knows whom it is after.
func _spring() -> void:
	var who := _who
	_enter(Mode.CALM)
	MobFx.dust(mob._fx_root(), mob.global_position, DUST[lurk], mob.collision_size().x * 2.2, 26)
	if who:
		mob.startle_at(who, 0.5)
		mob.velocity += Mob._flat(who.global_position - mob.global_position).normalized() * 3.0


## Called by the monster in place of its own thinking.
func steer(delta: float) -> Vector3:
	match mode:
		Mode.FLEE:
			return _way * float(mob.def.get("run", 6.0))
		Mode.LOOK:
			if _who and is_instance_valid(_who):
				mob._face(_who.global_position, delta, 4.0)
		Mode.DRINKS:
			var there := Mob._flat(origin - mob.global_position)
			if there.length() > 0.3 and _mode_t < 40.0:
				return there.normalized() * float(mob.def.get("walk", 2.0)) * clampf(there.length(), 0.35, 1.0)
			var at := _look
			if leader == null:      # the one that keeps watch looks about
				at = at.rotated(Vector3.UP, 0.9 * sin(_mode_t * 0.35))
			mob._face(mob.global_position + at * 5.0, delta, 1.6)
		Mode.VIGIL:
			var walk := float(mob.def.get("walk", 1.3))
			if _who and is_instance_valid(_who) and _near < 38.0:      # it has you: slowly, light first
				return Mob._flat(_who.global_position - mob.global_position).normalized() * walk * 0.8
			var back := Mob._flat(origin - mob.global_position)
			if back.length() > 1.5 and _near > 55.0:
				return back.normalized() * walk
			mob._face(mob.global_position + _look.rotated(Vector3.UP, 0.35 * sin(_mode_t * 0.5 + slot.x)) * 5.0, delta, 0.7)
		Mode.PERCHED:
			var to := Mob._flat(origin - mob.global_position)
			var down := _down()
			if nest != Vector3.INF and to.length() <= 0.6 and absf(down) < 1.5:      # settles into the middle of it
				return (to * 3.0).limit_length(1.0) + Vector3.UP * (clampf(-down * 3.0, -3.0, 3.0) + 0.0001)
			if to.length() > 0.6 and down > 0.4:
				return to.limit_length(4.0) + Vector3.DOWN * clampf(down - 1.0, -1.0, 2.5)
			return Vector3(0.0, clampf(-down * 3.0, -3.0, 3.0) + 0.0001, 0.0)
		Mode.SAIL:
			return _sail()
	return Vector3.ZERO


## How far a bird's feet are above the ground.
func _down() -> float:
	return mob.global_position.y - (nest.y if nest != Vector3.INF and mode == Mode.PERCHED else mob._ground_y(mob.global_position)) - 0.24 * float(mob.def.get("size", 1.0))


## A ray follows the brink from outside, over the cloud.
var _heading := Vector3.ZERO

func _sail() -> Vector3:
	var p := mob.global_position
	var here := gen.rim.inside_by(p.x, p.z)
	var g := Vector3(gen.rim.inside_by(p.x + 60.0, p.z) - gen.rim.inside_by(p.x - 60.0, p.z), 0.0,
		gen.rim.inside_by(p.x, p.z + 60.0) - gen.rim.inside_by(p.x, p.z - 60.0))
	if g.length_squared() < 0.01:
		return -mob.global_transform.basis.z * 3.0
	g = g.normalized()
	var way := g.cross(Vector3.UP) * sail_way + g * clampf((sail_at - here) / 30.0, -0.9, 0.9)
	# something this broad turns in wide arcs, and cuts across the small coves
	if _heading == Vector3.ZERO:
		_heading = way.normalized()
	var turn := _heading.signed_angle_to(way.normalized(), Vector3.UP)
	_heading = _heading.rotated(Vector3.UP, clampf(turn, -0.16, 0.16) * get_physics_process_delta_time())
	way = _heading * float(mob.def.get("walk", 3.0)) * 1.5
	way.y = clampf((sail_y + 2.2 * sin(_mode_t * 0.23 + slot.x) - p.y) * 0.4, -1.4, 1.4) + 0.0001
	return way


# --- The herd --------------------------------------------------------------

func _keep_together() -> void:
	if leader and is_instance_valid(leader) and not leader.is_dead():
		mob.home = leader.global_position + slot
		var off := Mob._flat(mob.home - mob.global_position).length()
		mob.march = mob.home if off > (4.0 if young else 7.0) else Vector3.INF
		return
	if leader and kin.size() > 1:      # the oldest one left leads now
		for k in kin:
			if is_instance_valid(k) and not k.is_dead() and not k.get_node("Habits").young:
				leader = null if k == mob else k
				return
		leader = null
	if kin.size() < 2 or gen == null or mob.flying or mob.state not in [Mob.State.IDLE, Mob.State.WANDER]:
		return
	_dry -= TICK
	if _dry <= 0.0 and _shore != Vector3.INF and thirsty() and Mob._flat(_shore - mob.global_position).length() < 12.0:
		_line_up()
		return
	_pasture_t -= TICK
	if _pasture_t > 0.0:
		return
	_pasture_t = randf_range(24.0, 48.0)
	var goal := Vector3.INF
	if thirsty():
		if not _shore_asked:
			_shore_asked = true
			_shore = RimLife.shore_near(gen, origin, 150.0)
		goal = _shore
	for i in 5:
		if goal != Vector3.INF:
			break
		var a := randf() * TAU
		var p := origin + Vector3(cos(a), 0, sin(a)) * randf_range(15.0, 48.0)
		if (not Ways.has_land() or Ways.clear_walk(mob.global_position, p)) and gen.height_at(p.x, p.z) > 0.6:
			goal = p
	if goal != Vector3.INF:
		mob.home = goal
		mob._wander_to = goal
		mob._set_state(Mob.State.WANDER)
		mob._state_t = 60.0


## The herd has come to the water: side by side along it, heads down, and who leads keeps watch behind them.
func _line_up() -> void:
	_dry = 240.0
	if mob.rig.plan != "quadruped":
		return
	var wide := mob.collision_size().x
	var at := _shore
	var n := 0
	var edge := RimLife.waterline(gen, _shore)
	if edge.is_empty():
		return
	var along: Vector3 = (edge[1] as Vector3).cross(Vector3.UP)
	for k: Mob in kin:
		if not is_instance_valid(k) or k.is_dead() or k.state not in [Mob.State.IDLE, Mob.State.WANDER]:
			continue
		var h: MobHabits = k.get_node("Habits")
		if k == mob:
			h.origin = edge[0] - edge[1] * (wide * 2.0 + 4.0)
			h._look = -edge[1]
		else:
			var here := []
			while here.is_empty() and n < 12:      # not where the shore turns away
				n += 1
				here = RimLife.waterline(gen, at + along * ceilf(n * 0.5) * (1.0 if n % 2 else -1.0) * (wide * 1.7 + 2.4), edge[1])
			if here.is_empty():
				continue
			h.origin = here[0] - edge[1] * (Mob._flat(k.rig.mouth.global_position - k.global_position).length() * 0.9 - 1.2 * float(k.def.get("size", 1.0)) if k.rig.mouth else 0.8)      # its forefeet in the water
			h._look = edge[1]
		h._enter(Mode.DRINKS)


## Herds go to the water at sunrise and before dark.
static func thirsty() -> bool:
	var h := WorldTime.hour()
	return (h > 5.0 and h < 9.0) or (h > 16.5 and h < 20.5)


func _grazes(near: float, sees: float) -> bool:
	return mob.state == Mob.State.IDLE and near > sees * 1.6 and mob.rig.plan == "quadruped" \
		and mob.def.get("temperament", "") != "aggressive" and sin(Time.get_ticks_msec() * 0.0004 + float(mob.get_instance_id() % 19)) > -0.2

extends Mob
## A monster that the other player's game leads (SharedMobs). It stands where it stands there, a moment later, and strikes
## when it strikes there; but whether a blow of it lands on YOU is decided here, by what you see, so that a roll or a parry
## counts when you made it. Your blows go over to its own game, which keeps its health and its mind.
##
## It has the level that this place has for you, so each fights it at their own strength; health goes over the wire as a share.
## When the other leaves, it stays and thinks for itself from then on (take_over).

const LATE := 150.0          # msec behind the truth
const LEAP := 7.0            # m between two states: it was moved, not walking
const MINE_FOR := 350        # msec until your own blow has come back in its health

const ENGAGED := 8
const BURROWED := 16
const RAGING := 32
const WARDED := 64
const EASE := 128
const GRAZE := 256
const PERCHED := 512
const AFLOAT := 1024
const SUNK := 2048
const STAGE := 4096          # and the two bits above it

var net: Node                # SharedMobs
var id := 0
var told := {}               # what was said about it when it came (SharedMobs.describe)
var _line: Array = []        # [msec there, position, yaw, bits, share of health, whom it is after]
var _acts: Array = []        # [msec there, what, more]
var _since := 0              # msec there when its blow began
var _mine: Array = []        # [msec, health] your blows not yet answered
var _hush := false
var _blinked := false


static func make(about: Dictionary, by: Node) -> Mob:
	var m: Mob = load("res://scripts/net/friend_mob.gd").new()
	m.net = by
	m.told = about
	m.id = about.id
	m.afar = true
	m.ai_enabled = false
	m.mob_id = StringName(about.kind)
	m.level = maxi(about.level, 1)
	m.elite = about.elite
	m.title = about.title
	m.growth = about.growth
	m.stay_put = about.stay
	m.lookout = about.lookout
	m.post_yaw = about.post_yaw
	m.position = about.at
	m.rotation.y = about.yaw
	m.home = about.home
	return m


func _become() -> void:
	super()
	if told.size is float:      # as big and of the same colour as there
		def["size"] = told.size
	if told.colors is Dictionary and not told.colors.is_empty():
		def["colors"] = told.colors
	health = max_health * float(told.share)


func _ready() -> void:
	super()
	if elite == "warded" and not told.ward and _ward_mesh:
		_ward_mesh.visible = false
	if fight and int(told.stage) > 1:
		fight.stage = clampi(told.stage, 1, fight.stage_count())
	if told.fresh:
		rig.spawn_in()


## The other has gone, or handed it over: from here on it is this game's own.
func take_over() -> void:
	if not afar:
		return
	afar = false
	ai_enabled = true
	_line.clear()
	_acts.clear()
	_mine.clear()
	velocity = Vector3.ZERO
	if _burrowed:
		_come_up()
	_attack = {}
	if state == State.DEAD or not is_inside_tree():
		return
	rig.perched = 0.0
	rig.afloat = 0.0
	rig.set_sink(0.0)
	if state != State.IDLE and state != State.WANDER:
		target = net.me()
		_set_state(State.CHASE if _valid_target(target) else State.RETURN)
	else:
		target = null
		_set_state(State.IDLE)
		_state_t = 1.0


# ------------------------------------------------------------------ what comes in

func moved(s: Array) -> void:
	if not _line.is_empty() and s[0] <= _line[-1][0]:
		return
	_line.append(s)
	if _line.size() > 40:
		_line.pop_front()


func does(at: int, what: String, more: Variant) -> void:
	_acts.append([at, what, more])


func _physics_process(delta: float) -> void:
	if not afar:
		super(delta)
		return
	_state_t -= delta
	_hurt_t += delta
	if not _hazards.is_empty():
		_update_hazards(delta)
	if state == State.DEAD:
		_physics_dead(delta)
		return
	if poses:
		_rest_or_wake()
	var now: float = net.there() - LATE
	while _line.size() > 1 and float(_line[1][0]) <= now:
		_line.pop_front()
	while not _acts.is_empty() and float(_acts[0][0]) <= now:
		var act: Array = _acts.pop_front()
		if act[1] == "die":
			_falls(act[2])
			return
		elif now - float(act[0]) < 1500.0:      # held up for longer (a pause): that blow is over
			_strikes(act)
	if _line.is_empty():
		return
	var a: Array = _line[0]
	_hear(a)
	if state == State.ATTACK and not _attack.is_empty():
		_update_attack(delta)
	_stand(a, _line[1] if _line.size() > 1 else a, now, delta)
	if state in [State.CHASE, State.ATTACK, State.STAGGER] and not flying and Combat.is_local_player(target):
		_shoulder_out(delta)
	_update_plate(delta)


func _stand(a: Array, b: Array, now: float, delta: float) -> void:
	var span := float(b[0] - a[0])
	var f := clampf((now - float(a[0])) / span, 0.0, 1.0) if span > 0.0 else 0.0
	var way: Vector3 = b[1] - a[1]
	if way.length() > LEAP:
		way = Vector3.ZERO
		f = 0.0
	var at: Vector3 = a[1] + way * f
	var far := global_position.distance_to(at) > LEAP
	global_position = at
	rotation.y = lerp_angle(a[2], b[2], f)
	velocity = way / (span / 1000.0) if span > 0.0 else Vector3.ZERO
	if far:
		reset_physics_interpolation()
		if _blinked:
			var col: Color = def.colors.get("glow", def.colors.get("eye", Color(0.8, 0.5, 1.0)))
			MobFx.death_burst(_fx_root(), at + Vector3(0, collision_size().y * 0.5, 0), &"spirit", {"glow": col, "eye": col}, 0.8)
			rig.spawn_in()
	if far:
		_blinked = false
	var going := _flat(velocity)
	rig.move_speed = move_toward(rig.move_speed, going.length(), 40.0 * delta)
	if rig.move_speed > 0.2 and going.length() > 0.05:
		rig.move_dir = (global_basis.inverse() * going).normalized()
	rig.turn_rate = lerpf(rig.turn_rate, angle_difference(_last_yaw, rotation.y) / maxf(delta, 0.001), 0.35)
	_last_yaw = rotation.y


func _hear(s: Array) -> void:
	var bits: int = s[3]
	target = net.whom(s[5])
	engaged = bits & ENGAGED != 0
	var goes := bits & 7
	if goes != state and goes != State.DEAD and goes != State.ATTACK and (state != State.ATTACK or int(s[0]) > _since):
		_attack = {}
		if goes == State.STAGGER:
			rig.stop_action()
			rig.hit(0.8)
		elif goes == State.ALERT and not (fight and fight.in_transition()):
			rig.play(&"alert", 0.25, 0.06, 0.35 if not is_boss else 0.9, 0.25)
		_set_state(goes as State)
	rig.ease_goal = 1.0 if bits & EASE else 0.0
	rig.graze_goal = 1.0 if bits & GRAZE else 0.0
	var dt := get_physics_process_delta_time()
	rig.perched = move_toward(rig.perched, 1.0 if bits & PERCHED else 0.0, dt * 2.2)
	rig.afloat = move_toward(rig.afloat, 1.0 if bits & AFLOAT else 0.0, dt * 1.4)
	var sunk := 1.0 if bits & SUNK else 0.0
	if rig._sink != sunk:
		rig.set_sink(move_toward(rig._sink, sunk, dt * 3.4))
	if bits & BURROWED and not _burrowed:
		_dig_in()
	elif _burrowed and not bits & BURROWED:
		_come_up()
	if fight:
		var stage: int = bits / STAGE
		if stage > fight.stage and stage <= fight.stage_count():
			fight._begin_stage(stage)
	elif bits & RAGING and not enraged:
		_enrage()
	if _ward_mesh and _ward_mesh.visible != (bits & WARDED != 0):
		if bits & WARDED:
			_raise_ward()
		else:
			_hush = true
			_break_ward()
			_hush = false
	# Health: what it is there, less what you have just done to it.
	var now := Time.get_ticks_msec()
	var due := 0.0
	while not _mine.is_empty() and now - int(_mine[0][0]) > MINE_FOR:
		_mine.pop_front()
	for m: Array in _mine:
		due += m[1]
	var left := maxf(float(s[4]) * max_health - due, 1.0)
	if left < health - max_health * 0.005 and _mine.is_empty():
		rig.hit(clampf((health - left) / maxf(max_health * 0.3, 1.0), 0.0, 0.65))
		_hurt_t = 0.0
		_show_plate()
	health = left


## A blow begins there: the same one here, with your own numbers in it.
func _strikes(act: Array) -> void:
	var a := _attack_by_id(String(act[1])).duplicate()
	if a.is_empty() or not act[2] is Dictionary:
		return
	for k: Variant in act[2]:
		if k is String and (act[2][k] is float or act[2][k] is int or act[2][k] is bool) and k not in ["damage", "knockback"]:
			a[k] = act[2][k]
	for k: String in ["combo", "then", "next"]:      # what follows is told when it does
		a.erase(k)
	if fight:
		fight.shown(a)
	_since = act[0]
	_attack = a
	_attack_t = 0.0
	_attack_struck = false
	_attack_hit = false
	_attack_landed = false
	_breath_tick = 0.0
	_rush_from = global_position
	_set_state(State.ATTACK)
	rig.play(StringName(a.anim), a.windup, a.get("way", a.strike), a.hold, a.recover, a)
	if rig.halo and a.kind == "blink":
		var tw := rig.halo.create_tween()
		tw.tween_property(rig.halo, "flare", 1.0, float(a.windup)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(rig.halo, "flare", 0.0, 0.25)
	if a.get("projectile", "") == "quill":
		MobFx.rattle(self, float(a.windup))


## [whom killed it, how hard]
func _falls(how: Variant) -> void:
	var by: Node3D = net.whom(how[0] if how is Array else 0)
	health = 0.0
	if _burrowed:
		_come_up()
	_die(by, {"heavy": how is Array and how[1] == true})
	net.rewards(self, _yours)


# ------------------------------------------------------------------ what goes out

func take_damage(amount: float, source: Node = null, info: Dictionary = {}) -> void:
	if not afar:
		super(amount, source, info)
		return
	if state == State.DEAD or amount <= 0.0 or _burrowed:
		return
	if info.get("guarded", false):
		_guard_fx()
	if is_instance_valid(source) and not source.has_meta("stranger"):
		_yours = true
	_hurt_t = 0.0
	if source is Adventurer:
		(source as Adventurer).clashed_ms = Combat.now_msec()
	var hurt := clampf(amount / maxf(max_health * 0.3, 1.0), 0.0, 0.65)
	rig.hit(hurt)
	if source is Node3D and is_instance_valid(source) and not info.get("dot", false):
		rig.shove(info.get("push", global_position - (source as Node3D).global_position), hurt + (0.35 if info.get("heavy", false) or info.get("crit", false) else 0.0))
	damaged.emit(amount, source)
	_show_plate()
	_mine.append([Time.get_ticks_msec(), amount])
	health = maxf(health - amount, 1.0)
	net.blow(self, amount / max_health, source, info, float(info.get("poise", amount)))


func stagger(seconds: float) -> void:
	if not afar:
		super(seconds)
	elif not _hush and state != State.DEAD:
		net.ask(self, "stagger", seconds)


func deal_damage_to(t: Node, amount: float, info: Dictionary) -> float:
	var dealt := super(t, amount, info)
	if afar and fight and info.get("parried", false) and not info.get("from_afar", false):
		net.ask(self, "parried", 0.0)
	return dealt


## A boss has hold of you: it stands still for that long (BossFight).
func hold_longer(seconds: float) -> void:
	if afar:
		net.ask(self, "holds", seconds)


# ------------------------------------------------------------------ what only its own game may do

func _summon(a: Dictionary) -> void:
	if not afar:
		super(a)


func _split() -> void:
	if not afar:
		super()


func _blink(a: Dictionary) -> void:
	if not afar:
		super(a)
		return
	_blinked = true
	var col: Color = def.colors.get("glow", def.colors.get("eye", Color(0.8, 0.5, 1.0)))
	MobFx.death_burst(_fx_root(), global_position + Vector3(0, collision_size().y * 0.5, 0), &"spirit", {"glow": col, "eye": col}, 0.8)


func _dig_in() -> void:
	if not _burrowed:
		super()


func _surface() -> void:
	if not afar:
		super()


func _come_up() -> void:
	_burrowed = false
	rig.visible = true
	rig.spawn_in()
	collision_layer = 1
	add_to_group("damageable")
	MobFx.dust(_fx_root(), global_position, _dust_color(), collision_size().x * 2.0, 26)

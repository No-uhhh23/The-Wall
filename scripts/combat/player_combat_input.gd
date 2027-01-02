class_name PlayerCombatInput
extends Node
## Your hands in a fight: reads mouse and keys into the Combatant's intent,
## aims at the middle of the screen, locks on, punches the camera on hits,
## offers and answers duels, picks up packs, and owns the combat HUD.
##
## Keys (added to the InputMap here if nobody else defined them):
##   Left mouse      attack (hold for a heavy; bows draw while held)
##   Right mouse     block, parry if timed (melee) / aim (crossbow, bow, magic)
##   Ctrl or C       dodge roll
##   Q or mid mouse  lock on, again to let go
##   Mouse wheel     while locked on: next target to the left (up) / right (down);
##                   on a controller, flick the right stick
##   G               challenge the adventurer in front of you to a duel
##   Y / N           accept / decline a duel offered to you; Y spares someone
##                   begging for mercy beyond the Wall
##   E               pick up a pack
##   V               aim view: over the shoulder / first person (ranged and magic)
##   1..0            practice weapons (only while no Equipment node exists)

const HEAVY_HOLD := 0.32
const LOCK_RANGE := 26.0
## Shortest time between two target switches, so one spin of the wheel (many
## notches at once on some mice) doesn't race past everybody.
const SWITCH_GAP_MS := 140
## Shortest time between two reminders that weapons stay sheathed here.
const SHEATHED_GAP_MS := 20000
const DEV_ARSENAL := ["sword", "greatsword", "hammer", "spear", "crossbow", "bow", "staff", "wand", "dagger", "fists"]

## A giant fights you until this physics frame (the bosses with bodies of their own set it): the camera stands further back.
static var giant_until := 0
var body: CharacterBody3D
var combatant: Combatant
var hud: CombatHud
var _pc: Node
var _camera: Camera3D
var _arm: SpringArm3D
var _arm_length := 5.0
const TURN_IN := 0.24        # turning to a foe just locked on to: never faster than all of it in this long
var _locked: Node3D
var _locked_for := 0.0
var _view := Vector4.ZERO
var _view_to := Vector4.ZERO
var _turn_to := 0.0
var _turn_pace := 0.0
var _press_t := -1.0
var _heavy_sent := false
var _switch_ready_at := 0
var _stick_flicked := false
var _sheathed_said_at := -SHEATHED_GAP_MS
var _shake := 0.0
var _punch := Vector3.ZERO      # camera offset right, up, and how much closer
var _punch_v := Vector3.ZERO
var _aside := 0.0               # over the shoulder while aiming
var _rival_spawner: Node
var _dead_t := -1.0
# Aiming camera: _aim_k eases 0..1 as you aim (zoom), _fp_k 0..1 into the eyes.
var _aim_k := 0.0
var _fp_k := 0.0
# Camera distance as a share of the scene's spring arm (5 m): normal play
# sits where aiming used to (~2.75 m), aiming pulls in close (~1.1 m).
const REST_ARM_K := 0.55
const AIM_ARM_K := 0.22
var _base_max_pitch := 35.0
var _hidden_head: Array[GeometryInstance3D] = []


func _enter_tree() -> void:
	_setup_input()


func _ready() -> void:
	body = get_parent() as CharacterBody3D
	combatant = body.get_node("Combatant")
	# Tick order for zero-lag presses: PlayerController (-10) and this node
	# (-5) write intent, then the Combatant (-1) acts on it, then the body
	# (0) moves with the Combatant's hooks, all in the same physics tick.
	process_physics_priority = -5
	combatant.process_physics_priority = -1
	_pc = body.get_node_or_null("PlayerController")
	_camera = body.find_child("Camera3D", true, false) as Camera3D
	_arm = body.find_child("SpringArm3D", true, false) as SpringArm3D
	if _arm:
		_arm_length = _arm.spring_length
	if _pc and "max_pitch_deg" in _pc:
		_base_max_pitch = _pc.max_pitch_deg
	hud = CombatHud.new()
	hud.name = "CombatHud"
	hud.player = body
	add_child(hud)
	var tele := MobTelegraphs.new()
	tele.name = "MobTelegraphs"
	tele.player = body
	add_child(tele)
	Combat.events.hit_landed.connect(_on_hit_landed)
	Combat.events.challenge_offered.connect(_on_challenge_offered)
	Combat.events.challenge_declined.connect(_on_challenge_declined)
	Combat.events.duel_started.connect(_on_duel_started)
	Combat.events.duel_ended.connect(_on_duel_ended)
	Combat.events.grudge_settled.connect(_on_grudge_settled)
	Combat.events.notice.connect(hud.notice)
	Combat.health_of(body).died.connect(_on_died)
	_after_arrival.call_deferred()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	for s in [Combat.events.hit_landed, Combat.events.challenge_offered, Combat.events.challenge_declined,
			Combat.events.duel_started, Combat.events.duel_ended, Combat.events.grudge_settled]:
		for c in s.get_connections():
			if c.callable.get_object() == self:
				s.disconnect(c.callable)
	if hud:
		for c in Combat.events.notice.get_connections():
			if c.callable.get_object() == hud:
				Combat.events.notice.disconnect(c.callable)


func _setup_input() -> void:
	var keys := {
		"attack": [["mouse", MOUSE_BUTTON_LEFT]],
		"block": [["mouse", MOUSE_BUTTON_RIGHT]],
		"dodge": [["key", KEY_CTRL], ["key", KEY_C]],
		"lock_on": [["key", KEY_Q], ["mouse", MOUSE_BUTTON_MIDDLE]],
		"lock_prev": [["mouse", MOUSE_BUTTON_WHEEL_UP]],
		"lock_next": [["mouse", MOUSE_BUTTON_WHEEL_DOWN]],
		"duel_challenge": [["key", KEY_G]],
		"duel_accept": [["key", KEY_Y]],
		"duel_decline": [["key", KEY_N]],
		"loot_pickup": [["key", KEY_E]],
		"aim_view": [["key", KEY_V]],
	}
	for i in DEV_ARSENAL.size():
		keys["practice_weapon_%d" % i] = [["key", KEY_1 + i if i < 9 else KEY_0]]
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			if k[0] == "mouse":
				var mb := InputEventMouseButton.new()
				mb.button_index = k[1]
				InputMap.action_add_event(action, mb)
			else:
				var ek := InputEventKey.new()
				ek.physical_keycode = k[1]
				InputMap.action_add_event(action, ek)


func _captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if combatant == null or combatant.is_dead():
		return
	if event.is_action_pressed("duel_accept"):
		_answer_offer(true)
	elif event.is_action_pressed("duel_decline"):
		_answer_offer(false)
	if not _captured():
		return
	if event.is_action_pressed("lock_on"):
		_toggle_lock()
	elif combatant.lock_target and not event is InputEventJoypadMotion \
			and (event.is_action_pressed("lock_prev") or event.is_action_pressed("lock_next")):
		_switch_target(1 if event.is_action_pressed("lock_next") else -1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("duel_challenge"):
		_challenge()
	elif event.is_action_pressed("loot_pickup"):
		_pickup()
	elif event.is_action_pressed("dodge"):
		combatant.want_dodge = true
	elif event.is_action_pressed("aim_view"):
		_toggle_aim_view()
	elif not body.has_node("Equipment"):
		for i in DEV_ARSENAL.size():
			if event.is_action_pressed("practice_weapon_%d" % i):
				combatant.equip(WeaponData.make(DEV_ARSENAL[i]))
				Notices.quick("Practice weapon: %s" % combatant.weapon.display_name)


var _was_captured := false


func _physics_process(delta: float) -> void:
	if combatant == null:
		return
	var captured := _captured() and not combatant.is_dead()
	if _was_captured and not captured:
		combatant.hands_off()
	_was_captured = captured
	var away := combatant.arms_away()
	if away:
		if captured and Input.is_action_just_pressed("attack"):
			_say_sheathed()
		_press_t = -1.0
	# Attack button: tap = light, hold past HEAVY_HOLD = heavy. Bows draw while held. The press itself already draws
	# the weapon back (Combatant.State.READY); what is left to say here is which blow it becomes.
	var held := captured and not away and Input.is_action_pressed("attack")
	var w := combatant.weapon
	if w and w.kind == "bow":
		combatant.hold_attack = held
	else:
		combatant.hold_attack = false
		if held:
			if _press_t < 0.0:
				_press_t = 0.0
				_heavy_sent = false
				combatant.ready_spent = false
				if w and w.kind == "crossbow":
					combatant.want_light = true
					_heavy_sent = true
			else:
				_press_t += delta
				if _press_t >= HEAVY_HOLD and not _heavy_sent:
					combatant.want_heavy = not combatant.ready_spent
					_heavy_sent = true
		elif _press_t >= 0.0:
			# Let go. Not when a menu took the hands away: then the blow is off.
			if not _heavy_sent and captured and not combatant.ready_spent:
				combatant.want_light = true
			_press_t = -1.0
		elif captured and not away and Input.is_action_just_pressed("attack"):
			combatant.want_light = true      # down and up again within one tick
	combatant.hold_ready = _press_t >= 0.0 and not _heavy_sent
	combatant.want_block = captured and not away and Input.is_action_pressed("block")
	combatant.aim_point = _screen_aim_point()
	_stick_switch(captured)
	_steer_camera(delta)
	if _dead_t >= 0.0:
		_dead_t += delta
		if _dead_t > 4.0:
			_dead_t = -1.0
			_respawn()


## Attack pressed in the outpost: nothing happens, and now and then we say why.
func _say_sheathed() -> void:
	var now := Time.get_ticks_msec()
	if now - _sheathed_said_at >= SHEATHED_GAP_MS:
		_sheathed_said_at = now
		Notices.quick("Weapons stay sheathed here. Press %s to offer a duel." % Controls.key("duel_challenge"))


func _process(delta: float) -> void:
	# Safety net: a hit-stop or perfect-dodge slow-mo can never outlive its
	# deadline, even if the timer meant to end it is lost or wakes early.
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() > Combat._hitstop_until + 30:
		Engine.time_scale = 1.0
	# Camera punch: a little shake that dies off quickly.
	if _camera:
		_shake = move_toward(_shake, 0.0, delta * 2.8)
		_punch_v += (-_punch * 420.0 - _punch_v * 26.0) * minf(delta, 0.03)
		_punch += _punch_v * minf(delta, 0.03)
		_lock_view(delta)
		_update_aim_camera(delta)


func _toggle_aim_view() -> void:
	var fp := not bool(GameSettings.get_value("aim_first_person"))
	GameSettings.set_value("aim_first_person", fp)
	GameSettings.save()
	Notices.quick("Aim view: %s" % ("first person" if fp else "over the shoulder"))


## Aiming a bow, crossbow or spell (right mouse) zooms in and pulls the camera
## to the shoulder, or into the eyes in first-person mode. Drawing a bow
## without aiming zooms a little, and a full draw tightens the view a touch
## more. The mouse slows with the zoom so the crosshair stays steady.
func _update_aim_camera(delta: float) -> void:
	var alive := not combatant.is_dead()
	var aiming := alive and combatant.uses_aim() and combatant.want_block
	var drawing := alive and combatant.state == Combatant.State.DRAW
	var want_k := 1.0 if aiming else (0.35 if drawing else 0.0)
	_aim_k = lerpf(_aim_k, want_k, 1.0 - exp(-(12.0 if want_k > _aim_k else 8.0) * delta))
	_fp_k = move_toward(_fp_k, 1.0 if aiming and bool(GameSettings.get_value("aim_first_person")) else 0.0, delta * 6.0)
	var fp := smoothstep(0.0, 1.0, _fp_k)
	var zoom := lerpf(1.0, float(GameSettings.get_value("aim_zoom")), _aim_k)
	if drawing:
		zoom *= 1.0 + 0.12 * combatant.draw_amount
	zoom = maxf(zoom, 1.0)
	var base_fov := float(GameSettings.get_value("fov"))
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(base_fov) * 0.5) / zoom))
	if absf(_punch.z) > 0.0005:      # closer for an instant on a heavy blow
		_camera.fov *= 1.0 - clampf(_punch.z, -0.03, 0.09)
	var shake := _shake * (1.0 - 0.6 * fp) if GameSettings.get_value("camera_shake") else 0.0
	_aside = lerpf(_aside, 0.2 * _aim_k * (1.0 - fp), 1.0 - exp(-10.0 * delta))
	_camera.h_offset = _aside + randf_range(-1, 1) * shake * 0.12 + _punch.x
	_camera.v_offset = randf_range(-1, 1) * shake * 0.1 + _punch.y
	if _arm:
		var k := lerpf(REST_ARM_K, AIM_ARM_K, _aim_k)
		if combatant.in_duel() and not aiming:
			k = minf(k, REST_ARM_K * 0.85)
		if body is Adventurer and body.mount:      # further back from a dragon than from a pony
			k *= body.mount.camera_room()
		k *= 1.0 + _view.x
		k *= 1.45 if Engine.get_physics_frames() < giant_until else 1.0      # so that the head above you is in the picture too
		if not alive:
			k = maxf(k, REST_ARM_K * 1.2)      # room for all of you, lying there
		_arm.spring_length = lerpf(_arm.spring_length, _arm_length * k, 1.0 - exp(-6.0 * delta)) * (1.0 - fp)
	if _pc:
		if "aim_sens_scale" in _pc:
			_pc.aim_sens_scale = 1.0 / zoom
		if "eye_blend" in _pc:
			_pc.eye_blend = fp
		if "max_pitch_deg" in _pc:
			_pc.max_pitch_deg = maxf(_base_max_pitch, 60.0) if aiming else _base_max_pitch
	_hide_head(fp > 0.6)


## First person: the head (and a hood) still cast shadows but drop out of
## view, so the camera sees past them down the arrow.
func _hide_head(hide: bool) -> void:
	if not hide:
		for g in _hidden_head:
			if is_instance_valid(g):
				g.cast_shadow = g.get_meta("aim_cast_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		_hidden_head.clear()
		return
	var look: Node = body.get("look")
	if look == null or not is_instance_valid(look) or not look.has_method("get_slot"):
		return
	var roots: Array[Node] = []
	var head: Node3D = look.get_slot("head")
	if head:
		roots.append(head)
	var cloak: Node = look.get_cloak() if look.has_method("get_cloak") else null
	if cloak and is_instance_valid(cloak) and cloak.has_node("Hood"):
		roots.append(cloak.get_node("Hood"))
	for r in roots:
		var geo: Array[Node] = [r]
		geo.append_array(r.find_children("*", "GeometryInstance3D", true, false))
		for g in geo:
			if g is GeometryInstance3D and not _hidden_head.has(g):
				g.set_meta("aim_cast_shadow", g.cast_shadow)
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				_hidden_head.append(g)


func _screen_aim_point() -> Vector3:
	if _camera == null or not _camera.is_inside_tree():
		return Vector3.INF
	# The middle of the picture, with the camera's sideways shift counted in
	# (global_position leaves h_offset out: every shot went left by that much).
	var eye := _camera.get_camera_transform()
	var dir := -eye.basis.z
	# Start beside your own chest: what lies between the camera and your back
	# (a post, a slope, the mount) is not what you are aiming at.
	var chest := body.global_position + Vector3(0, 1.3, 0)
	var from := eye.origin + dir * maxf((chest - eye.origin).dot(dir) + 0.4, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 300.0)
	q.exclude = [body.get_rid()]
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit.position if not hit.is_empty() else from + dir * 300.0
	# A monster's head, neck or wing in the way: that is what you aim at, not the land behind it.
	for n in get_tree().get_nodes_in_group("mobs"):
		if n is Mob and not n.is_dead():
			end = n.part_hit(from, end).get("at", end)
	return end


func _steer_camera(delta: float) -> void:
	var t := combatant.lock_target
	if t == null:
		_locked = null
	if t == null or _pc == null or not ("_yaw" in _pc):
		return
	if t.global_position.distance_to(body.global_position) > LOCK_RANGE * 1.4:
		combatant.lock_target = null
		return
	var d := t.global_position - body.global_position
	var yaw := atan2(-d.x, -d.z)
	if t != _locked:
		_locked = t
		_locked_for = 0.0
		_turn_pace = maxf(absf(angle_difference(_pc._yaw, yaw)) / TURN_IN, 1.45)
	_locked_for += delta
	# You asked for this turn, so it comes at once, but it starts softly and has a top speed; from then on the view
	# stays with them, however fast they circle.
	var off := angle_difference(_pc._yaw, yaw) * (1.0 - exp(-7.0 * delta))
	var pace := _turn_pace * smoothstep(0.0, 0.1, _locked_for) + 18.0 * smoothstep(1.0, 1.8, _locked_for)
	_pc._yaw += clampf(off, -pace * delta, pace * delta)


## Locked on, your own back must not hide the foe: the view goes further aside and turns in, a little higher and
## further back for a small one, back and up for one that towers. Eases there and back; walls keep the last word.
func _lock_view(delta: float) -> void:
	if _pc == null or not "lock_side" in _pc:
		return
	var t := combatant.lock_target
	var to := Vector4.ZERO           # further back (share), aside, higher, tilt
	var turn := 0.0
	if t and is_instance_valid(t) and not combatant.is_dead() and _aim_k < 0.2 and not (body is Adventurer and body.mount):
		var away := Vector2(t.global_position.x - body.global_position.x, t.global_position.z - body.global_position.z).length()
		var tall := Combat.hit_span_of(t).y
		var near := 1.0 - smoothstep(4.0, 9.0, Combat.gap_to(t, body.global_position))
		var small := 1.0 - smoothstep(1.2, 2.2, tall)
		_pc.lock_gap = lerpf(_pc.lock_gap, away, 1.0 - exp(-6.0 * delta)) if _pc.lock_turn > 0.01 else away
		to = Vector4(0.12 * small + clampf((tall - 2.4) * 0.14, 0.0, 0.8), 0.35 + 0.6 * small, 0.45 * small, 0.0) * near
		if tall > 2.6:
			var back := _arm_length * REST_ARM_K * (1.0 + to.x)
			var up := atan2(tall - 1.9, maxf(back + away - Combat.hit_radius_of(t), 1.0))
			to.w = clampf(up + 0.25 - deg_to_rad(_camera.fov) * 0.5 + 0.1, 0.0, 0.6)
		turn = near
	var k := delta / 0.13                 # two gentle steps one after the other: no jerk at either end, there in about 0.4 s
	_view_to = _view_to.lerp(to, 1.0 - exp(-k))
	_view = _view.lerp(_view_to, 1.0 - exp(-k))
	_turn_to = lerpf(_turn_to, turn, 1.0 - exp(-k))
	_pc.lock_turn = lerpf(_pc.lock_turn, _turn_to, 1.0 - exp(-k))
	_pc.lock_side = _view.y
	_pc.lock_lift = _view.z
	_pc.lock_tilt = _view.w


func _targets() -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("damageable"):
		if n == body or not (n is Node3D) or Combat.is_dead(n):
			continue
		var d: float = (n as Node3D).global_position.distance_to(body.global_position)
		if d <= LOCK_RANGE:
			out.append(n)
	return out


## Nearest to the middle of the screen, weighted by distance.
func _best_target(exclude: Node = null, max_dist: float = LOCK_RANGE) -> Node3D:
	var best: Node3D
	var best_score := INF
	var cam_fwd := -_camera.global_basis.z if _camera else combatant.forward()
	for n in _targets():
		if n == exclude:
			continue
		var to: Vector3 = (n as Node3D).global_position + Vector3(0, 1, 0) - (_camera.global_position if _camera else body.global_position)
		var d: float = (n as Node3D).global_position.distance_to(body.global_position)
		if d > max_dist:
			continue
		var ang := cam_fwd.angle_to(to.normalized())
		if ang > deg_to_rad(50):
			continue
		var score := ang * 3.0 + d / LOCK_RANGE
		if score < best_score:
			best_score = score
			best = n
	return best


func _toggle_lock() -> void:
	combatant.lock_target = null if combatant.lock_target else _best_target()


## While locked on: moves the lock to the next one round to the right (1) or
## left (-1) of the current target, and on round the circle.
func _switch_target(side: int) -> void:
	var current := combatant.lock_target
	var now := Time.get_ticks_msec()
	if current == null or now < _switch_ready_at:
		return
	var from := _bearing(current)
	var best: Node3D
	var best_turn := INF
	for n in _targets():
		if n == current or not (n as Node3D).is_visible_in_tree():
			continue
		var turn := wrapf((from - _bearing(n)) * side, 0.0, TAU)
		if turn < best_turn and _in_sight(n):
			best_turn = turn
			best = n
	if best:
		combatant.lock_target = best
		_switch_ready_at = now + SWITCH_GAP_MS


func _bearing(n: Node3D) -> float:
	var d := n.global_position - body.global_position
	return atan2(-d.x, -d.z)


## Nothing solid between you and them (other people and monsters don't count).
func _in_sight(n: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(body.global_position + Vector3(0, 1.5, 0), Combat.aim_point_of(n))
	var skip: Array[RID] = [body.get_rid()]
	for t in _targets():
		if t is CollisionObject3D:
			skip.append((t as CollisionObject3D).get_rid())
	q.exclude = skip
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or n.is_ancestor_of(hit.collider)


## Right stick: one flick to a side is one switch; let it come back first.
func _stick_switch(active: bool) -> void:
	if not InputMap.has_action("look_left"):
		return
	var x := Input.get_axis("look_left", "look_right")
	if absf(x) < 0.35:
		_stick_flicked = false
	elif absf(x) > 0.7 and not _stick_flicked:
		_stick_flicked = true
		if active and combatant.lock_target:
			_switch_target(1 if x > 0.0 else -1)


func _challenge() -> void:
	var t := combatant.lock_target
	if t == null or Combat.faction_of(t) != &"player":
		t = _best_target(null, Combat.DUEL_OFFER_RANGE)
		var them := _other_player()
		if them and (t == null or Combat.faction_of(t) != &"player" or AimedAt.cost(body, them.global_position) < AimedAt.cost(body, t.global_position)):
			t = them
	if t == null or Combat.faction_of(t) != &"player":
		Notices.quick("Face someone to challenge them.")
		return
	var name := Combat.display_name_of(t)
	var reclaim := not Combat.grudge_against(name).is_empty()
	var why := Combat.challenge(body, t, reclaim)
	if why != "":
		Notices.quick(why)
	elif reclaim:
		hud.notice("You challenge %s for your pack. Win and it's yours again; lose and they keep it." % name)
	else:
		hud.notice("You challenge %s to a duel..." % name)


## Whoever you play with (Together), if you look their way: no blow finds them outside a duel, so _targets() doesn't either.
func _other_player() -> Node3D:
	var them: Node3D = get_node("/root/Together").body
	if not is_instance_valid(them) or Combat.is_dead(them) or them.global_position.distance_to(body.global_position) > Combat.DUEL_OFFER_RANGE:
		return null
	var ahead := -_camera.global_basis.z if _camera else combatant.forward()
	var eye := _camera.global_position if _camera else body.global_position
	return them if ahead.angle_to(them.global_position + Vector3.UP - eye) < deg_to_rad(25) else null


func _answer_offer(accept: bool) -> void:
	var o := Combat.pending_offer_for(body)
	if o.is_empty():
		if accept:
			_spare_nearest()
		return
	Combat.answer(o.challenger, body, accept)
	hud.prompt("")
	if not accept:
		hud.notice("You decline.")


## Y near someone on their knees: let them live. They pay what they can.
func _spare_nearest() -> void:
	var best: NpcCombatBrain
	var best_d := 8.0
	for n in get_tree().get_nodes_in_group("players"):
		var b := (n as Node).get_node_or_null("NpcCombatBrain") as NpcCombatBrain
		if b == null or not b.is_begging():
			continue
		var d: float = (n as Node3D).global_position.distance_to(body.global_position)
		if d < best_d:
			best_d = d
			best = b
	if best == null:
		return
	var who := best.body
	var ransom := best.spare(body)
	Combat.give_loot(body, ransom.get("items", []), int(ransom.get("gold", 0)))
	Combat.got_back(ransom.get("yours", []))
	var got: Array = []
	if int(ransom.get("gold", 0)) > 0:
		got.append("%d gold" % ransom.gold)
	for it in ransom.get("items", []):
		got.append(str(it.get("name", "something")))
	hud.notice("You spare %s.%s" % [Combat.display_name_of(who), (" They give you " + " and ".join(got) + ".") if got.size() > 0 else ""])
	var people := get_tree().root.get_node_or_null("People")
	if people:
		people.reputation("mercy", 3.0, people.party)
		if who.has_meta("people_key"):
			var k := String(who.get_meta("people_key"))
			if PeopleRoster.is_regular(k):
				people.change(k, 12.0, "mercy")


func _pickup() -> void:
	var best := LootBag.meant_by(body)
	if best:
		best.take(body)


# --- events ------------------------------------------------------------------

## The camera goes with the blow: along the cut when you land it, thrown aside
## when you take it. A spring brings it back within a quarter of a second.
func _punch_camera(info: Dictionary, taken: bool) -> void:
	if _camera == null or not info.has("push") or not GameSettings.get_value("camera_shake"):
		return
	var way: Vector3 = _camera.global_basis.inverse() * (info.push as Vector3)
	var big: bool = info.get("heavy", false) or info.get("crit", false) or info.get("parried", false)
	var k := (3.4 if big else 1.7) * (1.3 if taken else 1.0)
	_punch_v += Vector3(way.x * k, way.y * k * 0.8, 2.2 if big else 0.0)


func _on_hit_landed(attacker: Node, target: Node, amount: float, info: Dictionary) -> void:
	if attacker == body and info.get("killed", false) and target is Node:
		var tb := (target as Node).get_node_or_null("NpcCombatBrain") as NpcCombatBrain
		if tb and tb.mode == NpcCombatBrain.Mode.MERCY:
			# Cut down someone on their knees: people will hear of it.
			var people := get_tree().root.get_node_or_null("People")
			if people:
				people.reputation("ruthless", 3.0, people.party)
			hud.notice("You cut down %s as they begged." % Combat.display_name_of(target))
	if attacker == body or target == body:
		if amount > 0.0 or info.get("parried", false):
			if not info.get("dot", false):
				_punch_camera(info, target == body)
				_shake = maxf(_shake, float(info.get("kick", 0.9 if (info.get("heavy", false) or info.get("crit", false)) else 0.45)))
		if attacker == body and target is Node3D and not info.get("refused", false):
			hud.show_target(target)
		if attacker == body and info.get("refused", false) and Combat.in_safe_zone(body):
			Notices.quick("No fighting here. Press %s to offer a duel." % Controls.key("duel_challenge"))


func _on_challenge_offered(challenger: Node, target: Node, reclaim: bool) -> void:
	if target != body:
		return
	var n := Combat.display_name_of(challenger)
	if reclaim:
		hud.prompt("%s wants their pack back and challenges you!  [%s] accept   [%s] decline" % [n, Controls.key("duel_accept"), Controls.key("duel_decline")])
	else:
		hud.prompt("%s challenges you to a duel.  [%s] accept   [%s] decline" % [n, Controls.key("duel_accept"), Controls.key("duel_decline")])


func _on_challenge_declined(challenger: Node, target: Node) -> void:
	if challenger == body:
		hud.notice("%s declines your challenge." % Combat.display_name_of(target))


func _on_duel_started(d: Dictionary) -> void:
	if d.a != body and d.b != body:
		return
	hud.prompt("")
	var other: Node = d.b if d.a == body else d.a
	hud.banner("En garde", "Duel with %s%s" % [Combat.display_name_of(other), " for your pack" if d.reclaim else ""])
	# Blows are held for the countdown (Combatant.DUEL_COUNTDOWN_MSEC), then:
	get_tree().create_timer(Combatant.DUEL_COUNTDOWN_MSEC / 1000.0, false).timeout.connect(func() -> void:
		if is_instance_valid(hud) and combatant.in_duel():
			hud.banner("Fight!", ""))


func _on_duel_ended(winner: Node, loser: Node, d: Dictionary) -> void:
	if d.a != body and d.b != body:
		return
	if winner == body:
		hud.banner("Victory", "%s yields." % Combat.display_name_of(loser))
		Moments.ring("won")
	elif loser == body:
		hud.banner("Defeat", "You yield to %s." % Combat.display_name_of(winner))
		Moments.ring("lost")
	else:
		hud.banner("Duel over", "")


func _on_grudge_settled(g: Dictionary, won: bool) -> void:
	if won:
		hud.notice("Your pack is yours again (%d item%s, %d gold)." % [g.items.size(), "" if g.items.size() == 1 else "s", int(g.gold)])
	else:
		hud.notice("%s keeps your pack. It's theirs now." % g.killer)


func _on_died(killer: Node) -> void:
	_dead_t = 0.0
	combatant.lock_target = null
	if killer == null and body.fall and body.fall.killed_by_fall:
		hud.death("The fall was too far.")
		if body.fall.keeps_pack():
			DeathCard.cost("Your pack is safe.")
	else:
		hud.death(DeathCard.by(killer))


## Shakes the camera (a hard landing).
func jolt(strength: float) -> void:
	_shake = maxf(_shake, strength)


func _respawn() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("spawn_position"):
		# Died beyond the wall: wake at the outpost (default spawn, not a shaft).
		BeyondTravel.last_spawn = &""
		Combat.set_meta_flag("woke_after_death", true)
		BeyondTravel.return_to_outpost(get_tree())
	elif scene and scene.get("outpost") is OutpostBuilder:
		# Died in the outpost: the Moonwell's waters bring you back.
		MoonwellWake.start(body, scene.outpost.town, false)
	else:
		Combat.health_of(body).revive(1.0)
		hud.death_clear()


## On entering a scene: wake-up message, grudge holders in town, rivals beyond.
func _after_arrival() -> void:
	await get_tree().create_timer(1.0, false).timeout
	if not is_inside_tree():
		return
	var scene := get_tree().current_scene
	if Combat.take_meta_flag("woke_after_death"):
		if FallenPack.has_any():
			hud.notice("The Moonwell gives you back, gasping and empty-handed. Your pack still lies where you fell beyond the Wall: it's marked on your map.")
		else:
			hud.notice("The Moonwell gives you back, gasping and empty-handed.")
	if scene and scene.has_method("spawn_position"):
		FallenPack.restore(scene)   # your packs lie where you fell
		_rival_spawner = RivalSpawner.new()
		_rival_spawner.name = "RivalSpawner"
		_rival_spawner.player = body
		scene.add_child(_rival_spawner)
		return
	var town: Node = body      # not the current scene yet while a loading screen is up
	while town and not town.get("outpost") is OutpostBuilder:
		town = town.get_parent()
	if town:
		var home := RobbersHome.new()
		home.name = "RobbersHome"
		home.player = body
		town.add_child(home)


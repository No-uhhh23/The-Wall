class_name Combatant
extends Node
## Makes an Adventurer fight: weapon, stamina, mana, poise, attacks, blocks,
## parries, dodges, staggers, death, and the held combat poses.
##
## Like the Adventurer's movement, it never reads the keyboard. A brain
## (PlayerCombatInput for you, NpcCombatBrain for NPC stand-ins, later a
## network peer) writes the intent fields below. Attach with
## Combatant.attach(body), which also adds the Health node and the brain.

signal state_changed(state: int)
signal weapon_changed(weapon: WeaponData)
signal winded                     # a blow or a roll was refused for lack of breath (once, not at every click)
signal struck(move: Dictionary)   # the strike frame of any attack or spell

## READY: the button is down and the weapon drawn back, but whether it will be a light or a heavy blow is not
## decided. Nobody can read it as a windup yet, and nothing is spent.
enum State { IDLE, ATTACK, CAST, DRAW, RELOAD, BLOCK, DODGE, STAGGER, YIELD, DEAD, READY }

const Impact := preload("res://scripts/combat/impact.gd")
const PARRY_WINDOW_MSEC := 170
const GUARD_RESTS_MSEC := 450     # a guard raised again sooner than this only blocks: a parry is timed, not hammered
const GUARD_SPARED_MSEC := 1200   # but one that stood that long may be let go and raised again for the blow, once in this time
## The roll: untouchable from the press (DODGE_IFRAMES), then a short tail where
## you can be hit. Goes where you push the stick; no input = a hop back.
const DODGE_TIME := 0.48
const DODGE_SPEED := 10.5
const DODGE_IFRAMES := Vector2(0.0, 0.34)   # from, to (seconds into the dodge)
const DODGE_STAMINA := 20.0
const LAST_BREATH := 1.0           # no blow takes it: a roll goes on whatever is left
const WINDED_QUIET := 2500        # msec between two signs of being out of breath
const DODGE_CANCEL := 0.45       # share of your own windup a roll can still cancel
const DODGE_GETUP := 0.7         # share of a stagger after which a roll gets you out
const BUFFER_TIME := 0.32
const DODGE_BUFFER := 0.45       # a roll pressed this early still comes out
## Seconds after the last fighting action that the guard pose stays up.
const COMBAT_LINGER := 4.0
## "En garde ... Fight!": a beat at the start of a duel before blows may land.
const DUEL_COUNTDOWN_MSEC := 1800

@export var max_stamina: float = 100.0
@export var stamina_regen: float = 34.0
@export var max_mana: float = 100.0
@export var mana_regen: float = 10.0
@export var max_poise: float = 40.0

var body: CharacterBody3D
var health: Health
var weapon: WeaponData
var offhand: WeaponData   # shield
var stamina: float = 100.0
var mana: float = 100.0
var poise: float = 40.0
## What an NPC carries (the local player's pack lives in Combat.player_pack).
var pack := {"items": [], "gold": 0}

# --- intent: brains write these -------------------------------------------
var want_light := false     # pressed this frame
var want_heavy := false     # pressed this frame (or hold-released)
var hold_attack := false    # held: bows draw while this is true
var hold_ready := false     # held, light or heavy not decided yet (the player's hands only)
var want_block := false     # held: block (melee/shield) or aim (ranged/magic)
var want_dodge := false     # pressed this frame
## World point that ranged attacks and spells fly at. Vector3.INF = forward.
var aim_point := Vector3.INF
var lock_target: Node3D
## Once dead: how the body lies on the ground (GroundRest). PoseDriver tilts it.
var rest: GroundRest

## You are told once when this many arrows are left.
const FEW_ARROWS := 10

# --- state -----------------------------------------------------------------
var state: int = State.IDLE
var draw_amount := 0.0      # bow draw 0..1
var reload_left := 0.0      # crossbow
var loaded := true
var _dry_until_msec := 0    # last told there are no arrows
var _t := 0.0
var _move: Dictionary = {}
var _phase := 0             # 0 windup, 1 strike, 2 hold, 3 recover
var _combo := 0
var _buffer := ""
var _buffer_t := 0.0
var _block_msec := 0
var _guard_ended := -100000    # when the last guard that parried nothing came down
var _guard_rested := true      # this guard may parry
var _guard_parried := false
var _guard_raised := -100000
var _guard_stood := false      # the last guard was held, not tapped
var _guard_spared := -100000   # when one was last raised again without a rest
var _stamina_wait := 0.0
var _dodge_vel := Vector3.ZERO
var _push := Vector3.ZERO
var _push_w := 0.0
const STEADY_MSEC := 4000      # after a bolt has staggered you, others don't for this long (breaking your poise still does)
var _steady_until := 0
var _last_action_msec := -100000
var _duel: Dictionary = {}
var _state_time := 0.0
var _mounts: Dictionary = {}   # "right"/"left" -> Node3D
## Chilled (WeaponEffects): moves at half speed until this time.
var slow_until_msec := 0
## Duel countdown: no attacks before this time (blocking is fine).
var hold_attacks_until_msec := 0
## On their knees begging for mercy (CombatDepth, NpcCombatBrain). Can be hit.
var begging := false
## Seized by a boss's grab (boss_fight.gd): no rolling out of it.
var held := false
var _block_held_at_start := false
var ready_spent := false    # a roll, a guard, a hit or another weapon ended READY: this press gives no blow any more
var _blocked_before := false
var _guard_kept := false    # drawn back from behind a raised guard, which stays up until the blow comes

# --- pose ------------------------------------------------------------------
var _pose_target: Dictionary = {}
var _pose_rate := 10.0


## Gives any Adventurer (or similar CharacterBody3D) a Health node, a
## Combatant and the right brain. Safe to call twice.
static func attach(b: CharacterBody3D) -> Combatant:
	var existing := b.get_node_or_null("Combatant") as Combatant
	if existing:
		return existing
	var h := b.get_node_or_null("Health") as Health
	if h == null:
		h = Health.new()
		h.name = "Health"
		b.add_child(h)
	var c := Combatant.new()
	c.name = "Combatant"
	b.add_child(c)
	b.add_to_group("damageable")
	b.add_to_group("players")   # players and their NPC stand-ins (mobs target this group)
	if b.has_node("PlayerController"):
		var input := PlayerCombatInput.new()
		input.name = "PlayerCombatInput"
		b.add_child(input)
	else:
		var brain := NpcCombatBrain.new()
		brain.name = "NpcCombatBrain"
		b.add_child(brain)
	return c


func _ready() -> void:
	body = get_parent() as CharacterBody3D
	health = Combat.health_of(body)
	process_priority = 50   # pose after CharacterLook has animated
	stamina = max_stamina
	mana = max_mana
	poise = max_poise
	health.died.connect(_on_died)
	health.revived.connect(_on_revived)
	_apply_class_traits()
	if weapon == null:
		equip(WeaponData.make("fists"))
	var look = body.get("look")
	if look and look.has_signal("rebuilt"):
		look.rebuilt.connect(_remount)


## Small class identities (ClassCatalog.BORN). Gear and skills stack on top.
func _apply_class_traits() -> void:
	var born: Dictionary = ClassCatalog.BORN.get(str(body.get("class_id")), {})
	health.max_health = born.get("max_health", health.max_health)
	health.trait_armor = born.get("armor", health.trait_armor)
	health.regen_per_second = born.get("regen", health.regen_per_second)
	health.trait_resistances.merge(born.get("resist", {}), true)
	max_mana = born.get("max_mana", max_mana)
	mana_regen = born.get("mana_regen", mana_regen)
	max_stamina = born.get("max_stamina", max_stamina)
	max_poise = born.get("max_poise", max_poise)
	health.health = health.max_health
	mana = max_mana
	stamina = max_stamina
	poise = max_poise
	SkillRuntime.apply_stats(self)   # level and skill trees (local player)


# --- equipment ---------------------------------------------------------------

## Puts a weapon in hand. Shields go to the off hand, bows to the left hand.
func equip(w: WeaponData) -> void:
	if w == null:
		w = WeaponData.make("fists")
	if w.kind == "shield":
		offhand = w
		_mount(w, "left")
	else:
		weapon = w
		_mount(w, "left" if w.kind == "bow" else "right")
		if w.two_handed and offhand:
			unequip_offhand()
	loaded = true
	reload_left = 0.0
	if state == State.READY:
		_set_state(State.IDLE)
	weapon_changed.emit(weapon)


## Another weapon has come into the hand (weapon slots, drawing for a fight):
## whatever was under way is dropped, and the arm pulls it from the hip, or from
## over the shoulder when it takes two hands, into the guard.
func on_weapon_swap() -> void:
	if state == State.DODGE:
		_forget_blow()
	if weapon == null or weapon.kind == "fists" or arms_away() or state not in [State.IDLE, State.BLOCK, State.DRAW, State.RELOAD, State.READY]:
		return
	draw_amount = 0.0
	_combo = 0
	if state != State.IDLE:
		var last := _guard_ended
		_set_state(State.IDLE)
		_guard_ended = last          # the arms came to the hand, not the guard down
	_pulling_until = Combat.now_msec() + 130
	_set_pose(CombatMoves.pose("pull_back" if weapon.two_handed or weapon.kind == "bow" else "pull_hip"), 34.0)


var _pulling_until := 0


func unequip_offhand() -> void:
	offhand = null
	_clear_mount("left")


func _hand(side: String) -> Node3D:
	var look = body.get("look")
	if look == null or not look.has_method("get_slot"):
		return null
	return look.get_slot("hand_r" if side == "right" else "hand_l")


func _clear_mount(side: String) -> void:
	if _mounts.has(side) and is_instance_valid(_mounts[side]):
		_mounts[side].queue_free()
	_mounts.erase(side)


func _mount(w: WeaponData, side: String) -> void:
	_clear_mount("right" if side == "right" else "left")
	if side == "left" and w.kind == "bow":
		_clear_mount("right")
	var hand := _hand(side)
	if hand == null:
		return
	var visual: Node3D = null
	if w.scene:
		visual = w.scene.instantiate() as Node3D
	elif w.generic and w.kind != "fists" and not Combat.is_local_player(body):
		Equipment.of(body).carry(w.kind)
	if visual == null:
		return
	var mount := Node3D.new()
	mount.name = "CombatMount_" + side
	# Weapon +Y (blade) -> hand -Z; grip sits in the palm.
	mount.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, -0.07, -0.01))
	mount.add_child(visual)
	hand.add_child(mount)
	_mounts[side] = mount


func _remount() -> void:
	_mounts.clear()
	if weapon:
		_mount(weapon, "left" if weapon.kind == "bow" else "right")
	if offhand:
		_mount(offhand, "left")


## Where projectiles start: a "Muzzle" node on the weapon, else in front of the chest.
func muzzle_position() -> Vector3:
	for side in ["right", "left"]:
		var hand := _hand(side)
		if hand:
			var m := hand.find_child("Muzzle", true, false) as Node3D
			if m:
				return m.global_position
	return body.global_position + Vector3(0, 1.35, 0) + forward() * 0.6


## Tip of the blade, for trails. Falls back to the hand.
func tip_position() -> Vector3:
	var hand := _hand("left" if weapon and weapon.kind == "bow" else "right")
	if hand:
		var t := hand.find_child("Tip", true, false) as Node3D
		return t.global_position if t else hand.global_position
	return body.global_position + Vector3(0, 1.2, 0)


# --- queries -----------------------------------------------------------------

func forward() -> Vector3:
	var f := -body.global_basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD


func is_dead() -> bool:
	return state == State.DEAD


func is_busy() -> bool:
	return state in [State.ATTACK, State.CAST, State.DODGE, State.STAGGER, State.YIELD, State.DEAD, State.READY]


const SIP_PACE := 0.5        # of your speed while you eat or drink
var sip: Sip                 # the act of it (made when first needed)


## True during the windup of an attack: what NPCs watch to decide to block.
func is_winding_up() -> bool:
	return (state == State.ATTACK or state == State.CAST) and (_phase == 0 or (_phase == 1 and not _landed))


## Seconds until the current windup strikes (INF when not winding up).
func time_to_strike() -> float:
	if not is_winding_up() or _move.is_empty():
		return INF
	var land := float(_move.get("contact", 0.0))
	return maxf((float(_move.windup) + land if _phase == 0 else land) - _t, 0.0) / _speed()


func in_combat() -> bool:
	return Combat.now_msec() - _last_action_msec < int(COMBAT_LINGER * 1000.0) \
			or state in [State.BLOCK, State.DRAW] or is_instance_valid(lock_target) or not _duel.is_empty()


func in_duel() -> bool:
	return not _duel.is_empty()


## Weapons sheathed (safe ground, no duel): no blow, shot, spell or guard.
func arms_away() -> bool:
	return Combat.arms_away(body)


func uses_aim() -> bool:
	return weapon != null and (weapon.is_ranged() or weapon.is_magic())


# --- the loop ----------------------------------------------------------------

var _nap := 0.0


func _nothing_doing() -> bool:
	return state == State.IDLE and body.get("_is_npc") == true and _buffer == "" and lock_target == null \
			and not (want_light or want_heavy or want_dodge or want_block or hold_attack) and _push_w <= 0.0 \
			and stamina >= max_stamina and poise >= max_poise and mana >= max_mana and not in_combat()


func _physics_process(delta: float) -> void:
	if body == null:
		return
	Combat.tick()
	if _nothing_doing():      # most of a crowd, most of the time: ten looks a second
		_nap += delta
		if _nap < 0.1:
			return
		delta = _nap
	_nap = 0.0
	_state_time += delta
	_regen(delta)
	_take_intents()
	if arms_away():
		_keep_peace()
	if lock_target and (not is_instance_valid(lock_target) or Combat.is_dead(lock_target)):
		lock_target = null
	if _lead_of or lock_target:
		_watch_foe(delta)

	match state:
		State.IDLE, State.BLOCK:
			_idle_or_block(delta)
		State.READY:
			_tick_ready(delta)
		State.ATTACK, State.CAST:
			_tick_move(delta)
		State.DRAW:
			_tick_draw(delta)
		State.RELOAD:
			reload_left -= delta
			if _buffer == "dodge":
				_try_dodge()
			elif reload_left <= 0.0:
				loaded = true
				_set_state(State.IDLE)
		State.DODGE:
			if _state_time >= DODGE_TIME:
				_set_state(State.IDLE)
				_idle_or_block(delta)
		State.STAGGER:
			if _state_time >= _t:
				held = false
				_set_state(State.IDLE)
			elif _buffer == "dodge" and not held and _state_time >= _t * DODGE_GETUP:
				_try_dodge()
		State.YIELD:
			if not begging and _state_time >= 2.6:
				health.heal(health.max_health)
				_set_state(State.IDLE)
		State.DEAD:
			_lie(delta)
	if weapon and weapon.kind == "crossbow" and not loaded and state == State.IDLE and has_arrows() and not arms_away() and not (sip and sip.busy()):
		_start_reload()
	_write_body_hooks(delta)


func _take_intents() -> void:
	if want_dodge:
		_buffer = "dodge"
		_buffer_t = DODGE_BUFFER
	elif want_heavy:
		_buffer = "heavy"
		_buffer_t = BUFFER_TIME
	elif want_light:
		_buffer = "light"
		_buffer_t = BUFFER_TIME
	want_dodge = false
	want_heavy = false
	want_light = false
	if state == State.DODGE:
		if want_block and not _blocked_before:
			_forget_blow()         # a guard asked for after the blow: the guard it is
		elif hold_ready and _buffer != "dodge":
			_buffer = ""           # a new press takes the place of the one before it
	if sip and sip.waiting():      # a flask asked for goes before the next blow; a roll and a guard still win
		if _buffer != "dodge":
			_buffer = ""
		hold_ready = false
		hold_attack = false
		if state in [State.READY, State.DRAW, State.RELOAD]:
			draw_amount = 0.0
			_set_state(State.IDLE)
	_blocked_before = want_block
	if state == State.DODGE and _buffer != "dodge":
		return                     # a blow asked for in a roll waits until you are up, however early it was asked
	_buffer_t -= get_physics_process_delta_time()
	if _buffer_t <= 0.0:
		_buffer = ""


## A menu took the hands away: a blow waiting for the end of a roll is off.
func hands_off() -> void:
	if state == State.DODGE:
		_forget_blow()


func _forget_blow() -> void:
	if _buffer != "dodge":
		_buffer = ""
	ready_spent = true      # nor does the press still held down become one


## Rolling is all that's left, and whatever was under way is let go of: a drawn
## bow, a raised guard, a blow or spell that hasn't struck yet.
func _keep_peace() -> void:
	if _buffer != "dodge":
		_buffer = ""
	want_block = false
	hold_attack = false
	if state in [State.DRAW, State.RELOAD, State.BLOCK, State.READY] or (state in [State.ATTACK, State.CAST] and _phase == 0):
		draw_amount = 0.0
		_move = {}
		_combo = 0
		_set_state(State.IDLE)
		_last_action_msec = -100000      # and no guard pose lingers
		_pose_target = {}
		var d := _driver()
		if d:
			d.clear()


func _regen(delta: float) -> void:
	if state == State.DEAD:
		return
	_stamina_wait -= delta
	var back := 0.0
	if state == State.BLOCK:
		back = stamina_regen * 0.25 * delta
	elif _stamina_wait <= 0.0:
		back = stamina_regen * delta
	if stamina >= max_stamina:
		_owed = 0.0            # filled some other way: a night's sleep, a skill, coming round again
	var paid := minf(_owed, back)
	_owed -= paid
	stamina = minf(stamina + back - paid, max_stamina)
	mana = minf(mana + mana_regen * delta, max_mana)
	poise = minf(poise + max_poise * 0.35 * delta, max_poise)


## A blow, a shot or a feint. It may cost more than is left, as a big swing should, but never takes the last breath: what
## is missing is owed and paid back before the bar fills again. So a player who clicks as fast as they can may still roll.
func _spend_blow(amount: float) -> bool:
	if stamina <= LAST_BREATH:
		_refuse()
		return false
	var got := minf(amount, stamina - LAST_BREATH)
	stamina -= got
	_owed += amount - got
	_stamina_wait = 0.7
	return true


var _owed := 0.0
var _winded_again := 0       # msec, not before then


## Says so at the first refusal, then not again for a while however often it is asked.
func _refuse() -> void:
	var now := Combat.now_msec()
	if now >= _winded_again:
		_winded_again = now + WINDED_QUIET
		winded.emit()


func _spend(amount: float) -> bool:
	if stamina <= 0.0:
		return false
	stamina -= amount   # may dip below 0: a big swing with little left still goes
	_stamina_wait = 0.7
	return true


func _idle_or_block(_delta: float) -> void:
	var blockable := weapon == null or not uses_aim() or offhand != null
	if sip and sip.holds(_buffer == "dodge", want_block and blockable):
		return
	if _buffer == "dodge":
		_try_dodge()
		return
	if _buffer != "" and Combat.now_msec() < hold_attacks_until_msec:
		_buffer = ""
	if _buffer != "":
		var heavy_ := _buffer == "heavy"
		if weapon.is_magic():
			_start_cast(heavy_)
		elif weapon.kind == "crossbow":
			if not has_arrows():
				_out_of_arrows()
			elif loaded:
				_fire_crossbow()
		elif weapon.kind == "bow":
			_buffer = ""
			_start_draw()
		else:
			_start_attack(heavy_)
		return
	if weapon.kind == "bow" and hold_attack:
		_start_draw()
		return
	if hold_ready and _can_ready():
		_start_ready()
		return
	if want_block and blockable and state != State.BLOCK:
		_block_msec = Combat.now_msec()
		_set_state(State.BLOCK)
	elif (not want_block or not blockable) and state == State.BLOCK:
		_set_state(State.IDLE)


func _set_state(s: int) -> void:
	if s != State.ATTACK and s != State.CAST:
		_stop_trail()
		if state == State.READY:
			ready_spent = true
	if s == State.BLOCK and state != State.BLOCK:
		var now := Combat.now_msec()
		if state == State.READY and _guard_kept:
			_guard_rested = false        # it never came down
		else:
			_guard_rested = now - _guard_ended >= GUARD_RESTS_MSEC
			if not _guard_rested and _guard_stood and now - _guard_spared >= GUARD_SPARED_MSEC:
				_guard_rested = true
				_guard_spared = now
		_guard_parried = false
		_guard_raised = now
	elif s != State.BLOCK and (state == State.BLOCK or (state == State.READY and _guard_kept)):
		_guard_ended = -100000 if _guard_parried else Combat.now_msec()
		_guard_stood = state == State.BLOCK and Combat.now_msec() - _guard_raised >= GUARD_RESTS_MSEC
	state = s
	_state_time = 0.0
	if s != State.IDLE:
		_last_action_msec = Combat.now_msec()
	state_changed.emit(s)


# --- attacks -----------------------------------------------------------------

func _can_ready() -> bool:
	if ready_spent or arms_away() or Combat.now_msec() < hold_attacks_until_msec or weapon.kind in ["bow", "crossbow"]:
		return false
	return mana >= weapon.mana_cost if weapon.is_magic() else stamina > LAST_BREATH


## The press itself draws the weapon back; let go and it is the light blow already under way, hold on and it
## becomes the heavy one.
func _start_ready() -> void:
	if state != State.ATTACK or _move.get("heavy", false):
		_combo = 0
	_guard_kept = state == State.BLOCK
	_block_held_at_start = want_block
	_t = 0.0
	_face_target_now()
	_set_state(State.READY)
	if weapon.is_magic():
		_move = CombatMoves.cast(weapon, false)
		_set_pose(CombatMoves.pose(_move.wind, _move.legs), 22.0)
		return
	var combo := CombatMoves.light_combo(weapon.kind)
	_move = combo[_combo % combo.size()]
	if _move.has("swing"):
		_swing_pose(_move, true)
	else:
		_set_pose(CombatMoves.pose(_move.wind, _move.legs), 22.0)


func _tick_ready(delta: float) -> void:
	_t += delta * _speed()
	if not want_block:
		_block_held_at_start = false
		_guard_kept = false
	if _buffer == "dodge":
		_try_dodge()
		if state == State.READY:      # too tired to roll
			_set_state(State.IDLE)
	elif want_block and not _block_held_at_start and (not uses_aim() or offhand != null):
		_buffer = ""
		_set_state(State.IDLE)
		_idle_or_block(delta)
	elif _buffer != "":
		if weapon.is_magic():
			_start_cast(_buffer == "heavy")
		else:
			_start_attack(_buffer == "heavy")
		if state == State.READY:      # not enough left for it
			_set_state(State.IDLE)
	elif not hold_ready:
		_set_state(State.IDLE)
	elif lock_target:
		_face_target_now()


func _start_attack(heavy_: bool) -> void:
	var move: Dictionary
	if heavy_:
		move = CombatMoves.heavy(weapon.kind)
		_combo = 0
	else:
		var combo := CombatMoves.light_combo(weapon.kind)
		if (state != State.ATTACK and state != State.READY) or _move.get("heavy", false):
			_combo = 0
		move = combo[_combo % combo.size()]
		_combo = (_combo + 1) % combo.size()
	if not _spend_blow(weapon.stamina_cost * float(move.stamina)):
		return
	_buffer = ""
	_begin_move(move, State.ATTACK)


func _start_cast(heavy_: bool) -> void:
	var move := CombatMoves.cast(weapon, heavy_)
	var cost := weapon.mana_cost * float(move.get("mana", 1.0))
	_buffer = ""
	if mana < cost:
		if Combat.is_local_player(body):
			Notices.quick("Not enough mana.")
		return
	mana -= cost
	_begin_move(move, State.CAST)


func _begin_move(move: Dictionary, s: int) -> void:
	_block_held_at_start = want_block
	# A light blow out of READY has part of its windup, or all of it, behind it.
	var drawn: bool = state == State.READY and _move.wind == move.wind and not move.heavy and _move.get("spell") == move.get("spell")
	_move = move
	_phase = 0
	_t = minf(_t, move.windup) if drawn else 0.0
	_face_target_now()
	_foe = _find_foe()
	_landed = false
	_set_state(s)
	if drawn and move.has("swing"):
		var d := _driver()
		if d:
			d.let_go(_t / _speed())
	elif move.has("swing"):
		_swing_pose(move)
	else:
		_set_pose(CombatMoves.pose(move.wind, move.legs), 22.0)


func _swing_pose(move: Dictionary, waiting := false) -> void:
	_pose_target = {"_name": "swing"}
	var d := _driver()
	if d:
		if not d.stepped.is_connected(_on_stepped):
			d.stepped.connect(_on_stepped)
		d.swing(move.swing, float(move.windup) / _speed(), float(move.cut) / _speed(), waiting)


## A foot stamps down in a blow: out of a leap, or under a heavy weapon, the earth feels it.
func _on_stepped(at: Vector3, leapt: bool) -> void:
	if not leapt and weapon.weight < 5.0 or not body.get_parent() is Node3D:
		return
	MobFx.dust(body.get_parent(), at + Vector3(0, 0.08, 0), Color(0.62, 0.56, 0.47), 0.42 if leapt else 0.26, 9 if leapt else 5)
	CombatSounds.play("stomp", at, {"volume_db": -3.0 if leapt else -10.0})


func _speed() -> float:
	return maxf(weapon.attack_speed, 0.2) if weapon else 1.0


func _tick_move(delta: float) -> void:
	_t += delta * _speed()
	var m := _move
	match _phase:
		0:
			if _buffer == "dodge" and _t < float(m.windup) * DODGE_CANCEL:
				_try_dodge()
				return
			if lock_target:
				_face_target_now()
			if not want_block:
				_block_held_at_start = false
			elif not _block_held_at_start and state == State.ATTACK and m.get("heavy", false) and _t > 0.05:
				_feint()
				return
			if _t >= m.windup:
				_phase = 1
				_t = 0.0
				if not m.has("swing"):
					_set_pose(CombatMoves.pose(m.strike, m.legs), 40.0)
				_on_strike(m)
		1:
			# A blow lands when the blade gets there, not when the arm sets off.
			if not _landed and _t >= float(m.get("contact", 0.0)):
				_land_blow(m)
				if _move != m or state not in [State.ATTACK, State.CAST]:
					return      # parried: thrown off balance
			if _t >= m.active:
				_phase = 2
				_t = 0.0
		2:
			if _buffer == "dodge":
				_try_dodge()
				return
			if _t >= m.hold:
				_phase = 3
				_t = 0.0
				_stop_trail()
				_set_pose(CombatMoves.pose(CombatMoves.guard_pose(weapon)), 8.0)
		3:
			# Combos chain from the recovery; a dodge cancels it.
			if _buffer == "dodge":
				_try_dodge()
				return
			if sip and sip.waiting() and _t > m.recover * 0.15:
				_combo = 0
				_set_state(State.IDLE)
				return
			if state == State.ATTACK and (_buffer == "light" or _buffer == "heavy") and _t > m.recover * 0.15:
				_start_attack(_buffer == "heavy")
				return
			if state == State.ATTACK and _buffer == "" and hold_ready and _t > m.recover * 0.15 and _can_ready():
				_start_ready()
				return
			if state == State.CAST and hold_ready and _buffer == "" and _t > m.recover * 0.3 and _can_ready():
				_start_ready()
				return
			if state == State.CAST and _buffer != "" and _t > m.recover * 0.3:
				_set_state(State.IDLE)
				_idle_or_block(delta)
				return
			if _t >= m.recover:
				_combo = 0 if _t >= m.recover else _combo
				_set_state(State.IDLE)


## Cancels a heavy windup (press block during it). Anyone reading the windup
## flinches for nothing; you are back on guard at once.
func _feint() -> void:
	_spend_blow(CombatDepth.FEINT_STAMINA)
	_move = {}
	_combo = 0
	_set_state(State.IDLE)
	_set_pose(CombatMoves.pose(CombatMoves.guard_pose(weapon)), 18.0)
	CombatSounds.play("feint", body.global_position + Vector3(0, 1.2, 0))
	if not Combat.is_local_player(body):
		CombatDepth.bark(body, "feint")


func _on_strike(m: Dictionary) -> void:
	struck.emit(m)
	if state != State.CAST and not weapon.kind in ["bow", "crossbow", "wand", "staff"]:
		# trees in the way shudder and drop leaves
		preload("res://scripts/plants/plant_motion.gd").swing(body, -body.global_basis.z, 2.4, weapon.two_handed)
	if state == State.CAST:
		CombatSounds.play("cast_heavy" if str(m.get("spell", "")) != "bolt" else "cast", muzzle_position())
		_release_spell(m)
		return
	var reach: float = weapon.reach + float(m.reach)
	if not _start_trail(m):      # the blade itself draws the stroke; the painted arc is for weapons without a point
		_slash_fx(m, reach)
	var great: bool = m.heavy or weapon.weight > 5.0
	CombatSounds.play("swing_heavy" if great else "swing_light", tip_position(), {"weight": weapon.weight})
	if CombatMoves.Swings.LINES.has(m.get("swing", "")):
		if weapon.kind != "fists":
			CombatSounds.play("swing_thrust", tip_position(), {"weight": weapon.weight})
	elif great:
		CombatSounds.play("swing_great", tip_position(), {"weight": weapon.weight})
	if m.heavy or (_combo == 0 and randf() < 0.5):      # the last blow of a string
		CombatSounds.breath(body, "effort")
	if float(m.get("contact", 0.0)) <= 0.0:
		_land_blow(m)


var _landed := false


## The blade reaches what is in front of it.
func _land_blow(m: Dictionary) -> void:
	_landed = true
	if state == State.CAST:
		return
	var reach: float = weapon.reach + float(m.reach)
	var base := weapon.damage * float(m.mult)
	var hit_set := {}
	for n in get_tree().get_nodes_in_group("damageable"):
		if n == body or not (n is Node3D) or Combat.is_dead(n):
			continue
		var to: Vector3 = (n as Node3D).global_position - body.global_position
		var dy := to.y
		to.y = 0.0
		# Big monsters are wide and tall: measure to their body, not their centre.
		var r := Combat.hit_radius_of(n)
		var span := Combat.hit_span_of(n)
		if dy + span.y < -1.2 or dy + span.x > 2.4 + float(m.reach) * 0.5:
			continue
		var d := to.length()
		var from := Combat.stand_in(body, (n as Node3D).global_position)      # in the saddle: past the horse's skin
		if Combat.gap_to(n, from) > reach + 0.15:
			continue
		if d > 0.35 and not _in_arc(to / d, float(m.arc), atan2(r, d)):
			# Its middle is out of the way of this blow; the head it bites with may not be.
			if not n.has_method("nearest_part"):
				continue
			var part: Vector2 = n.call("nearest_part", from)
			if part.x > reach + 0.15 or not _in_arc(Vector3(sin(part.y), 0, cos(part.y)), float(m.arc), 0.2):
				continue
		if not _clear_line(n as Node3D):
			continue
		hit_set[n] = true
		_hit(n, base, m, to.normalized() if d > 0.01 else forward())
	if m.has("shockwave"):
		var center := body.global_position + blow_dir() * 1.2
		CombatFX.shockwave(body, center, float(m.shockwave))
		for n in get_tree().get_nodes_in_group("damageable"):
			if n == body or not (n is Node3D) or hit_set.has(n) or Combat.is_dead(n):
				continue
			var to2: Vector3 = (n as Node3D).global_position - center
			var sp2 := Combat.hit_span_of(n)
			var flat2 := Vector3(to2.x, 0, to2.z).length() - Combat.hit_radius_of(n, 0.0)
			if flat2 < float(m.shockwave) and to2.y + sp2.x < 1.5 and to2.y + sp2.y > -1.0 and _clear_line(n as Node3D):
				hit_set[n] = true
				_hit(n, base * 0.55, m, Vector3(to2.x, 0, to2.z).normalized())


# --- striking from the saddle: the horse stays put, the rider turns in it -------------------------------------------

const FOE_OFF_NECK := 0.72      # rad: how far off the neck, on the sword side, the horse keeps a foe that is near
const SADDLE_TWIST := Vector2(-1.9, 1.0)      # rad: the farthest the rider reaches round, right and left

func _rides() -> bool:
	return body.get("mount") != null and weapon != null and weapon.is_melee()


func _saddle_lift() -> float:
	var on: Variant = body.get("mount") if _rides() else null
	return float(on.seat_y()) * 0.6 if on else 0.0


## How far the rider turns in the saddle for this blow: to the locked foe, else to the side the player looks to.
func saddle_twist() -> float:
	if not _rides():
		return 0.0
	var to := Vector3.ZERO
	if lock_target and is_instance_valid(lock_target):
		to = lock_target.global_position - body.global_position
	elif Combat.is_local_player(body) and aim_point != Vector3.INF:
		to = aim_point - body.global_position
	to.y = 0.0
	if to.length_squared() < 0.04:
		return 0.0
	return clampf(forward().signed_angle_to(to, Vector3.UP), SADDLE_TWIST.x, SADDLE_TWIST.y)


## Which way a blow goes: ahead, or from the saddle where the rider turns to.
func blow_dir() -> Vector3:
	var turn := saddle_twist()
	return forward().rotated(Vector3.UP, turn) if turn != 0.0 else forward()


func _in_arc(dir: Vector3, arc: float, wide: float) -> bool:
	return blow_dir().angle_to(dir) <= deg_to_rad(arc) * 0.5 + wide


## False when a wall, rock or the Wall itself stands between us and the target
## (other characters don't block: they would be hit themselves).
func _clear_line(target: Node3D) -> bool:
	if not body.is_inside_tree():
		return true
	var space := body.get_world_3d().direct_space_state
	var from := body.global_position + Vector3(0, 1.1, 0)
	var to := Combat.aim_point_of(target)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	var ex: Array[RID] = [body.get_rid()]
	if target is CollisionObject3D:
		ex.append((target as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return true
	var c: Node = hit.collider
	while c:
		if c.is_in_group("damageable") or c is CharacterBody3D:
			return true
		c = c.get_parent()
	return false


func _weapon_model() -> Node3D:
	var eq := body.get_node_or_null("Equipment")
	if eq and eq.has_method("get_weapon_node"):
		var w: Node3D = eq.get_weapon_node("main_hand")
		if is_instance_valid(w):
			return w
	var side := "left" if weapon and weapon.kind == "bow" else "right"
	var mnt: Node3D = _mounts.get(side)
	if is_instance_valid(mnt) and mnt.get_child_count() > 0:
		return mnt.get_child(0) as Node3D
	return null


func _start_trail(m: Dictionary) -> bool:
	if not weapon.is_melee() or weapon.kind == "fists":
		return false
	var t := WeaponTrail.ensure(_weapon_model())
	if t:
		t.start(CombatFX.ink_color(weapon.damage_type), bool(m.heavy))
		if CombatMoves.Swings.LINES.has(m.get("swing", "")):
			t.width_scale = 0.3      # a thrust leaves a thin streak
	return t != null


func _stop_trail() -> void:
	var model := _weapon_model() if body else null
	if model:
		var t := model.get_node_or_null("WeaponTrail") as WeaponTrail
		if t:
			t.stop()


func _hit(n: Node, base: float, m: Dictionary, dir: Vector3) -> bool:
	var crit := randf() < weapon.crit_chance
	var info := {
		"type": weapon.damage_type,
		"knockback": dir * (4.5 if m.heavy else 1.8),
		"poise": weapon.poise * float(m.poise),
		"stagger": m.heavy,
		"heavy": m.heavy,
		"crit": crit,
		"weapon": weapon.id,
	}
	if n is Node3D:
		Impact.mark(info, body, n as Node3D, str(m.get("swing", "")), tip_position())
	WeaponEffects.before_hit(weapon, info)
	var dealt := Combat.deal_damage(body, n, base * (1.6 if crit else 1.0), info)
	if dealt > 0.0:
		_last_action_msec = Combat.now_msec()
		WeaponEffects.after_hit(body, n, weapon, dealt, info)
	var d := _driver()
	if d and not info.get("dodged", false) and not info.get("refused", false):
		d.meet(dealt <= 0.0 or info.get("blocked", false), m.heavy)
	return dealt > 0.0


func _slash_fx(m: Dictionary, reach: float) -> void:
	if not weapon.is_melee() or weapon.kind == "fists":
		return
	var basis := Basis.looking_at(blow_dir(), Vector3.UP)
	basis = basis * Basis(Vector3.BACK, deg_to_rad(float(m.roll)))
	var arc_scale := clampf(reach / 1.6, 0.6, 1.8)
	basis = basis.scaled(Vector3.ONE * arc_scale)
	var origin := body.global_position + Vector3(0, 1.15 - (0.25 if m.heavy else 0.0) + _saddle_lift(), 0) + blow_dir() * 0.15
	var parent := body.get_parent() as Node3D
	if parent:
		CombatFX.slash(parent, Transform3D(basis, origin), weapon, m)


# --- ranged and magic ----------------------------------------------------------

# Locked on, the game aims for you, so it must aim as a good archer would: where the foe will be when the shot
# arrives. Only for the player: those who shoot at you go on aiming at where you are.
const LEAD_MOST := 0.8            # s ahead: beyond that it is a guess
const LEAD_SMOOTH := 0.15         # s: a foe that turns gets away from the shot in the air, that is its dodge
const LEAD_FASTEST := 14.0        # m/s: anything above is a teleport or a shove
var _lead_of: Node3D
var _lead_v := Vector3.ZERO
var _lead_at := Vector3.ZERO


## Watches how the locked foe moves over the ground.
func _watch_foe(delta: float) -> void:
	if lock_target != _lead_of:
		_lead_of = lock_target
		_lead_v = Vector3.ZERO
		if lock_target:
			_lead_at = lock_target.global_position
			var going: Variant = lock_target.get("velocity")
			if going is Vector3:
				_lead_v = Vector3(going.x, 0, going.z).limit_length(LEAD_FASTEST)
		return
	if lock_target == null:
		return
	var v := (lock_target.global_position - _lead_at) / delta
	_lead_at = lock_target.global_position
	v.y = 0.0
	if v.length_squared() > LEAD_FASTEST * LEAD_FASTEST or _reels(lock_target):
		v = Vector3.ZERO
	_lead_v = _lead_v.lerp(v, 1.0 - exp(-delta / LEAD_SMOOTH))


## Thrown back or staggering: that isn't where it is going.
static func _reels(who: Node3D) -> bool:
	if who is Mob:
		return who.state == Mob.State.STAGGER
	var c := Combat.combatant_of(who)
	return c != null and c.state == State.STAGGER


## Where a shot from `from` at `speed` m/s meets the locked foe; without a speed, where the foe is.
func lead_point(from: Vector3, speed: float) -> Vector3:
	var at := Combat.aim_point_of(lock_target)
	if speed <= 0.0 or lock_target != _lead_of or _lead_v.length_squared() < 0.09 or not Combat.is_local_player(body):
		return at
	var to := at
	for i in 2:
		to = at + _lead_v * minf(from.distance_to(to) / speed, LEAD_MOST)
	# It won't walk through a wall either.
	var q := PhysicsRayQueryParameters3D.create(at, to, 1)
	q.exclude = [(lock_target as CollisionObject3D).get_rid()] if lock_target is CollisionObject3D else []
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		to = (hit.position as Vector3).move_toward(at, Combat.hit_radius_of(lock_target))
	return to


func _aim_dir(from: Vector3, speed := 0.0, drop := 0.0) -> Vector3:
	var target := aim_point
	if lock_target and is_instance_valid(lock_target):
		target = lead_point(from, speed)
	if target == Vector3.INF:
		return forward()
	var d := target - from
	if d.length() < 0.5:
		return forward()
	# Bolts and arrows sink as they fly: hold over just enough to land on the
	# spot itself (nobody should have to guess it).
	if speed > 0.0 and drop > 0.0:
		var t := minf(d.length() / speed, 2.0)
		d.y += 0.5 * drop * t * t
	return d.normalized()


## Only the player counts arrows; everybody else's quiver never runs dry.
func has_arrows() -> bool:
	return not Combat.is_local_player(body) or PlayerData.count_of(PlayerData.ARROW) > 0


func _use_arrow() -> void:
	if not Combat.is_local_player(body) or not PlayerData.remove_item(PlayerData.ARROW):
		return
	var left := PlayerData.count_of(PlayerData.ARROW)
	if left == FEW_ARROWS:
		Combat.events.notice.emit("%d arrows left." % left)
	elif left == 0:
		Combat.events.notice.emit("That was your last arrow.")


## The trigger pulled with nothing to shoot: say so, but not on every tick.
func _out_of_arrows() -> void:
	_buffer = ""
	if Combat.now_msec() < _dry_until_msec:
		return
	_dry_until_msec = Combat.now_msec() + 2500
	UiSfx.play("deny")
	Combat.events.notice.emit("Out of arrows. The Grey Goose sells them for 1 gold each.")


func _fire_crossbow() -> void:
	_buffer = ""
	_use_arrow()
	_face_target_now()
	_spend_blow(weapon.stamina_cost)
	var from := muzzle_position()
	var binfo := {
		"type": weapon.damage_type, "poise": weapon.poise, "projectile": true,
		"knockback": _aim_dir(from) * 2.0, "crit": randf() < weapon.crit_chance,
	}
	WeaponEffects.before_hit(weapon, binfo)
	binfo["weapon_data"] = weapon
	Projectile.fire(body, from, _aim_dir(from, weapon.bolt_speed, Projectile.DROP.bolt), weapon.bolt_speed, weapon.damage, binfo, "bolt")
	CombatSounds.play("crossbow_fire", from)
	loaded = false
	_move = CombatMoves._m("aim_xbow", "fire_xbow", 0.0, 0.05, 0.12, 0.15, 1.0, 0, 0, {"lunge": -1.0})
	_phase = 1
	_t = 0.0
	_set_state(State.ATTACK)
	_set_pose(CombatMoves.pose("fire_xbow"), 40.0)
	struck.emit(_move)


func _start_reload() -> void:
	reload_left = weapon.reload_time / _speed()
	CombatSounds.play("crossbow_reload", body.global_position + Vector3(0, 1.1, 0))
	_set_state(State.RELOAD)
	_set_pose(CombatMoves.pose("reload_xbow"), 12.0)


func _start_draw() -> void:
	if not has_arrows():
		_out_of_arrows()
		return
	draw_amount = 0.0
	_face_target_now()
	_set_state(State.DRAW)
	_set_pose(CombatMoves.pose("draw_bow", CombatMoves.STANCE), 14.0)
	CombatSounds.play("bow_draw", body.global_position + Vector3(0, 1.3, 0))


func _tick_draw(delta: float) -> void:
	draw_amount = minf(draw_amount + delta / maxf(weapon.bow_draw_time, 0.1), 1.0)
	_stamina_wait = 0.5
	if _buffer == "dodge":
		draw_amount = 0.0
		_try_dodge()
		return
	if hold_attack:
		return
	if draw_amount < 0.15:
		_set_state(State.IDLE)
		return
	var from := muzzle_position()
	var power := 0.35 + 0.65 * draw_amount
	_use_arrow()
	_spend_blow(weapon.stamina_cost)
	var ainfo := {
		"type": weapon.damage_type, "poise": weapon.poise * power, "projectile": true,
		"crit": draw_amount >= 1.0 and randf() < weapon.crit_chance * 2.0,
	}
	WeaponEffects.before_hit(weapon, ainfo)
	ainfo["weapon_data"] = weapon
	var arrow_speed := weapon.bolt_speed * (0.6 + 0.4 * draw_amount)
	Projectile.fire(body, from, _aim_dir(from, arrow_speed, Projectile.DROP.arrow), arrow_speed, weapon.damage * power, ainfo, "arrow")
	CombatSounds.play("bow_release", from)
	draw_amount = 0.0
	_move = CombatMoves._m("draw_bow", "loose_bow", 0.0, 0.05, 0.14, 0.2, 1.0, 0, 0, {"lunge": 0.0})
	_phase = 1
	_t = 0.0
	_set_state(State.ATTACK)
	_set_pose(CombatMoves.pose("loose_bow", CombatMoves.STANCE), 40.0)
	struck.emit(_move)


func _release_spell(m: Dictionary) -> void:
	var dmg := weapon.damage * float(m.mult)
	var info := {"type": weapon.damage_type, "poise": weapon.poise * float(m.poise), "projectile": true,
		"crit": randf() < weapon.crit_chance}
	WeaponEffects.before_hit(weapon, info)
	info["weapon_data"] = weapon
	match str(m.get("spell", "bolt")):
		"nova":
			var center := body.global_position + Vector3(0, 0.2, 0)
			var radius: float = m.get("radius", 5.0)
			CombatFX.nova(body, center, radius, weapon.spell_color)
			CombatSounds.play("nova", center)
			for n in get_tree().get_nodes_in_group("damageable"):
				if n == body or not (n is Node3D):
					continue
				var to: Vector3 = (n as Node3D).global_position - center
				if to.length() <= radius and absf(to.y) < 2.5 and not Cover.hides(n, center + Vector3.UP, body):
					var i2 := info.duplicate()
					i2["projectile"] = false
					i2["knockback"] = Vector3(to.x, 0, to.z).normalized() * 6.0
					i2["stagger"] = true
					i2.erase("weapon_data")
					var nd := Combat.deal_damage(body, n, dmg * (1.0 - 0.4 * to.length() / radius), i2)
					WeaponEffects.after_hit(body, n, weapon, nd, i2)
		"lance":
			var from := muzzle_position()
			Projectile.fire(body, from, _aim_dir(from, weapon.bolt_speed * float(m.get("speed", 2.0))), weapon.bolt_speed * float(m.get("speed", 2.0)),
				dmg, info.merged({"heavy": true, "stagger": true}), "lance", weapon.spell_color)
		_:
			var from2 := muzzle_position()
			Projectile.fire(body, from2, _aim_dir(from2, weapon.bolt_speed), weapon.bolt_speed, dmg, info, "orb", weapon.spell_color, lock_target)


# --- defence -------------------------------------------------------------------

func _try_dodge() -> void:
	_buffer = ""
	if state == State.DEAD:
		return
	if stamina <= 0.0:
		_refuse()
		return
	_spend(DODGE_STAMINA * SkillRuntime.dodge_cost_mult(body))
	var dir: Vector3 = body.get("move_intent") if body.get("move_intent") != null else Vector3.ZERO
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = -forward()   # step back, eyes on the foe
	else:
		if body is Adventurer and (body as Adventurer).leap_way() != Vector3.ZERO:
			dir = (body as Adventurer).leap_way()      # in the air it is a tumble the way they fly anyhow
		body.rotation.y = atan2(-dir.x, -dir.z)   # turn into it, whichever way: a real roll
	_dodge_vel = dir.normalized() * DODGE_SPEED
	_move = {}
	_combo = 0
	_set_state(State.DODGE)
	_set_pose(CombatMoves.pose("dodge"), 22.0)
	if body.is_inside_tree() and body.get_parent() is Node3D:
		MobFx.dust(body.get_parent(), body.global_position + Vector3(0, 0.1, 0), Color(0.78, 0.74, 0.68), 0.35, 7)
		CombatSounds.play("swing_light", body.global_position + Vector3(0, 0.6, 0), {"pitch": 0.62, "volume_db": -7.0})


## True while a roll passes through blows (HUD, tests, NPCs).
func is_untouchable() -> bool:
	return state == State.DODGE and _state_time >= DODGE_IFRAMES.x and _state_time <= DODGE_IFRAMES.y


## Called by Combat.deal_damage before damage lands. Returns what gets through.
func defend(amount: float, attacker: Node, info: Dictionary) -> float:
	if state == State.DEAD or (state == State.YIELD and not begging):
		info["refused"] = true
		return 0.0
	var now := Combat.now_msec()
	var unblockable: bool = info.get("unblockable", false)
	# Timing is in game time (the state clock), so hit-stop, slow frames and
	# fast simulations can't stretch or shrink the dodge and parry windows.
	# A roll goes through anything that swings or bursts, crimson blows most of
	# all. Not through poison already in you, a grip already closed, or a riposte.
	if is_untouchable() and not info.get("dot", false) and not info.get("undodgeable", false) and not info.get("riposte", false):
		info["dodged"] = true
		CombatFX.glint(body, Color(0.7, 0.85, 1.0))
		if _state_time <= CombatDepth.PERFECT_DODGE_SEC and not info.get("dot", false):
			info["perfect_dodge"] = true
			stamina = minf(stamina + 12.0, max_stamina)
			CombatDepth.grant_focus(body)
			CombatSounds.play("perfect_dodge", body.global_position + Vector3(0, 1.2, 0))
			if Combat.is_local_player(body):
				Combat.slow_time(0.3, 0.28, body.get_tree())
		return 0.0
	if (state == State.BLOCK or (state == State.READY and _guard_kept)) and not unblockable and _facing(attacker):
		var parry_ok: bool = state == State.BLOCK and (not info.get("projectile", false) or offhand != null)
		var in_time: bool = parry_ok and _state_time * 1000.0 <= PARRY_WINDOW_MSEC + SkillRuntime.parry_bonus_ms(body)
		if in_time and not _guard_rested:
			info["hasty_guard"] = true
		elif in_time:
			info["parried"] = true
			_guard_parried = true
			stamina = minf(stamina + 15.0, max_stamina)
			_last_action_msec = now
			_set_pose(CombatMoves.pose("parry"), 40.0)
			CombatFX.glint(body, ArtStyle.PALETTE.gold)
			return 0.0
		var red: float = offhand.block_reduction if offhand else weapon.block_reduction
		red = minf(red + SkillRuntime.block_bonus(body), 0.95)
		_spend(amount * (1.25 - red) * float(info.get("guard_break", 1.0)))
		info["blocked"] = true
		_last_action_msec = now
		if stamina <= 0.0:
			info["guard_broken"] = true
			stagger(1.1, Vector3.ZERO)
			return amount * 0.6
		return amount * (1.0 - red)
	return amount


func _facing(attacker: Node) -> bool:
	if not (attacker is Node3D):
		return true
	var to: Vector3 = (attacker as Node3D).global_position - body.global_position
	to.y = 0.0
	if to.length() < 0.1:
		return true
	return rad_to_deg(forward().angle_to(to.normalized())) < 80.0


## After damage landed (Combat calls this).
func on_hit(dealt: float, _attacker: Node, info: Dictionary) -> void:
	_last_action_msec = Combat.now_msec()
	if state == State.DEAD:
		return
	if not info.get("dot", false) and not info.get("blocked", false) and (info.get("heavy", false) or info.get("crit", false) or randf() < 0.45):
		CombatSounds.breath(body, "hurt")
	var kb: Vector3 = info.get("knockback", Vector3.ZERO)
	var poise_before := poise
	poise -= float(info.get("poise", dealt))
	var thrown: bool = info.get("stagger", false) and state != State.ATTACK
	if thrown and info.get("projectile", false) and Combat.is_local_player(body):
		# One bolt may stop you; the next ones in a row may not, or nobody could run from a wand.
		if Combat.now_msec() < _steady_until:
			thrown = false
		else:
			_steady_until = Combat.now_msec() + STEADY_MSEC
	if poise <= 0.0 or thrown:
		# Worn down (not one blow from a full stance): an opening (CombatDepth).
		if poise <= 0.0 and poise_before < max_poise * 0.98:
			info["poise_broken"] = true
		poise = max_poise
		stagger(0.55 if not info.get("heavy", false) else 0.8, kb)
	elif kb.length() > 0.0:
		_push = kb * 0.6
		_push_w = 0.6


## Knocked off balance: can't act for `seconds`.
func stagger(seconds: float, knockback: Vector3) -> void:
	if state == State.DEAD or state == State.YIELD:
		return
	if state == State.DODGE:
		_forget_blow()
	_t = seconds
	_push = knockback
	_push_w = 1.0 if knockback.length() > 0.0 else 0.0
	draw_amount = 0.0
	_set_state(State.STAGGER)
	_set_pose(CombatMoves.pose("stagger"), 30.0)


func _on_died(killer: Node) -> void:
	begging = false
	held = false
	_set_state(State.DEAD)
	lock_target = null
	_set_pose(CombatMoves.pose("fallen"), 9.0)
	rest = GroundRest.new(body)
	Combat.on_death(body as Node3D, killer)


## The body comes to rest on the slope it fell on.
func _lie(delta: float) -> void:
	var look: Node3D = body.get("look")
	if rest == null or look == null or body.get("swimming") == true or not (body.is_on_floor() or rest.lying > 0.0):
		return
	if rest.settled():
		return
	if look.get("lain"):           # shoved after all
		look.lain = false
	var rig := look.get_node_or_null("Rig") as Node3D
	var spots := PackedVector3Array()
	if rig:
		var inv := rig.global_transform.affine_inverse()
		for key in ["head", "hips", "hand_l", "hand_r", "ankle_l", "ankle_r"]:
			var joint: Node3D = look.get_slot(key)
			if joint:
				spots.append(PoseDriver.level(rig) * (inv * joint.global_position))
	rest.tick(delta, smoothstep(0.3, PoseDriver.DEATH_BUCKLE + PoseDriver.DEATH_FALL, _state_time), spots, 0.2)


func _on_revived() -> void:
	begging = false
	rest = null
	_set_state(State.IDLE)
	stamina = max_stamina
	mana = max_mana
	poise = max_poise
	_pose_target = {}


## Moved along at this speed for a moment, whatever they are doing.
func nudge(v: Vector3) -> void:
	_push = v
	_push_w = 1.0


## Down on one knee, begging (true) or back on their feet (false). In deep water there is nothing to kneel on.
func kneel(on: bool, pose := "yield") -> void:
	if state == State.DEAD:
		return
	begging = on
	if on:
		lock_target = null
		_move = {}
		_set_state(State.YIELD)
		if body.get("swimming") != true:
			_set_pose(CombatMoves.pose(pose), 10.0)
	elif state == State.YIELD:
		_set_state(State.IDLE)


# --- duels -----------------------------------------------------------------------

func on_duel_started(d: Dictionary) -> void:
	_duel = d
	hold_attacks_until_msec = Combat.now_msec() + (0 if d.practice else DUEL_COUNTDOWN_MSEC)
	lock_target = d.b if d.a == body else d.a
	_last_action_msec = Combat.now_msec()


func on_duel_ended(_d: Dictionary, won: bool) -> void:
	_duel = {}
	lock_target = null
	if won:
		health.heal(health.max_health)
	elif state != State.DEAD:
		_set_state(State.YIELD)
		_set_pose(CombatMoves.pose("yield"), 10.0)


# --- movement hooks ------------------------------------------------------------

func _face_target_now() -> void:
	var dir := Vector3.ZERO
	if lock_target and is_instance_valid(lock_target):
		dir = _to_foe()
	elif uses_aim() and aim_point != Vector3.INF:
		dir = aim_point - body.global_position
	else:
		var mi = body.get("move_intent")
		if mi != null and (mi as Vector3).length_squared() > 0.04:
			dir = mi
	dir.y = 0.0
	if dir.length_squared() > 0.01:
		var yaw := atan2(-dir.x, -dir.z)
		# Shooting while locked on, the body follows them all the time (face_dir): no jerk at every shot.
		if lock_target and uses_aim() and Combat.is_local_player(body) and absf(angle_difference(body.rotation.y, yaw)) < FOLLOWS:
			return
		if _rides():      # nor does the horse spin on the spot: it comes round, the rider turns in the saddle
			return
		body.rotation.y = yaw


const FOLLOWS := 1.6      # rad


## Towards the locked foe; for the player's bows and spells towards where the shot will meet it.
func _to_foe() -> Vector3:
	var at := lock_target.global_position
	if uses_aim() and Combat.is_local_player(body):
		at = lead_point(body.global_position, weapon.bolt_speed)
	var to := at - body.global_position
	if _rides():      # near, beside the neck: a blade over the horse's own head hits nobody
		var gap := Combat.gap_to(lock_target, Combat.stand_in(body, lock_target.global_position))
		to = to.rotated(Vector3.UP, FOE_OFF_NECK * (1.0 - smoothstep(3.0, 7.0, gap)))
	return to


var _foe: Node3D      # who this blow is meant for


## Metres left before the weapon's best distance from the foe (less than 0: too
## close). A thrust or a cut that ends inside the other body looks like nothing.
func _room() -> float:
	if _foe == null or not is_instance_valid(_foe) or not weapon.is_melee():
		return 10.0
	return Combat.gap_to(_foe, Combat.stand_in(body, _foe.global_position)) + 0.45 - fighting_distance()


## From the middle of one fighter to the middle of the other: a body and most
## of the weapon.
func fighting_distance() -> float:
	return maxf(weapon.reach * 0.7 + 0.25, 1.05)


## The one being fought: the locked target, or whoever stands nearest ahead.
func _find_foe() -> Node3D:
	if lock_target and is_instance_valid(lock_target):
		return lock_target
	var best: Node3D = null
	var near := 5.0
	for n in get_tree().get_nodes_in_group("damageable"):
		if n == body or not n is Node3D or Combat.is_dead(n) or not Combat.can_harm(body, n):
			continue
		var to: Vector3 = (n as Node3D).global_position - body.global_position
		to.y = 0.0
		var d := Combat.gap_to(n, Combat.stand_in(body, (n as Node3D).global_position))
		if d < near and to.normalized().dot(blow_dir()) > 0.5:
			near = d
			best = n
	return best


func _write_body_hooks(delta: float) -> void:
	if not ("move_scale" in body):
		return
	var scale := 1.0
	var face := Vector3.ZERO
	var push := Vector3.ZERO
	var push_w := 0.0
	match state:
		State.ATTACK, State.CAST:
			scale = 0.12
			face = _to_foe() if _rides() and lock_target and is_instance_valid(lock_target) else forward()
			face.y = 0.0
			var lunge: float = _move.get("lunge", 0.0)
			var room := _room()
			if _phase == 1 and lunge != 0.0 and room > 0.0:
				push = blow_dir() * minf(lunge * 2.2, room / maxf(delta, 0.01))
				push_w = 1.0
			elif _phase == 0 and room < -0.15 and state == State.ATTACK:      # chest to chest nobody can swing: a step back
				push = blow_dir() * maxf(room * 6.0, -2.6)
				push_w = 0.9
			elif _phase >= 2:
				scale = 0.0 if _phase == 2 else 0.35
		State.DRAW, State.RELOAD, State.READY:
			scale = 0.45
		State.BLOCK:
			scale = 0.45
		State.DODGE:
			var k := 1.0 - clampf(_state_time / DODGE_TIME, 0.0, 1.0)
			push = _dodge_vel * (0.35 + 0.65 * k)
			push_w = 1.0
			face = _dodge_vel.normalized() if _dodge_vel.dot(forward()) > -0.3 * DODGE_SPEED else forward()
		State.STAGGER:
			scale = 0.0
		State.YIELD, State.DEAD:
			scale = 0.0
	if _push_w > 0.0 and state != State.DODGE:
		push = _push
		if state == State.IDLE and Combat.is_local_player(body):
			# A blow from behind or the side doesn't brake you when you run, only one from the front.
			var way := Vector3(body.velocity.x, 0.0, body.velocity.z)
			var along := push.dot(way.normalized())
			if along >= 0.0 and along < way.length():
				push += way.normalized() * (way.length() - along)
		push_w = maxf(push_w, _push_w)
		_push_w = move_toward(_push_w, 0.0, delta * 3.0)
		_push = _push.move_toward(Vector3.ZERO, delta * 12.0)
	if sip and sip.busy() and state == State.IDLE:
		scale = SIP_PACE
	# Locked on or aiming: always face the target while moving (strafe).
	if face == Vector3.ZERO and state not in [State.DODGE, State.DEAD, State.YIELD, State.STAGGER]:
		if lock_target and is_instance_valid(lock_target):
			face = _to_foe()
		elif uses_aim() and want_block and aim_point != Vector3.INF:
			face = aim_point - body.global_position
		elif state in [State.DRAW] and aim_point != Vector3.INF:
			face = aim_point - body.global_position
		face.y = 0.0
	if Combat.now_msec() < slow_until_msec:
		scale *= 0.5
	body.move_scale = scale
	body.push_velocity = push
	body.push_weight = push_w
	body.face_dir = face


# --- pose ------------------------------------------------------------------------

# Bodies are animated by the look's PoseDriver (scripts/characters/anim/). Combat
# only says which pose to strike and how fast; the driver adds the springs,
# overlap, two-hand grips, hit flinches, rolls and deaths.

func _set_pose(p: Dictionary, rate: float) -> void:
	_pose_target = p
	_pose_rate = rate
	var d := _driver()
	if d:
		d.set_pose(p, rate)


## Something the hands do outside a fight (stroking an animal). A fight, a
## guard or another pose takes over at once.
func gesture(p: Dictionary, seconds: float, rate := 7.0) -> void:
	if state != State.IDLE:
		return
	_set_pose(p, rate)
	_pulling_until = Combat.now_msec() + int(seconds * 1000.0)


func _driver() -> PoseDriver:
	var look = body.get("look") if body else null
	if look == null or not is_instance_valid(look) or not look.has_method("get_driver"):
		return null
	return look.get_driver()


func _process(_delta: float) -> void:
	var d := _driver()
	if d == null or not d.look.anim_frame:
		return
	# Idle: guard pose while fighting, nothing while exploring (soft BotW body).
	var want_w := 1.0
	if state == State.IDLE:
		if Combat.now_msec() < _pulling_until:
			pass
		elif in_combat() and weapon and not arms_away():
			if _pose_target.is_empty() or _pose_target.get("_guard", "") != weapon.kind:
				var g := CombatMoves.pose(CombatMoves.guard_pose(weapon))
				g["_guard"] = weapon.kind
				_set_pose(g, 14.0 if Combat.now_msec() < _pulling_until + 400 else 8.0)
			var spd := Vector2(body.velocity.x, body.velocity.z).length()
			want_w = clampf(1.0 - spd / 12.0, 0.55, 0.9)
		else:
			want_w = 0.0
	elif state == State.BLOCK:
		if _pose_target.get("_block", false) == false and Combat.now_msec() - _block_msec > 90:
			var bp := CombatMoves.pose("block_shield" if offhand else "block")
			bp["_block"] = true
			_set_pose(bp, 24.0)
	if _pose_target.is_empty() and d._target.size() > 0 and state != State.DEAD:
		d.clear()   # revived or reset
	d.weight = want_w

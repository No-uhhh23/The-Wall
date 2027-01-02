class_name Mob
extends CharacterBody3D
## A monster: stats, a simple brain, attacks, and the shared damage interface.
##
##     var m := Mob.create(&"hollow_stalker", 2)   # id from MobCatalog, level
##     add_child(m); m.global_position = p; m.home = p
##
## Interface other systems use (agreed with the combat thread):
##   groups "mobs" and "damageable"; vars max_health, health, faction,
##   take_damage(amount, source, info), is_dead(), signals damaged(amount,
##   source) and died(mob). Mobs hurt things through Combat.deal_damage(mob,
##   target, amount, info) when scripts/combat/combat.gd exists, otherwise by
##   calling target.take_damage directly.
##
## Brain: IDLE <-> WANDER near home; notices a player (by temperament) ->
## ALERT (a short roar pose) -> CHASE -> ATTACK; STAGGER when its poise
## breaks or a player parries; RETURN home (healing) when led too far.

signal damaged(amount: float, source: Node)
signal died(mob: Mob)
signal attack_landed(target: Node, amount: float)
signal attack_began(attack: Dictionary)

enum State { IDLE, WANDER, ALERT, CHASE, ATTACK, STAGGER, RETURN, DEAD }
const STATE_NAMES := ["idle", "wander", "alert", "chase", "attack", "stagger", "return", "dead"]

@export var mob_id: StringName = &"thornback_boar"
@export var level := 1

var def: Dictionary
var display_name := ""
var max_health := 50.0
var health := 50.0
var faction := "monster"
var is_boss := false
var flying := false
var _low_t := 0.0       # seconds a flyer keeps low after a dive
var _lunging := false   # set during an attack's lunge (flyers take its speed at once)
var home := Vector3.ZERO
## Where a travelling squad wants this one right now (mob_squads.gd); INF = it
## wanders round home like any other.
var march := Vector3.INF
var state: State = State.IDLE
var target: Node3D
var rig: MobRig
## Optional (x, z) -> ground height. Flyers use it; the spawner sets it.
var ground_height: Callable
## Seconds a corpse stays before sinking away.
var corpse_time := 8.0
## Off = the mob only does what it is told (gallery, cutscenes, tests).
var ai_enabled := true
## The other player's game leads it, and here it is only shown (scripts/net/friend_mob.gd).
var afar := false
## Guards (castle garrisons) hold their post instead of wandering, so archers
## stay up on the walls until something comes for them.
var stay_put := false
## Which way a guard looks at its post (rad); NAN: wherever it happens to.
var post_yaw := NAN
var lookout := false                # posted on a wall: it looks and shoots over the battlements
## Nose down in what lies before it while it stands idle (the lost camp).
var picks_over := false
## 1: crouched at the fire until something comes (RimLife.make_camp).
var at_ease := 0.0
## Those who get up with it when one of them sees you.
var rouses: Array = []
## Set before it is built: 0.55 makes a calf of it.
var growth := 1.0

var _damage_mult := 1.0
var _attack: Dictionary = {}
var _attack_t := 0.0
var _attack_struck := false
var _vain_at := 0                  # msec: since when it can't get at somebody up on a rock (_mind_perch)
var _vain_near := 0.0
var _perch := Vector3.INF          # where they stood when it gave up
var _hide_at := Vector3.INF        # where it waits, out of their sight if it can
var _hide_t := 0.0
var _hides := HIDES
var _hide_safe := false
var _hide_round := 0.0             # -1, 1: which way round the rock it hides behind
var _covered := false              # its prey stands behind a rock (_think): walk round it
var _balked := Vector3.INF         # where its prey stood when a charge ended at a wall: not again until it has moved
var _rush_from := Vector3.ZERO      # where a charge was at the last look (_rush_meets)
var _attack_hit := false
var _breath_tick := 0.0
var _cooldowns := {}
var _state_t := 0.0
var _think_t := 0.0
var _watch := NAN
var _wander_to := Vector3.ZERO
var _poise := 20.0
var _poise_regen_t := 0.0
var _last_yaw := 0.0
var _hover_t := 0.0
var _plate_t := 0.0
var _rng := RandomNumberGenerator.new()

# --- Fighting smarter (Dec 18) ----------------------------------------------
## Elite affix ("" = an ordinary monster). Set before add_child (the spawner
## rolls it). See ELITES.
var elite := ""
var title := ""             # a name of its own (quests)
## Below ENRAGE_AT of its health a boss (or any "enrage": true monster) roars,
## speeds up and unlocks its "phase": 2 attacks.
var enraged := false
## True while it is actually swinging at or pressing its target. A pack shares
## a target between at most MAX_ENGAGED of these; the rest circle and wait
## for an opening (usually behind you).
var engaged := false
var _tempo := 1.0          # windup and cooldown multiplier (lower = faster)
var _speed_mult := 1.0
var _circle_t := 0.0       # time spent circling, waiting for a slot
var _strafe_dir := 1.0
var _backoff_t := 0.0      # stepping out after an attack
var _evade_t := 0.0        # cooldown on dodging a windup
var _burrowed := false
var _burrow_t := 0.0
var _burrow_fx_t := 0.0
var _attack_landed := false
var _ward := 0.0           # warded elites: shield hit points left
var _ward_t := 0.0
var _ward_mesh: MeshInstance3D
var _aura: CPUParticles3D
## How its body comes to rest on the ground once it is dead (GroundRest).
var rest: GroundRest
var _hazards: Array = []   # delayed ground hits: line spikes, eruptions, death blasts
var _summons: Array = []   # weakrefs to monsters this one called up
var _hurt_t := 99.0        # seconds since something last hurt it
var _yours := false          # the player or someone of theirs has hurt it
var _others := false         # the last blow was a passing traveller's
## Bosses: the fight controller (scripts/bosses/boss_fight.gd). Null for the rest.
var fight: Node
## Somebody else decides where it goes (filch.gd): steer(delta) -> Vector3, bonus_loot(rng) -> Array.
var brain: Node
## A body handed to it instead of the one it would build (mimic_body.gd).
var wears: RefCounted
## What it has swallowed: left behind with its own loot ([{id, count}], gold).
var holds: Array = []
var holds_gold := 0
## Hidden mounts only: how it lies, wakes and flies (MobPoses).
var poses: MobPoses

const MAX_ENGAGED := 2
const SHOT_TURN := {"projectile": 1.0, "blink": 1.5}      # seconds between two such openings at one target
const BLOW_GAP := 0.35          # two blows of a pack never land on one target closer together than this
const BLOW_WAIT := 1.0          # longest a blow is held back for that
const ENRAGE_AT := 0.4
const ELITES := {
	"frenzied": {"label": "Frenzied", "color": Color(1.0, 0.36, 0.18)},
	"juggernaut": {"label": "Juggernaut", "color": Color(0.78, 0.8, 0.9)},
	"vampiric": {"label": "Vampiric", "color": Color(0.85, 0.08, 0.25)},
	"volatile": {"label": "Volatile", "color": Color(1.0, 0.72, 0.2)},
	"warded": {"label": "Warded", "color": Color(0.45, 0.78, 1.0)},
}

static var _combat_script: Script = null
## How far monsters see in this weather (scripts/polish/weather.gd).
static var sight_scale := 1.0
## Shares of its reach ("aggro") at which it notices somebody: see notices().
const SEES_AHEAD := deg_to_rad(60.0)      # to each side of its face
const SEES_BESIDE := 0.6
const SEES_BEHIND := 0.35
const HEARS := 0.25
const HEARS_LOUD := 0.4
const CALLS := 14.0                       # metres its cry carries to the rest of the pack
static var _combat_checked := false


static func create(id: StringName, lvl: int = 1) -> Mob:
	var own: String = MobCatalog.MOBS.get(id, {}).get("own_mob", "")
	var m: Mob = Mob.new() if own == "" else load(own).new()
	m.mob_id = id
	m.level = lvl
	return m


## Building one takes some milliseconds, so it comes in pieces: MobSpawner does
## one a frame before the monster stands anywhere, _ready() whatever is left.
## Needs nothing from the scene. True once all is done.
func build_next() -> bool:
	_built += 1
	match _built:
		1:
			_become()
		2:
			rig = MobRig.new()
			rig.name = "Rig"
			rig.guest = wears
			rig.setup(def)
		3:
			if rig.guest == null:
				MobDetail.dress(rig)
		4:
			if not is_boss and rig.guest == null:   # bosses keep separate parts: their layers break off by stage
				MeshMerge.merge_children(rig)   # 60-90 parts -> a few per pivot (draw calls)
	return _built >= 4


var _built := 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(rig) and rig.get_parent() == null:
		rig.free()      # given up while it was still being built


## Who it is: its kind, size, strength, colours.
func _become() -> void:
	if not MobCatalog.has(mob_id):
		push_warning("Unknown mob '%s'" % mob_id)
		mob_id = MobCatalog.ids()[0]
	def = MobCatalog.get_def(mob_id)
	_rng.randomize()
	display_name = def.get("name", String(mob_id))
	is_boss = def.get("boss", false)
	flying = def.get("flying", false)
	name = "%s_%d" % [String(mob_id), get_instance_id()]
	_vary()
	if growth != 1.0:
		def = def.duplicate()
		def["size"] = float(def.get("size", 1.0)) * growth
		def["health"] = float(def.get("health", 50.0)) * growth * growth
	var lvl_mult := EconomyBalance.mob_hp_mult(level)
	max_health = float(def.get("health", 50.0)) * lvl_mult
	_damage_mult = EconomyBalance.mob_dmg_mult(level) * minf(growth, 1.0)
	_tempo = float(def.get("tempo", 1.0))
	if elite != "" and ELITES.has(elite) and not is_boss:
		_make_elite()
	if title != "":
		display_name = title
	health = max_health
	_poise = def.get("poise", 20.0)


func _ready() -> void:
	while _built < 4:
		build_next()
	# Standing on a player or another body must never carry the mob along: a
	# turning player acted like a spinning platform and flung big monsters
	# (Rimecoil surfacing on its target) tens of metres away.
	platform_on_leave = PLATFORM_ON_LEAVE_DO_NOTHING
	platform_floor_layers = 0
	add_to_group("mobs")
	add_to_group("damageable")
	if is_boss:
		add_to_group("bosses")
		corpse_time = 25.0      # a fallen boss lies a while (tests may shorten it)
	if home == Vector3.ZERO:
		home = global_position

	add_child(rig)
	if elite != "" and ELITES.has(elite) and not is_boss:
		_build_elite_look()
	attack_landed.connect(_on_attack_landed)
	if is_boss:
		fight = load("res://scripts/bosses/boss_fight.gd").attach(self)
	var cs := collision_size()
	var shape := CapsuleShape3D.new()
	shape.radius = cs.x
	shape.height = maxf(cs.y, cs.x * 2.0)
	var col := CollisionShape3D.new()
	col.name = "Shape"
	col.shape = shape
	col.position = Vector3(0, 0.0 if flying else cs.y * 0.5, 0)
	add_child(col)
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.5 * def.get("size", 1.0)
	if flying:
		motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_set_state(State.IDLE)
	_state_t = _rng.randf_range(0.5, 3.0)
	poses = rig.motion.poses if rig.motion else null
	if poses:
		stay_put = true
		poses.lie = 1.0
		poses.lie_goal = 1.0
		poses.asleep = true
	_last_yaw = rotation.y


## Where shots, dust and other effects go: the nearest 3D ancestor. Mobs can
## sit under a plain Node (GateWardens), where get_parent_node_3d() is null.
func _fx_root() -> Node3D:
	var n := get_parent()
	while n and not (n is Node3D):
		n = n.get_parent()
	return n as Node3D if n else get_tree().current_scene as Node3D


func collision_size() -> Vector2:
	return rig.collision_size()


var _parts: MobParts


## Where a shot `wide` metres thick on its way from `a` to `b` touches its head, neck, legs, wings or
## tail as they are held now: {"at", "on": the joint it sits on}, or {} when it passes (MobParts).
func part_hit(a: Vector3, b: Vector3, wide := 0.0) -> Dictionary:
	if rig == null or _burrowed:
		return {}
	if _parts == null:
		_parts = MobParts.new(rig)
	return _parts.touched(a, b, wide)


## The part of it nearest to someone standing at `from`: x how far off, on the
## ground, y in which direction (rad). Long bodies carry their heads far ahead
## of their middle, and whoever stands before the jaws can hit them.
func nearest_part(from: Vector3) -> Vector2:
	var to := _flat(global_position - from)
	var best := Vector2(to.length() - collision_size().x, atan2(to.x, to.z))
	if rig and rig.mouth and not _burrowed:
		var head := _flat(rig.mouth.global_position - from)
		if head.length() - 0.15 * rig.size < best.x:
			best = Vector2(head.length() - 0.15 * rig.size, atan2(head.x, head.z))
	return best


# --- Damage interface ------------------------------------------------------

func is_dead() -> bool:
	return state == State.DEAD


## Called by combat (or anything) to hurt this mob. info may hold
## "knockback": Vector3, "stagger": bool, "poise": float, "crit": bool, "type".
func take_damage(amount: float, source: Node = null, info: Dictionary = {}) -> void:
	if state == State.DEAD or amount <= 0.0 or _burrowed:
		return
	if fight:
		amount = fight.filter_damage(amount)
		if amount <= 0.0:
			return
	if info.get("guarded", false):
		_guard_fx()
	if _ward > 0.0 and not info.get("dot", false):
		var soak := minf(_ward, amount)
		_ward -= soak
		amount -= soak
		_ward_t = 12.0
		if _ward <= 0.0:
			_break_ward()
		if amount <= 0.0:
			_show_plate()
			return
	health = maxf(0.0, health - amount)
	_others = is_instance_valid(source) and source.has_meta("stranger")
	if is_instance_valid(source) and not _others:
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
	if health <= 0.0:
		_die(source, info, amount)
		return
	var kb: Vector3 = info.get("knockback", Vector3.ZERO)
	if kb != Vector3.ZERO:
		var resist := 0.85 if is_boss else (1.0 if elite == "juggernaut" else 0.0)
		velocity += kb * (1.0 - resist) / maxf(float(def.get("size", 1.0)) * 0.7, 0.6)
	if fight == null and not enraged and def.get("enrage", is_boss) and health < max_health * float(def.get("enrage_at", ENRAGE_AT)):
		_enrage()
	# Poise: enough hits in a row (or a heavy one) breaks the current attack.
	var pd: float = info.get("poise", amount)
	if info.get("stagger", false):
		pd += 25.0
	_poise -= pd
	_poise_regen_t = 3.0
	if _poise <= 0.0:
		_poise = def.get("poise", 20.0)
		stagger(fight.BREAK_SEC if fight else (0.9 if is_boss else 0.6))
	if fight:
		fight.on_damaged()
	# Being hit always gets attention.
	if source is Node3D and _valid_target(source as Node3D) and not _shuns(source as Node3D):
		var was_calm := state in [State.IDLE, State.WANDER] or (state == State.RETURN and not _past_leash())
		target = source as Node3D
		if was_calm:
			_call_pack(target)
			_set_state(State.CHASE)


## Interrupts whatever it is doing (used for poise breaks and parries).
func stagger(seconds: float) -> void:
	if state == State.DEAD:
		return
	rig.stop_action()
	rig.hit(0.8)
	var on := velocity.dot(-global_transform.basis.z)
	if on > 0.0 and not _attack.is_empty():      # stopped in mid-lunge, not sliding on through
		velocity += global_transform.basis.z * on
	_attack = {}
	_set_state(State.STAGGER)
	_state_t = seconds


## Once it is dead: true if a passing traveller killed it and nobody of yours
## (you, a companion, your mount) ever hurt it.
func fell_to_others() -> bool:
	return _others and not _yours


## Deaths: the rig picks how it falls (MobDeath) from where the killing blow
## came from and how hard it was; the body is knocked a little away from the
## killer and falls away from them. Beats from the rig raise the dust and the
## monster's death effect when it hits the ground.
func _die(killer: Node = null, info: Dictionary = {}, amount: float = 0.0) -> void:
	_set_state(State.DEAD)
	_state_t = 0.0
	if poses:
		_give_in()
		died.emit(self)
		return
	var side := 0.0
	var from_front := true
	var heavy: bool = info.get("crit", false) or info.get("heavy", false) or info.get("stagger", false) \
		or amount >= max_health * 0.35
	var away := Vector3.ZERO
	if killer is Node3D and is_instance_valid(killer):
		var local := to_local((killer as Node3D).global_position)
		side = 1.0 if local.x >= 0.0 else -1.0
		from_front = local.z <= 0.0
		away = global_position - (killer as Node3D).global_position
		away.y = 0.0
	if not rig.death_beat.is_connected(_on_death_beat):
		rig.death_beat.connect(_on_death_beat)
	rig.die(&"", side, heavy, from_front)
	# A small corpse skids a little away from the blow that killed it.
	if away.length() > 0.01 and not is_boss:
		var push := (4.5 if heavy else 2.5) / maxf(float(def.get("size", 1.0)), 0.8)
		velocity += away.normalized() * push
	remove_from_group("damageable")
	collision_layer = 0
	rest = GroundRest.new(self, ground_height)
	rig.rest = rest
	if is_boss:
		_shake_players(0.25, 40.0)
	_split()
	if elite == "volatile":
		_queue_death_blast()
	if _aura:
		_aura.emitting = false
	if _ward_mesh:
		_ward_mesh.visible = false
	died.emit(self)


## The hidden mounts don't die: beaten, they lie down before you and wait
## (HiddenMounts puts the rest of that moment on `died`).
func _give_in() -> void:
	velocity = Vector3.ZERO
	remove_from_group("damageable")
	rig.stop_action()
	poses.asleep = false
	poses.lie_speed = 0.55
	poses.lie_goal = 1.0
	rig._eye_energy = 1.4
	if is_instance_valid(_aura):
		_aura.emitting = false


## Already beaten the last time you were here: down from the start.
func lie_beaten() -> void:
	_set_state(State.DEAD)
	set_meta("loot_dropped", true)
	_give_in()
	poses.lie = 1.0


## A hidden mount sleeps until somebody comes too near.
func _rest_or_wake() -> void:
	var calm := state == State.IDLE
	if calm and poses.lie_goal == 0.0 and _state_t > 0.0 and _hurt_t < 90.0:
		return                       # home again: it stands a moment first
	poses.lie_goal = 1.0 if calm else 0.0
	poses.asleep = calm
	poses.lie_speed = 0.35 if calm else 1.1


func _on_death_beat(kind: StringName, strength: float) -> void:
	var world := _fx_root() if _fx_root() else self
	var sz := float(def.get("size", 1.0))
	var cs := collision_size()
	var centre := global_position + Vector3(0, cs.y * 0.35, 0)
	var ground := global_position
	match kind:
		&"impact", &"land":
			if _drifts:      # rolls over in the water: no dust there
				WaterWorld.stir(self, clampf(cs.x * 0.4 * strength, 0.3, 1.0))
			elif rig.death_fx != &"shatter" or kind == &"impact":
				var spread := minf(cs.x, cs.y * 0.6) * 1.4 * strength
				if flying:
					spread *= 0.5
				MobFx.dust(world, ground + Vector3(0, 0.1, 0), _dust_color(), spread, int(10 + 10 * strength))
			if strength >= 1.5:
				MobFx.shockwave(world, ground, cs.x * 2.5 + 3.0 * strength, def.colors.get("glow", def.colors.get("eye", Color(1, 0.8, 0.5))))
				_shake_players(0.5 if kind == &"land" else 0.25, 45.0)
			if kind == &"land" and def.has("last_breath"):     # the vent goes up once more
				for i in int(def.last_breath):
					var to := global_position + Vector3(0, 0, randf_range(3.5, 7.0)).rotated(Vector3.UP, TAU * i / int(def.last_breath) + randf())
					var from := centre + Vector3(0, cs.y * 0.4, 0)
					target = null
					MobProjectile.fire(world, self, from, to, 1.0, 12.0 * _damage_mult, {"type": &"fire"}, "bomb", def.colors.glow)
			if kind == &"land":
				MobFx.death_burst(world, centre, rig.death_fx, def.colors, sz * (1.6 if is_boss else 1.0))
		&"roar":
			_shake_players(0.18, 40.0)
		&"release":
			MobFx.soul_release(world, centre, def.colors.get("glow", def.colors.get("eye", Color(1, 0.9, 0.6))), sz)


## Dust the colour of the ground with a little of the monster in it.
func _dust_color() -> Color:
	return Color(0.66, 0.6, 0.52).lerp(def.colors.get("skin", Color.GRAY), 0.25)


## Shakes the camera of players within range (bosses dying).
func _shake_players(amount: float, within: float) -> void:
	if not is_inside_tree():
		return
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node3D) or (p as Node3D).global_position.distance_to(global_position) > within:
			continue
		var pci := (p as Node).get_node_or_null("PlayerCombatInput")
		if pci and "_shake" in pci:
			pci.set("_shake", maxf(float(pci.get("_shake")), amount))


## Monsters with "splits": {"into": id, "count": n} burst into smaller ones.
func _split() -> void:
	var sp: Dictionary = def.get("splits", {})
	if sp.is_empty() or not MobCatalog.has(StringName(sp.get("into", ""))):
		return
	var parent := get_parent()
	if parent == null:
		return
	var n := int(sp.get("count", 2))
	for i in n:
		var child := Mob.create(StringName(sp.into), level)
		var a := TAU * (float(i) / n) + _rng.randf_range(-0.4, 0.4)
		var off := Vector3(cos(a), 0, sin(a)) * collision_size().x * 1.2
		child.home = home
		child.ground_height = ground_height
		parent.call_deferred("add_child", child)
		child.set_deferred("global_position", global_position + off + Vector3(0, 0.3, 0))
		child.set_deferred("velocity", off.normalized() * 5.0 + Vector3(0, 4.0, 0))
		if is_instance_valid(target):
			child.set_deferred("target", target)


## Rolls this mob's loot table: [{ "id": String, "count": int }].
## Items are names only for now; the gear/loot systems decide what they are.
func roll_loot() -> Array:
	var out: Array = []
	for roll in (2 if elite != "" else 1):     # elites roll their table twice
		var table: Array = def.get("loot", [])
		var parts: Array = []
		for entry in table:
			if _rng.randf() < EconomyBalance.loot_chance(self, String(entry[0]), float(entry[1])):
				parts.append(String(entry[0]))
		if parts.is_empty() and not is_boss:
			var sure := EconomyBalance.sure_part(table, _rng.randf())
			if sure != "":
				parts.append(sure)
		for part: String in parts:
			out.append({"id": part, "count": EconomyBalance.part_count(level, _rng.randf())})
		out.append_array(LootTables.monster_bonus(self, _rng))  # region loot (scripts/loot/)
	out.append_array(holds)
	for more: Node in [fight, brain]:
		if more:
			out.append_array(more.bonus_loot(_rng))
	return out


# --- Brain -----------------------------------------------------------------

const FAR_OFF := 60.0
var _steps := 1              # far off and at peace: this many ticks in one
var _step_t := 0


## Nobody near enough to tell: idle or wandering monsters move in longer steps.
func _far_steps() -> int:
	if is_boss or not state in [State.IDLE, State.WANDER] or _hurt_t < 4.0 or not is_inside_tree():
		return 1
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 1
	var d2 := cam.global_position.distance_squared_to(global_position)
	return 1 if d2 < FAR_OFF * FAR_OFF else (3 if d2 < 14400.0 else 5)


func _physics_process(delta: float) -> void:
	_step_t += 1
	if _step_t < _steps:
		return
	_step_t = 0
	delta *= _steps
	_physics_step(delta)
	_steps = _far_steps()


func _physics_step(delta: float) -> void:
	_state_t -= delta
	if _poise_regen_t > 0.0:
		_poise_regen_t -= delta
	elif fight == null and _poise < def.get("poise", 20.0):
		_poise = def.get("poise", 20.0)
	for k in _cooldowns.keys():
		_cooldowns[k] = float(_cooldowns[k]) - delta
	if not _hazards.is_empty():
		_update_hazards(delta)
	_evade_t -= delta
	_backoff_t -= delta
	_hide_t -= delta
	_hurt_t += delta
	if elite == "warded" and _ward <= 0.0 and state != State.DEAD:
		_ward_t -= delta
		if _ward_t <= 0.0:
			_raise_ward()

	if state == State.DEAD:
		_physics_dead(delta)
		return
	if poses:
		_rest_or_wake()

	_think_t -= delta
	if _think_t <= 0.0 and ai_enabled:
		_think_t = _rng.randf_range(0.2, 0.35)
		_think()

	if _shunned != null:
		_stay_away(delta)
	var desired := Vector3.ZERO
	var speed_walk: float = def.get("walk", 2.0)
	var speed_run: float = def.get("run", 6.0)
	var face: Variant = null
	match state if brain == null else State.DEAD:      # none of these: its brain steers it
		State.IDLE:
			rig.ease_goal = at_ease
			if picks_over:
				rig.graze_goal = 1.0
			if is_finite(_watch):
				rotation.y = lerp_angle(rotation.y, _watch, clampf(delta * 1.4, 0.0, 1.0))
			if march != Vector3.INF and ai_enabled:
				if _flat(march - global_position).length() > 1.8:
					_set_state(State.WANDER)
			elif _state_t <= 0.0 and ai_enabled:
				if stay_put:
					_state_t = _rng.randf_range(2.0, 5.0)
					if is_finite(post_yaw):      # back to its watch
						_watch = post_yaw + _rng.randf_range(-0.35, 0.35)
				else:
					_pick_wander()
		State.WANDER:
			if march != Vector3.INF:
				_wander_to = march
				_state_t = 1.0
			var to := _flat(_wander_to - global_position)
			if march != Vector3.INF and to.length() > 5.0:
				speed_walk = lerpf(speed_walk, speed_run, clampf((to.length() - 5.0) / 8.0, 0.0, 0.75))   # catch up with the column
			if to.length() < 1.0 or _state_t <= 0.0:
				_set_state(State.IDLE)
				_state_t = _rng.randf_range(2.0, 6.0)
			else:
				desired = to.normalized() * speed_walk
		State.ALERT:
			if is_instance_valid(target):
				face = target.global_position
			if _state_t <= 0.0:
				_set_state(State.CHASE)
		State.CHASE:
			if not _valid_target(target):
				target = null
				_set_state(State.RETURN)
			elif _leashed():
				target = null
				_set_state(State.RETURN)
			else:
				var to := _flat(_at(target) - global_position)
				var dist := to.length()
				var hiding := _hide_at.is_finite()
				var stalking := not hiding and _stalks(dist)
				var waiting := hiding or stalking or _must_wait(dist)
				var a: Dictionary = {} if (waiting or _backoff_t > 0.0 or (fight and fight.resting())) else _choose_attack(dist)
				engaged = not waiting and dist < _closest_range() + 2.5
				if not a.is_empty():
					_circle_t = 0.0
					_start_attack(a)
				elif _backoff_t > 0.0:
					# Stepping out after a blow: a gap to punish, or to breathe.
					desired = (-to.normalized() + _tangent(to) * 0.6).normalized() * speed_walk * 1.6
					face = target.global_position
				elif hiding:
					var away := _flat(_hide_at - global_position)
					if away.length() > 0.5 and _hide_t > _hides:
						desired = away.normalized().rotated(Vector3.UP, 1.1 * _hide_round) * speed_run
					else:      # it paces there and never takes its eyes off you
						_hide_t = minf(_hide_t, _hides)
						desired = _tangent(to) * speed_walk * (0.0 if _hide_safe else 0.6 * signf(sin(_hide_t * 1.6)))
						face = target.global_position
					if desired != Vector3.ZERO and (_edge_ahead(desired.normalized()) or _edge_ahead(_flat(velocity).normalized())):
						desired = Vector3.ZERO      # over no cliff for a few arrows
						velocity = Vector3(0, velocity.y, 0)
						_hide_t = minf(_hide_t, _hides)
						_hide_at = global_position
				elif waiting:
					desired = _circle(to, dist, _closest_range() + (4.5 if stalking else 3.2), speed_run * 0.62 if stalking else speed_walk * 1.5)
					face = target.global_position
				elif _covered:
					desired = _round_it(to, dist) * speed_run * 0.8
					face = target.global_position
				elif def.has("kite"):
					desired = _kite(to, dist, speed_run)
					face = target.global_position
				else:
					var back := _standoff_range()
					if back > 0.0:
						# Every attack needs some distance (a vulture's dive, a
						# charge): keep to that ring instead of parking on top.
						if dist < back and _low_t <= 0.0:
							desired = -to.normalized() * speed_run * 0.7
						elif dist > back + 2.0:
							desired = to.normalized() * speed_run
						else:
							desired = _tangent(to) * speed_walk * 1.2
					else:
						var stop := _stand_range()
						if dist > stop:
							desired = to.normalized() * speed_run
						elif dist < _ahead("rest") + CHEST:
							# Its head is in the other's chest: give ground.
							desired = (_tangent(to) * 0.5 - to.normalized()).normalized() * speed_walk * 1.3
						elif dist < stop * 0.5:
							desired = _tangent(to) * speed_walk
					face = target.global_position
				desired *= _speed_mult
		State.ATTACK:
			desired = _update_attack(delta)
		State.STAGGER:
			if _hide_at.is_finite() and is_on_floor() and velocity.length() > 0.5 and _edge_ahead(_flat(velocity).normalized()):
				velocity = Vector3(0, velocity.y, 0)      # hit on the way to its hiding place: it stumbles, but over no edge
			if _state_t <= 0.0:
				_set_state(State.CHASE if _valid_target(target) else State.RETURN)
		State.RETURN:
			var to := _flat((_refuge if _shunned != null and not is_boss else home) - global_position)
			if _hurt_t > 4.0 and _shunned == null:
				# Heals on the way home, but never while someone is still shooting it.
				health = minf(max_health, health + max_health * 0.15 * delta)
			if to.length() < (2.0 if _legs.is_empty() else 3.0):
				if _shunned != null and not _legs.is_empty():
					_refuge = _legs[0]
					_legs.remove_at(0)
				else:
					_set_state(State.IDLE)
					_state_t = _rng.randf_range(1.0, 3.0)
			else:
				desired = to.normalized() * speed_run * (0.8 if _shunned == null else 1.0)

	if brain:
		desired = brain.steer(delta)
	_move(desired, face, delta)
	if state in [State.CHASE, State.ATTACK, State.STAGGER] and not flying:
		_shoulder_out(delta)
	_update_plate(delta)


## Nobody stands inside its head: whoever does is pushed out ahead of it. (Its
## collision is a capsule round its middle; long bodies reach far past that.)
func _shoulder_out(delta: float) -> void:
	if _burrowed or not _valid_target(target) or not target is CharacterBody3D:
		return
	if target.get("mount") != null:
		_stand_off(delta)
		return
	var fwd := -global_transform.basis.z
	var to := _flat(target.global_position - global_position)
	var along := to.dot(fwd)
	var inside := _ahead("rest") + CHEST - along
	if along <= 0.0 or inside < 0.05 or absf(target.global_position.y - global_position.y) > collision_size().y:
		return
	var wide := 0.25 * rig.size + CHEST
	if to.length_squared() - along * along > wide * wide:
		return
	var c := Combat.combatant_of(target)
	if c and c.state == Combatant.State.DODGE:
		return
	(target as CharacterBody3D).move_and_collide(fwd * minf(inside * 6.0, 3.5) * delta)


## Its prey, or the edge of the animal under it (Combat.stand_in).
func _at(who: Node3D) -> Vector3:
	return Combat.stand_in(who, global_position)


## From a rider's mount it is the one that gives way: neither its head nor its body stands in the horse.
func _stand_off(delta: float) -> void:
	if absf(target.global_position.y - global_position.y) > collision_size().y + 1.0 or (state == State.ATTACK and _attack.has("rush")):
		return
	var out := _flat(global_position - target.global_position)
	if out.length() < 0.05:
		out = target.global_basis.x
	var way := out.normalized()
	var rim := Combat.rim(target, way) + CHEST
	var deep := rim + collision_size().x * 0.85 - out.length()
	if way.dot(global_transform.basis.z) > 0.5:      # it faces the rider: its head too
		deep = maxf(deep, rim + _ahead("rest") * 0.9 - out.length())
	if deep > 0.05:
		move_and_collide(way * minf(deep * 6.0, 5.0) * delta)


## Led past its leash. A monster that is still being hurt keeps after the one
## hurting it (kiting a boss with a bow no longer resets it), up to twice
## the leash; past that, or 6 s without a hit, it gives up and goes home.
func _leashed() -> bool:
	var leash := float(def.get("leash", 40.0))
	var d := _flat(global_position - home).length()
	if d <= leash:
		return false
	return d > leash * 2.0 or _hurt_t > 6.0


func _past_leash() -> bool:
	return _flat(global_position - home).length() > float(def.get("leash", 40.0))


func _think() -> void:
	_covered = false
	if state == State.CHASE and _valid_target(target):
		_covered = _flat(_at(target) - global_position).length() < 40.0 and _shielded(target, _outlook(target))
		_maybe_evade()
	if state in [State.CHASE, State.ATTACK, State.STAGGER] and _valid_target(target):      # biting at the rock is trying, too
		if not _is_beyond_me():
			_swum_at = 0
		elif _swum_at == 0:
			_swum_at = Combat.now_msec()
		elif _is_shut_out():
			_turn_away()
			return
		_mind_perch()
	if state in [State.IDLE, State.WANDER] or (state == State.RETURN and not _past_leash()):
		var temper: String = def.get("temperament", "aggressive")
		if temper == "passive":
			return
		var reach: float = def.get("aggro", 20.0) * sight_scale
		if temper == "territorial":
			reach *= 0.55
		if state == State.RETURN:
			reach *= 0.5
		var best: Node3D = null
		var best_d := reach
		for t in _hostiles():
			var dd := global_position.distance_to(t.global_position)
			if dd < best_d and _valid_target(t) and not _shuns(t) and notices(t, reach):
				best = t
				best_d = dd
		if best:
			target = best
			for m in rouses:
				if is_instance_valid(m) and m != self and m.state in [State.IDLE, State.WANDER]:
					(m as Mob).startle_at(best, _rng.randf_range(0.6, 1.2))
			_call_pack(best)
			_set_state(State.ALERT)
			_state_t = 0.75 if not is_boss else 1.4
			if poses and poses.lie > 0.5:          # up on its feet first, then the roar
				_state_t = 2.9
				rig.play(&"alert", 1.25, 0.08, 1.0, 0.4)
			else:
				rig.play(&"alert", 0.25, 0.06, 0.35 if not is_boss else 0.9, 0.25)


## Whether it sees or hears somebody within `reach`. It sees all of it ahead, less beside and behind it, and
## nothing through a wall. It hears through walls, running and fighting further than a walk, but nothing through a
## floor. Bosses and creatures the story counts on know who is there.
func notices(t: Node3D, reach: float) -> bool:
	var d := global_position.distance_to(t.global_position)
	if d > reach:
		return false
	if is_boss or has_meta("story") or (state == State.RETURN and _hurt_t < 20.0):      # it was at your throat just now
		return true
	var who := t as Adventurer
	var loud := who != null and (Combat.now_msec() - who.clashed_ms < 1500 \
			or (who.wants_sprint and _flat(who.velocity).length() > 4.0))
	if d < reach * (HEARS_LOUD if loud else HEARS):
		return not _floor_between(t)
	if poses and poses.lie > 0.5:      # eyes shut
		return false
	var to := _flat(t.global_position - global_position)
	var off := _flat(-global_basis.z).angle_to(to) if to.length() > 0.1 else 0.0
	var share := 1.0 if off < SEES_AHEAD else (SEES_BESIDE if off < PI - SEES_AHEAD else SEES_BEHIND)
	return d < reach * share and not _shielded(t, _outlook(t))


## One of the two is under a floor, a bridge or the roof of a cave that the other stands on.
func _floor_between(t: Node3D) -> bool:
	var a := _breast()
	var b := t.global_position + Vector3.UP
	if absf(a.y - b.y) < 2.5:
		return false
	var low := a if a.y < b.y else b
	return not get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(low, Vector3(low.x, maxf(a.y, b.y), low.z), 1, [get_rid()])).is_empty()


## It cries out: those beside it look up too, if `who` is as near to them as they can see.
func _call_pack(who: Node3D) -> void:
	for n in get_tree().get_nodes_in_group("mobs"):
		var m := n as Mob
		if m == null or m == self or m.is_boss or m.state not in [State.IDLE, State.WANDER] or not m.ai_enabled:
			continue
		if m.global_position.distance_to(global_position) > CALLS or m.def.get("temperament", "aggressive") != "aggressive":
			continue
		if m.global_position.distance_to(who.global_position) < float(m.def.get("aggro", 20.0)) * sight_scale \
				and m._valid_target(who) and not m._floor_between(who) and not m._floor_between(self):
			m.startle_at(who, _rng.randf_range(0.5, 1.0))


## Woken by somebody this close (a mimic): it knows whom it is after at once.
func startle_at(who: Node3D, seconds: float) -> void:
	target = who
	_set_state(State.ALERT)
	_state_t = seconds
	rig.play(&"alert", seconds * 0.3, 0.1, seconds * 0.35, 0.25)


func _hostiles() -> Array:
	var out: Array = get_tree().get_nodes_in_group("players")
	if out.is_empty():
		for n in get_tree().get_nodes_in_group("adventurers"):
			out.append(n)
	if out.is_empty():
		# Before combat adds the "players" group: any body driven by a PlayerController.
		var scene := get_tree().current_scene
		if scene:
			for n in scene.find_children("*", "CharacterBody3D", true, false):
				if n.has_node("PlayerController"):
					out.append(n)
	return out


## Untyped on purpose: a target freed mid-fight (a corpse cleared away) must
## read as "not valid", not stop the game with a type error.
func _valid_target(t) -> bool:
	if t == null or not is_instance_valid(t) or not (t is Node3D) or not t.is_inside_tree():
		return false
	if t == self or t.is_in_group("mobs") or t.has_meta(Combat.KEPT) or t.has_meta(Combat.DOWN):
		return false
	if has_meta(Combat.KEPT) and not Combat.is_local_player(t):      # the first fight is yours, not some traveller's
		return false
	if not Combat.duels.is_empty() and not Combat.duel_of(t).is_empty():      # nobody can touch them until it is settled
		return false
	if "in_safe_zone" in t and t.in_safe_zone:
		return false
	var cs := _combat()
	if cs and _has_static(cs, "is_dead"):
		if cs.call("is_dead", t):
			return false
	elif t.has_method("is_dead") and t.call("is_dead"):
		return false
	return true


func _pick_wander() -> void:
	var r: float = minf(float(def.get("leash", 40.0)) * 0.4, 16.0)
	var a := _rng.randf() * TAU
	_wander_to = home + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(r * 0.3, r)
	if Ways.has_land() and not flying:
		for i in 4:      # not into the side of a hill
			if Ways.clear_walk(global_position, _wander_to):
				break
			a = _rng.randf() * TAU
			_wander_to = home + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(r * 0.3, r)
	_set_state(State.WANDER)
	_state_t = 12.0


func _set_state(s: State) -> void:
	state = s
	rig.ease_goal = 0.0
	rig.graze_goal = 0.0
	engaged = s == State.ATTACK
	if s != State.ATTACK:
		rig.set_breath(false)


## Plays an attack by index without needing a target (gallery and tests).
func preview_attack(index: int) -> void:
	if state == State.DEAD or def.attacks.is_empty():
		return
	_start_attack(def.attacks[index % def.attacks.size()])


func preview_alert() -> void:
	if state == State.DEAD:
		return
	rig.play(&"alert", 0.25, 0.06, 0.9 if is_boss else 0.35, 0.25)


# --- Attacks -----------------------------------------------------------------

func _closest_range() -> float:
	var r := 99.0
	for a: Dictionary in def.attacks:
		if float(a.min_range) <= 0.01:
			r = minf(r, float(a.range))
	return r if r < 99.0 else 2.0


## When no attack works up close, the distance to hang back at (the smallest
## min_range plus a metre). 0 when some attack works at any distance.
func _standoff_range() -> float:
	var r := INF
	for a: Dictionary in def.attacks:
		var m := float(a.min_range)
		if m <= 0.01:
			return 0.0
		r = minf(r, m + 1.0)
	return r if r < INF else 0.0


const CHEST := 0.22       # from the middle of a person to the skin
const BITE := 0.12        # how deep teeth and claws go in

## How far ahead of its middle this body reaches: at "rest", or at the height
## of a blow (MobReach, measured from the skins).
func _ahead(what: String) -> float:
	var row: Dictionary = MobReach.AHEAD.get(mob_id, {})
	return maxf(float(row.get(what, 0.0)) * rig.size, collision_size().x + 0.15)


## Where it stops to fight: near enough for its shortest blow, with its head
## clear of the other.
func _stand_range() -> float:
	var close := _closest_range()
	for a: Dictionary in def.attacks:
		if float(a.min_range) <= 0.01 and float(a.range) <= close:
			close = maxf(close, _farthest(a) - 0.1)
	return maxf(_closest_range() * 0.75, minf(_ahead("rest") + CHEST + 0.45, close))


## From how far a blow is worth starting. Never nearer than its own teeth.
func _farthest(a: Dictionary) -> float:
	var far := float(a.range) + collision_size().x * 0.5
	return maxf(far, _ahead(String(a.id)) + CHEST) if a.kind == "melee" else far


## Metres between the tip of a blow and the skin of the target (less than 0:
## it would end inside). INF when the target isn't in the way: it stepped aside.
func _room_for(a: Dictionary) -> float:
	if not _valid_target(target):
		return INF
	var to := _flat(_at(target) - global_position)
	var ahead := to.dot(-global_transform.basis.z)
	if ahead <= 0.0 or to.length_squared() - ahead * ahead > 0.8:
		return INF
	return ahead - CHEST - _ahead(String(a.id)) + BITE


const PAST_COVER := ["blink", "burrow", "summon", "rain", "line"]      # these find you behind a rock too
const RUSH := 3.0         # m: from this lunge on it is a charge, a pounce or a dive, and hurts where it arrives
const BOSS_RUSH := 8.0    # the shorter ones of bosses are sweeps with a step in them
const RUSH_SPEED := 15.0  # m/s; a boss is faster by half
const PAST := 1.4         # how far it runs on when nobody is in the way any more
const BESIDE := 0.12      # it brushes you, no more

func _rushes(a: Dictionary) -> bool:
	return a.kind == "melee" and float(a.lunge) >= (BOSS_RUSH if is_boss else RUSH)


## The way from here to its prey, at a speed one can still step aside from: a["lunge"] and
## a["strike"] come from it. Asked once when it crouches and again when it sets off.
func _aim_rush(a: Dictionary) -> void:
	if not a.has("rush"):
		a["rush"] = minf(float(a.lunge) / float(a.strike), RUSH_SPEED * (1.5 if is_boss else 1.0))
		a["far"] = float(a.range) + collision_size().x * 0.5
		a["beside"] = collision_size().x + CHEST + BESIDE
	var way := 0.0
	if _valid_target(target):
		way = _flat(_at(target) - global_position).length() - CHEST - _ahead(String(a.id)) + BITE
	way = clampf(way, 0.3, float(a.far) * 1.2)
	a["way"] = way / float(a.rush)      # seconds until it is there
	a["lunge"] = way + PAST
	a["strike"] = float(a.lunge) / float(a.rush)
	a["runs"] = float(a.lunge) + _ahead(String(a.id)) + CHEST      # how long and how wide (to each side) it is dangerous
	_rush_from = global_position


## A rush hurts whoever its head or chest meets on the way: the ground covered since the last look
## counts too, or a fast one would jump over you between two frames.
func _rush_meets(a: Dictionary, t: Node3D, fwd: Vector3) -> bool:
	var to := _flat(_at(t) - global_position)
	var ahead := to.dot(fwd)
	var came := maxf(_flat(global_position - _rush_from).dot(fwd), 0.0)
	return ahead <= _ahead(String(a.id)) + CHEST + 0.1 and ahead >= -came \
			and (to - fwd * ahead).length() <= float(a.beside)


## The feet of a blow made with the body. Winding up it draws back when it
## stands too close, so there is a way to go; striking, it goes as far as its
## teeth or claws need and stops there, not in the middle of the other.
func _blow_step(a: Dictionary, fwd: Vector3, delta: float) -> Vector3:
	var w := float(a.windup)
	var left := w + float(a.strike) - _attack_t
	var room := _room_for(a)
	if _attack_t < w:
		var want := minf(float(a.lunge) * 0.5, 0.7)
		if room >= want or _attack_t < w * 0.12 or _attack_t > w * 0.85:
			return Vector3.ZERO
		return -fwd * minf((want - room) * 6.0, 2.2 + rig.size)
	if left <= 0.0:
		return Vector3.ZERO
	var far := float(a.lunge) / float(a.strike)
	if room == INF:
		return fwd * far
	if a.has("rush"):      # full speed until it is there
		return fwd * clampf(room / delta, 0.0, far)
	# A blow with no lunge of its own still takes the last half step.
	return fwd * clampf(room / maxf(left, delta), 0.0, maxf(far, 0.6 * rig.size / float(a.strike)))


func _choose_attack(dist: float) -> Dictionary:
	var swum := _is_beyond_me()
	var ready: Array = []
	var total := 0.0
	for a: Dictionary in def.attacks:
		if float(_cooldowns.get(a.id, 0.0)) > 0.0:
			continue
		if a.get("follow_only", false):
			continue
		if _covered and not String(a.kind) in PAST_COVER:
			continue
		if _balked.is_finite() and _rushes(a):      # it has run into this rock once
			if _flat(target.global_position - _balked).length() < 2.0:
				continue
			_balked = Vector3.INF
		if fight and not fight.allows(a):
			continue
		if int(a.get("phase", 1)) >= 2 and not enraged:
			continue
		if a.kind == "summon" and _live_summons() >= int(a.get("max", 4)):
			continue
		if dist > _farthest(a) or dist < float(a.min_range):
			continue
		if swum and _is_a_dive(a):
			continue
		if _from_afar(a) and _valid_target(target) and Combat.now_msec() < int(target.get_meta(&"shot_turn", 0)):
			continue
		ready.append(a)
		total += _weight_of(a)
	if ready.is_empty():
		return {}
	var pick := _rng.randf() * total
	for a: Dictionary in ready:
		pick -= _weight_of(a)
		if pick <= 0.0:
			return a
	return ready[0]


func _weight_of(a: Dictionary) -> float:
	if fight:
		return fight.weight(a)
	return float(a.weight) * (1.6 if enraged and int(a.get("phase", 1)) >= 2 else 1.0)


func _attack_by_id(id: String) -> Dictionary:
	for a: Dictionary in def.attacks:
		if String(a.id) == id:
			return a
	return {}


## Shots and blinks at one target take turns, so that a pack never lands them all
## in the same instant. Bosses keep their own time.
func _from_afar(a: Dictionary) -> bool:
	return not is_boss and String(a.kind) in SHOT_TURN


## The others hold their fire until this one's turn is over. With more of them
## about the turns get shorter, so nobody stands idle.
func _take_turn(a: Dictionary) -> void:
	var many := 0
	for m in get_tree().get_nodes_in_group("mobs"):
		if m is Mob and m.target == target and m.state != State.DEAD and m.def.attacks.any(m._from_afar):
			many += 1
	var turn: float = float(SHOT_TURN[String(a.kind)]) * minf(1.0, 3.0 / maxi(many, 1))
	target.set_meta(&"shot_turn", Combat.now_msec() + int(maxf(turn, 0.3) * 1000.0))


## How much longer to wind up so that this blow doesn't land in the same moment
## as another one already on its way to the same target.
func _held_back(a: Dictionary) -> float:
	if is_boss or String(a.kind) in ["blink", "summon", "burrow"]:
		return 0.0
	var takes := float(a.windup)
	var far := maxf(global_position.distance_to(target.global_position) - 1.8, 0.0)      # from its reach to your edge
	if a.get("projectile", "") == "bomb":
		takes += MobProjectile.BOMB_TIME
	elif a.kind == "projectile":
		takes += far / maxf(float(a.speed), 1.0)
	elif a.kind == "line":
		takes += far * 0.043      # its spikes come one after another, see _start_line()
	elif a.kind == "leap":
		takes += float(a.strike)
	elif a.has("way"):
		takes += float(a.way)
	var now := Combat.now_msec()
	var lands := now + int(takes * 1000.0)
	var gap := int(BLOW_GAP * 1000.0)
	# Whoever stands right beside you shares your list: what is meant for them may hit you.
	var one: Node3D = target
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and p.global_position.distance_to(target.global_position) < 4.0:
			one = p
	var due: Array = one.get_meta(&"blows_due", []).filter(func(t: int) -> bool: return t > now - gap)
	due.sort()
	var at := lands
	for t: int in due:
		if absi(at - t) < gap:
			at = t + gap
	at = mini(at, lands + int(BLOW_WAIT * 1000.0))
	due.append(at)
	one.set_meta(&"blows_due", due)
	return (at - lands) / 1000.0


## windup_scale < 1 for a follow-up in a combo (still telegraphed, quicker).
func _start_attack(src: Dictionary, windup_scale := 1.0) -> void:
	if _from_afar(src) and _valid_target(target):
		_take_turn(src)
	var a: Dictionary = src.duplicate()
	a["windup"] = maxf(float(a.windup) * windup_scale * _tempo, 0.18)
	a["recover"] = float(a.recover) * lerpf(1.0, _tempo, 0.5)
	match String(a.kind):
		"leap":
			# Land where the target stands now: the telegraph disc goes there.
			var d := 0.0
			if _valid_target(target):
				d = _flat(_at(target) - global_position).length()
				# It comes down in front of its prey, not on the same spot.
				d -= minf(_ahead("rest") + CHEST, float(a.radius) * 0.6)
			d = clampf(d, float(a.min_range) * 0.5, float(a.range))
			a["offset"] = d
			a["lunge"] = d
		"line":
			a["offset"] = float(a.range) * 0.5
	if fight:
		fight.on_attack_start(a)
	if _rushes(a):
		_aim_rush(a)
	if _valid_target(target):
		a["windup"] = float(a.windup) + _held_back(a)
	_attack = a
	_attack_t = 0.0
	_attack_struck = false
	_attack_hit = false
	_attack_landed = false
	_breath_tick = 0.0
	_set_state(State.ATTACK)
	rig.play(StringName(a.anim), a.windup, a.get("way", a.strike), a.hold, a.recover, a)
	if rig.halo and a.kind == "blink":       # the lamp is thrown wide open: look away
		var tw := rig.halo.create_tween()
		tw.tween_property(rig.halo, "flare", 1.0, float(a.windup)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(rig.halo, "flare", 0.0, 0.25)
	if a.get("projectile", "") == "quill":
		MobFx.rattle(self, float(a.windup))
	if def.get("hushed", false) and a.anim == "dive" and _valid_target(target):
		MobFx.wing_shadow(_fx_root(), target, _ground_y, float(def.shape.span) * rig.size, float(a.windup) + float(a.strike))
	attack_began.emit(a)


## Runs the attack timeline. Returns the velocity the mob wants this frame.
func _update_attack(delta: float) -> Vector3:
	var a := _attack
	if a.is_empty():
		_set_state(State.CHASE)
		return Vector3.ZERO
	if _burrowed:
		return _update_burrow(delta)
	_attack_t += delta
	var w: float = a.windup
	var s: float = a.strike
	var h: float = a.hold
	var r: float = a.recover
	var fwd := -global_transform.basis.z
	var vel := Vector3.ZERO
	_lunging = false
	# Track the target while winding up, then commit.
	if _attack_t < w and _valid_target(target):
		if a.get("rump", false):      # turns its back on you first
			_face(global_position * 2.0 - target.global_position, delta, 7.0)
		else:
			_face(target.global_position, delta, 10.0)
	if not _attack_struck and _attack_t >= w:
		_attack_struck = true
		if a.has("rush"):
			_aim_rush(a)
			s = a.strike
			rig.strike_takes(float(a.way))
		_on_strike()
		if _burrowed:
			return Vector3.ZERO
		if a.kind == "leap" and not flying:
			# Up and over: the arc lands at the end of the strike.
			velocity.y = get_gravity().length() * s * 0.5
	# The lunge happens during the strike.
	if a.kind == "melee" and not flying:
		vel = _blow_step(a, fwd, delta)
		# Straight to its speed, and dead still where it bites.
		_lunging = _attack_t >= w and (vel != Vector3.ZERO or (_attack_t < w + s + 0.06 and _room_for(a) < 0.3))
	elif _attack_t >= w and _attack_t < w + s and float(a.lunge) > 0.0:
		vel = fwd * float(a.lunge) / s
		if flying and a.anim == "dive" and _valid_target(target):
			# Aim the dive at the target: end just past it, at chest height.
			var ahead := _flat(_at(target) - global_position).dot(fwd) - _ahead(String(a.id))
			if ahead > 0.0:      # past you it flies on level
				vel.y = ((target.global_position.y + 0.8) - global_position.y) / maxf(ahead / vel.length(), delta)
		_lunging = true
	if a.kind == "leap" and not _attack_landed and _attack_t >= w + s:
		_attack_landed = true
		var behind := 1.4 if def.has("stalks") and _valid_target(target) and not _looks_at_me(target) else 1.0
		_slam_at(global_position - global_transform.basis.z * 0.4, float(a.radius), float(a.damage) * _damage_mult * behind, float(a.knockback))
		if fight:
			fight.on_land(a)
	if fight:
		fight.update_attack(a, _attack_t)
	# Melee connects during the strike and the first part of the hold.
	if a.kind == "melee" and not _attack_hit and _attack_t >= w and _attack_t < w + s + h * 0.5 + 0.05:
		_melee_check()
		if _attack_hit and a.has("rush"):      # it has arrived
			_attack_t = maxf(_attack_t, w + s)
			vel = Vector3.ZERO
		elif a.has("rush") and is_on_wall() and _attack_t > w + 0.1 and _valid_target(target) \
				and _flat(get_real_velocity()).length() / _steps < float(a.rush) * 0.2:
			_balked = target.global_position
	if a.kind == "breath" and _attack_t >= w and _attack_t < w + s + h:
		_breath_tick -= delta
		if _breath_tick <= 0.0 or not a.has("ends"):
			_breath_tick = 0.25
			a["ends"] = _breath_ends(_breath_reach(float(a.range)), float(a.arc))
			_cone_damage(float(a.range), float(a.arc), float(a.damage) * _damage_mult)
		if _valid_target(target):
			_face(target.global_position, delta, 1.2)
		rig.set_breath(true, a.ends.x, float(a.arc), a.ends.y)
	elif a.kind == "breath":
		rig.set_breath(false)
	# Combos: cut the recovery short and go straight into the next blow.
	var follow := String(a.get("combo", a.get("then", "")))
	if follow != "" and _attack_t >= w + s + h + r * 0.3 and _valid_target(target):
		var nxt := _attack_by_id(follow)
		var chance := float(a.get("combo_chance", 1.0 if a.has("then") else 0.6))
		if enraged:
			chance = minf(chance + 0.25, 1.0)
		if not nxt.is_empty() and _rng.randf() < chance:
			var dist := _flat(_at(target) - global_position).length()
			if dist <= float(nxt.range) + collision_size().x + 1.0 or a.has("then"):
				_cooldowns[a.id] = float(a.cooldown) * _tempo * _rng.randf_range(0.85, 1.2)
				_start_attack(nxt, 0.6)
				return vel
		_attack["combo"] = ""
		_attack["then"] = ""
	if _attack_t >= w + s + h + r:
		_cooldowns[a.id] = float(a.cooldown) * _tempo * _rng.randf_range(0.85, 1.2)
		_attack = {}
		rig.set_breath(false)
		_set_state(State.CHASE)
		if fight:
			fight.on_attack_end(a)
		# Melee monsters sometimes step out after a blow instead of standing glued.
		if a.kind in ["melee", "slam", "leap"] and not is_boss and not flying and _rng.randf() < float(def.get("backoff", 0.35)):
			_backoff_t = _rng.randf_range(0.45, 0.9)
			_strafe_dir = -1.0 if _rng.randf() < 0.5 else 1.0
	return vel


func _on_strike() -> void:
	var a := _attack
	var dmg := float(a.damage) * _damage_mult
	if fight and fight.on_strike(a, dmg):
		return
	match String(a.kind):
		"slam":
			var centre := global_position - global_transform.basis.z * float(a.offset)
			_slam_at(centre, float(a.radius), dmg, float(a.knockback))
		"leap":
			MobFx.dust(_fx_root(), global_position, _dust_color(), collision_size().x * 1.5, 14)
		"line":
			_start_line(a, dmg)
		"projectile":
			if _valid_target(target):
				var from := rig.mouth.global_position
				if lookout:
					var over := _outlook(target)
					from = over if over != _breast() else from
				var throws := String(a.get("projectile", "fire"))
				if throws in ["quill", "bomb"]:      # off its back
					from = global_position + Vector3(0, collision_size().y * 0.95, 0)
				var aim := _lead(target, from, float(a.speed), float(a.get("lead", 0.65)))
				var n := int(a.get("count", 1))
				var spread := deg_to_rad(float(a.get("spread", 0.0)))
				var struck := {}
				for i in n:
					var off := 0.0 if n == 1 else lerpf(-spread * 0.5, spread * 0.5, float(i) / (n - 1))
					var dir := (aim - from).rotated(Vector3.UP, off)
					var shot := MobProjectile.fire(_fx_root(), self, from, from + dir, float(a.speed), dmg, _info(a), throws,
						def.colors.get("glow", def.colors.get("eye", Color(1, 0.6, 0.2))))
					if not is_boss:
						shot.struck = struck
		"summon":
			_summon(a)
		"blink":
			_blink(a)
		"burrow":
			_dig_in()
		"melee":
			# Accent stroke for big claws and blades (E33 flair, darker for monsters).
			if a.anim in ["swipe", "pinch", "dive"]:
				var xf := Transform3D(global_transform.basis.rotated(global_transform.basis.z.normalized(), 0.5 if a.anim == "swipe" else 1.3),
					global_position + Vector3(0, collision_size().y * 0.55, 0) - global_transform.basis.z * collision_size().x)
				var slash := ArtStyle.spawn_slash(_fx_root(), xf, Color(0.25, 0.1, 0.18), 0.28)
				slash.scale = Vector3.ONE * maxf(float(a.range) * 0.5, 0.8)


## A ground blow: shockwave ring, damage and knockback to everyone inside.
func _slam_at(centre: Vector3, radius: float, dmg: float, knock: float) -> void:
	if def.has("breaks"):      # the ground gives under it
		MobFx.shells(_fx_root(), _ground_point(centre), radius * float(def.breaks), 3.5)
		MobFx.heave(_fx_root(), _ground_point(centre), radius * float(def.breaks) * 0.6, _dust_color(), 3.5)
		MobFx.dust_ring(_fx_root(), _ground_point(centre), _dust_color(), radius * 0.6)
		SpellArt.ground(_fx_root(), _ground_point(centre), radius * 1.5, Color(0.8, 0.8, 0.82), 4.0, 0.9, 0.0)
	MobFx.shockwave(_fx_root(), _ground_point(centre), radius, def.colors.get("glow", def.colors.get("detail", Color(0.9, 0.8, 0.6))))
	for t in _hostiles():
		if _valid_target(t) and _flat(Combat.stand_in(t, centre) - centre).length() <= radius \
				and not _shielded(t, _ground_point(centre) + Vector3(0, 0.5, 0)) and not _shielded(t, _breast()):
			var push := _flat(t.global_position - centre).normalized()
			if push == Vector3.ZERO:
				push = -global_transform.basis.z
			_deal(t, dmg, push * knock + Vector3(0, 2.5, 0))
	if radius >= 4.0:
		_shake_players(0.12 + radius * 0.02, radius * 3.0)


## Where to throw so a moving target walks into it (lead 0 = straight at it).
func _lead(t: Node3D, from: Vector3, speed: float, lead: float) -> Vector3:
	var aim := t.global_position + Vector3(0, 1.0, 0)
	var v := Vector3.ZERO
	if t is CharacterBody3D:
		v = (t as CharacterBody3D).velocity
	v.y = 0.0
	var time := from.distance_to(aim) / maxf(speed, 1.0)
	return aim + v * time * lead * _rng.randf_range(0.7, 1.15)


# --- Somebody shoots from a rock it can't climb --------------------------------

const TOO_HIGH := 1.2      # m above its feet
const IN_VAIN := 3.0       # s of trying; at the same rock again, half of it
const HIDES := 8.0         # s in hiding before it tries again; longer each time at the same rock
const FAR_THROWN := ["projectile", "volley", "line", "rain", "beam"]

func _throws() -> bool:
	return def.attacks.any(func(a: Dictionary) -> bool: return String(a.kind) in FAR_THROWN)


## Called by _think() in a chase: no way up and arrows coming down is no place to stay. It gives
## ground, the pack with it, and is back as soon as you step down, come near, or time has passed.
func _mind_perch() -> void:
	if is_boss or flying or brain or _is_aloft(target):
		return
	var there := target.global_position
	if _hide_at.is_finite():
		var on_perch := _flat(there - _perch).length() < 3.0 and there.y > _perch.y - TOO_HIGH
		if _hide_t <= 0.0 or not on_perch:
			_hide_at = Vector3.INF
			_vain_at = 0
		elif _hide_t <= _hides - 1.5 and _hurt_t < 0.4:      # found: somewhere else, then
			_give_ground([_hide_at] as Array[Vector3])
		elif _hide_t > _hides:
			_hide_round = _side_past(_hide_at)
		return
	var up := there.y - global_position.y
	var near := _flat(there - global_position).length()
	if up < TOO_HIGH or up < near * 0.45 or ways != null and ways.is_walking():      # a slope is no perch
		_vain_at = 0
		return
	var now := Combat.now_msec()
	if _vain_at == 0 or near < _vain_near - 1.0:      # still getting nearer
		_vain_at = now
		_vain_near = near
		return
	var again := _perch.is_finite() and _flat(there - _perch).length() < 3.0
	var tried := (now - _vain_at) / 1000.0
	if tried < IN_VAIN * (0.5 if again else 1.0) and not (tried > 0.6 and _hurt_t < 1.0) and not (ways != null and ways.is_hopeless()) or _throws():
		return
	var taken: Array[Vector3] = []
	for m in get_tree().get_nodes_in_group("mobs"):
		if m is Mob and m != self and m.target == target and not m.is_dead():
			if m._hide_at.is_finite():
				taken.append(m._hide_at)
			elif there.y - m.global_position.y > TOO_HIGH and _flat(m.global_position - there).length() < 15.0:
				m._vain_at = now - 10000      # the others see it too, each at its own next thought: never all in one frame
				m._vain_near = 0.0
	_give_ground(taken)


## Away from the rock: behind whatever hides it, else far off; everyone somewhere else (`taken`).
func _give_ground(taken: Array[Vector3]) -> void:
	if not _hide_at.is_finite():
		_hides = minf(_hides + 4.0, 16.0) if _perch.is_finite() and _flat(target.global_position - _perch).length() < 3.0 else HIDES
	_perch = target.global_position
	_vain_at = 0
	_hide_t = _hides + 10.0     # at most so long on the way
	var out := _flat(global_position - _perch)
	out = out.normalized() if out.length() > 0.3 else global_transform.basis.z
	var leash := float(def.get("leash", 40.0)) * 0.9
	var best := -INF
	_hide_safe = false
	_hide_round = 0.0
	var turn := _rng.randf_range(-0.1, 0.1)
	for i in 28:      # cover first, and only without any the open ground
		var safe := i < 21
		if i == 21 and best > -INF:
			break
		var dir := out.rotated(Vector3.UP, ((i - 10) * 0.2 if safe else (i - 24) * 0.6) + turn)
		var p := _behind(_perch + Vector3(0, 1.5, 0), dir) if safe else _as_far_as(dir, leash)
		if not p.is_finite() or _flat(p - home).length() > leash:
			continue
		var far := _flat(p - _perch).length()
		if not safe and far < _flat(global_position - _perch).length() + 2.0:
			continue
		var worth := far * (0.3 if safe else 1.0) - _flat(p - global_position).length() * 0.45
		for t in taken:
			worth -= maxf(8.0 - _flat(p - t).length(), 0.0) * (1.0 if safe else 2.0)
		if worth > best and (not safe or _walkable(p)):      # last: it is the dear part
			best = worth
			_hide_at = p
			_hide_safe = safe
	if best == -INF:      # hemmed in: it stays where it is
		_hide_at = global_position


## As far that way as the ground lets it, up to `reach` from the rock: it stops short of any edge or bank, and of water.
func _as_far_as(dir: Vector3, leash: float, reach := 27.0) -> Vector3:
	var at := global_position
	at.y = _ground_y(at)
	var next := at + dir * 2.0
	next.y = _ground_y(next + Vector3.UP * 2.0)
	var beside := dir.cross(Vector3.UP) * 2.5
	while absf(next.y - at.y) < 1.4 and _flat(next - _perch).length() < reach and _flat(next - home).length() < leash:
		var on := next + dir * 2.0
		on.y = _ground_y(on + Vector3.UP * 2.0)
		if on.y < next.y - 1.4 or minf(_ground_y(next + beside + Vector3.UP * 2.0), _ground_y(next - beside + Vector3.UP * 2.0)) < next.y - 2.0 \
				or Adventurer.water_at(on.x, on.z) - on.y > collision_size().y * WADES:
			break
		at = next
		next = on
	return at


## No step on the straight way to `p` steeper than 2 m in 3, and no edge beside it.
func _walkable(p: Vector3) -> bool:
	for i in 4:
		var side := p + Vector3(3.0, 0, 0).rotated(Vector3.UP, i * PI / 2.0)
		if _ground_y(Vector3(side.x, p.y + 4.0, side.z)) < p.y - 2.2:      # a rock beside it is welcome
			return false
	var n := clampi(ceili(_flat(p - global_position).length() / 3.0), 1, 10)
	var was := global_position.y
	for i in range(1, n + 1):
		var at := global_position.lerp(p, float(i) / n)
		var y := _ground_y(Vector3(at.x, was + 2.0, at.z))
		if absf(y - was) > _flat(p - global_position).length() / n * 0.67:
			return false
		was = y
	return true


func _edge_ahead(dir: Vector3) -> bool:
	var here := _ground_y(global_position)
	return _ground_y(global_position + dir * 1.5) < here - 1.3 or _ground_y(global_position + dir * 4.0) < here - 3.0


## 0 with a clear way to `p`, else -1 or 1 for the side that is the shorter way round what stands
## in it. Once round one side it stays with it.
func _side_past(p: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, collision_size().y * 0.5, 0)
	var way := _flat(p - global_position)
	var skip: Array[RID] = [get_rid()]
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way, 1, skip))
	if hit.is_empty() or Cover.is_alive(hit.collider) or hit.normal.y > 0.6:
		return 0.0
	if _hide_round != 0.0:
		return _hide_round
	for wide: float in [0.25, 0.5, 0.8, 1.2]:
		for side: float in [_strafe_dir, -_strafe_dir]:
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way.rotated(Vector3.UP, wide * side), 1, skip)).is_empty():
				return side
	return _strafe_dir


## Just behind the first rock or trunk that stands 7 to 26 m out from `eye` in this direction, INF without one.
func _behind(eye: Vector3, dir: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var end := eye + dir * 26.0
	end.y = _ground_y(Vector3(end.x, global_position.y + 6.0, end.z)) + collision_size().y * 0.6
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, end, 1, [get_rid()]))
	if hit.is_empty() or Cover.is_alive(hit.collider) or hit.normal.y > 0.6 or _flat(hit.position - eye).length() < 7.0:
		return Vector3.INF
	var low := Vector3(hit.position.x, global_position.y + collision_size().y * 0.6, hit.position.z)
	var rear := space.intersect_ray(PhysicsRayQueryParameters3D.create(low + dir * 9.0, low, 1, [get_rid()]))
	var p: Vector3 = (rear.position if rear else low + dir * 0.6) + dir * (collision_size().x + 0.4)
	p.y = _ground_y(Vector3(p.x, global_position.y + 3.0, p.z))
	return p


func _shielded(t: Node3D, from: Vector3) -> bool:
	return Cover.hides(t, from, self)


## Where its own blows start from: the middle of its body, never the claws, which may be past the wall.
func _breast() -> Vector3:
	return global_position + Vector3(0, 0.0 if flying else collision_size().y * 0.65, 0)


## Where it looks and shoots from: its breast, or on a wall the top of the battlements before it.
func _outlook(t: Node3D) -> Vector3:
	var dir := _flat(t.global_position - global_position).normalized()
	if not lookout or dir.dot(Vector3.FORWARD.rotated(Vector3.UP, post_yaw)) < 0.0:
		return _breast()
	var space := get_world_3d().direct_space_state
	var low := global_position + Vector3.UP * 1.2
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(low, low + dir * 4.5, 1, [get_rid()]))
	if hit.is_empty():      # a tower without battlements: over its edge
		return low + dir * 3.5
	if is_instance_valid(hit.collider) and Cover.is_alive(hit.collider):
		return _breast()
	var top := Vector3(hit.position.x, global_position.y + 2.2, hit.position.z) + dir
	var clear := space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 2.2, top, 1, [get_rid()]))
	return top if clear.is_empty() else _breast()


func _melee_check() -> void:
	var a := _attack
	var reach := maxf(float(a.range) + collision_size().x * 0.6, _ahead(String(a.id)))
	var half := deg_to_rad(float(a.arc)) * 0.5
	var fwd := _flat(-global_transform.basis.z).normalized()
	for t in _hostiles():
		if not _valid_target(t):
			continue
		var to := _flat(_at(t) - global_position)
		if absf(t.global_position.y - global_position.y) > collision_size().y + (0.9 if a.has("rush") else 2.0):
			continue
		if a.has("rush"):
			if not _rush_meets(a, t, fwd):
				continue
		elif to.length() > reach + 0.4 or to.length() > 0.3 and fwd.angle_to(to.normalized()) > half:
			continue
		if _shielded(t, _breast()):
			continue
		_attack_hit = true
		_vain_at = 0
		var dealt := _deal(t, float(a.damage) * _damage_mult * (0.4 if a.get("grab", false) else 1.0), to.normalized() * float(a.knockback) + Vector3(0, 1.5, 0))
		if fight and dealt > 0.0:
			fight.on_melee_hit(t, a)
	_rush_from = global_position


func _breath_reach(reach: float) -> float:
	return reach * (float(def.get("size", 1.0)) / 3.0 + 0.7)


## x: how far the flame gets, to a wall that fills its way or as far as it burns; y: how much
## the land climbs over that way.
func _breath_ends(reach: float, arc_deg: float) -> Vector2:
	var from := rig.mouth.global_position
	var throat := Vector3(global_position.x, from.y, global_position.z)
	var fwd := _flat(-global_transform.basis.z).normalized()
	var far := 0.0
	var steep := 0.0
	for turn: float in [0.0, -0.3, 0.3]:
		var dir := fwd.rotated(Vector3.UP, deg_to_rad(arc_deg) * turn)
		var end := _flat(from) + dir * reach
		var land := _ground_y(end + Vector3(0, global_position.y, 0))
		if turn == 0.0:
			steep = clampf((land - global_position.y) / reach, -0.35, 0.35)
		var q := PhysicsRayQueryParameters3D.create(throat, Vector3(end.x, land + 1.2, end.z), 1, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or Cover.is_alive(hit.collider):
			return Vector2(reach, steep * reach)
		far = maxf(far, _flat(hit.position - from).length())
	far = maxf(far, 1.0)
	return Vector2(far, steep * far)


func _cone_damage(reach: float, arc_deg: float, dmg: float) -> void:
	var from := rig.mouth.global_position
	var throat := Vector3(global_position.x, from.y, global_position.z)
	var fwd := _flat(-global_transform.basis.z).normalized()
	for t in _hostiles():
		if not _valid_target(t):
			continue
		var to := _flat(Combat.stand_in(t, from) - from)
		if to.length() <= _breath_reach(reach) and fwd.angle_to(to.normalized()) <= deg_to_rad(arc_deg) * 0.5 and not _shielded(t, throat):
			_deal(t, dmg, to.normalized() * 1.5)


func _info(a: Dictionary) -> Dictionary:
	var info := {"type": a.get("type", &"slash"), "stagger": a.get("stagger", false),
		"unblockable": a.get("unblockable", false), "poise": float(a.damage) * _damage_mult}
	if a.kind == "projectile":
		info["projectile"] = true
	return info


## Sends damage through the combat rules when they exist. Returns damage dealt.
func _deal(t: Node, amount: float, knockback: Vector3) -> float:
	var info := _info(_attack) if not _attack.is_empty() else {"type": &"blunt"}
	info["knockback"] = knockback
	return deal_damage_to(t, amount, info)


func deal_damage_to(t: Node, amount: float, info: Dictionary) -> float:
	var dealt := amount
	var cs := _combat()
	if cs and _has_static(cs, "deal_damage"):
		dealt = float(cs.call("deal_damage", self, t, amount, info))
	elif t.has_method("take_damage"):
		t.call("take_damage", amount, self, info)
	if info.get("parried", false) and not info.get("from_afar", false):      # wind turned aside leaves its caller standing
		stagger(1.2 if not is_boss else 0.7)
		if fight:
			fight.on_parried()
	if dealt > 0.0:
		attack_landed.emit(t, dealt)
	return dealt


static func _combat() -> Script:
	if not _combat_checked:
		_combat_checked = true
		if ResourceLoader.exists("res://scripts/combat/combat.gd"):
			_combat_script = load("res://scripts/combat/combat.gd")
	return _combat_script


## Asked several times a tick by everything that is after somebody, and going
## through the list takes a quarter of a millisecond: so once is enough.
static func _has_static(s: Script, method: String) -> bool:
	if not _known.has(s):
		var names := {}
		for m in s.get_script_method_list():
			names[m.name] = true
		_known[s] = names
	return _known[s].has(method)


static var _known := {}      # Script -> {method name: true}


# --- Variety, elites, enrage -------------------------------------------------

## No two of a pack quite alike: a little size and colour drift per monster.
func _vary() -> void:
	if is_boss or def.get("no_vary", false):
		return
	def["size"] = float(def.get("size", 1.0)) * _rng.randf_range(0.93, 1.08)
	var cols: Dictionary = def.get("colors", {}).duplicate()
	for key in ["skin", "belly", "detail"]:
		if cols.has(key):
			var c: Color = cols[key]
			cols[key] = Color.from_hsv(fposmod(c.h + _rng.randf_range(-0.012, 0.012), 1.0),
				clampf(c.s * _rng.randf_range(0.88, 1.12), 0.0, 1.0), clampf(c.v * _rng.randf_range(0.9, 1.08), 0.0, 1.0))
	def["colors"] = cols


func _make_elite() -> void:
	var e: Dictionary = ELITES[elite]
	display_name = "%s %s" % [e.label, display_name]
	def["size"] = float(def.get("size", 1.0)) * 1.16
	max_health *= 2.2
	_damage_mult *= 1.25
	def["poise"] = float(def.get("poise", 20.0)) * 1.5
	match elite:
		"frenzied":
			_tempo *= 0.72
			_speed_mult = 1.2
		"juggernaut":
			max_health *= 1.3
			def["poise"] = float(def.poise) * 2.0
			_speed_mult = 0.9
		"warded":
			_ward = max_health * 0.3
	var cols: Dictionary = def.get("colors", {}).duplicate()
	cols["glow"] = cols.get("glow", e.color)
	def["colors"] = cols


func _build_elite_look() -> void:
	var col: Color = ELITES[elite].color
	var cs := collision_size()
	_aura = CPUParticles3D.new()
	_aura.name = "EliteAura"
	_aura.amount = 26
	_aura.lifetime = 1.3
	_aura.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_aura.emission_ring_axis = Vector3.UP
	_aura.emission_ring_radius = cs.x * 1.1
	_aura.emission_ring_inner_radius = cs.x * 0.7
	_aura.emission_ring_height = 0.1
	_aura.direction = Vector3.UP
	_aura.spread = 12.0
	_aura.gravity = Vector3(0, 1.2, 0)
	_aura.initial_velocity_min = 0.6
	_aura.initial_velocity_max = 1.4
	_aura.scale_amount_min = 0.5
	_aura.scale_amount_max = 1.1
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.0))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.0))
	_aura.scale_amount_curve = curve
	SpellArt.dress(_aura, col, 0.4 if SpellArt.school(col) in [SpellArt.FIRE, SpellArt.VOID] else 0.2)
	_aura.position.y = -cs.y * 0.5 if flying else 0.05
	add_child(_aura)
	if elite == "warded":
		_ward_mesh = MeshInstance3D.new()
		_ward_mesh.name = "Ward"
		_ward_mesh.mesh = MobRig.sphere_mesh()
		var m := SpellArt._mat(SpellArt.SKIN, {"kind": SpellArt.LIGHT, "tint": col, "grow": 0.0, "power": 1.0})      # a skin of light, clear in the middle
		_ward_mesh.material_override = m
		_ward_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ward_mesh.scale = Vector3(cs.x * 1.5, cs.y * 0.75, cs.x * 1.5)
		_ward_mesh.position.y = 0.0 if flying else cs.y * 0.5
		add_child(_ward_mesh)


func _break_ward() -> void:
	_ward = 0.0
	_ward_t = 12.0
	if _ward_mesh:
		_ward_mesh.visible = false
	MobFx.death_burst(_fx_root(), global_position + Vector3(0, collision_size().y * 0.5, 0), &"shatter",
		{"detail": ELITES["warded"].color, "glow": ELITES["warded"].color, "skin": Color(0.6, 0.8, 1.0)}, 0.8)
	CombatSounds.play("parry", global_position + Vector3(0, 1.2, 0))
	stagger(1.1)


func _raise_ward() -> void:
	_ward = max_health * 0.3
	if _ward_mesh:
		_ward_mesh.visible = true
		_ward_mesh.scale = Vector3.ONE * 0.01
		var cs := collision_size()
		_ward_mesh.create_tween().tween_property(_ward_mesh, "scale", Vector3(cs.x * 1.5, cs.y * 0.75, cs.x * 1.5), 0.4) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_attack_landed(_t: Node, amount: float) -> void:
	if elite == "vampiric" and state != State.DEAD:
		health = minf(max_health, health + amount * 0.4)
		MobFx.dust(_fx_root(), global_position + Vector3(0, collision_size().y * 0.6, 0), ELITES["vampiric"].color, 0.4, 8)


## The second wind: a roar, faster attacks, and the "phase": 2 moves.
func _enrage() -> void:
	enraged = true
	_tempo *= 0.78
	_speed_mult *= 1.15
	rig._eye_energy *= 1.7
	var col: Color = def.colors.get("glow", def.colors.get("eye", Color(1, 0.3, 0.2)))
	MobFx.shockwave(_fx_root(), global_position, collision_size().x * 3.0 + 3.0, col)
	_shake_players(0.35, 50.0)
	CombatSounds.play("perilous", global_position + Vector3(0, collision_size().y, 0))
	if _aura == null:
		_aura = CPUParticles3D.new()
		_aura.name = "RageAura"
		_aura.amount = 40
		_aura.lifetime = 1.0
		_aura.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_aura.emission_sphere_radius = collision_size().x
		_aura.gravity = Vector3(0, 3.0, 0)
		_aura.initial_velocity_min = 0.2
		_aura.initial_velocity_max = 0.8
		SpellArt.dress(_aura, col, 0.55 if SpellArt.school(col) in [SpellArt.FIRE, SpellArt.VOID] else 0.24)
		_aura.position.y = 0.0 if flying else collision_size().y * 0.5
		add_child(_aura)
	if state != State.ATTACK:
		_set_state(State.ALERT)
		_state_t = 1.1 if is_boss else 0.7
		rig.play(&"alert", 0.3, 0.06, 0.8 if is_boss else 0.4, 0.3)


## Called by CombatDepth.modify before a blow lands: shields block from the
## front unless the monster is mid-swing or staggered. info["guarded"] tells
## the HUD and take_damage (sparks) that the guard took it.
func incoming_damage_mult(attacker: Node, info: Dictionary) -> float:
	if fight:
		return fight.damage_mult(info)
	var guard := float(def.get("guard", 0.0))
	if guard <= 0.0 or state in [State.ATTACK, State.STAGGER, State.DEAD]:
		return 1.0
	if info.get("unblockable", false) or info.get("riposte", false) or info.get("dot", false):
		return 1.0
	if not (attacker is Node3D) or not is_instance_valid(attacker):
		return 1.0
	var to := _flat((attacker as Node3D).global_position - global_position)
	if to.length() < 0.05 or _flat(-global_transform.basis.z).normalized().dot(to.normalized()) < 0.35:
		return 1.0
	info["guarded"] = true
	info["poise"] = float(info.get("poise", 10.0)) * (2.2 if info.get("heavy", false) else 1.2)
	return 1.0 - guard


func _guard_fx() -> void:
	var at := global_position + Vector3(0, collision_size().y * 0.6, 0) - global_transform.basis.z * collision_size().x
	MobFx.dust(_fx_root(), at, Color(1.0, 0.85, 0.5), 0.3, 10)
	CombatSounds.play("block", at)


# --- Pack tactics ------------------------------------------------------------

## True when enough of the pack is already on this target: wait your turn.
## Bosses, ranged kiters and monsters that hang back never wait. Waiting too
## long gets restless: it darts in anyway (usually from the flank by then).
func _must_wait(dist: float) -> bool:
	if is_boss or def.has("kite") or _standoff_range() > 0.0 or not _valid_target(target):
		return false
	if dist > _closest_range() + 6.0:
		return false
	var busy := 0
	for m in get_tree().get_nodes_in_group("mobs"):
		if m is Mob and m.engaged and m != self and m.target == target and m.state != State.DEAD:
			busy += 1
			if busy > MAX_ENGAGED:
				break
	if busy < MAX_ENGAGED:
		_circle_t = 0.0
		return false
	_circle_t += get_physics_process_delta_time()
	if busy <= MAX_ENGAGED and _circle_t > 3.5 + float(get_instance_id() % 7) * 0.4:
		_circle_t = 0.0
		return false
	return true


## "stalks": seconds it will circle a prey that looks at it, to come from behind.
func _stalks(dist: float) -> bool:
	if not def.has("stalks") or dist > 14.0 or not _valid_target(target):
		return false
	if not _looks_at_me(target):
		_circle_t = 0.0
		return false
	_circle_t += get_physics_process_delta_time()
	return _circle_t < float(def.stalks)


func _tangent(to: Vector3) -> Vector3:
	if to.length() < 0.01:
		return Vector3.ZERO
	return to.normalized().cross(Vector3.UP) * _strafe_dir


## Circles the target at `radius`, drifting round toward its back.
func _circle(to: Vector3, dist: float, radius: float, speed: float) -> Vector3:
	if is_on_wall() and _rng.randf() < 0.05:
		_strafe_dir = -_strafe_dir
	var radial := to.normalized() * clampf((dist - radius) * 0.6, -1.0, 1.0)
	return (_tangent(to) + radial).normalized() * speed


## Round the rock its prey hides behind, the way it set out on; at a dead end, the other way.
func _round_it(to: Vector3, dist: float) -> Vector3:
	if is_on_wall() and _flat(get_real_velocity()).length() / _steps < 0.5 and _rng.randf() < 0.04:
		_strafe_dir = -_strafe_dir
	return (_tangent(to) + to.normalized() * clampf((dist - _stand_range()) * 0.3, 0.0, 1.0)).normalized()


## Ranged monsters with "kite": [near, far] keep their distance and strafe
## between shots.
func _kite(to: Vector3, dist: float, speed_run: float) -> Vector3:
	var k: Array = def.kite
	if dist < float(k[0]):
		return (-to.normalized() + _tangent(to) * 0.4).normalized() * speed_run * 0.85
	if dist > float(k[1]):
		return to.normalized() * speed_run
	if _rng.randf() < 0.01:
		_strafe_dir = -_strafe_dir
	return _tangent(to) * float(def.get("walk", 2.0)) * 1.3


## Agile monsters ("agile": chance) hop aside when you wind up a big blow or
## draw a bow on them.
func _maybe_evade() -> void:
	var chance := float(def.get("agile", 0.0))
	if chance <= 0.0 or _evade_t > 0.0 or flying or not is_on_floor():
		return
	var to := _flat(target.global_position - global_position)
	if to.length() > 9.0:
		return
	var cs := _combat()
	var winding := false
	if cs and _has_static(cs, "is_winding_up"):
		winding = bool(cs.call("is_winding_up", target))
	if not winding or _rng.randf() > chance:
		return
	_evade_t = _rng.randf_range(2.2, 3.5)
	_strafe_dir = -1.0 if _rng.randf() < 0.5 else 1.0
	var hop := (_tangent(to) * 1.0 - to.normalized() * 0.5).normalized() * 8.5
	velocity = Vector3(hop.x, 4.0, hop.z)
	rig.flinch = 0.5
	MobFx.dust(_fx_root(), global_position, _dust_color(), 0.6, 8)


# --- Special attacks ---------------------------------------------------------

## "line": spikes (roots, ice, crystal, stone) burst from the ground one after
## another along a lane in front of the monster.
func _start_line(a: Dictionary, dmg: float) -> void:
	var fwd := _flat(-global_transform.basis.z).normalized()
	var step := 1.4
	var n := int(float(a.range) / step)
	var col: Color = def.colors.get("glow", def.colors.get("detail", Color(0.8, 0.7, 0.5)))
	var hit_ids := {}
	for i in n:
		_hazards.append({"at": global_position + fwd * (collision_size().x + 0.8 + i * step), "t": 0.06 * i,
			"radius": float(a.get("radius", 1.3)), "dmg": dmg, "knock": float(a.knockback), "info": _info(a),
			"hit": hit_ids, "fx": "spikes", "color": col, "spike": String(a.get("spike", "stone"))})


## A bomb has come down: a blow to everybody close, then the ground burns for
## three seconds and bites whoever stays in it. `struck` is shared by the bombs of one volley:
## the second and third do less to the same one, like the missiles of one shot.
func burn_ground(at: Vector3, wide: float, dmg: float, info: Dictionary, struck := {}) -> void:
	for i in 6:
		_hazards.append({"at": at, "t": 0.0 if i == 0 else 0.1 + 0.5 * i, "radius": wide if i == 0 else wide * 0.85, "dmg": dmg if i == 0 else dmg * 0.2,
			"knock": 5.0 if i == 0 else 0.0, "info": info if i == 0 else {"type": &"fire"}, "hit": {}, "fx": "none", "color": Color.WHITE, "struck": struck, "beat": i})


func _update_hazards(delta: float) -> void:
	var keep: Array = []
	for hz: Dictionary in _hazards:
		hz.t = float(hz.t) - delta
		if float(hz.t) > 0.0:
			keep.append(hz)
			continue
		var at := _ground_point(hz.at)
		var parent := _fx_root()
		match String(hz.fx):
			"spikes":
				MobFx.spikes(parent, at, float(hz.radius), hz.color, String(hz.spike))
			"blast":
				MobFx.shockwave(parent, at, float(hz.radius), hz.color)
				MobFx.death_burst(parent, at + Vector3(0, 1, 0), &"embers", {"glow": hz.color, "eye": hz.color}, 1.4)
				_shake_players(0.3, 30.0)
		for t in _hostiles():
			if not _valid_target(t) or (hz.hit as Dictionary).has(t.get_instance_id()):
				continue
			if _flat(t.global_position - at).length() <= float(hz.radius) and absf(t.global_position.y - at.y) < 2.5 and not _shielded(t, at + Vector3(0, 0.5, 0)):
				(hz.hit as Dictionary)[t.get_instance_id()] = true
				var info: Dictionary = (hz.info as Dictionary).duplicate()
				var push := _flat(t.global_position - at).normalized()
				if float(hz.knock) > 0.0:
					info["knockback"] = push * float(hz.knock) + Vector3(0, 4.0, 0)
				var dmg := float(hz.dmg)
				if hz.has("struck"):
					var once := [t.get_instance_id(), hz.beat]
					dmg *= MobProjectile.AGAIN if hz.struck.has(once) else 1.0
					hz.struck[once] = true
				deal_damage_to(t, dmg, info)
	_hazards = keep


func _live_summons() -> int:
	var n := 0
	var alive: Array = []
	for w: WeakRef in _summons:
		var m = w.get_ref()
		if m and is_instance_valid(m) and not (m as Mob).is_dead():
			n += 1
			alive.append(w)
	_summons = alive
	return n


## "summon": calls up "count" monsters of "into" around itself.
func _summon(a: Dictionary) -> void:
	var into := StringName(a.get("into", ""))
	var parent := get_parent()
	if not MobCatalog.has(into) or parent == null:
		return
	var n := mini(int(a.get("count", 2)), int(a.get("max", 4)) - _live_summons())
	var col: Color = def.colors.get("glow", def.colors.get("eye", Color(0.6, 1.0, 0.5)))
	for i in n:
		var ang := TAU * (float(i) / maxf(n, 1)) + _rng.randf_range(-0.5, 0.5)
		var at := global_position + Vector3(cos(ang), 0, sin(ang)) * (collision_size().x + 2.0)
		at.y = _ground_y(at + Vector3(0, 3, 0)) if (flying or ground_height.is_valid()) else global_position.y
		var m := Mob.create(into, level)
		m.home = at
		m.ground_height = ground_height
		parent.add_child(m)
		m.global_position = at + Vector3(0, 0.2, 0)
		m.rig.spawn_in()
		if _valid_target(target):
			m.target = target
			m._set_state(State.CHASE)
		_summons.append(weakref(m))
		MobFx.shockwave(_fx_root(), at, 2.0, col)


## "blink": vanishes and reappears beside or behind its target, then goes
## straight into its "then" attack.
func _blink(_a: Dictionary) -> void:
	if not _valid_target(target):
		return
	if def.has("halo") and not _looks_at_me(target):      # the lamp only takes those who look into it
		return
	var col: Color = def.colors.get("glow", def.colors.get("eye", Color(0.8, 0.5, 1.0)))
	var parent := _fx_root()
	MobFx.death_burst(parent, global_position + Vector3(0, collision_size().y * 0.5, 0), &"spirit", {"glow": col, "eye": col}, 0.8)
	var t_fwd := _flat(-target.global_transform.basis.z).normalized()
	if t_fwd == Vector3.ZERO:
		t_fwd = Vector3.FORWARD
	var side := t_fwd.cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var then_range := float(_attack_by_id(String(_attack.get("then", ""))).get("range", 3.0))
	var back := clampf(then_range * 0.6, 1.2, 5.5 if String(_attack.get("then", "")) == "thrust" else 3.2)
	var at := target.global_position - t_fwd * back + side * _rng.randf_range(0.3, back * 0.6)
	if not flying:
		at.y = _ground_y(at + Vector3(0, 4, 0))
	else:
		at.y = target.global_position.y + float(def.get("hover", 2.0)) * 0.6
	global_position = at
	look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z), Vector3.UP)
	velocity = Vector3.ZERO
	MobFx.death_burst(parent, at + Vector3(0, collision_size().y * 0.5, 0), &"spirit", {"glow": col, "eye": col}, 0.8)
	rig.spawn_in()


## A player looks where the camera does, anybody else where they face.
func _looks_at_me(who: Node3D) -> bool:
	var ahead := -who.global_basis.z
	var cam := get_viewport().get_camera_3d() if who.is_in_group("players") and not who.is_in_group("friends") else null
	if cam:
		ahead = -cam.global_basis.z
	return _flat(ahead).normalized().dot(_flat(global_position - who.global_position).normalized()) > 0.80


## "burrow": digs in, tunnels under its target (a trail of churned earth),
## then bursts out with its "then" attack.
func _dig_in() -> void:
	_burrowed = true
	_burrow_t = 0.0
	MobFx.dust(_fx_root(), global_position, _dust_color(), collision_size().x * 1.6, 22)
	rig.visible = false
	collision_layer = 0
	remove_from_group("damageable")


func _update_burrow(delta: float) -> Vector3:
	_burrow_t += delta
	_burrow_fx_t -= delta
	if _burrow_fx_t <= 0.0:
		_burrow_fx_t = 0.18
		MobFx.dust(_fx_root(), global_position, _dust_color(), 0.6, 6)
	var vel := Vector3.ZERO
	var close := false
	if _valid_target(target):
		var to := _flat(target.global_position - global_position)
		# Surface beside the target, never on top of it.
		close = to.length() < collision_size().x * 0.5 + 1.2
		vel = to.normalized() * float(def.get("run", 6.0)) * 1.5
	if close or _burrow_t > 3.5 or not _valid_target(target):
		_surface()
	return vel


func _surface() -> void:
	_burrowed = false
	rig.visible = true
	rig.spawn_in()
	collision_layer = 1
	add_to_group("damageable")
	MobFx.dust(_fx_root(), global_position, _dust_color(), collision_size().x * 2.0, 26)
	var a := _attack
	_cooldowns[a.id] = float(a.cooldown) * _tempo
	var nxt := _attack_by_id(String(a.get("then", "")))
	if nxt.is_empty() or not _valid_target(target):
		_attack = {}
		_set_state(State.CHASE)
	else:
		_start_attack(nxt)


## Volatile elites: the corpse swells and bursts a moment after death.
func _queue_death_blast() -> void:
	var col: Color = ELITES["volatile"].color
	var cs := collision_size()
	# it smoulders, brighter and brighter, until it goes
	var mid := global_position + Vector3(0, cs.y * 0.35, 0)
	SpellArt.puffs(_fx_root(), mid, SpellArt.FIRE, {"amount": 22, "life": 0.55, "seconds": 1.1, "speed": 1.4, "size": 0.3 + cs.x * 0.35, "ball": cs.x * 0.5, "gravity": Vector3(0, 2.4, 0)})
	var warn := OmniLight3D.new()
	warn.light_color = col
	warn.light_energy = 0.3
	warn.omni_range = 4.0 + cs.x * 2.0
	warn.position.y = cs.y * 0.5
	add_child(warn)
	warn.create_tween().tween_property(warn, "light_energy", 5.0, 1.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_hazards.append({"at": global_position, "t": 1.35, "radius": 4.0 + cs.x, "dmg": float(def.get("health", 60.0)) * 0.2 * _damage_mult,
		"knock": 10.0, "info": {"type": &"fire", "stagger": true}, "hit": {}, "fx": "blast", "color": col})
	get_tree().create_timer(1.36, false).timeout.connect(warn.queue_free)


# --- Movement --------------------------------------------------------------

var _stuck_t: float = 0.0
var _side: float = 0.0
const Ways := preload("res://scripts/world/ways.gd")
var ways: Ways            # finds a way round slopes and rocks beyond the Wall


## Where its feet are taking it, for looking for a way there. INF: nowhere (a blow, a step back).
func _heading_for() -> Vector3:
	match state:
		State.WANDER:
			return _wander_to
		State.RETURN:
			return Vector3.INF if _shunned != null and not is_boss else home      # it has its own way there (_way_out); no climbing
		State.CHASE:
			if _backoff_t <= 0.0 and _valid_target(target) and _flat(_at(target) - global_position).length() > _stand_range() + 1.0:
				return target.global_position
	return Vector3.INF


func _move(desired: Vector3, face: Variant, delta: float) -> void:
	var accel := 14.0 if not is_boss else 8.0
	if state == State.ATTACK and _attack_struck:
		accel *= 4.0     # plant the feet once the lunge is spent
	if flying:
		var gy := _ground_y(global_position)
		_hover_t += delta
		var hover: float = def.get("hover", 3.0)
		var want_y := gy + hover + sin(_hover_t * 1.3) * 0.4
		if state in [State.CHASE, State.ALERT] and _valid_target(target):
			want_y = maxf(gy + 1.5, target.global_position.y + hover * 0.7)
		if state == State.ATTACK and String(_attack.get("anim", "")) == "dive" and _attack_t >= float(_attack.windup):
			_low_t = 1.6
		if _low_t > 0.0:
			# After a dive it stays low for a moment: the melee player's opening.
			_low_t -= delta
			want_y = gy + 1.0
		if _lunging:
			# A dive or lunge is committed: take its speed at once.
			velocity = desired
			_lunging = false
		else:
			if desired.y == 0.0:
				desired.y = clampf((want_y - global_position.y) * 2.0, -6.0, 6.0)
			velocity = velocity.move_toward(desired, accel * 1.5 * delta)
	else:
		var hv := Vector3(velocity.x, 0, velocity.z)
		var dv := Vector3(desired.x, 0, desired.z)
		if Ways.has_land():
			var goal := _heading_for() if dv.length() > 0.5 and not _lunging else Vector3.INF
			if goal.is_finite() and dv.dot(goal - global_position) > 0.0 or (ways != null and ways.is_walking() and goal.is_finite()):
				if ways == null:
					ways = Ways.new(self)
				dv = ways.steer(goal, dv.normalized(), dv.length(), delta) * dv.length()
				if state == State.RETURN and _shunned == null and ways.is_hopeless():      # down a cliff there is no way back up: it settles here
					home = global_position
					ways.forget()
				if ways.is_walking():
					_stuck_t = 0.0
					_state_t = maxf(_state_t, 1.0)
					if state != State.CHASE:
						face = null
			elif ways != null and ways.is_busy():
				ways.forget()
		# Stuck on a rock: wants to move but barely does -> slide sideways a while.
		if dv.length() > 1.0 and _flat(get_real_velocity()).length() / _steps < dv.length() * 0.2 and is_on_wall():
			_stuck_t += delta
		else:
			_stuck_t = maxf(_stuck_t - delta * 0.5, 0.0)
		if _stuck_t > 0.6:
			if _side == 0.0:
				_side = 1.0 if randf() < 0.5 else -1.0
			dv = dv.rotated(Vector3.UP, _side * 1.3)
			if _stuck_t > 2.5:
				_side = -_side
				_stuck_t = 0.7
		else:
			_side = 0.0
		if brain == null:
			dv = _mind_water(dv, delta)
		if _lunging:
			# A lunge, pounce or leap is committed: take its speed at once
			# (accelerating into it left short strikes moving a few cm).
			hv = dv
			_lunging = false
		else:
			hv = hv.move_toward(dv, accel * delta)
		velocity.x = hv.x
		velocity.z = hv.z
		if _afloat:
			velocity.y = move_toward(velocity.y, clampf((_float_y - global_position.y) * 4.0, -3.0, 3.0), 20.0 * delta)
		elif not is_on_floor():
			velocity += get_gravity() * delta
		elif velocity.y < 0.0:
			velocity.y = -0.5
	var flat_v := _flat(velocity)
	if face != null:
		_face(face, delta, 7.0)
	elif flat_v.length() > 0.4 and state != State.ATTACK:
		_face(global_position + flat_v, delta, 6.0 if not is_boss else 3.0)
	velocity *= _steps
	move_and_slide()
	velocity /= _steps
	var going := _flat(get_real_velocity()) / _steps
	rig.move_speed = going.length()
	if rig.move_speed > 0.2:
		rig.move_dir = (global_basis.inverse() * going).normalized()
	rig.turn_rate = angle_difference(_last_yaw, rotation.y) / maxf(delta, 0.001)
	_last_yaw = rotation.y


# --- Water -------------------------------------------------------------------

const WADES := 0.6         # of its height: the deepest water a land creature walks into
const SWIMS_AT := 0.55     # of its height under water, for those that live in it (MobCatalog "swims")
const PADDLES_AT := 0.72   # and for those that ended up in it: the head is out

var _afloat := false
var _float_y := 0.0
var _bank_side := 0.0      # which way round the water it goes
var _bank_t := 0.0         # s it has been held up by water
var _shore_way := Vector3.ZERO
var _shore_t := 0.0


## What it makes of the water where it is and where it is going: `dv`, changed. A land creature stops where it
## could no longer stand, walks round or paces the bank; whoever is in deep water already makes for the shore.
func _mind_water(dv: Vector3, delta: float) -> Vector3:
	var level := Adventurer.water_at(global_position.x, global_position.z)
	if global_position.y > level + 2.5:
		_afloat = false
		_bank_t = 0.0
		return dv
	var tall := collision_size().y
	if def.get("swims", false):
		_afloat = global_position.y < level - tall * SWIMS_AT + 0.15 and not is_on_floor() or _deep_at(global_position, tall * SWIMS_AT + 0.1)
		_float_y = level - tall * SWIMS_AT
		if _afloat and global_position.y > level:      # in a leap
			_afloat = false
		return dv * 0.75 if _afloat else dv
	if global_position.y < level - tall * WADES - 0.25 and _deep_at(global_position, tall * WADES):
		_afloat = true
		_float_y = level - tall * PADDLES_AT
		_lunging = false
		if state == State.ATTACK:
			_attack = {}
			_set_state(State.CHASE)
		_shore_t -= delta
		if _shore_t <= 0.0:
			_shore_t = 0.6
			_shore_way = _way_ashore()
		return _shore_way * float(def.get("run", 6.0)) * 0.5
	_afloat = false
	if dv.length() < 0.1:
		return dv
	var dir := dv.normalized()
	var ahead := collision_size().x * 0.6 + clampf(dv.length() * 0.2, 0.3, 2.0)
	if not _deep_at(global_position + dir * ahead, tall * WADES):
		_bank_t = maxf(_bank_t - delta * 0.5, 0.0)
		if _bank_t <= 0.0:
			_bank_side = 0.0
		return dv
	_bank_t += delta
	if _lunging or state == State.ATTACK:
		return Vector3.ZERO
	if state == State.WANDER:
		_set_state(State.IDLE)
		_state_t = _rng.randf_range(1.0, 3.0)
		return Vector3.ZERO
	if state == State.RETURN and _bank_t > 8.0:      # no way home but through the lake: it settles here
		home = global_position
		return Vector3.ZERO
	if state == State.CHASE and _swims_from_me():      # up and down the bank, its eyes on you
		var along := dir.cross(Vector3.UP) * signf(sin(_bank_t * 1.3 + _hover_t))
		return along * float(def.get("walk", 2.0)) if not _deep_at(global_position + along * ahead, tall * WADES) else Vector3.ZERO
	if _bank_side == 0.0:
		_bank_side = 1.0 if _rng.randf() < 0.5 else -1.0
		if _deep_at(global_position + dir.rotated(Vector3.UP, _bank_side * 1.2) * ahead * 2.0, tall * WADES):
			_bank_side = -_bank_side
	for a: float in [0.5, 1.0, 1.5, 2.0]:
		var w := dir.rotated(Vector3.UP, a * _bank_side)
		if not _deep_at(global_position + w * ahead, tall * WADES):
			return w * dv.length()
	_bank_side = -_bank_side
	return Vector3.ZERO


## More than `most` metres of water there, and nothing to stand on in it: a pier, a bridge, a rock.
func _deep_at(p: Vector3, most: float) -> bool:
	var level := Adventurer.water_at(p.x, p.z)
	if level == -INF or level - _ground_y(p) <= most:
		return false
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(p.x, maxf(global_position.y, level) + 1.0, p.z), Vector3(p.x, level - most, p.z), 1, [get_rid()]))
	return hit.is_empty() or Cover.is_alive(hit.collider)


## Its prey is out in water that is too deep for it.
func _swims_from_me() -> bool:
	return not flying and not def.get("swims", false) and _valid_target(target) and "swimming" in target and target.swimming \
			and _deep_at(target.global_position, collision_size().y * WADES)


## Its prey is up in the air, on wings: higher than it can bite.
func _is_aloft(who: Node3D) -> bool:
	if flying or not who is CharacterBody3D or (who as CharacterBody3D).is_on_floor():
		return false
	var off := who.global_position - global_position
	if off.y < collision_size().y + 2.5 and _flat(off).length() < 10.0:      # it stands on a rise right beside them
		return false
	return who.global_position.y - _ground_y(who.global_position) > collision_size().y + 2.0


func _is_beyond_me() -> bool:
	return _swims_from_me() or _valid_target(target) and _is_aloft(target)


const GIVES_UP := 8.0      # s with its prey out in the water and none of its blows landing
const BOWSHOT := 60.0
const WINGSHOT := 78.0     # from up in the air one shoots farther
const KEEPS_OFF := 15.0    # s it stays away for, longer while it is still shot at
static var turned_from: Node3D      # who last shot at one that turned its back
static var turned_tip := "from_water"      # and the tip for it, or "from_air"
var _shunned: Node3D       # the swimmer it has turned its back on
var _shun_t := 0.0
var _swum_at := 0          # since when it has been swimming from it
var bit_ms := -100000      # when it last hurt somebody (Combat.deal_damage)
var _refuge := Vector3.INF
var _legs := PackedVector3Array()      # the rest of the way there, round what is too steep
var _barred := {}          # places on it where it got stuck
var _held_at := Vector3.INF
var _held_t := 0.0


## It has tried long enough and hurt nobody, or (with nothing to throw) it is being shot at for its trouble.
func _is_shut_out() -> bool:
	if brain != null or state == State.ATTACK:
		return false
	var tried := (Combat.now_msec() - maxi(_swum_at, bit_ms)) / 1000.0
	return tried > GIVES_UP or (tried > 1.0 and _hurt_t < 1.5 and not is_boss and not _throws())


## An attack that would take it in after a swimmer.
func _is_a_dive(a: Dictionary) -> bool:
	return String(a.kind) in ["blink", "burrow", "leap"] or _rushes(a)


## Out of bowshot, a boss to its lair, and it closes its wounds there: nobody is killed from the water for free.
func _turn_away() -> void:
	_shunned = target
	_barred.clear()
	_legs.clear()
	if _hurt_t < 3.0:
		turned_from = target
		turned_tip = "from_air" if _is_aloft(target) else "from_water"
	_shun_t = KEEPS_OFF
	for m in get_tree().get_nodes_in_group("mobs"):      # the pack goes, too, each at its own next thought
		if m is Mob and m != self and m.target == target and m._swum_at > 0 and not m._throws():
			m._swum_at = -100000
	if not is_boss:
		_give_ground([] as Array[Vector3])
		_refuge = _hide_at if _hide_safe and not _is_aloft(_shunned) else _far_off()      # wings look behind any rock
		_hide_at = Vector3.INF
	target = null
	_set_state(State.RETURN)


## As far inland as it gets, out of bowshot from the swimmer (or flyer).
func _far_off() -> Vector3:
	_legs.clear()
	var out := _flat(global_position - _perch).normalized()
	var reach := WINGSHOT if _is_aloft(_shunned) else BOWSHOT
	var best := global_position
	var most := 0.0
	for a: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.3, -1.3]:
		var p := _as_far_as(out.rotated(Vector3.UP, a), INF, reach)
		var far := _flat(p - _perch).length()
		if far > most:
			most = far
			best = p
		if far > reach - 6.0:
			return best
	_legs = _way_out(reach)
	if _legs.is_empty():
		return best
	best = _legs[0]
	_legs.remove_at(0)
	return best


## No straight way far enough: the way over walkable ground, past its enemy's feet too if need be, that ends out
## of `reach`. Hemmed in, the way to the farthest place that isn't here. Looks at LOOKS places at most.
func _way_out(reach: float) -> PackedVector3Array:
	var way := _way_over(reach, 1.0)
	if way.size() > 0 and _flat(way[-1] - _perch).length() > reach * 0.5:
		return way
	var steep := _way_over(reach, 1.7)      # a scramble, then
	if steep.size() > 0 and (way.is_empty() or _flat(steep[-1] - _perch).length() > _flat(way[-1] - _perch).length() + 8.0):
		return steep
	if way.is_empty() and _is_aloft(_shunned):      # over the edge rather than stand there
		way.append(global_position + _flat(global_position - _perch).normalized().rotated(Vector3.UP, _rng.randf_range(-1.0, 1.0)) * 12.0)
	return way


func _way_over(reach: float, steep: float) -> PackedVector3Array:
	const LOOKS := 220
	const STEP := 4.0
	var from := global_position
	var from_y := _ground_y(from)
	var heights := {Vector2i.ZERO: from_y}
	var came := {Vector2i.ZERO: Vector2i.ZERO}
	var gone := {Vector2i.ZERO: 0.0}
	var open: Array = [[0.0, Vector2i.ZERO]]
	var end := Vector2i.ZERO
	var most := -INF
	for look in LOOKS:
		if open.is_empty():
			break
		var c: Vector2i = open.pop_back()[1]
		var y: float = heights[c]
		var at := Vector3(from.x + c.x * STEP, y, from.z + c.y * STEP)
		var far := _flat(at - _perch).length()
		if far > most and c.length() >= 3.0:
			most = far
			end = c
		if far > reach - 6.0:
			break
		for i in 8:
			var n := c + _AROUND[i]
			if came.has(n) or _barred.has(_spot(at + Vector3(_AROUND[i].x, 0, _AROUND[i].y) * STEP)):
				continue
			var there := Vector3(at.x + _AROUND[i].x * STEP, y + 2.0, at.z + _AROUND[i].y * STEP)
			var run := STEP * Vector2(_AROUND[i]).length()
			if not heights.has(n):
				heights[n] = _ground_y(there)
			var ny: float = heights[n]
			if absf(ny - y) > run * 0.65 * steep:
				continue
			var half := _ground_y(Vector3((at.x + there.x) * 0.5, maxf(y, ny) + 2.0, (at.z + there.z) * 0.5))
			if absf(half - y) > run * 0.36 * steep or absf(ny - half) > run * 0.36 * steep or Adventurer.water_at(there.x, there.z) - ny > collision_size().y * WADES:
				continue
			came[n] = c
			gone[n] = float(gone[c]) + run
			var worth := [_flat(there - _perch).length() - 0.35 * float(gone[n]), n]
			open.insert(open.bsearch(worth), worth)
	var way := PackedVector3Array()
	while end != Vector2i.ZERO:
		way.append(Vector3(from.x + end.x * STEP, heights[end], from.z + end.y * STEP))
		end = came[end]
	way.reverse()
	return way


const _AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]


static func _spot(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / 4.0), roundi(at.z / 4.0))


## Running off and not getting on, against a tree or a rock: another way from here.
func _mind_the_way(delta: float) -> void:
	if state != State.RETURN or _flat(global_position - _held_at).length() > 1.2:
		_held_at = global_position
		_held_t = 0.0
		return
	_held_t += delta
	if _held_t < 0.8:
		return
	_held_t = 0.0
	var to := _flat(_refuge - global_position)
	_barred[_spot(global_position + to.limit_length(3.0))] = true
	_barred[_spot(_refuge)] = true
	_legs = _way_out(WINGSHOT if _is_aloft(_shunned) else BOWSHOT)
	if not _legs.is_empty():
		_refuge = _legs[0]


func _shuns(t: Node3D) -> bool:
	return t == _shunned and _shunned != null


func _stay_away(delta: float) -> void:
	_shun_t -= delta
	health = minf(max_health, health + max_health * 0.2 * delta)
	var up := is_instance_valid(_shunned) and _is_aloft(_shunned)
	if not is_instance_valid(_shunned) or not (_shunned.get("swimming") or up) \
			or (_shun_t <= 0.0 and _hurt_t > 5.0 and (is_boss or not up or _flat(global_position - _shunned.global_position).length() > 100.0)):
		_shunned = null
	elif up and not is_boss and _hurt_t < 1.0 and _shun_t < KEEPS_OFF - 2.0 and _flat(global_position - _shunned.global_position).length() < BOWSHOT + 4.0 \
			and (state != State.RETURN or _flat(_shunned.global_position - _perch).length() > 15.0):      # one on its way goes on, unless they moved
		_shun_t = KEEPS_OFF      # wings come after it: off again, away from where they are now
		_perch = _shunned.global_position
		_refuge = _far_off()
		_set_state(State.RETURN)
	elif state == State.IDLE or state == State.WANDER:
		_set_state(State.IDLE)
		_state_t = 1.0
	elif not is_boss:
		_mind_the_way(delta)


func _way_ashore() -> Vector3:
	for r: float in [3.0, 6.0, 12.0, 24.0, 45.0]:
		var best := Vector3.ZERO
		var high := -INF
		for i in 12:
			var w := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12.0)
			var y := _ground_y(global_position + w * r)
			if y > high:
				high = y
				best = w
		if Adventurer.water_at(global_position.x + best.x * r, global_position.z + best.z * r) - high < collision_size().y * WADES:
			return best
	return _flat(home - global_position).normalized()


func _face(point: Vector3, delta: float, rate: float) -> void:
	var to := _flat(point - global_position)
	if to.length() < 0.05:
		return
	var yaw := atan2(-to.x, -to.z)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(rate * delta, 0.0, 1.0))


const WaterWorld := preload("res://scripts/water/water_world.gd")
const DEAD_DEEP := 0.55       # of its width, under the surface
const DEAD_SINK: Array[StringName] = [&"slag_golem", &"crag_sentinel", &"hoodoo_gargant", &"shardling"]      # stone
var _drifts := false

func _physics_dead(delta: float) -> void:
	if poses:
		_move(Vector3.ZERO, null, delta)
		return
	velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
	# Everything falls: it may have been flying, or skid off over a drop.
	# There is no collision layer now, so stop at the ground.
	global_position += Vector3(velocity.x, 0, velocity.z) * delta
	var gy := GroundRest.height_under(self, global_position, ground_height)
	# In deep water it comes up and floats, as its loot does (LootBag), most of it under the surface.
	var float_y := Adventurer.water_at(global_position.x, global_position.z) - collision_size().x * DEAD_DEEP
	if float_y > gy + 0.3 and global_position.y < float_y + 0.4 and not mob_id in DEAD_SINK:
		if not _drifts:
			_drifts = true
			if global_position.y < float_y - 0.2 or rig.lying_down() < 0.1:
				WaterWorld.stir(self, clampf(collision_size().x * 0.4, 0.3, 1.0))
			if flying:
				rig.landed()
		velocity.y = lerpf(velocity.y, clampf((float_y - global_position.y) * 1.6, -1.5, 1.2), 1.0 - exp(-5.0 * delta))
		global_position.y += velocity.y * delta
		rotation.x = sin(_state_t * 1.1) * 0.04
		rotation.z = sin(_state_t * 1.7) * 0.05
		_dead_wait()
		return
	velocity += get_gravity() * delta
	var stood := global_position.y - gy < 0.35 and velocity.y <= 0.0 and not (flying and rig._landed_at < 0.0)
	if stood or global_position.y + velocity.y * delta <= gy:
		global_position.y = gy
		velocity.y = 0.0
	else:
		global_position.y += velocity.y * delta
	rest.tick(delta, rig.lying_down(), rig.spots(), collision_size().x * 0.45)
	rig.move_speed = 0.0
	if flying and rig and global_position.y <= gy + 0.05:
		rig.landed()
	_dead_wait()


## It lies there for a while, and is gone.
func _dead_wait() -> void:
	var t := -_state_t
	if not _hazards.is_empty():
		return
	if rig and rig.is_gone() and rig._beats.is_empty() and t > 1.2:
		queue_free()
		return
	if t > corpse_time:
		rig.set_sink(clampf((t - corpse_time) / 2.5, 0.0, 1.0))
	if t > corpse_time + 2.6 and _hazards.is_empty():
		queue_free()


func _ground_y(p: Vector3) -> float:
	if ground_height.is_valid():
		return float(ground_height.call(p.x, p.z))
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2, 0), p - Vector3(0, 60, 0))
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	return hit.position.y if hit else p.y - 3.0


func _ground_point(p: Vector3) -> Vector3:
	return Vector3(p.x, _ground_y(p) if (flying or ground_height.is_valid()) else global_position.y, p.z)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


# --- Its bar on the screen (FightMarks draws it) ------------------------------

func _show_plate() -> void:
	_plate_t = 6.0
	FightMarks.watch(self)


func _update_plate(delta: float) -> void:
	if state in [State.ALERT, State.CHASE, State.ATTACK, State.STAGGER]:
		if is_in_group("damageable"):
			FightMarks.watch(self)      # it may have been under the ground just now
		_plate_t = maxf(_plate_t, 3.0)
	_plate_t -= delta


## Not while it is under the sand or the water, beaten or dead.
func plate_due() -> bool:
	return _plate_t > 0.0 and is_in_group("damageable")


func plate_text() -> String:
	return display_name if is_boss else "%s  ·  Lv %d" % [display_name, level]


func plate_colour() -> Color:
	return Color(1.0, 0.86, 0.6) if is_boss else (Color(1.0, 0.78, 0.35) if elite != "" else Color(1.0, 0.95, 0.88))

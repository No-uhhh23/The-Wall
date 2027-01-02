extends Node
## Runs one boss fight: stages, transitions, new attack kinds, punish windows,
## poise breaks, the health bar, music, the reset when you die or leave, and
## better loot. Child of a boss Mob ("BossFight", also `mob.fight`). The Mob
## still walks, winds up and strikes; it asks this node which moves are allowed
## and hands over the kinds it doesn't know. Data: boss_fight_moves.gd.
##
## The look (boss_look*.gd) is told things through has_method checks:
## set_phase(n), telegraph(kind, seconds), enrage(on).

signal engaged_changed(on: bool)
signal stage_changed(stage: int, stage_name: String)

const Moves := preload("res://scripts/bosses/boss_fight_moves.gd")
const Hazards := preload("res://scripts/bosses/boss_fight_hazards.gd")
const Bar := preload("res://scripts/bosses/boss_fight_bar.gd")

## Nothing a boss does lands sooner than this after it starts to wind up, even
## as the fast second half of a combo; blows you must roll get a little longer.
const MIN_WINDUP := 0.45
const MIN_WINDUP_PERIL := 0.65
const TRANSITION_SEC := 2.0
const BREAK_SEC := 2.6             # poise broken: down, and Exposed
const PUNISH_MULT := 1.2           # damage while it recovers from a big move
const PUNISH_POISE := 1.5
const PARRY_POISE := 0.12          # share of full poise a parry takes
const POISE_WAIT := 6.0            # seconds unhurt before poise starts to mend
const POISE_REGEN := 0.1           # share of full poise per second after that
## One blow worth this share of its health skips the stage gates (tests, story).
const OVERKILL := 0.5
const GRAB_SEC := 1.2

var mob: Mob
var data: Dictionary
var stage := 1
var engaged := false
var hits_on_players := 0
var hazards: Node3D
var bar: CanvasLayer
var _look: Node
var _trans_t := 0.0
var _opener := ""
var _rest_t := 0.0
var _last_id := ""
var _since_peril := 0
var _serial := 0
var _shots := 0
var _ambient_t := 0.0
var _far_t := 0.0
var _return_t := 0.0
var _base_tempo := 1.0
var _base_speed := 1.0
var _base_eye := 1.0
var _grab := {}
static var _hinted := false


## Adds a fight to a boss that has moves. Null when it has none.
static func attach(m: Mob) -> Node:
	if not Moves.has(m.mob_id):
		return null
	var f: Node = load("res://scripts/bosses/boss_fight.gd").new()
	f.name = "BossFight"
	f.mob = m
	f.data = Moves.get_fight(m.mob_id)
	f._build_moves()
	m.add_child(f)
	return f


func _ready() -> void:
	_base_tempo = mob._tempo
	_base_speed = mob._speed_mult
	_base_eye = mob.rig._eye_energy
	mob.died.connect(_on_died)
	mob.attack_landed.connect(func(_t: Node, _a: float) -> void: hits_on_players += 1)
	for a: Dictionary in mob.def.attacks:
		if a.get("kind", "") == "summon" and MobCatalog.has(StringName(a.get("into", ""))):
			_read_ahead(MobBody.path_of(MobCatalog.get_def(StringName(a.into))))


var _kept := []      # the bodies of those it will call up

## Off the disk long before the call, so that no frame of the fight waits for it.
func _read_ahead(path: String) -> void:
	if not ResourceLoader.exists(path) or Reads.ask(path) != OK:
		return
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await Engine.get_main_loop().process_frame
	var res := ResourceLoader.load_threaded_get(path)
	if is_instance_valid(self):
		_kept.append(res)


func _exit_tree() -> void:
	_release_grab(false)
	if engaged:
		_music(false)
	if is_instance_valid(hazards):
		hazards.queue_free()


## Catalog attacks plus this fight's: same id = patched, new id = added.
func _build_moves() -> void:
	var out: Array = []
	var by_id := {}
	for a: Dictionary in mob.def.attacks:
		a["stage"] = int(a.get("phase", 1))
		by_id[String(a.id)] = a
		out.append(a)
	for m: Dictionary in data.moves:
		if by_id.has(m.id):
			(by_id[m.id] as Dictionary).merge(m, true)
		else:
			var full := MobCatalog.DEFAULT_ATTACK.duplicate()
			full.merge(m, true)
			if not full.has("stage"):
				full["stage"] = 1
			by_id[m.id] = full
			out.append(full)
	for a: Dictionary in out:
		a.erase("phase")
		_fit(a)
	mob.def["attacks"] = out


## Makes the timeline long enough for what happens in it, and fair.
func _fit(a: Dictionary) -> void:
	match String(a.kind):
		"volley":
			a["hold"] = maxf(float(a.hold), float(a.count) * float(a.gap) + 0.1)
		"beam":
			a["hold"] = maxf(float(a.hold), float(a.dur) - float(a.strike))
		"ring":
			a["hold"] = maxf(float(a.hold), int(a.get("waves", 1)) * 0.45)
	var least := MIN_WINDUP_PERIL if a.get("unblockable", false) else MIN_WINDUP
	a["windup"] = maxf(float(a.windup), least)


func stage_count() -> int:
	return (data.stages as Array).size()


func stage_info() -> Dictionary:
	return data.stages[stage - 1]


func stage_for_health() -> int:
	var f := mob.health / maxf(mob.max_health, 1.0)
	var n := 1
	for i in range(1, stage_count()):
		if f <= float(data.stages[i].at) + 0.0005:
			n = i + 1
	return n


func in_transition() -> bool:
	return _trans_t > 0.0


# --- what Mob asks -------------------------------------------------------------

## Neutral time between strings: it stalks you, you breathe or step in.
func resting() -> bool:
	return _rest_t > 0.0 or _trans_t > 0.0


func allows(a: Dictionary) -> bool:
	return stage >= int(a.get("stage", 1)) and stage <= int(a.get("last", 99))


func weight(a: Dictionary) -> float:
	var w := float(a.weight)
	if int(a.get("stage", 1)) == stage and stage > 1:
		w *= 1.6           # show off what's new
	if String(a.id) == _last_id:
		w *= 0.25
	if a.get("unblockable", false) and _since_peril >= 2:
		w *= 4.0           # blocking never carries a whole fight
	return w


## A move begins (already scaled for combos). May change its numbers.
func on_attack_start(a: Dictionary) -> void:
	for n in range(2, stage + 1):
		if a.has("s%d" % n):
			a.merge(a["s%d" % n], true)
	if stage < int(a.get("combo_stage", 1)):
		a.erase("combo")
		a.erase("then")
	_fit(a)
	if a.get("delay") is Array and mob.ai_enabled and randf() < float(a.delay[0]):
		a["windup"] = float(a.windup) + float(a.delay[1])     # held back: roll on the blow, not the raise
		a["delayed"] = true
	_last_id = String(a.id)
	if a.get("unblockable", false):
		_since_peril = 0
	elif not a.get("follow_only", false):
		_since_peril += 1
	if a.has("next"):       # what a blink turns into: any of these
		a["then"] = String((a.next as Array).pick_random())
	shown(a)


## What there is to see of a move from its first moment on (also when the other player's game chose it).
func shown(a: Dictionary) -> void:
	_serial += 1
	a["_n"] = _serial
	_shots = 0
	if a.get("unblockable", false):
		_hint()
	if a.kind == "gust":
		_gust(a, float(a.windup), a)
	_tell(&"telegraph", [&"grab" if a.get("grab", false) else StringName(a.kind), float(a.windup)])


## The strike frame. True = handled here, Mob does nothing more.
func on_strike(a: Dictionary, dmg: float) -> bool:
	var fwd := _fwd()
	var at := mob.global_position
	match String(a.kind):
		"slam":
			_aftershock(a, at + fwd * float(a.offset))
			return false
		"halo":
			_haz().halo(at, float(a.inner), float(a.radius), dmg, _hinfo(a))
		"rain":
			var t = mob.target
			var ok := mob._valid_target(t)
			_haz().rain(t if ok else null, t.global_position if ok else at + fwd * 6.0, a, dmg, _hinfo(a))
		"spokes":
			for i in int(a.spokes):
				_lane(a, dmg, fwd.rotated(Vector3.UP, TAU * i / float(a.spokes)))
		"ring":
			_ring(a, dmg, 0.0)
		"beam":
			_haz().beam(a, dmg, _hinfo(a))
		"gust", "volley":
			pass
		_:
			return false
	return true


## Every tick of an attack.
func update_attack(a: Dictionary, t: float) -> void:
	if a.kind == "volley" and _shots < int(a.count) and t >= float(a.windup) + _shots * float(a.gap):
		_shots += 1
		_shoot(a)
	elif a.kind == "ring" and _shots < int(a.get("waves", 1)) - 1 and t >= float(a.windup) + (_shots + 1) * 0.45:
		_shots += 1
		_ring(a, float(a.damage) * mob._damage_mult, 0.5 * (_shots % 2))


func on_land(a: Dictionary) -> void:
	_aftershock(a, mob.global_position)


func on_attack_end(_a: Dictionary) -> void:
	var r: Array = stage_info().get("rest", [0.7, 1.2])
	_rest_t = randf_range(float(r[0]), float(r[1]))


func on_melee_hit(t: Node3D, a: Dictionary) -> void:
	if a.get("grab", false) and _grab.is_empty():
		_start_grab(t, a)


## A parry chips its stance; enough of them break it like blows do.
func on_parried() -> void:
	mob._poise -= float(mob.def.get("poise", 100.0)) * PARRY_POISE
	mob._poise_regen_t = 3.0


## True while a missed or finished big move leaves it open, or it is down.
func is_open() -> bool:
	if mob.state == Mob.State.STAGGER:
		return true
	var a := mob._attack
	if mob.state != Mob.State.ATTACK or a.is_empty() or float(a.recover) < 0.7:
		return false
	return mob._attack_t >= float(a.windup) + float(a.strike) + float(a.hold)


func damage_mult(info: Dictionary) -> float:
	if _trans_t > 0.0:
		info["guarded"] = true
		return 0.0
	if is_open():
		info["poise"] = float(info.get("poise", 10.0)) * PUNISH_POISE
		info["punish"] = true
		return PUNISH_MULT
	return 1.0


## Stops a blow at the next stage's mark, and everything during a transition.
func filter_damage(amount: float) -> float:
	if amount >= mob.max_health * OVERKILL:
		return amount
	if _trans_t > 0.0:
		return 0.0
	if stage < stage_count():
		var mark := float(data.stages[stage].at) * mob.max_health
		if mob.health > mark and mob.health - amount < mark:
			return mob.health - mark
	return amount


func on_damaged() -> void:
	var want := stage_for_health()
	if want > stage:
		_begin_stage(want)


# --- stages --------------------------------------------------------------------

func _begin_stage(n: int) -> void:
	_release_grab(false)
	stage = n
	_opener = String(stage_info().get("open", ""))
	_since_peril = 0
	if is_instance_valid(hazards):
		hazards.clear()
	mob._hazards.clear()
	mob._attack = {}
	if mob._burrowed:
		mob._surface()
		mob._attack = {}
	mob.rig.stop_action()
	mob._poise = float(mob.def.get("poise", 100.0))
	var last := n == stage_count()
	if last and not mob.enraged:
		mob._enrage()        # aura, eyes
	_apply_stage()           # the fight's own tempo, not the plain enrage's
	_trans_t = TRANSITION_SEC
	mob._set_state(Mob.State.ALERT)
	mob._state_t = TRANSITION_SEC
	mob.rig.play(&"alert", 0.45, 0.08, 1.1, 0.35)
	var cs := mob.collision_size()
	MobFx.shockwave(mob.get_parent_node_3d(), mob.global_position, cs.x * 2.0 + 6.0, color())
	mob._shake_players(0.4, 50.0)
	CombatSounds.play("nova", mob.global_position + Vector3(0, cs.y, 0))
	_shove(cs.x + 5.5)
	_tell(&"set_phase", [n])
	if last:
		_tell(&"enrage", [true])
	_music(true)
	var nm := String(stage_info().get("name", ""))
	if is_instance_valid(bar):
		bar.announce(nm)
	stage_changed.emit(n, nm)


## From outside: the last of a pair goes straight to stage `n` when its partner falls, or a little further if it is there already.
func force_stage(n: int) -> void:
	if not engaged or mob.state == Mob.State.DEAD:
		return
	if stage < n:
		_begin_stage(n)
	else:
		mob._tempo *= 0.9
		_hurry()


func _hurry() -> void:
	_rest_t = 0.0
	mob.rig.play(&"alert", 0.45, 0.08, 1.1, 0.35)


func _apply_stage() -> void:
	var s := stage_info()
	mob._tempo = _base_tempo * float(s.get("tempo", 1.0))
	mob._speed_mult = _base_speed * float(s.get("speed", 1.0))
	_ambient_t = float((s.get("ambient", {}) as Dictionary).get("every", 0.0))


## The roar pushes everyone out of arm's reach. It never hurts.
func _shove(radius: float) -> void:
	for t in mob._hostiles():
		if not mob._valid_target(t):
			continue
		var to := Mob._flat(t.global_position - mob.global_position)
		var c := Combat.combatant_of(t)
		if c and to.length() < radius and c.state != Combatant.State.DODGE:
			c._push = (to.normalized() if to.length() > 0.1 else _fwd()) * 11.0
			c._push_w = 1.0


func _physics_process(delta: float) -> void:
	if mob.state == Mob.State.DEAD:
		return
	_rest_t -= delta
	if not _grab.is_empty():
		_update_grab(delta)
	var fighting := mob.state in [Mob.State.ALERT, Mob.State.CHASE, Mob.State.ATTACK, Mob.State.STAGGER]
	if fighting and not engaged and mob._valid_target(mob.target):
		_engage()
	elif engaged and not fighting:
		_disengage()
	if _trans_t > 0.0:
		_trans_t -= delta
		if _trans_t <= 0.0:
			_open_stage()
	if not engaged:
		_at_rest(delta)
		return
	# Poise mends slowly once you stop pressing.
	if mob._hurt_t > POISE_WAIT:
		var full := float(mob.def.get("poise", 100.0))
		mob._poise = minf(mob._poise + full * POISE_REGEN * delta, full)
	_ambient(delta)
	_watch_arena(delta)


## Right after the roar: the new stage's signature move.
func _open_stage() -> void:
	if _opener == "" or not mob.ai_enabled or not mob._valid_target(mob.target) or mob.state not in [Mob.State.ALERT, Mob.State.CHASE]:
		return
	var a := mob._attack_by_id(_opener)
	if not a.is_empty():
		mob._start_attack(a)


## Some stages turn the arena itself against you, between its own moves.
func _ambient(delta: float) -> void:
	var am: Dictionary = stage_info().get("ambient", {})
	if am.is_empty() or _trans_t > 0.0 or not (mob.ai_enabled or mob.afar) or not mob._valid_target(mob.target):
		return
	_ambient_t -= delta
	if _ambient_t > 0.0 or mob.state == Mob.State.STAGGER or not _grab.is_empty():
		return
	_ambient_t = float(am.every) * randf_range(0.8, 1.2)
	if am.get("kind", "") == "gust":
		_gust(am, float(am.delay))
		return
	_haz().rain(mob.target, mob.target.global_position, am, float(am.damage) * mob._damage_mult, _hinfo(am))


## Calls the wind across whoever it fights: from one side or the other, never out of the
## arena. The cloak swings round first (MobRig.blown), then the ground shows the lanes.
func _gust(o: Dictionary, delay: float, of := {}) -> void:
	var t: Node3D = mob.target if mob._valid_target(mob.target) else null
	if t == null:
		return
	var to := Mob._flat(t.global_position - mob.global_position)
	var dir := (to.normalized() if to.length() > 0.5 else _fwd()).cross(Vector3.UP)
	if randf() < 0.5:
		dir = -dir
	var in_ := Mob._flat(mob.home - t.global_position)
	if in_.length() > 5.0 and absf(dir.dot(in_.normalized())) < 0.5:     # near the rim it blows inward, not along it
		dir = (dir * signf(dir.dot(in_) + 0.001) + in_.normalized()).normalized()
	elif dir.dot(in_) < 0.0 and in_.length() > 5.0:
		dir = -dir
	mob.rig.blown = dir
	var g := o.duplicate()
	g["delay"] = delay
	var info := {"type": o.get("type", &"frost"), "poise": 14.0, "stagger": false, "from_afar": true}
	if of.has("_n"):
		g["_n"] = of._n
	_haz().gust(t, dir, g, float(o.damage) * mob._damage_mult, info)


## You left the arena and stopped fighting: it goes home.
func _watch_arena(delta: float) -> void:
	if mob.afar:
		return
	var t = mob.target
	var leash := float(mob.def.get("leash", 50.0))
	if mob._valid_target(t) and mob._hurt_t > 4.0 and Mob._flat(t.global_position - mob.home).length() > leash * 1.4:
		_far_t += delta
		if _far_t > 3.0:
			_far_t = 0.0
			mob.target = null
			mob._attack = {}
			mob.rig.stop_action()
			mob._set_state(Mob.State.RETURN)
	else:
		_far_t = 0.0


func _engage() -> void:
	engaged = true
	hits_on_players = 0
	_return_t = 0.0
	stage = stage_for_health()
	_apply_stage()
	_rest_t = maxf(_rest_t, 0.0)
	show_bar()
	_tell(&"set_phase", [stage])
	_music(true)
	engaged_changed.emit(true)


func show_bar() -> void:
	if not is_instance_valid(bar):
		bar = Bar.new()
		bar.fight = self
		add_child(bar)
	bar.open()


## You died or left: back to the first stage, hazards and helpers gone.
func _disengage() -> void:
	engaged = false
	_release_grab(false)
	_trans_t = 0.0
	_opener = ""
	stage = 1
	_apply_stage()
	if mob.enraged:
		mob.enraged = false
		mob.rig._eye_energy = _base_eye
		if is_instance_valid(mob._aura):
			mob._aura.queue_free()
		mob._aura = null
	mob.rig.blown = Vector3.ZERO
	mob._poise = float(mob.def.get("poise", 100.0))
	mob._cooldowns.clear()
	mob._hazards.clear()
	if is_instance_valid(hazards):
		hazards.clear()
	for w: WeakRef in mob._summons:
		var m = w.get_ref()
		if m and is_instance_valid(m):
			MobFx.dust(mob.get_parent_node_3d(), m.global_position + Vector3(0, 0.6, 0), color(), 1.0, 10)
			m.queue_free()
	mob._summons.clear()
	if is_instance_valid(bar):
		bar.close()
	_tell(&"enrage", [false])
	_tell(&"set_phase", [1])
	_music(false)
	engaged_changed.emit(false)


func _at_rest(delta: float) -> void:
	if mob.state == Mob.State.RETURN:
		_return_t += delta
		if _return_t > 25.0 and mob._hurt_t > 10.0:
			_return_t = 0.0
			mob.global_position = mob.home + Vector3(0, 0.5, 0)   # walled off from its own lair
	else:
		_return_t = 0.0
		if mob.health < mob.max_health and mob._hurt_t > 4.0 and mob.ai_enabled:
			mob.health = mob.max_health


func _on_died(_m: Mob) -> void:
	_release_grab(false)
	if is_instance_valid(hazards):
		hazards.clear()
	for w: WeakRef in mob._summons:
		var s = w.get_ref()
		if s and is_instance_valid(s) and not s.is_dead():
			s._die(null)          # they go down with it (no loot, no XP)
	mob._summons.clear()
	if is_instance_valid(bar):
		bar.close()
	if engaged:
		engaged = false
		_music(false)
		engaged_changed.emit(false)


# --- rewards --------------------------------------------------------------------

## On top of the catalog table and the region's roll: always a gem and an
## elixir, gear on a first kill (sometimes later), a treasure for not being hit.
func bonus_loot(rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var region := LootTables.region_at(mob)
	if region < 0 and not (mob.def.get("biomes", []) as Array).is_empty():
		region = int(mob.def.biomes[0])
	var tier := clampi(EconomyBalance.gear_tier_for_level(mob.level) + 2, 3, 5)
	var cats := ["gem", "elixir"]
	if hits_on_players == 0 and stage == stage_count():
		cats.append("treasure")
	for c: String in cats:
		var id := String(LootTables.pick(region, c, tier, rng))
		if id != "":
			out.append({"id": id, "count": 1})
	if rng.randf() < (1.0 if bool(mob.get_meta("first_kill", false)) else 0.3):
		var gear := ItemCatalog.random_drop(tier, "", rng)
		if gear != "":
			out.append({"id": gear, "count": 1})
	return out


# --- move kinds -------------------------------------------------------------------

func color() -> Color:
	var c: Dictionary = mob.def.colors
	return c.get("glow", c.get("breath", c.get("eye", Color(1, 0.7, 0.3))))


func _fwd() -> Vector3:
	var f := Mob._flat(-mob.global_transform.basis.z)
	return f.normalized() if f.length_squared() > 0.001 else Vector3.FORWARD


func _haz() -> Node3D:
	if not is_instance_valid(hazards):
		hazards = Hazards.new()
		hazards.mob = mob
		hazards.name = "BossHazards"
		mob.get_parent().add_child(hazards)
	return hazards


## Ground blasts can't be blocked or parried: roll, jump, or be elsewhere.
func _hinfo(a: Dictionary) -> Dictionary:
	return {"type": a.get("type", &"blunt"), "unblockable": true, "poise": 14.0,
		"stagger": a.get("stagger", false), "knockback": Vector3.ZERO}


func _aftershock(a: Dictionary, at: Vector3) -> void:
	if a.has("wave"):
		var w: Dictionary = a.wave
		for i in int(w.get("count", 1)):
			_haz().wave(at, float(w.get("speed", 9.0)), float(w.get("reach", 15.0)), i * float(w.get("gap", 0.6)),
				float(w.get("damage", 20.0)) * mob._damage_mult, _hinfo(a).merged({"air": w.get("air", false)}))
	if a.has("pool"):
		_haz().pool(at, float(a.radius) * 0.75, float(a.pool), 5.0 * mob._damage_mult, a.get("type", &"magic"))


func _lane(a: Dictionary, dmg: float, dir: Vector3) -> void:
	var step := float(a.radius) * 1.3
	var shared := {}      # one hit per lane
	for i in int(float(a.range) / step):
		mob._hazards.append({"at": mob.global_position + dir * (mob.collision_size().x + 0.8 + i * step), "t": 0.05 * i,
			"radius": float(a.radius), "dmg": dmg, "knock": float(a.knockback), "info": mob._info(a), "hit": shared,
			"fx": "spikes", "color": color(), "spike": String(a.get("spike", "stone"))})


func _shoot(a: Dictionary) -> void:
	if not mob._valid_target(mob.target):
		return
	var from := mob.rig.mouth.global_position
	var aim := mob._lead(mob.target, from, float(a.speed), float(a.get("lead", 0.65)))
	_fire(a, from, aim - from, float(a.damage) * mob._damage_mult, true)


func _ring(a: Dictionary, dmg: float, turn: float) -> void:
	var n := int(a.count)
	var at := mob.global_position + Vector3(0, 1.0, 0)
	var r := mob.collision_size().x + 0.6
	for i in n:
		var d := _fwd().rotated(Vector3.UP, TAU * (i + turn) / n)
		var p := _fire(a, at + d * r, d, dmg, false)
		if i % 4 != 0:            # a light on every fourth is plenty
			for c in p.get_children():
				if c is OmniLight3D:
					c.queue_free()


func _fire(a: Dictionary, from: Vector3, dir: Vector3, dmg: float, homing: bool) -> Node3D:
	var info := mob._info(a)
	info["projectile"] = true
	var p := MobProjectile.fire(mob.get_parent_node_3d(), mob, from, from + dir, float(a.speed), dmg, info,
		String(a.get("projectile", "fire")), color())
	if not homing:
		p._target = null
	return p


# --- grabs ------------------------------------------------------------------------

func _start_grab(t: Node3D, a: Dictionary) -> void:
	var c := Combat.combatant_of(t)
	if c == null or Combat.is_dead(t):
		return
	c.stagger(GRAB_SEC + 0.1, Vector3.ZERO)
	c.held = true
	_grab = {"t": t, "c": c, "time": 0.0, "from": t.global_position, "dmg": float(a.damage) * mob._damage_mult, "bites": 0,
		"type": a.get("type", &"blunt"), "n": int(a.get("_n", 0))}
	a["hold"] = float(a.hold) + GRAB_SEC
	if "_act_len" in mob.rig:
		mob.rig._act_len.z += GRAB_SEC
	if mob.afar:
		mob.call("hold_longer", GRAB_SEC)


func _update_grab(delta: float) -> void:
	var t = _grab.t
	var still: bool = int(mob._attack.get("_n", -1)) == int(_grab.n) and mob.state == Mob.State.ATTACK
	if not is_instance_valid(t) or Combat.is_dead(t) or not still:
		_release_grab(false)
		return
	_grab.time += delta
	var cs := mob.collision_size()
	var spot: Vector3 = mob.global_position + _fwd() * (cs.x + 0.8) + Vector3(0, clampf(cs.y * 0.3, 0.4, 2.0), 0)
	(t as Node3D).global_position = (_grab.from as Vector3).lerp(spot, smoothstep(0.0, 0.2, float(_grab.time)))
	if t is CharacterBody3D:
		t.velocity = Vector3.ZERO
	if int(_grab.bites) < 2 and float(_grab.time) > 0.4 * (int(_grab.bites) + 1):
		_grab.bites += 1
		mob._shake_players(0.15, 12.0)
		mob.deal_damage_to(t, float(_grab.dmg) * 0.3, {"type": _grab.type, "unblockable": true, "undodgeable": true, "poise": 0.0})
	if not _grab.is_empty() and float(_grab.time) >= GRAB_SEC:
		_release_grab(true)


func _release_grab(thrown: bool) -> void:
	if _grab.is_empty():
		return
	var g := _grab
	_grab = {}
	if not is_instance_valid(g.c):
		return
	g.c.held = false
	if thrown and is_instance_valid(g.t):
		mob.deal_damage_to(g.t, float(g.dmg) * 0.5, {"type": &"blunt", "unblockable": true, "undodgeable": true, "stagger": true,
			"heavy": true, "poise": 0.0, "knockback": _fwd() * 13.0 + Vector3(0, 3.0, 0)})
	elif g.c.state == Combatant.State.STAGGER:
		g.c._t = minf(g.c._t, g.c._state_time + 0.2)


# --- others -----------------------------------------------------------------------

func _tell(method: StringName, args: Array) -> void:
	if not is_instance_valid(_look):
		_look = null
		var from: Array[Node] = [mob.rig]
		from.append_array(mob.get_children())
		from.append_array(mob.rig.get_children())
		for n in from:
			if n != self and n.has_method("set_phase"):
				_look = n
				break
	if _look and _look.has_method(method):
		_look.callv(method, args)


func _music(on: bool) -> void:
	var e := mob.get_tree().root.get_node_or_null("Essentials") if mob.is_inside_tree() else null
	var m = e.get("music") if e else null
	if m is Node and m.has_method("set_boss"):
		m.call("set_boss", on, stage)


## Said once a session, the first time a blow has to be rolled.
func _hint() -> void:
	if _hinted or not mob._valid_target(mob.target) or not Combat.is_local_player(mob.target):
		return
	_hinted = true
	Combat.events.notice.emit("Crimson blows can't be blocked or parried. Roll through them (%s)." % Controls.key("dodge"))

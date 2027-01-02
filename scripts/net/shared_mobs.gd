extends Node
## One set of monsters for the two of you beyond the Wall (child of Together).
##
## Every monster has one game that leads it: the one that put it there. That game tells the other where it stands, how it
## fares and when it strikes; the other shows it as a FriendMob. Who wounds it tells its own game (`blow`); whom it wounds is
## decided in that player's game. Both get their own loot and experience for what falls near them.
##
## Bands (bands.gd): a square of land, a castle or a lair that one game has filled stays empty in the other. When one of you
## goes too far off, pauses, leaves or is cut off, the monsters beside the other go over to their game (`give`, `take_all`).

const FriendMob := preload("res://scripts/net/friend_mob.gd")
const Bands := preload("res://scripts/net/bands.gd")

const SHOW := 320.0          # m from the other player: from here on they see it
const HIDE := 380.0
const NEAR := 70.0           # nearer than this, or fighting, it is told at every beat
const GIVES := 300.0         # m: as near as this to the other it goes over to them instead of vanishing
const REWARD := 80.0         # m from its fall: loot and experience for you too
const AWAY := 420.0          # m from you: one you took over is let go
const PAUSED_FOR := 1.0      # s of a pause until the other takes over
const PER_PACKET := 30
const ROW := 9

## net id -> {mob, own: the player here or theirs has hurt it, hard: the last blow, by: who}
var led := {}
var seen := {}               # net id there -> FriendMob
var taken := {}              # net id there -> what was theirs and is yours now
var _next := randi() % 4000000
var _behind := INF
var _beat := 0
var _scan_t := 0.0
var _bands_t := 0.0
var _paused := 0.0
var _said := 0
var _given := {}             # key -> msec: gone over a moment ago
var _theirs := {}
var _on := false
var _net: Node               # Together
var _msec := 0


func _init(net: Node) -> void:
	_net = net
	name = "SharedMobs"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


## You, once you stand beyond the Wall.
func me() -> Adventurer:
	return _net._me() if _net._place() == 2 else null


## The hour of the other's clock, in msec.
func there() -> float:
	return Time.get_ticks_msec() - _behind


## 0 nobody, 1 the player of the game that leads it, 2 the other one, 3 somebody only they can see
func whom(code: float) -> Node3D:
	match int(code):
		1, 3:
			return _net.body if is_instance_valid(_net.body) else null
		2:
			return me()
	return null


func _spawner() -> MobSpawner:
	return get_tree().current_scene.get_node_or_null("Mobs") as MobSpawner


func _keepers() -> Array:
	return [_spawner(), get_tree().current_scene.get_node_or_null("GateWardens")].filter(func(n: Node) -> bool: return n != null)


# ------------------------------------------------------------------ together in one land, and apart again

## Called at every beat of the line (Together), 20 times a second.
func beat() -> void:
	var on: bool = _net.joined and _net._place() == 2 and _net.friend_place == 2 and is_instance_valid(_net.body)
	if on != _on:
		_on = on
		if on:
			_begin()
		else:
			_end()
	if not taken.is_empty():
		_mind_taken()
	if not on:
		return
	_scan_t -= _net.SEND_EVERY
	if _scan_t <= 0.0:
		_scan_t = 0.25
		_scan()
	_bands_t -= _net.SEND_EVERY
	if _bands_t <= 0.0:
		_bands_t = 0.5
		_tell_bands()
	_paused = _paused + _net.SEND_EVERY if get_tree().paused else 0.0
	if _paused > PAUSED_FOR:
		for id: int in led.keys():
			var m: Variant = led[id].mob
			if is_instance_valid(m) and not m.is_dead() and m.brain == null and not m.has_meta("story") and not m.has_meta(Combat.KEPT) and _off(m) < GIVES * 0.5:
				give(m)
				m.queue_free()
	_tell_states()


func _begin() -> void:
	_said = 0
	_behind = INF
	Bands._taker = _pass_on


func _end() -> void:
	for id: int in led.keys():
		_forget(id)
	take_all()
	_theirs.clear()
	_given.clear()
	_settle_bands()
	Bands._taker = Callable()


## Is there still something for beat() to do once the other has gone?
func busy() -> bool:
	return _on or not taken.is_empty()


## Theirs beside you go on as yours.
func take_all() -> void:
	for id: int in seen.keys():
		_take(id)
	seen.clear()


func _take(id: int) -> void:
	var m: Variant = seen.get(id)
	seen.erase(id)
	if not is_instance_valid(m) or m.is_queued_for_deletion() or not is_instance_valid(get_tree().current_scene):
		return
	m.take_over()
	if not m.is_dead():
		taken[id] = m


## What you took over is let go again when you are far from it.
func _mind_taken() -> void:
	var you := me()
	for id: int in taken.keys():
		var m: Variant = taken[id]
		if not is_instance_valid(m) or m.is_dead():
			taken.erase(id)
			var key := String(m.get_meta(Bands.BAND, "")) if is_instance_valid(m) else ""
			if you and key != "" and not taken.values().any(func(o: Variant) -> bool: return is_instance_valid(o) and not o.is_dead() and o.get_meta(Bands.BAND, "") == key):
				for k: Node in _keepers():
					k.lose(key, true)
			_settle_bands()
		elif you and m.is_inside_tree() and m.global_position.distance_to(you.global_position) > AWAY:
			taken.erase(id)
			Bands.let_go(m)
			_settle_bands()


# ------------------------------------------------------------------ yours: telling about them

func _off(m: Mob) -> float:
	return m.global_position.distance_to(_net.body.global_position) if is_instance_valid(_net.body) else INF


func _scan() -> void:
	for m: Node in get_tree().get_nodes_in_group("mobs"):
		if not m is Mob or m.afar or m.is_dead() or not m.is_inside_tree() or m.is_queued_for_deletion() or m.has_meta("net_id") or m.has_meta(&"own_fight"):
			continue
		if _off(m) < SHOW:
			_show(m)
	for id: int in led.keys():
		var m: Variant = led[id].mob
		if not is_instance_valid(m) or m.is_queued_for_deletion():
			led.erase(id)
			_net._send(_net.Kind.MOB_OUT, id)
		elif not m.is_dead() and _off(m) > HIDE:
			_forget(id)
			_net._send(_net.Kind.MOB_OUT, id)


## How many levels it stands above what its place has for you: there, it stands as many above the other.
static func _usual(m: Mob, at: Vector3) -> int:
	var t := EconomyBalance.zone_t(Vector2(at.x, at.z))
	return EconomyBalance.boss_level(t) if m.is_boss else EconomyBalance.mob_level(t)


func _show(m: Mob) -> void:
	_next += 1
	var id := _next
	m.set_meta("net_id", id)
	led[id] = {"mob": m, "own": m._yours, "hard": false, "by": 0}
	m.damaged.connect(_on_damaged.bind(id))
	m.died.connect(_on_died.bind(id))
	m.attack_began.connect(_on_attack.bind(id))
	_net._send(_net.Kind.MOB_IN, {"id": id, "kind": String(m.mob_id), "above": m.level - _usual(m, m.home), "elite": m.elite, "title": m.title,
		"growth": m.growth, "size": float(m.def.get("size", 1.0)), "colors": m.def.get("colors", {}), "at": m.global_position, "yaw": m.rotation.y,
		"home": m.home, "stay": m.stay_put, "lookout": m.lookout, "post_yaw": m.post_yaw, "share": m.health / maxf(m.max_health, 1.0),
		"band": String(m.get_meta(Bands.BAND, "")), "squad": String(m.get_meta("squad", "")), "banner": m.get_meta("banner") if m.has_meta("banner") else null,
		"stage": m.fight.stage if m.fight else 1, "ward": m._ward > 0.0, "fresh": m.rig._spawn < 1.0, "t": Time.get_ticks_msec()})


func _forget(id: int) -> void:
	var m: Variant = led[id].mob
	led.erase(id)
	if not is_instance_valid(m):
		return
	m.remove_meta("net_id")
	for s: Array in [[m.damaged, _on_damaged], [m.died, _on_died], [m.attack_began, _on_attack]]:
		if s[0].is_connected(s[1].bind(id)):
			s[0].disconnect(s[1].bind(id))


func _on_damaged(amount: float, source: Node, id: int) -> void:
	if not led.has(id):
		return
	var e: Dictionary = led[id]
	e.hard = amount >= e.mob.max_health * 0.3
	e.by = 2 if source == _net.body and source != null else (1 if source == me() and source != null else 3)
	if e.by != 2 and is_instance_valid(source) and not source.has_meta("stranger"):
		e.own = true


func _on_attack(a: Dictionary, id: int) -> void:
	if not _on or not led.has(id):
		return
	var more := {}      # only what this one blow has of its own
	var plain: Dictionary = led[id].mob._attack_by_id(String(a.id))
	for k: Variant in a:
		if k is String and (a[k] is float or a[k] is int or a[k] is bool) and (not plain.has(k) or plain[k] != a[k]):
			more[k] = a[k]
	_net._send(_net.Kind.MOB_ACT, [id, Time.get_ticks_msec(), String(a.id), more])


func _on_died(m: Mob, id: int) -> void:
	if not led.has(id):
		return
	var e: Dictionary = led[id]
	_net._send(_net.Kind.MOB_ACT, [id, Time.get_ticks_msec(), "die", [e.by, e.hard]])
	_wiped(m)
	_forget.call_deferred(id)      # its signals are still being told


## The last of a band has fallen: it is beaten in both games.
func _wiped(m: Mob) -> void:
	var key := String(m.get_meta(Bands.BAND, ""))
	if key == "":
		return
	var many := 1
	for o: Node in get_tree().get_nodes_in_group("mobs"):
		if o != m and o is Mob and o.get_meta(Bands.BAND, "") == key:
			many += 1
			if not o.is_dead():
				return
	if _on:
		_net._send(_net.Kind.WIPED, [key, many, m.global_position])


func _tell_states() -> void:
	_beat += 1
	var row := PackedFloat32Array()
	for id: int in led:
		var m: Variant = led[id].mob
		if not is_instance_valid(m) or m.is_dead() or not m.is_inside_tree():
			continue
		if m.state in [Mob.State.IDLE, Mob.State.WANDER, Mob.State.RETURN] and _beat % 2 != id % 2 and _off(m) > NEAR:
			continue
		var bits: int = m.state
		bits |= FriendMob.ENGAGED if m.engaged else 0
		bits |= FriendMob.BURROWED if m._burrowed else 0
		bits |= FriendMob.RAGING if m.enraged else 0
		bits |= FriendMob.WARDED if m._ward > 0.0 else 0
		bits |= FriendMob.EASE if m.rig.ease_goal > 0.5 else 0
		bits |= FriendMob.GRAZE if m.rig.graze_goal > 0.5 else 0
		bits |= FriendMob.PERCHED if m.rig.perched > 0.5 else 0
		bits |= FriendMob.AFLOAT if m.rig.afloat > 0.5 else 0
		bits |= FriendMob.SUNK if m.rig._sink > 0.5 else 0
		if m.fight:
			bits += FriendMob.STAGE * int(m.fight.stage)
		var after := 0.0
		if is_instance_valid(m.target):
			after = 1.0 if m.target == me() else (2.0 if m.target == _net.body else 3.0)
		var p: Vector3 = m.global_position
		row.append_array([id, p.x, p.y, p.z, m.rotation.y, bits, m.health / maxf(m.max_health, 1.0), after, 0.0])
		if row.size() >= PER_PACKET * ROW:
			_net._send(_net.Kind.MOBS, [Time.get_ticks_msec(), row], false)
			row = PackedFloat32Array()
	if not row.is_empty():
		_net._send(_net.Kind.MOBS, [Time.get_ticks_msec(), row], false)


## Too far from you (Bands.let_go): the other goes on with it, if they are there.
func _pass_on(m: Node) -> void:
	if _on and m is Mob and not m.afar and not m.is_dead() and m.is_inside_tree() and _off(m) < GIVES:
		give(m)


func give(m: Mob) -> void:
	if not m.has_meta("net_id"):
		return
	var id: int = m.get_meta("net_id")
	_forget(id)
	_net._send(_net.Kind.GIVE, id)
	var key := String(m.get_meta(Bands.BAND, ""))
	if key != "":
		_given[key] = Time.get_ticks_msec()
		_settle_bands()
		for k: Node in _keepers():
			k.lose(key, false)


# ------------------------------------------------------------------ bands

func _tell_bands() -> void:
	var own: Array = []
	for k: Node in _keepers():
		own.append_array(k.held())
	var kept := {}
	for id: int in taken:
		if is_instance_valid(taken[id]):
			kept[String(taken[id].get_meta(Bands.BAND, ""))] = true
	var all := [own, kept.keys()]
	if all.hash() != _said:
		_said = all.hash()
		_net._send(_net.Kind.BANDS, all)
	_settle_bands()


func _settle_bands() -> void:
	var now := {}
	for k: String in _theirs:
		now[k] = true
	for id: int in taken:      # what you took over is nobody else's either, your own spawner's included
		if is_instance_valid(taken[id]):
			now[String(taken[id].get_meta(Bands.BAND, ""))] = true
	for k: String in _given.keys():
		if Time.get_ticks_msec() - int(_given[k]) > 4000:
			_given.erase(k)
		else:
			now[k] = true
	now.erase("")
	Bands.theirs = now


func _hear_bands(all: Array) -> void:
	if all.size() != 2 or not all[0] is Array or not all[1] is Array:
		return
	_theirs.clear()
	var own := {}
	for k: Variant in all[0]:
		if k is String:
			own[k] = true
			_theirs[k] = true
	for k: Variant in all[1]:
		if k is String:
			_theirs[k] = true
	_settle_bands()
	# Both had filled the same place before you met: the host's stay.
	if _net.role != _net.Role.GUEST:
		return
	var lost := {}
	var land := _spawner()
	for m: Variant in get_tree().get_nodes_in_group("mobs") + (land.waiting() if land else []):
		if is_instance_valid(m) and m is Mob and not m.afar and not m.is_dead() and own.has(m.get_meta(Bands.BAND, "")) and not _given.has(m.get_meta(Bands.BAND)):
			lost[m.get_meta(Bands.BAND)] = true
			m.queue_free()
	for key: String in lost:
		for k: Node in _keepers():
			k.lose(key, false)


# ------------------------------------------------------------------ theirs: hearing about them

func hear(kind: int, what: Variant) -> void:
	if _net._place() != 2:
		return
	var K: Dictionary = _net.Kind
	if kind == K.MOB_IN and what is Dictionary:
		_comes(what)
	elif kind == K.MOB_OUT and what is int:
		var m: Variant = seen.get(what)
		seen.erase(what)
		if is_instance_valid(m) and not m.is_dead():
			m.queue_free()
	elif kind == K.GIVE and what is int:
		_take(what)
	elif kind == K.MOBS and what is Array and what.size() == 2 and what[0] is int and what[1] is PackedFloat32Array:
		_states(what[0], what[1])
	elif kind == K.MOB_ACT and what is Array and what.size() == 4 and what[0] is int and what[1] is int and what[2] is String:
		var m: Variant = seen.get(what[0])
		if is_instance_valid(m):
			m.does(what[1], what[2], what[3])
			if what[2] == "die":
				seen.erase(what[0])
				if not m.is_inside_tree():
					m.queue_free()
	elif kind == K.BANDS and what is Array:
		_hear_bands(what)
	elif kind == K.WIPED and what is Array and what.size() == 3 and what[0] is String and what[1] is int and what[2] is Vector3:
		if String(what[0]).begins_with("s:"):
			var sp := _spawner()
			if sp and sp.squads:
				sp.squads.toll(String(what[0]).substr(2), clampi(what[1], 1, 8), Vector2(what[2].x, what[2].z))
		for k: Node in _keepers():
			k.lose(what[0], true)
	elif kind == K.BLOW and what is Array and what.size() == 4 and what[0] is int and what[1] is float and is_finite(what[1]) and what[2] is Dictionary:
		_struck(what[0], what[1], what[2], what[3])
	elif kind == K.MOB_ASK and what is Array and what.size() == 3 and what[0] is int and what[2] is float and led.has(what[0]):
		_asked(led[what[0]].mob, what[1], what[2])


static func _sound(d: Dictionary) -> bool:
	for k: Array in [["id", TYPE_INT], ["kind", TYPE_STRING], ["above", TYPE_INT], ["elite", TYPE_STRING], ["title", TYPE_STRING], ["growth", TYPE_FLOAT],
			["size", TYPE_FLOAT], ["colors", TYPE_DICTIONARY], ["at", TYPE_VECTOR3], ["yaw", TYPE_FLOAT], ["home", TYPE_VECTOR3], ["stay", TYPE_BOOL],
			["lookout", TYPE_BOOL], ["post_yaw", TYPE_FLOAT], ["share", TYPE_FLOAT], ["band", TYPE_STRING], ["squad", TYPE_STRING], ["stage", TYPE_INT],
			["ward", TYPE_BOOL], ["fresh", TYPE_BOOL], ["t", TYPE_INT]]:
		if typeof(d.get(k[0])) != k[1]:
			return false
	return MobCatalog.has(StringName(d.kind)) and d.at.is_finite() and d.home.is_finite() and d.colors.values().all(func(c: Variant) -> bool: return c is Color)


func _comes(d: Dictionary) -> void:
	if not _sound(d) or seen.has(d.id):
		return
	if taken.has(d.id):      # it has come back with its own game: yours was only standing in for it
		if is_instance_valid(taken[d.id]):
			taken[d.id].queue_free()
		taken.erase(d.id)
	var at: Vector3 = d.home
	var t := EconomyBalance.zone_t(Vector2(at.x, at.z))
	var boss: bool = MobCatalog.get_def(StringName(d.kind)).get("boss", false)
	d["level"] = (EconomyBalance.boss_level(t) if boss else EconomyBalance.mob_level(t)) + clampi(d.above, -6, 12)
	var m: Mob = FriendMob.make(d, self)
	if d.band != "":
		m.set_meta(Bands.BAND, d.band)
	seen[d.id] = m
	m.moved([d.t, d.at, d.yaw, 0, d.share, 0.0])
	var scene := get_tree().current_scene
	var gen: Variant = scene.get("gen")
	if gen:
		m.ground_height = gen.height_at
	var ready := func() -> void:
		if d.squad != "" and d.banner is Color:
			BandBanner.raise(m, d.squad, d.banner)
		if HiddenMounts.LAIRS.has(m.mob_id) and HiddenMounts.at_home(m.mob_id) and not HiddenMounts.memory(m.mob_id).get("beaten", false):
			HiddenMounts.meet(m, scene)      # beaten together, it is there for each of you to take
	var sp := _spawner()
	if sp:
		sp.let_in(m, ready, sp, is_instance_valid(me()) and me().global_position.distance_to(d.at) < 60.0)
	else:
		scene.add_child(m)
		ready.call()


func _states(at: int, rows: PackedFloat32Array) -> void:
	var gap := float(Time.get_ticks_msec() - at)
	_behind = minf(gap, _behind + 0.5)
	for i in range(0, rows.size() - ROW + 1, ROW):
		var m: Variant = seen.get(int(rows[i]))
		if is_instance_valid(m):
			var p := Vector3(rows[i + 1], rows[i + 2], rows[i + 3])
			if p.is_finite() and is_finite(rows[i + 4]) and is_finite(rows[i + 6]):
				m.moved([at, p, rows[i + 4], int(rows[i + 5]), clampf(rows[i + 6], 0.0, 1.0), rows[i + 7]])


# ------------------------------------------------------------------ blows, there and back

## You (or yours) have hit one of theirs.
func blow(m: Mob, share: float, source: Node, info: Dictionary, poise: float) -> void:
	var more := {"poise": poise}
	for k: String in ["stagger", "crit", "heavy", "dot", "guarded", "punish", "riposte", "weak"]:
		if info.get(k, false) == true:
			more[k] = true
	for k: String in ["knockback", "push"]:
		if info.get(k) is Vector3:
			more[k] = info[k]
	more["type"] = String(info.get("type", "slash"))
	_net._send(_net.Kind.BLOW, [m.get("id"), share, more, source == me()])


func ask(m: Mob, what: String, much: float) -> void:
	_net._send(_net.Kind.MOB_ASK, [m.get("id"), what, much])


## They have hit one of yours.
func _struck(id: int, share: float, more: Dictionary, in_person: Variant) -> void:
	if not led.has(id) or not is_instance_valid(led[id].mob) or not is_instance_valid(_net.body):
		return
	var m: Mob = led[id].mob
	if m.is_dead() or not m.is_inside_tree():
		return
	var info := {}
	for k: Variant in more:
		if k in ["poise", "stagger", "crit", "heavy", "dot", "guarded", "punish", "riposte", "weak", "knockback", "push", "type"]:
			info[k] = more[k]
	if not (info.get("poise") is float and is_finite(info.poise)):
		info["poise"] = 0.0
	for k: String in ["knockback", "push"]:
		if info.has(k) and not (info[k] is Vector3 and info[k].is_finite()):
			info.erase(k)
	var amount := clampf(share, 0.0, 2.0) * m.max_health
	var had := m.health
	m.take_damage(amount, _net.body, info)
	if m.health < had and in_person == true:
		Combat._feedback(_net.body, m, amount, info)
	if m.is_dead():
		var mine: bool = led.has(id) and led[id].own
		rewards(m, mine)


func _asked(m: Variant, what: Variant, much: float) -> void:
	if not is_instance_valid(m) or m.is_dead() or not is_finite(much):
		return
	match what:
		"stagger":
			m.stagger(clampf(much, 0.0, 6.0))
		"parried":
			if m.fight:
				m.fight.on_parried()
		"holds":
			if not m._attack.is_empty():
				m._attack["hold"] = float(m._attack.hold) + clampf(much, 0.0, 3.0)
				m.rig._act_len.z += clampf(much, 0.0, 3.0)


## What you get for one that fell by the other's hand, or under the other's lead: your own share, as if you had killed it,
## when you had a hand in it or stood by.
func rewards(m: Mob, hurt_it: bool) -> void:
	var you := me()
	if you and not m.has_meta("loot_dropped") and (hurt_it or (not you.is_dead() and you.global_position.distance_to(m.global_position) < REWARD)):
		Combat.on_monster_death(m, you)
	elif not m.has_meta("loot_dropped") and (m.brain != null or m.holds_gold > 0 or not m.holds.is_empty()):      # what it had taken from you
		Combat.on_monster_death(m, _net.body)
	elif not m.has_meta("loot_dropped"):
		m.set_meta("loot_dropped", true)
		Combat.events.killed.emit(m, _net.body)

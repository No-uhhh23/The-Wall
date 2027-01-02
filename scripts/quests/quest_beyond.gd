extends Node3D
## Side quests in the land beyond. Each active quest whose current step has a
## `site` is set up when you come near (things to find, things to fight, people
## to meet) and cleared away when you leave or it is done. Dying or leaving
## only costs the walk: whatever is still owed is there next time.

const DoorKeeper := preload("res://scripts/outpost/town/doors/door_keeper.gd")
const Hud := preload("res://scripts/quests/quest_hud.gd")
const Props := preload("res://scripts/quests/quest_props.gd")
const Bounty := preload("res://scripts/quests/bounty_data.gd")
const Contracts := preload("res://scripts/quests/contract_gen.gd")
const Rogue := preload("res://scripts/quests/quest_rogue.gd")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const Tales := preload("res://scripts/quests/towns/town_tales.gd")
const Towns := preload("res://scripts/quests/towns/town_beyond.gd")
const ADVENTURER := "res://scenes/characters/adventurer.tscn"
const NEAR := 170.0
const FAR := 260.0

var beyond: Node
var player: Node3D
var gen: BeyondWorldGen
var dialogue: DialogueBox
var towns: Node3D        # the three towns' questlines (towns/town_beyond.gd)
var hud: CanvasLayer

var _live := {}        # quest id -> {step, at, nodes, mobs, uses, who, rogue}
var _spots := {}       # "quest/step" -> ground position
var _busy := false
var _near: Dictionary = {}
var _t := 0.0
var _saved := false    # a spared rogue has already come back this trip


func _ready() -> void:
	beyond = get_parent()
	while not ("ready_to_play" in beyond and beyond.ready_to_play and is_instance_valid(beyond.player)):
		await get_tree().create_timer(0.25, false).timeout
		if not is_inside_tree():
			return
	player = beyond.player
	gen = beyond.gen
	hud = Hud.new()
	hud.scene = beyond
	add_child(hud)
	add_child(hud.marker)
	dialogue = DialogueBox.new()
	dialogue.player = player
	add_child(dialogue)
	towns = Towns.new()
	towns.q = self
	towns.name = "Towns"
	add_child(towns)
	await get_tree().create_timer(1.2, false).timeout
	SideQuests.changed.connect(func() -> void: _t = 0.0)
	set_process(true)
	_started = true


var _started := false


# --------------------------------------------------------------------- places

## Ground you can stand on near a step's site: flat, dry, off the trails' camps.
func site_at(_id: StringName, st: Dictionary) -> Vector3:
	if st.site.has("town"):
		return towns.place(st.site).origin
	var key := "%s/%s" % [st.site.spawn, st.site.off]
	if not _spots.has(key):
		var base: Vector3 = beyond.spawn_position(st.site.spawn)
		var xz: Vector2 = gen.find_flat(Vector2(base.x, base.z) + st.site.off, 48.0, 1.5)
		_spots[key] = Vector3(xz.x, gen.height_at(xz.x, xz.y), xz.y)
	return _spots[key]


## `up`: how far above `p` to start looking down (a little, under a roof).
func ground(p: Vector3, up := 60.0) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + up, p.z), Vector3(p.x, p.y - 120.0, p.z), 1)
	for i in 8:
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			break
		if not hit.collider is CharacterBody3D:      # not on the head of whoever is walking by
			return hit.position
		q.exclude = q.exclude + [hit.rid]
	return Vector3(p.x, gen.height_at(p.x, p.z), p.z)


func around(at: Vector3, r: float, a: float, up := 60.0) -> Vector3:
	return ground(at + Vector3(cos(a) * r, 0, sin(a) * r), up)


## Among houses: the nearest place to `p` that no wall runs through, on the same
## floor as the step, that you can stand beside, and a stride from the others.
## "level" = [lowest, highest] looks for ground at that height above the sea instead.
func _open_spot(st: Dictionary, at: Vector3, r: float, a: float, p: Vector3, others: Array) -> Vector3:
	var lv: Array = st.get("level", [at.y - 0.6, at.y + 0.9])
	for i in (900 if st.has("level") else 160):
		var turn := ceilf(i * 0.5) * (1.0 if i % 2 else -1.0) * 0.31
		var far := r * (1.0 - 0.7 * fposmod(i * 0.618, 1.0)) if not st.has("level") else float(st.spread) * (0.2 + 1.4 * fposmod(i * 0.618, 1.0))
		var q := around(at, r if i == 0 else far, a + turn, 1.5 if not st.has("level") else 6.0)
		if q.y > lv[0] and q.y < lv[1] and _roomy(q, 1.7 if st.has("level") else 0.85) and others.all(func(o): return o.distance_to(q) > minf(1.6 + r * 0.2, 6.0)):
			return q
	push_warning("no open spot for a thing of step %s" % st.id)
	return p


func _roomy(p: Vector3, r: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = r
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.collision_mask = 1
	ask.transform.origin = p + Vector3(0, r + 0.17, 0)
	for hit in get_world_3d().direct_space_state.intersect_shape(ask, 4):
		if not hit.collider is CharacterBody3D:
			return false
	return true


## Things in a town may stand under a roof or a deck.
static func _low(st: Dictionary) -> float:
	return 1.5 if st.site.has("town") else 60.0


# ----------------------------------------------------------------------- loop

func _process(delta: float) -> void:
	if not _started or not is_instance_valid(player):
		return
	_prompts()
	_point()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var want := {}
	for id in SideQuests.active():
		var st := SideQuests.step(id)
		if not st.has("site"):
			continue
		var at := site_at(id, st)
		var d := Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()
		var live: Dictionary = _live.get(id, {})
		if d < (FAR if not live.is_empty() else NEAR) or live.get("keep", false):
			want[id] = st
	for id in _live.keys():
		if not want.has(id) or want[id].id != _live[id].step:
			_clear(id)
	for id in want:
		if not _live.has(id) and not _busy:
			_set_up(id, want[id])
		elif _live.has(id):
			_tick(id, want[id], _live[id])
	_old_friend()


func _clear(id: StringName) -> void:
	var l: Dictionary = _live[id]
	_live.erase(id)
	for n in l.nodes:
		if is_instance_valid(n):
			n.queue_free()
	for m in l.mobs:
		if is_instance_valid(m) and not l.get("leave_mobs", false):
			m.queue_free()
	if l.has("town"):
		towns.clear(l.step, l)


func _set_up(id: StringName, st: Dictionary) -> void:
	var at := ground(site_at(id, st), _low(st))
	var l := {"step": st.id, "at": at, "nodes": [], "mobs": [], "uses": []}
	_live[id] = l
	if st.site.has("town"):
		l["town"] = st.site.town
	match st.kind:
		"find":
			_set_up_find(id, st, l)
		"kill":
			if st.has("prop"):
				_prop(l, st.prop, at)
		"meet", "escort":
			_set_up_person(id, st, l)
		"riddle":
			_prop(l, st.prop, at)
			l.uses.append({"at": at, "r": 3.6, "text": st.verb, "run": _riddle.bind(id, st, l), "on": func() -> bool: return _alive(l).is_empty()})
		"rogue":
			l["keep"] = false
			var rg := Rogue.new()
			rg.setup(self, id, st, at)
			l.nodes.append(rg)
			l["rogue"] = rg
			add_child(rg)
		_:
			towns.set_up(id, st, l)


func _tick(id: StringName, st: Dictionary, l: Dictionary) -> void:
	match st.kind:
		"kill":
			_keep_fight(id, st, l)
		"escort":
			_walk_home(id, st, l)


func _prop(l: Dictionary, kind: String, at: Vector3, turn := 0.0) -> Node3D:
	var p := Props.make(kind, hash(at))
	add_child(p)
	p.global_position = at
	p.rotation.y = turn
	l.nodes.append(p)
	return p


# ----------------------------------------------------------------------- find

func _set_up_find(id: StringName, st: Dictionary, l: Dictionary) -> void:
	var n := int(st.get("n", 1))
	var found: Array = SideQuests.state(id).found
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(id) + st.id)
	var turn := rng.randf() * TAU
	var order: Array = []
	l["spots"] = []
	for i in n:
		var r := float(st.get("spread", 0.0)) * rng.randf_range(0.45, 1.0)
		var a := turn + i * TAU / n + rng.randf_range(-0.3, 0.3)
		var p := l.at as Vector3
		if st.has("ring"):      # round the whole town, one after another
			var mid := BeyondTowns.frame(st.site.town).origin
			var from := l.at - mid as Vector3
			p = ground(mid + from.normalized().rotated(Vector3.UP, i * TAU / n + float(st.get("turn", 0.0))) * float(st.ring))
			for k in 12:            # a little to the side where something stands in the way
				if _roomy(p, 1.3):
					break
				p = ground(mid + from.normalized().rotated(Vector3.UP, i * TAU / n + float(st.get("turn", 0.0)) + 0.05 * (k / 2 + 1) * (1 if k % 2 else -1)) * (float(st.ring) - k * 0.6))
		elif r > 0.0:
			p = around(l.at, r, a, 60.0 if r > 9.0 else _low(st))
			if st.site.has("town") and st.kind != "tide":
				p = _open_spot(st, l.at, r, a, p, l.spots)
		l.spots.append(p)
		if i in found:
			continue
		order.append(i)
		var first := order.size() == 1
		var prop: Variant = st.get("prop", "crate")
		var node := _prop(l, prop[i] if prop is Array else prop, p, rng.randf() * TAU)
		if st.get("seq", false) and not first:
			node.visible = false
		l.uses.append({"at": p, "r": 2.6, "text": st.get("verb", "Take it"), "node": node, "i": i, "run": _take.bind(id, st, l, i, node),
			"on": func() -> bool: return true})
	if st.has("guards") and found.is_empty():
		_guards(st, l, st.guards)


## Neither dead, in a fight nor in a talk.
func at_ease() -> bool:
	return not Combat.is_dead(player) and not Combat.combatant_of(player).in_combat() and DialogueBox.speaking == 0


## The other player did it, near you, in a quest you both have taken (SharedQuests): found a thing or felled a creature.
func friend_did(id: StringName, step_id: String, which: int) -> void:
	var st := SideQuests.step(id)
	var l: Dictionary = _live.get(id, {})
	if st.get("id", "") != step_id or l.get("step", "") != step_id:
		return
	if st.kind == "kill" and which < 0:
		if SideQuests.progress(id, -1, true):
			_run(_after_fight.bind(id, st, l))
	elif st.kind in ["find", "hush", "dark", "tide"]:
		for u: Dictionary in l.uses:
			if u.get("i", -1) == which and is_instance_valid(u.get("node")):
				while is_inside_tree() and not at_ease():      # its words wait until you can read them
					await get_tree().create_timer(0.5, false).timeout
				if not is_inside_tree():
					return
				_run(func() -> void:
					if SideQuests.step(id).get("id", "") == step_id and not which in SideQuests.state(id).found and is_instance_valid(u.node):
						await _take(id, st, l, which, u.node, true))
				return


func _take(id: StringName, st: Dictionary, l: Dictionary, i: int, node: Node3D, by_friend := false) -> void:
	var n := int(SideQuests.state(id).n)
	var last := SideQuests.progress(id, i, by_friend)
	node.queue_free()
	l.nodes.erase(node)
	for u in l.uses:
		if st.get("seq", false) and is_instance_valid(u.get("node")) and not u.node.is_queued_for_deletion():
			u.node.visible = true
			break
	var each: Array = st.get("each", [])
	if l.has("town"):
		towns.taken(st, l, i)
	if not each.is_empty() and (not by_friend or last or st.get("prop") is Array):
		# Things that differ have words of their own; the rest come in order.
		await _say(each[mini(i if st.get("prop") is Array else n, each.size() - 1)])
	if last:
		await _end_step(id, st, l)


## Words at the end of a step, the choice if it has one, and on to the next.
func _say(lines: Array) -> void:
	await dialogue.say(Tales.said(lines))


func _end_step(id: StringName, st: Dictionary, l: Dictionary, lines_key := "done_lines") -> void:
	if st.has(lines_key):
		await _say(st[lines_key])
	var o := {}
	if st.has("options"):
		o = st.options[await dialogue.ask(st.get("speaker", ""), st.get("ask", "..."), st.options.map(func(x): return x.text))]
		if o.has("lines"):
			await _say(o.lines)
		if o.get("pick", "x") == "":
			return
	if SideQuests.step(id).get("id", "") != st.id:
		return
	l["leave_mobs"] = true
	SideQuests.complete_step(id, o)


# ---------------------------------------------------------------------- fight

func level_at(at: Vector3, plus := 0) -> int:
	return EconomyBalance.mob_level(EconomyBalance.zone_t(Vector2(at.x, at.z))) + plus


func _alive(l: Dictionary) -> Array:
	l.mobs = l.mobs.filter(func(m) -> bool: return is_instance_valid(m) and not m.is_dead())
	return l.mobs


func _mob(l: Dictionary, kind: StringName, p: Vector3, home: Vector3, plus := 0, elite := "") -> Mob:
	var m := Mob.create(kind, level_at(p, plus))
	m.ground_height = gen.height_at
	if elite != "":
		m.elite = "juggernaut"
		m.title = elite
	var d: Dictionary = MobCatalog.get_def(kind)
	m.position = p + Vector3(0, 0.3 + (float(d.get("hover", 3.0)) if d.get("flying", false) else 0.0), 0)
	m.home = home
	m.set_meta("story", true)
	add_child(m)
	l.mobs.append(m)
	return m


func _guards(st: Dictionary, l: Dictionary, kinds: Array) -> void:
	var base := randf() * TAU
	for i in kinds.size():
		var kind: StringName = Contracts.locals(st.site.spawn).pick_random() if kinds[i] == "local" else kinds[i]
		_mob(l, kind, around(l.at, randf_range(9.0, 15.0), base + i * TAU / kinds.size()), l.at)


func _keep_fight(id: StringName, st: Dictionary, l: Dictionary) -> void:
	NpcBrain.keep_off(String(id), l.at)
	if not _alive(l).is_empty() or _busy:
		return
	if player.global_position.distance_to(l.at) > (45.0 if st.get("outside", false) else 120.0):
		return
	var owed := SideQuests.goal(st) - int(SideQuests.state(id).n)
	if owed <= 0:
		return
	var base := randf() * TAU
	var wave := mini(owed, 3)
	if st.has("last") and owed > 1:
		wave = mini(owed - 1, 3)
	for i in wave:
		var far: bool = st.get("outside", false)
		var p := around(l.at, randf_range(26.0, 34.0) if far else randf_range(4.0, 13.0), base + i * TAU / wave + randf_range(-0.3, 0.3))
		var final: bool = st.has("last") and owed == 1
		var m := _mob(l, st.last.mob if final else st.mobs.pick_random(), p, l.at, 1 if st.has("elite") or final else 0, st.last.title if final else st.get("elite", ""))
		if far:
			m.target = player
		m.died.connect(func(_m: Mob) -> void:
			if not _m.fell_to_others() and SideQuests.step(id).get("id", "") == st.id and SideQuests.progress(id):
				_run(_after_fight.bind(id, st, l)))


func _after_fight(id: StringName, st: Dictionary, l: Dictionary) -> void:
	await get_tree().create_timer(1.6, false).timeout
	if SideQuests.step(id).get("id", "") != st.id:
		return
	if Combat.is_dead(player):
		# The last one fell, and so did you. It still counts.
		SideQuests.complete_step(id)
		return
	await _end_step(id, st, l)


# --------------------------------------------------------------------- people

## An adventurer out here: {name, cls, sex, kit}.
func person(who: Dictionary, at: Vector3, tough := 1.0) -> Adventurer:
	var a: Adventurer = load(ADVENTURER).instantiate()
	a.name = String(who.name).to_pascal_case()
	a.display_name = who.name
	a.class_id = who.cls
	a.sex = who.sex
	a.add_to_group("npcs")
	add_child(a)
	a.global_position = at + Vector3(0, 0.3, 0)
	Wardrobe._put_on(a, PackedStringArray(who.get("kit", [])))
	var h := Combat.health_of(a)
	if h:
		h.max_health = (85.0 + 13.0 * level_at(at)) * tough
		h.health = h.max_health
	return a


func face(a: Node3D, p: Vector3) -> void:
	var to := p - a.global_position
	if Vector2(to.x, to.z).length() > 0.1:
		a.rotation.y = atan2(-to.x, -to.z)


func _set_up_person(id: StringName, st: Dictionary, l: Dictionary) -> void:
	var who: Dictionary = st.who
	var body: Node3D
	if who.has("mob"):
		var m := _mob(l, who.mob, l.at, l.at, 1, who.get("name", ""))
		m.set_physics_process(false)      # waits to see what you are
		m.remove_from_group("damageable")
		body = m
	else:
		body = person(who, l.at)
		l.nodes.append(body)
		_prop(l, "camp", around(l.at, 2.4, 1.0))
	l["who"] = body
	if st.has("guards") and not l.get("woken", false):
		_guards(st, l, st.guards)
	l.uses.append({"at": l.at, "who": body, "r": 4.5 if who.has("mob") else 3.2, "text": st.get("verb", "Talk to %s" % who.get("name", "them")), "run": _meet.bind(id, st, l),
		"on": func() -> bool: return not l.get("walking", false)})


func _meet(id: StringName, st: Dictionary, l: Dictionary) -> void:
	if not st.who.has("mob"):
		face(l.who, player.global_position)
	await _say(st.lines)
	if st.kind == "escort":
		l["walking"] = true
		l["keep"] = true
		var a: Adventurer = l.who
		player.set_meta("party", "you")
		a.set_meta("party", "you")
		var cb := CompanionBrain.new()
		cb.name = "CompanionBrain"
		cb.leader = player
		cb.slot = 1
		a.add_child(cb)
		SideQuests.said.emit("%s is with you. Walk back to the arch." % st.who.name)
		return
	await _end_step(id, st, l)
	if SideQuests.step(id).get("id", "") != st.id and is_instance_valid(l.who):
		_leave(l.who)


## Walks off and is gone (a stag or a person).
func _leave(n: Node3D) -> void:
	if n.get_parent() != self:
		return
	var away := (n.global_position - player.global_position)
	away.y = 0.0
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.8)
	tw.tween_callback(n.queue_free)


## Escort: there when the arch is close; half way, something notices.
func _walk_home(id: StringName, st: Dictionary, l: Dictionary) -> void:
	if not l.get("walking", false) or _busy:
		return
	if not is_instance_valid(l.who) or Combat.is_dead(l.who):
		SideQuests.said.emit("%s is down. She'll be back behind that rock when you are." % st.who.name)
		l.keep = false
		_clear(id)
		return
	var arch: Vector3 = beyond.spawn_position(st.site.spawn)
	var left: float = l.who.global_position.distance_to(arch)
	if not l.get("ambushed", false) and left < l.at.distance_to(arch) * 0.5:
		l["ambushed"] = true
		for i in 2:
			var m := _mob(l, Contracts.locals(st.site.spawn).pick_random(), around(player.global_position, 24.0, randf() * TAU), arch)
			m.target = player
	if left < 16.0 and player.global_position.distance_to(arch) < 24.0:
		l.keep = false
		_run(func() -> void:
			face(l.who, player.global_position)
			l.who.move_intent = Vector3.ZERO
			await _end_step(id, st, l, "arrive_lines"))


# --------------------------------------------------------------------- riddle

func _riddle(id: StringName, st: Dictionary, l: Dictionary) -> void:
	for a in st.asks:
		if await dialogue.ask("", a[0], a[1]) != int(a[2]):
			await _say(st.wrong_lines)
			_guards(st, l, st.get("guards", ["local", "local"]))
			for m in l.mobs:
				m.target = player
			return
	await _end_step(id, st, l, "right_lines")


# --------------------------------------------------------------- a debt repaid

## A rogue you let go comes back once, when you are close to the end.
func _old_friend() -> void:
	if _saved or Combat.is_dead(player):
		return
	var h := Combat.health_of(player)
	if h == null or h.ratio() > 0.3 or Combat.now_msec() - h.last_hit_msec > 4000:
		return
	var book: Dictionary = SideQuests.book()
	for key in book.fates:
		if book.fates[key] != "spared" or key in book.back or Bounty.ROGUES[key].returns == "" or _live.has(Bounty.quest_id(key)):
			continue
		_saved = true
		book.back.append(key)
		var r: Dictionary = Bounty.ROGUES[key]
		var a := person(r, around(player.global_position, 12.0, randf() * TAU), r.tough)
		player.set_meta("party", "you")
		a.set_meta("party", "you")
		var cb := CompanionBrain.new()
		cb.name = "CompanionBrain"
		cb.leader = player
		a.add_child(cb)
		shout(a, r.returns)
		SideQuests.said.emit("%s owed you one." % r.name)
		get_tree().create_timer(75.0, false).timeout.connect(func() -> void:
			if is_instance_valid(a) and not Combat.is_dead(a):
				_leave(a))
		return


func shout(a: Node3D, line: String) -> void:
	PeopleHud.bubble(a, line)
	People.voice.say_at(a.display_name, line, a, player)


# -------------------------------------------------------------------- prompts

func _open(u: Dictionary) -> bool:
	for k in ["node", "who"]:
		if u.has(k) and not (is_instance_valid(u[k]) and u[k].visible):
			return false
	return u.on.call()


func _prompts() -> void:
	var last := _near
	_near = {}
	if _busy or dialogue.is_open or Combat.is_dead(player):
		Notices.ask(hud, "", "")
		AimedAt.first(self, INF)
		return
	var offered: Array = []      # of what is in reach, the one the player looks at
	for id in _live:
		var uses: Array = _live[id].uses
		if _live[id].has("rogue") and is_instance_valid(_live[id].rogue):
			uses = _live[id].rogue.uses
		for u in uses:
			if not _open(u):
				continue
			var p: Vector3 = u.who.global_position if u.has("who") else u.at
			var d := player.global_position.distance_to(p)
			if d < u.r:
				offered.append([u, p])
	for u in towns.uses.values() + [towns.home_use()]:
		if u.is_empty() or u.has("who") and not is_instance_valid(u.who):      # a freed person equals null
			continue
		var p2: Vector3 = u.who.global_position if u.has("who") else u.at
		if player.global_position.distance_to(p2) < u.r:
			offered.append([u, p2])
	if DoorKeeper.at_hand():      # the hamlet's houses
		offered.append([{"text": DoorKeeper.words(), "run": DoorKeeper.use, "door": true}, DoorKeeper.where()])
	var best := INF
	var cost := INF
	for o: Array in offered:
		var c := AimedAt.cost(player, o[1]) + (OutpostHosts.PRIORITY if o[0].has("door") else 0.0)
		var same: bool = is_same(o[0], last) or o[0].has("door") and last.has("door")
		if c - (AimedAt.HOLD if same else 0.0) < best:
			best = c - (AimedAt.HOLD if same else 0.0)
			cost = c
			_near = o[0]
	if not AimedAt.first(self, cost):
		_near = {}
	Notices.ask(hud, "interact", _near.get("text", ""), 2)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not _near.is_empty() and not _busy and not dialogue.is_open:
		get_viewport().set_input_as_handled()
		_run(_near.run)


## One conversation at a time; monsters don't politely wait, so you can't be hurt.
func _run(f: Callable) -> void:
	while _busy:
		await get_tree().process_frame
	_busy = true
	var h := Combat.health_of(player)
	if h:
		h.invulnerable = true
	await f.call()
	if h and is_instance_valid(h):
		h.invulnerable = false
	_busy = false


func _point() -> void:
	var id := SideQuests.tracked()
	var st := SideQuests.step(id) if id != &"" else {}
	var at := Vector3.INF
	var label := ""
	if st.has("site"):
		at = site_at(id, st)
		label = SideQuests.def(id).place
		var l: Dictionary = _live.get(id, {})
		if l.get("walking", false):
			at = beyond.spawn_position(st.site.spawn)
			label = "The arch"
		elif l.has("rogue") and is_instance_valid(l.rogue) and l.rogue.where().is_finite():
			at = l.rogue.where()
			label = Bounty.ROGUES[st.rogue].name
		elif not l.is_empty():
			var bd := INF
			for u in l.uses:
				var d: float = player.global_position.distance_to(u.at)
				if _open(u) and d < bd:
					bd = d
					at = u.at
			for m in _alive(l) if st.kind == "kill" else []:
				var d2: float = player.global_position.distance_to(m.global_position)
				if d2 < bd:
					bd = d2
					at = m.global_position
	elif SideQuests.def(id).has("town") and st.get("kind", "") in ["talk", "round"]:
		var to: Array = towns.marker(id, st)
		at = to[0]
		label = to[1]
	elif not st.is_empty():
		var gate := GateLocks.nearest_open(get_tree(), player.global_position)
		if gate:
			at = gate.global_position
			label = GateLocks.title(StringName(gate.name))
	hud.visible = not dialogue.is_open
	hud.point(at, label, player.global_position)

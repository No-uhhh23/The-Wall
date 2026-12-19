extends Node
## One bounty beyond the Wall: the rogue at their camp (or walking a loop),
## the help they hired, the talk before, the fight, and what you do when they
## kneel. quest_beyond.gd owns it; SideQuests.settle_rogue() records the end.

const Bounty := preload("res://scripts/quests/bounty_data.gd")

enum Mood { WAIT, FIGHT, BEATEN, GONE }

var side: Node3D
var quest: StringName
var key := ""
var r: Dictionary
var camp: Vector3
var body: Adventurer
var help: Array = []
var mood := Mood.WAIT
var uses: Array = []
var _mercy_over := false   # you said no: to the end
var _leg := 0
var _pause := 0.0
var _bark := 4.0
var _greeted := false
var _low := false
var _duel := false


func setup(owner_scene: Node3D, id: StringName, st: Dictionary, at: Vector3) -> void:
	side = owner_scene
	quest = id
	key = st.rogue
	r = Bounty.ROGUES[key]
	camp = at


func _ready() -> void:
	body = side.person(r, camp, r.tough)
	_arm(body, r.style)
	if not r.has("route"):
		var fire: Node3D = side.Props.make("camp", hash(key))
		side.add_child(fire)
		fire.global_position = side.around(camp, 3.0, 0.7)
		side._live[quest].nodes.append(fire)
		side.face(body, fire.global_position)
	var i := 0
	for h in r.get("help", []):
		i += 1
		var a: Adventurer = side.person(h, side.around(camp, 4.5, 0.7 + i * 2.1), h.tough)
		_arm(a, "")
		help.append(a)
	var health := Combat.health_of(body)
	health.damaged.connect(_hurt)
	Combat.events.killed.connect(_killed)
	Combat.events.duel_ended.connect(_duel_over)
	uses.append({"at": camp, "who": body, "r": 4.0, "text": "Speak to %s" % r.name, "run": _talk,
		"on": func() -> bool: return mood == Mood.WAIT and not r.get("ambush", false) and _standing(body)})
	uses.append({"at": camp, "who": body, "r": 4.0, "text": "Decide what happens to %s" % r.name, "run": _judge,
		"on": func() -> bool: return mood == Mood.BEATEN and _standing(body)})


func _exit_tree() -> void:
	Combat.events.killed.disconnect(_killed)
	Combat.events.duel_ended.disconnect(_duel_over)
	for a in [body] + help:
		if is_instance_valid(a) and not a.is_queued_for_deletion() and mood != Mood.GONE:
			a.queue_free()


func where() -> Vector3:
	return body.global_position if is_instance_valid(body) else Vector3.INF


func _standing(a) -> bool:
	return is_instance_valid(a) and not Combat.is_dead(a)


func _brain(a: Node) -> NpcCombatBrain:
	return a.get_node_or_null("NpcCombatBrain") as NpcCombatBrain


## Nobody here breaks or begs on their own; this script decides that.
func _arm(a: Adventurer, style: String) -> void:
	a.set_meta("party", "rogue_" + key)
	var b := _brain(a)
	if b:
		b.style = style
		b.aggression = 0.0
		b.courage = 1.0
		b.honor = 0.1
		b.duel_willingness = 0.0


# ------------------------------------------------------------------- watching

func _process(delta: float) -> void:
	if not _standing(body):
		return
	var you: Node3D = side.player
	var d := body.global_position.distance_to(you.global_position)
	match mood:
		Mood.WAIT:
			if r.get("ambush", false) and d < 30.0 and not Combat.is_dead(you):
				start_fight()
			elif d < 18.0:
				body.move_intent = Vector3.ZERO
				if d > 1.0:
					side.face(body, you.global_position)
				if not _greeted:
					_greeted = true
					_say(r.taunts[0])
			elif r.has("route"):
				_walk(delta)
		Mood.FIGHT:
			_bark -= delta
			if Combat.is_dead(you):
				_bark = INF
				mood = Mood.WAIT
				_greeted = true
				_say(r.gloat.pick_random())
				return
			if _bark <= 0.0:
				_bark = randf_range(9.0, 15.0)
				_say(r.taunts.pick_random())
			if d > 75.0 and not _duel:
				calm()
				mood = Mood.WAIT
				var h := Combat.health_of(body)
				h.heal(h.max_health)
		Mood.BEATEN:
			body.move_intent = Vector3.ZERO


func _walk(delta: float) -> void:
	_pause -= delta
	if _pause > 0.0:
		body.move_intent = Vector3.ZERO
		return
	var o: Vector2 = r.route[_leg % r.route.size()]
	var to := camp + Vector3(o.x, 0, o.y) - body.global_position
	to.y = 0.0
	if to.length() < 2.5 or body.is_on_wall():
		_leg += 1
		_pause = randf_range(2.0, 5.0)
		return
	body.move_intent = to.normalized() * 0.45


func _say(line: String) -> void:
	if _standing(body):
		side.shout(body, line)


# ------------------------------------------------------------------ the fight

func start_fight() -> void:
	if mood != Mood.WAIT:
		return
	mood = Mood.FIGHT
	_bark = randf_range(5.0, 9.0)
	_say(r.taunts.pick_random())
	for a in [body] + help:
		if _standing(a):
			var b := _brain(a)
			if b:
				b._spared_by.clear()
				b.aggression = 1.0
				b._fight(side.player)


func calm() -> void:
	for a in [body] + help:
		if _standing(a):
			var b := _brain(a)
			if b:
				b.aggression = 0.0
				b._calm()
			a.move_intent = Vector3.ZERO


func _hurt(_amount: float, source: Node, _info: Dictionary) -> void:
	if not _standing(body) or _duel:
		return
	if mood == Mood.WAIT and source == side.player:
		start_fight()
	if mood != Mood.FIGHT:
		return
	var left := Combat.health_of(body).ratio()
	if left < 0.55 and not _low:
		_low = true
		_say(r.low.pick_random())
	var alone := not help.any(func(a) -> bool: return _standing(a))
	if not _mercy_over and r.yields > 0.0 and (left <= r.yields or (r.get("coward", false) and alone)):
		_kneel()


func _kneel() -> void:
	mood = Mood.BEATEN
	calm()
	Combat.health_of(body).invulnerable = true
	var c := Combat.combatant_of(body)
	if c:
		c.kneel(true)
	SideQuests.said.emit("%s gives up." % r.name)


func _killed(victim: Node, _killer: Node) -> void:
	if victim == body and mood != Mood.GONE:
		mood = Mood.GONE
		_scatter()
		SideQuests.settle_rogue(key, "killed")
	elif victim in help and r.get("coward", false) and mood == Mood.FIGHT and not help.any(func(a) -> bool: return a != victim and _standing(a)):
		_kneel.call_deferred()


## The help has no reason to stay.
func _scatter() -> void:
	calm()
	for a in help:
		if _standing(a):
			side._leave(a)


# ------------------------------------------------------------------- the talk

func _talk() -> void:
	side.face(body, side.player.global_position)
	if not r.meet.is_empty():
		await side.dialogue.say(r.meet)
	var opts: Array = []
	if not r.get("duel", false):
		opts.append(["You're wanted. Draw.", "fight"])
	else:
		opts.append(["By the Accord, then. You and me.", "duel"])
	opts.append(["Come quietly. It pays the same.", "quiet"])
	if r.has("buyout") and help.any(func(a) -> bool: return _standing(a)):
		opts.append(["(To the hired help) %d gold each to take the day off." % r.buyout, "buyout"])
	if r.has("buyoff"):
		opts.append(["What would it cost to lose that warrant? (%d gold)" % r.buyoff, "buyoff"])
	opts.append(["Not now.", "leave"])
	var pick: String = opts[await side.dialogue.ask(r.name, "Well?", opts.map(func(o): return o[0]))][1]
	match pick:
		"fight":
			start_fight()
		"duel":
			_duel = true
			mood = Mood.FIGHT
			Combat.start_duel(side.player, body)
		"quiet":
			if r.has("quiet") and SideQuests.fates().size() >= int(r.quiet):
				await side.dialogue.say([["", "%s looks at you for a while. They have heard of you." % r.name], [r.name, "...All right. No need for anybody to bleed."]])
				_end("caught")
			else:
				await side.dialogue.say([[r.name, "Quietly? I've never done anything quietly in my life."]])
				start_fight()
		"buyout":
			var n: int = help.filter(func(a) -> bool: return _standing(a)).size()
			if PlayerData.spend_gold(int(r.buyout) * n):
				for a in help:
					if _standing(a):
						side.shout(a, "Day off? Day off!")
						side._leave(a)
				help.clear()
				await side.dialogue.say([[r.name, "Where are you going? GORSE? That's MY spear!"]])
			else:
				await side.dialogue.say([["", "You don't have the gold."]])
		"buyoff":
			if PlayerData.spend_gold(int(r.buyoff)):
				await side.dialogue.say([[r.name, "Pleasure. I never found you. Nobody could find you. You're a ghost."]])
				_end("spared")
			else:
				await side.dialogue.say([[r.name, "You can't afford yourself? That's bleak."]])


func _duel_over(winner: Node, loser: Node, _d: Dictionary) -> void:
	if not _duel or (winner != body and loser != body):
		return
	_duel = false
	if loser == body:
		_kneel.call_deferred()
	else:
		mood = Mood.WAIT
		_say(r.gloat.pick_random())


# --------------------------------------------------------------- the decision

func _judge() -> void:
	if not r.beg.is_empty():
		await side.dialogue.say(r.beg)
	var opts := [["You're coming back with me.", "caught"], ["Go. Don't make me regret it.", "spared"]]
	if int(r.get("bribe", 0)) > 0:
		opts.append(["How much is it worth to you? (about %d gold)" % int(r.bribe * (1.0 + 0.1 * (PlayerData.level - 1))), "bribed"])
	opts.append(["No. It ends here.", "killed"])
	var pick: String = opts[await side.dialogue.ask(r.name, "...", opts.map(func(o): return o[0]))][1]
	if pick == "killed":
		_mercy_over = true
		Combat.health_of(body).invulnerable = false
		Combat.combatant_of(body).kneel(false)
		mood = Mood.WAIT
		start_fight()
		return
	if pick == "caught":
		await side.dialogue.say([["", "You bind their hands and point them at the Wall. They know the way."]])
	_end(pick)


func _end(fate: String) -> void:
	mood = Mood.GONE
	calm()
	_scatter()
	var c := Combat.combatant_of(body)
	if c:
		c.kneel(false)
	Combat.health_of(body).invulnerable = true
	body.remove_from_group("damageable")
	side._leave(body)
	SideQuests.settle_rogue(key, fate)

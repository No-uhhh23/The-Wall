extends Node3D
## A day's work at Moss & Wildflower: picking in the field, the station, and
## the people who walk in, talk, order and pay. ApothecaryHome adds it.
##
## Other stories may send someone in:
##   work.come_in(who, "mending_draught")    # who is shaped like Explorers.PEOPLE
##   work.served / work.left                 # how it went
##   work.paused = true                      # nobody else comes, nobody's patience runs
## A guest needs only name, cls, sex, thrift, hello and thanks; whatever words
## they lack come from Explorers.GUEST and NEED, said in their own voice.

signal served(who_name: String, recipe: String, quality: int)
signal left(who_name: String)

const ADVENTURER := preload("res://scenes/characters/adventurer.tscn")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const Brewing := preload("res://scripts/alchemy/brewing.gd")
const Explorers := preload("res://scripts/alchemy/explorers.gd")
const Bottles := preload("res://scripts/alchemy/bottles.gd")
const Menu := preload("res://scripts/alchemy/alchemy_menu.gd")
const GiftCard := preload("res://scripts/alchemy/gift_card.gd")
const Sfx := preload("res://scripts/alchemy/alchemy_sfx.gd")
const NOWHERE := Vector3(0, -999, 0)
const NEAR := 45.0           # customers only come while she is about
const OPENS := 6.5
const CLOSES := 21.0
const MAX_WAITING := 4       # as many as the shop has room for (ApothecaryHome.stand)
const PATIENCE := 300.0      # seconds before someone nobody has spoken to gives up, kindly
const HAGGLE := 1.2
const MISSED := 1.0          # hours: who found her out, or the shop full, tries again later

var home: Node3D
var hosts: Node
var player: Node3D
var menu: CanvasLayer
var paused := false
var customers: Array = []    # {who, need, body, brain, state, recipe, price, slot, left, asked, met, told}
var next_in := 12.0          # seconds before anyone else may come in, whatever the day's plan says

var _near_spot := -1
var _look_t := 0.0
var _rng := RandomNumberGenerator.new()
var _day := -1
var _said_rush := false      # she has remarked on this rush, or this lull
var _said_lull := true
var _shelf: Node3D
var _on_counter: Node3D


func setup(p_home: Node3D) -> void:
	home = p_home
	name = "ApothecaryWork"
	home.add_child(self)
	menu = Menu.new()
	menu.name = "AlchemyMenu"
	menu.work = self
	add_child(menu)
	menu.bottled.connect(show_shelf)
	_day = WorldTime.day()
	_hide_picked()
	show_shelf()
	_wire.call_deferred()


func _wire() -> void:
	var main := home.get_parent()
	for i in 3000:
		hosts = main.get_node_or_null("OutpostHosts")
		if hosts and hosts.get("dialogue"):
			break
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if hosts == null:
		return
	player = main.get_node("Player")
	menu.setup_station(home, player)
	hosts.add_interaction(func() -> Vector3: return home.station, 2.1, func() -> String: return "Work at the bench", menu.visit)
	hosts.add_interaction(_herb_at, 1.9, _herb_prompt, pick, func() -> bool: return _near_spot >= 0)
	for slot in MAX_WAITING:
		hosts.add_interaction(_slot_at.bind(slot), 3.0, _prompt.bind(slot), _talk_slot.bind(slot), _slot_ready.bind(slot), 1)


func _process(delta: float) -> void:
	if hosts == null or not is_instance_valid(player):
		return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.12
		_near_spot = _nearest_herb()
		if WorldTime.day() != _day:
			_day = WorldTime.day()
			_hide_picked()
			for c: Dictionary in customers.duplicate():      # a night has gone by
				leave(c)
	if menu.is_open or hosts.dialogue.is_open or paused:
		return
	var h := WorldTime.hour()
	var shut := h < OPENS or h > CLOSES
	for c: Dictionary in customers.duplicate():
		if c.state not in ["waiting", "ordered"]:
			continue
		c.left -= delta
		# an order is an order: they wait for it until the shop shuts
		if shut or (c.state == "waiting" and c.left <= 0.0):
			hosts.toast("%s had to be on the road. They'll be back." % c.who.name)
			leave(c)
		elif c.state == "ordered" and c.left <= 0.0:
			c.left = randf_range(50.0, 90.0)
			_bark(c, _words(c.who, "wait"))
	if shut or player.global_position.distance_to(home.front_door) > NEAR:
		return
	next_in -= delta
	var plan: Array = Brewing.plan(h, OPENS, CLOSES)
	if not plan.is_empty() and float(plan[0]) < h - MISSED:
		Brewing.put_off(h, h - MISSED, CLOSES)
	elif next_in <= 0.0 and not plan.is_empty() and float(plan[0]) <= h and customers.size() < MAX_WAITING:
		next_in = randf_range(5.0, 12.0)
		plan.pop_front()
		come_in()
	_remark(h, plan)


## A word to herself when the shop fills up, and when it has emptied for a while.
func _remark(h: float, plan: Array) -> void:
	var n := customers.filter(func(c: Dictionary) -> bool: return c.state in ["waiting", "ordered"]).size()
	if n >= 3 and not _said_rush:
		_said_rush = true
		_said_lull = false
		_mutter("rush")
	elif customers.is_empty() and not _said_lull and not plan.is_empty() and float(plan[0]) > h + 1.0:
		_said_lull = true
		_said_rush = false
		_mutter("lull")


func _mutter(key: String) -> void:
	var v := _voice()
	if v and player.global_position.distance_to(home.counter_spot) < 9.0:
		v.say_at(Explorers.LILY, _lily(key)[1], player, player)


# -------------------------------------------------------------------- the field

func _herb_at() -> Vector3:
	return home.herb_spots[_near_spot][1] if _near_spot >= 0 else NOWHERE


func _herb_prompt() -> String:
	return "Pick %s" % Items.HERBS[home.herb_spots[_near_spot][0]].name if _near_spot >= 0 else ""


func _nearest_herb() -> int:
	var p := player.global_position
	if not home.in_field(p):
		return -1
	var picked: Dictionary = Brewing.data().picked
	var best := 1.7 * 1.7
	var at := -1
	for i in home.herb_spots.size():
		var d: float = p.distance_squared_to(home.herb_spots[i][1])
		if d < best and not picked.has(i):
			best = d
			at = i
	return at


## Picks the plant underfoot and up to two of its kind beside it.
func pick() -> void:
	if _near_spot < 0:
		return
	var herb: String = home.herb_spots[_near_spot][0]
	var mid: Vector3 = home.herb_spots[_near_spot][1]
	var picked: Dictionary = Brewing.data().picked
	var got := [_near_spot]
	for i in home.herb_spots.size():
		if got.size() >= 3:
			break
		if i != _near_spot and not picked.has(i) and home.herb_spots[i][0] == herb and mid.distance_to(home.herb_spots[i][1]) < 0.9:
			got.append(i)
	for i: int in got:
		picked[i] = WorldTime.day()
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void: home.show_plant(i, v), 1.0, 0.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	Brewing.stock(herb, got.size())
	Sfx.play(self, "cork", randf_range(0.7, 0.95), -16.0)
	hosts.toast("+%d %s  (%d in store)" % [got.size(), Items.HERBS[herb].name, Brewing.stored(herb)])
	_near_spot = -1
	_look_t = 0.2
	await get_tree().create_timer(0.3, false).timeout


## Yesterday's picking has grown back; today's has not.
func _hide_picked() -> void:
	var picked: Dictionary = Brewing.data().picked
	for i in picked.keys():
		if int(i) >= home.herb_spots.size():
			picked.erase(i)
		elif int(picked[i]) != WorldTime.day():
			picked.erase(i)
			home.show_plant(int(i), 1.0)
		else:
			home.show_plant(int(i), 0.0)


# ------------------------------------------------------------------- the people

func _at_slot(slot: int) -> Dictionary:
	for c: Dictionary in customers:
		if c.slot == slot and c.state != "leaving" and is_instance_valid(c.body):
			return c
	return {}


func _slot_at(slot: int) -> Vector3:
	var c := _at_slot(slot)
	return c.body.global_position if not c.is_empty() else NOWHERE


func _slot_ready(slot: int) -> bool:
	return _at_slot(slot).get("state", "") in ["waiting", "ordered"]


func _talk_slot(slot: int) -> void:
	await talk(_at_slot(slot))


func _prompt(slot: int) -> String:
	var c := _at_slot(slot)
	if c.is_empty():
		return ""
	if c.state == "ordered" and Brewing.has_bottle(c.recipe):
		return "Give %s the %s" % [c.who.name, Items.RECIPES[c.recipe].name]
	return "Talk to %s" % c.who.name


## Their own words for a moment, or the guest's.
func _words(who: Dictionary, key: String) -> String:
	return String(who.get(key, Explorers.GUEST[key]))


## Why they need it this time: another of their reasons at every visit.
func _need(who: Dictionary, recipe: String) -> String:
	var all: Array = Explorers.problems(who, recipe)
	return String(all[Brewing.turn_of("%s %s" % [who.name, recipe], all.size())])


func _lily(key: String) -> Array:
	return [Explorers.LILY, (Explorers.SAYS[key] as Array).pick_random()]


func _voice() -> Node:
	var people := get_node_or_null("/root/People")
	return people.get("voice") if people else null


## Said aloud where they stand, with no box on the screen.
func _bark(c: Dictionary, words: String) -> void:
	var v := _voice()
	if v and is_instance_valid(c.body) and player.global_position.distance_to(c.body.global_position) < 12.0:
		v.say_at(c.who.name, words, c.body, player)


## What this person could ask for that she knows how to make.
func _wants(who: Dictionary) -> Array:
	var known: Array = Brewing.known()
	return known.filter(func(id: String) -> bool: return not who.has("needs") or who.needs.has(id))


## Who comes next, and for what: [who, recipe]. The potion is drawn first
## (Brewing.likely), so the mix is right whoever happens to be about; then
## somebody who needs it, the longer they have been away the likelier.
func _pick_visit() -> Array:
	var here := customers.map(func(c: Dictionary) -> String: return c.who.name)
	var seen: Array = Brewing.today().seen
	var free: Array = Explorers.PEOPLE.filter(func(p: Dictionary) -> bool: return not here.has(p.name) and not seen.has(p.name))
	if free.is_empty():
		free = Explorers.PEOPLE.filter(func(p: Dictionary) -> bool: return not here.has(p.name))
	var ids: Array = Brewing.known().filter(func(id: String) -> bool:
		return free.any(func(p: Dictionary) -> bool: return p.needs.has(id)))
	var recipe := Brewing.likely(ids)
	var pool: Array = free.filter(func(p: Dictionary) -> bool: return p.needs.has(recipe))
	var odds := PackedFloat32Array()
	for p: Dictionary in pool:
		odds.append(1.0 + Brewing.days_away(p.name))
	return [pool[_rng.rand_weighted(odds)], recipe]


## Someone turns in off Lantern Way. Returns their record.
func come_in(who: Dictionary = {}, recipe := "") -> Dictionary:
	var slot := 0
	while not _at_slot(slot).is_empty():
		slot += 1
		if slot >= MAX_WAITING:
			return {}
	if who.is_empty():
		var visit := _pick_visit()
		who = visit[0]
		recipe = visit[1]
	elif recipe == "":
		recipe = Brewing.likely(_wants(who))
	Brewing.came_for(who.name, recipe)
	var today: Dictionary = Brewing.today()
	today.came = int(today.came) + 1
	(today.seen as Array).append(who.name)
	var a: Adventurer = ADVENTURER.instantiate()
	a.name = "Customer%s" % String(who.name).to_pascal_case()
	a.display_name = who.name
	a.class_id = who.cls
	a.sex = who.sex
	a.set_meta("age", float(who.get("age", 0)))
	if who.has("features"):
		a.set_meta("features", who.features)
	a.add_to_group("story_npcs")
	var brain := GuideBrain.new()
	brain.name = "GuideBrain"
	a.add_child(brain)
	home.get_parent().add_child(a)
	a.global_position = home.lane(home.quiet_lane())
	brain.watch = player
	brain.mannered = true
	brain.stroll = clampf(2.3 - maxf(float(who.get("age", 30)) - 40.0, 0.0) * 0.02, 1.5, 2.2)
	if who.has("garb"):
		Wardrobe.plain(a, _rng, who.garb[0], who.garb[1])
	else:
		Wardrobe.regular(a, who.name, String(who.get("wear", "")))
	var c := {"who": who, "need": _need(who, recipe), "body": a, "brain": brain, "state": "coming", "recipe": recipe, "slot": slot, "left": PATIENCE,
		"asked": false, "met": false, "told": false, "price": roundi(Brewing.price_for(recipe) * randf_range(0.94, 1.08))}
	customers.append(c)
	_walk_in(c)
	return c


func _walk_in(c: Dictionary) -> void:
	var way: Array = home.way_in()
	way.append(home.stand(c.slot))
	for p: Vector3 in way:
		await c.brain.go_to(p)
		if c.state != "coming":
			return
		if p == way[1] and is_instance_valid(player):
			Sfx.at(self, "door", home.front_door + Vector3(0, 2.1, 0), randf_range(0.96, 1.04), -6.0)
	c.state = "waiting"
	c.brain.face_point(home.counter_spot)
	if not is_instance_valid(player) or hosts == null:
		return
	if player.global_position.distance_to(c.body.global_position) < NEAR and not menu.is_open:
		hosts.toast("%s has come into the shop." % c.who.name)


func leave(c: Dictionary) -> void:
	if c.state == "leaving":
		return
	c.state = "leaving"
	_update_wanted()
	left.emit(c.who.name)
	await create_tween().tween_interval(randf_range(0.3, 0.6)).finished      # the last word hangs a moment
	var side := 1.0 if randf() < 0.5 else -1.0
	var out: Array = home.way_in()
	out.reverse()
	out.append(home.lane(side))
	for p: Vector3 in out:
		if not is_instance_valid(c.body):      # a night went by meanwhile
			return
		await c.brain.go_to(p)
		if p == out[-2]:
			customers.erase(c)
	c.brain.town = hosts.town() if hosts and hosts.has_method("town") else null
	c.brain.go_to(home.far_lane(side))
	await c.brain.out_of_sight()
	c.body.queue_free()


func _update_wanted() -> void:
	menu.wanted = {}
	for c: Dictionary in customers:
		if c.state == "ordered":
			menu.wanted[c.recipe] = c.who.name
	if menu.wanted.is_empty() and hosts:
		hosts.set_waypoint(null)


# ----------------------------------------------------------------- over the counter

func talk(c: Dictionary) -> void:
	if c.is_empty():
		return
	c.brain.face_point(player.global_position)
	c.left = PATIENCE
	if c.state == "ordered":
		await _ask_after_order(c)
		return
	var who: Dictionary = c.who
	var box: DialogueBox = hosts.dialogue
	var says := [who.name, c.need]
	if not c.met:
		c.met = true
		var past: Dictionary = Brewing.memory(who.name)
		var first: String = (who.hello as Array).pick_random()
		if not past.is_empty() and who.has("back"):
			first = who.back[0 if int(past.get("quality", 1)) == 0 else 1]
		await box.say([_lily("welcome" if past.is_empty() else "welcome_back"), [who.name, first]])
	while true:
		var rec: Dictionary = Items.RECIPES[c.recipe]
		var ready: Array = Brewing.bottles_of(c.recipe)
		var options := []
		var does := []
		if ready.is_empty():
			options.append("I can make that.  (%s, %d gold)" % [rec.name, c.price])
		else:
			options.append("I have one on the shelf.  (%s, %d gold)" % [PlayerData.item(ready[0]).name, roundi(c.price * float(Items.QUALITY_PAY[Items.quality_of(ready[0])]))])
		does.append("yes")
		if not c.asked:
			options.append("It's a fiddly one to make. Could you go a little higher?")
			does.append("more")
		if not c.told and (Brewing.next_scene(who) >= 0 or who.has("tale")):
			options.append("So, what's the news from over there?")
			does.append("tale")
		options.append("I can't help you today. I'm sorry.")
		does.append("no")
		match does[await box.ask(says[0], says[1], options)]:
			"yes":
				c.state = "ordered"
				_update_wanted()
				if not ready.is_empty():
					await box.say([_lily("shelf")])
					await _hand_over(c)
				else:
					await box.say([_lily("brew"), [who.name, _words(who, "yes")]])
					c.left = randf_range(40.0, 70.0)
					hosts.toast("Order: %s for %s" % [rec.name, who.name])
					hosts.set_waypoint(home.station + Vector3(0, 1.2, 0), "Brew %s" % rec.name)
				return
			"more":
				c.asked = true
				if randf() > float(who.thrift):
					c.price = roundi(c.price * HAGGLE)
					says = [who.name, _words(who, "up")]
				else:
					says = [who.name, _words(who, "down")]
			"tale":
				says = await _tell(c)
			"no":
				await box.say([_lily("no"), [who.name, _words(who, "bye")]])
				leave(c)
				return


## They are waiting on an order.
func _ask_after_order(c: Dictionary) -> void:
	if Brewing.has_bottle(c.recipe):
		await _hand_over(c)
		return
	var box: DialogueBox = hosts.dialogue
	var options := ["Nearly there."]
	var does := ["stay"]
	if not c.told and Brewing.next_scene(c.who) >= 0:
		options.append("So, what's the news from over there?")
		does.append("tale")
	options.append("I can't help you today. I'm sorry.")
	does.append("no")
	match does[await box.ask(c.who.name, _words(c.who, "wait"), options)]:
		"tale":
			await box.say([await _tell(c)])
		"no":
			await box.say([_lily("no"), [c.who.name, _words(c.who, "bye")]])
			leave(c)


## The next scene of their story. Plays all but the last line and returns that
## as [who, words], so whatever is asked next hangs from it.
func _tell(c: Dictionary) -> Array:
	c.told = true
	var who: Dictionary = c.who
	var n: int = Brewing.next_scene(who)
	if n < 0:
		return [who.name, String(who.get("tale", _words(who, "wait")))]
	var box: DialogueBox = hosts.dialogue
	var lines := [_lily("tale")] if c.state == "waiting" else []
	for l: Variant in who.story[n]:
		if l is Dictionary:
			var before: Array = lines.pop_back()
			if not lines.is_empty():
				await box.say(lines)
			var pick: int = await box.ask(before[0], before[1], (l.ask as Array).map(func(a: Array) -> String: return a[0]))
			Brewing.remember(who.name, {"said%d" % n: pick})
			lines = [[Explorers.LILY, l.ask[pick][0]], [who.name, l.ask[pick][1]]]
		else:
			lines.append([who.name if l[0] == "@" else l[0], l[1]])
	Brewing.scene_told(who.name)
	var last: Array = lines.pop_back()
	if not lines.is_empty():
		await box.say(lines)
	return last


func _hand_over(c: Dictionary) -> void:
	var who: Dictionary = c.who
	var box: DialogueBox = hosts.dialogue
	var bottle: StringName = await _which(c)
	var done: Dictionary = Brewing.deliver(bottle, who.name, c.price)
	if done.is_empty():
		return
	var q := int(done.quality)
	show_shelf()
	_set_down(bottle)
	await box.say([[who.name, (who.get("hand", Explorers.GUEST.hand) as Array)[q]]])
	await _settle(c, done)
	# a good bottle loosens tongues
	if not c.told and q > 0 and Brewing.next_scene(who) >= 0:
		await box.say([await _tell(c)])
	var gift: String = Brewing.gift_due(who)
	if gift != "":
		await _give(who, gift)
	var said: bool = Brewing.memory(who.name).get("thanked", false)
	if q > 0 and (not said or randf() < 0.5):
		Brewing.remember(who.name, {"thanked": true})
		await box.say([[who.name, _words(who, "thanks")]])
	_pick_up(c)
	var today: Dictionary = Brewing.today()
	today["served"] = int(today.get("served", 0)) + 1
	Brewing.save()
	served.emit(who.name, c.recipe, q)
	leave(c)
	if done.level_up:
		await _level_up(done)


## Which bottle, when she has better and worse ones.
func _which(c: Dictionary) -> StringName:
	var all: Array = Brewing.bottles_of(c.recipe)
	if all.size() < 2:
		return all[0]
	var options := all.map(func(b: StringName) -> String:
		return "%s  (%d gold)" % [PlayerData.item(b).name, roundi(c.price * float(Items.QUALITY_PAY[Items.quality_of(b)]))])
	return all[await hosts.dialogue.ask("", "Which bottle?", options)]


## Coin, or something of theirs that is worth it.
func _settle(c: Dictionary, done: Dictionary) -> void:
	var who: Dictionary = c.who
	var goods: String = Brewing.offer(who, int(done.pay), int(done.quality))
	if goods != "" and who.has("trade_line") and int(Brewing.today().get("goods", 0)) == 0:      # one such surprise a day
		Brewing.today()["goods"] = 1
		var it: Dictionary = PlayerData.item(StringName(goods))
		var pick: int = await hosts.dialogue.ask(who.name, who.trade_line, [
			"Take the %s  (%s, worth about %d gold)" % [it.name, it.rarity, it.value], "Coin, please  (%d gold)" % done.pay])
		if pick == 0:
			PlayerData.add_item(StringName(goods), 1)
			await GiftCard.show_item(self, goods, "%s pays with" % who.name)
			await hosts.dialogue.say([_lily("take_goods")])
			return
		await hosts.dialogue.say([_lily("take_gold")])
	_pay(int(done.pay))
	hosts.toast("+%d gold from %s%s" % [done.pay, who.name, ["", "", "  (extra, for flawless work)", "  (a masterwork price)"][int(done.quality)]])


func _pay(gold: int) -> void:
	var today: Dictionary = Brewing.today()
	today["gold"] = int(today.get("gold", 0)) + gold
	var journey := get_node_or_null("/root/Journey")
	if journey:
		journey.add_gold(gold)
	else:
		PlayerData.add_gold(gold)
	UiSfx.play("coin")


func _give(who: Dictionary, gift: String) -> void:
	await hosts.dialogue.say((who.gift_lines as Array).map(func(s: String) -> Array: return [who.name, s]))
	Brewing.remember(who.name, {"gifted": true})
	PlayerData.add_item(StringName(gift), 1)
	await GiftCard.show_item(self, gift, "A gift from %s" % who.name)
	await hosts.dialogue.say([_lily("gift")])


func _level_up(done: Dictionary) -> void:
	Sfx.play(self, "wonder", 1.0, -8.0)
	await hosts.dialogue.say([_lily("level"), ["", "Craft level %d. %s" % [done.level, "  ".join(done.news)]]])


# ------------------------------------------------------------ bottles in the room

## The best of what is ready to sell stands where customers can see it.
func show_shelf() -> void:
	if _shelf:
		_shelf.queue_free()
	_shelf = Node3D.new()
	_shelf.name = "ShelfBottles"
	add_child(_shelf)
	var have: Array = Brewing.on_shelf()
	for i in mini(have.size(), home.shelf_spots.size()):
		var b := Bottles.make(Items.recipe_of(have[i]), Items.quality_of(have[i]))
		_shelf.add_child(b)
		b.global_position = home.shelf_spots[i]
		b.global_rotation.y = home.global_rotation.y + (i * 37 % 11 - 5) * 0.07


func _set_down(bottle: StringName) -> void:
	if is_instance_valid(_on_counter):
		_on_counter.queue_free()
	_on_counter = Bottles.make(Items.recipe_of(bottle), Items.quality_of(bottle))
	add_child(_on_counter)
	_on_counter.global_position = home.counter_spot + Vector3(0, 0.22, 0)
	create_tween().tween_property(_on_counter, "global_position", home.counter_spot, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	Sfx.at(self, "clink", home.counter_spot, 1.0, -8.0)


## They take it with them.
func _pick_up(c: Dictionary) -> void:
	if not is_instance_valid(_on_counter):
		return
	var b := _on_counter
	_on_counter = null
	var tw := b.create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(c.body):
			b.global_position = home.counter_spot.lerp(c.body.global_position + Vector3(0, 1.05, 0), k) + Vector3(0, sin(k * PI) * 0.12, 0)
			b.scale = Vector3.ONE * (1.0 - 0.7 * maxf(0.0, k - 0.6) / 0.4), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(b.queue_free)

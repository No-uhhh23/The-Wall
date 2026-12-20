extends Node3D
## A day's work at Moss & Wildflower: picking in the field, the station, and
## the explorers who walk in, talk, order and pay. ApothecaryHome adds it.

const ADVENTURER := preload("res://scenes/characters/adventurer.tscn")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const Brewing := preload("res://scripts/alchemy/brewing.gd")
const Explorers := preload("res://scripts/alchemy/explorers.gd")
const Menu := preload("res://scripts/alchemy/alchemy_menu.gd")
const Sfx := preload("res://scripts/alchemy/alchemy_sfx.gd")
const NOWHERE := Vector3(0, -999, 0)
const NEAR := 45.0           # customers only come while she is about
const OPENS := 6.5
const CLOSES := 21.0
const MAX_WAITING := 2
const PATIENCE := 240.0      # seconds before someone gives up, kindly

var home: Node3D
var hosts: Node
var player: Node3D
var menu: CanvasLayer
var customers: Array = []    # {who, body, brain, state, recipe, price, slot, left, asked, met}
var next_in := 12.0

var _near_spot := -1
var _look_t := 0.0
var _day := -1
var _recent: Array = []


func setup(p_home: Node3D) -> void:
	home = p_home
	name = "ApothecaryWork"
	home.add_child(self)
	menu = Menu.new()
	menu.name = "AlchemyMenu"
	add_child(menu)
	_day = WorldTime.day()
	_hide_picked()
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
	if menu.is_open or hosts.dialogue.is_open:
		return
	for c: Dictionary in customers.duplicate():
		if c.state in ["waiting", "ordered"]:
			c.left -= delta
			if c.left <= 0.0:
				hosts.toast("%s had to be on the road. They'll be back." % c.who.name)
				leave(c)
	var h := WorldTime.hour()
	if h < OPENS or h > CLOSES or player.global_position.distance_to(home.front_door) > NEAR:
		return
	next_in -= delta
	if next_in <= 0.0 and customers.size() < MAX_WAITING:
		next_in = randf_range(35.0, 70.0)
		come_in()


# -------------------------------------------------------------------- the field

func _herb_at() -> Vector3:
	return home.herb_spots[_near_spot][1] if _near_spot >= 0 else NOWHERE


func _herb_prompt() -> String:
	return "Pick %s" % Items.HERBS[home.herb_spots[_near_spot][0]].name if _near_spot >= 0 else ""


func _nearest_herb() -> int:
	var p := player.global_position
	if not home.FIELD.grow(1.0).has_point(Vector2(p.x, p.z)):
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
	await get_tree().create_timer(0.3).timeout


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


# ---------------------------------------------------------------- the explorers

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
	if c.state == "ordered" and PlayerData.count_of(StringName(c.recipe)) > 0:
		return "Give %s the %s" % [c.who.name, Items.RECIPES[c.recipe].name]
	return "Talk to %s" % c.who.name


## Someone turns in off the Cliff Walk. Returns their record.
func come_in(who: Dictionary = {}, recipe := "") -> Dictionary:
	var slot := 0 if _at_slot(0).is_empty() else 1
	if not _at_slot(slot).is_empty():
		return {}
	if who.is_empty():
		var here := customers.map(func(c: Dictionary) -> String: return c.who.name)
		who = Explorers.PEOPLE.filter(func(p: Dictionary) -> bool: return not _recent.has(p.name) and not here.has(p.name)).pick_random()
	_recent.append(who.name)
	if _recent.size() > 5:
		_recent.pop_front()
	if recipe == "":
		var known: Array = Brewing.known()
		# mostly the newer recipes, but never only those
		recipe = known.pick_random() if randf() < 0.5 else known[randi_range(maxi(0, known.size() - 4), known.size() - 1)]
	var a: Adventurer = ADVENTURER.instantiate()
	a.name = "Customer%s" % String(who.name).to_pascal_case()
	a.display_name = who.name
	a.class_id = who.cls
	a.sex = who.sex
	a.add_to_group("story_npcs")
	var brain := GuideBrain.new()
	brain.name = "GuideBrain"
	a.add_child(brain)
	home.add_child(a)
	a.global_position = home.lane(1.0 if randf() < 0.5 else -1.0)
	brain.watch = player
	Wardrobe.regular(a, who.name)
	var c := {"who": who, "body": a, "brain": brain, "state": "coming", "recipe": recipe, "slot": slot, "left": PATIENCE,
		"asked": false, "met": false, "price": roundi(float(Items.RECIPES[recipe].price) * randf_range(0.92, 1.1))}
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
	c.state = "waiting"
	c.brain.face_point(home.stand(c.slot) + Vector3(0, 0, -3))
	if player.global_position.distance_to(c.body.global_position) < NEAR:
		Sfx.play(self, "chime", 1.5, -18.0)
		hosts.toast("%s has come into the shop." % c.who.name)


func leave(c: Dictionary) -> void:
	if c.state == "leaving":
		return
	c.state = "leaving"
	_update_wanted()
	var out: Array = home.way_in()
	out.reverse()
	out.append(home.lane(1.0 if randf() < 0.5 else -1.0))
	for p: Vector3 in out:
		await c.brain.go_to(p)
	customers.erase(c)
	c.body.queue_free()


func _update_wanted() -> void:
	menu.wanted = {}
	for c: Dictionary in customers:
		if c.state == "ordered":
			menu.wanted[c.recipe] = c.who.name
	if menu.wanted.is_empty():
		hosts.set_waypoint(null)


func talk(c: Dictionary) -> void:
	if c.is_empty():
		return
	var who: Dictionary = c.who
	var rec: Dictionary = Items.RECIPES[c.recipe]
	var box: DialogueBox = hosts.dialogue
	c.brain.face_point(player.global_position)
	c.left = PATIENCE
	if c.state == "ordered":
		if PlayerData.count_of(StringName(c.recipe)) > 0:
			await _hand_over(c)
		else:
			await box.say([[who.name, ["No hurry. I'll look at your jars.", "Take your time. I'd rather it was right.", "It smells better in here than anywhere I've slept this month."].pick_random()]])
		return
	if not c.met:
		c.met = true
		var past: Dictionary = Brewing.memory(who.name)
		var first: String = (who.hello as Array).pick_random()
		if not past.is_empty():
			first = Explorers.BACK[int(past.quality)] % Items.RECIPES[past.potion].name
		await box.say([[who.name, first], [who.name, (Explorers.NEED[c.recipe] as Array).pick_random()]])
	var told := false
	while true:
		var has := PlayerData.count_of(StringName(c.recipe)) > 0
		var options := [("I have a %s on the shelf. %d gold." if has else "You want a %s. I'll brew it now, for %d gold.") % [rec.name, c.price]]
		var does := ["yes"]
		if not c.asked:
			options.append("It's hard to make. Could you go to %d?" % roundi(c.price * 1.2))
			does.append("more")
		if not told:
			options.append("Where are you headed?")
			does.append("tale")
		options.append("I can't help you today.")
		does.append("no")
		match does[await box.ask(who.name, "Anyway. Can you help?" if told else "So, can you help?", options)]:
			"yes":
				c.state = "ordered"
				_update_wanted()
				if has:
					await _hand_over(c)
				else:
					await box.say([[who.name, "Thank you. I'll wait here."]])
					hosts.toast("Order: %s for %s" % [rec.name, who.name])
					hosts.set_waypoint(home.station + Vector3(0, 1.2, 0), "Brew %s" % rec.name)
				return
			"more":
				c.asked = true
				if randf() > float(who.thrift):
					c.price = roundi(c.price * 1.2)
					await box.say([[who.name, "%d? ...All right. It's my neck, after all." % c.price]])
				else:
					await box.say([[who.name, "I haven't got it. %d is what there is." % c.price]])
			"tale":
				told = true
				await box.say([[who.name, who.tale]])
			"no":
				await box.say([[who.name, "Ah. Well. I'll manage. People do."]])
				leave(c)
				return


func _hand_over(c: Dictionary) -> void:
	var before: int = Brewing.rank()
	var done: Dictionary = Brewing.deliver(c.recipe, c.who.name, c.price)
	if done.is_empty():
		return
	var lines := [[c.who.name, Explorers.HANDOVER[done.quality]]]
	if int(done.quality) > 0:
		lines.append([c.who.name, c.who.thanks])
	await hosts.dialogue.say(lines)
	UiSfx.play("coin")
	hosts.toast("+%d gold from %s%s" % [done.pay, c.who.name, "  (extra, for flawless work)" if int(done.quality) == 2 else ""])
	leave(c)
	next_in = randf_range(14.0, 30.0)
	if done.rank_up:
		var names := []
		for r: Dictionary in Items.RECIPES.values():
			if int(r.rank) == before + 1:
				names.append(r.name)
		await hosts.dialogue.say([["", "Word gets round. They call you %s now. New in your recipe book: %s." % [Items.RANKS[before + 1][0], ", ".join(names)]]])

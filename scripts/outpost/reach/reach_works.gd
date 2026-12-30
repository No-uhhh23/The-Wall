extends Node3D
## What there is to do on the long ground: the last sky-ship, raised with the player's gold or with what they bring
## home from beyond, and then flown; the wagons; the graves, the barrows' doors and the last bell. Kept in
## SaveGame.extra["reach"]: {ship: stage, paid: toward the next, crowns: [..]}.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const East := preload("res://scripts/outpost/reach/places/east.gd")
const West := preload("res://scripts/outpost/reach/places/west.gd")
const KEEPER := "Ivo Sallow"
const WRIGHT := "Marit Keel"
## What each stage costs, and what it is.
const STAGES := [
	[300, "plank her hull", "Her hull is whole. The rain will have to find somebody else."],
	[800, "lay her deck and raise the cabin", "She has a deck. Go up and stamp on it, I did."],
	[1800, "step her masts and spread her wings", "Look at those wings. I had only ever seen them drawn."],
	[4000, "sew the great bag and light her fire", "She is off her blocks. She is off her blocks! Go up. Somebody has to say where to."]]
const PART_WORTH := 1.5       ## a monster part counts for more here than any shop would give
const STOPS := {
	"wagon_w0": "The edge of town", "wagon_w1": "The barrows", "wagon_w2": "Land's End, by the last bell",
	"wagon_e0": "The edge of town", "wagon_e1": "The shipyard", "wagon_e2": "Land's End, by the beacon"}
## Lines cut into the stones, for whoever stoops to read one.
const STONES := [
	"Pell Harrow. Went back for the dog. The dog is fine.",
	"Two of us, and one name we could still read.",
	"She said she would be home for supper. We still lay the plate.",
	"Corin Ash, who sold maps. This one was right.",
	"Here is his good boot. If you find the other, you know where to bring it.",
	"Not lost. We know exactly where she is. We only cannot get to it.",
	"Hanne Voss, midwife. Half of this town is her work.",
	"He owed me forty gold. Paid.",
	"No body, no name, one lantern, still burning when they found it.",
	"Tobben Rusk. He counted the steps up the Wall road and was right to the last one.",
	"She outlived three walls, two husbands and a mule.",
	"Laugh a little when you go by. He would."]
const DECK := Vector3(0.0, -0.85, 8.6)      ## where a passenger stands, in the ship's frame

var reach: Reach
var hosts: OutpostHosts
var _ship: Node3D
var _hull: Node3D             ## what stands of her now
var _plank: Node3D
var _keeper: Adventurer
var _wright: Adventurer
var _flying := false
var _away := false            ## she lies off the cairns, not in her yard
var _read := 0


static func kept() -> Dictionary:
	if not SaveGame.extra.get("reach") is Dictionary:
		SaveGame.extra["reach"] = {"ship": 0, "paid": 0, "crowns": []}
	return SaveGame.extra["reach"]


func _ready() -> void:
	set_physics_process(false)
	_ship = Node3D.new()
	_ship.name = "Heron"
	_ship.transform = East.ship_frame()
	add_child(_ship)
	var c := ReachPlaces.at("shipyard")
	reach.near.add(c, 1400.0, func() -> void: await _raise(false))
	_meet_hosts()


func _meet_hosts() -> void:
	var main := get_tree().current_scene
	for i in 600:
		main = get_tree().current_scene
		hosts = main.get_node_or_null("OutpostHosts") as OutpostHosts if main else null
		if hosts and is_instance_valid(hosts.player):
			break
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if hosts == null:
		return
	reach.near.add(ReachPlaces.at("lodge"), 130.0, func() -> void: _people(true))
	reach.near.add(_wright_spot(), 130.0, func() -> void: _people(false))
	var free := func() -> bool: return not hosts.intro_active and not _flying
	for n: String in STOPS:
		var p := ReachPlaces.at(n)
		_offer(Vector3(p.x, 0, p.y), 4.2, "Take the wagon", _ride.bind(n), free)
	for k in 5:
		var p := ReachPlaces.at("barrow_%d" % k)
		var door := _barrow_door(k)
		_offer(Vector3(door.x, 0, door.y), 4.0, "Read the barrow's door", _crown.bind(k), free)
	var row := ReachPlaces.at("kindled")
	_offer(Vector3(row.x, 0, row.y), 5.0, "Stand a while in Kindled's Row", _row, free)
	for n: String in ["rows_a", "rows_b"]:
		var p := ReachPlaces.at(n)
		hosts.add_interaction(func() -> Vector3: return _by_grave(p), 30.0, func() -> String: return "Read a stone", _stone, free, -2)
	var bell := ReachPlaces.at("last_bell")
	_offer(Vector3(bell.x, 0, bell.y), 3.6, "Ring the last bell", _bell, free)
	hosts.add_interaction(func() -> Vector3: return _ship.global_transform * DECK, 5.0, func() -> String: return "Cast off", _cast_off,
		func() -> bool: return free.call() and int(kept().ship) >= STAGES.size() and not _away)
	var hail := ReachPlaces.at("cairns")
	_offer(Vector3(hail.x, 0, hail.y), 9.0, "Hail the Heron", _fly_home, func() -> bool: return free.call() and _away)


func _offer(at: Vector3, radius: float, text: String, run: Callable, enabled: Callable) -> void:
	at.y = ReachShape.ground(at.x, at.z) + 0.5
	hosts.add_interaction(func() -> Vector3: return at, radius, func() -> String: return text, run, enabled)


## Only among the graves: the way across the ground does not ask at every step.
func _by_grave(c: Vector2) -> Vector3:
	var p := hosts.player.global_position
	return p + Vector3(0, 29.0, 0) if Vector2(p.x, p.z).distance_to(c) < 24.0 and ReachShape.off_road(p.x, p.z) > 5.0 else Vector3(0, -999, 0)


static func _barrow_door(k: int) -> Vector2:
	var c := ReachPlaces.at("barrow_%d" % k)
	return c + (Vector2(c.x, ReachShape.road(c.x)) - c).normalized() * 13.5


# ---------------------------------------------------------------- the people

func _people(keeper: bool) -> void:
	if hosts == null or not is_instance_valid(hosts.player):
		return
	if keeper:
		_keeper = _someone(KEEPER, "water", "male", ReachPlaces.at("lodge") + Vector2(1.0, -4.6), 0.0, "Talk to %s" % KEEPER, _talk_keeper)
	else:
		_wright = _someone(WRIGHT, "metal", "female", _wright_spot(), PI, "Talk to %s" % WRIGHT, _talk_wright)


static func _wright_spot() -> Vector2:
	var c := ReachPlaces.at("shipyard")
	return Vector2(c.x - 21.5, c.y - 12.0)


func _someone(who: String, cls: String, sex: String, at: Vector2, yaw: float, text: String, run: Callable) -> Adventurer:
	var here := Vector3(at.x, ReachShape.ground(at.x, at.y) + 0.1, at.y)
	var a := hosts._make_npc(who, cls, sex, here)
	hosts.brain_of(a).place(here, yaw)
	_hold(a, here)
	var ref: WeakRef = weakref(a)
	hosts.add_interaction(func() -> Vector3: return OutpostHosts.place_of(ref), 3.0, func() -> String: return text, run,
		func() -> bool: return not hosts.intro_active and not _flying, 1)
	return a


## Nobody falls through a floor that is not there yet.
func _hold(a: Adventurer, here: Vector3) -> void:
	a.set_physics_process(false)
	while is_instance_valid(a) and is_inside_tree():
		await get_tree().create_timer(0.3).timeout
		if not is_instance_valid(a) or not is_inside_tree():
			return
		if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(here + Vector3(0, 1, 0), here - Vector3(0, 1, 0), 1, [a.get_rid()])):
			a.set_physics_process(true)
			return


func _talk_keeper() -> void:
	hosts.brain_of(_keeper).face_point(hosts.player.global_position)
	var pick := await hosts.dialogue.ask(KEEPER, "Mind the edges. They are new, some of them.",
		["Who lies here?", "What are the stones in Kindled's Row?", "What is in the barrows?", "I was only walking."])
	match pick:
		0: await hosts.dialogue.say([[KEEPER, "Everybody who went over the Wall and came home lighter than they left. Some came home as a boot. We bury the boot."],
			[KEEPER, "There is a place for everyone. I pace it out every spring, and every spring there is still room. That is what frightens me."]])
		1: await hosts.dialogue.say([[KEEPER, "Those are for your kind. The Kindled go down, and get up, and go back out. Somebody ought to keep count."],
			[KEEPER, "Each time you fall out there I set one up. There are %s with your name on. The candles are already lit when I get to them." % _count(int(Chronicle.stat("deaths")))]])
		2: await hosts.dialogue.say([[KEEPER, "The five crowns of Aster, one hill each. The doors are carved, and a door is meant to be read. Go and see."],
			[KEEPER, "Do not knock at the last one."]])


static func _count(n: int) -> String:
	return ["none", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"][n] if n <= 10 else str(n)


# ---------------------------------------------------------------- the ship

func _talk_wright() -> void:
	hosts.brain_of(_wright).face_point(hosts.player.global_position)
	var k := kept()
	if int(k.ship) >= STAGES.size():
		await hosts.dialogue.say([[WRIGHT, "Why are you down here with me? She is up there, with her fire lit, waiting on you."]])
		return
	if not k.get("met", false):
		k["met"] = true
		await hosts.dialogue.say([[WRIGHT, "Forty of these used to come in here on a good evening. Lanterns all along the brink. My grandmother caught their ropes."],
			[WRIGHT, "This is the Heron. She is the last one, and she is mostly ribs. I have the drawings and two hands. What I do not have is money."],
			[WRIGHT, "Bring me gold, or bring me what you cut off those things over the Wall. Hide, horn, sinew. A ship is made of whatever holds."]])
	var stage: Array = STAGES[int(k.ship)]
	var left := int(stage[0]) - int(k.paid)
	var parts := _parts()
	var worth := 0
	for e: Array in parts:
		worth += int(e[1]) * int(e[2])
	var options := ["Give %d gold (you have %d)" % [mini(left, PlayerData.gold), PlayerData.gold] if PlayerData.gold > 0 else "I have no gold on me."]
	options.append("Give monster parts, worth %d to her" % mini(worth, left) if worth > 0 else "What sort of parts?")
	options.append("Not today.")
	var pick: int = await hosts.dialogue.ask(WRIGHT, "To %s I need %d gold's worth%s." % [stage[1], left, " more" if int(k.paid) > 0 else ""], options)
	if pick == 0 and PlayerData.gold > 0:
		var give := mini(left, PlayerData.gold)
		if PlayerData.spend_gold(give):
			await _pay(give)
	elif pick == 1 and worth > 0:
		var given := 0
		var named: Array = []
		for e: Array in parts:      # the cheapest first, and no more than she needs
			var n := mini(int(e[1]), ceili(float(left - given) / float(e[2])))
			if n > 0 and PlayerData.remove_item(e[0], n):
				given += n * int(e[2])
				named.append("%d %s" % [n, PlayerData.item(e[0]).name])
			if given >= left:
				break
		Notices.tell("Gave " + ", ".join(named.slice(0, 5)) + (" and more" if named.size() > 5 else ""))
		await _pay(given)
	elif pick == 1:
		await hosts.dialogue.say([[WRIGHT, "Pelts, claws, plate, tusks. Anything you would have to fight for. I pay it better than the shops do, only not in coin."]])


## The monster parts in the bag, cheapest first: [id, how many, what one counts for]. Not what is marked to keep.
static func _parts() -> Array:
	var out: Array = []
	var seen := {}
	for e: Variant in PlayerData.bag:
		var id: StringName = (e as Dictionary).get("id", &"") if e is Dictionary else &""
		if id == &"" or seen.has(id):
			continue
		seen[id] = true
		var it := PlayerData.item(id)
		if String(it.get("category", "")) == "material" and int(it.value) > 0 and not PlayerData.favorites.has(String(id)) and not PlayerData.favorites.has(id):
			out.append([id, PlayerData.count_of(id), maxi(int(it.value * PART_WORTH), 1)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	return out


func _pay(amount: int) -> void:
	var k := kept()
	k.paid = int(k.paid) + amount
	var stage: Array = STAGES[int(k.ship)]
	if int(k.paid) < int(stage[0]):
		await hosts.dialogue.say([[WRIGHT, "That is %d of %d. I will not lose a nail of it." % [int(k.paid), int(stage[0])]]])
	
		return
	k.paid = 0
	k.ship = int(k.ship) + 1
	await hosts.fade_to(1.0, 0.8)
	await _raise(true)
	await hosts.show_center("Hammers, for a day and most of a night.", 2.2)
	await hosts.fade_to(0.0, 1.0)
	await hosts.dialogue.say([[WRIGHT, stage[2]]])
	if int(k.ship) >= STAGES.size():
		Chronicle.award("heron")


## Puts her up as far as she has come.
func _raise(_again: bool) -> void:
	var stage := int(kept().ship)
	var tm := TownMesh.new()
	var plank := TownMesh.new()
	await Pace.on_worker(func() -> void:
		East.ship(tm, stage)
		East.gangplank(plank), "reach: the ship")
	if not is_inside_tree():
		return
	var old := [_hull, _plank]
	_hull = Node3D.new()
	_hull.name = "Hull"
	_ship.add_child(_hull)
	await tm.commit_in_squares_paced(_hull, "Ship", 60.0, 1500.0, 160.0)
	_plank = Node3D.new()
	_plank.name = "Gangplank"
	_ship.add_child(_plank)
	if stage >= 2:
		plank.commit(_plank, "Gangplank", false)
	if stage >= STAGES.size():
		TownFx.light(_hull, Vector3(0, 7.4, 0.8), Color(1, 0.62, 0.3), 3.4, 26.0)
		for z: float in [-5.0, 7.0]:
			TownFx.light(_hull, Vector3(0, 1.6, z), Color(1, 0.7, 0.4), 1.2, 9.0)
	for n: Node in old:
		if n:
			n.queue_free()


## From her yard out over the brink, west past the whole of the town, and in to the cairns.
static func _course() -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 2.0
	var from := East.ship_frame().origin
	c.add_point(from, Vector3.ZERO, Vector3(0, 14, 0))
	c.add_point(from + Vector3(-60, 26, 60), Vector3(50, -6, -40), Vector3(-60, 4, 40))
	for x: float in [380.0, 60.0, -260.0, -620.0]:
		c.add_point(Vector3(x, 34.0, 118.0 if absf(x) < 300.0 else 84.0), Vector3(110, 0, 0), Vector3(-110, 0, 0))
	c.add_point(berth(), Vector3(120, 12, 26), Vector3.ZERO)
	return c


## Where she waits in the west: off the cairns, her keel over the brink.
static func berth() -> Vector3:
	var c := ReachPlaces.at("cairns")
	return Vector3(c.x, ReachShape.ground(c.x, c.y) + 15.0, ReachShape.edge(c.x) + 16.0)


func _cast_off() -> void:
	var pick: int = await hosts.dialogue.ask("", "The fire breathes in the great bag. The Heron pulls at her ropes.", ["Fly west, along the town, to the cairns", "Stay in the yard"])
	if pick == 0:
		await _fly(false)


func _fly_home() -> void:
	await _fly(true)


## The passenger stands at the rail and may look about; the ship does the rest.
func _fly(home: bool) -> void:
	var player := hosts.player
	var ctl := player.get_node_or_null("PlayerController")
	_flying = true
	await hosts.fade_to(1.0, 0.7)
	if ctl:
		ctl.set_physics_process(false)
	player.move_intent = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	_plank.visible = false
	_plank.process_mode = Node.PROCESS_MODE_DISABLED
	var course := _course()
	var long := course.get_baked_length()
	_steer(course, long, 0.0, home, player)
	await get_tree().create_timer(0.3).timeout
	hosts.fade_to(0.0, 1.2)
	_sound("res://audio/places/hull_creak.ogg", 0.9)
	var run := long / 17.0
	var t := 0.0
	while t < run and is_instance_valid(player):
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		t += get_physics_process_delta_time()
		_steer(course, long, smoothstep(0.0, 1.0, t / run) * 0.4 + 0.6 * t / run, home, player)
		if t > run - 1.0 and t - get_physics_process_delta_time() <= run - 1.0:
			hosts.fade_to(1.0, 0.9)
	_away = not home
	var to: Vector2 = _wright_spot() + Vector2(2.0, -2.0) if home else ReachPlaces.at("cairns") + Vector2(0.0, 6.0)
	_ship.transform = East.ship_frame() if home else Transform3D(Basis(Vector3.UP, -PI * 0.5), berth())
	_plank.visible = home
	_plank.process_mode = Node.PROCESS_MODE_INHERIT if home else Node.PROCESS_MODE_DISABLED
	await _set_down(to)
	_flying = false
	if ctl:
		ctl.set_physics_process(true)
	await hosts.fade_to(0.0, 1.0)


func _steer(course: Curve3D, long: float, share: float, home: bool, player: Adventurer) -> void:
	var s := clampf(1.0 - share if home else share, 0.0, 1.0) * long
	var at := course.sample_baked(s, true)
	var ahead := course.sample_baked(clampf(s + (-14.0 if home else 14.0), 0.0, long), true)
	var way := ahead - at
	way.y = 0.0
	var swing := smoothstep(0.0, 60.0, minf(s, long - s))
	var yaw := PI * 0.5 if home else -PI * 0.5
	if way.length() > 1.0:
		yaw = lerp_angle(yaw, atan2(way.x, way.z), swing)
	if not home and s < 60.0:      # she turns out of her cradle, slowly
		yaw = lerp_angle(PI * 0.5, atan2(way.x, way.z) if way.length() > 0.5 else PI * 0.5, smoothstep(14.0, 60.0, s))
	elif home and s < 60.0:
		yaw = lerp_angle(PI * 0.5, atan2(way.x, way.z) if way.length() > 0.5 else PI * 0.5, smoothstep(14.0, 60.0, s))
	var now := Time.get_ticks_msec() * 0.001
	_ship.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, 0.02 * sin(now * 0.7) * swing) * Basis(Vector3.RIGHT, 0.014 * sin(now * 0.5) * swing), at + Vector3(0, 0.5 * sin(now * 0.6) * swing, 0))
	player.global_position = _ship.global_transform * (DECK + Vector3(0, 0.02, 0))


# ---------------------------------------------------------------- the wagons

func _ride(from: String) -> void:
	var names: Array = STOPS.keys().filter(func(n: String) -> bool: return n != from and n.begins_with(from.substr(0, 7)))
	var options := names.map(func(n: String) -> String: return STOPS[n])
	options.append("Walk")
	var pick: int = await hosts.dialogue.ask("", "The driver is asleep under the canvas. A bell hangs by the step, for those who want waking.", options)
	if pick < 0 or pick >= names.size():
		return
	var player := hosts.player
	await hosts.fade_to(1.0, 0.8)
	var p := ReachPlaces.at(names[pick])
	await _set_down(Vector2(p.x + 5.0 * signf(-p.x), ReachShape.road(p.x + 5.0 * signf(-p.x))))
	await hosts.fade_to(0.0, 1.0)


## Puts the player down somewhere on the long ground once it stands there. Behind a black screen.
func _set_down(to: Vector2) -> void:
	var player := hosts.player
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(to.x, ReachShape.ground(to.x, to.y) + 0.1, to.y)
	for i in 3:
		await get_tree().process_frame
	var until := Time.get_ticks_msec() + 12000
	while not reach.near.stands(to, 90.0) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	player.set_physics_process(true)


# ---------------------------------------------------------------- the dead

func _row() -> void:
	var n := int(Chronicle.stat("deaths"))
	if n == 0:
		await hosts.dialogue.say([["", "One stone, and nothing on it yet. The candle at its foot is lit all the same."]])
	else:
		await hosts.dialogue.say([["", "%s here with your name on. The candles lean toward you, although there is no wind." % ("There is one stone" if n == 1 else "There are %s stones" % _count(n))]])


func _stone() -> void:
	_read += 1
	await hosts.dialogue.say([["", STONES[(_read * 5 + int(WorldTime.hour())) % STONES.size()]]])


func _crown(k: int) -> void:
	await hosts.dialogue.say([["", West.CROWNS[k][0] + "."], ["", West.CROWNS[k][1]]])
	var got: Array = kept().get("crowns", [])
	if not k in got and not float(k) in got:
		got.append(k)
		kept()["crowns"] = got
		if got.size() >= 5:
			PlayerData.add_gold(250)
			await hosts.dialogue.say([["", "Something small has been left on the last step. Five old coins, one for each door."]])
			hosts.toast("+250 gold")
			Chronicle.award("five_crowns")
		else:
			hosts.toast("%d of 5 barrows read" % got.size())


func _bell() -> void:
	var c := ReachPlaces.at("last_bell")
	_sound("res://audio/places/ship_bell.ogg", 0.55, Vector3(c.x, ReachShape.ground(c.x, c.y) + 3.0, c.y))
	await get_tree().create_timer(2.6).timeout
	await hosts.dialogue.say([["", "It goes out over the edge and does not come back. After a while, very far down, somebody rings one like it."]])


func _sound(path: String, pitch: float, at := Vector3.INF) -> void:
	var s := AudioStreamPlayer3D.new()
	s.stream = load(path)
	s.pitch_scale = pitch
	s.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	s.unit_size = 30.0
	s.max_distance = 700.0
	add_child(s)
	s.global_position = at if at.is_finite() else _ship.global_position
	s.finished.connect(s.queue_free)
	s.play()

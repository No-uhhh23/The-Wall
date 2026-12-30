class_name Homestead
extends RefCounted
## Your own land in the outpost, and the manor that grows on it.
##
## Seven plots of 30 x 30 m all over town (PLOTS), each for a different purse. You may own one, for good.
## The manor is named after its plot. It grows like this:
##   the deed      a one-room cottage: a bed and a trunk for 30 things
##   four rooms    built on to the ground floor, one at a time: you choose what (ROOMS) and where (SLOTS)
##   second storey once the ground floor is whole: three empty rooms upstairs, and from then on
##                 fast travel home (map menu)
##   three rooms   upstairs, chosen the same way
## Every room takes up to four chests of 20 spaces (Stash, where = "manor/<slot>/<n>"). Armour, weapon and
## relic rooms show what you put in them (put_up / take_down). Any room can be made into another.
## Builders work overnight: what you order stands at dawn (06:00 the next day, or when you wake).
##
## Saved in SaveGame.extra["homestead"] = {v: 2, plot, upper, rooms: {slot: {kind, chests, shown: {place: [ids]}}},
## work: {} or {what: "room" | "upper", slot, kind}, ready_at, owed, arrive}. A save from before (four small plots, shed,
## storehouse) is paid back in full (settle_old); what was stored there stays in the home store, and
## the Stash House hands it out until there is a manor to keep it in.
##
## The house itself: manor_house.gd, manor_rooms.gd. The plot round it: homestead_site.gd. Talking: housing.gd.

const HALF := 15.0            # half the side of a plot
const HOUSE_AT := -5.0        # the middle of the house in the plot's own frame (z; the road is on +Z)
const HOUSE_HALF := Vector2(11.4, 8.4)     # the whole house, its walls and all

## at: middle of the plot (x, z). yaw: which way the front looks (0 = the cliff). way: the path from the
## gate to the nearest street (x, z). style: how the manor is built (manor_house.gd). story: what stands
## there while nobody owns it (plot_stories.gd).
const PLOTS := [
	{"id": "stormlee", "name": "Stormlee", "at": Vector2(177, -169), "yaw": 0.0, "price": 900, "style": "slate", "story": "",
		"way": [Vector2(177, -153), Vector2(177, -149)],
		"blurb": "Close in under the Wall, where the storm goes over your roof instead of through it. The cheapest land in town, and you'll hear why at night."},
	{"id": "bellhollow", "name": "Bellhollow", "at": Vector2(-165, -171), "yaw": 0.0, "price": 1200, "style": "moss", "story": "",
		"way": [Vector2(-165, -155), Vector2(-164, -150)],
		"blurb": "A quiet hollow behind the cathedral. The bells find you wherever you are in the house."},
	{"id": "embercrest", "name": "Embercrest", "at": Vector2(-178, -80), "yaw": 0.0, "price": 1700, "style": "ochre", "story": "millside",
		"way": [Vector2(-178, -64), Vector2(-185, -61), Vector2(-187.5, -55), Vector2(-187, -50)],
		"blurb": "On the rise above Forge Lane. In the evening the forges light the undersides of the clouds for you."},
	{"id": "oathstone", "name": "Oathstone", "at": Vector2(-90, -92), "yaw": 90.0, "price": 2300, "style": "keep", "story": "oakshade",
		"way": [Vector2(-74, -92), Vector2(-68, -86), Vector2(-64, -76), Vector2(-59, -66)],
		"blurb": "Your front door looks straight at the Duel Ring. Half the town's quarrels end on your doorstep."},
	{"id": "lanternfall", "name": "Lanternfall", "at": Vector2(-155, 2), "yaw": 0.0, "price": 3000, "style": "rose", "story": "lanternview",
		"way": [Vector2(-155, 18), Vector2(-155, 24)],
		"blurb": "The sky lanterns come down here after dusk, one or two a night, still lit."},
	{"id": "galewatch", "name": "Galewatch", "at": Vector2(-213, 8), "yaw": 0.0, "price": 3800, "style": "blue", "story": "hillcrest",
		"way": [Vector2(-213, 24), Vector2(-213, 28)],
		"blurb": "The high end of the Cliff Walk, between the old mill and the watchtower. On a clear day you can see three of the four lands from the gate."},
	{"id": "dawnreach", "name": "Dawnreach", "at": Vector2(222, 6), "yaw": 0.0, "price": 4800, "style": "plum", "story": "",
		"way": [Vector2(222, 22), Vector2(222, 27)],
		"blurb": "The last land in the east, right on the cliff. The sun comes up on your doorstep before it comes up on anybody else's."},
]

## Where a room can go. words: how the builders say it.
const SLOTS := {
	"west": {"floor": 0, "words": "west of the hall"},
	"east": {"floor": 0, "words": "east of the hall"},
	"northwest": {"floor": 0, "words": "behind the hall, to the west"},
	"northeast": {"floor": 0, "words": "behind the hall, to the east"},
	"up_west": {"floor": 1, "words": "upstairs, the west wing"},
	"up_north": {"floor": 1, "words": "upstairs, over the back"},
	"up_east": {"floor": 1, "words": "upstairs, the east wing"},
}
const GROUND := ["west", "east", "northwest", "northeast"]
const UPSTAIRS := ["up_west", "up_north", "up_east"]

## What a room can be. shows: which items hang or stand in it ("" = none).
const ROOMS := {
	"armor": {"name": "Armor room", "shows": "armor", "blurb": "A stand along every wall, each for a whole suit. Change into one, or leave the one you're wearing."},
	"weapons": {"name": "Weapon room", "shows": "weapon", "blurb": "Boards from corner to corner, each with a hook for a blade, a bow or a shield."},
	"relics": {"name": "Relic gallery", "shows": "relic", "blurb": "Plinths and lamplight for relics, keepsakes and the better sort of loot."},
	"trophies": {"name": "Trophy hall", "shows": "", "blurb": "The bosses you have beaten look down from the walls. New heads go up by themselves."},
	"great_hall": {"name": "Feasting hall", "shows": "", "blurb": "A long table, a big fire and benches for more friends than you have."},
	"library": {"name": "Library", "shows": "", "blurb": "Shelves to the ceiling, a map table and a chair nobody else sits in."},
	"bedchamber": {"name": "Bedchamber", "shows": "", "blurb": "A proper wide bed by a fire of its own. You can sleep here instead of in the hall."},
	"garden_room": {"name": "Garden room", "shows": "", "blurb": "Herbs, ferns and a bench, green all winter."},
}
const ROOM_ORDER := ["armor", "weapons", "relics", "trophies", "great_hall", "library", "bedchamber", "garden_room"]

const TRUNK := 30             # spaces in the trunk you start with
const CHEST := 20             # spaces in every chest you buy
const CHESTS := 4             # most in one room
## Prices. A room costs more the more you have; the same for the chests in one room.
const ROOM_COST := [500, 750, 1000, 1300, 1700, 2100, 2500]
const UPPER_COST := 3000
const CHEST_COST := [90, 140, 200, 280]
const REFIT_COST := 400
const DAWN_HOUR := 6.0

## Before Dec 30: what the four plots and the stages on them had cost (settle_old).
const OLD_PLOTS := [1400, 1000, 900, 1150]
const OLD_STAGES := [0, 450, 1400]


# ---------------------------------------------------------------- what you own

static func owns() -> bool:
	return plot() >= 0


static func plot() -> int:
	var p := int(_data().get("plot", -1))
	return p if p >= -1 and p < PLOTS.size() else -1


static func plot_info(p: int = -2) -> Dictionary:
	if p == -2:
		p = plot()
	return PLOTS[p] if p >= 0 and p < PLOTS.size() else {}


## "Galewatch Manor"
static func manor_name(p: int = -2) -> String:
	var i := plot_info(p)
	return "%s Manor" % i.name if not i.is_empty() else ""


static func rooms() -> Dictionary:
	return _data().rooms


static func room(slot: String) -> Dictionary:
	return rooms().get(slot, {})


static func has_upper() -> bool:
	return owns() and bool(_data().get("upper", false))


static func built(list: Array) -> int:
	return list.filter(func(s: String) -> bool: return rooms().has(s)).size()


static func ground_done() -> bool:
	return built(GROUND) == GROUND.size()


static func finished() -> bool:
	return has_upper() and built(UPSTAIRS) == UPSTAIRS.size()


## What the builders are working on ({what, slot, kind}), or {}.
static func work() -> Dictionary:
	return _data().work if owns() else {}


static func ready_at() -> float:
	return float(_data().get("ready_at", 0.0))


## Spaces in the trunk in the hall (Stash.HOME). The chests: chest_room().
static func capacity() -> int:
	return TRUNK if owns() else 0


static func has_chest(where: String) -> bool:
	var p := where.split("/")
	return owns() and p.size() == 3 and p[2].is_valid_int() and int(p[2]) >= 0 and int(p[2]) < int(room(p[1]).get("chests", 0))


## Once the second storey stands: home from the map.
static func can_travel() -> bool:
	return has_upper()


## You chose to arrive at your own door: when you come home through a gate, and when you load the game.
## From the first cottage on. (Whoever dies still wakes in the Moonwell.)
static func arrives_home() -> bool:
	return owns() and bool(_data().get("arrive", false))


static func set_arrival(home: bool) -> void:
	_data().arrive = home and owns()


## Set when you leave the land beyond for your own front door (main.gd puts you there).
static var going_home := false


## Before the manor's door, in the town's frame (y left at 0), and which way the door is.
static func doorstep(p: int = -2) -> Transform3D:
	return frame(plot() if p == -2 else p) * Transform3D(Basis(), Vector3(0, 0, HOUSE_AT + 11.2))


# ---------------------------------------------------------------- buying

static func buy(p: int) -> String:
	if owns():
		return "%s is your home. The town sells nobody two." % manor_name()
	if p < 0 or p >= PLOTS.size():
		return "That land isn't for sale."
	var price := int(PLOTS[p].price)
	if PlayerData.gold < price:
		return "The deed is %d gold, and you have %d." % [price, PlayerData.gold]
	PlayerData.spend_gold(price)
	var d := _data()
	d.plot = p
	d.upper = false
	d.rooms = {}
	d.work = {}
	d.ready_at = 0.0
	d.bought_day = WorldTime.day()
	_changed()
	return ""


## Free places for a room now: the ground floor first, upstairs once it stands.
static func free_slots() -> Array:
	var list: Array = UPSTAIRS if has_upper() else GROUND
	return list.filter(func(s: String) -> bool: return not rooms().has(s))


static func room_cost() -> int:
	return ROOM_COST[mini(rooms().size(), ROOM_COST.size() - 1)]


## Kinds of room you don't have yet.
static func free_kinds() -> Array:
	var have := rooms().values().map(func(r: Dictionary) -> String: return r.kind)
	return ROOM_ORDER.filter(func(k: String) -> bool: return not k in have)


static func order_room(kind: String, slot: String) -> String:
	var err := _can_order()
	if err != "":
		return err
	if not slot in free_slots():
		return "There's no place for a room there."
	if not kind in free_kinds():
		return "You have one of those already."
	err = _pay(room_cost())
	return err if err != "" else _start({"what": "room", "slot": slot, "kind": kind})


static func order_upper() -> String:
	var err := _can_order()
	if err != "":
		return err
	if has_upper():
		return "The second storey stands already."
	if not ground_done():
		return "The ground floor has to be whole first. It carries the rest."
	err = _pay(UPPER_COST)
	return err if err != "" else _start({"what": "upper", "slot": "", "kind": ""})


## Makes a room into another kind at once. What it showed goes to the trunk (even past its 30).
static func refit(slot: String, kind: String) -> String:
	if not rooms().has(slot):
		return "There's no room there."
	if not kind in free_kinds():
		return "You have one of those already."
	var err := _pay(REFIT_COST)
	if err != "":
		return err
	var r := room(slot)
	for place: String in r.shown:
		for id: String in r.shown[place]:
			Stash.put_away(StringName(id))
	r.shown = {}
	r.kind = kind
	_changed()
	return ""


static func chest_cost(slot: String) -> int:
	return CHEST_COST[clampi(int(room(slot).get("chests", 0)), 0, CHESTS - 1)]


static func buy_chest(slot: String) -> String:
	if not rooms().has(slot):
		return "There's no room there."
	if int(room(slot).chests) >= CHESTS:
		return "Four chests are all that fit in here."
	var err := _pay(chest_cost(slot))
	if err != "":
		return err
	room(slot).chests = int(room(slot).chests) + 1
	_changed()
	return ""


static func _can_order() -> String:
	if not owns():
		return "You don't own any land."
	if not work().is_empty():
		return "The builders are already at work."
	return ""


static func _pay(cost: int) -> String:
	if PlayerData.gold < cost:
		return "That is %d gold, and you have %d." % [cost, PlayerData.gold]
	PlayerData.spend_gold(cost)
	return ""


static func _start(what: Dictionary) -> String:
	var d := _data()
	d.work = what
	d.ready_at = next_dawn()
	_changed()
	return ""


# ---------------------------------------------------------------- what the rooms show

static func shown(slot: String, place: int) -> Array:
	return room(slot).get("shown", {}).get(str(place), [])


## May this item stand in a room of this kind?
static func fits(kind: String, id: StringName) -> bool:
	var it := PlayerData.item(id)
	match String(ROOMS[kind].shows):
		"armor": return it.kind == "armor"
		"weapon": return it.kind == "weapon"
		"relic": return it.kind == "relic" or it.kind == "loot" or it.get("slot", "") in ["ring", "amulet"]
	return false


## Puts an item (already out of the bag) on a place. An armour stand takes one piece for every part of the body.
static func put_up(slot: String, place: int, id: StringName) -> void:
	var s: Dictionary = room(slot).shown
	var key := str(place)
	s[key] = s.get(key, []) + [String(id)]
	_changed()


## Takes everything off a place and returns it.
static func take_down(slot: String, place: int) -> Array:
	var out := shown(slot, place)
	room(slot).shown.erase(str(place))
	_changed()
	return out


# ---------------------------------------------------------------- time

## WorldTime.minutes at 06:00 tomorrow (or today, before 05:00: the crew
## still needs a full night).
static func next_dawn() -> float:
	var day_start := (WorldTime.day() - 1) * WorldTime.DAY_MINUTES
	var t := day_start + DAWN_HOUR * 60.0
	if WorldTime.hour() >= WorldTime.MARKET_HOUR:
		t += WorldTime.DAY_MINUTES
	return t


## Finishes building work whose time has come: what was built ("Armor room", "second storey"), or "".
static func update() -> String:
	var w := work()
	if w.is_empty() or WorldTime.minutes < ready_at():
		return ""
	var d := _data()
	var name := work_name()
	d.work = {}
	if w.what == "upper":
		d.upper = true
	else:
		d.rooms[w.slot] = {"kind": w.kind, "chests": 0, "shown": {}}
	_changed()
	return name


static func work_name() -> String:
	var w := work()
	if w.is_empty():
		return ""
	return "second storey" if w.what == "upper" else String(ROOMS[w.kind].name).to_lower()


## Hours (game time) until the builders finish, or 0.
static func hours_left() -> float:
	return maxf((ready_at() - WorldTime.minutes) / 60.0, 0.0) if not work().is_empty() else 0.0


static func status_text() -> String:
	if not owns():
		return "Kept for you from your old plot. Take it with you, or store it once you have a manor."
	var s := "%s. Your trunk holds %d things, each chest you buy %d more." % [manor_name(), TRUNK, CHEST]
	if not work().is_empty():
		s += " The %s stands at dawn." % work_name()
	return s


# ---------------------------------------------------------------- the save

## Pays back land and buildings from before the manors, once. Returns the gold, or 0.
static func settle_old() -> int:
	var d := _data()
	var owed := int(d.get("owed", 0))
	if owed > 0:
		d.owed = 0
		PlayerData.add_gold(owed, false)      # counted when it was earned
		_changed()
	return owed


static func _data() -> Dictionary:
	var d: Variant = SaveGame.extra.get("homestead")
	if d is Dictionary and int(d.get("v", 1)) == 2:
		return d
	var fresh := {"v": 2, "plot": -1, "upper": false, "rooms": {}, "work": {}, "ready_at": 0.0, "owed": 0}
	if d is Dictionary:
		var p := int(d.get("plot", -1))
		if p >= 0 and p < OLD_PLOTS.size():
			fresh.owed = OLD_PLOTS[p]
			for s in range(1, clampi(maxi(int(d.get("stage", 0)), int(d.get("building", -1))), 0, 2) + 1):
				fresh.owed += OLD_STAGES[s]
	SaveGame.extra["homestead"] = fresh
	return fresh


static func _changed() -> void:
	PlayerData.notifier.changed.emit("gold")
	PlayerData.notifier.changed.emit("items")


# ---------------------------------------------------------------- the ground (TownBuilder)

## The plot's own frame on the ground (y left at 0).
static func frame(p: int) -> Transform3D:
	var i: Dictionary = PLOTS[p]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(i.yaw)), Vector3(i.at.x, 0, i.at.y))


## Is p on a manor's land, or within r of it?
static func on_land(p: Vector2, r := 0.0) -> bool:
	return PLOTS.any(func(i: Dictionary) -> bool:
		var q := (p - (i.at as Vector2)).abs()      # (yaw is a quarter turn or none)
		return maxf(q.x, q.y) < HALF + r)


## Where the house stands, or will (grass keeps off).
static func on_house(p: Vector2, r := 0.0) -> bool:
	for i: Dictionary in PLOTS:
		var q := (p - (i.at as Vector2)).rotated(deg_to_rad(i.yaw)) - Vector2(0, HOUSE_AT)
		if absf(q.x) < HOUSE_HALF.x + r and absf(q.y) < HOUSE_HALF.y + r:
			return true
	return false

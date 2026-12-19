class_name Homestead
extends RefCounted
## Your own plot of land in the outpost, and what you build on it.
##
## Four plots for sale along the west Cliff Walk ("Cliffside Row"), each with
## a view off the edge. Buy one, and it comes fenced with a locked strongbox.
## Then pay the builders for a storage shed, and later a proper two-storey
## storehouse with shelves for your relics. Builders work overnight: what
## you order is standing at dawn (06:00 the next day, or when you wake).
##
## What you keep at home is safe like the Stash House, costs no rent and is
## never sealed. Storage itself is Stash with where = Stash.HOME.
##
## Saved in SaveGame.extra["homestead"] = {plot, stage, building, ready_at}.
## plot: index into PLOTS or -1. stage: index into STAGES or -1. building:
## the stage under construction or -1; ready_at: WorldTime.minutes when done.
##
##     Homestead.owns() / plot_info() / stage() / capacity()
##     Homestead.buy(plot_index)   -> "" or a reason
##     Homestead.order_next()      -> "" or a reason (pays the builders)
##     Homestead.update()          -> true when building work just finished

## House centre (x, z) on the outpost ground; doors face +Z (the Cliff Walk).
## Chosen where the town left room: no trees, rocks, roads or stream inside
## a 14 m yard, and less than 1 m of slope under the house.
## Prices tuned in the economy pass (EconomyBalance, tools/economy_sim.py): the
## cheapest plot is in reach around 4-5 hours of play, a finished storehouse
## around 8-12, competing with tier 3 gear (~1,800 for a full kit).
const PLOTS := [
	{"id": "hillcrest", "name": "Hillcrest", "at": Vector2(-213, 17), "road": 10.0, "price": 1400,
		"blurb": "The high plot at the end of the row. On a clear day you can see three of the four lands from the gate."},
	{"id": "millside", "name": "Millside", "at": Vector2(-194, 11), "road": 12.0, "price": 1000,
		"blurb": "Beside the old windmill. You'll hear the sails creak all night, and nobody will hear you."},
	{"id": "lanternview", "name": "Lanternview", "at": Vector2(-167, 8), "road": 13.0, "price": 900,
		"blurb": "Flat ground in the middle of the row, where the sky lanterns drift past after dusk."},
	{"id": "oakshade", "name": "Oakshade", "at": Vector2(-139, 12), "road": 13.0, "price": 1150,
		"blurb": "Under a stand of old trees, a short walk from the market."},
]

## What you can build, in order. "stacks" is how much the home store holds.
const STAGES := [
	{"id": "claim", "name": "Fenced plot", "stacks": 12, "cost": 0,
		"blurb": "A split-rail fence, a gate with your sign and an iron-bound strongbox."},
	{"id": "shed", "name": "Storage shed", "stacks": 40, "cost": 450,
		"blurb": "A small stone shed with shelves, chests and a door that locks."},
	{"id": "storehouse", "name": "Storehouse", "stacks": 100, "cost": 1400,
		"blurb": "Two storeys of stone and timber, a relic shelf by the hearth and room for everything."},
]

const DAWN_HOUR := 6.0


static func owns() -> bool:
	return plot() >= 0


static func plot() -> int:
	var p := int(_data().get("plot", -1))
	return p if p >= -1 and p < PLOTS.size() else -1


static func plot_info(p: int = -2) -> Dictionary:
	if p == -2:
		p = plot()
	return PLOTS[p] if p >= 0 and p < PLOTS.size() else {}


static func stage() -> int:
	return int(_data().get("stage", -1)) if owns() else -1


static func stage_info(s: int = -2) -> Dictionary:
	if s == -2:
		s = stage()
	return STAGES[s] if s >= 0 and s < STAGES.size() else {}


## The stage the builders are working on, or -1.
static func building() -> int:
	return int(_data().get("building", -1)) if owns() else -1


static func ready_at() -> float:
	return float(_data().get("ready_at", 0.0))


static func capacity() -> int:
	return int(stage_info().get("stacks", 0))


## The next thing you could build, or {} when the storehouse stands.
static func next_stage() -> Dictionary:
	if not owns() or building() >= 0:
		return {}
	return stage_info(stage() + 1)


static func buy(p: int) -> String:
	if owns():
		return "You already own %s." % plot_info().name
	if p < 0 or p >= PLOTS.size():
		return "That land isn't for sale."
	var price := int(PLOTS[p].price)
	if PlayerData.gold < price:
		return "The deed is %d gold, and you have %d." % [price, PlayerData.gold]
	PlayerData.spend_gold(price)
	var d := _data()
	d.plot = p
	d.stage = 0
	d.building = -1
	d.ready_at = 0.0
	d.bought_day = WorldTime.day()
	_changed()
	return ""


## Pays the builders for the next stage. It stands at the next dawn.
static func order_next() -> String:
	if not owns():
		return "You don't own any land."
	if building() >= 0:
		return "The builders are already at work."
	var nx := next_stage()
	if nx.is_empty():
		return "There's nothing more to build."
	var cost := int(nx.cost)
	if PlayerData.gold < cost:
		return "The builders want %d gold, and you have %d." % [cost, PlayerData.gold]
	PlayerData.spend_gold(cost)
	var d := _data()
	d.building = stage() + 1
	d.ready_at = next_dawn()
	_changed()
	return ""


## WorldTime.minutes at 06:00 tomorrow (or today, before 05:00: the crew
## still needs a full night).
static func next_dawn() -> float:
	var day_start := (WorldTime.day() - 1) * WorldTime.DAY_MINUTES
	var t := day_start + DAWN_HOUR * 60.0
	if WorldTime.hour() >= WorldTime.MARKET_HOUR:
		t += WorldTime.DAY_MINUTES
	return t


## Finishes building work whose time has come. True if something changed.
static func update() -> bool:
	var b := building()
	if b < 0 or WorldTime.minutes < ready_at():
		return false
	var d := _data()
	d.stage = b
	d.building = -1
	_changed()
	return true


## Hours (game time) until the builders finish, or 0.
static func hours_left() -> float:
	if building() < 0:
		return 0.0
	return maxf((ready_at() - WorldTime.minutes) / 60.0, 0.0)


static func status_text() -> String:
	if not owns():
		return "You own no land."
	var s := "%s: %s." % [plot_info().name, stage_info().name]
	if building() >= 0:
		s += " Builders are raising your %s; it stands at dawn." % String(stage_info(building()).name).to_lower()
	return s


static func _data() -> Dictionary:
	if not SaveGame.extra.get("homestead") is Dictionary:
		SaveGame.extra["homestead"] = {"plot": -1, "stage": -1, "building": -1, "ready_at": 0.0}
	return SaveGame.extra["homestead"]


static func _changed() -> void:
	PlayerData.notifier.changed.emit("gold")
	PlayerData.notifier.changed.emit("items")

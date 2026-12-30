extends RefCounted
## What runes cut with your own hand at Vell's table are good for: the slate wakes, and your
## abilities bite a little harder by how true the lines are, until you come home from beyond
## the Wall. Counts for one day; the day's best slate stands. At its best worth about one
## skill point, like the Moonwell's gifts and the Armory's straps (armory_fit.gd).
##
## SaveGame.extra["rune_charm"] = {day, power, out: you have crossed with it, spent}

const KEY := "rune_charm"


static func _now() -> Dictionary:
	var f: Variant = SaveGame.extra.get(KEY)
	return f if f is Dictionary else {}


static func mods() -> Dictionary:
	var a := float(_now().get("power", 0.0))
	return {"dmg_ability_pct": a} if a > 0.0 else {}


static func worth(score: float) -> float:
	return 0.03 if score >= 0.85 else (0.02 if score >= 0.6 else (0.01 if score >= 0.3 else 0.0))


## You step out beyond the Wall, or back into town.
static func crossed(beyond: bool) -> void:
	var f := _now()
	if f.is_empty():
		return
	if beyond:
		f.out = float(f.power) > 0.0
	elif f.get("out", false):
		f.merge({"out": false, "power": 0.0, "spent": true}, true)


## After a slate. Returns what the player is told.
static func settle(score: float) -> String:
	var f := _now()
	var a := worth(score)
	if a <= 0.0:
		return "Vell turns the slate over and hands you a fresh one. Try again."
	if int(f.get("day", -1)) == WorldTime.day():
		if f.get("spent", false):
			return "The Wall has lent you all it will today. Come back tomorrow."
		if a <= float(f.power):
			return "The slate you carry is already as good as this one."
	elif a <= float(f.get("power", 0.0)):
		return "The slate you carry is already as good as this one."
	SaveGame.extra[KEY] = {"day": WorldTime.day(), "power": a, "out": false, "spent": false}
	PlayerData.notifier.changed.emit("skills")
	return "The slate goes with you: abilities hit %d%% harder until you are home from your next trip." % roundi(a * 100.0)

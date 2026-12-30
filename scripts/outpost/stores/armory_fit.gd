extends RefCounted
## What a bout with the Armory's practice arm is good for: Brannoc sees where your
## straps slip and sets them right. A little armour, by how well you held, kept until
## you come home from beyond the Wall. Counts for one day; the day's best bout stands.
## At its best worth about one skill point, like the Moonwell's gifts (well_gifts.gd).
##
## SaveGame.extra["armory_fit"] = {day, armor, out: you have crossed with it, spent}

const KEY := "armory_fit"


static func _now() -> Dictionary:
	var f: Variant = SaveGame.extra.get(KEY)
	return f if f is Dictionary else {}


static func mods() -> Dictionary:
	var a := float(_now().get("armor", 0.0))
	return {"armor": a} if a > 0.0 else {}


static func worth(score: float) -> float:
	return 0.03 if score >= 0.85 else (0.02 if score >= 0.6 else (0.01 if score >= 0.3 else 0.0))


## You step out beyond the Wall, or back into town.
static func crossed(beyond: bool) -> void:
	var f := _now()
	if f.is_empty():
		return
	if beyond:
		f.out = float(f.armor) > 0.0
	elif f.get("out", false):
		f.merge({"out": false, "armor": 0.0, "spent": true}, true)


## After a bout. Returns what the player is told.
static func settle(score: float) -> String:
	var f := _now()
	var a := worth(score)
	if int(f.get("day", -1)) == WorldTime.day():
		if f.get("spent", false):
			return "Your straps were set for today already. Come back tomorrow."
		if a <= float(f.armor):
			return "Your straps already sit as well as that."
	elif a <= float(f.get("armor", 0.0)):
		return "Brannoc finds nothing on your straps to better." if a > 0.0 else "You will feel that tomorrow. Try again."
	if a <= 0.0:
		return "You will feel that tomorrow. Try again."
	SaveGame.extra[KEY] = {"day": WorldTime.day(), "armor": a, "out": false, "spent": false}
	PlayerData.notifier.changed.emit("skills")
	return "Brannoc resets your straps: +%d%% armour until you are home from your next trip." % roundi(a * 100.0)

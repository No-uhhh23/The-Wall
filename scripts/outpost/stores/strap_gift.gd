extends RefCounted
## What a strap sewn with your own hand at Needle & Hem is good for: the pack sits closer and
## you tire later, by how even the stitches are, until you come home from beyond the Wall.
## Counts for one day; the day's best strap stands. At its best worth one skill point, like the
## Moonwell's gifts, the Armory's straps (armory_fit.gd) and Vell's slate (rune_charm.gd).
##
## SaveGame.extra["sewn_strap"] = {day, power, out: you have crossed with it, spent}

const KEY := "sewn_strap"


static func _now() -> Dictionary:
	var f: Variant = SaveGame.extra.get(KEY)
	return f if f is Dictionary else {}


static func mods() -> Dictionary:
	var a := float(_now().get("power", 0.0))
	return {"max_stamina": a} if a > 0.0 else {}


static func worth(score: float) -> float:
	return 10.0 if score >= 0.85 else (6.0 if score >= 0.6 else (3.0 if score >= 0.3 else 0.0))


## You step out beyond the Wall, or back into town.
static func crossed(beyond: bool) -> void:
	var f := _now()
	if f.is_empty():
		return
	if beyond:
		f.out = float(f.power) > 0.0
	elif f.get("out", false):
		f.merge({"out": false, "power": 0.0, "spent": true}, true)


## After a strap. Returns what the player is told.
static func settle(score: float) -> String:
	var f := _now()
	var a := worth(score)
	if a <= 0.0:
		return "Gideon pulls it apart with two fingers and hands you a fresh one. Try again."
	if int(f.get("day", -1)) == WorldTime.day():
		if f.get("spent", false):
			return "Your pack sits as well as it will today. Come back tomorrow."
		if a <= float(f.power):
			return "The strap you wear is already as good as this one."
	elif a <= float(f.get("power", 0.0)):
		return "The strap you wear is already as good as this one."
	SaveGame.extra[KEY] = {"day": WorldTime.day(), "power": a, "out": false, "spent": false}
	PlayerData.notifier.changed.emit("skills")
	return "The strap goes on your pack: %d more stamina until you are home from your next trip." % roundi(a)

extends RefCounted
## What the Moonwell gives for a coin (well_wish.gd does the throwing): one small
## gift a day, kept until you come home from beyond the Wall, or die there. A thing
## to do before you set out, never something you need: worth about one skill point.
##
## SaveGame.extra["well_wish"] = {day: the last coin's day, gift: id or "", out: you
## have crossed with it}. SkillRuntime adds mods() to its sums and calls crossed()
## when a play scene starts.

const KEY := "well_wish"
const COST := 1
## id -> [mods (SkillRuntime), what you are told]
const GIFTS := {
	"hardy": [{"max_health": 12.0}, "The water turns warm. You feel hardier."],
	"breath": [{"max_stamina": 12.0}, "A long breath goes over the water. Your own comes easier."],
	"feet": [{"move_speed_pct": 0.04}, "The ripples run out quickly. So will you."],
	"purse": [{"gold_pct": 0.1}, "Something glitters far down. Your purse will fill faster."],
	"eye": [{"drop_chance": 0.05}, "For a moment you see right to the bottom. You will miss less out there."],
}
## Now and then it gives the coin back, with others somebody else threw in.
const GIVES_BACK := 0.05

static func data() -> Dictionary:
	if not SaveGame.extra.get(KEY) is Dictionary:
		SaveGame.extra[KEY] = {"day": 0, "gift": "", "out": false}
	return SaveGame.extra[KEY]


static func mods() -> Dictionary:
	var w: Variant = SaveGame.extra.get(KEY)
	return GIFTS[w.gift][0] if w is Dictionary and GIFTS.has(w.get("gift", "")) else {}


## You step out beyond the Wall, or back into town.
static func crossed(beyond: bool) -> void:
	if not SaveGame.extra.get(KEY) is Dictionary:
		return
	var w := data()
	if beyond:
		w.out = w.gift != ""
	elif w.out:
		w.out = false
		w.gift = ""


static func may_wish() -> bool:
	return int(data().day) != WorldTime.day() and PlayerData.gold >= COST


## The coin is in the water. Returns what the player is told.
static func wish(rng: RandomNumberGenerator) -> String:
	var w := data()
	w.day = WorldTime.day()
	if rng.randf() < GIVES_BACK:
		var back := rng.randi_range(6, 15)
		PlayerData.add_gold(back)
		return "The well gives it back, with %d more somebody else threw in." % (back - COST)
	w.gift = GIFTS.keys()[rng.randi() % GIFTS.size()]
	w.out = false
	PlayerData.notifier.changed.emit("skills")
	return GIFTS[w.gift][1]

extends RefCounted
## What a round on the Grey Goose's range is good for: a few arrows, once a day, by how
## well one shot, and one's best round ever on the slate.
##
## SaveGame.extra["goose_range"] = {day, given: arrows given that day, best}

const KEY := "goose_range"
const WORTH := [[90, 15], [65, 10], [40, 5]]      # points -> arrows


static func _now() -> Dictionary:
	var f: Variant = SaveGame.extra.get(KEY)
	return f if f is Dictionary else {}


static func best() -> int:
	return int(_now().get("best", 0))


static func worth(points: int) -> int:
	for w: Array in WORTH:
		if points >= w[0]:
			return w[1]
	return 0


## After ten arrows. Returns what the player is told. A better round later the same day brings the rest.
static func settle(points: int) -> String:
	var f := _now()
	var today: bool = int(f.get("day", -1)) == WorldTime.day()
	var had: int = int(f.get("given", 0)) if today else 0
	var more := maxi(0, worth(points) - had)
	var record := points > int(f.get("best", 0))
	SaveGame.extra[KEY] = {"day": WorldTime.day(), "given": had + more, "best": maxi(points, int(f.get("best", 0)))}
	var says := "Your best round yet. " if record and points > 0 else ""
	if more > 0:
		PlayerData.add_item(PlayerData.ARROW, more)
		return says + "Wenna counts %d arrows into your hand." % more
	if had > 0:
		return says + "Wenna has given you today's arrows already. Come back tomorrow."
	return says + "Wenna gives arrows for %d points and up." % WORTH[-1][0]

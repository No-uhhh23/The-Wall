extends RefCounted
## Which of all the marks the compass shows. Noah (Dec 30): none or one most of the time, about two when it
## helps, never more than MOST. The minimap and the big map show the rest.
##   GUIDES  what you chose to follow or have lost: always there, one of each.
##   NEAR    beyond the Wall: worth knowing of right now, as long as there is room for a second mark.
##   the way home stands alone while nothing else guides you, and comes back beside the star when you are
##   close to it or badly hurt.

const MOST := 5
const CALM := 2
const GUIDES := ["quest", "pin", "fallen", "robber", "heart", "friend"]
## Kind -> [nearer than, further than] in metres. In order: the first that fits takes the place.
const NEAR := {"boss": [220.0, 0.0], "home": [300.0, 0.0], "treasure": [350.0, 0.0], "secret": [350.0, 0.0],
	"castle": [600.0, 110.0], "town": [300.0, 110.0], "beacon": [600.0, 60.0]}
## In town, and only while nothing guides you.
const TOWN := {"shaft": [120.0, 0.0], "stash": [150.0, 8.0], "land": [200.0, 25.0]}
const HURT := 0.35


## `now`: {beyond, health 0..1, loot: you carry things to put away}. `was`: what it showed last, which goes a
## little later than it came, so nothing blinks at a border.
static func pick(all: Array, from: Vector3, now: Dictionary, was: Array = []) -> Array:
	var far := func(m: Dictionary) -> float: return Vector2(m.pos.x - from.x, m.pos.z - from.z).length()
	var held := func(m: Dictionary) -> bool: return was.any(func(o: Dictionary) -> bool: return o.kind == m.kind and o.label == m.label)
	var nearest := func(kind: String, reach: Array) -> Dictionary:
		var best := {}
		for m: Dictionary in all:
			if m.kind != kind:
				continue
			var d: float = far.call(m)
			var slack := 1.2 if held.call(m) else 1.0
			if d <= reach[0] * slack and d >= reach[1] / slack and (best.is_empty() or d < far.call(best)):
				best = m
		return best
	var out := []
	for kind: String in GUIDES:
		var m: Dictionary = nearest.call(kind, [INF, 0.0])
		if not m.is_empty():
			out.append(m)
	if now.get("beyond", false):
		var home: Dictionary = nearest.call("home", [INF, 0.0])
		if not home.is_empty() and (out.is_empty() or (float(now.get("health", 1.0)) < HURT and out.size() < MOST)):
			out.append(home)
		for kind: String in NEAR:
			if out.size() >= CALM:
				break
			var m: Dictionary = nearest.call(kind, NEAR[kind])
			if not m.is_empty() and not m in out:
				out.append(m)
	elif out.is_empty():
		for kind: String in TOWN:
			if kind == "stash" and not now.get("loot", false):
				continue
			var m: Dictionary = nearest.call(kind, TOWN[kind])
			if not m.is_empty():
				out.append(m)
				break
	return out.slice(0, MOST)

extends RefCounted
## Which packs the other player's game looks after, so that no castle, lair or patch of land fills twice
## (SharedMobs fills this in; empty for whoever plays alone). A band's key: "c:3,-4" a square of land, "g:" a garrison,
## "p:" a smaller place, "b:" a boss, "w:" the wardens of a gate, "s:" a warband. Its monsters carry it as meta "band".

const BAND := &"band"
static var theirs := {}           # key -> true
static var _taker := Callable()   # SharedMobs: takes one over to the other game


static func taken(key: String) -> bool:
	return not theirs.is_empty() and theirs.has(key)


## Instead of queue_free() for whatever is only too far from you: the other may be standing right beside it.
static func let_go(m: Node) -> void:
	if _taker.is_valid():
		_taker.call(m)
	m.queue_free()

class_name RoadQuiet
extends RefCounted
## On the climb you see the cliff. Until Odric has greeted you, only what is needed is on the screen: the bars while
## you run or are hurt (CombatHud), the quest line for a few seconds (QuestCorner), one line of words at a time
## (Notices). Then the rest comes back softly, one part after the other. IntroDirector begins and ends it.
## Whoever has switched the compass, the map or the bars on in the settings keeps them.

const AFTER := {"compass": 0.0, "map": 0.5, "level": 1.0, "vitals": 1.5}      # seconds after the greeting
const COMING := 0.8

static var on := false
static var lost := 0.0        # you have stood about or gone back: the compass says where the road goes on
static var _since := -1


static func begin() -> void:
	on = true
	lost = 0.0
	_since = -1


## Odric has greeted you: the interface comes back.
static func lift() -> void:
	if on:
		on = false
		_since = Time.get_ticks_msec()


## The scene goes, or the climb is long over: everything is there at once.
static func end() -> void:
	on = false
	_since = -1


## How much of a part is to be seen. `setting`: the switch in the settings that keeps it.
static func much(part: String, setting := "") -> float:
	if not on and _since < 0:
		return 1.0
	if setting != "" and EssentialsSettings.chosen(setting):
		return 1.0
	if on:
		return lost if part == "compass" else 0.0
	var t := (Time.get_ticks_msec() - _since) / 1000.0
	if t > 4.0:
		_since = -1
	return clampf((t - float(AFTER[part])) / COMING, 0.0, 1.0)

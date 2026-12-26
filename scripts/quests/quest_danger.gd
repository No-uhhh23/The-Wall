class_name QuestDanger
extends RefCounted
## How dangerous a job is for you as you are now, and how far it is: said in the same words on the board, in the offer
## and on the quest page. The way there counts too, from the nearest open gate, in a straight line.

const ELITE := 2               # a creature with a name of its own fights like one this much stronger
const NEAR := 1                # up to so many levels above you: a fair fight
const HARD := 3                # up to here: hard; beyond it you would only die


## The strongest creatures at a spot, for a hero of that level.
static func at(xz: Vector2, level := -1) -> int:
	return EconomyBalance.mob_level(EconomyBalance.zone_t(xz), level)


## The nearest open gate, the metres from it, and the strongest creatures on the way or at the end of it.
static func way(xz: Vector2, level := -1) -> Dictionary:
	var gate := GateLocks.FIRST_GATE
	for g: StringName in GateLocks.open_list():
		if BeyondTravel.SPAWNS[g].xz.distance_to(xz) < BeyondTravel.SPAWNS[gate].xz.distance_to(xz):
			gate = g
	var from: Vector2 = BeyondTravel.SPAWNS[gate].xz
	var worst := 0
	for i in 13:
		worst = maxi(worst, at(from.lerp(xz, i / 12.0), level))
	return {"gate": gate, "far": from.distance_to(xz), "level": worst}


static func place_of(step: Dictionary) -> Vector2:
	var site: Dictionary = step.get("site", {})
	return BeyondTravel.SPAWNS[site.spawn].xz + site.get("off", Vector2.ZERO) if site.has("spawn") else Vector2.INF


## Of everything still to do beyond the Wall: the most dangerous part. {} when none of it is out there.
static func of(def: Dictionary, from_step := 0, level := -1) -> Dictionary:
	var out := {}
	for i in range(from_step, def.get("steps", []).size()):
		var st: Dictionary = def.steps[i]
		var xz := place_of(st)
		if not xz.is_finite():
			continue
		var w := way(xz, level)
		if st.has("elite") or st.has("last"):
			w.level += ELITE * (int(st.get("n", 1)) if st.has("elite") else 1)      # two of them together count twice
		if out.is_empty() or w.level > out.level:
			out = w
	return out


## "Level 10, far too strong for you"
static func words(d: Dictionary) -> String:
	return "Level %d, %s" % [d.level, {"easy": "easy for you", "fair": "a fair fight for you", "hard": "a hard fight for you", "far": "far too strong for you"}[verdict(d)]]


static func verdict(d: Dictionary) -> String:
	var over := int(d.level) - PlayerData.level
	return "easy" if over < -NEAR else "fair" if over <= NEAR else "hard" if over <= HARD else "far"


## "About 400 m from the gate at Glasswind Steppe"
static func road(d: Dictionary) -> String:
	return "About %d m from the gate at %s" % [maxi(int(round(float(d.far) / 50.0)) * 50, 50), GateLocks.title(d.gate)]

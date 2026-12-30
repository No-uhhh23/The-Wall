class_name EconomyBalance
extends RefCounted
## The numbers that decide how fast a player grows strong and rich: monster
## levels, kill XP, kill gold, how often monster parts drop, boss relics, rival
## purses and the item value scale. Other systems call these instead of
## keeping their own formulas, so a balance pass changes one file.
##
## Tuned (Dec 2026) with tools/economy_sim.py, a progression model that reads
## the real catalogues (dump with tests/economy_test.gd -- --dump). Targets:
##   - level 10 around 4 hours of play, 20 around 9-10, 30 around 20, 40 around 40
##   - a first run beyond the Wall brings home ~80-150 gold; a late one ~400+
##     before gear drops and relics
##   - a full set of shop gear (tier 2) by hour 2, first plot of land around
##     hour 4-5, a manor with its ground floor whole around hour 10-15, tier 3 kit in between
##   - rent is a small, felt fee; land is the bigger goal
## Full write-up: HANDOFF.md "Economy and balance".

# --- Monster levels ---------------------------------------------------------------

## Each region of the land beyond has a level floor and cap; monsters there
## match your level inside that band (+-1). Around the first gate (zone 0) the
## band is 1..12, in the lands farthest from it (zone 1) it is 13..40. North of
## the Hushback Mountains the zone goes on to 2 at the far shore: 26..40.
const ZONE_FLOOR := Vector2i(1, 13)
const NORTH_FLOOR := 26
const ZONE_CAP := Vector2i(12, 40)
## Bosses stand this many levels above what their region would field for you.
const BOSS_ABOVE := 2
## Bosses are never below this level (a boss should feel like one).
const BOSS_MIN := 5
## Night makes monsters this much tougher (MobSpawner already adds bigger packs).
const NIGHT_LEVELS := 1
const MAX_MOB_LEVEL := 42

# --- The first area ---------------------------------------------------------------

## Everyone's first crossing comes out at GateLocks.FIRST_GATE. Within
## START_RADIUS m of it the land is zone 0; from there it hardens steadily and
## reaches zone 1 at FAR_RADIUS m. (It used to be measured from the Wall, which
## put the first gate in a level 8+ band.)
const START_RADIUS := 320.0
const FAR_RADIUS := 2600.0
## From this level on nothing below holds back any more, except close to the first gate:
## there the dangers ease in until OPEN_LEVEL (threat_limit, fair_pack), without elites
## or warbands before ELITE_LEVEL.
const SEASONED_LEVEL := 5
const ELITE_LEVEL := 7
const OPEN_LEVEL := 8
## A green player meets only monsters with at most this much base health:
## THREAT_BASE + THREAT_PER_LEVEL a level + THREAT_PER_M per metre past START_RADIUS.
const THREAT_BASE := 50.0
const THREAT_PER_LEVEL := 25.0
const THREAT_PER_M := 0.12
## What roams the first area while you are green, whatever the biome: id -> weight.
## Mostly things on foot, so any weapon can reach them.
const START_MOBS := {&"shardling": 3.0, &"mossling": 2.0, &"thornkin": 1.5, &"glassmoth": 0.6, &"prism_wisp": 0.5}
const START_PACK_MAX := 2
## The same limit close to the first gate from SEASONED_LEVEL to OPEN_LEVEL (level 5, 6, 7), for
## one monster and for a whole pack together, and how many a pack has at most.
const EASING_THREAT := [150.0, 165.0, 180.0]
const EASING_PACK := 3
## Two of these, or one beside another, beat a hero of their level nearly every time: they come alone until OPEN_LEVEL.
const EASING_ALONE := [&"glassblade_mantis", &"revenant_archer", &"crag_gryphon"]
## The first levels come quickly: kill XP times this, by level (1, 2, 3, 4).
const GREEN_XP := [2.5, 2.0, 1.6, 1.3]

## Growth per monster level (level 1 = the MobCatalog numbers). A level 40
## monster has ~4.1x health and ~3.9x damage; a level 40 player in good gear
## has ~4x the damage and ~5x the staying power of a new one.
const MOB_HP_PER_LEVEL := 0.08
const MOB_DMG_PER_LEVEL := 0.075

# --- Rewards ----------------------------------------------------------------------

## Kill XP = monster max health (after level) x this. Bosses use BOSS_XP and
## the first kill of each boss kind doubles (SkillRuntime).
const KILL_XP := 0.15
const BOSS_XP := 0.13
## Kill gold = level-1 health x KILL_GOLD x (1 + GOLD_PER_LEVEL x (level - 1)),
## +-40 % random. Bosses: BOSS_GOLD x max health. Only for PURSES.
const KILL_GOLD := 0.03
const GOLD_PER_LEVEL := 0.15
const BOSS_GOLD := 0.04
## Who has gold on them (Noah, Dec 30: only people, dragons and whoever carries a
## bag; never a common creature). Everybody else pays in hides and parts.
const PURSES: Array[StringName] = [&"filch", &"mimic", &"sandscale_raider", &"fen_witch", &"false_lamp", &"gale_guard", &"gale_bowman",
	&"revenant", &"revenant_shieldbearer", &"revenant_archer", &"ysolde_gale", &"hollow_king", &"varkhul", &"kharzul", &"sun_scorned",
	&"hrimgar", &"ashmaw", &"aldervane"]
## Monster part drop chances in MobCatalog are multiplied by this (bosses'
## own tables are not). When nothing falls, one of the parts listed at
## SURE_PART or more does after all: no creature worth skinning leaves nothing.
## Extra parts on average: EXTRA_PART_PER_LEVEL x level.
const PART_CHANCE := 0.25
const SURE_PART := 0.35
const EXTRA_PART_PER_LEVEL := 0.03
## Boss relics ("relic_*" in a boss's table): your first kill of that boss
## kind, then every later kill.
const RELIC_FIRST := 0.5
const RELIC_REPEAT := 0.06

## Rival adventurers' purses: RIVAL_GOLD_BASE..x2 plus RIVAL_GOLD_PER_LEVEL a level.
const RIVAL_GOLD_BASE := 8
const RIVAL_GOLD_PER_LEVEL := 3

## Gear tier that suits a monster or player level (1..5).
const TIER_FROM_LEVEL := [0, 8, 16, 25, 34]


# --- Levels -------------------------------------------------------------------------

## Metres from the first gate.
static func start_distance(xz: Vector2) -> float:
	return xz.distance_to(BeyondTravel.SPAWNS[GateLocks.FIRST_GATE].xz)


## 0 around the first gate .. 1 in the old lands farthest from it .. 2 at the
## northern shore.
static func zone_t(xz: Vector2) -> float:
	var t := clampf((start_distance(xz) - START_RADIUS) / (FAR_RADIUS - START_RADIUS), 0.0, 1.0)
	return t + clampf((-xz.y - BeyondWorldGen.HALF) / 3000.0, 0.0, 1.0)


## A player still finding their feet (below SEASONED_LEVEL).
static func is_green(player_level: int = -1) -> bool:
	return (PlayerData.level if player_level < 1 else player_level) < SEASONED_LEVEL


## Green player inside the first area: small packs, no elites, no warbands.
static func is_start_area(xz: Vector2, player_level: int = -1) -> bool:
	return is_green(player_level) and start_distance(xz) < START_RADIUS


## A seasoned player close to the first gate, where the dangers still ease in.
static func is_easing(xz: Vector2, player_level: int = -1) -> bool:
	var lvl := PlayerData.level if player_level < 1 else player_level
	return lvl >= SEASONED_LEVEL and lvl < OPEN_LEVEL and start_distance(xz) < START_RADIUS


## Neither elites nor warbands there for this player yet.
static func is_calm_area(xz: Vector2, player_level: int = -1) -> bool:
	var lvl := PlayerData.level if player_level < 1 else player_level
	return is_start_area(xz, lvl) or is_easing(xz, lvl) and lvl < ELITE_LEVEL


## The most base health a monster at `xz` may have for this player (INF once seasoned).
static func threat_limit(xz: Vector2, player_level: int = -1) -> float:
	var lvl := PlayerData.level if player_level < 1 else player_level
	if is_easing(xz, lvl):
		return EASING_THREAT[lvl - SEASONED_LEVEL]
	if not is_green(lvl):
		return INF
	return THREAT_BASE + THREAT_PER_LEVEL * (lvl - 1) + THREAT_PER_M * maxf(start_distance(xz) - START_RADIUS, 0.0)


## `ids` without the monsters too tough for a green player at `xz`; the
## weakest one if that leaves none.
static func fair_mobs(ids: Array, xz: Vector2, player_level: int = -1) -> Array:
	var limit := threat_limit(xz, player_level)
	if limit == INF or ids.is_empty():
		return ids
	var hp := func(id: StringName) -> float: return float(MobCatalog.MOBS[id].get("health", 50.0))
	var out := ids.filter(func(id: StringName) -> bool: return hp.call(id) <= limit)
	if out.is_empty():
		var weakest: StringName = ids[0]
		for id: StringName in ids:
			if hp.call(id) < hp.call(weakest):
				weakest = id
		out = [weakest]
	return out


## `pack` cut short where the dangers ease in: its monsters together have at most the base
## health one alone may have (at level 5 three shardlings, two wolves or one wyrm). Never empty.
static func fair_pack(pack: Array, xz: Vector2, player_level: int = -1) -> Array:
	var lvl := PlayerData.level if player_level < 1 else player_level
	if not is_easing(xz, lvl):
		return pack
	var left := threat_limit(xz, lvl)
	var out: Array = []
	for id: StringName in pack:
		left -= float(MobCatalog.MOBS[id].get("health", 50.0))
		if (left < 0.0 or out.size() >= EASING_PACK or id in EASING_ALONE) and not out.is_empty():
			break
		out.append(id)
	return out


## Extra levels a guarded place adds: `plus` for a seasoned player, at most 1
## for a green one, none in the first area.
static func guard_levels(xz: Vector2, plus: int, player_level: int = -1) -> int:
	if is_start_area(xz, player_level):
		return 0
	return mini(plus, 1) if is_green(player_level) else plus


## Kill XP multiplier for the first levels.
static func green_xp(player_level: int = -1) -> float:
	var lvl := PlayerData.level if player_level < 1 else player_level
	return float(GREEN_XP[lvl - 1]) if lvl <= GREEN_XP.size() else 1.0


static func zone_floor(t: float) -> int:
	if t > 1.0:
		return int(round(lerpf(ZONE_FLOOR.y, NORTH_FLOOR, minf(t - 1.0, 1.0))))
	return int(round(lerpf(ZONE_FLOOR.x, ZONE_FLOOR.y, clampf(t, 0.0, 1.0))))


static func zone_cap(t: float) -> int:
	return int(round(lerpf(ZONE_CAP.x, ZONE_CAP.y, clampf(t, 0.0, 1.0))))


## Level for a regular monster in zone `t`, for a player of `player_level`.
## `jitter` is -1, 0 or 1 (pass the spawner's seeded roll).
static func mob_level(t: float, player_level: int = -1, jitter: int = 0) -> int:
	if player_level < 1:
		player_level = PlayerData.level
	return clampi(player_level + jitter, zone_floor(t), zone_cap(t))


## Level for a boss whose lair is in zone `t`.
static func boss_level(t: float, player_level: int = -1) -> int:
	return clampi(mob_level(t, player_level) + BOSS_ABOVE, BOSS_MIN, MAX_MOB_LEVEL)


static func mob_hp_mult(level: int) -> float:
	return 1.0 + MOB_HP_PER_LEVEL * maxf(level - 1, 0)


static func mob_dmg_mult(level: int) -> float:
	return 1.0 + MOB_DMG_PER_LEVEL * maxf(level - 1, 0)


static func gear_tier_for_level(level: int) -> int:
	var tier := 1
	for i in TIER_FROM_LEVEL.size():
		if level >= int(TIER_FROM_LEVEL[i]):
			tier = i + 1
	return clampi(tier, 1, 5)


# --- Rewards ------------------------------------------------------------------------

## XP for killing a monster with `max_hp` health (already scaled by level).
## The first-kill double for bosses is applied by SkillRuntime.
static func kill_xp(max_hp: float, boss: bool) -> int:
	return maxi(int(round(max_hp * (BOSS_XP if boss else KILL_XP))), 1)


static func has_purse(mob_id: StringName) -> bool:
	return mob_id in PURSES


## Gold a dead monster drops in its pack: none, unless it is one to carry any.
static func kill_gold(mob: Node, rng_roll: float = -1.0) -> int:
	if mob is Mob and not has_purse((mob as Mob).mob_id):
		return 0
	if rng_roll < 0.0:
		rng_roll = randf()
	var roll := lerpf(0.6, 1.4, rng_roll)
	var max_hp := float(mob.get("max_health")) if mob and mob.get("max_health") != null else 50.0
	if mob and bool(mob.get("is_boss")):
		return int(round(max_hp * BOSS_GOLD * roll))
	var level := int(mob.get("level")) if mob and mob.get("level") != null else 1
	var base_hp := max_hp / mob_hp_mult(level)
	return int(round(base_hp * KILL_GOLD * (1.0 + GOLD_PER_LEVEL * (level - 1)) * roll))


## Chance that `mob` drops `item_id` given the catalogue chance `p`.
static func loot_chance(mob: Node, item_id: String, p: float) -> float:
	if mob == null or not bool(mob.get("is_boss")):
		return p * PART_CHANCE
	if item_id.begins_with("relic_"):
		return RELIC_FIRST if bool(mob.get_meta("first_kill", false)) else RELIC_REPEAT
	return p


## The part an ordinary monster leaves when its table gave nothing, or "".
static func sure_part(loot: Array, roll: float) -> String:
	var sure := loot.filter(func(e: Array) -> bool: return float(e[1]) >= SURE_PART)
	var x := roll * _weight(sure)
	for e: Array in sure:
		x -= float(e[1])
		if x <= 0.0:
			return String(e[0])
	return ""


static func _weight(parts: Array) -> float:
	return parts.reduce(func(sum: float, e: Array) -> float: return sum + float(e[1]), 0.0)


## [[item id, chance a kill]] of an ordinary monster's own table, as it really falls.
static func part_chances(loot: Array) -> Array:
	var none := 1.0
	for e: Array in loot:
		none *= 1.0 - float(e[1]) * PART_CHANCE
	var all := _weight(loot.filter(func(e: Array) -> bool: return float(e[1]) >= SURE_PART))
	return loot.map(func(e: Array) -> Array:
		var p := float(e[1])
		return [String(e[0]), p * PART_CHANCE + (none * p / all if p >= SURE_PART else 0.0)])


## How many of a part fall at once.
static func part_count(level: int, roll: float) -> int:
	return 1 + int(EXTRA_PART_PER_LEVEL * level + roll)


## Combat calls this when a boss dies, before XP is given (which records the
## kill): marks the mob so its loot roll knows it's your first of its kind.
static func mark_first_kill(mob: Node) -> void:
	if mob == null or not bool(mob.get("is_boss")):
		return
	var kind := str(mob.get("mob_id")) if mob.get("mob_id") != null else str(mob.name)
	mob.set_meta("first_kill", not PlayerData.bosses_slain.has(kind))


## How strong a rival adventurer is against the bare numbers of their class and kind of weapon: [level, health, blow].
## Set by fights of a bot in gear of the level against them (tools: rivals.gd), even at every level.
const RIVAL_STRENGTH := [[1, 0.8, 0.41], [5, 0.84, 0.43], [12, 1.16, 0.6], [20, 1.38, 0.69], [30, 1.83, 0.82], [40, 2.16, 0.95]]
const RIVAL_LEVELS := 2        # as far from yours as they come


static func rival_level(player_level: int = -1, first := false) -> int:
	var lv := PlayerData.level if player_level < 1 else player_level
	return clampi(lv - 1 if first else lv + randi_range(-RIVAL_LEVELS, RIVAL_LEVELS), 1, MAX_MOB_LEVEL)


## x: health, y: blow.
static func rival_strength(level: int) -> Vector2:
	var low: Array = RIVAL_STRENGTH[0]
	for high: Array in RIVAL_STRENGTH:
		if level <= high[0]:
			var k := inverse_lerp(low[0], high[0], level) if high[0] > low[0] else 1.0
			return Vector2(lerpf(low[1], high[1], k), lerpf(low[2], high[2], k))
		low = high
	return Vector2(low[1], low[2])


## People who cross with you, or who you meet out there, keep up with you some way: rivals and monsters do, too.
## x: added health, y: what their blow is worth.
static func regular_strength(own_level: int, player_level: int = -1) -> Vector2:
	var lv := PlayerData.level if player_level < 1 else player_level
	return Vector2(4.0 * maxi(own_level, lv - 8), 1.0 + 0.045 * maxi(lv - 8, 0))


## A piece of gear in a rival's pack is the rarer the dearer it is: a pack stays about the same share of a trip's
## loot (25 to 30 %) at every level.
static func rival_gear_chance(level: int, value: int) -> float:
	return minf((4.0 + 0.9 * level) / (0.35 * maxf(value, 1.0)), 1.0)


static func rival_gold(player_level: int = -1) -> int:
	if player_level < 1:
		player_level = PlayerData.level
	return randi_range(RIVAL_GOLD_BASE, RIVAL_GOLD_BASE * 2) + RIVAL_GOLD_PER_LEVEL * player_level

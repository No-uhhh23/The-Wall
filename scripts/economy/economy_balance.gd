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
##     hour 4-5, a finished storehouse around hour 8-12, tier 3 kit in between
##   - rent is a small, felt fee; land is the bigger goal
## Full write-up: HANDOFF.md "Economy and balance".

# --- Monster levels ---------------------------------------------------------------

## Each region of the land beyond has a level floor and cap; monsters there
## match your level inside that band (+-1). Near the Wall (zone 0) the band is
## 1..12, at the far north edge (zone 1) it is 13..40.
const ZONE_FLOOR := Vector2i(1, 13)
const ZONE_CAP := Vector2i(12, 40)
## Bosses stand this many levels above what their region would field for you.
const BOSS_ABOVE := 2
## Bosses are never below this level (a boss should feel like one).
const BOSS_MIN := 5
## Night makes monsters this much tougher (MobSpawner already adds bigger packs).
const NIGHT_LEVELS := 1
const MAX_MOB_LEVEL := 42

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
## +-40 % random. Bosses: BOSS_GOLD x max health.
const KILL_GOLD := 0.03
const GOLD_PER_LEVEL := 0.15
const BOSS_GOLD := 0.04
## Monster part drop chances in MobCatalog are multiplied by this (bosses'
## own tables are not). Extra second part: EXTRA_PART_BASE + EXTRA_PART_PER_LEVEL
## x level, at most EXTRA_PART_MAX.
const PART_CHANCE := 0.35
const EXTRA_PART_BASE := 0.1
const EXTRA_PART_PER_LEVEL := 0.01
const EXTRA_PART_MAX := 0.5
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

## 0 next to the Wall (south, +Z) .. 1 at the far north edge.
static func zone_t(xz: Vector2) -> float:
	var half := BeyondWorldGen.HALF
	return clampf((half - xz.y) / (half * 2.0), 0.0, 1.0)


static func zone_floor(t: float) -> int:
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


## Gold a dead monster drops in its pack.
static func kill_gold(mob: Node, rng_roll: float = -1.0) -> int:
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


static func extra_part_chance(level: int) -> float:
	return minf(EXTRA_PART_BASE + EXTRA_PART_PER_LEVEL * level, EXTRA_PART_MAX)


## Combat calls this when a boss dies, before XP is given (which records the
## kill): marks the mob so its loot roll knows it's your first of its kind.
static func mark_first_kill(mob: Node) -> void:
	if mob == null or not bool(mob.get("is_boss")):
		return
	var kind := str(mob.get("mob_id")) if mob.get("mob_id") != null else str(mob.name)
	mob.set_meta("first_kill", not PlayerData.bosses_slain.has(kind))


static func rival_gold(player_level: int = -1) -> int:
	if player_level < 1:
		player_level = PlayerData.level
	return randi_range(RIVAL_GOLD_BASE, RIVAL_GOLD_BASE * 2) + RIVAL_GOLD_PER_LEVEL * player_level

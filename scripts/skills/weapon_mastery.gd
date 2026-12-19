extends RefCounted
## Weapon mastery: you get better at what you actually swing. Every blow that
## lands on something that fights back earns a little mastery with that family
## of weapon (heavier for heavy blows, criticals and kills). Ten ranks; each
## one hits a little harder, and ranks 3, 6 and 10 teach a technique.
##
## Costs no skill points and is never unlearned. Counted in
## PlayerData.mastery {family: points}. SkillRuntime adds mods_for() of the
## weapon in your hand to the skill totals and calls gain() on hits.
## Preload it: const WeaponMastery := preload("res://scripts/skills/weapon_mastery.gd")

const MAX_RANK := 10
const PER_RANK := 0.015
## Points to go from rank r to r + 1: about 400 kills for all ten.
const NEED := [20, 35, 55, 80, 110, 150, 195, 245, 300, 360]
const PERK_RANKS := [3, 6, 10]

## family: {name, perks: [[name, text, mods] x 3]}
const FAMILIES := {
	"sword": {"name": "Swords", "perks": [
		["Measure", "After a parry, your next blow deals 25% more.", {"riposte_pct": 0.25}],
		["Flow", "Each hit in a row adds 3% damage, up to five.", {"momentum": 0.03}],
		["Dancer's Cut", "The first blow after a dodge deals 50% more.", {"dodge_strike_pct": 0.5}]]},
	"dagger": {"name": "Daggers", "perks": [
		["Soft Places", "Hits from behind deal 20% more.", {"backstab_pct": 0.2}],
		["Light Hands", "Every hit gives back 2 stamina.", {"hit_stamina": 2.0}],
		["Thousand Cuts", "+12% critical chance, and heavy blows bleed.", {"crit_chance": 0.12, "bleed_heavy": 0.3}]]},
	"axe": {"name": "Axes", "perks": [
		["Notch", "Heavy blows open a bleeding wound.", {"bleed_heavy": 0.25}],
		["Felling Stroke", "Enemies under 30% health take 20% more.", {"execute_pct": 0.2}],
		["Timber", "Each kill heals 4% of your health.", {"kill_heal": 0.04}]]},
	"greatsword": {"name": "Greatswords", "perks": [
		["Full Arc", "Heavy blows deal 12% more.", {"dmg_heavy_pct": 0.12}],
		["Wake", "Heavy blows tear at everything near the target for 20%.", {"shockwave": 0.2}],
		["Sunder", "Heavy blows ignore 40% of armour.", {"armor_pierce_heavy": 0.4}]]},
	"hammer": {"name": "Hammers & Maces", "perks": [
		["Ring the Bell", "Blows break poise 25% faster.", {"poise_dmg_pct": 0.25}],
		["While They Reel", "Staggered enemies take 20% more.", {"stagger_pct": 0.2}],
		["Earthshaker", "Heavy blows shake everything near the target for 35%.", {"shockwave": 0.35}]]},
	"spear": {"name": "Spears", "perks": [
		["First Blood", "Unhurt enemies take 25% more.", {"first_blood_pct": 0.25}],
		["Keep Away", "You take 6% less from blows up close.", {"melee_taken_pct": -0.06}],
		["Heartseeker", "Heavy blows are 25% more likely to be critical.", {"heavy_crit_chance": 0.25}]]},
	"fists": {"name": "Fists", "perks": [
		["Rhythm", "Each hit in a row adds 5% damage, up to five.", {"momentum": 0.05}],
		["Second Breath", "Every hit gives back 4 stamina.", {"hit_stamina": 4.0}],
		["Iron Palm", "Blows break poise 60% faster.", {"poise_dmg_pct": 0.6}]]},
	"bow": {"name": "Bows & Crossbows", "perks": [
		["Unseen Arrow", "Unhurt enemies take 25% more.", {"first_blood_pct": 0.25}],
		["Long Shot", "Enemies more than 16 m away take 20% more.", {"far_pct": 0.2}],
		["Through the Gap", "+10% critical chance, and criticals deal 30% more.", {"crit_chance": 0.1, "crit_mult": 0.3}]]},
	"staff": {"name": "Staves", "perks": [
		["Kindled Will", "Each kill gives back 8 mana.", {"mana_on_kill": 8.0}],
		["Leaping Spell", "Spells leap to another enemy close by for 25%.", {"chain": 0.25}],
		["Unbroken Word", "Unhurt for 8 seconds, your spells deal 25% more.", {"unhurt_magic_pct": 0.25}]]},
	"wand": {"name": "Wands", "perks": [
		["Quick Flick", "+8% critical chance.", {"crit_chance": 0.08}],
		["Sip", "Every hit gives back 2 mana.", {"mana_on_hit": 2.0}],
		["Cold Fingers", "One spell in three slows its target.", {"spell_slow": 0.34}]]},
}


static func family_of(kind: String) -> String:
	match kind:
		"mace": return "hammer"
		"crossbow": return "bow"
	return kind if FAMILIES.has(kind) else ""


static func points(family: String) -> int:
	return int(PlayerData.mastery.get(family, 0))


## [rank, points into this rank, points this rank needs (0 at the top)]
static func progress(family: String) -> Array:
	var left := points(family)
	for r in MAX_RANK:
		if left < int(NEED[r]):
			return [r, left, int(NEED[r])]
		left -= int(NEED[r])
	return [MAX_RANK, 0, 0]


static func rank(family: String) -> int:
	return int(progress(family)[0])


## Everything your practice with this kind of weapon gives, as skill mods.
static func mods_for(kind: String) -> Dictionary:
	var f := family_of(kind)
	if f == "":
		return {}
	var r := rank(f)
	var out := {"dmg_weapon_pct": PER_RANK * r}
	for i in PERK_RANKS.size():
		if r >= int(PERK_RANKS[i]):
			var mods: Dictionary = FAMILIES[f].perks[i][2]
			for k: String in mods:
				out[k] = float(out.get(k, 0.0)) + float(mods[k])
	return out


## A blow landed. Returns the new rank if it went up, else 0.
static func gain(kind: String, amount: int) -> int:
	var f := family_of(kind)
	if f == "" or amount <= 0:
		return 0
	var before := rank(f)
	if before >= MAX_RANK:
		return 0
	PlayerData.mastery[f] = points(f) + amount
	var after := rank(f)
	return after if after > before else 0


## What to say when a rank is reached: [title, line].
static func news(kind: String, r: int) -> Array:
	var f: Dictionary = FAMILIES[family_of(kind)]
	var i := PERK_RANKS.find(r)
	if i >= 0:
		return ["%s: %s" % [f.name, f.perks[i][0]], f.perks[i][1]]
	return ["%s mastery %d" % [f.name, r], "Your hands remember. +%s%% damage." % String.num(PER_RANK * 100.0 * r, 1)]

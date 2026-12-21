class_name WeaponBalance
extends RefCounted
## How strong a weapon really is, from its numbers and its move set timings.
## Used by tests/weapons_test.gd to keep the catalogue honest (every class
## has a top pick; tiers climb steadily), and handy for shops or tooltips.
##
##   WeaponBalance.rating(id) -> {dps, burst, per_bar, reach, power, ...}
##
## power is one number on a common scale: light-combo damage per second,
## adjusted for crits, reach, how long a stamina (or mana) bar lasts, and
## the weapon's effects. Ranged weapons get a safety bonus for fighting
## from a distance, shields are rated on blocking instead.

const STAMINA := 100.0
const MANA := 100.0
const MANA_REGEN := 10.0


static func rating(id: StringName) -> Dictionary:
	var wd: WeaponData = ItemCatalog.weapon_data(id)
	if wd == null:
		return {}
	return rate(wd)


static func rate(wd: WeaponData) -> Dictionary:
	var spd := maxf(wd.attack_speed, 0.2)
	var crit_mult := 1.0 + wd.crit_chance * 0.6
	var fx := _effects_mult(wd.effects)
	var out := {"kind": wd.kind}
	match wd.kind:
		"shield":
			out.dps = 0.0
			out.power = wd.block_reduction * 40.0
			return out
		"bow":
			var cycle := wd.bow_draw_time / spd + 0.39 / spd
			out.dps = wd.damage / cycle
			out.burst = wd.damage
			out.per_bar = STAMINA / maxf(wd.stamina_cost, 1.0) * wd.damage
			out.power = out.dps * crit_mult * 1.12 * fx * _ranged_bonus(wd)
		"crossbow":
			var cycle2 := 0.32 / spd + wd.reload_time / spd
			out.dps = wd.damage / cycle2
			out.burst = wd.damage
			out.per_bar = STAMINA / maxf(wd.stamina_cost, 1.0) * wd.damage
			out.power = out.dps * crit_mult * fx * _ranged_bonus(wd)
		"staff", "wand":
			var mv := CombatMoves.cast(wd, false)
			var cycle3: float = (float(mv.windup) + float(mv.active) + float(mv.hold) + float(mv.recover) * 0.3) / spd
			var cost: float = wd.mana_cost * float(mv.get("mana", 1.0))
			var dmg: float = wd.damage * float(mv.mult)
			var raw := dmg / cycle3
			# Long fights are limited by mana: blend burst with the sustainable rate.
			var sustain := MANA_REGEN / maxf(cost, 1.0) * dmg
			var casts := MANA / maxf(cost, 1.0)
			out.dps = raw
			out.burst = dmg
			out.per_bar = casts * dmg
			# (Combat playtest, Dec 21: boss fights run 60-150 s, so a staff spends
			# most of them waiting on mana; the burst share is capped lower.)
			var eff := lerpf(sustain, raw, clampf(casts / 20.0, 0.25, 0.6))
			# Nova hits everything around; lances pierce harder.
			var aoe := 1.25 if wd.spell == "nova" else (1.1 if wd.spell == "lance" else 1.0)
			out.power = eff * crit_mult * fx * aoe * _ranged_bonus(wd) * 1.15
		_:
			# Players mix light combos and heavies: 70 / 30.
			var combo := CombatMoves.light_combo(wd.kind)
			var t := 0.0
			var d := 0.0
			for m: Dictionary in combo:
				t += (float(m.windup) + float(m.active) + float(m.hold) + float(m.recover) * 0.15) / spd
				d += wd.damage * float(m.mult)
			var light_dps := d / t
			var hv := CombatMoves.heavy(wd.kind)
			var heavy_t: float = (float(hv.windup) + float(hv.active) + float(hv.hold) + float(hv.recover) * 0.5) / spd
			var heavy_dps: float = wd.damage * float(hv.mult) * (1.12 if hv.has("shockwave") else 1.0) / heavy_t
			var dps := light_dps * 0.7 + heavy_dps * 0.3
			var hits := STAMINA / maxf(wd.stamina_cost * (0.7 + 0.3 * float(hv.stamina)), 1.0)
			out.dps = dps
			out.burst = wd.damage * float(hv.mult)
			out.per_bar = hits * d / combo.size()
			out.reach = wd.reach
			var reach_f := pow(maxf(wd.reach, 0.5) / 1.4, 0.35)
			var bar_f := pow(clampf(hits / 8.0, 0.4, 1.6), 0.35)
			# Stagger power matters: it interrupts the other side.
			var poise_f := 1.0 + clampf(wd.poise / 60.0, 0.0, 0.25)
			out.power = dps * crit_mult * reach_f * bar_f * poise_f * fx
	out.power = snappedf(float(out.power), 0.1)
	out.dps = snappedf(float(out.dps), 0.1)
	return out


static func _effects_mult(fx: Dictionary) -> float:
	var m := 1.0
	m += float(fx.get("bleed", 0.0)) * 0.8
	m += float(fx.get("burn", 0.0)) * 0.8
	m += float(fx.get("lifesteal", 0.0)) * 1.2
	m += float(fx.get("armor_pierce", 0.0)) * 0.35
	m += (float(fx.get("guard_break", 1.0)) - 1.0) * 0.15
	m += float(fx.get("chill", 0.0)) * 0.04
	return m


static func _ranged_bonus(wd: WeaponData) -> float:
	# Hitting from range is worth a lot; slow projectiles are easier to dodge.
	return 1.35 * clampf(0.85 + wd.bolt_speed / 400.0, 0.85, 1.1)


## Weapon families as a player thinks of them (what "every class" means).
static func family(item: Dictionary) -> String:
	match String(item.get("weapon_type", "")):
		"dagger":
			return "daggers"
		"shortsword", "longsword":
			return "swords"
		"saber", "rapier", "falchion":
			return "curved and duelling blades"
		"greatsword", "greatblade":
			return "greatswords"
		"axe":
			return "axes"
		"greataxe":
			return "greataxes"
		"hammer":
			return "hammers"
		"maul":
			return "mauls"
		"mace":
			return "maces"
		"spear":
			return "spears"
		"halberd":
			return "polearms"
		"staff":
			return "staves"
		"wand":
			return "wands"
		"bow":
			return "bows"
		"crossbow":
			return "crossbows"
		"shield":
			return "shields"
	return "other"

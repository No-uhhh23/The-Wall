class_name CombatMoves
extends RefCounted
## Move sets and the held poses they strike. Data only.
##
## Every attack has four beats (Expedition 33 rhythm, see art/STYLE_GUIDE.md):
##   windup (anticipation, QUAD in) -> strike (EXPO out, hits land at its
##   start) -> hold (the picture people remember) -> recover (soft, SINE).
## Times are seconds at attack_speed 1. `arc` is the swing's cone in degrees,
## `reach` is added to the weapon's reach. `roll` turns the slash trail
## around the facing axis: 0 sweeps left to right, 180 right to left,
## -90 top to bottom, 90 bottom to top. `lunge` is forward speed during the strike.
##
## Poses are bone -> Euler (YXZ) on the CharacterLook rig. Arms hang along -Y;
## +X swings an arm forward/up, +Z lifts the right arm out (left arm: -Z),
## +Y turns a limb toward the body's left. Weapons sit in the hand with the
## blade along the hand's -Z, so a forearm held horizontal points the blade up.
## "drop" lowers the hips (metres).

const LIGHT := "light"
const HEAVY := "heavy"

# --- poses ------------------------------------------------------------------
# The pose shapes live in res://scripts/characters/anim/pose_library.gd
# (PoseLibrary, owned by the animation work). Names used below keep working.

const Swings := preload("res://scripts/characters/anim/swings.gd")
const STANCE := PoseLibrary.STANCE
const LUNGE := PoseLibrary.LUNGE


static func pose(name: String, legs: Dictionary = {}) -> Dictionary:
	return PoseLibrary.pose(name, legs)


# --- move sets --------------------------------------------------------------

static func _m(wind: String, strike: String, windup: float, active: float, hold: float, recover: float,
		mult: float, arc: float, roll: float, opts: Dictionary = {}) -> Dictionary:
	var m := {
		"wind": wind, "strike": strike, "windup": windup, "active": active, "hold": hold,
		"recover": recover, "mult": mult, "arc": arc, "roll": roll, "reach": 0.0,
		"lunge": 2.5, "stamina": 1.0, "poise": 1.0, "legs": STANCE, "heavy": false,
	}
	m.merge(opts, true)
	return m


## A blow that is a path through space (Swings). `cut` is how long the weapon
## travels; it lands `contact` seconds in, and the picture is held until
## windup + active + hold are over.
static func _s(swing: String, windup: float, cut: float, hold: float, recover: float, mult: float, arc: float, opts: Dictionary = {}) -> Dictionary:
	var c := cut * Swings.contact(swing)
	var m := _m(swing, swing, windup, c + 0.01, hold + cut - c - 0.01, recover, mult, arc, Swings.roll_of(swing), opts)
	m["swing"] = swing
	m["cut"] = cut
	m["contact"] = c
	return m


static func light_combo(kind: String) -> Array:
	match kind:
		"fists":
			return [
				_s("jab_left", 0.05, 0.09, 0.05, 0.16, 1.0, 50, {"lunge": 1.5}),
				_s("cross_right", 0.07, 0.1, 0.06, 0.18, 1.05, 50, {"lunge": 2.0}),
				_s("hook_left", 0.08, 0.13, 0.06, 0.2, 1.1, 90, {"lunge": 1.0}),
				_s("uppercut", 0.1, 0.14, 0.1, 0.26, 1.45, 60, {"poise": 1.6}),
			]
		"dagger":
			return [
				_s("stab", 0.05, 0.1, 0.04, 0.16, 1.0, 45, {"lunge": 3.0}),
				_s("down_left", 0.06, 0.12, 0.04, 0.16, 1.0, 110),
				_s("up_right", 0.05, 0.12, 0.05, 0.18, 1.0, 110),
				_s("lunge_stab", 0.08, 0.12, 0.08, 0.22, 1.35, 45, {"lunge": 4.0}),
			]
		"greatsword", "axe":
			return [
				_s("great_down_left", 0.18, 0.2, 0.08, 0.34, 1.0, 150, {"lunge": 2.0}),
				_s("great_right", 0.16, 0.2, 0.08, 0.34, 1.05, 150, {"lunge": 2.0}),
				_s("great_spin", 0.17, 0.36, 0.1, 0.4, 1.4, 300, {"lunge": 1.2, "poise": 1.5}),
			]
		"hammer":
			return [
				_s("great_chop", 0.26, 0.2, 0.14, 0.42, 1.0, 70, {"lunge": 1.5, "poise": 1.3}),
				_s("great_up", 0.2, 0.22, 0.1, 0.36, 1.0, 80, {"lunge": 1.5}),
				_s("great_flat_left", 0.22, 0.22, 0.12, 0.4, 1.15, 160, {"lunge": 1.5}),
			]
		"mace":
			return [
				_s("down_left", 0.12, 0.17, 0.06, 0.28, 1.0, 90, {"lunge": 2.5}),
				_s("flat_right", 0.12, 0.17, 0.06, 0.28, 1.0, 130),
				_s("chop", 0.18, 0.17, 0.12, 0.34, 1.3, 70, {"poise": 1.5}),
			]
		"spear":
			return [
				_s("pole_stab", 0.09, 0.12, 0.07, 0.24, 1.0, 30, {"lunge": 4.0, "reach": 0.3}),
				_s("pole_stab_high", 0.09, 0.12, 0.07, 0.24, 1.0, 30, {"lunge": 4.0, "reach": 0.3}),
				_s("pole_sweep", 0.14, 0.19, 0.08, 0.3, 1.15, 170, {"lunge": 1.5, "poise": 1.4}),
			]
		"staff":
			# Staff melee is a bonk; spells come from the cast moves.
			return [
				_s("pole_sweep", 0.12, 0.16, 0.04, 0.26, 0.6, 120),
				_s("pole_back", 0.12, 0.16, 0.04, 0.26, 0.6, 120),
			]
		"wand", "crossbow", "bow", "shield":
			return [_m("guard_fists", "jab_l", 0.06, 0.05, 0.08, 0.2, 0.5, 50, 200, {"lunge": 1.5})]
		_:  # sword and anything unknown
			return [
				_s("down_left", 0.08, 0.15, 0.06, 0.24, 1.0, 130),
				_s("up_right", 0.07, 0.15, 0.06, 0.24, 1.0, 130),
				_s("flat_left", 0.09, 0.16, 0.05, 0.24, 1.05, 160),
				_s("chop", 0.12, 0.16, 0.12, 0.32, 1.35, 70, {"lunge": 3.5, "poise": 1.4}),
			]


static func heavy(kind: String) -> Dictionary:
	var h := {}
	match kind:
		"fists":
			h = _s("leap_uppercut", 0.24, 0.16, 0.18, 0.36, 2.0, 60, {"poise": 2.5})
		"dagger":
			h = _s("lunge_stab", 0.22, 0.12, 0.14, 0.32, 2.2, 40, {"lunge": 9.0})
		"hammer":
			h = _s("great_leap", 0.48, 0.2, 0.26, 0.5, 2.0, 360, {"lunge": 0.5, "poise": 2.5, "shockwave": 3.2})
		"greatsword", "axe":
			h = _s("great_leap", 0.4, 0.2, 0.22, 0.46, 2.0, 80, {"lunge": 3.0, "poise": 2.3})
		"mace":
			h = _s("leap_chop", 0.32, 0.18, 0.2, 0.4, 1.9, 80, {"poise": 2.4, "shockwave": 2.2})
		"spear":
			h = _s("pole_charge", 0.3, 0.13, 0.18, 0.38, 2.0, 30, {"lunge": 10.0, "reach": 0.8})
		_:
			h = _s("leap_chop", 0.28, 0.18, 0.18, 0.4, 1.9, 80, {"lunge": 5.0, "poise": 2.0})
	h.heavy = true
	h.stamina = 1.8
	return h


## Spells: light = the weapon's spell, heavy = the bigger one.
static func cast(weapon: WeaponData, heavy_: bool) -> Dictionary:
	var spell := weapon.spell
	if heavy_:
		spell = "nova" if weapon.kind == "staff" else "lance"
	# A staff whose own spell is the nova or lance casts it as its everyday
	# spell: cheaper and a touch quicker than the same spell as a heavy.
	var signature := not heavy_ and spell != "bolt"
	match spell:
		"nova":
			return _m("nova_wind", "nova_strike", 0.3 if signature else 0.38, 0.08, 0.26 if signature else 0.3, 0.36 if signature else 0.42,
					1.6, 360, 0, {"spell": "nova", "mana": 1.35 if signature else 2.2, "lunge": 0.0, "radius": 5.0})
		"lance":
			return _m("cast_wind", "cast_strike", 0.24 if signature else 0.3, 0.06, 0.18 if signature else 0.2, 0.26 if signature else 0.3,
					1.8, 0, 0, {"spell": "lance", "mana": 1.25 if signature else 1.8, "lunge": 0.0, "speed": 2.0})
		_:
			return _m("cast_wind", "cast_strike", 0.12, 0.05, 0.12, 0.22, 1.0, 0, 0, {"spell": "bolt", "mana": 1.0, "lunge": 0.0, "speed": 1.0})


static func guard_pose(weapon: WeaponData) -> String:
	if weapon == null:
		return "guard_fists"
	match weapon.kind:
		"fists":
			return "guard_fists"
		"crossbow":
			return "guard_xbow"
		"bow":
			return "guard_staff"
		"staff", "wand":
			return "guard_staff"
	return "guard_2h" if weapon.two_handed else "guard"

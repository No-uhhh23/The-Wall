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


static func light_combo(kind: String) -> Array:
	match kind:
		"fists":
			return [
				_m("guard_fists", "jab_l", 0.06, 0.05, 0.08, 0.16, 1.0, 50, 200, {"lunge": 1.5}),
				_m("thrust_wind", "thrust_strike", 0.08, 0.05, 0.1, 0.2, 1.1, 50, 160, {"lunge": 2.0}),
				_m("thrust_wind", "uppercut", 0.1, 0.06, 0.16, 0.26, 1.4, 60, 90, {"poise": 1.6}),
			]
		"dagger":
			return [
				_m("thrust_wind", "thrust_strike", 0.06, 0.05, 0.08, 0.16, 1.0, 45, 170, {"lunge": 3.0}),
				_m("sweep_wind", "sweep_strike", 0.07, 0.05, 0.1, 0.18, 1.0, 110, 180),
				_m("thrust_wind", "thrust_strike", 0.08, 0.05, 0.14, 0.22, 1.3, 45, 170, {"lunge": 4.0, "legs": LUNGE}),
			]
		"greatsword", "axe":
			return [
				_m("sweep_wind", "sweep_strike", 0.2, 0.08, 0.16, 0.34, 1.0, 150, 200, {"lunge": 2.0}),
				_m("back_wind", "back_strike", 0.18, 0.08, 0.16, 0.34, 1.05, 150, 20, {"lunge": 2.0}),
				_m("over_wind", "over_strike", 0.24, 0.08, 0.22, 0.4, 1.35, 70, -80, {"lunge": 3.0, "poise": 1.5, "legs": LUNGE}),
			]
		"hammer":
			return [
				_m("slam_wind", "slam_strike", 0.28, 0.08, 0.22, 0.42, 1.0, 70, -90, {"lunge": 1.5, "poise": 1.3, "legs": LUNGE}),
				_m("sweep_wind", "sweep_strike", 0.24, 0.09, 0.2, 0.4, 1.1, 160, 190, {"lunge": 1.5}),
			]
		"mace":
			return [
				_m("over_wind", "over_strike", 0.14, 0.06, 0.14, 0.28, 1.0, 70, -85, {"lunge": 2.5}),
				_m("sweep_wind", "sweep_strike", 0.14, 0.06, 0.14, 0.28, 1.0, 130, 190),
				_m("slam_wind", "slam_strike", 0.2, 0.07, 0.2, 0.34, 1.3, 70, -90, {"poise": 1.5, "legs": LUNGE}),
			]
		"spear":
			return [
				_m("thrust_wind", "thrust_strike", 0.1, 0.06, 0.12, 0.24, 1.0, 30, 170, {"lunge": 4.0, "reach": 0.3, "legs": LUNGE}),
				_m("thrust_wind", "thrust_strike", 0.1, 0.06, 0.12, 0.24, 1.0, 30, 170, {"lunge": 4.0, "reach": 0.3, "legs": LUNGE}),
				_m("sweep_wind", "sweep_strike", 0.16, 0.07, 0.18, 0.32, 1.2, 170, 190, {"lunge": 1.5, "poise": 1.4}),
			]
		"staff":
			# Staff melee is a bonk; spells come from the cast moves.
			return [_m("sweep_wind", "sweep_strike", 0.14, 0.06, 0.12, 0.26, 0.6, 120, 190)]
		"wand", "crossbow", "bow", "shield":
			return [_m("guard_fists", "jab_l", 0.06, 0.05, 0.08, 0.2, 0.5, 50, 200, {"lunge": 1.5})]
		_:  # sword and anything unknown
			return [
				_m("sweep_wind", "sweep_strike", 0.1, 0.06, 0.13, 0.24, 1.0, 130, 195),
				_m("back_wind", "back_strike", 0.09, 0.06, 0.13, 0.24, 1.0, 130, 15),
				_m("over_wind", "over_strike", 0.13, 0.06, 0.2, 0.32, 1.3, 70, -85, {"lunge": 3.5, "poise": 1.4, "legs": LUNGE}),
			]


static func heavy(kind: String) -> Dictionary:
	var h := {}
	match kind:
		"fists":
			h = _m("thrust_wind", "uppercut", 0.24, 0.07, 0.24, 0.36, 2.0, 60, 90, {"poise": 2.5})
		"dagger":
			h = _m("thrust_wind", "thrust_strike", 0.22, 0.06, 0.2, 0.32, 2.2, 40, 170, {"lunge": 9.0, "legs": LUNGE})
		"hammer":
			h = _m("slam_wind", "slam_strike", 0.5, 0.1, 0.32, 0.5, 2.0, 360, -90, {"lunge": 0.5, "poise": 2.5, "shockwave": 3.2, "legs": LUNGE})
		"greatsword", "axe":
			h = _m("slam_wind", "slam_strike", 0.42, 0.09, 0.3, 0.46, 2.0, 80, -90, {"lunge": 3.0, "poise": 2.3, "legs": LUNGE})
		"mace":
			h = _m("slam_wind", "slam_strike", 0.34, 0.08, 0.26, 0.4, 1.9, 80, -90, {"poise": 2.4, "shockwave": 2.2, "legs": LUNGE})
		"spear":
			h = _m("thrust_wind", "thrust_strike", 0.3, 0.07, 0.24, 0.38, 2.0, 30, 170, {"lunge": 10.0, "reach": 0.8, "legs": LUNGE})
		_:
			h = _m("over_wind", "over_strike", 0.3, 0.07, 0.26, 0.4, 1.9, 80, -85, {"lunge": 5.0, "poise": 2.0, "legs": LUNGE})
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

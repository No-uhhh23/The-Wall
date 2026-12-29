class_name PoseLibrary
extends RefCounted
## Every held pose a character can strike: combat stances, windups, strikes,
## defence, reactions. Data only; PoseDriver turns them into motion (springs,
## overlap, two-hand grips) and CombatMoves points its move tables at names here.
##
## A pose is bone -> Euler (YXZ) on the CharacterLook rig, plus an optional
## "drop" (metres the hips sink). Arms hang along -Y; +X swings an arm
## forward/up, +Z lifts the right arm out (left arm: -Z), +Y turns a limb
## toward the body's left. On the spine/chest/head, -X leans forward and +Y
## turns to the left. Weapons sit in the right hand with the blade along the
## hand's -Z, so a forearm held level points the blade up.
##
## Two-handed weapons: the left arm in those poses is only a hint; PoseDriver
## reaches the left hand to the weapon's OffGrip marker after posing.
##
## Tuning: res://tests/anim_shots.gd renders every pose and strip.


## Legs. The hips are lowered automatically until the lowest foot touches
## the ground (PoseDriver), so "drop" in a pose only matters when it names no
## leg bones: then pose() bends both knees to sink that far.
const STANCE := {
	"thigh_l": Vector3(0.45, 0, -0.12), "knee_l": Vector3(-0.6, 0, 0), "ankle_l": Vector3(0.15, 0, 0.06),
	"thigh_r": Vector3(-0.32, 0, 0.12), "knee_r": Vector3(-0.5, 0, 0), "ankle_r": Vector3(0.55, 0, -0.06),
}
const LUNGE := {
	"thigh_l": Vector3(0.9, 0, -0.14), "knee_l": Vector3(-1.05, 0, 0), "ankle_l": Vector3(0.15, 0, 0.06),
	"thigh_r": Vector3(-0.55, 0, 0.14), "knee_r": Vector3(-0.3, 0, 0), "ankle_r": Vector3(0.6, 0, -0.06),
}
## Fighting stance when standing still with a weapon up (faded out by walking).
const GUARD_LEGS := {
	"thigh_l": Vector3(0.3, 0.15, -0.1), "knee_l": Vector3(-0.45, 0, 0), "ankle_l": Vector3(0.15, -0.1, 0.05),
	"thigh_r": Vector3(-0.22, 0.35, 0.1), "knee_r": Vector3(-0.4, 0, 0), "ankle_r": Vector3(0.45, 0, -0.05),
	"hips": Vector3(0, -0.3, 0), "spine": Vector3(-0.05, 0.15, 0),
}

const POSES := {
	# Ready stances
	"guard": {"shoulder_r": Vector3(0.45, 0.2, 0.18), "elbow_r": Vector3(1.05, 0, 0), "hand_r": Vector3(-0.25, 0, 0),
		"shoulder_l": Vector3(0.25, 0, -0.25), "elbow_l": Vector3(0.7, 0, 0), "spine": Vector3(-0.06, -0.15, 0), "head": Vector3(0.05, 0.15, 0)},
	"guard_2h": {"shoulder_r": Vector3(0.55, 0.45, 0.1), "elbow_r": Vector3(1.0, 0, 0), "hand_r": Vector3(-0.35, 0, 0),
		"shoulder_l": Vector3(0.75, -0.55, -0.05), "elbow_l": Vector3(1.0, 0, 0), "spine": Vector3(-0.08, -0.3, 0), "head": Vector3(0.05, 0.3, 0)},
	"guard_fists": {"shoulder_r": Vector3(0.5, 0.35, 0.2), "elbow_r": Vector3(1.9, 0, 0), "hand_r": Vector3(-1.2, 0, 0),
		"shoulder_l": Vector3(0.7, -0.35, -0.2), "elbow_l": Vector3(1.9, 0, 0), "hand_l": Vector3(-1.2, 0, 0), "spine": Vector3(-0.1, -0.2, 0)},
	"guard_staff": {"shoulder_r": Vector3(0.25, 0.1, 0.2), "elbow_r": Vector3(1.25, 0, 0), "hand_r": Vector3(0.05, 0, 0),
		"shoulder_l": Vector3(0.35, 0, -0.35), "elbow_l": Vector3(0.9, 0, 0), "spine": Vector3(-0.04, 0, 0)},
	"guard_xbow": {"shoulder_r": Vector3(0.7, 0.25, 0.25), "elbow_r": Vector3(1.0, 0, 0), "hand_r": Vector3(-1.4, 0, 0),
		"shoulder_l": Vector3(0.95, -0.45, -0.1), "elbow_l": Vector3(0.9, 0, 0), "spine": Vector3(-0.05, -0.1, 0)},

	# Horizontal sweep, right to left (windup cocked over the right shoulder)
	"sweep_wind": {"shoulder_r": Vector3(0.2, -0.45, 1.35), "elbow_r": Vector3(1.1, 0, 0), "hand_r": Vector3(-1.1, 0, 0),
		"shoulder_l": Vector3(0.6, 0, -0.6), "elbow_l": Vector3(0.9, 0, 0),
		"spine": Vector3(-0.05, -0.75, 0), "chest": Vector3(0, -0.25, 0), "head": Vector3(0, 0.75, 0), "hips": Vector3(0, -0.25, 0)},
	"sweep_strike": {"shoulder_r": Vector3(0.1, 2.35, 1.45), "elbow_r": Vector3(0.15, 0, 0), "hand_r": Vector3(-1.45, 0, 0),
		"shoulder_l": Vector3(-0.2, 0, -0.9), "elbow_l": Vector3(0.4, 0, 0),
		"spine": Vector3(-0.12, 0.55, 0), "chest": Vector3(0, 0.25, 0), "head": Vector3(0.05, -0.65, 0), "hips": Vector3(0, 0.3, 0)},
	# Backhand, left to right
	"back_wind": {"shoulder_r": Vector3(0.9, 1.3, 0.6), "elbow_r": Vector3(1.5, 0, 0), "hand_r": Vector3(-1.2, 0, 0),
		"shoulder_l": Vector3(0.3, 0, -0.4), "elbow_l": Vector3(0.8, 0, 0),
		"spine": Vector3(-0.05, 0.6, 0), "chest": Vector3(0, 0.2, 0), "head": Vector3(0, -0.6, 0), "hips": Vector3(0, 0.2, 0)},
	"back_strike": {"shoulder_r": Vector3(0.15, -0.2, 1.5), "elbow_r": Vector3(0.1, 0, 0), "hand_r": Vector3(-1.5, 0, 0),
		"shoulder_l": Vector3(0.1, 0, -0.5), "elbow_l": Vector3(0.6, 0, 0),
		"spine": Vector3(-0.1, -0.6, 0), "chest": Vector3(0, -0.25, 0), "head": Vector3(0, 0.7, 0), "hips": Vector3(0, -0.3, 0)},
	# Overhead, top to bottom
	"over_wind": {"shoulder_r": Vector3(2.75, 0.15, 0.25), "elbow_r": Vector3(1.0, 0, 0), "hand_r": Vector3(0.2, 0, 0),
		"shoulder_l": Vector3(2.4, -0.2, -0.3), "elbow_l": Vector3(1.1, 0, 0),
		"spine": Vector3(0.22, -0.1, 0), "chest": Vector3(0.12, 0, 0), "head": Vector3(-0.15, 0.1, 0)},
	"over_strike": {"shoulder_r": Vector3(1.5, 0.15, 0.12), "elbow_r": Vector3(0.1, 0, 0), "hand_r": Vector3(-1.3, 0, 0),
		"shoulder_l": Vector3(1.1, -0.3, -0.15), "elbow_l": Vector3(0.3, 0, 0),
		"spine": Vector3(-0.38, 0, 0), "chest": Vector3(-0.15, 0, 0), "head": Vector3(0.25, 0, 0)},
	# Two-handed overhead slam (hammers, greatswords)
	"slam_wind": {"shoulder_r": Vector3(2.75, 0.35, 0.2), "elbow_r": Vector3(0.45, 0, 0), "hand_r": Vector3(-1.0, 0, 0),
		"shoulder_l": Vector3(2.75, -0.4, -0.15), "elbow_l": Vector3(0.55, 0, 0), "hand_l": Vector3(-1.0, 0, 0),
		"spine": Vector3(0.3, -0.25, 0), "chest": Vector3(0.15, 0, 0), "head": Vector3(-0.2, 0.2, 0)},
	"slam_strike": {"shoulder_r": Vector3(1.75, 0.35, 0.05), "elbow_r": Vector3(0.05, 0, 0), "hand_r": Vector3(-1.45, 0, 0),
		"shoulder_l": Vector3(1.8, -0.4, -0.05), "elbow_l": Vector3(0.1, 0, 0),
		"spine": Vector3(-0.55, 0, 0), "chest": Vector3(-0.2, 0, 0), "head": Vector3(0.4, 0, 0)},
	# Thrusts (spear, dagger, fists)
	"thrust_wind": {"shoulder_r": Vector3(0.35, 0.1, 0.3), "elbow_r": Vector3(1.7, 0, 0), "hand_r": Vector3(-1.75, 0, 0),
		"shoulder_l": Vector3(0.9, -0.5, -0.1), "elbow_l": Vector3(0.5, 0, 0),
		"spine": Vector3(0.0, -0.55, 0), "chest": Vector3(0, -0.15, 0), "head": Vector3(0, 0.6, 0)},
	"thrust_strike": {"shoulder_r": Vector3(1.68, 0.15, 0.05), "elbow_r": Vector3(0.05, 0, 0), "hand_r": Vector3(-1.55, 0, 0),
		"shoulder_l": Vector3(0.2, 0, -0.6), "elbow_l": Vector3(0.6, 0, 0),
		"spine": Vector3(-0.2, 0.3, 0), "chest": Vector3(0, 0.1, 0), "head": Vector3(0.15, -0.35, 0)},
	"jab_l": {"shoulder_l": Vector3(1.5, -0.1, 0.0), "elbow_l": Vector3(0.1, 0, 0), "hand_l": Vector3(-1.4, 0, 0),
		"shoulder_r": Vector3(0.5, 0.35, 0.2), "elbow_r": Vector3(1.9, 0, 0), "hand_r": Vector3(-1.2, 0, 0),
		"spine": Vector3(-0.1, 0.35, 0), "head": Vector3(0.05, -0.3, 0)},
	"uppercut": {"shoulder_r": Vector3(2.4, 0.3, 0.15), "elbow_r": Vector3(1.4, 0, 0), "hand_r": Vector3(-1.0, 0, 0),
		"shoulder_l": Vector3(0.2, 0, -0.5), "elbow_l": Vector3(1.6, 0, 0),
		"spine": Vector3(0.15, 0.4, 0), "head": Vector3(-0.1, -0.3, 0)},
	# Ranged
	"aim_xbow": {"shoulder_r": Vector3(1.45, 0.35, 0.05), "elbow_r": Vector3(0.45, 0, 0), "hand_r": Vector3(-1.9, 0, 0),
		"shoulder_l": Vector3(1.55, -0.3, 0.0), "elbow_l": Vector3(0.2, 0, 0),
		"spine": Vector3(-0.05, -0.2, 0), "head": Vector3(0.05, 0.25, 0)},
	"fire_xbow": {"shoulder_r": Vector3(1.75, 0.35, 0.05), "elbow_r": Vector3(0.7, 0, 0), "hand_r": Vector3(-2.2, 0, 0),
		"shoulder_l": Vector3(1.8, -0.3, 0.0), "elbow_l": Vector3(0.45, 0, 0),
		"spine": Vector3(0.12, -0.2, 0), "head": Vector3(-0.05, 0.25, 0)},
	"reload_xbow": {"shoulder_r": Vector3(0.6, 0.2, 0.2), "elbow_r": Vector3(1.3, 0, 0), "hand_r": Vector3(-2.6, 0, 0),
		"shoulder_l": Vector3(0.9, -0.2, -0.2), "elbow_l": Vector3(1.5, 0, 0),
		"spine": Vector3(-0.3, 0, 0), "head": Vector3(0.35, 0, 0)},
	# Bow is held in the LEFT hand, string drawn by the right.
	"draw_bow": {"shoulder_l": Vector3(1.55, -0.1, -0.05), "elbow_l": Vector3(0.05, 0, 0), "hand_l": Vector3(-0.1, 0, 0),
		"shoulder_r": Vector3(1.5, 0.95, 0.4), "elbow_r": Vector3(2.4, 0, 0), "hand_r": Vector3(-0.6, 0, 0),
		"spine": Vector3(0, -0.75, 0), "chest": Vector3(0, -0.2, 0), "head": Vector3(0, 0.95, 0)},
	"loose_bow": {"shoulder_l": Vector3(1.6, -0.1, -0.05), "elbow_l": Vector3(0.0, 0, 0), "hand_l": Vector3(-0.1, 0, 0),
		"shoulder_r": Vector3(1.3, 1.3, 0.9), "elbow_r": Vector3(0.9, 0, 0), "hand_r": Vector3(-0.4, 0, 0),
		"spine": Vector3(0, -0.8, 0), "chest": Vector3(0, -0.2, 0), "head": Vector3(0, 1.0, 0)},
	# A hand along an animal's neck.
	"stroke_up": {"shoulder_r": Vector3(1.75, -0.1, 0.1), "elbow_r": Vector3(0.35, 0, 0), "hand_r": Vector3(-0.35, 0, 0),
		"spine": Vector3(-0.08, 0.1, 0), "head": Vector3(0.05, 0.05, 0)},
	"stroke_down": {"shoulder_r": Vector3(1.32, -0.05, 0.05), "elbow_r": Vector3(0.45, 0, 0), "hand_r": Vector3(-0.1, 0, 0),
		"spine": Vector3(-0.12, 0.05, 0), "head": Vector3(-0.05, 0.05, 0)},
	# A coin off the thumb.
	"toss_low": {"shoulder_r": Vector3(0.55, -0.1, 0.08), "elbow_r": Vector3(1.0, 0, 0), "hand_r": Vector3(0.1, 0, 0),
		"spine": Vector3(-0.05, -0.1, 0), "head": Vector3(-0.1, 0.05, 0)},
	"toss_high": {"shoulder_r": Vector3(1.35, 0.0, 0.05), "elbow_r": Vector3(0.75, 0, 0), "hand_r": Vector3(0.35, 0, 0),
		"spine": Vector3(0.03, 0.08, 0), "head": Vector3(0.12, 0, 0)},
	# Magic
	"cast_wind": {"shoulder_r": Vector3(0.5, -0.3, 0.6), "elbow_r": Vector3(1.6, 0, 0), "hand_r": Vector3(0.2, 0, 0),
		"shoulder_l": Vector3(1.0, 0.3, -0.5), "elbow_l": Vector3(1.0, 0, 0), "hand_l": Vector3(-0.8, 0, 0),
		"spine": Vector3(0.1, -0.45, 0), "chest": Vector3(0.1, -0.1, 0), "head": Vector3(-0.05, 0.45, 0)},
	"cast_strike": {"shoulder_r": Vector3(1.6, 0.1, 0.1), "elbow_r": Vector3(0.2, 0, 0), "hand_r": Vector3(-1.45, 0, 0),
		"shoulder_l": Vector3(0.2, 0, -0.9), "elbow_l": Vector3(0.3, 0, 0), "hand_l": Vector3(-0.3, 0, 0),
		"spine": Vector3(-0.15, 0.25, 0), "head": Vector3(0.1, -0.25, 0)},
	"nova_wind": {"shoulder_r": Vector3(3.0, 0.0, 0.15), "elbow_r": Vector3(0.2, 0, 0), "hand_r": Vector3(0.0, 0, 0),
		"shoulder_l": Vector3(0.4, 0, -1.2), "elbow_l": Vector3(0.3, 0, 0),
		"spine": Vector3(0.18, 0, 0), "head": Vector3(-0.35, 0, 0)},
	"nova_strike": {"shoulder_r": Vector3(0.35, 0.0, 0.25), "elbow_r": Vector3(0.9, 0, 0), "hand_r": Vector3(0.35, 0, 0),
		"shoulder_l": Vector3(0.3, 0, -1.4), "elbow_l": Vector3(0.1, 0, 0),
		"spine": Vector3(-0.35, 0, 0), "head": Vector3(0.3, 0, 0), "drop": 0.22},
	# Defence
	"block": {"shoulder_r": Vector3(0.95, 0.9, 0.35), "elbow_r": Vector3(1.15, 0, 0), "hand_r": Vector3(-1.35, 0, 0),
		"shoulder_l": Vector3(0.9, -0.3, -0.25), "elbow_l": Vector3(1.4, 0, 0),
		"spine": Vector3(-0.1, -0.1, 0), "head": Vector3(0.12, 0.1, 0)},
	"block_shield": {"shoulder_l": Vector3(1.15, -0.15, -0.3), "elbow_l": Vector3(1.35, 0, 0), "hand_l": Vector3(-0.1, 0, 0),
		"shoulder_r": Vector3(0.4, 0.2, 0.3), "elbow_r": Vector3(1.0, 0, 0), "hand_r": Vector3(-0.3, 0, 0),
		"spine": Vector3(-0.15, -0.1, 0), "head": Vector3(0.12, 0.1, 0)},
	"parry": {"shoulder_r": Vector3(1.7, 0.95, 0.35), "elbow_r": Vector3(0.6, 0, 0), "hand_r": Vector3(-0.8, 0, 0),
		"shoulder_l": Vector3(0.2, 0, -0.9), "elbow_l": Vector3(0.4, 0, 0),
		"spine": Vector3(0.05, 0.35, 0), "head": Vector3(0, -0.2, 0)},
	"dodge": {"spine": Vector3(-0.55, 0, 0), "chest": Vector3(-0.25, 0, 0), "head": Vector3(0.3, 0, 0),
		"shoulder_r": Vector3(0.6, 0, 0.8), "elbow_r": Vector3(1.0, 0, 0),
		"shoulder_l": Vector3(0.6, 0, -0.8), "elbow_l": Vector3(1.0, 0, 0),
		"thigh_l": Vector3(1.3, 0, 0), "knee_l": Vector3(-1.9, 0, 0), "thigh_r": Vector3(0.9, 0, 0), "knee_r": Vector3(-1.7, 0, 0),
		"drop": 0.45},
	"stagger": {"spine": Vector3(0.35, 0.2, 0.1), "chest": Vector3(0.15, 0, 0), "head": Vector3(-0.35, 0.2, 0),
		"shoulder_r": Vector3(-0.3, 0, 0.9), "elbow_r": Vector3(0.5, 0, 0),
		"shoulder_l": Vector3(-0.2, 0, -0.9), "elbow_l": Vector3(0.6, 0, 0),
		"thigh_l": Vector3(-0.3, 0, -0.1), "thigh_r": Vector3(0.25, 0, 0.1), "knee_r": Vector3(-0.4, 0, 0)},
	"yield": {"spine": Vector3(-0.6, 0, 0), "chest": Vector3(-0.2, 0, 0), "head": Vector3(0.5, 0, 0),
		"thigh_l": Vector3(1.4, 0, -0.1), "knee_l": Vector3(-1.5, 0, 0),
		"thigh_r": Vector3(0.0, 0, 0.1), "knee_r": Vector3(-1.6, 0, 0), "ankle_r": Vector3(0.6, 0, 0),
		"shoulder_r": Vector3(0.5, 0, 0.3), "elbow_r": Vector3(0.6, 0, 0), "shoulder_l": Vector3(0.2, 0, -0.2), "drop": 0.55},
	# On both knees, bent over, one hand on the ground, the other pressed to the side (FriendDown).
	"downed": {"spine": Vector3(-0.75, 0.1, 0.05), "chest": Vector3(-0.3, 0, 0), "head": Vector3(0.35, 0.15, 0),
		"thigh_l": Vector3(0.35, 0, -0.12), "knee_l": Vector3(-1.95, 0, 0), "ankle_l": Vector3(0.6, 0, 0),
		"thigh_r": Vector3(0.2, 0, 0.12), "knee_r": Vector3(-1.8, 0, 0), "ankle_r": Vector3(0.6, 0, 0),
		"shoulder_l": Vector3(1.0, 0, -0.1), "elbow_l": Vector3(0.1, 0, 0),
		"shoulder_r": Vector3(0.35, 0, 0.25), "elbow_r": Vector3(1.5, 0, 0), "drop": 0.55},
	# On one knee beside them, both hands under their arms.
	"helps": {"spine": Vector3(-0.35, 0, 0), "chest": Vector3(-0.15, 0, 0), "head": Vector3(0.1, 0, 0),
		"thigh_l": Vector3(1.4, 0, -0.1), "knee_l": Vector3(-1.5, 0, 0),
		"thigh_r": Vector3(0.0, 0, 0.1), "knee_r": Vector3(-1.6, 0, 0), "ankle_r": Vector3(0.6, 0, 0),
		"shoulder_r": Vector3(1.05, 0, 0.12), "elbow_r": Vector3(0.45, 0, 0),
		"shoulder_l": Vector3(1.05, 0, -0.12), "elbow_l": Vector3(0.45, 0, 0), "drop": 0.55},
	"fallen": {"hips": Vector3(1.45, 0, 0), "spine": Vector3(0.1, 0, 0.1), "head": Vector3(-0.2, 0.5, 0),
		"shoulder_r": Vector3(2.6, 0, 0.6), "elbow_r": Vector3(0.3, 0, 0),
		"shoulder_l": Vector3(2.2, 0, -0.9), "elbow_l": Vector3(0.6, 0, 0),
		"thigh_l": Vector3(0.1, 0, -0.1), "knee_l": Vector3(-0.3, 0, 0),
		"thigh_r": Vector3(0.0, 0, 0.15), "drop": 0.78},
}


## Hand targets and torso for the poses above (see PoseDriver: "rh"/"lh" =
## Vector3(yaw, height, reach) around the body, yaw + = left; "rb" = blade
## direction, x right, y up, -z ahead). Merged over POSES by pose(); the arm
## angles in POSES stay as the fallback when nothing is in the hand.
const HANDS := {
	"guard": {"rh": Vector3(-0.45, 1.12, 0.36), "rb": Vector3(-0.15, 0.8, -0.58)},
	"guard_2h": {"rh": Vector3(-0.2, 1.05, 0.34), "rb": Vector3(-0.2, 0.72, -0.66)},
	"guard_staff": {"rh": Vector3(-0.75, 1.05, 0.3), "rb": Vector3(0.0, 1.0, -0.1)},
	"pull_hip": {"rh": Vector3(0.55, 0.98, 0.26), "rb": Vector3(-0.35, -0.55, 0.75),
		"spine": Vector3(-0.12, 0.45, 0), "chest": Vector3(0, 0.15, 0), "head": Vector3(0.05, -0.45, 0)},
	"pull_back": {"rh": Vector3(-0.75, 1.72, 0.24), "rb": Vector3(-0.35, -0.6, 0.72),
		"spine": Vector3(-0.05, -0.4, 0), "chest": Vector3(0, -0.1, 0), "head": Vector3(0, 0.4, 0)},
	"guard_fists": {"rh": Vector3(-0.18, 1.42, 0.3), "lh": Vector3(0.22, 1.48, 0.34)},

	"sweep_wind": {"rh": Vector3(-1.35, 1.55, 0.36), "rb": Vector3(0.35, 0.5, 0.8),
		"spine": Vector3(-0.05, -0.7, 0), "chest": Vector3(0, -0.25, 0), "hips": Vector3(0, -0.3, 0), "head": Vector3(0, 0.8, 0),
		"shoulder_l": Vector3(0.7, 0, -0.5), "elbow_l": Vector3(0.8, 0, 0)},
	"sweep_strike": {"rh": Vector3(1.0, 1.08, 0.55), "rb": Vector3(-0.75, -0.05, -0.65),
		"spine": Vector3(-0.22, 0.38, 0), "chest": Vector3(-0.05, 0.15, 0), "hips": Vector3(0, 0.22, 0), "head": Vector3(0.1, -0.5, 0),
		"shoulder_l": Vector3(-0.35, 0, -0.55), "elbow_l": Vector3(0.5, 0, 0)},
	"back_wind": {"rh": Vector3(1.0, 1.35, 0.3), "rb": Vector3(-0.45, 0.55, 0.7),
		"spine": Vector3(-0.05, 0.6, 0), "chest": Vector3(0, 0.2, 0), "hips": Vector3(0, 0.2, 0), "head": Vector3(0, -0.65, 0),
		"shoulder_l": Vector3(0.2, 0, -0.45)},
	"back_strike": {"rh": Vector3(-1.15, 1.15, 0.58), "rb": Vector3(0.8, 0.1, -0.6),
		"spine": Vector3(-0.15, -0.45, 0), "chest": Vector3(0, -0.15, 0), "hips": Vector3(0, -0.22, 0), "head": Vector3(0.05, 0.55, 0),
		"shoulder_l": Vector3(0.5, 0, -0.7)},
	"over_wind": {"rh": Vector3(-0.3, 1.9, 0.12), "rb": Vector3(0.15, 0.3, 0.94),
		"spine": Vector3(0.2, -0.15, 0), "chest": Vector3(0.1, 0, 0), "head": Vector3(-0.15, 0.1, 0)},
	"over_strike": {"rh": Vector3(-0.08, 0.9, 0.6), "rb": Vector3(0.0, -0.5, -0.87),
		"spine": Vector3(-0.4, 0, 0), "chest": Vector3(-0.15, 0, 0), "head": Vector3(0.3, 0, 0)},
	"slam_wind": {"rh": Vector3(-0.15, 2.0, 0.08), "rb": Vector3(0.05, 0.2, 0.98)},
	"slam_strike": {"rh": Vector3(-0.05, 0.78, 0.58), "rb": Vector3(0.0, -0.5, -0.87)},
	"thrust_wind": {"rh": Vector3(-0.75, 1.1, 0.25), "rb": Vector3(0.1, 0.12, -0.99)},
	"thrust_strike": {"rh": Vector3(-0.12, 1.3, 0.6), "rb": Vector3(0.0, 0.05, -1.0)},
	"jab_l": {"lh": Vector3(0.05, 1.42, 0.62), "rh": Vector3(-0.2, 1.4, 0.28)},
	"uppercut": {"rh": Vector3(-0.05, 1.6, 0.45), "lh": Vector3(0.25, 1.45, 0.3)},
	"cast_wind": {"rh": Vector3(-0.9, 1.25, 0.3)},
	"cast_strike": {"rh": Vector3(-0.15, 1.35, 0.58)},
	"nova_wind": {"rh": Vector3(-0.1, 2.05, 0.1)},
	"nova_strike": {"rh": Vector3(-0.35, 0.95, 0.42)},
	# The stock's butt in the hollow of the right shoulder, the cheek down to it.
	"guard_xbow": {"rh": Vector3(-0.42, 1.27, 0.4)},
	"aim_xbow": {"rh": Vector3(-0.38, 1.35, 0.39)},
	"fire_xbow": {"rh": Vector3(-0.4, 1.4, 0.33)},
	"reload_xbow": {"rh": Vector3(-0.35, 1.0, 0.34)},
	"block": {"rh": Vector3(0.05, 1.5, 0.42), "rb": Vector3(-0.95, 0.3, -0.05)},
	"parry": {"rh": Vector3(-0.35, 1.6, 0.48), "rb": Vector3(-0.45, 0.85, -0.25)},
	"block_shield": {"rh": Vector3(-0.55, 1.05, 0.32), "rb": Vector3(-0.1, 0.8, -0.55)},
}


## The pose called `name`, with any missing leg bones filled from `legs`.
## The result carries "_name" so the driver can recognise special poses.
static func pose(name: String, legs: Dictionary = {}) -> Dictionary:
	var p: Dictionary = POSES.get(name, {}).duplicate()
	if HANDS.has(name):
		p.merge(HANDS[name], true)
	if name.begins_with("guard"):
		for k in GUARD_LEGS:
			if not p.has(k):
				p[k] = GUARD_LEGS[k]
	for k in legs:
		if not p.has(k):
			p[k] = legs[k]
	# A sink with no legs named: bend both knees evenly by that much.
	if p.has("drop") and not (p.has("thigh_l") or p.has("thigh_r")):
		var a := acos(clampf(1.0 - float(p.drop) / 0.84, -1.0, 1.0))
		p["thigh_l"] = Vector3(a, 0, -0.08)
		p["thigh_r"] = Vector3(a * 0.8, 0, 0.08)
		p["knee_l"] = Vector3(-2.0 * a, 0, 0)
		p["knee_r"] = Vector3(-1.9 * a, 0, 0)
		p["ankle_l"] = Vector3(a, 0, 0)
		p["ankle_r"] = Vector3(a * 1.1, 0, 0)
	p["_name"] = name
	return p


static func has(name: String) -> bool:
	return POSES.has(name)


static func names() -> Array:
	return POSES.keys()

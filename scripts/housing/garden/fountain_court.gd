extends Node3D
## The fountain court at the end of Lily's garden: through the round gate in the
## old end wall, between tall borders, to a paved round with the marble fountain
## in the middle and benches to sit on and look at it. Everything is in the
## home's own space (ApothecaryHome: +Z = out of the front door).
##
## The ground under it is levelled by the town (TownBuilder.COURT_AT). Change
## its place there and here together.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Garden := preload("res://scripts/housing/apothecary_garden.gd")
const GardenWall := preload("res://scripts/housing/garden_wall.gd")

const MIDDLE := Vector2(-13.0, -31.0)       # the fountain, in home space (x, z)
const RING := 5.0                           # the paving reaches this far out
const GATE := Vector2(Garden.GATE_X, Garden.GATE_Z)
const GATE_HALF := 1.55                     # half of the gap left in the end wall
## The wall round it, from the end wall's right part to its left end.
const OUTLINE := [Vector2(-4.6, -22.0), Vector2(-4.35, -25.2), Vector2(-4.75, -29.2), Vector2(-5.5, -33.4), Vector2(-7.8, -37.0),
	Vector2(-11.4, -39.1), Vector2(-15.6, -38.8), Vector2(-19.2, -36.3), Vector2(-21.2, -32.2), Vector2(-20.9, -27.8),
	Vector2(-18.3, -24.3), Vector2(-14.9, -22.6), Vector2(-12.0, -22.0)]

var home: Node3D
var town: Node3D
var line := PackedVector2Array()            # OUTLINE as a smooth curve


func setup(p_home: Node3D, p_town: Node3D) -> void:
	home = p_home
	town = p_town
	name = "FountainCourt"
	line = curve(OUTLINE, 0.9)


## Points about `step` apart on a smooth line through `ctrl`.
static func curve(ctrl: Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in ctrl.size() - 1:
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[i + 1]
		var p0: Vector2 = ctrl[i - 1] if i > 0 else p1 * 2.0 - p2
		var p3: Vector2 = ctrl[i + 2] if i + 2 < ctrl.size() else p2 * 2.0 - p1
		var n := maxi(1, int(round(p1.distance_to(p2) / step)))
		for k in n:
			out.append(p1.cubic_interpolate(p2, p0, p3, float(k) / n))
	out.append(ctrl[-1])
	return out


## Its part of the garden wall: called while the rest of the wall is laid.
func walls(tm: TownMesh, wall: GardenWall) -> void:
	wall.run_along(tm, line)


func build() -> void:
	pass

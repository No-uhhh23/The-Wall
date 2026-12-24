class_name BeyondPlaces
extends RefCounted
## The hand-placed wonders of the bigger land beyond and the ways through the
## Hushback Mountains. (Towns: BeyondWorldGen.TOWNS.) Plan and moods: docs/BIGGER_BEYOND.md.
##
## To build at a place, write scripts/beyond/places/<key>.gd: a script that
## `extends BeyondPlace` (places/place.gd), or one with
##     static func build(root: Node3D, gen: BeyondWorldGen, beyond: Node3D) -> void
## (it may await). `root` stands on the ground in the middle, local -Z toward
## the road. It is called when the player first comes within BUILD_RANGE.

const FOLDER := "res://scripts/beyond/places/"
const BUILD_RANGE := 900.0

## key -> {title, kind ("wonder", "pass"), xz, radius (kept free of
## trees, grass and roaming monsters), pad (radius of ground made level, 0 = as
## it is), height (of that pad), yaw (local -Z looks down the way in), trail (false:
## no trail leads there)}
const PLACES := {
	&"west_stair": {"title": "The West Stair", "kind": "pass", "xz": Vector2(-1560, -2048), "radius": 16.0, "pad": 0.0, "height": 0.0, "yaw": PI},
	&"middle_door": {"title": "The Middle Door", "kind": "pass", "xz": Vector2(-180, -1960), "radius": 16.0, "pad": 0.0, "height": 0.0, "yaw": PI},
	&"east_sluice": {"title": "The East Sluice", "kind": "pass", "xz": Vector2(760, -2048), "radius": 16.0, "pad": 0.0, "height": 0.0, "yaw": PI},

	&"listening_bowl": {"title": "The Listening Bowl", "kind": "wonder", "xz": Vector2(-1240, -2800), "radius": 50.0, "pad": 45.0, "height": 16.0, "yaw": PI},
	&"leafmother": {"title": "The Leafmother", "kind": "wonder", "xz": Vector2(560, -2920), "radius": 55.0, "pad": 50.0, "height": 52.0, "yaw": 2.2},
	&"masks_mill": {"title": "The Mill of Masks", "kind": "wonder", "xz": Vector2(-820, -3260), "radius": 45.0, "pad": 40.0, "height": 26.0, "yaw": 0.6},
	&"mirror_door": {"title": "The Mirror Door", "kind": "wonder", "xz": Vector2(1500, -2800), "radius": 35.0, "pad": 30.0, "height": 34.0, "yaw": 1.2},
	&"moonfall": {"title": "Moonfall", "kind": "wonder", "xz": Vector2(1180, -3560), "radius": 65.0, "pad": 60.0, "height": 6.0, "yaw": -2.3},
	&"leviathan": {"title": "The Salt Leviathan", "kind": "wonder", "xz": Vector2(860, -4200), "radius": 75.0, "pad": 70.0, "height": 34.0, "yaw": 2.6},
	&"the_throat": {"title": "The Throat", "kind": "wonder", "xz": Vector2(-1080, -4280), "radius": 50.0, "pad": 45.0, "height": 6.0, "yaw": PI},
	&"the_sleeper": {"title": "The Sleeper", "kind": "wonder", "xz": Vector2(-240, -4160), "radius": 65.0, "pad": 60.0, "height": 30.0, "yaw": -1.2},
	&"black_orchard": {"title": "The Black Orchard", "kind": "wonder", "xz": Vector2(-1540, -3640), "radius": 50.0, "pad": 45.0, "height": 44.0, "yaw": -2.0},
	&"singing_stacks": {"title": "The Singing Stacks", "kind": "wonder", "xz": Vector2(-1350, -5290), "radius": 55.0, "pad": 50.0, "height": 3.5, "yaw": PI},
	&"wreck_field": {"title": "The Wreck Field", "kind": "wonder", "xz": Vector2(1380, -5230), "radius": 85.0, "pad": 80.0, "height": 2.6, "yaw": 2.6},
	&"widows_light": {"title": "Widow's Light", "kind": "wonder", "xz": Vector2(820, -5800), "radius": 40.0, "pad": 35.0, "height": 14.0, "yaw": PI, "trail": false},
	# the outer land, round the two old squares (PR 337 and after). Nothing of the ground is changed for these.
	&"sunk_inn": {"title": "The Inn Under the Dune", "kind": "wonder", "xz": Vector2(3480, -4680), "radius": 34.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},
	&"dry_fleet": {"title": "The Dry Fleet", "kind": "wonder", "xz": Vector2(2400, -3840), "radius": 34.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},
	&"tread_well": {"title": "The Walker's Well", "kind": "wonder", "xz": Vector2(2680, -3920), "radius": 20.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},
	&"ice_fishers": {"title": "The Breathing Ice", "kind": "wonder", "xz": Vector2(-3040, 215), "radius": 24.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},
	&"one_beast": {"title": "The Hall of One Beast", "kind": "wonder", "xz": Vector2(-2762, -195), "radius": 26.0, "pad": 0.0, "height": 0.0, "yaw": PI * 0.5, "trail": false},
	&"signal_tower": {"title": "The Long Arm", "kind": "wonder", "xz": Vector2(-3600, 640), "radius": 18.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},
	&"lantern_stair": {"title": "Every One Come Home", "kind": "wonder", "xz": Vector2(-2920, -4000), "radius": 18.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},
	&"smugglers": {"title": "The Landing Nobody Mentions", "kind": "wonder", "xz": Vector2(-3692, -3750), "radius": 24.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},
	&"upside_house": {"title": "Where the Hermit Got It Wrong", "kind": "wonder", "xz": Vector2(-3040, -4600), "radius": 16.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},
	&"cloud_nets": {"title": "The Cloud Fishers", "kind": "wonder", "xz": Vector2(-300, -6855), "radius": 46.0, "pad": 0.0, "height": 0.0, "yaw": -0.5236, "trail": false},
	&"stopped_bridge": {"title": "The Bridge That Stopped", "kind": "wonder", "xz": Vector2(-3182, 1118), "radius": 44.0, "pad": 0.0, "height": 0.0, "yaw": -PI * 0.5, "trail": false},
	&"bell_monastery": {"title": "The House of Every Bell", "kind": "wonder", "xz": Vector2(-4200, -1640), "radius": 34.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},
	&"lee_village": {"title": "The Lee", "kind": "wonder", "xz": Vector2(4280, -1720), "radius": 46.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},
	&"drowned_chapel": {"title": "The Chapel in the Water", "kind": "wonder", "xz": Vector2(3042, -1000), "radius": 30.0, "pad": 0.0, "height": 0.0, "yaw": -PI * 0.5, "trail": false},
	&"windfall_farm": {"title": "Windfall Farm", "kind": "wonder", "xz": Vector2(-2600, 562), "radius": 42.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},
	&"ferry_bell": {"title": "Ring for the Ferry", "kind": "wonder", "xz": Vector2(3695, -3316), "radius": 30.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},
	&"ash_village": {"title": "The Quiet Under the Ash", "kind": "wonder", "xz": Vector2(2960, 1192), "radius": 44.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},
	&"giants_toll": {"title": "The Giant's Toll", "kind": "wonder", "xz": Vector2(4080, -920), "radius": 30.0, "pad": 0.0, "height": 0.0, "yaw": 0.0, "trail": false},

	&"halfwater": {"title": "Halfwater", "kind": "wonder", "xz": Vector2(-2716, 468), "radius": 34.0, "pad": 0.0, "height": 0.0, "yaw": -PI / 2.0, "trail": false},
	# on the flank of the Cinder Horn, at the rim, where the trails' grid does not reach
	&"the_long_walk": {"title": "The Long Walk Up", "kind": "wonder", "xz": Vector2(2945, 240), "radius": 52.0, "pad": 0.0, "height": 0.0, "yaw": PI / 2.0, "trail": false},
}


## The Unfallen, the great frozen wave over the Middle Door (built elsewhere):
## no trees or structures in this rectangle, mountains capped, and a level door
## under its curl.
const WAVE := Rect2(-950.0, -2650.0, 1500.0, 900.0)
const WAVE_DOOR := Vector2(-180.0, -1960.0)
const WAVE_DOOR_HEIGHT := 90.0
const WAVE_HALL := Vector2(-180.0, -2260.0)
const WAVE_HALL_HEIGHT := 100.0
const WAVE_ROAD_END := Vector2(-180.0, -2580.0)
const WAVE_ROAD_END_HEIGHT := 40.0


## Where the trail meets the place: the edge of its clear ground, on the local -Z side.
static func way_in(key: StringName) -> Vector2:
	var p: Dictionary = PLACES[key]
	if p.kind == "pass":
		return p.xz
	var out := Basis(Vector3.UP, float(p.yaw)) * Vector3(0, 0, -float(p.radius) * 0.7 - 3.0)
	return (p.xz as Vector2) + Vector2(out.x, out.z)

class_name BeyondPlaces
extends RefCounted
## The hand-placed wonders of the bigger land beyond and the ways through the
## Hushback Mountains. (Towns: BeyondWorldGen.TOWNS.) Plan and moods: docs/BIGGER_BEYOND.md.
##
## To build at a place, write scripts/beyond/places/<key>.gd with
##     static func build(root: Node3D, gen: BeyondWorldGen, beyond: Node3D) -> void
## (it may await). `root` stands on the ground in the middle, local -Z toward
## the road. It is called when the player first comes within BUILD_RANGE.

const FOLDER := "res://scripts/beyond/places/"
const BUILD_RANGE := 900.0

## key -> {title, kind ("wonder", "pass"), xz, radius (kept free of
## trees, grass and roaming monsters), pad (radius of ground made level, 0 = as
## it is), height (of that pad)}
const PLACES := {
	&"west_stair": {"title": "The West Stair", "kind": "pass", "xz": Vector2(-1560, -2048), "radius": 16.0, "pad": 0.0, "height": 0.0},
	&"middle_door": {"title": "The Middle Door", "kind": "pass", "xz": Vector2(-180, -2048), "radius": 16.0, "pad": 0.0, "height": 0.0},
	&"east_sluice": {"title": "The East Sluice", "kind": "pass", "xz": Vector2(760, -2048), "radius": 16.0, "pad": 0.0, "height": 0.0},

	&"listening_bowl": {"title": "The Listening Bowl", "kind": "wonder", "xz": Vector2(-1240, -2800), "radius": 50.0, "pad": 45.0, "height": 16.0},
	&"leafmother": {"title": "The Leafmother", "kind": "wonder", "xz": Vector2(560, -2920), "radius": 55.0, "pad": 50.0, "height": 52.0},
	&"masks_mill": {"title": "The Mill of Masks", "kind": "wonder", "xz": Vector2(-820, -3260), "radius": 45.0, "pad": 40.0, "height": 26.0},
	&"mirror_door": {"title": "The Mirror Door", "kind": "wonder", "xz": Vector2(1500, -2800), "radius": 35.0, "pad": 30.0, "height": 34.0},
	&"moonfall": {"title": "Moonfall", "kind": "wonder", "xz": Vector2(1180, -3560), "radius": 65.0, "pad": 60.0, "height": 6.0},
	&"leviathan": {"title": "The Salt Leviathan", "kind": "wonder", "xz": Vector2(860, -4200), "radius": 75.0, "pad": 70.0, "height": 34.0},
	&"the_throat": {"title": "The Throat", "kind": "wonder", "xz": Vector2(-1080, -4280), "radius": 50.0, "pad": 45.0, "height": 6.0},
	&"the_sleeper": {"title": "The Sleeper", "kind": "wonder", "xz": Vector2(-240, -4160), "radius": 65.0, "pad": 60.0, "height": 30.0},
	&"black_orchard": {"title": "The Black Orchard", "kind": "wonder", "xz": Vector2(-1540, -3640), "radius": 50.0, "pad": 45.0, "height": 44.0},
	&"singing_stacks": {"title": "The Singing Stacks", "kind": "wonder", "xz": Vector2(-1350, -5290), "radius": 55.0, "pad": 50.0, "height": 3.5},
	&"wreck_field": {"title": "The Wreck Field", "kind": "wonder", "xz": Vector2(1380, -5230), "radius": 85.0, "pad": 80.0, "height": 2.6},
	&"widows_light": {"title": "Widow's Light", "kind": "wonder", "xz": Vector2(820, -5800), "radius": 40.0, "pad": 35.0, "height": 14.0},
}

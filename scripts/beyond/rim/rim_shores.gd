extends Node3D
## Boulders, rock shelves and whatever else stands where the new lakes meet the land.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")

var land: BeyondRimLand
var gen: BeyondWorldGen
var rim: BeyondRim


func setup(on: BeyondRimLand) -> void:
	land = on
	gen = on.gen
	rim = on.rim

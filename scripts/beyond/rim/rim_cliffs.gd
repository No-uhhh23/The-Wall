extends Node3D
## Modelled rock on the cliffs of the rim: ledges, overhangs, buttresses, scree.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")

var land: BeyondRimLand
var gen: BeyondWorldGen
var rim: BeyondRim


func setup(on: BeyondRimLand) -> void:
	land = on
	gen = on.gen
	rim = on.rim

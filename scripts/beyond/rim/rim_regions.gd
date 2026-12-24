extends Node3D
## What makes the new regions outside the squares: tundra, black headlands, red desert, volcano slopes.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")

var land: BeyondRimLand
var gen: BeyondWorldGen
var rim: BeyondRim


func setup(on: BeyondRimLand) -> void:
	land = on
	gen = on.gen
	rim = on.rim

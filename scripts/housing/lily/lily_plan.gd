extends RefCounted
## Where things stand in Lily's house, in the shop's own space (origin mid-floor,
## +Z out of the front door, y from the shop's floor). One list for the model
## (tools/lily_house/upper.py), the game code and the tests.

const UP := 3.95                                   # the upper floor

## Lily's bed: the middle of the mattress top, and the way her head points.
const BED := Vector3(-3.77, UP + 0.56, 0.15)       # she sinks in a little
const BED_HALF := Vector2(1.06, 0.83)
const BED_HEAD := Vector3(-1, 0, 0)
const BED_SIDE := Vector3(-2.95, UP + 0.05, 1.55)  # where she stands when she gets up
const BED_VIEW := [Vector3(-2.15, UP + 1.75, 1.75), Vector3(-4.0, UP + 0.75, 0.05)]   # camera, looks at

## Her storage chest, at the foot of the bed.
const CHEST := Vector3(-2.26, UP, 0.15)

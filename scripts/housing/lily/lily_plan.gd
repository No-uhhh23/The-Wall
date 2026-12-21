extends RefCounted
## Where things stand in Lily's house, in the shop's own space (origin mid-floor,
## +Z out of the front door, y from the shop's floor). One list for the model
## (tools/lily_house/), the game code and the tests.

const UP := 3.95                                   # the upper floor

## Lily's bed: the middle of the mattress top, and the way her head points.
const BED := Vector3(-3.85, UP + 0.62, 2.85)
const BED_HEAD := Vector3(0, 0, 1)
const BED_SIDE := Vector3(-2.35, UP + 0.05, 2.3)   # where she stands when she gets up
const BED_VIEW := [Vector3(-1.9, UP + 2.05, 2.1), Vector3(-3.9, UP + 0.65, 2.95)]   # camera, looks at

## Her storage chest, and which way its front looks.
const CHEST := Vector3(-3.85, UP, 1.45)

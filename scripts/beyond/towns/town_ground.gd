class_name BeyondTownGround
extends RefCounted
## Shapes the land under a town (docs/BEYOND_TOWNS.md): level out to PAD metres
## with banks that meet the land around, and for Stillreed a mere dug down below
## sea level, so its water is the land's own water.
## Only reads and writes gen.heights; the same input always gives the same land.

const PAD := 62.0
const REACH := 130.0            # nothing further out is touched
const SINK := 0.06              # the ground lies this far under the paving

## Stillreed's mere: its shore wanders about MERE metres out.
const MERE := 51.0
const MERE_BED := -2.3          # height of its bed (the water stands at SEA_LEVEL)


## yaw: radians; local -Z is the way in.
static func shape(gen: BeyondWorldGen, id: String, centre: Vector2, height: float, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var step := BeyondWorldGen.SPACING
	var n := int(REACH / step) + 1
	# The grid may be larger to the north than the old square: ask, don't assume.
	var width: int = BeyondWorldGen.SIZE
	var rows := gen.heights.size() / width
	var cx := roundi((centre.x + BeyondWorldGen.HALF) / step)
	var cz := roundi((centre.y + BeyondWorldGen.HALF) / step) + (rows - width)
	var top := height - SINK
	for zi in range(maxi(cz - n, 0), mini(cz + n, rows - 1) + 1):
		for xi in range(maxi(cx - n, 0), mini(cx + n, width - 1) + 1):
			var w := Vector3(xi * step - BeyondWorldGen.HALF - centre.x, 0, (zi - rows + width) * step - BeyondWorldGen.HALF - centre.y)
			var p := Vector2(w.dot(basis.x), w.dot(basis.z))
			var i := zi * width + xi
			gen.heights[i] = level(id, p, gen.heights[i], top)


## The height at p (town space, metres) where the untouched land had `was`.
static func level(id: String, p: Vector2, was: float, top: float) -> float:
	var r := p.length()
	var d := maxf(r - PAD - 4.0, 0.0)
	var out := was
	if r < REACH:
		# Never steeper than can be walked for the first stretch, then up to the land.
		var bank := 0.34 * d + 0.012 * d * d
		out = clampf(was, top - bank, top + bank)
	if id == "stillreed":
		var a := p.angle()
		var shore := MERE + 2.6 * sin(a * 3.0 + 0.7) + 1.7 * sin(a * 7.0 + 2.1)
		# The road comes in from the south over dry land as far as the first planks.
		shore -= 13.5 * smoothstep(0.35, 0.1, absf(angle_difference(a, -PI * 0.5)))
		var t := smoothstep(shore + 9.0, shore - 5.0, r)
		out = lerpf(out, MERE_BED, t)
	return out

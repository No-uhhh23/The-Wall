class_name BeyondReach
extends RefCounted
## How far away things in the open land are still drawn. The land is kilometres
## wide and most of what stands in it is in view from any hill, so whatever has
## no visibility range of its own gets one here, by its size: past `times` its
## own size it covers a handful of pixels, fades out and costs nothing.
##
##     await place.finish(root)
##     BeyondReach.fit(root, BeyondReach.PLACE)
##
## Call it once, when the thing is built. Lights without a distance fade get
## one too. Meta "seen_from_afar" on a node keeps it and all below it as it is.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
## Multiples of the size (the diagonal of its box). At 140 it is about ten
## pixels high on a 4K screen.
const SIGHT := 140.0         # castles, landmarks, wonders: seen on purpose from far away
const PLACE := 110.0         # camps, towers, farms
const GATE := 90.0           # the gates' carved pieces; the crag round them stays
const HIDDEN := 80.0         # hidden places: nothing should give them away
const NEAREST := 80.0        # metres, for anything however small
const FARTHEST := 5000.0     # past this a range would never be used
const LIGHT := 14.0          # a light fades at this many times its reach


## `inside`: names of meshes only seen from within (caves, rooms), drawn to `inside_to` metres.
## `farthest`: nothing is drawn past this, however big.
static func fit(root: Node, times := SIGHT, inside: Array = [], inside_to := 120.0, farthest := FARTHEST) -> void:
	if root.has_meta("seen_from_afar"):
		return
	if root is GeometryInstance3D:
		var g := root as GeometryInstance3D
		if g.visibility_range_end <= 0.0 and g.visibility_range_begin <= 0.0 and g.is_inside_tree():
			var size := g.get_aabb().size * g.global_transform.basis.get_scale()
			var end := maxf(size.length() * times, NEAREST)
			if farthest < FARTHEST:
				end = minf(end, farthest + size.length() * 0.5)
			if String(g.name) in inside:
				end = size.length() * 0.5 + inside_to
			if end < FARTHEST and size.length() > 0.0:
				g.visibility_range_end = end
				g.visibility_range_end_margin = minf(end * 0.08, 40.0)
				g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	elif root is OmniLight3D or root is SpotLight3D:
		var l := root as Light3D
		if not l.distance_fade_enabled:
			var reach: float = (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
			l.distance_fade_enabled = true
			l.distance_fade_begin = clampf(reach * LIGHT, 90.0, 900.0)
			l.distance_fade_length = l.distance_fade_begin * 0.3
	for c in root.get_children():
		fit(c, times, inside, inside_to, farthest)

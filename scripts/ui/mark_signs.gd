extends RefCounted
## The signs that say what a mark is, by shape and never by colour alone (Noah is colour-blind): one
## drawing each for the compass, the minimap and the big map. Plain cut-outs with a dark edge.
##   MarkSigns.draw(self, "town", at, 9.0)
## The tracked quest is the only star, the only gold and the biggest: nothing else may look like it.

const TreasureMaps := preload("res://scripts/loot/treasure_maps.gd")
const LIGHT := Color(0.97, 0.94, 0.86)
const DARK := Color(0.05, 0.04, 0.07, 0.95)
const STAR := Color(1.0, 0.80, 0.30)
## Other names for the same thing.
const SAME := {"home": "gate", "shaft": "gate", "spawn": "gate", "den": "boss"}
const KINDS := ["quest", "gate", "town", "castle", "stash", "land", "fallen", "boss", "robber", "pin", "heart", "secret", "treasure", "beacon", "pack", "friend"]

## Each: the cut-out's pieces, then what is cut away again. Drawn in a box from -10 to 10.
const SHAPES := {
	# The gates themselves: a flat cornice on two broad pillars, a pointed arch between them.
	"gate": [[[[-10, -10], [10, -10], [10, -6.6], [8.4, -6.6], [8.4, 6], [10, 6], [10, 10], [-10, 10], [-10, 6], [-8.4, 6], [-8.4, -6.6], [-10, -6.6]]],
		[[[-4.4, 10], [-4.4, 1], [-3.2, -1.8], [0, -5], [3.2, -1.8], [4.4, 1], [4.4, 10]]]],
	# Two gabled houses.
	"town": [[[[-10, 9], [-10, 1], [-5.4, -4], [-0.8, 1], [-0.8, 9]], [[0.4, 9], [0.4, -2.6], [5.4, -9], [10.4, -2.6], [10.4, 9]]],
		[[[3.6, 9], [3.6, 2.6], [7.2, 2.6], [7.2, 9]], [[-6.8, 5.4], [-6.8, 2.2], [-4, 2.2], [-4, 5.4]]]],
	# Two towers with battlements and the wall between.
	"castle": [[[[-10, 9.5], [-10, -9.5], [-7.7, -9.5], [-7.7, -6.8], [-6.2, -6.8], [-6.2, -9.5], [-3.9, -9.5], [-3.9, -1.6], [3.9, -1.6], [3.9, -9.5], [6.2, -9.5], [6.2, -6.8], [7.7, -6.8], [7.7, -9.5], [10, -9.5], [10, 9.5]]],
		[[[-2.4, 9.5], [-2.4, 4.6], [0, 2.2], [2.4, 4.6], [2.4, 9.5]]]],
	"stash": [[[[-9.5, 8], [-9.5, -3.4], [-7, -8], [7, -8], [9.5, -3.4], [9.5, 8]]],
		[[[-9.5, -1.8], [-2.4, -1.8], [-2.4, 2.6], [2.4, 2.6], [2.4, -1.8], [9.5, -1.8], [9.5, -0.2], [3.9, -0.2], [3.9, 4.2], [-3.9, 4.2], [-3.9, -0.2], [-9.5, -0.2]]]],
	# A pack with its flap and buckle, a loop on top.
	"fallen": [[[[-7.6, 10], [-8.6, 8], [-8, -3], [-5.4, -6.6], [-3, -7], [-3, -10], [3, -10], [3, -7], [5.4, -6.6], [8, -3], [8.6, 8], [7.6, 10]]],
		[[[-8, 0], [-1.6, 1.8], [-1.6, 0.4], [1.6, 0.4], [1.6, 1.8], [8, 0], [8, 1.9], [1.6, 3.8], [1.6, 5.4], [-1.6, 5.4], [-1.6, 3.8], [-8, 1.9]]]],
	# A horned skull.
	"boss": [[[[-5.6, -5], [-8.4, -6.4], [-9.6, -10], [-10.6, -4.6], [-7.2, -0.6], [-7, 2.6], [-4.4, 4.6], [-4.2, 9], [4.2, 9], [4.4, 4.6], [7, 2.6], [7.2, -0.6], [10.6, -4.6], [9.6, -10], [8.4, -6.4], [5.6, -5], [2.6, -6.4], [-2.6, -6.4]]],
		[[[-5.2, -1.6], [-1.6, -0.2], [-2, 2.8], [-4.8, 2.2]], [[5.2, -1.6], [1.6, -0.2], [2, 2.8], [4.8, 2.2]], [[-1.9, 9], [-1.9, 6], [-0.8, 6], [-0.8, 9]], [[0.8, 9], [0.8, 6], [1.9, 6], [1.9, 9]]]],
	# A thief's mask.
	"robber": [[[[-10.4, -5.4], [-5, -6], [0, -3.4], [5, -6], [10.4, -5.4], [9.6, 1.6], [6.4, 6], [2.6, 5], [0, 2], [-2.6, 5], [-6.4, 6], [-9.6, 1.6]]],
		[[[-7.6, -1.6], [-4.6, -2.8], [-2, 0], [-5, 2]], [[7.6, -1.6], [4.6, -2.8], [2, 0], [5, 2]]]],
	# A pennant on its pole.
	"pin": [[[[-6.4, 10], [-6.4, -10], [-3.8, -10], [-3.8, -9], [9.6, -4.4], [-3.8, 0.8], [-3.8, 10]]], []],
	"heart": [[[[0, 9], [-9, 0], [-9.6, -4.4], [-6.8, -8], [-3, -8], [0, -4.8], [3, -8], [6.8, -8], [9.6, -4.4], [9, 0]]], []],
	# Two people side by side.
	"friend": [[[[-7.4, -7.6], [-5, -9.6], [-2.6, -7.6], [-2.6, -4.6], [-5, -2.8], [-7.4, -4.6]], [[2.6, -7.6], [5, -9.6], [7.4, -7.6], [7.4, -4.6], [5, -2.8], [2.6, -4.6]],
		[[-9.6, 9.6], [-9.2, 0.6], [-7, -1.4], [-3, -1.4], [-0.9, 0.6], [-0.7, 9.6]], [[0.7, 9.6], [0.9, 0.6], [3, -1.4], [7, -1.4], [9.2, 0.6], [9.6, 9.6]]], []],
	# A flame in a bowl.
	"beacon": [[[[0, -10.4], [3.8, -4.6], [4, -1], [2, 1.4], [-2, 1.4], [-4, -1], [-3, -4.8]], [[-8, 2.8], [8, 2.8], [4.4, 7.4], [4.4, 9.6], [-4.4, 9.6], [-4.4, 7.4]]], []],
	# A tied sack.
	"pack": [[[[-3.6, -9], [3.6, -9], [2.2, -4.6], [6.8, 0], [8, 5.4], [5.6, 9], [-5.6, 9], [-8, 5.4], [-6.8, 0], [-2.2, -4.6]]], [[[-3.4, -4.6], [3.4, -4.6], [3.4, -3], [-3.4, -3]]]],
}


static func kind_of(kind: String) -> String:
	return SAME.get(kind, kind)


static func has(kind: String) -> bool:
	return kind_of(kind) in KINDS


## `r` is half the sign's width. `ringed`: the one of its kind that matters (the nearest gate).
static func draw(on: CanvasItem, kind: String, at: Vector2, r: float, light := LIGHT, dark := DARK, ringed := false) -> void:
	var k := r / 10.0
	var w := maxf(r * 0.22, 1.4)
	if ringed:
		on.draw_circle(at, r * 1.75, dark, true, -1.0, true)
		on.draw_arc(at, r * 1.75, 0, TAU, 40, light, maxf(r * 0.2, 1.4), true)
	kind = kind_of(kind)
	match kind:
		"quest":
			var star := PackedVector2Array()
			for i in 10:
				star.append(at + Vector2.UP.rotated(TAU * i / 10.0) * r * (1.25 if i % 2 == 0 else 0.56))
			_edge(on, star, dark, w * 2.4)
			on.draw_colored_polygon(star, STAR if light == LIGHT else light)
		"treasure":
			TreasureMaps.draw_x(on, at, r * 0.95, light, dark)
		"land":      # a key, as on the map of the town
			for pass_i in 2:
				var c := dark if pass_i == 0 else light
				var t := 3.0 * k + (w * 2.0 if pass_i == 0 else 0.0)
				on.draw_arc(at + Vector2(-5, 0) * k, 3.7 * k, 0, TAU, 24, c, t, true)
				for l: Array in [[-1.4, 0, 10, 0], [8.4, 0, 8.4, 5.4], [4, 0, 4, 4.4]]:
					on.draw_line(at + Vector2(l[0], l[1]) * k, at + Vector2(l[2], l[3]) * k, c, t, true)
		"secret":
			var hook := PackedVector2Array()
			for p: Vector2 in [Vector2(-5, -4), Vector2(-4.2, -7.4), Vector2(0, -9), Vector2(4.4, -7.2), Vector2(5, -3.6), Vector2(2.4, -0.8), Vector2(0, 1), Vector2(0, 4)]:
				hook.append(at + p * k)
			for pass_i in 2:
				var grow := w if pass_i == 0 else 0.0
				var c := dark if pass_i == 0 else light
				on.draw_polyline(hook, c, 3.4 * k + grow * 2.0, true)
				on.draw_circle(at + Vector2(0, 8.4) * k, 2.1 * k + grow, c, true, -1.0, true)
		_:
			if not SHAPES.has(kind):
				UiTheme.draw_diamond(on, at, r * 0.8 + w, dark)
				UiTheme.draw_diamond(on, at, r * 0.8, light)
				return
			for piece: Array in SHAPES[kind][0]:
				_edge(on, _at(piece, at, k), dark, w * 2.0)
			for piece: Array in SHAPES[kind][0]:
				on.draw_colored_polygon(_at(piece, at, k), light)
			for piece: Array in SHAPES[kind][1]:
				on.draw_colored_polygon(_at(piece, at, k), dark)


static func _at(piece: Array, at: Vector2, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in piece:
		out.append(at + Vector2(p[0], p[1]) * k)
	return out


static func _edge(on: CanvasItem, pts: PackedVector2Array, c: Color, w: float) -> void:
	var line := pts.duplicate()
	line.append(pts[0])
	line.append(pts[1])
	on.draw_polyline(line, c, w, true)

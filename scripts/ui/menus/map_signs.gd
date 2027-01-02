extends RefCounted
## The small signs that say what a place in town is for: on the map's sheet, beside its name in the list, and so
## without reading. Drawn, so they are sharp at any size.

const INK := Color(0.22, 0.14, 0.10)
const PAPER := Color(0.96, 0.90, 0.74)
## The first of these get their names on the sheet first.
const FIRST := ["cave", "inn", "shrine", "own", "exchange", "stash", "smithy", "apothecary", "cathedral", "moonwell", "duel", "cartographer", "armory",
	"runesmith", "tavern", "bakery", "fletcher", "tailor", "scribe", "vault", "bath", "stable", "warden", "lookout", "yard", "camp", "bunkhouse", "board"]
## Places with no house of their own: how their sign begins -> what they are.
const OPEN_AIR := {"Shrine": "shrine", "The Moonwell": "moonwell", "Duel Ring": "duel", "The Lookout": "lookout", "Training Yard": "yard",
	"Wanderers' Camp": "camp", "Bounties": "board", "Stables": "stable", "Cathedral": "cathedral"}


static func has(kind: String) -> bool:
	return kind in FIRST


static func rank(kind: String) -> int:
	var i := FIRST.find(kind)
	return i if i >= 0 else 99


## `r` is half the sign's width.
static func draw(on: CanvasItem, kind: String, at: Vector2, r: float, lit := false) -> void:
	on.draw_circle(at + Vector2(0, r * 0.14), r * 1.08, Color(0.12, 0.08, 0.05, 0.45), true, -1.0, true)
	on.draw_circle(at, r, UiTheme.C.gold_bright if lit else PAPER, true, -1.0, true)
	on.draw_circle(at, r, INK, false, maxf(r * 0.14, 1.0), true)
	var k := r / 10.0
	var w := maxf(1.5 * k, 1.1)
	var red := Color(0.62, 0.16, 0.12)
	var line := func(pts: Array, c := INK, wide := 1.0) -> void:
		on.draw_polyline(PackedVector2Array(pts.map(func(p: Array) -> Vector2: return at + Vector2(p[0], p[1]) * k)), c, w * wide, true)
	var fill := func(pts: Array, c := INK) -> void:
		on.draw_colored_polygon(PackedVector2Array(pts.map(func(p: Array) -> Vector2: return at + Vector2(p[0], p[1]) * k)), c)
	var dot := func(x: float, y: float, rr: float, c := INK) -> void:
		on.draw_circle(at + Vector2(x, y) * k, rr * k, c, true, -1.0, true)
	match kind:
		"inn", "bunkhouse":      # a bed
			line.call([[-6.5, -4.5], [-6.5, 5]], INK, 1.2)
			line.call([[6.5, 0], [6.5, 5]], INK, 1.2)
			fill.call([[-6.5, 0], [6.5, 0], [6.5, 3], [-6.5, 3]], red if kind == "inn" else INK)
			dot.call(-3.6, -1.9, 1.9)
		"shrine":      # a flame in a bowl
			fill.call([[0, -7.5], [2.8, -3.2], [3, -0.6], [1.4, 1.2], [-1.4, 1.2], [-3, -0.6], [-2.2, -3.4]], Color(0.85, 0.42, 0.10))
			fill.call([[-5.8, 1.8], [5.8, 1.8], [3, 5.6], [-3, 5.6]])
		"cave":      # a dark arch
			fill.call([[-5.6, 6], [-5.2, -1], [-2.6, -5.4], [0.4, -7], [3.4, -4.6], [5.2, -0.4], [5.6, 6]])
			fill.call([[-1.6, 6], [-0.6, 0.5], [1.6, 6]], Color(0.90, 0.74, 0.44))
		"own":      # a key
			on.draw_circle(at + Vector2(-3.4, 0) * k, 2.7 * k, red, false, w * 1.2, true)
			line.call([[-0.8, 0], [6.6, 0], [6.6, 3]], red, 1.2)
			line.call([[3.8, 0], [3.8, 2.4]], red, 1.2)
		"exchange":      # coins
			for c: Array in [[-2.4, 2.2], [2.8, 2.4], [0.2, -2.6]]:
				dot.call(c[0], c[1], 3.4, Color(0.84, 0.60, 0.16))
				on.draw_circle(at + Vector2(c[0], c[1]) * k, 3.4 * k, INK, false, w * 0.7, true)
		"stash", "vault":      # a chest; a cut stone
			if kind == "stash":
				fill.call([[-6, -0.6], [6, -0.6], [6, 5], [-6, 5]], Color(0.55, 0.34, 0.18))
				fill.call([[-6, -1.4], [-5, -4.6], [5, -4.6], [6, -1.4]], Color(0.55, 0.34, 0.18))
				line.call([[-6, -1], [6, -1]])
				dot.call(0, 0, 1.4, Color(0.88, 0.70, 0.26))
			else:
				fill.call([[-3.6, -4.6], [3.6, -4.6], [6.4, -1.2], [0, 6.2], [-6.4, -1.2]], Color(0.42, 0.26, 0.58))
				line.call([[-6.4, -1.2], [6.4, -1.2], [0, 6.2], [-2.2, -1.2], [0, -4.6], [2.2, -1.2], [0, 6.2]], PAPER, 0.6)
		"smithy":      # an anvil
			fill.call([[-7, -3.6], [6.4, -3.6], [6.4, -0.8], [2.4, 0.8], [2.2, 2.8], [4.6, 5], [-4.2, 5], [-1.8, 2.8], [-2, 0.8], [-4.6, -0.4]])
		"armory":      # a shield
			fill.call([[-5.4, -5], [0, -6.4], [5.4, -5], [5, 1], [0, 6.6], [-5, 1]], Color(0.32, 0.40, 0.56))
			line.call([[0, -6], [0, 6]], PAPER, 0.8)
			line.call([[-5, -1], [5, -1]], PAPER, 0.8)
		"fletcher":      # a bow and its arrow
			line.call([[-2, -6.6], [1.8, -4], [3.2, 0], [1.8, 4], [-2, 6.6]], INK, 1.1)
			line.call([[-2, -6.6], [-2, 6.6]], INK, 0.6)
			line.call([[-5.6, 0], [6.8, 0]], red)
			line.call([[4.6, -2], [6.8, 0], [4.6, 2]], red)
		"tailor":      # a needle and its thread
			line.call([[-5.2, 5.4], [3.6, -3.8]], INK, 1.3)
			on.draw_circle(at + Vector2(4.4, -4.6) * k, 1.6 * k, INK, false, w * 0.9, true)
			line.call([[4.4, -4.6], [1.0, -6.6], [-3.6, -5.2], [-4.4, -2.0], [-0.6, 0.2], [3.4, 0.6], [5.6, 3.2], [3.2, 6.2]], red)
		"apothecary":      # a flask
			fill.call([[-1.5, -6.2], [1.5, -6.2], [1.5, -1.8], [5.6, 4.4], [4.4, 6], [-4.4, 6], [-5.6, 4.4], [-1.5, -1.8]], Color(0.30, 0.52, 0.26))
			line.call([[-2.6, -6.4], [2.6, -6.4]], INK, 1.2)
		"cathedral":      # a rose window
			on.draw_circle(at, 5.4 * k, Color(0.24, 0.36, 0.58), true, -1.0, true)
			for i in 6:
				var d := Vector2.from_angle(TAU * i / 6.0) * 3.1
				dot.call(d.x, d.y, 1.35, Color(0.93, 0.78, 0.36))
			dot.call(0, 0, 1.3, red)
		"moonwell":      # a crescent
			dot.call(0, 0, 5.8, Color(0.24, 0.42, 0.58))
			dot.call(2.6, -1.4, 4.8, PAPER)
		"duel":      # crossed blades
			line.call([[-5, 5], [5, -5]], red, 1.3)
			line.call([[5, 5], [-5, -5]], red, 1.3)
			line.call([[-5, 1.8], [-1.8, 5]], INK)
			line.call([[5, 1.8], [1.8, 5]], INK)
		"cartographer":      # a compass rose
			fill.call([[0, -6.8], [1.7, 0], [0, 6.8], [-1.7, 0]])
			fill.call([[-6.8, 0], [0, -1.7], [6.8, 0], [0, 1.7]], red)
		"runesmith":      # a rune
			line.call([[-2.6, 6], [-2.6, -6], [3.4, -1.6], [-2.6, 1.6]], Color(0.45, 0.24, 0.55), 1.3)
		"tavern":      # a mug
			fill.call([[-4.8, -3.6], [2.4, -3.6], [2.4, 5.4], [-4.8, 5.4]], Color(0.72, 0.46, 0.16))
			line.call([[2.4, -1.8], [5.8, -1.8], [5.8, 3.2], [2.4, 3.2]], INK)
			for x: float in [-3.6, -1.2, 1.2]:
				dot.call(x, -4.2, 1.7, Color(1, 0.98, 0.9))
			line.call([[-4.8, -3.6], [-4.8, 5.4], [2.4, 5.4], [2.4, -3.6]], INK, 0.8)
		"bakery":      # a loaf
			fill.call([[-6.4, 3.6], [-6.8, 0], [-4.6, -3], [0, -4], [4.6, -3], [6.8, 0], [6.4, 3.6]], Color(0.76, 0.48, 0.20))
			for x: float in [-3.4, 0.2, 3.8]:
				line.call([[x - 0.8, 0.6], [x + 0.8, -2.4]], PAPER)
		"scribe":      # an open book
			fill.call([[0, -2.6], [-6.6, -4], [-6.6, 3.6], [0, 5]], Color(0.30, 0.42, 0.62))
			fill.call([[0, -2.6], [6.6, -4], [6.6, 3.6], [0, 5]], Color(0.38, 0.50, 0.70))
			line.call([[0, -2.6], [0, 5]], PAPER)
		"bath":      # steam over water
			for x: float in [-3.4, 0.0, 3.4]:
				line.call([[x, 0.6], [x + 1.1, -1.6], [x - 1.1, -3.8], [x, -6]], Color(0.24, 0.46, 0.52))
			line.call([[-6, 3.2], [-3, 4.8], [0, 3.2], [3, 4.8], [6, 3.2]], Color(0.24, 0.46, 0.52), 1.3)
		"stable":      # a horseshoe
			line.call([[-3.2, 5.4], [-4.8, 0.6], [-3.8, -3.8], [0, -5.6], [3.8, -3.8], [4.8, 0.6], [3.2, 5.4]], INK, 1.6)
		"warden":      # a lantern
			fill.call([[-3, -2.6], [3, -2.6], [3.6, 4.4], [-3.6, 4.4]], Color(0.92, 0.70, 0.26))
			line.call([[-3, -2.6], [3, -2.6], [3.6, 4.4], [-3.6, 4.4], [-3, -2.6], [0, -6], [3, -2.6]], INK)
		"lookout":      # a spyglass
			line.call([[-6, 3.4], [-1, 0.6]], INK, 1.6)
			line.call([[-1, 0.6], [5.6, -3.2]], INK, 2.8)
			line.call([[0, 1], [-2, 6]], INK, 0.8)
			line.call([[0, 1], [2.4, 6]], INK, 0.8)
		"yard":      # a target
			dot.call(0, 0, 5.8, red)
			dot.call(0, 0, 3.8, PAPER)
			dot.call(0, 0, 1.9, red)
		"camp":      # a tent
			fill.call([[-6.4, 4.6], [0, -5.4], [6.4, 4.6]], Color(0.66, 0.44, 0.24))
			fill.call([[-1.7, 4.6], [0, -0.6], [1.7, 4.6]])
		"board":      # a nailed-up notice
			fill.call([[-4.4, -5], [4.4, -5], [4.4, 5], [-4.4, 5]], Color(0.62, 0.44, 0.26))
			for y: float in [-2.4, 0.2, 2.8]:
				line.call([[-2.6, y], [2.6, y]], PAPER)

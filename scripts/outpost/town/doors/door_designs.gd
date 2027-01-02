extends RefCounted
## What every door in town looks like, by who lives or works behind it
## (the building's trade_look), and the joinery that makes it.
##
## A design:
##   top     flat, low (a shallow arch), round, point, ogee, tudor
##   make    boards, planks (level), herring, panel, rays, logs, plate, patch
##   wood    bare wood colour       paint   colour, or none for bare wood
##   metal   iron or brass          hinge   spear, fleur, curl, leaf, plain
##   motif   the carved picture     shape   round, shield, lozenge, arch, square, none
##   at      height of the picture  size    how big
##   band    carved border: 0 plait 1 vine 2 waves 3 lozenge 4 rope 5 chip 6 scales 7 wheat
##   trim    colour of picture and border ("" = the wood)
##   pull    ring, latch, knob, bar, antler, rope
##   extra   list: studs, lattice, slot, catflap, wreath, light, slit, bell, shoe, plates, knocker
##   pair    two leaves
## Anything left out is rolled from the house's name, so the unlisted differ too.

const DoorMesh := preload("res://scripts/outpost/town/doors/door_mesh.gd")
## Cells of art/textures/doors/motifs.png, in the order of tools/sculpt/door_motifs.py.
const MOTIFS := ["wheat", "scissors", "sunflower", "quill", "bow", "scales", "campfire", "rune",
	"anvil", "shield", "key", "windmill", "shirt", "moon", "stein", "lotus",
	"compass", "eye", "sun", "horse", "tower", "lantern", "fish", "flowers",
	"axe", "mushrooms", "bee", "amphora", "thread", "planet", "dove", "candle",
	"apple", "mountain", "harp", "palette", "gargoyle", "stag", "cat", "clock",
	"acorn", "oak_leaf", "owl", "fruit_tree", "swords", "leaves", "stars", "pine"]

const IRON := Color(0.40, 0.40, 0.43)
const BRASS := Color(0.86, 0.66, 0.34)

const LOOKS := {
	"baker": {"top": "round", "make": "boards", "wood": Color(0.66, 0.47, 0.29), "paint": Color(0.80, 0.52, 0.22), "metal": "iron", "hinge": "curl", "motif": "wheat", "shape": "round", "band": 7, "trim": Color(0.90, 0.76, 0.46), "pull": "ring", "at": 1.62, "size": 0.94},
	"tailor": {"top": "ogee", "make": "panel", "wood": Color(0.5, 0.33, 0.23), "paint": Color(0.50, 0.26, 0.44), "metal": "brass", "hinge": "fleur", "motif": "scissors", "shape": "round", "band": 0, "trim": Color(0.86, 0.70, 0.62), "pull": "knob"},
	"herbalist": {"top": "round", "make": "boards", "wood": Color(0.52, 0.4, 0.27), "paint": Color(0.42, 0.56, 0.42), "metal": "brass", "hinge": "leaf", "motif": "flowers", "shape": "round", "band": 1, "pull": "knob"},
	"scribe": {"top": "low", "make": "panel", "wood": Color(0.42, 0.27, 0.18), "paint": Color(0.17, 0.27, 0.42), "metal": "brass", "hinge": "fleur", "motif": "quill", "shape": "arch", "band": 3, "trim": Color(0.80, 0.68, 0.42), "pull": "knob", "extra": ["slot"]},
	"fletcher": {"top": "point", "make": "herring", "wood": Color(0.60, 0.44, 0.28), "metal": "iron", "hinge": "spear", "motif": "bow", "shape": "shield", "band": 5, "pull": "ring", "trim": Color(0.36, 0.48, 0.34)},
	"exchange": {"top": "low", "make": "panel", "wood": Color(0.44, 0.27, 0.17), "metal": "brass", "hinge": "fleur", "motif": "scales", "shape": "round", "band": 3, "pull": "ring", "pair": true, "extra": ["studs"], "trim": Color(0.74, 0.55, 0.28)},
	"inn": {"top": "round", "make": "boards", "wood": Color(0.50, 0.32, 0.19), "paint": Color(0.60, 0.20, 0.15), "metal": "iron", "hinge": "curl", "motif": "campfire", "shape": "round", "band": 0, "pull": "ring", "extra": ["light"], "trim": Color(0.88, 0.62, 0.30), "at": 1.34},
	"runesmith": {"top": "point", "make": "rays", "wood": Color(0.30, 0.25, 0.28), "metal": "iron", "hinge": "spear", "motif": "rune", "shape": "lozenge", "band": 5, "pull": "ring", "trim": Color(0.42, 0.52, 0.68)},
	"smith": {"top": "low", "make": "boards", "wood": Color(0.33, 0.24, 0.19), "metal": "iron", "hinge": "spear", "motif": "anvil", "shape": "square", "band": 5, "pull": "bar", "extra": ["studs", "plates"], "trim": Color(0.46, 0.30, 0.2)},
	"armourer": {"top": "tudor", "make": "plate", "wood": Color(0.36, 0.26, 0.19), "metal": "iron", "hinge": "plain", "motif": "shield", "shape": "shield", "band": 3, "pull": "ring", "extra": ["studs"], "trim": Color(0.22, 0.33, 0.50), "size": 0.92},
	"stash": {"top": "low", "make": "boards", "wood": Color(0.38, 0.28, 0.2), "metal": "iron", "hinge": "plain", "motif": "key", "shape": "round", "band": 4, "pull": "bar", "extra": ["lattice", "studs"], "trim": Color(0.58, 0.42, 0.24)},
	"miller": {"top": "low", "make": "boards", "wood": Color(0.62, 0.5, 0.36), "metal": "iron", "hinge": "curl", "motif": "windmill", "shape": "round", "band": 7, "pull": "latch", "pair": true, "trim": Color(0.84, 0.78, 0.64)},
	"bunk_laundry": {"top": "flat", "make": "boards", "wood": Color(0.56, 0.42, 0.28), "paint": Color(0.44, 0.58, 0.62), "metal": "iron", "hinge": "plain", "motif": "shirt", "shape": "square", "band": 4, "pull": "latch", "trim": Color(0.88, 0.84, 0.74)},
	"bunk_sod": {"top": "low", "make": "planks", "wood": Color(0.44, 0.34, 0.24), "metal": "iron", "hinge": "spear", "motif": "moon", "shape": "round", "band": 5, "pull": "rope", "trim": Color(0.50, 0.55, 0.34)},
	"tavern": {"top": "tudor", "make": "boards", "wood": Color(0.52, 0.34, 0.2), "paint": Color(0.26, 0.42, 0.28), "metal": "brass", "hinge": "curl", "motif": "stein", "shape": "round", "band": 4, "pull": "bar", "extra": ["light"], "trim": Color(0.88, 0.68, 0.34), "at": 1.3},
	"baths": {"top": "ogee", "pair": true, "make": "panel", "wood": Color(0.5, 0.4, 0.3), "paint": Color(0.18, 0.47, 0.50), "metal": "brass", "hinge": "leaf", "motif": "lotus", "shape": "round", "band": 2, "pull": "ring", "trim": Color(0.86, 0.80, 0.66)},
	"cartographer": {"top": "round", "make": "boards", "wood": Color(0.46, 0.31, 0.2), "paint": Color(0.20, 0.32, 0.47), "metal": "brass", "hinge": "spear", "motif": "compass", "shape": "round", "band": 4, "pull": "knob", "pair": true, "trim": Color(0.86, 0.74, 0.5)},
	"vault": {"top": "flat", "make": "plate", "wood": Color(0.27, 0.23, 0.25), "metal": "iron", "hinge": "plain", "motif": "eye", "shape": "lozenge", "band": 3, "pull": "bar", "extra": ["studs", "slit", "plates"], "trim": Color(0.46, 0.34, 0.60), "at": 1.38},
	"chapel": {"top": "point", "make": "boards", "wood": Color(0.42, 0.28, 0.18), "metal": "iron", "hinge": "fleur", "motif": "sun", "shape": "round", "band": 1, "pull": "ring", "pair": true, "trim": Color(0.82, 0.64, 0.32)},
	"stables": {"top": "flat", "make": "planks", "wood": Color(0.55, 0.42, 0.29), "metal": "iron", "hinge": "plain", "motif": "horse", "shape": "arch", "band": 4, "pull": "latch", "extra": ["shoe"], "trim": Color(0.62, 0.26, 0.18)},
	"wardens": {"top": "point", "make": "boards", "wood": Color(0.36, 0.29, 0.23), "metal": "iron", "hinge": "spear", "motif": "tower", "shape": "shield", "band": 3, "pull": "ring", "extra": ["lattice", "slit"], "trim": Color(0.36, 0.44, 0.34), "at": 1.3},
	"lamplighter": {"top": "low", "make": "boards", "wood": Color(0.46, 0.34, 0.24), "paint": Color(0.17, 0.20, 0.31), "metal": "brass", "hinge": "curl", "motif": "lantern", "shape": "arch", "band": 3, "pull": "knob", "extra": ["light"], "trim": Color(0.92, 0.72, 0.36), "at": 1.3},
	"fisher": {"top": "low", "make": "planks", "wood": Color(0.52, 0.5, 0.46), "paint": Color(0.33, 0.50, 0.56), "metal": "iron", "hinge": "plain", "motif": "fish", "shape": "round", "band": 2, "pull": "rope", "trim": Color(0.82, 0.78, 0.66)},
	"gardener": {"top": "round", "make": "boards", "wood": Color(0.56, 0.42, 0.28), "paint": Color(0.36, 0.52, 0.30), "metal": "iron", "hinge": "leaf", "motif": "sunflower", "shape": "round", "band": 1, "pull": "latch", "extra": ["wreath"], "trim": Color(0.90, 0.72, 0.34)},
	"woodcutter": {"top": "flat", "make": "logs", "wood": Color(0.56, 0.4, 0.26), "metal": "iron", "hinge": "plain", "motif": "axe", "shape": "round", "band": 5, "pull": "antler", "trim": Color(0.72, 0.55, 0.36)},
	"mushrooms": {"top": "round", "make": "rays", "wood": Color(0.5, 0.36, 0.26), "paint": Color(0.63, 0.24, 0.20), "metal": "brass", "hinge": "leaf", "motif": "mushrooms", "shape": "round", "band": 1, "pull": "knob", "trim": Color(0.90, 0.84, 0.70)},
	"beekeeper": {"top": "low", "make": "boards", "wood": Color(0.62, 0.45, 0.26), "paint": Color(0.84, 0.62, 0.24), "metal": "iron", "hinge": "curl", "motif": "bee", "shape": "hex", "band": 1, "pull": "latch", "trim": Color(0.44, 0.28, 0.15)},
	"potter": {"top": "round", "make": "panel", "wood": Color(0.54, 0.38, 0.26), "paint": Color(0.70, 0.38, 0.25), "metal": "iron", "hinge": "curl", "motif": "amphora", "shape": "arch", "band": 5, "pull": "knob", "trim": Color(0.88, 0.76, 0.56)},
	"quilter": {"top": "low", "make": "patch", "wood": Color(0.54, 0.4, 0.28), "metal": "brass", "hinge": "fleur", "motif": "thread", "shape": "round", "band": 0, "pull": "knob", "trim": Color(0.88, 0.80, 0.66)},
	"stargazer": {"top": "point", "make": "rays", "wood": Color(0.4, 0.3, 0.26), "paint": Color(0.20, 0.23, 0.44), "metal": "brass", "hinge": "spear", "motif": "stars", "shape": "round", "band": 3, "pull": "ring", "trim": Color(0.86, 0.78, 0.54), "at": 1.66},
	"birds": {"top": "round", "make": "boards", "wood": Color(0.58, 0.44, 0.3), "paint": Color(0.34, 0.58, 0.60), "metal": "iron", "hinge": "curl", "motif": "dove", "shape": "round", "band": 1, "pull": "latch", "trim": Color(0.92, 0.88, 0.76)},
	"candles": {"top": "ogee", "make": "boards", "wood": Color(0.48, 0.33, 0.22), "metal": "brass", "hinge": "spear", "motif": "candle", "shape": "arch", "band": 4, "pull": "ring", "extra": ["light"], "trim": Color(0.88, 0.74, 0.48), "at": 1.3},
	"cider": {"top": "low", "make": "herring", "wood": Color(0.54, 0.38, 0.25), "paint": Color(0.50, 0.58, 0.32), "metal": "iron", "hinge": "leaf", "motif": "apple", "shape": "round", "band": 1, "pull": "ring", "trim": Color(0.70, 0.24, 0.18)},
	"adventurer": {"top": "tudor", "make": "boards", "wood": Color(0.42, 0.29, 0.2), "metal": "iron", "hinge": "spear", "motif": "swords", "shape": "shield", "band": 0, "pull": "ring", "extra": ["studs", "knocker"], "trim": Color(0.58, 0.18, 0.15)},
	"musician": {"top": "ogee", "make": "boards", "wood": Color(0.52, 0.34, 0.22), "paint": Color(0.47, 0.38, 0.58), "metal": "brass", "hinge": "fleur", "motif": "harp", "shape": "arch", "band": 2, "pull": "knob", "extra": ["bell"], "trim": Color(0.90, 0.78, 0.52)},
	"painter": {"top": "low", "make": "daubs", "wood": Color(0.6, 0.47, 0.34), "metal": "iron", "hinge": "curl", "motif": "palette", "shape": "round", "band": 6, "pull": "knob", "trim": Color(0.92, 0.86, 0.74)},
	"carver": {"top": "point", "make": "panel", "wood": Color(0.45, 0.32, 0.22), "metal": "iron", "hinge": "fleur", "motif": "gargoyle", "shape": "square", "band": 0, "pull": "ring", "extra": ["knocker"], "size": 0.98},
	"hunter": {"top": "flat", "make": "logs", "wood": Color(0.44, 0.33, 0.24), "metal": "iron", "hinge": "plain", "motif": "stag", "shape": "round", "band": 5, "pull": "antler", "trim": Color(0.66, 0.56, 0.42)},
	"cats": {"top": "round", "make": "boards", "wood": Color(0.56, 0.4, 0.28), "paint": Color(0.80, 0.50, 0.46), "metal": "brass", "hinge": "curl", "motif": "cat", "shape": "round", "band": 6, "pull": "knob", "extra": ["catflap"], "trim": Color(0.94, 0.86, 0.72), "at": 1.7},
	"clocks": {"top": "low", "make": "panel", "wood": Color(0.44, 0.28, 0.18), "paint": Color(0.20, 0.36, 0.34), "metal": "brass", "hinge": "fleur", "motif": "clock", "shape": "square", "band": 3, "pull": "knob", "extra": ["bell"], "trim": Color(0.86, 0.70, 0.40)},
	# doors along the inn's upstairs passage
	"room_1": {"top": "low", "make": "boards", "wood": Color(0.52, 0.36, 0.23), "metal": "iron", "hinge": "plain", "motif": "acorn", "shape": "round", "pull": "knob", "at": 1.5, "size": 0.62, "trim": Color(0.76, 0.58, 0.32), "band": 4},
	"room_2": {"top": "low", "make": "panel", "wood": Color(0.48, 0.33, 0.22), "metal": "iron", "hinge": "curl", "motif": "owl", "shape": "round", "pull": "latch", "at": 1.5, "size": 0.62, "trim": Color(0.50, 0.58, 0.52), "band": 4},
	"room_3": {"top": "low", "make": "boards", "wood": Color(0.5, 0.34, 0.22), "metal": "iron", "hinge": "leaf", "motif": "moon", "shape": "round", "pull": "ring", "at": 1.5, "size": 0.62, "trim": Color(0.38, 0.44, 0.60), "band": 4},
}
## For everyone else (homesteads, the hamlet beyond the Wall).
const PAINTS := [Color(0.55, 0.2, 0.16), Color(0.22, 0.36, 0.5), Color(0.33, 0.46, 0.3), Color(0.72, 0.52, 0.24), Color(0.42, 0.3, 0.46), Color(0.24, 0.45, 0.45)]
const WOODS := [Color(0.56, 0.4, 0.26), Color(0.44, 0.3, 0.2), Color(0.5, 0.43, 0.35), Color(0.62, 0.47, 0.31)]
const DAUBS := [Color(0.72, 0.32, 0.24), Color(0.86, 0.68, 0.34), Color(0.28, 0.46, 0.56), Color(0.44, 0.56, 0.36), Color(0.60, 0.42, 0.58), Color(0.86, 0.80, 0.66), Color(0.80, 0.50, 0.32)]
const COMMON := ["oak_leaf", "fruit_tree", "pine", "mountain", "acorn", "leaves", "owl", "planet"]


## The design of a house, whole: what LOOKS leaves out is rolled from its name.
static func look(key: String, who: String) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(who) + 77
	var out := {
		"top": ["flat", "low", "round", "tudor", "point"][r.randi() % 5],
		"make": ["boards", "planks", "herring", "panel"][r.randi() % 4],
		"wood": WOODS[r.randi() % WOODS.size()],
		"paint": PAINTS[r.randi() % PAINTS.size()] if r.randf() < 0.55 else null,
		"metal": "iron", "hinge": ["spear", "curl", "leaf", "plain"][r.randi() % 4],
		"motif": COMMON[r.randi() % COMMON.size()], "shape": ["round", "arch", "lozenge"][r.randi() % 3],
		"band": r.randi() % 8, "trim": Color(0.8, 0.68, 0.48), "pull": ["ring", "latch", "knob"][r.randi() % 3],
		"at": 1.55, "size": 0.86, "extra": [], "pair": false}
	if LOOKS.has(key):
		out.paint = null
		out.merge(LOOKS[key], true)
	return out


## The underside of the doorway's head: half width c, height h at the crown.
## Points from right to left.
static func head(top: String, c: float, h: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	match top:
		"low":
			for k in 13:
				var x := c * (1.0 - k / 6.0)
				out.append(Vector2(x, h - 0.24 * (x / c) * (x / c)))
		"round":
			for k in 21:
				var a := PI * k / 20.0
				out.append(Vector2(cos(a) * c, h - minf(c, 0.8) + sin(a) * minf(c, 0.8)))
		"point":
			for k in 17:
				var t := absf(k / 8.0 - 1.0)
				out.append(Vector2(c * (1.0 - k / 8.0), h - 0.78 * (1.0 - sqrt(maxf(1.0 - t * t * 0.96, 0.0)) * 0.55 - (1.0 - t) * 0.45)))
		"ogee":
			for k in 25:
				var t := absf(k / 12.0 - 1.0)
				var s := 0.5 + 0.5 * cos(PI * t)
				out.append(Vector2(c * (1.0 - k / 12.0), h - 0.72 + 0.60 * pow(s, 0.7) + 0.12 * pow(maxf(0.0, 1.0 - t * 5.0), 1.5)))
		"tudor":
			for k in 17:
				var t := absf(k / 8.0 - 1.0)
				out.append(Vector2(c * (1.0 - k / 8.0), h - 0.14 * t - (0.3 * pow(maxf((t - 0.72) / 0.28, 0.0), 2.2))))
		_:
			out.append(Vector2(c, h))
			out.append(Vector2(-c, h))
	return out


static func _outline(curve: PackedVector2Array, y0: float) -> PackedVector2Array:
	var p := PackedVector2Array([Vector2(curve[-1].x, y0), Vector2(curve[0].x, y0)])
	p.append_array(curve)
	return p


## Draws the leaf that fills x0..x1 of a doorway `c` to each side, hinged at
## `hinge` (-1 left, +1 right). far = the plain stand-in for the distance.
static func leaf(m: DoorMesh, d: Dictionary, c: float, h: float, x0: float, x1: float, hinge: float, far := false) -> void:
	var whole := _outline(head(d.top, c, h), 0.075)
	var gap := 0.003      # no daylight round a shut door
	var parts := Geometry2D.intersect_polygons(whole, DoorMesh.rect(x0 + gap, 0, x1 - gap, 3.2))
	if parts.is_empty():
		return
	var shape: PackedVector2Array = parts[0]
	var shrunk := Geometry2D.offset_polygon(shape, -0.003)
	if not shrunk.is_empty():
		shape = shrunk[0]
	var wood: Color = d.wood
	var face: Color = DoorMesh.ink(d.paint, "paint") if d.paint is Color else DoorMesh.ink(wood, "wood")
	var trim: Color = d.trim if d.get("trim") is Color else wood.lightened(0.12)
	var trim_k := DoorMesh.ink(trim, "paint")
	var metal: Color = DoorMesh.ink(BRASS, "brass") if d.metal == "brass" else DoorMesh.ink(d.get("iron", IRON), "iron" if not d.has("iron") else "paint")
	var iron := DoorMesh.ink(d.get("iron", IRON), "iron" if not d.has("iron") else "paint")      # (iron: its own colour, rust and no shine)
	var bare := DoorMesh.ink(wood.darkened(0.12), "wood")
	var mid := (x0 + x1) * 0.5
	var wide := x1 - x0
	var cell := MOTIFS.find(d.motif)
	var size: float = minf(float(d.size), wide * (0.86 if wide < 1.0 else 0.6))
	var at := Vector2(mid, minf(float(d.at), h - size * 0.5 - 0.3))
	if far:
		m.slab(shape, 0.0, 0.05, face, 0.004)
		if d.shape != "none":
			m.slab(_plaque(d.shape, at, size), 0.05, 0.075, trim_k, 0.01, Vector2(0, 1), cell, _around(at, size), false)
		for y: float in [0.42, h - 0.72]:
			m.slab(DoorMesh.bar(Vector2(x0 if hinge < 0 else x1, y), Vector2(lerpf(x0, x1, 0.75) if hinge < 0 else lerpf(x1, x0, 0.75), y), 0.08), 0.05, 0.062, metal, 0.004, Vector2(1, 0), -1, Rect2(), false)
		return
	if d.make in ["boards", "planks", "herring", "rays", "logs", "daubs"]:      # tongues between the boards: no daylight through the joints
		m.slab(Geometry2D.offset_polygon(shape, -0.012)[0], 0.014, 0.026, DoorMesh.ink(wood.darkened(0.6), "wood"), 0.002)
	_body(m, d, shape, x0, x1, h, face, wood)
	var z := 0.05
	# --- the street side
	var extra: Array = d.extra
	if "lattice" in extra:
		_lattice(m, shape, z, iron)
	if "studs" in extra:
		_studs(m, d, shape, x0, x1, h, z, metal)
	if "plates" in extra:
		m.cut(DoorMesh.rect(x0 + 0.03, 0.09, x1 - 0.03, 0.4), shape, z, z + 0.008, iron, 0.004, Vector2(1, 0), -1, Rect2(), false)
		for k in 6:
			for y: float in [0.125, 0.365]:
				m.stud(Vector2(lerpf(x0 + 0.09, x1 - 0.09, k / 5.0), y), z + 0.008, 0.013, iron)
	if d.pair and hinge < 0.0:      # a strip that laps over the joint
		m.cut(DoorMesh.rect(x1 - 0.03, 0.09, x1 + 0.03, 3.2), _outline(head(d.top, c - 0.012, h - 0.012), 0.09), z - 0.01, z + 0.018, bare, 0.009)
	_hinges(m, d, shape, x0, x1, h, hinge, z, metal)
	# a carved belt at waist height (never across a pair's hinge straps)
	var y1 := at.y - size * 0.5 - 0.17
	if y1 > 0.62 and not d.pair and d.make != "patch":
		m.border(PackedVector2Array([Vector2(x0 + 0.05, y1), Vector2(x1 - 0.05, y1)]), 0.13, z + 0.016, d.band, trim_k, 0.016)
	if d.shape != "none":
		var rim := _plaque(d.shape, at, size + 0.09)
		m.cut(rim, shape, z, z + 0.026, DoorMesh.ink(wood.darkened(0.2), "wood"), 0.012, Vector2(1, 0), -1, Rect2(), false)
		m.cut(_plaque(d.shape, at, size), shape, z + 0.026, z + 0.042, trim_k, 0.006, Vector2(0, 1), cell, _around(at, size), false)
		for k in 4:
			var a := TAU * (k + 0.5) / 4.0
			if d.shape in ["round", "hex"]:
				m.stud(at + Vector2(cos(a), sin(a)) * (size * 0.5 + 0.023), z + 0.026, 0.014, metal)
	_pull(m, d, x1 - 0.15 if hinge < 0 else x0 + 0.15, -hinge, z, metal, iron)
	_extras(m, d, shape, at, size, x0, x1, h, hinge, z, metal, trim_k)
	_inside(m, d, shape, x0, x1, h, hinge, wood, face, metal, iron, trim_k)


## The room's side, as finished as the street's: a frame of stiles and rails that follows the arch, a carved
## belt, the house's picture above it, one of four fields below, a lock, a bolt and hinge plates.
static func _inside(m: DoorMesh, d: Dictionary, street: PackedVector2Array, x0: float, x1: float, h: float, hinge: float, wood: Color, face: Color, metal: Color, iron: Color, trim: Color) -> void:
	m.face_inside(x0, x1)
	var shape := DoorMesh.turned(street, x0, x1)
	var side := -hinge      # where the hinges are, seen from here
	var wide := x1 - x0
	var mid := (x0 + x1) * 0.5
	var s := 0.2 if wide > 1.0 else 0.13
	var z := 0.03
	var plated: bool = d.make == "plate"
	var frame_k := iron if plated else DoorMesh.ink(wood.darkened(0.06), "wood")
	var tone := func(c: Color) -> Color:
		var k := 1.0 + m.dice.randf_range(-0.07, 0.07)
		return Color(clampf(c.r * k, 0, 1), clampf(c.g * k, 0, 1), clampf(c.b * k, 0, 1), c.a)
	var hole: PackedVector2Array = Geometry2D.offset_polygon(shape, -s)[0]
	const LOW := 0.31
	const BELT := 0.86
	const OVER := 1.05
	for box: Array in [[x0, 0.0, x0 + s, 3.2, true], [x1 - s, 0.0, x1, 3.2, true], [x0 + s + 0.003, 0.0, x1 - s - 0.003, LOW, false],
			[x0 + s + 0.003, BELT, x1 - s - 0.003, OVER, false], [x0 + s + 0.003, 1.4, x1 - s - 0.003, 3.2, false]]:
		var piece := DoorMesh.rect(box[0], box[1], box[2], box[3])
		for g: PackedVector2Array in (Geometry2D.clip_polygons(piece, hole) if box[1] > 1.2 else [piece]):
			m.cut(g, shape, 0.0, z, tone.call(frame_k), 0.013, Vector2(0, 1) if box[4] else Vector2(1, 0), -1, Rect2(), false)
	m.border(PackedVector2Array([Vector2(x0 + s + 0.02, (BELT + OVER) * 0.5), Vector2(x1 - s - 0.02, (BELT + OVER) * 0.5)]), 0.12, z + 0.012, d.band, trim, 0.012)
	# --- the field below
	var a := Vector2(x0 + s, LOW)
	var b := Vector2(x1 - s, BELT)
	var c := (a + b) * 0.5
	match posmod(hash(String(d.motif) + String(d.make)), 4) if wide > 1.0 else 0:
		1:      # crossed braces with a boss where they meet
			for e: Array in [[a, b, 0.0], [Vector2(a.x, b.y), Vector2(b.x, a.y), 0.004]]:
				m.cut(DoorMesh.bar(e[0], e[1], 0.105), DoorMesh.rect(a.x, a.y, b.x, b.y), 0.0, 0.021 + e[2], tone.call(frame_k), 0.009, (e[1] as Vector2) - (e[0] as Vector2), -1, Rect2(), false)
			m.slab(DoorMesh.disc(c, 0.085, 8, 1.0, PI / 8.0), 0.02, 0.036, trim, 0.008, Vector2(1, 0), -1, Rect2(), false)
			m.stud(c, 0.036, 0.024, metal, 10)
		2:      # a raised lozenge in a sunk frame
			var r := (b - a) * 0.5 - Vector2(0.045, 0.045)
			for k: Array in [[1.0, 0.0, 0.016, face], [0.72, 0.016, 0.03, trim]]:
				var f: float = k[0]
				m.slab(PackedVector2Array([c + Vector2(-r.x * f, 0), c + Vector2(0, -r.y * f), c + Vector2(r.x * f, 0), c + Vector2(0, r.y * f)]), k[1], k[2], tone.call(k[3]), 0.012, Vector2(1, 0), -1, Rect2(), false)
			m.stud(c, 0.03, 0.022, metal, 10)
		3:      # three tall panels with round heads
			for k in 3:
				var w := (b.x - a.x) / 3.0
				var cx := a.x + w * (k + 0.5)
				var rr := w * 0.5 - 0.022
				var p := PackedVector2Array([Vector2(cx - rr, a.y + 0.03), Vector2(cx + rr, a.y + 0.03)])
				for j in 11:
					var t := PI * j / 10.0
					p.append(Vector2(cx + cos(t) * rr, b.y - 0.03 - rr + sin(t) * rr))
				m.slab(p, 0.0, 0.02, tone.call(face), 0.013, Vector2(0, 1), -1, Rect2(), false)
		_:      # two raised panels and the post between them
			m.slab(DoorMesh.rect(c.x - 0.035, a.y + 0.003, c.x + 0.035, b.y - 0.003), 0.0, z, tone.call(frame_k), 0.012, Vector2(0, 1), -1, Rect2(), false)
			for f: Array in [[a.x, c.x - 0.035], [c.x + 0.035, b.x]]:
				m.slab(DoorMesh.rect(f[0] + 0.03, a.y + 0.03, f[1] - 0.03, b.y - 0.03), 0.0, 0.02, tone.call(face), 0.015, Vector2(0, 1), -1, Rect2(), false)
	# --- the picture above, under whatever window the door has
	var roof := h - s
	for e: Array in [["light", 0.66], ["slit", 0.62]]:
		if e[0] in d.extra:
			roof = minf(roof, h - e[1])
	var size := minf(minf(float(d.size) * 0.85, b.x - a.x - 0.14), roof - OVER - 0.18)
	var at := Vector2(mid, (OVER + roof) * 0.5 if roof < h - s else minf(OVER + (roof - OVER) * 0.46, 1.62))
	if d.shape != "none" and size > 0.2:
		m.cut(_plaque(d.shape, at, size + 0.08), hole, 0.0, 0.024, DoorMesh.ink(wood.darkened(0.2), "wood"), 0.011, Vector2(1, 0), -1, Rect2(), false)
		m.cut(_plaque(d.shape, at, size), hole, 0.024, 0.038, trim, 0.006, Vector2(0, 1), MOTIFS.find(d.motif), _around(at, size), false)
	var own := d.duplicate()
	for e: Array in [[["light", "slit"], 0.0], [["catflap"], z]]:
		own.extra = (d.extra as Array).filter(func(x: String) -> bool: return x in e[0])
		_extras(m, own, shape, at, size, x0, x1, h, side, e[1], metal, trim)
	# --- iron: the lock and its handle over against the one outside, a bolt, the hinges' plates
	var lx := x1 - 0.15 if side < 0.0 else x0 + 0.15
	var edge := -side      # towards the jamb it locks into
	m.slab(DoorMesh.rect(lx - 0.075, 1.0, lx + 0.075, 1.25), z, z + 0.012, iron if d.metal == "iron" else metal, 0.005, Vector2(0, 1), -1, Rect2(), false)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		m.stud(Vector2(lx + q.x * 0.058, 1.125 + q.y * 0.107), z + 0.012, 0.008, metal, 6)
	_pull(m, d, lx, edge, z + 0.012, metal, iron)
	var by := 1.6 if h > 2.3 else 1.5
	m.slab(DoorMesh.rect(lx - 0.05, by - 0.035, lx + 0.12, by + 0.035) if edge > 0.0 else DoorMesh.rect(lx - 0.12, by - 0.035, lx + 0.05, by + 0.035), z, z + 0.008, metal, 0.003, Vector2(1, 0), -1, Rect2(), false)
	m.rod([Vector3(lx - edge * 0.07, by, z + 0.022), Vector3(lx + edge * 0.135, by, z + 0.022)], 0.012, iron, 8)
	m.rod([Vector3(lx - edge * 0.02, by, z + 0.03), Vector3(lx - edge * 0.02, by - 0.012, z + 0.06)], [0.008, 0.012], iron, 7)
	for q: float in [0.02, 0.09]:
		m.slab(DoorMesh.rect(lx + edge * q - 0.01, by - 0.03, lx + edge * q + 0.01, by + 0.03), z + 0.008, z + 0.038, metal, 0.004, Vector2(0, 1), -1, Rect2(), false)
	var hx := x0 if side < 0.0 else x1
	for y: float in [0.42, h - 0.72]:
		var in_ := -side
		var l := s * 0.86
		m.cut(PackedVector2Array([Vector2(hx + in_ * 0.01, y - 0.075), Vector2(hx + in_ * l * 0.55, y - 0.045), Vector2(hx + in_ * l, y), Vector2(hx + in_ * l * 0.55, y + 0.045), Vector2(hx + in_ * 0.01, y + 0.075)]) if in_ > 0.0
			else PackedVector2Array([Vector2(hx + in_ * 0.01, y + 0.075), Vector2(hx + in_ * l * 0.55, y + 0.045), Vector2(hx + in_ * l, y), Vector2(hx + in_ * l * 0.55, y - 0.045), Vector2(hx + in_ * 0.01, y - 0.075)]),
			shape, z, z + 0.009, metal, 0.004, Vector2(1, 0), -1, Rect2(), false)
		for q: Vector2 in [Vector2(0.16, -0.042), Vector2(0.16, 0.042), Vector2(0.66, 0.0)]:
			m.stud(Vector2(hx + in_ * l * q.x, y + q.y), z + 0.009, 0.0105, metal, 7)
	if "studs" in d.extra or plated:
		_studs(m, {"extra": []}, shape, x0, x1, h, z, metal)
	m.turn = Transform3D.IDENTITY


static func _around(at: Vector2, size: float) -> Rect2:
	return Rect2(at - Vector2.ONE * size * 0.5, Vector2.ONE * size)


static func _plaque(kind: String, at: Vector2, size: float) -> PackedVector2Array:
	var r := size * 0.5
	match kind:
		"shield":
			var p := PackedVector2Array([at + Vector2(-r * 0.92, r), at + Vector2(r * 0.92, r)])
			for k in 9:
				var t := k / 8.0
				p.append(at + Vector2(r * 0.92 * cos(t * PI * 0.5), r * 0.1 - r * 1.12 * sin(t * PI * 0.5) ** 1.2))
			for k in range(7, -1, -1):
				var t := k / 8.0
				p.append(at + Vector2(-r * 0.92 * cos(t * PI * 0.5), r * 0.1 - r * 1.12 * sin(t * PI * 0.5) ** 1.2))
			return p
		"lozenge":
			return DoorMesh.disc(at, r * 1.32, 4)
		"hex":
			return DoorMesh.disc(at, r * 1.1, 6, 1.0, PI / 6.0)
		"square":
			return DoorMesh.rect(at.x - r, at.y - r, at.x + r, at.y + r)
		"arch":
			var p := PackedVector2Array([at + Vector2(-r * 0.86, -r), at + Vector2(r * 0.86, -r)])
			for k in 13:
				var a := PI * k / 12.0
				p.append(at + Vector2(cos(a) * r * 0.86, r * 0.2 + sin(a) * r * 0.86))
			return p
	return DoorMesh.disc(at, r, 32)


## Boards never come off the saw alike: each its own width, tone and edge.
static func _body(m: DoorMesh, d: Dictionary, shape: PackedVector2Array, x0: float, x1: float, h: float, face: Color, wood: Color) -> void:
	var r := m.dice
	var tone := func(c: Color, by := 0.09) -> Color:
		var k := 1.0 + r.randf_range(-by, by)
		var w := r.randf_range(-0.012, 0.012)
		return Color(clampf(c.r * k + w, 0, 1), clampf(c.g * k, 0, 1), clampf(c.b * k - w, 0, 1), c.a)
	match String(d.make):
		"planks":
			var y := 0.05
			var low := _wander(r, x0 - 0.05, x1 + 0.05, false)
			while y < h:
				var step := r.randf_range(0.16, 0.31)
				var high := _wander(r, x0 - 0.05, x1 + 0.05, false)
				var p := PackedVector2Array()
				for q in low:
					p.append(q + Vector2(0, y + 0.004))
				for k in range(high.size() - 1, -1, -1):
					p.append(high[k] + Vector2(0, y + step - 0.004))
				m.cut(p, shape, 0.0, 0.05 - r.randf_range(0.0, 0.009), tone.call(face), 0.011, Vector2(1, 0))
				low = high
				y += step
		"herring":
			var mid := (x0 + x1) * 0.5
			for side: float in [-1.0, 1.0]:
				var half := Geometry2D.intersect_polygons(shape, DoorMesh.rect(mid + 0.035 if side > 0 else x0 - 0.1, 0, x1 + 0.1 if side > 0 else mid - 0.035, 3.2))
				if half.is_empty():
					continue
				var y := -0.95
				while y < h + 0.2:
					var step := r.randf_range(0.15, 0.24)
					var a := Vector2(mid, y)
					var b := Vector2(mid + side * 1.1, y + 0.95 + r.randf_range(-0.03, 0.03))
					m.cut(PackedVector2Array([a, b, b + Vector2(0, step - 0.008), a + Vector2(0, step - 0.008)]), half[0], 0.0, 0.045 - r.randf_range(0.0, 0.007), tone.call(face), 0.01, b - a)
					y += step
			m.cut(DoorMesh.rect(mid - 0.045, 0, mid + 0.045, 3.2), shape, 0.0, 0.058, tone.call(DoorMesh.ink(wood, "wood")), 0.01)
		"rays":
			var hub := Vector2((x0 + x1) * 0.5, 1.55)
			var a := 0.13
			var spokes := 15
			for k in spokes:
				var b := 0.13 + TAU * (k + 1 + r.randf_range(-0.16, 0.16)) / spokes if k < spokes - 1 else 0.13 + TAU
				m.cut(PackedVector2Array([hub, hub + Vector2(cos(a + 0.003), sin(a + 0.003)) * 3.0, hub + Vector2(cos(b - 0.003), sin(b - 0.003)) * 3.0]), shape, 0.0, 0.05 - r.randf_range(0.0, 0.009), tone.call(face, 0.12), 0.01, Vector2(cos((a + b) * 0.5), sin((a + b) * 0.5)))
				a = b
		"logs":
			var x := x0
			while x < x1 - 0.02:
				var w := minf(r.randf_range(0.17, 0.25), x1 - x)
				if x1 - x - w < 0.09:
					w = x1 - x
				# three facets round a split trunk, some bark left on the shoulders
				m.cut(DoorMesh.rect(x + 0.004, 0, x + w - 0.004, 3.2), shape, 0.0, 0.028, tone.call(DoorMesh.ink(wood.darkened(0.45), "wood")), 0.012)
				var l := r.randf_range(0.018, 0.035)
				m.cut(PackedVector2Array([Vector2(x + l, 0), Vector2(x + w - 0.03, 0), Vector2(x + w - l, 1.4), Vector2(x + w - 0.026, 3.2), Vector2(x + 0.028, 3.2), Vector2(x + 0.024, 1.1)]), shape, 0.028, 0.05, tone.call(DoorMesh.ink(wood, "wood"), 0.13), 0.021, Vector2(0, 1), -1, Rect2(), false)
				x += w
		"plate":
			m.slab(shape, 0.0, 0.034, DoorMesh.ink(wood, "wood"), 0.01)
			var iron := DoorMesh.ink(IRON.darkened(0.12), "iron")
			var y := 0.09
			while y < h - 0.05:
				var step := minf(r.randf_range(0.5, 0.68), h - y)
				m.cut(DoorMesh.rect(x0 + 0.025, y + 0.004, x1 - 0.025, y + step - 0.004), shape, 0.034, 0.045, tone.call(iron), 0.006, Vector2(1, 0), -1, Rect2(), false)
				for k in 9:
					for yy: float in [y + 0.045, y + step - 0.045]:
						var q := Vector2(lerpf(x0 + 0.07, x1 - 0.07, k / 8.0), yy)
						if Geometry2D.is_point_in_polygon(q, shape):
							m.stud(q, 0.045, 0.014, iron)
				y += step
		"panel":
			m.slab(shape, 0.0, 0.026, face, 0.004)
			var s := 0.13 if x1 - x0 > 1.0 else 0.1
			var inside := Geometry2D.offset_polygon(shape, -s)
			if inside.is_empty():
				return
			var hole: PackedVector2Array = inside[0]
			var rail := DoorMesh.ink(d.paint, "paint") if d.paint is Color else DoorMesh.ink(wood.darkened(0.1), "wood")
			# stiles, rails and a head that follows the arch, cut out of the outline
			for box: Array in [[x0, 0.0, x0 + s, 3.2, true], [x1 - s, 0.0, x1, 3.2, true], [x0 + s + 0.003, 0.0, x1 - s - 0.003, 0.075 + s * 1.5, false], [x0 + s + 0.003, 0.88, x1 - s - 0.003, 1.02, false], [x0 + s + 0.003, 1.4, x1 - s - 0.003, 3.2, false]]:
				var piece := DoorMesh.rect(box[0], box[1], box[2], box[3])
				var got := [piece]
				if box[1] > 1.2:
					got = Geometry2D.clip_polygons(piece, hole)
				for g: PackedVector2Array in got:
					m.cut(g, shape, 0.026, 0.056, tone.call(rail, 0.06), 0.014, Vector2(0, 1) if box[4] else Vector2(1, 0), -1, Rect2(), false)
			# two raised fields below, one above
			var mx := (x0 + x1) * 0.5
			m.slab(DoorMesh.rect(mx - 0.04, 0.075 + s * 1.5 + 0.003, mx + 0.04, 0.877), 0.026, 0.056, tone.call(rail, 0.06), 0.014, Vector2(0, 1), -1, Rect2(), false)
			for f: Array in [[x0 + s, mx - 0.04], [mx + 0.04, x1 - s]]:
				if f[1] - f[0] > 0.12:
					m.slab(DoorMesh.rect(f[0] + 0.035, 0.075 + s * 1.5 + 0.04, f[1] - 0.035, 0.84), 0.026, 0.044, tone.call(face), 0.022, Vector2(0, 1), -1, Rect2(), false)
		"patch":
			m.slab(shape, 0.0, 0.03, DoorMesh.ink(wood, "wood"), 0.006)
			var cols := [Color(0.63, 0.24, 0.22), Color(0.26, 0.42, 0.52), Color(0.82, 0.64, 0.32), Color(0.38, 0.5, 0.34), Color(0.52, 0.36, 0.54), Color(0.86, 0.78, 0.64), Color(0.76, 0.46, 0.42)]
			var n := 6
			var w := (x1 - x0) / n
			var last := -1
			for j in 11:
				for i in n:
					var o := Vector2(x0 + i * w, 0.075 + j * w)
					var pick := (i * 3 + j * 5 + r.randi() % 2) % cols.size()
					if pick == last:
						pick = (pick + 1) % cols.size()
					last = pick
					var g := 0.004
					var p := [o + Vector2(g, g), o + Vector2(w - g, g), o + Vector2(w - g, w - g), o + Vector2(g, w - g)]
					if (i + j) % 2 == 0:
						m.cut(PackedVector2Array(p), shape, 0.03, 0.045, tone.call(DoorMesh.ink(cols[pick], "paint")), 0.007, Vector2(0, 1), -1, Rect2(), false)
					else:
						var other: Color = cols[(pick + 3) % cols.size()]
						m.cut(PackedVector2Array([p[0], p[1], p[2]]), shape, 0.03, 0.045, tone.call(DoorMesh.ink(cols[pick], "paint")), 0.007, Vector2(1, 1), -1, Rect2(), false)
						m.cut(PackedVector2Array([p[0], p[2], p[3]]), shape, 0.03, 0.045, tone.call(DoorMesh.ink(other, "paint")), 0.007, Vector2(1, 0), -1, Rect2(), false)
		_:
			var x := x0
			var left := _wander(r, 0.0, 3.2, true)
			while x < x1 - 0.01:
				var w := r.randf_range(0.17, 0.34)
				if x1 - x - w < 0.13:
					w = x1 - x
				var right := _wander(r, 0.0, 3.2, true)
				if x + w > x1 - 0.01:
					right = PackedVector2Array([Vector2(0.1, 0), Vector2(0.1, 3.2)])
				var p := PackedVector2Array()
				for q in left:
					p.append(q + Vector2(x + 0.004, 0) if x > x0 else q + Vector2(x - 0.1, 0))
				for k in range(right.size() - 1, -1, -1):
					p.append(right[k] + Vector2(x + w - 0.004, 0))
				var coat := face
				if d.make == "daubs":      # every board a colour that was left over
					coat = DoorMesh.ink(DAUBS[(int(x * 40.0) + r.randi() % 3) % DAUBS.size()], "paint")
				m.cut(p, shape, 0.0, 0.05 - r.randf_range(0.0, 0.01), tone.call(coat), 0.011)
				left = right
				x += w


## An edge that follows the tree: a slow wander about zero.
static func _wander(r: RandomNumberGenerator, a: float, b: float, up: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	var ph := r.randf() * TAU
	var amp := r.randf_range(0.006, 0.02)
	var n := 9
	for k in n + 1:
		var t := lerpf(a, b, float(k) / n)
		var o := sin(t * 2.1 + ph) * amp + r.randf_range(-0.003, 0.003)
		out.append(Vector2(o, t) if up else Vector2(t, o))
	return out


static func _lattice(m: DoorMesh, shape: PackedVector2Array, z: float, iron: Color) -> void:
	var s := 0.37
	for k in range(-6, 12):
		for dir: float in [1.0, -1.0]:
			var a := Vector2(-1.2 * dir, k * s - 0.2)
			var b := Vector2(1.2 * dir, k * s + 2.2)
			m.cut(DoorMesh.bar(a, b, 0.03), Geometry2D.offset_polygon(shape, -0.03)[0], z, z + (0.008 if dir > 0 else 0.012), iron, 0.003, b - a, -1, Rect2(), false)
	for j in 16:
		for i in range(-4, 5):
			var q := Vector2(i * s * 0.5, 0.0 + j * s * 0.5)
			if (i + j) % 2 == 0 and Geometry2D.is_point_in_polygon(q + Vector2(0, 0.0), shape):
				m.stud(q + Vector2(0, 0.07), z + 0.004, 0.0165, iron)


static func _studs(m: DoorMesh, d: Dictionary, shape: PackedVector2Array, x0: float, x1: float, h: float, z: float, metal: Color) -> void:
	var edge := Geometry2D.offset_polygon(shape, -0.055)
	if edge.is_empty() or "lattice" in d.extra:
		return
	var p: PackedVector2Array = edge[0]
	var carry := 0.0
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		var l := a.distance_to(b)
		while carry < l:
			m.stud(a.lerp(b, carry / l), z, 0.02 + m.dice.randf() * 0.003, metal)
			carry += 0.17
		carry -= l


static func _hinges(m: DoorMesh, d: Dictionary, shape: PackedVector2Array, x0: float, x1: float, h: float, hinge: float, z: float, metal: Color) -> void:
	var from := x0 if hinge < 0 else x1
	var s := -hinge
	var long := (x1 - x0) * (0.72 if x1 - x0 > 1.0 else 0.8)
	for y: float in [0.42, h - 0.72]:
		var a := Vector2(from + s * 0.012, y)
		var tip := Vector2(from + s * long, y)
		var kind: String = d.hinge
		var neck := tip - Vector2(s * (0.16 if kind != "plain" else 0.0), 0)
		m.cut(DoorMesh.bar(a, neck, 0.085, 0.05), shape, z, z + 0.012, metal, 0.004, Vector2(1, 0), -1, Rect2(), false)
		var bits: Array = []
		match kind:
			"spear":
				bits = [PackedVector2Array([neck + Vector2(-s * 0.02, 0.026), neck + Vector2(s * 0.03, 0.06), tip + Vector2(s * 0.04, 0), neck + Vector2(s * 0.03, -0.06), neck + Vector2(-s * 0.02, -0.026)])]
			"fleur":
				bits = [PackedVector2Array([neck + Vector2(0, 0.022), neck + Vector2(s * 0.07, 0.042), tip + Vector2(s * 0.05, 0), neck + Vector2(s * 0.07, -0.042), neck + Vector2(0, -0.022)])]
				for u: float in [1.0, -1.0]:
					bits.append(PackedVector2Array([neck + Vector2(-s * 0.03, 0.02 * u), neck + Vector2(s * 0.03, 0.05 * u), neck + Vector2(s * 0.05, 0.12 * u), neck + Vector2(s * 0.01, 0.15 * u), neck + Vector2(-s * 0.03, 0.1 * u), neck + Vector2(-s * 0.045, 0.05 * u)]))
			"leaf":
				for t: Array in [[0.0, 0.0, 0.2], [-0.12, 0.9, 0.15], [-0.12, -0.9, 0.15], [-0.34, 0.9, 0.13], [-0.34, -0.9, 0.13]]:
					var o := neck + Vector2(s * float(t[0]), 0)
					var dir := Vector2(s * cos(t[1]), sin(t[1]))
					var side := dir.orthogonal()
					var ln: float = t[2]
					bits.append(PackedVector2Array([o - dir * 0.02, o + dir * ln * 0.35 + side * ln * 0.24, o + dir * ln * 0.7 + side * ln * 0.17, o + dir * ln, o + dir * ln * 0.7 - side * ln * 0.17, o + dir * ln * 0.35 - side * ln * 0.24]))
		for b: PackedVector2Array in bits:
			if Geometry2D.is_polygon_clockwise(b):
				b.reverse()
			m.cut(b, shape, z, z + 0.013, metal, 0.005, Vector2(1, 0), -1, Rect2(), false)
		if kind == "curl":      # two iron tendrils off the strap's end
			for u: float in [1.0, -1.0]:
				var pts := []
				var rad := []
				for k in 15:
					var t := k / 14.0
					var ang := t * TAU * 0.86
					var rr := lerpf(0.085, 0.022, t)
					var c := neck + Vector2(s * 0.02, u * 0.088)
					pts.append(Vector3(c.x + s * sin(ang) * rr, c.y - u * cos(ang) * rr, z + 0.008))
					rad.append(lerpf(0.014, 0.008, t))
				m.rod(pts, rad, metal, 5)
			m.stud(neck + Vector2(s * 0.02, 0), z + 0.008, 0.022, metal)
		for k in 4:
			m.stud(a.lerp(neck, 0.1 + k * 0.27), z + 0.012, 0.0125, metal, 7)
		# the knuckle the strap turns on
		m.rod([Vector3(from, y - 0.07, 0.03), Vector3(from, y + 0.07, 0.03)], 0.02, metal, 8)


static func _pull(m: DoorMesh, d: Dictionary, x: float, s: float, z: float, metal: Color, iron: Color) -> void:
	var at := Vector2(x, 1.12)
	match String(d.pull):
		"ring":
			m.slab(DoorMesh.disc(at, 0.062, 8), z, z + 0.012, metal, 0.005, Vector2(1, 0), -1, Rect2(), false)
			m.stud(at + Vector2(0, 0.012), z + 0.012, 0.026, metal, 10, 1.0)
			m.ring(Vector3(at.x, at.y - 0.07, z + 0.034), 0.075, 0.0105, metal, Vector3(0, 0.25, 1).normalized())
		"latch":
			m.slab(PackedVector2Array([at + Vector2(-0.028, -0.13), at + Vector2(0, -0.17), at + Vector2(0.028, -0.13), at + Vector2(0.028, 0.1), at + Vector2(0, 0.14), at + Vector2(-0.028, 0.1)]), z, z + 0.01, metal, 0.004, Vector2(0, 1), -1, Rect2(), false)
			m.rod([Vector3(at.x, at.y + 0.05, z), Vector3(at.x, at.y + 0.04, z + 0.05), Vector3(at.x, at.y - 0.02, z + 0.062), Vector3(at.x, at.y - 0.09, z + 0.05), Vector3(at.x, at.y - 0.1, z)], [0.009, 0.011, 0.014, 0.011, 0.009], metal)
			m.slab(DoorMesh.disc(at + Vector2(0, 0.085), 0.024, 10), z + 0.02, z + 0.03, metal, 0.004)
		"bar":
			for y: float in [0.92, 1.36]:
				m.slab(DoorMesh.disc(Vector2(x, y), 0.04, 10), z, z + 0.012, metal, 0.004, Vector2(1, 0), -1, Rect2(), false)
			m.rod([Vector3(x, 0.92, z), Vector3(x, 0.92, z + 0.06), Vector3(x, 0.98, z + 0.075), Vector3(x, 1.3, z + 0.075), Vector3(x, 1.36, z + 0.06), Vector3(x, 1.36, z)], 0.015, metal, 8)
		"antler":
			var bone := DoorMesh.ink(Color(0.80, 0.72, 0.56), "wood")
			m.rod([Vector3(x, 0.92, z), Vector3(x + s * 0.01, 0.95, z + 0.05), Vector3(x - s * 0.01, 1.1, z + 0.075), Vector3(x, 1.28, z + 0.06), Vector3(x + s * 0.015, 1.37, z + 0.045), Vector3(x + s * 0.04, 1.46, z + 0.03)], [0.022, 0.019, 0.016, 0.016, 0.013, 0.004], bone)
			m.rod([Vector3(x, 1.26, z + 0.06), Vector3(x - s * 0.05, 1.34, z + 0.06), Vector3(x - s * 0.07, 1.41, z + 0.05)], [0.013, 0.009, 0.003], bone)
			for y: float in [0.96, 1.3]:
				m.ring(Vector3(x, y, z + 0.045), 0.026, 0.006, iron, Vector3(0, 1, 0), 10, 5)
		"rope":
			var hemp := DoorMesh.ink(Color(0.72, 0.6, 0.4), "wood")
			m.ring(Vector3(x, 1.2, z + 0.02), 0.022, 0.008, iron, Vector3(1, 0, 0), 10, 5)
			m.rod([Vector3(x, 1.18, z + 0.02), Vector3(x + 0.01, 1.05, z + 0.03), Vector3(x, 0.95, z + 0.026)], 0.013, hemp, 6)
			m.stud(Vector2(x, 0.94), z + 0.01, 0.03, hemp, 8, 1.2)
			m.rod([Vector3(x, 0.93, z + 0.026), Vector3(x + 0.006, 0.86, z + 0.024)], [0.014, 0.024], hemp, 6)
		_:
			m.slab(PackedVector2Array([at + Vector2(-0.035, -0.15), at + Vector2(0.035, -0.15), at + Vector2(0.045, 0.0), at + Vector2(0.035, 0.1), at + Vector2(0, 0.14), at + Vector2(-0.035, 0.1), at + Vector2(-0.045, 0.0)]), z, z + 0.009, metal, 0.004, Vector2(0, 1), -1, Rect2(), false)
			m.knob(at, z + 0.009, [Vector2(0, 0.03), Vector2(0.012, 0.018), Vector2(0.03, 0.017), Vector2(0.042, 0.036), Vector2(0.058, 0.044), Vector2(0.074, 0.036), Vector2(0.082, 0.018), Vector2(0.084, 0.0)], metal)
			m.slab(DoorMesh.bar(at + Vector2(0, -0.115), at + Vector2(0, -0.075), 0.012, 0.016), z + 0.009, z + 0.0105, DoorMesh.ink(Color(0.05, 0.05, 0.05), "wood"), 0.001, Vector2(0, 1), -1, Rect2(), false)


static func _extras(m: DoorMesh, d: Dictionary, shape: PackedVector2Array, at: Vector2, size: float, x0: float, x1: float, h: float, hinge: float, z: float, metal: Color, trim: Color) -> void:
	var mid := (x0 + x1) * 0.5
	var r := m.dice
	for e: String in d.extra:
		match e:
			"light":      # a little leaded window with somebody's lamp behind it
				var c := Vector2(mid, h - 0.42)
				var rr := 0.155
				m.slab(DoorMesh.disc(c, rr + 0.045, 20), -0.012, z + 0.022, trim, 0.01, Vector2(1, 0))
				for zz: Array in [[z + 0.022, z + 0.026]]:
					m.slab(DoorMesh.disc(c, rr, 20), zz[0], zz[1], DoorMesh.ink(Color(0.98, 0.72, 0.36), "glass"), 0.002)
				for k in 3:
					var a := PI * k / 3.0 + 0.5
					m.rod([Vector3(c.x - cos(a) * rr, c.y - sin(a) * rr, z + 0.029), Vector3(c.x + cos(a) * rr, c.y + sin(a) * rr, z + 0.029)], 0.006, DoorMesh.ink(IRON, "iron"), 5)
				m.ring(Vector3(c.x, c.y, z + 0.029), rr * 0.5, 0.006, DoorMesh.ink(IRON, "iron"), Vector3(0, 0, 1), 16, 5)
				m.ring(Vector3(c.x, c.y, z + 0.024), rr, 0.012, metal, Vector3(0, 0, 1), 22, 6)
			"slit":       # who goes there?
				var c := Vector2(mid, h - 0.5)
				m.slab(DoorMesh.rect(c.x - 0.17, c.y - 0.075, c.x + 0.17, c.y + 0.075), z, z + 0.022, metal, 0.008, Vector2(1, 0), -1, Rect2(), false)
				m.slab(DoorMesh.rect(c.x - 0.125, c.y - 0.036, c.x + 0.125, c.y + 0.036), z + 0.022, z + 0.0235, DoorMesh.ink(Color(0.04, 0.035, 0.04), "wood"), 0.001, Vector2(1, 0), -1, Rect2(), false)
				for k in 4:
					m.rod([Vector3(c.x - 0.09 + k * 0.06, c.y - 0.045, z + 0.028), Vector3(c.x - 0.09 + k * 0.06, c.y + 0.045, z + 0.028)], 0.006, metal, 5)
			"slot":
				var c := Vector2(mid, 0.95)
				m.slab(DoorMesh.rect(c.x - 0.15, c.y - 0.045, c.x + 0.15, c.y + 0.045), z + 0.006, z + 0.016, metal, 0.005, Vector2(1, 0), -1, Rect2(), false)
				m.slab(DoorMesh.rect(c.x - 0.11, c.y - 0.012, c.x + 0.11, c.y + 0.012), z + 0.016, z + 0.0175, DoorMesh.ink(Color(0.04, 0.035, 0.04), "wood"), 0.001, Vector2(1, 0), -1, Rect2(), false)
				m.slab(DoorMesh.bar(Vector2(c.x - 0.12, c.y + 0.02), Vector2(c.x + 0.12, c.y + 0.02), 0.02), z + 0.018, z + 0.026, metal, 0.004, Vector2(1, 0))
			"catflap":
				var c := Vector2(mid, 0.3)
				var o := PackedVector2Array([c + Vector2(-0.14, -0.17), c + Vector2(0.14, -0.17)])
				var i2 := PackedVector2Array([c + Vector2(-0.105, -0.15), c + Vector2(0.105, -0.15)])
				for k in 11:
					var a := PI * k / 10.0
					o.append(c + Vector2(cos(a) * 0.14, 0.03 + sin(a) * 0.14))
					i2.append(c + Vector2(cos(a) * 0.105, 0.03 + sin(a) * 0.105))
				m.slab(o, z, z + 0.022, trim, 0.008, Vector2(1, 0), -1, Rect2(), false)
				m.slab(i2, z + 0.022, z + 0.03, DoorMesh.ink(d.wood, "wood"), 0.006, Vector2(0, 1), MOTIFS.find("cat"), Rect2(c.x - 0.1, c.y - 0.12, 0.2, 0.2), false)
				for u: float in [-1.0, 1.0]:      # and a pair of ears
					m.slab(PackedVector2Array([c + Vector2(u * 0.12 - 0.035, 0.11), c + Vector2(u * 0.12 + 0.035, 0.09), c + Vector2(u * 0.125, 0.215)]), z, z + 0.022, trim, 0.006, Vector2(0, 1), -1, Rect2(), false)
			"wreath":
				var c := at
				for k in 58:
					var a := TAU * k / 58.0 + r.randf_range(-0.05, 0.05)
					var rr := size * 0.5 + 0.075 + r.randf_range(-0.03, 0.03)
					var p := c + Vector2(cos(a), sin(a)) * rr
					var dir := Vector2(-sin(a), cos(a)).rotated(r.randf_range(-0.8, 0.8))
					var ln := r.randf_range(0.07, 0.11)
					var sd := dir.orthogonal() * ln * 0.2
					var g := Color(0.30, 0.44, 0.20).lerp(Color(0.52, 0.58, 0.28), r.randf())
					var zz := z + 0.02 + r.randf() * 0.03
					m.cut(PackedVector2Array([p - dir * ln * 0.5, p - sd, p + dir * ln * 0.5, p + sd]), shape, zz, zz + 0.006, DoorMesh.ink(g, "wood"), 0.002, dir)
				for k in 9:
					var a := TAU * (k + r.randf_range(-0.2, 0.2)) / 9.0
					var p := c + Vector2(cos(a), sin(a)) * (size * 0.5 + 0.075)
					var pet: Color = [Color(0.92, 0.80, 0.42), Color(0.88, 0.50, 0.50), Color(0.94, 0.90, 0.82)][k % 3]
					for j in 5:
						var b := TAU * j / 5.0 + k
						m.slab(DoorMesh.disc(p + Vector2(cos(b), sin(b)) * 0.022, 0.017, 7), z + 0.054, z + 0.062, DoorMesh.ink(pet, "wood"), 0.004)
					m.stud(p, z + 0.058, 0.012, DoorMesh.ink(Color(0.8, 0.58, 0.2), "wood"))
			"shoe":
				var c := Vector2(mid, h - 0.42)
				var pts := []
				for k in 13:
					var a := PI * (1.28 * k / 12.0 - 0.14) + PI
					pts.append(Vector3(c.x + cos(a) * 0.085, c.y + sin(a) * 0.1, z + 0.012))
				m.rod(pts, 0.014, metal, 6)
			"bell":
				var c := Vector2(x0 + 0.24 if hinge < 0 else x1 - 0.24, h - 0.98)
				m.rod([Vector3(c.x, c.y + 0.16, z), Vector3(c.x, c.y + 0.17, z + 0.06), Vector3(c.x, c.y + 0.13, z + 0.085)], 0.007, metal, 6)
				var prof := [[0.0, 0.012], [0.02, 0.03], [0.05, 0.036], [0.085, 0.05], [0.1, 0.062]]
				for k in prof.size() - 1:
					m.rod([Vector3(c.x, c.y + 0.12 - float(prof[k][0]), z + 0.085), Vector3(c.x, c.y + 0.12 - float(prof[k + 1][0]), z + 0.085)], [prof[k][1], prof[k + 1][1]], metal, 12)
				m.stud(Vector2(c.x, c.y + 0.01), z + 0.075, 0.012, metal)
			"knocker":
				var c := Vector2(mid, at.y - size * 0.5 - 0.13)
				if c.y < 0.6:
					c.y = 0.98
				m.stud(c + Vector2(0, 0.02), z + 0.016, 0.042, metal, 12, 0.9)
				m.ring(Vector3(c.x, c.y - 0.055, z + 0.05), 0.07, 0.0115, metal, Vector3(0, 0.2, 1).normalized(), 18, 7, 1.0)


## What stands still: jambs, the head with its spandrels, a sill, and a carved
## border that runs up one side, over the arch and down the other.
static func frame(m: DoorMesh, d: Dictionary, c: float, h: float, outer: float, top: float, back: float, front: float) -> void:
	var wood := DoorMesh.ink((d.wood as Color).darkened(0.18), "wood")
	var trim: Color = d.trim if d.get("trim") is Color else d.wood
	var curve := head(d.top, c, h)
	var spring := minf(curve[0].y, curve[-1].y)
	m.slab(DoorMesh.rect(-outer, 0.0, -c, spring), back, front, wood, 0.012)
	m.slab(DoorMesh.rect(c, 0.0, outer, spring), back, front, wood, 0.012)
	# the head, in two halves so each stays a simple shape
	var n := curve.size()
	for s: float in [1.0, -1.0]:
		var p := PackedVector2Array([Vector2(0, top), Vector2(s * outer, top), Vector2(s * outer, spring), Vector2(s * c, spring)])
		for k in n:
			var q: Vector2 = curve[k] if s > 0 else curve[n - 1 - k]
			if q.x * s > 0.001:
				p.append(q)
		p.append(Vector2(0, _crown(curve)))
		m.slab(p, back, front, wood, 0.012, Vector2(1, 0))
	m.slab(DoorMesh.rect(-outer, -0.02, outer, 0.066), back, front - 0.03, DoorMesh.ink((d.wood as Color).darkened(0.25), "wood"), 0.012, Vector2(1, 0))
	var metal := DoorMesh.ink(BRASS, "brass") if d.metal == "brass" else DoorMesh.ink(d.get("iron", IRON), "iron" if not d.has("iron") else "paint")
	var w := minf(outer - c - 0.012, 0.115)
	if w > 0.045:
		var o := (outer - c) * 0.5
		var line := PackedVector2Array([Vector2(c + o, 0.12)])
		var way := Geometry2D.offset_polyline(curve, 0.01)
		if not way.is_empty():
			for k in n:
				var a := curve[maxi(k - 1, 0)]
				var b := curve[mini(k + 1, n - 1)]
				var out := (b - a).normalized().orthogonal()
				var q := curve[k] + out * o * (-1.0 if out.y < 0.0 else 1.0)
				q.x = clampf(q.x, -c - o, c + o)
				q.y = minf(q.y, top - w * 0.5 - 0.004)
				if k == 0 and d.top != "flat":
					q = Vector2(c + o, q.y)
				if k == n - 1 and d.top != "flat":
					q = Vector2(-c - o, q.y)
				if d.top == "flat":
					q = Vector2(signf(curve[k].x) * (c + o), h + o)
				if q.distance_to(line[-1]) > 0.03:
					line.append(q)
		line.append(Vector2(-c - o, 0.12))
		line.reverse()
		m.border(line, w, front + 0.012, d.band, DoorMesh.ink(trim, "paint"), 0.014)
		# the room's side: the same border, a rosette in each corner over the arch, a lintel that covers the joint
		m.face_inside(-c, c, back)
		m.border(line, w, 0.012, d.band, DoorMesh.ink(trim, "paint"), 0.014)
		m.slab(DoorMesh.rect(-outer - 0.07, top - 0.035, outer + 0.07, top + 0.06), -0.02, 0.05, wood, 0.016, Vector2(1, 0))
		m.slab(DoorMesh.rect(-outer - 0.1, top + 0.06, outer + 0.1, top + 0.095), -0.02, 0.075, DoorMesh.ink((d.wood as Color).darkened(0.05), "wood"), 0.012, Vector2(1, 0))
		var rr := minf((top - spring) * 0.17, 0.085)
		if rr > 0.055:
			for s: float in [-1.0, 1.0]:
				var q := Vector2(s * (outer - rr - 0.035), top - rr - 0.06)
				var over := INF      # clear of the border
				for p in line:
					over = minf(over, p.distance_to(q))
				if over < rr + w * 0.5:
					continue
				m.slab(DoorMesh.disc(q, rr, 16), 0.0, 0.014, DoorMesh.ink(trim, "paint"), 0.006, Vector2(1, 0), -1, Rect2(), false)
				for k in 8:
					var t := TAU * k / 8.0
					m.slab(DoorMesh.bar(q + Vector2(cos(t), sin(t)) * rr * 0.28, q + Vector2(cos(t), sin(t)) * rr * 0.86, rr * 0.18, rr * 0.42), 0.014, 0.022, wood, 0.004, Vector2(cos(t), sin(t)), -1, Rect2(), false)
				m.stud(q, 0.016, rr * 0.27, metal, 8)
		m.turn = Transform3D.IDENTITY


static func _crown(curve: PackedVector2Array) -> float:
	var y := 0.0
	for q in curve:
		y = maxf(y, q.y)
	return y

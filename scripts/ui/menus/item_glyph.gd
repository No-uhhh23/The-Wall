class_name ItemGlyph
extends Control
## Draws an item's icon: the PNG from the item's "icon" path when there is
## one, otherwise a clean line drawing picked from weapon_type / slot / kind
## (sword, hammer, staff, wand, crossbow, helm, ring...). Also used for empty
## equipment slots (faint outline of what goes there).

var item: Dictionary = {}:
	set(v):
		item = v
		_ask(item.get("icon", ""))
		queue_redraw()
## For empty slots: draw this shape faintly.
var ghost_shape := "":
	set(v):
		ghost_shape = v
		queue_redraw()
## Small marks on the icon: a star for a favourite, a green arrow for gear that
## beats what you wear.
var starred := false:
	set(v):
		if v != starred:
			starred = v
			queue_redraw()
var better := false:
	set(v):
		if v != better:
			better = v
			queue_redraw()
var tint := Color(0.95, 0.91, 0.82)

var _tex: Texture2D


## Icons are read beside the game, one after the other, and kept: a counter shows forty at once.
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
static var _icons := {}        # path -> Texture2D, or null when there is none
static var _asked := {}        # path -> the glyphs waiting for it
static var _queue: PackedStringArray = []
static var _reading := false

var _waits := false            # its picture is on the way: nothing is drawn, not the line drawing for a blink


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ask(p: String) -> void:
	_tex = _icons.get(p)
	_waits = p != "" and not _icons.has(p)
	if _waits:
		fetch([p])
		_asked[p].append(weakref(self))


## Has these read, before anybody looks at them.
static func fetch(paths: Array) -> void:
	for p: String in paths:
		if p == "" or _icons.has(p) or _asked.has(p):
			continue
		_asked[p] = []
		_queue.append(p)
	if not _reading and not _queue.is_empty():
		_reading = true
		_read_on.call_deferred()


static func _read_on() -> void:
	var paths := _queue
	_queue = []
	Pace.background(func() -> void:
		for p in paths:
			var tex: Texture2D = load(p) if ResourceLoader.exists(p) else null
			_came.call_deferred(p, tex)
		_read_all.call_deferred(), "icons")


static func _came(p: String, tex: Texture2D) -> void:
	_icons[p] = tex
	for w: WeakRef in _asked.get(p, []):
		var g := w.get_ref() as ItemGlyph
		if g and g.item.get("icon", "") == p:
			g._tex = tex
			g._waits = false
			g.queue_redraw()
	_asked.erase(p)


static func _read_all() -> void:
	_reading = false
	fetch([])


const PIPS := ["common", "uncommon", "rare", "epic", "legendary"]


static func shape_for(it: Dictionary) -> String:
	var wt: String = it.get("weapon_type", "")
	if wt != "":
		return wt
	match it.get("slot", ""):
		"head": return "helm"
		"chest": return "chest"
		"hands": return "gloves"
		"legs": return "legs"
		"feet": return "boots"
		"ring": return "ring"
		"amulet": return "amulet"
		"back": return "cloak"
	match it.get("kind", ""):
		"relic": return "gem"
		"consumable": return "flask"
		"ammo": return "bow"
		"map": return "scroll"
		"loot": return "pouch"
		"outfit": return "harness" if String(it.get("id", "")).contains("arms") else "pack"
	return "pouch"


static func shape_for_slot(slot: String) -> String:
	return {"head": "helm", "chest": "chest", "hands": "gloves", "legs": "legs", "feet": "boots",
			"main_hand": "sword", "off_hand": "shield", "back": "cloak", "ring": "ring",
			"amulet": "amulet"}.get(slot, "pouch")


## Sets both marks for one of the player's things, or one they might take.
func mark(id: StringName, mine := true) -> void:
	starred = mine and PlayerData.is_favorite(id)
	better = GearCompare.beats_worn(id)


func _draw() -> void:
	_draw_icon()
	var k := clampf(minf(size.x, size.y) / 38.0, 0.8, 1.4)
	# How rare it is, by count as well as by colour: none for common, four for legendary.
	for i in PIPS.find(item.get("rarity", "common")) if not item.is_empty() else 0:
		var at := Vector2(1.5, 2.0 + i * 7.0) * k
		UiTheme.draw_diamond(self, at, 4.0 * k, Color(0.03, 0.025, 0.05, 0.9))
		UiTheme.draw_diamond(self, at, 2.7 * k, UiTheme.rarity_color(item.rarity).lerp(UiTheme.C.ivory, 0.3))
	if starred:
		_draw_star(Vector2(size.x - 1.0, 1.0), 6.0 * k)
	if better:
		_draw_arrow(Vector2(1.0, size.y - 3.0), 5.5 * k)


func _draw_star(at: Vector2, r: float) -> void:
	for pass_i in 2:
		var pts := PackedVector2Array()
		for i in 10:
			pts.append(at + Vector2.UP.rotated(TAU * i / 10.0) * (r + (1.8 if pass_i == 0 else 0.0)) * (1.0 if i % 2 == 0 else 0.48))
		draw_colored_polygon(pts, Color(0.03, 0.025, 0.05, 0.9) if pass_i == 0 else UiTheme.C.gold_bright)


func _draw_arrow(at: Vector2, r: float) -> void:
	for grow: float in [1.6, 0.0]:
		var q := r + grow
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -q * 1.2), at + Vector2(q, 0), at + Vector2(q * 0.42, 0),
				at + Vector2(q * 0.42, q), at + Vector2(-q * 0.42, q), at + Vector2(-q * 0.42, 0), at + Vector2(-q, 0)]),
				Color(0.03, 0.025, 0.05, 0.9) if grow > 0.0 else UiTheme.C.good)


func _draw_icon() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) * 0.5
	if _tex != null:
		draw_texture_rect(_tex, Rect2(o, Vector2(s, s)), false)
		return
	if _waits:
		return
	var shape := ghost_shape
	var col := tint
	if not item.is_empty():
		shape = shape_for(item)
		col = UiTheme.rarity_color(item.get("rarity", "common")).lerp(UiTheme.C.ivory, 0.35)
	else:
		col = Color(col, 0.16)
	if shape == "":
		return
	var w := maxf(1.2, s * 0.045)
	var g := Glyph.new(self, o, s, col, w)
	g.draw(shape)


## Helper that maps 0..1 glyph space into the control and draws strokes.
class Glyph:
	var ci: CanvasItem
	var o: Vector2
	var s: float
	var col: Color
	var w: float

	func _init(c: CanvasItem, origin: Vector2, size: float, colour: Color, width: float) -> void:
		ci = c
		o = origin
		s = size
		col = colour
		w = width

	func p(x: float, y: float) -> Vector2:
		return o + Vector2(x, y) * s

	func line(pts: Array, closed := false, width := -1.0) -> void:
		var arr := PackedVector2Array()
		for q in pts:
			arr.append(p(q.x, q.y))
		if closed:
			arr.append(arr[0])
		ci.draw_polyline(arr, col, w if width < 0 else width * s, true)

	func fill(pts: Array, alpha := 0.22) -> void:
		var arr := PackedVector2Array()
		for q in pts:
			arr.append(p(q.x, q.y))
		ci.draw_colored_polygon(arr, Color(col, col.a * alpha))

	func shape(pts: Array, alpha := 0.22) -> void:
		fill(pts, alpha)
		line(pts, true)

	func circle(x: float, y: float, r: float, filled := false) -> void:
		if filled:
			ci.draw_circle(p(x, y), r * s, col)
		else:
			ci.draw_arc(p(x, y), r * s, 0, TAU, 32, col, w, true)

	func arc(x: float, y: float, r: float, a0: float, a1: float) -> void:
		ci.draw_arc(p(x, y), r * s, a0, a1, 24, col, w, true)

	func draw(name: String) -> void:
		var V := func(x, y): return Vector2(x, y)
		match name:
			"sword", "longsword", "greatsword":
				shape([V.call(0.5, 0.08), V.call(0.56, 0.18), V.call(0.56, 0.66), V.call(0.44, 0.66), V.call(0.44, 0.18)])
				line([V.call(0.5, 0.2), V.call(0.5, 0.62)], false, 0.012)
				line([V.call(0.3, 0.68), V.call(0.7, 0.68)])
				line([V.call(0.5, 0.68), V.call(0.5, 0.86)])
				circle(0.5, 0.9, 0.035, true)
			"dagger", "knife":
				shape([V.call(0.5, 0.22), V.call(0.56, 0.32), V.call(0.55, 0.6), V.call(0.45, 0.6), V.call(0.44, 0.32)])
				line([V.call(0.36, 0.62), V.call(0.64, 0.62)])
				line([V.call(0.5, 0.62), V.call(0.5, 0.8)])
				circle(0.5, 0.83, 0.03, true)
			"axe", "greataxe":
				line([V.call(0.42, 0.12), V.call(0.58, 0.9)])
				shape([V.call(0.46, 0.2), V.call(0.74, 0.1), V.call(0.8, 0.3), V.call(0.72, 0.46), V.call(0.52, 0.36)])
			"hammer", "maul", "warhammer", "mace":
				line([V.call(0.5, 0.3), V.call(0.5, 0.9)])
				shape([V.call(0.26, 0.12), V.call(0.74, 0.12), V.call(0.74, 0.34), V.call(0.26, 0.34)])
				line([V.call(0.32, 0.18), V.call(0.68, 0.18)], false, 0.01)
				circle(0.5, 0.9, 0.03, true)
			"spear", "halberd", "glaive":
				line([V.call(0.3, 0.9), V.call(0.66, 0.26)])
				shape([V.call(0.78, 0.08), V.call(0.73, 0.3), V.call(0.62, 0.24)])
			"staff":
				line([V.call(0.42, 0.92), V.call(0.56, 0.26)])
				arc(0.58, 0.2, 0.1, PI * 0.6, PI * 2.3)
				circle(0.58, 0.2, 0.045, true)
				for k in 3:
					var a := k * TAU / 3.0 - PI * 0.5
					ci.draw_circle(p(0.58 + cos(a) * 0.17, 0.2 + sin(a) * 0.17), 0.012 * s, col)
			"wand":
				line([V.call(0.3, 0.8), V.call(0.62, 0.34)], false, 0.05)
				var st := []
				for k in 8:
					var a := k * TAU / 8.0 - PI * 0.5
					var r := 0.14 if k % 2 == 0 else 0.055
					st.append(V.call(0.7 + cos(a) * r, 0.24 + sin(a) * r))
				shape(st, 0.5)
			"crossbow", "bow":
				arc(0.5, 0.62, 0.34, PI * 1.12, PI * 1.88)
				line([V.call(0.5, 0.2), V.call(0.5, 0.9)])
				line([V.call(0.2, 0.47), V.call(0.5, 0.62), V.call(0.8, 0.47)], false, 0.012)
				shape([V.call(0.5, 0.12), V.call(0.55, 0.22), V.call(0.45, 0.22)], 0.6)
			"shield", "buckler":
				shape([V.call(0.24, 0.18), V.call(0.76, 0.18), V.call(0.74, 0.52), V.call(0.5, 0.86), V.call(0.26, 0.52)])
				line([V.call(0.5, 0.22), V.call(0.5, 0.78)], false, 0.012)
				line([V.call(0.28, 0.42), V.call(0.72, 0.42)], false, 0.012)
			"helm":
				shape([V.call(0.24, 0.72), V.call(0.24, 0.42), V.call(0.34, 0.22), V.call(0.5, 0.15), V.call(0.66, 0.22), V.call(0.76, 0.42), V.call(0.76, 0.72), V.call(0.6, 0.72), V.call(0.6, 0.5), V.call(0.4, 0.5), V.call(0.4, 0.72)])
				line([V.call(0.5, 0.15), V.call(0.5, 0.46)], false, 0.012)
			"chest":
				shape([V.call(0.3, 0.18), V.call(0.42, 0.24), V.call(0.58, 0.24), V.call(0.7, 0.18), V.call(0.84, 0.34), V.call(0.74, 0.44), V.call(0.72, 0.84), V.call(0.28, 0.84), V.call(0.26, 0.44), V.call(0.16, 0.34)])
				line([V.call(0.5, 0.26), V.call(0.5, 0.82)], false, 0.012)
				line([V.call(0.3, 0.58), V.call(0.7, 0.58)], false, 0.012)
			"gloves":
				shape([V.call(0.32, 0.86), V.call(0.3, 0.46), V.call(0.34, 0.22), V.call(0.42, 0.22), V.call(0.44, 0.4), V.call(0.48, 0.16), V.call(0.56, 0.16), V.call(0.58, 0.4), V.call(0.62, 0.22), V.call(0.7, 0.24), V.call(0.7, 0.5), V.call(0.8, 0.44), V.call(0.82, 0.5), V.call(0.68, 0.7), V.call(0.68, 0.86)])
				line([V.call(0.32, 0.74), V.call(0.68, 0.74)], false, 0.012)
			"legs":
				shape([V.call(0.3, 0.14), V.call(0.7, 0.14), V.call(0.72, 0.86), V.call(0.56, 0.86), V.call(0.5, 0.36), V.call(0.44, 0.86), V.call(0.28, 0.86)])
				line([V.call(0.3, 0.24), V.call(0.7, 0.24)], false, 0.012)
			"boots":
				shape([V.call(0.34, 0.14), V.call(0.58, 0.14), V.call(0.58, 0.6), V.call(0.82, 0.7), V.call(0.82, 0.84), V.call(0.3, 0.84), V.call(0.32, 0.6)])
				line([V.call(0.32, 0.3), V.call(0.58, 0.3)], false, 0.012)
			"ring":
				circle(0.5, 0.56, 0.24)
				shape([V.call(0.5, 0.14), V.call(0.6, 0.26), V.call(0.5, 0.36), V.call(0.4, 0.26)], 0.6)
			"amulet":
				line([V.call(0.24, 0.12), V.call(0.5, 0.5), V.call(0.76, 0.12)], false, 0.015)
				shape([V.call(0.5, 0.46), V.call(0.66, 0.64), V.call(0.5, 0.88), V.call(0.34, 0.64)], 0.5)
			"cloak":
				shape([V.call(0.38, 0.14), V.call(0.62, 0.14), V.call(0.8, 0.86), V.call(0.64, 0.8), V.call(0.5, 0.88), V.call(0.36, 0.8), V.call(0.2, 0.86)])
			"gem":
				shape([V.call(0.3, 0.36), V.call(0.42, 0.18), V.call(0.58, 0.18), V.call(0.7, 0.36), V.call(0.5, 0.84)], 0.4)
				line([V.call(0.3, 0.36), V.call(0.7, 0.36)], false, 0.012)
				line([V.call(0.42, 0.18), V.call(0.5, 0.36), V.call(0.58, 0.18)], false, 0.012)
				line([V.call(0.5, 0.36), V.call(0.5, 0.84)], false, 0.012)
			"flask":
				shape([V.call(0.44, 0.14), V.call(0.56, 0.14), V.call(0.56, 0.36), V.call(0.74, 0.6), V.call(0.68, 0.86), V.call(0.32, 0.86), V.call(0.26, 0.6), V.call(0.44, 0.36)])
				fill([V.call(0.29, 0.62), V.call(0.71, 0.62), V.call(0.66, 0.83), V.call(0.34, 0.83)], 0.6)
			"pack":
				line([V.call(0.38, 0.2), V.call(0.42, 0.1), V.call(0.58, 0.1), V.call(0.62, 0.2)])
				shape([V.call(0.3, 0.2), V.call(0.7, 0.2), V.call(0.78, 0.36), V.call(0.78, 0.86), V.call(0.22, 0.86), V.call(0.22, 0.36)])
				line([V.call(0.22, 0.46), V.call(0.5, 0.54), V.call(0.78, 0.46)], false, 0.012)
				shape([V.call(0.34, 0.6), V.call(0.66, 0.6), V.call(0.66, 0.78), V.call(0.34, 0.78)], 0.4)
			"harness":
				line([V.call(0.2, 0.14), V.call(0.78, 0.8)], false, 0.07)
				line([V.call(0.8, 0.14), V.call(0.22, 0.8)], false, 0.07)
				line([V.call(0.14, 0.84), V.call(0.86, 0.84)], false, 0.06)
				circle(0.5, 0.48, 0.1)
			"scroll":
				shape([V.call(0.22, 0.24), V.call(0.74, 0.24), V.call(0.78, 0.76), V.call(0.26, 0.76)])
				circle(0.22, 0.24, 0.05)
				circle(0.78, 0.76, 0.05)
				line([V.call(0.34, 0.42), V.call(0.5, 0.5), V.call(0.62, 0.4)], false, 0.012)
				line([V.call(0.38, 0.6), V.call(0.66, 0.6)], false, 0.012)
			_:  # pouch
				shape([V.call(0.38, 0.2), V.call(0.62, 0.2), V.call(0.58, 0.34), V.call(0.78, 0.58), V.call(0.72, 0.84), V.call(0.28, 0.84), V.call(0.22, 0.58), V.call(0.42, 0.34)])
				line([V.call(0.4, 0.34), V.call(0.6, 0.34)])

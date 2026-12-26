class_name DeathCard
extends Control
## Your own death on the screen. Everything else written there goes, the picture closes in from its edges,
## the word comes up over you and, on a dark band under you, what it cost and where that lies. The middle
## stays free: your body and whoever stands over it (PlayerController brings them there).
##
##   card.fall("Slain by a Shardling")      from CombatHud.death
##   DeathCard.cost("Your pack ...", true)  before or after that; the mark says the compass shows it
##   card.clear()                           you wake
##
## Notes and tips wait while `up`; whatever else lies on the screen in play is in the group ASIDE.

const ASIDE := &"stands_aside_in_death"
const LAYER := 40             # under the dark sheets, the menus and the loading screen
const GONE := 0.25            # seconds everything else takes to go
const CLOSES := 1.3           # ... the edges to come in
const WORD := 0.35            # when the word begins to come
const COST := 0.85            # ... and what you lost: up for three of the four seconds
const INK := Color(0.045, 0.025, 0.03)
const RED := Color(0.86, 0.30, 0.27)
const PALE := Color(1.0, 0.95, 0.86)
const MARK := Color(0.55, 0.88, 1.0)      # as on the compass

static var up := false
static var _it: DeathCard

var _t := 0.0
var _how := ""
var _cost := ""
var _marked := false
var _veils: Array[CanvasModulate] = []
var _edge: GradientTexture2D
var _dusk: GradientTexture2D
var _big: FontVariation
var _italic: Font
var _plain: Font


static func on(node: Node) -> DeathCard:
	var layer := CanvasLayer.new()
	layer.name = "DeathWords"
	layer.layer = LAYER
	node.add_child(layer)
	var c := DeathCard.new()
	layer.add_child(c)
	return c


## What you lost. `marked`: it lies where the compass can lead you.
static func cost(words: String, marked := false) -> void:
	if _it:
		_it._cost = words
		_it._marked = marked


## "Slain by": a creature with its article, somebody with a name of their own without.
static func by(killer: Node) -> String:
	if killer == null:
		return ""
	var who := Combat.display_name_of(killer)
	if who == "":
		return ""
	if who.begins_with("The "):
		return "Slain by the " + who.substr(4)
	var mob := killer as Mob
	if mob == null or mob.is_boss or mob.title != "" or mob.def.get("named", false):
		return "Slain by " + who
	return "Slain by %s %s" % ["an" if who.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a", who]


func _ready() -> void:
	_it = self
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)
	_big = FontVariation.new()
	_big.base_font = TitleTheme.font("heading")
	_big.variation_embolden = 0.5
	_italic = TitleTheme.font("italic")
	_plain = UiTheme.font("body_bold")
	_dusk = TitleCard.soft_round(INK, 0.85)
	_edge = GradientTexture2D.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.34, 0.55, 0.78, 1.0])
	g.colors = PackedColorArray([Color(INK, 0.0), Color(INK, 0.03), Color(INK, 0.30), Color(INK, 0.72), Color(INK, 0.93)])
	_edge.gradient = g
	_edge.width = 256
	_edge.height = 256
	_edge.fill = GradientTexture2D.FILL_RADIAL
	_edge.fill_from = Vector2(0.5, 0.5)
	_edge.fill_to = Vector2(1.0, 0.5)


func fall(how: String) -> void:
	_how = how
	_t = 0.0
	up = true
	visible = true
	set_process(true)
	if not _veils.is_empty():
		return
	for m in get_tree().get_nodes_in_group("game_menu"):
		if m.get("is_open"):
			m.close()
	var layers := get_tree().get_nodes_in_group(ASIDE)
	for l in get_tree().get_nodes_in_group(DialogueBox.HUD_GROUP) + get_tree().get_nodes_in_group("dialogue_boxes"):
		if not l in layers:
			layers.append(l)
	for l in layers:
		var v := CanvasModulate.new()      # a veil over the whole layer: what is shown or hidden on it is not touched
		l.add_child(v)
		_veils.append(v)


func clear() -> void:
	if up and _it == self:
		up = false
	visible = false
	set_process(false)
	_cost = ""
	_marked = false
	for v in _veils:
		if is_instance_valid(v):
			v.queue_free()
	_veils.clear()


func _exit_tree() -> void:
	clear()
	if _it == self:
		_it = null


## Nothing else is left on the screen.
static func alone() -> bool:
	return up and _it != null and _it._t >= GONE


func _process(delta: float) -> void:
	_t += delta
	for v in _veils:
		if is_instance_valid(v):
			v.color.a = 1.0 - clampf(_t / GONE, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var s := size.y / 900.0
	# the edges come in
	var near := smoothstep(0.0, 1.0, _t / CLOSES)
	var wide := size * lerpf(2.6, 1.5, near)
	draw_texture_rect(_edge, Rect2(size * 0.5 - wide * 0.5, wide), false, Color(1, 1, 1, near))
	# the word, coming to rest
	var k := smoothstep(WORD, WORD + 0.7, _t)
	var top := Vector2(size.x * 0.5, size.y * 0.15)
	var shade := Vector2(size.x * 1.3, size.y * 0.50)
	draw_texture_rect(_dusk, Rect2(top - shade * 0.5, shade), false, Color(1, 1, 1, near))
	var fs := int(104 * s)
	_big.spacing_glyph = int(lerpf(26.0, 14.0, k) * s)
	_line(_big, "FALLEN", top.y + 30 * s, fs, Color(RED, k), s)
	if _how != "":
		_line(_italic, _how, top.y + 84 * s, maxi(int(38 * s), 20), Color(PALE, 0.95 * smoothstep(WORD + 0.3, WORD + 0.9, _t)), s)
	# what it cost, at the size everything else is read at
	if _cost == "":
		return
	var c := smoothstep(COST, COST + 0.35, _t)
	var read := maxi(int(30 * s), 21)
	var under := "It shows on your compass until someone takes it." if _marked else ""
	var tall := read * (3.1 if _marked else 1.8)
	var y := size.y * 0.955 - tall * 0.5
	var band := Vector2(size.x * 1.15, tall * 3.0)
	draw_texture_rect(_dusk, Rect2(size.x * 0.5 - band.x * 0.5, y - band.y * 0.5, band.x, band.y), false, Color(1, 1, 1, c))
	_line(_plain, _cost, y - tall * 0.5 + read * 1.15, read, Color(PALE, c), s)
	if _marked:
		var small := maxi(int(24 * s), 18)
		var w := _line(_plain, under, y + tall * 0.5 - read * 0.45, small, Color(PALE, 0.86 * c), s, small * 0.6)
		var at := Vector2(size.x * 0.5 - w * 0.5 - small * 0.35, y + tall * 0.5 - read * 0.45 - small * 0.32)
		var r := small * 0.36
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), Color(MARK, c))


## One line in the middle, `right` of it by so much; smaller where the picture is too narrow. Gives its width.
func _line(f: Font, text: String, base: float, fs: int, col: Color, s: float, right := 0.0) -> float:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > size.x * 0.9:
		fs = int(fs * size.x * 0.9 / w)
		w = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2(size.x * 0.5 - w * 0.5 + right, base)
	for ring in 4:
		draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int((16 - ring * 4) * s) + 1, Color(INK, col.a * (0.10 + 0.05 * ring)))
	draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	return w

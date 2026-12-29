class_name TitleCard
extends Control
## The card a new stretch of the story opens with: the sign from the stones along the climb (the
## bends of the road, and the flame at the end of them) draws itself, then the words come up under it.
##
##   await hosts.show_title("The Outpost", "Last safe ground before the Wall")

const Wayside := preload("res://scripts/intro/climb_wayside.gd")
const DRAW := 1.5             # seconds the sign takes
const IN := 0.7
const OUT := 0.9
const CHANGE := 1.1           # from the first words to the next
const INK := Color(0.055, 0.035, 0.03)
const LIGHT := Color(1.0, 0.93, 0.78)
const FIRE := Color(1.0, 0.70, 0.30)

var _t := 0.0
var _title := ""
var _under := ""
var _hold := 2.0
var _strokes: Array = []
var _shade := true
var _high := false             # in the upper third, smaller: over your head while you stand there
var _next: Array = []          # [title, under]: comes up in place of the first words, under the same sign
var _turn := -1.0              # seconds into that change
var _alone: Array[CanvasLayer] = []

## Titles of the story shown now or about to be: levels and tips wait for them (SkillBar, EssentialsHud).
static var due := 0
## One is up that has the screen to itself.
static var alone := false
var _big: FontVariation
var _small: Font
var _dusk: GradientTexture2D
var _glow: GradientTexture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_big = FontVariation.new()
	_big.base_font = TitleTheme.font("heading")
	_big.spacing_glyph = 9
	_small = TitleTheme.font("italic")
	_dusk = soft_round(INK, 0.80)
	_glow = soft_round(FIRE, 0.55)
	_strokes = Wayside.road_sign(Vector2.ZERO, 1.0)


## A soft round shade: thick in the middle, and no edge anywhere.
static func soft_round(col: Color, much: float) -> GradientTexture2D:
	var g := Gradient.new()
	var at := PackedFloat32Array()
	var cols := PackedColorArray()
	for k in 17:
		var f := k / 16.0
		at.append(f)
		cols.append(Color(col, much * pow(0.5 + 0.5 * cos(PI * f), 1.35)))
	g.offsets = at
	g.colors = cols
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 512
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


## A soft band behind a line of words: even along the line, gone before its ends, above it and below.
static func soft_band(col: Color, much: float) -> ImageTexture:
	var img := Image.create_empty(128, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		var up := smoothstep(0.0, 0.42, 0.5 - absf((y + 0.5) / 32.0 - 0.5))
		for x in 128:
			img.set_pixel(x, y, Color(col, much * up * smoothstep(0.0, 0.17, 0.5 - absf((x + 0.5) / 128.0 - 0.5))))
	return ImageTexture.create_from_image(img)


## Without `dusk` there is no shade behind it: over open sky that is only a smudge.
func play(title: String, under := "", hold := 2.0, dusk := true, high := false, then: Array = []) -> void:
	_high = high
	_big.variation_embolden = 0.6 if high else 0.0
	_next = then
	_turn = -1.0
	_shade = dusk
	_title = title.to_upper()
	_under = under
	_hold = hold
	_t = 0.0
	visible = true
	set_process(true)
	var tree := get_tree()      # asked once: the card may leave the tree with the scene while the title is up
	if high:
		_step_aside(true)
	while visible:
		await tree.process_frame
	if high:
		_step_aside(false)


## Nothing else on the screen while it is up.
func _step_aside(on: bool) -> void:
	if on == alone:
		return
	alone = on
	DialogueBox.speaking += 1 if on else -1      # the clock and the song's name go by this
	if on:
		for l: CanvasLayer in get_tree().get_nodes_in_group(DialogueBox.HUD_GROUP):
			if l.visible:
				l.visible = false
				_alone.append(l)
		return
	for l in _alone:
		if is_instance_valid(l):
			l.visible = true
	_alone.clear()


func _exit_tree() -> void:
	if visible and _high:
		_step_aside(false)


func _process(delta: float) -> void:
	if not visible:
		return
	modulate.a = 0.0 if DeathCard.up else 1.0      # it waits until you are awake
	if DeathCard.up:
		return
	_t += delta
	if not _next.is_empty() and _t > DRAW + IN + _hold:
		_turn = maxf(_turn, 0.0) + delta
		_t -= delta                      # the sign stays
		if _turn >= CHANGE * 0.5 and _title != _next[0].to_upper():
			_title = String(_next[0]).to_upper()
			_under = _next[1]
		if _turn >= CHANGE:
			_next = []
			_turn = -1.0
			_t = DRAW + IN + 0.5
	if _t > DRAW + IN + _hold + OUT:
		visible = false
	queue_redraw()


func _draw() -> void:
	var gone := smoothstep(0.0, 1.0, (_t - DRAW - IN - _hold) / OUT)
	var a := 1.0 - gone
	var s := size.y / 900.0 * (0.74 if _high else 1.0)
	var mid := Vector2(size.x * 0.5, size.y * (0.245 if _high else 0.42))
	# a breath of dusk behind it, so it reads on snow and at noon
	var wide := Vector2(1500.0, 760.0) * s
	if _shade:
		draw_texture_rect(_dusk, Rect2(mid - wide * 0.5 - Vector2(0, 40 * s), wide), false, Color(1, 1, 1, a * smoothstep(DRAW * 0.5, DRAW + IN, _t)))
		if _high:      # it stands before whatever is there, a white wall too: the shade comes down from the top of the picture
			draw_texture_rect(_dusk, Rect2(size.x * 0.5 - size.x * 0.75, mid.y - size.y * 0.42, size.x * 1.5, size.y * 0.84), false, Color(1, 1, 1, a * smoothstep(DRAW * 0.3, DRAW, _t)))
	# the road, bend by bend
	var foot := mid + Vector2(0, -40 * s)
	var size_px := 168.0 * s
	var drawn := smoothstep(0.0, 1.0, _t / (DRAW * 0.8))
	_stroke(_strokes[0], drawn, foot, size_px, LIGHT, 3.4 * s, a)
	# the flame catches when the road reaches it
	var lit := smoothstep(DRAW * 0.72, DRAW, _t)
	if lit > 0.1:
		var pts := PackedVector2Array()
		for p: Vector2 in _strokes[1]:
			var q := p - Vector2(0, 0.86)
			q.x += 0.02 * sin(_t * 8.0 + q.y * 9.0) * maxf(q.y, 0.0) * 4.0
			pts.append(foot + Vector2(q.x * lit, -(0.86 + q.y * lit)) * size_px)
		pts = _round(pts)
		var centre := foot + Vector2(0, -1.02) * size_px
		var glow := Vector2.ONE * size_px * 1.7
		draw_texture_rect(_glow, Rect2(centre - glow * 0.5, glow), false, Color(1, 1, 1, lit * a))
		if not Geometry2D.triangulate_polygon(pts).is_empty():
			draw_colored_polygon(pts, Color(FIRE, a))
		draw_polyline(pts, Color(LIGHT, a), 1.6 * s, true)
	# the words
	if _turn >= 0.0:
		a *= absf(cos(PI * clampf(_turn / CHANGE, 0.0, 1.0)))
	var up := smoothstep(DRAW * 0.55, DRAW + IN, _t)
	var fs := int((72 if _high else 58) * s)
	_big.spacing_glyph = int(lerpf(17.0, 9.0, up) * s)
	var w := _big.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_words(_big, _title, Vector2(mid.x - w * 0.5, mid.y + 44 * s), fs, Color(LIGHT, up * a), s)
	if _under != "":
		var up2 := smoothstep(DRAW * 0.9, DRAW + IN + 0.5, _t)
		var line := up2 * w * 0.5
		var y := mid.y + 66 * s
		for sx: float in [-1.0, 1.0]:
			draw_line(Vector2(mid.x + sx * 9.0 * s, y), Vector2(mid.x + sx * maxf(line, 9.0 * s), y), Color(LIGHT, 0.5 * a * up2), 1.2 * s, true)
		var fs2 := int((40 if _high else 30) * s)
		var w2 := _small.get_string_size(_under, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		_words(_small, _under, Vector2(mid.x - w2 * 0.5, y + (44 if _high else 34) * s), fs2, Color(LIGHT, 0.92 * up2 * a), s)


func _words(f: Font, text: String, at: Vector2, fs: int, col: Color, s: float) -> void:
	# a soft edge of its own: thin dark rings, one inside the other
	for ring in 6:
		draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int((26 - ring * 4) * s), Color(INK, col.a * (0.05 + 0.035 * ring)))
	draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## As much of the line as has been drawn by now, with a hand's thick and thin in it.
## A closed outline with its corners turned into curves; the topmost point stays a point.
func _round(ring: PackedVector2Array) -> PackedVector2Array:
	var n := ring.size()
	if ring[0].distance_to(ring[n - 1]) < 1.0:
		n -= 1
	var top := 0
	for i in n:
		if ring[i].y < ring[top].y:
			top = i
	var out := PackedVector2Array()
	for i in n:
		var a := ring[i]
		var b := ring[(i + 1) % n]
		var before := a if i == top else ring[(i - 1 + n) % n]
		var after := b if (i + 1) % n == top else ring[(i + 2) % n]
		for k in 5:
			out.append(a.cubic_interpolate(b, before, after, k / 5.0))
	return out


func _stroke(pts: PackedVector2Array, much: float, at: Vector2, s: float, col: Color, wide: float, a: float) -> void:
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	var left := total * much
	for i in pts.size() - 1:
		if left <= 0.0:
			return
		var d := pts[i].distance_to(pts[i + 1])
		var f := minf(left / d, 1.0)
		left -= d
		var p := at + Vector2(pts[i].x, -pts[i].y) * s
		var q := at + Vector2(lerpf(pts[i].x, pts[i + 1].x, f), -lerpf(pts[i].y, pts[i + 1].y, f)) * s
		for ring in 3:
			draw_line(p, q, Color(INK, 0.16 * a), wide * (5.5 - 1.7 * ring), true)
		draw_line(p, q, Color(col, a), wide, true)
		draw_circle(p, wide * 0.5, Color(col, a), true, -1.0, true)

class_name LoadingVignette
extends Control
## One loading-screen scene: a full-screen painted backdrop (a canvas shader)
## with two particle layers drawn in code on top, and a small toy for the
## player to play with while the next place loads.
##
## Subclasses set the text fields in _init() and override:
##   _shader() -> String     fragment code (COMMON is prepended)
##   _setup()                build particles once the size is known
##   _tick(delta)            move things, push shader uniforms
##   _draw_fx(ci, additive)  draw particles (additive layer glows)
##   _on_press(pos) / _on_release(pos) / _on_move(pos, rel)
## Every showing is randomised through `rng` and the shader's `seed`.

## Shown under the destination name.
var title := ""
## One line of flavour text.
var lore := ""
## What the toy does, e.g. "Click to release a lantern".
var hint := ""
## Regions this scene suits (see LoadingScreen.REGION_OF_SPAWN), plus
## &"outpost", &"title", &"any".
var tags: Array = []

var interacted := false
var _touched_at := -1.0e9    # t of the last press or drag
var rng := RandomNumberGenerator.new()
var t := 0.0
var mouse := Vector2.ZERO
var mouse_down := false
var bg_material: ShaderMaterial
## True when a painted backdrop (art/loading/) replaced the shader; effects the
## shader used to paint are then drawn on the particle layers instead.
var art_mode := false

## Where the painting sits, in stage coordinates (the painting is scaled to
## cover the screen, so on a screen of another shape some of it is cut off).
## Place things on the painting with art(u, v), never with fractions of `size`.
var art_rect := Rect2()
## Set when _art_shader() gives code: the painting is drawn through it.
var art_material: ShaderMaterial

## Everything (painting and particles) hangs on one stage that breathes in
## and out very slowly and leans a little away from the cursor.
var _stage: Control
var _art: TextureRect
var _stage_lean := Vector2.ZERO
var _bg: ColorRect
var _fx_mix: Control
var _fx_add: Control

## The paintings in art/loading/ are all 16:9.
const ART_ASPECT := 16.0 / 9.0
const ZOOM := 1.045          # overscan, so breathing and leaning never show an edge
const BREATHE := 0.012
const LEAN := 0.009          # of the screen height, at the screen's edge

static var _glow_tex: Texture2D
static var _shaders := {}   # code -> Shader: each compiles once a game, not once a showing
## On while LoadingScreen warms the curtain on the title: paintings are not read.
static var warming := false

## Shared shader helpers. Coordinates in the fragment code: uv (0..1, y up),
## p = (uv.x * aspect, uv.y). Uniforms: res, seed, t, mouse (uv, y up).
const COMMON := """
shader_type canvas_item;
uniform vec2 res = vec2(1920.0, 1080.0);
uniform float seed = 0.0;
uniform float t = 0.0;
uniform vec2 mouse = vec2(0.5, 0.5);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}
float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * noise(p);
		p = p * 2.07 + vec2(5.3, 11.7);
		a *= 0.5;
	}
	return v;
}
// Sharp, mountain-like ridges.
float ridged(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 5; i++) {
		float n = 1.0 - abs(noise(p) * 2.0 - 1.0);
		v += a * n * n;
		p = p * 2.1 + vec2(3.1, 7.7);
		a *= 0.48;
	}
	return v;
}
// 1 below the line y = h, softly anti-aliased.
float below(float y, float h) {
	float w = 1.2 / res.y;
	return 1.0 - smoothstep(h - w, h + w, y);
}
float star_field(vec2 p, float scale, float density) {
	vec2 q = p * scale;
	vec2 g = floor(q);
	vec2 f = fract(q) - 0.5;
	float h = hash(g + seed * 0.37);
	vec2 o = vec2(hash(g + 3.7), hash(g + 9.1)) - 0.5;
	float d = length(f - o * 0.7) * res.y / scale;
	float tw = 0.55 + 0.45 * sin(t * (0.7 + h * 2.5) + h * 60.0);
	return step(1.0 - density, h) * (1.0 - smoothstep(0.2, 1.6, d)) * tw * (0.35 + 0.65 * hash(g + 1.3));
}
// Stylised mountain range: sharp peaks with clean faces. x in p units.
// Returns (height 0..1, lit) where lit = 1 on the face turned toward +x.
vec2 peaks(float x, float s, float freq) {
	float cx = x * freq;
	float c = floor(cx);
	float best = -9.0;
	float lit = 0.0;
	for (int k = -2; k <= 2; k++) {
		float cc = c + float(k);
		float hgt = 0.35 + 0.65 * hash(vec2(cc, s));
		float ctr = cc + 0.2 + 0.6 * hash(vec2(cc, s + 1.0));
		float slope = 0.7 + 0.6 * hash(vec2(cc, s + 2.0));
		float d = cx - ctr;
		float h = hgt - abs(d) * slope;
		if (h > best) {
			best = h;
			lit = step(0.0, d);
		}
	}
	return vec2(best + 0.05 * (fbm3(vec2(cx * 4.0, s)) - 0.5), lit);
}
// Rounded cumulus tops: height of the billow at x (p units).
float billow(float x, float s, float freq) {
	float cx = x * freq;
	float c = floor(cx);
	float best = 0.0;
	for (int k = -1; k <= 1; k++) {
		float cc = c + float(k);
		float r = 0.45 + 0.5 * hash(vec2(cc, s));
		float ctr = cc + 0.5 + (hash(vec2(cc, s + 1.0)) - 0.5) * 0.5;
		float d = cx - ctr;
		best = max(best, sqrt(max(r * r - d * d, 0.0)) * (0.6 + 0.4 * hash(vec2(cc, s + 2.0))));
	}
	return best / freq;
}
vec3 finish(vec3 col, vec2 uv) {
	vec2 c = uv - 0.5;
	col *= 1.0 - 0.42 * pow(length(c * vec2(1.1, 1.3)), 2.2);
	col += (hash(uv * res + fract(t) * 91.0) - 0.5) * 0.018;
	return col;
}
"""


## Shared header for _art_shader() code.
const ART_COMMON := """
shader_type canvas_item;
uniform float t = 0.0;
float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
"""


## The one Shader for this code (kept, so it is compiled once).
static func shader_for(code: String) -> Shader:
	if not _shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		_shaders[code] = sh
	return _shaders[code]


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	rng.randomize()


func _ready() -> void:
	if size.x < 2.0:
		size = get_viewport_rect().size
	_stage = Control.new()   # sized by _layout(), not anchored: it is scaled and moved
	_stage.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_stage)
	_bg = ColorRect.new()
	_bg.set_anchors_preset(PRESET_FULL_RECT)
	_bg.mouse_filter = MOUSE_FILTER_IGNORE
	_bg.color = Color(0.05, 0.05, 0.08)
	var art := "res://art/loading/%s.jpg" % get_script().resource_path.get_file().get_basename()
	var painted := ResourceLoader.exists(art)
	var code := _shader()
	if code != "" and painted:
		bg_material = ShaderMaterial.new()   # never seen: not worth compiling, only holds what subclasses set
	elif code != "":
		bg_material = ShaderMaterial.new()
		bg_material.shader = shader_for(COMMON + code)
		bg_material.set_shader_parameter("seed", rng.randf_range(0.0, 100.0))
		_bg.material = bg_material
	_stage.add_child(_bg)
	# Painted backdrop: res://art/loading/<vignette>.jpg replaces the shader
	# (kept hidden so subclasses can still push uniforms safely).
	if painted:
		_art = TextureRect.new()
		_hang(_art, art)
		_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_art.stretch_mode = TextureRect.STRETCH_SCALE
		_art.mouse_filter = MOUSE_FILTER_IGNORE
		var art_code := _art_shader()
		if art_code != "":
			art_material = ShaderMaterial.new()
			art_material.shader = shader_for(ART_COMMON + art_code)
			_art.material = art_material
		_stage.add_child(_art)
		# _bg stays behind it, plain dark: without it a slow disk showed an empty grey screen until the picture came
		art_mode = true
	_fx_mix = _layer(false)
	_fx_add = _layer(true)
	_layout()
	resized.connect(_layout)
	mouse = art(0.5, 0.45)
	_setup()


## True once the painting (if this vignette has one) is in.
func painting_ready() -> bool:
	return _art == null or _art.texture != null


func _layout() -> void:
	_stage.size = size
	_stage.pivot_offset = size * 0.5
	var w := maxf(size.x, size.y * ART_ASPECT)
	var h := w / ART_ASPECT
	art_rect = Rect2((size - Vector2(w, h)) * 0.5, Vector2(w, h))
	if _art:
		_art.position = art_rect.position
		_art.size = art_rect.size


## A point on the painting (u, v from its top left, 0..1) in stage coordinates.
func art(u: float, v: float) -> Vector2:
	return art_rect.position + Vector2(u, v) * art_rect.size


## The painting's (u, v) under a stage point.
func art_uv(pos: Vector2) -> Vector2:
	return (pos - art_rect.position) / art_rect.size


## Reads a texture on a thread and hands it to `done` when it's there.
func load_later(path: String, done: Callable) -> void:
	if not ResourceLoader.exists(path):
		return
	if ResourceLoader.has_cached(path):
		done.call(load(path))
		return
	ResourceLoader.load_threaded_request(path)
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await (Engine.get_main_loop() as SceneTree).process_frame
	var res := ResourceLoader.load_threaded_get(path)
	if is_instance_valid(self) and is_inside_tree():
		done.call(res)


## The picture is read on a thread and comes up within the curtain's fade.
func _hang(tr: TextureRect, art: String) -> void:
	if warming:   # only the drawing is being warmed: a stand-in picture will do
		var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
		img.fill(Color(0.2, 0.2, 0.25))
		tr.texture = ImageTexture.create_from_image(img)
		return
	if ResourceLoader.has_cached(art):
		tr.texture = load(art)
		return
	tr.modulate.a = 0.0
	ResourceLoader.load_threaded_request(art)
	while ResourceLoader.load_threaded_get_status(art) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await (Engine.get_main_loop() as SceneTree).process_frame
	var tex := ResourceLoader.load_threaded_get(art) as Texture2D   # always taken, or it stays queued
	if is_instance_valid(tr) and tr.is_inside_tree():
		tr.texture = tex
		tr.create_tween().tween_property(tr, "modulate:a", 1.0, 0.25)


func _layer(additive: bool) -> Control:
	var c := Control.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		c.material = m
	c.draw.connect(func() -> void: _draw_fx(c, additive))
	_stage.add_child(c)
	return c


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)   # a hitch while the world builds shouldn't teleport things
	t += delta
	if bg_material:
		bg_material.set_shader_parameter("t", t)
		bg_material.set_shader_parameter("res", size)
		bg_material.set_shader_parameter("mouse", Vector2(mouse.x / maxf(size.x, 1.0), 1.0 - mouse.y / maxf(size.y, 1.0)))
	if art_material:
		art_material.set_shader_parameter("t", t)
	# breathe and lean (the painting and its particles together)
	var lean := Vector2.ZERO
	if size.x > 1.0:
		lean = (mouse / size - Vector2(0.5, 0.5)) * -2.0
	_stage_lean = _stage_lean.lerp(lean.clamp(Vector2(-1, -1), Vector2(1, 1)), 1.0 - exp(-delta * 1.2))
	var z := ZOOM + BREATHE * sin(t * 0.12)
	_stage.scale = Vector2(z, z)
	_stage.position = (_stage_lean + Vector2(sin(t * 0.05), cos(t * 0.04)) * 0.25) * size.y * LEAN
	_tick(delta)
	_fx_mix.queue_redraw()
	_fx_add.queue_redraw()


## Seconds since the player last pressed or dragged on the toy (huge if never).
func busy_for() -> float:
	return t - _touched_at


func _gui_input(e: InputEvent) -> void:
	# Particles live on the stage: hand the toy stage coordinates.
	if _stage and (e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag):
		var inv := _stage.get_transform().affine_inverse()
		e = e.duplicate()
		e.position = inv * e.position
		if e is InputEventMouseMotion or e is InputEventScreenDrag:
			e.relative = inv.basis_xform(e.relative)
	if (e is InputEventMouseButton and e.pressed) or e is InputEventScreenTouch or e is InputEventScreenDrag \
			or (e is InputEventMouseMotion and mouse_down):
		_touched_at = t
	if e is InputEventMouseMotion:
		mouse = e.position
		_on_move(e.position, e.relative)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		mouse = e.position
		mouse_down = e.pressed
		if e.pressed:
			interacted = true
			_on_press(e.position)
		else:
			_on_release(e.position)
	elif e is InputEventScreenTouch:
		mouse = e.position
		mouse_down = e.pressed
		if e.pressed:
			interacted = true
			_on_press(e.position)
		else:
			_on_release(e.position)
	elif e is InputEventScreenDrag:
		mouse = e.position
		_on_move(e.position, e.relative)


## A gamepad "interact" lands in the middle of the screen (or near it).
func poke_center() -> void:
	interacted = true
	_touched_at = t
	var p := art(rng.randf_range(0.35, 0.65), rng.randf_range(0.3, 0.6))
	mouse = p
	_on_press(p)
	_on_release(p)


# --- for subclasses ---------------------------------------------------------

func _shader() -> String:
	return ""

## Fragment code drawn over the painting (ART_COMMON is prepended; the
## painting is TEXTURE at UV, `t` is the time). Empty: plain painting.
func _art_shader() -> String:
	return ""

func _setup() -> void:
	pass

func _tick(_delta: float) -> void:
	pass

func _draw_fx(_ci: CanvasItem, _additive: bool) -> void:
	pass

func _on_press(_pos: Vector2) -> void:
	pass

func _on_release(_pos: Vector2) -> void:
	pass

func _on_move(_pos: Vector2, _rel: Vector2) -> void:
	pass


# --- drawing helpers --------------------------------------------------------

static func glow_texture() -> Texture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.12, 0.3, 0.55, 0.8, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.3),
				Color(1, 1, 1, 0.09), Color(1, 1, 1, 0.02), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 128
		tex.height = 128
		_glow_tex = tex
	return _glow_tex


## A soft round light of radius r (use on the additive layer).
func glow(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect(glow_texture(), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, col)


## A fading trail through `pts` (oldest first), on either layer.
func trail(ci: CanvasItem, pts: Array, col: Color, width: float) -> void:
	var n := pts.size()
	for i in range(1, n):
		var k := float(i) / float(n)
		var c := col
		c.a *= k * k
		ci.draw_line(pts[i - 1], pts[i], c, maxf(width * k, 1.0), true)


func uv_of(pos: Vector2) -> Vector2:
	return Vector2(pos.x / maxf(size.x, 1.0), 1.0 - pos.y / maxf(size.y, 1.0))


func pick(arr: Array):
	return arr[rng.randi() % arr.size()]

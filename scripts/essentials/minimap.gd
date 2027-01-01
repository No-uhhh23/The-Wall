class_name Minimap
extends Control
## The round minimap in the top right corner (Noah, Dec 21). It turns with the
## camera: up is where you look, the red N on the rim shows north. EssentialsHud
## makes it and hands it the compass markers; gates come from GateLocks, so ones
## you haven't unlocked stay hidden. The ground under it is MiniCharts.
##
## HUD panels that live in this corner call Minimap.sit_below(panel): they slide
## under the minimap while it is on, and back up when it is switched off.

const SIZE := 150.0
const MARGIN := 20.0
const GAP := 14.0
const GROUP := "under_minimap"
const VEILED := "right_side_text"      # other text on the right that makes way with those panels
const SHADER := preload("res://scenes/ui/menus/minimap.gdshader")
const RADIUS_TOWN := 65.0
const RADIUS_CAVE := 48.0
const RADIUS_BEYOND := 150.0
## Markers that wait on the rim when they are too far away to fit.
const RIM_KINDS := ["quest", "pin", "fallen", "robber", "home", "treasure", "heart", "friend"]

var hud: EssentialsHud
var beyond := false

var _ground: ColorRect
var _mat: ShaderMaterial
var _over: Control
var _rim: Control            # what never turns: drawn once, not with every step
var _rim_seen := []
var _gates: Array = []       # [{kind, pos}]
var _shafts: Array = []      # the outpost's list
var _arrivals := {}          # beyond: where each gate really stands
var _radius := RADIUS_TOWN
var _danger := false         # outside the outpost's safe zone: the rim turns red
var _seen := []              # what the last drawing showed


## Keeps a top-right panel clear of the minimap. Call once its offsets are set.
static func sit_below(panel: Control) -> void:
	panel.set_meta("top", panel.offset_top)
	panel.add_to_group(GROUP)
	_place(panel, _shift(panel.get_viewport_rect().size.x) if panel.is_inside_tree() else _shift(INF))


## Fades those panels away while something else needs the corner, and back.
static func veil(tree: SceneTree, on: bool) -> void:
	for p in tree.get_nodes_in_group(GROUP) + tree.get_nodes_in_group(VEILED):
		(p as Control).create_tween().tween_property(p, "modulate:a", 0.0 if on else 1.0, 0.5)


## Where the free space under the minimap starts.
static func bottom(width: float) -> float:
	return MARGIN + _shift(width)


static func _shift(width: float) -> float:
	return _top(width) + SIZE + GAP - MARGIN if EssentialsSettings.get_value("minimap") else 0.0


## Beside the compass, or under it where a big interface leaves no room.
static func _top(width: float) -> float:
	return MARGIN if width * 0.5 - EssentialsHud.STRIP_W * 0.5 > SIZE + MARGIN else 96.0


static func _place(panel: Control, shift: float) -> void:
	panel.offset_top = float(panel.get_meta("top")) + shift
	panel.offset_bottom = panel.offset_top


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -MARGIN - SIZE
	offset_right = -MARGIN
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_ground = ColorRect.new()
	_ground.set_anchors_preset(PRESET_FULL_RECT)
	_ground.mouse_filter = MOUSE_FILTER_IGNORE
	_ground.material = _mat
	_ground.visible = false
	add_child(_ground)
	_rim = Control.new()
	_rim.set_anchors_preset(PRESET_FULL_RECT)
	_rim.mouse_filter = MOUSE_FILTER_IGNORE
	_rim.draw.connect(_draw_rim)
	add_child(_rim)
	_over = Control.new()
	_over.set_anchors_preset(PRESET_FULL_RECT)
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)
	EssentialsSettings.changed().connect(func(k: String, _v: Variant) -> void:
		if k == "minimap":
			_layout())
	get_viewport().size_changed.connect(_layout)
	_layout()
	_make_ground()


func _layout() -> void:
	if not is_inside_tree():
		return
	var width := get_viewport_rect().size.x
	offset_top = _top(width)
	offset_bottom = offset_top + SIZE
	for p in get_tree().get_nodes_in_group(GROUP):
		_place(p, _shift(width))


func _make_ground() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	beyond = scene.scene_file_path == BeyondTravel.BEYOND_SCENE
	if beyond:
		_radius = RADIUS_BEYOND
		if scene.get("gen"):
			_arrivals = scene.gen.arrivals
		await MiniCharts.make_beyond(scene.get("gen"))
		if MiniCharts.land_heights == null:
			return
		_mat.set_shader_parameter("land", true)
		_mat.set_shader_parameter("chart", MiniCharts.land_ground)
		_mat.set_shader_parameter("heights", MiniCharts.land_heights)
		_mat.set_shader_parameter("trails", MiniCharts.land_trails)
		_mat.set_shader_parameter("grid", BeyondWorldGen.SPACING)
		_mat.set_shader_parameter("rim_chart", MiniCharts.rim_ground)
		_mat.set_shader_parameter("rim_heights", MiniCharts.rim_heights)
		_mat.set_shader_parameter("rim_pos", MapCharts.world_rect().position)
		_mat.set_shader_parameter("rim_size", MapCharts.world_rect().size)
		var r := MapCharts.beyond_rect()
		_mat.set_shader_parameter("rect_pos", r.position)
		_mat.set_shader_parameter("rect_size", r.size)
	else:
		var outpost := scene.find_child("Outpost", true, false)
		if outpost and "shafts" in outpost:
			_shafts = outpost.shafts
		await MiniCharts.make_outpost(self)
		if MiniCharts.outpost_chart == null:
			return
		_mat.set_shader_parameter("chart", MiniCharts.outpost_chart)
		_mat.set_shader_parameter("level", MiniCharts.outpost_level)
		_mat.set_shader_parameter("rect_pos", MiniCharts.outpost_rect.position)
		_mat.set_shader_parameter("rect_size", MiniCharts.outpost_rect.size)
	_ground.visible = true


var _on_side := -1      # which side of the town the ground is drawn from
var _next_side := -1    # and which sheet lies beside it

## Out of town the ground comes from the sheets of the land beside it (MapCharts.capture_sides).
func _side_ground() -> void:
	if beyond or MiniCharts.outpost_chart == null:
		return
	var x := _here().x
	if absf(x) > 170.0 and MapCharts.side_textures.is_empty():
		MapCharts.capture_sides(self)
	var want := -1 if absf(x) < 285.0 or MapCharts.side_textures.is_empty() else int(x > 0.0)
	var next := -1 if MapCharts.side_textures.is_empty() else int(x > 0.0)      # the land's sheet on this side of town
	if want == _on_side and next == _next_side:
		return
	_on_side = want
	_next_side = next
	if next >= 0:      # near the seam both show: whichever is not under your feet lies beside it
		var other: Rect2 = MapCharts.SIDE_RECTS[next] if want < 0 else MiniCharts.outpost_rect
		_mat.set_shader_parameter("beside", MapCharts.side_textures[next] if want < 0 else MiniCharts.outpost_chart)
		_mat.set_shader_parameter("beside_level", 1.0 if want < 0 else MiniCharts.outpost_level)
		_mat.set_shader_parameter("beside_pos", other.position)
		_mat.set_shader_parameter("beside_size", other.size)
	var r: Rect2 = MiniCharts.outpost_rect if want < 0 else MapCharts.SIDE_RECTS[want]
	_mat.set_shader_parameter("out_of_town", want >= 0)
	_mat.set_shader_parameter("chart", MiniCharts.outpost_chart if want < 0 else MapCharts.side_textures[want])
	_mat.set_shader_parameter("level", MiniCharts.outpost_level if want < 0 else 1.0)
	_mat.set_shader_parameter("rect_pos", r.position)
	_mat.set_shader_parameter("rect_size", r.size)


## Called with the compass's own scan, twice a second.
func rescan() -> void:
	_side_ground()
	_gates.clear()
	if beyond:
		var home := GateLocks.nearest_open(get_tree(), hud.player.global_position)
		for k: StringName in BeyondTravel.SPAWNS:
			if not GateLocks.is_open(k):
				continue
			var at: Vector3 = _arrivals[k][0] if _arrivals.has(k) else Vector3.ZERO
			var xz: Vector2 = Vector2(at.x, at.z) if _arrivals.has(k) else BeyondTravel.SPAWNS[k].xz
			_gates.append({"kind": "home" if home and home.name == k else "shaft", "xz": xz})
	else:
		for s in _shafts:
			if GateLocks.is_open(s.spawn):
				_gates.append({"kind": "shaft", "xz": Vector2(s.mouth.x, s.mouth.z)})
	_seen = []


## Gates the minimap may show right now (for tests).
func gates() -> Array:
	return _gates


func _here() -> Vector2:
	return Vector2(hud.player.global_position.x, hud.player.global_position.z)


func refresh(delta: float) -> void:
	var p := _here()
	if not beyond:
		var want := RADIUS_CAVE if p.y < WallCavern.FACE_Z - 8.0 else RADIUS_TOWN
		_radius = move_toward(_radius, want, delta * 20.0)
	var turn := deg_to_rad(-hud.heading())
	_danger = not beyond and not Combat.in_safe_zone(hud.player)
	if _rim_seen != [_danger, _ground.visible]:
		_rim_seen = [_danger, _ground.visible]
		_rim.queue_redraw()
	var now := [p.snapped(Vector2(0.05, 0.05)), snappedf(turn, 0.002), _radius, _danger]
	if now == _seen:
		return   # standing still: nothing to redraw
	_seen = now
	_mat.set_shader_parameter("centre", p)
	_mat.set_shader_parameter("turn", turn)
	_mat.set_shader_parameter("radius", _radius)
	_over.queue_redraw()


## Metres from the player to pixels from the middle.
func to_map(offset: Vector2, turn: float) -> Vector2:
	return offset.rotated(turn) * (SIZE * 0.5 / _radius)


func _draw_rim() -> void:
	var c := Vector2(SIZE, SIZE) * 0.5
	var r := SIZE * 0.5
	var gold: Color = UiTheme.C.gold
	var dark := Color(0.05, 0.04, 0.07, 0.92)
	if not _ground.visible:
		_rim.draw_circle(c, r, Color(dark, 0.6))
	_rim.draw_arc(c, r, 0, TAU, 96, dark, 5.0, true)
	var rim_col: Color = UiTheme.C.crimson_bright if _danger else gold
	_rim.draw_arc(c, r, 0, TAU, 96, rim_col, 3.2 if _danger else 1.6, true)
	_rim.draw_arc(c, r - 3.5, 0, TAU, 96, Color(rim_col, 0.3), 1.0, true)
	if _danger:      # and teeth all round it, for who can't tell the red
		for i in 24:
			var d := Vector2.from_angle(TAU * i / 24.0)
			var n := d.orthogonal() * 3.6
			_rim.draw_colored_polygon(PackedVector2Array([c + d * (r - 1.0) + n, c + d * (r - 8.0), c + d * (r - 1.0) - n]), rim_col)


func _draw_over() -> void:
	if hud == null or hud.player == null or not is_instance_valid(hud.player):
		return
	var c := Vector2(SIZE, SIZE) * 0.5
	var r := SIZE * 0.5
	var gold: Color = UiTheme.C.gold
	var dark := Color(0.05, 0.04, 0.07, 0.92)
	var turn := deg_to_rad(-hud.heading())
	for i in 4:
		var d := Vector2(0, -1).rotated(turn + i * PI * 0.5)
		if i > 0:
			UiTheme.draw_diamond(_over, c + d * r, 3.0, gold)
	var p := _here()
	# The first has the best right to its place (the star), and is drawn last, on top.
	var signs := []
	for m: Dictionary in hud._markers:
		if not m.kind in ["shaft", "home"]:      # _gates has them already
			_place_mark(signs, Vector2(m.pos.x, m.pos.z) - p, turn, m.kind)
	for g in _gates:
		_place_mark(signs, g.xz - p, turn, g.kind)
	signs.reverse()
	for s: Array in signs:
		# The nearest gate wears a ring, so it is told from the others without its colour.
		EssentialsHud.MarkSigns.draw(_over, s[0], c + s[1], 8.0 if s[0] == "quest" else 6.5, EssentialsHud.MarkSigns.LIGHT, EssentialsHud.MarkSigns.DARK, s[0] == "home")
	var font := UiTheme.font("heading_bold")
	var north := c + Vector2(0, -1).rotated(turn) * r
	_over.draw_circle(north, 8.5, dark)
	_over.draw_arc(north, 8.5, 0, TAU, 24, gold, 1.0, true)
	var tw := font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	_over.draw_string(font, north + Vector2(-tw * 0.5, 4.3), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiTheme.C.crimson_bright)
	var tri := PackedVector2Array([c + Vector2(0, -8), c + Vector2(5.5, 6), c + Vector2(0, 3), c + Vector2(-5.5, 6)])
	_over.draw_colored_polygon(tri, UiTheme.C.gold_bright)
	tri.append(tri[0])
	_over.draw_polyline(tri, UiTheme.C.ink, 1.4, true)


## Where a sign goes. Those that wait on the rim stand side by side, not on one another.
func _place_mark(signs: Array, offset: Vector2, turn: float, kind: String) -> void:
	var at := to_map(offset, turn)
	var rim := SIZE * 0.5 - 9.0
	var out := at.length() > rim
	if out:
		if not kind in RIM_KINDS:
			return
		at = at.normalized() * rim
		var way := 1.0
		for s: Array in signs:
			if s[2] and s[1].distance_to(at) < 20.0:
				way = signf(s[1].cross(at)) if s[1].cross(at) != 0.0 else 1.0
				break
		for i in 12:
			if not signs.any(func(s: Array) -> bool: return s[2] and s[1].distance_to(at) < 20.0):
				break
			at = at.rotated(way * 0.1)
	signs.append([kind, at, out])

extends TextureRect
## The sheet under the Map tab's pins, drawn in ink for exactly the part that is looked at, at the screen's own
## resolution: nothing on it is ever a stretched picture. It is drawn again only when the view moves, so an open map
## that lies still costs nothing. Two sheets: the land beyond (ink_land.gdshader, from MapCharts.ink, with the trails
## and the drawings of the places you have found) and the Outpost with the land on both sides (town_chart.gd).

const LAND := preload("res://scenes/ui/menus/ink_land.gdshader")
const TRAIL := preload("res://scenes/ui/menus/ink_trail.gdshader")
const TRAILS := preload("res://scripts/beyond/beyond_trails.gd")
const GROUND := preload("res://scenes/ui/menus/town_chart_ground.gdshader")
const LINES := preload("res://scenes/ui/menus/ink_lines.gdshader")
const PLACE := preload("res://scenes/ui/menus/ink_place.gdshader")
const PLACES := "res://art/map/places.json"
const STAMPS := "res://art/map/stamps.png"

static var _ribbons: ArrayMesh      # the trails; made once

var _vp := SubViewport.new()
var _ground := ColorRect.new()
var _world := Node2D.new()          # in metres
var _inked: Array[ShaderMaterial] = []      # those that want to know how close we are
var _drawings: Array = []           # [Sprite2D, its book entry]
var which := ""                     # "beyond", "outpost" or ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp.disable_3d = true
	_vp.msaa_2d = Viewport.MSAA_4X
	_vp.gui_disable_input = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_ground.material = ShaderMaterial.new()
	(_ground.material as ShaderMaterial).shader = LAND
	_vp.add_child(_ground)
	_vp.add_child(_world)
	add_child(_vp)
	texture = _vp.get_texture()


func clear() -> void:
	which = ""
	visible = false
	for c in _world.get_children():
		_world.remove_child(c)
		c.queue_free()
	_inked.clear()
	_drawings.clear()


func show_beyond() -> void:
	clear()
	which = "beyond"
	visible = true
	_ground.visible = true
	var m := _ground.material as ShaderMaterial
	for k: String in MapCharts.ink:
		m.set_shader_parameter(k, MapCharts.ink[k])
	m.set_shader_parameter("stamps", load(STAMPS))
	m.set_shader_parameter("sheet_pos", MapCharts.world_rect().position)
	m.set_shader_parameter("sheet_size", MapCharts.world_rect().size)
	if _ribbons == null:
		_ribbons = _trail_mesh()
	for k in 2:
		var t := MeshInstance2D.new()
		t.mesh = _ribbons
		t.material = _mat(TRAIL)
		(t.material as ShaderMaterial).set_shader_parameter("under", k == 0)
		_world.add_child(t)
		_inked.append(t.material)
	var rose := MeshInstance2D.new()
	rose.mesh = _rose()
	rose.material = _mat(LINES)
	(rose.material as ShaderMaterial).set_shader_parameter("stamps", load(STAMPS))
	_world.add_child(rose)
	_inked.append(rose.material)
	_lay_drawings()


## A compass rose on the empty paper north-west of the land.
static func _rose() -> ArrayMesh:
	var pen := preload("res://scripts/ui/menus/ink_pen.gd").new()
	var ink := Color(0.17, 0.115, 0.085)
	var at := Vector2(-5900, -5500)
	for r: Array in [[700.0, 1.0], [655.0, 0.5], [330.0, 0.6]]:
		pen.ring(at, r[0], Color(ink, 0.8), r[1])
	for i in 72:
		var d := Vector2.from_angle(TAU * i / 72.0)
		pen.stroke(at + d * 655.0, at + d * (700.0 if i % 6 else 745.0), Color(ink, 0.7), 0.5)
	for turn in [1, 0]:      # the four winds over the four between them
		for i in 4:
			var d := Vector2.UP.rotated(PI * 0.5 * i + PI * 0.25 * turn)
			var long := 1020.0 if turn == 0 else 560.0
			var hip := 130.0 if turn == 0 else 105.0
			for s: float in [-1.0, 1.0]:
				var side := at + (d + d.orthogonal() * s).normalized() * hip * 1.41
				pen.fill(PackedVector2Array([at, side, at + d * long]), Color(0.36, 0.25, 0.18) if s > 0.0 else Color(0.90, 0.82, 0.65))
				pen.line(PackedVector2Array([at, at + d * long, side]), ink, 0.7)
	var n := at + Vector2(0, -1240)
	pen.line(PackedVector2Array([n + Vector2(-85, 110), n + Vector2(-85, -110), n + Vector2(85, 110), n + Vector2(85, -110)]), ink, 1.6)
	# the sheet's border: two lines, and a measure of black and white between them
	var b := MapCharts.world_rect().grow_individual(2050.0, -130.0, 2050.0, -130.0)
	for r: Rect2 in [b, b.grow(-90.0)]:
		pen.line(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]), Color(ink, 0.9), 1.1)
	pen.line(PackedVector2Array([b.grow(-150.0).position, Vector2(b.end.x - 150.0, b.position.y + 150.0), b.end - Vector2.ONE * 150.0, Vector2(b.position.x + 150.0, b.end.y - 150.0), b.grow(-150.0).position]), Color(ink, 0.7), 0.5)
	for side in 4:
		var a := [b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)][side] as Vector2
		var z := [Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y), b.position][side] as Vector2
		var d := (z - a).normalized()
		var inn := d.orthogonal() * (90.0 if d.orthogonal().dot(b.get_center() - a) > 0.0 else -90.0)
		var steps := int(a.distance_to(z) / 500.0)
		for i in range(0, steps, 2):
			var p := a.lerp(z, float(i) / steps)
			var q := a.lerp(z, float(i + 1) / steps)
			pen.fill(PackedVector2Array([p, q, q + inn, p + inn]), Color(0.30, 0.21, 0.15))
	return pen.mesh()


static func _mat(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	return m


## The nodes that draw one sheet of the Outpost (MapCharts.outpost_sheet), in metres: its ground, then its ink.
static func lay_out(sheet: Dictionary, mpp: float, ui: float) -> Array:
	var g := ColorRect.new()
	g.position = sheet.rect.position
	g.size = sheet.rect.size
	g.material = _mat(GROUND)
	for k: String in sheet.ground:
		(g.material as ShaderMaterial).set_shader_parameter(k, sheet.ground[k])
	(g.material as ShaderMaterial).set_shader_parameter("rect_pos", sheet.rect.position)
	(g.material as ShaderMaterial).set_shader_parameter("rect_size", sheet.rect.size)
	var ink := MeshInstance2D.new()
	ink.mesh = sheet.mesh
	ink.material = _mat(LINES)
	if sheet.has("houses"):
		(ink.material as ShaderMaterial).set_shader_parameter("houses", sheet.houses)
	for n: CanvasItem in [g, ink]:
		(n.material as ShaderMaterial).set_shader_parameter("stamps", load(STAMPS))
		(n.material as ShaderMaterial).set_shader_parameter("mpp", mpp)
		(n.material as ShaderMaterial).set_shader_parameter("ui", ui)
	return [g, ink]


## The town, and the land on both its sides if it has been drawn.
func show_outpost() -> void:
	clear()
	which = "outpost"
	visible = true
	_ground.visible = false
	var ink: Array = []
	for s: Dictionary in [MapCharts.outpost_sheet] + MapCharts.side_sheets:
		var two := lay_out(s, 1.0, 1.0)
		_world.add_child(two[0])
		(two[0].material as ShaderMaterial).set_shader_parameter("melt", s != MapCharts.outpost_sheet)
		ink.append(two[1])
		for n: CanvasItem in two:
			_inked.append(n.material)
	for n: Node in ink:
		_world.add_child(n)


# --- Drawings of places (tools/map/draw_places.py) ------------------------------------------

static var _book := {}

## Every place there is a drawing of: its name -> {file, x, z, left, top, wide, high} (metres).
static func book() -> Dictionary:
	if _book.is_empty() and FileAccess.file_exists(PLACES):
		_book = JSON.parse_string(FileAccess.get_file_as_string(PLACES))
	return _book


## Only what you have found stands on the sheet (MapSeen). The pictures come in by themselves, never in one stop.
func _lay_drawings() -> void:
	var b := book()
	for nm: String in b:
		if not MapSeen.has(nm):
			continue
		var s := Sprite2D.new()
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		s.visible = false
		s.material = _mat(PLACE)
		_drawings.append([s, b[nm], "res://art/map/places/%s.webp" % b[nm].file, nm])
	_drawings.sort_custom(func(a: Array, c: Array) -> bool: return a[1].z < c[1].z)
	for d: Array in _drawings:
		_world.add_child(d[0])
		ResourceLoader.load_threaded_request(d[2])
	set_process(not _drawings.is_empty())


func _process(_d: float) -> void:
	var left := false
	for d: Array in _drawings:
		if d[0].texture == null:
			match ResourceLoader.load_threaded_get_status(d[2]):
				ResourceLoader.THREAD_LOAD_LOADED:
					d[0].texture = ResourceLoader.load_threaded_get(d[2])
					d[0].visible = true
					_again.call_deferred()
					return      # one a frame
				ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					left = true
	if not left:
		set_process(false)


## The ground a place's drawing covers now, in the world; empty when it is not drawn.
func box_of(nm: String) -> Rect2:
	for d: Array in _drawings:
		if d[0].texture and d[3] == nm:
			return Rect2(d[0].position, d[0].texture.get_size() * d[0].scale)
	return Rect2()


var _at := Vector2.ZERO
var _how := 1.0

func _again() -> void:
	look(_at, _how)


## `centre` in the world, `zoom` in the page's own pixels a metre.
func look(centre: Vector2, zoom: float) -> void:
	_at = centre
	_how = zoom
	if which == "" or size.x < 1.0 or size.y < 1.0 or not is_inside_tree():
		return
	var fine := maxf(get_viewport().get_final_transform().get_scale().x, 0.5)
	var px := Vector2i((size * fine).ceil()).clamp(Vector2i.ONE * 2, Vector2i.ONE * 8192)
	if _vp.size != px:
		_vp.size = px
	var ui := clampf(px.y / 760.0, 0.7, 3.0)
	var k := zoom * fine
	_world.transform = Transform2D(0.0, Vector2.ONE * k, 0.0, Vector2(px) * 0.5 - centre * k)
	if which == "beyond":
		_ground.size = px
		var m := _ground.material as ShaderMaterial
		m.set_shader_parameter("centre", centre)
		m.set_shader_parameter("view", Vector2(px))
		m.set_shader_parameter("mpp", 1.0 / k)
		m.set_shader_parameter("ui", ui)
		for d: Array in _drawings:      # as large as the place is, but never too small to know it by
			if d[0].texture:
				var e: Dictionary = d[1]
				var big := maxf(1.0, minf(68.0, 30.0 + 190.0 * k / ui) * ui / (maxf(e.wide, e.high) * k))
				d[0].scale = Vector2.ONE * (float(e.wide) / d[0].texture.get_width()) * big
				(d[0].material as ShaderMaterial).set_shader_parameter("afar", smoothstep(1.0, 1.6, big))
				(d[0].material as ShaderMaterial).set_shader_parameter("dot", float(e.wide) * big * k / d[0].texture.get_width() / ui)
				d[0].position = Vector2(e.x, e.z) + Vector2(e.left, e.top) * big
	for m in _inked:
		m.set_shader_parameter("mpp", 1.0 / k)
		m.set_shader_parameter("ui", ui)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## A trail without the last few metres in which it only runs beside one laid before it: it ends upon that one.
static func _joined(lines: Array, which_one: int) -> PackedVector2Array:
	var raw: PackedVector2Array = (lines[which_one][0] as PackedVector2Array).duplicate()
	for turn in 2:
		var on := Vector2.INF
		while raw.size() > 2:
			var hit := Vector2.INF
			for n in which_one:
				var other: PackedVector2Array = lines[n][0]
				for i in other.size() - 1:
					var q := Geometry2D.get_closest_point_to_segment(raw[-2], other[i], other[i + 1])
					if q.distance_squared_to(raw[-2]) < minf(hit.distance_squared_to(raw[-2]), 18.0 * 18.0):
						hit = q
			if hit == Vector2.INF:
				break
			on = hit
			raw.remove_at(raw.size() - 1)
		if on == Vector2.INF:
			for n in which_one:      # two that end beside each other meet
				for o: Vector2 in [lines[n][0][0], lines[n][0][-1]]:
					if o.distance_to(raw[-1]) < minf(on.distance_to(raw[-1]), 30.0):
						on = o
			if on != Vector2.INF and on != raw[-1]:
				raw.append(on)
		else:
			raw[-1] = on
		raw.reverse()
	return raw


static func _trail_mesh() -> ArrayMesh:
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var lines: Array = TRAILS.map_lines().duplicate()
	for n_line in lines.size():
		var line: Array = lines[n_line]
		var raw := _joined(lines, n_line)
		lines[n_line] = [raw, line[1]]
		if raw.size() < 2:
			continue
		var pts := PackedVector2Array()
		for i in raw.size() - 1:      # a pen has no corners
			var n := maxi(1, int(raw[i].distance_to(raw[i + 1]) / 5.0))
			for k in n:
				pts.append(raw[i].cubic_interpolate(raw[i + 1], raw[maxi(i - 1, 0)], raw[mini(i + 2, raw.size() - 1)], float(k) / n))
		pts.append(raw[-1])
		var s := 0.0
		var loose := [true, true]      # its ends, if no other begins there
		for e in 2:
			for n in lines.size():
				var o: PackedVector2Array = lines[n][0]
				for i in o.size() - 1:
					if n != n_line and Geometry2D.get_closest_point_to_segment(pts[-e], o[i], o[i + 1]).distance_to(pts[-e]) < 8.0:
						loose[e] = false
						break
		var long := 0.0
		for i in range(1, pts.size()):
			long += pts[i].distance_to(pts[i - 1])
		for i in pts.size():
			if i > 0:
				s += pts[i].distance_to(pts[i - 1])
			var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal() * 0.5
			var col := Color(d.x + 0.5, d.y + 0.5, 1.0 if float(line[1]) > 0.6 else 0.0,
				minf(clampf(s / 90.0, 0.0, 1.0) if loose[0] else 1.0, clampf((long - s) / 90.0, 0.0, 1.0) if loose[1] else 1.0))
			if i > 0:
				var b := v.size()
				idx.append_array([b - 2, b - 1, b, b, b - 1, b + 1])
			for side: float in [-1.0, 1.0]:
				v.append(pts[i])
				uv.append(Vector2(side, s))
				c.append(col)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	if not v.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh

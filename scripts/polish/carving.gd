extends RefCounted
## Words cut into stone and wood. Nothing floats and nothing turns to face
## you: each letter is a real recess with walls and a floor.
##   Carving.cut(parent, xf, "GREYWATER RUN\nto Mirefen", size, "stone")
## xf: the middle of the surface, +Z out of it. size: the room there is.
##   Carving.board(parent, xf, size, text)  a plank with the words in it
##   Carving.post(parent, at, yaw, text)    the same on two legs
## Places the map, the merchants and others look up by name are found through
## place() and find(), not by their text.

const GROUP := "carved_places"
const FONT := "res://scenes/ui/fonts/Cinzel-Bold.ttf"
const LOOKS := {
	"stone": {"depth": 0.07, "floor": Color(0.07, 0.06, 0.06), "wall": Color(0.1, 0.085, 0.075), "inlay": Color(0.95, 0.72, 0.36), "amount": 0.93, "glow": 0.55},
	"slab": {"depth": 0.035, "floor": Color(0.07, 0.06, 0.06), "wall": Color(0.36, 0.34, 0.31), "inlay": Color(0.9, 0.72, 0.42), "amount": 0.0, "glow": 0.0},
	# signs: cut deep with sloping sides, and the bottom of every letter limed
	# pale, whole and even (Noah: the wood is worn, the words never are)
	"wood": {"depth": 0.023, "floor": Color(0.05, 0.03, 0.02), "wall": Color(0.27, 0.17, 0.1), "inlay": Color(0.97, 0.88, 0.66), "amount": 1.0, "glow": 0.8},
}

const REACH := 130.0            # signs are read from afar
const NEAR := 14.0              # past this a hand-cut sign is one flat piece: a single draw, whatever it says
const FAR := 30.0               # and past this only the name is left of it, larger
const FILL := 1.3               # letters may grow this much taller (or wider) than drawn, to fill their board

static var _mats := {}
static var _meshes := {}
static var _font: Font
static var _bold: FontVariation


const Pace := preload("res://scripts/ui/loading/load_pace.gd")


## cut(), with a frame let go before each line of letters that has to be made
## new (hand-cut lines are long pieces of work): for builders behind a loading
## screen. Await it.
static func cut_paced(parent: Node, xf: Transform3D, text: String, size: Vector2, look := "wood", reach := REACH, tint := Color(0, 0, 0, 0)) -> Node3D:
	for line in text.split("\n"):
		var hand: bool = look in HAND_CUT
		if not _meshes.has(line.to_upper() + ("|hand" if hand else "")):
			await Pace.rest("carving: line")
			if hand:
				await _letters_aside(line.to_upper())
			else:
				_letters(line.to_upper())
	if not is_instance_valid(parent):
		return null
	return cut(parent, xf, text, size, look, reach, tint)


static func cut(parent: Node, xf: Transform3D, text: String, size: Vector2, look := "wood", reach := REACH, tint := Color(0, 0, 0, 0)) -> Node3D:
	var root := Node3D.new()
	root.name = "Carving"
	root.transform = xf
	root.set_meta("text", text)
	parent.add_child(root)
	var mats := _materials(look, tint)
	var depth: float = LOOKS[look].depth
	var hand: bool = look in HAND_CUT
	var all := _lay(text.split("\n"), size, FILL if hand else 0.0)
	# small letters are lost sooner, so they change over sooner
	var tallest := 0.0
	for l: Array in all:
		tallest = maxf(tallest, l[2].y * CAP)
	var far := clampf(tallest * 75.0, 10.0, FAR)
	var near := minf(NEAR, far * 0.6)
	for l: Array in all:
		for pass_i in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = l[0]
			mi.material_override = mats[pass_i]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var cut_in := depth * clampf(l[2].y * CAP / 0.17, 0.35, 1.0) if hand else depth      # small print is cut less deep
			mi.scale = Vector3(l[2].x, l[2].y, cut_in)
			mi.position = Vector3(l[3].x, l[3].y, -cut_in * 0.5)
			mi.visibility_range_end = near if hand and reach > near else reach
			mi.sorting_offset = 0.0
			root.add_child(mi)
	if hand and reach > near:
		# From across the street nobody can make out the small print: there the
		# board shows its name alone, as large as it will go.
		var names := PackedStringArray(Array(text.split("\n")).filter(func(t: String) -> bool: return not _small(t)))
		var name_only := reach > far and not names.is_empty()
		_flat(root, all, mats[2], near, far if name_only else reach, "|far")
		if name_only:
			_flat(root, _lay(names, size, FILL * 1.25), mats[2], far, reach, "|afar")
	return root


## What a place sells is written without a capital: smaller than its name. So is a "The".
static func _small(line: String) -> bool:
	return line == "The" or line.left(1) != line.left(1).to_upper()


## The lines of a text set out to fill `size`: [mesh, line, scale, place] each.
static func _lay(lines: PackedStringArray, size: Vector2, fill: float) -> Array:
	var weights := []
	var total := 0.0
	for l in lines:
		weights.append(0.62 if lines.size() > 1 and _small(l) else 1.0)
		total += float(weights[-1]) * GAP
	var y := size.y * 0.5
	var small := INF
	var out := []
	for i in lines.size():
		var room: float = size.y * float(weights[i]) * GAP / total
		var line := lines[i].to_upper()
		var mesh := _letters(line, fill > 0.0)
		var box := mesh.get_aabb()
		if box.size.x > 0.0:
			var wide := size.x / box.size.x
			var tall := room / GAP / CAP
			var s := Vector2(minf(wide, tall), minf(wide, tall))
			if fill > 0.0:
				s = Vector2(minf(wide, tall * fill), minf(tall, wide * fill))
			out.append([mesh, line, s, Vector2(-box.get_center().x * s.x, y - room * 0.5 - CAP * 0.5 * s.y)])
			if float(weights[i]) < 1.0:
				small = minf(small, s.y)
		y -= room
	for i in out.size():         # the small print is all one size
		var s: Vector2 = out[i][2]
		if fill > 0.0 and small < s.y and _small(lines[i]) and out.size() == lines.size():
			out[i][3] += Vector2((s.x - minf(s.x, small * fill)) / s.x * -out[i][3].x, CAP * 0.5 * (s.y - small))
			out[i][2] = Vector2(minf(s.x, small * fill), small)
	return out


## Lines from _lay() as one flat piece, seen between two distances.
static func _flat(root: Node3D, lines: Array, mat: Material, from: float, to: float, kind: String) -> void:
	var st := SurfaceTool.new()
	for l: Array in lines:
		st.append_from(_meshes[l[1] + kind], 0, Transform3D(Basis.from_scale(Vector3(l[2].x, l[2].y, 1.0)), Vector3(l[3].x, l[3].y, 0)))
	var mi := MeshInstance3D.new()
	mi.name = "From%d" % int(from)
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	root.add_child(mi)


const GAP := 1.24               # height of a line for a capital of 1
const CAP := 0.7                # height of a capital in the meshes below
## Looks cut by hand with a knife and chisel: letters lean, wander off the
## line and come out a little different in size; strokes wobble (Noah: "too clean").
const HAND_CUT := ["wood"]
const SLOPE := 0.010            # how far the sides of a cut lean in towards its bottom
const CUT_STEP := 0.05          # outline points this far apart, so the strokes can wobble

static var _hand: FastNoiseLite


## A hand-cut line for _meshes in all its versions, its thousands of wandering points worked out on a worker.
static func _letters_aside(line: String) -> void:
	var straight := _straight(line, true)
	_knife()
	var made := {}
	await Pace.on_worker(func() -> void: made.merge(_versions(line, straight)), "carving: hand-cut line")
	_meshes.merge(made, true)


## The real cut and the two flat ones (see _face) of a line, by their names in
## _meshes. Touches nothing shared, so it may run on a worker (after _knife()).
static func _versions(line: String, straight: Array) -> Dictionary:
	var out := {key(line, true): ArrayMesh.new(), line + "|far": ArrayMesh.new(), line + "|afar": ArrayMesh.new()}
	if not straight.is_empty():
		var verts: PackedVector3Array = straight[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = straight[Mesh.ARRAY_NORMAL]
		var given: Variant = straight[Mesh.ARRAY_INDEX]
		var idx := PackedInt32Array(given) if given != null else PackedInt32Array(range(verts.size()))
		var sx := float(hash(line) % 997) * 1.37
		var lean := _leans(verts, normals, idx)
		out[key(line, true)] = _joined(_hand_cut(verts, normals, idx, lean, sx))
		out[line + "|far"] = _face(verts, normals, idx, lean, sx, false)
		out[line + "|afar"] = _face(verts, normals, idx, lean, sx, true)
	return out


static func _knife() -> void:
	if _hand == null:
		_hand = FastNoiseLite.new()
		_hand.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_hand.frequency = 1.0


static func key(line: String, hand := false) -> String:
	return line + ("|hand" if hand else "")


## A hand-cut line drawn flat, for far off: the openings dark (COLOR.r 0) and
## the pale bottoms in them (COLOR.r 1), as they look from straight ahead.
## `afar` is for the greatest distance: heavier strokes, pale all over.
static func _face(verts: PackedVector3Array, normals: PackedVector3Array, idx: PackedInt32Array, lean: Dictionary, sx: float, afar: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pale: int in ([1] if afar else [0, 1]):
		st.set_color(Color(pale, pale, pale))
		st.set_normal(Vector3.BACK)
		for t in range(0, idx.size() - 2, 3):
			if normals[idx[t]].z < 0.5:
				continue
			for k in 3:
				var v := verts[idx[t + k]]
				var p := _wander(v, sx) - (lean.get(_spot(v), Vector3.ZERO) as Vector3) * (-0.014 if afar else SLOPE * pale)
				st.add_vertex(Vector3(p.x, p.y, 0.0))
	st.index()
	return st.commit()


## Letters cut beforehand, line -> mesh (tools/towns/extras.gd).
static func take(set_: Resource) -> void:
	if set_:
		_meshes.merge(set_.get_meta("letters"))


## Joined up. No coarser versions: they tore the letters, and the flat versions take over at NEAR.
static func _joined(arrays: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.index()
	return st.commit()


## One line of capitals, base line at y 0, one metre deep.
static func _letters(line: String, hand := false) -> ArrayMesh:
	var mkey := key(line, hand)
	if _meshes.has(mkey):
		return _meshes[mkey]
	if hand:
		_knife()
		_meshes.merge(_versions(line, _straight(line, true)))
		return _meshes[mkey]
	var out := ArrayMesh.new()
	var arrays := _straight(line, false)
	if not arrays.is_empty():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes[mkey] = out
	return out


## The arrays of a line as the font draws it, capitals CAP high on y 0 (empty: nothing to draw).
static func _straight(line: String, hand: bool) -> Array:
	if _font == null:
		var v := FontVariation.new()
		v.base_font = load(FONT)
		v.spacing_glyph = 5
		_font = v
		_bold = FontVariation.new()      # signs: heavier strokes, a little more air between them
		_bold.base_font = v.base_font
		_bold.variation_embolden = 0.5
		_bold.spacing_glyph = 8
	var t := TextMesh.new()
	t.font = _bold if hand else _font
	t.text = line
	t.font_size = 100
	t.pixel_size = 0.01
	t.depth = 1.0
	# Few, straight strokes: cut with a chisel. (The heavy 3 loses its face at 4: carved_letters_test.gd tries every letter.)
	t.curve_step = 5.0 if hand and "3" in line else 4.0
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var arrays := t.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] if not arrays.is_empty() else PackedVector3Array()
	if not verts.is_empty():
		# Stand the line on y 0 and make capitals exactly CAP high.
		var lo := INF
		var hi := -INF
		for p in verts:
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
		var ref := _cap_height()
		for i in verts.size():
			var p := verts[i]
			verts[i] = Vector3(p.x * CAP / ref.y, (p.y - ref.x) * CAP / ref.y, p.z)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_TANGENT] = null
		return arrays
	return []


## Where a knife would have put this point: the whole letter shifted, tilted
## and resized a little (slow noise along the line), the stroke edge wandering
## (fast noise). Depends on x and y only, so the walls stay joined to the floor.
static func _wander(p: Vector3, seed_x: float) -> Vector3:
	var n := _hand
	var x := p.x + seed_x
	var lift := n.get_noise_2d(x * 1.1, 3.0) * 0.06
	var grow := 1.0 + n.get_noise_2d(x * 1.6, 11.0) * 0.11
	var lean := n.get_noise_2d(x * 1.3, 19.0) * 0.16
	var q := Vector2(p.x + p.y * lean, p.y * grow + lift)
	# (slow enough that a straight edge cut at other points still meets it: the
	# letter's caps and walls are split differently where TextMesh adds points)
	q += Vector2(n.get_noise_2d(q.x * 4.5, q.y * 4.5 + 40.0), n.get_noise_2d(q.x * 4.5 + 70.0, q.y * 4.5)) * 0.024
	return Vector3(q.x, q.y, p.z)


## Splits every edge into CUT_STEP pieces (the same on both triangles that share
## it, so nothing tears), fans each triangle from its middle and lets every
## point wander. Normals stay those of the straight cut.
static func _hand_cut(verts: PackedVector3Array, normals: PackedVector3Array, idx: PackedInt32Array, lean: Dictionary, sx: float) -> Array:
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	for t in range(0, idx.size() - 2, 3):
		var tri := [verts[idx[t]], verts[idx[t + 1]], verts[idx[t + 2]]]
		var nrm: Vector3 = normals[idx[t]] if normals.size() > idx[t] else Vector3.BACK
		var wall := absf(nrm.z) < 0.5
		var ring: Array[Vector3] = []
		for e in 3:
			var a: Vector3 = tri[e]
			var b: Vector3 = tri[(e + 1) % 3]
			var k := maxi(1, ceili(Vector2(b.x - a.x, b.y - a.y).length() / CUT_STEP))
			for j in k:
				var p := a.lerp(b, float(j) / k)
				var q := _wander(p, sx)
				if wall and p.z < 0.0:      # the sides lean in: seen from straight ahead they still show
					q += -nrm * SLOPE if j > 0 else -(lean[_spot(p)] as Vector3) * SLOPE
				ring.append(q)
		if ring.size() == 3:
			for v in ring:
				ov.append(v)
				on.append(nrm)
			continue
		var heart: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
		var mid := _wander(heart, sx)
		if wall:
			mid -= nrm * SLOPE * (0.5 - heart.z)
		for j in ring.size():
			ov.append(mid)
			ov.append(ring[j])
			ov.append(ring[(j + 1) % ring.size()])
			on.append(nrm)
			on.append(nrm)
			on.append(nrm)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = ov
	arr[Mesh.ARRAY_NORMAL] = on
	return arr


static func _spot(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x * 2000.0), roundi(p.y * 2000.0))


## Which way out of the letter each corner of its outline points, long enough
## that both sides meeting there lean in by the same amount.
static func _leans(verts: PackedVector3Array, normals: PackedVector3Array, idx: PackedInt32Array) -> Dictionary:
	var sides := {}
	for i in idx:
		var n := normals[i]
		if absf(n.z) < 0.5:
			var at := _spot(verts[i])
			if not sides.has(at):
				sides[at] = []
			if not (sides[at] as Array).any(func(m: Vector3) -> bool: return m.dot(n) > 0.99):
				sides[at].append(n)
	var out := {}
	for at: Vector2i in sides:
		var sum := Vector3.ZERO
		for n: Vector3 in sides[at]:
			sum += n
		var l := sum.length()
		var way := sum / l if l > 0.05 else Vector3.ZERO
		out[at] = way * minf(1.0 / maxf(way.dot(sides[at][0]), 0.4), 1.8)
	return out


static var _cap := Vector2.ZERO

## Base line and height of a plain capital, as TextMesh lays it out.
static func _cap_height() -> Vector2:
	if _cap != Vector2.ZERO:
		return _cap
	var t := TextMesh.new()
	t.font = _font
	t.text = "H"
	t.font_size = 100
	t.pixel_size = 0.01
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var box := t.get_aabb()
	_cap = Vector2(box.position.y, maxf(box.size.y, 0.01))
	return _cap


static func _materials(look: String, tint: Color) -> Array:
	var key := look + tint.to_html()
	if not _mats.has(key):
		var l: Dictionary = LOOKS[look]
		var mouth := ShaderMaterial.new()
		mouth.shader = load("res://art/shaders/carving_mouth.gdshader")
		mouth.render_priority = -3
		var inside := ShaderMaterial.new()
		inside.shader = load("res://art/shaders/carving.gdshader")
		inside.render_priority = -2
		inside.set_shader_parameter("floor_col", l.floor)
		inside.set_shader_parameter("wall_col", l.wall)
		inside.set_shader_parameter("inlay", tint if tint.a > 0.0 else l.inlay)
		inside.set_shader_parameter("inlay_amount", l.amount)
		inside.set_shader_parameter("inlay_glow", l.glow)
		inside.set_shader_parameter("hand", 1.0 if look in HAND_CUT else 0.0)
		var far := ShaderMaterial.new()
		far.shader = load("res://art/shaders/carving_far.gdshader")
		far.set_shader_parameter("inlay", tint if tint.a > 0.0 else l.inlay)
		far.set_shader_parameter("inlay_glow", l.glow)
		far.set_shader_parameter("wall_col", l.wall)
		_mats[key] = [mouth, inside, far]
	return _mats[key]


## A plank (stone: a slab) with the words in its front, and its back if `both`.
static func board(parent: Node, xf: Transform3D, size: Vector3, text: String, both := true, look := "wood", surface := "signboard", reach := REACH) -> Node3D:
	var root := Node3D.new()
	root.name = "Sign"
	root.transform = xf
	parent.add_child(root)
	var tm := TownMesh.new()
	_plank(tm, size, surface, text)
	tm.commit(root, "Board")
	_words(root, size, text, both, look, reach)
	return root


## board() while somebody plays: the plank is shaped on a worker.
static func board_paced(parent: Node, xf: Transform3D, size: Vector3, text: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Sign"
	root.transform = xf
	var tm := TownMesh.new()
	await Pace.on_worker(func() -> void: _plank(tm, size, "signboard", text), "sign: plank", false, tm.get_instance_id())
	await tm.commit_paced(root, "Board")
	if not is_instance_valid(parent):
		root.free()
		return null
	parent.add_child(root)
	_words(root, size, text, true, "wood", REACH)
	return root


static func _plank(tm: TownMesh, size: Vector3, surface: String, text: String) -> void:
	if surface.begins_with("sign"):
		slab(tm, Transform3D(), size, surface, hash(text))
	else:
		tm.box(Vector3.ZERO, size, surface, Vector3.ZERO, false)


static func _words(root: Node3D, size: Vector3, text: String, both: bool, look: String, reach: float, tint := Color(0, 0, 0, 0)) -> void:
	var room := room_on(Vector2(size.x, size.y))
	for side in (2 if both else 1):
		var b := Basis(Vector3.UP, PI * side)
		cut(root, Transform3D(b, b * Vector3(0, 0, size.z * 0.5 + 0.002)), text, room, look, reach, tint)


## The room for words on a slab() this big.
static func room_on(size: Vector2) -> Vector2:
	return size - Vector2(minf(0.2, size.x * 0.12), minf(0.14, size.y * 0.24))


## One old slab of wood to carve on, both faces flat, in the middle of `xf` with
## +Z out of its front: edges chewed and rounded by weather, corners knocked
## off, its ends split along the grain. The damage stays outside room_on().
static func slab(tm: TownMesh, xf: Transform3D, size: Vector3, surface: String, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var h := Vector2(size.x, size.y) * 0.5
	var deep := minf(minf(0.1, size.x * 0.06), size.y * 0.2)      # how far in the damage may reach at the ends
	var bite := minf(0.07, size.y * 0.12) * 0.6                   # and at the long edges
	var ring := PackedVector2Array()
	var corner: Array[Vector2] = []
	for i in 4:
		corner.append(Vector2(rng.randf_range(0.25, 0.95) * deep, rng.randf_range(0.25, 1.0) * bite))
	corner[rng.randi() % 4] = Vector2(deep * 1.1, bite * 1.7)     # one corner is gone
	# round the board, anticlockwise from the bottom left
	for side in 4:
		var long := side % 2 == 0
		var a := Vector2(-h.x if side in [0, 3] else h.x, -h.y if side < 2 else h.y)
		var b := Vector2(h.x if side < 2 else -h.x, -h.y if side in [0, 3] else h.y)
		var ca := corner[side]
		var cb := corner[(side + 1) % 4]
		var dir := (b - a).normalized()
		var inward := Vector2(-dir.y, dir.x)
		var from := ca.x if long else ca.y
		var to := a.distance_to(b) - (cb.x if long else cb.y)
		var n := maxi(3, roundi((to - from) / (0.13 if long else 0.06)))
		var chip := rng.randi_range(1, n - 1)
		var split := rng.randi_range(1, n - 1) if not long else -1
		for k in n + 1:
			var at := lerpf(from, to, clampf((float(k) + (rng.randf_range(-0.3, 0.3) if k > 0 and k < n else 0.0)) / n, 0.0, 1.0))
			var inn := rng.randf_range(0.0, bite * 0.45 if long else deep * 0.3)
			if long and k == chip:
				inn = bite
			if k == split:         # the end grain has opened: a narrow wedge
				var gape := minf(0.011, size.y * 0.03)
				ring.append(a + dir * (at - gape) + inward * inn)
				ring.append(a + dir * (at + gape * rng.randf_range(-0.5, 0.5)) + inward * deep)
				ring.append(a + dir * (at + gape) + inward * inn * 0.6)
			else:
				ring.append(a + dir * at + inward * inn)
	var m := ring.size()
	# the worn arris: each point drawn in a little on the faces
	var worn := clampf(size.z * 0.28, 0.006, 0.024)
	var inner := PackedVector2Array()
	for k in m:
		var e0 := (ring[k] - ring[(k + m - 1) % m]).normalized()
		var e1 := (ring[(k + 1) % m] - ring[k]).normalized()
		var way := Vector2(-e0.y - e1.y, e0.x + e1.x)
		inner.append(ring[k] + way.normalized() * worn * (0.35 if e0.dot(e1) < 0.2 else 1.0))
	var tris := Geometry2D.triangulate_polygon(inner)
	if tris.is_empty():
		inner = ring
		tris = Geometry2D.triangulate_polygon(ring)
	var o := Vector2(TownMesh.SOLID_WOOD + rng.randf() * 60.0, rng.randf() * 20.0)
	var z := size.z * 0.5
	tm.push(xf)
	for f: float in [1.0, -1.0]:
		var out := Vector3(0, 0, f)
		for t in range(0, tris.size(), 3):
			var p := inner[tris[t]]
			var q := inner[tris[t + 1]]
			var r := inner[tris[t + 2]]
			if ((q - p).cross(r - p) > 0.0) != (f > 0.0):
				var swap := q
				q = r
				r = swap
			tm.tri(Vector3(p.x, p.y, z * f), Vector3(q.x, q.y, z * f), Vector3(r.x, r.y, z * f), surface, [o + p, o + q, o + r], [out, out, out])
	for k in m:
		var j := (k + 1) % m
		var a := ring[k]
		var b := ring[j]
		var side := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		var zs := z - worn * 0.8
		tm.quad(Vector3(a.x, a.y, -zs), Vector3(b.x, b.y, -zs), Vector3(b.x, b.y, zs), Vector3(a.x, a.y, zs), surface,
			[o + a - Vector2(0, zs), o + b - Vector2(0, zs), o + b + Vector2(0, zs), o + a + Vector2(0, zs)], [side, side, side, side])
		for f: float in [1.0, -1.0]:
			var bev := (side + Vector3(0, 0, f)).normalized()
			var q := [[a, zs], [b, zs], [inner[j], z], [inner[k], z]]
			if f < 0.0:
				q.reverse()
			var v := q.map(func(c: Array) -> Vector3: return Vector3(c[0].x, c[0].y, float(c[1]) * f))
			tm.quad(v[0], v[1], v[2], v[3], surface, q.map(func(c: Array) -> Vector2: return o + (c[0] as Vector2)), [bev, bev, bev, bev])
	tm.pop()


## A board held between two legs, so both its faces can be read whole, standing
## on the ground at `at`, facing yaw (degrees).
## old: out on the open land, where nobody has painted it for years: grey split wood, legs that lean.
static func post(parent: Node, at: Vector3, yaw: float, text: String, width := 0.0, old := false) -> Node3D:
	var longest := 0
	for l in text.split("\n"):
		longest = maxi(longest, l.length())
	var w := width if width > 0.0 else clampf(longest * 0.18 + 0.4, 1.6, 3.4)
	var h := 0.6 if not text.contains("\n") else 0.9
	var root := Node3D.new()
	root.name = "SignPost"
	root.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)
	parent.add_child(root)
	var tm := TownMesh.new()
	if old:
		var J: GDScript = load("res://scripts/outpost/town/joinery.gd")
		var n := absi(hash(text)) % 1000
		var lean := (n % 7 - 3) * 0.011
		root.transform.basis = root.transform.basis * Basis(Vector3.BACK, lean)
		tm.weather()
		for sx: float in [-1.0, 1.0]:
			var x := sx * (w * 0.5 + 0.02)
			J.beam(tm, Vector3(x + sx * 0.06, -0.5, 0.02 * sx), Vector3(x, 1.98 + h * 0.4 + 0.12 * ((n / 7) % 3) * (0.5 + sx * 0.5), -0.115), 0.17, 0.15, "timber_old", n + int(sx), {"arris": 0.03})
			for y: float in [1.55 - h * 0.28, 1.55 + h * 0.28]:      # the pegs that hold it
				tm.tube([Vector3(x - sx * 0.05, y, -0.1), Vector3(x - sx * 0.05, y, 0.075)], [0.02, 0.024], "timber_old", 7)
			tm.add_shape(TownMesh.box_shape(Vector3(0.16, 2.4, 0.16)), Transform3D(Basis(), Vector3(x, 0.9, -0.05)), "timber")
		slab(tm, Transform3D(Basis(), Vector3(0, 1.55, 0)), Vector3(w + 0.24, h, 0.085), "timber", n)
		tm.commit(root, "Legs")
		var on := Node3D.new()
		on.position.y = 1.55
		root.add_child(on)
		_words(on, Vector3(w + 0.1, h, 0.085), text, true, "wood", REACH, Color(0.70, 0.62, 0.47))
		return root
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * (w * 0.5 + 0.045), 0.75, 0), Vector3(0.13, 2.3, 0.13), "timber", Vector3(0, 0, sx * 0.6), true)
	tm.box(Vector3(0, 1.55 + h * 0.5 + 0.05, 0), Vector3(w + 0.38, 0.07, 0.24), "wood_dark", Vector3.ZERO, false)
	tm.commit(root, "Legs")
	# (a little into the legs, so that no chewed end leaves a gap)
	board(root, Transform3D(Basis(), Vector3(0, 1.55, 0)), Vector3(w + 0.1, h, 0.09), text)
	return root


## A low standing stone with the words in both faces.
static func stone(parent: Node, at: Vector3, yaw: float, text: String) -> Node3D:
	var root := Node3D.new()
	root.name = "NameStone"
	root.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, 0.03), at)
	parent.add_child(root)
	var tm := TownMesh.new()
	var shape := TownMesh.new()
	(load("res://scripts/outpost/town/street_art.gd") as GDScript).name_boulder(tm, shape)
	tm.commit(root, "Foot")
	var solid := BoxShape3D.new()
	solid.size = Vector3(3.1, 1.9, 0.5)
	shape.add_shape(solid, Transform3D(Basis(), Vector3(0, 0.95, 0)))
	shape.commit(root, "Slab")
	for side in 2:
		var b := Basis(Vector3.UP, PI * side)
		cut(root, Transform3D(b, Vector3(0, 1.0, 0) + b * Vector3(0, 0, 0.192)), text, Vector2(2.45, 1.0), "slab", 60.0)
	return root


## An old name stone with its words really cut into it, made beforehand by tools/reach/name_stones.py (West's three).
## It looks one way, as such a stone does: its back is rough rock.
static func old_stone(parent: Node, at: Vector3, yaw: float, which: String) -> Node3D:
	var root := Node3D.new()
	root.name = "NameStone"
	root.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, {"kindled": -0.085, "crowns": 0.07}.get(which, 0.045)) * Basis(Vector3.RIGHT, -0.05), at)
	parent.add_child(root)
	var mi := MeshInstance3D.new()
	mi.name = "Slab"
	mi.mesh = load("res://models/stones/%s.res" % which)
	mi.material_override = _stone_look(which)
	mi.visibility_range_end = 260.0
	root.add_child(mi)
	var tm := TownMesh.new()
	(load("res://scripts/outpost/town/street_art.gd") as GDScript).stone_foot(tm, hash(which))
	tm.commit(root, "Foot")
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = Vector3(2.5, 2.3, 0.4)
	cs.shape = solid
	cs.position = Vector3(0, 0.75, 0)
	body.add_child(cs)
	root.add_child(body)
	return root


static func _stone_look(which: String) -> ShaderMaterial:
	var key := "stone:" + which
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/name_stone.gdshader")
		m.set_shader_parameter("albedo_height", load(NatureMats.TERRAIN_ALB))
		m.set_shader_parameter("normal_rough", load(NatureMats.TERRAIN_NRM))
		m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
		m.set_shader_parameter("cuts", load("res://art/stones/%s.webp" % which))
		m.set_shader_parameter("seed", float(hash(which) % 97))
		_mats[key] = m
	return _mats[key]


## Names a spot for the map and for whoever needs to find it again.
static func place(node: Node3D, title: String, anchor: Vector3, facing := Vector3.ZERO) -> void:
	node.add_to_group(GROUP, true)   # persistent, so the town build cache keeps it
	node.set_meta("place", title)
	node.set_meta("anchor", anchor)
	node.set_meta("facing", facing)


static func find(tree: SceneTree, title: String) -> Node3D:
	for n in tree.get_nodes_in_group(GROUP):
		if String(n.get_meta("place", "")) == title:
			return n as Node3D
	return null

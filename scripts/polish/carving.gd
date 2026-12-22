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
	"wood": {"depth": 0.028, "floor": Color(0.035, 0.02, 0.012), "wall": Color(0.34, 0.2, 0.11), "inlay": Color(0.95, 0.76, 0.45), "amount": 0.0, "glow": 0.0},
	# shop signs: cut deep, the old gilding mostly flaked out of the cuts
	"dark_wood": {"depth": 0.03, "floor": Color(0.05, 0.03, 0.02), "wall": Color(0.3, 0.18, 0.1), "inlay": Color(0.95, 0.76, 0.45), "amount": 0.55, "glow": 0.04},
}

static var _mats := {}
static var _meshes := {}
static var _font: Font


const Pace := preload("res://scripts/ui/loading/load_pace.gd")


## cut(), with a frame let go before each line of letters that has to be made
## new (hand-cut lines are long pieces of work): for builders behind a loading
## screen. Await it.
static func cut_paced(parent: Node, xf: Transform3D, text: String, size: Vector2, look := "wood", reach := 45.0, tint := Color(0, 0, 0, 0)) -> Node3D:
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


static func cut(parent: Node, xf: Transform3D, text: String, size: Vector2, look := "wood", reach := 45.0, tint := Color(0, 0, 0, 0)) -> Node3D:
	var root := Node3D.new()
	root.name = "Carving"
	root.transform = xf
	root.set_meta("text", text)
	parent.add_child(root)
	var lines := text.split("\n")
	# The first line is the name; whatever follows is smaller.
	var weights := []
	var total := 0.0
	for i in lines.size():
		weights.append(1.0 if i == 0 or lines.size() > 3 else 0.62)
		total += float(weights[i]) * 1.28
	var y := size.y * 0.5
	var mats := _materials(look, tint)
	var depth: float = LOOKS[look].depth
	for i in lines.size():
		var room: float = size.y * float(weights[i]) * 1.28 / total
		var mesh := _letters(lines[i].to_upper(), look in HAND_CUT)
		var box := mesh.get_aabb()
		if box.size.x > 0.0:
			var s := minf(size.x / box.size.x, room / 1.28 / CAP)
			for pass_i in 2:
				var mi := MeshInstance3D.new()
				mi.mesh = mesh
				mi.material_override = mats[pass_i]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.scale = Vector3(s, s, depth)
				mi.position = Vector3(-box.get_center().x * s, y - room * 0.5 - CAP * 0.5 * s, -depth * 0.5)
				mi.visibility_range_end = reach
				mi.sorting_offset = 0.0
				root.add_child(mi)
		y -= room
	return root


const CAP := 0.7                # height of a capital in the meshes below
## Looks cut by hand with a knife and chisel: letters lean, wander off the
## line and come out a little different in size; strokes wobble (Noah: "too clean").
const HAND_CUT := ["wood", "dark_wood"]
const CUT_STEP := 0.04          # outline points this far apart, so the strokes can wobble

static var _hand: FastNoiseLite


## A hand-cut line for _meshes, its thousands of wandering points worked out on a worker.
static func _letters_aside(line: String) -> void:
	var straight := _straight(line)
	var out := ArrayMesh.new()
	if not straight.is_empty():
		_knife()
		var made := []
		await Pace.on_worker(func() -> void: made.append(_with_lods(_hand_cut(straight[Mesh.ARRAY_VERTEX], straight[Mesh.ARRAY_NORMAL], straight[Mesh.ARRAY_INDEX], hash(line)))), "carving: hand-cut line")
		out = made[0]
	_meshes[key(line, true)] = out


static func _knife() -> void:
	if _hand == null:
		_hand = FastNoiseLite.new()
		_hand.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_hand.frequency = 1.0


static func key(line: String, hand := false) -> String:
	return line + ("|hand" if hand else "")


## Letters cut beforehand, line -> mesh (tools/towns/extras.gd).
static func take(set_: Resource) -> void:
	if set_:
		_meshes.merge(set_.get_meta("letters"))


## A name cut by hand is up to 9000 triangles: joined up, with levels of detail,
## most of them go as soon as you step back from the board.
static func _with_lods(arrays: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.index()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	im.generate_lods(60.0, 25.0, [])
	return im.get_mesh()


## One line of capitals, base line at y 0, one metre deep.
static func _letters(line: String, hand := false) -> ArrayMesh:
	var mkey := key(line, hand)
	if _meshes.has(mkey):
		return _meshes[mkey]
	var out := ArrayMesh.new()
	var arrays := _straight(line)
	if not arrays.is_empty():
		if hand:
			_knife()
			out = _with_lods(_hand_cut(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], hash(line)))
		else:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes[mkey] = out
	return out


## The arrays of a line as the font draws it, capitals CAP high on y 0 (empty: nothing to draw).
static func _straight(line: String) -> Array:
	if _font == null:
		var v := FontVariation.new()
		v.base_font = load(FONT)
		v.spacing_glyph = 5
		_font = v
	var t := TextMesh.new()
	t.font = _font
	t.text = line
	t.font_size = 100
	t.pixel_size = 0.01
	t.depth = 1.0
	t.curve_step = 4.0          # few, straight strokes: cut with a chisel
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
static func _hand_cut(verts: PackedVector3Array, normals: PackedVector3Array, index: Variant, seed_value: int) -> Array:
	var sx := float(seed_value % 997) * 1.37
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var idx := PackedInt32Array(index) if index != null else PackedInt32Array(range(verts.size()))
	for t in range(0, idx.size() - 2, 3):
		var tri := [verts[idx[t]], verts[idx[t + 1]], verts[idx[t + 2]]]
		var nrm: Vector3 = normals[idx[t]] if normals.size() > idx[t] else Vector3.BACK
		var ring: Array[Vector3] = []
		for e in 3:
			var a: Vector3 = tri[e]
			var b: Vector3 = tri[(e + 1) % 3]
			var k := maxi(1, ceili(Vector2(b.x - a.x, b.y - a.y).length() / CUT_STEP))
			for j in k:
				ring.append(_wander(a.lerp(b, float(j) / k), sx))
		if ring.size() == 3:
			for v in ring:
				ov.append(v)
				on.append(nrm)
			continue
		var mid := _wander((tri[0] + tri[1] + tri[2]) / 3.0, sx)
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
		_mats[key] = [mouth, inside]
	return _mats[key]


## A plank (stone: a slab) with the words in its front, and its back if `both`.
static func board(parent: Node, xf: Transform3D, size: Vector3, text: String, both := true, look := "wood", surface := "signboard", reach := 45.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Sign"
	root.transform = xf
	parent.add_child(root)
	var tm := TownMesh.new()
	tm.box(Vector3.ZERO, size, surface, Vector3.ZERO, false)
	tm.commit(root, "Board")
	var room := Vector2(size.x - 0.16, size.y - 0.1)
	for side in (2 if both else 1):
		var b := Basis(Vector3.UP, PI * side)
		cut(root, Transform3D(b, b * Vector3(0, 0, size.z * 0.5 + 0.002)), text, room, look, reach)
	return root


## A board held between two legs, so both its faces can be read whole, standing
## on the ground at `at`, facing yaw (degrees).
static func post(parent: Node, at: Vector3, yaw: float, text: String, width := 0.0) -> Node3D:
	var longest := 0
	for l in text.split("\n"):
		longest = maxi(longest, l.length())
	var w := width if width > 0.0 else clampf(longest * 0.15 + 0.4, 1.5, 3.4)
	var h := 0.5 if not text.contains("\n") else 0.72
	var root := Node3D.new()
	root.name = "SignPost"
	root.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)
	parent.add_child(root)
	var tm := TownMesh.new()
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * (w * 0.5 + 0.045), 0.75, 0), Vector3(0.13, 2.3, 0.13), "timber", Vector3(0, 0, sx * 0.6), true)
	tm.box(Vector3(0, 1.55 + h * 0.5 + 0.05, 0), Vector3(w + 0.38, 0.07, 0.24), "wood_dark", Vector3.ZERO, false)
	tm.commit(root, "Legs")
	board(root, Transform3D(Basis(), Vector3(0, 1.55, 0)), Vector3(w, h, 0.09), text)
	return root


## A low standing stone with the words in both faces.
static func stone(parent: Node, at: Vector3, yaw: float, text: String) -> Node3D:
	var root := Node3D.new()
	root.name = "NameStone"
	root.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, 0.03), at)
	parent.add_child(root)
	var tm := TownMesh.new()
	tm.box(Vector3(0, 0.1, 0), Vector3(3.3, 0.5, 0.9), "stone_dark", Vector3(0, 3, 0), true)
	tm.box(Vector3(0, 1.75, 0), Vector3(2.5, 0.16, 0.48), "stone_dark", Vector3(0, 0, 1), false)
	tm.commit(root, "Foot")
	var shape := TownMesh.new()
	shape.box(Vector3(0, 1.0, 0), Vector3(2.8, 1.4, 0.38), "ancient_smooth", Vector3.ZERO, true)
	shape.commit(root, "Slab")
	for side in 2:
		var b := Basis(Vector3.UP, PI * side)
		cut(root, Transform3D(b, Vector3(0, 1.0, 0) + b * Vector3(0, 0, 0.192)), text, Vector2(2.45, 1.0), "slab", 60.0)
	return root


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

extends RefCounted
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## Somebody some way off, put together into one mesh. Near by a person is about fifteen pieces (skin, face,
## hair, coat, trousers, boots, gloves ...), each drawn once for the picture and again for every shadow:
## thirty people across the square were a quarter of all the town's draw calls.
##
## models/people/far_people.res (tools/sculpt/bake_far_people.gd) holds every piece as Godot would draw it
## from 31 m on; here the ones a person has on are joined: the clothes, all in the one material they share
## anyway (finery.gdshader), their wool dyed, and the body, face and hair, their pictures worked into the
## corners (folk_far.gdshader). The shadow is a mesh of its own, of just the pieces that throw one
## (folk_shade.gdshader). What the file does not know (a sword, a lantern, a cloak, a class's glowing
## crest) stays as it is. VrmBody._as_one() asks for them and takes them off again.

const DATA := "res://models/people/far_people.res"
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const MAT := preload("res://scenes/characters/materials/folk_far.gdshader")
const SHADE := preload("res://scenes/characters/materials/folk_shade.gdshader")
# what a corner of a body is
const SKIN := 0
const FACE := 1
const SCALP := 2
const HAIR := 3
const HAND := 4
const SUIT := 5
const WHITE := 6
const IRIS := 7
## How far off a version of a mesh may be, in metres: a dot of a 1080p screen at 31, 50, 80 and 125 m.
const OFF := [0.0402, 0.065, 0.104, 0.162]
const PIVOTS := 17       # bones of CharacterLook's own skeleton

static var _pieces := {}
static var _straight := {}
static var _skins := {}
static var _mat: ShaderMaterial
static var _shade_mat: ShaderMaterial
static var _sample: Skeleton3D         # get_ready()
static var _ready := false
static var _left: Array[int] = []      # work nobody waits for any more


## Starts reading the file; true once it is there.
static func at_hand() -> bool:
	if not _pieces.is_empty():
		return true
	match ResourceLoader.load_threaded_get_status(DATA):
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			if ResourceLoader.exists(DATA):
				Reads.ask(DATA)
		ResourceLoader.THREAD_LOAD_LOADED:
			var got := ResourceLoader.load_threaded_get(DATA)
			_straight = got.get_meta("straight")
			_pieces = got.get_meta("pieces")
			return true
	return false


## Starts putting the wearer of `body` (a VrmBody) together on another core, or only what throws their
## shadow: what done() wants, or an empty Dictionary while the file is not there yet.
static func begin(body: Node3D, shade: bool) -> Dictionary:
	if not at_hand():
		return {}
	for i in range(_left.size() - 1, -1, -1):
		if PaceJobs.task_done(_left[i]):
			PaceJobs.task_wait(_left[i])
			_left.remove_at(i)
	var instead: Array[MeshInstance3D] = []
	var parts := _worn(body.look, body, instead, shade)
	parts.append_array(_body(body, body.look, instead, shade))
	var job := {"instead": instead, "mesh": ArrayMesh.new(), "shade": shade}
	job.task = PaceJobs.add_task(_join.bind(parts, job.mesh, shade), false, "somebody far away")
	return job


## The one mesh for the wearer of `body`, or null while it is still being worked on.
static func done(job: Dictionary, body: Node3D) -> MeshInstance3D:
	if not PaceJobs.task_done(job.task):
		return null
	PaceJobs.task_wait(job.task)
	var look: CharacterLook = body.look
	var one := _one(job.mesh, job.shade, body._lineless(CharacterMaterials.finery(), 3))
	one.skin = _skin(look)
	one.skeleton = NodePath("..")
	look._skel.add_child(one)
	look.add_hanging(one)
	return one


static func _one(mesh: ArrayMesh, shade: bool, worn: Material) -> MeshInstance3D:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = MAT
		_shade_mat = ShaderMaterial.new()
		_shade_mat.shader = SHADE
	var one := MeshInstance3D.new()
	one.name = "FarShade" if shade else "FarOne"
	one.mesh = mesh
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shade:
		one.material_override = _shade_mat
	else:
		for i in mesh.get_surface_count():
			one.set_surface_override_material(i, _mat if mesh.surface_get_name(i) == "body" else worn)
	return one


## The game would stop for up to two seconds when the first of them is seen, for its drawing programs to be
## made. So as soon as there is anybody at all, which is behind the first loading screen, a hidden triangle
## of each kind goes up and stays: the programs are made for that, beside the game. Until they are, people
## far away stay in pieces (may_be_seen). `worn`: the clothes' material as it is on them.
static func get_ready(worn: Material) -> void:
	if _sample:
		return
	at_hand()
	_sample = Skeleton3D.new()
	_sample.name = "FarFolkSample"
	_sample.visible = false
	_sample.add_bone("root")
	var skin := Skin.new()
	skin.add_bind(0, Transform3D.IDENTITY)
	for shade: bool in [true, false]:
		var mesh := ArrayMesh.new()
		var parts: Array[Callable] = [_add_triangle.bind("worn"), _add_triangle.bind("body")]
		_join(parts, mesh, shade)
		var one := _one(mesh, shade, worn)
		one.skin = skin
		one.skeleton = NodePath("..")
		_sample.add_child(one)
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child.call_deferred(_sample)
	var from := Time.get_ticks_msec()
	for i in 3:                        # drawn with it in the tree: now its programs are asked for
		await tree.process_frame
	await Pace.shaders_compiled(600.0)
	await tree.create_timer(maxf(FirstLook.SETTLE, FirstLook.HOLD - (Time.get_ticks_msec() - from) / 1000.0), true, false, true).timeout
	_ready = true


static func may_be_seen() -> bool:
	return _ready


static func drop(job: Dictionary) -> void:
	_left.append(job.task)


## Everything below collects, on the main thread, what _join() then adds up: Callables that take the sum.

static func _worn(look: CharacterLook, body: Node3D, instead: Array[MeshInstance3D], shade: bool) -> Array[Callable]:
	var out: Array[Callable] = []
	var head: Node3D = look._bones["head"]
	var finery := CharacterMaterials.finery()
	var plain: Variant = finery.get_meta("lineless") if finery.has_meta("lineless") else null
	for g: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		if body.is_ancestor_of(g) or not g.is_visible_in_tree() or g.mesh == null or (g.material_override != finery and g.material_override != plain):
			continue
		var p: Dictionary = _pieces.get(g.mesh.resource_path.get_file().get_basename(), {})
		if p.is_empty() or (g.name == "Garb" and g.get_parent().name == "Garb_head" and not look._covered.has("head")):
			continue                       # (jewels in the hair would poke through its simple shape)
		if shade and not body.casts(g):
			continue
		instead.append(g)
		out.append(_add_worn.bind(p, look.garb_dye if g.name == "Garb" else UNDYED,
			head.global_transform.affine_inverse() * g.global_transform if p.b.is_empty() else Transform3D.IDENTITY))
	return out


## Skin, face and hair, in this person's colours (as VrmBody._tint and vrm_toon.gdshaderinc have them).
static func _body(body: Node3D, look: CharacterLook, instead: Array[MeshInstance3D], shade: bool) -> Array[Callable]:
	var hair := false
	var dye := Color(0, 0, 0, 0)       # the hair's dye and how much of it, and the light it takes
	var dye_tint := Color.WHITE
	var scalp := Color(0, 0, 0, 0)
	var skin := Color.WHITE
	var glove := Color(0, 0, 0, 0)
	var suit := Color(0, 0, 0, 0)
	var eyes := Color.WHITE
	var meshes: Array = body.model_meshes()
	var beside := look.get_node_or_null("VrmHair") as Node3D
	if beside:
		meshes += beside.model_meshes()
	for g: MeshInstance3D in meshes:
		for i in g.get_surface_override_material_count():
			var m := g.get_surface_override_material(i) as ShaderMaterial
			if m == null:
				continue
			if m.resource_name.contains("Body_00_SKIN"):
				skin = _color(m, "tint")
				glove = _color(m, "glove")
				suit = _color(m, "suit_color")
			elif m.resource_name.contains("EyeIris"):
				eyes = _color(m, "tint")
			elif m.resource_name.contains("HairBack"):
				scalp = _color(m, "recolor")
			elif m.resource_name.contains("Hair_00_HAIR"):
				hair = hair or g.is_visible_in_tree()
				dye = _color(m, "recolor")
				dye_tint = _color(m, "tint")
		instead.append(g)
	var beard: ShaderMaterial = null
	if body._skull:
		for g: Node in body._skull.get_children():
			if g is MeshInstance3D and g.name in ["Hair", "Beard"]:
				instead.append(g)
				if g.name == "Beard":
					beard = g.material_override
	if body._grown:
		hair = body._grown.visible
		dye = _color(body._grown.material_override, "recolor")
		dye_tint = _color(body._grown.material_override, "tint")
	for g: MeshInstance3D in [body._face_far, body._face_shade]:
		if g:
			instead.append(g)
	var on: bool = look._covered.has("head")
	var hat: float = look.hat_brim if on else 0.0
	var top := INF                     # no hair above this height
	if hat > 0.0:
		top = (_straight[look.sex].binds[_straight[look.sex].head] as Transform3D).affine_inverse().origin.y + body.head_box.position.y + body.head_box.size.y * hat
	# a bald man keeps a fringe (vrm_bald.gdshaderinc): above this the scalp shows
	var bare: float = (body._brow_y + body.BALD_LINE) * body._scale if body._bald else INF
	var out: Array[Callable] = [_add_body.bind(_pieces["body_%s%s" % [look.sex, "_helm" if on and hat <= 0.0 else ""]], [skin, glove, suit, eyes], scalp, dye_tint, body._grey, bare, body._head_z * body._scale)]
	hair = hair and not (on and hat <= 0.0)      # from here only the helm shows
	var key := "hair_%s_%d" % [look.sex, body._style]
	if hair and _pieces.has(key):
		out.append(_add_hair.bind(_pieces[key], dye, dye_tint, body._grey, top))
	if beard and not shade and _pieces.has("beard_%d" % body._beard):
		out.append(_add_hair.bind(_pieces["beard_%d" % body._beard], _color(beard, "recolor"), _color(beard, "tint"), body._grey, INF))
	return out


## Any Color given to a material reaches the shader linear.
static func _color(m: ShaderMaterial, what: String) -> Color:
	var got: Variant = m.get_shader_parameter(what)
	return (got as Color).srgb_to_linear() if got is Color else Color(0, 0, 0, 0)


# ---- on another core

static func _join(parts: Array[Callable], mesh: ArrayMesh, shade: bool) -> void:
	var sum := {"shade": _nothing()} if shade else {}
	for p in parts:
		p.call(sum)
	for what: String in sum:
		var of: Dictionary = sum[what]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = of.v
		arr[Mesh.ARRAY_NORMAL] = of.n
		if what != "shade":
			arr[Mesh.ARRAY_COLOR] = of.c
		arr[Mesh.ARRAY_CUSTOM1] = of.c1
		if what != "body":
			arr[Mesh.ARRAY_TEX_UV2] = of.uv2
		if what == "worn":
			arr[Mesh.ARRAY_TEX_UV] = of.uv
			arr[Mesh.ARRAY_CUSTOM0] = of.c0
		arr[Mesh.ARRAY_BONES] = of.b
		arr[Mesh.ARRAY_WEIGHTS] = of.w
		arr[Mesh.ARRAY_INDEX] = of.l[0]
		var further := {}
		for k in range(1, OFF.size()):
			if of.l[k].size() < of.l[k - 1].size():
				further[OFF[k]] = of.l[k]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], further)
		mesh.surface_set_name(mesh.get_surface_count() - 1, what)


static func _add_triangle(sum: Dictionary, what: String) -> void:
	var c := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
	var four := PackedByteArray()
	four.resize(12)
	var p := {v = PackedVector3Array([Vector3.ZERO, Vector3(0.01, 0, 0), Vector3(0, 0.01, 0)]), n = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK]),
		uv = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]), uv2 = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]), c0 = four,
		b = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]), w = PackedFloat32Array([1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0]),
		l = OFF.map(func(_o: float) -> PackedInt32Array: return PackedInt32Array([0, 1, 2]))}
	_add(sum, what, p, c, four, 0)


const UNDYED := Color(1, 1, 1, 0)


## Whether this is plain wool, that takes a dye (finery.gdshader: WOOL).
static func wool(c: Color) -> bool:
	var top := maxf(maxf(c.r, c.g), maxf(c.b, 0.001))
	return absf(c.a - 0.125) < 0.06 and Vector3(c.r / top, c.g / top, c.b / top).distance_to(Vector3(1.0, 0.607, 0.443)) < 0.035


## Clothes with their wool dyed (finery.gdshader: dye).
static func _add_worn(sum: Dictionary, p: Dictionary, dye: Color, head: Transform3D) -> void:
	var out: PackedColorArray = p.c
	if p.wool and dye.a > 0.0 and not sum.has("shade"):
		out = out.duplicate()
		var to := dye.srgb_to_linear()
		for i in out.size():
			var c := out[i]
			if wool(c):
				var shade := pow(maxf(maxf(c.r, c.g), c.b) / 0.478, 2.2)
				out[i] = Color(_mixed(c.r, to.r * shade, dye.a), _mixed(c.g, to.g * shade, dye.a), _mixed(c.b, to.b * shade, dye.a), c.a)
	_add(sum, "worn", p, out, p.c1, 0, head)


static func _mixed(from: float, to: float, much: float) -> float:
	return pow(clampf(lerpf(pow(from, 2.2), to, much), 0.0, 1.0), 1.0 / 2.2)


static func _add_body(sum: Dictionary, p: Dictionary, colors: Array, scalp: Color, dye_tint: Color, grey: float, bare: float, back: float) -> void:
	if sum.has("shade"):
		return _add(sum, "body", p, p.c, p.c1, PIVOTS)
	var skin: Color = colors[0]
	var glove: Color = colors[1]
	var suit: Color = colors[2]
	var c := PackedColorArray()
	c.resize(p.c.size())
	var c1: PackedByteArray = p.c1.duplicate()
	for i in c.size():
		var t: Color = p.c[i]
		var part: int = p.part[i]
		if part == SCALP:
			var at: Vector3 = p.v[i]
			var bald := at.y - bare - (at.z + back) * 0.28 > 0.0
			c[i] = _done(Color(0.75, 0.6, 0.52) * skin) if bald else _dyed(t * dye_tint, scalp, grey)
			c1[i * 4 + 1] = 128 if bald else 0
			continue
		if part != WHITE:
			t *= colors[3] if part == IRIS else skin
		var l := t.r * 0.3 + t.g * 0.55 + t.b * 0.15
		if part == HAND and glove.a > 0.5:
			l = 0.62 + 0.5 * l
			t = Color(glove.r * l, glove.g * l, glove.b * l)
		elif part == SUIT:
			l = 0.75 + 0.35 * l
			t = Color(suit.r * l, suit.g * l, suit.b * l)
		c[i] = _done(t)
		c1[i * 4 + 1] = 255 if part in [FACE, WHITE, IRIS] else 128
	_add(sum, "body", p, c, c1, PIVOTS)


static func _add_hair(sum: Dictionary, p: Dictionary, dye: Color, tint: Color, grey: float, top: float) -> void:
	var c := PackedColorArray()
	c.resize(p.c.size())
	for i in c.size():
		c[i] = _dyed(p.c[i] * tint, dye, grey)
	if top < INF:
		p = p.duplicate()
		p.l = p.l.map(func(idx: PackedInt32Array) -> PackedInt32Array:
			var left := PackedInt32Array()
			for k in range(0, idx.size(), 3):
				if minf(p.v[idx[k]].y, minf(p.v[idx[k + 1]].y, p.v[idx[k + 2]].y)) < top:
					left.append_array(idx.slice(k, k + 3))
			return left)
	_add(sum, "body", p, c, p.c1, PIVOTS)


static func _dyed(c: Color, dye: Color, grey: float) -> Color:
	var l := 0.3 + (c.r * 0.3 + c.g * 0.55 + c.b * 0.15) * 1.25
	c = c.lerp(Color(dye.r * l, dye.g * l, dye.b * l), dye.a)
	if grey > 0.0:
		l = c.r * 0.3 + c.g * 0.55 + c.b * 0.15
		c = c.lerp(Color(l * 1.06, l, l * 0.9), minf(grey * 1.4, 1.0))
		l = 0.3 + l * 0.46
		c = c.lerp(Color(l * 0.98, l * 0.98, l), grey)
	return _done(c)


## A colour as the mesh keeps it, of the kind that is painted as it comes (folk_far.gdshader).
static func _done(c: Color) -> Color:
	return Color(pow(clampf(c.r, 0.0, 1.0), 1.0 / 2.2), pow(clampf(c.g, 0.0, 1.0), 1.0 / 2.2), pow(clampf(c.b, 0.0, 1.0), 1.0 / 2.2), 1.0)


static func _nothing() -> Dictionary:
	return {v = PackedVector3Array(), n = PackedVector3Array(), uv = PackedVector2Array(), uv2 = PackedVector2Array(), c = PackedColorArray(),
		c0 = PackedByteArray(), c1 = PackedByteArray(), b = PackedInt32Array(), w = PackedFloat32Array(), l = OFF.map(func(_o: float) -> PackedInt32Array: return PackedInt32Array())}


## `first`: which of the skin's binds the piece's bones count from (_skin).
static func _add(into: Dictionary, what: String, p: Dictionary, c: PackedColorArray, c1: PackedByteArray, first: int, head := Transform3D.IDENTITY) -> void:
	if not into.has(what) and not into.has("shade"):
		into[what] = _nothing()
	var sum: Dictionary = into["shade"] if into.has("shade") else into[what]
	var from: int = sum.v.size()
	var many: int = p.v.size()
	if p.b.is_empty():
		sum.v.append_array(head * (p.v as PackedVector3Array))
		sum.n.append_array(Transform3D(head.basis.orthonormalized(), Vector3.ZERO) * (p.n as PackedVector3Array))
		var b := PackedInt32Array()
		var w := PackedFloat32Array()
		b.resize(many * 4)
		w.resize(many * 4)
		for i in many:
			b[i * 4] = PIVOTS * 2
			w[i * 4] = 1.0
		sum.b.append_array(b)
		sum.w.append_array(w)
	else:
		sum.v.append_array(p.v)
		sum.n.append_array(p.n)
		var b: PackedInt32Array = p.b
		if first > 0:
			b = b.duplicate()
			for i in b.size():
				b[i] += first
		sum.b.append_array(b)
		sum.w.append_array(p.w)
	if what == "worn":
		sum.uv.append_array(p.uv)
		sum.uv2.append_array(p.uv2)
		sum.c0.append_array(p.c0)
	else:
		sum.uv2.resize(from + many)      # nothing sways
	sum.c.append_array(c)
	sum.c1.append_array(c1)
	for k in OFF.size():
		var idx: PackedInt32Array = (p.l[k] as PackedInt32Array).duplicate()
		for i in idx.size():
			idx[i] += from
		sum.l[k].append_array(idx)


## The clothes' own binds, the same bones for what was taken off a person standing at rest, and the head
## for what is worn on it.
static func _skin(look: CharacterLook) -> Skin:
	if not _skins.has(look.sex):
		var s := (CharacterLook._skins[look.sex] as Skin).duplicate() as Skin
		var straight: Dictionary = _straight[look.sex]
		for i in PIVOTS:
			s.add_bind(i, straight.binds[i])
		s.add_bind(straight.head, Transform3D.IDENTITY)
		_skins[look.sex] = s
	return _skins[look.sex]

extends SceneTree
## Makes res://models/people/far_people.res: every piece a person can wear, and their body, face and hair, as
## the game draws them 30 m away, ready to be joined into one mesh (scripts/characters/far_folk.gd).
## Run again after bake_people.sh, men_hair.gd or new VRM bodies (about a minute):
##   godot --headless --path . --script res://tools/sculpt/bake_far_people.gd
##
## A figure 31 m off is 45 dots high on a 1080p screen, one dot 4 cm wide. Every mesh already has coarser
## versions; what is kept is the ones Godot itself picks from there on (FarFolk.OFF), with the corners they use.

const DIR := "res://models/people/"
const OUT := DIR + "far_people.res"
const FarFolk := preload("res://scripts/characters/far_folk.gd")
const VrmBodyScript := preload("res://scripts/characters/vrm_body.gd")

var pieces := {}
var straight := {}          # sex -> the pivots' places while the bodies were taken, undone
var _small := {}            # Texture2D -> its Image, small


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in DirAccess.get_files_at(DIR):
		var worn := f.get_basename()
		if f.ends_with(".res") and ["_chest_", "_feet_", "_hands_", "_head_", "_legs_"].any(func(s: String) -> bool: return s in worn):
			_clothes(worn, load(DIR + f))
	print("far people: clothes done, ", Time.get_ticks_msec(), " ms")
	for sex: String in ["male", "female"]:
		await _people(sex)
	var res := Resource.new()
	res.set_meta("pieces", pieces)
	res.set_meta("straight", straight)
	var tris := 0
	var corners := 0
	for k: String in pieces:
		tris += pieces[k].l[0].size() / 3
		corners += pieces[k].v.size()
		if not ["_chest_", "_feet_", "_hands_", "_head_", "_legs_"].any(func(s: String) -> bool: return s in k):
			print("  ", k, " ", pieces[k].l.map(func(i: PackedInt32Array) -> int: return i.size() / 3), " triangles, ", pieces[k].v.size(), " corners")
	print("far people: ", pieces.size(), " pieces, ", tris, " triangles, ", corners, " corners, ", error_string(ResourceSaver.save(res, OUT, ResourceSaver.FLAG_COMPRESS)),
		", ", FileAccess.get_file_as_bytes(OUT).size() / 1024, " KB, ", Time.get_ticks_msec(), " ms")
	OS.kill(OS.get_process_id())


## The versions of a surface that are drawn from 31 m on, each as Godot would pick it. larger: its lod_bias
## times its scale.
func _versions(mesh: ArrayMesh, surface: int, larger := 1.0) -> Array[PackedInt32Array]:
	var lods: Dictionary = VrmBodyScript._lods_of(mesh, surface)
	var steps := lods.keys()
	steps.sort()
	var out: Array[PackedInt32Array] = []
	for off: float in FarFolk.OFF:
		var got: PackedInt32Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] if out.is_empty() else out[-1]
		for e: float in steps:
			if e * larger <= off:
				got = lods[e]
		out.append(got)
	return out


func _clothes(key: String, mesh: ArrayMesh) -> void:
	var a := mesh.surface_get_arrays(0)
	var on_head: bool = a[Mesh.ARRAY_BONES] == null
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var c1: PackedByteArray = a[Mesh.ARRAY_CUSTOM1]
	var wool := false
	for i in col.size():
		wool = wool or FarFolk.wool(col[i])
		if on_head:
			c1[i * 4] = 0      # plumes and ribbons hang still
	_keep(key, {v = a[Mesh.ARRAY_VERTEX], n = a[Mesh.ARRAY_NORMAL], uv = a[Mesh.ARRAY_TEX_UV], uv2 = a[Mesh.ARRAY_TEX_UV2], c = col,
		c0 = a[Mesh.ARRAY_CUSTOM0], c1 = c1, b = PackedInt32Array() if on_head else a[Mesh.ARRAY_BONES],
		w = PackedFloat32Array() if on_head else a[Mesh.ARRAY_WEIGHTS], l = _versions(mesh, 0)})
	pieces[key].wool = wool


## Only the corners the versions use.
func _keep(key: String, from: Dictionary) -> void:
	var at := {}
	var own := PackedInt32Array()
	var l: Array[PackedInt32Array] = []
	for idx: PackedInt32Array in from.l:
		var to := PackedInt32Array()
		for k in idx:
			if not at.has(k):
				at[k] = own.size()
				own.append(k)
			to.append(at[k])
		l.append(to)
	var many: int = from.v.size()
	var p := {}
	for what: String in from:
		if what in ["l", "b", "w"]:
			continue
		var per: int = from[what].size() / many
		var out: Variant = from[what].duplicate()
		out.resize(own.size() * per)
		for i in own.size():
			for j in per:
				out[i * per + j] = from[what][own[i] * per + j]
		p[what] = out
	p.l = l
	p.b = PackedInt32Array()
	p.w = PackedFloat32Array()
	var per: int = from.b.size() / many
	for k in own if per > 0 else PackedInt32Array():
		# four at most, the heaviest first
		var most := range(per)
		most.sort_custom(func(x: int, y: int) -> bool: return from.w[k * per + x] > from.w[k * per + y])
		var sum := 0.0
		for j in mini(per, 4):
			sum += from.w[k * per + most[j]]
		for j in 4:
			p.b.append(from.b[k * per + most[j]] if j < per else 0)
			p.w.append(from.w[k * per + most[j]] / maxf(sum, 0.0001) if j < per else 0.0)
	pieces[key] = p


# ---- body, face and hair: taken off a real person standing at rest

func _people(sex: String) -> void:
	var folk := Node3D.new()
	root.add_child(folk)
	var styles: Array = VrmBodyScript.HAIR_STYLES[sex]
	for style in styles.size():
		var beards := VrmBodyScript.BEARDS if sex == "male" else [""]
		var beard: int = style if style < beards.size() else 0
		var look := CharacterLook.new()
		look.class_id = "metal"
		look.sex = sex
		look.variant = 5
		look.features = {"hair_style": style, "beard": beard, "body": 0, "height": 1.0, "skin": Color.WHITE, "hair_color": Color.WHITE}
		look.animate = false
		folk.add_child(look)
		for i in 400:
			if look._built and look.has_node("VrmBody") and look._pieces.is_empty():
				break
			await process_frame
		look.set_process(false)
		look.scale = Vector3.ONE
		var body := look.get_node("VrmBody")
		var beside := look.get_node_or_null("VrmHair")
		for piv: Node3D in look._follow:
			var up: Transform3D = look._xf.get(piv.get_parent(), Transform3D.IDENTITY)
			var rest: Transform3D = up.affine_inverse() * (look._xf[piv] as Transform3D)
			piv.position = rest.origin
			piv.quaternion = rest.basis.get_rotation_quaternion()      # the head keeps its size
		look._skel.copy()
		body._apply()
		if beside:
			beside._apply()
		if style == 0:
			var binds := []
			for piv: Node3D in look._follow:
				binds.append((look.global_transform.affine_inverse() * piv.global_transform).affine_inverse())
			straight[sex] = {"binds": binds, "head": look._follow.find(look._bones["head"])}
			for helm in [false, true]:
				var got := _empty()
				for mi: MeshInstance3D in body.model_meshes():
					for i in mi.mesh.get_surface_count():
						var m := mi.get_active_material(i) as ShaderMaterial
						if m == null:
							continue
						if m.resource_name.contains("Body_00_SKIN"):
							_take(got, look, body, mi, i, m, FarFolk.SKIN, helm)
						elif m.resource_name.contains("Face_00_SKIN"):
							_take(got, look, body, mi, i, m, FarFolk.FACE, helm)
						elif m.resource_name.contains("EyeWhite"):
							_take(got, look, body, mi, i, m, FarFolk.WHITE, helm)
						elif m.resource_name.contains("EyeIris"):
							_take(got, look, body, mi, i, m, FarFolk.IRIS, helm)
						elif m.resource_name.contains("HairBack"):
							_take(got, look, body, mi, i, m, FarFolk.SCALP, helm)
				_finish("body_%s%s" % [sex, "_helm" if helm else ""], got)
		var hair := _empty()
		if body._grown:
			_take(hair, look, body, body._grown, 0, body._grown.material_override, FarFolk.HAIR, false)
		else:
			for mi: MeshInstance3D in (beside if beside else body).model_meshes():
				for i in mi.mesh.get_surface_count():
					var m := mi.get_active_material(i) as ShaderMaterial
					if m and m.resource_name.contains("Hair_00_HAIR"):
						_take(hair, look, beside if beside else body, mi, i, m, FarFolk.HAIR, false)
		_finish("hair_%s_%d" % [sex, style], hair)
		if beard > 0:
			var it := _empty()
			var g := look.find_child("Beard", true, false) as MeshInstance3D
			_take(it, look, body, g, 0, g.material_override, FarFolk.HAIR, false)
			_finish("beard_%d" % beard, it)
		folk.remove_child(look)
		look.free()
	folk.free()


func _empty() -> Dictionary:
	return {v = PackedVector3Array(), n = PackedVector3Array(), c = PackedColorArray(), b = PackedInt32Array(), w = PackedFloat32Array(), part = PackedByteArray(), l = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]}


## One surface as it stands right now, in the look's own space, bent and pushed as its shader (vrm_toon) would.
func _take(to: Dictionary, look: CharacterLook, of: Node3D, mi: MeshInstance3D, surface: int, m: ShaderMaterial, part: int, helm: bool) -> void:
	var a := mi.mesh.surface_get_arrays(surface)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var hand: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
	var sk: Skeleton3D = of.skel
	var back := look.global_transform.affine_inverse()
	var turns: Array[Transform3D] = []       # bone of the mesh -> into the look's space
	var pivot := PackedInt32Array()          # bone of the mesh -> the pivot that carries it
	var head: int = look._follow.find(look._bones["head"])
	if mi.skin:
		var by_bone := {}
		for e: Array in of._pairs:
			by_bone[e[1]] = look._follow.find(e[0])
		for k in mi.skin.get_bind_count():
			var bone := mi.skin.get_bind_bone(k)
			if mi.skin.get_bind_name(k) != &"":
				bone = sk.find_bone(mi.skin.get_bind_name(k))
			turns.append(back * sk.global_transform * sk.get_bone_global_pose(bone) * mi.skin.get_bind_pose(k))
			while bone >= 0 and not by_bone.has(bone):
				bone = sk.get_bone_parent(bone)
			pivot.append(by_bone.get(bone, look._follow.find(look._bones["hips"])))
	var stands := back * mi.global_transform
	if mi.get_parent() is BoneAttachment3D:        # it follows a frame late: worked out here
		stands = back * sk.global_transform * sk.get_bone_global_pose(of._head_i) * mi.transform
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES] != null else PackedInt32Array()
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
	var per := bones.size() / v.size()
	var tuck := _num(m, "tuck")
	var skull: float = (VrmBodyScript.SCALP_TUCK[look.sex] + VrmBodyScript.SKULL_UNDER) / of._scale if helm and part == FarFolk.SKIN else _num(m, "skull_tuck")
	var jaw: float = VrmBodyScript.JAW_TUCK / of._scale if helm and part == FarFolk.SKIN else 0.0
	if part == FarFolk.SCALP and helm:
		tuck = VrmBodyScript.SCALP_TUCK[look.sex] / of._scale
	var puff := _num(m, "puff")
	var puff_y := _num(m, "puff_from_y")
	var pic := _picture(m.get_shader_parameter("tex"))
	var tint: Color = m.get_shader_parameter("tint")
	var from: int = to.v.size()
	for i in v.size():
		var c := col[i] if col.size() > i else Color.WHITE
		var p: Vector3 = v[i] - n[i] * (tuck * c.g + skull * c.b + jaw * (1.0 - c.a))
		if puff > 0.0:
			p += n[i] * puff * smoothstep(puff_y - 0.01, puff_y + 0.05, p.y) * clampf(1.0 - maxf(n[i].z, 0.0) * 1.3, 0.0, 1.0)
		var at := Vector3.ZERO
		var nor := Vector3.ZERO
		var own := {}
		if per > 0 and not turns.is_empty():
			for k in per:
				var w := weights[i * per + k]
				if w > 0.0:
					var b := bones[i * per + k]
					at += turns[b] * p * w
					nor += turns[b].basis * n[i] * w
					own[pivot[b]] = own.get(pivot[b], 0.0) + w
		else:
			at = stands * p
			nor = stands.basis * n[i]
			own[head] = 1.0
		nor = nor.normalized()
		if part in [FarFolk.FACE, FarFolk.WHITE, FarFolk.IRIS]:       # faces are lit as one piece
			nor = nor.lerp(Vector3.FORWARD, 0.75).normalized()
		to.v.append(at)
		to.n.append(nor)
		var what := part
		if part == FarFolk.SKIN:
			if col.size() > i and c.r > 0.5:
				what = FarFolk.SUIT
			elif hand.size() > i and hand[i].x > 0.5:
				what = FarFolk.HAND
		to.part.append(what)
		var list := own.keys()
		list.sort_custom(func(x: int, y: int) -> bool: return own[x] > own[y])
		for k in 4:
			to.b.append(list[k] if k < list.size() else 0)
			to.w.append(own[list[k]] if k < list.size() else 0.0)
	var versions := _versions(mi.mesh, surface, mi.lod_bias * stands.basis.get_scale().x)
	for k in versions.size():
		for i in versions[k]:
			to.l[k].append(from + i)
	_paint(to, from, a[Mesh.ARRAY_INDEX], versions, uv, pic, tint.srgb_to_linear() if part == FarFolk.WHITE else Color.WHITE)


## Each corner that is left takes the colour of all that lies nearest to it.
func _paint(to: Dictionary, from: int, idx: PackedInt32Array, versions: Array[PackedInt32Array], uv: PackedVector2Array, pic: Image, tint: Color) -> void:
	var near := {}          # what it is part of -> its corners
	var sum := {}
	for l in versions:
		for i in l:
			if not sum.has(i):
				sum[i] = [Color(0, 0, 0), 0.0]
				(near.get_or_add(to.part[from + i], AStar3D.new()) as AStar3D).add_point(i, to.v[from + i])
	for k in range(0, idx.size(), 3):
		var t := [idx[k], idx[k + 1], idx[k + 2]]
		if not near.has(to.part[from + t[0]]):
			continue
		var a: Vector3 = to.v[from + t[0]]
		var b: Vector3 = to.v[from + t[1]]
		var c: Vector3 = to.v[from + t[2]]
		var area := (b - a).cross(c - a).length() + 1e-9
		for w: Vector3 in [Vector3(0.34, 0.33, 0.33), Vector3(0.8, 0.1, 0.1), Vector3(0.1, 0.8, 0.1), Vector3(0.1, 0.1, 0.8)]:
			var got := _at(pic, uv[t[0]] * w.x + uv[t[1]] * w.y + uv[t[2]] * w.z)
			if got.a < 0.5:
				continue
			var e: Array = sum[near[to.part[from + t[0]]].get_closest_point(a * w.x + b * w.y + c * w.z)]
			e[0] += got.srgb_to_linear() * area
			e[1] += area
	to.c.resize(to.v.size())
	for i: int in sum:
		var c: Color = sum[i][0] / sum[i][1] if sum[i][1] > 0.0 else _at(pic, uv[i]).srgb_to_linear()
		to.c[from + i] = Color(c.r * tint.r, c.g * tint.g, c.b * tint.b)


func _at(pic: Image, u: Vector2) -> Color:
	return pic.get_pixel(mini(int(fposmod(u.x, 1.0) * pic.get_width()), pic.get_width() - 1), mini(int(fposmod(u.y, 1.0) * pic.get_height()), pic.get_height() - 1))


func _num(m: ShaderMaterial, what: String) -> float:
	var got: Variant = m.get_shader_parameter(what)
	return got if got != null else 0.0


func _picture(tex: Texture2D) -> Image:
	if not _small.has(tex):
		var img := tex.get_image().duplicate() as Image
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		_small[tex] = img
	return _small[tex]


func _finish(key: String, got: Dictionary) -> void:
	got.c1 = PackedByteArray()
	got.c1.resize(got.v.size() * 4)
	_keep(key, got)

extends SceneTree
## Makes res://models/people/far_people.res: every piece a person can wear, and their body, face and hair,
## simple enough for someone 30 m away and ready to be joined into one mesh (scripts/characters/far_folk.gd).
## Run again after bake_people.sh, men_hair.gd or new VRM bodies:
##   godot --headless --path . --script res://tools/sculpt/bake_far_people.gd
##
## A figure 31 m off is 45 dots high on a 1080p screen, one dot 4 cm wide.

const DIR := "res://models/people/"
const OUT := DIR + "far_people.res"
## At most so many triangles for each. (How far off a version may lie says little here: one lost button
## counts as centimetres.)
const MOST := {"chest": 2200, "legs": 600, "feet": 400, "hands": 250, "head": 600, "hair": 1300, "beard": 300, "body": 700}
const FarFolk := preload("res://scripts/characters/far_folk.gd")
const VrmBodyScript := preload("res://scripts/characters/vrm_body.gd")

var pieces := {}
var straight := {}          # sex -> the pivots' places while the bodies were taken, undone
var _pat := []              # what each pattern of finery.gdshader comes to from afar: [height, inlay]
var _lock := Mutex.new()
var _small := {}            # Texture2D -> its Image, small


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for img: Image in load(DIR + "patterns.res").get_meta("layers"):
		var s := img.duplicate() as Image
		if s.is_compressed():
			s.decompress()
		s.clear_mipmaps()
		s.convert(Image.FORMAT_RGBAF)
		var sum := Color(0, 0, 0)
		for y in range(0, s.get_height(), 4):
			for x in range(0, s.get_width(), 4):
				sum += s.get_pixel(x, y)
		var many := ceilf(s.get_height() / 4.0) * ceilf(s.get_width() / 4.0)
		_pat.append([sum.r / many, sum.g / many])
	var clothes: Array[String] = []
	var meshes := {}
	for f in DirAccess.get_files_at(DIR):
		var worn := f.get_basename()
		if f.ends_with(".res") and ["_chest_", "_feet_", "_hands_", "_head_", "_legs_"].any(func(s: String) -> bool: return s in worn):
			clothes.append(worn)
			meshes[worn] = (load(DIR + f) as ArrayMesh).surface_get_arrays(0)      # not on a worker: it would wait for this thread
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: _clothes(clothes[i], meshes[clothes[i]]), clothes.size()))
	print("far people: clothes done, ", Time.get_ticks_msec(), " ms")
	for sex: String in ["male", "female"]:
		await _people(sex)
	var res := Resource.new()
	res.set_meta("pieces", pieces)
	res.set_meta("straight", straight)
	var tris := 0
	var corners := 0
	for k: String in pieces:
		tris += pieces[k].i.size() / 3
		corners += pieces[k].v.size()
		if not k.contains("_chest_") and not k.contains("_legs_") and not k.contains("_feet_") and not k.contains("_hands_") and not k.contains("_head_"):
			print("  ", k, " ", pieces[k].i.size() / 3, " triangles")
	print("far people: ", pieces.size(), " pieces, ", tris, " triangles, ", corners, " corners, ", error_string(ResourceSaver.save(res, OUT, ResourceSaver.FLAG_COMPRESS)),
		", ", FileAccess.get_file_as_bytes(OUT).size() / 1024, " KB")
	OS.kill(OS.get_process_id())


# ---- clothes and armour: patterns and trims worked into the colours

const APART := 0.04        # the lining's colours stay on the lining
const HIDDEN := 0.08       # openness of what lies under another layer: left out, or it would poke through


func _clothes(key: String, a: Array) -> void:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var c0: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]
	var c1: PackedByteArray = a[Mesh.ARRAY_CUSTOM1]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var on_head := a[Mesh.ARRAY_BONES] == null
	var kinds := PackedInt32Array()
	for c in col:
		kinds.append(int(floorf(c.a * 8.0 + 0.5)))
	var part_of := PackedInt32Array()      # corner -> the loose part it belongs to
	part_of.resize(v.size())
	var parts := _loose(v, idx)
	for r: int in parts:
		for i: int in parts[r]:
			part_of[i] = r
	# every triangle: [middle, paint without the wool, how much wool and how bright, metal, glow, openness, area], by part
	var shares := {}
	var open := PackedInt32Array()
	for k in range(0, idx.size(), 3):
		var i := idx[k]
		var j := idx[k + 1]
		var l := idx[k + 2]
		if maxi(c1[i * 4 + 3], maxi(c1[j * 4 + 3], c1[l * 4 + 3])) >= HIDDEN * 255.0:
			open.append_array(PackedInt32Array([i, j, l]))
		var kind := kinds[i]
		var pat := posmod(int(floorf(uv2[i].y + 0.5)), 16)
		var paint := (_lin(col[i]) + _lin(col[j]) + _lin(col[l])) / 3.0
		var trim := _lin(Color8(c0[i * 4], c0[i * 4 + 1], c0[i * 4 + 2]))
		var trim_metal := c1[i * 4 + 1] / 255.0
		var metal := 1.0 if kind == 0 else 0.0
		var wool := 0.0
		if maxf(uv2[i].x, 0.0) + maxf(uv2[j].x, 0.0) + maxf(uv2[l].x, 0.0) < 3.0 * 0.02 * c0[i * 4 + 3] / 255.0:
			paint = trim
			metal = trim_metal
		else:
			if _is_wool(col[i], kind):
				wool = pow(maxf(col[i].r, 0.0) / 0.478, 2.2)
			if pat > 0:
				var inlay: float = _pat[pat][1]
				if pat in [1, 4, 9]:
					inlay *= 0.85 if kind == 0 else 0.6
					metal = maxf(metal, inlay * trim_metal * 0.8)
				else:
					paint *= 0.62 + 0.5 * float(_pat[pat][0])
					wool *= 0.62 + 0.5 * float(_pat[pat][0])
					inlay *= 0.55
				paint = paint.lerp(trim, inlay)
				wool *= 1.0 - inlay
		var area := (v[j] - v[i]).cross(v[l] - v[i]).length() + 1e-9
		if wool > 0.0:
			paint = Color(0, 0, 0)
		shares.get_or_add(part_of[i], []).append([(v[i] + v[j] + v[l]) / 3.0 + n[i] * APART, paint * area, wool * area, metal * area,
			(c1[i * 4 + 2] + c1[j * 4 + 2] + c1[l * 4 + 2]) / 765.0 * area, (c1[i * 4 + 3] + c1[j * 4 + 3] + c1[l * 4 + 3]) / 765.0 * area, area])
	idx = _fewer(v, n, open, kinds, MOST[key.get_slice("_", key.get_slice_count("_") - 2)])
	var wools := PackedFloat32Array()
	wools.resize(v.size())
	var any_wool := false
	# each corner that is left takes the colours of all that lies nearest to it
	var left := {}
	for i in idx:
		left.get_or_add(part_of[i], {})[i] = true
	for r: int in left:
		var near := AStar3D.new()
		for i: int in left[r]:
			near.add_point(i, v[i] + n[i] * APART)
		for e: Array in shares[r]:
			var i := near.get_closest_point(e[0])
			if left[r][i] is bool:
				left[r][i] = [Color(0, 0, 0), 0.0, 0.0, 0.0, 0.0, 0.0]
			for m in 6:
				left[r][i][m] += e[m + 1]
	var done := {}
	for i in idx:
		if done.has(i):
			continue
		done[i] = true
		var got: Array = left[part_of[i]][i] if left[part_of[i]][i] is Array else []
		if got.is_empty():
			got = [_lin(col[i]), 0.0, 1.0 if kinds[i] == 0 else 0.0, c1[i * 4 + 2] / 255.0, c1[i * 4 + 3] / 255.0, 1.0]
		for m in 5:
			got[m] = got[m] / got[5]
		var g := _gam(got[0])
		col[i] = Color(g.r, g.g, g.b, kinds[i] / 8.0)
		wools[i] = got[1]
		any_wool = any_wool or got[1] > 0.0
		c1[i * 4 + 1] = int(clampf(got[2], 0.0, 1.0) * 255.0)
		c1[i * 4 + 2] = int(clampf(got[3], 0.0, 1.0) * 255.0)
		c1[i * 4 + 3] = int(clampf(got[4], 0.0, 1.0) * 255.0)
		if on_head:
			c1[i * 4] = 0      # plumes and ribbons hang still
		uv2[i] = Vector2(0, float(int(floorf(uv2[i].y + 0.5)) / 16 * 16))
	_keep(key, idx, v, n, uv2, col, c1,
		PackedInt32Array() if on_head else a[Mesh.ARRAY_BONES], PackedFloat32Array() if on_head else a[Mesh.ARRAY_WEIGHTS],
		PackedByteArray(), wools if any_wool else PackedFloat32Array())


func _is_wool(c: Color, kind: int) -> bool:
	var top := maxf(maxf(c.r, c.g), maxf(c.b, 0.001))
	return kind == 1 and Vector3(c.r / top, c.g / top, c.b / top).distance_to(Vector3(1.0, 0.607, 0.443)) < 0.05


func _lin(c: Color) -> Color:
	return Color(pow(maxf(c.r, 0.0), 2.2), pow(maxf(c.g, 0.0), 2.2), pow(maxf(c.b, 0.0), 2.2))


func _gam(c: Color) -> Color:
	return Color(pow(clampf(c.r, 0.0, 1.0), 1.0 / 2.2), pow(clampf(c.g, 0.0, 1.0), 1.0 / 2.2), pow(clampf(c.b, 0.0, 1.0), 1.0 / 2.2))


## Only the corners `idx` uses.
func _keep(key: String, idx: PackedInt32Array, v: PackedVector3Array, n: PackedVector3Array, uv2: PackedVector2Array, col: PackedColorArray,
		c1: PackedByteArray, bones: PackedInt32Array, weights: PackedFloat32Array, part := PackedByteArray(), wool := PackedFloat32Array()) -> void:
	var at := {}
	var p := {v = PackedVector3Array(), n = PackedVector3Array(), uv2 = PackedVector2Array(), c = PackedColorArray(), c1 = PackedByteArray(),
		b = PackedInt32Array(), w = PackedFloat32Array(), i = PackedInt32Array(), part = PackedByteArray(), wool = PackedFloat32Array()}
	var per := bones.size() / v.size()
	for k in idx:
		if not at.has(k):
			at[k] = p.v.size()
			p.v.append(v[k])
			p.n.append(n[k])
			p.uv2.append(uv2[k])
			p.c.append(col[k])
			p.c1.append_array(c1.slice(k * 4, k * 4 + 4))
			if per > 0:
				# four at most, the heaviest first
				var own := range(per)
				own.sort_custom(func(x: int, y: int) -> bool: return weights[k * per + x] > weights[k * per + y])
				var sum := 0.0
				for j in 4:
					sum += weights[k * per + own[j]] if j < per else 0.0
				for j in 4:
					p.b.append(bones[k * per + own[j]] if j < per else 0)
					p.w.append(weights[k * per + own[j]] / maxf(sum, 0.0001) if j < per else 0.0)
			if not part.is_empty():
				p.part.append(part[k])
			if not wool.is_empty():
				p.wool.append(wool[k])
		p.i.append(at[k])
	_lock.lock()
	pieces[key] = p
	_lock.unlock()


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
	return {v = PackedVector3Array(), n = PackedVector3Array(), c = PackedColorArray(), b = PackedInt32Array(), w = PackedFloat32Array(), i = PackedInt32Array(), part = PackedByteArray()}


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
	var skull: float = (VrmBodyScript.SCALP_TUCK[look.sex] + VrmBodyScript.SKULL_UNDER) / of._scale if helm else _num(m, "skull_tuck")
	var jaw: float = VrmBodyScript.JAW_TUCK / of._scale if helm else 0.0
	if part == FarFolk.SCALP and helm:
		tuck = VrmBodyScript.SCALP_TUCK[look.sex] / of._scale
	var puff := _num(m, "puff")
	var puff_y := _num(m, "puff_from_y")
	var pic := _picture(m.get_shader_parameter("tex"))
	var tint: Color = m.get_shader_parameter("tint")
	var from: int = to.v.size()
	var middle := (look._xf[look._bones["head"]] as Transform3D).origin + Vector3(0, 0.08, 0)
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
		if part == FarFolk.FACE:       # faces are lit as one piece
			nor = nor.lerp(Vector3.FORWARD, 0.75).normalized()
		elif part == FarFolk.HAIR or part == FarFolk.SCALP:      # and hair as one round shape: single locks turned dark patches
			var out := at - middle
			nor = nor.lerp(Vector3(out.x, maxf(out.y, 0.0), out.z).normalized(), 0.65).normalized()
		to.v.append(at)
		to.n.append(nor)
		var u := uv[i]
		u = Vector2(fposmod(u.x, 1.0), fposmod(u.y, 1.0))
		var t := pic.get_pixel(mini(int(u.x * pic.get_width()), pic.get_width() - 1), mini(int(u.y * pic.get_height()), pic.get_height() - 1)).srgb_to_linear()
		to.c.append(Color(t.r, t.g, t.b))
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
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for k in range(0, idx.size(), 3):
		if to.part[from + idx[k]] == FarFolk.SUIT and to.part[from + idx[k + 1]] == FarFolk.SUIT and to.part[from + idx[k + 2]] == FarFolk.SUIT:
			continue      # under the clothes
		for j in 3:
			to.i.append(from + idx[k + j])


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
	var idx := _fewer(got.v, got.n, got.i, got.part, MOST[key.get_slice("_", 0)], key.begins_with("hair_female"))      # (lock by lock, the scalp showed between them)
	var many: int = got.v.size()
	var uv2 := PackedVector2Array()
	uv2.resize(many)
	var c1 := PackedByteArray()
	c1.resize(many * 4)
	for i in many:
		c1[i * 4 + 3] = 255
	_keep(key, idx, got.v, got.n, uv2, got.c, c1, got.b, got.w, got.part)


## The same surface in at most `most` triangles. Corners in one place count as one (they were kept apart for
## hard edges and seams of the pattern), except where cloth meets leather or the lining meets the outside.
func _fewer(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, kinds: Variant, most: int, whole := false) -> PackedInt32Array:
	var first := {}
	var same := PackedInt32Array()
	for k in idx:
		var key := [v[k].snapped(Vector3.ONE * 0.0005), kinds[k]]
		var to := -1
		for j: int in first.get(key, []):
			if n[j].dot(n[k]) > 0.2:
				to = j
				break
		if to < 0:
			to = k
			first.get_or_add(key, []).append(k)
		same.append(to)
	# every loose part by itself (a boot, a lock, a pauldron), each its share: taken together the small ones
	# would vanish first, and with them half a coat
	var parts := _loose(v, same)
	var area := {}
	var all := 0.0
	for r: int in parts:
		var sum := 0.0
		var t: PackedInt32Array = parts[r]
		for k in range(0, t.size(), 3):
			sum += (v[t[k + 1]] - v[t[k]]).cross(v[t[k + 2]] - v[t[k]]).length() * 0.5
		area[r] = sum
		all += sum
	if whole or parts.size() * 6 > most * 2:        # nothing but small tufts and locks
		return _lumped(v, n, same, kinds, most)
	var out := PackedInt32Array()
	for r: int in parts:
		if area[r] < LEAST:
			continue
		out.append_array(_simpler(v, n, parts[r], maxi(int(most * area[r] / all), 6)))
	return out


const LEAST := 0.0004      # square metres: buttons, buckles and rivets go


func _simpler(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, most: int) -> PackedInt32Array:
	if idx.size() / 3 <= most:
		return idx
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var at := {}            # only this part's corners
	var back := PackedInt32Array()
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var ii := PackedInt32Array()
	for k in idx:
		if not at.has(k):
			at[k] = back.size()
			back.append(k)
			vv.append(v[k])
			nn.append(n[k])
		ii.append(at[k])
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_INDEX] = ii
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(180.0, 180.0, [])
	var got := ii
	for k in im.get_surface_lod_count(0):
		var next := im.get_surface_lod_indices(0, k)
		if absf(log(next.size() / 3.0 / most)) > absf(log(got.size() / 3.0 / most)):
			break
		got = next
	var out := PackedInt32Array()
	for k in got:
		out.append(back[k])
	if out.size() / 3 > most * 2:          # folded back on itself, or full of holes
		return _lumped(v, n, out, null, most)
	return out


## Corners close together drawn to one of them, wider and wider until few enough triangles are left.
func _lumped(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, kinds: Variant, most: int) -> PackedInt32Array:
	var wide := 0.006
	var out := idx
	while out.size() / 3 > most * 1.2 and wide < 0.2:
		var one := {}
		var to := {}
		for k in idx:
			if to.has(k):
				continue
			var key := [(v[k] / wide).round(), n[k].round(), kinds[k] if kinds != null else 0]
			if not one.has(key):
				one[key] = k
			to[k] = one[key]
		var seen := {}
		out = PackedInt32Array()
		for k in range(0, idx.size(), 3):
			var a: int = to[idx[k]]
			var b: int = to[idx[k + 1]]
			var c: int = to[idx[k + 2]]
			if a == b or b == c or a == c:
				continue
			var least := mini(a, mini(b, c))
			var tri := Vector3i(a, b, c) if least == a else (Vector3i(b, c, a) if least == b else Vector3i(c, a, b))
			if not seen.has(tri):
				seen[tri] = true
				out.append_array(PackedInt32Array([a, b, c]))
		wide *= 1.2
	return out


## Triangles by the loose part they belong to; corners in one place hold together.
func _loose(v: PackedVector3Array, idx: PackedInt32Array) -> Dictionary:
	var up := {}
	var place := {}
	var spot := PackedInt32Array()
	for k in idx:
		var q := v[k].snapped(Vector3.ONE * 0.0005)
		if not place.has(q):
			place[q] = place.size()
			up[place[q]] = place[q]
		spot.append(place[q])
	var root_of := func(x: int) -> int:
		while up[x] != x:
			up[x] = up[up[x]]
			x = up[x]
		return x
	for k in range(0, idx.size(), 3):
		var a: int = root_of.call(spot[k])
		up[root_of.call(spot[k + 1])] = a
		up[root_of.call(spot[k + 2])] = a
	var parts := {}
	for k in range(0, idx.size(), 3):
		var r: int = root_of.call(spot[k])
		if not parts.has(r):
			parts[r] = PackedInt32Array()
		parts[r].append_array(PackedInt32Array([idx[k], idx[k + 1], idx[k + 2]]))
	return parts

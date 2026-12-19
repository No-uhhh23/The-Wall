class_name ArmorBuilder
extends RefCounted
## Builds armour pieces fitted to the shared character body (CharacterLook)
## and hangs each part on the bone it follows, so armour animates with the
## body for free. Sizes come from CharacterLook.DIMS, so male and female
## bodies both fit.
##
## build(item, look) returns the nodes it added (one per bone). Free them to
## take the piece off. Every node carries meta "armor_slot".
##
## Shapes are thick shells (outer face, inner face and closed edges) so open
## armour never shows through from behind with the cull_back toon shader.
## Style comes from the item's model dict (see ItemCatalog.ARMOR_SETS):
##   style  leather | chain | plate | bark | scale
##   base / trim / plate / cloth materials (ItemMaterials keys), glow (element)
##   helm   hood | nasal | great | cowl | antler | winged | fin | horned | crown

const M = preload("res://scripts/items/item_meshes.gd")

static var _torso_cache: Dictionary = {}


static func build(item: Dictionary, look: CharacterLook) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if look == null or not ArmorBuilder._has_bones(look):
		return out
	var model: Dictionary = item.get("model", {})
	var d: Dictionary = CharacterLook.DIMS.get(look.sex, CharacterLook.DIMS["male"])
	var parts := {}   # bone -> WeaponBuilder.Ctx
	match str(item.get("slot", "")):
		"head": _head(parts, model, d)
		"chest": _chest(parts, model, d, look.sex)
		"hands": _hands(parts, model, d)
		"legs": _legs(parts, model, d)
		"feet": _feet(parts, model, d)
	for bone_name in parts:
		var bone := look.get_slot(bone_name)
		if bone == null:
			continue
		var node := Node3D.new()
		node.name = "Armor_%s_%s" % [item.get("slot", ""), bone_name]
		node.set_meta("armor_slot", item.get("slot", ""))
		node.set_meta("item_id", item.get("id", ""))
		(parts[bone_name] as WeaponBuilder.Ctx).finish(node)
		_merge(node)
		bone.add_child(node)
		out.append(node)
	return out


## One node per bone instead of one per material: a crowd in armour moves
## thousands of these every frame.
static func _merge(node: Node3D) -> void:
	var mesh := ArrayMesh.new()
	for mi in node.get_children():
		if not mi is MeshInstance3D:
			continue
		var part := (mi as MeshInstance3D).mesh
		for s in part.get_surface_count():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.surface_get_arrays(s))
			mesh.surface_set_material(mesh.get_surface_count() - 1, mi.material_override)
		node.remove_child(mi)
		mi.free()
	var one := MeshInstance3D.new()
	one.name = "Plates"
	one.mesh = mesh
	node.add_child(one)


static func _has_bones(look: CharacterLook) -> bool:
	return look.get_slot("spine") != null


static func _ctx(parts: Dictionary, bone: String, model: Dictionary) -> WeaponBuilder.Ctx:
	if not parts.has(bone):
		parts[bone] = WeaponBuilder.Ctx.new(model)
	return parts[bone]


# --- shells --------------------------------------------------------------------------

## A thick shell from rings Vector4(y, rx, rz, z_offset), top to bottom.
## Angle 0 is +Z (the back); arc limits leave a gap at the front when < PI.
## thick: shell thickness. smooth: soft normals (cloth, leather) vs facets.
static func shell(buf: M.Buf, rings: Array, segments := 18, thick := 0.008, smooth := true,
		arc_from := -PI, arc_to := PI, col := Color.WHITE) -> void:
	var closed := is_equal_approx(arc_to - arc_from, TAU)
	var cols := segments if closed else segments + 1
	var outer := []
	var inner := []
	var on := []
	var cnt := rings.size()
	for i in cnt:
		var r: Vector4 = rings[i]
		var prev: Vector4 = rings[maxi(i - 1, 0)]
		var next: Vector4 = rings[mini(i + 1, cnt - 1)]
		var o := []
		var inn := []
		var nn := []
		for j in cols:
			var a := lerpf(arc_from, arc_to, float(j) / segments)
			var s := sin(a)
			var c := cos(a)
			var p := Vector3(s * r.y, r.x, c * r.z + r.w)
			# Normal: ellipse normal tilted by the profile slope.
			var radial := Vector3(s / maxf(r.y, 0.001), 0, c / maxf(r.z, 0.001)).normalized()
			# Radius grows downward -> normal tips up, and the reverse.
			var dr := ((next.y + next.z) - (prev.y + prev.z)) * 0.5
			var dy := next.x - prev.x
			var n := radial
			if absf(dy) > 1e-5:
				n = (radial - Vector3.UP * (dr / dy)).normalized()
			o.append(p)
			nn.append(n)
			var shrink := Vector3(s * maxf(r.y - thick, 0.0), r.x, c * maxf(r.z - thick, 0.0) + r.w)
			inn.append(shrink)
		outer.append(o)
		inner.append(inn)
		on.append(nn)
	for i in cnt - 1:
		for j in segments:
			var j1 := (j + 1) % cols
			var a: Vector3 = outer[i][j]; var b: Vector3 = outer[i][j1]
			var c2: Vector3 = outer[i + 1][j1]; var e: Vector3 = outer[i + 1][j]
			var out_dir: Vector3 = on[i][j] + on[i + 1][j1]
			if smooth:
				buf.tri(a, b, c2, out_dir, col, col, col, on[i][j], on[i][j1], on[i + 1][j1])
				buf.tri(a, c2, e, out_dir, col, col, col, on[i][j], on[i + 1][j1], on[i + 1][j])
			else:
				buf.tri(a, b, c2, out_dir, col, col, col)
				buf.tri(a, c2, e, out_dir, col, col, col)
			var ia: Vector3 = inner[i][j]; var ib: Vector3 = inner[i][j1]
			var ic: Vector3 = inner[i + 1][j1]; var ie: Vector3 = inner[i + 1][j]
			var dark := col.darkened(0.35)
			buf.tri(ia, ib, ic, -out_dir, dark, dark, dark, -on[i][j], -on[i][j1], -on[i + 1][j1])
			buf.tri(ia, ic, ie, -out_dir, dark, dark, dark, -on[i][j], -on[i + 1][j1], -on[i + 1][j])
	# Close the top and bottom edges.
	for e: int in [0, cnt - 1]:
		var r: Vector4 = rings[e]
		if r.y < 0.002 and r.z < 0.002:
			continue
		var updown := Vector3.UP if e == 0 else Vector3.DOWN
		for j in segments:
			var j1 := (j + 1) % cols
			buf.quad(outer[e][j], outer[e][j1], inner[e][j1], inner[e][j], updown, col)
	if not closed:
		for j: int in [0, cols - 1]:
			for i in cnt - 1:
				var side_dir := Vector3(cos(arc_from), 0, -sin(arc_from)) if j == 0 else Vector3(-cos(arc_to), 0, sin(arc_to))
				buf.quad(outer[i][j], outer[i + 1][j], inner[i + 1][j], inner[i][j], side_dir, col)


## Rings for a limb sleeve from y_top to y_bot (bone space, y down negative).
static func limb_rings(y_top: float, y_bot: float, r_top: float, r_bot: float, steps := 4,
		flare_top := 0.0, flare_bot := 0.0, depth := 1.0, zoff := 0.0) -> Array:
	var rings := []
	for i in steps + 1:
		var t := float(i) / steps
		var r := lerpf(r_top, r_bot, t)
		if i == 0:
			r += flare_top
		if i == steps:
			r += flare_bot
		rings.append(Vector4(lerpf(y_top, y_bot, t), r, r * depth, zoff))
	return rings


## Half (or more) of an ellipsoid as rings, from the top pole down to
## angle `down` below the equator (radians).
static func dome_rings(cy: float, rx: float, ry: float, rz: float, down := 0.2, steps := 7, zoff := 0.0) -> Array:
	var rings := []
	for i in steps + 1:
		var a := lerpf(PI * 0.5, -down, float(i) / steps)
		rings.append(Vector4(cy + sin(a) * ry, cos(a) * rx, cos(a) * rz, zoff))
	return rings


## The body's torso radii at height y (spine space): Vector3(rx, rz, z_offset).
static func torso_at(d: Dictionary, y: float) -> Vector3:
	var key := str(d.hip_y)
	if not _torso_cache.has(key):
		_torso_cache[key] = CharacterMeshes.smooth_rings(d.torso, 4)
	var rings: Array = _torso_cache[key]
	for i in rings.size() - 1:
		var a: Vector4 = rings[i]
		var b: Vector4 = rings[i + 1]
		if y <= a.x and y >= b.x:
			var t := (y - a.x) / minf(b.x - a.x, -0.00001)
			var r := a.lerp(b, t)
			return Vector3(r.y, r.z, r.w)
	var last: Vector4 = rings[rings.size() - 1] if y < 0.0 else rings[0]
	return Vector3(last.y, last.z, last.w)


static func _torso_shell_rings(d: Dictionary, y_top: float, y_bot: float, grow: float, pad: float, steps := 8,
		flare_bot := 0.0) -> Array:
	var rings := []
	for i in steps + 1:
		var t := float(i) / steps
		var y := lerpf(y_top, y_bot, t)
		var tr := torso_at(d, y)
		var f := flare_bot * t * t
		rings.append(Vector4(y, tr.x * grow + pad + f, tr.y * grow + pad + f * 0.8, tr.z))
	return rings


static func _band(buf: M.Buf, y: float, rx: float, rz: float, h: float, segs := 18, zoff := 0.0, thick := 0.006) -> void:
	shell(buf, [Vector4(y + h * 0.5, rx, rz, zoff), Vector4(y - h * 0.5, rx, rz, zoff)], segs, thick, false)


## Overlapping scale tiles laid over a surface of revolution.
## surf(y) -> Vector3(rx, rz, zoff). Rows from y_top down to y_bot.
static func _scales(buf: M.Buf, surf: Callable, y_top: float, y_bot: float, rows: int, per_row: int,
		size: float, arc := PI, lift := 0.006) -> void:
	for ri in rows:
		var y := lerpf(y_top, y_bot, float(ri) / maxf(rows - 1, 1))
		var r: Vector3 = surf.call(y)
		var off := 0.5 if ri % 2 == 1 else 0.0
		for k in per_row:
			var a := lerpf(-arc, arc, (k + off) / float(per_row)) if arc < PI else TAU * (k + off) / per_row
			var s := sin(a)
			var c := cos(a)
			var pos := Vector3(s * (r.x + lift), y, c * (r.y + lift) + r.z)
			var outn := Vector3(s / maxf(r.x, 0.01), 0, c / maxf(r.y, 0.01)).normalized()
			var tang := Vector3(c, 0, -s)
			var up := outn.cross(tang).normalized()
			if up.y < 0.0:
				up = -up
			# Tilt each tile out at the bottom so rows overlap like shingles.
			up = (up + outn * 0.25).normalized()
			var z := tang.cross(up).normalized()
			if z.dot(outn) < 0.0:
				z = -z
			var old := buf.xf
			buf.xf = old * Transform3D(Basis(tang, up, z), pos)
			var w := size
			M.extrude(buf, PackedVector2Array([Vector2(-w, w * 0.7), Vector2(w, w * 0.7), Vector2(w, -w * 0.2),
				Vector2(w * 0.7, -w * 0.85), Vector2(0, -w * 1.15), Vector2(-w * 0.7, -w * 0.85), Vector2(-w, -w * 0.2)]),
				PackedFloat32Array([0.0025, 0.0025, 0.002, 0.0016, 0.0012, 0.0016, 0.002]),
				Color(0.85, 0.85, 0.85), Color(1.1, 1.1, 1.1), 0.0017)
			buf.xf = old


# --- head -------------------------------------------------------------------------------

static func _head(parts: Dictionary, model: Dictionary, d: Dictionary) -> void:
	var cx := _ctx(parts, "head", model)
	var hd: Vector4 = d.head
	var cy := hd.w
	var base := str(model.get("base", "steel"))
	var trim := str(model.get("trim", "gold"))
	var plate := str(model.get("plate", base))
	var cloth := str(model.get("cloth", "cloth_brown"))
	var glow := str(model.get("glow", ""))
	var helm := str(model.get("helm", "nasal"))
	var rx := hd.x * 1.16 + 0.012
	var ry := hd.y * 1.1 + 0.012
	var rz := hd.z * 1.14 + 0.012
	var eye_y := cy + 0.005
	var front := -rz - 0.004
	match helm:
		"hood", "cowl", "mask", "veil", "beak":
			var key := base if helm == "hood" else cloth
			var rings := dome_rings(cy, rx * 1.05, ry * 1.08, rz * 1.08, 0.55, 8, 0.008)
			# Drape down past the neck onto the shoulders.
			rings.append(Vector4(cy - ry * 0.9, rx * 1.0, rz * 1.0, 0.01))
			rings.append(Vector4(-0.06, rx * 1.35, rz * 1.15, 0.02))
			rings.append(Vector4(-0.13, rx * 1.9, rz * 1.4, 0.02))
			shell(cx.b(key), rings, 22, 0.008, true, -PI * 0.74, PI * 0.74)
			# Peak at the back of the hood.
			M.tube(cx.b(key), M.curve(Vector3(0, cy + ry * 0.9, rz * 0.6), Vector3(0, cy + ry * 1.0, rz * 1.2), Vector3(0, cy + ry * 0.4, rz * 1.6), 6),
				M.radii_taper(7, 0.03, 0.004), 6)
			if helm == "cowl":
				# Obsidian half mask with a glowing visor slit.
				shell(cx.b(base), dome_rings(cy, rx * 0.98, ry * 0.98, rz * 1.0, 0.45, 6), 16, 0.006, false, PI * 0.55, PI * 1.45)
				M.box(cx.b("glow_" + (glow if glow != "" else "shadow")), Vector3(0, eye_y, front - 0.002), Vector3(rx * 1.1, 0.012, 0.01), Color.WHITE)
			elif helm in ["mask", "beak"]:
				# A blank face under the hood: two narrow eyes, one line down it.
				shell(cx.b(plate), dome_rings(cy, rx * 0.97, ry * 1.02, rz * 1.03, 0.95, 9), 20, 0.006, true, PI * 0.6, PI * 1.4)
				for side: float in [-1.0, 1.0]:
					M.box(cx.b("dark" if glow == "" else "glow_" + glow), Vector3(side * rx * 0.36, eye_y + 0.004, front - 0.006), Vector3(rx * 0.34, 0.009, 0.012), Color.WHITE)
				if helm == "mask":
					M.box(cx.b(trim), Vector3(0, cy - ry * 0.2, front - 0.007), Vector3(0.005, ry * 0.95, 0.006), Color.WHITE)
				else:
					# A long leather beak, stitched along the top.
					var beak := M.curve(Vector3(0, cy - ry * 0.12, front + 0.02), Vector3(0, cy - ry * 0.1, front - 0.09), Vector3(0, cy - ry * 0.62, front - 0.19), 8)
					M.tube(cx.b(base), beak, M.radii_taper(beak.size(), 0.036, 0.004), 8)
			elif helm == "veil":
				# Strips of cloth hang from the brow and hide the face.
				for k in 7:
					var a := PI + (k - 3) * 0.24
					var drop := ry * (1.5 + 0.35 * sin(k * 2.3))
					M.box(cx.b(base), Vector3(sin(a) * rx * 1.04, cy + ry * 0.35 - drop * 0.5, cos(a) * rz * 1.06), Vector3(0.024, drop, 0.004), Color.WHITE)
				_band(cx.b(trim), cy + ry * 0.36, rx * 1.05, rz * 1.08, 0.014, 18, 0.006)
			else:
				_band(cx.b(trim), cy - ry * 0.55, rx * 1.03, rz * 1.06, 0.018, 18, 0.008)
		_:
			# Every metal helm starts with a dome down to the brow.
			var dome_key := plate if helm == "nasal" else base
			var down := 0.25
			if helm in ["great", "crown", "horned"]:
				down = 1.2
			var rings := dome_rings(cy, rx, ry, rz, down, 9)
			if helm in ["great", "crown"]:
				# Flat-sided great helm: straight walls to the chin.
				rings = [Vector4(cy + ry * 1.0, 0.0, 0.0, 0.0), Vector4(cy + ry * 0.95, rx * 0.55, rz * 0.55, 0.0),
					Vector4(cy + ry * 0.78, rx * 0.95, rz * 0.95, 0.0), Vector4(cy + ry * 0.5, rx * 1.04, rz * 1.04, 0.0),
					Vector4(cy - ry * 0.5, rx * 1.04, rz * 1.06, -0.004), Vector4(cy - ry * 1.05, rx * 0.98, rz * 1.04, -0.008),
					Vector4(cy - ry * 1.25, rx * 1.08, rz * 1.12, -0.004)]
			shell(cx.b(dome_key), rings, 20, 0.008, helm != "great")
			# Brow band.
			_band(cx.b(trim), cy + ry * 0.12, rx * 1.03, rz * 1.03, 0.02, 20)
			match helm:
				"nasal":
					M.box(cx.b(dome_key), Vector3(0, cy - 0.02, front - 0.01), Vector3(0.022, 0.1, 0.012), Color.WHITE, 0.004, 1)
					# Mail aventail hanging from the brim.
					shell(cx.b(str(model.get("base", "chain"))), [Vector4(cy + ry * 0.0, rx * 1.02, rz * 1.02, 0.0),
						Vector4(cy - ry * 0.6, rx * 1.05, rz * 1.08, 0.01), Vector4(-0.06, rx * 1.4, rz * 1.2, 0.02),
						Vector4(-0.11, rx * 1.85, rz * 1.4, 0.02)], 20, 0.006, true, -PI * 0.72, PI * 0.72)
				"great", "crown":
					# Eye slit and breaths.
					var slit := "dark" if glow == "" or helm == "great" else "glow_" + glow
					M.box(cx.b(slit), Vector3(0, eye_y, front - 0.012), Vector3(rx * 1.4, 0.014, 0.012), Color.WHITE)
					M.box(cx.b(trim), Vector3(0, cy - 0.03, front - 0.012), Vector3(0.016, ry * 1.2, 0.014), Color.WHITE, 0.004, 1)
					for side: float in [-1.0, 1.0]:
						for k in 3:
							M.box(cx.b("dark"), Vector3(side * (0.03 + k * 0.014), cy - 0.06, front - 0.004), Vector3(0.006, 0.02, 0.01), Color.WHITE)
					if helm == "great":
						# Crimson plume over the crest.
						var plume := M.curve(Vector3(0, cy + ry * 0.95, 0.0), Vector3(0, cy + ry * 1.5, rz * 0.6), Vector3(0, cy + ry * 0.7, rz * 1.9), 10)
						M.tube(cx.b(cloth), plume, M.radii_taper(plume.size(), 0.03, 0.012), 7, true, true, Color.WHITE, Vector2(0.55, 1.0))
					else:
						# Crown of rays on the brow.
						for k in 9:
							var a := lerpf(-PI * 0.95, PI * 0.95, k / 8.0) + PI
							var p := Vector3(sin(a) * rx * 1.04, cy + ry * 0.45, cos(a) * rz * 1.04)
							var h := 0.09 if k % 2 == 0 else 0.055
							cx.push(Transform3D(Basis(Vector3.UP, a), p))
							M.blade(cx.b(str(model.get("plate", "gold"))), [Vector4(0.0, 0, 0.017, 0.005), Vector4(h, 0, 0.0005, 0.002)], "diamond")
							cx.pop()
						if glow != "":
							ItemMeshes.gem(cx.b("glow_" + glow), Vector3(0, cy + ry * 0.38, front - 0.012), 0.02, 0.03, 6)
				"winged":
					# Cheek guards and gold wings.
					for side: float in [-1.0, 1.0]:
						cx.push(Transform3D(Basis(Vector3.UP, side * 0.35), Vector3(side * rx * 0.75, cy - ry * 0.35, -rz * 0.55)))
						M.extrude(cx.b(base), PackedVector2Array([Vector2(-0.04, 0.06), Vector2(0.03, 0.06), Vector2(0.03, -0.05), Vector2(-0.02, -0.07)]), 0.006)
						cx.pop()
						cx.push(Transform3D(Basis(Vector3.UP, side * PI * 0.5) * Basis(Vector3.BACK, side * -0.2), Vector3(side * rx * 1.0, cy + ry * 0.2, rz * 0.2)))
						for f in 4:
							var poly := PackedVector2Array([Vector2(-0.02, 0.0), Vector2(0.03, 0.0), Vector2(0.06 + f * 0.012, 0.06 + f * 0.035),
								Vector2(0.02 + f * 0.01, 0.05 + f * 0.03)])
							cx.push(Transform3D(Basis(), Vector3(-f * 0.018, f * 0.006, 0)))
							M.extrude(cx.b(trim), poly, 0.004)
							cx.pop()
						cx.pop()
					if glow != "":
						ItemMeshes.gem(cx.b("glow_" + glow), Vector3(0, cy + ry * 0.12, front - 0.01), 0.016, 0.024, 6)
				"fin":
					var fin := PackedVector2Array([Vector2(-rz * 0.9, 0.0), Vector2(-rz * 0.6, 0.06), Vector2(0.0, 0.11), Vector2(rz * 0.9, 0.13),
						Vector2(rz * 1.4, 0.08), Vector2(rz * 0.9, 0.0)])
					cx.push(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(0, cy + ry * 0.75, 0)))
					M.extrude(cx.b(trim), fin, 0.005)
					cx.pop()
					for side: float in [-1.0, 1.0]:
						cx.push(Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * rx * 0.96, cy - ry * 0.1, 0.0)))
						M.extrude(cx.b(trim), PackedVector2Array([Vector2(-0.04, 0.0), Vector2(0.04, 0.0), Vector2(0.06, 0.07), Vector2(0.0, 0.03)]), 0.004)
						cx.pop()
					if glow != "":
						ItemMeshes.gem(cx.b("glow_" + glow), Vector3(0, cy + ry * 0.12, front - 0.01), 0.015, 0.024, 6)
				"horned":
					# Face guard with a snout ridge, and sweeping horns.
					M.box(cx.b("dark"), Vector3(0, eye_y, front - 0.006), Vector3(rx * 1.3, 0.014, 0.01), Color.WHITE)
					cx.push(Transform3D(Basis(), Vector3(0, 0, front - 0.006)))
					M.blade(cx.b(trim), [Vector4(cy - ry * 1.0, 0, 0.014, 0.01), Vector4(cy - ry * 0.05, 0, 0.012, 0.01), Vector4(cy + ry * 0.7, 0, 0.0005, 0.004)], "diamond")
					cx.pop()
					for side: float in [-1.0, 1.0]:
						var horn := M.curve(Vector3(side * rx * 0.85, cy + ry * 0.45, 0.0), Vector3(side * rx * 2.4, cy + ry * 1.0, rz * 0.6),
							Vector3(side * rx * 1.6, cy + ry * 2.3, rz * 1.4), 10)
						M.tube(cx.b("wyrmbone"), horn, M.radii_taper(horn.size(), 0.03, 0.003, 0.8), 7)
					if glow != "":
						ItemMeshes.gem(cx.b("glow_" + glow), Vector3(0, cy + ry * 0.35, front - 0.012), 0.016, 0.024, 6)
				"antler":
					pass
	if helm == "antler":
		# A bark circlet with antlers and leaves.
		var ring := PackedVector3Array()
		for k in 25:
			var a := TAU * k / 24.0
			ring.append(Vector3(sin(a) * rx * 0.98, cy + ry * 0.25 + 0.01 * sin(a * 5.0), cos(a) * rz * 0.98))
		M.tube(cx.b(base), ring, M.radii_taper(25, 0.016, 0.016), 6, true, false)
		for side: float in [-1.0, 1.0]:
			var root := Vector3(side * rx * 0.8, cy + ry * 0.4, rz * 0.1)
			var main := M.curve(root, root + Vector3(side * 0.12, 0.1, 0.05), root + Vector3(side * 0.1, 0.3, 0.08), 8)
			M.tube(cx.b(base), main, M.radii_taper(main.size(), 0.016, 0.004), 6)
			for k in 3:
				var s0: Vector3 = main[2 + k * 2]
				var tine := M.curve(s0, s0 + Vector3(side * 0.02, 0.05, -0.02), s0 + Vector3(side * 0.06 - side * k * 0.03, 0.11, -0.03), 5)
				M.tube(cx.b(base), tine, M.radii_taper(tine.size(), 0.009, 0.002), 5)
		for k in 7:
			var a := lerpf(-1.6, 1.6, k / 6.0) + PI
			cx.push(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.4), Vector3(sin(a) * rx * 1.0, cy + ry * 0.25, cos(a) * rz * 1.0)))
			M.extrude(cx.b(trim), PackedVector2Array([Vector2(0, 0), Vector2(0.018, 0.025), Vector2(0, 0.06), Vector2(-0.018, 0.025)]), 0.003)
			cx.pop()
		if glow != "":
			ItemMeshes.gem(cx.b("glow_" + glow), Vector3(0, cy + ry * 0.28, -rz - 0.01), 0.018, 0.03, 6)


# --- chest --------------------------------------------------------------------------------

static func _chest(parts: Dictionary, model: Dictionary, d: Dictionary, sex: String) -> void:
	var cx := _ctx(parts, "spine", model)
	var style := str(model.get("style", "plate"))
	var base := str(model.get("base", "steel"))
	var trim := str(model.get("trim", "gold"))
	var cloth := str(model.get("cloth", "cloth_crimson"))
	var glow := str(model.get("glow", ""))
	var plate := str(model.get("plate", base if style != "chain" else "iron"))
	var smooth := style in ["leather", "chain", "bark"]
	var top := 0.455 if sex == "male" else 0.44
	var waist := 0.08
	var grow := 1.08 if style != "plate" else 1.12
	var pad := 0.012 if style != "plate" else 0.02
	# Main body shell.
	var body_key := base
	shell(cx.b(body_key), _torso_shell_rings(d, top, waist, grow, pad, 9), 24, 0.01, smooth)
	# Collar / gorget.
	var tc := torso_at(d, top)
	shell(cx.b(trim if style == "plate" else body_key), [Vector4(top + 0.05, 0.075, 0.07, 0.0), Vector4(top + 0.01, tc.x * 0.75, tc.y * 0.9, tc.z),
		Vector4(top - 0.01, tc.x * grow + pad + 0.004, tc.y * grow + pad + 0.004, tc.z)], 20, 0.008, smooth)
	# Belt.
	var tw := torso_at(d, waist + 0.005)
	var belt_key := "leather_dark" if style != "plate" else trim
	_band(cx.b(belt_key), waist, tw.x * grow + pad + 0.006, tw.y * grow + pad + 0.006, 0.035, 22, tw.z, 0.008)
	# Buckle.
	M.box(cx.b("gold" if style != "leather" else "bronze"), Vector3(0, waist, -(tw.y * grow + pad + 0.016) + tw.z), Vector3(0.04, 0.03, 0.008), Color.WHITE, 0.004)
	# Skirt / fauld below the belt.
	match style:
		"leather", "chain", "scale", "bark":
			var skirt_key := body_key
			var rings := []
			for i in 5:
				var t := i / 4.0
				var y := lerpf(waist - 0.01, waist - (0.3 if style == "chain" else 0.22), t)
				var tr := torso_at(d, maxf(y, -0.05))
				var f := 0.02 + 0.07 * t
				rings.append(Vector4(y, tr.x * grow + pad + f, tr.y * grow + pad + f * 0.7, tr.z))
			if style == "scale":
				shell(cx.b("leather_dark"), rings, 22, 0.008, true)
				_scales(cx.b(base), func(y): return _ring_at(rings, y), rings[0].x - 0.015, rings[4].x + 0.03, 5, 28, 0.021, PI, 0.004)
			else:
				shell(cx.b(skirt_key), rings, 22, 0.008, true)
		"plate":
			# Three stepped lames.
			for i in 3:
				var y := waist - 0.035 - i * 0.045
				var tr := torso_at(d, maxf(y, -0.04))
				var f := 0.018 + i * 0.016
				shell(cx.b(plate), [Vector4(y + 0.022, tr.x * grow + pad + f - 0.008, tr.y * grow + pad + f * 0.7 - 0.008, tr.z),
					Vector4(y - 0.025, tr.x * grow + pad + f + 0.008, tr.y * grow + pad + f * 0.7 + 0.008, tr.z)], 22, 0.007, false)
			# Tabard front and back.
			for side: float in [-1.0, 1.0]:
				var ty := waist - 0.02
				var tr := torso_at(d, ty)
				var z := side * (tr.y * grow + pad + 0.07) + tr.z
				_sheet(cx.b("sheet_" + cloth + "_" + trim), Vector3(0, ty, z), 0.17, 0.38, side)
	# Style details on the torso.
	match style:
		"plate":
			# Central ridge down the breastplate.
			var ridge := PackedVector3Array()
			var rr := PackedFloat32Array()
			for i in 7:
				var y := lerpf(top - 0.03, waist + 0.03, i / 6.0)
				var t2 := torso_at(d, y)
				ridge.append(Vector3(0, y, -(t2.y * grow + pad) + t2.z - 0.002))
				rr.append(0.008)
			M.tube(cx.b(base), ridge, rr, 5, false, true, Color.WHITE, Vector2(1.0, 0.6))
			# Trim edge along the top.
			_band(cx.b(trim), top - 0.012, tc.x * grow + pad + 0.006, tc.y * grow + pad + 0.006, 0.016, 22, tc.z, 0.006)
			if glow != "":
				var ty := top - 0.11
				var t3 := torso_at(d, ty)
				cx.push(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, ty, -(t3.y * grow + pad) + t3.z - 0.006)))
				ItemMeshes.gem(cx.b("glow_" + glow), Vector3.ZERO, 0.024, 0.03, 6)
				cx.pop()
				if base == "obsidian":
					# Glowing seams for the void plate.
					for side: float in [-1.0, 1.0]:
						var seam := PackedVector3Array()
						for i in 9:
							var y := lerpf(top - 0.05, waist + 0.02, i / 8.0)
							var t4 := torso_at(d, y)
							var a := PI + side * lerpf(0.35, 0.9, i / 8.0)
							seam.append(Vector3(sin(a) * (t4.x * grow + pad + 0.001), y, cos(a) * (t4.y * grow + pad + 0.001) + t4.z))
						M.tube(cx.b("glow_" + glow), seam, M.radii_taper(9, 0.004, 0.003), 4, true)
		"chain":
			# Leather straps crossing the chest.
			for side: float in [-1.0, 1.0]:
				var strap := PackedVector3Array()
				for i in 9:
					var t := i / 8.0
					var y := lerpf(top - 0.02, waist + 0.02, t)
					var t5 := torso_at(d, y)
					var a := PI + side * lerpf(-0.9, 0.9, t)
					strap.append(Vector3(sin(a) * (t5.x * grow + pad + 0.004), y, cos(a) * (t5.y * grow + pad + 0.004) + t5.z))
				M.tube(cx.b(trim), strap, M.radii_taper(9, 0.008, 0.008), 4, false, true, Color.WHITE, Vector2(0.4, 1.0))
		"leather":
			# Laced front and a pouch on the belt.
			for i in 5:
				var y := lerpf(top - 0.06, waist + 0.04, i / 4.0)
				var t6 := torso_at(d, y)
				M.box(cx.b(trim), Vector3(0, y, -(t6.y * grow + pad) + t6.z - 0.002), Vector3(0.045, 0.006, 0.006), Color.WHITE)
			M.box(cx.b(trim), Vector3(tw.x * 0.7, waist - 0.05, -(tw.y * 0.6)), Vector3(0.06, 0.07, 0.04), Color.WHITE, 0.01)
		"scale":
			_scales(cx.b(base), func(y): var t7 := torso_at(d, y); return Vector3(t7.x * grow + pad, t7.y * grow + pad, t7.z),
				top - 0.03, waist + 0.04, 10, 30, 0.019, PI, 0.003)
			if glow != "":
				cx.push(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, top - 0.12, -(torso_at(d, top - 0.12).y * grow + pad) - 0.01)))
				ItemMeshes.gem(cx.b("glow_" + glow), Vector3.ZERO, 0.022, 0.03, 6)
				cx.pop()
		"bark":
			# Glowing veins over bark ribs.
			for side: float in [-1.0, 1.0]:
				for k in 3:
					var vein := PackedVector3Array()
					for i in 7:
						var t := i / 6.0
						var y := lerpf(top - 0.05, waist + 0.03, t)
						var t8 := torso_at(d, y)
						var a := PI + side * (0.25 + k * 0.4 + 0.15 * sin(t * 6.0 + k))
						vein.append(Vector3(sin(a) * (t8.x * grow + pad + 0.002), y, cos(a) * (t8.y * grow + pad + 0.002) + t8.z))
					M.tube(cx.b("glow_" + (glow if glow != "" else "life")), vein, M.radii_taper(7, 0.004, 0.002), 4, true)
	# Pauldrons on the shoulders.
	var sh: Vector3 = d.shoulder
	var ua: Array = d.upper_arm
	for side: float in [-1.0, 1.0]:
		var bone := "shoulder_l" if side < 0 else "shoulder_r"
		var pc := _ctx(parts, bone, model)
		var r0: float = ua[1] + 0.03
		match style:
			"leather":
				shell(pc.b(trim), dome_rings(0.01, r0 * 1.15, 0.06, r0 * 1.1, 0.5, 6), 14, 0.008, true)
			"chain":
				shell(pc.b(base), limb_rings(0.04, -0.17, ua[1] + 0.016, ua[1] + 0.008, 3, 0.0, 0.012), 14, 0.006, true)
				shell(pc.b(plate), dome_rings(0.01, r0 * 1.2, 0.065, r0 * 1.15, 0.45, 6), 14, 0.007, false)
			"plate":
				for k in 3:
					var y := 0.02 - k * 0.045
					var s := 1.3 - k * 0.1
					shell(pc.b(base if k == 0 else plate), dome_rings(y, r0 * s, 0.07, r0 * s * 0.95, 0.3 + k * 0.15, 6, 0.0), 16, 0.008, false)
				_band(pc.b(trim), 0.02 - 0.07 * 0.3, r0 * 1.3 * 0.96, r0 * 1.24 * 0.96, 0.012, 16)
				if model.get("helm", "") == "horned" or base == "obsidian":
					M.blade(pc.b(trim), [Vector4(0.05, 0, 0.018, 0.012), Vector4(0.15, side * 0.03, 0.0005, 0.004)], "diamond")
			"scale":
				shell(pc.b("leather_dark"), dome_rings(0.01, r0 * 1.2, 0.07, r0 * 1.15, 0.5, 6), 14, 0.007, true)
				_scales(pc.b(base), func(y): return _dome_at(0.01, r0 * 1.22, 0.07, r0 * 1.17, y), 0.055, -0.02, 4, 16, 0.018, PI, 0.002)
				if base == "scale_red":
					M.blade(pc.b("wyrmbone"), [Vector4(0.04, 0, 0.016, 0.012), Vector4(0.16, side * 0.06, 0.0005, 0.004)], "diamond")
			"bark":
				shell(pc.b(base), dome_rings(0.01, r0 * 1.2, 0.07, r0 * 1.15, 0.5, 6), 12, 0.01, true)
				for k in 4:
					var a := TAU * k / 4.0
					pc.push(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.6), Vector3(sin(a) * r0, 0.04, cos(a) * r0)))
					M.extrude(pc.b(trim), PackedVector2Array([Vector2(0, 0), Vector2(0.025, 0.035), Vector2(0, 0.08), Vector2(-0.025, 0.035)]), 0.003)
					pc.pop()


## A ring list's radius at height y, for laying scales over it.
static func _ring_at(rings: Array, y: float) -> Vector3:
	for i in rings.size() - 1:
		var a: Vector4 = rings[i]
		var b: Vector4 = rings[i + 1]
		if y <= a.x and y >= b.x:
			var t := (y - a.x) / minf(b.x - a.x, -0.00001)
			var r := a.lerp(b, t)
			return Vector3(r.y, r.z, r.w)
	var last: Vector4 = rings[rings.size() - 1]
	return Vector3(last.y, last.z, last.w)


static func _dome_at(cy: float, rx: float, ry: float, rz: float, y: float) -> Vector3:
	var k := clampf((y - cy) / ry, -1.0, 1.0)
	var c := sqrt(1.0 - k * k)
	return Vector3(maxf(rx * c, 0.01), maxf(rz * c, 0.01), 0.0)


## A hanging cloth panel (tabard) centred at top_centre, hanging down.
## side: -1 front (faces -Z), +1 back.
static func _sheet(buf: M.Buf, top_centre: Vector3, half_w: float, length: float, side: float) -> void:
	var cols := 6
	var rows := 6
	for i in rows:
		for j in cols:
			var u0 := float(j) / cols
			var u1 := float(j + 1) / cols
			var v0 := float(i) / rows
			var v1 := float(i + 1) / rows
			var p := func(u: float, v: float) -> Vector3:
				var x := lerpf(-half_w, half_w, u) * (1.0 + 0.15 * v)
				var bulge := 0.02 * sin(u * PI) * side
				return top_centre + Vector3(x, -length * v, bulge + side * 0.03 * v)
			var a: Vector3 = p.call(u0, v0)
			var b: Vector3 = p.call(u1, v0)
			var c: Vector3 = p.call(u1, v1)
			var e: Vector3 = p.call(u0, v1)
			var out := Vector3(0, 0, side)
			buf.tri(a, b, c, out, Color.WHITE, Color.WHITE, Color.WHITE, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
				Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1))
			buf.tri(a, c, e, out, Color.WHITE, Color.WHITE, Color.WHITE, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
				Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1))


# --- hands --------------------------------------------------------------------------------

static func _hands(parts: Dictionary, model: Dictionary, d: Dictionary) -> void:
	var style := str(model.get("style", "plate"))
	var base := str(model.get("base", "steel"))
	var trim := str(model.get("trim", "gold"))
	var plate := str(model.get("plate", base if style != "chain" else "iron"))
	var glow := str(model.get("glow", ""))
	var fa: Array = d.forearm
	var hn: Vector3 = d.hand
	var smooth := style in ["leather", "chain", "bark"]
	for side: float in [-1.0, 1.0]:
		var s := "l" if side < 0 else "r"
		var ec := _ctx(parts, "elbow_" + s, model)
		var hc := _ctx(parts, "hand_" + s, model)
		var flen: float = fa[0]
		var cuff_key := plate if style != "leather" else base
		# Bracer / vambrace with a flared cuff at the wrist.
		shell(ec.b(cuff_key), limb_rings(-0.06, -flen + 0.005, float(fa[1]) + 0.012, float(fa[2]) + 0.014, 4, 0.0, 0.018), 14, 0.007, smooth)
		_band(ec.b(trim), -0.07, float(fa[1]) + 0.016, float(fa[1]) + 0.016, 0.014, 14)
		if style == "scale":
			_scales(ec.b(base), func(y): var r := lerpf(float(fa[1]), float(fa[2]), clampf((-y - 0.06) / (flen - 0.06), 0.0, 1.0)) + 0.014; return Vector3(r, r, 0.0),
				-0.09, -flen + 0.04, 5, 12, 0.014, PI, 0.002)
		if style in ["plate"] and glow != "":
			ec.push(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, -flen * 0.55, -(float(fa[1]) + 0.012))))
			ItemMeshes.gem(ec.b("glow_" + glow), Vector3.ZERO, 0.012, 0.018, 6)
			ec.pop()
		# Hand cover: a mitten shell over the hand.
		var hk := base if style != "chain" else "leather_dark"
		if style == "bark":
			hk = "leather_dark"
		var hy := -hn.y * 0.85
		shell(hc.b(hk), dome_rings(hy, hn.x * 1.25, hn.y * 1.12, hn.z * 1.3, PI * 0.5, 8), 12, 0.006, smooth)
		if style in ["plate", "scale"]:
			# Knuckle plate and finger lames.
			for k in 3:
				_band(hc.b(plate if style == "plate" else trim), hy - hn.y * (0.15 + k * 0.28), hn.x * 1.32, hn.z * 1.38, 0.014, 12)
		if base == "scale_red" or style == "bark":
			# Claws / thorns at the fingertips.
			for k in 3:
				var x := lerpf(-hn.x * 0.6, hn.x * 0.6, k / 2.0)
				hc.push(Transform3D(Basis(Vector3.RIGHT, PI), Vector3(x, hy - hn.y * 0.95, -hn.z * 0.4)))
				M.blade(hc.b("wyrmbone" if base == "scale_red" else "bark"), [Vector4(0.0, 0, 0.006, 0.005), Vector4(0.035, 0, 0.0005, 0.002)], "diamond")
				hc.pop()


# --- legs ---------------------------------------------------------------------------------

static func _legs(parts: Dictionary, model: Dictionary, d: Dictionary) -> void:
	var style := str(model.get("style", "plate"))
	var base := str(model.get("base", "steel"))
	var trim := str(model.get("trim", "gold"))
	var plate := str(model.get("plate", base if style != "chain" else "iron"))
	var glow := str(model.get("glow", ""))
	var th: Array = d.thigh
	var sn: Array = d.shin
	var smooth := style in ["leather", "chain", "bark"]
	for side: float in [-1.0, 1.0]:
		var s := "l" if side < 0 else "r"
		var tc := _ctx(parts, "thigh_" + s, model)
		var kc := _ctx(parts, "knee_" + s, model)
		var tlen: float = th[0]
		var slen: float = sn[0]
		var thigh_key := base if style != "plate" else plate
		if style == "chain":
			thigh_key = "chain"
		elif style in ["leather"]:
			thigh_key = "cloth_brown" if base == "leather" else base
		shell(tc.b(thigh_key), limb_rings(-0.02, -tlen + 0.02, float(th[1]) + 0.014, float(th[2]) + 0.012, 4), 14, 0.007, smooth)
		# Knee cop, facing forward.
		kc.push(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.0, -float(th[2]) * 0.6)))
		var cop_key := base if style != "leather" else trim
		if style == "chain":
			cop_key = plate
		shell(kc.b(cop_key), dome_rings(0.0, float(th[2]) * 0.95, 0.035, float(th[2]) * 0.9, 0.2, 5), 12, 0.006, smooth)
		if style == "plate":
			# Fan on the outside of the knee.
			M.extrude(kc.b(base), PackedVector2Array([Vector2(side * 0.02, 0.02), Vector2(side * 0.07, 0.0), Vector2(side * 0.02, -0.02)]), 0.004)
		if glow != "" and style in ["plate", "scale"]:
			ItemMeshes.gem(kc.b("glow_" + glow), Vector3(0, 0.04, 0), 0.01, 0.016, 6)
		kc.pop()
		# Shin greave.
		var shin_key := base
		if style == "chain":
			shin_key = plate
		elif style == "leather":
			shin_key = "cloth_brown" if base == "leather" else base
		shell(kc.b(shin_key), limb_rings(-0.05, -slen + 0.06, float(sn[1]) + 0.016, float(sn[2]) + 0.014, 4), 14, 0.007, smooth)
		if style == "plate":
			# Shin ridge.
			kc.push(Transform3D(Basis(), Vector3(0, 0, -(float(sn[1]) + 0.016) - 0.001)))
			M.blade(kc.b(base), [Vector4(-0.06, 0, 0.007, 0.006), Vector4(-slen * 0.6, 0, 0.006, 0.006), Vector4(-slen + 0.08, 0, 0.0005, 0.003)], "diamond")
			kc.pop()
			_band(tc.b(trim), -0.04, float(th[1]) + 0.02, float(th[1]) + 0.02, 0.014, 14)
		elif style == "scale":
			_scales(tc.b(base), func(y): var r := lerpf(float(th[1]), float(th[2]), clampf(-y / tlen, 0.0, 1.0)) + 0.016; return Vector3(r, r, 0.0),
				-0.04, -tlen + 0.06, 8, 16, 0.016, PI, 0.002)
		elif style == "leather" or style == "bark":
			# Wraps around the shin.
			for k in 4:
				var y := -0.08 - k * (slen - 0.16) / 3.0
				var r := lerpf(float(sn[1]), float(sn[2]), (-y) / slen) + 0.02
				_band(kc.b(trim if style == "leather" else "leaf"), y, r, r, 0.012, 12)


# --- feet ---------------------------------------------------------------------------------

static func _feet(parts: Dictionary, model: Dictionary, d: Dictionary) -> void:
	var style := str(model.get("style", "plate"))
	var base := str(model.get("base", "steel"))
	var trim := str(model.get("trim", "gold"))
	var plate := str(model.get("plate", base))
	var ft: Vector3 = d.foot
	var sn: Array = d.shin
	var smooth := style in ["leather", "chain", "bark"]
	var boot_key := base
	if style in ["chain", "leather"]:
		boot_key = "leather" if style == "chain" else base
	elif style == "bark":
		boot_key = "bark"
	elif style == "scale":
		boot_key = "leather_dark"
	for side: float in [-1.0, 1.0]:
		var s := "l" if side < 0 else "r"
		var ac := _ctx(parts, "foot_" + s, model)
		# Foot: an ellipsoid shell, flattened under the sole.
		var fc := Vector3(0, -0.032, -0.045)
		var rings := []
		for i in 9:
			var a := lerpf(PI * 0.5, -PI * 0.5, i / 8.0)
			var y := fc.y + sin(a) * ft.y * 1.2
			rings.append(Vector4(maxf(y, fc.y - ft.y * 0.85), cos(a) * ft.x * 1.28 + 0.004, cos(a) * ft.z * 1.12 + 0.006, fc.z))
		ac.push(Transform3D(Basis(), Vector3.ZERO))
		shell(ac.b(boot_key), rings, 14, 0.006, smooth)
		# Sole.
		_band(ac.b("leather_dark"), fc.y - ft.y * 0.86, ft.x * 1.3 + 0.004, ft.z * 1.14 + 0.006, 0.014, 14, fc.z, 0.008)
		ac.pop()
		# Cuff up the lower shin.
		var r := float(sn[2]) + 0.018
		shell(ac.b(boot_key if style != "plate" else plate), limb_rings(0.11, -0.015, r - 0.002, r + 0.004, 3, 0.008 if style in ["leather", "chain"] else 0.0, 0.0), 14, 0.006, smooth)
		_band(ac.b(trim if style != "chain" else "leather_dark"), 0.1, r + 0.004, r + 0.004, 0.014, 14)
		if style == "plate":
			# Lames over the foot and a pointed toe.
			for k in 3:
				var z := fc.z - ft.z * (0.1 + k * 0.3)
				ac.push(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.35), Vector3(0, fc.y + ft.y * 0.6 - k * 0.012, z)))
				shell(ac.b(base), [Vector4(0.012, ft.x * 1.3, ft.y * 1.0, 0.0), Vector4(-0.012, ft.x * 1.34, ft.y * 1.05, 0.0)], 12, 0.006, false, -PI * 0.5 + PI, PI * 0.5 + PI)
				ac.pop()
		elif base == "scale_red" or style == "bark":
			for k in 3:
				var x := lerpf(-ft.x * 0.7, ft.x * 0.7, k / 2.0)
				ac.push(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(x, fc.y - ft.y * 0.4, fc.z - ft.z * 1.05)))
				M.blade(ac.b("wyrmbone" if base == "scale_red" else "bark"), [Vector4(0.0, 0, 0.008, 0.006), Vector4(0.04, 0, 0.0005, 0.002)], "diamond")
				ac.pop()

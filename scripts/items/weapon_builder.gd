class_name WeaponBuilder
extends RefCounted
## Builds a weapon model from its catalog entry. All procedural, no imported
## meshes. Conventions every model follows:
##   - origin = where the main hand grips it
##   - melee: blade / head along +Y, cutting edge or striking face toward +X,
##     flats facing +-Z
##   - bows and crossbows: shoot along -Z, up is +Y
##   - shields: face out along -Z, the arm sits on +Z
##   - child "Tip" (Node3D) at the blade tip / head (trails and hit sweeps)
##   - child "Muzzle" (Node3D) on bows, crossbows, staves and wands where the
##     projectile starts; its -Z is the shot direction
##   - child "OffGrip" on two-handed weapons where the second hand goes
## Metadata on the root: item_id, weapon_type, length (m from grip to tip).

const M = preload("res://scripts/items/item_meshes.gd")


class Ctx:
	var bufs: Dictionary = {}       # material key -> Buf
	var stack: Array[Transform3D] = []
	var xf := Transform3D.IDENTITY
	var model: Dictionary
	var markers: Dictionary = {}    # name -> Transform3D
	## Weapon-space direction the wood grain and brushing run along.
	var grain_axis := Vector3.UP
	## Where etched runes may go: {key, u0, u1, wrap, half_w, cell, side, mirror}.
	var rune_spot: Dictionary = {}
	## Extra shader parameters for one material key on this weapon only.
	var mat_params: Dictionary = {}

	func _init(m: Dictionary) -> void:
		model = m

	func b(key: String) -> ItemMeshes.Buf:
		if not bufs.has(key):
			bufs[key] = ItemMeshes.Buf.new()
		var bb: ItemMeshes.Buf = bufs[key]
		bb.xf = xf
		return bb

	func push(t: Transform3D) -> void:
		stack.append(xf)
		xf = xf * t

	func pop() -> void:
		xf = stack.pop_back()

	func mark(marker_name: String, t: Transform3D) -> void:
		markers[marker_name] = xf * t

	func k(key: String, fallback: String) -> String:
		return str(model.get(key, fallback))

	func f(key: String, fallback: float) -> float:
		return float(model.get(key, fallback))

	func finish(root: Node3D) -> void:
		for key in bufs:
			var bb: ItemMeshes.Buf = bufs[key]
			if bb.is_empty():
				continue
			var mi := MeshInstance3D.new()
			mi.name = "Part_" + key.replace(":", "_")
			mi.mesh = bb.commit()
			var mat := ItemMaterials.weapon_mat(key, grain_axis)
			if mat_params.has(key) and mat is ShaderMaterial:
				mat = mat.duplicate()
				var p: Dictionary = mat_params[key]
				for pk in p:
					(mat as ShaderMaterial).set_shader_parameter(pk, p[pk])
			mi.material_override = mat
			root.add_child(mi)
		for mname in markers:
			var n := Node3D.new()
			n.name = mname
			n.transform = markers[mname]
			root.add_child(n)


static func build(item: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = str(item.get("id", "Weapon")).to_pascal_case()
	var model: Dictionary = item.get("model", {})
	var ctx := Ctx.new(model)
	var type: String = item.get("weapon_type", "longsword")
	var length := 1.0
	match type:
		"dagger", "shortsword", "longsword", "greatsword", "saber", "rapier", "falchion", "greatblade":
			length = _sword(ctx, type)
		"axe", "greataxe":
			length = _axe(ctx, type)
		"hammer", "maul":
			length = _hammer(ctx, type)
		"mace":
			length = _mace(ctx)
		"spear", "halberd":
			length = _polearm(ctx, type)
		"staff":
			length = _staff(ctx)
		"wand":
			length = _wand(ctx)
		"bow":
			length = _bow(ctx)
		"crossbow":
			length = _crossbow(ctx)
		"shield":
			length = _shield(ctx)
		_:
			length = _sword(ctx, "longsword")
	var rarity := str(item.get("rarity", "common"))
	_dress_rarity(ctx, item, rarity)
	_dress_upgrade(ctx, item, rarity)
	ctx.finish(root)
	if rarity == "legendary":
		_add_aura(root, ctx, item)
	root.set_meta("item_id", item.get("id", ""))
	root.set_meta("weapon_type", type)
	root.set_meta("length", length)
	preload("res://scripts/ui/loading/load_pace.gd").mark("weapon model " + type)
	return root


# --- shared parts --------------------------------------------------------------

## A wrapped grip from y0 to y1 with little ridges.
static func _grip(ctx: Ctx, y0: float, y1: float, r: float, key: String, ridges := 7) -> void:
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	var steps := ridges * 2
	for i in steps + 1:
		var t := float(i) / steps
		path.append(Vector3(0, lerpf(y0, y1, t), 0))
		var bulge := 1.0 + 0.08 * (1.0 if i % 2 == 1 else 0.0)
		# Slight waist in the middle of the grip.
		var waist := 1.0 - 0.06 * sin(t * PI)
		radii.append(r * bulge * waist)
	M.tube(ctx.b(key), path, radii, 8, true, true, Color.WHITE, Vector2(1.0, 0.82))


static func _pommel(ctx: Ctx, y: float, key: String, style: String, size := 1.0) -> void:
	var s := size
	match style:
		"wheel":
			ctx.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y - 0.03 * s, 0)))
			M.lathe(ctx.b(key), [Vector2(0.0, -0.012 * s), Vector2(0.03 * s, -0.012 * s), Vector2(0.036 * s, -0.004 * s),
				Vector2(0.036 * s, 0.004 * s), Vector2(0.03 * s, 0.012 * s), Vector2(0.0, 0.012 * s)], 14, false)
			ctx.pop()
		"pear":
			ctx.push(Transform3D(Basis(), Vector3(0, y, 0)))
			M.lathe(ctx.b(key), [Vector2(0.012 * s, 0.0), Vector2(0.024 * s, -0.02 * s), Vector2(0.03 * s, -0.045 * s),
				Vector2(0.02 * s, -0.065 * s), Vector2(0.0, -0.072 * s)], 10, true)
			ctx.pop()
		"disc":
			ctx.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y - 0.025 * s, 0)))
			M.lathe(ctx.b(key), [Vector2(0.0, -0.008 * s), Vector2(0.04 * s, -0.008 * s), Vector2(0.04 * s, 0.008 * s),
				Vector2(0.0, 0.008 * s)], 14, false)
			ctx.pop()
		"spike":
			ctx.push(Transform3D(Basis(), Vector3(0, y, 0)))
			M.lathe(ctx.b(key), [Vector2(0.018 * s, 0.0), Vector2(0.026 * s, -0.015 * s), Vector2(0.0, -0.07 * s)], 6, false)
			ctx.pop()
		_:  # ball
			ctx.push(Transform3D(Basis(), Vector3(0, y - 0.022 * s, 0)))
			M.lathe(ctx.b(key), [Vector2(0.0, -0.026 * s), Vector2(0.018 * s, -0.022 * s), Vector2(0.027 * s, -0.006 * s),
				Vector2(0.024 * s, 0.012 * s), Vector2(0.012 * s, 0.024 * s), Vector2(0.01 * s, 0.03 * s)], 10, true)
			ctx.pop()


## Cross guard across X at height y.
static func _guard(ctx: Ctx, y: float, half: float, key: String, style := "cross", r := 0.012) -> void:
	match style:
		"winged":
			for side: float in [-1.0, 1.0]:
				var pts := M.curve(Vector3(0, y, 0), Vector3(half * 0.8 * side, y - 0.01, 0), Vector3(half * side, y + 0.08, 0), 8)
				M.tube(ctx.b(key), pts, M.radii_taper(pts.size(), r * 1.3, r * 0.4), 6)
				# Feathered plates on the wing.
				for fi in 3:
					var fx := (0.3 + 0.22 * fi) * half * side
					var poly := PackedVector2Array([Vector2(fx - 0.01 * side, y), Vector2(fx + 0.02 * side, y + 0.005),
						Vector2(fx + 0.05 * side, y + 0.05 + fi * 0.012), Vector2(fx + 0.0 * side, y + 0.02)])
					M.extrude(ctx.b(key), poly, 0.005)
			M.box(ctx.b(key), Vector3(0, y, 0), Vector3(0.05, 0.03, 0.03), Color.WHITE, 0.006)
		"claymore":
			for side: float in [-1.0, 1.0]:
				var pts := M.curve(Vector3(0, y, 0), Vector3(half * 0.6 * side, y + 0.0, 0), Vector3(half * side, y + 0.09, 0), 8)
				M.tube(ctx.b(key), pts, M.radii_taper(pts.size(), r * 1.2, r * 0.8), 6)
				# Quatrefoil rings at the ends.
				for q in 4:
					var a := q * PI * 0.5
					var c := Vector3(half * side, y + 0.09, 0) + Vector3(cos(a), sin(a), 0) * 0.016
					var ring := PackedVector3Array()
					for k in 9:
						var t := TAU * k / 8.0
						ring.append(c + Vector3(cos(t), sin(t), 0) * 0.011)
					M.tube(ctx.b(key), ring, M.radii_taper(9, 0.004, 0.004), 5, true, false)
			M.box(ctx.b(key), Vector3(0, y, 0), Vector3(0.06, 0.035, 0.035), Color.WHITE, 0.008)
		"disc":
			ctx.push(Transform3D(Basis(), Vector3(0, y, 0)))
			M.lathe(ctx.b(key), [Vector2(0.0, -0.007), Vector2(half, -0.007), Vector2(half, 0.007), Vector2(0.0, 0.007)], 16, false,
				Color.WHITE, Vector2(1.0, 0.8))
			ctx.pop()
		"tsuba":
			ctx.push(Transform3D(Basis(), Vector3(0, y, 0)))
			M.lathe(ctx.b(key), [Vector2(0.0, -0.006), Vector2(half, -0.006), Vector2(half * 1.05, 0.0), Vector2(half, 0.006),
				Vector2(0.0, 0.006)], 12, false, Color.WHITE, Vector2(1.0, 0.75))
			ctx.pop()
		"swept":
			# Rapier: straight quillons, a knuckle bow and two side rings.
			var q := PackedVector3Array([Vector3(-half, y + 0.02, 0), Vector3(-half * 0.5, y, 0), Vector3(half * 0.5, y, 0), Vector3(half, y - 0.02, 0)])
			M.tube(ctx.b(key), q, M.radii_taper(4, r * 0.6, r * 0.9), 6)
			var bow := M.curve(Vector3(half * 0.5, y, 0), Vector3(0.09, y - 0.12, 0.0), Vector3(0.012, y - 0.2, 0), 10)
			M.tube(ctx.b(key), bow, M.radii_taper(bow.size(), r * 0.7, r * 0.6), 6)
			for side: float in [-1.0, 1.0]:
				var ring := PackedVector3Array()
				for k in 13:
					var t := PI * k / 12.0
					ring.append(Vector3(cos(t) * 0.035, y + sin(t) * 0.045 * 0.5, side * (0.02 + sin(t) * 0.03)))
				M.tube(ctx.b(key), ring, M.radii_taper(13, r * 0.5, r * 0.5), 5, true, false)
			M.box(ctx.b(key), Vector3(0, y, 0), Vector3(0.03, 0.025, 0.026), Color.WHITE, 0.005)
		"parry":
			for side: float in [-1.0, 1.0]:
				var pts := M.curve(Vector3(0, y, 0), Vector3(half * side, y, 0), Vector3(half * 1.05 * side, y + 0.08, 0), 8)
				M.tube(ctx.b(key), pts, M.radii_taper(pts.size(), r, r * 0.6), 6)
			M.box(ctx.b(key), Vector3(0, y, 0), Vector3(0.035, 0.03, 0.03), Color.WHITE, 0.006)
		"knucklebow":
			var q := PackedVector3Array([Vector3(-half, y + 0.015, 0), Vector3(0, y, 0), Vector3(half * 0.6, y, 0)])
			M.tube(ctx.b(key), q, M.radii_taper(3, r * 0.7, r), 6)
			var bow := M.curve(Vector3(half * 0.6, y, 0), Vector3(0.07, y - 0.1, 0), Vector3(0.01, y - 0.17, 0), 10)
			M.tube(ctx.b(key), bow, M.radii_taper(bow.size(), r * 0.8, r * 0.6), 6)
		_:
			# Straight cross with flared, slightly turned tips.
			var path := PackedVector3Array()
			var radii := PackedFloat32Array()
			for i in 9:
				var t := lerpf(-1.0, 1.0, i / 8.0)
				path.append(Vector3(t * half, y + 0.01 * t * t, 0))
				radii.append(r * (0.8 + 0.45 * t * t))
			M.tube(ctx.b(key), path, radii, 8, false, true, Color.WHITE, Vector2(1.0, 1.3))
			M.box(ctx.b(key), Vector3(0, y, 0), Vector3(0.04, 0.03, 0.03), Color.WHITE, 0.006)


static func _gem(ctx: Ctx, pos: Vector3, size: float, glow: String, axis := Vector3.UP) -> void:
	if glow == "":
		return
	var basis := Basis()
	if not axis.is_equal_approx(Vector3.UP):
		basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
	ctx.push(Transform3D(basis, pos))
	M.gem(ctx.b("glow_" + glow), Vector3.ZERO, size, size * 1.6, 6)
	ctx.pop()


## Straight shaft from y0 to y1 with optional bands of trim.
static func _haft(ctx: Ctx, y0: float, y1: float, r: float, key: String, bands: Array = [], band_key := "", wobble := 0.0) -> void:
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	var steps := maxi(4, int((y1 - y0) / 0.08))
	for i in steps + 1:
		var t := float(i) / steps
		var off := Vector3(sin(t * 17.0) * wobble, 0, cos(t * 11.0) * wobble * 0.7)
		path.append(Vector3(0, lerpf(y0, y1, t), 0) + off)
		radii.append(r * (1.0 + (0.12 * sin(t * 23.0) if wobble > 0.0 else 0.0)))
	M.tube(ctx.b(key), path, radii, 8, true, true)
	if band_key != "":
		for by in bands:
			var y: float = by
			M.tube(ctx.b(band_key), PackedVector3Array([Vector3(0, y - 0.014, 0), Vector3(0, y + 0.014, 0)]),
				PackedFloat32Array([r * 1.25, r * 1.25]), 8, false)


# --- swords --------------------------------------------------------------------

static func _sword(ctx: Ctx, type: String) -> float:
	var variant := ctx.k("variant", "")
	var metal := ctx.k("metal", "steel")
	var grip_k := ctx.k("grip", "leather")
	var guard_k := ctx.k("guard", "iron")
	var pommel_k := ctx.k("pommel", guard_k)
	var gem := ctx.k("gem", "")
	var lm := ctx.f("length", 1.0)
	var wm := ctx.f("width", 1.0)
	var curve := ctx.f("curve", 0.0)
	var section := ctx.k("section", "bevel")
	if section == "diamond":
		section = "bevel"

	# Type defaults: blade length, half width, half thickness, grip length, guard half span.
	var d: Array = {
		"dagger": [0.24, 0.02, 0.005, 0.1, 0.045], "shortsword": [0.58, 0.03, 0.006, 0.12, 0.075],
		"longsword": [0.86, 0.031, 0.006, 0.17, 0.1], "greatsword": [1.2, 0.04, 0.008, 0.34, 0.15],
		"saber": [0.8, 0.026, 0.006, 0.14, 0.07], "rapier": [0.98, 0.012, 0.005, 0.14, 0.08],
		"falchion": [0.66, 0.034, 0.006, 0.13, 0.07], "greatblade": [1.15, 0.026, 0.007, 0.3, 0.05],
	}[type]
	var L: float = d[0] * lm
	var W: float = d[1] * wm
	var T: float = d[2]
	var grip_len: float = d[3] * ctx.f("grip_len", 1.0)
	var gh: float = d[4]
	var y_guard := grip_len * 0.5 + 0.012
	var single := type in ["saber", "falchion", "greatblade"] or variant in ["knife", "fang", "scimitar"]
	if single and section in ["diamond", "bevel"]:
		section = "single"
	if type == "rapier" or variant == "rondel":
		section = "diamond" if type == "rapier" else "square"
	# Straight swords get a fuller that runs two thirds of the way up.
	var fuller := section == "fuller" or (section == "bevel" and type in ["shortsword", "longsword", "greatsword"]
		and not variant in ["flame", "tide", "void"])

	# Grip and pommel.
	_grip(ctx, -grip_len * 0.5, grip_len * 0.5, 0.017 if type != "greatsword" else 0.019, grip_k, int(grip_len / 0.025))
	var pstyle := ctx.k("pommel_style", "ball")
	if variant == "rondel":
		pstyle = "disc"
	elif type == "greatblade" or variant in ["knife"]:
		pstyle = "spike" if type != "greatblade" else "ball"
	_pommel(ctx, -grip_len * 0.5, pommel_k, pstyle, 1.25 if type == "greatsword" else 1.0)

	# Guard.
	var gstyle := "cross"
	match variant:
		"winged": gstyle = "winged"
		"claymore": gstyle = "claymore"
		"rondel": gstyle = "disc"
		"parry": gstyle = "parry"
		"knucklebow", "scimitar": gstyle = "knucklebow"
		"knife", "fang", "thorn": gstyle = "tsuba"
	if type == "rapier":
		gstyle = "swept"
	if type == "greatblade":
		gstyle = "tsuba"
	if gstyle == "disc":
		_guard(ctx, y_guard, 0.035, guard_k, "disc")
	elif gstyle == "tsuba":
		_guard(ctx, y_guard, gh * 0.6 if type != "greatblade" else 0.05, guard_k, "tsuba")
	else:
		_guard(ctx, y_guard, gh, guard_k, gstyle, 0.012 if type != "greatsword" else 0.016)

	# Blade rows.
	var y0 := y_guard + 0.01
	var rows := []
	var n := 24 if variant == "flame" or curve > 0.0 else 10
	for i in n + 1:
		var t := float(i) / n
		var y := y0 + t * L
		var w := W
		var cx := -curve * L * t * t
		match type:
			"falchion":
				w = W * (0.85 + 0.6 * t)
				if t > 0.82:
					w *= (1.0 - (t - 0.82) / 0.18)
					cx += W * 0.6 * (t - 0.82) / 0.18
			"saber", "greatblade":
				w = W * (1.0 - 0.15 * t)
				if t > 0.86:
					var k := (t - 0.86) / 0.14
					w *= 1.0 - k
					cx += W * 0.5 * k
			_:
				w = W * (1.0 - 0.18 * t)
				if t > 0.78:
					w *= 1.0 - pow((t - 0.78) / 0.22, 1.3)
		match variant:
			"scimitar":
				w = W * (0.85 + 0.55 * t * t) * (1.0 - pow(maxf(t - 0.84, 0.0) / 0.16, 0.8))
				cx = -curve * L * t * t + (W * 0.6 * maxf(t - 0.84, 0.0) / 0.16)
			"flame":
				w = W * (1.0 + 0.18 * sin(t * 30.0)) * (1.0 - 0.15 * t)
				if t > 0.85:
					w *= 1.0 - (t - 0.85) / 0.15
			"fang":
				w = W * 1.5 * pow(1.0 - t, 0.7)
				cx = -curve * L * t * t
			"tide":
				w = W * (1.25 - 0.2 * t + 0.05 * sin(t * 12.0))
				if t > 0.8:
					w *= 1.0 - (t - 0.8) / 0.2
			"knife":
				w = W * (1.0 - 0.1 * t)
				if t > 0.6:
					var k2 := (t - 0.6) / 0.4
					w *= 1.0 - k2 * k2
					cx -= W * 0.5 * k2 * k2
		if variant == "rondel":
			w = W * 0.55 * (1.0 - t)
		var th := T * (1.0 - 0.45 * t)
		rows.append(Vector4(y, cx, maxf(w, 0.0005), th))
	var blade_key := metal
	if fuller:
		var split := int(round(n * 0.66))
		M.blade(ctx.b(blade_key), rows.slice(0, split + 1), "fuller")
		M.blade(ctx.b(blade_key), rows.slice(split), "bevel")
	else:
		M.blade(ctx.b(blade_key), rows, section)
	# A metal collar where the grip meets the guard.
	ctx.push(Transform3D(Basis(), Vector3(0, grip_len * 0.5 - 0.004, 0)))
	var cr := 0.0195 if type != "greatsword" else 0.0215
	M.lathe(ctx.b(guard_k), [Vector2(cr * 0.92, -0.008), Vector2(cr, -0.004), Vector2(cr, 0.006), Vector2(cr * 0.9, 0.01)], 10, false,
		Color.WHITE, Vector2(1.0, 0.82))
	ctx.pop()
	ctx.rune_spot = {"key": blade_key, "u0": y0 + L * 0.07, "u1": y0 + L * (0.62 if curve <= 0.02 else 0.4),
		"wrap": false, "half_w": W * 0.42, "cell": clampf(W * 1.5, 0.02, 0.05), "side": Vector3.RIGHT}
	var tip_row: Vector4 = rows[rows.size() - 1]
	ctx.mark("Tip", Transform3D(Basis(), Vector3(tip_row.y, tip_row.x, 0)))

	# Ricasso / langet plate on big blades, and extras.
	if type == "greatsword" and variant != "tide":
		ctx.push(Transform3D(Basis(), Vector3(0, y0 + 0.08, 0)))
		M.box(ctx.b(guard_k), Vector3.ZERO, Vector3(W * 1.5, 0.05, T * 3.0), Color.WHITE, 0.004)
		ctx.pop()
		# Parrying lugs.
		for side: float in [-1.0, 1.0]:
			ctx.push(Transform3D(Basis(Vector3.BACK, -side * PI * 0.5), Vector3(side * W * 0.9, y0 + 0.2, 0)))
			M.blade(ctx.b(blade_key), [Vector4(0.0, 0, 0.009, T), Vector4(W * 0.9, 0, 0.0005, T * 0.6)], "diamond", Color.WHITE, Color(0.78, 0.8, 0.84), true)
			ctx.pop()
	match variant:
		"void":
			# Fragments drift off the blade near the tip.
			for fi in 5:
				var fy := y0 + L * (0.55 + 0.09 * fi)
				var fx := (W * 1.9 + 0.012 * fi) * (1.0 if fi % 2 == 0 else -1.0)
				ctx.push(Transform3D(Basis(Vector3.BACK, 0.4 * fi), Vector3(fx, fy, 0)))
				M.blade(ctx.b("glow_shadow"), [Vector4(-0.012, 0, 0.006, 0.003), Vector4(0.0, 0, 0.008, 0.003), Vector4(0.018, 0, 0.0005, 0.002)], "diamond")
				ctx.pop()
		"ember":
			# Glowing seam along the spine.
			var seam := []
			for i in 9:
				var t := float(i) / 8.0
				seam.append(Vector4(y0 + 0.04 + t * L * 0.78, -W * 0.75 * (0.85 + 0.6 * t * 0.8), 0.004, T * 1.2))
			M.blade(ctx.b("glow_dragon"), seam, "square")
		"thorn", "briar":
			for ti in 6:
				var ty := y0 + L * (0.12 + 0.13 * ti)
				var side := -1.0 if variant == "thorn" else (1.0 if ti % 2 == 0 else -1.0)
				var base_x := (-curve * L * pow((ty - y0) / L, 2.0)) + side * W * 0.85
				var thorn_k := "leaf" if variant == "thorn" else "bark"
				M.blade(ctx.b(thorn_k), [Vector4(ty, base_x, 0.006, 0.004), Vector4(ty + 0.03, base_x + side * 0.03, 0.0005, 0.002)], "diamond")
			if variant == "briar":
				var vine := PackedVector3Array()
				for i in 16:
					var t := float(i) / 15.0
					vine.append(Vector3(sin(t * 14.0) * 0.03, y_guard - 0.02 + t * 0.12, cos(t * 14.0) * 0.03))
				M.tube(ctx.b("bark"), vine, M.radii_taper(16, 0.004, 0.002), 5)
		"tide":
			# Curling wave crests along both edges near the guard.
			for side: float in [-1.0, 1.0]:
				var crest := M.curve(Vector3(side * W * 1.2, y0, 0), Vector3(side * W * 2.6, y0 + 0.08, 0), Vector3(side * W * 1.3, y0 + 0.18, 0), 8)
				M.tube(ctx.b("silver"), crest, M.radii_taper(crest.size(), 0.012, 0.003), 6)
		"fang":
			# Ridged root where the tooth meets the hilt.
			ctx.push(Transform3D(Basis(), Vector3(0, y0, 0)))
			M.lathe(ctx.b(guard_k), [Vector2(0.03, -0.01), Vector2(0.045, 0.01), Vector2(0.03, 0.04), Vector2(0.0, 0.045)], 7, false,
				Color.WHITE, Vector2(1.0, 0.6))
			ctx.pop()
	if gem != "":
		var gem_pos := Vector3(0, y_guard, 0.0)
		_gem(ctx, gem_pos + Vector3(0, 0, -0.017), 0.011, gem, Vector3.FORWARD)
		_gem(ctx, gem_pos + Vector3(0, 0, 0.017), 0.011, gem, Vector3.BACK)
		_gem(ctx, Vector3(0, -grip_len * 0.5 - 0.024, 0), 0.012, gem)
	if type in ["greatsword", "greatblade"] or ctx.f("grip_len", 1.0) > 1.2:
		ctx.mark("OffGrip", Transform3D(Basis(), Vector3(0, -grip_len * 0.32, 0)))
	return y0 + L


# --- axes ----------------------------------------------------------------------

static func _axe(ctx: Ctx, type: String) -> float:
	var variant := ctx.k("variant", "bearded")
	var metal := ctx.k("metal", "steel")
	var haft_k := ctx.k("haft", "oak")
	var trim := ctx.k("trim", "iron")
	var great := type == "greataxe"
	var top := 0.62 if not great else 1.15
	var bottom := -0.12 if not great else -0.32
	var r := 0.019 if not great else 0.023
	_haft(ctx, bottom, top + 0.04, r, haft_k, [bottom + 0.03, top - 0.18], trim)
	ctx.rune_spot = {"key": haft_k, "u0": 0.15, "u1": top - 0.22, "wrap": true, "cell": 0.042}
	# Leather grip wrap near the bottom.
	_grip(ctx, -0.08, 0.1, r * 1.08, "leather_dark", 6)
	# Head socket.
	var hy := top - 0.06
	M.box(ctx.b(metal), Vector3(0, hy, 0), Vector3(0.05, 0.1 if not great else 0.14, 0.05), Color.WHITE, 0.008, 1)
	var s := 1.0 if not great else 1.55
	var shapes := []
	match variant:
		"hatchet":
			shapes.append([Vector2(0.02, 0.035), Vector2(0.1, 0.05), Vector2(0.13, 0.065), Vector2(0.13, -0.045), Vector2(0.1, -0.04), Vector2(0.02, -0.03)])
		"bearded":
			shapes.append([Vector2(0.02, 0.035), Vector2(0.09, 0.045), Vector2(0.14, 0.07), Vector2(0.15, -0.02), Vector2(0.12, -0.11), Vector2(0.08, -0.12), Vector2(0.06, -0.05), Vector2(0.02, -0.025)])
		"double":
			shapes.append([Vector2(0.02, 0.03), Vector2(0.08, 0.05), Vector2(0.14, 0.11), Vector2(0.16, 0.0), Vector2(0.14, -0.11), Vector2(0.08, -0.05), Vector2(0.02, -0.03)])
			shapes.append([Vector2(-0.02, 0.03), Vector2(-0.08, 0.05), Vector2(-0.14, 0.11), Vector2(-0.16, 0.0), Vector2(-0.14, -0.11), Vector2(-0.08, -0.05), Vector2(-0.02, -0.03)])
		"crescent":
			var poly := [Vector2(0.02, 0.04), Vector2(0.08, 0.06)]
			for i in 11:
				var a := lerpf(1.2, -1.2, i / 10.0)
				poly.append(Vector2(0.06 + cos(a) * 0.12, sin(a) * 0.17))
			poly.append_array([Vector2(0.08, -0.06), Vector2(0.02, -0.04)])
			shapes.append(poly)
	for sh in shapes:
		var poly := PackedVector2Array()
		var th := PackedFloat32Array()
		var max_x := 0.0
		for p in sh:
			max_x = maxf(max_x, absf(p.x))
		for p in sh:
			var q: Vector2 = p * s
			poly.append(q + Vector2(0, hy))
			var k := clampf((absf(p.x) - 0.02) / (max_x - 0.02), 0.0, 1.0)
			th.append(lerpf(0.016, 0.0025, k) * (1.0 if not great else 1.3))
		M.extrude(ctx.b(metal), poly, th, Color(0.82, 0.84, 0.88), Color.WHITE, 0.006)
	# Back poll or spike.
	if variant in ["hatchet", "bearded"]:
		M.box(ctx.b(metal), Vector3(-0.04 * s, hy, 0), Vector3(0.04 * s, 0.05 * s, 0.04), Color.WHITE, 0.006, 0)
	elif variant == "crescent":
		ctx.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.025, hy, 0)))
		M.blade(ctx.b(metal), [Vector4(0, 0, 0.018, 0.016), Vector4(0.13, 0, 0.001, 0.004)], "square")
		ctx.pop()
	if ctx.k("gem", "") != "":
		_gem(ctx, Vector3(0, hy, -0.03), 0.014, ctx.k("gem", ""), Vector3.FORWARD)
		_gem(ctx, Vector3(0, hy, 0.03), 0.014, ctx.k("gem", ""), Vector3.BACK)
	# Top cap.
	M.lathe(ctx.b(trim), [Vector2(r * 1.2, top + 0.0), Vector2(r * 1.3, top + 0.03), Vector2(0.0, top + 0.05)], 8, false)
	ctx.mark("Tip", Transform3D(Basis(), Vector3(0.15 * s, hy, 0)))
	if great:
		ctx.mark("OffGrip", Transform3D(Basis(), Vector3(0, -0.22, 0)))
	return top


# --- hammers and mauls ------------------------------------------------------------

static func _hammer(ctx: Ctx, type: String) -> float:
	var variant := ctx.k("variant", "war")
	var metal := ctx.k("metal", "steel")
	var haft_k := ctx.k("haft", "oak")
	var trim := ctx.k("trim", "iron")
	var gem := ctx.k("gem", "")
	var maul := type == "maul"
	var top := (0.6 if not maul else 1.05) * ctx.f("haft_len", 1.0)
	var bottom := -0.12 if not maul else -0.36
	var r := 0.018 if not maul else 0.024
	_haft(ctx, bottom, top, r, haft_k, [top - 0.15, bottom + 0.04], trim)
	ctx.rune_spot = {"key": haft_k, "u0": 0.14, "u1": top - 0.18, "wrap": true, "cell": 0.042}
	_grip(ctx, -0.09, 0.1, r * 1.1, "leather_dark", 6)
	M.lathe(ctx.b(trim), [Vector2(r * 1.4, bottom - 0.03), Vector2(r * 1.5, bottom), Vector2(r * 1.1, bottom + 0.02)], 8, false)
	var hy := top - (0.05 if not maul else 0.09)
	var tip_x := 0.1
	match variant:
		"smith":
			M.box(ctx.b(metal), Vector3(0.0, hy, 0), Vector3(0.18, 0.06, 0.06), Color.WHITE, 0.008, 0)
			M.box(ctx.b(metal), Vector3(0.1, hy, 0), Vector3(0.03, 0.075, 0.075), Color.WHITE, 0.006, 0)
			ctx.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.085, hy, 0)))
			M.blade(ctx.b(metal), [Vector4(0.0, 0, 0.03, 0.028), Vector4(0.05, 0, 0.008, 0.028)], "square")
			ctx.pop()
			tip_x = 0.115
		"war", "rune":
			# Crowned square face on +X, curved back spike on -X, top spike.
			M.box(ctx.b(metal), Vector3(0.0, hy, 0), Vector3(0.1, 0.07, 0.07), Color.WHITE, 0.012, 0)
			ctx.push(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.05, hy, 0)))
			M.lathe(ctx.b(metal), [Vector2(0.032, 0.0), Vector2(0.04, 0.02), Vector2(0.042, 0.05), Vector2(0.03, 0.06), Vector2(0.0, 0.062)], 4, false)
			ctx.pop()
			ctx.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, hy, 0)))
			var rr := []
			for i in 7:
				var t := i / 6.0
				rr.append(Vector4(0.05 + t * 0.13, -t * t * 0.05, 0.022 * (1.0 - t) + 0.0005, 0.018 * (1.0 - t) + 0.001))
			M.blade(ctx.b(metal), rr, "square")
			ctx.pop()
			M.blade(ctx.b(metal), [Vector4(hy + 0.035, 0, 0.012, 0.012), Vector4(hy + 0.1, 0, 0.0005, 0.001)], "square")
			if variant == "rune":
				for side: float in [-1.0, 1.0]:
					var rune := PackedVector2Array([Vector2(-0.03, hy - 0.02), Vector2(-0.01, hy + 0.02), Vector2(0.0, hy - 0.005),
						Vector2(0.01, hy + 0.02), Vector2(0.03, hy - 0.02), Vector2(0.0, hy + 0.005)])
					ctx.push(Transform3D(Basis(), Vector3(0, 0, side * 0.036)))
					M.extrude(ctx.b("glow_" + (gem if gem != "" else "relic")), rune, 0.002)
					ctx.pop()
			tip_x = 0.11
		"lucerne":
			M.box(ctx.b(metal), Vector3(0.0, hy, 0), Vector3(0.08, 0.06, 0.06), Color.WHITE, 0.01, 0)
			for pz: float in [-0.022, 0.0, 0.022]:
				for py: float in [-0.018, 0.018]:
					if pz == 0.0 and py < 0.0:
						continue
					ctx.push(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.04, hy + py * (1.0 if pz != 0.0 else 0.0), pz)))
					M.lathe(ctx.b(metal), [Vector2(0.012, 0.0), Vector2(0.0, 0.04)], 4, false)
					ctx.pop()
			ctx.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.04, hy, 0)))
			M.blade(ctx.b(metal), [Vector4(0, 0, 0.02, 0.012), Vector4(0.12, -0.04, 0.0008, 0.003)], "diamond")
			ctx.pop()
			M.blade(ctx.b(metal), [Vector4(hy + 0.03, 0, 0.018, 0.008), Vector4(hy + 0.2, 0, 0.0005, 0.002)], "diamond")
			tip_x = 0.08
		"gavel":
			ctx.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, hy, 0)))
			M.lathe(ctx.b(metal), [Vector2(0.0, -0.11), Vector2(0.05, -0.11), Vector2(0.055, -0.1), Vector2(0.048, -0.06),
				Vector2(0.048, 0.06), Vector2(0.055, 0.1), Vector2(0.05, 0.11), Vector2(0.0, 0.11)], 8, false)
			for by: float in [-0.085, 0.085]:
				M.lathe(ctx.b(trim), [Vector2(0.0565, by - 0.008), Vector2(0.0565, by + 0.008)], 8, false)
			ctx.pop()
			tip_x = 0.11
		"stone":
			# A rough Wall stone, lashed on.
			var pts := PackedVector2Array([Vector2(-0.11, -0.06), Vector2(0.0, -0.08), Vector2(0.12, -0.05), Vector2(0.14, 0.04),
				Vector2(0.05, 0.08), Vector2(-0.07, 0.07), Vector2(-0.13, 0.02)])
			ctx.push(Transform3D(Basis(), Vector3(0, hy, 0)))
			M.extrude(ctx.b("stone"), pts, PackedFloat32Array([0.06, 0.075, 0.055, 0.065, 0.07, 0.06, 0.05]))
			for lx: float in [-0.03, 0.03]:
				M.box(ctx.b(trim), Vector3(lx, 0, 0), Vector3(0.018, 0.17, 0.16), Color.WHITE)
			ctx.pop()
			tip_x = 0.14
		"block":
			M.box(ctx.b(metal), Vector3(0, hy, 0), Vector3(0.28, 0.13, 0.13), Color.WHITE, 0.02, 0)
			for bx: float in [-0.1, 0.1]:
				M.box(ctx.b(trim), Vector3(bx, hy, 0), Vector3(0.025, 0.145, 0.145), Color.WHITE, 0.01, 0)
			tip_x = 0.14
		"glacier":
			M.box(ctx.b(trim), Vector3(0, hy, 0), Vector3(0.06, 0.08, 0.08), Color.WHITE, 0.01, 0)
			var rng := RandomNumberGenerator.new()
			rng.seed = 7
			for i in 9:
				var dir := Vector3(1.0 if i % 2 == 0 else -1.0, rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)).normalized()
				var len := rng.randf_range(0.1, 0.17)
				ctx.push(Transform3D(Basis(Quaternion(Vector3.UP, dir)), Vector3(0, hy, 0) + dir * 0.02))
				M.lathe(ctx.b(metal), [Vector2(0.0, 0.0), Vector2(0.035, 0.03), Vector2(0.03, len * 0.7), Vector2(0.0, len)], 5, false)
				ctx.pop()
			_gem(ctx, Vector3(0, hy, -0.045), 0.02, gem if gem != "" else "frost", Vector3.FORWARD)
			tip_x = 0.16
		"storm":
			ctx.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, hy, 0)))
			M.lathe(ctx.b(metal), [Vector2(0.0, -0.15), Vector2(0.07, -0.15), Vector2(0.085, -0.12), Vector2(0.075, -0.03),
				Vector2(0.075, 0.03), Vector2(0.085, 0.12), Vector2(0.07, 0.15), Vector2(0.0, 0.15)], 8, false)
			for by: float in [-0.13, -0.04, 0.04, 0.13]:
				M.lathe(ctx.b(trim), [Vector2(0.088, by - 0.01), Vector2(0.088, by + 0.01)], 8, false)
			ctx.pop()
			for side: float in [-1.0, 1.0]:
				_gem(ctx, Vector3(0, hy, side * 0.078), 0.028, gem if gem != "" else "storm", Vector3(0, 0, side))
			# Bolt-shaped fins.
			for side: float in [-1.0, 1.0]:
				var bolt := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.03, 0.05), Vector2(0.015, 0.05), Vector2(0.04, 0.11),
					Vector2(-0.005, 0.045), Vector2(0.012, 0.045), Vector2(-0.01, 0.0)])
				ctx.push(Transform3D(Basis(Vector3.BACK, side * 0.3), Vector3(side * 0.05, hy + 0.07, 0)))
				M.extrude(ctx.b(trim), bolt, 0.006)
				ctx.pop()
			tip_x = 0.15
		"anvil":
			var prof := PackedVector2Array([Vector2(-0.22, 0.06), Vector2(-0.1, 0.07), Vector2(0.17, 0.07), Vector2(0.2, 0.04),
				Vector2(0.12, 0.0), Vector2(0.08, -0.04), Vector2(0.1, -0.08), Vector2(-0.1, -0.08), Vector2(-0.08, -0.04),
				Vector2(-0.12, 0.02)])
			ctx.push(Transform3D(Basis(), Vector3(0, hy, 0)))
			M.extrude(ctx.b(metal), prof, 0.065)
			ctx.pop()
			M.box(ctx.b(trim), Vector3(0.0, hy + 0.072, 0), Vector3(0.3, 0.01, 0.135), Color.WHITE)
			_gem(ctx, Vector3(0, hy - 0.01, -0.068), 0.022, gem if gem != "" else "metal", Vector3.FORWARD)
			_gem(ctx, Vector3(0, hy - 0.01, 0.068), 0.022, gem if gem != "" else "metal", Vector3.BACK)
			tip_x = 0.2
		_:
			M.box(ctx.b(metal), Vector3(0, hy, 0), Vector3(0.2, 0.08, 0.08), Color.WHITE, 0.012, 0)
	if gem != "" and variant in ["gavel", "rune"]:
		_gem(ctx, Vector3(0, hy, -0.05), 0.016, gem, Vector3.FORWARD)
		_gem(ctx, Vector3(0, hy, 0.05), 0.016, gem, Vector3.BACK)
	ctx.mark("Tip", Transform3D(Basis(), Vector3(tip_x, hy, 0)))
	if maul:
		ctx.mark("OffGrip", Transform3D(Basis(), Vector3(0, -0.26, 0)))
	return top


# --- maces -------------------------------------------------------------------------

static func _mace(ctx: Ctx) -> float:
	var variant := ctx.k("variant", "flanged")
	var metal := ctx.k("metal", "steel")
	var haft_k := ctx.k("haft", "oak")
	var trim := ctx.k("trim", "iron")
	var gem := ctx.k("gem", "")
	var top := 0.56
	var hy := top - 0.04
	if variant == "cudgel":
		var prof := []
		for i in 13:
			var t := i / 12.0
			var y := lerpf(-0.12, 0.62, t)
			var rr := lerpf(0.02, 0.055, pow(t, 1.6)) * (1.0 + 0.18 * sin(t * 37.0))
			prof.append(Vector2(rr, y))
		prof.append(Vector2(0.0, 0.66))
		M.lathe(ctx.b(haft_k), prof, 9, true)
		for kn in 5:
			var ky := 0.25 + kn * 0.08
			var a := kn * 2.3
			ctx.push(Transform3D(Basis(), Vector3(cos(a) * 0.04, ky, sin(a) * 0.04)))
			M.lathe(ctx.b("darkwood"), [Vector2(0.0, -0.015), Vector2(0.016, 0.0), Vector2(0.0, 0.015)], 6, false)
			ctx.pop()
		ctx.mark("Tip", Transform3D(Basis(), Vector3(0.05, 0.55, 0)))
		return 0.66
	_haft(ctx, -0.12, top - 0.02, 0.017, haft_k, [-0.1, top - 0.12], trim)
	ctx.rune_spot = {"key": haft_k, "u0": 0.13, "u1": top - 0.14, "wrap": true, "cell": 0.04}
	_grip(ctx, -0.09, 0.1, 0.019, "leather_dark", 6)
	_pommel(ctx, -0.12, trim, "ball", 0.9)
	match variant:
		"flanged":
			ctx.push(Transform3D(Basis(), Vector3(0, hy, 0)))
			M.lathe(ctx.b(metal), [Vector2(0.02, -0.07), Vector2(0.03, -0.05), Vector2(0.03, 0.05), Vector2(0.018, 0.08), Vector2(0.0, 0.1)], 8, false)
			for i in 7:
				var a := TAU * i / 7.0
				ctx.push(Transform3D(Basis(Vector3.UP, a), Vector3.ZERO))
				var fl := PackedVector2Array([Vector2(0.02, -0.06), Vector2(0.06, -0.03), Vector2(0.075, 0.02), Vector2(0.06, 0.06), Vector2(0.02, 0.08)])
				# Flange plane: radial (X) by vertical (Y), thin in Z.
				M.extrude(ctx.b(metal), fl, PackedFloat32Array([0.007, 0.004, 0.003, 0.004, 0.007]), Color(0.85, 0.87, 0.9), Color.WHITE, 0.0045)
				ctx.pop()
			ctx.pop()
		"star":
			ctx.push(Transform3D(Basis(), Vector3(0, hy + 0.02, 0)))
			var prof := []
			for i in 9:
				var a := lerpf(-PI * 0.5, PI * 0.5, i / 8.0)
				prof.append(Vector2(cos(a) * 0.065, sin(a) * 0.065))
			M.lathe(ctx.b(metal), prof, 12, true)
			var dirs: Array[Vector3] = []
			var golden := PI * (3.0 - sqrt(5.0))
			for i in 14:
				var yy := 1.0 - (i / 13.0) * 2.0
				var rad := sqrt(maxf(0.0, 1.0 - yy * yy))
				dirs.append(Vector3(cos(golden * i) * rad, yy, sin(golden * i) * rad))
			for d in dirs:
				if d.y < -0.85:
					continue
				ctx.push(Transform3D(Basis(Quaternion(Vector3.UP, d)), d * 0.055))
				M.lathe(ctx.b(trim if variant != "star" or metal != "obsidian" else "obsidian"), [Vector2(0.016, 0.0), Vector2(0.0, 0.055)], 4, false)
				ctx.pop()
			if gem != "":
				M.lathe(ctx.b("glow_" + gem), [Vector2(0.0, -0.067), Vector2(0.03, -0.06), Vector2(0.0, -0.05)], 6, false)
			ctx.pop()
		"bloom":
			ctx.push(Transform3D(Basis(), Vector3(0, hy, 0)))
			M.lathe(ctx.b("stone"), [Vector2(0.015, -0.06), Vector2(0.05, -0.02), Vector2(0.06, 0.04), Vector2(0.03, 0.1), Vector2(0.0, 0.12)], 10, true)
			for i in 6:
				var a := TAU * i / 6.0
				ctx.push(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.BACK, -0.5), Vector3(cos(a) * 0.0, -0.03, 0)))
				var petal := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.05, 0.03), Vector2(0.07, 0.09), Vector2(0.03, 0.12), Vector2(0.0, 0.05)])
				ctx.push(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.035, 0, 0)))
				M.extrude(ctx.b("leaf"), petal, 0.004)
				ctx.pop()
				ctx.pop()
			_gem(ctx, Vector3(0, 0.12, 0), 0.02, gem if gem != "" else "life")
			ctx.pop()
			var vine := PackedVector3Array()
			for i in 24:
				var t := i / 23.0
				vine.append(Vector3(cos(t * 20.0) * 0.022, lerpf(0.12, hy - 0.04, t), sin(t * 20.0) * 0.022))
			M.tube(ctx.b("leaf"), vine, M.radii_taper(24, 0.005, 0.004), 5)
	ctx.mark("Tip", Transform3D(Basis(), Vector3(0.07, hy, 0)))
	return top + 0.06


# --- polearms ------------------------------------------------------------------------

static func _polearm(ctx: Ctx, type: String) -> float:
	var variant := ctx.k("variant", "")
	var metal := ctx.k("metal", "steel")
	var haft_k := ctx.k("haft", "ash")
	var trim := ctx.k("trim", "iron")
	var gem := ctx.k("gem", "")
	var top := 1.35 if type == "spear" else 1.45
	var bottom := -0.55
	_haft(ctx, bottom, top, 0.02, haft_k, [bottom + 0.03, top - 0.03, 0.42], trim)
	ctx.rune_spot = {"key": haft_k, "u0": 0.5, "u1": top - 0.08, "wrap": true, "cell": 0.045}
	_grip(ctx, -0.1, 0.12, 0.022, "leather_dark", 6)
	M.lathe(ctx.b(trim), [Vector2(0.0, bottom - 0.08), Vector2(0.022, bottom - 0.02), Vector2(0.024, bottom + 0.01)], 8, false)
	# Socket.
	M.lathe(ctx.b(metal), [Vector2(0.022, top - 0.05), Vector2(0.025, top), Vector2(0.018, top + 0.06)], 8, false)
	var tip := top + 0.3
	match variant:
		"trident":
			M.box(ctx.b(metal), Vector3(0, top + 0.07, 0), Vector3(0.18, 0.025, 0.025), Color.WHITE, 0.006, 0)
			for tx: float in [-0.08, 0.0, 0.08]:
				var tine_len := 0.26 if tx == 0.0 else 0.2
				var tine := M.curve(Vector3(tx, top + 0.07, 0), Vector3(tx * 1.2, top + 0.15, 0), Vector3(tx * 0.9, top + 0.07 + tine_len, 0), 6)
				M.tube(ctx.b(metal), tine, M.radii_taper(tine.size(), 0.011, 0.004), 6)
				M.blade(ctx.b(metal), [Vector4(top + 0.07 + tine_len - 0.005, tx * 0.9, 0.016, 0.006), Vector4(top + 0.07 + tine_len + 0.06, tx * 0.9, 0.0005, 0.002)], "diamond")
			if gem != "":
				_gem(ctx, Vector3(0, top + 0.07, -0.02), 0.018, gem, Vector3.FORWARD)
			tip = top + 0.39
		"wyrm":
			# Jaw-shaped socket with a barbed blade.
			for side: float in [-1.0, 1.0]:
				var jaw := M.curve(Vector3(0, top, 0), Vector3(side * 0.07, top + 0.05, 0), Vector3(side * 0.03, top + 0.14, 0), 6)
				M.tube(ctx.b("wyrmbone"), jaw, M.radii_taper(jaw.size(), 0.014, 0.003), 6)
			var rows := []
			for i in 11:
				var t := i / 10.0
				var w := 0.04 * (1.0 - t) + 0.012 * sin(t * 9.0) * (1.0 - t)
				rows.append(Vector4(top + 0.06 + t * 0.4, 0, maxf(w, 0.0005), 0.008 * (1.0 - 0.5 * t)))
			M.blade(ctx.b(metal), rows, "diamond")
			if gem != "":
				_gem(ctx, Vector3(0, top + 0.08, 0), 0.02, gem)
			tip = top + 0.46
		"glaive":
			var rows := []
			for i in 15:
				var t := i / 14.0
				var w := 0.055 * (0.75 + 0.5 * sin(t * PI * 0.9)) * (1.0 - pow(t, 4.0))
				rows.append(Vector4(top + 0.05 + t * 0.55, 0.06 * t * t + 0.02, maxf(w, 0.0005), 0.007))
			M.blade(ctx.b(metal), rows, "single")
			M.blade(ctx.b(metal), [Vector4(top + 0.14, -0.03, 0.012, 0.006), Vector4(top + 0.2, -0.08, 0.0005, 0.003)], "diamond")
			if gem != "":
				_gem(ctx, Vector3(0, top + 0.06, -0.012), 0.014, gem, Vector3.FORWARD)
			tip = top + 0.6
		_:
			if type == "halberd":
				# Axe blade on +X, hook on -X, spike on top.
				var ax := PackedVector2Array([Vector2(0.02, top + 0.02), Vector2(0.08, top + 0.05), Vector2(0.17, top + 0.14),
					Vector2(0.2, top + 0.02), Vector2(0.17, top - 0.12), Vector2(0.08, top - 0.06), Vector2(0.02, top - 0.04)])
				M.extrude(ctx.b(metal), ax, PackedFloat32Array([0.012, 0.009, 0.003, 0.0025, 0.003, 0.009, 0.012]), Color(0.82, 0.84, 0.88), Color.WHITE, 0.005)
				var hook := PackedVector2Array([Vector2(-0.02, top + 0.03), Vector2(-0.11, top + 0.08), Vector2(-0.13, top + 0.14),
					Vector2(-0.09, top + 0.06), Vector2(-0.02, top - 0.02)])
				M.extrude(ctx.b(metal), hook, 0.008)
				M.blade(ctx.b(metal), [Vector4(top + 0.06, 0, 0.022, 0.009), Vector4(top + 0.2, 0, 0.018, 0.008), Vector4(top + 0.36, 0, 0.0005, 0.002)], "diamond")
				tip = top + 0.36
			else:
				var rows := []
				for i in 11:
					var t := i / 10.0
					var w := 0.038 * sin(clampf(t * 1.15, 0.0, 1.0) * PI * 0.92 + 0.25) * (1.0 - t * 0.1)
					rows.append(Vector4(top + 0.05 + t * 0.27, 0, maxf(w, 0.0005), 0.008 * (1.0 - 0.4 * t)))
				var last_row: Vector4 = rows[rows.size() - 1]
				last_row.z = 0.0005
				rows[rows.size() - 1] = last_row
				M.blade(ctx.b(metal), rows, "lens")
				if variant == "boar":
					M.box(ctx.b(trim), Vector3(0, top + 0.03, 0), Vector3(0.14, 0.018, 0.018), Color.WHITE, 0.005, 0)
				tip = top + 0.32
	ctx.mark("Tip", Transform3D(Basis(), Vector3(0, tip, 0)))
	ctx.mark("OffGrip", Transform3D(Basis(), Vector3(0, 0.5, 0)))
	return tip


# --- staves ---------------------------------------------------------------------------

static func _staff(ctx: Ctx) -> float:
	var variant := ctx.k("variant", "plain")
	var haft_k := ctx.k("haft", "oak")
	var trim := ctx.k("trim", "bronze")
	var gem := ctx.k("gem", "relic")
	var top := 1.0
	var bottom := -0.75
	var wobble := 0.012 if variant in ["gnarled", "curl"] else 0.0
	if haft_k in ["silver", "obsidian"]:
		# Metal staves: a slim rod with knots of trim.
		var prof := []
		for i in 21:
			var t := i / 20.0
			var y := lerpf(bottom, top, t)
			prof.append(Vector2(0.016 + 0.006 * pow(sin(t * PI * 6.0), 8.0), y))
		M.lathe(ctx.b(haft_k), prof, 8, true)
	else:
		_haft(ctx, bottom, top, 0.02, haft_k, [], "", wobble)
	M.lathe(ctx.b(trim), [Vector2(0.0, bottom - 0.06), Vector2(0.024, bottom - 0.01), Vector2(0.024, bottom + 0.03)], 8, false)
	for by: float in [0.25, top - 0.04]:
		M.lathe(ctx.b(trim), [Vector2(0.024, by - 0.02), Vector2(0.027, by), Vector2(0.024, by + 0.02)], 8, false)
	_grip(ctx, -0.1, 0.14, 0.022, "leather_dark", 7)
	ctx.rune_spot = {"key": haft_k, "u0": 0.3, "u1": top - 0.08, "wrap": true, "cell": 0.045}
	var head := Vector3(0, top + 0.14, 0)
	var orb := 0.045
	match variant:
		"plain":
			for i in 3:
				var a := TAU * i / 3.0
				var prong := M.curve(Vector3(0, top, 0), Vector3(cos(a) * 0.06, top + 0.08, sin(a) * 0.06), Vector3(cos(a) * 0.025, top + 0.2, sin(a) * 0.025), 6)
				M.tube(ctx.b(trim), prong, M.radii_taper(prong.size(), 0.009, 0.003), 5)
			_gem(ctx, head, 0.035, gem)
		"gnarled":
			for i in 4:
				var a := TAU * i / 4.0 + 0.4
				var br := PackedVector3Array()
				for k in 9:
					var t := k / 8.0
					var rr := sin(t * PI) * 0.06 + 0.01
					br.append(Vector3(cos(a + t * 1.2) * rr, top - 0.05 + t * 0.28, sin(a + t * 1.2) * rr))
				M.tube(ctx.b(haft_k), br, M.radii_taper(9, 0.014, 0.004), 6)
			for i in 5:
				var a := TAU * i / 5.0
				ctx.push(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.BACK, -0.9), Vector3(cos(a) * 0.03, top + 0.03, sin(a) * 0.03)))
				M.extrude(ctx.b(trim if trim == "leaf" else "leaf"), PackedVector2Array([Vector2(0, 0), Vector2(0.02, 0.03), Vector2(0.0, 0.07), Vector2(-0.02, 0.03)]), 0.003)
				ctx.pop()
			_gem(ctx, head, 0.04, gem)
		"facets":
			M.lathe(ctx.b(trim), [Vector2(0.02, top), Vector2(0.05, top + 0.05), Vector2(0.0, top + 0.07)], 6, false)
			_gem(ctx, head + Vector3(0, 0.04, 0), 0.04, gem)
			for i in 5:
				var a := TAU * i / 5.0
				ctx.push(Transform3D(Basis(Vector3.UP, a + 0.3), head + Vector3(cos(a) * 0.1, 0.04 + 0.03 * sin(a * 2.0), sin(a) * 0.1)))
				M.gem(ctx.b("silver"), Vector3.ZERO, 0.018, 0.05, 4)
				ctx.pop()
			orb = 0.04
			head += Vector3(0, 0.04, 0)
		"curl":
			var curl := PackedVector3Array()
			for i in 25:
				var t := i / 24.0
				var a := t * 4.5
				var rr := 0.11 * (1.0 - 0.6 * t)
				curl.append(Vector3(sin(a) * rr, top + 0.1 + (1.0 - cos(a)) * rr * 0.9 - 0.02, 0))
			M.tube(ctx.b(haft_k), curl, M.radii_taper(25, 0.02, 0.008), 7)
			head = Vector3(0.0, top + 0.17, 0)
			_gem(ctx, head, 0.03, gem)
			M.tube(ctx.b(trim), M.curve(Vector3(-0.02, top + 0.02, 0), Vector3(-0.05, top + 0.06, 0.02), Vector3(-0.03, top + 0.1, 0.03), 5), M.radii_taper(6, 0.008, 0.003), 5)
		"claws":
			for i in 4:
				var a := TAU * i / 4.0
				var claw := PackedVector3Array()
				for k in 9:
					var t := k / 8.0
					var rr := sin(t * PI * 0.85) * 0.075 + 0.015
					claw.append(Vector3(cos(a) * rr, top + t * 0.26, sin(a) * rr))
				M.tube(ctx.b(trim), claw, M.radii_taper(9, 0.012, 0.002), 5)
			ctx.push(Transform3D(Basis(), head))
			M.lathe(ctx.b("glow_" + gem), _sphere_profile(0.045), 12, true)
			ctx.pop()
		"horns":
			ctx.push(Transform3D(Basis(), Vector3(0, top + 0.08, 0)))
			M.lathe(ctx.b("bone"), [Vector2(0.0, -0.06), Vector2(0.04, -0.04), Vector2(0.055, 0.01), Vector2(0.05, 0.05), Vector2(0.0, 0.07)], 8, true, Color.WHITE, Vector2(0.8, 1.3))
			for side: float in [-1.0, 1.0]:
				var horn := M.curve(Vector3(side * 0.035, 0.04, 0.02), Vector3(side * 0.15, 0.12, 0.08), Vector3(side * 0.08, 0.24, 0.1), 8)
				M.tube(ctx.b("bone"), horn, M.radii_taper(horn.size(), 0.016, 0.002), 6)
				_gem(ctx, Vector3(side * 0.022, 0.015, -0.06), 0.011, gem, Vector3.FORWARD)
			ctx.pop()
			head = Vector3(0, top + 0.25, 0)
			_gem(ctx, head, 0.03, gem)
		"halo":
			var ring := PackedVector3Array()
			for i in 25:
				var a := TAU * i / 24.0
				ring.append(head + Vector3(cos(a) * 0.1, sin(a) * 0.1, 0))
			M.tube(ctx.b(trim), ring, M.radii_taper(25, 0.008, 0.008), 6, true, false)
			for i in 8:
				var a := TAU * i / 8.0
				ctx.push(Transform3D(Basis(Vector3.BACK, a - PI * 0.5), head + Vector3(cos(a), sin(a), 0) * 0.1))
				M.blade(ctx.b(trim), [Vector4(0.0, 0, 0.01, 0.004), Vector4(0.05 if i % 2 == 0 else 0.03, 0, 0.0005, 0.002)], "diamond")
				ctx.pop()
			M.tube(ctx.b(trim), PackedVector3Array([Vector3(0, top, 0), head + Vector3(0, -0.1, 0)]), PackedFloat32Array([0.015, 0.008]), 6)
			ctx.push(Transform3D(Basis(), head))
			M.lathe(ctx.b("glow_" + gem), _sphere_profile(0.04), 12, true, Color.WHITE, Vector2(1.0, 0.45))
			M.lathe(ctx.b("dark"), _sphere_profile(0.016), 8, true, Color.WHITE, Vector2(1.0, 1.0))
			ctx.pop()
			orb = 0.06
	ctx.mark("Tip", Transform3D(Basis(), head))
	ctx.mark("Muzzle", Transform3D(Basis(), head + Vector3(0, orb, 0)))
	ctx.mark("OffGrip", Transform3D(Basis(), Vector3(0, 0.38, 0)))
	return head.y


static func _sphere_profile(r: float, steps := 8) -> Array:
	var out := []
	for i in steps + 1:
		var a := lerpf(-PI * 0.5, PI * 0.5, float(i) / steps)
		out.append(Vector2(cos(a) * r, sin(a) * r))
	return out


# --- wands --------------------------------------------------------------------------------

static func _wand(ctx: Ctx) -> float:
	var variant := ctx.k("variant", "plain")
	var haft_k := ctx.k("haft", "ash")
	var trim := ctx.k("trim", "bronze")
	var gem := ctx.k("gem", "relic")
	var y0 := -0.08
	var y1 := 0.3
	match variant:
		"bone":
			var prof := []
			for i in 13:
				var t := i / 12.0
				prof.append(Vector2(lerpf(0.014, 0.007, t) * (1.0 + 0.35 * pow(absf(sin(t * PI * 3.0)), 6.0)), lerpf(y0, y1, t)))
			M.lathe(ctx.b(haft_k), prof, 8, true)
		"spiral":
			M.tube(ctx.b(haft_k), PackedVector3Array([Vector3(0, y0, 0), Vector3(0, y1 - 0.06, 0)]), PackedFloat32Array([0.012, 0.008]), 8)
			var sp := PackedVector3Array()
			for i in 33:
				var t := i / 32.0
				sp.append(Vector3(cos(t * 24.0) * 0.012, lerpf(0.05, y1, t), sin(t * 24.0) * 0.012))
			M.tube(ctx.b(trim), sp, M.radii_taper(33, 0.004, 0.003), 5)
		"coral":
			M.tube(ctx.b(haft_k), M.curve(Vector3(0, y0, 0), Vector3(0.01, 0.1, 0), Vector3(0, y1, 0), 8), M.radii_taper(9, 0.013, 0.007), 7)
			for i in 3:
				var a := TAU * i / 3.0
				var by := 0.1 + i * 0.06
				var br := M.curve(Vector3(0, by, 0), Vector3(cos(a) * 0.03, by + 0.03, sin(a) * 0.03), Vector3(cos(a) * 0.035, by + 0.07, sin(a) * 0.035), 5)
				M.tube(ctx.b(haft_k), br, M.radii_taper(br.size(), 0.006, 0.003), 5)
		"thorn":
			var path := PackedVector3Array()
			for i in 17:
				var t := i / 16.0
				path.append(Vector3(sin(t * 9.0) * 0.006, lerpf(y0, y1, t), cos(t * 7.0) * 0.005))
			M.tube(ctx.b(haft_k), path, M.radii_taper(17, 0.013, 0.007), 7)
			for i in 6:
				var a := i * 2.1
				var ty := 0.0 + i * 0.045
				ctx.push(Transform3D(Basis(Quaternion(Vector3.UP, Vector3(cos(a), 0.6, sin(a)).normalized())), Vector3(cos(a) * 0.01, ty, sin(a) * 0.01)))
				M.lathe(ctx.b(haft_k), [Vector2(0.004, 0.0), Vector2(0.0, 0.022)], 4, false)
				ctx.pop()
			for i in 2:
				ctx.push(Transform3D(Basis(Vector3.UP, i * 2.5) * Basis(Vector3.BACK, -0.8), Vector3(0, 0.2 + i * 0.03, 0)))
				M.extrude(ctx.b(trim if trim == "leaf" else "leaf"), PackedVector2Array([Vector2(0, 0), Vector2(0.012, 0.02), Vector2(0.0, 0.045), Vector2(-0.012, 0.02)]), 0.002)
				ctx.pop()
		_:
			M.tube(ctx.b(haft_k), PackedVector3Array([Vector3(0, y0, 0), Vector3(0, 0.1, 0), Vector3(0, y1, 0)]), PackedFloat32Array([0.011, 0.009, 0.0055]), 8)
	ctx.rune_spot = {"key": haft_k, "u0": 0.085, "u1": y1 - 0.03, "wrap": true, "cell": 0.02}
	# Handle wrap and rings.
	if variant != "bone":
		_grip(ctx, y0 + 0.005, 0.06, 0.0145, "leather_dark" if variant != "star" else "cloth_ivory", 5)
	M.lathe(ctx.b(trim), [Vector2(0.0, y0 - 0.02), Vector2(0.016, y0 - 0.012), Vector2(0.016, y0 + 0.004)], 8, false)
	M.lathe(ctx.b(trim), [Vector2(0.015, 0.062), Vector2(0.017, 0.07), Vector2(0.014, 0.078)], 8, false)
	var tip := Vector3(0, y1 + 0.02, 0)
	match variant:
		"star":
			var star := PackedVector2Array()
			for i in 10:
				var a := PI * 0.5 + TAU * i / 10.0
				var rr := 0.038 if i % 2 == 0 else 0.016
				star.append(Vector2(cos(a) * rr, sin(a) * rr + y1 + 0.03))
			M.extrude(ctx.b("glow_" + gem), star, 0.008)
			var cradle := M.curve(Vector3(-0.02, y1 - 0.03, 0), Vector3(0, y1 - 0.06, 0), Vector3(0.02, y1 - 0.03, 0), 6)
			M.tube(ctx.b(trim), cradle, M.radii_taper(cradle.size(), 0.005, 0.005), 5)
			tip = Vector3(0, y1 + 0.03, 0)
		"cinder":
			ctx.push(Transform3D(Basis(), tip))
			M.lathe(ctx.b("glow_" + gem), _sphere_profile(0.016), 8, true, Color.WHITE, Vector2(1.0, 1.0))
			ctx.pop()
		_:
			_gem(ctx, tip, 0.017, gem)
	ctx.mark("Tip", Transform3D(Basis(), tip))
	ctx.mark("Muzzle", Transform3D(Basis(), tip + Vector3(0, 0.02, 0)))
	return tip.y


# --- bows ---------------------------------------------------------------------------------

static func _bow(ctx: Ctx) -> float:
	var variant := ctx.k("variant", "")
	var wood := ctx.k("haft", "yew")
	var trim := ctx.k("trim", "leather")
	var gem := ctx.k("gem", "")
	var half := 0.62 * ctx.f("length", 1.0)
	var recurve := variant == "recurve"
	ctx.rune_spot = {"key": wood, "u0": 0.12, "u1": half * 0.72, "wrap": false, "half_w": 0.012, "cell": 0.026,
		"side": Vector3.RIGHT, "mirror": true}
	var limb_pts := {}
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		var radii := PackedFloat32Array()
		var n := 14
		for i in n + 1:
			var t := float(i) / n
			var y := side * (0.06 + t * (half - 0.06))
			var z := 0.13 * t * t
			if recurve and t > 0.78:
				var k := (t - 0.78) / 0.22
				z -= 0.1 * k * k
				y -= side * 0.02 * k
			pts.append(Vector3(0, y, z))
			radii.append(lerpf(0.017, 0.007, t))
		M.tube(ctx.b(wood), pts, radii, 6, true, true, Color.WHITE, Vector2(0.75, 1.0), Vector3.RIGHT)
		limb_pts[side] = pts[pts.size() - 1]
		# Nock caps.
		ctx.push(Transform3D(Basis(), pts[pts.size() - 1]))
		M.lathe(ctx.b(trim if trim in ["bone", "gold"] else "bone"), [Vector2(0.0, -0.01 * side), Vector2(0.009, 0.0), Vector2(0.0, 0.03 * side)], 6, false)
		ctx.pop()
	# Riser and grip.
	M.tube(ctx.b(wood), PackedVector3Array([Vector3(0, -0.08, -0.005), Vector3(0, 0.08, -0.005)]), PackedFloat32Array([0.02, 0.02]), 8, true, true, Color.WHITE, Vector2(0.8, 1.2))
	_grip(ctx, -0.06, 0.06, 0.021, trim if trim in ["leather", "leather_dark"] else "leather_dark", 6)
	# String.
	var top_tip: Vector3 = limb_pts[1.0]
	var bot_tip: Vector3 = limb_pts[-1.0]
	M.tube(ctx.b("string"), PackedVector3Array([bot_tip, top_tip]), PackedFloat32Array([0.0025, 0.0025]), 4, true, false)
	if gem != "":
		_gem(ctx, Vector3(0, 0.1, -0.012), 0.014, gem, Vector3.FORWARD)
	ctx.mark("Tip", Transform3D(Basis(), top_tip))
	ctx.mark("Muzzle", Transform3D(Basis(), Vector3(0, 0.03, -0.03)))
	ctx.mark("String", Transform3D(Basis(), Vector3(0, 0.0, top_tip.z)))
	return half


# --- crossbows ---------------------------------------------------------------------------

static func _crossbow(ctx: Ctx) -> float:
	var variant := ctx.k("variant", "")
	var wood := ctx.k("haft", "oak")
	var metal := ctx.k("metal", "steel")
	var trim := ctx.k("trim", "iron")
	var gem := ctx.k("gem", "")
	var heavy := variant == "heavy"
	var s := 1.15 if heavy else 1.0
	ctx.grain_axis = Vector3.BACK
	ctx.rune_spot = {"key": wood, "u0": 0.06, "u1": 0.42 * s, "wrap": false, "half_w": 0.018, "cell": 0.028,
		"side": Vector3.UP}
	# Tiller (stock) seen from the side: YZ plane, forward = -Z.
	var stock := PackedVector2Array([
		Vector2(0.34, -0.05), Vector2(0.36, 0.04), Vector2(0.18, 0.05), Vector2(-0.5, 0.05),
		Vector2(-0.52, 0.02), Vector2(-0.5, -0.02), Vector2(0.02, -0.02), Vector2(0.06, -0.1),
		Vector2(0.1, -0.11), Vector2(0.12, -0.05), Vector2(0.22, -0.06)])
	# Extrude in the (z, y) plane: map poly x -> +Z (back), poly y -> Y, thickness along X.
	ctx.push(Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(0, 0.02, 0)))
	var poly := PackedVector2Array()
	for p in stock:
		poly.append(Vector2(-p.x * s, p.y * s))
	M.extrude(ctx.b(wood), poly, 0.024 * s)
	ctx.pop()
	# Steel rails along the top and the trigger lever.
	M.box(ctx.b(trim), Vector3(0, 0.07 * s, -0.12 * s), Vector3(0.012, 0.008, 0.72 * s), Color.WHITE)
	M.box(ctx.b(trim), Vector3(0, -0.02, 0.05), Vector3(0.008, 0.09, 0.016), Color.WHITE)
	# The prod (bow) at the front, curving forward.
	var front := -0.48 * s
	var span := 0.36 * s
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for i in 11:
			var t := i / 10.0
			pts.append(Vector3(side * t * span, 0.06 * s, front + 0.07 * t * t * s))
		M.tube(ctx.b(metal), pts, M.radii_taper(11, 0.016 * s, 0.008 * s), 6, true, true, Color.WHITE, Vector2(0.6, 1.0), Vector3.UP)
	# Bindings where the prod meets the stock.
	M.box(ctx.b(trim), Vector3(0, 0.06 * s, front), Vector3(0.07, 0.035, 0.05), Color.WHITE, 0.006)
	# String drawn back to the nut.
	var nut_z := -0.02 * s
	M.tube(ctx.b("string"), PackedVector3Array([Vector3(-span, 0.06 * s, front + 0.07 * s), Vector3(0, 0.075 * s, nut_z), Vector3(span, 0.06 * s, front + 0.07 * s)]),
		PackedFloat32Array([0.003, 0.003, 0.003]), 4, false, false)
	ctx.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.075 * s, nut_z)))
	M.lathe(ctx.b(metal), [Vector2(0.0, -0.012), Vector2(0.014, -0.012), Vector2(0.014, 0.012), Vector2(0.0, 0.012)], 8, false)
	ctx.pop()
	# Loaded bolt.
	ctx.push(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.083 * s, 0)))
	M.tube(ctx.b("ash"), PackedVector3Array([Vector3(0, -nut_z + 0.0, 0), Vector3(0, -front + 0.01, 0)]), PackedFloat32Array([0.005, 0.005]), 6)
	M.blade(ctx.b(metal), [Vector4(-front + 0.01, 0, 0.009, 0.006), Vector4(-front + 0.06, 0, 0.0005, 0.001)], "square")
	ctx.pop()
	# Stirrup loop at the very front.
	var loop := PackedVector3Array()
	for i in 13:
		var a := PI * i / 12.0
		loop.append(Vector3(cos(a) * 0.05 * s, 0.05 * s - sin(a) * 0.08 * s, front - 0.04 * s))
	M.tube(ctx.b(trim), loop, M.radii_taper(13, 0.006, 0.006), 5, true, false)
	if heavy:
		# Windlass crank at the back.
		M.tube(ctx.b(trim), PackedVector3Array([Vector3(-0.06, 0.02, 0.3 * s), Vector3(0.06, 0.02, 0.3 * s)]), PackedFloat32Array([0.008, 0.008]), 6)
		for side: float in [-1.0, 1.0]:
			M.box(ctx.b(trim), Vector3(side * 0.07, -0.02, 0.3 * s), Vector3(0.008, 0.08, 0.015), Color.WHITE)
	if gem != "":
		_gem(ctx, Vector3(0.026 * s, 0.03, -0.25 * s), 0.013, gem, Vector3.RIGHT)
		_gem(ctx, Vector3(-0.026 * s, 0.03, -0.25 * s), 0.013, gem, Vector3.LEFT)
	ctx.mark("Tip", Transform3D(Basis(), Vector3(0, 0.08 * s, front - 0.06)))
	ctx.mark("Muzzle", Transform3D(Basis(), Vector3(0, 0.083 * s, front - 0.06)))
	ctx.mark("OffGrip", Transform3D(Basis(), Vector3(0, 0.0, -0.22 * s)))
	return 0.84 * s


# --- shields ----------------------------------------------------------------------------

static func _shield(ctx: Ctx) -> float:
	var variant := ctx.k("variant", "round")
	var metal := ctx.k("metal", "oak")
	var trim := ctx.k("trim", "iron")
	var paint := ctx.k("paint", "")
	var gem := ctx.k("gem", "")
	# Faces: the shield's front looks along -Z. Handle at origin.
	var face_z := -0.06
	var size := 0.0
	match variant:
		"buckler", "round", "aegis":
			var r: float = {"buckler": 0.17, "round": 0.36, "aegis": 0.38}[variant]
			size = r
			# Shallow dome, lathed around Z.
			ctx.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, face_z)))
			var prof := [Vector2(0.0, -0.02 - r * 0.12), Vector2(r * 0.4, -0.02 - r * 0.1), Vector2(r * 0.8, -0.02 - r * 0.05),
				Vector2(r, -0.02), Vector2(r, 0.0), Vector2(0.0, 0.0)]
			M.lathe(ctx.b(metal), prof, 24, false)
			# Rim.
			var rim := PackedVector3Array()
			for i in 33:
				var a := TAU * i / 32.0
				rim.append(Vector3(cos(a) * r, -0.012, sin(a) * r))
			M.tube(ctx.b(trim), rim, M.radii_taper(33, 0.013, 0.013), 6, true, false)
			# Boss.
			M.lathe(ctx.b(trim), [Vector2(r * 0.24, -0.02 - r * 0.12), Vector2(r * 0.2, -0.05 - r * 0.12), Vector2(r * 0.1, -0.075 - r * 0.12), Vector2(0.0, -0.08 - r * 0.12)], 14, true)
			if variant == "round" and paint != "":
				# Painted quarters on the planks.
				for q: int in [0, 2]:
					var a0 := q * PI * 0.5
					var poly := PackedVector2Array([Vector2.ZERO])
					for i in 9:
						var a := a0 + PI * 0.5 * i / 8.0
						poly.append(Vector2(cos(a), sin(a)) * r * 0.93)
					ctx.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.02 - r * 0.09, 0)))
					M.extrude(ctx.b(paint), poly, 0.006)
					ctx.pop()
			if variant == "aegis":
				for i in 12:
					var a := TAU * i / 12.0
					var len := r * (0.75 if i % 2 == 0 else 0.55)
					ctx.push(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -PI * 0.5), Vector3(0, -0.03 - r * 0.1, 0)))
					M.blade(ctx.b(paint if paint != "" else "gold"), [Vector4(r * 0.24, 0, 0.03, 0.006), Vector4(len, 0, 0.0005, 0.004)], "diamond")
					ctx.pop()
			ctx.pop()
			if gem != "":
				_gem(ctx, Vector3(0, 0, face_z - 0.1 - r * 0.12), 0.03, gem, Vector3.FORWARD)
		_:
			var outline: PackedVector2Array
			match variant:
				"heater":
					outline = _heater(0.28, 0.24, 0.36)
					size = 0.36
				"kite":
					outline = _heater(0.25, 0.3, 0.62)
					size = 0.6
				_:  # tower
					outline = PackedVector2Array([Vector2(-0.3, 0.5), Vector2(0.0, 0.56), Vector2(0.3, 0.5), Vector2(0.3, -0.52), Vector2(0.0, -0.58), Vector2(-0.3, -0.52)])
					size = 0.58
			# Curved face: bend the flat board around the vertical axis.
			ctx.push(Transform3D(Basis(), Vector3(0, 0, face_z)))
			M.extrude(ctx.b(metal), outline, 0.018)
			ctx.pop()
			# Rim along the outline.
			var rim := PackedVector3Array()
			for p in outline:
				rim.append(Vector3(p.x, p.y, face_z - 0.0))
			rim.append(rim[0])
			M.tube(ctx.b(trim), rim, M.radii_taper(rim.size(), 0.016, 0.016), 5, false, false)
			if paint != "":
				var inner := Geometry2D.offset_polygon(outline, -0.04)
				if inner.size() > 0:
					ctx.push(Transform3D(Basis(), Vector3(0, 0, face_z - 0.018)))
					if variant == "tower":
						M.extrude(ctx.b(paint), inner[0], 0.006)
					else:
						# A tower emblem over a field.
						M.extrude(ctx.b(paint), inner[0], 0.004)
						var tower := PackedVector2Array([Vector2(-0.06, -0.12), Vector2(0.06, -0.12), Vector2(0.05, 0.08), Vector2(0.07, 0.08),
							Vector2(0.07, 0.14), Vector2(0.035, 0.14), Vector2(0.035, 0.11), Vector2(0.012, 0.11), Vector2(0.012, 0.14),
							Vector2(-0.012, 0.14), Vector2(-0.012, 0.11), Vector2(-0.035, 0.11), Vector2(-0.035, 0.14), Vector2(-0.07, 0.14),
							Vector2(-0.07, 0.08), Vector2(-0.05, 0.08)])
						ctx.push(Transform3D(Basis(), Vector3(0, 0.03, -0.006)))
						M.extrude(ctx.b(trim), tower, 0.004)
						ctx.pop()
					ctx.pop()
			if variant == "tower":
				for sx: float in [-0.2, 0.2]:
					for sy: float in [-0.4, 0.0, 0.4]:
						ctx.push(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(sx, sy, face_z - 0.022)))
						M.lathe(ctx.b(trim), [Vector2(0.02, 0.0), Vector2(0.012, 0.012), Vector2(0.0, 0.016)], 6, false)
						ctx.pop()
	# Handle and arm strap on the back.
	M.tube(ctx.b("leather_dark"), PackedVector3Array([Vector3(0, -0.06, face_z + 0.02), Vector3(0, -0.05, 0.0), Vector3(0, 0.05, 0.0), Vector3(0, 0.06, face_z + 0.02)]),
		PackedFloat32Array([0.012, 0.015, 0.015, 0.012]), 6)
	if variant != "buckler":
		M.box(ctx.b("leather_dark"), Vector3(0, 0.15, face_z + 0.04), Vector3(0.1, 0.03, 0.01), Color.WHITE)
	ctx.mark("Tip", Transform3D(Basis(), Vector3(0, 0, face_z - 0.05)))
	return size


static func _heater(half_w: float, top_h: float, bottom_h: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(-half_w, top_h), Vector2(0.0, top_h + 0.03), Vector2(half_w, top_h)])
	for i in range(1, 12):
		var t := i / 11.0
		var x := half_w * cos(t * PI * 0.5)
		out.append(Vector2(x, lerpf(top_h * 0.3, -bottom_h, pow(t, 1.4))))
	for i in range(10, 0, -1):
		var p := out[2 + i]
		out.append(Vector2(-p.x, p.y))
	return out


# --- rarity dressing ---------------------------------------------------------------------

## The glow colour that suits an item: its gem, else its element, else relic.
static func accent_color(item: Dictionary) -> Color:
	var model: Dictionary = item.get("model", {})
	var key := str(model.get("gem", ""))
	if key == "":
		var metal := str(model.get("metal", ""))
		if metal.begins_with("gleam_"):
			key = metal.substr(6)
	if key == "":
		key = {"fire": "dragon", "shadow": "shadow", "magic": "relic", "frost": "frost"}.get(str(item.get("damage_type", "")), "")
	if key == "":
		key = str(item.get("class_affinity", ""))
	if key == "" and str(model.get("trim", model.get("guard", ""))) == "gold":
		key = "holy"
	return ItemMaterials.GLOWS.get(key, ItemMaterials.GLOWS["relic"])


## Rare: maker's runes etched dark into the steel. Epic: the runes hold a
## faint light. Legendary: bright breathing runes and a glint that runs up
## the blade (the aura is added after the meshes exist).
static func _dress_rarity(ctx: Ctx, item: Dictionary, rarity: String) -> void:
	if not rarity in ["rare", "epic", "legendary"] or ctx.rune_spot.is_empty():
		return
	var spot := ctx.rune_spot
	var key := str(spot.key)
	if not ctx.bufs.has(key):
		return
	var col := accent_color(item)
	var p := {
		"rune_enabled": true, "rune_color": col, "rune_u0": float(spot.u0), "rune_u1": float(spot.u1),
		"rune_wrap": bool(spot.get("wrap", false)), "rune_half_width": float(spot.get("half_w", 0.012)),
		"rune_cell": float(spot.get("cell", 0.03)), "rune_side": spot.get("side", Vector3.RIGHT),
		"rune_mirror": bool(spot.get("mirror", false)), "rune_seed": float(hash(str(item.get("base_id", item.get("id", "")))) % 97),
	}
	match rarity:
		"rare":
			p.merge({"rune_energy": 0.0, "rune_engrave": 0.55, "rune_pulse": 0.0}, true)
		"epic":
			p.merge({"rune_energy": 1.2, "rune_engrave": 0.6, "rune_pulse": 0.25}, true)
		"legendary":
			p.merge({"rune_energy": 3.2 if not p.rune_wrap else 1.8, "rune_engrave": 0.4, "rune_pulse": 0.5,
				"sweep_strength": 1.4, "sweep_color": col.lerp(Color.WHITE, 0.5),
				"sweep_u0": float(spot.u0), "sweep_u1": float(spot.u1)}, true)
	ctx.mat_params[key] = p
	# Legendary blades also sweep the glint over the guard-side metal.
	if rarity == "legendary":
		var metal := ctx.k("metal", "")
		if metal != "" and metal != key and ctx.bufs.has(metal):
			ctx.mat_params[metal] = {"sweep_strength": 1.2, "sweep_color": col.lerp(Color.WHITE, 0.5),
				"sweep_u0": -0.2, "sweep_u1": 1.6, "rim_color": col, "rim_strength": 0.8}


## The sign of an upgraded weapon (+1..+5): plain weapons gain a band of smith's
## runes that grows up the blade, dark at first and faintly lit from +3; runed
## ones burn a little brighter each level. At +5 a slow glint runs along them.
## Shields and others without a rune band catch a tinted rim instead.
static func _dress_upgrade(ctx: Ctx, item: Dictionary, rarity: String) -> void:
	var level := int(item.get("upgrade", 0))
	if level <= 0:
		return
	var col := accent_color(item)
	var spot := ctx.rune_spot
	var key := str(spot.get("key", ""))
	if spot.is_empty() or not ctx.bufs.has(key):
		key = ctx.k("metal", "")
		if key != "" and ctx.bufs.has(key):
			var rim: Dictionary = ctx.mat_params.get(key, {})
			rim.merge({"rim_color": col, "rim_strength": 0.4 + 0.12 * level}, true)
			ctx.mat_params[key] = rim
		return
	if not ctx.mat_params.has(key):
		_dress_rarity(ctx, item, "rare")
		var plain: Dictionary = ctx.mat_params[key]
		plain["rune_u1"] = lerpf(float(spot.u0), float(spot.u1), 0.3 + 0.14 * level)
		plain["rune_engrave"] = 0.35 + 0.05 * level
	var p: Dictionary = ctx.mat_params[key]
	if rarity in ["epic", "legendary"]:
		p["rune_energy"] = float(p.rune_energy) * (1.0 + 0.12 * level)
	elif level >= 3:
		p["rune_energy"] = 0.4 * (level - 2)
		p["rune_pulse"] = 0.15
	if level >= 5 and rarity != "legendary":
		p.merge({"sweep_strength": 0.8, "sweep_color": col.lerp(Color.WHITE, 0.5),
			"sweep_u0": float(spot.u0), "sweep_u1": float(spot.u1)}, true)


## Legendary weapons shed slow motes of their colour. (No light: a point
## light this close to the mesh blows pale metals out to white.)
static func _add_aura(root: Node3D, ctx: Ctx, item: Dictionary) -> void:
	var tip := ctx.markers.get("Tip", Transform3D()) as Transform3D
	var col := accent_color(item)
	var a := Vector3.ZERO
	var b := tip.origin
	if str(item.get("weapon_type", "")) == "shield":
		a = Vector3(0, 0, -0.08)
	# Motes rise from the business end: the outer two thirds.
	a = a.lerp(b, 0.35)
	var mid := (a + b) * 0.5
	var span := maxf((b - a).length(), 0.15)
	var aura := GPUParticles3D.new()
	aura.name = "LegendaryAura"
	aura.amount = 16
	aura.lifetime = 1.6
	aura.preprocess = 1.6
	aura.local_coords = false
	aura.position = mid
	aura.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized())) if (b - a).length() > 0.01 else Basis()
	aura.visibility_aabb = AABB(Vector3(-1, -1.5, -1), Vector3(2, 3, 2))
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.03, span * 0.45, 0.03)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.08
	pm.gravity = Vector3(0, 0.12, 0)
	pm.damping_min = 0.5
	pm.damping_max = 1.0
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	pm.color = col.lerp(Color.WHITE, 0.25)
	aura.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.014, 0.014)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _mote_texture()
	mat.disable_receive_shadows = true
	quad.material = mat
	aura.draw_pass_1 = quad
	root.add_child(aura)


static var _mote: Texture2D

static func _mote_texture() -> Texture2D:
	if _mote:
		return _mote
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.55))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	_mote = t
	return t

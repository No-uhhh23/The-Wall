extends SceneTree
## Nothing pokes through the clothes: bends the hanging cloth of outfits on the
## processor, as cloth_flow.gdshaderinc does on the graphics card, over the
## animations, and looks for cloth inside the legs, the seat or the ground.
##   -- [--who=garb,sunforged] [--motions=run,roll] [--part=1/3] [--radii] [-v]

const Motions := preload("res://tests/cloth_motions.gd")
const CLASSES := ["shadow", "life", "metal", "water", "dragon"]
const SETS := ["wallwarden", "voidweave", "argent_bastion", "tidescale", "wyrmscale", "sunforged", "thornbark", "pilgrim",
	"gravewatch", "listener", "tollkeeper", "stormcrag", "hollow_choir", "outrider", "traveler", "crowfoot", "bogiron", "hushweave", "wakeglass", "reefbound"]
## Everyday clothes; the last three are cut for women only.
const FOLK := ["folk", "folk_smith", "folk_vest", "folk_coat", "folk_greatcoat", "folk_robe", "folk_jacket", "folk_smock", "folk_brigandine",
	"folk_gown", "folk_shawl", "folk_kirtle"]
const DEEP := 0.012        # metres of limb through cloth that would show
const MOST_BAD := 0.004    # share of samples allowed that deep

var U := {}


func _initialize() -> void:
	await process_frame
	var who: PackedStringArray = []
	var motions: PackedStringArray = Motions.MOTIONS.keys()
	var part := [1, 1]
	var radii := false
	var loud := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--who="):
			who = a.substr(6).split(",")
		elif a.begins_with("--motions="):
			motions = a.substr(10).split(",")
		elif a.begins_with("--part="):
			part = Array(a.substr(7).split("/")).map(func(x: String) -> int: return int(x))
		elif a == "--radii":
			radii = true
		elif a == "-v":
			loud = true
	var all: PackedStringArray = []
	for i in CLASSES.size():
		for s in ["male", "female"]:
			all.append("garb:%s:%s" % [CLASSES[i], s])
	for i in SETS.size():
		for s in ["male", "female"]:
			all.append("%s:%s:%s" % [SETS[i], CLASSES[i % 5], s])
	for i in FOLK.size():
		for s in (["male", "female"] if i < 9 else ["female"]):
			all.append("%s:metal:%s" % [FOLK[i], s])
	var w := Motions.world(root)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.current = true
	var fails := 0
	var checks := 0
	for k in all.size():
		var id := all[k]
		if k % part[1] != part[0] - 1 or (who.size() > 0 and not who.has(id.split(":")[0]) and not who.has(id)):
			continue
		var line := ""
		for m in motions:
			var r := await _watch(w, cam, id, m, radii)
			checks += 1
			var bad: bool = r.share > MOST_BAD or r.ground > 0.02 or r.nan
			fails += int(bad)
			if bad or loud:
				line += "\n   %s %s: %.2f%% deep, worst %.0f mm (%s), ground %.0f mm, swing %.2f m%s" % ["BAD" if bad else "ok ", m, r.share * 100.0, r.worst * 1000.0, r.where, r.ground * 1000.0, r.swing, " NAN" if r.nan else ""]
		print(id, " ok" if line == "" else line)
	print("cloth_test: %d checks, %d failed" % [checks, fails])
	quit(1 if fails else 0)


func _watch(w: Node3D, cam: Camera3D, id: String, m: String, radii: bool) -> Dictionary:
	var a := Motions.person(w, id, m)
	a.global_position = Vector3(0, 0.02, 0)
	var out := {"share": 0.0, "worst": 0.0, "where": "", "ground": 0.0, "swing": 0.0, "nan": false}
	var cloth := []
	var n := 0
	var deep := 0
	var f := 0
	var spec: Array = Motions.MOTIONS[m]
	for cell in 8:
		var until: int = spec[0] + cell * spec[1]
		while f <= until:
			Motions.drive(a, m, f)
			cam.global_position = a.global_position + Vector3(0, 1.4, 4)
			await physics_frame
			await process_frame
			f += 1
		if cloth.is_empty():
			cloth = _cloth(a.look)
			if radii:
				_radii(a.look)
		var t := f / 60.0
		for c: Dictionary in cloth:
			_read(c.mi)
			var mi: MeshInstance3D = c.mi
			var model: Transform3D = mi.global_transform
			var bones := []
			if c.has("bones"):
				for b in a.look._follow.size():
					var X := Transform3D.IDENTITY
					var p: Node3D = a.look._follow[b]
					while p != a.look and p.name != "Rig":
						X = p.transform * X
						p = p.get_parent()
					bones.append(X * mi.skin.get_bind_pose(b))
			var P: PackedVector3Array = c.P
			var N: PackedVector3Array = c.N
			var moved := PackedVector3Array()
			for i in P.size():
				var v := P[i]
				var nn := N[i]
				if c.has("bones"):
					v = Vector3.ZERO
					nn = Vector3.ZERO
					for q in 4:
						var wt: float = c.weights[i * 4 + q]
						if wt > 0.0:
							var B: Transform3D = bones[c.bones[i * 4 + q]]
							v += (B * P[i]) * wt
							nn += (B.basis * N[i]) * wt
				var g := _flow(v, nn.normalized(), c.kind[i], c.free[i], model, t)
				if not g.is_finite():
					out.nan = true
					g = v
				out.swing = maxf(out.swing, g.distance_to(v))
				out.ground = maxf(out.ground, a.look.global_position.y - (model * g).y)
				moved.append(g)
			for i in range(0, P.size(), 3):       # corners and middle of every triangle kept
				var pts := [moved[i], (moved[i] + moved[i + 1] + moved[i + 2]) / 3.0, (moved[i + 1] + moved[i + 2]) * 0.5]
				for p: Vector3 in pts:
					n += 1
					var e := _inside(p)
					if e[0] > DEEP:
						deep += 1
						if e[0] > out.worst:
							out.worst = e[0]
							out.where = "%s, frame %d, kind %d" % [e[1], cell, c.kind[i]]
	out.share = float(deep) / maxf(n, 1.0)
	a.queue_free()
	await process_frame
	return out


## Corners of a share of the hanging triangles.
func _cloth(look: CharacterLook) -> Array:
	var out := []
	var all: Array = look._hanging.duplicate()
	if look._cloak and look._cloak.visible:
		all.append(look._cloak.get_child(0))
	for mi: MeshInstance3D in all:
		if not mi.is_visible_in_tree():
			continue
		var sheet := mi.name == "Sheet"
		if not sheet and mi.skeleton.is_empty():
			continue
		var A := mi.mesh.surface_get_arrays(0)
		var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
		var want := []
		for t in I.size() / 3:
			if sheet or (A[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[I[t * 3]].y > 15.0:
				want.append(t)
		var c := {"mi": mi, "P": PackedVector3Array(), "N": PackedVector3Array(), "kind": PackedInt32Array(), "free": PackedFloat32Array()}
		if not sheet:
			c["bones"] = PackedInt32Array()
			c["weights"] = PackedFloat32Array()
		var every := maxf(want.size() / 260.0, 1.0)
		var k := 0.0
		while int(k) < want.size():
			for q in 3:
				var i := I[want[int(k)] * 3 + q]
				c.P.append(A[Mesh.ARRAY_VERTEX][i])
				c.N.append(A[Mesh.ARRAY_NORMAL][i])
				if sheet:
					var mat := mi.material_override as ShaderMaterial
					var y: float = A[Mesh.ARRAY_TEX_UV][i].y
					var stiff: Variant = mat.get_shader_parameter("stiffness")
					c.kind.append(2)
					c.free.append(y * y / (y + 0.15) * float(mat.get_shader_parameter("cloth_length")) / sqrt(float(stiff) if stiff != null else 1.0))
				else:
					c.kind.append(int((A[Mesh.ARRAY_TEX_UV2][i].y + 0.5) / 16.0))
					c.free.append(A[Mesh.ARRAY_CUSTOM1][i * 4] / 255.0)
					for b in 4:
						c.bones.append(A[Mesh.ARRAY_BONES][i * 4 + b])
						c.weights.append(A[Mesh.ARRAY_WEIGHTS][i * 4 + b])
			k += every
		if c.P.size() > 0:
			out.append(c)
	return out


func _read(g: GeometryInstance3D) -> void:
	for k in ["sway", "hem", "body", "hip_l", "knee_l", "ankle_l", "hip_r", "knee_r", "ankle_r", "strap_a", "strap_b"]:
		var v: Variant = g.get_instance_shader_parameter("cloth_" + k)
		U[k] = v if v is Vector4 else (Vector4(0, 1, 0, -1000) if k == "body" else Vector4.ZERO)


static func _v(a: Vector4) -> Vector3:
	return Vector3(a.x, a.y, a.z)


## How deep p is inside the legs (a little slimmer than the shader keeps clear).
func _inside(p: Vector3) -> Array:
	var best := [-1.0, ""]
	for s in ["l", "r"]:
		var h := _v(U["hip_" + s])
		var k := _v(U["knee_" + s])
		var an := _v(U["ankle_" + s])
		for e in [[h, k, 0.090, 0.068, "thigh "], [k, an, 0.062, 0.052, "shin "]]:
			var ab: Vector3 = e[1] - e[0]
			var t := clampf((p - e[0]).dot(ab) / ab.length_squared(), 0.0, 1.0)
			if e[4] == "thigh " and t < 0.12:
				continue     # inside the trunk
			var d := lerpf(e[2], e[3], t) - p.distance_to(e[0] + ab * t)
			if d > best[0]:
				best = [d, e[4] + s + " %.1f" % t]
	return best


# --- cloth_flow.gdshaderinc, line for line -----------------------------------

func _clear(p: Vector3, to: Vector3, up: Vector3, a: Vector3, b: Vector3, ra: float, rb: float, gap: float, shin := false) -> Vector3:
	var ab := b - a
	var l := maxf(ab.length(), 1e-4)
	ab /= l
	var t := (p - a).dot(ab) / l
	var along := to.dot(ab)
	var o := to - ab * along
	o += (up - ab * up.dot(ab)) * (absf(along) if shin else along)
	o /= maxf(o.length(), 1e-3)
	var r := lerpf(ra, rb, clampf(t, 0.0, 1.0)) + gap
	var d := p - (a + ab * clampf(t, 0.0, 1.0) * l)
	var h := d.dot(o)
	var q := d - o * h
	var wide := lerpf(2.4, 8.0, along * along)
	var lat2 := q.dot(q) / (r * r * wide)
	var need := r * sqrt(maxf(1.0 - lat2, 0.0)) * 1.04 - h
	return o * maxf(need, 0.0) * (1.0 - smoothstep(1.1 / wide, 1.0, lat2))


func _leg(hip: Vector3, knee: Vector3, ankle: Vector3, up: Vector3, d: float) -> Vector3:
	var a := knee - hip
	var b := ankle - knee
	var la := maxf(a.length(), 1e-3)
	a /= la
	b /= maxf(b.length(), 1e-3)
	return a * minf(d, la) + b * maxf(d - la, 0.0) + up * d


## Where cloth lies on a mount: [place, N].
func _ride(ring: Vector3, to: Vector3, right: Vector3, back: Vector3, up: Vector3, l: float, wide: float, t: float) -> Array:
	var sd := to.dot(right)
	var hand := -1.0 if sd < 0.0 else 1.0
	var off := absf(sd)
	var on := maxf(to.dot(back), 0.0)
	ring *= lerpf(1.0, minf(0.20 / maxf(ring.length(), 0.05), 1.0), smoothstep(0.0, 0.3, l))
	var z := ring.dot(back) + 0.34 * (1.0 - exp(-l * on / 0.34))
	var c := absf(ring.dot(right)) + l * off * 0.92
	var a := minf(c / wide, 1.42)
	var tail := maxf(c - 1.42 * wide, 0.0)
	var high := z - 0.24
	var top := -0.095 + 0.150 * exp(-high * high * 34.0) * (1.0 - smoothstep(0.13, 0.30, c))
	var y := top - wide * (1.0 - cos(a)) - tail * 0.98
	var lies := smoothstep(-0.02, 0.05, y + l)
	y = maxf(y, -l)
	var N := to.lerp(right * hand * sin(a) + up * cos(a), lies).normalized()
	var turn := atan2(sd, to.dot(back))
	var deep := 0.034 * smoothstep(0.06, 0.55, l) * (0.12 + 0.88 * smoothstep(0.35, 0.9, off))
	var wave := turn * 12.0 + sin(turn * 5.0 + 1.0) * 0.9 + sin(t * 1.7 + turn * 3.0) * 0.25
	return [right * hand * (wide * sin(a) + tail * 0.15) + back * z + up * y + N * deep * (1.0 + sin(wave)), N]


func _flow(v: Vector3, n: Vector3, kind: int, free: float, model: Transform3D, t: float) -> Vector3:
	var sway := _v(U.sway)
	var up := _v(U.body)
	var bend := _v(U.hem) - sway
	var s := sway * free + bend * free * free * 0.6
	var ph := v.x * 8.0 - v.z * 6.0 - v.y * 7.5
	var amp: float = (0.030 * sin(ph - t * 3.1) + 0.020 * U.sway.w * sin(ph * 1.9 - v.x * 5.0 - t * 7.7)) * U.sway.w
	s += Vector3(v.x, 1e-4, v.z).normalized() * amp * free
	if U.hip_l.w < 0.5:
		return v + s
	var hl := _v(U.hip_l)
	var hr := _v(U.hip_r)
	var pc := (hl + hr) * 0.5
	var right := (hr - hl).normalized()
	var back := right.cross(up)
	var rel := v - pc
	var d := -rel.dot(up)
	rel += up * d
	var ro := rel.length()
	var to := rel + back * 0.35 if kind == 2 else rel
	to /= maxf(to.length(), 1e-3)
	s += to * U.hem.w * free
	var rest := maxf(ro - 0.10, 0.0)
	if kind == 2:
		var coat := 0.150 + 0.27 * maxf(d + 0.10, 0.0)
		v += to * maxf(coat - ro, 0.0) * smoothstep(-0.22, -0.06, d)
		rest = minf(rest, coat - 0.12)
	var side := rel.dot(right)
	var dd := maxf(d, 0.0)
	var ml := _leg(hl, _v(U.knee_l), _v(U.ankle_l), up, dd)
	var mr := _leg(hr, _v(U.knee_r), _v(U.ankle_r), up, dd)
	var fl := ml.length()
	var fr := mr.length()
	fl = 0.0 if fl < 1e-3 else smoothstep(-0.2, 0.75, ml.dot(to) / fl) * maxf(fl - rest * 0.75, 0.0) / fl
	fr = 0.0 if fr < 1e-3 else smoothstep(-0.2, 0.75, mr.dot(to) / fr) * maxf(fr - rest * 0.75, 0.0) / fr
	var wl := smoothstep(0.10, -0.07, side)
	var wr := smoothstep(-0.10, 0.07, side)
	var sum := maxf(wl + wr, 1.0)
	fl *= wl / sum
	fr *= wr / sum
	var lay := ml * fl + mr * fr
	var inward := -s.dot(to)
	if inward > 0.0:
		var room := maxf(rest * (0.4 if kind == 2 else 0.8), 0.004)
		s += to * (inward - room * (1.0 - exp(-inward / room)))
	v += s * (1.0 - 0.6 * clampf(fl + fr, 0.0, 1.0)) + lay
	var gap := 0.006 + 0.10 * minf(rest, 0.25) - (0.003 if n.dot(to) < 0.0 else 0.0)
	gap += 0.03 if kind == 2 else 0.0
	var ride := 0.0
	var outward := to
	if U.hip_r.w > 0.0:
		ride = smoothstep(-0.30, 0.20, to.dot(back)) * smoothstep(-0.04, 0.10, d)
		var flat_to := to - up * to.dot(up)
		flat_to /= maxf(flat_to.length(), 1e-3)
		var got := _ride(rel, flat_to, right, back, up, dd, U.hip_r.w, t)
		var N: Vector3 = got[1]
		var lift := s * 0.55
		lift -= N * minf(lift.dot(N), 0.0)
		var at: Vector3 = pc + got[0] + up * maxf(-d, 0.0) + lift * smoothstep(0.1, 0.6, dd)
		at += N * (gap + 0.25 * minf(rest, 0.35) * smoothstep(0.0, 0.2, dd) - (0.006 if n.dot(to) < 0.0 else 0.0))
		v = v.lerp(at, ride)
		outward = to.lerp(N, ride).normalized()
	var on := smoothstep(-0.07, 0.02, d)
	var tuck := maxf((_v(U.knee_l) - hl).dot(up), (_v(U.knee_r) - hr).dot(up))
	on = maxf(on, smoothstep(-0.05, 0.1, tuck) * smoothstep(0.0, 0.004, free))
	if kind == 2:
		v += _clear(v, outward, up, hl, hr, 0.125, 0.125, gap)
	for i in 2:
		v += _clear(v, outward, up, _v(U.knee_l), _v(U.ankle_l), 0.074, 0.062, gap, true) * on
		v += _clear(v, outward, up, _v(U.knee_r), _v(U.ankle_r), 0.074, 0.062, gap, true) * on
		v += _clear(v, outward, up, hl, _v(U.knee_l), 0.098, 0.074, gap) * on
		v += _clear(v, outward, up, hr, _v(U.knee_r), 0.098, 0.074, gap) * on
	if U.hip_r.w > 0.0:
		var R: float = U.hip_r.w + 0.015 + gap * 0.5
		var q: Vector3 = v - pc + up * (U.hip_r.w + 0.035)
		q -= back * q.dot(back)
		var o := q - up * minf(q.dot(up), 0.0)
		v += o / maxf(o.length(), 1e-3) * maxf(R - q.length(), 0.0) * (1.0 - ride)
	if U.strap_a.w > 0.0:
		var ab := _v(U.strap_b) - _v(U.strap_a)
		var k := clampf((v - _v(U.strap_a)).dot(ab) / maxf(ab.length_squared(), 1e-4), 0.0, 1.0)
		var q := v - (_v(U.strap_a) + ab * k)
		var sd := back
		var gate := 1.0 if kind == 2 else smoothstep(0.3, 0.8, to.dot(back))
		if U.strap_b.w < 0.0:
			var m := (_v(U.strap_a) + _v(U.strap_b)) * 0.5 - pc
			m -= up * m.dot(up)
			sd = m / maxf(m.length(), 1e-3)
			gate = smoothstep(0.1, 0.6, to.dot(sd))
		var over: float = q.dot(sd) + absf(U.strap_b.w) + (0.004 if n.dot(to) < 0.0 else 0.0)
		over -= maxf((q - sd * q.dot(sd)).length() - U.strap_a.w, 0.0) * 1.3
		v -= sd * maxf(over, 0.0) * gate
	if U.knee_l.w > 0.0:
		var aft := (v - pc).dot(back)
		var sunk: float = U.knee_r.w + 0.010 + gap * 0.3 - (model * v).y
		v += Vector3(model.basis.x.y, model.basis.y.y, model.basis.z.y) * maxf(sunk, 0.0) * smoothstep(-0.10, 0.02, aft)
		v -= back * maxf(aft - U.knee_l.w + gap * 0.3, 0.0)
	var high: float = (model * v).y - U.body.w - 0.015 - gap * 0.3
	if high < 0.0:
		v -= Vector3(model.basis.x.y, model.basis.y.y, model.basis.z.y) * high
	return v


## How thick this outfit's legs really are, for the numbers above.
func _radii(look: CharacterLook) -> void:
	var line := ""
	for slot in ["legs", "feet"]:
		for holder in look._skel.get_children():
			for mi in holder.find_children("*", "MeshInstance3D", true, false):
				if not (holder.name in ["Garb_" + slot, "Armor_" + slot]) or not mi.is_visible_in_tree():
					continue
				var P: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var b := func(k: String) -> Vector3: return mi.skin.get_bind_pose(look._skel.find_bone(k)).affine_inverse().origin
				for e in [["thigh_r", "knee_r"], ["knee_r", "ankle_r"]]:
					var A: Vector3 = b.call(e[0])
					var B: Vector3 = b.call(e[1])
					var by := [[], [], [], []]
					for p in P:
						if p.x < 0.0:
							continue
						var t := (p - A).dot(B - A) / (B - A).length_squared()
						if t >= 0.1 and t < 1.0:
							by[int(t * 4.0)].append(p.distance_to(A + (B - A) * t))
					for q in by:
						q.sort()
						line += " %.0f" % (q[int(q.size() * 0.9)] * 1000.0) if q.size() > 8 else " -"
					line += " |"
		line += " /"
	print("radii ", line)

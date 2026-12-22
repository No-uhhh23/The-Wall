class_name MobDetail
extends RefCounted
## Second detail pass over a monster's body, run by Mob after MobRig.setup.
##
## MobRig builds the silhouette; this adds what you see up close: teeth and
## fangs, brows and slit pupils, nostrils, claws on every foot, shoulder and
## haunch muscle, stripes or spots, chitin bands, leg spines, glowing cores,
## shields and mantis scythes. Mounts also use MobRig but never come through
## here, so their bodies are untouched.
##
## Catalog fields read (all optional):
##   "pattern": "stripes" | "spots" | "bands" | "none" (guessed when missing)
##   "feet": "paw" | "hoof"  (quadrupeds; guessed from horns/antlers/shell)
##   features "shield" (biped, off hand), "scythes" (arachnid fore-claws),
##   "spikes" (shoulder spikes), "bark" (biped: plated bark skin),
##   "core" (blob: glowing heart), "teeth_big" (sabre fangs)

const BossLook := preload("res://scripts/bosses/boss_look.gd")
const TOOTH := Color(0.93, 0.9, 0.8)

static var _tooth_mat: ShaderMaterial


static func dress(rig: MobRig) -> void:
	if rig == null or rig.def.is_empty():
		return
	if rig.def.get("boss", false) and BossLook.has_recipe(String(rig.def.get("id", ""))):
		BossLook.dress(rig)
		return
	if rig.sculpt:
		return
	if _tooth_mat == null:
		_tooth_mat = ArtStyle.creature(TOOTH, {"specular_strength": 0.6, "specular_glossiness": 40.0, "rim_strength": 0.4})
		_tooth_mat.next_pass = ArtStyle.outline(1.2)
	match rig.plan:
		"quadruped": _quadruped(rig)
		"biped": _biped(rig)
		"arachnid": _arachnid(rig)
		"serpent": _serpent(rig)
		"blob": _blob(rig)
		"flyer": _flyer(rig)


static func pattern_of(def: Dictionary) -> String:
	if def.has("pattern"):
		return String(def.pattern)
	var f: Array = def.get("features", [])
	if "wool" in f or "shell" in f or "armor" in f or "rocks" in f or def.get("shape", {}).get("rocky", false):
		return "none"
	match String(def.get("plan", "")):
		"quadruped": return "stripes" if hash(String(def.get("id", ""))) % 2 == 0 else "spots"
		"arachnid", "serpent": return "bands"
	return "none"


static func _mark_mat(rig: MobRig) -> ShaderMaterial:
	var c: Dictionary = rig.def.get("colors", {})
	var base: Color = c.get("detail", Color(0.2, 0.15, 0.12))
	var skin: Color = c.get("skin", Color.GRAY)
	var col := base.lerp(skin.darkened(0.45), 0.5)
	var m := ArtStyle.creature(col, {"paint_strength": 0.2, "rim_strength": 0.3})
	if c.has("glow") and "seams" in rig.features:
		m = ArtStyle.creature(col, {"emission_color": c.glow, "emission_energy": 0.35, "rim_strength": 0.3})
	return m


## Slit pupil and a brow ridge over one eye (head-local, eye centre, radius).
static func _eye_detail(rig: MobRig, head: Node3D, eye: Vector3, r: float, side: float, brow_mat: Material, angry := 0.35) -> void:
	var out := Vector3(side * 0.35, 0.05, -1.0).normalized()
	var pupil := rig._ell(head, rig.mat_dark, eye + out * r * 0.82, Vector3(r * 0.22, r * 0.72, r * 0.22))
	pupil.basis = Basis(Quaternion(Vector3.BACK, out)) * Basis.from_scale(pupil.scale)
	rig._ell(head, brow_mat, eye + Vector3(side * r * 0.1, r * 1.05, -r * 0.15), Vector3(r * 1.55, r * 0.42, r * 0.9), Vector3(0.15, 0, -side * angry))


## Ring bands round an ellipsoid (a cheap tiger stripe: a thin slice of a
## slightly larger ellipsoid shows only where it pokes out of the body).
static func _bands(rig: MobRig, parent: Node3D, centre: Vector3, radii: Vector3, count: int, from_z: float, to_z: float, mat: Material, thick := 0.07) -> void:
	for i in count:
		var t := (float(i) + 0.5) / count
		var z := lerpf(from_z, to_z, t)
		var zz := clampf(z / maxf(radii.z, 0.001), -0.95, 0.95)
		var k := sqrt(1.0 - zz * zz)
		rig._ell(parent, mat, centre + Vector3(0, 0, z), Vector3(radii.x * k * 1.035, radii.y * k * 1.035, radii.z * thick), Vector3(0.12 * sin(i * 1.7), 0, 0))


# --- Quadruped -------------------------------------------------------------

static func _quadruped(rig: MobRig) -> void:
	var s := rig.shape
	var f := rig.features
	var B: Vector3 = s.get("body", Vector3(0.4, 0.4, 0.7))
	var H: Vector3 = s.get("head", Vector3(0.2, 0.2, 0.28))
	var snout: float = s.get("snout", 0.2)
	var ll: float = s.get("leg_len", 0.4)
	var lr: float = s.get("leg_r", 0.08)
	var body: Node3D = rig.pivots.get("body")
	var head: Node3D = rig.pivots.get("head")
	var jaw: Node3D = rig.pivots.get("jaw")
	if body == null or head == null:
		return
	var wool := "wool" in f
	var shell := "shell" in f
	var hoof := String(rig.def.get("feet", "hoof" if ("horns_curl" in f or "antlers" in f) else "paw")) == "hoof"
	var limb_mat: Material = rig.mat_belly if wool else rig.mat_skin

	# Muscle: shoulders and haunches give the body its weight.
	if not wool and not shell:
		for side in [-1.0, 1.0]:
			rig._ell(body, rig.mat_skin, Vector3(side * B.x * 0.5, B.y * 0.08, -B.z * 0.52), Vector3(B.x * 0.5, B.y * 0.68, B.z * 0.3))
			rig._ell(body, rig.mat_skin, Vector3(side * B.x * 0.48, B.y * 0.12, B.z * 0.55), Vector3(B.x * 0.52, B.y * 0.7, B.z * 0.34))
		# A ridge along the spine.
		rig._ell(body, rig.mat_skin, Vector3(0, B.y * 0.62, -B.z * 0.05), Vector3(B.x * 0.3, B.y * 0.42, B.z * 0.8))

	# Coat pattern.
	match pattern_of(rig.def):
		"stripes":
			var mm := _mark_mat(rig)
			for i in 6:
				var t := (float(i) + 0.5) / 6.0
				var z := lerpf(-B.z * 0.55, B.z * 0.7, t)
				var mi := rig._ell(body, mm, Vector3(0, B.y * 0.2, z), Vector3(B.x * 0.95, B.y * 0.85, B.z * 0.055), Vector3(0.25, 0, 0))
				mi.scale.x *= 1.0 - absf(t - 0.4) * 0.25
		"spots":
			var mm := _mark_mat(rig)
			rig._scatter(body, Vector3(0, 0, 0.05), B * 1.01, 14, func(par: Node3D, p: Vector3, n: Vector3) -> void:
				var r := B.x * rig._rng.randf_range(0.12, 0.22)
				var mi := rig._ell(par, mm, p, Vector3(r, r * 0.25, r * 0.8))
				mi.basis = Basis(Quaternion(Vector3.UP, n)) * Basis.from_scale(mi.scale), 0.15)

	# Face: brows, slit pupils, nostrils, teeth.
	var eye_at := Vector3(0, H.y * 0.3, -H.z * 0.62)
	var er := H.x * 0.16
	for side in [-1.0, 1.0]:
		_eye_detail(rig, head, eye_at + Vector3(side * H.x * 0.58, 0, 0), er, side, limb_mat, 0.25 if hoof else 0.45)
		rig._ell(head, rig.mat_dark, Vector3(side * H.x * 0.2, -H.y * 0.08, -H.z * 0.78 - snout * 0.95), Vector3(H.x * 0.07, H.y * 0.06, H.x * 0.05))
	if not hoof and jaw:
		var big := "teeth_big" in f
		var tip := -(H.z * 0.75 + snout * 0.85)
		for side in [-1.0, 1.0]:
			# Upper fangs (sabres when teeth_big), a row behind them.
			var fl := H.y * (1.0 if big else 0.42)
			rig._cone(head, Vector3(side * H.x * 0.32, -H.y * 0.42, tip * 0.92), Vector3(side * 0.08, -1, -0.15), H.x * 0.07 * (1.4 if big else 1.0), fl, _tooth_mat)
			for k in 3:
				var z := lerpf(tip * 0.78, tip * 0.45, k / 2.0)
				rig._cone(head, Vector3(side * H.x * 0.36, -H.y * 0.42, z), Vector3(0, -1, 0), H.x * 0.04, H.y * 0.18, _tooth_mat)
			# Lower teeth on the jaw.
			var jz := -(H.z * 0.4 + snout * 0.45)
			for k in 3:
				rig._cone(jaw, Vector3(side * H.x * 0.3, H.y * 0.12, jz * (1.6 - k * 0.3)), Vector3(0, 1, 0), H.x * 0.035, H.y * 0.15, _tooth_mat)
		# A rough lip line.
		rig._ell(head, rig.mat_dark, Vector3(0, -H.y * 0.38, tip * 0.65), Vector3(H.x * 0.55, H.y * 0.05, -tip * 0.38))

	# Feet: claws or split hooves.
	var hip_h := ll + B.y * 0.6 - B.y * 0.35
	var lo_len := hip_h * 0.48 - lr * 0.5
	for i in 4:
		var knee: Node3D = rig.pivots.get("leg%d_l" % i)
		if knee == null:
			continue
		var foot := Vector3(0, -lo_len - lr * 0.1, -lr * 0.35)
		if hoof:
			for side in [-1.0, 1.0]:
				rig._ell(knee, rig.mat_dark, foot + Vector3(side * lr * 0.38, -lr * 0.2, -lr * 0.25), Vector3(lr * 0.55, lr * 0.5, lr * 0.95))
			rig._ell(knee, limb_mat, Vector3(0, -lo_len * 0.82, lr * 0.2), Vector3(lr * 1.15, lr * 0.65, lr * 1.0))   # fetlock tuft
		else:
			for k in 3:
				var x := (k - 1) * lr * 0.62
				rig._cone(knee, foot + Vector3(x, -lr * 0.15, -lr * 1.15), Vector3(x * 0.6, -0.55, -1.0), lr * 0.24, lr * 1.05, rig.mat_detail)
		# Elbow/hock bulge.
		rig._ell(knee, limb_mat, Vector3(0, -lr * 0.2, 0), Vector3(lr * 1.3, lr * 1.2, lr * 1.35))

	# Tail tuft for short tails (furred, not plated).
	if not rig._tail.is_empty() and float(s.get("tail", 0.0)) < 0.8 and not ("seams" in f):
		var last: Node3D = rig.pivots.get(rig._tail[rig._tail.size() - 1])
		var seg_len := float(s.get("tail", 0.4)) / rig._tail.size()
		if last:
			rig._ell(last, rig.mat_detail, Vector3(0, 0, seg_len * 1.05), Vector3(B.x * 0.16, B.x * 0.16, seg_len * 0.7))


# --- Biped -----------------------------------------------------------------

static func _biped(rig: MobRig) -> void:
	var s := rig.shape
	var f := rig.features
	var T: Vector3 = s.get("torso", Vector3(0.4, 0.4, 0.3))
	var hr: float = s.get("head", 0.2)
	var ll: float = s.get("leg_len", 0.6)
	var lr: float = s.get("leg_r", 0.12)
	var ar: float = s.get("arm_r", 0.1)
	var fist: float = s.get("fist", 0.14)
	var rocky: bool = s.get("rocky", false)
	var armored := "armor" in f
	var torso: Node3D = rig.pivots.get("torso")
	var head: Node3D = rig.pivots.get("head")
	var jaw: Node3D = rig.pivots.get("jaw")
	if torso == null or head == null:
		return

	# Chest and gut: pecs and a few belly plates, so the torso is not a ball.
	if not armored and not rocky:
		for side in [-1.0, 1.0]:
			rig._ell(torso, rig.mat_skin, Vector3(side * T.x * 0.42, T.y * 1.28, -T.z * 0.55), Vector3(T.x * 0.5, T.y * 0.36, T.z * 0.48), Vector3(0.2, 0, 0))
		for k in 3:
			for side in [-1.0, 1.0]:
				rig._ell(torso, rig.mat_belly, Vector3(side * T.x * 0.17, T.y * (0.95 - k * 0.24), -T.z * 0.88), Vector3(T.x * 0.16, T.y * 0.1, T.z * 0.12))
		# Collarbone/trapezius hump.
		rig._ell(torso, rig.mat_skin, Vector3(0, T.y * 1.62, T.z * 0.05), Vector3(T.x * 0.9, T.y * 0.28, T.z * 0.7))

	# Bark: plated, cracked skin on trunk and limbs.
	if "bark" in f:
		var bark := ArtStyle.creature(rig.def.colors.get("detail", Color(0.35, 0.26, 0.18)), {"paint_strength": 0.35, "paint_scale": 3.0, "rim_strength": 0.25})
		bark.next_pass = ArtStyle.outline(1.6)
		rig._scatter(torso, Vector3(0, T.y * 1.0, 0), T * 1.04, 16, func(par: Node3D, p: Vector3, n: Vector3) -> void:
			var mi := rig._add(par, MobRig.box_mesh(), bark, p, Vector3(T.x * 0.3, T.y * 0.42, T.x * 0.08))
			mi.basis = Basis(Quaternion(Vector3.BACK, n)).rotated(n, rig._rng.randf_range(-0.3, 0.3)) * Basis.from_scale(mi.scale), -0.8)
		for sk in ["l", "r"]:
			for key in ["arm_", "elbow_", "thigh_", "knee_"]:
				var piv: Node3D = rig.pivots.get(key + sk)
				if piv:
					var is_arm: bool = key.begins_with("arm") or key.begins_with("elbow")
					var r: float = (ar if is_arm else lr) * 1.25
					var seg_len: float = (float(s.get("arm_len", 0.8)) if is_arm else ll) * 0.5
					for k in 3:
						var a := TAU * k / 3.0 + 0.4
						rig._add(piv, MobRig.box_mesh(), bark, Vector3(cos(a) * r * 0.75, -seg_len * 0.5, sin(a) * r * 0.75), Vector3(r * 0.7, seg_len * 0.75, r * 0.3), Vector3(0, -a, 0))

	# Face (not under a helm).
	if not armored:
		var er := hr * 0.15
		var brow: Material = rig.mat_skin if not rocky else rig.mat_detail
		for side in [-1.0, 1.0]:
			_eye_detail(rig, head, Vector3(side * hr * 0.38, hr * 0.62, -hr * 0.98), er, side, brow, 0.5)
		if jaw and not rocky and not ("cap" in f):
			for side in [-1.0, 1.0]:
				# Tusks up from the jaw, small teeth down from the lip.
				rig._cone(jaw, Vector3(side * hr * 0.32, hr * 0.12, -hr * 0.85), Vector3(side * 0.25, 1, -0.2), hr * 0.07, hr * 0.38, _tooth_mat)
				rig._cone(head, Vector3(side * hr * 0.14, hr * 0.12, -hr * 1.02), Vector3(0, -1, 0), hr * 0.04, hr * 0.14, _tooth_mat)
	else:
		# A glow behind the visor slit.
		rig._add(head, MobRig.box_mesh(), rig.mat_eye, Vector3(0, hr * 0.62, -hr * 1.2), Vector3(hr * 1.0, hr * 0.06, hr * 0.06))

	# Feet: toes with claws (not for armoured greaves or root feet).
	for sk in ["l", "r"]:
		var knee: Node3D = rig.pivots.get("knee_" + sk)
		if knee == null:
			continue
		var foot := Vector3(0, -ll * 0.5 - lr * 0.3, -lr * 0.6)
		if not armored and not ("roots" in f):
			for k in 3:
				var x := (k - 1) * lr * 0.55
				rig._cone(knee, foot + Vector3(x, -lr * 0.25, -lr * 1.7), Vector3(x * 0.5, -0.4, -1), lr * 0.2, lr * 0.8, rig.mat_detail)
		if armored:
			rig._ell(knee, rig.mat_dark, foot + Vector3(0, -lr * 0.1, -lr * 0.4), Vector3(lr * 1.35, lr * 0.55, lr * 2.2))

	# Fingers on bare hands (blade/hammer hands keep a fist).
	for sk in ["l", "r"]:
		var hand: Node3D = rig.pivots.get("hand_" + sk)
		if hand == null or "claws_hand" in f or "roots" in f:
			continue
		if sk == "r" and ("blade" in f or "hammer" in f):
			continue
		if sk == "l" and "shield" in f:
			continue
		for k in 3:
			rig._seg(hand, Vector3((k - 1) * fist * 0.42, -fist * 0.55, -fist * 0.45), Vector3((k - 1) * fist * 0.5, -fist * 1.15, -fist * 0.75), fist * 0.16, rig.mat_skin if not rocky else rig.mat_detail)

	# Shoulder spikes.
	if "spikes" in f:
		for sk in ["l", "r"]:
			var sh: Node3D = rig.pivots.get("arm_" + sk)
			var sgn := 1.0 if sk == "r" else -1.0
			if sh:
				for k in 3:
					rig._cone(sh, Vector3(sgn * ar * 0.6, ar * (0.7 + k * 0.1), (k - 1) * ar * 0.7), Vector3(sgn * 0.6, 1, (k - 1) * 0.3), ar * 0.35, ar * (1.6 - absf(k - 1) * 0.5), rig.mat_detail)

	# A belt and a hanging cloth for the lizardfolk and other tribes.
	if "cape" in f and not armored:
		var hips: Node3D = rig.pivots.get("hips")
		if hips:
			rig._ell(hips, rig.mat_detail, Vector3(0, T.y * 0.2, 0), Vector3(T.x * 0.85, T.y * 0.12, T.z * 0.85))
			var cl := ArtStyle.creature_cloth(rig.def.colors.get("cape", Color(0.5, 0.3, 0.2)), Color(0.85, 0.66, 0.3), {"flutter_strength": 0.06})
			var flap := rig._add(hips, MobRig.box_mesh(), cl, Vector3(0, -T.y * 0.25, -T.z * 0.75), Vector3(T.x * 0.7, T.y * 0.8, 0.01))
			flap.rotation.x = 0.1

	# A round shield on the off hand.
	if "shield" in f:
		var hand_l: Node3D = rig.pivots.get("hand_l")
		if hand_l:
			var metal: Color = rig.def.colors.get("metal", Color(0.4, 0.4, 0.44))
			var face_c: Color = rig.def.colors.get("cape", metal.darkened(0.2))
			var wood := ArtStyle.creature(face_c, {"paint_strength": 0.25, "rim_strength": 0.4})
			wood.next_pass = ArtStyle.outline(1.8)
			var rim := ArtStyle.creature(metal, {"specular_strength": 0.9, "specular_glossiness": 48.0, "rim_strength": 0.55})
			rim.next_pass = ArtStyle.outline(1.6)
			var sr := T.x * 1.25
			var sh := Node3D.new()
			sh.name = "Shield"
			sh.position = Vector3(-fist * 0.4, 0, -fist * 0.9)
			sh.rotation = Vector3(0, 0.25, 0)
			hand_l.add_child(sh)
			rig._ell(sh, wood, Vector3.ZERO, Vector3(sr, sr * 1.15, sr * 0.12))
			rig._add(sh, MobRig.sphere_mesh(), rim, Vector3(0, 0, -sr * 0.03), Vector3(sr * 1.04, sr * 1.19, sr * 0.08))
			rig._ell(sh, rim, Vector3(0, 0, -sr * 0.12), Vector3.ONE * sr * 0.28)
			rig._ell(sh, rig.mat_glow if rig.def.colors.has("glow") else rig.mat_detail, Vector3(0, sr * 0.55, -sr * 0.1), Vector3(sr * 0.12, sr * 0.3, sr * 0.04))
			rig.pivots["shield"] = sh


# --- Arachnid --------------------------------------------------------------

static func _arachnid(rig: MobRig) -> void:
	var s := rig.shape
	var f := rig.features
	var th: float = s.get("thorax", 0.3)
	var A: Vector3 = s.get("abdomen", Vector3(0.4, 0.35, 0.5))
	var F: float = s.get("femur", 0.5)
	var lr: float = s.get("leg_r", 0.05)
	var flat: bool = s.get("flat", false)
	var body: Node3D = rig.pivots.get("body")
	var head: Node3D = rig.pivots.get("head")
	var abd: Node3D = rig.pivots.get("abdomen")
	if body == null:
		return
	# Carapace plate and a ridge on the thorax.
	rig._ell(body, rig.mat_detail, Vector3(0, th * 0.3, 0), Vector3(th * 0.85, th * 0.35, th * 0.95))
	rig._ell(body, rig.mat_skin, Vector3(0, th * 0.55, 0), Vector3(th * 0.18, th * 0.12, th * 0.8))
	# Chelicerae under the fangs.
	if head:
		for side in [-1.0, 1.0]:
			rig._ell(head, rig.mat_skin, Vector3(side * th * 0.2, -th * 0.12, -th * 0.35), Vector3(th * 0.16, th * 0.2, th * 0.18))
		rig._ell(head, rig.mat_detail, Vector3(0, th * 0.3, -th * 0.05), Vector3(th * 0.5, th * 0.2, th * 0.4))
	# Abdomen bands (or a sheen on crystal crawlers).
	if abd and pattern_of(rig.def) == "bands" and not ("crystals" in f):
		var mm := _mark_mat(rig)
		if flat:
			pass  # the scorpion tail segments already read as bands
		else:
			_bands(rig, abd, Vector3(0, A.y * 0.3, A.z * 0.9), A, 4, -A.z * 0.55, A.z * 0.75, mm, 0.08)
	# Leg spines and joint bands.
	for L: Array in rig._legs:
		var key: String = L[0]
		var hip: Node3D = rig.pivots.get(key + "_h")
		var knee: Node3D = rig.pivots.get(key + "_k")
		if hip:
			for k in 2:
				rig._cone(hip, Vector3(F * (0.35 + k * 0.3), lr * 0.9, 0), Vector3(0.3, 1, 0), lr * 0.35, lr * 2.2, rig.mat_detail)
		if knee:
			rig._ell(knee, rig.mat_detail, Vector3(lr * 3.5, 0, 0), Vector3(lr * 0.9, lr * 1.35, lr * 1.35))
	# Mantis scythes on the fore-claws.
	if "scythes" in f:
		var cm: Material = rig.crystal_mat(rig.def.colors.get("detail", Color(0.7, 0.9, 1.0))) if "crystals" in f else rig.mat_detail
		for sk in ["l", "r"]:
			var pin: Node3D = rig.pivots.get("pincer_" + sk)
			var sgn := 1.0 if sk == "r" else -1.0
			if pin == null:
				continue
			var blade := Node3D.new()
			blade.name = "Scythe"
			pin.add_child(blade)
			blade.position = Vector3(0, th * 0.1, -th * 0.5)
			# A long curved blade from three tapering slabs.
			var prev := Vector3.ZERO
			for k in 4:
				var t := float(k + 1) / 4.0
				var p := Vector3(sgn * th * 0.1 * t, -th * 0.9 * t * t, -th * 1.6 * t + th * 0.6 * t * t)
				var seg := rig._seg(blade, prev, p, th * (0.09 - k * 0.018), cm)
				seg.scale = Vector3(1.0, 1.0, 0.35)
				prev = p
			rig._cone(blade, prev, Vector3(0, -1, 0.5), th * 0.04, th * 0.35, cm)


# --- Serpent ---------------------------------------------------------------

static func _serpent(rig: MobRig) -> void:
	var s := rig.shape
	var r: float = s.get("radius", 0.2)
	var sp: float = s.get("spacing", 0.4)
	var head: Node3D = rig.pivots.get("head")
	if head:
		# Brow scales over the eyes, heat pits, a pair of long fangs.
		for side in [-1.0, 1.0]:
			_eye_detail(rig, head, Vector3(side * r * 0.75, r * 0.4, -r * 1.0), r * 0.2, side, rig.mat_detail, 0.5)
			rig._ell(head, rig.mat_dark, Vector3(side * r * 0.5, r * 0.05, -r * 1.9), Vector3(r * 0.08, r * 0.06, r * 0.05))
			rig._cone(head, Vector3(side * r * 0.42, -r * 0.3, -r * 1.65), Vector3(0, -1, -0.2), r * 0.08, r * 0.55, _tooth_mat)
		rig._ell(head, rig.mat_detail, Vector3(0, r * 0.62, -r * 0.6), Vector3(r * 0.75, r * 0.2, r * 1.1))
	# Belly scutes and back scales on every segment.
	var mm := _mark_mat(rig)
	var keys: Array = ["mid"]
	keys.append_array(rig._front)
	keys.append_array(rig._segments)
	var i := 0
	for key in keys:
		var seg: Node3D = rig.pivots.get(key)
		if seg == null:
			continue
		var rr := r
		if key.begins_with("b"):
			rr = r * (1.0 - float(int(key.substr(1)) + 1) / (rig._segments.size() + 1) * 0.85)
		if not ("legs" in rig.features):
			rig._ell(seg, rig.mat_belly, Vector3(0, -rr * 0.62, 0), Vector3(rr * 0.75, rr * 0.18, sp * 0.3))
		if i % 2 == 1 and pattern_of(rig.def) == "bands":
			rig._ell(seg, mm, Vector3.ZERO, Vector3(rr * 1.03, rr * 0.93, sp * 0.18))
		# A pair of side scales.
		for side in [-1.0, 1.0]:
			rig._ell(seg, rig.mat_skin, Vector3(side * rr * 0.62, rr * 0.35, 0), Vector3(rr * 0.42, rr * 0.3, sp * 0.45))
		i += 1


# --- Blob ------------------------------------------------------------------

static func _blob(rig: MobRig) -> void:
	var R: float = rig.shape.get("radius", 0.5)
	var body: Node3D = rig.pivots.get("body")
	var face: Node3D = rig.pivots.get("face")
	if body == null:
		return
	# A glowing heart showing through, drips around the base.
	var c: Dictionary = rig.def.colors
	if "core" in rig.features or c.has("glow") or "bubbles" in rig.features:
		var core := ArtStyle.glow(c.get("glow", c.get("eye", Color(1, 0.8, 0.4))), 1.6)
		rig._ell(body, core, Vector3(0, R * 0.05, R * 0.15), Vector3.ONE * R * 0.38)
	for k in 7:
		var a := TAU * k / 7.0 + 0.3
		rig._ell(body, rig.mat_skin, Vector3(cos(a) * R * 0.88, -R * 0.72, sin(a) * R * 0.88), Vector3(R * 0.22, R * 0.2, R * 0.22))
	if face:
		for side in [-1.0, 1.0]:
			_eye_detail(rig, face, Vector3(side * R * 0.32, R * 0.22, -R * 0.02), R * 0.14, side, rig.mat_skin, 0.4)


# --- Flyer -----------------------------------------------------------------

static func _flyer(rig: MobRig) -> void:
	var style: String = rig.shape.get("style", "bird")
	var B: Vector3 = rig.shape.get("body", Vector3(0.2, 0.2, 0.4))
	var body: Node3D = rig.pivots.get("body")
	if body == null or style == "orb":
		return
	# Talons hanging under the body.
	for side in [-1.0, 1.0]:
		var at := Vector3(side * B.x * 0.4, -B.y * 0.85, B.z * 0.1)
		rig._seg(body, Vector3(side * B.x * 0.35, -B.y * 0.5, B.z * 0.05), at, B.x * 0.08, rig.mat_detail)
		for k in 3:
			rig._cone(body, at, Vector3((k - 1) * 0.5, -0.6, -1.0), B.x * 0.05, B.x * 0.35, rig.mat_dark)
	if style == "bird":
		# A crest of plumes.
		var head: Node3D = rig.pivots.get("head")
		var par: Node3D = head if head else body
		for k in 3:
			rig._cone(par, Vector3(0, B.y * 0.4, B.z * 0.1 + k * B.z * 0.08), Vector3(0, 0.6, 1), B.x * 0.08, B.y * (1.0 - k * 0.2), rig.mat_detail)

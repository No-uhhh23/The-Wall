class_name SecretBuilder
extends RefCounted
## Builds the stone, rock and dressing of one hidden place with TownMesh (one
## mesh and one static body per place). Moving parts (chests, doors, lids,
## puzzle pieces) are made by SecretPlace; this returns where they go.
##
## Forms (SecretCatalog "form"):
##   grotto     a rock mound with a passage into a domed chamber ("deep":
##              a bigger cavern with stalagmites and two side chests). The mouth
##              is sealed per "seal": cracked (break it), illusory (walk
##              through the rock), falls (behind a waterfall), moon (opens at
##              night), open.
##   ring       a ruined round platform with a casket on a dais, ringed by the
##              puzzle pieces (braziers, bells, statues, runes).
##   spire      a rock pillar with footholds spiralling up to a nest.
##   buried     a cairn, a marker and a patch of dug earth.
##   vault      a big grotto with a carved facade, warden statues and seven
##              sigil sockets over a sealed door.
##   shelf      (outpost) steps down the cliff behind the stream's waterfall.
##   crack      (outpost) a crevice of fallen slabs at the foot of the Wall.
##   moonstone  (outpost) a tablet by the Moonwell that shows a chart at night.
##
## Local frame: the place root sits on the ground, the way in is along +Z.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
const Falls := preload("res://scripts/beyond/falls.gd")
const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
var tm := TownMesh.new()
var fine := TownMesh.new()   # goods, pots and plants: the town's own way of drawing them
var outcrops: Array = []     # the big rocks of the land round it: the same
var drips: Array = []        # dripstone: [foot, length, 1 stands or -1 hangs]
var loose: Array = []        # stones nobody cut: [position, size, BeyondRocks.Cut]
var rng := RandomNumberGenerator.new()
var root: Node3D
var def: Dictionary
var th: Dictionary
var ground: Callable      # world (x, z) -> y
var probe: Callable       # world from, world to -> Vector3 hit or null (outpost only)
var anchors := {}
var _lights: Array = []   # [local pos, colour, range, energy]
var _noise := FastNoiseLite.new()


static func build(node: Node3D, place: Dictionary, ground_fn: Callable, seed_value: int, probe_fn: Callable = Callable()) -> Dictionary:
	var b := SecretBuilder.new()
	b.root = node
	b.def = place
	b.th = SecretCatalog.theme(place.get("theme", "vale"))
	b.ground = ground_fn
	b.probe = probe_fn
	b.rng.seed = seed_value
	b._noise.seed = seed_value
	b._noise.frequency = 0.35
	match String(place.form):
		"grotto":
			if place.get("deep", false):
				await b._grotto(7.6, 1.6, String(place.get("seal", "open")), true)
				await b._beside(func() -> void: await b._cavern_extras(Vector3(0, 0, -3.0), 7.6), "secret: cavern extras")
			else:
				await b._grotto(5.6, 1.35, String(place.get("seal", "open")))
		"ring": await b._ring()
		"spire": await b._beside(b._spire, "secret: spire")
		"buried":
			await b._beside(b._buried, "secret: buried")
			for m in b._dug:
				if is_instance_valid(node):
					SecretShapes.lay_earth(node, m)
				await Pace.rest("secret: earth")
		"vault": await b._vault()
		"shelf": await b._shelf()
		"crack": await b._crack()
		"moonstone": await b._moonstone()
	await Pace.rest("secret: shaped")
	if not is_instance_valid(node):
		return b.anchors
	b.tm.one_shadow = true
	await SecretMats.commit_beside(b.tm, node, "Stone")
	if not is_instance_valid(node):
		return b.anchors
	await Pace.rest("secret: stone mesh")
	if not is_instance_valid(node):
		return b.anchors
	await b._pots(node)
	if not is_instance_valid(node):
		return b.anchors
	await b.fine.commit_paced(node, "Fine", false, 45.0)
	await Pace.rest("secret: fine mesh")
	# loose stones, outcrops and dripstone are worked out on a worker (their
	# level-of-detail meshes were the longest single piece of a secret place)
	var theme := String(place.get("theme", "vale"))
	var made: Array = [null, null, null]
	var lists: Array = [b.loose, b.outcrops, b.drips]
	var rng := b.rng
	if not (b.loose.is_empty() and b.outcrops.is_empty() and b.drips.is_empty()):
		await Pace.on_worker(func() -> void:
			if not lists[0].is_empty():
				made[0] = SecretShapes.stones_mesh(lists[0], rng)
			if not lists[1].is_empty():
				made[1] = SecretShapes.stones_mesh(lists[1], rng)
			if not lists[2].is_empty():
				made[2] = SecretShapes.dripstone_mesh(lists[2], rng), "secret: stones", false, node.get_instance_id())
	if not is_instance_valid(node):
		return b.anchors
	if made[0]:
		SecretShapes._add(node, made[0], SecretShapes.material("wall", ""), "Stones")
	if made[1]:
		SecretShapes._add(node, made[1], SecretShapes.material("outcrop", theme), "Outcrops")
	if made[2]:
		SecretShapes._add(node, made[2], SecretShapes.material("wall", theme), "Dripstone")
	for l in b._lights:
		var light := OmniLight3D.new()
		light.position = l[0]
		light.light_color = l[1]
		light.omni_range = l[2]
		light.light_energy = l[3]
		light.distance_fade_enabled = true
		light.distance_fade_begin = 90.0
		light.distance_fade_length = 30.0
		node.add_child(light)
	return b.anchors


var _where := Transform3D()      # where the root stands, for a worker that may not ask it


## Runs a piece that only draws into tm, fine and the lists beside the game. In
## the outpost the ground is felt for with rays, which must stay on this thread.
func _beside(piece: Callable, label: String) -> void:
	if probe.is_valid():
		await piece.call()
		return
	if is_instance_valid(root) and root.is_inside_tree():
		_where = root.global_transform
	await Pace.on_worker(piece, label, false, get_instance_id())


## The pots of `fine`, turned on a worker (the largest piece of the small goods).
func _pots(node: Node3D) -> void:
	TownMats.get_mat("pottery")
	await fine.pottery.flush(node, "Fine")
	await Pace.rest("secret: pots in")


## Ground under a local point, relative to the root.
func _g(x: float, z: float) -> float:
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		if not is_instance_valid(root) or not root.is_inside_tree():
			return 0.0 # the place was left mid-build; this work is thrown away
		_where = root.global_transform
	var w := _where * Vector3(x, 0, z)
	return float(ground.call(w.x, w.z)) - _where.origin.y


func _rock(p: Vector3, s: Vector3, mat: String = "", rough := 0.3) -> void:
	_crag(p, s, mat if mat != "" else String(th.rock), rough)


## A block of rock: broken along a few planes, its edges worn round, bent by
## noise, the bottom a little flat. `rough` below 0.15 is a smooth mound.
func _crag(c: Vector3, r: Vector3, mat: String, rough := 0.3, sides := 18, rings := 12) -> void:
	if mat == "nature_rock" and tm.xf == Transform3D():
		var tall := r.y > maxf(r.x, r.z) * 1.2
		outcrops.append([c, r * 1.12, BeyondRocks.Cut.SPLIT if tall or outcrops.size() % 3 else BeyondRocks.Cut.WORN])
		return
	var flat_y := -r.y * 0.6
	var cuts: Array[Plane] = []
	if rough >= 0.12:
		var seed_at := tm.xf * c
		for k in 8:
			var n := Vector3(_noise.get_noise_2d(seed_at.x * 3.0 + k * 31.0, seed_at.z * 3.0), _noise.get_noise_2d(seed_at.z * 3.0 + k * 47.0, seed_at.y * 3.0) * 0.8,
					_noise.get_noise_2d(seed_at.y * 3.0 - k * 59.0, seed_at.x * 3.0))
			if n.length() > 0.02:
				cuts.append(Plane(n.normalized(), 0.68 + 0.26 * absf(sin(seed_at.x * 1.7 + k * 2.4))))
	var pts := PackedVector3Array()
	for i in rings + 1:
		var phi := PI * float(i) / rings
		for j in sides:
			var a := TAU * j / sides
			var n := Vector3(sin(phi) * cos(a), cos(phi), sin(phi) * sin(a))
			var sum := exp(-9.0 * 1.1)
			for cut in cuts:
				var along := n.dot(cut.normal)
				if along > 0.05:
					sum += exp(-9.0 * cut.d / along)
			var k := 1.0 if cuts.is_empty() else -log(sum) / 9.0
			var q := n * r * k
			var w := tm.xf * (c + q)
			q *= 1.0 + _noise.get_noise_3dv(w * 0.3) * rough * 1.6 + _noise.get_noise_3dv(w * 1.3) * rough * 0.25
			if q.y < flat_y:
				q.y = flat_y + (q.y - flat_y) * 0.25
			pts.append(c + q)
	var nrm := PackedVector3Array()
	nrm.resize(pts.size())
	for i in rings + 1:
		for j in sides:
			var east := pts[i * sides + (j + 1) % sides] - pts[i * sides + posmod(j - 1, sides)]
			var south := pts[mini(i + 1, rings) * sides + j] - pts[maxi(i - 1, 0) * sides + j]
			var n := east.cross(south)
			if i == 0 or i == rings or n.length_squared() < 1e-10:
				n = Vector3(0, 1.0 if i < rings / 2 else -1.0, 0)
			elif n.dot(pts[i * sides + j] - c) < 0.0:
				n = -n
			nrm[i * sides + j] = n.normalized()
	for i in rings:
		for j in sides:
			var a := i * sides + j
			var b := i * sides + (j + 1) % sides
			tm.quad(pts[a], pts[b], pts[b + sides], pts[a + sides], mat, [], [nrm[a], nrm[b], nrm[b + sides], nrm[a + sides]])


func _ftri(a: Vector3, b: Vector3, d: Vector3, centre: Vector3, mat: String) -> void:
	var fn := (b - a).cross(d - a)
	if fn.length_squared() < 1e-10:
		return
	fn = fn.normalized()
	if fn.dot((a + b + d) / 3.0 - centre) < 0.0:
		fn = -fn
	tm.tri(a, b, d, mat, [], [fn, fn, fn])


func _shape_box(c: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	tm.add_shape(TownMesh.box_shape(size), Transform3D(Basis(Vector3.UP, yaw), c))


## A walkable slab from a to b (centres of its top edge ends), width w.
func _ramp(a: Vector3, b: Vector3, w: float, mat: String, thick := 0.5) -> void:
	var d := b - a
	var flat := Vector3(d.x, 0, d.z)
	var length := d.length()
	if length < 0.05:
		return
	var yaw := atan2(flat.x, flat.z)
	var pitch := -atan2(d.y, flat.length())
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var c := (a + b) * 0.5 - basis.y * thick * 0.5
	tm.push(Transform3D(basis, c))
	tm.box(Vector3.ZERO, Vector3(w, thick, length + 0.1), mat)
	tm.pop()


func _light(p: Vector3, energy := 1.6, rng_m := 10.0, col: Variant = null) -> void:
	_lights.append([p, col if col is Color else th.light, rng_m, energy])


## The region's sign, cut in a face that looks along +Z and still alight.
func _glyph(c: Vector3, r: float, mat: String) -> void:
	SecretShapes.sign_at(tm, c, r, _sign(), mat)


func _sign() -> int:
	return SecretShapes.SIGNS.get(String(def.get("theme", "vale")), 9)


func _cut(key := "") -> String:
	return Stones.cut_key(key if key != "" else String(th.stone))


# --- Grotto ------------------------------------------------------------------

## Rock mound with an inner chamber of radius R round C = (0, 0, -3) and a
## passage along +Z of half-width hw. Anchors: chest, inner, mouth, approach.
func _grotto(R: float, hw: float, seal: String, big := false) -> void:
	var C := Vector3(0, 0, -3.0)
	var rock := String(th.rock)
	var mouth_z := C.z + R + 6.0
	var top := 5.2 if not big else 6.4
	# sit the floor on the highest ground under the chamber and passage
	var lift := -INF
	for k in 12:
		await Pace.rest("secret: grotto")
		var a := TAU * k / 12.0
		lift = maxf(lift, _g(C.x + sin(a) * (R + 0.5), C.z + cos(a) * (R + 0.5)))
	lift = maxf(lift, _g(0, mouth_z - 1.0))
	root.position.y += maxf(lift - 0.15, 0.0)
	# floor with a skirt down into the hill, in the land's own rock: on a steep
	# slope it shows beside the steps
	tm.cyl(C + Vector3(0, -4.0, 0), R + 0.9, 3.8, _outcrop_mat(), 20)
	var under := CylinderShape3D.new()
	under.radius = R + 0.9
	under.height = 4.0
	tm.add_shape(under, Transform3D(Basis(), C + Vector3(0, -1.9, 0)))
	tm.box(Vector3(0, -2.2, (C.z + R + mouth_z) * 0.5), Vector3(hw * 2.0 + 1.2, 4.0, mouth_z - C.z - R + 1.0), _outcrop_mat(), Vector3.ZERO, false)
	_shape_box(Vector3(0, -1.9, (C.z + R + mouth_z) * 0.5), Vector3(hw * 2.0 + 1.2, 4.0, mouth_z - C.z - R + 1.0))
	# the rock inside: one skin round chamber and passage, and a floor of earth
	await SecretShapes.cave(root, C, R, top, hw, mouth_z, _noise.seed, String(def.get("theme", "vale")), _g, not probe.is_valid())
	var n := 16
	for k in n:
		var a := TAU * k / n
		if absf(wrapf(a, -PI, PI)) < 0.42:
			continue
		_shape_box(C + Vector3(sin(a), 0, cos(a)) * (R + 1.5) + Vector3(0, 3.0, 0), Vector3(3.6, 7.0, 2.2), a)
	await Pace.rest("secret: grotto")
	await SecretShapes.flags(tm, Vector3(0, 0, mouth_z + 0.6), C + Vector3(0, 0, -R + 4.4), hw * 1.35, _cut(), rng, func(_x: float, _z: float) -> float: return 0.09)
	await Pace.rest("secret: grotto")
	for k in 16:      # what has come down from the roof
		var a := TAU * (k + rng.randf()) / 16.0
		if absf(wrapf(a, -PI, PI)) < 0.5:
			continue
		var d := Vector3(sin(a), 0, cos(a)) * (R - rng.randf_range(-0.2, 0.7))
		var sz := rng.randf_range(0.14, 0.42)
		loose.append([C + d + Vector3(0, 0.1, 0), Vector3(sz * 1.3, sz, sz), BeyondRocks.Cut.SPLIT])
	# the hill over it all: one sweep of land with rock breaking through
	await _knoll(C, R, top, mouth_z, hw)
	await _beside(_grotto_face.bind(C, R, top, mouth_z, hw, seal), "secret: grotto face")
	# illusory seal: rock that looks solid and isn't (no collision)
	if seal == "illusory":
		var fake := TownMesh.new()
		var old := tm
		tm = fake
		var skin := _outcrop_mat()      # the very rock beside it
		for sx in [-1.0, 0.0, 1.0]:
			await Pace.rest("secret: grotto")
			_crag(Vector3(sx * hw * 0.9, 1.7 + absf(sx) * 0.3, mouth_z + 0.7), Vector3(hw * 0.95, 2.4, 1.1), skin, 0.3)
		_crag(Vector3(0.2, 3.6, mouth_z + 0.8), Vector3(hw + 1.2, 1.2, 1.2), skin, 0.34)
		_crag(Vector3(-hw * 0.4, 0.5, mouth_z + 1.5), Vector3(hw * 0.7, 0.8, 0.6), skin, 0.34)
		if th.dress in ["mushrooms", "ivy", "mire", "heather"]:
			for k in 26:      # ivy hanging over it
				var x := rng.randf_range(-hw - 0.6, hw + 0.6)
				fine.herb("ivy", Vector3(x, rng.randf_range(1.9, 4.2) - absf(x) * 0.25, mouth_z + 1.85 - absf(x) * 0.12), rng.randf_range(1.1, 1.8), rng.randfn(0, 0.35))
		await Pace.rest("secret: grotto")
		if is_instance_valid(root):
			SecretMats.commit(fake, root, "Illusion", true)
		tm = old
	elif seal == "falls":
		await _falls(Vector3(0, top + 3.6, mouth_z + 1.4), hw * 2.0 + 2.4, top + 3.6 - 0.05)
		_basin(Vector3(0, 0, mouth_z + 3.0), 3.3)


## The rock and the worn door at the mouth, what grows on the hill, the way up to
## it and what stands inside.
func _grotto_face(C: Vector3, R: float, top: float, mouth_z: float, hw: float, seal: String) -> void:
	# broken rock either side of the mouth
	var pz := C.z + R - 0.4
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: grotto")
		_crag(Vector3(sx * (hw + 2.9), 2.0, mouth_z - 1.2), Vector3(2.2, 3.0, 1.9), _outcrop_mat(), 0.3)
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: grotto")
		_shape_box(Vector3(sx * (hw + 1.4), 2.5, (pz + mouth_z) * 0.5), Vector3(2.0, 5.0, mouth_z - pz + 1.0))
	# vegetation / snow on the mound
	await _mound_dressing(C, R, top)
	# carved door frame at the mouth (old, worn)
	var st := String(th.stone)
	var fz := mouth_z + 0.2
	if seal != "illusory" and seal != "sigils":
		# a worn portal of dressed stones: jambs laid block on block, a heavy
		# lintel, a capstone, every stone a little off true
		for sx in [-1.0, 1.0]:
			await Pace.rest("secret: grotto door")
			tm.push(Transform3D(Basis(Vector3.FORWARD, sx * -0.04), Vector3(sx * (hw + 0.45), 0, fz)))
			tm.hewn(Vector3(0, 1.85, 0), Vector3(0.95, 3.7, 1.05), st, Vector3.ZERO, false, 0.15)
			_glyph(Vector3(0, 2.3, 0.56), 0.2, String(th.glow))
			tm.pop()
			tm.hewn(Vector3(sx * (hw + 0.45), 0.12, fz + 0.1), Vector3(1.3, 0.34, 1.35), st, Vector3(0, sx * 3.0, 0), false)
			_shape_box(Vector3(sx * (hw + 0.45), 1.85, fz), Vector3(0.95, 3.7, 1.05))
		await Pace.rest("secret: grotto")
		tm.hewn(Vector3(0, 3.98, fz + 0.05), Vector3(hw * 2.0 + 2.6, 0.62, 1.25), st, Vector3(0, 0, 1.5), true)
		tm.hewn(Vector3(0, 4.55, fz - 0.2), Vector3(hw * 2.0 + 1.2, 0.5, 0.95), st, Vector3(0, 0, -2.0), false, 0.3)
		_glyph(Vector3(0, 3.98, fz + 0.72), 0.24, String(th.glow))
	# approach ramp down to the ground outside
	await Pace.rest("secret: grotto door")
	var gz := _g(0, mouth_z + 4.5)
	if gz < -0.25 and seal == "sigils":
		var steps := ceili(absf(gz) / 0.32)
		for k in steps:
			await Pace.rest("secret: grotto steps")
			var y := -0.32 * (k + 1)
			tm.hewn(Vector3(rng.randf_range(-0.1, 0.1), y + 0.16 - 0.3, mouth_z + 2.9 + k * 0.62), Vector3(hw * 2.0 + 1.6 - k * 0.1, 0.6, 0.7), "ancient", Vector3(0, rng.randf_range(-1.5, 1.5), 0), true, 0.15)
	else:
		# worn steps, or a few stones across level ground; what you walk on is
		# the plain ramp under them
		var far := mouth_z + 4.5 + maxf(-gz, 0.0) * 1.2
		var steps := maxi(ceili(maxf(-gz, 0.0) / 0.26), 4)
		if gz < -0.25:
			var a := Vector3(0, 0.05, mouth_z + 0.4)
			var b := Vector3(0, gz + 0.05, far)
			var sh: Variant = TownMesh.box_shape(Vector3(hw * 2.0 + 0.6, 0.5, a.distance_to(b) + 0.1))
			var tilt := Basis(Vector3.RIGHT, atan2(a.y - b.y, b.z - a.z))
			tm.add_shape(sh, Transform3D(tilt, (a + b) * 0.5 - tilt.y * 0.25), "stone")
		for k in steps:
			await Pace.rest("secret: grotto steps")
			var t := (k + 0.5) / steps
			var z := lerpf(mouth_z + 0.5, far, t)
			var y := lerpf(0.05, gz + 0.05, t) if gz < -0.25 else _g(0, z) + 0.05
			var run := (far - mouth_z - 0.5) / steps
			var cut := rng.randf_range(-0.35, 0.35)
			for half in [-1.0, 1.0]:
				var w: float = hw + 0.25 + half * cut
				Stones.block(tm, Vector3(half * w * 0.5 + cut * 0.5 + rng.randfn(0, 0.05), y - 0.22, z + rng.randfn(0, 0.04)), Vector3(w - 0.05, 0.55, minf(run * 1.12, 1.1)), _cut(), Vector3(rng.randfn(0, 1.2), rng.randfn(0, 3.0), rng.randfn(0, 1.2)), 3, 0.08)
		for k in 12:      # and stones to hold the bank up
			var side := -1.0 if k % 2 == 0 else 1.0
			var t := (k + rng.randf()) / 12.0
			var q := Vector3(side * (hw + rng.randf_range(0.3, 0.9)), 0, lerpf(mouth_z + 1.0, far + 0.6, t))
			q.y = minf(lerpf(-0.1, gz, t), _g(q.x, q.z) + 0.6) if gz < -0.25 else _g(q.x, q.z)
			var sz := rng.randf_range(0.25, 0.6)
			loose.append([q, Vector3(sz, sz * 0.8, sz * 1.2), BeyondRocks.Cut.SPLIT])
	# inside
	await Pace.rest("secret: grotto")
	await SecretShapes.tablet(tm, C + Vector3(0, 0, -R + 1.1), 2.5, 3.5, _sign(), _cut(), String(th.glow), _noise.seed % 9999)
	await Pace.rest("secret: grotto")
	tm.hewn(C + Vector3(0, 0.22, -R + 2.8), Vector3(2.6, 0.5, 1.7), st, Vector3(0, 1.5, 0), true, 0.2)
	tm.hewn(C + Vector3(0.03, 0.54, -R + 2.8), Vector3(2.05, 0.2, 1.25), st, Vector3(0, -1.0, 0), true)
	anchors["chest"] = Transform3D(Basis(), C + Vector3(0, 0.64, -R + 2.8))
	await _chamber_dressing(C, R)
	_light(C + Vector3(0, 3.2, 0.5), 1.7, R * 2.2)
	_light(C + Vector3(0, 1.6, -R + 3.8), 0.9, 5.0)
	anchors["inner"] = C
	anchors["mouth"] = Vector3(0, 0, mouth_z + 0.2)
	anchors["approach"] = Vector3(0, gz, mouth_z + 9.0)
	anchors["hw"] = hw
	anchors["top"] = top


## The hill over a grotto: one continuous sweep of land, not a heap of
## blobs. A height field round the chamber that rises from just under the
## ground to a lumpy crown, ends in a rock face at the mouth (with the door
## left open), and uses the land's own material, so grass, dirt, rock on
## the steep parts and snow come from the terrain shader and the hill melts
## into the ground. Rock outcrops break through its flanks.
func _knoll(C: Vector3, R: float, top: float, mouth_z: float, hw: float) -> void:
	var peak := top + 5.4
	var rx := R + 15.0
	var rz_back := R + 14.0
	var rz_front := (mouth_z - C.z) * 1.9
	var step := 1.1
	var nx := int(ceil(rx * 2.0 / step)) + 1
	var z0 := C.z - rz_back - 0.5
	var nz := int(ceil((mouth_z + 0.3 - z0) / step)) + 1
	var hs := PackedFloat32Array()
	var ts := PackedFloat32Array()
	hs.resize(nx * nz)
	ts.resize(nx * nz)
	for j in nz:
		if j % 6 == 0:
			await Pace.rest("secret: knoll")
		for i in nx:
			var x := -rx + i * step
			var z := minf(z0 + j * step, mouth_z + 0.3)
			var dz := z - C.z
			var a := atan2(x, dz)
			var wob := 1.0 + 0.14 * _noise.get_noise_1d(a * 9.0) + 0.06 * _noise.get_noise_1d(a * 23.0 + 40.0)
			var t := Vector2(x / (rx * wob), dz / ((rz_front if dz > 0.0 else rz_back) * wob)).length()
			var f := 1.0 - smoothstep(0.12, 1.0, t)
			var gl := _g(x, z)
			var lump := _noise.get_noise_2d(x * 0.45 + 300.0, z * 0.45) * 1.2 + _noise.get_noise_2d(x * 1.7, z * 1.7 - 90.0) * 0.25
			var y := lerpf(gl - 0.6, peak, f) + lump * (4.0 * f * (1.0 - f) + 0.25 * f)
			# a ridge over the passage, so the door sits under a brow of hill
			if dz > R - 4.0:
				var brow := (1.0 - smoothstep(hw + 1.2, hw + 5.5, absf(x))) * smoothstep(R - 4.0, R - 1.0, dz)
				y = maxf(y, lerpf(y, top + 2.9 + lump * 0.4, brow))
			hs[j * nx + i] = y
			ts[j * nx + i] = t
	_knoll_grid = [hs, nx, nz, -rx, z0, step]
	if not is_instance_valid(root):
		return
	var land: Material = SecretMats.land
	var gen = root.get("gen")
	var use_land := land != null and gen != null
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var faces := PackedVector3Array()
	var base := root.global_transform if root.is_inside_tree() else Transform3D()
	for j in nz:
		await Pace.rest("secret: knoll")
		for i in nx:
			var x := -rx + i * step
			var z := minf(z0 + j * step, mouth_z + 0.3)
			var y := hs[j * nx + i]
			var l := hs[j * nx + maxi(i - 1, 0)]
			var r := hs[j * nx + mini(i + 1, nx - 1)]
			var d := hs[maxi(j - 1, 0) * nx + i]
			var u := hs[mini(j + 1, nz - 1) * nx + i]
			verts.append(Vector3(x, y, z))
			norms.append(Vector3(l - r, 2.0 * step, d - u).normalized())
			cols.append(_land_colour(gen, base * Vector3(x, y, z)))
	for j in nz - 1:
		await Pace.rest("secret: knoll")
		for i in nx - 1:
			var a := j * nx + i
			if minf(minf(ts[a], ts[a + 1]), minf(ts[a + nx], ts[a + nx + 1])) > 1.04:
				continue
			for q in [a, a + 1, a + nx, a + 1, a + nx + 1, a + nx]:
				idx.append(q)
				faces.append(verts[q])
	# the face at the mouth: rock down to the ground, open over the door
	var fj := (nz - 1) * nx
	for i in nx - 1:
		await Pace.rest("secret: knoll")
		var x0 := verts[fj + i].x
		var x1 := verts[fj + i + 1].x
		if ts[fj + i] > 1.04 and ts[fj + i + 1] > 1.04:
			continue
		var door := maxf(absf(x0), absf(x1)) < hw + 0.9 or (x0 < 0.0 and x1 > 0.0)
		var zf := mouth_z + 0.3
		var y0 := 4.7 if door else _g(x0, zf) - 0.4
		var y1 := 4.7 if door else _g(x1, zf) - 0.4
		# broken back in ledges, deepest between the door and the shoulder
		var rows := 14
		var k := verts.size()
		for r in rows + 1:
			var t := float(r) / rows
			for q: Array in [[x0, verts[fj + i].y, y0], [x1, verts[fj + i + 1].y, y1]]:
				var y: float = lerpf(q[1], minf(q[2], q[1]), t)
				var free := maxf(smoothstep(hw + 0.9, hw + 2.6, absf(q[0])), smoothstep(5.2, 6.2, y)) * smoothstep(0.0, 0.8, float(q[1]) - y)
				var beds := absf(sin(y * 1.35 + _noise.get_noise_2d(q[0] * 0.3, y * 0.2) * 3.0))
				var bulge := beds * 0.55 + _noise.get_noise_2d(q[0] * 1.1 + 9.0, y * 1.1) * 1.1 + 0.1
				verts.append(Vector3(q[0], y, zf + bulge * free))
				cols.append(_land_colour(gen, base * verts[-1]))
				norms.append(Vector3(0, 0.15, 1))
		for r in rows:
			for q in [k, k + 1, k + 3, k, k + 3, k + 2]:
				idx.append(q + r * 2)
				faces.append(verts[q + r * 2])
	await Pace.rest("secret: knoll")
	_face_normals(verts, norms, idx, nx * nz)
	await Pace.rest("secret: knoll")
	if not is_instance_valid(root):
		return
	if use_land:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_INDEX] = idx   # already clockwise seen from above / in front
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, land)
		var mi := MeshInstance3D.new()
		mi.name = "Knoll"
		mi.mesh = am
		root.add_child(mi)
		await Pace.rest("secret: knoll")
	else:
		var mound := String(th.get("mound", th.rock))
		for q in range(0, idx.size(), 3):
			tm.tri(verts[idx[q]], verts[idx[q + 1]], verts[idx[q + 2]], mound, [], [norms[idx[q]], norms[idx[q + 1]], norms[idx[q + 2]]])
	# its underside, in cave rock, for any gap between the chamber's crags
	var under := String(th.rock)
	for j in nz - 1:
		await Pace.rest("secret: knoll")
		for i in nx - 1:
			var q := j * nx + i
			if ts[q] > 0.62:
				continue
			for tri in [[q, q + 1, q + nx], [q + 1, q + nx + 1, q + nx]]:
				tm.tri(verts[tri[0]], verts[tri[1]], verts[tri[2]], under, [], [-norms[tri[0]], -norms[tri[1]], -norms[tri[2]]])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	await Pace.on_worker(func() -> void: shape.set_faces(faces), "secret: knoll shape")
	tm.add_shape(shape, Transform3D())
	await Pace.rest("secret: knoll")
	# rock breaking through: a few big outcrops on the flanks, a broken face
	# either side of the mouth, scree at the foot
	var out := _outcrop_mat()
	var n := 7 if R < 7.0 else 9
	for k in n:
		await Pace.rest("secret: knoll")
		var a := TAU * (k + rng.randf_range(0.2, 0.8)) / n
		if absf(wrapf(a, -PI, PI)) < 0.7:
			continue
		var dist := rng.randf_range(0.45, 0.78)
		var p := C + Vector3(sin(a) * rx * dist, 0, cos(a) * rz_back * dist)
		p.y = _kh(p.x, p.z) - 0.4
		var sz := Vector3(rng.randf_range(1.6, 2.8), rng.randf_range(1.2, 2.4), rng.randf_range(1.5, 2.6))
		_crag(p, sz, out, 0.34)
		if rng.randf() < 0.6:
			var q := p + Vector3(rng.randf_range(-2.4, 2.4), 0, rng.randf_range(-2.4, 2.4))
			q.y = _kh(q.x, q.z) - 0.2
			_crag(q, sz * rng.randf_range(0.35, 0.55), out, 0.3, 12, 8)
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: knoll")
		for k in 3:
			await Pace.rest("secret: knoll")
			var x: float = sx * (hw + 2.6 + k * 2.3 + rng.randf_range(-0.4, 0.4))
			var h := maxf(_kh(x, mouth_z - 0.5), 1.0)
			_crag(Vector3(x, h * 0.3, mouth_z - 0.3), Vector3(rng.randf_range(1.8, 2.4), h * 0.38 + 0.3, 1.3), out, 0.38, 14, 10)
		for k in 4:
			var q: Vector3 = Vector3(sx * rng.randf_range(hw + 1.6, hw + 7.0), 0, mouth_z + rng.randf_range(0.6, 2.4))
			q.y = _g(q.x, q.z)
			_crag(q, Vector3.ONE * rng.randf_range(0.3, 0.6), out, 0.3, 8, 6)


## Normals of the broken face from its own triangles, shared where columns meet.
func _face_normals(verts: PackedVector3Array, norms: PackedVector3Array, idx: PackedInt32Array, first: int) -> void:
	var sum := {}
	for q in range(0, idx.size(), 3):
		if idx[q] < first:
			continue
		var n := (verts[idx[q + 2]] - verts[idx[q]]).cross(verts[idx[q + 1]] - verts[idx[q]])
		for c in 3:
			var at := Vector3i((verts[idx[q + c]] * 50.0).round())
			sum[at] = sum.get(at, Vector3.ZERO) + n
	for v in range(first, verts.size()):
		var n: Vector3 = sum.get(Vector3i((verts[v] * 50.0).round()), Vector3.BACK)
		if n.length_squared() > 0.0:
			norms[v] = n.normalized()


var _knoll_grid: Array = []


## Height of the knoll at local (x, z) (ground where there is none).
func _kh(x: float, z: float) -> float:
	if _knoll_grid.is_empty():
		return _g(x, z)
	var hs: PackedFloat32Array = _knoll_grid[0]
	var nx: int = _knoll_grid[1]
	var nz: int = _knoll_grid[2]
	var st: float = _knoll_grid[5]
	var fx := clampf((x - float(_knoll_grid[3])) / st, 0.0, nx - 1.001)
	var fz := clampf((z - float(_knoll_grid[4])) / st, 0.0, nz - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var a := lerpf(hs[j * nx + i], hs[j * nx + i + 1], tx)
	var b := lerpf(hs[(j + 1) * nx + i], hs[(j + 1) * nx + i + 1], tx)
	return maxf(lerpf(a, b, tz), _g(x, z))


## Vertex colour for the land shader on a plain mesh: grey = how snowy the
## generator made the ground there (white snow only where the land has it).
func _land_colour(gen, w: Vector3) -> Color:
	if gen == null:
		return Color(0, 0, 0, 1)
	var s := BeyondWorldGen.index_at(w.x, w.z) * 3
	var g: PackedByteArray = gen.ground
	if s + 2 >= g.size():
		return Color(0, 0, 0, 1)
	var m := minf(g[s], minf(g[s + 1], g[s + 2])) / 255.0
	return Color(m, m, m, 1.0)


## Rock that matches the land's own cliffs (photo-textured), or the theme's.
func _outcrop_mat() -> String:
	if SecretMats.land != null and NatureMats.available():
		return "nature_rock"
	return String(th.rock)


## Height of the cave's vault `r` metres from its middle (SecretShapes.cave).
func _vault_height(r: float, R: float, top: float) -> float:
	return top * pow(maxf(1.0 - pow(clampf(r / R, 0.0, 1.0), 4.0), 0.0), 0.46)


## What grows in the region's caves, `h` tall: toadstools, crystals, candles.
func _grown(p: Vector3, dir: Vector3, h: float) -> void:
	match String(th.dress):
		"mushrooms": SecretShapes.toadstools(tm, p, h * 0.6, "toadstool_deep", rng)
		"mire": SecretShapes.toadstools(tm, p, h * 0.5, "toadstool_mire", rng)
		"ice": _shard(p, dir, h * 1.2, "ice")
		"crystals": _shard(p, dir, h * 1.2, ["violet", "teal", "rose"][rng.randi() % 3])
		"gold": _shard(p, dir, h * 1.2, "violet")
		"embers": _shard(p, dir, h, "ember")
		_:
			for k in 3:
				TownWares.candle(fine, p + Vector3(rng.randfn(0, 0.13), 0.07, rng.randfn(0, 0.13)), rng.randf_range(0.1, 0.34), false)


func _shard(p: Vector3, dir: Vector3, length: float, palette: String) -> void:
	CrystalCluster.into_town_mesh(tm, p, dir, length * rng.randf_range(0.1, 0.15), length, palette, int(absf(p.x) * 131.0 + absf(p.z) * 17.0) + 1)


## Deep caves: stalagmites, hanging stalactites, rubble and two side niches
## with chests (anchors.side_chests, turned to face the middle).
func _cavern_extras(C: Vector3, R: float) -> void:
	var rock := String(th.rock)
	var glow := String(th.glow)
	var sides: Array = []
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: cavern_extras")
		var p := C + Vector3(sx * (R - 1.8), 0.05, 1.9)
		sides.append(Transform3D(Basis(Vector3.UP, -sx * PI * 0.5), p))
		# a low niche: rock shoulders either side and a slab over it
		for q: float in [-1.0, 1.0]:
			loose.append([p + Vector3(sx * 0.9, 0.9, q * 1.6), Vector3(1.1, 1.5, 0.75), BeyondRocks.Cut.SPLIT])
			loose.append([p + Vector3(sx * 0.3, 0.2, q * 1.75), Vector3(0.5, 0.45, 0.42), BeyondRocks.Cut.SPLIT])
			_shape_box(p + Vector3(sx * 0.9, 1.0, q * 1.6), Vector3(1.6, 2.0, 1.0), 0.0)
		loose.append([p + Vector3(sx * 0.95, 2.35, 0.0), Vector3(1.35, 0.55, 2.3), BeyondRocks.Cut.SLAB])
		TownWares.candle(fine, p + Vector3(sx * 0.3, 0.02, 0.8), 0.18, false)
		_light(p + Vector3(-sx * 0.6, 1.2, 0.0), 0.8, 4.5)
	anchors["side_chests"] = sides
	# stalagmites on the floor (kept off the path to the back chest), stalactites above
	for k in 14:
		await Pace.rest("secret: cavern_extras")
		var a := rng.randf() * TAU
		var r := rng.randf_range(R * 0.45, R - 0.8)
		var p := C + Vector3(sin(a) * r, 0, cos(a) * r)
		if absf(p.x) < 1.8 or (absf(p.x) > R - 3.2 and absf(p.z - (C.z + 1.9)) < 2.2):
			continue
		var h := rng.randf_range(0.7, 2.2)
		drips.append([p, h, 1.0])
		if rng.randf() < 0.6:
			drips.append([p + Vector3(rng.randfn(0, 0.25), 0, rng.randfn(0, 0.25)), h * rng.randf_range(0.3, 0.6), 1.0])
		tm.add_shape(TownMesh.cyl_shape(h * 0.22, h), Transform3D(Basis(), p + Vector3(0, h * 0.5, 0)))
	for k in 12:
		await Pace.rest("secret: cavern_extras")
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, R - 1.2)
		var p := C + Vector3(sin(a) * r, 6.4 + 0.8, cos(a) * r)
		p.y = C.y + _vault_height(r, R, 6.4) + 0.35
		drips.append([p, rng.randf_range(0.8, 2.0), -1.0])
	# crystals / mushrooms / embers in clumps by the walls, in the theme's light
	for k in 6:
		await Pace.rest("secret: cavern_extras")
		var a := PI * 0.5 + (k - 2.5) * 0.5 + (PI if k % 2 == 0 else 0.0)
		var p := C + Vector3(sin(a), 0, cos(a)) * (R - 0.9)
		_grown(p, Vector3.UP - Vector3(sin(a), 0, cos(a)) * 0.4, rng.randf_range(0.9, 1.5))
	_light(C + Vector3(0, 4.0, -R * 0.4), 1.2, R * 1.6)


func _falls(top_centre: Vector3, width: float, height: float) -> void:
	# One heavy sheet, and the threads the wind takes off it before.
	const THROW := 1.15
	for layer in 2:
		var mi := MeshInstance3D.new()
		mi.name = "Falls%d" % layer
		mi.mesh = Falls.sheet(width * (1.0 - layer * 0.12), height, THROW * (1.0 + 0.3 * layer), hash(String(def.id)) % 9000 + layer * 7)
		mi.material_override = Falls.material(1.0, float(layer))
		mi.position = top_centre + Vector3(0, 0.06, 0.02 * layer)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 220.0 if layer == 0 else 60.0
		root.add_child(mi)
		await Pace.rest("secret: falls")
		if not is_instance_valid(root):
			return
	var lands := THROW * sqrt(2.0 * height / 9.8)
	var boil := MeshInstance3D.new()      # where it strikes
	boil.name = "Churn"
	boil.mesh = Falls.churn(width, 2.3)
	boil.material_override = Falls.material(1.0, 0.0, 1.0)
	boil.position = Vector3(top_centre.x, 0.09, top_centre.z + lands)
	boil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boil.visibility_range_end = 120.0
	root.add_child(boil)
	# the lip it pours over, and the rock that parts it
	for sx in [-1.0, 1.0]:
		_crag(top_centre + Vector3(sx * width * 0.58, -0.3, -0.7), Vector3(1.3, 1.1, 1.3), _outcrop_mat(), 0.34)
		await Pace.rest("secret: falls")
	_crag(top_centre + Vector3(0, -0.75, -1.0), Vector3(width * 0.6, 0.8, 1.0), _outcrop_mat(), 0.3)
	if th.dress == "ice":
		for k in 22:
			var x := (rng.randf() - 0.5) * width * 1.35
			SecretShapes.drip(tm, top_centre + Vector3(x, -0.7 - absf(x) * 0.12, 0.15 + rng.randfn(0, 0.12)), rng.randf_range(0.5, 1.2) + absf(x) * 0.5, -1.0, "ice_block", rng)
			await Pace.rest("secret: falls")
	if not is_instance_valid(root):
		return
	for drops: bool in [false, true]:      # mist that hangs about its foot, and the drops it throws up
		var motes := CPUParticles3D.new()
		motes.position = Vector3(top_centre.x, 0.25 if drops else 0.6, top_centre.z + lands)
		motes.amount = 70 if drops else 30
		motes.lifetime = 0.62 if drops else 3.0
		motes.preprocess = motes.lifetime
		motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		motes.emission_box_extents = Vector3(width * 0.45, 0.1, 0.25)
		motes.direction = Vector3(0, 1, 0.45)
		motes.spread = 38.0
		motes.initial_velocity_min = 1.2 if drops else 0.25
		motes.initial_velocity_max = 3.4 if drops else 0.8
		motes.gravity = Vector3(0, -9.8 if drops else -0.06, 0)
		motes.scale_amount_min = 0.5
		motes.scale_amount_max = 1.5
		motes.mesh = SecretShapes.puff(0.055 if drops else 2.0, Color(0.95, 0.98, 1.0, 0.75 if drops else 0.10))
		if not drops:      # it thickens and thins again
			var g := Gradient.new()
			g.set_color(0, Color(1, 1, 1, 0))
			g.set_color(1, Color(1, 1, 1, 0))
			g.add_point(0.35, Color.WHITE)
			motes.color_ramp = g
		motes.visibility_range_end = 45.0 if drops else 120.0
		root.add_child(motes)


## Where the water lands: a pool with an uneven edge, ringed with wet stones.
func _basin(c: Vector3, r: float) -> void:
	var rim := []
	for k in 40:
		var a := TAU * k / 40.0
		rim.append(c + Vector3(cos(a), 0, sin(a)) * r * (1.0 + _noise.get_noise_2d(cos(a) * 3.0, sin(a) * 3.0) * 0.35) + Vector3(0, 0.02, 0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 40:
		for p: Vector3 in [c + Vector3(0, 0.02, 0), rim[k], rim[(k + 1) % 40]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p.x - c.x, p.z - c.z) / r * 0.5 + Vector2(0.5, 0.5))
			st.add_vertex(p)
	var mi := MeshInstance3D.new()
	mi.name = "Pool"
	mi.mesh = st.commit()
	mi.material_override = BeyondFeatures.material("ice" if th.dress == "ice" else "murk")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# the rock it stands in: a hollow, a rim, and down into the slope below
	var bowl := BeyondRocks.Shell.new()
	var pts := PackedVector3Array()
	var deep := PackedFloat32Array()
	for ring: Vector2 in [Vector2(0.0, -0.7), Vector2(0.6, -0.55), Vector2(0.95, -0.12), Vector2(1.1, 0.06), Vector2(1.24, -0.08), Vector2(1.34, -0.8), Vector2(1.5, -2.6)]:
		for k in 40:
			var o: Vector3 = (rim[k] as Vector3) - c
			var w := 0.0 if ring.x < 0.1 else _noise.get_noise_3d(o.x * 2.0, ring.y * 3.0, o.z * 2.0) * 0.3
			pts.append(c + Vector3(o.x, 0, o.z) * (ring.x + w * 0.4) + Vector3(0, ring.y + w * 0.25, 0))
			deep.append(0.0)
	var tri := PackedInt32Array()
	for j in 6:
		for k in 40:
			var p := j * 40 + k
			var q := j * 40 + (k + 1) % 40
			for v: int in [p, q, q + 40, p, q + 40, p + 40]:
				tri.append(v)
	bowl.add(pts, tri, deep, 0.4, true)
	var bed := MeshInstance3D.new()
	bed.name = "PoolRock"
	bed.mesh = bowl.commit(null)
	bed.material_override = SecretShapes.material("outcrop", String(def.get("theme", "vale")))
	root.add_child(bed)
	var step := CylinderShape3D.new()
	step.radius = r * 1.2
	step.height = 2.4
	tm.add_shape(step, Transform3D(Basis(), c + Vector3(0, -1.2, 0)))
	for k in 26:
		var a := TAU * (k + rng.randf() * 0.7) / 26.0
		var p: Vector3 = c + (rim[int(a / TAU * 40.0) % 40] as Vector3 - c) * rng.randf_range(1.0, 1.12)
		if absf(p.x) < 1.2:      # the way through stays open
			continue
		var sz := rng.randf_range(0.18, 0.5)
		loose.append([p - Vector3(0, sz * 0.25, 0), Vector3(sz * 1.2, sz, sz), BeyondRocks.Cut.WORN])


func _mound_dressing(C: Vector3, R: float, top: float) -> void:
	match String(th.dress):
		"ice":
			for k in 7:
				await Pace.rest("secret: mound dressing")
				var a := rng.randf() * TAU
				var d := Vector3(sin(a), 0, cos(a))
				var p := C + d * rng.randf_range(R + 3.0, R + 6.5)
				p.y = _kh(p.x, p.z)
				_shard(p, Vector3.UP + d * 0.35, rng.randf_range(2.4, 4.0), "ice")
		"mushrooms", "mire":
			await _shrubs(C, R, 5, "leaf_dark" if th.dress == "mushrooms" else "ivy")
			for k in 10:
				await Pace.rest("secret: mound dressing")
				var a := rng.randf() * TAU
				var p := C + Vector3(sin(a), 0, cos(a)) * rng.randf_range(R + 4.0, R + 8.0)
				p.y = _kh(p.x, p.z)
				SecretShapes.toadstools(tm, p, rng.randf_range(0.35, 1.0), "toadstool_deep" if th.dress == "mushrooms" else "toadstool_mire", rng, _kh)
		"ivy", "heather":
			await _shrubs(C, R, 9, "hedge" if th.dress == "ivy" else "leaf_autumn")
		"sand":
			for k in 6:
				await Pace.rest("secret: mound dressing")
				var a := rng.randf() * TAU
				var p := C + Vector3(sin(a), 0, cos(a)) * rng.randf_range(R + 4.0, R + 7.0)
				p.y = _kh(p.x, p.z)
				var sz := rng.randf_range(0.5, 1.1)      # wind-worn stones; the ground brings its own sand
				loose.append([p, Vector3(sz * 1.3, sz * 0.7, sz), BeyondRocks.Cut.WORN])
		"embers":
			for k in 8:
				await Pace.rest("secret: mound dressing")
				var a := rng.randf() * TAU
				var d := Vector3(sin(a), 0, cos(a))
				var p := C + d * rng.randf_range(R + 4.0, R + 8.0)
				p.y = _kh(p.x, p.z)
				_shard(p, Vector3.UP + d * 0.25, rng.randf_range(2.6, 4.4), "obsidian")
		"crystals", "gold":
			for k in 6:
				await Pace.rest("secret: mound dressing")
				var a := rng.randf() * TAU
				var d := Vector3(sin(a), 0, cos(a))
				var p := C + d * rng.randf_range(R + 3.0, R + 7.0)
				p.y = _kh(p.x, p.z)
				var cl := rng.randf_range(3.0, 4.6)
				CrystalCluster.into_town_mesh(tm, p, Vector3.UP + d * 0.4, 0.55, cl, CrystalCluster.palette_for("prism" if th.dress == "crystals" else "crystal"), int(p.x * 131.0 + p.z * 17.0))


## Low bushes bedded into the knoll's flanks and crown (never one big cap).
func _shrubs(C: Vector3, R: float, count: int, mat: String) -> void:
	for k in count:
		var a := TAU * (k + rng.randf_range(0.1, 0.9)) / count
		if absf(wrapf(a, -PI, PI)) < 0.5:
			continue
		var p := C + Vector3(sin(a), 0, cos(a)) * rng.randf_range(R * 0.4, R + 7.5)
		p.y = _kh(p.x, p.z) - 0.15
		for q in 5:
			await Pace.rest("secret: shrubs")
			var o := Vector3(rng.randfn(0, 0.55), 0, rng.randfn(0, 0.55))
			var at := Vector3(p.x + o.x, 0, p.z + o.z)
			at.y = _kh(at.x, at.z) - 0.08
			fine.herb("bush" if q < 3 else ["spikes", "bells", "meadow"][rng.randi() % 3], at, rng.randf_range(1.6, 2.8) if q < 3 else rng.randf_range(0.9, 1.5), rng.randf() * TAU,
				Color(0.62, 0.36, 0.66) if mat == "leaf_autumn" else TownMesh.Herbs.petal(rng))


func _chamber_dressing(C: Vector3, R: float) -> void:
	for k in 9:
		await Pace.rest("secret: chamber_dressing")
		var a := PI + (k - 4) * 0.42
		var d := Vector3(sin(a), 0, cos(a))
		var p := C + d * (R - 0.6)
		p.y = 0.1
		if k % 2 == 0 or th.dress in ["mushrooms", "ice", "crystals", "gold"]:
			_grown(p, Vector3.UP - d * 0.5, rng.randf_range(0.6, 1.3))
	# pots, whole and broken, and those who came before
	for k in 5:
		await Pace.rest("secret: chamber_dressing")
		var a := PI + (k - 2) * 0.8 + 0.4
		var p := C + Vector3(sin(a), 0, cos(a)) * (R - 1.2)
		p.y = 0.12
		var sd := rng.randi() % 9999
		match k:
			1: fine.pot("jar", p, sd, 1.0, {"broken": 0.65})
			3: fine.pot("jug", p, sd, 1.0, {"lying": true, "collide": false}, rng.randf() * TAU)
			_: fine.pot(["amphora", "urn", "pithos"][k / 2], p, sd, 0.9)
	var lost := C + Vector3((R - 1.9) * (1.0 if rng.randf() < 0.5 else -1.0), 0.13, -R * 0.3)
	TownWares.skull(fine, lost, rng.randf() * 360.0, 1.0)
	for k in 9:
		SecretShapes.bone(fine, lost + Vector3(rng.randfn(0, 0.4), 0.0, rng.randfn(0, 0.4) + 0.3), rng.randf() * PI, rng.randf_range(0.18, 0.46))


# --- Ring --------------------------------------------------------------------

func _ring() -> void:
	var lift := maxf(0.0, _max_ground(10.5)) 
	root.position.y += lift
	await _beside(_ring_stones, "secret: ring")


func _ring_stones() -> void:
	var st := String(th.stone)
	var fl := String(th.floor)
	tm.cyl(Vector3(0, -4.0, 0), 10.0, 4.3, fl, 32, -1.0, true)
	for k in 32:      # one sheet of paving: the drum's own lid breaks the pattern at every wedge
		var p := [Vector3(0, 0.305, 0), Vector3(sin(TAU * (k + 1) / 32.0) * 10.0, 0.305, cos(TAU * (k + 1) / 32.0) * 10.0), Vector3(sin(TAU * k / 32.0) * 10.0, 0.305, cos(TAU * k / 32.0) * 10.0)]
		tm.tri(p[0], p[1], p[2], fl, p.map(func(q: Vector3) -> Vector2: return Vector2(q.x, q.z)), [Vector3.UP, Vector3.UP, Vector3.UP])
	tm.cyl(Vector3(0, -4.0, 0), 10.9, 4.1, st, 32, -1.0, true)
	# broken low wall
	for k in 24:
		await Pace.rest("secret: ring")
		var a := TAU * (k + 0.5) / 24.0
		if absf(wrapf(a, -PI, PI)) < 0.3 or rng.randf() < 0.22:
			continue
		var d := Vector3(sin(a), 0, cos(a))
		var h := rng.randf_range(0.5, 1.3)
		tm.box(d * 9.6 + Vector3(0, 0.3 + h * 0.5, 0), Vector3(2.4, h, 0.7), st, Vector3(0, rad_to_deg(a), 0))
		if rng.randf() < 0.35:
			if th.dress in ["ivy", "mushrooms", "mire", "heather"]:
				for q in 4:
					fine.herb("ivy", d * (9.6 + 0.38) + Vector3(-d.z, 0, d.x) * rng.randf_range(-0.9, 0.9) + Vector3(0, 0.3 + h * rng.randf_range(0.5, 0.95), 0), rng.randf_range(1.0, 1.5), a)
			else:
				loose.append([d * 9.6 + Vector3(0, 0.3 + h + 0.12, 0), Vector3(0.36, 0.2, 0.28), BeyondRocks.Cut.SPLIT])
	# pillars, some broken
	for k in 6:
		await Pace.rest("secret: ring")
		var a := TAU * (k + 0.5) / 6.0 + 0.26
		var d := Vector3(sin(a), 0, cos(a))
		var h := rng.randf_range(2.2, 6.0)
		tm.cyl(d * 8.6 + Vector3(0, 0.3, 0), 0.6, h, st, 10, 0.52, true)
		tm.box(d * 8.6 + Vector3(0, 0.45, 0), Vector3(1.6, 0.3, 1.6), st)
		if h > 4.5:
			tm.box(d * 8.6 + Vector3(0, 0.3 + h + 0.18, 0), Vector3(1.5, 0.36, 1.5), st)
		else:
			# the rest of it lies on the ground outside
			var o := d * 13.0
			o.y = _g(o.x, o.z) + 0.5
			tm.push(Transform3D(Basis(Vector3.UP, a + rng.randf_range(0.9, 1.4)) * Basis(Vector3.FORWARD, PI * 0.5), o + Vector3(0, -0.15, 0)))
			tm.cyl(Vector3(0, -1.6, 0), 0.55, 3.2, st, 10)
			tm.pop()
	# dais
	tm.cyl(Vector3(0, 0.3, 0), 2.4, 0.35, st, 20, -1.0, true)
	tm.cyl(Vector3(0, 0.65, 0), 1.8, 0.3, st, 20, -1.0, true)
	anchors["casket"] = Transform3D(Basis(), Vector3(0, 0.95, 0))
	anchors["inner"] = Vector3.ZERO
	anchors["approach"] = Vector3(0, 0, 16.0)
	# the hint stone, just inside the gap, facing the dais
	tm.box(Vector3(0, 0.75, 7.6), Vector3(2.2, 0.9, 0.5), st, Vector3(-20, 0, 0))
	anchors["hint"] = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(20)), Vector3(0, 1.05, 7.35))
	var pz := []
	var n := {"braziers": 5, "bells": 4, "statues": 4, "runes": 5}.get(String(def.get("puzzle", "")), 0) as int
	for i in n:
		await Pace.rest("secret: ring")
		var a := TAU * (i + 0.5) / n + PI
		if def.get("puzzle", "") == "runes":
			a = TAU * (i + 0.3) / n + rng.randf_range(-0.2, 0.2)
			var r := rng.randf_range(15.0, 22.0)
			var p := Vector3(sin(a) * r, 0, cos(a) * r)
			p.y = _g(p.x, p.z)
			pz.append(p)
		else:
			pz.append(Vector3(sin(a) * 6.3, 0.3, cos(a) * 6.3))
	anchors["pieces"] = pz
	await _ring_dressing()
	_light(Vector3(0, 3.5, 0), 1.2, 14.0)


func _max_ground(r: float) -> float:
	var m := -INF
	for k in 12:
		var a := TAU * k / 12.0
		m = maxf(m, _g(sin(a) * r, cos(a) * r))
	return maxf(m, _g(0, 0)) - 0.3


func _ring_dressing() -> void:
	match String(th.dress):
		"mushrooms":
			for k in 16:
				await Pace.rest("secret: ring dressing")
				var a := rng.randf() * TAU
				var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(11.5, 16.0)
				p.y = _g(p.x, p.z)
				SecretShapes.toadstools(tm, p, rng.randf_range(0.4, 1.5), "toadstool_deep", rng, _g)
		"sand":
			for k in 10:
				await Pace.rest("secret: ring dressing")
				var a := rng.randf() * TAU
				var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(9.0, 15.0)
				p.y = _g(p.x, p.z)
				if p.length() > 10.8:
					var sz := rng.randf_range(0.3, 0.8)
					loose.append([p, Vector3(sz * 1.3, sz * 0.7, sz), BeyondRocks.Cut.WORN])
			tm.cyl(Vector3(0, 0.95, 0), 0.12, 0.05, "brass", 8)
		"mire":
			for k in 4:
				await Pace.rest("secret: ring dressing")
				var a := rng.randf() * TAU
				var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(12.0, 15.0)
				p.y = _g(p.x, p.z)
				loose.append([p, Vector3(rng.randf_range(0.7, 1.2), 0.45, rng.randf_range(0.7, 1.2)), BeyondRocks.Cut.WORN])
			for k in 18:
				await Pace.rest("secret: ring dressing")
				var a := rng.randf() * TAU
				var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(11.0, 17.0)
				p.y = _g(p.x, p.z)
				fine.herb("spikes", p, rng.randf_range(2.0, 3.4), rng.randf() * TAU, Color(0.55, 0.42, 0.25))
		"embers":
			for k in 10:
				await Pace.rest("secret: ring dressing")
				var a := rng.randf() * TAU
				var d := Vector3(sin(a), 0, cos(a))
				var p := d * rng.randf_range(11.5, 25.0)
				p.y = _g(p.x, p.z)
				_shard(p, Vector3.UP + d * 0.2, rng.randf_range(3.0, 5.4), "obsidian")
			for k in 5:
				await Pace.rest("secret: ring dressing")
				var a := TAU * k / 5.0 + 0.4
				tm.box(Vector3(sin(a) * 5.0, 0.32, cos(a) * 5.0), Vector3(0.18, 0.03, 6.0), "ember_seam", Vector3(0, rad_to_deg(a), 0), false)
		"crystals":
			for k in 7:
				await Pace.rest("secret: ring dressing")
				var a := TAU * k / 7.0 + 0.2
				var d := Vector3(sin(a), 0, cos(a))
				var p := d * 12.5
				p.y = _g(p.x, p.z)
				var tall := rng.randf_range(5.0, 8.0)
				_shard(p, Vector3.UP + d * 0.25, tall, "violet" if k % 2 == 0 else "teal")
				tm.add_shape(TownMesh.cyl_shape(0.8, tall * 0.8), Transform3D(Basis(Quaternion(Vector3.UP, (Vector3.UP + d * 0.25).normalized())), p + Vector3(0, tall * 0.35, 0)))
		"heather":
			for k in 9:
				await Pace.rest("secret: ring dressing")
				var a := TAU * k / 9.0
				var p := Vector3(sin(a), 0, cos(a)) * 11.6
				p.y = _g(p.x, p.z)
				loose.append([p + Vector3(0, 0.75, 0), Vector3(0.62, 1.35, 0.5), BeyondRocks.Cut.SLAB if k % 2 else BeyondRocks.Cut.SPLIT])
			for k in 12:
				await Pace.rest("secret: ring dressing")
				var a := rng.randf() * TAU
				var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(12.0, 17.0)
				p.y = _g(p.x, p.z)
				fine.herb("bush", p, rng.randf_range(1.6, 2.6), rng.randf() * TAU)
				fine.herb("bells", p + Vector3(0.5, 0, 0.3), rng.randf_range(1.0, 1.6), rng.randf() * TAU, Color(0.62, 0.36, 0.66))


# --- Spire -------------------------------------------------------------------

func _spire() -> void:
	var rock := String(th.rock)
	var st := String(th.stone)
	var radius := func(y: float) -> float: return 4.6 - y * 0.09
	var y := -2.0
	while y < 16.5:
		await Pace.rest("secret: spire")
		var r: float = radius.call(y)
		_crag(Vector3(rng.randf_range(-0.5, 0.5), y + 1.6, rng.randf_range(-0.5, 0.5)), Vector3(r + 0.4, 2.6, r + 0.3), _outcrop_mat(), 0.3, 40, 24)
		y += 2.4
	tm.add_shape(TownMesh.cyl_shape(3.9, 21.0), Transform3D(Basis(), Vector3(0, 9.5, 0)))
	# footholds spiralling up (a jump each; 0.75 m up, 0.45 m gap)
	var steps := 27
	for k in steps:
		await Pace.rest("secret: spire")
		var a := k * 0.4
		var sy := 0.45 + k * 0.75
		var out: float = [0.25, 0.5, 0.5][k - steps + 3] if k >= steps - 3 else 0.0      # the last ones clear of the platform's lip
		var r: float = radius.call(sy) + 1.15 + out
		var d := Vector3(sin(a), 0, cos(a))
		Stones.block(tm, d * r + Vector3(0, sy - 0.22, 0), Vector3(2.0, 0.45, 1.8), _cut(), Vector3(0, rad_to_deg(a), 0), 3, 0.09)
		_shape_box(d * r + Vector3(0, sy - 0.22, 0), Vector3(2.0, 0.45, 1.8), a)
		Stones.block(tm, d * (r - 0.6 - out * 0.5) + Vector3(0, sy - 0.75, 0), Vector3(1.0, 0.7, 0.9 + out), _cut(), Vector3(0, rad_to_deg(a), 0), 2, 0.12)
	var top := 0.45 + steps * 0.75
	tm.cyl(Vector3(0, top - 0.7, 0), 3.8, 0.7, st, 18, -1.0, true)
	_crag(Vector3(0, top - 1.5, 0), Vector3(3.9, 1.2, 3.9), _outcrop_mat(), 0.3, 36, 16)
	await Pace.rest("secret: spire")
	for k in 26:      # the lip of the platform, stone by stone
		var a := TAU * k / 26.0
		Stones.block(tm, Vector3(sin(a), 0, cos(a)) * 3.55 + Vector3(0, top - 0.26 + rng.randfn(0, 0.03), 0), Vector3(0.9, 0.5, rng.randf_range(0.6, 0.95)), _cut(), Vector3(rng.randfn(0, 2.0), rad_to_deg(a), rng.randfn(0, 2.0)), 2, 0.1)
	# the nest: twigs, bones and glints
	for k in 74:
		if k % 12 == 0:
			await Pace.rest("secret: spire")
		var a := rng.randf() * TAU
		var d := Vector3(sin(a), 0, cos(a))
		var h := rng.randf()      # the wall of it leans out as it rises
		var p := d * (2.15 + h * 0.75 + rng.randfn(0, 0.12)) + Vector3(0, top + 0.06 + h * 0.62, 0)
		var t := (Vector3(-d.z, 0, d.x) + d * rng.randfn(0, 0.3) + Vector3(0, rng.randfn(0, 0.2), 0)).normalized()
		var l := rng.randf_range(0.6, 1.25)
		var w := rng.randf_range(0.025, 0.07)
		tm.tube([p - t * l - d * l * l * 0.2, p - t * l * 0.3, p + t * l * 0.35 + Vector3(0, 0.05, 0), p + t * l - d * l * l * 0.2], [w * 0.8, w, w * 0.8, w * 0.35], "bark" if k % 3 else "wood", 6)
	await Pace.rest("secret: spire")
	for k in 130:      # its lining, straw by straw over a thin mat
		var a := rng.randf() * TAU
		var p := Vector3(sin(a), 0, cos(a)) * sqrt(rng.randf()) * 2.1 + Vector3(0, top + rng.randf_range(0.08, 0.2), 0)
		var b := rng.randf() * TAU
		var t := Vector3(sin(b), rng.randfn(0, 0.12), cos(b)) * rng.randf_range(0.25, 0.5)
		tm.tube([p - t, p + Vector3(0, 0.05, 0), p + t], [0.013, 0.018, 0.01], "straw", 4)
	await Pace.rest("secret: spire")
	_crag(Vector3(0, top + 0.02, 0), Vector3(2.35, 0.14, 2.35), "straw", 0.1, 30, 8)
	for k in 11:      # what glittered
		var a := rng.randf() * TAU
		tm.push(Transform3D(Basis.from_euler(Vector3(rng.randfn(0, 0.5), 0, rng.randfn(0, 0.5))), Vector3(sin(a), 0, cos(a)) * rng.randf_range(0.8, 1.9) + Vector3(0, top + 0.19, 0)))
		tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.055, 0), Vector2(0.06, 0.006), Vector2(0.055, 0.013), Vector2(0, 0.011)], 14, "gold_glint")
		tm.pop()
	await Pace.rest("secret: spire")
	TownWares.skull(fine, Vector3(1.5, top + 0.32, -0.9), 40.0, 1.0)
	for k in 7:
		SecretShapes.bone(fine, Vector3(rng.randfn(1.2, 0.5), top + 0.33, rng.randfn(-0.3, 0.6)), rng.randf() * PI, rng.randf_range(0.25, 0.6))
	anchors["chest"] = Transform3D(Basis(Vector3.UP, PI), Vector3(0, top + 0.05, -0.8))
	anchors["inner"] = Vector3(0, top, 0)
	anchors["approach"] = Vector3(0, 0, 10.0)
	if th.dress == "crystals":
		for k in 10:
			var a := rng.randf() * TAU
			var d := Vector3(sin(a), 0, cos(a))
			var cy := rng.randf_range(2.0, 18.0)
			var p: Vector3 = d * (float(radius.call(cy)) + 0.3) + Vector3(0, cy, 0)
			_shard(p, d + Vector3.UP * 0.6, 2.6, "violet" if k % 2 else "teal")
	# fallen footholds at the foot
	for k in 3:
		await Pace.rest("secret: spire")
		var a := rng.randf() * TAU
		var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(6.0, 8.0)
		p.y = _g(p.x, p.z) + 0.15
		Stones.block(tm, p, Vector3(2.0, 0.45, 1.8), _cut(), Vector3(rng.randf_range(-15, 15), rng.randf() * 180.0, rng.randf_range(-15, 15)), 3, 0.1)
	_light(Vector3(0, top + 1.5, 0), 1.0, 8.0)


# --- Buried ------------------------------------------------------------------

var _dug: Array[Mesh] = []      # turned earth, laid down once everything is drawn


func _buried() -> void:
	var st := String(th.stone)
	var cp := Vector3(2.4, 0, -1.4)
	cp.y = _g(cp.x, cp.z)
	var cy := 0.0
	for k in 7:      # the cairn: flat stones, each a little smaller and off true
		var w := 0.62 - k * 0.075
		var thick := rng.randf_range(0.14, 0.2) * (1.0 - k * 0.05)
		loose.append([cp + Vector3(rng.randfn(0, 0.05), cy + thick * 0.45, rng.randfn(0, 0.05)), Vector3(w, thick * 1.5, w * rng.randf_range(0.75, 0.95)), BeyondRocks.Cut.SLAB])
		cy += thick * 0.95
	for k in 5:
		var a := TAU * (k + rng.randf()) / 5.0
		loose.append([cp + Vector3(cos(a) * 0.75, 0.04, sin(a) * 0.75), Vector3.ONE * rng.randf_range(0.12, 0.26), BeyondRocks.Cut.SPLIT])
	# marker: a leaning stake with a rag, or a crooked witch-stake with charms
	var mp := Vector3(-1.8, 0, -1.6)
	mp.y = _g(mp.x, mp.z)
	tm.push(Transform3D(Basis(Vector3.FORWARD, 0.16), mp))
	tm.tube([Vector3(0, -0.3, 0), Vector3(0.05, 0.5, 0.02), Vector3(-0.03, 1.3, 0), Vector3(0.03, 2.1, 0.03)], [0.075, 0.068, 0.06, 0.045], "bark", 9)
	tm.tube([Vector3(-0.02, 1.35, 0), Vector3(-0.14, 1.52, 0.03), Vector3(-0.18, 1.7, 0.02)], [0.03, 0.024, 0.012], "bark", 6)      # a snapped twig
	# the rag: knotted on, torn along the bottom
	var rag := "old_cloth_red" if th.dress != "mire" else "old_cloth_green"
	tm.tube([Vector3(-0.06, 1.86, 0.05), Vector3(0.0, 1.88, 0.09), Vector3(0.09, 1.86, 0.05)], [0.03, 0.05, 0.03], rag, 8)
	SecretShapes.J.sheet(tm, 14, 12, rag, Vector3.BACK, Vector2(0.45, 0.7), func(u: float, v: float) -> Vector3:
		var torn := 1.0 - 0.28 * absf(sin(u * 11.0) * sin(u * 4.3 + 1.0))
		return Vector3(0.05 + u * (0.18 + 0.32 * v), 1.88 - v * 0.62 * torn - u * 0.12, 0.05 + sin(u * 7.0 + v * 2.0) * 0.045 * v), true)
	tm.pop()
	if th.dress == "mire":
		for k in 11:
			var a := TAU * k / 11.0
			var p := Vector3(sin(a), 0, cos(a)) * 3.2
			p.y = _g(p.x, p.z)
			SecretShapes.toadstools(tm, p, rng.randf_range(0.2, 0.42), "toadstool_mire", rng, _g)
	else:
		for k in 7:
			var a := rng.randf() * TAU
			var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(3.0, 5.0)
			p.y = _g(p.x, p.z)
			loose.append([p + Vector3(0, 0.08, 0), Vector3(0.36, 0.26, 0.3), BeyondRocks.Cut.WORN])
	# the dug patch
	var g0 := _g(0, 0)
	_dug.append(SecretShapes.earth_mesh(Vector3.ZERO, 1.6, 0.17, _g, _noise.seed))
	_dug.append(SecretShapes.earth_mesh(Vector3(1.35, 0, 1.0), 0.7, 0.34, _g, _noise.seed + 1))      # the spoil beside it
	for k in 16:
		var a := rng.randf() * TAU
		loose.append([Vector3(cos(a) * rng.randf_range(0.5, 1.7), g0 + 0.08, sin(a) * rng.randf_range(0.5, 1.5)), Vector3.ONE * rng.randf_range(0.04, 0.1), BeyondRocks.Cut.SPLIT])
	# an old spade, left behind
	tm.push(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(-1.0, g0 + 0.5, 1.0)))
	tm.tube([Vector3(0, -0.55, 0), Vector3(0.012, 0.0, 0), Vector3(0, 0.62, 0)], [0.024, 0.021, 0.023], "wood", 9)
	tm.tube([Vector3(-0.09, 0.64, 0), Vector3(0, 0.645, 0), Vector3(0.09, 0.64, 0)], [0.018, 0.02, 0.018], "wood", 8)
	tm.tube([Vector3(0, -0.36, 0), Vector3(0, -0.6, 0)], [0.028, 0.034], "iron", 9)
	SecretShapes.J.sheet(tm, 10, 10, "iron", Vector3.BACK, Vector2(0.24, 0.34), func(u: float, v: float) -> Vector3:
		var x := u * 2.0 - 1.0
		return Vector3(x * 0.12 * (1.0 - 0.35 * v * v), -0.56 - v * 0.34 + absf(x) * absf(x) * v * 0.1, 0.03 * (1.0 - x * x) + 0.03 * v), true)
	tm.pop()
	anchors["dig"] = Vector3(0, g0, 0)
	anchors["chest"] = Transform3D(Basis(), Vector3(0, g0 + 0.02, 0))
	anchors["inner"] = Vector3(0, g0, 0)
	anchors["approach"] = Vector3(0, 0, 8.0)


# --- Vault -------------------------------------------------------------------

func _vault() -> void:
	await _grotto(7.4, 1.8, "sigils", true)
	await _beside(_vault_front, "secret: vault")


func _vault_front() -> void:
	var mouth: Vector3 = anchors.mouth
	var st := String(th.stone)
	var hw: float = anchors.hw
	tm.push(Transform3D(Basis(), mouth))
	# threshold: worn flags, a step down at the front
	tm.hewn(Vector3(0, -0.12, 0.9), Vector3(7.4, 0.36, 1.6), "ancient", Vector3(0, 0, 0.6), true, 0.2)
	tm.hewn(Vector3(0.2, -0.38, 2.2), Vector3(6.2, 0.4, 1.1), "ancient", Vector3(0, 1.5, -0.8), true, 0.35)
	# pilasters either side of the door: stacked blocks, a capital, a plinth
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: vault")
		var x: float = sx * (hw + 0.75)
		tm.hewn(Vector3(x, 0.35, 0.25), Vector3(1.5, 0.7, 1.3), "ancient", Vector3.ZERO, true, 0.0)
		var y := 0.7
		var k := 0
		while y < 4.0:
			var hgt := rng.randf_range(0.62, 0.86)
			tm.hewn(Vector3(x + rng.randf_range(-0.04, 0.04), y + hgt * 0.5, 0.15), Vector3(1.15 if k % 2 == 0 else 1.05, hgt - 0.03, 1.0), "ancient", Vector3(0, rng.randf_range(-2, 2), rng.randf_range(-1.2, 1.2)), false)
			y += hgt
			k += 1
		tm.hewn(Vector3(x, 4.35, 0.25), Vector3(1.5, 0.5, 1.25), "ancient", Vector3(0, 0, sx * 1.5), false)
		_shape_box(Vector3(x, 2.2, 0.15), Vector3(1.2, 4.4, 1.0))
		await Pace.rest("secret: vault")
		# heavy buttress of rough slabs where the facade meets the hill
		var bx: float = sx * (hw + 3.9)
		tm.hewn(Vector3(bx, 1.4, -0.2), Vector3(2.0, 2.8, 1.6), "ancient", Vector3(0, sx * 4.0, sx * -2.0), true, 0.25)
		tm.hewn(Vector3(bx - sx * 0.2, 3.9, -0.35), Vector3(1.7, 2.2, 1.4), "ancient", Vector3(0, sx * -3.0, sx * 3.0), true, 0.4)
		tm.hewn(Vector3(bx - sx * 0.5, 5.6, -0.5), Vector3(1.3, 1.3, 1.2), "ancient", Vector3(rng.randf_range(-6, 6), 0, sx * 7.0), false, 0.5)
	# lintel over the door
	tm.hewn(Vector3(0, 4.7, 0.2), Vector3(hw * 2.0 + 0.9, 0.62, 1.05), "ancient", Vector3(0, 0, -0.8), true)
	await Pace.rest("secret: vault")
	# the arch: wedge stones round an ellipse, a big keystone at the top
	var ax := hw + 0.8
	var ay := 1.9
	var cy := 4.7
	var n := 11
	for k in n:
		var a0 := lerpf(-PI * 0.5, PI * 0.5, float(k) / n)
		var a1 := lerpf(-PI * 0.5, PI * 0.5, float(k + 1) / n)
		var am := (a0 + a1) * 0.5
		var p := Vector3(sin(am) * ax, cy + cos(am) * ay, 0.2)
		var tang := Vector2(cos(am) * ax, -sin(am) * ay).normalized()
		var roll := rad_to_deg(atan2(tang.y, tang.x))
		var key := k == n / 2
		var length := Vector2(sin(a1) * ax - sin(a0) * ax, cos(a1) * ay - cos(a0) * ay).length()
		tm.hewn(p, Vector3(length - 0.05, 0.95 if not key else 1.35, 1.0 if not key else 1.2), "ancient", Vector3(0, 0, roll), false)
	await Pace.rest("secret: vault")
	# tympanum: dark carved stone filling the arch, the Wardens' eye in it
	var fan := 12
	for k in fan:
		var a0 := lerpf(-PI * 0.5, PI * 0.5, float(k) / fan)
		var a1 := lerpf(-PI * 0.5, PI * 0.5, float(k + 1) / fan)
		tm.tri(Vector3(0, cy, 0.3), Vector3(sin(a0) * (ax - 0.3), cy + cos(a0) * (ay - 0.3), 0.3), Vector3(sin(a1) * (ax - 0.3), cy + cos(a1) * (ay - 0.3), 0.3), "carved_dark", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
	tm.blob(Vector3(0, cy + 0.75, 0.34), Vector3(0.62, 0.34, 0.08), "stone_dark", 10, 3)
	_glyph(Vector3(0, cy + 0.75, 0.46), 0.2, String(th.glow))
	# the seven sockets on the arch stones
	var sockets := []
	for k in SecretCatalog.SIGIL_COUNT:
		var a := lerpf(-1.1, 1.1, k / 6.0)
		var p := Vector3(sin(a) * ax, cy + cos(a) * ay, 0.72)
		tm.cyl(p - Vector3(0, 0, 0.1), 0.3, 0.16, "stone_dark", 10)
		tm.cyl(p - Vector3(0, 0, 0.14), 0.38, 0.06, String(th.glow) if k == 3 else "ancient_cut", 12)
		sockets.append(mouth + p + Vector3(0, 0, 0.06))
	anchors["sockets"] = sockets
	# cornice and a frieze of carved panels: the Wardens' march
	await Pace.rest("secret: vault")
	var top := cy + ay + 1.0
	tm.hewn(Vector3(0, top, 0.05), Vector3(hw * 2.0 + 4.4, 0.7, 1.3), "ancient", Vector3(0, 0, 0.7), true, 0.15)
	for k in range(1, 6):      # no wider than the rock behind
		var x := (k - 3) * 1.55
		if absf(x) < 1.0:
			continue
		var py := top - 0.95 if absf(x) > ax + 0.6 else top + 0.75
		tm.box(Vector3(x, py, 0.05), Vector3(1.25, 0.95, 0.4), "carved_dark")
		tm.box(Vector3(x - 0.18, py - 0.08, 0.27), Vector3(0.16, 0.5, 0.05), "ancient_cut", Vector3.ZERO, false)
		tm.blob(Vector3(x - 0.18, py + 0.26, 0.27), Vector3(0.09, 0.1, 0.05), "ancient_cut", 6, 3)
		tm.box(Vector3(x + 0.18, py - 0.02, 0.27), Vector3(0.06, 0.66, 0.05), "ancient_cut", Vector3(0, 0, -8), false)
	tm.hewn(Vector3(0, top + 1.45, -0.25), Vector3(hw * 2.0 + 2.4, 0.6, 1.1), "ancient", Vector3(0, 0, -1.0), false, 0.3)
	# time: fallen stones, ivy down the face, moss in the joints
	for k in 4:
		var q := Vector3(rng.randf_range(-6.5, 6.5), 0, rng.randf_range(2.0, 4.5))
		if absf(q.x) < 2.2:
			q.x += signf(q.x + 0.01) * 2.4
		q.y = _g(q.x, q.z + mouth.z) - mouth.y + 0.2
		tm.hewn(q, Vector3(rng.randf_range(0.7, 1.1), rng.randf_range(0.45, 0.7), rng.randf_range(0.6, 0.9)), "ancient", Vector3(rng.randf_range(-20, 20), rng.randf() * 360.0, rng.randf_range(-25, 25)), false, 0.4)
	for sx in [-1.0, 1.0]:
		var ix: float = sx * rng.randf_range(hw + 2.4, hw + 4.0)
		for k in 22:
			fine.herb("ivy", Vector3(ix + rng.randfn(0, 0.5), top + 0.3 - k * 0.2, 0.75 - k * 0.012), rng.randf_range(1.0, 1.7), rng.randfn(0, 0.3))
	tm.pop()
	_light(mouth + Vector3(0, cy + 0.6, 1.6), 1.2, 6.0, Color(1.0, 0.8, 0.45))
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: vault")
		_warden_statue(mouth + Vector3(sx * (hw + 2.4), 0.0, 1.9), sx * -0.18, 5.2)
	# inside: two more statues and pillars
	var C: Vector3 = anchors.inner
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: vault")
		_warden_statue(C + Vector3(sx * 4.4, 0.0, -2.0), sx * -0.6, 3.6)
		tm.cyl(C + Vector3(sx * 3.2, 0, 2.6), 0.45, 5.6, st, 10, 0.4, true)
	for k in 14:
		await Pace.rest("secret: vault")
		var p := C + Vector3(rng.randf_range(-5, 5), 0.06, rng.randf_range(-4, 3))
		tm.box(p, Vector3(0.14, 0.04, 0.14), "gold_glint", Vector3(0, rng.randf() * 90.0, 0), false)
	_light(C + Vector3(0, 3.0, -4.0), 1.4, 9.0, Color(1.0, 0.8, 0.45))


func _warden_statue(p: Vector3, yaw: float, h: float) -> void:
	var s := h / 5.6
	tm.hewn(p + Vector3(0, 0.3 * s, 0), Vector3(1.9, 0.6, 1.9) * s, String(th.stone), Vector3(0, rad_to_deg(yaw), 0), true, 0.15)
	tm.push(Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.55 * s, 0)))
	SecretShapes.watcher(tm, h * 0.9, "ancient_statue", String(th.glow), true, int(absf(p.x) * 77.0) + 3)
	tm.pop()
	tm.add_shape(TownMesh.cyl_shape(0.8 * s, h), Transform3D(Basis(), p + Vector3(0, h * 0.5, 0)))


# --- Outpost: the Smugglers' Shelf ------------------------------------------

## Root at the stream's lip (x = 140). Steps run west under the lip, turn,
## and come back east to a ledge behind the waterfall.
func _shelf() -> void:
	var st := "stone_big"
	var rock := String(th.rock)
	var face := func(lx: float, ly: float) -> float:
		# local z of the cliff face at (lx, ly): probe from out over the drop
		var w := root.global_transform * Vector3(lx, ly, 30.0)
		var w2 := root.global_transform * Vector3(lx, ly, -12.0)
		var hit: Variant = probe.call(w, w2) if probe.is_valid() else null
		if hit is Vector3:
			return (root.global_transform.affine_inverse() * (hit as Vector3)).z
		return 0.0
	var pts := [Vector3(-3.8, -0.15, 0), Vector3(-17.5, -4.9, 0), Vector3(-21.5, -4.9, 0), Vector3(-21.5, -4.9, 0),
		Vector3(-6.5, -9.8, 0), Vector3(-2.0, -9.8, 0)]
	for i in pts.size():
		await Pace.rest("secret: shelf")
		var p: Vector3 = pts[i]
		var fz: float = maxf(face.call(p.x, p.y - 0.6), face.call(p.x, p.y - 2.5))
		pts[i] = Vector3(p.x, p.y, fz + (1.0 if i < 3 else 3.4))
	# flight one (under the lip, going west), landing, flight two (east, further out)
	_ramp(pts[0], pts[1], 1.7, st, 0.45)
	tm.box(Vector3(pts[2].x + 1.6, pts[2].y - 0.22, pts[2].z + 1.2), Vector3(4.6, 0.45, 4.2), st)
	_ramp(pts[3] + Vector3(1.6, 0, 2.4), pts[4], 1.7, st, 0.45)
	# corbels under the steps
	for t in [0.15, 0.5, 0.85]:
		await Pace.rest("secret: shelf")
		var c: Vector3 = (pts[0] as Vector3).lerp(pts[1], t)
		_rock(c + Vector3(0, -1.1, -0.2), Vector3(1.0, 0.9, 0.9), rock)
		var c2: Vector3 = (pts[3] as Vector3 + Vector3(1.6, 0, 2.4)).lerp(pts[4], t)
		_rock(c2 + Vector3(0, -1.2, -0.6), Vector3(1.1, 1.0, 1.6), rock)
	_rock(Vector3(pts[2].x + 1.6, pts[2].y - 1.6, pts[2].z + 0.8), Vector3(2.6, 1.6, 2.2), rock)
	# invisible kerb on the outer edges so nobody steps off by accident
	_kerb(pts[0] + Vector3(0, 0, 0.95), pts[1] + Vector3(0, 0, 0.95))
	_kerb(pts[3] + Vector3(1.6, 0, 2.4 + 0.95), pts[4] + Vector3(0, 0, 0.95))
	# the ledge behind the falls
	var lz: float = face.call(4.0, -10.4)
	var ledge := Vector3(4.0, -9.8, lz + 2.2)
	tm.box(ledge + Vector3(0, -0.3, 0), Vector3(15.0, 0.6, 4.4), st)
	_rock(ledge + Vector3(0, -1.8, 0.2), Vector3(7.8, 1.6, 2.6), rock)
	_kerb(ledge + Vector3(-7.4, 0, 2.1), ledge + Vector3(7.4, 0, 2.1))
	# overhang hood and side buttresses
	_rock(ledge + Vector3(0, 5.2, -1.3), Vector3(8.6, 1.5, 2.3), rock)   # (the stream falls clear of it: stream_lip.gd)
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: shelf")
		_rock(ledge + Vector3(sx * 8.2, 1.8, 0.0), Vector3(1.8, 3.6, 2.4), rock)
	# smugglers' things: crates, a barrel, rope, a lantern on a hook
	tm.box(ledge + Vector3(-4.6, 0.4, -1.0), Vector3(0.9, 0.8, 0.9), "boards", Vector3(0, 12, 0))
	tm.box(ledge + Vector3(-4.0, 1.2, -1.1), Vector3(0.7, 0.7, 0.7), "boards_grey", Vector3(0, -8, 0))
	tm.cyl(ledge + Vector3(-5.6, 0, 0.2), 0.42, 1.0, "wood_dark", 10, 0.38, true)
	tm.lathe(ledge + Vector3(5.2, 0.02, -0.8), [Vector2(0.5, 0), Vector2(0.55, 0.08), Vector2(0.3, 0.12), Vector2(0, 0.14)], 10, "straw")
	tm.cyl(ledge + Vector3(2.8, 2.6, -1.4), 0.04, 0.5, "iron", 5)
	tm.blob(ledge + Vector3(2.8, 2.35, -1.4), Vector3(0.14, 0.2, 0.14), "lantern", 6, 4)
	_light(ledge + Vector3(2.8, 2.2, -1.0), 1.4, 9.0)
	# a hiding boulder at the top of the steps
	# (a split block with a flake leaned on it, as if the wall's builders had left it; on the side that
	# faces the drop somebody has scratched a boat)
	var b0: Vector3 = pts[0] + Vector3(-1.8, 0.55, -1.8)
	Stones.block(tm, b0 + Vector3(-0.42, 0.18, 0.05), Vector3(1.15, 1.75, 1.45), "ancient_cut", Vector3(3, 14, -7), 9, 0.11, 0.16)
	Stones.block(tm, b0 + Vector3(0.72, 0.0, 0.12), Vector3(0.95, 1.2, 1.25), "ancient_cut", Vector3(-4, -9, 9), 8, 0.12, 0.14)
	Stones.block(tm, b0 + Vector3(0.35, 0.05, -0.86), Vector3(1.25, 1.3, 0.34), "stone_dark_cut", Vector3(24, 6, 4), 7, 0.1, 0.1)
	Stones.block(tm, b0 + Vector3(-1.2, -0.42, -0.5), Vector3(0.62, 0.45, 0.55), "stone_dark_cut", Vector3(5, 38, 8), 4, 0.14)
	tm.tube([b0 + Vector3(0.45, 0.02, 0.79), b0 + Vector3(0.6, -0.1, 0.8), b0 + Vector3(0.82, -0.1, 0.8), b0 + Vector3(0.98, 0.02, 0.79)], [0.008, 0.011, 0.011, 0.008], "bone", 4)
	tm.tube([b0 + Vector3(0.71, -0.08, 0.8), b0 + Vector3(0.71, 0.24, 0.78), b0 + Vector3(0.9, 0.06, 0.79)], [0.008, 0.009, 0.007], "bone", 4)
	tm.add_shape(TownMesh.box_shape(Vector3(2.5, 1.9, 1.6)), Transform3D(Basis(), b0))
	anchors["chest"] = Transform3D(Basis(), ledge + Vector3(0.0, 0.0, -1.2))
	anchors["inner"] = ledge
	anchors["approach"] = Vector3(-2.0, 0.0, -6.0)
	anchors["start"] = pts[0]


func _kerb(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var c := (a + b) * 0.5 + Vector3(0, 0.6, 0)
	var s := BoxShape3D.new()
	s.size = Vector3(0.3, 1.4, Vector3(d.x, 0, d.z).length() + 0.4)
	var yaw := atan2(d.x, d.z)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -atan2(d.y, Vector3(d.x, 0, d.z).length()))
	tm.add_shape(s, Transform3D(basis, c))
	# a few rope posts to show the edge
	var n := int(d.length() / 3.0) + 1
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		tm.cyl(p + Vector3(0, -0.1, 0), 0.07, 1.0, "wood_dark", 5)
	for k in n:
		var p0 := a.lerp(b, float(k) / n) + Vector3(0, 0.82, 0)
		var p1 := a.lerp(b, float(k + 1) / n) + Vector3(0, 0.82, 0)
		tm.tube([p0, (p0 + p1) * 0.5 - Vector3(0, 0.15, 0), p1], [0.025, 0.025, 0.025], "straw", 4)


# --- Outpost: the Whispering Crack ------------------------------------------

## Root on the ground just in front of the Wall's face; local -Z is into the
## Wall. Two fallen slabs lean together into a crevice; inside, an altar and a
## carved tablet against the Wall itself.
func _crack() -> void:
	var st := "stone_dark"
	var C := Vector3(0, 0, -1.5)
	tm.cyl(C + Vector3(0, -2.0, 0), 3.6, 2.05, "flagstone", 14, -1.0, true)
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: crack")
		var lean := Basis(Vector3.FORWARD, sx * 0.34)
		tm.push(Transform3D(lean, C + Vector3(sx * 3.2, 3.4, 0.6)))
		_shape_box(Vector3.ZERO, Vector3(1.4, 8.0, 6.4))
		tm.pop()
		loose.append([C + Vector3(sx * 3.3, 3.2, 0.4), Vector3(1.5, 6.4, 4.4), BeyondRocks.Cut.SPLIT, lean])
		loose.append([C + Vector3(sx * 3.0, 1.6, -2.6), Vector3(1.7, 4.2, 2.6), BeyondRocks.Cut.SPLIT, Basis(Vector3.FORWARD, sx * 0.2)])
		loose.append([C + Vector3(sx * 5.0, 2.3, 0.4), Vector3(2.8, 5.0, 3.8), BeyondRocks.Cut.SPLIT, Basis(Vector3.FORWARD, sx * 0.12)])
		loose.append([C + Vector3(sx * 5.0, 1.0, 1.4), Vector3(2.4, 2.4, 3.2), BeyondRocks.Cut.SPLIT])
		_shape_box(C + Vector3(sx * 5.0, 1.8, 1.4), Vector3(3.2, 4.6, 4.6))   # so high that nothing behind it is a pit
		loose.append([C + Vector3(sx * 3.2, 0.5, 4.5), Vector3(1.5, 1.3, 1.3), BeyondRocks.Cut.SPLIT])
		for k in 5:
			var sz := rng.randf_range(0.2, 0.55)
			loose.append([C + Vector3(sx * rng.randf_range(1.6, 4.6), sz * 0.3, rng.randf_range(3.6, 7.0)), Vector3(sz * 1.3, sz, sz), BeyondRocks.Cut.SPLIT])
		_shape_box(C + Vector3(sx * 3.2, 0.5, 4.5), Vector3(2.1, 1.7, 1.6))
	loose.append([C + Vector3(0, 7.7, -0.2), Vector3(3.2, 1.9, 4.2), BeyondRocks.Cut.SLAB, Basis(Vector3.FORWARD, 0.12)])
	# back: rock fallen from the Wall, and a carved Warden tablet against it
	loose.append([C + Vector3(0, 3.0, -4.6), Vector3(3.4, 5.0, 1.7), BeyondRocks.Cut.SPLIT, Basis()])
	tm.box(C + Vector3(0, 2.2, -2.7), Vector3(2.6, 3.4, 0.5), "carved_dark")
	_glyph(C + Vector3(0, 2.9, -2.43), 0.36, "rune")
	for k in 4:
		await Pace.rest("secret: crack")
		tm.box(C + Vector3(0, 1.6 - k * 0.28, -2.43), Vector3(1.8 - k * 0.2, 0.06, 0.03), "rune", Vector3.ZERO, false)
	# altar
	tm.box(C + Vector3(0, 0.5, -1.4), Vector3(1.4, 1.0, 0.9), st)
	tm.box(C + Vector3(0, 1.05, -1.4), Vector3(1.7, 0.12, 1.1), st)
	for sx in [-1.0, 1.0]:
		await Pace.rest("secret: crack")
		tm.cyl(C + Vector3(sx * 0.65, 1.11, -1.75), 0.06, 0.22, "parchment", 6)
		tm.blob(C + Vector3(sx * 0.65, 1.38, -1.75), Vector3(0.04, 0.07, 0.04), "candle", 5, 3)
	anchors["altar"] = C + Vector3(0, 1.12, -1.3)
	anchors["tablet"] = C + Vector3(0, 1.6, -2.2)
	anchors["inner"] = C
	anchors["approach"] = Vector3(0, 0, 8.0)
	_light(C + Vector3(0, 2.2, -0.6), 1.3, 7.0, Color(0.5, 0.78, 1.0))


# --- Outpost: the Moonwell stone ---------------------------------------------

func _moonstone() -> void:
	tm.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12)), Vector3(0, 0, 0)))
	tm.box(Vector3(0, 0.5, 0), Vector3(1.8, 1.1, 0.5), "stone_big")
	tm.pop()
	SecretShapes.stones(root, [[Vector3(1.0, 0.1, 0.35), Vector3(0.5, 0.34, 0.42), BeyondRocks.Cut.WORN], [Vector3(-1.05, 0.05, 0.1), Vector3(0.34, 0.22, 0.3), BeyondRocks.Cut.WORN]], rng)
	tm.herb("bush", Vector3(-0.8, 0, 0.5), 0.5, 0.7)
	anchors["face"] = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12)), Vector3(0, 0.55, 0.26))
	anchors["inner"] = Vector3.ZERO
	anchors["approach"] = Vector3(0, 0, 4.0)

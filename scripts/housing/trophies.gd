extends RefCounted
## The bosses you have beaten look down from the wall of your own house
## (homestead_site.gd). Heads cut from the sculpted bodies by
## tests/bake_trophies.gd, each on a carved oak shield. Read on a worker, so
## walking past your house costs nothing.

const DIR := "res://models/trophies/"
const BossLook := preload("res://scripts/bosses/boss_look.gd")

## "front": everything ahead of this (z in the body's own space) comes along with the
## head, so a mane or a brow is not torn; "half": baked with half the triangles; "size": how large it hangs; "up": how high (m);
## "turn": tilt.
const HEADS := {
	"old_gnasher": {"size": 1.2, "front": -0.62, "half": true}, "rootwarden": {"size": 1.25, "up": 0.10}, "ashmaw": {"size": 1.3}, "hrimgar": {"size": 1.3, "up": 0.06},
	"hollow_king": {"size": 0.9, "up": 0.08}, "varkhul": {"up": 0.04}, "glasswarden": {}, "sandmaw": {"size": 1.1, "half": true},
	"bog_mother": {"size": 1.15, "front": -0.42, "sunk": 0.16}, "kharzul": {"up": 0.03}, "rimecoil": {"size": 1.3}, "sun_scorned": {"size": 0.95, "up": 0.04},
}

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const SEEN := 13.0               # metres: about the size of the house
const WIDE := 0.6                # metres: a head hangs about this wide, whatever it wore it on

static var _shield: Mesh


## Those of `slain` that make a trophy, the latest first: it gets the best place.
static func won(slain: Array) -> Array:
	var out := []
	for id: Variant in slain:
		if HEADS.has(String(id)) and not out.has(String(id)):
			out.push_front(String(id))
	return out


## Where they hang in a house `w` by `d`, best places first: two large ones beside
## the door, one over it, the rest clear of the windows and round the corners.
## A shed has room for the six latest.
## [place on the wall, yaw, how large]
static func hooks(w: float, d: float, big: bool) -> Array:
	var x := w * 0.5 - TownBuilding.T - 0.02
	var z := d * 0.5 - TownBuilding.T - 0.02
	var out := []
	if big:
		out = [[Vector3(3.3, 2.15, z), PI, 1.5], [Vector3(-3.3, 2.15, z), PI, 1.5], [Vector3(0, 3.16, z), PI, 0.95]]
		for at: float in [1.42, 2.08]:
			for s: float in [-1.0, 1.0]:
				out.append([Vector3(s * at, 3.1, z), PI, 0.88])
		for at: float in [z - 0.95, z - 1.7]:
			for s: float in [-1.0, 1.0]:
				out.append([Vector3(s * x, 3.1, at), -s * PI * 0.5, 0.88])
		out.append([Vector3(-x, 3.1, z - 2.45), PI * 0.5, 0.88])
	else:
		out = [[Vector3(1.75, 1.98, z), PI, 1.4], [Vector3(-1.75, 1.98, z), PI, 1.4]]
		for y: float in [2.45, 1.62]:
			for s: float in [-1.0, 1.0]:
				out.append([Vector3(s * 2.55, y, z), PI, 0.9])
	return out


## Hangs them all in the house at `at`. Await it; `on` may be gone by the time the
## heads have been read.
static func hang(on: Node3D, slain: Array, at: Vector3, w: float, d: float, big: bool) -> void:
	var places := hooks(w, d, big)
	var ids := won(slain).slice(0, places.size())
	if ids.is_empty():
		return
	var heads := {}
	await Pace.on_worker(func() -> void:
		for id: String in ids:
			heads[id] = load(DIR + id + ".res"), "home: trophies")
	if not is_instance_valid(on):
		return
	var boards := MultiMeshInstance3D.new()
	boards.name = "TrophyShields"
	boards.multimesh = MultiMesh.new()
	boards.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	boards.multimesh.mesh = shield()
	boards.multimesh.instance_count = ids.size()
	boards.position = at
	boards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boards.visibility_range_end = SEEN
	on.add_child(boards)
	for i in ids.size():
		var where := Transform3D(Basis(Vector3.UP, places[i][1]).scaled(Vector3.ONE * float(places[i][2])), places[i][0])
		boards.multimesh.set_instance_transform(i, where)
		var t := make(ids[i], heads[ids[i]])
		t.transform = where.translated(at)
		on.add_child(t)
		await Pace.rest("home: one trophy")
		if not is_instance_valid(on):
			return


## One head: the wall behind the origin, looking along +Z.
static func make(id: String, head: ArrayMesh) -> Node3D:
	var how: Dictionary = HEADS[id]
	var out := Node3D.new()
	out.name = "Trophy_" + id
	var h := MeshInstance3D.new()
	h.name = "Head"
	h.mesh = head
	var box := head.get_aabb()
	var s := WIDE * float(how.get("size", 1.0)) / maxf(maxf(box.end.x, -box.position.x) * 2.0, box.size.y * 0.85)
	var tilt := Basis(Vector3.RIGHT, float(how.get("turn", 0.0)))
	h.basis = Basis(Vector3.UP, PI) * tilt * Basis.from_scale(Vector3.ONE * s)
	var mid := box.get_center()
	var back := box.end.z - float(how.get("sunk", 0.12)) * box.size.z      # that much of it is in the board
	h.position = h.basis * -Vector3(0.0, mid.y, back) + Vector3(0, float(how.get("up", 0.02)), 0.05)
	var mats := _skins(id, head)
	for i in mats.size():
		h.set_surface_override_material(i, mats[i])
	h.visibility_range_end = SEEN
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.add_child(h)
	return out


## The materials it wore alive, but nothing in its eyes any more.
static func _skins(id: String, head: ArrayMesh) -> Array:
	var rig := MobRig.new()
	rig.def = MobCatalog.get_def(StringName(id))
	rig.plan = rig.def.plan
	rig.size = 0.3
	rig._make_materials()
	var skin := MobBody.new()
	skin.rig = rig
	var look := BossLook.new()
	look.rig = rig
	look._make_materials()
	var out := []
	for i in head.get_surface_count():
		var part := head.surface_get_name(i)
		if part in ["eye", "glow", "look_eye", "look_glow"]:
			out.append(ArtStyle.creature(Color(0.05, 0.045, 0.04), {"specular_strength": 0.5, "specular_glossiness": 90.0, "rim_strength": 0.0}))
		elif part.begins_with("look_"):
			out.append(look._mats[part.substr(5)])
		else:
			out.append(skin._material(part))
	look._set_heat(0.0, 0.0)
	look.free()
	skin.free()
	rig.free()
	return out


## An oak shield with a turned edge and an empty brass plate.
static func shield() -> Mesh:
	if _shield == null:
		var tm := TownMesh.new()
		var edge := []
		for k in 28:
			var a := TAU * k / 28.0
			var c := Vector2(sin(a), cos(a))
			var x := signf(c.x) * pow(absf(c.x), 0.75) * 0.30
			var y := c.y * (0.33 if c.y > 0.0 else 0.43)
			if c.y < 0.0:
				x *= 1.0 - 0.35 * c.y * c.y
			elif absf(c.x) < 0.5:
				y += 0.035 * (1.0 - absf(c.x) * 2.0)      # a small peak
			edge.append(Vector3(x, y, 0))
		var rim := []
		for k in 29:
			var p: Vector3 = edge[k % 28]
			var q: Vector3 = edge[(k + 1) % 28]
			if k < 28:
				var f := Vector3(0, 0, 0.05)
				tm.tri(f + Vector3(0, 0, 0.004), q * 0.9 + f, p * 0.9 + f, "timber")
				tm.quad(p * 0.9 + f, q * 0.9 + f, q + Vector3(0, 0, 0.03), p + Vector3(0, 0, 0.03), "timber")
				tm.quad(p + Vector3(0, 0, 0.03), q + Vector3(0, 0, 0.03), q, p, "wood_dark")
			rim.append(p * 0.965 + Vector3(0, 0, 0.036))
		tm.tube(rim, rim.map(func(_p: Vector3) -> float: return 0.017), "wood_dark", 7)
		tm.box(Vector3(0, -0.345, 0.055), Vector3(0.15, 0.045, 0.012), "brass", Vector3.ZERO, false)
		var holder := Node3D.new()
		_shield = tm.commit(holder, "Shield", false).mesh
		holder.free()
	return _shield

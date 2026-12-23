extends RefCounted
## The bosses you have beaten look down from the wall of your own house
## (homestead_site.gd). Heads cut from the sculpted bodies by
## tests/bake_trophies.gd, each on a carved oak shield. Read on a worker, so
## walking past your house costs nothing.

const DIR := "res://models/trophies/"
const BossLook := preload("res://scripts/bosses/boss_look.gd")

## In the order they hang: the middle first. "neck": how much comes along with the
## head (m, in the body's own space); "size": how large it hangs; "turn": tilt.
const HEADS := {
	"old_gnasher": {}, "rootwarden": {}, "ashmaw": {}, "hrimgar": {}, "hollow_king": {}, "varkhul": {},
	"glasswarden": {}, "sandmaw": {}, "bog_mother": {}, "kharzul": {}, "rimecoil": {}, "sun_scorned": {},
}

const WIDE := 0.6                # metres: a head hangs about this wide, whatever it wore it on

static var _shield: Mesh


## Those of `slain` that make a trophy, in their order on the wall.
static func won(slain: Array) -> Array:
	return HEADS.keys().filter(func(id: String) -> bool: return slain.has(id) or slain.has(StringName(id)))


## One trophy: its back against the wall at the origin, looking along +Z.
static func make(id: String, head: ArrayMesh) -> Node3D:
	var how: Dictionary = HEADS[id]
	var out := Node3D.new()
	out.name = "Trophy_" + id
	var board := MeshInstance3D.new()
	board.name = "Shield"
	board.mesh = shield()
	out.add_child(board)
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
			out.append(ArtStyle.creature((rig.def.colors.eye as Color).darkened(0.6), {"specular_strength": 1.2, "specular_glossiness": 90.0}))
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

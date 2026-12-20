@tool
class_name ChestModels
extends RefCounted
## Every kind of chest in the game, plain to amazing, built from real parts:
## separate boards with grain, iron straps with rivets, hasps, padlocks, side
## handles, carved panels, filigree, feet, gems, runes. Drawn with TownMesh, so
## a chest costs two meshes (body + lid) whatever its detail.
##
## Conventions: chest origin is the floor under its middle, the front faces +Z,
## the lid hinges along the back top edge. Lid geometry is drawn in the lid
## TownMesh pushed by the hinge, so the same code can draw a closed chest into
## a building (draw_closed) or an opening one (make, used by LootCache).
##
##   var kind := ChestModels.pick(tier, theme, seed)
##   var info := ChestModels.make(node, kind, seed)   # info.pivot = lid node
##   ChestModels.draw_closed(tm, "trunk", seed, pos, yaw_deg)
##
## Test renders: tests/chest_shots.gd.

## kind -> name, tier range, themes where it shows up more (empty = anywhere),
## plain = fit for houses in town.
const KINDS := {
	"satchel": {"name": "Lost satchel", "min": 1, "max": 1, "themes": [], "plain": false},
	"hamper": {"name": "Wicker hamper", "min": 1, "max": 2, "themes": ["vale", "outpost", "deepwood"], "plain": true},
	"crate": {"name": "Supply crate", "min": 1, "max": 2, "themes": [], "plain": true},
	"footlocker": {"name": "Footlocker", "min": 2, "max": 2, "themes": [], "plain": true},
	"trunk": {"name": "Iron-banded trunk", "min": 2, "max": 3, "themes": [], "plain": true},
	"traveller": {"name": "Traveller's trunk", "min": 2, "max": 3, "themes": [], "plain": true},
	"rootbound": {"name": "Root-bound chest", "min": 2, "max": 4, "themes": ["deepwood", "vale", "mire"], "plain": false},
	"ornate": {"name": "Ornate chest", "min": 3, "max": 3, "themes": [], "plain": false},
	"bonebound": {"name": "Bone-bound chest", "min": 3, "max": 4, "themes": ["mire", "ashen", "badlands"], "plain": false},
	"frostbound": {"name": "Frost-bound chest", "min": 3, "max": 5, "themes": ["frost", "shimmer", "highlands"], "plain": false},
	"royal": {"name": "Royal coffer", "min": 3, "max": 4, "themes": [], "plain": false},
	"reliquary": {"name": "Reliquary", "min": 4, "max": 4, "themes": [], "plain": false},
	"casket": {"name": "Ancient casket", "min": 4, "max": 5, "themes": ["highlands", "badlands", "vault", "shimmer"], "plain": false},
	"vault": {"name": "Vault coffer", "min": 5, "max": 5, "themes": ["vault"], "plain": false},
	"hoard": {"name": "Dragon-hoard chest", "min": 5, "max": 5, "themes": ["ashen", "badlands"], "plain": false},
}

const TOWN_PLAIN := ["footlocker", "trunk", "traveller", "crate", "hamper", "footlocker", "trunk"]
const TOWN_FINE := ["ornate", "royal", "trunk"]


static func kind_name(kind: String) -> String:
	return String(KINDS.get(kind, {}).get("name", "Chest"))


## A kind for a loot chest of this tier in this theme. Same seed, same chest.
static func pick(tier: int, theme: String, seed_value: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var names: Array = []
	var weights: Array = []
	for k: String in KINDS:
		var d: Dictionary = KINDS[k]
		if tier < int(d.min) or tier > int(d.max):
			continue
		var th: Array = d.themes
		var w := 1.0
		if not th.is_empty():
			w = 3.0 if theme in th else (0.35 if k in ["rootbound", "frostbound", "bonebound", "hoard"] else 0.8)
		names.append(k)
		weights.append(w)
	if names.is_empty():
		return "trunk"
	return names[rng.rand_weighted(PackedFloat32Array(weights))]


## A chest for a house in town: plain ones, or fine ones when it holds treasure.
static func pick_town(seed_value: int, fine := false) -> String:
	var list: Array = TOWN_FINE if fine else TOWN_PLAIN
	return list[absi(seed_value) % list.size()]


static func seed_at(p: Vector3) -> int:
	return hash(Vector3i(roundi(p.x * 10.0), roundi(p.y * 10.0), roundi(p.z * 10.0)))


## Builds body + lid under parent. Returns the design info plus
## "pivot" (the Node3D that the lid swings on) and "body" (MeshInstance3D).
static func make(parent: Node3D, kind: String, seed_value: int) -> Dictionary:
	var b := TownMesh.new()
	var l := TownMesh.new()
	var info := build(kind, seed_value, b, l)
	info["body"] = b.commit(parent, "ChestBody")
	var pivot := Node3D.new()
	pivot.name = "LidPivot"
	pivot.position = info.hinge
	parent.add_child(pivot)
	var holder := Node3D.new()
	holder.name = "Lid"
	holder.position = -(info.hinge as Vector3)
	pivot.add_child(holder)
	l.commit(holder, "ChestLid")
	info["pivot"] = pivot
	return info


## A closed chest drawn straight into a building's TownMesh, with a collider.
static func draw_closed(tm: TownMesh, kind: String, seed_value: int, pos: Vector3, yaw_deg: float) -> Dictionary:
	tm.push_at(pos, yaw_deg)
	var info := build(kind, seed_value, tm, tm)
	var bs := BoxShape3D.new()
	bs.size = info.size
	tm.add_shape(bs, Transform3D(Basis(), Vector3(0, bs.size.y * 0.5, 0)))
	tm.pop()
	return info


## Draws the chest. Returns {hinge, size, open (lid angle, rad), slide
## (lid offset when open), light (Color), gold (bool: treasure shows inside)}.
static func build(kind: String, seed_value: int, b: TownMesh, l: TownMesh) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var info := {"open": -1.9, "slide": Vector3.ZERO, "light": Color(1.0, 0.82, 0.5), "gold": false}
	match kind:
		"satchel": _satchel(b, l, rng, info)
		"hamper": _hamper(b, l, rng, info)
		"crate": _crate(b, l, rng, info)
		"footlocker": _footlocker(b, l, rng, info)
		"traveller": _traveller(b, l, rng, info)
		"rootbound": _rootbound(b, l, rng, info)
		"ornate": _ornate(b, l, rng, info)
		"bonebound": _bonebound(b, l, rng, info)
		"frostbound": _frostbound(b, l, rng, info)
		"royal": _royal(b, l, rng, info)
		"reliquary": _reliquary(b, l, rng, info)
		"casket": _casket(b, l, rng, info)
		"vault": _vault(b, l, rng, info)
		"hoard": _hoard(b, l, rng, info)
		_: _trunk(b, l, rng, info)
	return info


# --- parts ------------------------------------------------------------------------

static func _lid_begin(l: TownMesh, info: Dictionary, hinge: Vector3, size: Vector3) -> void:
	info["hinge"] = hinge
	info["size"] = size
	l.push(Transform3D(Basis(), hinge))


## Open-topped box of boards: floor, four walls of `rows` boards each, a liner.
static func _planked(t: TownMesh, w: float, h: float, d: float, th: float, mat: String, rng: RandomNumberGenerator,
		rows := 3, y0 := 0.0, liner := "wood_dark") -> void:
	var bh := h / rows
	for r in rows:
		var y := y0 + bh * (r + 0.5)
		var j := rng.randf_range(-0.004, 0.006)
		t.box(Vector3(0, y, d * 0.5 - th * 0.5 + j * 0.5), Vector3(w, bh - 0.006, th + j), mat, Vector3(0, 0, rng.randf_range(-0.3, 0.3)), false)
		j = rng.randf_range(-0.004, 0.006)
		t.box(Vector3(0, y, -d * 0.5 + th * 0.5 - j * 0.5), Vector3(w, bh - 0.006, th + j), mat, Vector3.ZERO, false)
		for sx in [-1.0, 1.0]:
			j = rng.randf_range(-0.004, 0.006)
			t.box(Vector3(sx * (w * 0.5 - th * 0.5 + j * 0.5), y, 0), Vector3(th + j, bh - 0.006, d - th * 2.0), mat, Vector3.ZERO, false)
	# liner (hides the seams from inside) and floor
	t.box(Vector3(0, y0 + h * 0.5, 0), Vector3(w - th * 2.2, h - 0.01, d - th * 2.2), liner, Vector3.ZERO, false, 4)
	t.box(Vector3(0, y0 + th * 0.5 + 0.01, 0), Vector3(w - th * 2.0, th, d - th * 2.0), liner, Vector3.ZERO, false)


## TownMesh.tube with radii given at a few points (or one), spread over all points.
static func _tb(t: TownMesh, pts: Array, radii: Array, mat: String, sides := 6) -> void:
	var rs: Array = []
	for k in pts.size():
		var f := float(k) / maxf(pts.size() - 1, 1) * (radii.size() - 1)
		var i := mini(int(f), radii.size() - 1)
		var j := mini(i + 1, radii.size() - 1)
		rs.append(lerpf(float(radii[i]), float(radii[j]), f - i))
	t.tube(pts, rs, mat, sides)


## A thin glowing frame round the underside edge of a lid (light from the seam).
static func _seam(l: TownMesh, w: float, d: float, cz: float, y: float, mat: String) -> void:
	for sz in [-0.5, 0.5]:
		l.box(Vector3(0, y, cz + sz * d), Vector3(w, 0.006, 0.014), mat, Vector3.ZERO, false)
	for sx in [-0.5, 0.5]:
		l.box(Vector3(sx * w, y, cz), Vector3(0.014, 0.006, d), mat, Vector3.ZERO, false)


static func _rivet(t: TownMesh, p: Vector3, r: float, mat := "iron") -> void:
	t.blob(p, Vector3(r, r * 0.8, r), mat, 5, 2)


## Iron angle brackets down the four upright edges of a w x h x d body.
static func _corners(t: TownMesh, w: float, h: float, d: float, mat: String, y0 := 0.0, size := 0.07, rivets := true) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cx: float = sx * (w * 0.5 + 0.006)
			var cz: float = sz * (d * 0.5 + 0.006)
			t.box(Vector3(cx - sx * size * 0.5, y0 + h * 0.5, cz), Vector3(size, h + 0.01, 0.012), mat, Vector3.ZERO, false)
			t.box(Vector3(cx, y0 + h * 0.5, cz - sz * size * 0.5), Vector3(0.012, h + 0.01, size), mat, Vector3.ZERO, false)
			if rivets:
				for k in 3:
					var y := y0 + h * (0.2 + 0.3 * k)
					_rivet(t, Vector3(cx - sx * size * 0.55, y, cz + sz * 0.008), 0.011, mat)
					_rivet(t, Vector3(cx + sx * 0.008, y, cz - sz * size * 0.55), 0.011, mat)


## Arc of a barrel lid from the back (z=0) to the front (z=d), apex `rise`
## above y0. Returns [[point, outward normal], ...] (n+1 entries).
static func _arc(d: float, rise: float, n: int, y0 := 0.0) -> Array:
	var R := (d * d * 0.25 + rise * rise) / (2.0 * rise)
	var yc := y0 + rise - R
	var phi0 := asin(clampf(d * 0.5 / R, -1.0, 1.0))
	var out: Array = []
	for k in n + 1:
		var phi := lerpf(-phi0, phi0, float(k) / n)
		var nrm := Vector3(0, cos(phi), sin(phi))
		out.append([Vector3(0, yc, d * 0.5) + nrm * R, nrm])
	return out


## A barrel lid of n staves, with filled ends.
static func _dome(l: TownMesh, w: float, d: float, rise: float, y0: float, n: int, mat: String, rng: RandomNumberGenerator,
		th := 0.035, end_mat := "") -> Array:
	var arc := _arc(d, rise, n, y0)
	for k in n:
		var p0: Vector3 = arc[k][0]
		var p1: Vector3 = arc[k + 1][0]
		var nm: Vector3 = ((arc[k][1] as Vector3) + (arc[k + 1][1] as Vector3)).normalized()
		var tng := p1 - p0
		var a := atan2(tng.y, tng.z)
		var j := rng.randf_range(-0.003, 0.005)
		l.box((p0 + p1) * 0.5 - nm * (th * 0.5 - j), Vector3(w + rng.randf_range(-0.004, 0.004), th, tng.length() + 0.004), mat,
				Vector3(-rad_to_deg(a), 0, 0), false)
	var em := mat if end_mat == "" else end_mat
	for sx in [-1.0, 1.0]:
		var c := Vector3(sx * w * 0.5, y0, d * 0.5)
		for k in n:
			var a0: Vector3 = arc[k][0]
			var a1: Vector3 = arc[k + 1][0]
			var nx := Vector3(sx, 0, 0)
			l.tri(c, Vector3(sx * w * 0.5, a0.y, a0.z), Vector3(sx * w * 0.5, a1.y, a1.z), em, [], [nx, nx, nx])
	return arc


## A strap over a barrel lid at x, sitting on its outside.
static func _dome_band(l: TownMesh, arc: Array, x: float, width: float, mat: String, th := 0.012, rivet_every := 2, lift := 0.0) -> void:
	for k in arc.size() - 1:
		var p0: Vector3 = arc[k][0]
		var p1: Vector3 = arc[k + 1][0]
		var nm: Vector3 = ((arc[k][1] as Vector3) + (arc[k + 1][1] as Vector3)).normalized()
		var tng := p1 - p0
		var a := atan2(tng.y, tng.z)
		l.box(Vector3(x, 0, 0) + (p0 + p1) * 0.5 + nm * (th * 0.5 + lift), Vector3(width, th, tng.length() + 0.006), mat, Vector3(-rad_to_deg(a), 0, 0), false)
		if rivet_every > 0 and k % rivet_every == 0 and k > 0:
			_rivet(l, Vector3(x, 0, 0) + p0 + (arc[k][1] as Vector3) * (th + lift), 0.012, mat)


## Ring handle on a side of the body (sx = -1/1), with a mounting plate.
static func _side_handle(t: TownMesh, x: float, y: float, mat: String, r := 0.07, rope := false) -> void:
	var sx := signf(x)
	t.box(Vector3(x + sx * 0.006, y, 0), Vector3(0.012, 0.1, 0.16), mat if not rope else "iron", Vector3.ZERO, false)
	var pts: Array = []
	for k in 9:
		var a := PI * k / 8.0
		pts.append(Vector3(x + sx * (0.025 + sin(a) * 0.03), y - sin(a) * r * 0.9, -cos(a) * r))
	_tb(t, pts, [0.012 if not rope else 0.016], "rope" if rope else mat, 6)


## Lock plate with a keyhole, on the front face (z = fz).
static func _lock_plate(t: TownMesh, y: float, fz: float, mat: String, size := Vector2(0.14, 0.17), fancy := false) -> void:
	t.box(Vector3(0, y, fz + 0.008), Vector3(size.x, size.y, 0.016), mat, Vector3.ZERO, false)
	if fancy:
		t.box(Vector3(0, y + size.y * 0.5, fz + 0.01), Vector3(size.x * 0.6, size.x * 0.6, 0.016), mat, Vector3(0, 0, 45), false)
		t.box(Vector3(0, y - size.y * 0.5, fz + 0.01), Vector3(size.x * 0.6, size.x * 0.6, 0.016), mat, Vector3(0, 0, 45), false)
	t.cyl(Vector3(0, y + 0.012, fz + 0.016), 0.014, 0.002, "void", 8)
	t.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y + 0.012, fz + 0.012)))
	t.cyl(Vector3.ZERO, 0.013, 0.01, "void", 8)
	t.pop()
	t.box(Vector3(0, y - 0.012, fz + 0.017), Vector3(0.012, 0.03, 0.006), "void", Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			_rivet(t, Vector3(sx * size.x * 0.36, y + sy * size.y * 0.38, fz + 0.016), 0.009, mat)


## A hanging padlock in front of the body at (0, y, fz).
static func _padlock(t: TownMesh, y: float, fz: float, mat := "iron") -> void:
	t.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y - 0.06, fz + 0.035)))
	t.cyl(Vector3(0, -0.015, 0), 0.04, 0.03, mat, 10)
	t.pop()
	var pts: Array = []
	for k in 9:
		var a := PI * k / 8.0
		pts.append(Vector3(cos(a) * 0.026, y - 0.06 + 0.03 + sin(a) * 0.035, fz + 0.035))
	_tb(t, pts, [0.007], mat, 5)
	t.box(Vector3(0, y - 0.065, fz + 0.051), Vector3(0.008, 0.016, 0.004), "void", Vector3.ZERO, false)


## A hasp hanging from the lid front over the lock (lid frame, front at z=d).
static func _hasp(l: TownMesh, d: float, y_top: float, length: float, mat: String) -> void:
	l.box(Vector3(0, y_top - length * 0.5, d + 0.014), Vector3(0.05, length, 0.012), mat, Vector3.ZERO, false)
	l.box(Vector3(0, y_top - length + 0.01, d + 0.022), Vector3(0.03, 0.03, 0.012), mat, Vector3.ZERO, false)
	_rivet(l, Vector3(0, y_top - 0.02, d + 0.022), 0.01, mat)


## Hinge straps on the back (body side, ends at the hinge line y).
static func _back_hinges(t: TownMesh, w: float, y: float, bz: float, mat: String) -> void:
	for sx in [-0.3, 0.3]:
		t.box(Vector3(sx * w, y - 0.08, bz - 0.008), Vector3(0.05, 0.16, 0.012), mat, Vector3.ZERO, false)
		t.push(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx * w - 0.04, y, bz - 0.012)))
		t.cyl(Vector3.ZERO, 0.014, 0.08, mat, 6)
		t.pop()


## A spiral of wire (filigree) in the plane through c spanned by u, v.
static func _scroll(t: TownMesh, c: Vector3, u: Vector3, v: Vector3, r: float, turns: float, mat: String, rad := 0.006, flip := 1.0) -> void:
	var pts: Array = []
	var n := int(10 * turns) + 2
	for k in n:
		var f := float(k) / (n - 1)
		var a := f * TAU * turns * flip
		var rr := r * (1.0 - f * 0.8)
		pts.append(c + u * cos(a) * rr + v * sin(a) * rr)
	_tb(t, pts, [rad], mat, 4)


## Ball-and-claw foot at p.
static func _claw_foot(t: TownMesh, p: Vector3, mat: String, ball := "brass") -> void:
	t.blob(p + Vector3(0, 0.045, 0), Vector3(0.045, 0.045, 0.045), ball, 8, 5)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var dir := Vector3(cos(a), 0, sin(a))
		_tb(t, [p + Vector3(0, 0.1, 0), p + dir * 0.04 + Vector3(0, 0.07, 0), p + dir * 0.055 + Vector3(0, 0.02, 0)], [0.016, 0.012, 0.006], mat, 5)
	t.cyl(p + Vector3(0, 0.085, 0), 0.04, 0.03, mat, 8, 0.05)


## A faceted crystal pointing along dir.
static func _crystal(t: TownMesh, base: Vector3, dir: Vector3, length: float, r: float, mat := "crystal") -> void:
	var up := dir.normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	t.push(Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), base))
	t.lathe(Vector3.ZERO, [Vector2(0, -0.02), Vector2(r, 0.05 * length), Vector2(r * 0.95, 0.72 * length), Vector2(0, length)], 6, mat)
	t.pop()


static func _gem(t: TownMesh, p: Vector3, r: float, mat: String, facing := Vector3.BACK) -> void:
	t.push(Transform3D(Basis.looking_at(-facing, Vector3.UP if absf(facing.y) < 0.9 else Vector3.BACK) * Basis(Vector3.RIGHT, PI * 0.5), p))
	t.lathe(Vector3.ZERO, [Vector2(0, -0.005), Vector2(r * 1.25, 0.0), Vector2(r, r * 0.45), Vector2(0, r * 0.75)], 6, "gold")
	t.lathe(Vector3(0, r * 0.2, 0), [Vector2(0, 0), Vector2(r, 0.0), Vector2(r * 0.6, r * 0.55), Vector2(0, r * 0.7)], 6, mat)
	t.pop()


## Coins and a gem or two heaped inside, seen when the lid opens.
static func _treasure(t: TownMesh, w: float, d: float, y: float, rng: RandomNumberGenerator, amount := 1.0) -> void:
	t.blob(Vector3(0, y, 0), Vector3(w * 0.36, 0.06 * amount, d * 0.32), "gold", 8, 3)
	t.blob(Vector3(w * 0.1, y + 0.03 * amount, -0.03), Vector3(0.05, 0.02, 0.05), "gold_glint", 6, 2)
	for k in int(8 * amount):
		var p := Vector3(rng.randf_range(-w, w) * 0.35, y + 0.04 * amount + rng.randf_range(0, 0.03), rng.randf_range(-d, d) * 0.3)
		t.push(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))), p))
		t.cyl(Vector3.ZERO, 0.025, 0.006, "gold", 7)
		t.pop()
	if amount >= 1.0:
		_gem(t, Vector3(w * 0.12, y + 0.06, 0.02), 0.03, ["gem_red", "gem_blue", "gem_green", "gem_violet"][rng.randi() % 4], Vector3.UP)


# --- plain kinds ------------------------------------------------------------------

## A leather satchel dropped on the ground, flap buckled, strap trailing.
static func _satchel(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 0.56
	var h := 0.4
	var d := 0.3
	# a soft leather pack: a box body with rounded ends and a sagging bottom
	b.box(Vector3(0, h * 0.5, 0), Vector3(w - 0.08, h - 0.04, d), "sackcloth", Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		b.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * (w * 0.5 - 0.06), h * 0.5, -d * 0.5)))
		b.cyl(Vector3.ZERO, h * 0.48, d, "sackcloth", 10)
		b.pop()
	b.blob(Vector3(0, 0.04, 0), Vector3(w * 0.5, 0.05, d * 0.52), "leather_dark", 10, 3)
	# a side pocket with its own buckle
	b.box(Vector3(w * 0.5 + 0.02, h * 0.38, 0), Vector3(0.06, 0.18, d * 0.7), "leather_dark", Vector3.ZERO, false)
	b.box(Vector3(w * 0.5 + 0.052, h * 0.42, 0), Vector3(0.006, 0.03, 0.04), "brass", Vector3.ZERO, false)
	# a bedroll strapped under it
	b.push(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-w * 0.5 - 0.02, 0.1, d * 0.1)))
	b.cyl(Vector3.ZERO, 0.1, w + 0.04, "cloth_red", 10)
	b.pop()
	for x in [-0.15, 0.15]:
		b.box(Vector3(x, 0.1, d * 0.1 + 0.0), Vector3(0.03, 0.21, 0.21), "leather_dark", Vector3.ZERO, false)
	# the shoulder strap lying in a loose loop
	var sp: Array = []
	for k in 10:
		var a := -0.4 + k * 0.4
		sp.append(Vector3(w * 0.5 + 0.18 + cos(a) * 0.18, 0.01, sin(a) * 0.16 + 0.04))
	_tb(b, sp, [0.01], "leather_dark", 4)
	for k in 3:
		b.cyl(Vector3(-w * 0.55 - k * 0.07, 0.0, d * 0.7 + rng.randf_range(-0.05, 0.05)), 0.022, 0.006, "gold", 7)
	_lid_begin(l, info, Vector3(0, h, -d * 0.5), Vector3(w + 0.1, h, d + 0.1))
	# the flap: over the top and halfway down the front, rounded end
	l.box(Vector3(0, 0.012, d * 0.5), Vector3(w - 0.04, 0.024, d + 0.02), "leather", Vector3.ZERO, false)
	l.box(Vector3(0, -h * 0.22, d + 0.022), Vector3(w * 0.62, h * 0.44, 0.02), "leather", Vector3.ZERO, false)
	l.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -h * 0.44, d + 0.012)))
	l.cyl(Vector3.ZERO, w * 0.31, 0.02, "leather", 12)
	l.pop()
	for x in [-0.1, 0.1]:
		l.box(Vector3(x, -h * 0.5, d + 0.04), Vector3(0.035, 0.12, 0.008), "leather_dark", Vector3.ZERO, false)
		l.box(Vector3(x, -h * 0.52, d + 0.046), Vector3(0.05, 0.04, 0.006), "brass", Vector3.ZERO, false)
	l.pop()
	info.open = -1.2
	info.light = Color(1.0, 0.8, 0.55)


## A wicker basket with a lid, a striped cloth peeking out.
static func _hamper(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 0.7
	var h := 0.45
	var d := 0.45
	for sx in [-1.0, 1.0]:
		b.box(Vector3(0, h * 0.5, sx * d * 0.5), Vector3(w, h, 0.03), "wicker", Vector3(sx * 4.0, 0, 0), false)
		b.box(Vector3(sx * w * 0.5, h * 0.5, 0), Vector3(0.03, h, d), "wicker", Vector3(0, 0, -sx * 4.0), false)
	b.box(Vector3(0, 0.02, 0), Vector3(w - 0.04, 0.03, d - 0.04), "wicker", Vector3.ZERO, false)
	# woven rims and upright staves
	for y in [0.03, h]:
		var r := [Vector3(-w * 0.52, y, -d * 0.52), Vector3(w * 0.52, y, -d * 0.52), Vector3(w * 0.52, y, d * 0.52), Vector3(-w * 0.52, y, d * 0.52), Vector3(-w * 0.52, y, -d * 0.52)]
		_tb(b, r, [0.02], "wicker", 5)
	for k in 7:
		var x := -w * 0.45 + k * w * 0.15
		for sz in [-1.0, 1.0]:
			b.box(Vector3(x, h * 0.5, sz * (d * 0.5 + 0.018)), Vector3(0.014, h, 0.01), "rope", Vector3(sz * 4.0, 0, 0), false)
	# cloth spilling over the front rim
	b.box(Vector3(rng.randf_range(-0.1, 0.1), h - 0.02, d * 0.5 + 0.02), Vector3(0.22, 0.1, 0.02), "cloth_stripe", Vector3(10, 0, 0), false)
	b.blob(Vector3(0, h - 0.06, 0), Vector3(w * 0.4, 0.06, d * 0.36), "cloth_cream", 8, 3)
	# strap and toggle
	b.box(Vector3(0, h - 0.08, d * 0.5 + 0.028), Vector3(0.04, 0.12, 0.01), "leather_dark", Vector3.ZERO, false)
	b.cyl(Vector3(0, h - 0.13, d * 0.5 + 0.03), 0.012, 0.03, "wood_dark", 6)
	_lid_begin(l, info, Vector3(0, h, -d * 0.5), Vector3(w, h + 0.05, d))
	l.box(Vector3(0, 0.025, d * 0.5), Vector3(w + 0.04, 0.035, d + 0.04), "wicker", Vector3.ZERO, false)
	_tb(l, [Vector3(-w * 0.53, 0.03, -0.02), Vector3(w * 0.53, 0.03, -0.02), Vector3(w * 0.53, 0.03, d + 0.02), Vector3(-w * 0.53, 0.03, d + 0.02), Vector3(-w * 0.53, 0.03, -0.02)], [0.02], "wicker", 5)
	var hp: Array = []
	for k in 9:
		var a := PI * k / 8.0
		hp.append(Vector3(-cos(a) * 0.16, 0.04 + sin(a) * 0.1, d * 0.5))
	_tb(l, hp, [0.014], "wicker", 5)
	l.box(Vector3(0, -0.03, d + 0.03), Vector3(0.04, 0.08, 0.01), "leather_dark", Vector3.ZERO, false)
	l.pop()
	info.open = -1.6


## A slatted supply crate, straw inside, a cross-braced lid.
static func _crate(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 0.85
	var h := 0.55
	var d := 0.6
	var mat := "boards" if rng.randf() < 0.5 else "boards_grey"
	# corner posts
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.box(Vector3(sx * (w * 0.5 - 0.03), h * 0.5, sz * (d * 0.5 - 0.03)), Vector3(0.06, h, 0.06), "timber", Vector3.ZERO, false)
	# slats with gaps
	for r in 3:
		var y := 0.06 + r * 0.19
		for sz in [-1.0, 1.0]:
			b.box(Vector3(0, y + 0.06, sz * (d * 0.5 + 0.005)), Vector3(w, 0.13, 0.022), mat, Vector3(0, 0, rng.randf_range(-0.6, 0.6)), false)
		for sx in [-1.0, 1.0]:
			b.box(Vector3(sx * (w * 0.5 + 0.005), y + 0.06, 0), Vector3(0.022, 0.13, d - 0.01), mat, Vector3.ZERO, false)
	# a diagonal brace on the front and the sides
	var diag := rad_to_deg(atan2(h - 0.1, w - 0.1))
	b.box(Vector3(0, h * 0.5, d * 0.5 + 0.02), Vector3(sqrt(pow(w - 0.1, 2) + pow(h - 0.1, 2)), 0.08, 0.02), "timber", Vector3(0, 0, diag), false)
	b.box(Vector3(0, 0.025, 0), Vector3(w - 0.04, 0.03, d - 0.04), "boards", Vector3.ZERO, false)
	b.blob(Vector3(0, h - 0.1, 0), Vector3(w * 0.42, 0.08, d * 0.4), "straw", 8, 3)
	# nails
	for sx in [-1.0, 1.0]:
		for r in 3:
			_rivet(b, Vector3(sx * (w * 0.5 - 0.03), 0.12 + r * 0.19, d * 0.5 + 0.018), 0.008)
	# rope handles on the sides
	for sx in [-1.0, 1.0]:
		_side_handle(b, sx * (w * 0.5 + 0.02), h * 0.62, "iron", 0.07, true)
	_lid_begin(l, info, Vector3(0, h, -d * 0.5), Vector3(w, h + 0.04, d))
	for k in 4:
		var z := d * (0.125 + 0.25 * k)
		l.box(Vector3(0, 0.014, z), Vector3(w + 0.01, 0.028, d * 0.23), mat, Vector3(0, rng.randf_range(-0.5, 0.5), 0), false)
	for sx in [-1.0, 1.0]:
		l.box(Vector3(sx * (w * 0.5 - 0.06), 0.04, d * 0.5), Vector3(0.08, 0.025, d), "timber", Vector3.ZERO, false)
	l.box(Vector3(0, 0.04, d * 0.5), Vector3(sqrt(w * w + d * d) - 0.12, 0.025, 0.07), "timber", Vector3(0, rad_to_deg(atan2(d, w)), 0), false)
	l.pop()
	info.open = -1.3


## A plain flat-lidded box of planks with iron corners and rope handles.
static func _footlocker(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 0.95
	var h := 0.48
	var d := 0.55
	var mat: String = ["wood", "timber", "boards_grey"][rng.randi() % 3]
	_planked(b, w, h, d, 0.035, "timber" if mat == "wood" else mat, rng, 3)
	# bottom skirt boards
	b.box(Vector3(0, 0.035, 0), Vector3(w + 0.03, 0.07, d + 0.03), "wood_dark", Vector3.ZERO, false)
	_corners(b, w, h - 0.07, d, "iron", 0.07, 0.06)
	for sx in [-1.0, 1.0]:
		_side_handle(b, sx * (w * 0.5 + 0.01), h * 0.62, "iron", 0.07, true)
	_lock_plate(b, h - 0.08, d * 0.5, "iron", Vector2(0.1, 0.12))
	_back_hinges(b, w, h, -d * 0.5, "iron")
	_lid_begin(l, info, Vector3(0, h, -d * 0.5), Vector3(w + 0.03, h + 0.07, d + 0.03))
	for k in 4:
		l.box(Vector3(0, 0.035, d * (0.125 + 0.25 * k)), Vector3(w + 0.03, 0.05 + rng.randf_range(-0.004, 0.004), d * 0.25 - 0.004), "timber", Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		l.box(Vector3(sx * (w * 0.5 - 0.02), 0.07, d * 0.5), Vector3(0.06, 0.014, d + 0.04), "iron", Vector3.ZERO, false)
		for k in 4:
			_rivet(l, Vector3(sx * (w * 0.5 - 0.02), 0.078, d * (0.15 + 0.23 * k)), 0.01)
	_hasp(l, d, 0.03, 0.1, "iron")
	l.pop()
	info.open = -1.75


## The classic: barrel lid of staves, three iron bands, studs, a padlock.
static func _trunk(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 1.0
	var h := 0.5
	var d := 0.6
	var wood := "timber" if rng.randf() < 0.6 else "wood"
	_planked(b, w, h, d, 0.04, wood, rng, 3)
	b.box(Vector3(0, 0.03, 0), Vector3(w + 0.03, 0.06, d + 0.03), "iron", Vector3.ZERO, false)
	b.box(Vector3(0, h - 0.025, 0), Vector3(w + 0.025, 0.05, d + 0.025), "iron", Vector3.ZERO, false, 12)
	for x in [-0.32, 0.32]:
		b.box(Vector3(x * w, h * 0.5, d * 0.5 + 0.008), Vector3(0.07, h, 0.014), "iron", Vector3.ZERO, false)
		b.box(Vector3(x * w, h * 0.5, -d * 0.5 - 0.008), Vector3(0.07, h, 0.014), "iron", Vector3.ZERO, false)
		for k in 3:
			_rivet(b, Vector3(x * w, 0.1 + k * 0.15, d * 0.5 + 0.016), 0.012)
	_corners(b, w, h, d, "iron", 0.0, 0.07, false)
	for sx in [-1.0, 1.0]:
		_side_handle(b, sx * (w * 0.5 + 0.012), h * 0.6, "iron")
	_lock_plate(b, h - 0.12, d * 0.5 + 0.004, "iron", Vector2(0.16, 0.2), true)
	_padlock(b, h - 0.1, d * 0.5 + 0.01)
	_back_hinges(b, w, h, -d * 0.5, "iron")
	_lid_begin(l, info, Vector3(0, h, -d * 0.5), Vector3(w + 0.03, h + 0.26, d + 0.03))
	l.box(Vector3(0, 0.03, d * 0.5), Vector3(w + 0.02, 0.06, d + 0.02), wood, Vector3.ZERO, false, 4)
	var arc := _dome(l, w, d, 0.2, 0.06, 7, wood, rng)
	for x in [-0.32, 0.0, 0.32]:
		_dome_band(l, arc, x * w, 0.07, "iron")
	for sx in [-1.0, 1.0]:
		_dome_band(l, arc, sx * (w * 0.5 - 0.02), 0.05, "iron", 0.014, 0)
	_hasp(l, d + 0.004, 0.06, 0.14, "iron")
	l.pop()


## Leather-covered travelling trunk: brass studs, corners, buckled straps.
static func _traveller(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 1.0
	var h := 0.5
	var d := 0.58
	var hide := "leather" if rng.randf() < 0.6 else "leather_dark"
	var trim := "brass" if rng.randf() < 0.7 else "copper"
	_planked(b, w, h, d, 0.035, "timber", rng, 1)
	b.box(Vector3(0, h * 0.5, 0), Vector3(w + 0.012, h - 0.04, d + 0.012), hide, Vector3.ZERO, false, 12)
	for y in [0.025, h - 0.025]:
		b.box(Vector3(0, y, 0), Vector3(w + 0.03, 0.05, d + 0.03), "timber", Vector3.ZERO, false, 12)
	# rows of studs along the wooden rails
	for y in [0.025, h - 0.025]:
		for k in 11:
			var x := -w * 0.45 + k * w * 0.09
			_rivet(b, Vector3(x, y, d * 0.5 + 0.017), 0.01, trim)
	# brass corner caps
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for y in [0.05, h - 0.05]:
				b.blob(Vector3(sx * (w * 0.5 + 0.01), y, sz * (d * 0.5 + 0.01)), Vector3(0.05, 0.055, 0.05), trim, 6, 3)
	# straps with buckles down the front
	for x in [-0.28, 0.28]:
		b.box(Vector3(x * w, h * 0.5, d * 0.5 + 0.012), Vector3(0.07, h + 0.005, 0.008), "leather_dark", Vector3.ZERO, false)
		b.box(Vector3(x * w, h * 0.62, d * 0.5 + 0.018), Vector3(0.08, 0.06, 0.006), trim, Vector3.ZERO, false)
		b.box(Vector3(x * w, h * 0.62, d * 0.5 + 0.022), Vector3(0.05, 0.035, 0.006), "leather_dark", Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		_side_handle(b, sx * (w * 0.5 + 0.012), h * 0.55, "leather_dark", 0.06)
	_lock_plate(b, h - 0.1, d * 0.5 + 0.006, trim, Vector2(0.1, 0.12))
	_lid_begin(l, info, Vector3(0, h, -d * 0.5), Vector3(w + 0.03, h + 0.16, d + 0.03))
	l.box(Vector3(0, 0.025, d * 0.5), Vector3(w + 0.03, 0.05, d + 0.03), "timber", Vector3.ZERO, false)
	var arc := _dome(l, w, d, 0.09, 0.05, 5, hide, rng, 0.03, hide)
	for k in 11:
		_rivet(l, Vector3(-w * 0.45 + k * w * 0.09, 0.025, d + 0.017), 0.01, trim)
	for x in [-0.28, 0.28]:
		_dome_band(l, arc, x * w, 0.07, "leather_dark", 0.008, 0)
		l.box(Vector3(x * w, -0.01, d + 0.012), Vector3(0.07, 0.08, 0.008), "leather_dark", Vector3.ZERO, false)
	var hp: Array = []
	for k in 9:
		var a := PI * k / 8.0
		hp.append(Vector3(-cos(a) * 0.12, 0.14 + sin(a) * 0.05, d * 0.5))
	_tb(l, hp, [0.016], "leather_dark", 5)
	for sx in [-1.0, 1.0]:
		l.box(Vector3(sx * 0.12, 0.14, d * 0.5), Vector3(0.05, 0.02, 0.06), trim, Vector3.ZERO, false)
	_hasp(l, d + 0.006, 0.05, 0.1, trim)
	l.pop()
	info.open = -1.8


# --- wild kinds -------------------------------------------------------------------

## An old weathered chest the forest has taken back: roots, moss, mushrooms.
static func _rootbound(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 1.0
	var h := 0.5
	var d := 0.6
	_planked(b, w, h, d, 0.04, "boards_grey", rng, 3, 0.0, "wood_dark")
	for x in [-0.32, 0.32]:
		b.box(Vector3(x * w, h * 0.5, d * 0.5 + 0.008), Vector3(0.07, h, 0.014), "iron", Vector3.ZERO, false)
	_corners(b, w, h, d, "iron", 0.0, 0.06, false)
	_lock_plate(b, h - 0.12, d * 0.5, "iron", Vector2(0.13, 0.16))
	# roots climbing out of the ground and over the sides
	for sx in [-1.0, 1.0]:
		for k in 2:
			var z := rng.randf_range(-0.2, 0.2)
			var pts: Array = [Vector3(sx * (w * 0.5 + 0.35), -0.03, z + 0.2), Vector3(sx * (w * 0.5 + 0.12), 0.05, z + 0.1),
				Vector3(sx * (w * 0.5 + 0.03), h * 0.5, z), Vector3(sx * (w * 0.5 + 0.02), h * 0.9, z - 0.1),
				Vector3(sx * (w * 0.5 - 0.05), h - 0.02 + 0.0, -d * 0.5 - 0.02)]
			_tb(b, pts, [0.05, 0.04, 0.03, 0.022, 0.012], "bark", 6)
	for k in 3:
		var a := rng.randf_range(0.3, 2.8)
		_tb(b, [Vector3(cos(a) * 0.9, -0.03, -d * 0.5 - sin(a) * 0.5), Vector3(cos(a) * 0.3, 0.1, -d * 0.5 - 0.06), Vector3(cos(a) * 0.1, h * 0.7, -d * 0.5 - 0.02)],
			[0.05, 0.035, 0.015], "bark", 6)
	# moss on the plinth and the corners, little mushrooms
	for k in 6:
		var p := Vector3(rng.randf_range(-w, w) * 0.55, 0.02, (d * 0.5 + 0.06) * (1.0 if k % 2 == 0 else -1.0) + rng.randf_range(-0.05, 0.05))
		b.blob(p, Vector3(rng.randf_range(0.08, 0.16), 0.05, rng.randf_range(0.06, 0.1)), "ivy", 6, 3)
	for k in 4:
		var p := Vector3(-w * 0.5 - 0.06 + rng.randf_range(-0.05, 0.05), 0.0, d * 0.3 - k * 0.1)
		var s := rng.randf_range(0.6, 1.2)
		b.cyl(p, 0.012 * s, 0.07 * s, "mushroom_stem", 6)
		b.blob(p + Vector3(0, 0.07 * s, 0), Vector3(0.035 * s, 0.022 * s, 0.035 * s), "mushroom_cap" if k % 2 == 0 else "glowcap", 7, 3)
	_lid_begin(l, info, Vector3(0, h, -d * 0.5), Vector3(w + 0.1, h + 0.28, d + 0.1))
	var arc := _dome(l, w, d, 0.2, 0.0, 7, "boards_grey", rng)
	for x in [-0.32, 0.32]:
		_dome_band(l, arc, x * w, 0.07, "iron", 0.012, 2)
	# a moss cushion over the top, ivy trailing down the front
	l.blob(Vector3(rng.randf_range(-0.15, 0.15), 0.19, d * 0.45), Vector3(0.32, 0.05, 0.22), "ivy", 8, 3)
	l.blob(Vector3(-w * 0.35, 0.15, d * 0.3), Vector3(0.15, 0.04, 0.12), "ivy", 6, 3)
	for k in 3:
		var x := rng.randf_range(-0.4, 0.4)
		_tb(l, [Vector3(x, 0.17, d * 0.6), Vector3(x + 0.02, 0.08, d + 0.03), Vector3(x - 0.02, -0.12, d + 0.05)], [0.012, 0.01, 0.006], "ivy", 4)
	_hasp(l, d, 0.0, 0.12, "iron")
	l.pop()
	info.open = -1.7
	info.light = Color(0.75, 1.0, 0.65)


## Dark wood ribbed with great bones, a skull for a lock, candles and fur.
static func _bonebound(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 1.05
	var h := 0.52
	var d := 0.62
	_planked(b, w, h, d, 0.04, "timber", rng, 3, 0.0, "fur_dark")
	# rib bones curving up the front and back
	for x in [-0.38, -0.13, 0.13, 0.38]:
		for sz in [-1.0, 1.0]:
			_tb(b, [Vector3(x * w, 0.0, sz * (d * 0.5 + 0.04)), Vector3(x * w * 1.04, h * 0.45, sz * (d * 0.5 + 0.03)), Vector3(x * w, h, sz * (d * 0.5 + 0.01))],
				[0.028, 0.022, 0.018], "bone", 6)
	# vertebra feet
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.blob(Vector3(sx * w * 0.46, 0.03, sz * d * 0.44), Vector3(0.06, 0.04, 0.06), "bone", 6, 3)
	# the skull
	var fz := d * 0.5 + 0.06
	b.blob(Vector3(0, h - 0.13, fz), Vector3(0.085, 0.09, 0.075), "bone", 8, 5)
	b.blob(Vector3(0, h - 0.205, fz + 0.025), Vector3(0.06, 0.035, 0.05), "bone", 7, 3)
	for sx in [-1.0, 1.0]:
		b.blob(Vector3(sx * 0.033, h - 0.125, fz + 0.06), Vector3(0.024, 0.026, 0.02), "void", 6, 3)
		b.blob(Vector3(sx * 0.034, h - 0.125, fz + 0.066), Vector3(0.008, 0.008, 0.008), "fire", 5, 2)
	b.box(Vector3(0, h - 0.16, fz + 0.072), Vector3(0.014, 0.02, 0.01), "void", Vector3.ZERO, false)
	for k in 4:
		b.box(Vector3(-0.03 + k * 0.02, h - 0.19, fz + 0.07), Vector3(0.012, 0.018, 0.01), "bone", Vector3.ZERO, false)
	# a fur pelt draped over the back
	b.blob(Vector3(0, h - 0.05, -d * 0.5 - 0.04), Vector3(w * 0.42, 0.12, 0.05), "fur_dark", 8, 4)
	# candles melting on the corners of the plinth
	for sx in [-1.0, 1.0]:
		var p := Vector3(sx * (w * 0.5 + 0.12), 0.0, d * 0.4)
		b.cyl(p, 0.035, 0.12 + rng.randf() * 0.06, "wax", 8)
		b.blob(p + Vector3(0, 0.0, 0), Vector3(0.07, 0.02, 0.07), "wax", 7, 2)
		b.flame(p + Vector3(0, 0.19, 0), 0.03, 0.06)
	_lid_begin(l, info, Vector3(0, h, -d * 0.5), Vector3(w + 0.3, h + 0.3, d + 0.12))
	var arc := _dome(l, w, d, 0.22, 0.0, 7, "timber", rng)
	for x in [-0.38, -0.13, 0.13, 0.38]:
		var pts: Array = []
		for k in range(0, arc.size(), 2):
			pts.append(Vector3(x * w, 0, 0) + (arc[k][0] as Vector3) + (arc[k][1] as Vector3) * 0.02)
		_tb(l, pts, [0.022], "bone", 6)
	# horns at the lid corners
	for sx in [-1.0, 1.0]:
		_tb(l, [Vector3(sx * w * 0.5, 0.06, d * 0.85), Vector3(sx * (w * 0.5 + 0.1), 0.1, d * 0.9), Vector3(sx * (w * 0.5 + 0.17), 0.2, d * 0.8), Vector3(sx * (w * 0.5 + 0.15), 0.3, d * 0.62)],
			[0.04, 0.03, 0.018, 0.004], "bone", 6)
	l.pop()
	info.light = Color(1.0, 0.45, 0.25)
	info.gold = true


## A chest locked in ice and crystal, frost-white bands.
static func _frostbound(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 1.05
	var h := 0.52
	var d := 0.62
	_planked(b, w, h, d, 0.04, "timber", rng, 3)
	b.box(Vector3(0, 0.03, 0), Vector3(w + 0.03, 0.06, d + 0.03), "steel", Vector3.ZERO, false)
	_corners(b, w, h, d, "steel", 0.0, 0.08)
	for x in [-0.3, 0.3]:
		b.box(Vector3(x * w, h * 0.5, d * 0.5 + 0.008), Vector3(0.06, h, 0.014), "steel", Vector3.ZERO, false)
	_lock_plate(b, h - 0.12, d * 0.5 + 0.004, "steel", Vector2(0.15, 0.19), true)
	_gem(b, Vector3(0, h - 0.2, d * 0.5 + 0.02), 0.025, "rune", Vector3.BACK)
	# crystal clusters growing from the ground at two corners and one side
	for spot in [Vector3(-w * 0.55, 0, d * 0.45), Vector3(w * 0.56, 0, -d * 0.2), Vector3(w * 0.3, 0, d * 0.58)]:
		for k in rng.randi_range(3, 5):
			var dir := Vector3(rng.randf_range(-0.6, 0.6), 1.0, rng.randf_range(-0.6, 0.6)) + (spot as Vector3).normalized() * 0.5
			_crystal(b, spot + Vector3(rng.randf_range(-0.05, 0.05), -0.02, rng.randf_range(-0.05, 0.05)), dir, rng.randf_range(0.14, 0.34), rng.randf_range(0.03, 0.055))
	# ice crusts on the plinth
	for k in 4:
		b.blob(Vector3(rng.randf_range(-w, w) * 0.5, 0.01, (d * 0.5 + 0.04) * (1 if k % 2 == 0 else -1)), Vector3(0.14, 0.03, 0.07), "glass_clear", 6, 2)
	_lid_begin(l, info, Vector3(0, h, -d * 0.5), Vector3(w + 0.2, h + 0.4, d + 0.2))
	l.box(Vector3(0, 0.03, d * 0.5), Vector3(w + 0.02, 0.06, d + 0.02), "timber", Vector3.ZERO, false, 4)
	var arc := _dome(l, w, d, 0.2, 0.06, 7, "timber", rng)
	for x in [-0.3, 0.3]:
		_dome_band(l, arc, x * w, 0.06, "steel")
	for sx in [-1.0, 1.0]:
		_dome_band(l, arc, sx * (w * 0.5 - 0.02), 0.05, "steel", 0.014, 0)
	# snow on top, crystals growing out of the lid
	l.blob(Vector3(0, 0.25, d * 0.45), Vector3(w * 0.42, 0.04, d * 0.3), "flour", 8, 3)
	for k in rng.randi_range(3, 4):
		var a: Array = arc[rng.randi_range(2, 5)]
		var x := rng.randf_range(-0.4, 0.4) * w
		_crystal(l, Vector3(x, 0, 0) + (a[0] as Vector3), (a[1] as Vector3) + Vector3(rng.randf_range(-0.4, 0.4), 0.3, 0), rng.randf_range(0.1, 0.22), rng.randf_range(0.025, 0.04))
	# icicles from the lid front
	for k in 7:
		var x := -w * 0.42 + k * w * 0.14 + rng.randf_range(-0.02, 0.02)
		l.lathe(Vector3(x, 0.0, d + 0.012), [Vector2(0.012, 0), Vector2(0.0, -rng.randf_range(0.04, 0.1))], 5, "glass_clear")
	_hasp(l, d + 0.004, 0.06, 0.14, "steel")
	l.pop()
	info.light = Color(0.55, 0.85, 1.0)
	info.gold = true


# --- fine kinds -------------------------------------------------------------------

## Dark carved wood, panelled faces, brass filigree corners, claw feet.
static func _ornate(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 1.05
	var h := 0.5
	var d := 0.62
	var y0 := 0.1
	var trim := "brass" if rng.randf() < 0.6 else "gold"
	_planked(b, w, h, d, 0.04, "wood_dark", rng, 2, y0, "cloth_teal" if rng.randf() < 0.5 else "cloth_crimson")
	# a moulded plinth and a rim
	b.box(Vector3(0, y0 + 0.025, 0), Vector3(w + 0.05, 0.05, d + 0.05), "timber", Vector3.ZERO, false)
	b.box(Vector3(0, y0 + h - 0.02, 0), Vector3(w + 0.035, 0.04, d + 0.035), "timber", Vector3.ZERO, false, 12)
	# raised panels in brass frames on the front and sides
	for i in 2:
		var x := (-0.22 + 0.44 * i) * w
		b.box(Vector3(x, y0 + h * 0.5, d * 0.5 + 0.012), Vector3(w * 0.36, h * 0.6, 0.02), "timber", Vector3.ZERO, false)
		var fw := w * 0.38
		var fh := h * 0.64
		var fz := d * 0.5 + 0.024
		_tb(b, [Vector3(x - fw * 0.5, y0 + h * 0.5 - fh * 0.5, fz), Vector3(x + fw * 0.5, y0 + h * 0.5 - fh * 0.5, fz), Vector3(x + fw * 0.5, y0 + h * 0.5 + fh * 0.5, fz),
			Vector3(x - fw * 0.5, y0 + h * 0.5 + fh * 0.5, fz), Vector3(x - fw * 0.5, y0 + h * 0.5 - fh * 0.5, fz)], [0.008], trim, 4)
		# filigree in the panel
		_scroll(b, Vector3(x - fw * 0.22, y0 + h * 0.5, fz + 0.004), Vector3.RIGHT, Vector3.UP, 0.07, 1.6, trim, 0.005)
		_scroll(b, Vector3(x + fw * 0.22, y0 + h * 0.5, fz + 0.004), Vector3.LEFT, Vector3.UP, 0.07, 1.6, trim, 0.005, -1.0)
	for sx in [-1.0, 1.0]:
		b.box(Vector3(sx * (w * 0.5 + 0.012), y0 + h * 0.5, 0), Vector3(0.02, h * 0.6, d * 0.6), "timber", Vector3.ZERO, false)
		_scroll(b, Vector3(sx * (w * 0.5 + 0.026), y0 + h * 0.5, 0), Vector3.BACK, Vector3.UP, 0.09, 1.8, trim, 0.006)
		_side_handle(b, sx * (w * 0.5 + 0.03), y0 + h * 0.72, trim, 0.06)
	# corner pieces with leaf ends
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cx: float = sx * (w * 0.5 + 0.018)
			var cz: float = sz * (d * 0.5 + 0.018)
			b.box(Vector3(cx, y0 + h * 0.5, cz), Vector3(0.05, h, 0.05), trim, Vector3(0, 45, 0), false)
			b.blob(Vector3(cx, y0 + h - 0.02, cz), Vector3(0.04, 0.03, 0.04), trim, 6, 3)
			_claw_foot(b, Vector3(sx * (w * 0.5 - 0.02), 0, sz * (d * 0.5 - 0.02)), trim, "wood_dark")
	_lock_plate(b, y0 + h - 0.11, d * 0.5 + 0.02, trim, Vector2(0.15, 0.2), true)
	_treasure(b, w, d, y0 + 0.1, rng, 0.8)
	_lid_begin(l, info, Vector3(0, y0 + h, -d * 0.5), Vector3(w + 0.05, y0 + h + 0.28, d + 0.05))
	l.box(Vector3(0, 0.035, d * 0.5), Vector3(w + 0.035, 0.07, d + 0.035), "timber", Vector3.ZERO, false, 4)
	var arc := _dome(l, w, d, 0.2, 0.07, 9, "wood_dark", rng)
	for x in [-0.36, 0.0, 0.36]:
		_dome_band(l, arc, x * w, 0.045, trim, 0.01, 3)
	for sx in [-1.0, 1.0]:
		_dome_band(l, arc, sx * (w * 0.5 - 0.015), 0.03, trim, 0.012, 0)
		# filigree on the lid ends
		_scroll(l, Vector3(sx * (w * 0.5 + 0.004), 0.14, d * 0.5), Vector3.BACK, Vector3.UP, 0.09, 1.5, trim, 0.005)
	for i in 2:
		var x := (-0.18 + 0.36 * i) * w
		var a: Array = arc[3]
		_scroll(l, Vector3(x, 0, 0) + (a[0] as Vector3) + (a[1] as Vector3) * 0.006, Vector3.RIGHT, (a[1] as Vector3).cross(Vector3.RIGHT), 0.08, 1.5, trim, 0.005, 1.0 if i == 0 else -1.0)
	_hasp(l, d + 0.02, 0.07, 0.12, trim)
	l.pop()
	info.gold = true


## Painted red panels, gold frames and bands, gems along the lid, velvet inside.
static func _royal(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 1.1
	var h := 0.52
	var d := 0.65
	var y0 := 0.06
	var paint := "boards_red" if rng.randf() < 0.6 else "wood_dark"
	_planked(b, w, h, d, 0.04, paint, rng, 2, y0, "cloth_crimson" if paint == "boards_red" else "cloth_teal")
	b.box(Vector3(0, y0 * 0.5, 0), Vector3(w + 0.06, y0, d + 0.06), "gold", Vector3.ZERO, false)
	b.box(Vector3(0, y0 + 0.02, 0), Vector3(w + 0.03, 0.04, d + 0.03), "gold", Vector3.ZERO, false)
	b.box(Vector3(0, y0 + h - 0.02, 0), Vector3(w + 0.03, 0.04, d + 0.03), "gold", Vector3.ZERO, false, 12)
	for x in [-0.36, 0.36]:
		for sz in [-1.0, 1.0]:
			b.box(Vector3(x * w, y0 + h * 0.5, sz * (d * 0.5 + 0.01)), Vector3(0.05, h, 0.014), "gold", Vector3.ZERO, false)
	_corners(b, w, h, d, "gold", y0, 0.08, false)
	# the crest: a gold medallion with a big gem, wings of filigree
	var fz := d * 0.5 + 0.02
	b.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y0 + h * 0.48, fz)))
	b.cyl(Vector3(0, -0.01, 0), 0.11, 0.02, "gold", 14)
	b.pop()
	_gem(b, Vector3(0, y0 + h * 0.48, fz + 0.012), 0.045, "gem_red" if paint == "boards_red" else "gem_green", Vector3.BACK)
	for sx in [-1.0, 1.0]:
		_scroll(b, Vector3(sx * 0.2, y0 + h * 0.5, fz), Vector3(sx, 0, 0), Vector3.UP, 0.08, 1.7, "gold", 0.006, sx)
		_scroll(b, Vector3(sx * 0.2, y0 + h * 0.5, fz), Vector3(sx, 0, 0), Vector3.DOWN, 0.06, 1.3, "gold", 0.005, -sx)
		_side_handle(b, sx * (w * 0.5 + 0.015), y0 + h * 0.65, "gold", 0.07)
	_lock_plate(b, y0 + h - 0.07, fz, "gold", Vector2(0.12, 0.1))
	# gold ball feet
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.blob(Vector3(sx * w * 0.47, 0.0, sz * d * 0.44), Vector3(0.05, 0.05, 0.05), "gold", 8, 4)
	_treasure(b, w, d, y0 + 0.1, rng, 1.2)
	_lid_begin(l, info, Vector3(0, y0 + h, -d * 0.5), Vector3(w + 0.06, y0 + h + 0.34, d + 0.06))
	l.box(Vector3(0, 0.03, d * 0.5), Vector3(w + 0.03, 0.06, d + 0.03), paint, Vector3.ZERO, false, 4)
	l.box(Vector3(0, 0.005, d * 0.5), Vector3(w + 0.04, 0.012, d + 0.04), "gold", Vector3.ZERO, false)
	var arc := _dome(l, w, d, 0.24, 0.06, 9, paint, rng, 0.035, paint)
	for x in [-0.36, 0.36]:
		_dome_band(l, arc, x * w, 0.05, "gold", 0.012, 0)
	_dome_band(l, arc, 0.0, 0.12, "gold", 0.014, 0)
	for sx in [-1.0, 1.0]:
		_dome_band(l, arc, sx * (w * 0.5 - 0.02), 0.04, "gold", 0.016, 0)
	var gems := ["gem_red", "gem_blue", "gem_green", "gem_violet"]
	for k in range(1, arc.size() - 1, 2):
		_gem(l, (arc[k][0] as Vector3) + (arc[k][1] as Vector3) * 0.018, 0.028, gems[(k / 2) % 4], arc[k][1])
	# a crown knob on top
	var top: Array = arc[arc.size() / 2]
	var tp: Vector3 = (top[0] as Vector3) + Vector3(0, 0.015, 0)
	l.lathe(tp, [Vector2(0.06, 0), Vector2(0.05, 0.03), Vector2(0.065, 0.06), Vector2(0.0, 0.065)], 10, "gold")
	for k in 5:
		var a := TAU * k / 5.0
		l.lathe(tp + Vector3(cos(a) * 0.055, 0.055, sin(a) * 0.055), [Vector2(0.012, 0), Vector2(0, 0.04)], 5, "gold")
	_hasp(l, d + 0.02, 0.06, 0.1, "gold")
	l.pop()
	info.gold = true
	info.light = Color(1.0, 0.78, 0.45)


## A little chapel of a box: gabled roof lid, pillars, glowing arched windows,
## a crystal finial. Relics hum inside.
static func _reliquary(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 1.0
	var h := 0.55
	var d := 0.6
	var y0 := 0.12
	var glow := "relic" if rng.randf() < 0.6 else "rune"
	var stone := "ancient_dark"
	# stepped base
	b.box(Vector3(0, 0.03, 0), Vector3(w + 0.14, 0.06, d + 0.14), "gold", Vector3.ZERO, false)
	b.box(Vector3(0, 0.09, 0), Vector3(w + 0.08, 0.06, d + 0.08), "wood_dark", Vector3.ZERO, false)
	_planked(b, w, h, d, 0.04, "wood_dark", rng, 1, y0, "cloth_purple")
	# arcade of arched windows on each long face
	for sz in [-1.0, 1.0]:
		var fz: float = sz * (d * 0.5 + 0.004)
		for i in 3:
			var x := (-0.3 + 0.3 * i) * w
			b.box(Vector3(x, y0 + h * 0.42, fz), Vector3(0.16, 0.26, 0.004), glow, Vector3.ZERO, false)
			b.blob(Vector3(x, y0 + h * 0.42 + 0.13, fz), Vector3(0.08, 0.08, 0.002), glow, 8, 4)
			var arch: Array = [Vector3(x - 0.09, y0 + h * 0.42 - 0.14, fz + sz * 0.008)]
			for k in 9:
				var a := PI - PI * k / 8.0
				arch.append(Vector3(x + cos(a) * 0.09, y0 + h * 0.42 + 0.13 + sin(a) * 0.09, fz + sz * 0.008))
			arch.append(Vector3(x + 0.09, y0 + h * 0.42 - 0.14, fz + sz * 0.008))
			_tb(b, arch, [0.012], "gold", 5)
			# a tracery cross bar
			b.box(Vector3(x, y0 + h * 0.42 + 0.04, fz + sz * 0.006), Vector3(0.16, 0.012, 0.01), "gold", Vector3.ZERO, false)
			b.box(Vector3(x, y0 + h * 0.42, fz + sz * 0.006), Vector3(0.012, 0.26, 0.01), "gold", Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		b.box(Vector3(sx * (w * 0.5 + 0.004), y0 + h * 0.45, 0), Vector3(0.004, 0.24, 0.3), glow, Vector3.ZERO, false)
		b.box(Vector3(sx * (w * 0.5 + 0.01), y0 + h * 0.45, 0), Vector3(0.012, 0.012, 0.32), "gold", Vector3.ZERO, false)
		b.box(Vector3(sx * (w * 0.5 + 0.01), y0 + h * 0.45, 0), Vector3(0.012, 0.26, 0.012), "gold", Vector3.ZERO, false)
	# corner pillars with capitals and bases
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * (w * 0.5 + 0.02), y0, sz * (d * 0.5 + 0.02))
			b.lathe(p, [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.05, 0.03), Vector2(0.034, 0.05), Vector2(0.03, h - 0.06),
				Vector2(0.05, h - 0.02), Vector2(0.05, h), Vector2(0, h)], 8, "gold")
	b.box(Vector3(0, y0 + h - 0.015, 0), Vector3(w + 0.05, 0.03, d + 0.05), "gold", Vector3.ZERO, false, 12)
	b.box(Vector3(0, y0 + 0.02, 0), Vector3(w + 0.03, 0.04, d + 0.03), stone, Vector3.ZERO, false)
	_treasure(b, w, d, y0 + 0.1, rng, 0.6)
	b.blob(Vector3(0, y0 + 0.16, 0), Vector3(0.08, 0.08, 0.08), glow, 8, 5)
	_lid_begin(l, info, Vector3(0, y0 + h, -d * 0.5), Vector3(w + 0.14, y0 + h + 0.52, d + 0.14))
	# gabled roof (ridge along x), slate tiles between gold ribs
	var rh := 0.26
	var ov := 0.05
	var e0 := Vector3(0, 0.02, -ov)
	var e1 := Vector3(0, 0.02, d + ov)
	var r := Vector3(0, 0.02 + rh, d * 0.5)
	for sx in [-1.0, 1.0]:
		var nx := Vector3(sx, 0, 0)
		l.tri(Vector3(sx * w * 0.5, e0.y, 0), Vector3(sx * w * 0.5, e1.y, d), Vector3(sx * w * 0.5, r.y - 0.02, r.z), "wood_dark", [], [nx, nx, nx])
		# gold trefoil on each gable end
		l.blob(Vector3(sx * (w * 0.5 + 0.004), 0.11, d * 0.5), Vector3(0.002, 0.05, 0.05), glow, 6, 3)
		_tb(l, [Vector3(sx * (w * 0.5 + 0.008), 0.03, 0), Vector3(sx * (w * 0.5 + 0.008), r.y, r.z), Vector3(sx * (w * 0.5 + 0.008), 0.03, d)], [0.012], "gold", 5)
	var wl := w + 0.12
	for side in [0, 1]:
		var lo := e0 if side == 0 else e1
		var mid := (lo + r) * 0.5
		var run := r - lo
		var rot := Vector3(-rad_to_deg(atan2(run.y, run.z)), 0, 0)
		var up := Basis.from_euler(rot * (PI / 180.0)) * Vector3.UP
		if up.y < 0.0:
			up = -up
		l.box(mid, Vector3(wl, 0.03, run.length()), "slate", rot, false)
		# gold ribs over the tiles
		for k in 5:
			var x := (-0.4 + 0.2 * k) * w
			l.box(mid + Vector3(x, 0.0, 0) + up * 0.02, Vector3(0.02, 0.025, run.length()), "gold", rot, false)
	l.box(Vector3(0, r.y + 0.01, r.z), Vector3(wl + 0.02, 0.04, 0.04), "gold", Vector3.ZERO, false)
	# crockets along the ridge and a crystal finial
	for k in 7:
		var x := (-0.45 + 0.15 * k) * w
		l.blob(Vector3(x, r.y + 0.04, r.z), Vector3(0.02, 0.025, 0.02), "gold", 5, 3)
	for sx in [-1.0, 1.0]:
		l.lathe(Vector3(sx * (wl * 0.5), r.y + 0.02, r.z), [Vector2(0.03, 0), Vector2(0.02, 0.05), Vector2(0.035, 0.07), Vector2(0, 0.14)], 6, "gold")
	l.lathe(Vector3(0, r.y + 0.03, r.z), [Vector2(0.04, 0), Vector2(0.025, 0.04), Vector2(0.05, 0.06), Vector2(0, 0.07)], 8, "gold")
	_crystal(l, Vector3(0, r.y + 0.09, r.z), Vector3.UP, 0.18, 0.04, "crystal" if glow == "rune" else "gem_violet")
	# a band of glow under the eaves
	l.box(Vector3(0, 0.015, d + ov - 0.01), Vector3(w * 0.8, 0.012, 0.01), glow, Vector3.ZERO, false)
	l.pop()
	info.open = -1.6
	info.light = Color(0.75, 0.5, 1.0) if glow == "relic" else Color(0.5, 0.8, 1.0)
	info.gold = true


## A sarcophagus-like stone casket, carved bands, a heavy slab lid that
## grinds aside. Rune light leaks from the seam.
static func _casket(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 1.3
	var h := 0.6
	var d := 0.72
	var stone := "ancient"
	b.hewn(Vector3(0, 0.06, 0), Vector3(w + 0.16, 0.12, d + 0.16), stone, Vector3.ZERO, false)
	# walls as four hewn slabs so the inside is hollow
	var t := 0.1
	b.hewn(Vector3(0, 0.12 + h * 0.5, d * 0.5 - t * 0.5), Vector3(w, h, t), stone, Vector3.ZERO, false)
	b.hewn(Vector3(0, 0.12 + h * 0.5, -d * 0.5 + t * 0.5), Vector3(w, h, t), stone, Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		b.hewn(Vector3(sx * (w * 0.5 - t * 0.5), 0.12 + h * 0.5, 0), Vector3(t, h, d - t * 2.0), stone, Vector3.ZERO, false)
	b.box(Vector3(0, 0.15, 0), Vector3(w - t * 2.0, 0.04, d - t * 2.0), "ancient_dark", Vector3.ZERO, false)
	# carved relief: a band of rune tablets and pilasters on the front
	var fz := d * 0.5 + 0.01
	for i in 5:
		var x := (-0.4 + 0.2 * i) * w
		b.box(Vector3(x, 0.12 + h * 0.5, fz), Vector3(0.05, h * 0.8, 0.03), "ancient_statue", Vector3.ZERO, false)
		b.blob(Vector3(x, 0.12 + h * 0.9, fz + 0.01), Vector3(0.04, 0.03, 0.02), "ancient_statue", 6, 3)
	for i in 4:
		var x := (-0.3 + 0.2 * i) * w
		b.box(Vector3(x, 0.12 + h * 0.5, fz - 0.005), Vector3(0.12, 0.14, 0.02), "ancient_statue", Vector3(0, 0, 45), false)
		b.box(Vector3(x, 0.12 + h * 0.5, fz + 0.007), Vector3(0.035, 0.035, 0.004), "rune_old", Vector3(0, 0, 45), false)
	# moss and roots creeping over it
	for k in 5:
		b.blob(Vector3(rng.randf_range(-w, w) * 0.55, 0.12, (d * 0.5 + 0.08) * (1 if k % 2 else -1)), Vector3(rng.randf_range(0.1, 0.2), 0.05, 0.08), "ivy", 6, 3)
	_lid_begin(l, info, Vector3(0, 0.12 + h, -d * 0.5), Vector3(w + 0.16, 0.12 + h + 0.24, d + 0.16))
	l.hewn(Vector3(0, 0.07, d * 0.5), Vector3(w + 0.1, 0.14, d + 0.1), stone, Vector3.ZERO, false)
	l.hewn(Vector3(0, 0.17, d * 0.5), Vector3(w * 0.8, 0.07, d * 0.6), stone, Vector3.ZERO, false)
	# a sleeping-warden effigy: carved sword in relief
	l.box(Vector3(0, 0.215, d * 0.5), Vector3(w * 0.5, 0.02, 0.04), "ancient_statue", Vector3.ZERO, false)
	l.box(Vector3(-w * 0.22, 0.215, d * 0.5), Vector3(0.03, 0.02, 0.18), "ancient_statue", Vector3.ZERO, false)
	l.blob(Vector3(-w * 0.28, 0.215, d * 0.5), Vector3(0.03, 0.02, 0.03), "ancient_statue", 6, 3)
	l.box(Vector3(w * 0.05, 0.228, d * 0.5), Vector3(w * 0.36, 0.004, 0.008), "rune_old", Vector3.ZERO, false)
	# the glowing seam
	_seam(l, w + 0.06, d + 0.06, d * 0.5, 0.003, "rune")
	l.blob(Vector3(w * 0.3, 0.15, d * 0.75), Vector3(0.16, 0.04, 0.1), "ivy", 6, 3)
	l.pop()
	info.open = -0.32
	info.slide = Vector3(0, 0.04, -0.35)
	info.light = Color(0.45, 0.75, 1.0)
	info.gold = true


## Steel plate over oak, rivets in rows, spiked corners, a rune dial lock.
static func _vault(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 1.25
	var h := 0.62
	var d := 0.75
	_planked(b, w, h, d, 0.05, "timber", rng, 1, 0.0, "iron")
	b.box(Vector3(0, h * 0.5, 0), Vector3(w + 0.02, h, d + 0.02), "steel", Vector3.ZERO, false, 12)
	# heavy ribs and rivet rows
	for y in [0.04, h * 0.5, h - 0.04]:
		b.box(Vector3(0, y, 0), Vector3(w + 0.05, 0.07, d + 0.05), "iron", Vector3.ZERO, false, 12)
	for x in [-0.42, -0.14, 0.14, 0.42]:
		for sz in [-1.0, 1.0]:
			b.box(Vector3(x * w, h * 0.5, sz * (d * 0.5 + 0.02)), Vector3(0.05, h, 0.02), "iron", Vector3.ZERO, false)
			for k in 4:
				_rivet(b, Vector3(x * w, 0.08 + k * 0.155, sz * (d * 0.5 + 0.032)), 0.014)
	for sx in [-1.0, 1.0]:
		for k in 4:
			for j in 3:
				_rivet(b, Vector3(sx * (w * 0.5 + 0.012), 0.12 + k * 0.13, -d * 0.3 + j * d * 0.3), 0.013)
		_side_handle(b, sx * (w * 0.5 + 0.03), h * 0.7, "iron", 0.09)
	# spiked corner guards and feet
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Vector3(sx * (w * 0.5 + 0.02), 0, sz * (d * 0.5 + 0.02))
			b.box(c + Vector3(0, h * 0.5, 0), Vector3(0.09, h + 0.02, 0.09), "iron", Vector3.ZERO, false)
			b.push(Transform3D(Basis(Vector3.FORWARD, -sx * 0.9) * Basis(Vector3.RIGHT, sz * 0.9), c + Vector3(0, h, 0)))
			b.lathe(Vector3.ZERO, [Vector2(0.04, 0), Vector2(0.0, 0.12)], 6, "steel")
			b.pop()
			b.box(c + Vector3(0, -0.0, 0), Vector3(0.12, 0.05, 0.12), "iron", Vector3.ZERO, false)
	# the rune dial
	var fz := d * 0.5 + 0.03
	b.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, h * 0.5, fz)))
	b.cyl(Vector3(0, -0.02, 0), 0.16, 0.03, "iron", 16)
	b.cyl(Vector3(0, 0.0, 0), 0.11, 0.02, "steel", 16)
	b.cyl(Vector3(0, 0.0, 0), 0.03, 0.04, "iron", 8)
	b.pop()
	for k in 8:
		var a := TAU * k / 8.0
		b.box(Vector3(cos(a) * 0.135, h * 0.5 + sin(a) * 0.135, fz + 0.004), Vector3(0.022, 0.03, 0.006), "rune", Vector3(0, 0, rad_to_deg(a)), false)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		b.box(Vector3(cos(a) * 0.06, h * 0.5 + sin(a) * 0.06, fz + 0.026), Vector3(0.09, 0.016, 0.012), "iron", Vector3(0, 0, rad_to_deg(a)), false)
	_treasure(b, w, d, 0.12, rng, 1.4)
	_lid_begin(l, info, Vector3(0, h, -d * 0.5), Vector3(w + 0.12, h + 0.24, d + 0.12))
	l.box(Vector3(0, 0.05, d * 0.5), Vector3(w + 0.04, 0.1, d + 0.04), "steel", Vector3.ZERO, false)
	l.box(Vector3(0, 0.12, d * 0.5), Vector3(w * 0.84, 0.05, d * 0.7), "steel", Vector3.ZERO, false)
	l.box(Vector3(0, 0.155, d * 0.5), Vector3(w * 0.7, 0.03, d * 0.5), "iron", Vector3.ZERO, false)
	for k in 10:
		var x := -w * 0.45 + k * w * 0.1
		_rivet(l, Vector3(x, 0.1, d + 0.022), 0.013)
		_rivet(l, Vector3(x, 0.1, -0.022), 0.013)
	for x in [-0.42, -0.14, 0.14, 0.42]:
		l.box(Vector3(x * w, 0.105, d * 0.5), Vector3(0.05, 0.012, d + 0.06), "iron", Vector3.ZERO, false)
	# glowing rune seam and a sigil on top
	_seam(l, w + 0.035, d + 0.035, d * 0.5, 0.004, "rune")
	l.push(Transform3D(Basis(), Vector3(0, 0.172, d * 0.5)))
	l.cyl(Vector3.ZERO, 0.09, 0.006, "rune", 12)
	l.cyl(Vector3.ZERO, 0.07, 0.01, "iron", 12)
	l.pop()
	l.box(Vector3(0, 0.18, d * 0.5), Vector3(0.1, 0.01, 0.016), "rune", Vector3(0, 45, 0), false)
	l.box(Vector3(0, 0.18, d * 0.5), Vector3(0.1, 0.01, 0.016), "rune", Vector3(0, -45, 0), false)
	l.pop()
	info.open = -1.45
	info.light = Color(0.5, 0.85, 1.0)
	info.gold = true


## Gold-plated, dragon-scaled lid, horns, ember eyes: a hoard in a box.
static func _hoard(b: TownMesh, l: TownMesh, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var w := 1.2
	var h := 0.56
	var d := 0.7
	var y0 := 0.06
	_planked(b, w, h, d, 0.045, "boards_red", rng, 2, y0, "cloth_crimson")
	b.box(Vector3(0, y0 * 0.5, 0), Vector3(w + 0.08, y0, d + 0.08), "gold", Vector3.ZERO, false)
	b.box(Vector3(0, y0 + h - 0.025, 0), Vector3(w + 0.04, 0.05, d + 0.04), "gold", Vector3.ZERO, false, 12)
	# gold bands and corner plates
	for x in [-0.3, 0.3]:
		for sz in [-1.0, 1.0]:
			b.box(Vector3(x * w, y0 + h * 0.5, sz * (d * 0.5 + 0.01)), Vector3(0.07, h, 0.016), "gold", Vector3.ZERO, false)
	_corners(b, w, h, d, "gold", y0, 0.1, false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_scroll(b, Vector3(sx * w * 0.42, y0 + h * 0.5, sz * (d * 0.5 + 0.018)), Vector3(-sx, 0, 0), Vector3.UP, 0.08, 1.6, "gold", 0.007, sx * sz)
	# dragon claw feet
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * (w * 0.5 - 0.02), 0, sz * (d * 0.5 - 0.02))
			b.blob(p + Vector3(0, 0.05, 0), Vector3(0.07, 0.06, 0.07), "gold", 7, 4)
			for k in 3:
				var a := (k - 1) * 0.5 + (0.0 if sz > 0 else PI)
				var dir := Vector3(sin(a), 0, cos(a))
				_tb(b, [p + dir * 0.04 + Vector3(0, 0.04, 0), p + dir * 0.1 + Vector3(0, 0.02, 0), p + dir * 0.13 - Vector3(0, 0.005, 0)], [0.016, 0.01, 0.002], "bone", 5)
	# the lock: a dragon's head, ember eyes, a ring in its jaws
	var fz := d * 0.5 + 0.03
	var hy := y0 + h - 0.15
	b.blob(Vector3(0, hy, fz), Vector3(0.09, 0.08, 0.06), "gold", 8, 5)
	b.blob(Vector3(0, hy - 0.04, fz + 0.06), Vector3(0.05, 0.035, 0.06), "gold", 7, 4)
	for sx in [-1.0, 1.0]:
		b.blob(Vector3(sx * 0.04, hy + 0.025, fz + 0.045), Vector3(0.016, 0.012, 0.01), "fire", 5, 2)
		_tb(b, [Vector3(sx * 0.05, hy + 0.05, fz), Vector3(sx * 0.09, hy + 0.09, fz - 0.03), Vector3(sx * 0.1, hy + 0.13, fz - 0.07)], [0.016, 0.01, 0.003], "bone", 5)
	var ring: Array = []
	for k in 13:
		var a := TAU * k / 12.0
		ring.append(Vector3(cos(a) * 0.045, hy - 0.1 + sin(a) * 0.045, fz + 0.09))
	_tb(b, ring, [0.009], "gold", 5)
	# gold overflowing even when closed
	_treasure(b, w, d, y0 + 0.14, rng, 1.6)
	for k in 5:
		b.cyl(Vector3(rng.randf_range(-0.7, 0.7), 0.0, d * 0.5 + rng.randf_range(0.1, 0.35)), 0.025, 0.006, "gold", 7)
	_lid_begin(l, info, Vector3(0, y0 + h, -d * 0.5), Vector3(w + 0.3, y0 + h + 0.5, d + 0.1))
	l.box(Vector3(0, 0.03, d * 0.5), Vector3(w + 0.04, 0.06, d + 0.04), "gold", Vector3.ZERO, false, 4)
	var arc := _dome(l, w, d, 0.24, 0.06, 9, "boards_red", rng, 0.035, "gold")
	# overlapping scales over the whole dome
	for k in range(1, arc.size()):
		var p: Vector3 = arc[k][0]
		var n: Vector3 = arc[k][1]
		for i in 11:
			var x := -w * 0.45 + i * w * 0.09 + (0.045 * w if k % 2 else 0.0)
			if x > w * 0.47:
				continue
			l.push(Transform3D(Basis(Vector3.RIGHT, atan2(n.z, n.y)), Vector3(x, 0, 0) + p + n * 0.006))
			l.blob(Vector3.ZERO, Vector3(0.052, 0.014, 0.05), "gold" if (i + k) % 6 else "brass", 6, 3)
			l.pop()
	# a ridge of spines and two great horns
	for k in range(1, arc.size() - 1):
		var p: Vector3 = arc[k][0]
		var n: Vector3 = arc[k][1]
		l.lathe(p + n * 0.01, [Vector2(0.025, 0), Vector2(0, 0.06 + 0.03 * sin(PI * k / (arc.size() - 1)))], 4, "bone")
	for sx in [-1.0, 1.0]:
		_tb(l, [Vector3(sx * w * 0.42, 0.12, d * 0.2), Vector3(sx * (w * 0.5 + 0.1), 0.22, 0.0), Vector3(sx * (w * 0.5 + 0.2), 0.36, -0.04), Vector3(sx * (w * 0.5 + 0.18), 0.48, 0.1)],
			[0.05, 0.035, 0.02, 0.004], "bone", 7)
		_gem(l, Vector3(sx * w * 0.3, 0.03, d + 0.025), 0.03, "gem_red", Vector3.BACK)
	l.pop()
	info.light = Color(1.0, 0.6, 0.3)
	info.gold = true

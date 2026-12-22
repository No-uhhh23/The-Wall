@tool
class_name TownDetails
extends RefCounted
## Small exterior details that make each town building look lived in:
## ridge tiles and finials, weathervanes, drainpipes and rain barrels, door
## hoods, stone lintels, iron wall anchors, hanging baskets, banners, flower
## clumps along the foundations, and a little clutter by the walls that says
## who lives or works there (woodpiles, barrels, hay, flour sacks, a
## grindstone by the forge...).
##
## TownBuilding calls these while it builds, so everything lands in the
## building's single batched mesh (no extra draw calls). Details use their
## own RNG, so adding one never reshuffles the rest of a building.
## Clutter keeps off the front door path, the porch, the chimney and the
## turret, and stays inside the flat pad around the building.

const DW := 1.9
const DH := 2.75


static func rng_for(spec: Dictionary) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(spec.get("seed", hash(spec.name))) * 31 + 7
	return r


## Capping tiles along the ridge and a finial at each end. Call inside the
## roof's frame (ridge along local X), after TownMesh.gable_roof.
static func ridge(tm: TownMesh, half_len: float, ridge_y: float, sag: float, mat: String, rng: RandomNumberGenerator) -> void:
	var n := maxi(4, int(half_len * 2.0 / 0.42))
	for i in n:
		var tx := (i + 0.5) / n
		var x := -half_len + 2.0 * half_len * tx
		var y := ridge_y - sag * sin(PI * tx) + 0.03
		tm.box(Vector3(x, y, 0), Vector3(2.0 * half_len / n + 0.03, 0.2, 0.2), mat, Vector3(45, 0, 0), false)
	var style := rng.randi() % 3
	for sx in [-1.0, 1.0]:
		var p := Vector3(sx * (half_len - 0.05), ridge_y + 0.06, 0)
		match style:
			0:
				# crossed gable horns, like carved bargeboards meeting at the apex
				for sz in [-1.0, 1.0]:
					tm.box(p + Vector3(0, 0.28, sz * 0.12), Vector3(0.09, 0.75, 0.11), "wood_dark", Vector3(sz * 38.0, 0, 0), false)
			1:
				# turned post with a brass knob
				tm.cyl(p, 0.07, 0.5, "wood_dark", 6, 0.05)
				tm.blob(p + Vector3(0, 0.58, 0), Vector3(0.1, 0.12, 0.1), "brass", 6, 4)
			_:
				# little stone pinnacle
				tm.lathe(p, [Vector2(0, 0), Vector2(0.14, 0), Vector2(0.12, 0.18), Vector2(0.05, 0.5), Vector2(0, 0.6)], 6, "stone_big")


## A brass weathervane on a ridge (a running fox or a bird, with N/S/E/W arms).
static func weathervane(tm: TownMesh, base: Vector3, rng: RandomNumberGenerator) -> void:
	tm.push_at(base, rng.randf_range(0, 360))
	tm.cyl(Vector3.ZERO, 0.03, 1.6, "iron", 5, 0.02)
	tm.blob(Vector3(0, 0.15, 0), Vector3(0.09, 0.09, 0.09), "brass", 6, 4)
	# compass arms
	tm.box(Vector3(0, 0.95, 0), Vector3(0.9, 0.025, 0.025), "iron", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.95, 0), Vector3(0.025, 0.025, 0.9), "iron", Vector3.ZERO, false)
	for d in [Vector3(0.45, 0.95, 0), Vector3(-0.45, 0.95, 0), Vector3(0, 0.95, 0.45), Vector3(0, 0.95, -0.45)]:
		tm.box(d, Vector3(0.06, 0.08, 0.02), "brass", Vector3(0, 0 if d.x != 0 else 90, 0), false)
	# the vane: arrow with a fox or a bird on it
	tm.box(Vector3(0, 1.45, 0), Vector3(1.1, 0.03, 0.03), "brass", Vector3.ZERO, false)
	tm.box(Vector3(0.58, 1.45, 0), Vector3(0.12, 0.12, 0.02), "brass", Vector3(0, 0, 45), false)
	tm.box(Vector3(-0.5, 1.45, 0), Vector3(0.2, 0.2, 0.02), "brass", Vector3.ZERO, false)
	if rng.randf() < 0.5:
		# fox: body, head, ears, brush of a tail
		tm.box(Vector3(0.0, 1.6, 0), Vector3(0.42, 0.14, 0.02), "brass", Vector3(0, 0, 4), false)
		tm.box(Vector3(0.26, 1.68, 0), Vector3(0.14, 0.12, 0.02), "brass", Vector3(0, 0, -10), false)
		tm.box(Vector3(0.24, 1.77, 0), Vector3(0.04, 0.08, 0.02), "brass", Vector3(0, 0, 10), false)
		tm.box(Vector3(-0.3, 1.66, 0), Vector3(0.28, 0.09, 0.02), "brass", Vector3(0, 0, 30), false)
		for lx in [-0.14, 0.14]:
			tm.box(Vector3(lx, 1.51, 0), Vector3(0.03, 0.12, 0.02), "brass", Vector3.ZERO, false)
	else:
		# bird with spread wings
		tm.box(Vector3(0.0, 1.62, 0), Vector3(0.34, 0.12, 0.02), "brass", Vector3.ZERO, false)
		tm.box(Vector3(0.2, 1.68, 0), Vector3(0.1, 0.1, 0.02), "brass", Vector3.ZERO, false)
		tm.box(Vector3(-0.04, 1.76, 0), Vector3(0.3, 0.06, 0.02), "brass", Vector3(0, 0, -35), false)
		tm.box(Vector3(-0.22, 1.6, 0), Vector3(0.16, 0.12, 0.02), "brass", Vector3(0, 0, -20), false)
	tm.pop()


## Iron drainpipe down a corner into a rain barrel. corner: local (x, z) of the wall corner.
static func downspout(tm: TownMesh, corner: Vector2, top: float, side: Vector2) -> void:
	var p := Vector3(corner.x + side.x * 0.12, 0, corner.y + side.y * 0.12)
	# hopper head under the eave
	tm.box(p + Vector3(0, top - 0.15, 0), Vector3(0.22, 0.24, 0.22), "iron", Vector3.ZERO, false)
	tm.cyl(p + Vector3(0, 1.15, 0), 0.055, top - 1.3, "iron", 6, -1.0, false, false)
	# brackets holding it to the wall
	var y := 1.6
	while y < top - 0.4:
		tm.box(p + Vector3(-side.x * 0.08, y, -side.y * 0.08), Vector3(0.2, 0.05, 0.2), "iron", Vector3.ZERO, false)
		y += 1.4
	# shoe kicking out over the barrel
	var b := p + Vector3(side.x * 0.45, 0, side.y * 0.45)
	tm.box((p + b) / 2.0 + Vector3(0, 1.12, 0), Vector3(0.1, 0.08, 0.1) + Vector3(absf(side.x), 0, absf(side.y)) * 0.45, "iron", Vector3.ZERO, false)
	rain_barrel(tm, b)


static func rain_barrel(tm: TownMesh, pos: Vector3) -> void:
	tm.lathe(pos, [Vector2(0, 0), Vector2(0.34, 0), Vector2(0.4, 0.45), Vector2(0.36, 0.9), Vector2(0.32, 0.9), Vector2(0.0, 0.84)], 10, "wood", Vector3.ZERO, true)
	tm.cyl(pos + Vector3(0, 0.18, 0), 0.38, 0.05, "iron", 10, -1.0, false, false)
	tm.cyl(pos + Vector3(0, 0.7, 0), 0.39, 0.05, "iron", 10, -1.0, false, false)
	tm.cyl(pos + Vector3(0, 0.8, 0), 0.31, 0.01, "rug_blue", 10)


## A small shingled hood on brackets over a door. Call in the door's frame (door on +Z wall at z = 0).
static func door_hood(tm: TownMesh, y: float, width: float, roof_mat: String) -> void:
	tm.box(Vector3(0, y + 0.22, 0.42), Vector3(width, 0.1, 0.95), roof_mat, Vector3(-20, 0, 0), false)
	tm.box(Vector3(0, y + 0.06, 0.82), Vector3(width, 0.12, 0.06), "wood_dark", Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		tm.box(Vector3(sx * (width / 2 - 0.12), y - 0.1, 0.3), Vector3(0.09, 0.09, 0.7), "wood_dark", Vector3(38, 0, 0), false)
		tm.box(Vector3(sx * (width / 2 - 0.12), y + 0.04, 0.45), Vector3(0.09, 0.09, 0.9), "wood_dark", Vector3.ZERO, false)


## Stone lintel with a keystone and a stone sill for a window on a stone wall.
## (x, wy) centre of the window, (ww, wh) its size; call in the wall's frame.
static func stone_window(tm: TownMesh, x: float, wy: float, ww: float, wh: float, arched: bool) -> void:
	if not arched:
		tm.hewn(Vector3(x, wy + wh / 2 + 0.24, 0.03), Vector3(ww + 0.55, 0.26, 0.14), "stone_big", Vector3.ZERO, false)
		tm.hewn(Vector3(x, wy + wh / 2 + 0.26, 0.06), Vector3(0.24, 0.34, 0.14), "stone_big", Vector3.ZERO, false)
	tm.hewn(Vector3(x, wy - wh / 2 - 0.15, 0.08), Vector3(ww + 0.42, 0.11, 0.22), "stone_big", Vector3.ZERO, false)


## Iron wall anchor plates (the X's that tie old floors to the walls).
static func wall_anchor(tm: TownMesh, p: Vector3) -> void:
	tm.box(p, Vector3(0.5, 0.06, 0.03), "iron", Vector3(0, 0, 45), false)
	tm.box(p, Vector3(0.5, 0.06, 0.03), "iron", Vector3(0, 0, -45), false)
	tm.blob(p + Vector3(0, 0, 0.02), Vector3(0.05, 0.05, 0.03), "iron", 5, 3)


## Hanging flower basket on a wall bracket. p: wall point where the bracket starts.
static func hanging_basket(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator) -> void:
	tm.box(p + Vector3(0, 0, 0.3), Vector3(0.04, 0.04, 0.6), "iron", Vector3.ZERO, false)
	tm.box(p + Vector3(0, -0.15, 0.15), Vector3(0.03, 0.03, 0.42), "iron", Vector3(-35, 0, 0), false)
	var b := p + Vector3(0, -0.55, 0.55)
	tm.cyl(b + Vector3(0, 0.2, 0), 0.008, 0.35, "iron", 3, -1.0, false, false)
	tm.lathe(b, [Vector2(0, -0.12), Vector2(0.16, -0.06), Vector2(0.2, 0.06), Vector2(0, 0.06)], 8, "wood_dark")
	tm.herb("basket", b + Vector3(0, 0.06, 0), 1.05, rng.randf() * TAU, tm.Herbs.petal(rng))


## A cloth banner hanging flat on a wall from an iron rod. top: centre of the rod.
static func banner(tm: TownMesh, top: Vector3, w: float, h: float, cloth: String) -> void:
	tm.box(top, Vector3(w + 0.25, 0.05, 0.05), "iron", Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		tm.blob(top + Vector3(sx * (w / 2 + 0.14), 0, 0), Vector3(0.05, 0.05, 0.05), "brass", 5, 3)
	var z := top.z + 0.03
	var x0 := top.x - w / 2
	var x1 := top.x + w / 2
	var yb := top.y - h * 0.8
	var n := Vector3(0, 0, 1)
	tm.quad(Vector3(x0, top.y, z), Vector3(x1, top.y, z), Vector3(x1, yb, z), Vector3(x0, yb, z), cloth,
		[Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.8), Vector2(0, 0.8)], [n, n, n, n])
	# swallow-tail
	var mid := Vector3(top.x, yb, z)
	tm.tri(Vector3(x0, yb, z), mid, Vector3(x0, top.y - h, z), cloth, [Vector2(0, 0.8), Vector2(0.5, 0.8), Vector2(0, 1)], [n, n, n])
	tm.tri(mid, Vector3(x1, yb, z), Vector3(x1, top.y - h, z), cloth, [Vector2(0.5, 0.8), Vector2(1, 0.8), Vector2(1, 1)], [n, n, n])


## A clump of foundation plants: leafy mound with a few flowers.
static func flower_clump(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator) -> void:
	# a bush with flowers standing in front of it and beside it
	tm.herb("bush", p, rng.randf_range(0.95, 1.35), rng.randf() * TAU, tm.Herbs.petal(rng))
	for k in rng.randi_range(2, 4):
		var o := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(0.12, 0.34))
		tm.herb("flowers" if rng.randf() < 0.6 else "spikes", p + o, rng.randf_range(0.8, 1.15), rng.randf() * TAU, tm.Herbs.petal(rng))


# ---------------------------------------------------------------- clutter

static func woodpile(tm: TownMesh, p: Vector3, out: Vector3, rng: RandomNumberGenerator) -> void:
	## Split logs stacked against a wall under a little lean-to. p: on the wall base; out: away from the wall.
	var yaw := rad_to_deg(atan2(out.x, out.z))
	tm.push_at(p, yaw)
	var length := rng.randf_range(1.4, 2.2)
	var rows := rng.randi_range(3, 5)
	for r in rows:
		var n := int(length / 0.2)
		for i in n:
			var x := -length / 2 + (i + 0.5) * length / n + (0.1 if r % 2 else 0.0)
			if x > length / 2:
				continue
			tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, rng.randf() * TAU), Vector3(x, 0.1 + r * 0.17, 0.25)))
			tm.cyl(Vector3(0, -0.28, 0), 0.09, 0.56, "bark", 5)
			tm.pop()
	# lean-to roof
	var top := 0.25 + rows * 0.17
	for sx in [-1.0, 1.0]:
		tm.box(Vector3(sx * (length / 2 + 0.08), (top + 0.3) / 2, 0.55), Vector3(0.08, top + 0.3, 0.08), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, top + 0.35, 0.3), Vector3(length + 0.4, 0.06, 0.8), "shingle_wood", Vector3(-15, 0, 0), false)
	tm.pop()


static func crates(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator) -> void:
	var s := rng.randf_range(0.55, 0.75)
	TownFurniture.crate(tm, p, s, rng.randf_range(-12, 12))
	if rng.randf() < 0.7:
		TownFurniture.crate(tm, p + Vector3(rng.randf_range(-0.1, 0.1), s, rng.randf_range(-0.1, 0.1)), s * 0.8, rng.randf_range(-20, 20))
	if rng.randf() < 0.6:
		TownFurniture.crate(tm, p + Vector3(s * 1.05, 0, rng.randf_range(-0.1, 0.1)), s * 0.9, rng.randf_range(-15, 15))


static func barrels(tm: TownMesh, p: Vector3, along: Vector3, rng: RandomNumberGenerator) -> void:
	for i in rng.randi_range(1, 3):
		TownFurniture.barrel(tm, p + along * (i * 0.9) + Vector3(0, 0, 0))
	if rng.randf() < 0.4:
		# a bucket and a ladle left on the ground
		var b := p - along * 0.75
		tm.lathe(b, [Vector2(0, 0), Vector2(0.16, 0), Vector2(0.2, 0.3), Vector2(0.18, 0.3), Vector2(0, 0.04)], 8, "wood")
		tm.cyl(b + Vector3(0, 0.08, 0), 0.18, 0.03, "iron", 8, -1.0, false, false)


static func sacks(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator) -> void:
	for i in rng.randi_range(2, 4):
		var o := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.2, 0.2))
		var lean := rng.randf_range(-15, 15)
		tm.push_at(p + o, rng.randf_range(0, 360), Vector3(lean, 0, 0))
		# slumped on its own weight, the neck tied and its frill flopped over
		var fat := rng.randf_range(0.9, 1.12)
		tm.push(Transform3D(Basis.from_scale(Vector3(fat, 1.0, 0.82 * fat)), Vector3.ZERO))
		tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.2, 0.0), Vector2(0.28, 0.06), Vector2(0.3, 0.17), Vector2(0.27, 0.31), Vector2(0.2, 0.43), Vector2(0.11, 0.51),
			Vector2(0.055, 0.55), Vector2(0.06, 0.58), Vector2(0.115, 0.66), Vector2(0.09, 0.655), Vector2(0.0, 0.6)], 14, "sackcloth", Vector3(rng.randfn(0, 0.05), 0, rng.randfn(0, 0.05)))
		tm.pop()
		tm.cyl(Vector3(0, 0.545, 0), 0.068, 0.03, "rope", 9, -1.0, false, false)
		tm.pop()


static func hay(tm: TownMesh, p: Vector3, along: Vector3, rng: RandomNumberGenerator) -> void:
	var yaw := rad_to_deg(atan2(along.x, along.z))
	# bales: soft, uneven, bulging blocks of straw (not boxes), each tied twice
	var bales := []
	var jr := RandomNumberGenerator.new()    # its own dice, so nothing after the stack reshuffles
	jr.seed = hash(Vector3i(p * 10.0))
	for i in rng.randi_range(2, 3):
		bales.append([p + along * (i * 1.05) + Vector3(0, 0.3, 0), yaw + rng.randf_range(-6, 6)])
	bales.append([p + along * 0.5 + Vector3(0, 0.88, 0), yaw + 90 + rng.randf_range(-8, 8)])
	for b: Array in bales:
		TownMesh.Stones.block(tm, b[0], Vector3(0.62, 0.58, 1.0), "straw", Vector3(jr.randfn(0, 1.5), b[1], jr.randfn(0, 1.5)), 2, 0.07)
		tm.push_at(b[0], b[1])
		for z: float in [-0.25, 0.25]:
			tm.tube([Vector3(-0.32, -0.29, z), Vector3(-0.325, 0.0, z), Vector3(-0.31, 0.3, z), Vector3(0.0, 0.31, z), Vector3(0.31, 0.3, z), Vector3(0.325, 0.0, z), Vector3(0.32, -0.29, z)],
				[0.012, 0.012, 0.012, 0.012, 0.012, 0.012, 0.012], "rope", 4)
		tm.pop()
	var hs := BoxShape3D.new()
	hs.size = Vector3(0.6, 0.6, 1.05 * (bales.size() - 1))
	tm.add_shape(hs, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), p + along * (0.525 * (bales.size() - 2)) + Vector3(0, 0.3, 0)))
	# pitchfork leaning on the stack
	tm.push_at(p - along * 0.55 + Vector3(0, 0, 0), yaw, Vector3(0, 0, 18))
	tm.cyl(Vector3.ZERO, 0.025, 1.5, "wood", 4)
	for k in 3:
		tm.cyl(Vector3((k - 1) * 0.06, 1.5, 0), 0.01, 0.25, "iron", 3)
	tm.box(Vector3(0, 1.5, 0), Vector3(0.16, 0.03, 0.03), "iron", Vector3.ZERO, false)
	tm.pop()


static func cart_wheel(tm: TownMesh, p: Vector3, along: Vector3) -> void:
	## A spare wheel leaning on the wall.
	var yaw := rad_to_deg(atan2(along.x, along.z)) + 90.0
	tm.push_at(p + Vector3(0, 0.52, 0), yaw, Vector3(-12, 0, 0))
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	tm.lathe(Vector3(0, -0.04, 0), [Vector2(0.44, 0), Vector2(0.52, 0), Vector2(0.52, 0.08), Vector2(0.44, 0.08)], 14, "wood_dark")
	tm.cyl(Vector3(0, -0.07, 0), 0.09, 0.14, "wood", 8)
	tm.pop()
	for k in 6:
		tm.box(Vector3.ZERO, Vector3(0.05, 0.9, 0.04), "wood", Vector3(0, 0, k * 30.0), false)
	tm.pop()


static func broom(tm: TownMesh, p: Vector3, along: Vector3) -> void:
	var yaw := rad_to_deg(atan2(along.x, along.z))
	tm.push_at(p, yaw, Vector3(0, 0, 14))
	tm.cyl(Vector3(0, 0.3, 0), 0.02, 1.2, "wood", 4)
	tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.14, 0), Vector2(0.05, 0.38), Vector2(0, 0.38)], 6, "straw")
	tm.pop()


static func grindstone(tm: TownMesh, p: Vector3, yaw: float) -> void:
	tm.push_at(p, yaw)
	for sx in [-1.0, 1.0]:
		tm.box(Vector3(sx * 0.22, 0.4, 0), Vector3(0.08, 0.8, 0.5), "wood_dark", Vector3.ZERO, false)
	tm.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(0.12, 0.72, 0)))
	tm.cyl(Vector3.ZERO, 0.36, 0.2, "stone_big", 14)
	tm.cyl(Vector3(0, -0.4, 0), 0.03, 0.75, "iron", 4)
	tm.pop()
	tm.box(Vector3(-0.45, 0.72, 0), Vector3(0.06, 0.3, 0.06), "wood", Vector3.ZERO, false)
	tm.lathe(Vector3(0, 0.0, 0.42), [Vector2(0, 0), Vector2(0.18, 0), Vector2(0.2, 0.25), Vector2(0, 0.22)], 8, "wood")
	tm.pop()


static func iron_bars(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	tm.push_at(p, yaw)
	for i in 6:
		tm.box(Vector3((i % 3 - 1) * 0.12, 0.05 + int(i / 3) * 0.09, rng.randf_range(-0.05, 0.05)), Vector3(0.09, 0.08, 1.0), "iron", Vector3(0, rng.randf_range(-4, 4), 0), false)
	tm.pop()


static func herb_bundles(tm: TownMesh, a: Vector3, b: Vector3, rng: RandomNumberGenerator) -> void:
	## Herbs hung to dry along a cord under the eaves.
	tm.box((a + b) / 2.0, Vector3(a.distance_to(b), 0.015, 0.015), "wood_dark", Vector3(0, -rad_to_deg(atan2(b.z - a.z, b.x - a.x)), 0), false)
	var n := int(a.distance_to(b) / 0.32)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		tm.herb("bundle", p, rng.randf_range(0.9, 1.25), rng.randf() * TAU, tm.Herbs.petal(rng))


static func bell_cote(tm: TownMesh, p: Vector3, roof_mat: String) -> void:
	## A little open bell frame on the ridge (chapel).
	for sx in [-1.0, 1.0]:
		tm.hewn(p + Vector3(sx * 0.5, 0.7, 0), Vector3(0.2, 1.4, 0.4), "stone_big", Vector3.ZERO, false)
	tm.hewn(p + Vector3(0, 1.45, 0), Vector3(1.24, 0.17, 0.5), "stone_big", Vector3.ZERO, false)
	tm.lathe(p + Vector3(0, 0.55, 0), [Vector2(0, 0), Vector2(0.34, 0), Vector2(0.3, 0.1), Vector2(0.2, 0.45), Vector2(0.12, 0.65), Vector2(0, 0.68)], 10, "brass")
	tm.box(p + Vector3(0, 1.62, 0), Vector3(1.4, 0.12, 0.7), roof_mat, Vector3(0, 0, 0), false)
	tm.lathe(p + Vector3(0, 1.68, 0), [Vector2(0, 0), Vector2(0.3, 0), Vector2(0, 0.6)], 4, roof_mat)
	tm.blob(p + Vector3(0, 2.35, 0), Vector3(0.08, 0.1, 0.08), "brass", 5, 3)


static func shield_plaque(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator) -> void:
	## A round painted shield hung on the wall (armory sign). Call in the wall's frame.
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), p))
	tm.cyl(Vector3(0, 0, 0), 0.5, 0.06, ["boards_red", "boards_blue"][rng.randi() % 2], 14)
	tm.cyl(Vector3(0, 0.05, 0), 0.52, 0.03, "iron", 14, -1.0, false, false)
	tm.blob(Vector3(0, 0.08, 0), Vector3(0.1, 0.06, 0.1), "brass", 6, 3)
	tm.pop()
	# two crossed spears behind it
	for s in [-1.0, 1.0]:
		tm.box(p + Vector3(0, 0, -0.02), Vector3(0.04, 1.7, 0.04), "wood_dark", Vector3(0, 0, s * 35.0), false)
		var tip := p + Vector3(-s * sin(deg_to_rad(35.0)) * 0.85, cos(deg_to_rad(35.0)) * 0.85, -0.02)
		tm.box(tip, Vector3(0.09, 0.2, 0.02), "iron", Vector3(0, 0, s * 35.0 + 45.0), false)


## Here stands a spyglass, looking along `xf`'s +Z. Only the place is marked
## (and kept in the town cache); Spyglass.register puts the thing itself there.
static func spyglass_spot(parent: Node3D, xf: Transform3D, view := "town") -> void:
	var m := Marker3D.new()
	m.name = "SpyglassSpot"
	m.transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
	m.set_meta("view", view)
	m.add_to_group("spyglass_spots", true)
	parent.add_child(m)

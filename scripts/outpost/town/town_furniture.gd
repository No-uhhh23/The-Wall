@tool
class_name TownFurniture
extends RefCounted
## Furniture and small props, drawn into a TownMesh in its current frame.
## Positions are the point on the floor under the object's centre; yaw turns
## it about Y. Big pieces (tables, beds, counters) collide; clutter does not.



const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
static func _at(tm: TownMesh, pos: Vector3, yaw: float) -> void:
	tm.push_at(pos, yaw)


## A throwaway RNG for little decorations, seeded from where they stand, so the
## shared building RNG is drawn exactly as many times as before.
static func _r(p: Vector3) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(int(p.x * 100.0), int(p.y * 100.0), int(p.z * 100.0)))
	return r


static func table(tm: TownMesh, pos: Vector3, yaw: float = 0.0, size: Vector2 = Vector2(1.8, 0.9), round_top: bool = false, rng: RandomNumberGenerator = null) -> void:
	_at(tm, pos, yaw)
	if round_top:
		tm.cyl(Vector3(0, 0.74, 0), size.x / 2, 0.07, "wood", 14)
		tm.cyl(Vector3(0, 0.0, 0), 0.08, 0.74, "wood_dark", 6)
		tm.cyl(Vector3(0, 0.0, 0), 0.35, 0.06, "wood_dark", 8)
		var s := CylinderShape3D.new()
		s.radius = size.x / 2
		s.height = 0.8
		tm.add_shape(s, Transform3D(Basis(), Vector3(0, 0.4, 0)))
	else:
		tm.box(Vector3(0, 0.76, 0), Vector3(size.x, 0.08, size.y), "wood", Vector3.ZERO, true)
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				tm.box(Vector3(sx * (size.x / 2 - 0.1), 0.36, sz * (size.y / 2 - 0.1)), Vector3(0.09, 0.72, 0.09), "wood_dark", Vector3.ZERO, false)
		var s := BoxShape3D.new()
		s.size = Vector3(size.x, 0.72, size.y)
		tm.add_shape(s, Transform3D(Basis(), Vector3(0, 0.36, 0)))
	# a few things on top
	if rng:
		for i in rng.randi_range(1, 3):
			var p := Vector3(rng.randf_range(-size.x * 0.35, size.x * 0.35), 0.8, rng.randf_range(-size.y * 0.3, size.y * 0.3))
			# (same rng draws as before, so nothing else in the building moves)
			var pick := absi(hash(Vector2i(int(p.x * 100.0), int(p.z * 100.0)) + Vector2i(int(pos.x * 10.0), int(pos.z * 10.0))))
			match rng.randi() % 4:
				0: TownWares.tankard(tm, p, float(pick % 360), ["wood", "brass", "clay"][pick % 3])
				1:
					var food: String = ["bread", "cheese", "meat", "apples"][pick % 4]
					var frng := RandomNumberGenerator.new()
					frng.seed = pick
					TownWares.plate(tm, p, food, frng)
				2: TownWares.candle(tm, p, 0.16)
				3: TownWares.book(tm, p, _book_yaw(rng), ["book_red", "book_green", "leather"][pick % 3], Vector3(0.22, 0.05, 0.3))
	tm.pop()


static func _book_yaw(rng: RandomNumberGenerator) -> float:
	rng.randf()   # the old colour pick
	return rng.randf_range(0, 90)


static func stool(tm: TownMesh, pos: Vector3) -> void:
	tm.cyl(pos + Vector3(0, 0.42, 0), 0.2, 0.06, "wood", 8)
	for i in 3:
		var a := TAU * i / 3.0
		tm.box(pos + Vector3(cos(a) * 0.12, 0.21, sin(a) * 0.12), Vector3(0.05, 0.42, 0.05), "wood_dark", Vector3(0, 0, 0), false)


static func chair(tm: TownMesh, pos: Vector3, yaw: float) -> void:
	_at(tm, pos, yaw)
	tm.box(Vector3(0, 0.45, 0), Vector3(0.46, 0.06, 0.44), "wood", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.82, -0.2), Vector3(0.46, 0.7, 0.05), "wood_dark", Vector3(-6, 0, 0), false)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			tm.box(Vector3(sx * 0.19, 0.22, sz * 0.18), Vector3(0.05, 0.44, 0.05), "wood_dark", Vector3.ZERO, false)
	tm.pop()


static func bed(tm: TownMesh, pos: Vector3, yaw: float, blanket: String = "rug_red", wide: bool = false) -> void:
	_at(tm, pos, yaw)
	var w := 1.5 if wide else 1.0
	tm.box(Vector3(0, 0.25, 0), Vector3(w, 0.3, 2.1), "wood_dark", Vector3.ZERO, true)
	tm.box(Vector3(0, 0.45, 0.1), Vector3(w - 0.08, 0.14, 1.9), "cloth_bed", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.54, 0.35), Vector3(w - 0.04, 0.06, 1.4), blanket, Vector3(2, 0, 0), false)
	tm.blob(Vector3(0, 0.58, -0.75), Vector3(w * 0.38, 0.09, 0.22), "cloth_bed", 8, 4)
	tm.box(Vector3(0, 0.6, -1.05), Vector3(w + 0.1, 1.0, 0.08), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.4, 1.05), Vector3(w + 0.1, 0.55, 0.08), "wood_dark", Vector3.ZERO, false)
	tm.pop()


static func bunk(tm: TownMesh, pos: Vector3, yaw: float, blanket: String) -> void:
	_at(tm, pos, yaw)
	for y in [0.0, 1.25]:
		tm.box(Vector3(0, 0.3 + y, 0), Vector3(1.0, 0.12, 2.0), "wood", Vector3.ZERO, y == 0.0)
		tm.box(Vector3(0, 0.42 + y, 0.1), Vector3(0.92, 0.12, 1.8), "straw", Vector3.ZERO, false)
		tm.box(Vector3(0, 0.5 + y, 0.4), Vector3(0.94, 0.05, 1.2), blanket, Vector3.ZERO, false)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			tm.box(Vector3(sx * 0.48, 1.0, sz * 0.98), Vector3(0.08, 2.0, 0.08), "wood_dark", Vector3.ZERO, false)
	tm.pop()


static func shelf(tm: TownMesh, pos: Vector3, yaw: float, width: float, kind: String, rng: RandomNumberGenerator) -> void:
	## Against a wall: pos is on the floor at the wall face, shelf extends +Z.
	_at(tm, pos, yaw)
	var h := 2.2
	tm.box(Vector3(0, h / 2, 0.2), Vector3(width, h, 0.04), "wood_dark", Vector3.ZERO, false)
	for sx in [-1, 1]:
		tm.box(Vector3(sx * width / 2, h / 2, 0.2), Vector3(0.06, h, 0.4), "wood_dark", Vector3.ZERO, false)
	var s := BoxShape3D.new()
	s.size = Vector3(width, h, 0.42)
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, h / 2, 0.2)))
	for k in 4:
		var y := 0.1 + k * 0.55
		tm.box(Vector3(0, y, 0.22), Vector3(width, 0.04, 0.38), "wood", Vector3.ZERO, false)
		var x := -width / 2 + 0.1
		while x < width / 2 - 0.15:
			var item_w := 0.1
			match kind:
				"books":
					item_w = rng.randf_range(0.05, 0.09)
					var bh := rng.randf_range(0.26, 0.38)
					var bk: String = ["book_red", "book_blue", "book_green", "parchment", "wood_dark"][rng.randi() % 5]
					tm.box(Vector3(x + item_w / 2, y + 0.02 + bh / 2, 0.24), Vector3(item_w * 0.92, bh, 0.26), bk, Vector3(0, 0, rng.randf_range(-6, 6)), false)
				"potions":
					item_w = 0.16
					var pk: String = ["potion_red", "potion_green", "potion_blue", "crystal"][rng.randi() % 4]
					if rng.randf() < 0.75:
						TownWares.flask(tm, Vector3(x + 0.07, y + 0.02, 0.25), pk if pk != "crystal" else "potion_blue", 1.05)
				"goods":
					item_w = rng.randf_range(0.25, 0.4)
					if rng.randf() < 0.7:
						var gi := rng.randi() % 6
						var gh := rng.randf_range(0.15, 0.4)
						var gyaw := rng.randf_range(-15, 15)
						var gp := Vector3(x + item_w / 2, y + 0.02, 0.24)
						match gi:   # a shopkeeper's mixed stock: sacks, jars, baskets, cloth, pots
							0: TownWares.sack(tm, gp, gyaw * 6.0, "sackcloth", gh * 1.3)
							1: TownWares.cooking_pot(tm, gp, "iron")
							2: TownWares.scroll(tm, gp, gyaw, item_w * 0.9)
							3: TownWares.basket(tm, gp, "apples", _r(gp), 0.75)
							4: TownWares.jar(tm, gp, "clay", 0.7 + gh)
							5: TownWares.folded_cloth(tm, gp, gyaw, _r(gp), 2)
				"jars":
					item_w = 0.22
					if rng.randf() < 0.8:
						var jh := rng.randf_range(0.16, 0.3)
						TownWares.jar(tm, Vector3(x + 0.1, y + 0.02, 0.25), "stone_warm" if rng.randf() < 0.5 else "clay", jh / 0.24 * 0.8)
				_:
					item_w = 0.3
			x += item_w
	tm.pop()


static func counter(tm: TownMesh, pos: Vector3, yaw: float, length: float, top: String = "wood") -> void:
	_at(tm, pos, yaw)
	tm.box(Vector3(0, 0.52, 0), Vector3(length, 1.04, 0.7), "boards", Vector3.ZERO, true)
	tm.box(Vector3(0, 1.08, 0.02), Vector3(length + 0.1, 0.08, 0.84), top, Vector3.ZERO, false)
	tm.pop()


static func barrel(tm: TownMesh, pos: Vector3, upright: bool = true) -> void:
	if upright:
		tm.lathe(pos, [Vector2(0, 0), Vector2(0.36, 0), Vector2(0.43, 0.5), Vector2(0.36, 1.0), Vector2(0, 1.0)], 10, "wood", Vector3.ZERO, true)
		tm.cyl(pos + Vector3(0, 0.2, 0), 0.4, 0.05, "iron", 10, -1.0, false, false)
		tm.cyl(pos + Vector3(0, 0.78, 0), 0.4, 0.05, "iron", 10, -1.0, false, false)
	else:
		tm.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), pos + Vector3(0.5, 0.42, 0)))
		tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.36, 0), Vector2(0.43, 0.5), Vector2(0.36, 1.0), Vector2(0, 1.0)], 10, "wood")
		tm.pop()


static func crate(tm: TownMesh, pos: Vector3, s: float = 0.8, yaw: float = 0.0) -> void:
	## A nailed crate: boards a hand's width apart on every side, a frame of
	## battens on the edges, a brace across two faces. No two boards alike.
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(tm.xf * pos * 50.0))
	var h := s * 0.5
	var t := maxf(s * 0.045, 0.022)   # board thickness
	tm.push_at(pos + Vector3(0, h, 0), yaw)
	tm.box(Vector3.ZERO, Vector3(s - t * 2.2, s - t * 2.2, s - t * 2.2), "wood_dark", Vector3.ZERO, false)
	var rows := 3 if s < 0.7 else 4
	var bw := s / rows
	for face in 6:
		var n: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.UP, Vector3.DOWN][face]
		if face == 5:
			continue
		var u: Vector3 = Vector3.BACK if absf(n.x) > 0.5 else Vector3.RIGHT
		var v: Vector3 = n.cross(u)
		for k in rows:
			var off := (k - (rows - 1) * 0.5) * bw
			var c := n * (h - t * 0.5) + v * off + n * r.randf_range(-0.004, 0.006)
			var size := u.abs() * (s - t * 2.0 + r.randf_range(-0.01, 0.0)) + v.abs() * (bw - 0.012 - r.randf_range(0.0, 0.01)) + n.abs() * t
			tm.box(c, size, "wood", n * r.randf_range(-0.6, 0.6), false)
	# battens on the twelve edges
	for e in 12:
		var axis := e / 4
		var a := 1.0 if e % 2 == 0 else -1.0
		var b := 1.0 if (e / 2) % 2 == 0 else -1.0
		var c := Vector3.ZERO
		var size := Vector3.ONE * t * 1.6
		match axis:
			0:
				c = Vector3(0, a * (h - t * 0.5), b * (h - t * 0.5))
				size.x = s
			1:
				c = Vector3(a * (h - t * 0.5), 0, b * (h - t * 0.5))
				size.y = s
			2:
				c = Vector3(a * (h - t * 0.5), b * (h - t * 0.5), 0)
				size.z = s
		tm.box(c + c.normalized() * t * 0.35, size, "wood_dark", Vector3.ZERO, false)
	# a brace corner to corner on the front and back
	for sz in [-1.0, 1.0]:
		var lean := 45.0 if r.randf() < 0.5 else -45.0
		tm.box(Vector3(0, 0, sz * (h + t * 0.45)), Vector3(s * 1.28, t * 1.5, t * 0.9), "wood_dark", Vector3(0, 0, lean), false)
	tm.pop()
	var sh := BoxShape3D.new()
	sh.size = Vector3(s, s, s)
	tm.add_shape(sh, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos + Vector3(0, h, 0)))


static func fireplace(tm: TownMesh, pos: Vector3, yaw: float, width: float = 2.0) -> Vector3:
	## Against a wall (pos on the wall face, opening toward +Z). Returns the fire point (local).
	_at(tm, pos, yaw)
	tm.box(Vector3(0, 0.75, 0.3), Vector3(width, 1.5, 0.6), "stone", Vector3.ZERO, true)
	tm.box(Vector3(0, 0.55, 0.605), Vector3(width * 0.55, 0.9, 0.02), "void", Vector3.ZERO, false)
	tm.box(Vector3(0, 1.55, 0.35), Vector3(width + 0.3, 0.16, 0.75), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, 2.6, 0.2), Vector3(width * 0.7, 2.0, 0.4), "stone", Vector3.ZERO, false)
	# logs and flames
	for i in 3:
		tm.box(Vector3(-0.2 + i * 0.2, 0.12, 0.75), Vector3(0.12, 0.12, 0.5), "wood_dark", Vector3(0, 20 - i * 20, 0), false)
	tm.blob(Vector3(0, 0.12, 0.75), Vector3(0.28, 0.06, 0.2), "fire", 8, 3)
	tm.flame(Vector3(0, 0.14, 0.78), 0.8, 0.8)
	# things on the mantel
	tm.cyl(Vector3(-width * 0.35, 1.63, 0.35), 0.06, 0.25, "brass", 6)
	tm.cyl(Vector3(width * 0.3, 1.63, 0.35), 0.1, 0.18, "stone_warm", 7)
	var fire := tm.xf * Vector3(0, 0.6, 0.8)
	tm.pop()
	return fire


static func rug(tm: TownMesh, pos: Vector3, size: Vector2, mat: String, yaw: float = 0.0) -> void:
	# drawn by rug.gdshader: the whole part of the UV says how big the rug is
	tm.push_at(pos + Vector3(0, 0.082, 0), yaw)
	var n := Vector2(roundf(size.x * 10.0), roundf(size.y * 10.0))
	var h := size * 0.5
	tm.rugs.append([tm.xf, h])
	tm.quad(Vector3(-h.x, 0, h.y), Vector3(h.x, 0, h.y), Vector3(h.x, 0, -h.y), Vector3(-h.x, 0, -h.y), mat.replace("rug_", "woven_"),
		[n + Vector2(0.0005, 0.9995), n + Vector2(0.9995, 0.9995), n + Vector2(0.9995, 0.0005), n + Vector2(0.0005, 0.0005)],
		[Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	tm.pop()


## A chest from ChestModels: plain trunks and footlockers in homes, fine ones
## (ornate, royal) where glint says there's treasure.
static func chest(tm: TownMesh, pos: Vector3, yaw: float, glint: bool = false) -> void:
	var seed_value := ChestModels.seed_at(tm.xf * pos)
	ChestModels.draw_closed(tm, ChestModels.pick_town(seed_value, glint), seed_value, pos, yaw)


static func cauldron(tm: TownMesh, pos: Vector3, brew: String = "potion_green") -> void:
	tm.lathe(pos, [Vector2(0.0, 0.1), Vector2(0.35, 0.12), Vector2(0.55, 0.45), Vector2(0.48, 0.85), Vector2(0.52, 0.9)], 12, "iron", Vector3.ZERO, true)
	tm.cyl(pos + Vector3(0, 0.8, 0), 0.47, 0.02, brew, 12)
	for i in 3:
		var a := TAU * i / 3.0
		tm.box(pos + Vector3(cos(a) * 0.35, 0.1, sin(a) * 0.35), Vector3(0.08, 0.25, 0.08), "iron", Vector3.ZERO, false)
	for i in 5:
		var a := TAU * i / 5.0
		tm.box(pos + Vector3(cos(a) * 0.25, 0.08, sin(a) * 0.25), Vector3(0.3, 0.08, 0.08), "wood_dark", Vector3(0, rad_to_deg(-a), 0), false)


static func anvil(tm: TownMesh, pos: Vector3, yaw: float) -> void:
	_at(tm, pos, yaw)
	tm.cyl(Vector3(0, 0, 0), 0.4, 0.6, "log", 10, -1.0, true)
	tm.box(Vector3(0, 0.68, 0), Vector3(0.36, 0.16, 0.3), "iron", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.84, 0), Vector3(0.9, 0.18, 0.34), "iron", Vector3.ZERO, false)
	tm.lathe(Vector3(0.45, 0.84, 0), [Vector2(0, -0.09), Vector2(0.17, -0.09), Vector2(0.0, 0.09)], 6, "iron")
	tm.pop()


static func weapon_rack(tm: TownMesh, pos: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	## Swords, axes, hammers, a staff. No modern weapons.
	_at(tm, pos, yaw)
	tm.box(Vector3(0, 1.0, 0.05), Vector3(2.0, 0.1, 0.12), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.3, 0.15), Vector3(2.0, 0.1, 0.3), "wood_dark", Vector3.ZERO, false)
	for sx in [-1, 1]:
		tm.box(Vector3(sx * 0.95, 0.6, 0.1), Vector3(0.1, 1.2, 0.3), "wood_dark", Vector3.ZERO, false)
	for i in 6:
		var x := -0.75 + i * 0.3
		match (i + rng.randi()) % 4:
			0:  # sword
				tm.box(Vector3(x, 1.0, 0.16), Vector3(0.06, 1.3, 0.015), "iron", Vector3(0, 0, rng.randf_range(-4, 4)), false)
				tm.box(Vector3(x, 0.4, 0.16), Vector3(0.24, 0.04, 0.05), "brass", Vector3.ZERO, false)
			1:  # axe
				tm.cyl(Vector3(x, 0.32, 0.16), 0.03, 1.2, "wood", 5)
				tm.box(Vector3(x + 0.08, 1.4, 0.16), Vector3(0.22, 0.26, 0.03), "iron", Vector3.ZERO, false)
			2:  # war hammer
				tm.cyl(Vector3(x, 0.32, 0.16), 0.03, 1.1, "wood_dark", 5)
				tm.box(Vector3(x, 1.42, 0.16), Vector3(0.28, 0.16, 0.16), "iron", Vector3.ZERO, false)
			3:  # staff with a crystal
				tm.cyl(Vector3(x, 0.32, 0.16), 0.03, 1.4, "wood", 5)
				tm.blob(Vector3(x, 1.8, 0.16), Vector3(0.07, 0.1, 0.07), "crystal", 5, 3)
	tm.pop()


static func candle_ring(tm: TownMesh, pos: Vector3, radius: float = 0.6) -> void:
	## Hanging chandelier: wooden ring on chains with candles.
	tm.cyl(pos, radius, 0.08, "wood_dark", 12, -1.0, false, true)
	for i in 6:
		var a := TAU * i / 6.0
		var p := pos + Vector3(cos(a) * radius, 0.08, sin(a) * radius)
		tm.cyl(p, 0.03, 0.14, "parchment", 5)
		tm.blob(p + Vector3(0, 0.19, 0), Vector3(0.025, 0.045, 0.025), "candle", 5, 3)
	tm.cyl(pos + Vector3(0, 0.08, 0), 0.015, 1.2, "iron", 4, -1.0, false, false)


static func bottles(tm: TownMesh, pos: Vector3, rng: RandomNumberGenerator, n: int = 5) -> void:
	for i in n:
		var p := pos + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.15, 0.15))
		var k: String = ["potion_red", "potion_green", "potion_blue", "brass"][rng.randi() % 4]
		if k == "brass":
			TownWares.bottle(tm, p, "glass_amber", 0.8)
		else:
			TownWares.flask(tm, p, k, 1.0)


static func pot_plant(tm: TownMesh, pos: Vector3, leaf: String = "leaf") -> void:
	# a pot of its own making for every door and corner
	var n := absi(hash(Vector3i((tm.xf * pos) * 50.0)) + tm.pottery.pots.size() * 977 + tm.blocks_laid)
	tm.pot("planter" if n % 3 else "urn", pos, n, 1.0, {"size": 0.36 + 0.02 * (n % 5) if n % 3 else 0.58, "plant": "bush" if leaf == "hedge" else "pot", "moss": 0.15, "collide": false}, n % 7)


static func map_table(tm: TownMesh, pos: Vector3, yaw: float) -> void:
	_at(tm, pos, yaw)
	tm.box(Vector3(0, 0.45, 0), Vector3(2.4, 0.9, 1.4), "wood_dark", Vector3.ZERO, true)
	tm.box(Vector3(0, 0.92, 0), Vector3(2.2, 0.03, 1.2), "parchment", Vector3(0, 3, 0), false)
	# little terrain model with the Wall on it
	tm.box(Vector3(0, 1.05, -0.45), Vector3(1.9, 0.25, 0.12), "stone_dark", Vector3.ZERO, false)
	for i in 4:
		tm.cyl(Vector3(-0.7 + i * 0.45, 0.95, 0.2), 0.03, 0.14, "brass", 5)
	tm.pop()


static func bench(tm: TownMesh, pos: Vector3, yaw: float, length: float = 2.0) -> void:
	_at(tm, pos, yaw)
	tm.box(Vector3(0, 0.45, 0), Vector3(length, 0.09, 0.42), "wood", Vector3.ZERO, true)
	for sx in [-1, 1]:
		tm.box(Vector3(sx * (length / 2 - 0.18), 0.22, 0), Vector3(0.1, 0.44, 0.38), "wood_dark", Vector3.ZERO, false)
	tm.pop()


static func pew(tm: TownMesh, pos: Vector3, yaw: float, length: float = 3.0) -> void:
	_at(tm, pos, yaw)
	tm.box(Vector3(0, 0.45, 0), Vector3(length, 0.08, 0.45), "wood_dark", Vector3.ZERO, true)
	tm.box(Vector3(0, 0.85, -0.22), Vector3(length, 0.7, 0.06), "wood_dark", Vector3(-8, 0, 0), false)
	for sx in [-1, 1]:
		tm.box(Vector3(sx * length / 2, 0.5, 0), Vector3(0.08, 1.0, 0.5), "wood", Vector3.ZERO, false)
	tm.pop()


static func lantern(tm: TownMesh, pos: Vector3, glow: String = "lantern", s: float = 1.0) -> void:
	## A small hanging lantern: blown glass in a cage of bent iron under a
	## beaten hood. pos is where it hangs from.
	_hoop(tm, pos + Vector3(0, -0.035 * s, 0), 0.034 * s, 0.007 * s, true)
	tm.lathe(pos + Vector3(0, -0.205 * s, 0), [Vector2(0.06 * s, 0.015 * s), Vector2(0.138 * s, -0.022 * s), Vector2(0.146 * s, -0.012 * s), Vector2(0.112 * s, 0.022 * s), Vector2(0.066 * s, 0.05 * s),
		Vector2(0.046 * s, 0.085 * s), Vector2(0.056 * s, 0.095 * s), Vector2(0.04 * s, 0.118 * s), Vector2(0.012 * s, 0.135 * s), Vector2(0, 0.137 * s)], 14, "iron")
	var glass: Array[Vector2] = [Vector2(0.062, 0), Vector2(0.092, 0.04), Vector2(0.108, 0.1), Vector2(0.110, 0.16), Vector2(0.097, 0.225), Vector2(0.074, 0.275), Vector2(0.064, 0.305)]
	var foot := pos + Vector3(0, -0.5 * s, 0)
	var prof := []
	for g in glass:
		prof.append(g * s)
	tm.lathe(foot, prof, 16, glow)
	for k in 6:
		var a := TAU * k / 6.0
		var pts := []
		var rad := []
		for g in glass:
			pts.append(foot + Vector3(cos(a) * (g.x + 0.007) * s, g.y * s, sin(a) * (g.x + 0.007) * s))
			rad.append(0.0065 * s)
		tm.tube(pts, rad, "iron", 4)
	_hoop(tm, foot + Vector3(0, 0.13 * s, 0), 0.117 * s, 0.007 * s, false)
	tm.lathe(foot, [Vector2(0, -0.085 * s), Vector2(0.014 * s, -0.075 * s), Vector2(0.01 * s, -0.056 * s), Vector2(0.05 * s, -0.04 * s), Vector2(0.1 * s, -0.022 * s), Vector2(0.11 * s, -0.005 * s),
		Vector2(0.096 * s, 0.012 * s), Vector2(0.05 * s, 0.014 * s)], 14, "iron")


## A ring of bent iron rod, standing up or lying flat.
static func _hoop(tm: TownMesh, c: Vector3, r: float, thick: float, upright: bool) -> void:
	var pts := []
	var rad := []
	for k in 13:
		var a := TAU * k / 12.0
		pts.append(c + (Vector3(cos(a) * r, sin(a) * r, 0) if upright else Vector3(cos(a) * r, 0, sin(a) * r)))
		rad.append(thick)
	tm.tube(pts, rad, "iron", 4)

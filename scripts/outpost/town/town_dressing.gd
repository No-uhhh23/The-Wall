@tool
extends RefCounted
## Dresses a TownBuilding's ground floor with the things its trade needs, the
## way a lived-in place would have them: a fletcher's bows on the walls and
## arrow sheaves in barrels, a baker's loaves and flour sacks, a smith's tongs,
## horseshoes and bellows, a tavern's tapped kegs, hams and trophy antlers...
##
## Runs after TownBuilding has placed the big furniture, with its own RNG so
## the rest of the building never reshuffles. Everything here is clutter (no
## colliders) and keeps off windows, the door, the stairs and the fireplace.
## The pieces themselves are in TownWares.

const W := preload("res://scripts/outpost/town/town_wares.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const Trade := preload("res://scripts/outpost/town/trade_furniture.gd")

var b                       # the TownBuilding being dressed
var tm: TownMesh
var rng := RandomNumberGenerator.new()
var room: Rect2
var y := 0.06
var wx0: float              # inner wall faces
var wx1: float
var wz0: float
var wz1: float
var fire := {}              # {side: -1/1, z: float} when there is a fireplace


static func dress(building, kind: String, r: Rect2, fire_info: Dictionary) -> void:
	var d = new()
	d.b = building
	d.tm = building.tm
	d.rng.seed = int(building.spec.get("seed", hash(building.spec.name))) * 31 + 7
	d.room = r
	d.y = building.FLOOR_TOP
	d.wx0 = -building.hw + building.T
	d.wx1 = building.hw - building.T
	d.wz0 = -building.hd + building.T
	d.wz1 = building.hd - building.T
	d.fire = fire_info
	if building.spec.get("round", false):
		d._round(kind)
		return
	match kind:
		"home": d._home()
		"shop":
			match String(building.spec.get("trade", building.spec.get("goods", ""))):
				"fletcher": d._fletcher()
				"books", "scribe": d._scribe()
				_: d._general()
		"tavern": d._tavern(false)
		"inn": d._tavern(true)
		"smithy": d._smithy()
		"armory": d._armory()
		"runesmith": d._runesmith()
		"apothecary": d._apothecary()
		"bunkhouse": d._bunkhouse()
		"bath": d._bath()
		"vault": d._vault()
		"stash": d._stash()
		"chapel": d._chapel()
		"warden": d._warden()
		"exchange": d._exchange()
		"bakery": d._bakery()
		"tailor": d._tailor()
		"stable": d._stable()
		_: d._home()


# ---------------------------------------------------------------- where things may go

## Is the stretch [u - half, u + half] of a wall free of windows, the door,
## stairs and the fireplace? side: "back" (-Z), "front" (+Z), "left" (-X), "right" (+X).
func wall_free(side: String, u: float, half: float) -> bool:
	match side:
		"back":
			if u - half < wx0 + 0.15 or u + half > wx1 - 0.15:
				return false
			if b.floors > 1 and b.spec.get("stairs", false) and not b.spec.get("stairs_side", false):
				var sr: Dictionary = b._stair_rect()
				if u + half > sr.x0 - 0.3 and u - half < sr.x1 + 0.3:
					return false
		"front":
			if u - half < wx0 + 0.15 or u + half > wx1 - 0.15:
				return false
			if absf(u - b.door_x) < b.DW / 2 + 0.35 + half:
				return false
		"left", "right":
			if u - half < wz0 + 0.15 or u + half > wz1 - 0.15:
				return false
			if not fire.is_empty() and (fire.side < 0) == (side == "left"):
				if absf(u - float(fire.z)) < 1.25 + half:
					return false
			if b.floors > 1 and b.spec.get("stairs", false) and b.spec.get("stairs_side", false) and side == "right":
				return false   # the stair runs up this wall
			if b.floors > 1 and b.spec.get("stairs", false) and not b.spec.get("stairs_side", false) and side == "left":
				var sr2: Dictionary = b._stair_rect()
				if u - half < sr2.z1 + 0.3:
					return false
	for e: Array in b.window_spots:
		var p: Vector3 = e[0]
		var n: Vector3 = e[1]
		if p.y > b.h1:
			continue
		var on := ""
		if n.z < -0.7: on = "back"
		elif n.z > 0.7: on = "front"
		elif n.x < -0.7: on = "left"
		elif n.x > 0.7: on = "right"
		if on != side:
			continue
		var wu := p.x if side in ["back", "front"] else p.z
		if absf(wu - u) < 0.75 + half:
			return false
	return true


## Point on the inner face of a wall at height h, and the yaw that faces into the room.
func wall_at(side: String, u: float, h: float) -> Array:
	match side:
		"back": return [Vector3(u, y + h, wz0), 0.0]
		"front": return [Vector3(u, y + h, wz1), 180.0]
		"left": return [Vector3(wx0, y + h, u), 90.0]
		_: return [Vector3(wx1, y + h, u), -90.0]


## Finds up to n free spots along a wall between u0 and u1, spaced by step.
func wall_spots(side: String, u0: float, u1: float, step: float, half: float, n: int = 99) -> Array:
	var out := []
	var u := u0
	while u <= u1 and out.size() < n:
		if wall_free(side, u, half):
			out.append(u)
			u += step
		else:
			u += 0.25
	return out


## A plank shelf on a wall with a row of bottles/jars on it.
func wall_shelf(side: String, u: float, h: float, width: float, fill: String) -> void:
	var at: Array = wall_at(side, u, h)
	tm.push_at(at[0], at[1])
	tm.box(Vector3(0, 0, 0.14), Vector3(width, 0.05, 0.28), "wood", Vector3.ZERO, false)
	for sx in [-1, 1]:
		tm.tube([Vector3(sx * width * 0.38, -0.18, 0.0), Vector3(sx * width * 0.38, -0.02, 0.22)], [0.018, 0.018], "wood_dark", 4)
	var x := -width / 2 + 0.12
	while x < width / 2 - 0.1:
		var q := Vector3(x, 0.025, 0.14 + rng.randf_range(-0.04, 0.04))
		match fill:
			"bottles": W.bottle(tm, q, ["glass_green", "glass_amber", "glass_dark"][rng.randi() % 3], rng.randf_range(0.8, 1.1))
			"jars": W.jar(tm, q, ["clay", "stone_warm", "glass_green"][rng.randi() % 3], rng.randf_range(0.7, 1.0))
			"potions": W.flask(tm, q, ["potion_red", "potion_green", "potion_blue"][rng.randi() % 3], rng.randf_range(0.8, 1.1))
			"tankards": W.tankard(tm, q, rng.randf_range(0, 360), ["wood", "brass", "clay"][rng.randi() % 3])
			"helmets": W.helmet(tm, q, rng.randf_range(-20, 20), ["steel", "iron", "brass"][rng.randi() % 3])
			"books": W.book_stack(tm, q, rng, 2)
		x += 0.16 if fill in ["bottles", "potions", "tankards"] else 0.28 if fill in ["jars", "books"] else 0.4
	tm.pop()


func hang_pegs(side: String, u: float, h: float, cloth: String, with_hat := true) -> void:
	var at: Array = wall_at(side, u, h)
	W.cloak_on_peg(tm, at[0], at[1], cloth)
	if with_hat:
		var at2: Array = wall_at(side, u + 0.45, h)
		W.hat_on_peg(tm, at2[0], at2[1], ["leather", "leather_dark", "fur_dark"][rng.randi() % 3])


# ---------------------------------------------------------------- homes

func _home() -> void:
	var r := room
	var cloths := ["cloth_green", "cloth_blue", "cloth_red", "cloth_cream", "cloth_purple"]
	# cloak and hat on pegs on the back wall, between the bed and the shelf
	for u in wall_spots("back", r.position.x + 2.0, r.end.x - 2.4, 1.0, 0.3, 1):
		hang_pegs("back", u, 1.75, cloths[rng.randi() % cloths.size()])
	# a little kitchen on a side wall: pans, ladle, herbs
	var side := "left" if fire.is_empty() or fire.side > 0 else "right"
	var spots := wall_spots(side, r.position.y + 3.3, r.end.y - 1.2, 0.32, 0.12, 4)
	for i in spots.size():
		var at: Array = wall_at(side, spots[i], 1.8)
		match i % 4:
			0: W.pan(tm, at[0], at[1], 0.13)
			1: W.ladle(tm, at[0], at[1])
			2: W.herb_braid(tm, at[0] + Vector3(0, 0.25, 0), rng, true)
			3: W.pan(tm, at[0], at[1], 0.1)
	# boots by the bed, a basket of something, a broom in a front corner
	W.boots(tm, Vector3(r.position.x + 1.75, y, r.position.y + 0.45), rng.randf_range(-20, 20))
	var bx := r.end.x - 0.45
	if wall_free("front", r.end.x - 1.4, 0.2):
		W.broom(tm, Vector3(r.end.x - 1.4, y, wz1 - 0.08), 180, 12)
	W.basket(tm, Vector3(bx - 0.6, y, r.end.y - 0.45), ["apples", "eggs", "bread", "wool"][rng.randi() % 4], rng)
	if not fire.is_empty():
		_hearth_things()


## Pot on the hearth stones and a log basket beside a fireplace.
func _hearth_things() -> void:
	var fx: float = (wx1 if fire.side > 0 else wx0) - float(fire.side) * 0.95
	var fz: float = fire.z
	W.cooking_pot(tm, Vector3(fx, y, fz + 0.85), "stew")
	W.basket(tm, Vector3(fx, y, fz - 1.05), "coal", rng, 1.2)


# ---------------------------------------------------------------- shops

func _fletcher() -> void:
	var r := room
	var cz := r.position.y + r.size.y * 0.45
	var cx := r.get_center().x
	# on the counter: a crossbow being strung, a quiver, a few loose arrows
	W.crossbow(tm, Vector3(cx - 0.6, y + 1.12, cz + 0.05), 70)
	for k in 3:
		W.arrow(tm, Vector3(cx + 0.4, y + 1.13, cz - 0.15 + k * 0.08), Vector3(1, 0, 0.05 * k).normalized(), 0.7)
	# bows on both side walls, quivers between
	for side in ["left", "right"]:
		var us := wall_spots(side, r.position.y + 0.6, r.end.y - 0.8, 0.55, 0.2, 5)
		for i in us.size():
			var at: Array = wall_at(side, us[i], 1.55)
			if i % 3 == 2:
				W.quiver(tm, at[0] + Vector3(0, 0.35, 0), at[1], rng)
			else:
				W.bow(tm, at[0] + (Basis(Vector3.UP, deg_to_rad(at[1])) * Vector3(0, 0, 0.05)), at[1] + 90.0, Vector3.ZERO, rng.randf_range(1.2, 1.6), i % 2 == 1, ["wood", "wood_dark"][i % 2])
	# arrow barrels in the front corners, a target to try them on
	for sx in [-1, 1]:
		var p := Vector3((r.position.x + 0.55) if sx < 0 else (r.end.x - 0.55), y, r.end.y - 0.55)
		if Vector2(p.x - b.door_x, 0).length() < 1.6:
			continue
		if sx > 0:
			continue   # the crate stands there
		TownFurniture.barrel(tm, p)
		W.arrow_sheaf(tm, p + Vector3(0, 0.6, 0), rng, 16)
	W.target_butt(tm, Vector3(r.end.x - 0.9, y, r.get_center().y + 0.3), -100, rng)
	# the fletching table (TownBuilding puts a small table near the front left)
	W.fletching_bench(tm, Vector3(r.position.x + 1.2, y + 0.8, r.end.y - 1.2), 15, rng)
	W.basket(tm, Vector3(r.position.x + 0.5, y, r.get_center().y + 0.2), "wool", rng)   # feathers waiting


func _scribe() -> void:
	var r := room
	var cz := r.position.y + r.size.y * 0.45
	var cx := r.get_center().x
	W.open_book(tm, Vector3(cx - 0.3, y + 1.12, cz), rng.randf_range(-12, 12), 1.0, "book_blue")
	W.inkwell(tm, Vector3(cx + 0.25, y + 1.12, cz - 0.1), rng.randf_range(0, 360))
	W.candle(tm, Vector3(cx - 0.95, y + 1.12, cz - 0.15), 0.18)
	for k in 3:
		W.scroll(tm, Vector3(cx + 0.55 + k * 0.05, y + 1.12 + k * 0.06, cz + 0.05), rng.randf_range(-15, 15), 0.34, Vector3.ZERO, ["cloth_red", "cloth_blue", "cloth_gold"][k])
	# letters, a map and notices pinned up
	for side in ["left", "right"]:
		for u in wall_spots(side, r.position.y + 0.8, r.end.y - 0.8, 1.1, 0.35, 2):
			var at: Array = wall_at(side, u, 1.6 + rng.randf_range(-0.1, 0.15))
			W.wall_sheet(tm, at[0], at[1], Vector2(rng.randf_range(0.4, 0.8), rng.randf_range(0.4, 0.6)), "parchment", true, rng)
	# piles of books on the floor, a basket of scrolls, a lectern
	W.book_stack(tm, Vector3(r.position.x + 0.45, y, r.position.y + 0.75), rng, 6)
	W.book_stack(tm, Vector3(r.end.x - 0.45, y, r.position.y + 0.8), rng, 4)
	W.basket(tm, Vector3(r.end.x - 0.6, y, r.end.y - 1.55), "scrolls", rng, 1.3)
	_lectern(Vector3(r.position.x + 0.7, y, r.get_center().y + 0.4), 90)


func _lectern(p: Vector3, yaw: float) -> void:
	tm.push_at(p, yaw)
	tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.22, 0), Vector2(0.2, 0.06), Vector2(0.06, 0.1), Vector2(0.05, 0.95), Vector2(0, 0.95)], 8, "wood_dark")
	tm.box(Vector3(0, 1.0, 0), Vector3(0.5, 0.04, 0.38), "wood_dark", Vector3(-22, 0, 0), false)
	W.open_book(tm, Vector3(0, 1.03, 0.0), 0, 0.85, "leather")
	tm.pop()


func _general() -> void:
	var r := room
	W.sack(tm, Vector3(r.position.x + 0.5, y, r.end.y - 0.5), rng.randf_range(0, 360))
	W.basket(tm, Vector3(r.end.x - 1.3, y, r.end.y - 0.5), "apples", rng)
	W.ledger(tm, Vector3(r.get_center().x + 0.4, y + 1.12, r.position.y + r.size.y * 0.45), 0, rng)


# ---------------------------------------------------------------- tavern and inn

func _tavern(inn: bool) -> void:
	var r := room
	var bar_x := r.end.x - 1.4
	var bz := r.get_center().y
	var blen := minf(r.size.y - 1.5, 6.0)
	# on the bar: tankards, a cheese, a few bottles
	var z := bz - blen / 2 + 0.4
	while z < bz + blen / 2 - 0.3:
		match rng.randi() % 4:
			0, 1: W.tankard(tm, Vector3(bar_x + rng.randf_range(-0.15, 0.15), y + 1.12, z), rng.randf_range(0, 360), ["wood", "brass"][rng.randi() % 2])
			2: W.bottle(tm, Vector3(bar_x, y + 1.12, z), ["glass_green", "glass_amber"][rng.randi() % 2])
			3: W.goblet(tm, Vector3(bar_x, y + 1.12, z))
		z += rng.randf_range(0.35, 0.7)
	W.cheese(tm, Vector3(bar_x - 0.05, y + 1.12, bz + blen / 2 - 0.35), 0.14, true)
	# hams and sausages from the beam over the bar
	var top: float = y + b.h1 - 0.2
	for k in 3:
		W.hanging_ham(tm, Vector3(bar_x + 0.55, top, bz - 1.2 + k * 1.1), rng.randf_range(0.8, 1.1))
	W.sausages(tm, Vector3(bar_x + 0.55, top - 0.1, bz - 1.9), Vector3(bar_x + 0.55, top - 0.1, bz - 1.35))
	# bottles on a shelf over the kegs
	for u in wall_spots("right", r.position.y + 0.8, r.end.y - 0.8, 1.6, 0.7, 2):
		wall_shelf("right", u, 1.65, 1.4, "bottles")
	# the other walls: a trophy, a bounty board, the bard's corner
	for u in wall_spots("left", r.position.y + 1.0, r.end.y - 1.0, 2.2, 0.4, 2):
		var at: Array = wall_at("left", u, 2.05)
		W.antlers(tm, at[0], at[1])
	var notes := wall_spots("back", r.position.x + 1.0, bar_x - 1.0, 1.0, 0.45, 1)
	if notes.size() > 0:
		var at: Array = wall_at("back", notes[0], 1.6)
		_notice_board(at[0], at[1])
	var corner := Vector3(r.position.x + 0.45, y, r.end.y - 0.6)
	if Vector2(corner.x - b.door_x, 0).length() > 1.8:
		W.lute(tm, Vector3(wx0 + 0.15, y, r.end.y - 0.7), 90, 16)
		TownFurniture.stool(tm, corner + Vector3(0.45, 0, 0))
	if not fire.is_empty():
		_hearth_things()
	_supper()
	if inn:
		_last_hearth()
		_inn_rooms()
	else:
		_the_ledge()


## Mugs where people sit, and a plate or two not yet cleared.
func _supper() -> void:
	# candlelight over the tables, low enough to leave the corners to the dark
	for pair in [[0, 1], [b.tables.size() - 1, b.tables.size() - 2]]:
		if b.tables.size() > 1:
			b.lights.append([((b.tables[pair[0]] as Vector3) + b.tables[pair[1]]) * 0.5 + Vector3(0, 1.75, 0), Color(1.0, 0.6, 0.27), 0.9, 4.6])
	var own := J.dice(int(b.spec.get("seed", hash(b.spec.name))) + 91)
	for at: Vector3 in b.tables:
		var turn := own.randf() * TAU
		for k in own.randi_range(2, 3):
			var a := turn + TAU * k / 3.0
			var q := at + Vector3(cos(a) * 0.44, 0.8, sin(a) * 0.44)
			if own.randf() < 0.72:
				W.tankard(tm, q, own.randf_range(0, 360), ["wood", "wood", "clay", "brass"][own.randi() % 4])
			else:
				W.goblet(tm, q, "brass")


## The inn: somewhere to get warm. A great rug, a snug of settles, everyone's
## coats by the door, and over it all the lanterns: one is hung for each climber
## who went through the Wall and has not come back for theirs.
func _last_hearth() -> void:
	var own := J.dice(4471)
	var mid := Vector3(-1.9, y, 1.3)
	TownFurniture.rug(tm, mid, Vector2(3.8, 2.7), "rug_blue", 3.0)
	b.lights.append([mid + Vector3(0, 2.3, 0), Color(1.0, 0.64, 0.32), 1.2, 5.0])
	for k in 11:
		var a := k * 2.4
		var top := mid + Vector3(cos(a) * 0.27 * sqrt(k) * 1.25, float(b.h1) - 0.2, sin(a) * 0.27 * sqrt(k))
		var drop := own.randf_range(0.25, 0.95)
		tm.tube([top, top - Vector3(0, drop, 0)], [0.006, 0.006], "rope", 4)
		TownFurniture.lantern(tm, top - Vector3(0, drop, 0), ["lantern", "lantern", "lantern_rose", "lantern_blue"][own.randi() % 4], own.randf_range(0.5, 0.72))
	# the snug: two settles round a low table
	var snug := Vector3(-4.75, y, 2.55)
	TownFurniture.rug(tm, snug, Vector2(2.3, 2.1), "rug_green", -4.0)
	TownFurniture.table(tm, snug, 0, Vector2(0.9, 0.9), true)
	W.open_book(tm, snug + Vector3(-0.1, 0.8, 0.08), 70, 0.8, "book_green")
	W.candle(tm, snug + Vector3(0.18, 0.8, -0.2), 0.14)
	W.tankard(tm, snug + Vector3(0.22, 0.8, 0.17), 40, "clay")
	TownFurniture.pew(tm, Vector3(wx0 + 0.42, y, snug.z), 90, 2.0)
	W.cloak_on_peg(tm, Vector3(wx0 + 0.02, y + 1.95, snug.z + 1.55), 90, "cloth_green")
	TownFurniture.chair(tm, snug + Vector3(0.85, 0, 0.45), -115)
	TownFurniture.chair(tm, snug + Vector3(0.5, 0, -0.95), -30)
	# coats and packs by the door
	var dyes := ["cloth_blue", "cloth_red", "cloth_teal", "cloth_purple", "cloth_cream"]
	var pegs := wall_spots("front", b.door_x + 1.1, room.end.x - 0.6, 0.46, 0.22, 4)
	for k in pegs.size():
		var at: Array = wall_at("front", pegs[k], 1.95)
		if k == 2:
			W.hat_on_peg(tm, at[0], at[1])
		else:
			W.cloak_on_peg(tm, at[0], at[1], dyes[(k * 2) % 5])
			if k % 2 == 1:
				W.boots(tm, Vector3(pegs[k], y, wz1 - 0.3), 180 + own.randf_range(-15, 15))
	var packs := wall_spots("front", room.position.x + 1.6, b.door_x - 1.2, 0.7, 0.2, 3)
	for k in packs.size():
		W.backpack(tm, Vector3(packs[k], y, wz1 - 0.28), 180 + own.randf_range(-20, 20), own)
	# the room keys, behind the bar
	for u: float in wall_spots("right", room.get_center().y - 2.4, room.get_center().y + 2.6, 0.3, 0.12, 5):
		var at: Array = wall_at("right", u, 1.5)
		W.key_ring(tm, at[0], at[1])


## The tavern: straw on the floor, one long table everybody shares, the gear of
## climbers dead and living on the wall, and a log end to throw axes at.
func _the_ledge() -> void:
	var own := J.dice(905)
	var long := Vector3(-2.55, y, 2.4)
	b.lights.append([long + Vector3(0, 1.6, 0), Color(1.0, 0.58, 0.25), 0.9, 4.0])
	TownFurniture.table(tm, long, 0, Vector2(2.1, 0.8))
	for sz: float in [-1.0, 1.0]:
		TownFurniture.bench(tm, long + Vector3(own.randf_range(-0.06, 0.06), 0, sz * 0.68), sz * 1.5, 1.9)
	for k in 6:
		var q := long + Vector3(-0.85 + (k / 2) * 0.8 + own.randf_range(-0.08, 0.08), 0.8, (k % 2) * 0.46 - 0.23)
		if k in [1, 4]:
			W.plate(tm, q, ["meat", "bread"][k / 4], own)
		else:
			W.tankard(tm, q, own.randf_range(0, 360), ["wood", "clay", "brass"][own.randi() % 3])
	W.round_loaf(tm, long + Vector3(0.32, 0.8, 0.02), 1.1)
	W.candle(tm, long + Vector3(-0.42, 0.8, 0.0), 0.16)
	for k in 4:
		Trade.litter(tm, Vector3([2.3, 0.9, -1.6, 1.9][k], y + 0.012, [1.9, -1.1, -1.2, -2.6][k]), Vector2(own.randf_range(1.6, 2.4), own.randf_range(1.1, 1.7)), 40 + k, 0.0)
	# two casks stood on end to lean at
	for k in 2:
		var c := Vector3(1.55 + k * 1.0, y, wz0 + 0.55 + k * 0.12)
		TownFurniture.barrel(tm, c)
		W.tankard(tm, c + Vector3(0.12, 1.0, 0.1), own.randf_range(0, 360), "wood")
	# picks crossed over a coil of rope, beside the door
	for u: float in wall_spots("front", b.door_x + 1.3, room.end.x - 0.8, 1.3, 0.5, 2):
		var at: Array = wall_at("front", u, 1.75)
		tm.push_at(at[0], at[1])
		for sx: float in [-1.0, 1.0]:
			W.pickaxe(tm, Vector3(-sx * 0.3, -0.35, 0.05 + sx * 0.02), 0, Vector3(0, 0, -sx * 38.0))
		W.hanging_coil(tm, Vector3(0, 0.02, 0.09), 0.17)
		tm.pop()
	for u: float in wall_spots("front", room.position.x + 0.7, b.door_x - 1.2, 1.0, 0.46, 1):
		_axe_log(wall_at("front", u, 1.6))


## A slice of a great trunk with rings painted on it, and the axes left in.
func _axe_log(at: Array) -> void:
	tm.push_at(at[0], at[1])
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	J.slab(tm, J.disc(0.47, 26, 0.03, 7), 0.0, 0.13, "log", 5, 0.02)
	tm.pop()
	for k in 3:
		var r: float = [0.09, 0.22, 0.36][k]
		var ring := []
		var fat := []
		for i in 25:
			var a := TAU * i / 24.0
			ring.append(Vector3(cos(a) * r, sin(a) * r, 0.131))
			fat.append([0.02, 0.011, 0.013][k] * (0.8 + 0.3 * sin(i * 2.3 + k)))
		tm.tube(ring, fat, ["cloth_red", "cloth_cream", "cloth_red"][k], 4)
	# haft towards the room and a little down, the edge in the wood
	for hit: Vector3 in [Vector3(0.06, 0.05, 12.0), Vector3(-0.2, 0.17, -20.0), Vector3(0.17, -0.27, 30.0)]:
		tm.push(Transform3D(Basis(Vector3.BACK, deg_to_rad(hit.z)), Vector3(hit.x, hit.y, 0.13)))
		tm.tube([Vector3(0, 0.03, 0.12), Vector3(0, -0.2, 0.17), Vector3(0, -0.42, 0.2)], [0.016, 0.014, 0.017], "wood", 7)
		tm.push(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, 0.15)))
		_flat_head()
		tm.pop()
		tm.pop()
	tm.pop()


func _flat_head() -> void:
	tm.push(Transform3D(Basis.from_scale(Vector3(1, 1, 0.25)), Vector3.ZERO))
	tm.tube([Vector3(-0.03, 0, 0), Vector3(0.05, 0, 0), Vector3(0.12, -0.01, 0), Vector3(0.17, -0.02, 0)], [0.04, 0.04, 0.065, 0.085], "steel", 8)
	tm.pop()


func _notice_board(p: Vector3, yaw: float) -> void:
	tm.push_at(p, yaw)
	# upright boards, each a little proud or shy of the next
	for k in 4:
		tm.box(Vector3(-0.41 + k * 0.275, rng.randf_range(-0.01, 0.01), 0.03 + rng.randf_range(-0.004, 0.004)), Vector3(0.262, 0.8, 0.04), "wood", Vector3(0, 0, rng.randf_range(-0.6, 0.6)), false)
	# a frame of battens, a little sloped hood, two pegs below
	for sy in [-1.0, 1.0]:
		tm.box(Vector3(0, sy * 0.42, 0.06), Vector3(1.24, 0.07, 0.07), "wood_dark", Vector3(0, 0, rng.randf_range(-1.0, 1.0)), false)
		tm.box(Vector3(sy * 0.6, 0, 0.06), Vector3(0.07, 0.9, 0.07), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.5, 0.1), Vector3(1.34, 0.04, 0.2), "wood_dark", Vector3(-18, 0, 0), false)
	for sx in [-1.0, 1.0]:
		tm.cyl(Vector3(sx * 0.3, -0.5, 0.06), 0.022, 0.08, "wood_dark", 6)
	tm.pop()
	for k in 4:
		var off := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(-0.32 + (k % 2) * 0.62 + rng.randf_range(-0.06, 0.06), 0.15 - (k / 2) * 0.34, 0.04)
		W.wall_sheet(tm, p + off, yaw + rng.randf_range(-4, 4), Vector2(0.32, 0.26), "parchment", true, rng)


## The one room above a home with stairs: somebody sleeps, reads and mends here.
## p: the floor's middle; hw, hd: inner half sizes; z0: where the stairwell ends.
static func upstairs(building, p: Vector3, hw: float, hd: float, z0: float) -> void:
	var t: TownMesh = building.tm
	var r := RandomNumberGenerator.new()
	r.seed = int(building.spec.get("seed", hash(building.spec.name))) * 17 + 3
	W.boots(t, p + Vector3(hw - 1.75, 0, hd - 1.5), 180 + r.randf_range(-25, 25))
	W.book_stack(t, p + Vector3(hw - 1.6, 0, hd - 0.35), r, 4)
	# a writing table at the front, left of the bed, with a chair
	var tx := -hw * 0.45
	TownFurniture.table(t, p + Vector3(tx, 0, hd - 0.75), 0, Vector2(1.2, 0.7))
	TownFurniture.chair(t, p + Vector3(tx, 0, hd - 1.5), 0)
	W.open_book(t, p + Vector3(tx - 0.1, 0.785, hd - 0.75), 180, 0.9, "book_green")
	W.candle(t, p + Vector3(tx + 0.45, 0.785, hd - 0.6), 0.18)
	W.inkwell(t, p + Vector3(tx + 0.3, 0.785, hd - 0.85))
	# one corner says who lives here
	var c := p + Vector3(-hw + 0.75, 0, maxf(z0 + 0.6, -hd + 0.8))
	match r.randi() % 4:
		0:
			W.spinning_wheel(t, c, 60)
			W.basket(t, c + Vector3(0.75, 0, 0.2), "yarn", r, 1.2)
		1:
			W.backpack(t, c, 100, r)
			W.bedroll(t, c + Vector3(0.1, 0.1, 0.6), 80)
			W.rope_coil(t, c + Vector3(0.7, 0, 0.1), 0.18)
		2:
			W.lute(t, c, 60)
			W.basket(t, c + Vector3(0.6, 0, 0.1), "scrolls", r, 1.2)
		3:
			W.sack(t, c, 20, "sackcloth", 1.0)
			W.sack(t, c + Vector3(0.5, 0, 0.1), -30, "sackcloth", 0.85, true)
			W.basket(t, c + Vector3(0.2, 0, 0.6), "apples", r, 1.2)
	W.candle_stand(t, p + Vector3(hw - 0.35, 0, hd - 2.6), 1.2)


## The inn's upstairs rooms: a pack and boots by each bed, a candle lit.
func _inn_rooms() -> void:
	var yy: float = b.h1 + 0.15
	var ohw: float = b.hw + b.jetty
	var ohd: float = b.hd + b.jetty
	var sr: Dictionary = b._stair_rect()
	var wall_z: float = sr.z1 + 1.3 + 0.1
	var room_w: float = (ohw * 2.0 - 2.0 * b.T) / 3.0
	for i in 3:
		var x0: float = -ohw + b.T + i * room_w
		var rz1: float = ohd - b.T
		W.boots(tm, Vector3(x0 + room_w - 1.55, yy, rz1 - 1.6), 180 + rng.randf_range(-20, 20))
		if i > 0:
			W.backpack(tm, Vector3(x0 + 0.45, yy, wall_z + 0.55), 90, rng)
		# on the partition walls, and what each guest brought
		var left := x0 + (0.1 if i > 0 else 0.02)
		var mid := (wall_z + rz1) * 0.5
		W.cloak_on_peg(tm, Vector3(left, yy + 1.8, mid - 0.2), 90, ["cloth_green", "cloth_crimson", "cloth_blue"][i])
		W.hat_on_peg(tm, Vector3(left, yy + 1.8, mid + 0.4), 90)
		# washstand: a stool with a bowl and a jug
		var ws := Vector3(x0 + room_w - 0.5, yy, wall_z + 0.6)
		TownFurniture.stool(tm, ws)
		tm.lathe(ws + Vector3(0, 0.5, 0), [Vector2(0, 0), Vector2(0.08, 0), Vector2(0.17, 0.09), Vector2(0.18, 0.1), Vector2(0.15, 0.07), Vector2(0, 0.06)], 16, "clay")
		W.jar(tm, ws + Vector3(-0.34, 0, 0.1), "clay", 1.2, false)
		match i:
			0:
				W.vase_flowers(tm, Vector3(x0 + 0.3, yy + 0.73, rz1 - 1.8), rng)
				W.wall_sheet(tm, Vector3(x0 + room_w - 0.1, yy + 1.7, mid - 0.3), -90, Vector2(0.8, 0.55), "parchment", true, rng)
				W.basket(tm, Vector3(x0 + 0.45, yy, mid + 0.3), "apples", rng, 1.2)
			1:
				W.round_shield(tm, Vector3(x0 + room_w - 0.12, yy + 1.75, mid - 0.2), -90, "boards_blue", 0.34)
				W.sword(tm, Vector3(x0 + 0.5, yy + 0.03, mid + 0.5), 20, Vector3(-90, 0, 0), 0.85)
				W.bedroll(tm, Vector3(x0 + 0.5, yy + 0.11, mid + 0.9), 80)
				W.rope_coil(tm, Vector3(x0 + 0.95, yy, wall_z + 0.45), 0.18)
			2:
				W.book_stack(tm, Vector3(x0 + 0.5, yy, mid + 0.35), rng, 6)
				W.book_stack(tm, Vector3(x0 + 0.85, yy, mid + 0.5), rng, 3)
				W.basket(tm, Vector3(x0 + 0.5, yy, mid - 0.4), "scrolls", rng, 1.3)
				W.candle_stand(tm, Vector3(x0 + room_w - 1.6, yy, rz1 - 1.1), 1.2)
				W.wall_sheet(tm, Vector3(x0 + room_w - 0.02, yy + 1.7, mid - 0.3), -90, Vector2(1.0, 0.65), "parchment", true, rng)


# ---------------------------------------------------------------- smiths

func _smithy() -> void:
	var r := room
	var fp := Vector3(r.position.x + 1.6, y, r.position.y + 1.2)
	W.bellows(tm, fp + Vector3(1.55, 0.0, -0.3), -90)
	W.coal_pile(tm, fp + Vector3(0.3, 1.04, -0.35), rng, 0.4)
	var anv := fp + Vector3(2.4, 0, 1.4)
	tm.push_at(anv, 20)
	W.hammer(tm, Vector3(0.1, 0.93, 0.05), 0, Vector3(0, 0, -90), 0.38)
	W.tongs(tm, Vector3(-0.3, 0.93, -0.1), 15, Vector3(-90, 0, 0))
	W.sword(tm, Vector3(0.25, 0.94, 0.0), 90, Vector3(-90, 0, 0), 0.7, "steel")   # half-made blade
	tm.pop()
	# tools hung on the back wall between the forge and the rack
	var tool_spots := wall_spots("back", fp.x + 1.6, r.get_center().x - 0.2, 0.3, 0.1, 6)
	for i in tool_spots.size():
		var at: Array = wall_at("back", tool_spots[i], 1.95)
		var bb := Basis(Vector3.UP, deg_to_rad(at[1]))
		match i % 3:
			0: W.tongs(tm, at[0] + bb * Vector3(0, -0.5, 0.05), at[1], Vector3.ZERO)
			1: W.hammer(tm, at[0] + bb * Vector3(0, -0.42, 0.06), at[1], Vector3.ZERO, 0.36)
			2: W.hammer(tm, at[0] + bb * Vector3(0, -0.5, 0.06), at[1], Vector3.ZERO, 0.45, 0.075)
	# horseshoes on the side wall by the door
	for u in wall_spots("left", fp.z + 1.6, r.end.y - 0.6, 0.28, 0.1, 5):
		var at: Array = wall_at("left", u, 1.6)
		W.horseshoe(tm, at[0] + Basis(Vector3.UP, deg_to_rad(at[1])) * Vector3(0, 0, 0.02), at[1], Vector3(0, 0, 180))
	# ingots and a finished blade on the counter
	var cp := Vector3(r.get_center().x + 0.5, y + 1.12, r.end.y - 2.2)
	W.ingots(tm, cp + Vector3(-0.8, 0, 0), 10, "iron", 6)
	W.ingots(tm, cp + Vector3(-0.35, 0, 0.05), -5, "copper", 3)
	W.sword(tm, cp + Vector3(0.6, 0.02, 0.0), 0, Vector3(0, 0, -90), 0.85)
	W.axe(tm, cp + Vector3(0.2, 0.02, -0.15), 80, Vector3(0, 0, -90), 0.7)
	# a barrow of coal
	if Vector2(r.position.x + 0.9 - b.door_x, 0).length() > 2.0:
		W.wheelbarrow(tm, Vector3(r.position.x + 0.9, y, r.end.y - 1.2), 160, "coal")
	W.bucket(tm, fp + Vector3(-0.1, 0, 2.3), true)


func _armory() -> void:
	var r := room
	var c := r.get_center()
	var cp := Vector3(c.x, y + 1.12, c.y + 0.6)
	W.helmet(tm, cp + Vector3(-0.9, 0, 0), 20, "steel", "cloth_crimson")
	W.helmet(tm, cp + Vector3(-0.4, 0, 0.05), -15, "iron")
	tm.push_at(cp + Vector3(0.6, 0.02, 0), 0, Vector3(-90, 0, 0))
	W.heater_shield(tm, Vector3.ZERO, 0, "boards_blue", 0.75)
	tm.pop()
	W.coin_pouch(tm, cp + Vector3(1.15, 0, 0.1))
	# mail shirts and heater shields on the right wall
	var us := wall_spots("right", r.position.y + 0.8, r.end.y - 2.8, 1.0, 0.35, 3)
	for i in us.size():
		var at: Array = wall_at("right", us[i], 2.1 if i % 2 == 0 else 1.6)
		if i % 2 == 0:
			W.mail_shirt(tm, at[0], at[1])
		else:
			W.heater_shield(tm, at[0] + Basis(Vector3.UP, deg_to_rad(at[1])) * Vector3(0, 0, 0.02), at[1], ["boards_red", "cloth_blue", "iron"][rng.randi() % 3])
	# crossed swords over a shield either side of the door, inside
	for sx in [-1, 1]:
		var u: float = b.door_x + sx * 2.0
		if wall_free("front", u, 0.5):
			var at: Array = wall_at("front", u, 2.1)
			var bb := Basis(Vector3.UP, deg_to_rad(at[1]))
			W.sword(tm, at[0] + bb * Vector3(-0.25, -0.25, 0.04), at[1], Vector3(0, 0, -40), 0.8)
			W.sword(tm, at[0] + bb * Vector3(0.25, -0.25, 0.045), at[1], Vector3(0, 0, 40), 0.8)
			W.round_shield(tm, at[0] + bb * Vector3(0, 0, 0.07), at[1], ["boards_red", "boards_blue"][(sx + 1) / 2], 0.3)
	# spears in a barrel, helmets on a shelf
	var sp := Vector3(r.position.x + 0.6, y, r.end.y - 0.7)
	if absf(sp.x - b.door_x) > 1.8:
		W.spear_bundle(tm, sp, rng)
	for u in wall_spots("left", r.end.y - 2.8, r.end.y - 1.4, 1.0, 0.55, 1):
		wall_shelf("left", u, 1.2, 1.1, "helmets")


func _runesmith() -> void:
	var r := room
	var c := r.get_center()
	var cp := Vector3(r.end.x - 1.6, y + 1.12, r.end.y - 2.0)
	W.open_book(tm, cp + Vector3(-0.5, 0, 0), 8, 0.9, "book_blue")
	W.crystal_cluster(tm, cp + Vector3(0.45, 0, 0.0), rng, 0.6)
	W.skull(tm, cp + Vector3(0.85, 0, -0.1), -30, 1.0)
	W.candle(tm, cp + Vector3(-0.95, 0, -0.15), 0.2)
	W.candle(tm, cp + Vector3(0.1, 0, -0.2), 0.12)
	# glowing crystals growing in the back corners, ores in a basket
	W.crystal_cluster(tm, Vector3(r.end.x - 0.45, y, r.position.y + 0.45), rng, 1.6)
	W.crystal_cluster(tm, Vector3(r.position.x + 0.45, y, r.end.y - 0.5), rng, 1.2, "relic")
	W.basket(tm, Vector3(r.end.x - 0.5, y, r.position.y + 1.4), "coal", rng)
	W.rough_ore(tm, Vector3(r.end.x - 0.5, y + 0.15, r.position.y + 1.4), rng)
	# rune charts on the right wall, candle stands
	for u in wall_spots("right", r.position.y + 2.0, r.end.y - 3.0, 1.2, 0.4, 2):
		var at: Array = wall_at("right", u, 1.7)
		W.wall_sheet(tm, at[0], at[1], Vector2(0.7, 0.55), "parchment", true, rng)
	W.candle_stand(tm, Vector3(c.x - 2.3, y, c.y + 1.6), 1.2)
	W.candle_stand(tm, Vector3(c.x + 2.3, y, c.y - 1.2), 1.35)


# ---------------------------------------------------------------- herbs and potions

func _apothecary() -> void:
	var r := room
	var c := r.get_center()
	var cp := Vector3(c.x, y + 1.12, c.y)
	W.mortar(tm, cp + Vector3(-0.95, 0, 0.05))
	W.alembic(tm, cp + Vector3(0.85, 0, -0.05), rng)
	W.balance_scale(tm, cp + Vector3(-0.45, 0, -0.15), 0.7)
	W.jar(tm, cp + Vector3(1.15, 0, 0.15), "glass_green", 0.7)
	# baskets of what was picked today
	W.basket(tm, Vector3(r.end.x - 0.55, y, r.end.y - 0.6), "mushrooms", rng)
	W.basket(tm, Vector3(r.end.x - 1.1, y, r.end.y - 0.45), "herbs", rng)
	W.sack(tm, Vector3(r.end.x - 0.5, y, r.get_center().y + 0.1), 30, "sackcloth", 0.9)
	# a drying rack and jar shelves on the side walls
	for u in wall_spots("right", r.position.y + 0.8, r.get_center().y - 0.4, 1.4, 0.65, 1):
		W.herb_rack(tm, wall_at("right", u, 2.2)[0], -90, rng)
	for u in wall_spots("left", r.position.y + 0.8, r.end.y - 2.6, 1.4, 0.6, 2):
		wall_shelf("left", u, 1.5, 1.1, "jars")


# ---------------------------------------------------------------- lodgings and baths

func _bunkhouse() -> void:
	var r := room
	var x := r.position.x + 0.7
	var k := 0
	while x < r.end.x - 0.6:
		if k % 2 == 0:
			W.backpack(tm, Vector3(x + 0.62, y, r.position.y + 2.6), rng.randf_range(-30, 30), rng)
		else:
			W.boots(tm, Vector3(x + 0.6, y, r.position.y + 2.35), rng.randf_range(-30, 30))
		x += 1.6
		k += 1
	var tp := Vector3(r.get_center().x, y + 0.8, r.get_center().y + 0.4)
	W.dice_game(tm, tp + Vector3(0, 0, -0.5), rng)
	W.tankard(tm, tp + Vector3(0.25, 0, 0.6), 30)
	W.candle(tm, tp + Vector3(-0.1, 0, 0.2), 0.12)
	for side in ["left", "right"]:
		for u in wall_spots(side, r.position.y + 0.8, r.end.y - 0.8, 0.9, 0.25, 2):
			var at: Array = wall_at(side, u, 1.8)
			W.cloak_on_peg(tm, at[0], at[1], ["cloth_green", "cloth_blue", "cloth_red", "fur"][rng.randi() % 4])


func _bath() -> void:
	var r := room
	var c := r.get_center()
	var pw := r.size.x - 3.0
	var pd := r.size.y - 3.4
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			W.candle(tm, Vector3(c.x + sx * (pw / 2 + 0.2), y + 0.6, c.y + sz * (pd / 2 + 0.2)), 0.16, false)
	W.bucket(tm, Vector3(c.x + pw / 2 + 0.75, y, c.y + pd / 2 + 0.75), true)
	W.bucket(tm, Vector3(c.x - pw / 2 - 0.75, y, c.y - pd / 2 - 0.6), true)
	for sx in [-1, 1]:
		var bp := Vector3((r.position.x + 0.5) if sx < 0 else (r.end.x - 0.5), y + 0.5, c.y - 0.6)
		tm.push_at(bp, 90)
		for k in 3:
			tm.blob(Vector3(0, 0.035 + k * 0.06, 0), Vector3(0.2, 0.03, 0.15), "cloth_cream" if k != 1 else "cloth_teal", 8, 3)
		tm.pop()
		tm.blob(bp + Vector3(0, 0.03, 0.9), Vector3(0.05, 0.03, 0.035), "flour", 6, 3)   # soap
	TownFurniture.pot_plant(tm, Vector3(r.position.x + 0.4, y, r.position.y + 0.4))
	TownFurniture.pot_plant(tm, Vector3(r.end.x - 0.4, y, r.position.y + 0.4))


# ---------------------------------------------------------------- money and relics

func _vault() -> void:
	var r := room
	var c := r.get_center()
	var cp := Vector3(c.x, y + 1.12, r.end.y - 2.0)
	W.ledger(tm, cp + Vector3(-0.4, 0, 0), rng.randf_range(-8, 8), rng)
	W.cushion_relic(tm, cp + Vector3(0.6, 0, 0), ["orb", "crown", "dagger"][rng.randi() % 3], rng)
	W.coin_heap(tm, Vector3(c.x, y, r.position.y + 0.55), 0.35, rng)
	W.strongbox(tm, Vector3(c.x - 1.9, y, r.position.y + 0.45), 10)
	W.strongbox(tm, Vector3(c.x + 1.9, y, r.position.y + 0.45), -12, 1.2)
	for u in wall_spots("back", c.x - 3.0, c.x + 3.0, 6.0, 0.15, 1):
		W.key_ring(tm, wall_at("back", u, 1.9)[0], 0)
	W.candle_stand(tm, Vector3(c.x - 1.4, y, r.end.y - 2.9), 1.3)
	W.candle_stand(tm, Vector3(c.x + 1.4, y, r.end.y - 2.9), 1.3)


func _stash() -> void:
	var r := room
	var cp := Vector3(r.get_center().x, y + 1.12, r.end.y - 2.0)
	W.ledger(tm, cp + Vector3(-0.35, 0, 0), 5, rng)
	W.strongbox(tm, cp + Vector3(-1.0, 0, 0.05), 8, 0.7)
	for u in wall_spots("left", r.end.y - 2.6, r.end.y - 0.8, 0.4, 0.12, 3):
		W.key_ring(tm, wall_at("left", u, 1.85)[0], 90)
	for k in 3:
		W.sack(tm, Vector3(r.end.x - 0.5 - (k % 2) * 0.45, y, r.end.y - 0.55 - (k / 2) * 0.5), rng.randf_range(0, 360), "sackcloth", rng.randf_range(0.8, 1.0))
	W.coin_pouch(tm, cp + Vector3(0.3, 0, 0.12))


func _exchange() -> void:
	var r := room
	var c := r.get_center()
	var cz := r.position.y + 2.2
	W.ledger(tm, Vector3(c.x, y + 1.12, cz), 0, rng)
	W.coins(tm, Vector3(c.x - 0.7, y + 1.12, cz + 0.1), rng, 4)
	W.gems(tm, Vector3(c.x + 0.7, y + 1.12, cz + 0.05), rng, 7)
	W.coin_pouch(tm, Vector3(c.x - 2.3, y + 1.12, cz))
	W.coin_pouch(tm, Vector3(c.x + 2.3, y + 1.12, cz + 0.1), "cloth_red")
	# the loot on the browsing tables
	for k in 3:
		var p := Vector3(r.position.x + 2.0 + k * (r.size.x - 4.0) / 2.0, y + 0.8, r.end.y - 2.4)
		match k:
			0:
				W.helmet(tm, p + Vector3(-0.6, 0, 0.1), 30, "steel", "cloth_gold")
				W.sword(tm, p + Vector3(0.1, 0.02, 0.25), 0, Vector3(0, 0, -90), 0.8)
			1:
				W.pelt_pile(tm, p + Vector3(-0.5, 0, 0.1), rng, 3)
				W.gems(tm, p + Vector3(0.55, 0, 0.1), rng, 5)
			2:
				W.round_shield(tm, p + Vector3(-0.55, 0.03, 0.1), 0, "boards_blue", 0.33, -90)
				W.coin_heap(tm, p + Vector3(0.5, 0, 0.15), 0.18, rng)
	# trophies of the land beyond on the walls
	for side in ["left", "right"]:
		for u in wall_spots(side, r.position.y + 1.0, r.end.y - 1.0, 2.0, 0.4, 2):
			var at: Array = wall_at(side, u, 2.4)
			if rng.randf() < 0.5:
				W.antlers(tm, at[0], at[1])
			else:
				W.pelt(tm, at[0] + Vector3(0, -0.4, 0), at[1], ["fur", "fur_dark", "fur_pale"][rng.randi() % 3], 1.3, rng)


# ---------------------------------------------------------------- chapel and lodge

func _chapel() -> void:
	var r := room
	var c := r.get_center()
	var ap := Vector3(c.x, y, r.position.y + 1.0)
	for sx in [-1, 1]:
		W.candle_stand(tm, ap + Vector3(sx * 1.55, 0, 0.2), 1.25)
		W.vase_flowers(tm, ap + Vector3(sx * 0.85, 1.05, 0.15), rng)
	W.open_book(tm, ap + Vector3(0, 1.05, 0.25), 180, 0.9, "book_red")
	tm.lathe(ap + Vector3(0.45, 1.05, 0.25), [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.12, 0.05), Vector2(0.13, 0.06)], 10, "brass")
	W.coins(tm, ap + Vector3(0.45, 1.06, 0.25), rng, 2)
	W.censer(tm, Vector3(c.x, y + b.h1 - 0.1, ap.z + 1.6))
	for u in wall_spots("back", c.x - 3.0, c.x + 3.0, 2.6, 0.25, 3):
		if absf(u - c.x) > 1.4:
			W.wreath(tm, wall_at("back", u, 2.2)[0], 0, rng)
	# hymn books on the pews
	var z := r.end.y - 2.2
	while z > r.position.y + 2.6:
		if rng.randf() < 0.5:
			var sx := -1 if rng.randf() < 0.5 else 1
			W.book(tm, Vector3(c.x + sx * r.size.x * 0.24 + rng.randf_range(-0.6, 0.6), y + 0.49, z), rng.randf_range(-30, 30), "book_red")
		z -= 1.3


func _warden() -> void:
	var r := room
	var c := r.get_center()
	# climbing gear by the door: ropes, picks, a pack
	var gx := r.end.x - 0.6
	W.rope_coil(tm, Vector3(gx, y, r.end.y - 0.6), 0.22)
	W.rope_coil(tm, Vector3(gx, y + 0.12, r.end.y - 0.6), 0.2)
	W.pickaxe(tm, Vector3(wx1 - 0.15, y, r.end.y - 1.3), -90, Vector3(-12, 0, 0))
	W.backpack(tm, Vector3(gx - 0.1, y, r.end.y - 1.9), -90, rng)
	for u in wall_spots("right", r.get_center().y - 0.5, r.end.y - 0.8, 0.5, 0.25, 2):
		var at: Array = wall_at("right", u, 1.9)
		W.cloak_on_peg(tm, at[0], at[1], ["cloth_green", "fur"][rng.randi() % 2])
	# the shaft chart and a lantern on the map table
	for u in wall_spots("back", c.x - 1.0, r.end.x - 2.0, 1.0, 0.5, 1):
		var at: Array = wall_at("back", u, 1.75)
		W.wall_sheet(tm, at[0], at[1], Vector2(1.0, 0.7), "parchment", true, rng)
	W.dividers(tm, Vector3(c.x + 0.4, y + 0.935, c.y + 0.2), 20)
	W.candle(tm, Vector3(c.x - 0.9, y + 0.935, c.y + 0.4), 0.18)
	W.helmet(tm, Vector3(c.x + 0.8, y + 0.935, c.y + 0.45), 160, "iron")


# ---------------------------------------------------------------- crafts

func _bakery() -> void:
	var r := room
	var c := r.get_center()
	var cp := Vector3(c.x + 0.5, y + 1.12, c.y)
	for k in 3:
		W.pie(tm, cp + Vector3(0.75 + (k % 2) * 0.1, 0, -0.18 + k * 0.17) if k < 2 else cp + Vector3(-0.95, 0, 0.1), ["apple", "meat", "apple_green"][k])
	W.basket(tm, Vector3(c.x - 0.55, y, c.y + 0.75), "bread", rng, 1.2)
	# flour sacks by the oven, the bread peel leaning on it
	var op := Vector3(r.position.x + 1.4, y, r.position.y + 1.4)
	W.sack(tm, op + Vector3(1.55, 0, -0.6), 20, "sackcloth", 1.0, true)
	W.sack(tm, op + Vector3(1.6, 0, 0.1), -40)
	W.sack(tm, op + Vector3(1.25, 0, 0.55), 70, "sackcloth", 0.85)
	_peel(op + Vector3(-0.6, 0, 1.25), 0)
	# kneading: dough and a rolling pin on the little front table if there is one, else on the sacks
	for u in wall_spots("left", r.get_center().y - 0.4, r.end.y - 0.8, 0.35, 0.12, 3):
		var at: Array = wall_at("left", u, 1.85)
		W.pan(tm, at[0], at[1], 0.12)


func _peel(p: Vector3, yaw: float) -> void:
	tm.push_at(p, yaw, Vector3(-14, 0, 0))
	tm.tube([Vector3(0, 0.35, 0), Vector3(0, 1.6, 0)], [0.02, 0.02], "wood", 5)
	_flat_paddle()
	tm.pop()


func _flat_paddle() -> void:
	tm.push(Transform3D(Basis().scaled(Vector3(1, 1, 0.12)), Vector3(0, 0.0, 0)))
	tm.lathe(Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.18, 0.04), Vector2(0.2, 0.2), Vector2(0.06, 0.36), Vector2(0.0, 0.37)], 10, "wood")
	tm.pop()


func _tailor() -> void:
	var r := room
	var c := r.get_center()
	var tp := Vector3(c.x, y + 0.8, c.y)
	W.spools(tm, tp + Vector3(-0.7, 0, -0.25), rng, 5)
	W.scissors(tm, tp + Vector3(-0.1, 0, 0.2), rng.randf_range(0, 360))
	W.folded_cloth(tm, tp + Vector3(0.7, 0, 0.0), 8, rng, 4)
	tm.blob(tp + Vector3(0.05, 0.004, -0.15), Vector3(0.35, 0.008, 0.25), "cloth_purple", 8, 2)   # cloth being cut
	W.spinning_wheel(tm, Vector3(r.position.x + 1.0, y, r.end.y - 1.0), 40)
	W.basket(tm, Vector3(r.position.x + 0.45, y, r.end.y - 2.0), "yarn", rng)
	for side in ["left", "right"]:
		for u in wall_spots(side, r.get_center().y - 0.5, r.end.y - 2.2, 0.8, 0.3, 2):
			var at: Array = wall_at(side, u, 1.9)
			W.cloak_on_peg(tm, at[0], at[1], ["cloth_red", "cloth_teal", "cloth_purple", "cloth_gold", "cloth_rose"][rng.randi() % 5])


func _stable() -> void:
	var r := room
	var x := r.position.x + 1.4
	var k := 0
	while x < r.end.x - 1.0:
		var at: Array = wall_at("back", x + 0.5, 1.7)
		if wall_free("back", x + 0.5, 0.2):
			W.bridle(tm, at[0], at[1])
		if k % 2 == 0:
			W.bucket(tm, Vector3(x + 1.7, y, r.position.y + 1.6), true)
		x += 2.6
		k += 1
	W.saddle(tm, Vector3(r.get_center().x, y, r.end.y - 1.0), rng.randf_range(-10, 10))
	W.pitchfork(tm, Vector3(r.end.x - 1.6, y, wz1 - 0.12), 180, 14)
	W.wheelbarrow(tm, Vector3(r.position.x + 1.6, y, r.end.y - 1.2), 200, "hay")
	for u in wall_spots("left", r.end.y - 2.2, r.end.y - 0.6, 0.3, 0.1, 3):
		var at: Array = wall_at("left", u, 1.6)
		W.horseshoe(tm, at[0], at[1], Vector3(0, 0, 180))


## Round towers (the cartographer, the windmill) have very little floor.
func _round(kind: String) -> void:
	var c := room.get_center()
	if kind == "cartographer":
		var tp := Vector3(c.x, y + 0.935, c.y)
		W.dividers(tm, tp + Vector3(0.3, 0, 0.1), 30)
		W.inkwell(tm, tp + Vector3(-0.7, 0, 0.3), 0)
		W.candle(tm, tp + Vector3(0.85, 0, -0.35), 0.15)
		for k in 3:
			W.scroll(tm, tp + Vector3(-0.3 + k * 0.08, k * 0.06, -0.3), 10 + k * 5, 0.5, Vector3.ZERO, ["cloth_red", "cloth_gold", "cloth_blue"][k])
	elif kind == "stable":
		W.sack(tm, Vector3(c.x - 0.7, y, c.y - 0.6), 0, "sackcloth", 1.0, true)
		W.sack(tm, Vector3(c.x - 0.3, y, c.y - 0.9), 40)

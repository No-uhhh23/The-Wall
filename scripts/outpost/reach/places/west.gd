extends RefCounted
## The west: where the outpost lays those who did not come back, from the lychgate at the edge of town to the last
## bell where the mountain ends. draw_<place>(tm, h) runs on a worker in the world's own frame, finish_<place>(root,
## reach) puts in what is not masonry. Graves are a handful of designs laid once (stones()) and set again and again.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Yard := preload("res://scripts/outpost/town/places/churchyard.gd")
const Towers := preload("res://scripts/outpost/town/places/watchtowers.gd")
const Old := preload("res://scripts/outpost/town/ruin_stones.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const Things := preload("res://scripts/outpost/reach/places/yard_things.gd")
const Farms := preload("res://scripts/outpost/reach/places/farms.gd")

## What may stand at a grave's head: the churchyard's own markers, then slabs with a sign and a few lines nobody reads.
const HEADS := ["door", "boots", "helm", "wheel", "hood", "coat", "boat", "cairn"]
const SLABS := 7
## The five crowns of Aster, west to east as they were buried. The sign on each door is theirs.
const CROWNS := [
	["Orrin the First Lamp", "He lit the road over the mountain. They buried him with the wick still warm."],
	["Queen Ysolde Tidehand", "She had the lakes counted, and the drowned. There is water under this one; you can hear it."],
	["Aldermoor the Builder", "He asked how high a wall must be. Nobody told him that it was already there, asleep."],
	["Merrow and Merrin", "Twins, one crown between them. They took turns, and then they did not."],
	["Halvard the Last", "The door was closed from the inside."]]


# ---------------------------------------------------------------- the farms (farms.gd)

static func draw_farm_wicks(tm: TownMesh, h: Callable) -> void: Farms.draw("farm_wicks", tm, h)
static func draw_farm_ears(tm: TownMesh, h: Callable) -> void: Farms.draw("farm_ears", tm, h)
static func draw_farm_bones(tm: TownMesh, h: Callable) -> void: Farms.draw("farm_bones", tm, h)
static func finish_farm_wicks(root: Node3D, _reach: Reach) -> void: Farms.finish("farm_wicks", root, ReachShape.ground)
static func finish_farm_ears(root: Node3D, _reach: Reach) -> void: Farms.finish("farm_ears", root, ReachShape.ground)
static func finish_farm_bones(root: Node3D, _reach: Reach) -> void: Farms.finish("farm_bones", root, ReachShape.ground)


# ---------------------------------------------------------------- graves, laid once

## -> [TownMesh...]: heads, then slabs, then two stones for the Kindled. Pure work.
static func stones() -> Array:
	var out: Array = []
	for k in HEADS.size():
		var tm := TownMesh.new()
		var r := J.dice(5200 + k)
		Yard._mound(tm, r, 1.0, k)
		tm.push_at(Vector3(0, 0, -1.05))
		Yard._marker(tm, HEADS[k], k, r)
		tm.pop()
		out.append(tm)
	for k in SLABS + 2:
		var tm := TownMesh.new()
		var r := J.dice(5300 + k)
		if k < SLABS:
			Yard._mound(tm, r, 1.0, k + 3)
		tm.push(Transform3D(Basis(Vector3.BACK, r.randfn(0, 0.07)) * Basis(Vector3.RIGHT, r.randf_range(-0.13, 0.02)), Vector3(0, -0.12, -1.05 if k < SLABS else 0.0)))
		var tall: float = [1.25, 0.95, 1.55, 0.8, 1.1, 1.4, 1.0, 0.72, 0.6][k]
		var wide: float = [0.72, 0.8, 0.62, 0.7, 0.5, 0.78, 0.66, 0.46, 0.42][k]
		var front := Old.slab(tm, tall, wide, 0.17, k % 3, 5300 + k)
		Old.cut(tm, front, Old.sign_of((k * 3 + 1) % 11, Vector2(0, tall - 0.3), 0.26), 0.02)
		for q in (3 if k < SLABS else 1):
			Old.cut(tm, front, Old.writing(r, -wide * 0.34, wide * 0.34, tall - 0.58 - q * 0.13, 0.08), 0.013)
		tm.pop()
		out.append(tm)
	return out


## Turf over a grave, to be worn with the ground's own material.
static func turf() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 8:
		for i in 14:
			for q: Vector2 in [Vector2(i, j), Vector2(i + 1, j + 1), Vector2(i + 1, j), Vector2(i, j), Vector2(i, j + 1), Vector2(i + 1, j + 1)]:
				var a := TAU * q.x / 14.0
				var p := Vector2(cos(a), sin(a)) * q.y / 8.0
				st.set_smooth_group(0)
				st.add_vertex(Vector3(p.x * 0.6, Yard._turf(1, p) * 0.9, p.y * 1.1))
	st.index()
	st.generate_normals()
	return st.commit()


## The great tombs of a graveyard: [turn round the yew, which terrace, kind, yaw off].
const TOMBS := [[0.75, 0, 1], [2.55, 1, 2], [4.0, 0, 0], [5.35, 1, 1], [0.1, 2, 0], [3.35, 2, 1], [1.75, 2, 2]]


static func tomb_at(c: Vector2, t: Array, turn: float) -> Vector2:
	return c + Vector2.from_angle(float(t[0]) + turn) * ((ReachShape.TERRACES[t[1]] as float) + 3.6)


## Graves on their terraces, every head toward the yew in the middle: [design, transform].
static func rows(c: Vector2, turn: float, seed_value: int, h: Callable) -> Array:
	var r := J.dice(seed_value)
	var out: Array = []
	for ring in 7:
		var rad: float = [6.4, 11.0, 13.9, 17.8, 20.7, 24.6, 27.5][ring]
		var a := r.randf() * 0.4
		while a < TAU:
			var p := Vector2.from_angle(a) * (rad + r.randfn(0, 0.16))
			var here := a
			a += r.randf_range(2.0, 2.9) / rad
			if r.randf() < 0.17 or _on_way(p):
				continue
			var at := c + p
			if TOMBS.any(func(t: Array) -> bool: return tomb_at(c, t, turn).distance_to(at) < 3.5):
				continue
			var which: int = HEADS.size() + r.randi() % SLABS if r.randf() < 0.72 else r.randi() % HEADS.size()
			var up := Vector3(float(h.call(at.x - 1, at.y)) - float(h.call(at.x + 1, at.y)), 4.0, float(h.call(at.x, at.y - 1)) - float(h.call(at.x, at.y + 1))).normalized()
			var b := Basis(up.cross(Vector3.BACK).normalized(), up, Vector3.BACK).orthonormalized()
			var size := r.randf_range(0.72, 1.3)
			var gone := r.randf() < 0.28      # the ground has given under it
			var lean := Basis(Vector3.RIGHT, deg_to_rad(r.randfn(0, 11.0 if gone else 2.5))) * Basis(Vector3.BACK, deg_to_rad(r.randfn(0, 8.0 if gone else 2.5)))
			var flat := Transform3D(b * Basis(Vector3.UP, PI * 0.5 - here + r.randfn(0, 0.08)).scaled(Vector3.ONE * size), Kit.on(h, at.x, at.y, -0.02))
			var foot := Vector3(0, 0, -1.05)      # (it leans where it stands, at the head of its turf; the turf stays down)
			out.append([which, flat * Transform3D(lean, foot - lean * foot - Vector3(0, r.randf_range(0.05, 0.3) if gone else 0.0, 0)), flat])
	return out


static func _on_way(p: Vector2) -> bool:      # (a way through the middle)
	return absf(p.x - 0.25 * p.y) < 1.7


## The kerbs that hold the terraces, steps where the way goes up, and the tombs of those who could pay for stone.
static func _terraces(tm: TownMesh, h: Callable, c: Vector2, turn: float, seed_value: int) -> void:
	var r := J.dice(seed_value)
	for q: float in ReachShape.TERRACES:
		var a := 0.0
		while a < TAU:
			var long := r.randf_range(0.9, 1.7)
			var mid := a + long * 0.5 / q
			a += long / q
			var p := Vector2.from_angle(mid) * (q + r.randfn(0, 0.05))
			if r.randf() < 0.07:      # the turf has come down over it here
				continue
			var top := float(h.call(c.x + p.x * (1.0 - 1.4 / q), c.y + p.y * (1.0 - 1.4 / q)))
			if _on_way(p):
				for k in 2:
					var o := p * (1.0 + (0.75 * k - 0.1) / q)
					Stones.block(tm, Vector3(c.x + o.x, top - 0.12 - 0.27 * k, c.y + o.y), Vector3(1.7, 0.3, 0.8), "ancient_cut", Vector3(0, 90.0 - rad_to_deg(mid), 0), 4, 0.06)
				continue
			var high := r.randf_range(0.62, 0.86)
			Stones.block(tm, Vector3(c.x + p.x, top + 0.10 - high * 0.5 + r.randfn(0, 0.03), c.y + p.y), Vector3(long * 1.02, high, r.randf_range(0.42, 0.62)), ["ancient_cut", "stone_cut", "ancient_cut", "stone_dark_cut"][r.randi() % 4], Vector3(r.randfn(-4, 3), 90.0 - rad_to_deg(mid) + r.randfn(0, 3), r.randfn(0, 2)), 4, 0.12)
	for k in TOMBS.size():
		var t: Array = TOMBS[k]
		var at := tomb_at(c, t, turn)
		var dir := at - c
		tm.push(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)), Kit.on(h, at.x, at.y, -0.05)))
		_tomb(tm, int(t[2]), seed_value + 20 + k)
		tm.pop()


## One of the great ones, looking along +z. 0: a table tomb with a tall stone at its head, 1: a standing stone on steps, 2: a stone house with its door ajar.
static func _tomb(tm: TownMesh, kind: int, seed_value: int) -> void:
	var r := J.dice(seed_value)
	match kind:
		0:
			Stones.block(tm, Vector3(0, 0.12, 0.2), Vector3(2.5, 0.42, 3.9), "stone_dark_cut", Vector3.ZERO, 4, 0.06)
			for s: float in [-1.0, 1.0]:
				for q in 3:
					Stones.block(tm, Vector3(s * 0.62, 0.78, -0.85 + q * 1.08), Vector3(0.36, 0.95, 1.05), "ancient_cut", Vector3(0, r.randfn(0, 1.5), 0), 4, 0.06)
			Stones.block(tm, Vector3(0, 0.78, 1.72), Vector3(1.3, 0.92, 0.3), "ancient_cut", Vector3.ZERO, 4, 0.06)
			Stones.block(tm, Vector3(0.05, 1.42, 0.26), Vector3(2.0, 0.34, 3.5), "ancient_cut", Vector3(0, r.randfn(0, 4), 1.5), 6, 0.05)
			tm.push_at(Vector3(0, 0.1, -1.95))
			Old.menhir(tm, 3.7, seed_value, seed_value % 11, false)
			tm.pop()
			tm.add_shape(TownMesh.box_shape(Vector3(2.0, 1.6, 3.6)), Transform3D(Basis(), Vector3(0, 0.8, 0.2)), "stone")
			tm.add_shape(TownMesh.box_shape(Vector3(1.5, 3.6, 0.8)), Transform3D(Basis(), Vector3(0, 1.8, -1.95)), "stone")
			W.candle(tm, Vector3(-0.5, 1.6, 1.4), 0.2, false)
		1:
			for q in 3:
				var w := 3.3 - q * 0.75
				Stones.block(tm, Vector3(0, 0.14 + q * 0.36, 0), Vector3(w, 0.38, w), "ancient_cut" if q % 2 else "stone_dark_cut", Vector3(0, r.randfn(0, 2), 0), 6, 0.05)
			tm.push(Transform3D(Basis(Vector3.BACK, r.randfn(0, 0.04)), Vector3(0, 0.95, 0)))
			Old.menhir(tm, 4.9, seed_value, seed_value % 11, false)
			tm.pop()
			tm.add_shape(TownMesh.box_shape(Vector3(2.6, 1.0, 2.6)), Transform3D(Basis(), Vector3(0, 0.45, 0)), "stone")
			tm.add_shape(TownMesh.box_shape(Vector3(1.6, 5.0, 0.8)), Transform3D(Basis(), Vector3(0, 3.0, 0)), "stone")
			for s: float in [-1.0, 1.0]:
				W.candle(tm, Vector3(s * 1.1, 0.52, 1.25), 0.22, false)
		2:
			for row in 5:
				for s: float in [-1.0, 1.0]:
					for q in 3:
						Stones.block(tm, Vector3(s * (1.45 + r.randfn(0, 0.02)), 0.25 + row * 0.52, -1.15 + q * 1.08 + 0.2 * (row % 2)), Vector3(0.55, 0.54, 1.12), "ancient_cut" if (row + q) % 3 else "stone_dark_cut", Vector3(0, r.randfn(0, 2), 0), 4, 0.09)
					Stones.block(tm, Vector3(s * 0.98, 0.25 + row * 0.52, 1.36), Vector3(0.62, 0.54, 0.5), "ancient_cut", Vector3(0, r.randfn(0, 3), 0), 4, 0.09)
				Stones.block(tm, Vector3(0, 0.25 + row * 0.52, -1.5), Vector3(2.7, 0.54, 0.4), "ancient_cut", Vector3.ZERO, 4, 0.08)
			tm.box(Vector3(0, 1.2, 0.72), Vector3(1.6, 2.6, 0.1), "ancient_dark", Vector3.ZERO, false)
			tm.box(Vector3(0.25, 1.15, 0.80), Vector3(0.16, 2.1, 0.06), "window", Vector3.ZERO, false)
			tm.push(Transform3D(Basis(Vector3.UP, 0.32), Vector3(-0.2, 0.0, 1.08)))
			Old.cut(tm, Old.slab(tm, 2.35, 1.0, 0.18, 0, seed_value), Old.sign_of(seed_value % 11, Vector2(0, 1.55), 0.5), 0.03)
			tm.pop()
			Stones.block(tm, Vector3(0, 2.86, 1.34), Vector3(3.6, 0.5, 0.75), "ancient_cut", Vector3(0, 0, 0.8), 6, 0.06)
			for s: float in [-1.0, 1.0]:      # roof slabs, one course over the other
				for q in 3:
					Stones.block(tm, Vector3(s * (1.55 - q * 0.52), 3.12 + q * 0.42, -0.05), Vector3(0.95, 0.26, 3.6 - q * 0.05), "stone_dark_cut" if q == 1 else "ancient_cut", Vector3(r.randfn(0, 1), 0, -s * 39.0), 6, 0.07)
			tm.quad(Vector3(-1.5, 3.05, 1.45), Vector3(1.5, 3.05, 1.45), Vector3(0.1, 4.2, 1.45), Vector3(-0.1, 4.2, 1.45), "ancient_cut")
			tm.quad(Vector3(1.5, 3.05, -1.5), Vector3(-1.5, 3.05, -1.5), Vector3(-0.1, 4.2, -1.5), Vector3(0.1, 4.2, -1.5), "ancient_cut")
			Stones.block(tm, Vector3(0, 4.28, -0.05), Vector3(0.5, 0.42, 3.7), "ancient_cut", Vector3.ZERO, 6, 0.1)
			tm.add_shape(TownMesh.box_shape(Vector3(3.5, 3.2, 3.3)), Transform3D(Basis(), Vector3(0, 1.6, 0)), "stone")


# ---------------------------------------------------------------- the lychgate

static func draw_lychgate(tm: TownMesh, h: Callable) -> void:
	var c := ReachPlaces.at("lychgate")
	var turn := -rad_to_deg(atan2(ReachShape.road(c.x + 3.0) - ReachShape.road(c.x - 3.0), 6.0)) + 90.0
	tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3.ONE * 1.72), Kit.on(h, c.x, c.y)))
	var flat := func(_x: float, _z: float) -> float: return 0.0
	tm.push_at(Vector3(-Yard.GATE, 0, -Yard.HALF.y))
	tm.weather()
	Yard._lychgate(tm, flat, J.dice(4700))
	tm.weather(false)
	tm.pop()
	var r := J.dice(4701)
	for sx: float in [-1.0, 1.0]:      # its footings are of the wall's own stone, moss in the joints
		for row in 3:
			for face in 2:
				var z := -1.08
				while z < 1.05:
					var w := r.randf_range(0.2, 0.46)
					Stones.block(tm, Vector3(sx * 1.2 + (face - 0.5) * 0.40 + r.randfn(0, 0.012), -0.02 + row * 0.235, z + w * 0.5), Vector3(0.17, 0.235 * r.randf_range(0.85, 1.1), w * 1.02), ["ancient_cut", "stone_dark_cut", "ancient_cut", "boulder"][r.randi() % 4] if row else "stone_dark_cut",
						Vector3(r.randfn(0, 4), r.randfn(0, 4), r.randfn(0, 4)), 4, 0.17)
					z += w
			for s: float in [-1.0, 1.0]:
				Stones.block(tm, Vector3(sx * 1.2, -0.02 + row * 0.235, s * 1.08), Vector3(0.5, 0.23, 0.2), "ancient_cut" if (row + int(s)) % 2 else "stone_dark_cut", Vector3(r.randfn(0, 4), r.randfn(0, 5), r.randfn(0, 4)), 4, 0.17)
		for k in 5:
			tm.herb(["meadow", "spikes", "ivy"][k % 3], Vector3(sx * (1.2 + r.randf_range(0.28, 0.5)), 0.0, r.randf_range(-1.1, 1.1)), r.randf_range(0.3, 0.55), r.randf() * TAU, Color(0.82, 0.8, 0.7))
	tm.pop()
	# a wall runs off from it to both sides, and gives out
	for s: float in [-1.0, 1.0]:
		var dir := Vector2(sin(deg_to_rad(turn)), cos(deg_to_rad(turn))).orthogonal() * s
		_wall(tm, h, c + dir * 3.0, c + dir * 17.0, 4710 + int(s))


## Dry wall, five courses at the gate, one stone at the end: field stone of every size, slipped and sagging.
static func _wall(tm: TownMesh, h: Callable, a: Vector2, b: Vector2, seed_value: int, tall := 5) -> void:
	var r := J.dice(seed_value)
	var long := a.distance_to(b)
	var turn := -rad_to_deg((b - a).angle())
	for row in tall:
		var x := -0.12 * (row % 2)
		var last := long * (1.0 - float(row) / tall * 0.75) * r.randf_range(0.92, 1.0)
		while x < last:
			var w := r.randf_range(0.24, 0.5) if r.randf() < 0.5 else r.randf_range(0.5, 1.0)
			var loose := smoothstep(last - 2.5, last, x)
			var p := a.lerp(b, clampf((x + w * 0.5) / long, 0.0, 1.0))
			if r.randf() > loose * 0.5:
				Stones.block(tm, Kit.on(h, p.x, p.y, row * 0.255 + 0.05 + r.randfn(0, 0.018)), Vector3(w * 1.04, 0.31 * r.randf_range(0.85, 1.2), 0.62 - row * 0.04 + r.randf_range(-0.06, 0.08)),
					["ancient_cut", "ancient_cut", "stone_dark_cut", "stone_cut"][r.randi() % 4], Vector3(r.randfn(0, 4 + 5 * loose), turn + r.randfn(0, 5), r.randfn(0, 4 + 6 * loose)), 4, 0.17)
			x += w
	for k in int(long * 0.9):      # what has come down from it
		var s := r.randf_range(0.18, 0.5)
		var p := a.lerp(b, r.randf_range(0.2, 1.1)) + (b - a).normalized().orthogonal() * (absf(r.randfn(0.35, 0.35)) + 0.3) * (1.0 if r.randf() < 0.5 else -1.0)
		Stones.block(tm, Kit.on(h, p.x, p.y, s * 0.06), Vector3(s, s * 0.55, s * 0.8), "boulder", Vector3(r.randfn(0, 14), r.randf() * 180.0, r.randfn(0, 14)), 4, 0.2)
	for k in int(long / 1.5):
		var p := a.lerp(b, (k + 0.5) / (long / 1.5))
		tm.push_at(Kit.on(h, p.x, p.y), turn)
		tm.add_shape(TownMesh.box_shape(Vector3(1.6, tall * 0.56 * (1.0 - 0.6 * k / (long / 1.5)), 0.5)), Transform3D(), "stone")
		tm.pop()
		tm.herb(["ivy", "bells", "trail", "spikes"][r.randi() % 4], Kit.on(h, p.x, p.y + 0.4, -0.03), r.randf_range(0.8, 1.3), r.randf() * TAU, Color(0.8, 0.78, 0.9))


static func finish_lychgate(root: Node3D, reach: Reach) -> void:
	var c := ReachPlaces.at("lychgate")
	var at := Vector3(c.x + 7.5, ReachShape.ground(c.x + 7.5, c.y + 4.6), c.y + 4.6)
	Carving.place(Carving.post(root, at, 72.0, "The Long Rest", 0.0, true), "The Long Rest", Vector3(c.x, at.y, c.y))
	TownFx.light(root, Vector3(c.x, ReachShape.ground(c.x, c.y) + 3.2, c.y), Color(1, 0.68, 0.36), 1.4, 12.0)


# ---------------------------------------------------------------- the keeper's lodge

## A house half sunk in the hill, turf on its roof, its long side open to the south: bench, stones waiting for names, spades.
static func draw_lodge(tm: TownMesh, h: Callable) -> void:
	tm.weather()
	hut(tm, h, ReachPlaces.at("lodge"), 14.0)
	Towers._in(tm, h, ReachPlaces.at("lodge"), 14.0)
	var r := J.dice(4781)
	# what he works at: a stone on two logs, half its letters cut, chips all round it, and those that split
	for x: float in [-0.5, 0.4]:
		Kit.limb(tm, [Vector3(x, 0.12, 0.05), Vector3(x + 0.02, 0.14, 0.5), Vector3(x, 0.12, 0.95)], 0.14, 0.13, "timber_old", 4782 + int(x * 4), 9, 0.08, 0.2)
	tm.push(Transform3D(Basis(Vector3.UP, 0.12) * Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, PI * 0.5), Vector3(0.6, 0.34, 0.5)))
	Old.cut(tm, Old.slab(tm, 1.15, 0.6, 0.16, 1, 4783), Old.writing(r, -0.22, 0.2, 0.85, 0.1), 0.014)
	tm.pop()
	W.hammer(tm, Vector3(-0.25, 0.45, 0.42), 40.0)
	for k in 42:
		var s := r.randf_range(0.03, 0.10)
		Stones.block(tm, Vector3(r.randfn(0.0, 0.8), s * 0.2, 0.9 + r.randfn(0, 0.55)), Vector3(s * 1.4, s * 0.6, s), "ancient_cut", Vector3(r.randfn(0, 10), r.randf() * 180.0, r.randfn(0, 10)), 2, 0.2)
	for k in 5:
		var s := r.randf_range(0.3, 0.6)
		Stones.block(tm, Vector3(3.0 + r.randfn(0, 0.3) - 0.5 * (k % 2), s * 0.3 + 0.2 * (k / 3), -0.6 + 0.35 * k), Vector3(s, s * 0.6, s * 0.7), "ancient_cut", Vector3(r.randfn(0, 8), r.randf() * 180.0, r.randfn(0, 8)), 4, 0.16)
	F.crate(tm, Vector3(-2.95, 0, -0.35), 0.55, 30.0)
	W.rope_coil(tm, Vector3(-2.2, 0.03, 0.9), 0.3, 6)
	for k in 30:      # a worn sill: flat stones trodden in, grit, and the turf broken off along it
		var on := Vector3(r.randf_range(-3.6, 3.6), 0.0, 2.35 + r.randfn(0, 0.45))
		var s := r.randf_range(0.5, 0.95) if k < 7 else r.randf_range(0.08, 0.26)
		Stones.block(tm, on + Vector3(0, -0.03 if k < 7 else s * 0.1, 0), Vector3(s, 0.14 if k < 7 else s * 0.55, s * 0.75), "ancient_cut" if k % 3 else "stone_dark_cut", Vector3(r.randfn(0, 4), r.randf() * 180.0, r.randfn(0, 4)), 5, 0.22)
	Things.logs(tm, Vector3(4.55, 0.0, 1.3), 84.0, 5, 4, 0.13, 1.5, 4784)      # his wood for the winter, against the end wall
	for e: Array in [["bush", 4.7, 3.0, 2.1], ["bush", 5.5, 3.9, 1.5], ["bush", 3.6, 4.6, 1.2], ["plume", 4.1, 3.8, 1.7], ["tussock", 2.6, 4.9, 1.7], ["plume", 1.1, 5.1, 1.5], ["tussock", -0.9, 4.8, 1.6], ["dock", 5.2, 2.2, 1.5], ["nettle", 4.5, 0.2, 1.4], ["nettle", 4.9, -0.8, 1.5], ["tussock", -2.9, 5.1, 1.5]]:
		tm.herb(e[0], Vector3(e[1], -0.05, e[2]), e[3], r.randf() * TAU, Color(0.72, 0.66, 0.44))
	for k in 40:      # turf hangs over the eave in rags
		tm.herb(["tussock", "meadow", "trail"][k % 3], Vector3(r.randf_range(-4.2, 4.2), 2.33, 2.42 + r.randfn(0, 0.06)), r.randf_range(0.35, 0.8), r.randf() * TAU, Color(0.74, 0.7, 0.46))
	for k in 26:      # grass has come in under the eaves
		var a := r.randf_range(-4.2, 4.2)
		tm.herb(["meadow", "spikes", "meadow", "daisy"][k % 4], Vector3(a, 0, 2.2 + absf(r.randfn(0, 0.5))), r.randf_range(0.6, 1.1), r.randf() * TAU, Color(0.93, 0.92, 0.86))
	tm.pop()
	tm.weather(false)


## A keeper's hut of field stone with turf and flowers on its roof, open to the side one comes from.
static func hut(tm: TownMesh, h: Callable, c: Vector2, facing: float, graves := true) -> void:
	Towers._in(tm, h, c, facing)
	var r := J.dice(4720)
	for wall: Array in [[Vector2(-3.6, -2.2), Vector2(3.6, -2.2)], [Vector2(-3.6, -2.2), Vector2(-3.6, 2.0)], [Vector2(3.6, -2.2), Vector2(3.6, 2.0)]]:
		var a: Vector2 = wall[0]
		var b: Vector2 = wall[1]
		var long := a.distance_to(b)
		var turn := -rad_to_deg((b - a).angle())
		var y := -0.9
		var out := (b - a).normalized().orthogonal()
		while y < 2.42:      # from under the turf, for where the ground falls away; no course like the next
			var high := r.randf_range(0.17, 0.32)
			var x := -0.28 + r.randf_range(0.0, 0.14)
			while x < long + 0.1:
				var w := r.randf_range(0.2, 0.42) if r.randf() < 0.5 else r.randf_range(0.42, 0.85)
				if x + w > long - 0.12:      # the corner stone ends at the corner
					w = long + 0.26 - x
				var p := a.lerp(b, (x + w * 0.5) / long) + out * r.randfn(0, 0.05)
				var key: String = ["ancient_cut", "ancient_cut", "ancient_cut", "ancient_cut", "stone_dark_cut"][r.randi() % 5] if graves else ("stone_cut" if r.randf() < 0.6 else "stone_warm_cut")
				if y < 0.25 and r.randf() < 0.35:      # damp at the foot
					key = "stone_dark_cut"
				Stones.block(tm, Vector3(p.x, y + high * 0.5, p.y), Vector3(w * 1.0, high * r.randf_range(0.93, 1.06), r.randf_range(0.54, 0.68)), key, Vector3(r.randfn(0, 2.5), turn + r.randfn(0, 3.0), r.randfn(0, 2.0)), 4, 0.15)
				x += w
			y += high
		tm.push_at(Vector3((a.x + b.x) * 0.5, 1.2, (a.y + b.y) * 0.5), turn)
		tm.add_shape(TownMesh.box_shape(Vector3(long, 2.5, 0.55)), Transform3D(), "stone")
		tm.box(Vector3(0, -0.4, 0), Vector3(long, 2.9, 0.38), "stone_smoked", Vector3.ZERO, false)      # so no light shows through its joints
		tm.pop()
	for s: float in [-1.0, 1.0]:      # the gables, up to the underside of the roof
		for row in range(8, 12):
			var y := row * 0.3 + 0.05
			var v := 0.0
			while v < 0.95 and 3.72 - (v + 0.02) * 1.42 - 0.22 * sin((v + 0.02) * PI) > y + 0.2:
				v += 0.02
			var z := maxf(-0.2 - v * 2.5, -2.45)
			var end := minf(-0.2 + v * 2.75, 2.1)
			while end - z > 0.2:
				var w := r.randf_range(0.45, 0.9)
				if z + w > end - 0.3:
					w = end - z
				Stones.block(tm, Vector3(s * 3.6, y, z + w * 0.5), Vector3(0.5, 0.31, w * 0.99), ("ancient_cut" if graves else "stone_cut") if r.randf() < 0.6 else ("stone_cut" if graves else "stone_warm_cut"), Vector3(r.randfn(0, 1.2), r.randfn(0, 2), 0), 3, 0.08)
				z += w
	J.beam(tm, Vector3(-3.9, 2.36, -2.2), Vector3(3.9, 2.38, -2.2), 0.3, 0.16, "timber_old", 73, {"arris": 0.03})
	for x: float in [-3.5, -1.2, 1.2, 3.5]:
		J.beam(tm, Vector3(x, -0.6, 1.9), Vector3(x + r.randfn(0, 0.05), 2.35, 1.9), 0.2, 0.2, "timber_old", 60 + int(x * 3), {"arris": 0.03})
	J.beam(tm, Vector3(-4.0, 2.42, 1.9), Vector3(4.0, 2.46, 1.9), 0.24, 0.22, "timber_old", 71, {"arris": 0.03})
	J.beam(tm, Vector3(-4.0, 3.5, -0.2), Vector3(4.0, 3.44, -0.2), 0.24, 0.24, "timber_old", 72, {"arris": 0.03})
	for s: float in [-1.0, 1.0]:      # the roof
		J.sheet(tm, 22, 10, "shingle_moss", Vector3(0, 1, s), Vector2(8.6, 2.8), func(u: float, v: float) -> Vector3:
			var x := (u - 0.5) * 8.8
			return Vector3(x, 3.72 - v * 1.42 - 0.22 * sin(v * PI) - 0.08 * cos(x * 0.8), -0.2 + s * v * ((2.75 if s > 0.0 else 2.5) + 0.13 * sin(x * 1.7 + s) + 0.09 * sin(x * 5.3))), true)
	for k in 34:
		var v := r.randf()
		tm.herb(["meadow", "daisy", "spikes"][k % 3], Vector3(r.randf_range(-4, 4), 3.66 - v * 1.45 - 0.2 * sin(v * PI), -0.2 + (1.0 if k % 2 else -1.0) * v * 2.4), r.randf_range(0.5, 0.9), r.randf() * TAU, Color(0.93, 0.92, 0.86))
	F.bench(tm, Vector3(-2.3, 0, -1.2), 0, 2.0)
	F.barrel(tm, Vector3(3.0, 0, 1.0))
	W.broom(tm, Vector3(3.15, 0, -1.6), 200, 9)
	W.bucket(tm, Vector3(-3.0, 0, 1.2))
	if graves:
		W.pitchfork(tm, Vector3(2.6, 0, -1.75), 10)
	else:      # a beacon-keeper's: oil and rope
		F.barrel(tm, Vector3(1.9, 0, -1.5))
		F.barrel(tm, Vector3(1.0, 0, -1.6))
		W.rope_coil(tm, Vector3(0.1, 0.02, -1.4), 0.36, 7)
	for k in 4 if graves else 0:      # stones with no names on them yet
		tm.push(Transform3D(Basis(Vector3.RIGHT, -0.22) * Basis(Vector3.UP, r.randfn(0, 0.1)), Vector3(0.4 + k * 0.55, -0.05, -1.5 + k * 0.05)))
		Old.slab(tm, 0.8 + 0.12 * (k % 3), 0.5, 0.13, k % 3, 4760 + k)
		tm.pop()
	F.lantern(tm, Vector3(-1.2, 1.95, 2.05), "lantern", 0.9)
	W.vase_flowers(tm, Vector3(-2.0, 0.5, -1.2), r)
	Kit.rubble(tm, h, c + Vector2(6.0, 1.0), 2.0, 9, 0.5, 4770)
	tm.pop()


static func finish_lodge(root: Node3D, reach: Reach) -> void:
	var c := ReachPlaces.at("lodge")
	TownFx.light(root, Vector3(c.x - 1.0, ReachShape.ground(c.x, c.y) + 1.9, c.y + 2.3), Color(1, 0.72, 0.42), 2.4, 9.0)


# ---------------------------------------------------------------- the old rows

static func draw_rows_a(tm: TownMesh, h: Callable) -> void:
	_yew(tm, h, ReachPlaces.at("rows_a"), 1.5, 20.0)
	_terraces(tm, h, ReachPlaces.at("rows_a"), 0.0, 6601)
static func draw_rows_b(tm: TownMesh, h: Callable) -> void:
	_yew(tm, h, ReachPlaces.at("rows_b"), 1.35, -50.0)
	_terraces(tm, h, ReachPlaces.at("rows_b"), 1.9, 6651)


static func _yew(tm: TownMesh, h: Callable, c: Vector2, size: float, turn: float) -> void:
	tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3.ONE * size), Kit.on(h, c.x, c.y)))
	tm.push_at(-Vector3(Yard.YEW.x, 0, Yard.YEW.y))
	Yard._yew(tm, func(_x: float, _z: float) -> float: return 0.0, J.dice(4800 + int(turn)))
	tm.pop()
	tm.pop()


static func finish_rows_a(root: Node3D, reach: Reach) -> void:
	reach.set_graves(root, rows(ReachPlaces.at("rows_a"), 0.0, 61, ReachShape.ground))
	_glow(root, ReachPlaces.at("rows_a"), 14.0)
static func finish_rows_b(root: Node3D, reach: Reach) -> void:
	reach.set_graves(root, rows(ReachPlaces.at("rows_b"), 1.9, 62, ReachShape.ground))
	_glow(root, ReachPlaces.at("rows_b"), 14.0)


static func _glow(root: Node3D, c: Vector2, radius: float) -> void:
	var at := Vector3(c.x, ReachShape.ground(c.x, c.y), c.y)
	root.add_child(TownFx.motes(at + Vector3(0, 1.4, 0), radius, Color(1.0, 0.82, 0.5), 36))
	TownFx.light(root, at + Vector3(0, 1.6, 0.8), Color(1, 0.7, 0.4), 1.2, 9.0)


# ---------------------------------------------------------------- Kindled's Row

## A stone for every time the player died and stood up again, in a widening ring round a flame that never goes out.
static func draw_kindled(tm: TownMesh, h: Callable) -> void:
	var c := ReachPlaces.at("kindled")
	var low := Towers._in(tm, h, c, 0.0)
	var r := J.dice(4830)
	tm.push(Transform3D(Basis.from_scale(Vector3.ONE * 1.4), Vector3(0, -0.1, 0)))
	for ring in 3:      # a stepped hearth
		var n := 12 - ring * 2
		for k in n:
			var a := TAU * (k + 0.5 * (ring % 2)) / n
			var rad := 2.1 - ring * 0.62
			Stones.block(tm, Vector3(cos(a) * rad, 0.08 + ring * 0.3, sin(a) * rad), Vector3(1.12 - ring * 0.05, 0.34, 0.66), "ancient_cut" if k % 4 else "stone_warm_cut", Vector3(0, 90.0 - rad_to_deg(a), 0), 4, 0.07)
	# a pillar cut from one stone, a ring of writing for every hundred years, and the fire on top for the whole row to see
	J.turned(tm, Vector3(0, 0.7, 0), [Vector2(0.0, 0.0), Vector2(0.86, 0.0), Vector2(0.84, 0.35), Vector2(0.62, 0.5), Vector2(0.56, 1.5), Vector2(0.63, 1.55), Vector2(0.63, 1.72), Vector2(0.54, 1.78), Vector2(0.49, 3.3), Vector2(0.57, 3.36), Vector2(0.57, 3.54), Vector2(0.47, 3.6), Vector2(0.44, 5.2), Vector2(0.74, 5.5), Vector2(0.74, 5.7), Vector2(0.0, 5.7)], 28, "ancient_cut")
	tm.add_shape(TownMesh.cyl_shape(0.65, 5.8), Transform3D(Basis(), Vector3(0, 3.6, 0)), "stone")
	for k in 3:
		tm.flame(Vector3(cos(k * 2.1) * 1.25, 0.95, sin(k * 2.1) * 1.25), 0.3, 0.5)
	const TOP := 5.6
	J.turned(tm, Vector3(0, 0.75 + TOP, 0), [Vector2(0.0, 0.0), Vector2(0.42, 0.02), Vector2(0.3, 0.2), Vector2(0.24, 0.5), Vector2(0.36, 0.72), Vector2(1.05, 0.98), Vector2(1.18, 1.1), Vector2(0.98, 1.04), Vector2(0.0, 0.86)], 26, "verdigris")
	tm.blob(Vector3(0, 1.72 + TOP, 0), Vector3(0.82, 0.16, 0.82), "fire", 16, 5)
	for k in 7:      # whole logs on it, black at their ends
		var a := k * 0.9
		Kit.limb(tm, [Vector3(cos(a) * 0.95, 1.72 + TOP, sin(a) * 0.95), Vector3(cos(a) * 0.4, 2.1 + TOP, sin(a) * 0.4), Vector3(-cos(a) * 0.1, 2.5 + TOP, -sin(a) * 0.1)], 0.11, 0.08, "coal", 4835 + k, 7, 0.1, 0.2)
	for k in 9:      # many tongues, one before the other: a single sheet was as thin as paper against the sky
		var a := k * 2.39996
		tm.flame(Vector3(cos(a) * 0.085 * k, 1.6 + TOP, sin(a) * 0.085 * k), 1.75 - 0.09 * k, 3.1 - 0.2 * k)
	tm.add_shape(TownMesh.cyl_shape(2.2, 1.1), Transform3D(Basis(), Vector3(0, 0.4, 0)), "stone")
	tm.pop()
	for k in 13:      # thirteen tall stones stand round it: the first Kindled
		var a := TAU * k / 13.0 + 0.36
		tm.push(Transform3D(Basis(Vector3.UP, -a - PI * 0.5), Vector3(cos(a) * 15.5, float(low.call(cos(a) * 15.5, sin(a) * 15.5)) - 0.2, sin(a) * 15.5)))
		if k == 2:      # one has gone over
			tm.push(Transform3D(Basis(Vector3.RIGHT, 1.38), Vector3(0, 0.25, 0.6)))
		Old.menhir(tm, r.randf_range(3.6, 5.0), 4840 + k, k % 9, k % 3 == 0)
		if k == 2:
			tm.pop()
		tm.pop()
	tm.pop()


static func finish_kindled(root: Node3D, reach: Reach) -> void:
	var c := ReachPlaces.at("kindled")
	var n := clampi(int(Chronicle.stat("deaths")) + 1, 1, 120)
	var list: Array = []
	var candles := TownMesh.new()
	for k in n:
		var ring := int((sqrt(1.0 + k / 5.0) - 1.0) * 2.0)
		var a := k * 2.39996
		var rad := minf(4.6 + ring * 1.7 + 0.5 * sin(k * 2.3), 13.6)
		var p := c + Vector2.from_angle(a) * rad
		var at := Vector3(p.x, ReachShape.ground(p.x, p.y) - 0.02, p.y)
		list.append([HEADS.size() + SLABS + k % 2, Transform3D(Basis(Vector3.UP, -a + PI * 0.5 + PI), at)])
		W.candle(candles, at + Vector3(cos(a), 0, sin(a)) * -0.4 + Vector3(0, 0.02, 0), 0.08 + 0.05 * (k % 3), false)
	reach.set_graves(root, list)
	candles.commit(root, "Candles", false)
	var from := Vector2(c.x + 12.0, c.y - 13.5)
	Carving.place(Carving.old_stone(root, Vector3(from.x, ReachShape.ground(from.x, from.y) - 0.16, from.y), 140.0, "kindled"), "Kindled's Row", Vector3(c.x, 0, c.y))
	TownFx.light(root, Vector3(c.x, ReachShape.ground(c.x, c.y) + 11.0, c.y), Color(1, 0.58, 0.26), 15.0, 42.0)


# ---------------------------------------------------------------- the climbers' cairns

static func draw_cairns(tm: TownMesh, h: Callable) -> void:
	var c := ReachPlaces.at("cairns")
	var r := J.dice(4860)
	var tops: Array = []
	for k in 46:      # the newest stand furthest out, by the path
		var a := k * 2.39996 + 0.4 + r.randfn(0, 0.12)
		var rad := 4.0 + sqrt(k / 46.0) * 34.0
		var p := c + Vector2(cos(a) * rad, sin(a) * rad * 0.7)
		if k >= 34:      # a dozen close together where the path comes up to the stone with the words
			p = c + Vector2(9.0, -24.0) + Vector2.from_angle(k * 2.39996) * (2.4 + 1.5 * sqrt(float(k - 33)))
			if absf(p.x - c.x - 9.0) < 1.6:
				continue
		if ReachShape.edge(p.x) - p.y < 5.5:
			continue
		var tall: float = [0.9, 1.5, 1.1, 2.3, 1.3, 0.8, 1.7][k % 7] * r.randf_range(0.8, 1.25) * (1.7 if k == 0 else 1.0)
		var y := -0.1
		var g := tall * 0.62
		var at := Kit.on(h, p.x, p.y)
		while g > 0.14:
			Stones.block(tm, at + Vector3(r.randfn(0, g * 0.05), y + g * 0.16, r.randfn(0, g * 0.05)), Vector3(g * 1.25, g * 0.42, g * 1.05), ["ancient_cut", "ancient_cut", "stone_dark_cut", "stone_warm_cut", "stone_cut"][r.randi() % 5], Vector3(r.randfn(0, 4), r.randf() * 180.0, r.randfn(0, 4)), 3, 0.16)
			y += g * 0.36
			g *= r.randf_range(0.82, 0.91)
		tm.add_shape(TownMesh.cyl_shape(tall * 0.42, y), Transform3D(Basis(), at + Vector3(0, y * 0.5, 0)), "stone")
		tops.append(at + Vector3(0, y, 0))
		match k % 5:      # what they climbed with
			0: W.pickaxe(tm, at + Vector3(tall * 0.62, 0.45, 0.1), r.randf() * 360.0, Vector3(0, 0, 14))
			1: W.rope_coil(tm, at + Vector3(0.1, 0.02, tall * 0.75), 0.2, 4)
			2: W.boots(tm, at + Vector3(-tall * 0.7, 0.02, 0.2), r.randf() * 360.0)
			3: tm.herb("daisy", at + Vector3(0.3, 0, tall * 0.6), 0.8, 0.0, Color(0.95, 0.94, 0.88))
	# masts of driftwood with strips of cloth, one for every rope that held
	for k in 5:
		var p := c + Vector2.from_angle(k * 1.257 + 0.5) * 15.0
		var foot := Kit.on(h, p.x, p.y, -0.3)
		var top := foot + Vector3(r.randfn(0, 0.3), 6.2 + r.randf(), r.randfn(0, 0.3))
		Kit.limb(tm, [foot, foot.lerp(top, 0.5) + Vector3(0.12, 0, 0.05), top], 0.13, 0.06, "timber_old", 4870 + k, 9, 0.15, 0.6)
		var peak: Vector3 = tops[0] + Vector3(0, 0.15, 0)
		var line := Kit.rope(tm, top - Vector3(0, 0.2, 0), peak, 1.6, 0.014, "rope", 14)
		for q in range(1, 13):
			_strip(tm, line[q], (peak - top).normalized(), ["cloth_rust", "cloth_oat", "cloth_slate", "cloth_moss", "cloth_wine"][(q + k) % 5], 0.42 + 0.2 * r.randf(), r)


## A strip of cloth on a line, blown out by the wind that comes up the cliff: torn off something, folded, twisted, its end in rags.
static func _strip(tm: TownMesh, at: Vector3, along: Vector3, dye: String, long: float, r: RandomNumberGenerator) -> void:
	var blow := Vector3(r.randf_range(0.0, 0.5), 0, -1.0).normalized()
	var phase := r.randf() * TAU
	var half := r.randf_range(0.035, 0.085)
	var curl := r.randf_range(-1.6, 1.6)
	var lift := r.randf_range(0.25, 0.75)
	var side := Vector3(along.x, 0, along.z).normalized()
	var tails := 1 + r.randi() % 2      # torn up the middle from its end, some of them
	for q in tails:
		var short := r.randf_range(0.7, 1.0)
		J.cloth(tm, 3, 9, dye, 0, Vector2(half * 2.0, long), func(u: float, v: float) -> Vector3:
			var part := (u if tails == 1 else (u + q) * 0.5) * 2.0 - 1.0
			var away := (float(q) - 0.5) * 0.10 * v * v if tails == 2 else 0.0
			var turn := curl * v + 0.5 * sin(v * 7.0 + phase)
			var wide := (side * cos(turn) + Vector3(0, 0.35, 0) * sin(turn) + blow.cross(Vector3.UP) * sin(turn) * 0.6) * half * (1.0 - 0.25 * v)
			var fall := v * long * short
			return at + wide * part + side * away - Vector3(0, fall * (1.0 - lift * 0.55 * v), 0) + blow * (fall * lift + 0.05 * sin(v * 9.0 + phase) + 0.02 * cos(u * 6.0)), "lrb")


static func finish_cairns(root: Node3D, reach: Reach) -> void:
	var c := ReachPlaces.at("cairns")
	var p := Vector2(c.x + 9.0, c.y - 30.0)
	Carving.place(Carving.old_stone(root, Vector3(p.x, ReachShape.ground(p.x, p.y) - 0.16, p.y), 160.0, "cairns"), "Climbers' Cairns", Vector3(c.x, 0, c.y))


# ---------------------------------------------------------------- the keeper of the rows

static func draw_vigil(tm: TownMesh, h: Callable) -> void:
	var c := ReachPlaces.at("vigil")
	var r := J.dice(4890)
	for k in 40:      # what people have left at its knees
		var a := r.randf_range(0.15, PI - 0.15)
		var rad := r.randf_range(9.6, 13.5)
		var at := Kit.on(h, c.x + cos(a) * rad, c.y + sin(a) * rad)
		match k % 4:
			0, 1: W.candle(tm, at + Vector3(0, 0.01, 0), r.randf_range(0.08, 0.24), false)
			2: tm.herb(["daisy", "bells", "flowers"][r.randi() % 3], at, r.randf_range(0.7, 1.1), r.randf() * TAU, Color(0.95, 0.9, 0.85))
			3: Stones.block(tm, at + Vector3(0, 0.06, 0), Vector3(0.4, 0.2, 0.32), "boulder", Vector3(0, r.randf() * 180.0, 0), 2, 0.15)
	for k in 130:      # a hundred small lights, thickest right before it
		var a := PI * 0.5 + r.randfn(0, 0.55)
		var rad := 9.4 + absf(r.randfn(0, 1.9))
		W.candle(tm, Kit.on(h, c.x + cos(a) * rad, c.y - 1.0 + sin(a) * rad, 0.01), r.randf_range(0.10, 0.34), false)
	for k in 9:      # those who came to kneel with it and stayed: cowled figures of the same stone, bowed, a light before each
		var a: float = PI * 0.5 + [-0.95, -0.62, -0.38, 0.42, 0.66, 0.98, -0.78, 0.30, 0.80][k]
		var rad: float = [13.0, 15.5, 12.6, 13.2, 16.0, 12.8, 18.5, 17.5, 19.0][k]
		var p := Vector2(c.x + cos(a) * rad, c.y - 1.0 + sin(a) * rad)
		tm.push(Transform3D(Basis(Vector3.UP, atan2(c.x - p.x, c.y - 3.0 - p.y)).scaled(Vector3.ONE * r.randf_range(1.25, 1.6)), Kit.on(h, p.x, p.y, -0.08)))
		tm.push(Transform3D(Basis(Vector3.RIGHT, [0.12, 0.34, 0.2, 0.05, 0.28, 0.16, 0.42, 0.1, 0.24][k]) * Basis(Vector3.BACK, r.randfn(0, 0.07)), Vector3(0, -0.12 * (k % 3), 0)))
		J.turned(tm, Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.66, 0.0), Vector2(0.64, 0.14), Vector2(0.52, 0.34), Vector2(0.45, 0.62), Vector2(0.43, 0.90), Vector2(0.36, 1.10), Vector2(0.20, 1.22), Vector2(0.0, 1.26)], 18, "ancient_statue")
		tm.blob(Vector3(0, 0.20, 0.42), Vector3(0.44, 0.24, 0.52), "ancient_statue", 14, 8)      # the knees under the robe
		tm.blob(Vector3(0, 0.80, 0.34), Vector3(0.36, 0.15, 0.26), "ancient_statue", 12, 7)      # sleeves, the hands in them
		if k in [3, 7]:      # the frost has had this one's head: it lies before him
			Stones.block(tm, Vector3(0, 1.2, 0.06), Vector3(0.36, 0.16, 0.34), "ancient_cut", Vector3(12, 20 * k, 6), 4, 0.22)
			tm.blob(Vector3(0.75, 0.16, 0.95), Vector3(0.25, 0.27, 0.30), "ancient_statue", 16, 10)
		else:
			var nod := Vector3(0.05 * sin(k * 2.0), -0.05 * (k % 3), 0.05 * (k % 3))
			tm.blob(Vector3(0, 1.32, 0.16) + nod, Vector3(0.25, 0.30, 0.31), "ancient_statue", 16, 10)      # the cowl, and the dark in it
			tm.blob(Vector3(0, 1.26, 0.33) + nod, Vector3(0.16, 0.19, 0.16), "ancient_dark", 12, 8)
		tm.pop()
		W.candle(tm, Vector3(0.3, 0.05, 1.15), 0.16, false)
		W.candle(tm, Vector3(-0.2, 0.05, 1.25), 0.10, false)
		tm.add_shape(TownMesh.cyl_shape(0.55, 1.5), Transform3D(Basis(), Vector3(0, 0.7, 0.1)), "stone")
		tm.pop()
	for k in 26:      # the way up to it, worn by knees
		var p := Vector2(c.x + r.randfn(0, 0.3) + (k % 2 - 0.5) * 1.5, c.y + 11.0 + k * 0.72)
		Stones.block(tm, Kit.on(h, p.x, p.y, -0.06), Vector3(r.randf_range(1.2, 1.7), 0.24, r.randf_range(0.9, 1.3)), "ancient_cut" if k % 4 else "stone_dark_cut", Vector3(r.randfn(0, 2), r.randfn(0, 9), r.randfn(0, 2)), 4, 0.1)
	for ring in 2:      # the floor it knelt on, sunk and broken
		var n := 22 + ring * 8
		for k in n:
			if r.randf() < 0.16 + 0.2 * ring:
				continue
			var a := TAU * (k + 0.5 * ring) / n + r.randfn(0, 0.02)
			var rad := 7.6 + ring * 1.9
			var p := Vector2(c.x + cos(a) * rad, c.y - 3.0 + sin(a) * rad)
			if a > 1.2 and a < 1.94 and ring == 1:
				continue
			Stones.block(tm, Kit.on(h, p.x, p.y, 0.24 - ring * 0.16), Vector3(2.0, 0.8 - ring * 0.2, 1.75), ["ancient_cut", "ancient_cut", "stone_dark_cut"][k % 3], Vector3(r.randfn(0, 5), 90.0 - rad_to_deg(a) + r.randfn(0, 4), r.randfn(0, 6)), 6, 0.12)
	for k in 9:
		var a := k * 2.39996
		Kit.rubble(tm, h, c + Vector2(cos(a) * 9.5, -3.0 + sin(a) * 9.5), 2.0, 9, 0.9, 4895 + k)
	for k in 7:
		var a := PI * (k + 0.5) / 7.0
		F.lantern(tm, Kit.on(h, c.x + cos(a) * 9.0, c.y + sin(a) * 9.0, 0.35), "lantern", 1.0)
		Stones.block(tm, Kit.on(h, c.x + cos(a) * 9.0, c.y + sin(a) * 9.0, 0.02), Vector3(0.5, 0.3, 0.5), "ancient_cut", Vector3(0, k * 31.0, 0), 4, 0.08)


static func finish_vigil(root: Node3D, reach: Reach) -> void:
	var c := ReachPlaces.at("vigil")
	const SIZE := 5.2
	var at := Vector3(c.x, ReachShape.ground(c.x, c.y) - 4.1, c.y - 3.0)      # to the knees in the ground
	var mat: ShaderMaterial = preload("res://scripts/beyond/beyond_monuments.gd").stone_material().duplicate()
	for q: Array in [["form", 1.0], ["base", Color(0.68, 0.65, 0.58)], ["band", Color(0.47, 0.455, 0.42)], ["deep", Color(0.10, 0.10, 0.11)], ["dust", Color(0.33, 0.38, 0.19)], ["dust_amount", 0.75], ["lichen", 0.45], ["cracked", 0.6]]:
		mat.set_shader_parameter(q[0], q[1])      # the grey of the graves, not the desert's; moss where it is level
	for e: Array in [["far_keeper0", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * SIZE), at)], ["far_keeper_arms0", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * SIZE), at)],
			["far_keeper_head0", Transform3D(Basis(Vector3.UP, PI) * Basis.from_euler(Vector3(-0.22, 0.1, 0.05)).scaled(Vector3.ONE * SIZE), at + Vector3(0, 3.05, 1.0) * SIZE)]]:
		var mi := MeshInstance3D.new()
		mi.name = "Keeper"
		mi.mesh = load("res://models/beyond/%s.res" % e[0])
		mi.material_override = mat
		mi.transform = e[1]
		root.add_child(mi, true)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(11, 16, 15)
	cs.shape = box
	cs.position = at + Vector3(0, 11.5, -1)
	body.add_child(cs)
	root.add_child(body)
	TownFx.light(root, at + Vector3(0, 5.2, 12.0), Color(1, 0.62, 0.32), 6.0, 17.0)
	for e: Array in [[Vector3(-13, 11, 17), Color(1.0, 0.84, 0.62), 17.0], [Vector3(12, 15, 14), Color(0.70, 0.80, 1.0), 2.6]]:      # what the open sky and the pale road throw back at it: the sun is always behind it
		var o := OmniLight3D.new()
		o.position = at + e[0]
		o.light_color = e[1]
		o.light_energy = e[2]
		o.omni_range = 30.0
		o.light_specular = 0.2
		o.distance_fade_enabled = true
		o.distance_fade_begin = 180.0
		root.add_child(o)
	Carving.place(root, "The Kneeling Keeper", at)


# ---------------------------------------------------------------- the five crowns

static func _barrow(tm: TownMesh, h: Callable, k: int) -> void:
	var name := "barrow_%d" % k
	var c := ReachPlaces.at(name)
	var south := 1.0 if float(ReachPlaces.SPOTS[name][1]) < 0.0 else -1.0      # its door looks at the Long Walk
	var r := J.dice(4910 + k)
	for q in 30:      # the kerb
		var a := TAU * q / 30.0
		var p := c + Vector2.from_angle(a) * 14.6
		if absf(angle_difference(a, PI * 0.5 * south)) < 0.40:
			continue
		if r.randf() < 0.1:      # rolled away, or taken for a doorstep
			continue
		var g := r.randf_range(0.5, 1.3) * (1.6 if r.randf() < 0.15 else 1.0)
		Stones.block(tm, Kit.on(h, p.x, p.y, g * 0.2), Vector3(r.randf_range(1.3, 2.3), g, r.randf_range(0.6, 1.0)), "ancient_cut" if q % 5 else "stone_dark_cut", Vector3(r.randfn(0, 8), 90.0 - rad_to_deg(a) + r.randfn(0, 9), r.randfn(0, 6)), 5, 0.17)
	for q in 72:      # its crown has slumped: stones of the cairn inside show through, scrub has taken hold
		var a := r.randf() * TAU
		var p := c + Vector2.from_angle(a) * 13.0 * sqrt(r.randf())
		if absf(p.x - c.x) < 3.4 and (p.y - c.y) * south > 7.0:
			continue
		for n in r.randi_range(1, 4):
			var on := p + Vector2(r.randfn(0, 0.9), r.randfn(0, 0.9))
			var g := r.randf_range(0.22, 0.42) if n == 0 else r.randf_range(0.12, 0.3)      # low ones: an evening sun drew long wedges behind the tall
			Stones.block(tm, Kit.on(h, on.x, on.y, g * 0.08), Vector3(g * 1.3, g * 0.65, g), "boulder", Vector3(r.randfn(0, 14), r.randf() * 180.0, r.randfn(0, 14)), 5, 0.2)
		for n in r.randi_range(5, 13):
			var on := p + Vector2(r.randfn(0, 1.1), r.randfn(0, 1.1))
			var kind: String = ["bush", "tussock", "dock", "tussock", "spikes", "plume"][r.randi() % 6]
			tm.herb(kind, Kit.on(h, on.x, on.y, -0.02), r.randf_range(0.8, 2.1) * (0.42 if kind == "bush" else 1.0), r.randf() * TAU, Color(0.72, 0.64, 0.42))
	for q in 320:      # and rough growth all over it, in patches: from afar, where the blades of grass end, its side was bare as a dune
		var p := c + Vector2.from_angle(r.randf() * TAU) * 14.0 * sqrt(r.randf())
		if absf(p.x - c.x) < 3.4 and (p.y - c.y) * south > 7.0 or sin(p.x * 0.8 + k) + sin(p.y * 1.1 + p.x * 0.3) < -0.9:
			continue
		var scrub := q % 2 == 0
		tm.herb("bush" if scrub else ["tussock", "plume", "dock"][q % 3], Kit.on(h, p.x, p.y, 0.05 if scrub else -0.03), r.randf_range(0.8, 1.5), r.randf() * TAU, Color(0.70, 0.60, 0.34).lerp(Color(0.5, 0.54, 0.32), r.randf()))
	# the way in: two leaning uprights, a lintel longer than a cart, three steps up into the dark, and a door that is not quite shut
	var foot := c + Vector2(0, 18.6 * south)
	tm.push(Transform3D(Basis(Vector3.UP, 0.0 if south > 0.0 else PI).scaled_local(Vector3.ONE * 2.1), Vector3(foot.x, float(h.call(foot.x, foot.y)) - 0.15, foot.y)))
	for s: float in [-1.0, 1.0]:
		tm.push(Transform3D(Basis(Vector3.BACK, s * 0.07), Vector3(s * 1.45, 0, 0)))
		Old.menhir(tm, 3.0, 4920 + k * 4 + int(s), (k * 2 + 1) % 11, false)
		tm.pop()
		for q in 6:      # stone wings hold the turf back
			Stones.block(tm, Vector3(s * (2.5 + q * 0.75), 0.75 - q * 0.1, -0.4 + q * 0.2), Vector3(r.randf_range(0.8, 1.05), (2.3 - q * 0.32) * r.randf_range(0.78, 1.08), 0.75), "ancient_cut" if r.randf() < 0.7 else "boulder", Vector3(r.randfn(0, 4), s * -14.0 + r.randfn(0, 5), r.randfn(0, 5)), 6, 0.16)
		tm.add_shape(TownMesh.box_shape(Vector3(5.6, 2.4, 1.0)), Transform3D(Basis(Vector3.UP, s * -0.26), Vector3(s * 4.0, 0.6, 0.1)), "stone")
	Stones.block(tm, Vector3(0, 3.05, 0.0), Vector3(4.6, 0.85, 1.25), "ancient_cut", Vector3(r.randfn(0, 1), r.randfn(0, 2), r.randfn(0, 2.5)), 8, 0.06)
	for s: float in [-1.0, 1.0]:      # the passage: a great slab a side, a course on it, its roof under the turf
		for q in 3:
			Stones.block(tm, Vector3(s * (1.32 - 0.05 * q), 1.25, -0.75 - q * 0.62), Vector3(0.5, 2.9, 0.68), "stone_dark_cut" if q % 2 else "ancient_cut", Vector3(0, r.randfn(0, 2), s * 2.0), 6, 0.08)
	for q in 3:
		Stones.block(tm, Vector3(0, 2.92 - q * 0.05, -0.85 - q * 0.65), Vector3(3.9, 0.6, 0.72), "ancient_cut", Vector3(0, r.randfn(0, 2), 0), 6, 0.08)
		Stones.block(tm, Vector3(0, 0.08 + q * 0.32, -0.35 - q * 0.52), Vector3(2.5, 0.34 + 0.1 * q, 0.62), "ancient_cut", Vector3(0, r.randfn(0, 1.5), 0), 6, 0.06)
	Stones.block(tm, Vector3(0, 0.75, -1.95), Vector3(2.5, 0.6, 0.7), "stone_dark_cut", Vector3.ZERO, 4, 0.06)
	tm.box(Vector3(0, 1.7, -2.42), Vector3(2.4, 2.4, 0.08), "ancient_dark", Vector3.ZERO, false)
	tm.box(Vector3(0.06, 1.85, -2.33), Vector3(0.26, 1.75, 0.06), "window", Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:      # its two leaves, a hand's breadth of light between them
		tm.push(Transform3D(Basis(Vector3.UP, s * -0.30), Vector3(s * 0.62 + 0.06, 0.98, -2.12)))
		Old.slab(tm, 1.9, 0.98, 0.16, 0, 4930 + k * 2 + int(s), "ancient_dark")      # (its sign is on the stone outside: in here it was a few stray dots)
		tm.pop()
		W.candle(tm, Vector3(s * 0.85, 1.05, -1.85), 0.24, false)
	# the stone that shut it leans where they left it
	tm.push(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.24), Vector3(3.35, -0.15, 1.35)))
	var front := Old.slab(tm, 2.5, 1.9, 0.32, 0, 4930 + k)
	Old.cut(tm, front, Old.sign_of([0, 9, 6, 7, 5][k], Vector2(0, 1.55), 1.0), 0.05, "rune_old" if k == 4 else Old.CUT)
	Old.cut(tm, front, Old.writing(r, -0.7, 0.7, 0.75, 0.16), 0.024)
	tm.pop()
	# the crown itself, in bronze gone green, set on the lintel
	J.turned(tm, Vector3(0, 3.46, 0.0), [Vector2(0.52, 0.0), Vector2(0.56, 0.03), Vector2(0.53, 0.24), Vector2(0.56, 0.27), Vector2(0.49, 0.27), Vector2(0.47, 0.02)], 28, "verdigris")
	for q in 5 + k:
		var a := TAU * q / (5.0 + k)
		var d := Vector3(cos(a), 0, sin(a)) * 0.53
		var up: float = [0.5, 0.36, 0.6, 0.42, 0.7][k]
		tm.tube([Vector3(0, 3.68, 0) + d, Vector3(0, 3.68 + up * 0.6, 0) + d * 1.12, Vector3(0, 3.7 + up, 0) + d * 1.06], [0.1, 0.06, 0.012], "verdigris", 7)
	tm.add_shape(TownMesh.box_shape(Vector3(3.8, 3.6, 2.4)), Transform3D(Basis(), Vector3(0, 1.7, -1.0)), "stone")
	tm.add_shape(TownMesh.box_shape(Vector3(1.9, 2.4, 0.9)), Transform3D(Basis(Vector3.UP, 0.5), Vector3(3.35, 1.0, 1.2)), "stone")
	for s: float in [-1.0, 1.0]:
		TownProps.fire_bowl(tm, Vector3(s * 3.3, 0.05, 2.9), 4940 + k, func(_p: Vector3) -> float: return 0.0)
	tm.pop()


static func draw_barrow_0(tm: TownMesh, h: Callable) -> void: _barrow(tm, h, 0)
static func draw_barrow_1(tm: TownMesh, h: Callable) -> void: _barrow(tm, h, 1)
static func draw_barrow_2(tm: TownMesh, h: Callable) -> void: _barrow(tm, h, 2)
static func draw_barrow_3(tm: TownMesh, h: Callable) -> void: _barrow(tm, h, 3)
static func draw_barrow_4(tm: TownMesh, h: Callable) -> void: _barrow(tm, h, 4)


## The bowls light the door, so that the writing on it can be read.
static func _door_light(root: Node3D, k: int) -> void:
	var c := ReachPlaces.at("barrow_%d" % k)
	var south := 1.0 if float(ReachPlaces.SPOTS["barrow_%d" % k][1]) < 0.0 else -1.0
	var in_ := c + Vector2(0, 16.0 * south)      # from between the leaves of the door, on the walls of the passage
	TownFx.light(root, Vector3(in_.x, ReachShape.ground(in_.x, in_.y) + 3.0, in_.y), Color(1, 0.55, 0.22), 0.55, 4.5)
	var p := c + Vector2(0, 24.0 * south)
	TownFx.light(root, Vector3(p.x, ReachShape.ground(p.x, p.y) + 2.6, p.y), Color(1, 0.66, 0.36), 3.0, 14.0)


static func finish_barrow_0(root: Node3D, _reach: Reach) -> void: _door_light(root, 0)
static func finish_barrow_1(root: Node3D, _reach: Reach) -> void: _door_light(root, 1)
static func finish_barrow_3(root: Node3D, _reach: Reach) -> void: _door_light(root, 3)
static func finish_barrow_4(root: Node3D, _reach: Reach) -> void: _door_light(root, 4)


static func finish_barrow_2(root: Node3D, reach: Reach) -> void:
	_door_light(root, 2)
	var c := Vector2(-1120.0, ReachShape.road(-1120.0) + 5.0)
	Carving.place(Carving.old_stone(root, Vector3(c.x, ReachShape.ground(c.x, c.y) - 0.16, c.y), 90.0, "crowns"), "The Five Crowns", Vector3(-1272, 0, ReachShape.road(-1272.0)))


# ---------------------------------------------------------------- the lantern willows

## Old willows in a hollow, a light in them for each name somebody still says.
static func willow_spots() -> Array:
	var c := ReachPlaces.at("willows")
	return [[c, 1.75], [c + Vector2(-13, -8), 1.05], [c + Vector2(12.5, -13), 1.3], [c + Vector2(-10, 13), 0.85], [c + Vector2(13, 8), 1.15], [c + Vector2(-23, 3), 1.3], [c + Vector2(24, -3), 0.85], [c + Vector2(-13, -21), 0.9]]


static func draw_willows(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(4960)
	# a still pool in the hollow: the lights hang over it, and the old graves came down to its edge
	var pool := ReachPlaces.pool()
	var wet := Vector3(pool.x, float(h.call(pool.x, pool.y + 8.0)) - 0.10, pool.y)
	var shore := func(a: float) -> float: return 6.4 + 0.9 * sin(a * 2.0 + 0.6) + 0.5 * sin(a * 3.0 + 2.0)
	for q in 48:
		var a := TAU * q / 48.0
		var b := TAU * (q + 1) / 48.0
		var pa := wet + Vector3(cos(a), 0, sin(a)) * float(shore.call(a))
		var pb := wet + Vector3(cos(b), 0, sin(b)) * float(shore.call(b))
		tm.tri(wet, pa, pb, "still", [], [])
		var out := Vector3(cos(a), 0, sin(a))
		var rim := float(shore.call(a)) + 0.25
		if sin(a * 2.0 + 0.9) < -0.35:
			Stones.block(tm, Kit.on(h, wet.x + out.x * rim, wet.z + out.z * rim, 0.08), Vector3(r.randf_range(0.8, 1.15), r.randf_range(0.35, 0.6), r.randf_range(0.6, 0.95)), "ancient_cut" if q % 4 else "stone_dark_cut", Vector3(r.randfn(0, 6), 90.0 - rad_to_deg(a) + r.randfn(0, 12), r.randfn(0, 6)), 5, 0.22)
		if sin(a * 2.0 + 0.9) > -0.45:      # the marshy side: reeds stand out into the water
			for n in 3:
				var into := rim - r.randf_range(0.2, 1.9)
				tm.herb("reeds" if n else "iris", Vector3(wet.x + out.x * into, wet.y - 0.35, wet.z + out.z * into) + Vector3(r.randfn(0, 0.2), 0, r.randfn(0, 0.2)), r.randf_range(1.0, 1.7), r.randf() * TAU, Color(0.95, 0.93, 0.85))
		if q % 7 == 3:
			tm.herb("lily", wet + out * (rim * r.randf_range(0.35, 0.75)) + Vector3(0, 0.02, 0), r.randf_range(0.9, 1.4), r.randf() * TAU, Color(0.95, 0.93, 0.9))
		if q % 2 == 0:
			var p := Kit.on(h, wet.x + out.x * (rim + 0.8), wet.z + out.z * (rim + 0.8))
			tm.herb(["bells", "meadow", "spikes", "flowers"][r.randi() % 4], p, r.randf_range(0.9, 1.5), r.randf() * TAU, Color(0.93, 0.92, 0.9))
	for q in 11:      # and lights set afloat, a leaf under each
		var a := q * 2.39996 + 1.0
		var on := wet + Vector3(cos(a), 0, sin(a)) * (1.1 + 0.42 * q)
		tm.herb("lily", on + Vector3(0, 0.02, 0), 1.1, a, Color(0.95, 0.93, 0.9))
		F.lantern(tm, on + Vector3(0, 0.36, 0), ["lantern", "lantern", "lantern_rose"][q % 3], 0.75)
	for q in 7:      # lights set down on the stones
		var a := q * 2.39996
		F.lantern(tm, Kit.on(h, wet.x + cos(a) * (float(shore.call(a)) + 1.1), wet.z + sin(a) * (float(shore.call(a)) + 1.1), 0.34), ["lantern", "lantern_blue", "lantern_rose"][q % 3], 0.9)
	for q in 26:      # graves among the roots
		var a := q * 2.39996 + 0.5
		var rad := 9.8 + 0.62 * q + r.randf()
		var p := Kit.on(h, wet.x + cos(a) * rad, wet.z + sin(a) * rad, -0.08)
		tm.push(Transform3D(Basis(Vector3.UP, -a + PI * 0.5 + PI) * Basis(Vector3.RIGHT, r.randfn(-0.06, 0.09)), p))
		Old.slab(tm, r.randf_range(0.7, 1.15), r.randf_range(0.5, 0.68), 0.16, q % 3, 4990 + q)
		tm.pop()
	for e: Array in willow_spots():
		var p: Vector2 = e[0]
		var s: float = e[1]
		var foot := Kit.on(h, p.x, p.y, -0.2)
		var lean := Vector3(r.randfn(0, 0.7), 0, r.randfn(0, 0.7)) * s
		var fork := foot + lean * 0.7 + Vector3(0, 3.3 * s, 0)
		Kit.limb(tm, [foot, foot + lean * 0.2 + Vector3(0, 1.4 * s, 0), fork], 0.62 * s, 0.42 * s, "bark", 4961 + int(p.x), 16, 0.3, 0.9, 0.6)
		tm.add_shape(TownMesh.cyl_shape(0.55 * s, 3.4 * s), Transform3D(Basis(), foot + Vector3(0, 1.7 * s, 0)), "timber")
		for k in 14:      # nine great boughs and five short ones that fill the crown
			var a := TAU * k / (9.0 if k < 9 else 5.0) + r.randfn(0, 0.15)
			var d := Vector3(cos(a), 0, sin(a))
			var high := 0.8 + 0.5 * fposmod(p.x * 0.37, 1.0)      # some stand tall, some spread
			var reach_out := (1.75 - 0.75 * high) * (r.randf_range(2.8, 5.0) if k < 9 else r.randf_range(1.6, 2.6)) * s
			var peak := fork + d * reach_out * 0.55 + Vector3(0, (r.randf_range(1.4, 3.2) if k < 9 else r.randf_range(2.8, 4.2)) * high * s, 0)
			var tip := fork + d * reach_out + Vector3(0, r.randf_range(0.6, 1.6) * s, 0)
			Kit.limb(tm, [fork - Vector3(0, 0.3, 0), fork.lerp(peak, 0.55) + Vector3(0, 0.4 * s, 0), peak, tip], 0.15 * s, 0.03, "bark", 4970 + k, 8, 0.2, 0.7)
			for q in 30:      # curtains of leaf, from the crown to the last twig
				var t := (q + r.randf()) / 30.0
				var on := (fork.lerp(peak, 0.4 + t * 1.5) + Vector3(0, 0.30 * s, 0) if t < 0.4 else peak.lerp(tip, (t - 0.4) / 0.6)) + Vector3(r.randfn(0, 0.07), 0.12, r.randfn(0, 0.07)) * s
				var drop := maxf(on.y - float(h.call(on.x, on.z)) - r.randf_range(0.25, 1.5), 0.8)
				_withy(tm, on, drop, d, r)
				for n in 7:      # and the short young leaf that hides the bough itself
					var way := Vector3(r.randfn(0, 1), r.randf_range(0.1, 1.4), r.randfn(0, 1)).normalized()
					var root := on + way * 0.08 + d * r.randfn(0, 0.2)
					var wide := way.cross(Vector3(r.randfn(0, 1), 0.3, r.randfn(0, 1))).normalized() * 0.03
					var end := root + way * r.randf_range(0.22, 0.42) + d * 0.08 - Vector3(0, 0.12, 0)
					var dye := "leaf_dark" if n % 3 else "leaf"
					tm.tri(root, root.lerp(end, 0.45) + wide, end, dye, [], [])
					tm.tri(root, end, root.lerp(end, 0.45) - wide, dye, [], [])
			for n in 110:      # a mop of young leaf over the bend of every bough, or it stuck out bare
				var at := fork.lerp(peak, r.randf_range(0.55, 1.0)) if n % 3 else peak.lerp(tip, r.randf() * 0.5)
				var way := Vector3(r.randfn(0, 1), absf(r.randfn(0.5, 0.7)), r.randfn(0, 1)).normalized()
				var root := at + way * r.randf_range(0.05, 0.55) * s
				var end := root + way * 0.3 + Vector3(0, -0.28, 0) + d * 0.1
				var wide := way.cross(Vector3(r.randfn(0, 1), 0.3, r.randfn(0, 1))).normalized() * 0.07
				var dye: String = ["leaf_dark", "ivy_old", "leaf"][n % 3]
				tm.tri(root, root.lerp(end, 0.45) + wide, end, dye, [], [])
				tm.tri(root, end, root.lerp(end, 0.45) - wide, dye, [], [])
			if k % 2 == 0 and k < 9:
				var low := tip - Vector3(0, minf(r.randf_range(1.4, 2.6), tip.y - foot.y - 1.9), 0)
				tm.tube([tip, low + Vector3(0, 0.3, 0)], [0.007, 0.007], "rope", 4)
				F.lantern(tm, low, ["lantern", "lantern", "lantern_blue", "lantern_rose"][(k / 2 + int(p.x)) & 3], 0.8)


## One hanging withy: a thin stem with narrow leaves down its length.
static func _withy(tm: TownMesh, top: Vector3, drop: float, out: Vector3, r: RandomNumberGenerator) -> void:
	var leaf: String = ["ivy_old", "leaf_dark", "ivy_old", "leaf_dark", "leaf"][r.randi() % 5]
	var sway := out * r.randf_range(0.1, 0.5)
	var n := maxi(int(drop / 0.27), 5)
	var side := out.cross(Vector3.UP)
	# it springs up off the bough and falls over one side of it, so the boughs wear a mane and not a fringe
	var over := side * r.randf_range(0.25, 1.0) * (1.0 if r.randf() < 0.5 else -1.0) + out * r.randf_range(-0.2, 0.4)
	var rise := r.randf_range(0.10, 0.34)
	var way := func(t: float) -> Vector3:
		var e := 1.0 - exp(-t * 9.0)
		return top + sway * sin(t * 1.8) + over * e + Vector3(0, rise * sin(minf(t * 9.0, PI)) - drop * t, 0)
	for w: Vector3 in [side * 0.022, out * 0.022]:      # the switch itself, wide enough to hold together from afar
		for k in 5:
			var a: Vector3 = way.call([0.0, 0.10, 0.24, 0.48, 0.74][k])
			var b: Vector3 = way.call([0.10, 0.24, 0.48, 0.74, 1.0][k])
			var wa := w * (1.0 - k * 0.17)
			var wb := w * (0.83 - k * 0.17)
			for flip in 2:
				tm.tri(a - wa, a + wa, b + wb, leaf, [], []) if flip == 0 else tm.tri(a + wa, a - wa, b + wb, leaf, [], [])
				tm.tri(a - wa, b + wb, b - wb, leaf, [], []) if flip == 0 else tm.tri(a - wa, b - wb, b + wb, leaf, [], [])
	for k in n:
		var t := float(k) / n
		var p: Vector3 = way.call(t)
		for s: float in [-1.0, 1.0]:
			var turn := r.randf() * TAU
			var d := (side * cos(turn) + out * sin(turn)) * s * 0.15
			var a := p + Vector3(0, 0.02, 0)
			var b := p + d + Vector3(0, -0.36, 0)
			var w := d.cross(Vector3.UP).normalized() * 0.034
			tm.tri(a, b, p + d * 0.45 + w + Vector3(0, -0.12, 0), leaf, [], [])
			tm.tri(a, p + d * 0.45 + w + Vector3(0, -0.14, 0), b, leaf, [], [])


static func finish_willows(root: Node3D, reach: Reach) -> void:
	for e: Array in willow_spots().slice(0, 5):
		var p: Vector2 = e[0]
		TownFx.light(root, Vector3(p.x, ReachShape.ground(p.x, p.y) + 2.6, p.y), Color(1, 0.70, 0.40), 2.6, 12.0)
	var wet := ReachPlaces.pool()
	TownFx.light(root, Vector3(wet.x, ReachShape.ground(wet.x, wet.y + 8.0) + 1.3, wet.y), Color(1, 0.68, 0.38), 2.6, 10.0)
	var c := ReachPlaces.at("willows")
	root.add_child(TownFx.motes(Vector3(c.x, ReachShape.ground(c.x, c.y) + 2.0, c.y), 26.0, Color(1.0, 0.86, 0.55), 80))
	var s := Vector2(c.x + 13.0, ReachShape.road(c.x + 13.0) + 4.4)
	Carving.place(Carving.post(root, Vector3(s.x, ReachShape.ground(s.x, s.y) - 0.05, s.y), 150.0, "The Lantern Willows", 0.0, true), "The Lantern Willows", Vector3(c.x, 0, c.y))


# ---------------------------------------------------------------- the last bell

static func draw_last_bell(tm: TownMesh, h: Callable) -> void:
	var c := ReachPlaces.at("last_bell")
	tm.weather()
	var low := Towers._in(tm, h, c, 90.0)
	var r := J.dice(4980)
	for ring in 3:      # the floor under it: flags of every size, tilted by roots and frost, some gone to the grass
		var n := 17 - ring * 5
		var a := r.randf()
		var end := a + TAU - 0.12
		while a < end:
			var wide := TAU / n * r.randf_range(0.7, 1.35)
			var mid := a + wide * 0.5
			a += wide
			var rad := 3.45 - ring * 1.02 + r.randfn(0, 0.07)
			if ring == 0 and r.randf() < 0.22:
				continue
			var at := Vector3(cos(mid) * rad, 0.0, sin(mid) * rad)
			at.y = (float(low.call(at.x, at.z)) - 0.10 if ring == 0 else 0.0) + [0.03, 0.10, 0.17][ring] + r.randfn(0, 0.02)
			Stones.block(tm, at, Vector3(wide * rad * 0.97, 0.36, r.randf_range(0.9, 1.12)), ["ancient_cut", "boulder", "boulder"][r.randi() % 3], Vector3(r.randfn(0, 3.6), 90.0 - rad_to_deg(mid) + r.randfn(0, 8), r.randfn(0, 3.6)), 6, 0.2)
			if r.randf() < 0.6:      # a corner that frost has split off it
				Stones.block(tm, at + Vector3(cos(mid + wide * 0.5), 0.05, sin(mid + wide * 0.5)) * 0.35 + Vector3(0, 0.06, 0), Vector3(0.34, 0.2, 0.26) * r.randf_range(0.6, 1.3), "boulder", Vector3(r.randfn(0, 12), r.randf() * 180.0, r.randfn(0, 12)), 4, 0.22)
	Stones.block(tm, Vector3(0.05, 0.16, 0.0), Vector3(1.5, 0.4, 1.3), "ancient_cut", Vector3(1, 24, -1.5), 5, 0.12)
	tm.add_shape(TownMesh.cyl_shape(3.6, 0.5), Transform3D(Basis(), Vector3(0, -0.05, 0)), "stone")
	tm.add_shape(TownMesh.cyl_shape(2.7, 0.4), Transform3D(Basis(), Vector3(0, 0.13, 0)), "stone")
	for k in 40:      # grass and small flowers out of the joints
		var a := r.randf() * TAU
		var rad := r.randf_range(1.7, 4.4)
		tm.herb(["meadow", "daisy", "meadow", "spikes"][k % 4], Vector3(cos(a) * rad, 0.12 if rad < 3.4 else float(low.call(cos(a) * rad, sin(a) * rad)), sin(a) * rad), r.randf_range(0.35, 0.75), r.randf() * TAU, Color(0.93, 0.92, 0.86))
	for s: float in [-1.0, 1.0]:      # whale-backed timbers, each its own tree
		Kit.limb(tm, [Vector3(s * 2.1, -0.2, 0), Vector3(s * (2.3 + 0.06 * s), 1.7, 0.05), Vector3(s * 1.86, 3.4, -0.06), Vector3(s * 0.92, 4.62, 0.03), Vector3(-s * (0.3 + 0.12 * s), 5.05 + 0.12 * s, 0.07 * s)], 0.29, 0.15, "timber_old", 4990 + int(s), 14, 0.2, 0.9, 0.4)
		tm.add_shape(TownMesh.cyl_shape(0.3, 3.4), Transform3D(Basis(), Vector3(s * 2.1, 1.7, 0)), "timber")
		for z: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(s * 2.2, 0.0, z * 1.35), Vector3(s * 2.17, 1.95, z * 0.14), 0.17, 0.15, "timber_old", 4995 + int(s * 2 + z), {"arris": 0.03})
			Stones.block(tm, Vector3(s * 2.22, 0.1, z * 1.45), Vector3(0.5, 0.34, 0.42), "boulder", Vector3(0, s * 30.0 + z * 14.0, 4), 4, 0.17)
		for e: Array in [[1.0, 0.31], [2.62, 0.29]]:      # iron it was mended with
			W._hoop(tm, Vector3(s * (2.24 if e[0] < 2.0 else 2.12), e[0], 0.02), e[1], 0.075, "iron_rust", 16)
		W._bound(tm, Vector3(s * 1.6, 3.76, 0.0), 0.2, 6, "rope", 0.026)
	W._bound(tm, Vector3(0.02, 4.98, 0.0), 0.2, 7, "rope", 0.028)
	J.beam(tm, Vector3(-1.95, 3.72, 0.02), Vector3(1.98, 3.80, -0.02), 0.27, 0.28, "timber_old", 4999, {"arris": 0.04})
	for q: Vector2 in [Vector2(-0.5, 0), Vector2(0.5, 0)]:
		W._hoop(tm, Vector3(q.x, 3.76, 0), 0.2, 0.07, "iron_rust", 14)
	J.turned(tm, Vector3(0, 1.62, 0), [Vector2(0.93, 0.0), Vector2(0.99, 0.03), Vector2(0.96, 0.13), Vector2(0.78, 0.42), Vector2(0.66, 0.85), Vector2(0.6, 1.3), Vector2(0.5, 1.58), Vector2(0.28, 1.72), Vector2(0.0, 1.76)], 40, "verdigris")
	J.turned(tm, Vector3(0, 1.62, 0), [Vector2(0.0, 1.66), Vector2(0.44, 1.5), Vector2(0.54, 1.25), Vector2(0.6, 0.85), Vector2(0.71, 0.42), Vector2(0.88, 0.12), Vector2(0.93, 0.0)], 40, "ancient_dark")
	for y: float in [0.24, 0.5, 1.34]:      # raised rings, cast with it and as green as it is
		W._hoop(tm, Vector3(0, 1.62 + y, 0), 0.9 - y * 0.23, 0.045, "verdigris", 40)
	tm.tube([Vector3(0, 3.66, 0), Vector3(0, 3.25, 0)], [0.09, 0.12], "iron_rust", 8)
	tm.tube([Vector3(0, 3.0, 0), Vector3(0, 1.75, 0)], [0.03, 0.04], "iron_rust", 6)
	tm.blob(Vector3(0, 1.62, 0), Vector3(0.16, 0.2, 0.16), "iron_rust", 12, 8)
	Kit.rope(tm, Vector3(0, 1.45, 0), Vector3(0.5, 0.6, 1.2), 0.12, 0.02)
	# the light somebody still fills for it, and what was left at its foot
	tm.tube([Vector3(1.5, 3.66, 0.0), Vector3(1.5, 3.2, 0.0)], [0.012, 0.012], "iron_rust", 5)
	F.lantern(tm, Vector3(1.5, 3.2, 0.0), "lantern", 1.5)
	F.lantern(tm, Vector3(-1.45, 0.66, 1.5), "lantern", 1.0)
	for k in 7:
		W.candle(tm, Vector3(-1.3 + 0.17 * k + r.randfn(0, 0.03), 0.32, 1.55 + 0.12 * (k % 3)), r.randf_range(0.06, 0.2), false)
	tm.pop()
	_end_stones(tm, h, c)
	_rough(tm, h, c)
	_last_tree(tm, h, c + ReachPlaces.LAST)
	tm.weather(false)


## Between the bell and the Wall lie those who walked as far as the land goes: old stones, no rows, half of them down.
static func _end_stones(tm: TownMesh, h: Callable, c: Vector2) -> void:
	var r := J.dice(5010)
	for e: Array in [[Vector2(-1.5, -12.5), 6, 3.4], [Vector2(-12.5, -11.5), 5, 2.8], [Vector2(9.5, 7.0), 4, 2.4], [Vector2(-9.5, 4.8), 3, 1.9]]:
		for k in int(e[1]):
			var p: Vector2 = c + e[0] + Vector2.from_angle(k * 2.39996 + e[0].x) * float(e[2]) * sqrt((k + 0.3) / float(e[1])) * r.randf_range(0.85, 1.2)
			if ReachShape.edge(p.x) - p.y < 4.2:
				continue
			var down := r.randf() < 0.24
			var tall := 0.55 + 1.0 * pow(r.randf(), 1.6) + (0.95 if k == 0 else 0.0)
			tm.push(Transform3D(Basis(Vector3.UP, r.randf_range(0.6, 2.2)) * Basis(Vector3.RIGHT, r.randf_range(1.46, 1.56) if down else r.randfn(-0.08, 0.13)) * Basis(Vector3.BACK, r.randfn(0, 0.11)), Kit.on(h, p.x, p.y, -0.01 if down else -0.16)))
			var front := Old.slab(tm, tall, r.randf_range(0.5, 0.78) * (1.0 + 0.3 * float(k == 0)), r.randf_range(0.17, 0.27), 0 if r.randf() < 0.7 else 1, 5020 + k * 7 + int(e[1]), "ancient_statue" if r.randf() < 0.5 else "ancient_smooth")
			if not down:
				Old.cut(tm, front, Old.sign_of(r.randi() % 11, Vector2(0, tall * 0.7), 0.24), 0.018)
			tm.pop()
			for q in 4:
				var o := Vector2.from_angle(r.randf() * TAU) * r.randf_range(0.35, 0.95)
				tm.herb(["meadow", "bells", "spikes", "daisy", "meadow"][r.randi() % 5], Kit.on(h, p.x + o.x, p.y + o.y), r.randf_range(0.5, 1.05), r.randf() * TAU, Color(0.92, 0.88, 0.9))
			if r.randf() < 0.5:
				var s := r.randf_range(0.25, 0.6)
				Stones.block(tm, Kit.on(h, p.x + r.randf_range(-0.9, 0.9), p.y + 0.6, s * 0.1), Vector3(s, s * 0.6, s * 0.8), "boulder", Vector3(r.randfn(0, 9), r.randf() * 180.0, r.randfn(0, 9)), 4, 0.18)
		for q in 4:
			var o := Vector2.from_angle(q * 1.7 + e[0].y) * float(e[2]) * r.randf_range(0.7, 1.15)
			var p: Vector2 = c + e[0] + o
			if ReachShape.edge(p.x) - p.y > 4.0:
				tm.herb("bush", Kit.on(h, p.x, p.y), r.randf_range(0.7, 1.3), r.randf() * TAU, Color(0.9, 0.86, 0.6))


## Nobody mows out here: knots of tall grass, scrub and half-sunk stone with bare turf between, grit on the trodden ground.
static func _rough(tm: TownMesh, h: Callable, c: Vector2) -> void:
	var r := J.dice(5040)
	var taken := [[c, 4.9], [c + Vector2(3.2, 3.4), 2.0], [c + ReachPlaces.LAST, 3.2], [c + Vector2(12.0, -2.0), 1.8], [ReachPlaces.at("wagon_w2") + Vector2(-0.5, 2.5), 7.6]]
	var way := ReachPlaces.way(ReachPlaces.WAYS.filter(func(w: Array) -> bool: return w[0] == "last_bell")[0])
	var open := func(p: Vector2, margin: float) -> bool:
		if ReachShape.edge(p.x) - p.y < 3.2 or p.y < ReachShape.WALL_Z + 5.5 or (p.x > -2122.0 and ReachShape.off_road(p.x, p.y) < 2.4 + margin):
			return false
		for t: Array in taken:
			if p.distance_to(t[0]) < float(t[1]) + margin:
				return false
		for q in way:
			if q.distance_to(p) < 1.3 + margin:
				return false
		return true
	for k in 130:
		var at := Vector2(r.randf_range(-2158.0, -2068.0), 0.0)
		at.y = lerpf(ReachShape.WALL_Z + 6.0, ReachShape.edge(at.x) - 3.4, r.randf())
		if not open.call(at, 0.4):
			continue
		var big := 0.35 + 0.65 * pow(r.randf(), 1.5)
		var with: Array = [["tussock", "meadow", "tussock"], ["tussock", "bush", "dock"], ["plume", "tussock", "spikes"], ["nettle", "dock", "meadow"], ["bells", "meadow", "tussock"]][r.randi() % 5]
		var bushes := 0
		for q in int(lerpf(4.0, 15.0, big)):
			var p := at + Vector2(r.randfn(0, 0.8), r.randfn(0, 0.8)) * lerpf(0.5, 1.5, big)
			if open.call(p, 0.0):
				var kind: String = with[0 if r.randf() < 0.5 else r.randi() % 3]
				if kind == "bush":      # one old one and its shoot, never a row of them
					bushes += 1
					if bushes > 2:
						kind = "tussock"
				tm.herb(kind, Kit.on(h, p.x, p.y, -0.01), r.randf_range(0.55, 1.35) * ([1.25, 0.45][bushes % 2] if kind == "bush" else 1.0), r.randf() * TAU, Color(0.50, 0.47, 0.30) if kind == "bush" else Color(0.74, 0.64, 0.42) if kind in ["tussock", "plume", "dock", "nettle"] else Color(0.9, 0.86, 0.8))
		for q in (0 if r.randf() < 0.3 else r.randi_range(1, 4)):      # stone in the heart of it, mossed over
			var s := r.randf_range(0.5, 1.25) * big if q == 0 else r.randf_range(0.15, 0.4)
			var p := at + Vector2(r.randfn(0, 0.5), r.randfn(0, 0.5)) * (0.3 if q == 0 else 1.3)
			if open.call(p, 0.0):
				Stones.block(tm, Kit.on(h, p.x, p.y, s * 0.07), Vector3(s * 1.25, s * 0.62, s * 0.95), "boulder", Vector3(r.randfn(0, 9), r.randf() * 180.0, r.randfn(0, 9)), 5, 0.21)
	for k in 24:      # blocks the wind has thrown in off the wall, years ago, with the grass long grown round them
		var x := -2062.0 - k * 4.0 + r.randf_range(-1.6, 1.6)
		var p := Vector2(x, ReachShape.edge(x) - r.randf_range(3.4, 7.5))
		if not open.call(p, 0.0):
			continue
		for q in r.randi_range(1, 4):
			var on := p + Vector2(r.randfn(0, 0.7), r.randfn(0, 0.6)) * float(q > 0)
			var s := r.randf_range(0.45, 0.95) if q == 0 else r.randf_range(0.15, 0.45)
			Stones.block(tm, Kit.on(h, on.x, on.y, s * 0.08), Vector3(s * 1.2, s * 0.6, s * 0.8), "ancient_cut" if r.randf() < 0.6 else "boulder", Vector3(r.randfn(0, 12), r.randf() * 180.0, r.randfn(0, 12)), 5, 0.2)
		for q in r.randi_range(4, 9):
			var on := p + Vector2(r.randfn(0, 0.75), r.randfn(0, 0.6))
			tm.herb(["tussock", "plume", "meadow", "tussock", "dock"][r.randi() % 5], Kit.on(h, on.x, on.y, -0.01), r.randf_range(0.5, 1.15), r.randf() * TAU, Color(0.78, 0.68, 0.42))
	for k in 90:      # where the wheels have broken the turf off at the road's edge: clods, stones, tufts hanging on
		var x := r.randf_range(-2122.0, -2062.0)
		var s := 1.0 if r.randf() < 0.6 else -1.0
		var on := Vector2(x, ReachShape.road(x) + s * r.randf_range(1.5, 2.7))
		if k % 3:
			var g := r.randf_range(0.10, 0.24) * (1.9 if r.randf() < 0.12 else 1.0)
			Stones.block(tm, Kit.on(h, on.x, on.y, g * 0.05), Vector3(g * 1.3, g * 0.55, g), "boulder", Vector3(r.randfn(0, 9), r.randf() * 180.0, r.randfn(0, 9)), 3, 0.22)
		else:
			tm.herb(["tussock", "meadow", "dock"][r.randi() % 3], Kit.on(h, on.x, on.y, -0.01), r.randf_range(0.35, 0.8), r.randf() * TAU, Color(0.76, 0.68, 0.45))
	for k in 46:      # and the turf has grown up against the sides of everything that lies still
		var on := c + Vector2.from_angle(k * 2.39996) * r.randf_range(3.5, 4.6)
		if k % 4 and on.distance_to(c + Vector2(3.0, 3.4)) > 1.7:
			tm.herb(["tussock", "meadow", "dock", "tussock", "plume"][r.randi() % 5], Kit.on(h, on.x, on.y, -0.01), r.randf_range(0.35, 0.9), r.randf() * TAU, Color(0.76, 0.68, 0.45))
	for k in 260:      # grit and broken stone trodden into the bare earth
		var on: Vector2
		match k % 4:
			0: on = way[r.randi() % way.size()] + Vector2(r.randfn(0, 0.6), r.randfn(0, 0.6))
			1: on = c + ReachPlaces.LAST + Vector2(1.5, 0.8) + Vector2(r.randfn(0, 1.3), r.randfn(0, 1.1))
			2: on = c + Vector2(3.0, 3.6) + Vector2(r.randfn(0, 1.0), r.randfn(0, 1.0))
			3: on = c + Vector2.from_angle(r.randf() * TAU) * r.randf_range(3.9, 5.0)
		if ReachShape.edge(on.x) - on.y > 2.9:
			var s := r.randf_range(0.05, 0.16) * (1.8 if r.randf() < 0.08 else 1.0)
			Stones.block(tm, Kit.on(h, on.x, on.y, 0.0), Vector3(s * 1.3, s * 0.55, s), "boulder" if k % 3 else "ancient_cut", Vector3(r.randfn(0, 8), r.randf() * 180.0, r.randfn(0, 8)), 2, 0.22)


## The last tree: dead for a hundred years, bent toward the Wall by the wind that comes up the cliff. Whoever got this far
## has hung something on it: strips of cloth, small bells. Their boots stand under it, toes to the drop.
static func _last_tree(tm: TownMesh, h: Callable, c: Vector2) -> void:
	var r := J.dice(5060)
	var foot := Kit.on(h, c.x, c.y, -0.25)
	var bend := func(t: float) -> Vector3: return foot + Vector3(-0.35 * sin(t * 4.0) + 0.5 * t, 4.9 * t - 0.9 * t * t, -3.1 * pow(t, 1.9))
	Kit.limb(tm, [bend.call(0.0), bend.call(0.25), bend.call(0.5), bend.call(0.75), bend.call(1.0)], 0.40, 0.13, "timber_old", 5061, 16, 0.26, 1.5, 0.9)
	tm.add_shape(TownMesh.cyl_shape(0.42, 3.0), Transform3D(Basis(Vector3.RIGHT, -0.2), foot + Vector3(0.05, 1.5, -0.3)), "timber")
	for k in 6:      # roots that hold on to the rock
		var a := TAU * k / 6.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		var o := foot + d * r.randf_range(1.2, 1.9)
		Kit.limb(tm, [foot + Vector3(0, 0.55, 0) + d * 0.2, foot + Vector3(0, 0.34, 0) + d * 0.7, Vector3(o.x, float(h.call(o.x, o.z)) - 0.08, o.z)], 0.15, 0.05, "timber_old", 5070 + k, 9, 0.2, 0.8)
	for k in 15:      # every bough streams the same way
		var t := r.randf_range(0.42, 1.0) if k else 1.0
		var from: Vector3 = bend.call(t)
		var long := r.randf_range(1.3, 2.9) * (1.25 - 0.4 * t)
		var out := Vector3(r.randfn(0, 0.62), r.randf_range(0.05, 0.55), -1.0).normalized()
		var tip := from + out * long + Vector3(0, -0.1 * long * long, 0)
		var elbow := from.lerp(tip, 0.45) + Vector3(r.randfn(0, 0.12), 0.24, 0)
		Kit.limb(tm, [from, elbow, tip], 0.10 * (1.2 - 0.5 * t), 0.022, "timber_old", 5080 + k, 8, 0.2, 0.9)
		for q in 3:      # twigs
			var on := from.lerp(elbow, 0.6) if q == 0 else elbow.lerp(tip, 0.25 + 0.3 * q)
			var way := (out + Vector3(r.randfn(0, 0.5), r.randfn(0.1, 0.35), r.randfn(0, 0.25))).normalized()
			tm.tube([on, on + way * 0.3 + Vector3(0, 0.05, 0), on + way * r.randf_range(0.5, 0.95)], [0.018, 0.012, 0.004], "timber_old", 5)
		var at := elbow.lerp(tip, r.randf_range(0.2, 0.8))
		if k % 3 == 1:      # a small bell on a string
			tm.tube([at, at - Vector3(0, 0.3, 0)], [0.006, 0.006], "rope", 4)
			J.turned(tm, at - Vector3(0, 0.46, 0), [Vector2(0.085, 0.0), Vector2(0.09, 0.012), Vector2(0.062, 0.07), Vector2(0.045, 0.14), Vector2(0.0, 0.17)], 12, "verdigris")
			tm.blob(at - Vector3(0, 0.46, 0), Vector3(0.02, 0.028, 0.02), "iron_rust", 6, 4)
		else:
			var knot := r.randf_range(0.0, 0.7)      # tied in bunches where a hand could reach, and bare wood between
			for q in [0, 5, 1, 0, 3, 4, 2][k % 7]:
				_strip(tm, elbow.lerp(tip, clampf(knot + r.randfn(0, 0.06), 0.0, 0.98)), (tip - elbow).normalized(), ["cloth_cream", "cloth_oat", "cloth_rust", "cloth_oat", "cloth_slate", "cloth_moss"][r.randi() % 6], 0.25 + 1.25 * pow(r.randf(), 2.0), r)
	for k in 9:      # rock breaks through at its foot
		var a := k * 2.39996
		var s := r.randf_range(0.35, 1.0)
		var p := c + Vector2.from_angle(a) * r.randf_range(1.2, 2.8)
		if p.distance_to(c + Vector2(2.6, 0.8)) > 1.5:
			Stones.block(tm, Kit.on(h, p.x, p.y, s * 0.1), Vector3(s * 1.2, s * 0.62, s * 0.9), "boulder", Vector3(r.randfn(0, 10), r.randf() * 180.0, r.randfn(0, 10)), 5, 0.2)
	for k in 6:      # boots, none of them a pair with the next, looking out over the edge
		var p := c + Vector2(-1.9 + 0.62 * k + r.randfn(0, 0.08), 2.7 + r.randfn(0, 0.12))
		if ReachShape.edge(p.x) - p.y > 3.1:
			W.boots(tm, Kit.on(h, p.x, p.y, 0.01), r.randfn(0, 14))
	for k in 24:      # candles burnt down among the roots
		var a := r.randf_range(-0.6, 2.4)
		var p := c + Vector2.from_angle(a) * r.randf_range(0.75, 1.9)
		W.candle(tm, Kit.on(h, p.x, p.y, 0.01), r.randf_range(0.05, 0.24), false)
	for e: Vector2 in [Vector2(0.95, 1.05), Vector2(-1.2, 0.9), Vector2(1.7, -0.5)]:
		F.lantern(tm, Kit.on(h, c.x + e.x, c.y + e.y, 0.36), "lantern", 1.0)
	var hook := (bend.call(0.62) as Vector3) + Vector3(0.1, -0.12, -0.1)
	tm.tube([hook, hook - Vector3(0, 0.5, 0)], [0.008, 0.008], "rope", 4)
	F.lantern(tm, hook - Vector3(0, 0.5, 0), "lantern", 1.25)
	W.pickaxe(tm, Kit.on(h, c.x + 0.7, c.y + 0.25, 0.45), 30.0, Vector3(0, 0, 16))
	W.rope_coil(tm, Kit.on(h, c.x - 1.0, c.y + 1.7, 0.03), 0.28, 6)
	W.backpack(tm, Kit.on(h, c.x + 1.5, c.y + 0.3, 0.02), 130.0, r)
	W.basket(tm, Kit.on(h, c.x + 2.0, c.y - 1.4), "apples", r, 1.0)
	# half a log to sit on and look out from
	var seat := c + Vector2(4.6, 2.6)
	tm.push_at(Kit.on(h, seat.x, seat.y), 14.0)
	F.bench(tm, Vector3.ZERO, 0.0, 1.9)
	tm.pop()
	for k in 22:
		var a := r.randf() * TAU
		var p := c + Vector2.from_angle(a) * r.randf_range(1.4, 4.4)
		if ReachShape.edge(p.x) - p.y > 3.4 and p.distance_to(c + Vector2(3.0, 0.6)) > 1.6:
			tm.herb(["bells", "meadow", "spikes", "daisy"][k % 4], Kit.on(h, p.x, p.y), r.randf_range(0.6, 1.2), r.randf() * TAU, Color(0.92, 0.88, 0.92))


static func finish_last_bell(root: Node3D, reach: Reach) -> void:
	var c := ReachPlaces.at("last_bell")
	TownFx.light(root, Vector3(c.x, ReachShape.ground(c.x, c.y) + 2.5, c.y + 3.6), Color(1, 0.76, 0.50), 2.6, 11.0)
	var last := c + ReachPlaces.LAST
	TownFx.light(root, Vector3(last.x + 0.5, ReachShape.ground(last.x, last.y) + 1.7, last.y + 0.9), Color(1, 0.70, 0.40), 1.5, 9.0)
	var s := Vector2(c.x + 12.0, c.y - 2.0)
	Carving.place(Carving.post(root, Vector3(s.x, ReachShape.ground(s.x, s.y) - 0.05, s.y), 90.0, "Land's End", 0.0, true), "Land's End", Vector3(c.x, 0, c.y))


# ---------------------------------------------------------------- the wagons that run the length of the walk

const Camps := preload("res://scripts/outpost/town/places/camps.gd")
const CAMP := Vector2(1.4, 4.6)      ## the fire, from the middle of the wagon
static func wagon(tm: TownMesh, h: Callable, name: String, seed_value: int) -> void:
	var c := ReachPlaces.at(name)
	var slope := rad_to_deg(atan2(ReachShape.road(c.x + 3.0) - ReachShape.road(c.x - 3.0), 6.0))
	var east := c.x > 0.0      # (the Moorings' three are as they were)
	if not east:
		tm.weather()
	Camps._wagon(tm, Kit.on(h, c.x, c.y), -slope, "timber" if east else "timber_fresh", ["cloth_oat", "cloth_rust", "cloth_moss"][seed_value % 3], seed_value, false)
	var at := Kit.on(h, c.x - 3.6, c.y + 1.4)
	F.bench(tm, at, 175.0, 1.6)
	if not east:
		_camp(tm, h, c, seed_value)
		tm.weather(false)


## They sleep here between two runs: a fire, a pot, washing, what will not go in the wagon.
static func _camp(tm: TownMesh, h: Callable, c: Vector2, seed_value: int) -> void:
	var r := J.dice(seed_value + 40)
	var f := c + CAMP
	var fire := Kit.on(h, f.x, f.y)
	for k in 11:      # stones round the ashes, black on the inside
		var a := TAU * k / 11.0 + r.randfn(0, 0.08)
		var s := r.randf_range(0.2, 0.36)
		Stones.block(tm, fire + Vector3(cos(a) * 0.62, s * 0.22, sin(a) * 0.62), Vector3(s, s * 0.8, s * 0.8), "boulder" if k % 3 else "ancient_cut", Vector3(r.randfn(0, 8), r.randf() * 180.0, r.randfn(0, 8)), 4, 0.2)
	tm.blob(fire + Vector3(0, 0.02, 0), Vector3(0.5, 0.07, 0.5), "coal", 14, 4)
	for k in 6:
		var a := k * 1.05 + r.randfn(0, 0.2)
		Kit.limb(tm, [fire + Vector3(cos(a) * 0.52, 0.06, sin(a) * 0.52), fire + Vector3(cos(a) * 0.2, 0.2, sin(a) * 0.2), fire + Vector3(-cos(a) * 0.04, 0.32, -sin(a) * 0.04)], 0.05, 0.035, "timber_old", seed_value + 50 + k, 7, 0.1, 0.2)
	tm.flame(fire + Vector3(0, 0.1, 0), 0.55, 0.75)
	tm.push_at(fire)
	Camps._kettle_irons(tm, r)
	tm.pop()
	for e: Array in [[Vector2(-1.7, 0.7), 70.0], [Vector2(0.3, 1.9), 172.0]]:      # a log to sit on, on two sides
		var p := f + (e[0] as Vector2)
		var d := Vector2.from_angle(deg_to_rad(float(e[1]))) * 0.85
		Kit.trunk(tm, Kit.on(h, p.x - d.x, p.y - d.y, 0.17), Kit.on(h, p.x + d.x, p.y + d.y, 0.17), 0.21, 0.19, "bark_felled", seed_value + 60 + int(e[1]))
		tm.add_shape(TownMesh.box_shape(Vector3(1.7, 0.4, 0.4)), Transform3D(Basis(Vector3.UP, -deg_to_rad(float(e[1]))), Kit.on(h, p.x, p.y, 0.18)), "timber")
	# a line from the wagon to a crooked pole, the week's washing on it
	var a := Kit.on(h, c.x - 1.9, c.y + 1.2, 2.5)
	var foot := Kit.on(h, c.x - 4.7, c.y + 4.6, -0.4)
	var b := foot + Vector3(0.1, 2.75, 0.0)
	Kit.limb(tm, [foot, foot.lerp(b, 0.5) + Vector3(0.07, 0, 0.05), b + Vector3(0, 0.2, 0)], 0.075, 0.05, "timber_old", seed_value + 70, 9, 0.15, 0.5)
	Kit.rope(tm, a, b, 0.16)
	for k in 4:
		var t0 := 0.14 + k * 0.2
		var wide: float = [0.16, 0.11, 0.15, 0.10][k]
		var long: float = [1.05, 0.6, 0.9, 0.5][k]
		J.cloth(tm, 6, 7, ["cloth_oat", "cloth_rust", "cloth_slate", "cloth_moss"][(k + seed_value) % 4], [4, 0, 1, 2][k], Vector2(a.distance_to(b) * wide, long), func(u: float, v: float) -> Vector3:
			var t := t0 + u * wide
			return a.lerp(b, t) + Vector3(0.10 * sin(u * 7.0 + k) * v, -0.64 * t * (1.0 - t) - long * v, -0.16 * v * v + 0.05 * sin(u * 9.0 + k) * v))
	for k in 190:      # the slope round about, trodden and littered: stones, chips, what grass is left
		var on := f + Vector2.from_angle(r.randf() * TAU) * r.randf_range(2.6, 14.0)
		if absf(on.x - c.x) < 3.2 and absf(on.y - c.y) < 1.9 or ReachShape.off_road(on.x, on.y) < 1.7 or ReachShape.edge(on.x) - on.y < 3.2:
			continue
		if k % 5 < 3:
			var s := r.randf_range(0.07, 0.24) * (2.4 if r.randf() < 0.1 else 1.0)
			Stones.block(tm, Kit.on(h, on.x, on.y, s * 0.08), Vector3(s * 1.3, s * 0.6, s), "boulder" if k % 2 else "ancient_cut", Vector3(r.randfn(0, 9), r.randf() * 180.0, r.randfn(0, 9)), 3, 0.22)
		else:
			tm.herb(["tussock", "dock", "meadow", "nettle"][r.randi() % 4], Kit.on(h, on.x, on.y, -0.01), r.randf_range(0.35, 0.9), r.randf() * TAU, Color(0.74, 0.68, 0.45))
	for k in 34:      # the bank down to the road: washed out, stones and roots standing in it
		var x := c.x + r.randf_range(-8.0, 13.0)
		var to := 1.0 if c.y > ReachShape.road(x) else -1.0
		var on := Vector2(x, ReachShape.road(x) + to * r.randf_range(1.9, 4.2))
		if Vector2(on.x - c.x, on.y - c.y).length() < 2.6 or on.distance_to(f) < 1.9:
			continue
		for q in r.randi_range(1, 3):
			var p := on + Vector2(r.randfn(0, 0.45), r.randfn(0, 0.3)) * float(q > 0)
			var s := r.randf_range(0.3, 0.75) if q == 0 else r.randf_range(0.1, 0.28)
			Stones.block(tm, Kit.on(h, p.x, p.y, s * 0.04), Vector3(s * 1.3, s * 0.6, s), "boulder", Vector3(r.randfn(0, 11), r.randf() * 180.0, r.randfn(0, 11)), 4, 0.21)
		for q in r.randi_range(1, 4):
			tm.herb(["tussock", "meadow", "dock", "nettle"][r.randi() % 4], Kit.on(h, on.x + r.randfn(0, 0.5), on.y + r.randfn(0, 0.35), -0.02), r.randf_range(0.4, 1.0), r.randf() * TAU, Color(0.72, 0.68, 0.44))
	F.crate(tm, Kit.on(h, c.x - 2.7, c.y + 2.5), 0.6, 22.0)
	F.barrel(tm, Kit.on(h, c.x - 0.6, c.y + 1.9))
	W.sack(tm, Kit.on(h, c.x - 2.0, c.y + 2.2), 50.0)
	W.bucket(tm, Kit.on(h, f.x + 1.1, f.y - 1.0))
	Things.logs(tm, Kit.on(h, c.x - 3.4, c.y + 6.3), 24.0, 3, 2, 0.11, 0.9, seed_value + 80)
	Things.chips(tm, Kit.on(h, c.x - 2.4, c.y + 5.8), 0.7, 30, seed_value + 81)


static func draw_wagon_w0(tm: TownMesh, h: Callable) -> void: wagon(tm, h, "wagon_w0", 7003)
static func draw_wagon_w1(tm: TownMesh, h: Callable) -> void: wagon(tm, h, "wagon_w1", 7004)
static func draw_wagon_w2(tm: TownMesh, h: Callable) -> void: wagon(tm, h, "wagon_w2", 7005)

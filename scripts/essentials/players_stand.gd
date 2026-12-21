class_name PlayersStand
extends Node3D
## The Players' Stand on the plaza: a small round stage under a striped
## canopy, with instruments left out and the songbook on a lectern. Walk up and
## press E to choose the town's music (SongbookMenu). Essentials adds it.

const AT := Vector2(6, -80)          # by the end of Lantern Way, clear of the lines people walk
const YAW := -90.0                   # degrees; the open side faces the street

const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const TITLE := "The Players' Stand"
const R := 2.3
const FLOOR := 0.42

var menu: SongbookMenu


func _ready() -> void:
	name = "PlayersStand"
	var hosts := get_parent().get_node_or_null("OutpostHosts")
	var town: TownBuilder = hosts.town() if hosts else null
	if town == null:
		return
	global_position = Vector3(AT.x, town._gy(AT.x, AT.y), AT.y)
	rotation_degrees.y = YAW
	_build()
	hosts.add_interaction(func() -> Vector3: return to_global(Vector3(0, 0, R + 0.9)), 2.4,
		func() -> String: return "Choose the town's music", func() -> void: menu.open(true),
		func() -> bool: return is_instance_valid(menu) and menu.can_open(true))


func _build() -> void:
	var tm := TownMesh.new()
	# the stage: a stone foot, a plank floor, one step up at the front
	tm.cyl(Vector3(0, -0.5, 0), R + 0.12, 0.5 + FLOOR - 0.1, "stone_warm", 20, -1.0, true)
	tm.cyl(Vector3(0, FLOOR - 0.1, 0), R, 0.1, "boards", 20)
	tm.hewn(Vector3(0, 0.1, R + 0.28), Vector3(1.5, 0.22, 0.5), "stone_warm")
	# posts, rail and canopy
	var tops := []
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0 - PI / 2.0
		var p := Vector3(cos(a), 0, sin(a)) * (R - 0.16)
		tm.cyl(p + Vector3(0, FLOOR, 0), 0.065, 2.35, "timber", 8, 0.05, true)
		tops.append(p + Vector3(0, FLOOR + 2.3, 0))
	for i in 6:
		var a: Vector3 = tops[i]
		var b: Vector3 = tops[(i + 1) % 6]
		tm.tube([a, b], [0.045, 0.045], "timber", 6)
		if (a + b).z < R * 0.8:      # a rail everywhere but the front
			var low := Vector3(0, -1.55, 0)
			tm.tube([a + low, (a + b) * 0.5 + low - Vector3(0, 0.05, 0), b + low], [0.03, 0.03, 0.03], "rope", 6)
	_canopy(tm, FLOOR + 2.3)
	# what they play
	F.stool(tm, Vector3(-0.95, FLOOR, -0.55))
	F.stool(tm, Vector3(0.75, FLOOR, -0.95))
	W.lute(tm, Vector3(-1.45, FLOOR + 0.02, -1.0), 55, 14)
	for d: Array in [[Vector3(0.05, FLOOR, -1.35), 0.36, 0.5, "cloth_red"], [Vector3(1.45, FLOOR, -0.35), 0.25, 0.62, "cloth_blue"]]:
		_drum(tm, d[0], d[1], d[2], d[3])
	_harp(tm, Vector3(-0.35, FLOOR, -0.35))
	W.candle_stand(tm, Vector3(1.0, FLOOR, 0.75), 1.25)
	# the songbook, open on its lectern beside the step
	var l := Vector3(-1.05, FLOOR, 1.35)
	tm.cyl(l, 0.2, 0.05, "wood_dark", 10)
	tm.cyl(l, 0.045, 0.98, "wood_dark", 8)
	tm.push_at(l + Vector3(0, 1.02, 0), 0.0, Vector3(28, 0, 0))
	tm.box(Vector3.ZERO, Vector3(0.56, 0.035, 0.42), "wood", Vector3.ZERO, false)
	W.open_book(tm, Vector3(0, 0.02, 0), 0, 1.1, "book_red")
	tm.pop()
	tm.commit(self, "Stand", true, 0.0)
	# its name over the step
	var sign_at := Vector3(0, FLOOR + 2.02, R - 0.1)
	Carving.place(Carving.board(self, Transform3D(Basis(), sign_at), Vector3(2.0, 0.34, 0.07), TITLE), TITLE, global_position)
	TownFx.light(self, Vector3(0, FLOOR + 1.9, 0), Color(1.0, 0.76, 0.46), 1.1, 7.0)


## Twelve gores of cloth, crimson and cream, with a scalloped edge.
func _canopy(tm: TownMesh, y: float) -> void:
	var tip := Vector3(0, y + 1.25, 0)
	var out := R + 0.35
	var n := 12
	for i in n:
		var mat := "cloth_red" if i % 2 == 0 else "cloth_cream"
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var rim := [Vector3(cos(a0) * out, y, sin(a0) * out), Vector3(cos(a1) * out, y, sin(a1) * out)]
		var mid := []
		for k in 2:
			mid.append(Vector3(rim[k].x * 0.45, y + 0.5, rim[k].z * 0.45))
		tm.tri(tip, mid[1], mid[0], mat)
		tm.quad(mid[1], rim[1], rim[0], mid[0], mat)
		tm.tri(tip, mid[0], mid[1], mat)                 # seen from the stage too
		tm.quad(mid[0], rim[0], rim[1], mid[1], mat)
		var drop: Vector3 = (rim[0] + rim[1]) * 0.5 - Vector3(0, 0.34, 0)
		tm.quad(rim[1], rim[1] - Vector3(0, 0.16, 0), rim[0] - Vector3(0, 0.16, 0), rim[0], mat)
		tm.quad(rim[0], rim[0] - Vector3(0, 0.16, 0), rim[1] - Vector3(0, 0.16, 0), rim[1], mat)
		tm.tri(rim[1] - Vector3(0, 0.16, 0), drop, rim[0] - Vector3(0, 0.16, 0), mat)
		tm.tri(rim[0] - Vector3(0, 0.16, 0), drop, rim[1] - Vector3(0, 0.16, 0), mat)
	tm.cyl(tip - Vector3(0, 0.1, 0), 0.05, 0.3, "timber", 8)
	tm.blob(tip + Vector3(0, 0.26, 0), Vector3(0.11, 0.11, 0.11), "brass", 10, 6)


func _drum(tm: TownMesh, at: Vector3, rad: float, h: float, mat: String) -> void:
	tm.lathe(at, [Vector2(rad * 0.94, 0), Vector2(rad, 0.03), Vector2(rad * 1.04, h * 0.5), Vector2(rad, h - 0.03), Vector2(rad * 0.94, h)], 16, mat)
	tm.cyl(at + Vector3(0, h - 0.005, 0), rad * 0.95, 0.02, "parchment", 16)
	for y in [0.03, h - 0.05]:
		var ring := []
		for k in 17:
			ring.append(at + Vector3(cos(TAU * k / 16.0) * (rad + 0.01), y, sin(TAU * k / 16.0) * (rad + 0.01)))
		var radii := []
		radii.resize(17)
		radii.fill(0.018)
		tm.tube(ring, radii, "wood_dark", 5)


## A knee-high folk harp, strings and all.
func _harp(tm: TownMesh, at: Vector3) -> void:
	tm.push_at(at, 35)
	var foot := Vector3(-0.28, 0.06, 0)
	var top := Vector3(0.3, 1.12, 0)
	tm.tube([foot, Vector3(0.02, 0.55, 0), top], [0.1, 0.085, 0.05], "wood", 8)                                     # soundbox
	tm.tube([top, Vector3(0.02, 1.2, 0), Vector3(-0.25, 1.06, 0), Vector3(-0.5, 1.22, 0)], [0.045, 0.05, 0.05, 0.04], "wood_dark", 8)   # neck
	tm.tube([Vector3(-0.5, 1.22, 0), Vector3(-0.6, 0.72, 0), foot + Vector3(-0.04, 0.02, 0)], [0.04, 0.045, 0.05], "wood_dark", 8)        # pillar
	for k in 11:
		var t := (k + 1) / 12.0
		var lo := foot.lerp(top, t * 0.92)
		var hi := Vector3(lerpf(-0.46, 0.24, t), 1.14 - 0.06 * sin(t * PI), 0)
		tm.tube([lo, hi], [0.004, 0.004], "brass", 3)
	tm.box(Vector3(-0.27, 0.03, 0), Vector3(0.34, 0.06, 0.3), "wood_dark", Vector3.ZERO, false)
	tm.pop()

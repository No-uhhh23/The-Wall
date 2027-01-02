extends RefCounted
## What stands at the Duel Ring besides its sculpted floor and dragons (duel_arena.gd): what one walks on there, and the
## four tall banners at its two ways in. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const Arena := preload("res://scripts/outpost/town/duel_arena.gd")


static func draw(tm: TownMesh, h: Callable) -> void:
	tm.push(Transform3D(Basis(), Vector3(Arena.AT.x, Arena.rim(h), Arena.AT.y)))
	_solid(tm)
	for k in 4:
		_pole(tm, Arena.banner(k), k)      # (the cloth moves: Arena)
	tm.pop()


## The floor, and the steps as a slope: nobody stubs a toe, and nobody thrown against them is stuck.
static func _solid(tm: TownMesh) -> void:
	var floor_ := -Arena.DEEP + Arena.LIP
	tm.add_shape(TownMesh.cyl_shape(11.15, 0.6), Transform3D(Basis(), Vector3(0, floor_ - 0.3, 0)), "ancient")
	const N := 36
	var run := 1.35
	var lean := atan2(Arena.DEEP, run)
	for k in N:
		var out := Basis(Vector3.UP, -TAU * k / N)
		var b := out * Basis(Vector3.BACK, lean)
		var mid := out * Vector3(10.98 + run * 0.5, floor_ + Arena.DEEP * 0.5, 0)
		tm.add_shape(TownMesh.box_shape(Vector3(run / cos(lean) + 0.02, 0.4, TAU * 12.5 / N + 0.1)), Transform3D(b, mid - b.y * 0.2), "ancient")
		tm.add_shape(TownMesh.box_shape(Vector3(1.15, 0.4, TAU * 13.5 / N + 0.1)), Transform3D(out, out * Vector3(12.33 + 0.575, Arena.LIP - 0.2, 0)), "ancient")
	for k in 8:
		var a := deg_to_rad(22.5 + 45.0 * k)
		tm.add_shape(TownMesh.cyl_shape(0.82, 4.4), Transform3D(Basis(), Vector3(cos(a) * Arena.POSTS, 1.7, sin(a) * Arena.POSTS)), "timber")
	var fell := deg_to_rad(22.5 + 45.0 * 5)      # the head that lies beside its post
	var turned := Basis(Vector3.UP, PI - fell)
	tm.add_shape(TownMesh.cyl_shape(0.62, 1.1), Transform3D(Basis(), Vector3(cos(fell) * Arena.POSTS, 0.55, sin(fell) * Arena.POSTS) + turned * Vector3(-0.25, 0, 1.6)), "timber")


## A young tree, its bark off, a yard lashed across for the cloth.
static func _pole(tm: TownMesh, p: Vector3, n: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 9200 + n
	var top := p + Vector3(0, 7.4, 0)
	Stall.pole(tm, p + Vector3(0, -0.3, 0), top, 0.13, 0.06, r, "timber_old", 3.0)
	for k in 6:
		var a := TAU * k / 6.0
		Stones.block(tm, p + Vector3(cos(a) * 0.27, 0.08, sin(a) * 0.27), Vector3(0.28, 0.34, 0.27), "ancient_cut", Vector3(r.randf_range(-8, 8), rad_to_deg(-a), 9), 3, 0.07)
	var yard := p + Vector3(0, 7.0, 0)
	var along := Vector3(-p.z, 0, p.x).normalized()
	Stall.pole(tm, yard - along * 0.95, yard + along * 0.95 + Vector3(0, 0.05, 0), 0.045, 0.035, r, "timber_old", 1.0)
	Stall.lash(tm, yard, Vector3.UP, 0.085, r, 4)
	tm.add_shape(TownMesh.cyl_shape(0.2, 3.0), Transform3D(Basis(), p + Vector3(0, 1.5, 0)), "timber")

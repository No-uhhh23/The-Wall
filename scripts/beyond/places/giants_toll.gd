extends "res://scripts/beyond/places/stead.gd"
## The Giant's Toll: two standing stones, a tree trunk across the road between them, and
## an open hand of stone as big as a cart. The one who sat here has been gone for ages.
## The hand still closes.

const GAP := 4.6

var _bar: Node3D
var _paid := -1.0


func tint() -> Dictionary:
	return {"stone_a": Color(0.55, 0.54, 0.50), "stone_b": Color(0.40, 0.41, 0.41), "stone_c": Color(0.66, 0.63, 0.56)}


func draw() -> void:
	# the stones: two old giants of rock with a lintel that only one of them still holds
	for sx: float in [-1.0, 1.0]:
		k.pole_shape(k._at(sx * (GAP + 2.1), 0.0), k._at(sx * (GAP + 2.4), 0.0, 9.0), 1.3)
		k.stones.heap(Vector2(sx * (GAP + 2.0), 0.0), 3.0, 14, 0.9, 0.3, 0.7, 1.0, 0.0)
	# the lintel, fallen, broken in two on the far side
	k.stones.put("field", k._at(8.2, -7.5, 1.0), Vector3(9.5, 2.4, 2.6), Kit.Loose.turned(4, 62, 7), 0.75, 0.4)
	k.stones.put("field", k._at(12.4, -13.0, 0.8), Vector3(5.2, 2.3, 2.5), Kit.Loose.turned(-6, 30, -11), 0.75, 0.4)
	k._box_shape(k._at(8.2, -7.5, 1.0), Vector3(9.3, 2.3, 2.5), "stone", Kit.Loose.turned(4, 62, 7))
	k._box_shape(k._at(12.4, -13.0, 0.8), Vector3(5.0, 2.2, 2.4), "stone", Kit.Loose.turned(-6, 30, -11))
	# his fence: whole boulders set in a row, each one somebody's morning's work
	for sx: float in [-1.0, 1.0]:
		for i in 7:
			var x := sx * (10.6 + i * 3.1)
			var s := rng.randf_range(2.2, 3.4) * (1.0 - i * 0.05)
			var z := 0.6 * sin(i * 1.7 + sx)
			k.stones.put("round" if i % 2 else "field", k._at(x, z, s * 0.30), Vector3(s * 1.15, s * 0.95, s), Kit.Loose.turned(rng.randfn(0, 8), rng.randf() * 360, rng.randfn(0, 8)), 0.6, 0.4)
			k._box_shape(k._at(x, z, s * 0.3), Vector3(s, s * 0.85, s * 0.8), "stone")
	# his stool and table: a stump three men could dance on, a slab with a dish and a loaf of stone
	var st := k._at(-13.5, 8.5, -0.3)
	k.tm.lathe(st, [Vector2(2.5, -0.4), Vector2(2.1, 0.4), Vector2(1.75, 1.2), Vector2(1.7, 2.5), Vector2(1.6, 2.62)], 22, "great_bark")
	k._sawn(k.tm, st + Vector3(0, 2.62, 0), Vector3.UP, 1.62, 22)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		k.tm.tube([st + d * 1.5 + Vector3(0, 0.9, 0), st + d * 2.6 + Vector3(0, 0.25, 0), st + d * 3.7 + Vector3(0, -0.25, 0)], [0.55, 0.34, 0.1], "great_bark", 8)
	k.tm.add_shape(TownMesh.cyl_shape(1.7, 3.0), Transform3D(Basis(), st + Vector3(0, 1.2, 0)), "wood")
	k.ladder(k._at(-11.0, 9.6), st + Vector3(1.55, 2.7, 0.35), 0.5)
	# somebody of our size has sat up here since: a blanket, a bottle, a view of the road
	Kit.TownWares.bedroll(k.fine, st + Vector3(-0.5, 2.64, 0.2), 40.0)
	Kit.TownWares.bottle(k.fine, st + Vector3(0.5, 2.64, -0.5))
	Kit.TownWares.ledger(k.fine, st + Vector3(0.45, 2.64, 0.4), 30.0, rng)
	# his mug, tipped over; one can sleep in it
	var mug := k._at(-19.0, 3.5, 1.15)
	k.into(mug, 35.0, Vector3(0, 0, 84.0))
	k.tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(1.25, 0.0), Vector2(1.32, 0.2), Vector2(1.18, 1.4), Vector2(1.28, 2.75), Vector2(1.30, 2.85), Vector2(1.12, 2.85), Vector2(1.04, 2.7), Vector2(1.0, 0.35), Vector2(0, 0.30)], 24, "clay")
	k.tm.tube([Vector3(-1.15, 2.2, 0), Vector3(-1.9, 2.35, 0), Vector3(-2.15, 1.5, 0), Vector3(-1.85, 0.8, 0), Vector3(-1.15, 0.7, 0)], [0.22, 0.22, 0.21, 0.20, 0.22], "clay", 9)
	k.tm.box(Vector3(0.8, 1.6, 0), Vector3(0.1, 1.9, 1.3), "straw", Vector3.ZERO, false)
	k.out()
	for i in 5:
		k._box_shape(mug + Kit.Loose.turned(0, 35, 0) * Vector3(-1.4, 1.0 * sin(i * 1.257), 1.1 * cos(i * 1.257)), Vector3(2.7, 0.7, 0.7), "stone", Kit.Loose.turned(0, 35, 0))
	# the hand: a wrist out of the turf, the palm up, coins worn into the lines of it
	k.stones.heap(Vector2(6.8, 4.6), 2.0, 16, 0.9, 0.35, 0.6)
	Kit.TownWares.coin_heap(k.fine, HAND + Vector3(0.0, 1.55, 0.0) + Vector3(0, k._g(HAND.x, HAND.z), 0), 0.42, rng, "copper_old")
	Kit.TownWares.coins(k.fine, HAND + Vector3(0.35, 1.62, 0.45) + Vector3(0, k._g(HAND.x, HAND.z), 0), rng, 3, "gold")
	# where the road goes through, and the ruts that stop at the trunk
	k.stones.pave(range(26).map(func(i: int) -> Vector2: return Vector2(0.7 * sin(i * 0.35), 15.0 - i * 1.15)), func(_t: float) -> float: return 4.2, func(t: float) -> float: return 0.22 + 0.25 * absf(t - 0.5), 1.35)
	# the post the trunk turns on, its weight a boulder in a net
	var p := k._at(-GAP + 0.5, 2.6, -0.7)
	k.pole(p, p + Vector3(0, 3.0, 0), 0.42, 0.36, "timber_old", null, 11, 0.01)
	var f := k._at(GAP - 0.4, 2.6, -0.7)
	k.pole(f + Vector3(0, 0, -0.45), f + Vector3(0, 2.6, -0.42), 0.26, 0.22, "timber_old", null, 10, 0.02)
	k.pole(f + Vector3(0, 0, 0.45), f + Vector3(0, 2.6, 0.42), 0.26, 0.22, "timber_old", null, 10, 0.02)
	k._grow(Vector3(0, 0, 0), 13.0, 10)


const HAND := Vector3(7.6, 0.0, 6.6)


func dress() -> void:
	_bar = piece("Bar", k._at(-GAP + 0.5, 2.6, 1.75), func() -> void:
		k.trunk(Vector3(-2.9, -0.06, 0), Vector3(GAP * 2.0 - 0.2, 0.08, 0), 0.50, 0.62)
		k.tm.tube([Vector3(0, 0, -0.75), Vector3(0, 0, 0.75)], [0.16, 0.16], "iron_rust", 9)
		for x: float in [-0.35, 0.35]:
			k.tm.lathe(Vector3(x, 0, 0), [Vector2(0.52, 0)], 3, "iron_rust")
		for i in 3:
			k.rope(Vector3(-2.3 + i * 0.15, 0.3, -0.45 + i * 0.45), Vector3(-2.3, -0.75, -0.3 + i * 0.3), 0.0, 0.05, "rope", false)
		k.tm.blob(Vector3(-2.3, -1.05, 0), Vector3(0.62, 0.5, 0.6), "boulder", 12, 8)
		k.flags.streamer(Vector3(6.6, 0.1, 0.5), Vector3(0.2, -1, 0.1), 1.0, 0.3, Kit.Flags.RUST, true))
	var bar := CapsuleShape3D.new()
	bar.radius = 0.5
	bar.height = 9.0
	body_of(bar, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(4.2, 0, 0)), _bar)
	var h := HAND + Vector3(0, k._g(HAND.x, HAND.z), 0)
	var rock := stone("toll_rock", Color(0.62, 0.59, 0.53), Color(0.44, 0.43, 0.40), Color(0.42, 0.50, 0.26), 0.55, 0.6)
	for sx: float in [-1.0, 1.0]:      # the print of his hand is in the left one, as high as he could be bothered
		carved("far_toll_stone0" if sx < 0.0 else "far_toll_stone1", rock, Transform3D(Basis(Vector3.UP, PI - 0.12 * sx), k._at(sx * (GAP + 1.9), 0.0, -0.3)), 1400.0)
	carved("far_toll_hand", rock, Transform3D(Basis(Vector3.UP, PI + 0.5).scaled(Vector3.ONE * 1.55), h + Vector3(0, 0.45, 0)))
	use_spot(h + Vector3(0, 1.4, 1.6), 3.2, func() -> String: return "" if _paid >= 0.0 else "Pay the giant one coin", func() -> void:
		var purse := get_node_or_null("/root/PlayerData")
		if purse and purse.has_method("spend_gold") and not purse.spend_gold(1):
			say("The hand waits. It has more time than you.")
			return
		_paid = 0.0
		sound("stone_drag", h, 2.0, 0.7, 70.0))


func tick(delta: float, _d: float) -> void:
	if _bar == null or _paid < 0.0 or _paid > 9.0:
		return
	var was := _paid
	_paid += delta
	_bar.rotation.z = 1.12 * smoothstep(1.2, 6.0, _paid) + 0.03 * sin(_paid * 6.0) * exp(-absf(_paid - 6.0) * 2.0)
	if was < 1.2 and _paid >= 1.2:
		hear("hull_creak", _bar.position, 3.0, 0.6, 90.0)
	if was < 6.0 and _paid >= 6.0:
		shake(0.2, 40.0)
		sound("stone_fall", _bar.position, 0.0, 0.6, 80.0)
		chest(k._at(-19.8, 6.6, 0.0), 2, 35.0)
		say("The trunk goes up. There is nobody behind the stones, and nobody under the hand. Far off, something large settles back into sleep, paid.", 7.0)

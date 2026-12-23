extends SceneTree
## Headless check of arrows: spent per shot by the player's bow and crossbow,
## nothing to shoot when they run out, bought for 1 gold, first ones free, kept
## on death, old saves. ~20 s.
##   godot --headless --fixed-fps 60 --path . --script res://tests/arrows_test.gd

const A := PlayerData.ARROW

var fails := 0
var checks := 0
var notices: Array = []


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _init() -> void:
	_run.call_deferred()


func _fresh() -> void:
	SaveGame.new_game("metal", "male")
	PlayerData.started = false
	PlayerData.ensure_started()


func _have(n: int) -> void:
	PlayerData.remove_item(A, PlayerData.count_of(A))
	if n > 0:
		PlayerData.add_item(A, n)


func _run() -> void:
	Combat.events.notice.connect(func(t: String) -> void: notices.append(t))
	_first_ones()
	_shops()
	_falling()
	await _shooting()
	print("%d checks, %d failed" % [checks, fails])
	OS.kill(OS.get_process_id()) if fails == 0 else quit(1)


func _first_ones() -> void:
	_fresh()
	ok(PlayerData.count_of(A) == 0, "a sword needs no arrows")
	PlayerData.add_item(&"light_crossbow")
	ok(PlayerData.count_of(A) == PlayerData.FIRST_ARROWS, "the first crossbow brings arrows")
	PlayerData.add_item(&"yew_longbow")
	ok(PlayerData.count_of(A) == PlayerData.FIRST_ARROWS, "only the first")
	ok(PlayerData.bag.filter(func(e): return e.id == A).size() == 1, "arrows are one stack")
	# A save from before arrows, bow in hand; loaded again it gets no more.
	for spot: String in ["hand", "slot", "bag"]:
		var d := PlayerData.to_dict()
		d.erase("arrows_given")
		d.bag = [{"id": &"yew_longbow", "count": 1}] if spot == "bag" else []
		d.equipment = {"main_hand": &"yew_longbow"} if spot == "hand" else {}
		d.outfits = {"arms": 1}
		d.weapon_sets = [{}, {"main_hand": &"yew_longbow"} if spot == "slot" else {}]
		PlayerData.from_dict(d)
		ok(PlayerData.count_of(A) == PlayerData.FIRST_ARROWS, "an old save with a bow in the %s gets arrows" % spot)
		_have(0)
		PlayerData.from_dict(PlayerData.to_dict())
		ok(PlayerData.count_of(A) == 0, "but once")


func _shops() -> void:
	_fresh()
	var sellers: Array = [ShopCatalog.get_shop("fletcher"), ShopCatalog.get_shop("stall_bolts")]
	for k: String in ["rush_sole", "kiln_tongs", "good_measure"]:
		var s: Dictionary = load("res://scripts/beyond/towns/town_folk.gd").SHOPS[k].duplicate()
		s["id"] = k
		s["keeper"] = k
		sellers.append(s)
	for s: Dictionary in sellers:
		PlayerData.gold = 100
		_have(0)
		var w := ShopCatalog.wares(s).filter(func(e): return e.id == A)
		ok(w.size() == 1 and w[0].count >= 200, "%s has arrows" % s.id)
		ok(ShopCatalog.wares(s).size() > 3, "%s still has its other wares" % s.id)
		ok(ShopCatalog.buy(s, A, 20) == "" and PlayerData.gold == 80 and PlayerData.count_of(A) == 20, "%s: 20 arrows for 20 gold" % s.id)
		ok(ShopCatalog.sell_price(s, PlayerData.item(A)) == 0, "%s does not buy them back" % s.id)
	PlayerData.gold = 0
	ok(ShopCatalog.buy(sellers[0], A, 1) != "", "no gold, no arrows")


func _falling() -> void:
	_fresh()
	_have(12)
	PlayerData.add_item(&"boar_hide", 2)
	var me := CharacterBody3D.new()
	var pc := Node.new()
	pc.name = "PlayerController"
	me.add_child(pc)
	root.add_child(me)
	Combat.take_all_loot(me)
	ok(PlayerData.count_of(A) == 12 and PlayerData.count_of(&"boar_hide") == 0, "arrows stay on you when you fall")
	me.free()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame



func _shooting() -> void:
	_fresh()
	var holder := Node3D.new()
	root.add_child(holder)
	current_scene = holder
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	holder.add_child(ground)
	var player: CharacterBody3D = load("res://scenes/characters/player.tscn").instantiate()
	holder.add_child(player)
	var c := Combatant.attach(player)
	await _frames(20)
	player.get_node("PlayerCombatInput").set_physics_process(false)      # the test pulls the trigger
	var shot := [0]
	c.struck.connect(func(_m): shot[0] += 1)

	c.equip(WeaponData.make("bow"))
	_have(2)
	for want: int in [1, 0]:
		c.hold_attack = true
		await _frames(100)
		ok(c.state == Combatant.State.DRAW and PlayerData.count_of(A) == want + 1, "drawing costs nothing yet")
		c.hold_attack = false
		await _frames(60)
		ok(PlayerData.count_of(A) == want and shot[0] == 2 - want, "a loosed arrow is gone (%d left)" % PlayerData.count_of(A))
	notices.clear()
	c.hold_attack = true
	await _frames(60)
	ok(c.state == Combatant.State.IDLE and shot[0] == 2, "an empty quiver: the bow is not drawn")
	ok(notices.size() == 1 and "out of arrows" in notices[0], "said once: %s" % [notices])
	c.hold_attack = false
	await _frames(5)

	shot[0] = 0
	c.equip(WeaponData.make("crossbow"))
	c.loaded = true
	_have(1)
	c.want_light = true
	await _frames(90)
	ok(shot[0] == 1 and PlayerData.count_of(A) == 0, "the crossbow shoots its last")
	await _frames(240)
	ok(not c.loaded and c.state == Combatant.State.IDLE, "nothing to wind it with")
	c.want_light = true
	await _frames(30)
	ok(shot[0] == 1, "and nothing to shoot")
	_have(11)
	await _frames(400)
	ok(c.loaded, "new arrows: it is wound again")
	notices.clear()
	c.want_light = true
	await _frames(30)
	ok(shot[0] == 2 and PlayerData.count_of(A) == 10 and notices.any(func(t): return "10 arrows left" in t), "told when few are left")

	# Everybody else shoots for free.
	var npc := CharacterBody3D.new()
	holder.add_child(npc)
	npc.global_position = Vector3(30, 0, 30)
	var n := Combatant.attach(npc)
	ok(n.has_arrows(), "others never run out")
	n._use_arrow()
	ok(PlayerData.count_of(A) == 10, "and don't use yours")

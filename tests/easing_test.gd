extends SceneTree
## The step from the tame first land to the open one (levels 4 to 8 near the first gate): what may stand there, and
## the one line that says experience now has to be carried home. About 20 s:
##   godot --headless --fixed-fps 60 --path . --script res://tests/easing_test.gd

const NEAR := 319.0
var fails := 0
var strikes := 0


## What SkillCaster knows the land beyond by.
class Beyond extends Node3D:
	func spawn_position() -> Vector3:
		return Vector3.ZERO


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_land()
	await _line()
	print("easing_test: %d failed" % fails)
	OS.kill(OS.get_process_id())


func _land() -> void:
	var gate: Vector2 = BeyondTravel.SPAWNS[GateLocks.FIRST_GATE].xz
	var near := gate + Vector2(NEAR, 0)
	var far := gate + Vector2(NEAR + 2.0, 0)
	var last := 0.0
	for lv in range(1, EconomyBalance.OPEN_LEVEL + 1):
		var limit := EconomyBalance.threat_limit(near, lv)
		ok(limit > last, "level %d: more may stand there than before (%s)" % [lv, limit])
		last = limit
	var wolves: Array = [&"rimefang_wolf", &"rimefang_wolf", &"rimefang_wolf", &"rimefang_wolf"]
	var small: Array = []
	small.resize(5)
	small.fill(&"frostwisp")
	var sizes := {4: [4, 5], 5: [2, 3], 6: [2, 3], 7: [3, 3], 8: [4, 5]}
	for lv: int in sizes:
		var got := [EconomyBalance.fair_pack(wolves, near, lv).size(), EconomyBalance.fair_pack(small, near, lv).size()]
		ok(got == sizes[lv], "level %d: of 4 wolves and 5 wisps come %s" % [lv, got])
	ok(EconomyBalance.fair_pack(wolves, far, 5).size() == 4 and EconomyBalance.threat_limit(far, 5) == INF, "farther out nothing holds back at level 5")
	ok(EconomyBalance.fair_pack([&"glassblade_mantis", &"glassblade_mantis"], near, 7).size() == 1, "mantises come one at a time")
	ok(EconomyBalance.fair_pack([&"crag_sentinel"], near, 5).size() == 1, "a pack is never empty")
	var calm := range(1, 10).map(func(lv: int) -> bool: return EconomyBalance.is_calm_area(near, lv))
	ok(calm == [true, true, true, true, true, true, false, false, false], "no elites and warbands there before level %d" % EconomyBalance.ELITE_LEVEL)
	ok(not EconomyBalance.is_calm_area(far, 5), "farther out they are about from level 5 on")


## The game sends attackers into any land beyond the Wall, this one too: none may end the test.
func _tick(n: int) -> void:
	for i in n:
		for stranger: Node in get_nodes_in_group("damageable"):
			if stranger is CharacterBody3D and not stranger.is_in_group("players"):
				stranger.queue_free()
		await physics_frame


func _line() -> void:
	SaveGame.new_game("metal", "male")
	root.get_node("Journey").finish_intro()
	PlayerData._start_fresh(0)
	PlayerData.started = true
	Tips.reset()
	PlayerData.skill_points = 0
	var world := Beyond.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(200, 1, 200)
	ground.add_child(shape)
	ground.position.y = -0.5
	world.add_child(ground)
	var p: Node3D = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	var hud: Node = load("res://scripts/essentials/essentials_hud.gd").new()
	hud.player = p
	hud.controller = p.get_node("PlayerController")
	world.add_child(hud)
	root.get_node("Essentials").hud = hud
	Combat.health_of(p).invulnerable = true
	await _tick(40)
	var caster: SkillCaster = p.get_node_or_null("SkillCaster")
	if caster:
		caster.free()
	caster = SkillCaster.new()
	caster.name = "SkillCaster"
	p.add_child(caster)
	await _tick(20)
	var c: Combatant = p.get_node("Combatant")
	Combat.events.hit_landed.connect(func(_by: Variant, whom: Variant, _much: Variant, _how: Variant) -> void: strikes += int(whom == p))
	ok(caster.find_children("*", "CarryHome", true, false).size() == 1, "somebody watches for the moment")
	PlayerData.level = 4
	PlayerData.carried_xp = 60      # a wonder, found early
	await _tick(60 * 6)
	ok(not Tips.seen("carry_home"), "level 4: nothing is said")
	PlayerData.level = 5
	PlayerData.carried_xp = 0
	await _tick(60 * 6)
	ok(not Tips.seen("carry_home"), "level 5, nothing carried yet: nothing is said")
	PlayerData.add_xp(30, true)
	var fought := 0
	for i in 60 * 6:
		c._last_action_msec = Combat.now_msec()
		await _tick(1)
		fought += int(c.in_combat())
	ok(fought > 300 and not Tips.seen("carry_home"), "in a fight: it waits (%d of 360 steps fighting)" % fought)
	var t := 0.0
	while not Tips.seen("carry_home") and t < 60.0:
		await _tick(30)
		t += 0.5
	await _tick(60)
	ok(hud.tip_visible() and "bring it home" in hud._tip_body.text, "%.1f s after it: %s" % [t, hud._tip_body.text])
	hud._tip_body.text = ""
	PlayerData.add_xp(30, true)
	await _tick(60 * 25)
	ok(hud._tip_body.text == "", "it is said once")
	Tips.reset()
	PlayerData.level = 12
	caster.find_children("*", "CarryHome", true, false)[0].set_process(true)
	await _tick(60 * 6)
	ok(hud._tip_body.text == "", "an older hero is not told")
	ok(strikes == 0, "nobody disturbed it (%d blows)" % strikes)

extends "res://tests/press_blow_test.gd"
## Clicking as fast as a new player does must not take the roll away, and whatever is refused for lack of breath says so.
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path . --script res://tests/winded_test.gd
## [-- --count] only prints the numbers, to compare with another version.

const KINDS := ["dagger", "sword", "hammer"]
var counting := false


func _all() -> void:
	counting = "--count" in OS.get_cmdline_user_args()
	for every: int in [12, 20]:
		for kind: String in ["dagger", "hammer"]:
			await _escapes(kind, every)
	if not counting:
		await _signs()
	for every: int in [12, 20]:
		for kind: String in KINDS:
			print("      %s, %d clicks a second: %d blows in 20 s" % [kind, 60 / every, await _clicking(kind, every, 3, 1200)])
	for kind: String in KINDS:
		print("      %s, held for heavy blows: %d in 20 s" % [kind, await _clicking(kind, 60, 30, 1200)])


## Clicks for `ticks`; gives back the blows.
func _clicking(kind: String, every: int, held: int, ticks: int) -> int:
	await _fresh(kind)
	for i in ticks:
		if i % every == 0:
			_down()
		elif i % every == held:
			_up()
		await _tick()
	_up()
	return blows.size()


## One roll, 4 to 8 s into it, 24 times over.
func _escapes(kind: String, every: int) -> void:
	var came := 0
	var slowest := 0
	for n in 24:
		await _clicking(kind, every, 3, 240 + n * 10)
		c.want_dodge = true
		for i in 60:
			await _tick()
			if c.state == Combatant.State.DODGE:
				came += 1
				slowest = maxi(slowest, i)
				break
		await _tick(30)
	print("      %s, %d clicks a second: %d of 24 rolls, the slowest after %d ticks" % [kind, 60 / every, came, slowest])
	if not counting:
		_check(came == 24, "%s: every roll comes at %d clicks a second (%d of 24)" % [kind, 60 / every, came])


## The bar and the breath: at the first refusal, not at every click after it.
func _signs() -> void:
	var at: Array = []
	c.winded.connect(func() -> void: at.append(clock))
	await _fresh("dagger")
	at.clear()
	var dry := -1
	for i in 900:
		if i % 12 == 0:
			_down()
		elif i % 12 == 3:
			_up()
		await _tick()
		if dry < 0 and c.stamina <= Combatant.LAST_BREATH:
			dry = clock
	_up()
	_check(not at.is_empty() and at[0] - dry <= 14, "winded: the first refused click says so at once (dry at %d, said at %s)" % [dry, at.slice(0, 1)])
	var near := 9999
	for i in range(1, at.size()):
		near = mini(near, at[i] - at[i - 1])
	_check(near >= 120, "winded: then not at every click (%d times in 15 s, %d ticks apart at least)" % [at.size(), near])
	var bar: Control = p.get_node("PlayerCombatInput").hud._st
	await _tick(60)
	var rest := bar.position.x
	await _fresh("dagger")
	c.stamina = 3.0
	c.want_dodge = true
	await _tick(2)
	_check(c.state == Combatant.State.DODGE, "winded: a roll goes on the last breath")
	await _tick(150)
	c.stamina = 0.0
	c._stamina_wait = 0.7
	at.clear()
	c.want_dodge = true
	await _tick(3)
	var moved := false
	for i in 40:
		moved = moved or absf(bar.position.x - rest) > 1.5
		await _tick()
	_check(at.size() == 1 and moved, "winded: a roll refused says so, and the bar shakes")
	await _tick(30)
	_check(absf(bar.position.x - rest) < 0.01, "winded: the bar is back where it was")
	# a guard can still be broken
	await _fresh("sword")
	c.stamina = 5.0
	Input.action_press("block")
	await _tick(20)
	c.defend(60.0, null, {"type": "blunt"})
	_check(c.stamina <= 0.0 and c.state == Combatant.State.STAGGER, "winded: a guard with little breath left breaks (%.0f, %d)" % [c.stamina, c.state])
	Input.action_release("block")
	await _tick(120)

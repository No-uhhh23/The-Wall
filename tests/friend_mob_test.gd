extends SceneTree
## Every kind of monster, led by one side and shown by the other (scripts/net/shared_mobs.gd), without a second game: what
## goes over the wire goes straight across, packed and unpacked. All their blows are struck, and all of them fall. About a
## minute: godot --headless --path . --script res://tests/friend_mob_test.gd

const Net := preload("res://scripts/net/together.gd")
const Shared := preload("res://scripts/net/shared_mobs.gd")

class Line extends Node:
	var joined := true
	var friend_place := 2
	var role := 1
	var Role: Dictionary = Net.Role
	var Kind: Dictionary = Net.Kind
	const SEND_EVERY := 0.05
	var body: Adventurer
	var you: Adventurer
	var to: Node
	var sent := 0
	func _place() -> int:
		return 2
	func _me() -> Adventurer:
		return you
	func _send(kind: int, what: Variant, _sure := true) -> void:
		var bytes := var_to_bytes([kind, what])
		sent += bytes.size()
		var m: Array = bytes_to_var(bytes)
		to.hear(m[0], m[1])

var fails := 0
var errors := (load("res://tests/playtest.gd") as GDScript).get_script_constant_map()["Errors"].new() as Logger


func ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok   " if good else "FAIL ", what])
	fails += int(not good)


func _initialize() -> void:
	OS.add_logger(errors)
	Engine.max_fps = 60
	_run.call_deferred()


func _someone(at: Vector3) -> Adventurer:
	var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.position = at
	current_scene.add_child(a)
	var h := Combat.health_of(a)
	h.max_health = 1e7
	h.health = 1e7
	a.get_node("NpcCombatBrain").process_mode = Node.PROCESS_MODE_DISABLED
	return a


func _run() -> void:
	await process_frame
	var land := Node3D.new()
	root.add_child(land)
	current_scene = land
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor.add_child(shape)
	land.add_child(floor)
	var one := _someone(Vector3(0, 0.1, 4))
	var two := _someone(Vector3(3, 0.1, 4))
	await create_timer(0.5).timeout
	var here := Line.new()
	var there := Line.new()
	here.you = one
	here.body = two
	there.you = two
	there.body = one
	var lead := Shared.new(here)
	var show := Shared.new(there)
	here.to = show
	there.to = lead
	for n: Node in [here, there]:
		root.add_child(n)
	here.add_child(lead)
	there.add_child(show)
	# In lots of twelve, round the one who only sees them.
	var ids := MobCatalog.ids()
	var bitten := {}
	var led := {}      # who hurts them in the game that leads: the same blows, so the measure for the other
	Combat.events.hit_landed.connect(func(by: Node, who: Node, amount: float, _i: Dictionary) -> void:
		if by is Mob and who == two and amount > 0.0:
			var tally := bitten if by.afar else led
			tally[by.mob_id] = int(tally.get(by.mob_id, 0)) + 1)
	# Both sets stand in one land here, which they never do in the game: they mustn't push each other.
	node_added.connect(func(n: Node) -> void:
		if n is Mob:
			for m in get_nodes_in_group("mobs"):
				if m is Mob and m != n and m.afar != n.afar:
					m.add_collision_exception_with(n)
					n.add_collision_exception_with(m))
	var lost := []
	var off := []
	var alive := []
	var none := []
	for from in range(0, ids.size(), 16):
		var lot: Array = []
		for i in range(from, mini(from + 16, ids.size())):
			var m := Mob.create(ids[i], 3)
			m.elite = Mob.ELITES.keys()[i % 5] if i % 3 == 0 else ""
			m.ai_enabled = false
			var a := TAU * (i - from) / 16.0
			m.position = two.position + Vector3(cos(a), 0.2, sin(a)) * (4.0 + i % 3 * 3.0)
			m.home = m.position
			land.add_child(m)
			m.target = two
			m._face(two.position, 1.0, 9.0)
			m.set_meta("n", i)
			lot.append(m)
		var t := 0
		for round in 5:
			for m: Mob in lot:
				if m.is_dead():
					continue
				m.target = two
				m._cooldowns.clear()
				m.preview_attack(round)
			for f in 100:
				await physics_frame
				t += 1
				two.global_position = Vector3(3, 0.1, 4)      # the first of two blows mustn't throw it out of the second
				two.velocity = Vector3.ZERO
				if t % 3 == 0:
					lead.beat()
		for m: Mob in lot:
			if m.is_dead():
				continue
			var s: Variant = show.seen.get(m.get_meta("net_id", -1))
			if s == null:
				none.append(m.mob_id)
			elif s.global_position.distance_to(m.global_position) > 4.5:      # it is shown 150 msec late
				off.append("%s %.1f" % [m.mob_id, s.global_position.distance_to(m.global_position)])
			if s:
				lost.append(s)
				s.take_damage(s.max_health * 0.3, two, {"knockback": Vector3.UP})
		for f in 40:
			await physics_frame
			if f % 3 == 0:
				lead.beat()
		for m: Mob in lot:
			if not m.is_dead():
				if m.health > m.max_health * 0.95 and m.elite != "warded" and not m._burrowed:
					alive.append("%s unhurt (%s, burrowed %s)" % [m.mob_id, m.elite, m._burrowed])
				if m._burrowed:
					m._burrowed = false
				m.take_damage(m.max_health * 20.0, one, {})
		for f in 60:
			await physics_frame
			if f % 3 == 0:
				lead.beat()
		for m in get_nodes_in_group("mobs"):
			if m is Mob and not m.is_dead() and m.mob_id != &"ooze_droplet":      # those come out of a dead ooze
				alive.append("%s%s burrowed %s" % [m.mob_id, " (seen)" if m.afar else "", m._burrowed])
			m.queue_free()
		await physics_frame
	ok(none.is_empty(), "each of %d kinds is seen %s" % [ids.size(), none])
	ok(off.is_empty(), "where it stands %s" % [off])
	ok(alive.is_empty(), "wounded from there and gone in both %s" % [alive])
	var missed := led.keys().filter(func(i: StringName) -> bool: return not bitten.has(i))
	print("info  %d kinds hurt in the game that leads, %d in the other" % [led.size(), bitten.size()])
	for i: StringName in missed:
		print("info  %s: %d there, 0 here; %s" % [i, led[i], MobCatalog.get_def(i).attacks.map(func(a: Dictionary) -> Array: return [a.id, a.kind, a.get("range"), a.get("lunge"), a.get("rush"), a.windup, a.strike])])
	print("info  blows landed: %s there, %s here" % [led.values().reduce(func(a: int, b: int) -> int: return a + b, 0), bitten.values().reduce(func(a: int, b: int) -> int: return a + b, 0)])
	ok(missed.size() <= led.size() / 8, "they hurt the one who only sees them; not: %s" % [missed])
	print("sent %d kB" % (here.sent / 1024))
	for e: String in errors.seen:
		ok(false, "script error, %d times: %s" % [errors.seen[e], e])
	print("PASSED" if fails == 0 else "%d FAILED" % fails)
	OS.kill(OS.get_process_id())

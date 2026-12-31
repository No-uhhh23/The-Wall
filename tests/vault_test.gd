extends SceneTree
## Getting on every mount and hopping off it (MountVault): no jumps in between, the keys wait, and nothing is left
## over when it is broken off half way. About 20 s:
##   godot --headless --fixed-fps 60 --path . --script res://tests/vault_test.gd

const Motions := preload("res://tests/cloth_motions.gd")
var fails := 0


func _ok(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func _initialize() -> void:
	_run.call_deferred()


## Until the vault is over: [seconds, the furthest the hips went in one frame].
func _watch(p: Adventurer) -> Array:
	var hips: Node3D = p.look.get_slot("hips")
	var was := hips.global_position
	var worst := 0.0
	var n := 0
	while p.look.vault and n < 200:
		await process_frame
		worst = maxf(worst, hips.global_position.distance_to(was))
		was = hips.global_position
		n += 1
	await process_frame
	return [n / 60.0, maxf(worst, hips.global_position.distance_to(was))]


func _run() -> void:
	var w := Motions.world(root)
	var from := [Vector3(-1.6, 0.02, 0.7), Vector3(1.8, 0.02, 0.2), Vector3(0.3, 0.02, -3.2), Vector3(-0.2, 0.02, 3.4)]
	var p: Adventurer
	var m: Mount
	for i in MountCatalog.MOUNTS.size():
		var info: Dictionary = MountCatalog.MOUNTS[i]
		p = Motions.person(w, "garb:metal:" + ("male" if i % 2 == 0 else "female"), "ride")
		Equipment.of(p).set_drawn(false)
		m = Mount.new()
		m.info = info
		m.player = p
		w.add_child(m)
		p.global_position = from[i % 4]
		for f in 12:
			await physics_frame
		m.ride(p)
		var on: Array = await _watch(p)
		var hips: Node3D = p.look.get_slot("hips")
		var high := hips.global_position.y - m.seat_y()
		var off_x := Vector2(hips.global_position.x, hips.global_position.z).distance_to(Vector2(m.global_position.x, m.global_position.z))
		_ok(on[0] > 0.5 and on[0] < 2.1 and on[1] < 0.16 and absf(high) < 0.3 and off_x < 0.3 and p.look.holds_reins != "",
			"%s: up in %.2f s, worst step %.2f m, hips %.2f m over the saddle" % [info.id, on[0], on[1], high])
		m.dismount()
		var off: Array = await _watch(p)
		_ok(off[0] > 0.4 and off[0] < 1.5 and off[1] < 0.16 and p.look.global_position.distance_to(p.global_position) < 0.05 and not p.look.seated,
			"%s: down in %.2f s, worst step %.2f m" % [info.id, off[0], off[1]])
		if i < MountCatalog.MOUNTS.size() - 1:
			m.queue_free()
			p.queue_free()
			await process_frame
	# The keys wait, and work again.
	m.ride(p)
	var at := p.global_position
	for f in 25:
		p.move_intent = Vector3.FORWARD
		await physics_frame
	_ok(p.look.vault != null and p.global_position.distance_to(at) < 0.1, "the animal waits until they sit")
	await _watch(p)
	for f in 40:
		p.move_intent = Vector3.FORWARD
		await physics_frame
	_ok(p.global_position.distance_to(at) > 1.0, "and goes then")
	p.move_intent = Vector3.ZERO
	for f in 40:
		await physics_frame
	# Broken off.
	m.dismount()
	await _watch(p)
	m.ride(p)
	for f in 30:
		await process_frame
	m.dismount()
	var back: Array = await _watch(p)
	_ok(back[1] < 0.3 and not p.look.seated and p.look.holds_reins == "", "down again half way up (worst step %.2f m)" % back[1])
	m.ride(p)
	for f in 40:
		await process_frame
	p.take_damage(99999.0)
	for f in 5:
		await physics_frame
	_ok(p.is_dead() and p.look.vault == null and p.mount == null, "killed half way up: nothing left over")
	m.queue_free()
	await process_frame
	print("vault: %s" % ("all good" if fails == 0 else "%d FAILED" % fails))
	OS.kill(OS.get_process_id())

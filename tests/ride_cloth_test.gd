extends SceneTree
## Riding, without a picture: on every mount the rider's hips go with the stride, their clothes never get longer than
## they were cut, never sink into the mount, and move with the stride and the wind.
##   godot --headless --path . --fixed-fps 60 --script res://tests/ride_cloth_test.gd  [-- --id=courser,ram]

const Motions := preload("res://tests/cloth_motions.gd")
var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _run() -> void:
	var ids: Array = []
	for m: Dictionary in MountCatalog.MOUNTS:
		ids.append(m.id)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--id="):
			ids = a.trim_prefix("--id=").split(",")
	var w := Motions.world(root)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.current = true
	MountVault.skipped = true
	for id: String in ids:
		var p := Motions.person(w, "garb:metal:male", "ride")
		p.global_position = Vector3(0, 0.05, 0)
		var m := Mount.new()
		m.info = MountCatalog.get_mount(id)
		m.player = p
		w.add_child(m)
		for i in 8:
			await physics_frame
		m.ride(p)
		var driver: Node = p.look.get_node("ClothDriver")
		var swung := []
		for speed in 3:
			p.move_intent = Vector3.ZERO if speed == 0 else Vector3(0, 0, -1)
			p.wants_sprint = speed == 2
			var lo := 9.0
			var hi := -9.0
			var worst := 0.0
			var sunk := 0.0
			var c0 := Vector3.INF
			var c1 := -Vector3.INF
			var threads := 0.0
			var where := ""
			for i in 130:
				await process_frame
				cam.global_position = p.global_position + Vector3(4, 2, 2)
				cam.look_at(p.global_position + Vector3.UP)
				var c: RideCloth = driver.ride
				if i < 60 or c == null:
					continue
				var h: float = (p.look.get_slot("hips") as Node3D).global_position.y - p.global_position.y
				lo = minf(lo, h)
				hi = maxf(hi, h)
				c.settle()
				worst = maxf(worst, c.strain)
				var tip := c.cape[c.cape.size() - 5]
				c0 = c0.min(tip)
				c1 = c1.max(tip)
				for net: PackedVector3Array in [c.skirt, c.cape]:
					for k in range(RideCloth.ROUND, net.size()):
						if net == c.skirt and k < RideCloth.ROUND * 3 and absi(k % RideCloth.ROUND - 8) < 3:
							continue      # their very lap, pressed against the pommel between the thighs
						var deep := _clear_by(c, net[k])
						if deep > sunk:
							sunk = deep
							where = "%s %d" % ["skirt" if net == c.skirt else "cape", k]
				threads += 1.0
			swung.append((c1 - c0).length())
			var called: String = ["standing", "at a trot", "at a gallop"][speed]
			_check(threads > 50.0 and worst < 1.13, "%s %s: no thread longer than cut (%.0f%%)" % [id, called, worst * 100.0])
			_check(sunk < 0.07, "%s %s: no cloth inside the mount (%.1f cm at most) %s" % [id, called, sunk * 100.0, where])
			if speed > 0 and m.rig.kind != "ray":
				_check(hi - lo > 0.01 and hi - lo < 0.45, "%s %s: the hips go up and down %.1f cm" % [id, called, (hi - lo) * 100.0])
		_check(float(swung[2]) > 0.02 and float(swung[1]) > 0.005, "%s: the cape swings (%.1f cm standing, %.1f at a trot, %.1f at a gallop)" % [id, swung[0] * 100.0, swung[1] * 100.0, swung[2] * 100.0])
		m.dismount(false)
		for i in 40:
			await process_frame
			cam.look_at_from_position(p.global_position + Vector3(4, 2, 2), p.global_position + Vector3.UP)
		_check(driver.ride == null and p.look.rides == null and p.look.seat_shift == Vector3.ZERO, "%s: nothing of it stays once they are off (%s %s %s)" % [id, driver.ride, p.look.rides, p.look.seat_shift])
		m.queue_free()
		p.queue_free()
		await process_frame
	print("ride_cloth_test: %s" % ("PASS" if _bad == 0 else "%d FAILED" % _bad))
	quit(mini(_bad, 1))


## How deep under the mount's skin this point is, metres.
func _clear_by(c: RideCloth, p: Vector3) -> float:
	var q: Vector3 = c._body_in * p - (c._back.seat as Vector3)
	q.y += RideCloth.DEEP
	return maxf(RideCloth.reach(c._rad, q.x, q.y, q.z) - Vector2(q.x, q.y).length(), 0.0)

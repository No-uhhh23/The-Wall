extends SceneTree
## How long posts, trunks, doorways and alley walls between you and the camera hide you, standing still and looking
## round slowly and quickly. Nothing should for more than about half a second. The number is the frame rate:
##   godot --headless --fixed-fps 60 --path . --script res://tests/camera_posts.gd -- 60
var w; var p; var pc; var cam; var things := []
func box(at: Vector3, size: Vector3):
	var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = size; c.shape = s; b.add_child(c); b.position = at; w.add_child(b); things.append(b)
func hidden() -> float:
	var n := 0; var t := 0
	var sp = p.get_world_3d().direct_space_state
	for y in [.3,.7,1.1,1.45,1.7]:
		for x in [-.18,0,.18]:
			t += 1
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, p.global_position + Vector3(0,y,0) + cam.global_basis.x * x, 1)
			q.exclude = [p.get_rid()]
			if not sp.intersect_ray(q).is_empty(): n += 1
	return float(n)/t
func fr(n): for i in n: await process_frame
func reset():
	for t in things: t.queue_free()
	things.clear()
	for a in ["move_left","move_right","move_back","move_forward"]: Input.action_release(a)
	p.velocity = Vector3.ZERO; p.global_position = Vector3(0,.05,0); pc._yaw = 0.0; pc._pitch = -.1
	await fr(60)
func _initialize():
	Controls.apply()
	w = Node3D.new(); root.add_child(w); current_scene = w
	box(Vector3(0,-.5,0), Vector3(200,1,200)); things.clear()
	p = load("res://scenes/characters/player.tscn").instantiate(); w.add_child(p); await fr(30)
	pc = p.get_node("PlayerController"); cam = pc.camera
	var fps := float((OS.get_cmdline_user_args() + PackedStringArray(["60"]))[0])
	for kind in ["post .15", "post .3", "post .5", "trunk .9", "doorway", "alley", "two posts"]:
		for back in [1.0, 2.0, 3.0]:
			for speed in [8.0, 30.0]:
				await reset()
				if kind == "doorway":
					box(Vector3(-1.1, 2, back), Vector3(1.4,4,.3)); box(Vector3(1.1, 2, back), Vector3(1.4,4,.3))
				elif kind == "alley":
					box(Vector3(-.9, 2, 0), Vector3(.3,4,14)); box(Vector3(1.3, 2, 0), Vector3(.3,4,14))
				elif kind == "two posts":
					for x in [-.15, .75]: box(Vector3(x, 2, back), Vector3(.25,4,.25))
				else:
					var wide := float(kind.get_slice(" ", 1)); box(Vector3(.3, 2, back), Vector3(wide,4,wide))
				await fr(int(fps))
				var run := 0.0; var longest := 0.0; var step := 0.0; var turns := 0; var dir := 0.0; var last = cam.position.z
				for i in int(fps * 6.0):
					pc._yaw = deg_to_rad(-12.0 + pingpong(speed * i / fps, 24.0))
					await process_frame
					run = run + 1.0 / fps if hidden() > .6 else 0.0; longest = maxf(longest, run)
					var d: float = cam.position.z - last; last = cam.position.z
					step = maxf(step, absf(d))
					if absf(d) > .02:
						if dir * d < 0.0: turns += 1
						dir = d
				print(("ok    " if longest < .6 else "FAIL  ") + "%-9s %.0f m, %2.0f deg/s: hidden at most %.2f s, biggest step %.2f m, turned round %d" % [kind, back, speed, longest, step, turns])
	OS.kill(OS.get_process_id())

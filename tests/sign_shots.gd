extends SceneTree
## Pictures of the carved signs, front and side, and a list of any text left
## floating in the world. -- --out=<dir>

func _initialize() -> void:
	_run.call_deferred()

func wait(s: float) -> void:
	await create_timer(s).timeout

func _run() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	SaveGame.new_game("warrior", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	WorldTime.set_time(2, 11.0)
	change_scene_to_file("res://scenes/main.tscn")
	await wait(3.0)
	var main := current_scene
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var bad := 0
	for l: Label3D in main.find_children("*", "Label3D", true, false):
		if l.name != "NameLabel" and l.text.length() > 1:
			print("FLOATING ", l.get_path(), " ", l.text)
			bad += 1
	print("floating words: ", bad, "  your own label: '", main.get_node("Player/NameLabel").text, "'")
	if out != "":
		var cam := Camera3D.new()
		main.add_child(cam)
		cam.make_current()
		var cuts := {}
		for n: Node3D in main.find_children("Carving", "Node3D", true, false) + main.find_children("Carving*", "", true, false):
			if not n.get_parent().has_method("inscribe") and String(n.get_meta("text", "")).contains("\nto "):
				continue
			cuts[String(n.get_meta("text", "")).split("\n")[0].to_lower()] = n
		for want: Array in [["greywater run", 15.0, 9.0], ["shrine", 4.0, 3.0], ["training yard", 3.2, 2.4], ["bounties & duel challenges", 3.0, 2.2],
				["relics & curios", 4.0, 3.0], ["moonwell", 4.0, 3.0], ["the weeping shaft", 15.0, 9.0], ["ashgate", 15.0, 9.0], ["cold hearth", 15.0, 9.0], ["emberforge", 2.2, 1.6], ["the outpost", 3.0, 2.0]]:
			var n: Node3D = cuts.get(want[0])
			if n == null:
				print("missing ", want[0], " of ", cuts.keys() if want[0] == "greywater run" else [])
				continue
			var b := n.global_basis.orthonormalized()
			for side in 2:
				var d: float = want[1 + side]
				cam.global_position = n.global_position + b.z * d * (1.0 if side == 0 else 0.6) + b.x * d * (0.1 if side == 0 else 0.95) - Vector3(0, 0.45 * d if d > 8.0 else -0.1 * d, 0)
				cam.look_at(n.global_position)
				for i in 20:
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s/sign_%s_%d.jpg" % [out, String(want[0]).left(6).strip_edges().replace(" ", "_"), side], 0.9)
	quit(1 if bad else 0)

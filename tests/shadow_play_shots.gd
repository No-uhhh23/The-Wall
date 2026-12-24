extends SceneTree
## Pictures of the prologue and the dream (ShadowPlay), and of the title cards:
##   xvfb-run -a godot --path . --script res://tests/shadow_play_shots.gd -- --out=/tmp/play --at=0:2.5,1:1,1:6,2:4
## Each entry is picture:second.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "user://play"
	var at := "0:3,1:1.5,1:7,2:4.5,3:3,3:9,4:2.5,4:6.5,5:2,6:3"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		if a.begins_with("--at="):
			at = a.trim_prefix("--at=")
	DirAccess.make_dir_recursive_absolute(out)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var play := ShadowPlay.new()
	layer.add_child(play)
	await process_frame
	play.set_process(false)
	play._sheet.set_shader_parameter("dark", 0.0)
	for e in at.split(","):
		var w := e.split(":")
		play.picture = int(w[0])
		play.t = float(w[1])
		play._sheet.set_shader_parameter("night", 1.0 if play.picture == 6 else 0.0)
		play._redraw()
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/play_%s_%s.jpg" % [out, w[0], w[1].replace(".", "_")], 0.92)
	# the title card, over the last picture
	var card := TitleCard.new()
	layer.add_child(card)
	card.play("The Outpost", "Last safe ground before the Wall")
	card.set_process(false)
	for sec: float in [0.8, 1.4, 3.0]:
		card._t = sec
		card.queue_redraw()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/title_%d.jpg" % [out, int(sec * 10)], 0.92)
	print("shadow play pictures done")
	OS.kill(OS.get_process_id())

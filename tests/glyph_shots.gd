extends SceneTree
## Every skill's picture on one sheet, large and at the size of the ability bar.
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --resolution 1600x1000 --script res://tests/glyph_shots.gd -- --out=/tmp/glyphs.png


class Sheet extends Control:
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1600, 1000), Color(0.14, 0.155, 0.19))
		var f := ThemeDB.fallback_font
		var i := 0
		for id: String in SkillGlyph.SIGNS:
			var c := Vector2(50 + (i % 16) * 100, 45 + (i / 16) * 98)
			draw_circle(c, 30, Color(0.06, 0.05, 0.09))
			SkillGlyph.draw(self, c, 18, id, Color(0.95, 0.92, 0.84))
			draw_circle(c + Vector2(40, 14), 11, Color(0.06, 0.05, 0.09))
			SkillGlyph.draw(self, c + Vector2(40, 14), 6.5, id, Color(0.95, 0.92, 0.84))
			draw_string(f, c + Vector2(-46, 44), id.get_slice("_", 0).left(3) + " " + id.substr(id.find("_") + 1), HORIZONTAL_ALIGNMENT_LEFT, 96, 10)
			i += 1


func _initialize() -> void:
	var s := Sheet.new()
	s.size = Vector2(1600, 1000)
	s.scale = Vector2.ONE * 0.719 # the project draws on a smaller canvas than the window
	root.add_child(s)
	for k in 5:
		await process_frame
	var out := "/tmp/glyphs.png"
	for a in OS.get_cmdline_user_args():
		out = a.trim_prefix("--out=")
	root.get_texture().get_image().save_png(out)
	quit()

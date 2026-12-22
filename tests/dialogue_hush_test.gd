extends SceneTree
## While someone speaks the bars, abilities, compass and clock are away, and
## afterwards exactly what was there before is back. Also when a box is freed
## while it is open.
##   godot --headless --path . --script res://tests/dialogue_hush_test.gd

var _fails := 0


func ok(yes: bool, what: String) -> void:
	print(("ok    " if yes else "FAIL  ") + what)
	_fails += 0 if yes else 1


func _initialize() -> void:
	await process_frame
	var bars := CanvasLayer.new()
	var off := CanvasLayer.new()
	off.visible = false
	for l: CanvasLayer in [bars, off]:
		l.add_to_group(DialogueBox.HUD_GROUP)
		root.add_child(l)
	var clock := ClockHud.new()
	root.add_child(clock)
	var box := DialogueBox.new()
	root.add_child(box)
	await process_frame
	ok(bars.visible and clock.visible, "all there before")
	box.held = true
	box.say([["Brannoc", "Welcome."]])
	await process_frame
	await process_frame
	ok(box.is_open and not bars.visible and not clock.visible, "away while someone speaks")
	box._advanced.emit()
	await process_frame
	ok(not bars.visible, "still away while the scene holds the box")
	box.held = false
	await process_frame
	await process_frame
	ok(bars.visible and clock.visible and not off.visible, "back afterwards, and what was hidden stays hidden")
	box.say([["Brannoc", "Again."]])
	await process_frame
	box.free()
	await process_frame
	await process_frame
	ok(bars.visible and clock.visible and DialogueBox.speaking == 0, "back when the box goes away while open")
	print("RESULT: ", "PASS" if _fails == 0 else "%d FAILED" % _fails)
	quit(_fails)

extends SmallWonder
## A fresh grave beside the road, the spade still standing in it. Read the board.

var _read := false
var _dig := -1.0
var _spade: MeshInstance3D
var _knock := -1.0


func build() -> void:
	var tilt := Basis(Vector3.UP, mine([0.35, -0.5, 0.9, -0.15]))
	var dirt := earth().lerp(Color(0.105, 0.062, 0.036), 0.96)
	sculpt("grave", look("small_grave%d" % biome, "wonder_grave", {"dirt": dirt}), Transform3D(tilt, on(0, 0)), null, 200.0)
	bare(tilt * Vector3(0, 0, -0.25), 2.3, 3.6, dirt, tilt.get_euler().y)
	var words := Label3D.new()                              # painted on, and not long ago
	var called := PlayerChoice.display_name().to_upper()
	if called.length() > 11 and " " in called:              # a long one goes on two lines
		var gap := called.rfind(" ", called.length() / 2 + 1)
		gap = gap if gap > 0 else called.find(" ")
		called = called.substr(0, gap) + "\n" + called.substr(gap + 1)
	words.text = called
	words.font = load("res://scenes/ui/fonts/Cinzel-Bold.ttf")
	words.font_size = 96
	words.line_spacing = -34.0
	var wide: float = words.font.get_multiline_string_size(called, HORIZONTAL_ALIGNMENT_CENTER, -1, 96).x
	words.pixel_size = minf(0.0010 if not "\n" in called else 0.00075, 0.46 / wide)      # the plank is 61 cm
	words.modulate = Color(0.045, 0.03, 0.025)
	words.outline_size = 0
	words.shaded = true
	words.double_sided = false
	words.visibility_range_end = 45.0
	words.transform = Transform3D(tilt, on(0, 0)) * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, 0.03), Vector3(0, 0.63, 1.034))
	add_child(words)
	var c := BoxShape3D.new()
	c.size = Vector3(0.52, 0.95, 0.08)
	body_of(c, Transform3D(tilt, on(0, 0, 0.45) + tilt * Vector3(0, 0, 1.08)))
	_spade = sculpt("spade", ware("spade", PINE.merged({"base": Color(0.33, 0.26, 0.19), "gloss": 0.3}, true)), Transform3D(tilt * Basis(Vector3.BACK, 0.14) * Basis(Vector3.RIGHT, 0.10), on(0, 0, 0.0) + tilt * Vector3(0.36, 0.02, -0.35)), null, 120.0)
	use_spot(on(0, 0, 0.6) + tilt * Vector3(0, 0, 0.55), 2.1, func() -> String: return "Read the board" if not _read else ("Dig" if _dig < 0.0 and not today("dug") else ""), _use)
	if today("dug"):
		open_up()


func _use() -> void:
	if not _read:
		_read = true
		sound("near_breath", on(0, 0, 0.3), -10.0, 0.7, 12.0)
		say("\"%s.\"  %s" % [PlayerChoice.display_name().to_upper(), mine(["There is no date yet.", "The date is tomorrow's.", "Beloved. It does not say by whom.", "The paint is wet."])], 6.0)
		return
	_dig = 0.0
	done_today("dug")


func open_up() -> void:
	find(mine(["strongbox", "purse", "skull", "boots"]), on(1.05, -0.5), 0.6)


func tick(delta: float, d: float) -> void:
	if _dig >= 0.0 and _dig < 9.0:
		var was := _dig
		_dig += delta
		for k in 4:
			var at := 0.1 + k * 0.85
			if was < at and _dig >= at:
				sound("dig", on(0, 0), 0.0, rng.randf_range(0.9, 1.1), 40.0)
		_spade.rotation.x += delta * sin(_dig * 7.4) * (0.9 if _dig < 3.4 else 0.0)
		if was < 3.8 and _dig >= 3.8:
			sound("door_knock", on(0, 0), -6.0, 0.62, 25.0)
			open_up()
			say(mine(["Empty. Somebody has left you something for your trouble.", "A box, too short for you. You check, to be sure.", "Nothing but this. And the marks of nails, on the inside.", "It is exactly your size."]), 5.0)
	if d > 22.0 and _read and _dig > 5.0 and _knock < 0.0:          # going away from it
		_knock = 0.0
		sound("door_knock", on(0, 0), -2.0, 0.55, 60.0)


func rest() -> void:
	_read = false
	_dig = -1.0
	_knock = -1.0

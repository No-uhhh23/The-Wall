extends SceneTree
## No carved letter may lose its face: TextMesh drops one it cannot fill and
## says so only in the log ("Convex decomposing failed"), so a price of 3800
## once read "00". Every letter and digit, in both cuts, alone and beside a 3.
##   godot --headless --path . --script res://tests/carved_letters_test.gd

const C := preload("res://scripts/polish/carving.gd")
const ALL := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'&,.-!?"


## Corners of the line that look forward.
func faces(line: String, hand: bool) -> int:
	var arrays := C._straight(line, hand)
	var n := 0
	if not arrays.is_empty():
		for v: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			n += int(v.z > 0.5)
	return n


func _initialize() -> void:
	var checks := 0
	var bad := 0
	for hand: bool in [true, false]:
		var three := faces("3", hand)
		for ch in ALL:
			for beside: String in ["", "3"]:
				checks += 1
				if faces(beside + ch, hand) <= (three if beside == "3" else 0):
					bad += 1
					print("FAIL  '%s' has no face, %s%s" % [ch, "signs" if hand else "inscriptions", ", beside a 3" if beside else ""])
	print("RESULT %d checks, %d failed" % [checks, bad])
	OS.kill(OS.get_process_id())

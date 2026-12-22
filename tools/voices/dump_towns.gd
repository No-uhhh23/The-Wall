extends SceneTree
## Lists everything said in the three towns beyond the Wall, for town_cast.py.
##
##   godot --headless --path . --script res://tools/voices/dump_towns.gd
##
## Writes tools/voices/town_lines.tsv: voice <tab> file <tab> words, whole lines.

const OUT := "res://tools/voices/town_lines.tsv"


func _initialize() -> void:
	await process_frame
	var seen := {}
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	for l: Array in load("res://scripts/quests/towns/town_tales.gd").spoken():
		var words := PeopleVoice.spoken_text(l[1])
		if words == "":
			continue      # (a nod)
		var file: String = PeopleVoice.bank_path(l[0], words).get_file().get_basename()
		if not seen.has(l[0] + file):
			seen[l[0] + file] = true
			f.store_line("%s\t%s\t%s" % [l[0], file, words])
	f.close()
	print("town lines: ", seen.size())
	OS.kill(OS.get_process_id())

extends SceneTree
## Lists everything said in Lily's apothecary, for lily_shop.py.
##
##   godot --headless --path . --script res://tools/voices/dump_shop.gd
##
## Writes tools/voices/shop_lines.tsv: voice <tab> file <tab> words. Whole
## lines, not sentences: each one is recorded in a single take.

const OUT := "res://tools/voices/shop_lines.tsv"


func _initialize() -> void:
	await process_frame
	var seen := {}
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	for l: Array in load("res://scripts/alchemy/explorers.gd").all_lines():
		var voice: String = l[0]
		var file: String = PeopleVoice.bank_path(voice, l[1]).get_file().get_basename()
		if seen.has(voice + file):
			continue
		seen[voice + file] = true
		f.store_line("%s\t%s\t%s" % [voice, file, l[1]])
	f.close()
	print("shop lines: ", seen.size())
	OS.kill(OS.get_process_id())

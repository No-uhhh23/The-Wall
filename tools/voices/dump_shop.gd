extends SceneTree
## Lists everything said in Lily's apothecary and in her romances, for lily_shop.py.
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
	for l: Array in load("res://scripts/alchemy/explorers.gd").all_lines() + load("res://scripts/romance/romance.gd").spoken():
		var voice: String = l[0]
		var words := PeopleVoice.spoken_text(l[1])
		var file: String = PeopleVoice.bank_path(voice, words).get_file().get_basename()
		if seen.has(voice + file):
			continue
		seen[voice + file] = true
		f.store_line("%s\t%s\t%s" % [voice, file, words])
	f.close()
	print("shop lines: ", seen.size())
	OS.kill(OS.get_process_id())

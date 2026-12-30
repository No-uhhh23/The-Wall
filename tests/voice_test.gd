extends SceneTree
## Headless check of the voice bank: sentence splitting, file names, that the
## cast's known lines are rendered, and that a line plays without errors.
## Run: godot --headless --path . --script res://tests/voice_test.gd

var _fails := 0


func _initialize() -> void:
	await process_frame
	_eq(PeopleVoice.sentences("Easy, easy. The last ten steps... are the ones! Who? [i]Hm.[/i] *spits*"),
		PackedStringArray(["Easy, easy.", "The last ten steps...", "are the ones!", "Who?", "Hm."]), "split")
	_eq(PeopleVoice.sentences("..."), PackedStringArray(), "no words")
	_eq(PeopleVoice.bank_path("odric", "Hello  there."), PeopleVoice.bank_path("odric", "hello there."), "key ignores case and spaces")
	_eq(PeopleVoice.bank_voice("Odric"), "odric", "roster voice")
	_eq(PeopleVoice.bank_voice("Warden Hask"), "hask", "alias voice")
	_eq(PeopleVoice.bank_voice("Some Merchant").begins_with("stranger_"), true, "stranger voice")

	var people := root.get_node_or_null("People")
	var voice: PeopleVoice = people.voice if people else PeopleVoice.new()
	if voice.get_parent() == null:
		root.add_child(voice)
	print("bank present: ", voice.has_bank())
	if voice.has_bank():
		var hits := 0
		var total := 0
		for line in IntroLines.GREETING:
			total += 1
			if not voice.bank_clips(line[0], line[1]).is_empty():
				hits += 1
		for line in StoryLines.MAREN_MEET:
			if line[0] == "":
				continue
			total += 1
			if not voice.bank_clips(line[0], line[1]).is_empty():
				hits += 1
		var g: String = PeopleLines.GREET["kes"]["neutral"][0]
		total += 1
		if not voice.bank_clips("Kestrel Marrow", "Darling, " + g).is_empty():
			hits += 1   # quirk prefix splits at the comma
		print("story/intro lines in the bank: %d / %d" % [hits, total])
		# merchants rung for at night: recorded, and in a voice that fits the body
		for shop: Dictionary in ShopCatalog.everybody():
			var v := PeopleVoice.bank_voice(shop.keeper)
			if shop.id in OutpostMerchants.NIGHT_OWLS or ShopCatalog.away(shop) or not v.begins_with("stranger_"):
				continue
			_eq(v.begins_with("stranger_f"), ShopCatalog.keeper_sex(shop.keeper) == "female", "%s's voice fits" % shop.keeper)
			for l: String in shop.get("woken", OutpostMerchants.WOKEN):
				_eq(voice.bank_clips(shop.keeper, l).is_empty(), false, "%s: %s" % [shop.keeper, l])
		var old := voice.mode
		voice.mode = "spoken"
		voice.speak("Odric", IntroLines.GREETING[0][1])
		var p := voice.get_node("DialogueVoice") as AudioStreamPlayer
		for i in 60:      # it is read on a worker
			if p.stream == null:
				await process_frame
		print("playing: ", p.playing, "  stream: ", p.stream)
		_eq(p.stream is AudioStreamPlaylist or p.stream is AudioStreamOggVorbis, true, "plays a bank clip")
		voice.stop()
		voice.mode = old
	print("VOICE TEST ", "PASS" if _fails == 0 else "FAIL (%d)" % _fails)
	quit(1 if _fails else 0)


func _eq(a: Variant, b: Variant, what: String) -> void:
	if a != b:
		_fails += 1
		print("  fail: ", what, ": ", a, " != ", b)

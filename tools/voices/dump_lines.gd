extends SceneTree
## Lists every spoken sentence the game knows ahead of time, with the cast
## voice that says it and the voice-bank file it goes in, for render.py.
##
##   godot --headless --path . --script res://tools/voices/dump_lines.gd
##
## Writes tools/voices/lines.tsv: voice <tab> file <tab> sentence.
## Lines built at runtime (numbers, names put together in code) are not
## here; the game logs those to user://voice_missing.tsv when they are
## first heard, and render.py picks that file up too.

const OUT := "res://tools/voices/lines.tsv"

## Other scripts with lines people say.
const MORE := ["res://scripts/quests/quest_data.gd", "res://scripts/quests/bounty_data.gd", "res://scripts/quests/contract_gen.gd",
	"res://scripts/quests/quest_outpost.gd", "res://scripts/quests/quest_beyond.gd", "res://scripts/quests/quest_rogue.gd",
	"res://scripts/story/lanternbound.gd", "res://scripts/story/long_sleep.gd", "res://scripts/story/main_quest.gd",
	"res://scripts/story/story_outpost.gd", "res://scripts/story/story_beyond.gd", "res://scripts/outpost/reach/reach_lines.gd"]

## PeopleLines tables that are narration or the player's own choices.
const PEOPLE_SKIP := ["THEFT", "THEFT_HINT", "TIER_UP", "TIER_DOWN", "SHARE_OPTIONS"]
## Dictionary keys whose strings nobody says aloud.
const KEY_SKIP := ["text", "title", "need", "fx", "tags", "who", "a", "b", "options_hint", "castle", "crown", "sigil"]
## Story constants that are menus, hints or narration.
const STORY_SKIP_SUFFIX := ["OPTIONS", "HINT", "TITLE", "PROLOGUE", "STEPS", "NAMES"]

var _rows := {}        # file path -> [voice, sentence]
var _all_people: Array = []
var _story_extras: Array = []


func _initialize() -> void:
	await process_frame
	var mq: Script = load("res://scripts/story/main_quest.gd")
	var shaft: String = mq.shaft_for(mq.CAMP_SPAWN)
	_all_people = PeopleRoster.keys()
	for cls in StoryLines.CROWNS:
		var c: Dictionary = StoryLines.CROWNS[cls]
		_story_extras.append({"crown": c["crown"], "castle": c["castle"], "sigil": c["sigil"],
			"crown_line": c["line"], "shaft": shaft})
	for g: StringName in BeyondTravel.SPAWNS:      # Odric names the nearest of them
		_story_extras.append(_story_extras[0].merged({"gate": BeyondTravel.SPAWNS[g].title}))

	# The regulars and story cast: people_lines + rivalries.
	var pl: Dictionary = (PeopleLines as Script).get_script_constant_map()
	for name in pl:
		if name in PEOPLE_SKIP:
			continue
		_walk(pl[name], {"speakers": _all_people})
	for k in PeopleRoster.REGULARS:
		for r in PeopleRoster.REGULARS[k].get("rivals", {}):
			_add_line([k], String(PeopleRoster.REGULARS[k]["rivals"][r]))

	# The intro and the main questline.
	# Side quests, bounties, hunts, the Lanternbound and the Long Sleep: only
	# [speaker, words] pairs are picked out of those.
	var scripts: Array = [IntroLines, StoryLines]
	for path: String in MORE:
		scripts.append(load(path))
	_walk((load("res://scripts/combat/combat_depth.gd") as Script).get_script_constant_map()["BARKS"], {"speakers": _all_people})
	for scr in scripts:
		var cmap: Dictionary = (scr as Script).get_script_constant_map()
		var who_by_const := {}
		for n in cmap:
			if cmap[n] is String and String(cmap[n]) != "" and PeopleRoster.key_for_name(String(cmap[n])) != "":
				who_by_const[n] = String(cmap[n])
		for n: String in cmap:
			if n == "CROWNS" or STORY_SKIP_SUFFIX.any(func(s): return n.ends_with(s)):
				continue
			var speakers := []
			for c in who_by_const:
				if n.begins_with(c + "_") and (speakers.is_empty() or c.length() > String(speakers[1]).length()):
					speakers = [PeopleRoster.key_for_name(who_by_const[c]), c]
			_walk(cmap[n], {"speakers": [speakers[0]] if not speakers.is_empty() else [], "story": true})

	# Merchants rung for at night.
	for shop: Dictionary in ShopCatalog.SHOPS:
		if shop.id in OutpostMerchants.NIGHT_OWLS:
			continue
		for l: String in shop.get("woken", OutpostMerchants.WOKEN):
			_add_line([PeopleVoice.bank_voice(shop.keeper)], l)

	# Those of the market who only talk.
	for f: Dictionary in ShopCatalog.FOLK:
		for t: Array in f.lines:
			for l: String in t:
				_add_line([PeopleVoice.bank_voice(f.keeper)], l)

	# Whoever's house you walk into.
	for l: Array in (load("res://scripts/outpost/householders_lines.gd") as Script).call("spoken"):
		_add_line([PeopleVoice.bank_voice(l[0])], l[1])

	# What Dorran, Maren, Hask and Odric say in Lily's romances. Those are whole
	# lines, recorded by lily_shop.py; they are listed here so --prune keeps them.
	for l: Array in (load("res://scripts/romance/romance.gd") as Script).call("spoken"):
		if PeopleRoster.keys().has(l[0]):
			var words := PeopleVoice.spoken_text(l[1])
			_rows[PeopleVoice.bank_path(l[0], words)] = [l[0], words]

	var f := FileAccess.open(OUT, FileAccess.WRITE)
	var by_voice := {}
	for path in _rows:
		var r: Array = _rows[path]
		f.store_line("%s\t%s\t%s" % [r[0], String(path).get_file().get_basename(), r[1]])
		by_voice[r[0]] = int(by_voice.get(r[0], 0)) + 1
	f.close()
	print("voice lines: ", _rows.size(), " sentences  ", by_voice)
	quit()


func _walk(v: Variant, ctx: Dictionary) -> void:
	if v is Dictionary:
		var c := ctx.duplicate()
		if v.has("who"):
			c["@"] = [str(v["who"])]
			c["speakers"] = [str(v["who"])]
		if v.has("a") and v.has("b"):
			c["@a"] = [str(v["a"])]
			c["@b"] = [str(v["b"])]
			c["speakers"] = [str(v["a"]), str(v["b"])]
		for k in v:
			if String(k) in KEY_SKIP:
				continue
			var cc := c
			if PeopleRoster.has(String(k)):
				cc = c.duplicate()
				cc["speakers"] = [String(k)]
				cc["@"] = [String(k)]
			_walk(v[k], cc)
	elif v is Array:
		if _is_pair(v):
			var who := String(v[0])
			var keys: Array = []
			if who.begins_with("@"):
				keys = ctx.get(who, ctx.get("speakers", []))
			elif who != "" and who.to_lower() != "you":
				keys = [PeopleVoice.bank_voice(StoryNames.fmt(who))]
			_add_line(keys, String(v[1]), ctx.get("story", false))
			return
		for e in v:
			_walk(e, ctx)
	elif v is String:
		_add_line(ctx.get("speakers", []), String(v), ctx.get("story", false))


## [speaker, text]: a short name with no sentence punctuation, then words.
func _is_pair(a: Array) -> bool:
	if a.size() != 2 or not (a[0] is String) or not (a[1] is String):
		return false
	var who := String(a[0])
	if who.length() > 32 or who.ends_with(".") or who.ends_with("?") or who.ends_with("!") or who.ends_with(","):
		return false
	return String(a[1]).contains(" ") or who.begins_with("@") or who == ""


func _add_line(voices: Array, text: String, story := false) -> void:
	if voices.is_empty() or text.strip_edges() == "":
		return
	var variants := [text]
	if story or text.contains("{"):
		var seen := {}
		for ex in _story_extras:
			seen[StoryNames.fmt(text, ex)] = true
		variants = seen.keys()
	for t: String in variants:
		for s in PeopleVoice.sentences(t):
			for s2 in _expand(s):
				for voice in voices:
					var vk := String(voice)
					if PeopleRoster.has(vk) or vk.begins_with("stranger_"):
						_rows[PeopleVoice.bank_path(vk, s2)] = [vk, s2]


## Runtime tokens that are names or set words become every value they can be;
## sentences with numbers or item names are left for the missing log.
func _expand(s: String) -> Array:
	if not s.contains("{"):
		return [s]
	for t in ["{gold}", "{half}", "{more}", "{what}", "{What}"]:
		if s.contains(t):
			return []
	var out := [s]
	var names: Array = []
	for k in _all_people:
		names.append(PeopleRoster.short(k))
	for tok in ["{other}", "{thief}", "{name}"]:
		if s.contains(tok):
			var nxt := []
			for o in out:
				for n in names:
					nxt.append(String(o).replace(tok, n))
			out = nxt
	if s.contains("{you}"):
		var nxt := []
		for o in out:
			for y in ["friend", "Kindled"]:
				nxt.append(String(o).replace("{you}", y))
		out = nxt
	return out.filter(func(x): return not String(x).contains("{"))

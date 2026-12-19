class_name PeopleMind
extends RefCounted
## What a person says, put together from who they are and what they know:
## their opinion of you (tier), mood today, what they remember you doing,
## how they feel about whoever you ask about, the time of day, and the story
## so far. Words come from PeopleLines; this only decides which and how.
## `p` is the People autoload.


## Hello, in their voice, with a memory if one is fresh.
static func greeting(p: Node, key: String) -> String:
	var b: String = p.bucket(key)
	var pool: Array = PeopleLines.GREET.get(key, PeopleLines.GREET_ANY).get(b, PeopleLines.GREET_ANY[b])
	var line: String = pool.pick_random()
	var mem := memory_line(p, key)
	if mem != "" and randf() < 0.65:
		line = mem if randf() < 0.5 else line + " " + mem
	return decorate(key, line)


## A line about the last thing they remember you doing (within a few days).
static func memory_line(p: Node, key: String) -> String:
	var m: Dictionary = p.last_memory(key)
	if m.is_empty() or WorldTime.day() - int(m.get("day", 0)) > 4:
		return ""
	var entry: Dictionary = PeopleLines.MEMORY.get(m.tag, {})
	return str(entry.get("pleased" if int(m.delta) > 0 else "cross", ""))


## "How are things?": today's mood, then something on their mind.
static func chat(p: Node, key: String) -> Array:
	var who := PeopleRoster.short(key)
	var m: float = p.mood.get(key, 0.0)
	var band := "low" if m < -0.25 else ("high" if m > 0.3 else "mid")
	var lines: Array = [[who, decorate(key, PeopleLines.MOOD[band].pick_random())]]
	var extra := _on_their_mind(p, key)
	if extra != "":
		lines.append([who, extra])
	return lines


static func _on_their_mind(p: Node, key: String) -> String:
	var options: Array = []
	# Somebody they love or hate, and why.
	var strongest := ""
	var strongest_v := 0.0
	for o in PeopleRoster.REGULARS:
		if o == key:
			continue
		var v: float = p.opinion(key, o)
		if absf(v) > absf(strongest_v):
			strongest_v = v
			strongest = o
	if strongest != "":
		options.append(opinion_line(p, key, strongest))
	# Word travels: what you did to someone they care about.
	for o in PeopleRoster.REGULARS:
		if o == key:
			continue
		var mem: Dictionary = p.last_memory(o)
		if mem.is_empty() or WorldTime.day() - int(mem.get("day", 0)) > 2:
			continue
		var r: float = p.opinion(key, o)
		if absf(r) < 25.0:
			continue
		var name := PeopleRoster.short(o)
		if int(mem.delta) > 0 and r > 0:
			options.append("%s's been in a fine mood since you two talked. Good." % name)
		elif int(mem.delta) < 0 and r > 0:
			options.append("%s isn't happy with you. That makes two of us, near enough." % name if p.affinity(key) < 10 else "%s's sore at you. I'd mend that, if I were you." % name)
		elif int(mem.delta) < 0 and r < 0:
			options.append("Heard you put %s's nose out of joint. Ha. Good." % name)
	# The world.
	if WorldTime.is_night():
		options.append("Night's when the Wall talks. Listen long enough and you'll hear words.")
	var journey: Node = p.get_node_or_null("/root/Journey")
	if journey and journey.flags.get("act1_done", false):
		options.append("That eye in the Wall. It looked at me this morning. I'm sure of it.")
	if p.is_away(key):
		return ""
	return options.pick_random() if not options.is_empty() else ""


## What `key` thinks of `other`, in their words.
static func opinion_line(p: Node, key: String, other: String) -> String:
	var v: float = p.opinion(key, other)
	var g := PeopleRoster.grievance(key, other)
	if v <= -30.0 and g != "" and randf() < 0.75:
		return g
	var band := "hate" if v <= -45.0 else ("dislike" if v <= -15.0 else ("meh" if v < 15.0 else ("like" if v < 45.0 else "love")))
	return decorate(key, String(PeopleLines.OPINION[band].pick_random()).format({"other": PeopleRoster.short(other)}))


## A short call as you walk past.
static func bark(p: Node, key: String) -> String:
	return PeopleLines.BARK[p.bucket(key)].pick_random()


static func snipe(key: String, other: String) -> String:
	return String(PeopleLines.SNIPE.pick_random()).format({"other": PeopleRoster.short(other)})


## Their verbal habits, now and then.
static func decorate(key: String, line: String) -> String:
	var q: Dictionary = PeopleLines.QUIRK.get(key, {})
	if q.has("start") and randf() < 0.35:
		var s: String = q.start.pick_random()
		if s != "":
			line = s + line.substr(0, 1).to_lower() + line.substr(1) if not line.begins_with("I ") and not line.begins_with("I'") else s + line
	if q.has("end") and randf() < 0.35:
		var e: String = q.end.pick_random()
		if e != "":
			if e.begins_with(","):
				line = line.rstrip(".!?") + e
			else:
				line += e
	return line

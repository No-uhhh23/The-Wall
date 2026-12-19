class_name StoryNames
extends RefCounted
## Proper names the story uses that Noah has not picked yet.
##
## Every line in StoryLines writes these as tokens ({wall}, {Outpost}, ...),
## and StoryNames.fmt() swaps them in when the line is shown. To rename the
## Wall, the outpost or the land beyond everywhere in the main questline,
## change the constant here; nothing else needs touching.
##
## A token starting with a capital letter gives the capitalised form, for the
## start of a sentence: {wall} -> "the Wall", {Wall} -> "The Wall".

## The giant rock face.
const WALL := "the Wall"
## The safe town on the plateau.
const OUTPOST := "the outpost"
## The land on the other side of the Wall, as people say it today.
const BEYOND := "the land beyond"
## What the land beyond was called before the Sundering (the Beacon of Aster
## landmark already uses it).
const OLD_REALM := "Aster"
## What the Wardens called the titan that became the Wall.
const TITAN := "the Sleeper"

const TOKENS := {
	"wall": WALL,
	"outpost": OUTPOST,
	"beyond": BEYOND,
	"realm": OLD_REALM,
	"titan": TITAN,
}


## Replaces every {token} / {Token} in text with its name. `extra` adds
## tokens for this call only (the story passes {castle}, {crown}, {shaft}...).
static func fmt(text: String, extra: Dictionary = {}) -> String:
	if not "{" in text:
		return text
	for table: Dictionary in [extra, TOKENS]:
		for key: String in table:
			var value := String(table[key])
			text = text.replace("{%s}" % key, value)
			text = text.replace("{%s}" % key.capitalize(), _cap(value))
	return text


## fmt() for a whole dialogue list ([[who, text], ...]).
static func fmt_lines(lines: Array, extra: Dictionary = {}) -> Array:
	var out := []
	for line in lines:
		out.append([fmt(String(line[0]), extra), fmt(String(line[1]), extra)])
	return out


static func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1) if s != "" else s

extends Node
## What one of you does for a step that you are both on counts for the other too, if they are near (child of Together).
##
## That holds for what two people do side by side beyond the Wall: creatures to fell, a boss, things to find or pick up, the
## lights to follow. Each game then does for its own player what it would have done anyway (StoryBeyond.friend_did,
## QuestBeyond.friend_did), so each gets their own items, words and rewards, and nothing that arrives is written down as it
## came. Talks, choices, visions, duels and going to a place are each player's own, and so are quests only one has taken.
##
## On the line, Kind.QUEST: ["story", quest, step, how many are done] ["side", quest, step, which] ["at", quest, step, words]

const NEAR := 200.0          # m from each other

var net: Node
var theirs := {}             # {quest, step, words}: where the other's story stands
var _hearing := false
var _both := false           # yours is a step that two can do together


func _init(together: Node) -> void:
	net = together
	name = "Quests"


func _ready() -> void:
	get_node("/root/Journey").step_moved.connect(func(quest: StringName, step: String, count: int) -> void: _tell(["story", String(quest), step, count]))
	get_node("/root/SideQuests").step_moved.connect(func(id: StringName, step: String, which: int) -> void: _tell(["side", String(id), step, which]))


func _tell(what: Array) -> void:
	if net.joined and not _hearing and _together():
		net._send(net.Kind.QUEST, what)


func _together() -> bool:
	var me: Node3D = net._me()
	return me != null and net._place() == 2 and net.friend_place == 2 and is_instance_valid(net.body) and me.global_position.distance_to(net.body.global_position) < NEAR


## Where your story stands, for their Friends page.
func standing() -> Array:
	var c: Dictionary = (load("res://scripts/story/main_quest.gd") as GDScript).call("current")      # (named outright, tests could not load this file)
	_both = not c.is_empty() and (load("res://scripts/story/story_beyond.gd") as GDScript).call("can_share", String(c.step.id), c.target)
	return ["at", "", "", ""] if c.is_empty() else ["at", String(c.quest), String(c.step.id), get_node("/root/Journey").step_label(c.step)]


## For the Friends page: what they are at, and whether it is what you are at. "" before they have said.
func words() -> String:
	if theirs.get("words", "") == "":
		return ""
	var mine := standing()
	var same: bool = mine[1] == theirs.quest and mine[2] == theirs.step and _both
	return "%s's story: %s.%s" % [net.friend_name(), theirs.words, " You are at the same step, and what either of you does for it counts for both while you are near each other." if same else ""]


func hear(m: Array) -> void:
	if m.size() < 3 or not m.all(func(x: Variant) -> bool: return x is String or x is int) or not (m[0] is String and m[1] is String and m[2] is String):
		return
	if m[0] == "at" and m.size() == 4 and m[3] is String:
		theirs = {"quest": m[1], "step": m[2], "words": net._word(m[3], 90)}
		net.changed.emit()
		return
	if not _together():
		return
	var scene := get_tree().current_scene
	_hearing = true
	if m[0] == "story" and m.size() == 4 and m[3] is int:
		for s: Node in scene.find_children("*", "StoryBeyond", true, false):
			s.friend_did(StringName(m[1]), m[2], m[3])
	elif m[0] == "side" and m.size() == 4 and m[3] is int:
		var s := scene.get_node_or_null("SideQuestScene")
		if s:
			s.friend_did(StringName(m[1]), m[2], m[3])
	_hearing = false

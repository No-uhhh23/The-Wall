class_name Tips
extends RefCounted
## First-time tips: which ones this save has seen, and their words.
## Seen ids live in SaveGame.extra["tips_seen"] (a journey from the title
## screen) or only in memory (scenes run directly, tests).
## FightLessons and the walking keys keep what has been learned here too ("do_...").
## Keys in the text are written as {action}; Tips.text() fills in the
## player's current binding (and the gamepad button when a pad is plugged in).

const TIPS := {
	"outpost": ["The outpost is safe",
		"Nobody can hurt you inside the outpost unless you both agree to a duel. The Stash House (a chest on your compass when you are near it with things to sell) keeps what you can't afford to lose."],
	"music": ["Pick the music",
		"The town's players take requests. Press {songbook} anywhere in the outpost, or walk up to the Players' Stand on the plaza, to choose a song, mark your favourites and switch off the ones you don't like."],
	"stash": ["Your stash",
		"Anything you carry beyond the Wall drops when you die there. Leave valuables and spare gold here first. Rent is paid by the week; if it runs out your space is locked (never emptied) until you settle up. A manor of your own needs no rent at all."],
	"beyond": ["Beyond the Wall",
		"Out here anyone can kill you and take your pack. The small gate on your compass is the nearest one you have unlocked: your way home."],
	"heal": ["Hurt",
		"Press {quick_heal} to use what is in your quick slot. {quick_next} puts the next potion or food in it."],
	"no_heal": ["Hurt, and nothing to heal with",
		"You carry nothing that heals. Health comes back slowly when you stop fighting. The apothecary sells bandages and tonics."],
	"pack": ["A pack on the ground",
		"Press {loot_pickup} to take everything in it. If it was someone else's, they may come for it."],
	"died": ["You fell",
		"Your pack lies where you fell. If someone takes it, find them in the outpost and press {duel_challenge} to duel for it."],
	"mark": ["Mark a spot",
		"Press {mark_spot} to mark where you are looking. A small flag shows it on your compass. Press it again close by to clear it."],
	"mount_scent": ["Your mount smells something",
		"Something is hidden near here. Go where it turns its head. (Beside it, {call_mount} strokes its neck.)"],
	"map": ["A map fragment",
		"Open your bag ({menu_inventory}) and use it: it marks an X on your map, over something you haven't found. The rarer the fragment, the greater the find."],
	"arrows": ["Arrows",
		"Bows and crossbows use up an arrow with every shot. The count stands by your health. The Grey Goose in the outpost sells them for 1 gold each, and so does one shop in each town beyond the Wall."],
	"weapon_slots": ["A second weapon",
		"You hold one weapon at a time and the rest wait in your pack. Gideon, at Needle & Hem in the outpost, sews harnesses that keep more of them ready to switch to in a fight."],
	"swap": ["Another weapon slot",
		"Open your bag ({menu_inventory}) and put a second weapon in the new slot. {swap_weapon} switches between them, even in the middle of a fight."],
	"pack_full": ["A full pack",
		"What doesn't fit stays where it lies. Sell something or stash it, or have Bram at Needle & Hem sew you a bigger pack."],
	"power": ["A power to choose",
		"You have a skill point and no power yet. Press {skills} and choose your first one. You use it with {use}."],
	"power_again": ["Your first power",
		"It still waits to be chosen, and it helps in a fight. Press {skills} and pick one. You use it with {use}."],
	"carry_home": ["Bring it home",
		"From now on, what you learn out here is only yours once you bring it home. Fall, and half of it is lost."],
	"hasty_guard": ["Blocked, not parried",
		"A guard raised again right away only blocks. Let it rest, then raise it just before the blow lands."],
	"from_water": ["It turns its back",
		"Creatures that can't get at you in the water run off and close their wounds. Fight them on land."],
	"from_air": ["It turns its back",
		"Creatures that can't get at you up there run off and close their wounds. Come down to fight them."],
	"heavy": ["A heavy pack",
		"Your pack is getting heavy. Sell loot at the Exchange or leave it in your stash."],
}

static var _memory: Dictionary = {}


static func seen(id: String) -> bool:
	return _store().has(id)


static func mark(id: String) -> void:
	_store()[id] = true


static func unmark(id: String) -> void:
	_store().erase(id)


static func reset() -> void:
	_store().clear()


static func title(id: String) -> String:
	return TIPS[id][0] if TIPS.has(id) else id


static func text(id: String) -> String:
	if not TIPS.has(id):
		return ""
	return Controls.fill(TIPS[id][1])


static func _store() -> Dictionary:
	if SaveGame.loaded:
		if not SaveGame.extra.get("tips_seen") is Dictionary:
			SaveGame.extra["tips_seen"] = {}
		return SaveGame.extra["tips_seen"]
	return _memory

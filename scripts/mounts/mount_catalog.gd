class_name MountCatalog
extends RefCounted
## Mounts you can buy at the outpost Stables, and which ones you own.
##
## A mount never crosses the outpost (the town is on foot). Once you own one,
## it waits beside the arch you come out of every time you go through a shaft
## into the land beyond (Mount, scripts/mounts/mount.gd). The Stables keeper
## (MountStable) sells them and lets you pick which of yours goes with you.
##
## Saved in SaveGame.extra["mounts"] = {owned: [ids], active: id}.
##
##     MountCatalog.owns_any() / owns(id) / active_id() / active()
##     MountCatalog.buy(id)        -> "" or a reason (pays, makes it active)
##     MountCatalog.set_active(id) -> "" or a reason
##
## Prices sit next to the Stash House rents (EconomyBalance): a night at the
## inn is 10 gold and an early run beyond brings home ~80-150, so the pony is
## a run or two of saving, the courser a real goal, and the flyers are the
## long goals of the game.
##
## Each entry: id, name, price, blurb, tag (one line for the stable list),
## ride speeds (walk / gallop m/s; the player's own are 5 / 9), jump velocity,
## hidden (never sold, given by a story), an ability ("" | "surefoot": walks up slopes to ~68 degrees | "climb": runs
## up cliffs and walls | "fly": takes off, see `fly` speeds), and `look`: the
## MountRig body (kind + overrides of its plan, colours, pattern, features).

const MOUNTS := [
	{"id": "pony", "name": "Hill Kirin", "price": 120, "tag": "Sturdy and cheap",
		"blurb": "A deer-dragon foal of the low hills, stubborn and unbothered by anything. Half again your pace, and twice it at a gallop.",
		"walk": 7.0, "gallop": 14.0, "jump": 6.0, "ability": "",
		"look": {"id": "pony", "kind": "kirin", "model": "res://models/mounts/kirin.res", "size": 0.88, "scaled": 0.75,
			"colors": {"coat": Color(0.62, 0.4, 0.22), "belly": Color(0.9, 0.78, 0.58), "legs": Color(0.3, 0.17, 0.1), "muzzle": Color(0.3, 0.19, 0.13),
				"scales": Color(0.46, 0.4, 0.2), "scale_edge": Color(0.82, 0.62, 0.32), "mane": Color(0.36, 0.13, 0.05), "mane_tip": Color(0.95, 0.55, 0.2),
				"horn": Color(0.36, 0.25, 0.16), "horn_tip": Color(0.9, 0.8, 0.6), "eye": Color(0.85, 0.5, 0.1), "saddle": Color(0.42, 0.24, 0.14), "cloth": Color(0.55, 0.16, 0.12)}}},
	{"id": "courser", "name": "Wallrunner Kirin", "price": 380, "tag": "Fast and light",
		"blurb": "Long-legged and quick, pale as river jade, bred on the switchbacks under the Wall. Outruns most things that hunt out there.",
		"walk": 8.5, "gallop": 18.0, "jump": 6.5, "ability": "",
		"look": {"id": "courser", "kind": "kirin", "model": "res://models/mounts/kirin.res", "size": 1.0, "sheen": 0.4,
			"colors": {"coat": Color(0.8, 0.84, 0.82), "belly": Color(0.97, 0.94, 0.86), "legs": Color(0.3, 0.42, 0.44), "muzzle": Color(0.36, 0.44, 0.46),
				"scales": Color(0.32, 0.62, 0.56), "scale_edge": Color(0.88, 0.94, 0.8), "mane": Color(0.16, 0.42, 0.42), "mane_tip": Color(0.86, 0.96, 0.9),
				"horn": Color(0.5, 0.42, 0.34), "horn_tip": Color(0.98, 0.94, 0.84), "eye": Color(0.95, 0.68, 0.15), "saddle": Color(0.2, 0.13, 0.09), "cloth": Color(0.14, 0.26, 0.48)}}},
	{"id": "ram", "name": "Stonehorn Ram", "price": 900, "tag": "Sure-footed: walks up steep slopes",
		"blurb": "A great ram from the Stonehorn Highlands. It walks up slopes that throw a kirin, and leaps like the ground means nothing to it.",
		"walk": 8.0, "gallop": 16.0, "jump": 10.0, "ability": "surefoot",
		"look": {"id": "ram", "kind": "ram", "model": "res://models/mounts/ram.res", "size": 1.08, "scaled": 0.0, "sheen": 0.05,
			"colors": {"coat": Color(0.62, 0.57, 0.47), "belly": Color(0.54, 0.49, 0.4), "muzzle": Color(0.22, 0.18, 0.15), "legs": Color(0.2, 0.17, 0.14),
				"mane": Color(0.7, 0.66, 0.58), "horn": Color(0.74, 0.64, 0.48), "eye": Color(0.55, 0.4, 0.1), "saddle": Color(0.3, 0.2, 0.12), "cloth": Color(0.36, 0.3, 0.18)}}},
	{"id": "destrier", "name": "Ironhoof Kirin", "price": 1200, "tag": "Armoured war kirin",
		"blurb": "Black scales edged in iron, a mane like banked coals, and a war-plate across the chest. The last thing a goblin camp wants to see coming.",
		"walk": 8.0, "gallop": 17.0, "jump": 6.0, "ability": "",
		"look": {"id": "destrier", "kind": "kirin", "model": "res://models/mounts/kirin.res", "size": 1.13, "armor": true, "sheen": 0.5,
			"colors": {"coat": Color(0.17, 0.15, 0.17), "belly": Color(0.42, 0.33, 0.3), "legs": Color(0.08, 0.07, 0.08), "muzzle": Color(0.09, 0.08, 0.09),
				"scales": Color(0.13, 0.13, 0.16), "scale_edge": Color(0.62, 0.56, 0.5), "mane": Color(0.35, 0.04, 0.04), "mane_tip": Color(0.95, 0.32, 0.1),
				"horn": Color(0.14, 0.12, 0.12), "horn_tip": Color(0.72, 0.62, 0.5), "eye": Color(0.95, 0.3, 0.08),
				"metal": Color(0.62, 0.64, 0.68), "saddle": Color(0.16, 0.1, 0.07), "cloth": Color(0.5, 0.08, 0.1)}}},
	{"id": "swiftfang", "name": "Swiftfang", "price": 1600, "tag": "Very fast: a great hunting wolf",
		"blurb": "A great grey hunting wolf, raised from a pup by the outriders. Nothing on four legs catches it.",
		"walk": 9.5, "gallop": 25.0, "jump": 8.5, "ability": "",
		"look": {"id": "swiftfang", "kind": "wolf", "model": "res://models/mounts/wolf.res", "size": 1.05, "scaled": 0.0, "sheen": 0.08,
			"colors": {"coat": Color(0.34, 0.33, 0.32), "belly": Color(0.66, 0.63, 0.58), "marking": Color(0.1, 0.1, 0.11, 0.85), "mane": Color(0.13, 0.13, 0.14), "mane_tip": Color(0.44, 0.43, 0.41),
				"horn": Color(0.3, 0.28, 0.28), "horn_tip": Color(0.5, 0.48, 0.46), "eye": Color(0.85, 0.65, 0.15),
				"hoof": Color(0.12, 0.11, 0.11), "saddle": Color(0.24, 0.16, 0.1), "cloth": Color(0.22, 0.32, 0.22)}}},
	{"id": "cragback", "name": "Cragback Climber", "price": 2200, "tag": "Climbs cliffs and walls",
		"blurb": "A broad-footed rock lizard from the Frostpeaks. It runs straight up cliff faces with you on its back.",
		"walk": 7.5, "gallop": 15.0, "jump": 7.0, "ability": "climb", "climb_speed": 7.0,
		"look": {"id": "cragback", "kind": "lizard", "model": "res://models/mounts/lizard.res", "size": 1.0, "striped": true, "scale_size": 0.06, "sheen": 0.5,
			"colors": {"coat": Color(0.3, 0.46, 0.34), "belly": Color(0.82, 0.74, 0.5), "legs": Color(0.22, 0.34, 0.26), "marking": Color(0.1, 0.17, 0.14, 0.85), "scales": Color(0.3, 0.46, 0.34), "scale_edge": Color(0.2, 0.32, 0.24), "horn": Color(0.75, 0.33, 0.13), "horn_tip": Color(0.98, 0.72, 0.36),
				"eye": Color(0.9, 0.7, 0.1), "saddle": Color(0.3, 0.18, 0.1), "cloth": Color(0.5, 0.3, 0.1)}}},
	{"id": "starfire", "name": "Starfire Kirin", "price": 3800, "tag": "Fastest on the ground",
		"blurb": "Night-blue, with a mane of living starlight and antlers like pale branches. It runs like a falling star and its hooves leave light behind.",
		"walk": 10.0, "gallop": 30.0, "jump": 8.0, "ability": "",
		"look": {"id": "starfire", "kind": "kirin", "model": "res://models/mounts/kirin.res", "size": 1.05, "glow_mane": true, "glow_hooves": true, "sheen": 0.6,
			"colors": {"coat": Color(0.13, 0.16, 0.36), "belly": Color(0.3, 0.34, 0.6), "legs": Color(0.08, 0.09, 0.22), "muzzle": Color(0.08, 0.08, 0.18),
				"scales": Color(0.16, 0.24, 0.55), "scale_edge": Color(0.6, 0.85, 1.0), "spots": Color(0.85, 0.92, 1.0, 0.9), "glow": Color(0.55, 0.8, 1.0),
				"mane": Color(0.3, 0.5, 1.0), "mane_tip": Color(0.8, 0.95, 1.0), "horn": Color(0.5, 0.55, 0.8), "horn_tip": Color(0.95, 0.97, 1.0), "eye_glow": Color(0.6, 0.85, 1.0),
				"saddle": Color(0.85, 0.82, 0.78), "cloth": Color(0.3, 0.2, 0.55)}}},
	{"id": "griffin", "name": "Skyreaver Griffin", "price": 6000, "tag": "Flies",
		"blurb": "Eagle before, lion behind, and wings that blot out the sun. Space to climb, Ctrl to dive, steer with the camera.",
		"walk": 8.5, "gallop": 18.0, "jump": 7.0, "ability": "fly", "fly": {"speed": 16.0, "boost": 30.0, "climb": 9.0},
		"look": {"id": "griffin", "kind": "griffin", "model": "res://models/mounts/griffin.res", "size": 1.1, "scaled": 0.0, "sheen": 0.1,
			"colors": {"coat": Color(0.74, 0.56, 0.32), "belly": Color(0.86, 0.72, 0.5), "legs": Color(0.93, 0.7, 0.22), "hoof": Color(0.98, 0.76, 0.2), "muzzle": Color(0.95, 0.94, 0.9),
				"feather": Color(0.42, 0.28, 0.16), "feather_tip": Color(0.16, 0.1, 0.06), "wing": Color(0.42, 0.28, 0.16),
				"horn": Color(0.3, 0.25, 0.2), "horn_tip": Color(0.5, 0.42, 0.34), "mane": Color(0.42, 0.28, 0.16), "mane_tip": Color(0.9, 0.82, 0.68), "eye": Color(0.85, 0.55, 0.05), "saddle": Color(0.36, 0.21, 0.12), "cloth": Color(0.15, 0.3, 0.5)}}},
	{"id": "drake", "name": "Emberwing Drake", "price": 9500, "tag": "Flies, fastest of all",
		"blurb": "A young fire drake, black-scaled with an ember belly. The fastest thing in the sky, and it knows it.",
		"walk": 8.5, "gallop": 20.0, "jump": 7.5, "ability": "fly", "fly": {"speed": 20.0, "boost": 42.0, "climb": 12.0},
		"look": {"id": "drake", "kind": "drake", "model": "res://models/mounts/drake.res", "size": 1.15, "scale_size": 0.075, "sheen": 0.55,
			"colors": {"coat": Color(0.16, 0.13, 0.14), "belly": Color(0.85, 0.42, 0.14), "legs": Color(0.1, 0.08, 0.09), "scales": Color(0.2, 0.12, 0.13), "scale_edge": Color(0.55, 0.15, 0.08), "horn": Color(0.24, 0.2, 0.18), "horn_tip": Color(0.62, 0.52, 0.44),
				"wing": Color(0.18, 0.14, 0.14), "membrane": Color(0.5, 0.14, 0.08), "glow": Color(1.0, 0.5, 0.15), "eye_glow": Color(1.0, 0.6, 0.15),
				"saddle": Color(0.25, 0.14, 0.08), "cloth": Color(0.6, 0.15, 0.06)}}},
	# Never sold (hidden): it follows you home at the end of Nevertide's story.
	{"id": "tideray", "name": "Tide Ray", "price": 5200, "tag": "Flies: swims through dry air", "hidden": true,
		"blurb": "It remembers a sea that isn't there any more, and swims in it. Space to climb, Ctrl to dive. It likes to show you things.",
		"walk": 8.0, "gallop": 17.0, "jump": 6.5, "ability": "fly", "fly": {"speed": 15.0, "boost": 28.0, "climb": 8.0},
		"look": {"id": "tideray", "kind": "ray", "model": "res://models/quest/tideray.res", "size": 1.0}},
	# The hidden four (HiddenMounts): find one asleep in the land beyond, beat it, and
	# it lets you up. "beast" is the monster it is (MobCatalog), size how big you ride it.
	{"id": "umbrel", "name": "Umbrel", "price": 0, "tag": "Fastest on the ground, and climbs", "hidden": true,
		"blurb": "The night between stars, with paws. Nothing that runs is quicker, and a cliff is only more ground to it.",
		"walk": 10.0, "gallop": 33.0, "jump": 10.0, "ability": "climb", "climb_speed": 11.0,
		"look": {"id": "umbrel", "kind": "beast", "beast": "umbrel", "voice": "beast", "size": 1.7,
			"colors": {"saddle": Color(0.13, 0.12, 0.17), "cloth": Color(0.17, 0.15, 0.33), "metal": Color(0.62, 0.65, 0.74)}}},
	{"id": "hoarking", "name": "Hoarking", "price": 0, "tag": "Sure-footed, and leaps highest of all", "hidden": true,
		"blurb": "Lord of First Snow. It has never gone round a mountain in its life. Hold on when it jumps.",
		"walk": 9.0, "gallop": 26.0, "jump": 15.0, "ability": "surefoot",
		"look": {"id": "hoarking", "kind": "beast", "beast": "hoarking", "voice": "bellow", "hooved": true, "size": 1.45,
			"colors": {"saddle": Color(0.27, 0.19, 0.14), "cloth": Color(0.16, 0.27, 0.40), "metal": Color(0.68, 0.72, 0.78)}}},
	{"id": "azkar", "name": "Azkar", "price": 0, "tag": "Flies, and turns on a coin", "hidden": true,
		"blurb": "The Red Mane of the Sunscar. It climbs like smoke off a fire, and it only lets you steer because you won.",
		"walk": 9.0, "gallop": 23.0, "jump": 9.0, "ability": "fly", "fly": {"speed": 22.0, "boost": 40.0, "climb": 16.0},
		"look": {"id": "azkar", "kind": "beast", "beast": "azkar", "voice": "beast", "size": 1.65,
			"colors": {"saddle": Color(0.24, 0.13, 0.08), "cloth": Color(0.42, 0.10, 0.07), "metal": Color(0.70, 0.60, 0.42)}}},
	{"id": "aldervane", "name": "Aldervane", "price": 0, "tag": "A dragon. Nothing in the sky is faster", "hidden": true,
		"blurb": "The Autumn Wyrm, older than the Wall and the colour of every October since. It carries one rider, and it chose the one who beat it.",
		"walk": 8.0, "gallop": 21.0, "jump": 9.0, "ability": "fly", "fly": {"speed": 26.0, "boost": 54.0, "climb": 14.0},
		"look": {"id": "aldervane", "kind": "beast", "beast": "aldervane", "voice": "rumble", "size": 2.3,
			"colors": {"saddle": Color(0.22, 0.13, 0.08), "cloth": Color(0.36, 0.13, 0.05), "metal": Color(0.72, 0.58, 0.34)}}},
]


static func get_mount(id: String) -> Dictionary:
	for m in MOUNTS:
		if m.id == id:
			return m
	return {}


## "Your Hill Kirin", but Aldervane is nobody's Aldervane.
static func called(m: Dictionary) -> String:
	return String(m.name) if m.look.has("beast") else "Your %s" % m.name


static func owned() -> Array:
	return _data().get("owned", [])


static func owns(id: String) -> bool:
	return id in owned()


static func owns_any() -> bool:
	return not owned().is_empty()


## The mount that waits beyond the Wall ("" if you own none).
static func active_id() -> String:
	var id := String(_data().get("active", ""))
	if owns(id):
		return id
	return String(owned()[0]) if owns_any() else ""


static func active() -> Dictionary:
	return get_mount(active_id())


## What the stable has to show: everything for sale, and what is yours already.
static func on_show() -> Array:
	return MOUNTS.filter(func(m: Dictionary) -> bool: return not m.get("hidden", false) or owns(m.id))


## Pays for a mount and makes it the one that waits for you. "" or a reason.
static func buy(id: String) -> String:
	var m := get_mount(id)
	if m.is_empty() or (m.get("hidden", false) and not owns(id)):
		return "There's no such animal here."
	if owns(id):
		return "That one's already yours."
	var price := int(m.price)
	if PlayerData.gold < price:
		return "That's %d gold, and you have %d." % [price, PlayerData.gold]
	PlayerData.spend_gold(price)
	var d := _data()
	var list: Array = d.get("owned", [])
	list.append(id)
	d.owned = list
	d.active = id
	_changed()
	return ""


## A mount that was never for sale is given instead. False if it was already yours.
static func give(id: String) -> bool:
	if get_mount(id).is_empty() or owns(id):
		return false
	var d := _data()
	d.owned = d.get("owned", []) + [id]
	d.active = id
	_changed()
	return true


static func set_active(id: String) -> String:
	if not owns(id):
		return "You don't own that one."
	_data().active = id
	_changed()
	return ""


static func _data() -> Dictionary:
	if not SaveGame.extra.get("mounts") is Dictionary:
		SaveGame.extra["mounts"] = {}
	return SaveGame.extra["mounts"]


static func _changed() -> void:
	PlayerData.save()

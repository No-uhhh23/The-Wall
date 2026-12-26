class_name MainQuest
extends RefCounted
## The main questline: chapter data and where each step points.
##
## Quest state lives in Journey (scripts/intro/journey.gd) like the first
## quest's, so the tracker, the quest log and saving work the same way. This
## file holds the chapters (DEFS, same shape as Journey.QUEST_DEFS), what
## each step points at (TARGETS) and the per-player tokens (crown, castle...).
##
## Scene logic: StoryOutpost (talks, waypoints, the Act I finale in the
## outpost) and StoryBeyond (camp, Beacon, castle, guardians, the vision).
## Words: StoryLines. Undecided names: StoryNames.
##
## All three acts are built (chapters 1-11). The design doc is linked from
## HANDOFF.md ("The main questline").

const ORDER: Array[StringName] = [
	&"mq1_dimming_shard", &"mq2_wall_remembers", &"mq3_wardens_oath",   # Act I
	&"mq4_lantern_mirefen", &"mq5_gardeners_grief", &"mq6_ash_and_oath", &"mq7_frost_dusk_mere", &"mq8_eyes_open",   # Act II
	&"mq9_titans_ribs", &"mq10_highcrag", &"mq11_beacon",   # Act III
]
## First chapter of each act (for the act title card).
const ACT_STARTS := {&"mq1_dimming_shard": "ACT I\nThe Breathing Stone", &"mq4_lantern_mirefen": "ACT II\nFive Sparks", &"mq9_titans_ribs": "ACT III\nThe Long Way Home"}
## The quest that has to be done before the main questline begins.
const AFTER := &"a_bed_for_the_night"

## Quest-only items (kind "quest": they stay in the bag when you die and
## nobody buys them) and the Sigils (amulets you keep).
const ITEMS := {
	&"wicks_journal": {"name": "Wick's Journal", "kind": "quest", "rarity": "uncommon", "value": 0, "weight": 0.3,
		"description": "Five days of a young crosser's handwriting, getting smaller and more careful. The last line: \"She said the light would make us whole.\""},
	&"unlit_lantern": {"name": "Unlit Lantern", "kind": "quest", "rarity": "rare", "value": 0, "weight": 1.2,
		"description": "Iron, old, cold as snow in full sun. Someone scratched marks into the base long ago."},
	&"crown_sigil": {"name": "Crown Sigil", "kind": "quest", "rarity": "legendary", "value": 0, "weight": 0.4,
		"description": "Warm to the touch. It turns slowly in your palm until it points toward the Wall."},
	&"sigil_dusk": {"name": "Sigil of Dusk", "kind": "armor", "slot": "amulet", "rarity": "legendary", "value": 0, "weight": 0.4,
		"stats": {"stamina": 20, "resist": 6},
		"description": "The Crown of Dusk's seal, on a Relic Vault chain. In the dark it shows stars that are not in the sky."},
	&"sigil_thorn": {"name": "Sigil of Thorn", "kind": "armor", "slot": "amulet", "rarity": "legendary", "value": 0, "weight": 0.4,
		"stats": {"health": 25, "resist": 4},
		"description": "The Crown of Thorn's seal, on a Relic Vault chain. A green shoot grows from it every morning and is gone by noon."},
	&"sigil_frost": {"name": "Sigil of Frost", "kind": "armor", "slot": "amulet", "rarity": "legendary", "value": 0, "weight": 0.4,
		"stats": {"armor": 6, "health": 15},
		"description": "The Crown of Frost's seal, on a Relic Vault chain. Silver that never tarnishes and never warms."},
	&"sigil_mere": {"name": "Sigil of the Mere", "kind": "armor", "slot": "amulet", "rarity": "legendary", "value": 0, "weight": 0.4,
		"stats": {"magic": 10, "resist": 6},
		"description": "The Crown of the Mere's seal, on a Relic Vault chain. Hold it to your ear and you hear rain on a lake."},
	&"sigil_wyrm": {"name": "Sigil of the Wyrm", "kind": "armor", "slot": "amulet", "rarity": "legendary", "value": 0, "weight": 0.4,
		"stats": {"damage": 4, "crit": 5},
		"description": "The Crown of the Wyrm's seal, on a Relic Vault chain. It is always a little too hot to hold for long."},
}
const ACT2_ITEMS := {
	&"queens_bridle": {"name": "Queen's Bridle", "kind": "quest", "rarity": "epic", "value": 0, "weight": 2.0,
		"description": "Black scale and gold wire, sized for a drake. Still warm on one side."},
	&"spark_thorn": {"name": "Spark of Thorn", "kind": "quest", "rarity": "legendary", "value": 0, "weight": 0.1,
		"description": "Green light that smells of apples. It once lived in the Lord-Gardener of Thornwatch."},
	&"spark_wyrm": {"name": "Spark of the Wyrm", "kind": "quest", "rarity": "legendary", "value": 0, "weight": 0.1,
		"description": "A coal that never cools. It was Ashmaw's, and the queen's before that."},
	&"spark_frost": {"name": "Spark of Frost", "kind": "quest", "rarity": "legendary", "value": 0, "weight": 0.1,
		"description": "A white light that rings like a struck bell when it is cold. It always is."},
	&"spark_dusk": {"name": "Spark of Dusk", "kind": "quest", "rarity": "legendary", "value": 0, "weight": 0.1,
		"description": "A violet point of light with nothing around it. Looking at it too long makes you forget what you were looking for."},
	&"spark_mere": {"name": "Spark of the Mere", "kind": "quest", "rarity": "legendary", "value": 0, "weight": 0.1,
		"description": "Blue light that ripples when you speak near it, as if it is listening."},
	&"crown_letters": {"name": "Crown Letters", "kind": "quest", "rarity": "epic", "value": 0, "weight": 0.3,
		"description": "Letters sealed in crown wax, written the week before the Sundering."},
}
const ACT3_ITEMS := {
	&"warden_token": {"name": "Warden's Token", "kind": "quest", "rarity": "rare", "value": 0, "weight": 0.2,
		"description": "A worn iron disc stamped with an open hand. Under the old law, it means: I ask properly."},
}
## The endings (flags.ending). "home" needs the Sleeper's trust from the Ribs.
const ENDINGS := [&"dawn", &"warden", &"home"]
const SIGIL_ITEM := {"shadow": &"sigil_dusk", "life": &"sigil_thorn", "metal": &"sigil_frost", "water": &"sigil_mere", "dragon": &"sigil_wyrm"}

## Same shape as Journey.QUEST_DEFS. Step texts may use StoryNames tokens and
## {castle} {crown} {sigil} {shaft}; a third entry is a count goal.
const DEFS := {
	&"mq1_dimming_shard": {
		"title": "The Dimming Shard",
		"chapter": "Act I, Chapter 1",
		"giver": "Maren, Keeper of the Accord",
		"location": "The Shrine of Accord",
		"summary": "The shard in the Shrine of Accord calls every sleeper home when they die beyond {wall}. Three crossers died last week and never woke. Maren wants to know why.",
		"steps": [
			["talk_maren", "Speak with Maren at the Shrine of Accord"],
			["ask_hask", "Ask Warden Hask at the Warden Lodge where the lost crossers went"],
			["find_camp", "Find the lost crossers' camp on the Glasswind Steppe ({shaft})"],
			["clear_camp", "Drive off the creatures picking over the camp", 4],
			["search_camp", "Search the camp"],
			["report_maren", "Bring the lantern to Maren"],
		],
		"rewards": {"xp": 260, "gold": 40, "items": [&"minor_tonic"]},
	},
	&"mq2_wall_remembers": {
		"title": "What the Wall Remembers",
		"chapter": "Act I, Chapter 2",
		"giver": "Ilse Vane, Cartographer",
		"location": "The Beacon of Aster",
		"summary": "Old Warden marks on Wick's lantern point to the Beacon, the great crystal on the plains beyond {wall}. Whoever made the lantern made it there.",
		"steps": [
			["show_ilse", "Show the lantern to Ilse Vane at the Cartographer's tower"],
			["reach_beacon", "Go to the Beacon of Aster"],
			["defend_beacon", "Fight off the creatures drawn to the light", 5],
			["tell_odric", "Tell Odric what you saw"],
		],
		"rewards": {"xp": 340, "gold": 60, "items": [&"greater_tonic"]},
	},
	&"mq3_wardens_oath": {
		"title": "The Warden's Oath",
		"chapter": "Act I, Chapter 3",
		"giver": "Odric",
		"location": "{Castle}",
		"summary": "{Wall} is a titan, bound by the Wardens three hundred years ago, and you carry the light of the {crown}. Find its Sigil at {castle} before the lantern-bearer does.",
		"steps": [
			["reach_castle", "Travel to {castle}"],
			["clear_castle", "Clear the creatures nesting in the ruins", 6],
			["take_sigil", "Take the {sigil} from the old throne"],
			["show_aurel", "Show the Sigil to Custodian Aurel at the Relic Vault"],
			["tell_odric", "Return to Odric"],
		],
		"rewards": {"xp": 480, "gold": 90},
	},
	# ------------------------------------------------------------ Act II
	&"mq4_lantern_mirefen": {
		"title": "The Lantern in the Mirefen",
		"chapter": "Act II, Chapter 4",
		"giver": "Odric",
		"location": "The Drowned Temple",
		"summary": "Quillon has been buying cold glass from people who carry lanterns. Somewhere in the Mirefen, someone is waiting to be found.",
		"steps": [
			["talk_quillon", "Ask Quillon at the Loot Exchange about the cold glass"],
			["follow_lights", "Follow the lantern lights through the Mirefen", 5],
			["meet_vesper", "Meet whoever is waiting at the Drowned Temple"],
			["ambush", "Survive the Lanternbound ambush", 3],
			["tell_maren", "Tell Maren who you met"],
		],
		"rewards": {"xp": 520, "gold": 70},
	},
	&"mq5_gardeners_grief": {
		"title": "The Gardener's Grief",
		"chapter": "Act II, Chapter 5",
		"giver": "Odric",
		"location": "The Old Root Grove",
		"summary": "Each fallen lord of {realm} still carries their crown's spark. The Lord-Gardener of Thornwatch became the Rootwarden, and walks the Old Root Grove.",
		"steps": [
			["ask_odric", "Ask Odric where the five sparks are"],
			["reach_grove", "Find the Rootwarden in the Old Root Grove"],
			["slay_rootwarden", "Defeat the Rootwarden"],
			["race_spark", "Take the Spark of Thorn before the Lanternbound"],
			["bring_spark", "Bring the spark home: Maren wants it for the Shrine; Quillon will pay"],
		],
		"rewards": {"xp": 650, "gold": 0, "items": [&"greater_tonic"]},
	},
	&"mq6_ash_and_oath": {
		"title": "Ash and Oath",
		"chapter": "Act II, Chapter 6",
		"giver": "Odric",
		"location": "Cinder Hollow",
		"summary": "Ashmaw the Cinder Drake still hunts the Ashen Reach for the queen of Caer Vel. Her bridle may be the only thing it still remembers.",
		"steps": [
			["hear_odric", "Hear what Odric knows about Ashmaw"],
			["take_bridle", "Find the queen's bridle in the great hall of Caer Vel"],
			["reach_hollow", "Go to Cinder Hollow in the Ashen Reach"],
			["slay_ashmaw", "Defeat Ashmaw, the Cinder Drake"],
			["take_spark", "Take the Spark of the Wyrm"],
			["tell_odric", "Bring the spark to Odric"],
		],
		"rewards": {"xp": 800, "gold": 110},
	},
	&"mq7_frost_dusk_mere": {
		"title": "Frost, Dusk and the Mere",
		"chapter": "Act II, Chapter 7",
		"giver": "Ilse Vane, Cartographer",
		"location": "Frostfang, Duskhold, Hollowmere",
		"summary": "Three lords left: Hrimgar in Frostfang Citadel, the Ember Knight in Duskhold, the Hollow King in Hollowmere Keep. Ilse wants whatever they remember.",
		"steps": [
			["talk_ilse", "Ask Ilse Vane where the last three lords are"],
			["slay_hrimgar", "Defeat Hrimgar, the Frost Tyrant, at Frostfang Citadel"],
			["slay_varkhul", "Defeat Varkhul, the Ember Knight, at Duskhold"],
			["slay_hollow_king", "Defeat the Hollow King at Hollowmere Keep"],
			["show_letters", "Bring the crown letters to Ilse Vane"],
		],
		"rewards": {"xp": 1200, "gold": 160},
	},
	&"mq8_eyes_open": {
		"title": "The Wall Opens Its Eyes",
		"chapter": "Act II, Chapter 8",
		"giver": "Maren, Keeper of the Accord",
		"location": "The Shrine of Accord",
		"summary": "The shard is failing. When night falls, the Accord may break, and Vesper's Lanternbound are already inside {outpost}.",
		"steps": [
			["talk_maren", "Speak with Maren at the Shrine"],
			["hold_shrine", "Hold the Shrine when the Accord fails", 5],
			["face_vesper", "Face Vesper at the Shrine"],
			["tell_odric", "Find Odric"],
		],
		"rewards": {"xp": 900, "gold": 120},
	},
	# ----------------------------------------------------------- Act III
	&"mq9_titans_ribs": {
		"title": "The Titan's Ribs",
		"chapter": "Act III, Chapter 9",
		"giver": "Odric",
		"location": "The Titan's Ribs",
		"summary": "Vesper said to ask Odric what he promised {titan}, and what he has been feeding it. There were two titans on the mountain. Only one lay down.",
		"steps": [
			["ask_odric", "Ask Odric what he promised {titan}"],
			["reach_ribs", "Travel to the Titan's Ribs in the Ashen Reach"],
			["read_marks", "Find the Warden marks cut into the bones", 3],
			["hear_bones", "Listen to what the bones remember"],
			["watchers", "Drive off the Lanternbound among the ribs", 3],
			["tell_odric", "Tell Odric what the bones said"],
		],
		"rewards": {"xp": 1300, "gold": 150, "items": [&"greater_tonic"]},
	},
	&"mq10_highcrag": {
		"title": "Highcrag Pass",
		"chapter": "Act III, Chapter 10",
		"giver": "Odric",
		"location": "Highcrag Pass",
		"summary": "Vesper waits on Highcrag Pass with the Frost spark. Under the Wardens' law of the Claim, two willing people may settle a right with steel, and the loser yields.",
		"steps": [
			["ask_hask", "Ask Warden Hask how a Claim is invoked"],
			["reach_pass", "Climb to Highcrag Pass, under the northern mountains"],
			["win_claim", "Win the Claim against Vesper"],
			["tell_odric", "Return to Odric"],
		],
		"rewards": {"xp": 1500, "gold": 200},
	},
	&"mq11_beacon": {
		"title": "The Beacon",
		"chapter": "Act III, Chapter 11",
		"giver": "Maren, Keeper of the Accord",
		"location": "The Beacon of Aster",
		"summary": "Five crowns' worth of light, one Beacon, and a titan that has been waiting three hundred years for someone to keep a promise.",
		"steps": [
			["talk_maren", "Say goodbye to Maren at the Shrine"],
			["reach_beacon", "Go to the Beacon of Aster"],
			["choose", "Decide what to do with the light"],
			["go_home", "Go home to Odric"],
		],
		"rewards": {"xp": 2500, "gold": 400},
	},
}

## What each step points at, for waypoints and triggers.
##   npc:  StoryOutpost.npc_position(name)  (maren, hask, ilse, aurel, odric)
##   site: StoryBeyond.site_xz(name)        (camp, beacon, castle)
##   shaft_to: the step starts in the outpost at the shaft whose spawn is
##             nearest that site; StoryBeyond takes over on the other side.
const TARGETS := {
	"mq1_dimming_shard/talk_maren": {"npc": "maren"},
	"mq1_dimming_shard/ask_hask": {"npc": "hask"},
	"mq1_dimming_shard/find_camp": {"site": "camp", "radius": 55.0},
	"mq1_dimming_shard/clear_camp": {"site": "camp"},
	"mq1_dimming_shard/search_camp": {"site": "camp"},
	"mq1_dimming_shard/report_maren": {"npc": "maren"},
	"mq2_wall_remembers/show_ilse": {"npc": "ilse"},
	"mq2_wall_remembers/reach_beacon": {"site": "beacon", "radius": 60.0},
	"mq2_wall_remembers/defend_beacon": {"site": "beacon"},
	"mq2_wall_remembers/tell_odric": {"npc": "odric"},
	"mq3_wardens_oath/reach_castle": {"site": "castle", "radius": 70.0},
	"mq3_wardens_oath/clear_castle": {"site": "castle"},
	"mq3_wardens_oath/take_sigil": {"site": "castle"},
	"mq3_wardens_oath/show_aurel": {"npc": "aurel"},
	"mq3_wardens_oath/tell_odric": {"npc": "odric"},
	# Act II. kind: reach (radius), lights, meet, rivals, boss, pickup.
	"mq4_lantern_mirefen/talk_quillon": {"npc": "quillon"},
	"mq4_lantern_mirefen/follow_lights": {"site": "temple", "kind": "lights"},
	"mq4_lantern_mirefen/meet_vesper": {"site": "temple", "kind": "meet"},
	"mq4_lantern_mirefen/ambush": {"site": "temple", "kind": "rivals"},
	"mq4_lantern_mirefen/tell_maren": {"npc": "maren"},
	"mq5_gardeners_grief/ask_odric": {"npc": "odric"},
	"mq5_gardeners_grief/reach_grove": {"site": "lair:rootwarden", "kind": "reach", "radius": 90.0},
	"mq5_gardeners_grief/slay_rootwarden": {"site": "lair:rootwarden", "kind": "boss", "boss": &"rootwarden"},
	"mq5_gardeners_grief/race_spark": {"site": "lair:rootwarden", "kind": "pickup", "item": &"spark_thorn", "rivals": 2},
	"mq5_gardeners_grief/bring_spark": {"npc": "maren", "also": "quillon"},
	"mq6_ash_and_oath/hear_odric": {"npc": "odric"},
	"mq6_ash_and_oath/take_bridle": {"site": "caer_vel", "kind": "pickup", "item": &"queens_bridle"},
	"mq6_ash_and_oath/reach_hollow": {"site": "lair:ashmaw", "kind": "reach", "radius": 100.0},
	"mq6_ash_and_oath/slay_ashmaw": {"site": "lair:ashmaw", "kind": "boss", "boss": &"ashmaw"},
	"mq6_ash_and_oath/take_spark": {"site": "lair:ashmaw", "kind": "pickup", "item": &"spark_wyrm"},
	"mq6_ash_and_oath/tell_odric": {"npc": "odric"},
	"mq7_frost_dusk_mere/talk_ilse": {"npc": "ilse"},
	"mq7_frost_dusk_mere/slay_hrimgar": {"site": "lair:hrimgar", "kind": "boss", "boss": &"hrimgar", "spark": &"spark_frost"},
	"mq7_frost_dusk_mere/slay_varkhul": {"site": "lair:varkhul", "kind": "boss", "boss": &"varkhul", "spark": &"spark_dusk"},
	"mq7_frost_dusk_mere/slay_hollow_king": {"site": "lair:hollow_king", "kind": "boss", "boss": &"hollow_king", "spark": &"spark_mere"},
	"mq7_frost_dusk_mere/show_letters": {"npc": "ilse"},
	"mq8_eyes_open/talk_maren": {"npc": "maren"},
	"mq8_eyes_open/hold_shrine": {"npc": "maren", "event": "raid"},
	"mq8_eyes_open/face_vesper": {"npc": "vesper"},
	"mq8_eyes_open/tell_odric": {"npc": "odric"},
	# Act III. Extra kinds: echo (vision + choice), claim (duel), ending.
	"mq9_titans_ribs/ask_odric": {"npc": "odric"},
	"mq9_titans_ribs/reach_ribs": {"site": "ribs", "kind": "reach", "radius": 70.0},
	"mq9_titans_ribs/read_marks": {"site": "ribs", "kind": "lights", "ring": 26.0},
	"mq9_titans_ribs/hear_bones": {"site": "ribs", "kind": "echo"},
	"mq9_titans_ribs/watchers": {"site": "ribs", "kind": "rivals", "level": 3},
	"mq9_titans_ribs/tell_odric": {"npc": "odric"},
	"mq10_highcrag/ask_hask": {"npc": "hask"},
	"mq10_highcrag/reach_pass": {"site": "highcrag", "kind": "reach", "radius": 60.0},
	"mq10_highcrag/win_claim": {"site": "highcrag", "kind": "claim"},
	"mq10_highcrag/tell_odric": {"npc": "odric"},
	"mq11_beacon/talk_maren": {"npc": "maren"},
	"mq11_beacon/reach_beacon": {"site": "beacon", "kind": "reach", "radius": 70.0},
	"mq11_beacon/choose": {"site": "beacon", "kind": "ending"},
	"mq11_beacon/go_home": {"npc": "odric"},
}

## Where the story places things in the land beyond (approximate X/Z; the
## beyond scene nudges them to flat ground). Castle and Beacon come from
## BeyondLandmarks so they follow the landmarks if those move.
const CAMP_XZ := Vector2(-610, -300)        # on the Glasswind Steppe, north-west of its shaft
const CAMP_SPAWN := &"glasswind_steppe"
## Vesper waits on Highcrag Pass a little way from its shaft, toward the Beacon.
const PASS_SPAWN := &"highcrag_pass"


# ------------------------------------------------------------------ state

static func is_story(id: StringName) -> bool:
	return DEFS.has(id)


static func def(id: StringName) -> Dictionary:
	return DEFS.get(id, {})


## The class the story was started with (stored so a later class change can't
## swap the castle mid-chapter).
static func class_id() -> String:
	var c := String(Journey.flags.get("story_class", ""))
	if c == "":
		# Lily grew up in town and works with plants: she comes of the gardeners, the Crown of Thorn.
		c = "life" if PlayerChoice.class_id == "apothecary" else PlayerChoice.class_id
		if not c in StoryLines.CROWNS:
			c = "shadow"
	return c


static func crown() -> Dictionary:
	return StoryLines.CROWNS.get(class_id(), StoryLines.CROWNS["shadow"])


static func sigil_item() -> StringName:
	return SIGIL_ITEM.get(class_id(), &"sigil_dusk")


## The shaft (by name) whose spawn is the given one.
static func shaft_for(spawn: StringName) -> String:
	var keys: Array = BeyondTravel.SPAWNS.keys()
	keys.sort_custom(func(a, b) -> bool:
		return (BeyondTravel.SPAWNS[a]["xz"] as Vector2).x < (BeyondTravel.SPAWNS[b]["xz"] as Vector2).x)
	var i := keys.find(spawn)
	if i < 0 or i >= OutpostBuilder.SHAFT_NAMES.size():
		return "any shaft"
	return OutpostBuilder.SHAFT_NAMES[i]


## The spawn nearest a point in the land beyond (which shaft to recommend).
static func nearest_spawn(xz: Vector2) -> StringName:
	var best: StringName = BeyondTravel.DEFAULT_SPAWN
	var best_d := INF
	for s: StringName in BeyondTravel.SPAWNS:
		var d := (BeyondTravel.SPAWNS[s]["xz"] as Vector2).distance_to(xz)
		if d < best_d:
			best_d = d
			best = s
	return best


## Like nearest_spawn, but only gates the player can walk through from the
## outpost right now (GateLocks: one gate on arrival, more as wardens fall).
## The outpost waypoint uses this so it never sends the player to a sealed gate.
static func nearest_open_spawn(xz: Vector2) -> StringName:
	var best: StringName = GateLocks.FIRST_GATE
	var best_d := INF
	for s: StringName in BeyondTravel.SPAWNS:
		if not GateLocks.is_open(s):
			continue
		var d := (BeyondTravel.SPAWNS[s]["xz"] as Vector2).distance_to(xz)
		if d < best_d:
			best_d = d
			best = s
	return best


## Vesper's "gone in a flash" squash. A physics body (an NPC) must not be
## scaled (Jolt refuses and floods the log), so a body leaves physics and its
## visible children are squashed instead. `tw` should be parallel.
static func squash_out(tw: Tween, n: Node3D, dur: float, delay := 0.0) -> void:
	const SQUASH := Vector3(0.05, 1.6, 0.05)
	tw.tween_interval(dur + delay)   # never an empty tween, so `finished` always fires
	if not (n is CollisionObject3D):
		tw.tween_property(n, "scale", SQUASH, dur).set_delay(delay)
		return
	n.process_mode = Node.PROCESS_MODE_DISABLED   # out of physics (disable_mode REMOVE)
	for c in n.get_children():
		if c is Node3D and not (c is CollisionShape3D):
			tw.tween_property(c, "scale", (c as Node3D).scale * SQUASH, dur).set_delay(delay)


## Approximate X/Z of a story site (before nudging to flat ground).
static func site_xz(site: String) -> Vector2:
	if site.begins_with("lair:"):
		var lair: Dictionary = MobCatalog.get_def(StringName(site.substr(5))).get("lair", {})
		if lair.has("landmark") and BeyondLandmarks.SITES.has(lair["landmark"]):
			return BeyondLandmarks.placed_xz(lair["landmark"])
		if lair.has("near") and BeyondTravel.SPAWNS.has(lair["near"]):
			return (BeyondTravel.SPAWNS[lair["near"]]["xz"] as Vector2) + (lair.get("offset", Vector2.ZERO) as Vector2)
		return Vector2.ZERO
	var lm := site_landmark(site)
	if lm != "" and site != "castle" and BeyondLandmarks.SITES.has(lm):
		return BeyondLandmarks.placed_xz(lm)
	match site:
		"camp":
			return CAMP_XZ
		"highcrag":
			var sp: Vector2 = BeyondTravel.SPAWNS.get(PASS_SPAWN, {}).get("xz", Vector2(-369, -1734))
			var to: Vector2 = BeyondLandmarks.placed_xz("Beacon of Aster") - sp
			return sp + to.normalized() * 80.0 if to.length() > 1.0 else sp
		"beacon":
			return BeyondLandmarks.placed_xz("Beacon of Aster")
		"castle":
			var castle: String = crown()["castle"]
			if BeyondLandmarks.SITES.has(castle):
				return BeyondLandmarks.placed_xz(castle)
	return Vector2.ZERO


## The landmark name a site uses in the beyond scene ("" = story-made spot).
static func site_landmark(site: String) -> String:
	match site:
		"temple":
			return "The Drowned Temple"
		"caer_vel":
			return "Ruins of Caer Vel"
		"ribs":
			return "Titan's Ribs"
		"beacon":
			return "Beacon of Aster"
		"castle":
			return String(crown()["castle"])
	return ""


## Tokens for StoryNames.fmt(): per-player names the lines and steps use.
static func tokens() -> Dictionary:
	var c := crown()
	return {
		"crown": c["crown"], "castle": c["castle"], "sigil": c["sigil"],
		"crown_line": c["line"],
		"shaft": shaft_for(CAMP_SPAWN),
	}


static func fmt(text: String) -> String:
	return StoryNames.fmt(text, tokens())


static func lines(l: Array) -> Array:
	return StoryNames.fmt_lines(l, tokens())


## The active story quest and step: {quest, step (Journey step dict), key,
## target}, or {} when no story step is waiting.
static func current() -> Dictionary:
	for id in ORDER:
		var q: Dictionary = Journey.quests.get(String(id), {})
		if q.is_empty() or q["state"] == "done":
			continue
		var step := Journey.current_step(id)
		if step.is_empty():
			continue
		var key := "%s/%s" % [id, step["id"]]
		return {"quest": id, "step": step, "key": key, "target": TARGETS.get(key, {})}
	return {}


## How dangerous the way to the waiting step is (QuestDanger.way), {} when nothing waits beyond the Wall.
static func danger(quest := &"") -> Dictionary:
	var c := current()
	if c.is_empty() or (quest != &"" and c.quest != quest) or not c.target.has("site"):
		return {}
	var site: String = c.target.site
	var xz := site_xz(site)
	var d := QuestDanger.way(xz)
	d["own"] = site == "castle" and own_castle(String(crown()["castle"]))
	if site.begins_with("lair:"):
		d.level = maxi(d.level, EconomyBalance.boss_level(EconomyBalance.zone_t(xz)))
	return d


## A shut gate that stands much nearer to the castle than the nearest open one: opening it makes the next journey shorter.
static func shut_gate_nearer() -> bool:
	var xz := site_xz("castle")
	var far: float = QuestDanger.way(xz).far
	return BeyondTravel.SPAWNS.keys().any(func(g: StringName) -> bool: return not GateLocks.is_open(g) and BeyondTravel.SPAWNS[g].xz.distance_to(xz) < far - 300.0)


## Until you have its Sigil, those who guard your own crown's castle are no stronger than you: it half knows you.
static func own_castle(landmark: String) -> bool:
	if landmark != String(crown()["castle"]):
		return false
	for step: Dictionary in Journey.quests.get("mq3_wardens_oath", {}).get("steps", []):
		if step["id"] == "take_sigil":
			return not step["done"]
	return Journey.quests.get("mq3_wardens_oath", {}).is_empty()


## True when the given step of the given quest is the one waiting.
static func at(quest: StringName, step_id: String) -> bool:
	var c := current()
	return not c.is_empty() and c["quest"] == quest and c["step"]["id"] == step_id


static func act_one_done() -> bool:
	return bool(Journey.flags.get("act1_done", false))


# --------------------------------------------------------------- progress

## Starts the main questline once the first quest is done (also fixes up a
## save made before the questline existed). Returns the quest started, or &"".
static func ensure_started() -> StringName:
	var bed: Dictionary = Journey.quests.get(String(AFTER), {})
	if bed.is_empty() or bed["state"] != "done":
		return &""
	if not Journey.flags.has("story_class"):
		Journey.flags["story_class"] = class_id()
	for id in ORDER:
		var q: Dictionary = Journey.quests.get(String(id), {})
		if q.is_empty():
			Journey.start_quest(id)
			return id
		if q["state"] != "done":
			return &""
	return &""


## Items you only get by finishing a step: if one is in the bag while its step
## is still open (a crash or quit between the pick-up and the save), the step
## and every step before it count as done.
const PROOF_ITEMS := {
	&"wicks_journal": ["mq1_dimming_shard", "search_camp"],
	&"crown_sigil": ["mq3_wardens_oath", "take_sigil"],
	&"spark_thorn": ["mq5_gardeners_grief", "race_spark"],
	&"queens_bridle": ["mq6_ash_and_oath", "take_bridle"],
	&"spark_wyrm": ["mq6_ash_and_oath", "take_spark"],
}


## Unsticks story quests on load: a step can only be waiting if every step
## after it is still open, and a step whose proof item is in the bag is done.
## Returns how many steps it closed.
static func repair() -> int:
	var fixed := 0
	for item: StringName in PROOF_ITEMS:
		var qs: String = PROOF_ITEMS[item][0]
		var q: Dictionary = Journey.quests.get(qs, {})
		if q.is_empty() or q["state"] == "done" or PlayerData.count_of(item) <= 0:
			continue
		for s in q["steps"]:
			if s["id"] == PROOF_ITEMS[item][1]:
				if not s["done"]:
					s["done"] = true
					fixed += 1
				break
	for id in ORDER:
		var q: Dictionary = Journey.quests.get(String(id), {})
		if q.is_empty() or q["state"] == "done":
			continue
		var steps: Array = q["steps"]
		var last := -1
		for i in steps.size():
			if steps[i]["done"]:
				last = i
		for i in last:
			if not steps[i]["done"]:
				steps[i]["done"] = true
				fixed += 1
		for s in steps:
			if s["done"] and s.has("goal"):
				s["count"] = s["goal"]
	return fixed


## Which bosses' lairs sit in a landmark ("" = near a spawn).
static func lair_landmark(boss: StringName) -> String:
	return String(MobCatalog.get_def(boss).get("lair", {}).get("landmark", ""))


static func act_two_done() -> bool:
	return bool(Journey.flags.get("act2_done", false))


static func act_three_done() -> bool:
	return bool(Journey.flags.get("act3_done", false))


## The ending the player chose at the Beacon (&"" before then).
static func ending() -> StringName:
	return StringName(String(Journey.flags.get("ending", "")))


## The Sleeper's trust: you promised it freedom, or the truth, at the Ribs.
## The third ending ("The Long Way Home") needs it.
static func sleeper_trusts() -> bool:
	return choice(&"sleeper_promise") in [&"promised", &"truth"]


## The endings the player can pick at the Beacon, in menu order.
static func endings_open() -> Array:
	var out := [&"dawn", &"warden"]
	if sleeper_trusts():
		out.append(&"home")
	return out


## A choice the player made with a character (for the NPC relationships
## system): records it and lets People (scripts/people/) apply the sway.
static func choose(choice_id: StringName, pick: StringName, sway: Dictionary = {}) -> void:
	Journey.record_choice(choice_id, pick, sway)


static func choice(choice_id: StringName) -> StringName:
	return StringName(String((Journey.flags.get("choices", {}) as Dictionary).get(String(choice_id), "")))


## People (NPC relationships thread), if present.
static func people() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("People") if tree else null


static func is_foe(key: String) -> bool:
	var p := people()
	return p != null and p.has_method("is_foe") and bool(p.call("is_foe", key))


## Journey calls this whenever any quest finishes.
static func on_quest_done(id: StringName) -> void:
	if id == AFTER or is_story(id):
		var started := ensure_started()
		if started != &"":
			Journey.story_started.emit(started)


## Registers the story's items with PlayerData so the bag and menus know them.
static func register_items() -> void:
	PlayerData.register_items(ITEMS)
	PlayerData.register_items(ACT2_ITEMS)
	PlayerData.register_items(ACT3_ITEMS)

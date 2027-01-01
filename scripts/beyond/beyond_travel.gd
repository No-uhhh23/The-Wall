class_name BeyondTravel
extends RefCounted
## The doorway between the outpost and the land beyond.
##
## From the outpost (e.g. a shaft entrance), send the player somewhere:
##     BeyondTravel.enter(get_tree(), &"frostpeak_ledge")
## From the land beyond, go home:
##     BeyondTravel.return_to_outpost(get_tree())
##
## Each key of SPAWNS is a named spawn point. The beyond scene places the
## player there (the height comes from the terrain). Every spawn also gets a
## glowing "way back" shaft mouth that returns to the outpost.
## Static vars survive scene changes, so no autoload is needed.

const BEYOND_SCENE := "res://scenes/beyond/beyond.tscn"
const OUTPOST_SCENE := "res://scenes/main.tscn"
const DEFAULT_SPAWN := &"verdant_gate"

## name -> { title, xz (approximate world X/Z in the beyond scene) }
## The beyond scene nudges each to the nearest flat ground and faces the
## player toward the middle of the land. North is -Z; the back of the Wall is
## the south edge (z = +2048). 16 spawns in the eight old lands, one in each
## of the four northern ones.
const SPAWNS := {
	&"verdant_gate": {"title": "Verdant Gate", "xz": Vector2(-1035, 412)},          # Verdant Vale
	&"amber_meadow": {"title": "Amber Meadow", "xz": Vector2(945, -457)},          # Verdant Vale, by a lake
	&"southmarch_fields": {"title": "Southmarch Fields", "xz": Vector2(1591, 1648)},     # Verdant Vale, south-east under the Wall
	&"deepwood_hollow": {"title": "Deepwood Hollow", "xz": Vector2(-488, -1272)},       # Deepwood
	&"old_root_grove": {"title": "Old Root Grove", "xz": Vector2(136, -1678)},        # Deepwood, far north
	&"frostpeak_ledge": {"title": "Frostpeak Ledge", "xz": Vector2(-1006, -543)},       # Frostpeaks
	&"mirefen_shallows": {"title": "Mirefen Shallows", "xz": Vector2(1192, -1438)},      # Mirefen
	&"sunken_fen": {"title": "Sunken Fen", "xz": Vector2(1544, 1057)},            # Mirefen, south-east
	&"sunscar_mesa": {"title": "Sunscar Mesa", "xz": Vector2(1348, 57)},          # Sunscar Badlands
	&"redrock_canyon": {"title": "Redrock Canyon", "xz": Vector2(447, 1590)},        # Sunscar Badlands, near the Wall
	&"ashen_verge": {"title": "Ashen Verge", "xz": Vector2(1437, 455)},          # Ashen Reach
	&"cinder_hollow": {"title": "Cinder Hollow", "xz": Vector2(488, -903)},         # Ashen Reach, north
	&"shimmer_glade": {"title": "Shimmer Glade", "xz": Vector2(-1183, 1612)},         # Shimmerglass Wilds, south-west
	&"glasswind_steppe": {"title": "Glasswind Steppe", "xz": Vector2(-457, -182)},      # Shimmerglass Wilds, near the Beacon
	&"stonehorn_rise": {"title": "Stonehorn Rise", "xz": Vector2(-418, 407)},        # Stonehorn Highlands
	&"highcrag_pass": {"title": "Highcrag Pass", "xz": Vector2(-369, -1734)},         # Stonehorn Highlands, far north
	# North of the Hushback Mountains, one in each land there (Noah, Dec 31).
	&"everfall": {"title": "The Everfall", "xz": Vector2(-1237, -2641)},
	&"saltmirror": {"title": "The Saltmirror", "xz": Vector2(972, -4311)},
	&"nightfold": {"title": "The Nightfold", "xz": Vector2(-877, -4641)},
	&"wreckers_shore": {"title": "The Wreckers' Shore", "xz": Vector2(-1482, -5018)},
}

## Spawn the next beyond scene should use. Cleared once used.
static var pending_spawn: StringName = &""
## Spawn the player last arrived at (useful to the outpost on return).
static var last_spawn: StringName = &""


static func spawn_names() -> Array:
	return SPAWNS.keys()


static func enter(tree: SceneTree, spawn: StringName = DEFAULT_SPAWN) -> void:
	if not SPAWNS.has(spawn):
		push_warning("Unknown beyond spawn '%s', using default" % spawn)
		spawn = DEFAULT_SPAWN
	if not GateLocks.is_open(spawn):   # sealed gates only open from the far side
		spawn = GateLocks.FIRST_GATE
	pending_spawn = spawn
	PlayerData.save()   # bag and gear to disk before crossing
	LoadingScreen.go(tree, BEYOND_SCENE, {"spawn": spawn})   # loading screen, scripts/ui/loading/


## Called by the beyond scene: which spawn to use now.
static func take_spawn() -> StringName:
	var s := pending_spawn if SPAWNS.has(pending_spawn) else DEFAULT_SPAWN
	pending_spawn = &""
	last_spawn = s
	return s


static func return_to_outpost(tree: SceneTree) -> void:
	PlayerData.save()   # keep what was looted beyond
	LoadingScreen.go(tree, OUTPOST_SCENE, {"destination": "The Outpost"})

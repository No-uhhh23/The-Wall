class_name SecretCatalog
extends RefCounted
## Every hidden place in the game: what it is, where it goes, how you get in
## and what it gives. Built by SecretBuilder, run by SecretPlace, placed and
## saved by the Secrets autoload (scripts/secrets/secrets.gd).
##
## Keys of a place:
##   id, name        save key and display name
##   where           "beyond" or "outpost"
##   region          BeyondWorldGen.Biome the place is hidden in (beyond), or
##                   -1 for the Vault (placed near the Wall's back face)
##   theme           look and loot theme (THEMES below; also the loot thread's
##                   LootTables.roll_cache theme)
##   form            grotto | ring | spire | buried | vault | shelf | crack | moonstone
##   seal            grotto entrances: open | cracked | illusory | falls | moon | sigils
##   puzzle          rings: braziers | bells | statues | runes ("" = none)
##   tier            1..5 reward strength
##   relic           one-off relic id given the first time the cache is opened
##   sigil           Warden Sigil id given when the puzzle is solved (7 in all)
##   guards          monster ids that burst out when the cache is first opened
##   whisper         the line shown when you come near and haven't found it
##   lore            the line shown when you find it

const RESTOCK_DAYS := 3          # a looted cache fills again after this many days
const SIGIL_COUNT := 7

const PLACES: Array = [
	# --- The Verdant Vale ---------------------------------------------------
	{"id": "hedge_king_barrow", "name": "The Barrow of the Hedge King", "where": "beyond", "region": 0, "theme": "vale",
		"form": "grotto", "seal": "cracked", "tier": 2, "relic": "secret_hedge_crown",
		"whisper": "Wind hums through a crack in the hillside, as if the hill were breathing.",
		"lore": "A king of hedgerows and harvests, buried with his crown of thorns and wheat. The stone was only ever meant to keep the sheep out."},
	{"id": "shepherds_tithe", "name": "The Shepherd's Tithe", "where": "beyond", "region": 0, "theme": "vale",
		"form": "buried", "tier": 1,
		"whisper": "Three flat stones, stacked by a careful hand. Someone meant to come back.",
		"lore": "A shepherd's savings, buried under a cairn the year the shafts opened. Nobody came back for it."},
	# --- The Deepwood -------------------------------------------------------
	{"id": "lantern_hollow", "name": "The Lantern Hollow", "where": "beyond", "region": 1, "theme": "deepwood",
		"form": "ring", "puzzle": "braziers", "tier": 2, "sigil": "warden_sigil_wood",
		"whisper": "Cold lamps stand in a ring among the roots. Each has notches cut into its foot.",
		"lore": "The Wardens lit these in order to call the forest's spirits to council. Light them, one notch to five."},
	{"id": "hermit_root_cellar", "name": "The Hermit's Root Cellar", "where": "beyond", "region": 1, "theme": "deepwood",
		"form": "grotto", "seal": "illusory", "tier": 2, "relic": "secret_hermit_lamp",
		"whisper": "Moths drift into the mossy rock and do not come out.",
		"lore": "The hermit hid his door behind a glamour and his fear behind the door. Only the moths ever visited."},
	# --- The Frostpeaks -----------------------------------------------------
	{"id": "whispering_icefall", "name": "The Whispering Icefall", "where": "beyond", "region": 2, "theme": "frost",
		"form": "grotto", "seal": "falls", "tier": 3, "relic": "secret_icefall_tear",
		"whisper": "Behind the falling meltwater, the rock sounds hollow.",
		"lore": "Meltwater has poured over this door for a thousand winters. What was hidden here was never meant to be found dry."},
	{"id": "sleeping_thane", "name": "Tomb of the Sleeping Thane", "where": "beyond", "region": 2, "theme": "frost",
		"form": "grotto", "seal": "moon", "tier": 4, "relic": "secret_thane_oathring", "guards": ["rimeclaw", "rimeclaw", "frostwisp"],
		"whisper": "A door with a carved moon. In daylight, the moon is dark.",
		"lore": "The thane swore to wake when the Wall falls. His hounds still keep his oath for him."},
	# --- The Sunscar Badlands -----------------------------------------------
	{"id": "sundial_of_kesh", "name": "The Sundial of Kesh", "where": "beyond", "region": 3, "theme": "badlands",
		"form": "ring", "puzzle": "statues", "tier": 3, "sigil": "warden_sigil_sun",
		"whisper": "Four stone watchers stand in the sand, each looking the wrong way.",
		"lore": "Kesh's astronomers turned their watchers to face the noon stone. Turn them home and the dial remembers."},
	{"id": "vulture_spire", "name": "The Vulture Spire", "where": "beyond", "region": 3, "theme": "badlands",
		"form": "spire", "tier": 3, "relic": "secret_vulture_charm",
		"whisper": "Old footholds spiral up the spire. Something glints in the nest at the top.",
		"lore": "Vultures take what shines. Generations of them have built this nest out of other people's treasure."},
	# --- The Mirefen --------------------------------------------------------
	{"id": "bellwater_chapel", "name": "The Bellwater Chapel", "where": "beyond", "region": 4, "theme": "mire",
		"form": "ring", "puzzle": "bells", "tier": 3, "sigil": "warden_sigil_bell",
		"whisper": "Bells hang over the bog water. A worn stone shows them in a row.",
		"lore": "The chapel sank, but the bells stayed above water. The old hymn is cut into the stone: ring it right."},
	{"id": "bog_witch_stash", "name": "The Bog-Witch's Stash", "where": "beyond", "region": 4, "theme": "mire",
		"form": "buried", "tier": 2,
		"whisper": "A crooked stake and a ring of toadstools. The mud here has been dug before.",
		"lore": "The witch buried her best brews where no honest person would dig. You are not, it seems, an honest person."},
	# --- The Ashen Reach ----------------------------------------------------
	{"id": "cinder_runes", "name": "The Cinder Runes", "where": "beyond", "region": 5, "theme": "ashen",
		"form": "ring", "puzzle": "runes", "tier": 4, "sigil": "warden_sigil_ember",
		"whisper": "Rune stones lie scattered around a scorched dais, still warm to the touch.",
		"lore": "The forge-priests woke the dais by touching every rune before the first one cooled. They were fast. Be faster."},
	{"id": "obsidian_mirror", "name": "The Obsidian Mirror", "where": "beyond", "region": 5, "theme": "ashen",
		"form": "grotto", "seal": "illusory", "tier": 4, "relic": "secret_ash_mirror", "guards": ["cinder_imp", "cinder_imp", "magma_hound"],
		"whisper": "Your reflection in the black glass looks back a moment too late.",
		"lore": "The mirror shows a door that isn't there. Walk into it anyway."},
	# --- The Shimmerglass Wilds ---------------------------------------------
	{"id": "prism_choir", "name": "The Prism Choir", "where": "beyond", "region": 6, "theme": "shimmer",
		"form": "ring", "puzzle": "bells", "tier": 4, "sigil": "warden_sigil_prism",
		"whisper": "Crystals hang from arches and sing when the wind touches them.",
		"lore": "The glass sings the song it was grown to. The notes are carved on the stone; the crystals remember the rest."},
	{"id": "glasswind_perch", "name": "The Glasswind Perch", "where": "beyond", "region": 6, "theme": "shimmer",
		"form": "spire", "tier": 4, "relic": "secret_glasswind_feather",
		"whisper": "Footholds of glass climb a crystal pillar into the wind.",
		"lore": "A watcher's seat on top of the world. Whoever sat here last left in a hurry, and left something behind."},
	# --- The Stonehorn Highlands --------------------------------------------
	{"id": "cairn_nine_horns", "name": "The Cairn of Nine Horns", "where": "beyond", "region": 7, "theme": "highlands",
		"form": "ring", "puzzle": "braziers", "tier": 3, "sigil": "warden_sigil_horn",
		"whisper": "Horned skulls crown a ring of cold braziers on the hill.",
		"lore": "Highland clans lit the cairn to swear their truces. Light it as they did, first to last."},
	{"id": "stonehorn_delve", "name": "The Stonehorn Delve", "where": "beyond", "region": 7, "theme": "highlands",
		"form": "grotto", "seal": "cracked", "tier": 3, "relic": "secret_delvers_horn",
		"whisper": "A rockfall seals a passage. The stones on top are loose.",
		"lore": "The miners sealed the delve when they found what they were looking for. They never said what it was."},
	# --- The Vault ----------------------------------------------------------
	{"id": "wardens_vault", "name": "The Wardens' Sealed Vault", "where": "beyond", "region": -1, "theme": "vault",
		"form": "vault", "seal": "sigils", "tier": 5, "relic": "secret_first_warden_crown",
		"guards": ["revenant", "revenant", "revenant_archer", "revenant_archer"],
		"whisper": "A great carved door in the hillside, with seven empty sockets above it.",
		"lore": "Seven Warden Sigils open it. The Wardens built the Wall, and before they sealed it they sealed this."},
	# --- More caves (Dec 2026): two more per region -------------------------
	# "deep": true makes a cavern: a wider, taller chamber with stalagmites and
	# two extra chests (LootCache, refill daily) in side niches.
	{"id": "weir_hollow", "name": "The Hollow Behind the Weir", "where": "beyond", "region": 0, "theme": "vale",
		"form": "grotto", "seal": "falls", "tier": 2, "relic": "secret_millers_ring",
		"whisper": "The little falls sound wrong here: deeper, as if there's a room behind them.",
		"lore": "The miller kept two sets of books and one hidden room. The weir kept his secret long after the mill fell down."},
	{"id": "foxglove_den", "name": "The Foxglove Den", "where": "beyond", "region": 0, "theme": "vale",
		"form": "grotto", "seal": "open", "deep": true, "tier": 3, "relic": "secret_foxglove_locket", "guards": ["briar_hound", "briar_hound", "thornback_boar"],
		"whisper": "Foxgloves grow thick round a dark hole in the hill. Bones lie in the flowers.",
		"lore": "Poachers used the den to hide what they took from the Wardens' herds. The hounds that guard it now were theirs, once."},
	{"id": "weavers_larder", "name": "The Weaver's Larder", "where": "beyond", "region": 1, "theme": "deepwood",
		"form": "grotto", "seal": "cracked", "deep": true, "tier": 3, "relic": "secret_silk_ring", "guards": ["gloomweaver", "gloomweaver", "hollow_stalker"],
		"whisper": "Old silk is strung across a split in the rock, heavy with dust and old husks.",
		"lore": "The weavers wrap what they catch and keep it for later. Some of what they caught was carrying gold."},
	{"id": "rootbound_shrine", "name": "The Rootbound Shrine", "where": "beyond", "region": 1, "theme": "deepwood",
		"form": "grotto", "seal": "moon", "tier": 3, "relic": "secret_rootheart_amulet",
		"whisper": "Roots have grown over a carved door. A moon is cut into the stone, dark in the daylight.",
		"lore": "The forest grew over the shrine and kept it. It opens for moonlight, as the druids did."},
	{"id": "frostbitten_den", "name": "The Frostbitten Den", "where": "beyond", "region": 2, "theme": "frost",
		"form": "grotto", "seal": "cracked", "tier": 3, "relic": "secret_rimeward_ring",
		"whisper": "A wall of packed ice and stone, too neat to be a rockfall.",
		"lore": "Smugglers wintered here, sealed in with their stock. In spring only the ice came out."},
	{"id": "wyrms_cradle", "name": "The Wyrm's Cradle", "where": "beyond", "region": 2, "theme": "frost",
		"form": "grotto", "seal": "open", "deep": true, "tier": 4, "relic": "secret_wyrmscale_amulet", "guards": ["glacier_wyrm", "frostwisp", "frostwisp"],
		"whisper": "A cave mouth breathes frost, and long scrapes lead inside.",
		"lore": "Ice wyrms nest where the cold is oldest, and they line their nests with whatever shines."},
	{"id": "tomb_robbers_hole", "name": "The Tomb-Robbers' Hole", "where": "beyond", "region": 3, "theme": "badlands",
		"form": "grotto", "seal": "illusory", "tier": 3, "relic": "secret_scarab_ring",
		"whisper": "Beetles walk into the sandstone and disappear.",
		"lore": "Kesh's tomb-robbers painted a false wall with old sand-magic and stored their takings behind it. They were caught. Their stash wasn't."},
	{"id": "basilisk_burrow", "name": "The Basilisk Burrow", "where": "beyond", "region": 3, "theme": "badlands",
		"form": "grotto", "seal": "open", "deep": true, "tier": 4, "relic": "secret_basilisk_eye", "guards": ["sand_basilisk", "dune_stinger", "dune_stinger"],
		"whisper": "Stone statues of travellers stand near a burrow. Their faces look terrified.",
		"lore": "Everyone who found the burrow is still standing outside it. Their packs are inside."},
	{"id": "drowned_crypt", "name": "The Drowned Crypt", "where": "beyond", "region": 4, "theme": "mire",
		"form": "grotto", "seal": "moon", "tier": 3, "relic": "secret_crypt_lantern",
		"whisper": "A crypt door half sunk in the bog. A moon is carved on it, dull in daylight.",
		"lore": "The fen-folk buried their dead with a lantern for the dark road. The crypt only opens when that road is lit by the moon."},
	{"id": "lurkers_gullet", "name": "The Lurker's Gullet", "where": "beyond", "region": 4, "theme": "mire",
		"form": "grotto", "seal": "open", "deep": true, "tier": 3, "relic": "secret_fenwalker_ring", "guards": ["bog_lurker", "mire_serpent", "mire_serpent"],
		"whisper": "A cave in the bank smells of rot and old coin. Something drags itself around inside.",
		"lore": "Lurkers swallow what they kill, then cough up what they can't eat. The gullet is where they cough."},
	{"id": "smothered_forge", "name": "The Smothered Forge", "where": "beyond", "region": 5, "theme": "ashen",
		"form": "grotto", "seal": "cracked", "deep": true, "tier": 4, "relic": "secret_forgeheart_ring", "guards": ["slag_golem", "cinder_imp", "cinder_imp"],
		"whisper": "Heat leaks through cracks in a pile of black rock. An anvil rings, far inside.",
		"lore": "The forge-priests buried their forge alive rather than let it fall to the ash-lords. It never went out."},
	{"id": "ember_hermitage", "name": "The Ember Hermitage", "where": "beyond", "region": 5, "theme": "ashen",
		"form": "grotto", "seal": "moon", "tier": 4, "relic": "secret_cinder_rosary",
		"whisper": "A door of fused glass with a moon in it. Behind it, embers glow.",
		"lore": "A hermit prayed here for a hundred years that the fires would end. They didn't. The prayers are still on the walls."},
	{"id": "geode_heart", "name": "The Heart of the Geode", "where": "beyond", "region": 6, "theme": "shimmer",
		"form": "grotto", "seal": "cracked", "deep": true, "tier": 4, "relic": "secret_geode_heart", "guards": ["shardling", "shardling", "prism_wisp"],
		"whisper": "Light leaks out of a cracked boulder, in colours that shouldn't be there.",
		"lore": "The whole hill is one hollow stone, lined with crystal. The shardlings grew in it, and they don't like guests."},
	{"id": "grotto_of_echoes", "name": "The Grotto of Echoes", "where": "beyond", "region": 6, "theme": "shimmer",
		"form": "grotto", "seal": "illusory", "tier": 4, "relic": "secret_echo_ring",
		"whisper": "Speak near the rock and your voice comes back from inside it.",
		"lore": "A false face of glass hides the grotto. Whatever you say inside, it says back to you for an hour."},
	{"id": "pipers_falls", "name": "Behind the Piper's Falls", "where": "beyond", "region": 7, "theme": "highlands",
		"form": "grotto", "seal": "falls", "tier": 3, "relic": "secret_pipers_brooch",
		"whisper": "Over the noise of the water you can almost hear pipes.",
		"lore": "A clan piper played the clans to war from here, behind the falls where no arrow could reach him. His brooch is still here."},
	{"id": "sentinels_hall", "name": "The Sentinel's Hall", "where": "beyond", "region": 7, "theme": "highlands",
		"form": "grotto", "seal": "open", "deep": true, "tier": 4, "relic": "secret_sentinel_core", "guards": ["crag_sentinel", "stonehorn_ram", "stonehorn_ram"],
		"whisper": "Huge footprints in the stone lead into a hall cut into the hill.",
		"lore": "The highland giants carved this hall and left a sentinel to keep it. The sentinel is still keeping it."},
	# --- The outpost --------------------------------------------------------
	{"id": "smugglers_shelf", "name": "The Smugglers' Shelf", "where": "outpost", "theme": "outpost",
		"form": "shelf", "tier": 1, "relic": "secret_smugglers_coin",
		"whisper": "Behind the boulder at the cliff's lip, worn steps lead down over the drop.",
		"lore": "Before the outpost had laws, it had smugglers. Their shelf is still here, and so is some of their stock."},
	{"id": "whispering_crack", "name": "The Whispering Crack", "where": "outpost", "theme": "outpost",
		"form": "crack", "tier": 1, "sigil": "warden_sigil_wall",
		"whisper": "A cold draught breathes out of a crack at the foot of the Wall.",
		"lore": "The Wardens left seven sigils in seven hidden places. Gather them, and the sealed vault beyond the Wall will open."},
	{"id": "moonwell_secret", "name": "The Moonwell's Secret", "where": "outpost", "theme": "outpost",
		"form": "moonstone", "tier": 1,
		"whisper": "A plain stone by the spring. At night, something is written on it.",
		"lore": "By moonlight the stone shows a chart. Old marks on it point to places beyond the Wall that nobody talks about."},
]

## Theme -> look. rock: mound surface, stone: worked stone, floor, glow
## (magic or fire, style rule 8), light colour, dressing kind.
const THEMES := {
	"vale": {"mound": "mound_vale", "rock": "cave_rock", "stone": "stone_warm", "floor": "floor_stone", "glow": "candle", "light": Color(1.0, 0.75, 0.45), "dress": "ivy"},
	"deepwood": {"mound": "mound_deep", "rock": "cave_moss", "stone": "stone_moss", "floor": "rubble", "glow": "mushroom_glow", "light": Color(0.5, 1.0, 0.75), "dress": "mushrooms"},
	"frost": {"mound": "snow_cap", "rock": "rock_frost", "stone": "stone_frost", "floor": "floor_frost", "glow": "frost_rune", "light": Color(0.55, 0.8, 1.0), "dress": "ice"},
	"badlands": {"mound": "sandstone_smooth", "rock": "sandstone_smooth", "stone": "stone_sand", "floor": "sand_floor", "glow": "fire", "light": Color(1.0, 0.7, 0.4), "dress": "sand"},
	"mire": {"mound": "mound_mire", "rock": "cave_mire", "stone": "stone_mire", "floor": "rubble", "glow": "bog_glow", "light": Color(0.6, 1.0, 0.45), "dress": "mire"},
	"ashen": {"mound": "cave_dark", "rock": "cave_dark", "stone": "stone_black", "floor": "floor_black", "glow": "ember_seam", "light": Color(1.0, 0.45, 0.15), "dress": "embers"},
	"shimmer": {"mound": "rock_lilac", "rock": "rock_lilac", "stone": "stone_lilac", "floor": "floor_lilac", "glow": "prism", "light": Color(0.75, 0.6, 1.0), "dress": "crystals"},
	"highlands": {"mound": "mound_high", "rock": "cave_rock", "stone": "stone_moss", "floor": "floor_stone", "glow": "rune", "light": Color(0.5, 0.8, 1.0), "dress": "heather"},
	"outpost": {"mound": "cave_cliff", "rock": "cave_cliff", "stone": "stone_warm", "floor": "floor_stone", "glow": "lantern", "light": Color(1.0, 0.72, 0.4), "dress": "ivy"},
	"vault": {"mound": "mound_vale", "rock": "cave_dark", "stone": "ancient_cut", "floor": "marble", "glow": "sigil_gold", "light": Color(1.0, 0.8, 0.45), "dress": "gold"},
}

## Region names for the Biome index (same order as BeyondWorldGen.Biome).
const REGION_THEMES := ["vale", "deepwood", "frost", "badlands", "mire", "ashen", "shimmer", "highlands"]

## One-off relics and the Warden Sigils, registered with PlayerData so the
## bag, shops and tooltips know them. Sigils are "quest" items: they stay in
## your bag when you die, and nobody buys them.
const ITEMS := {
	&"secret_hedge_crown": {"name": "Hedge King's Circlet", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"health": 22, "resist": 4}, "value": 180, "weight": 0.4,
		"description": "Thorn and wheat woven in bronze. Found in the Barrow of the Hedge King."},
	&"secret_hermit_lamp": {"name": "Hermit's Lamp-Stone", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"magic": 12, "speed": 3}, "value": 170, "weight": 0.3,
		"description": "A pebble that glows when you are afraid. It is glowing now."},
	&"secret_icefall_tear": {"name": "Tear of the Icefall", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"magic": 14, "resist": 10}, "value": 320, "weight": 0.2,
		"description": "A drop of meltwater that never thawed and never froze."},
	&"secret_thane_oathring": {"name": "Thane's Oathring", "kind": "relic", "slot": "ring", "rarity": "epic",
		"stats": {"health": 30, "armor": 6}, "value": 360, "weight": 0.1,
		"description": "Heavy as a promise. The inside is engraved: 'Until the Wall falls.'"},
	&"secret_vulture_charm": {"name": "Vulture-Feather Charm", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"stamina": 18, "damage": 4}, "value": 210, "weight": 0.1,
		"description": "Bound with sinew and bright stolen thread. Carrion birds leave you be."},
	&"secret_ash_mirror": {"name": "Mirror of Ash", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"magic": 18, "damage": 6}, "value": 380, "weight": 0.4,
		"description": "A palm-sized pane of black glass. Your reflection in it is always a moment late."},
	&"secret_glasswind_feather": {"name": "Glasswind Feather", "kind": "relic", "slot": "ring", "rarity": "epic",
		"stats": {"stamina": 22, "magic": 8}, "value": 340, "weight": 0.05,
		"description": "A feather of living crystal. It hums in a crosswind."},
	&"secret_delvers_horn": {"name": "Delver's Horn", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"armor": 8, "health": 15}, "value": 230, "weight": 0.6,
		"description": "A ram's horn carved with mine-marks. Blow it and the rock answers."},
	&"secret_first_warden_crown": {"name": "Crown of the First Warden", "kind": "relic", "slot": "amulet", "rarity": "legendary",
		"stats": {"health": 40, "magic": 20, "armor": 10, "resist": 12}, "value": 1500, "weight": 0.8,
		"description": "Worn by the first of those who raised the Wall. It is lighter than it looks, and warmer."},
	&"secret_millers_ring": {"name": "Miller's Tally Ring", "kind": "relic", "slot": "ring", "rarity": "rare",
		"stats": {"stamina": 12, "health": 12}, "value": 160, "weight": 0.05,
		"description": "Notched for every sack he skimmed. There are a lot of notches."},
	&"secret_foxglove_locket": {"name": "Foxglove Locket", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"damage": 6, "speed": 3}, "value": 240, "weight": 0.1,
		"description": "Pressed foxglove under glass. Pretty, and quite poisonous."},
	&"secret_silk_ring": {"name": "Ring of Weaver Silk", "kind": "relic", "slot": "ring", "rarity": "rare",
		"stats": {"speed": 4, "stamina": 14}, "value": 230, "weight": 0.02,
		"description": "Silk wound so tight it rings like metal when you tap it."},
	&"secret_rootheart_amulet": {"name": "Rootheart Amulet", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"health": 26, "resist": 5}, "value": 250, "weight": 0.3,
		"description": "A knot of living root around a green stone. It is slowly growing round your neck."},
	&"secret_rimeward_ring": {"name": "Rimeward Ring", "kind": "relic", "slot": "ring", "rarity": "rare",
		"stats": {"resist": 9, "armor": 4}, "value": 260, "weight": 0.1,
		"description": "Always cold. Your hands never are."},
	&"secret_wyrmscale_amulet": {"name": "Wyrmscale Amulet", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"armor": 10, "resist": 10, "health": 18}, "value": 420, "weight": 0.5,
		"description": "One scale from an ice wyrm, harder than steel and clear as river ice."},
	&"secret_scarab_ring": {"name": "Robber's Scarab", "kind": "relic", "slot": "ring", "rarity": "rare",
		"stats": {"damage": 5, "speed": 3}, "value": 250, "weight": 0.05,
		"description": "A gold beetle with ruby eyes. Its legs twitch when there's treasure nearby."},
	&"secret_basilisk_eye": {"name": "Basilisk's Eye", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"magic": 16, "damage": 7}, "value": 440, "weight": 0.3,
		"description": "Set in iron, facing away from you. Never turn it round."},
	&"secret_crypt_lantern": {"name": "Fen-Crypt Lantern Charm", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"magic": 12, "resist": 6}, "value": 240, "weight": 0.3,
		"description": "A tiny lantern with a flame that burns underwater."},
	&"secret_fenwalker_ring": {"name": "Fenwalker's Ring", "kind": "relic", "slot": "ring", "rarity": "rare",
		"stats": {"stamina": 16, "health": 10}, "value": 230, "weight": 0.05,
		"description": "Bog oak, black and smooth. Mud doesn't stick to whoever wears it."},
	&"secret_forgeheart_ring": {"name": "Forgeheart Ring", "kind": "relic", "slot": "ring", "rarity": "epic",
		"stats": {"damage": 9, "armor": 5}, "value": 430, "weight": 0.2,
		"description": "Hammered from the forge's last ember. It's warm, and stays warm."},
	&"secret_cinder_rosary": {"name": "Cinder Rosary", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"magic": 16, "resist": 8}, "value": 400, "weight": 0.3,
		"description": "Beads of black glass, worn smooth by a hundred years of prayer."},
	&"secret_geode_heart": {"name": "Heart of the Geode", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"magic": 20, "health": 14}, "value": 460, "weight": 0.6,
		"description": "A fist-sized crystal that beats, very slowly, like a heart."},
	&"secret_echo_ring": {"name": "Ring of Echoes", "kind": "relic", "slot": "ring", "rarity": "epic",
		"stats": {"speed": 5, "magic": 10}, "value": 380, "weight": 0.05,
		"description": "Glass, and hollow. Hold it to your ear and you hear whatever you said yesterday."},
	&"secret_pipers_brooch": {"name": "Piper's Brooch", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"stamina": 20, "damage": 4}, "value": 260, "weight": 0.2,
		"description": "A clan brooch of silver and garnet. Wearing it, you march a little faster."},
	&"secret_sentinel_core": {"name": "Sentinel's Core", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"armor": 12, "health": 30}, "value": 450, "weight": 1.0,
		"description": "The stone heart of a highland sentinel. Heavy, and very hard to knock down."},
	&"secret_smugglers_coin": {"name": "Smuggler's Lucky Coin", "kind": "relic", "slot": "ring", "rarity": "uncommon",
		"stats": {"stamina": 8}, "value": 60, "weight": 0.02,
		"description": "Two heads. It has never lost a bet."},
	&"warden_sigil_wall": {"name": "Warden Sigil of the Wall", "kind": "quest", "rarity": "epic", "value": 0, "weight": 0.2,
		"description": "One of seven. Found in the Whispering Crack. Opens the Wardens' Sealed Vault beyond the Wall."},
	&"warden_sigil_wood": {"name": "Warden Sigil of the Wood", "kind": "quest", "rarity": "epic", "value": 0, "weight": 0.2,
		"description": "One of seven. Found in the Lantern Hollow."},
	&"warden_sigil_sun": {"name": "Warden Sigil of the Sun", "kind": "quest", "rarity": "epic", "value": 0, "weight": 0.2,
		"description": "One of seven. Found at the Sundial of Kesh."},
	&"warden_sigil_bell": {"name": "Warden Sigil of the Bell", "kind": "quest", "rarity": "epic", "value": 0, "weight": 0.2,
		"description": "One of seven. Found in the Bellwater Chapel."},
	&"warden_sigil_ember": {"name": "Warden Sigil of the Ember", "kind": "quest", "rarity": "epic", "value": 0, "weight": 0.2,
		"description": "One of seven. Found at the Cinder Runes."},
	&"warden_sigil_prism": {"name": "Warden Sigil of the Prism", "kind": "quest", "rarity": "epic", "value": 0, "weight": 0.2,
		"description": "One of seven. Found in the Prism Choir."},
	&"warden_sigil_horn": {"name": "Warden Sigil of the Horn", "kind": "quest", "rarity": "epic", "value": 0, "weight": 0.2,
		"description": "One of seven. Found at the Cairn of Nine Horns."},
	&"old_wardens_chart": {"name": "Old Warden's Chart", "kind": "map", "rarity": "rare", "value": 40, "weight": 0.1,
		"description": "Copied from the Moonwell stone by moonlight. Marks three hidden places beyond the Wall (shown on your map)."},
}


static func get_place(id: String) -> Dictionary:
	for p in PLACES:
		if p.id == id:
			return p
	return {}


static func places_in(where: String) -> Array:
	return PLACES.filter(func(p): return p.where == where)


static func sigil_ids() -> Array:
	var out: Array = []
	for p in PLACES:
		if p.get("sigil", "") != "":
			out.append(StringName(p.sigil))
	return out


static func theme(name: String) -> Dictionary:
	return THEMES.get(name, THEMES.vale)

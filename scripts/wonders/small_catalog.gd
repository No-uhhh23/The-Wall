class_name SmallCatalog
extends RefCounted
## The small things along the trails (scripts/wonders/small/): several of each kind, put
## down wherever the road is still empty once the wonders have their places
## (WonderPlaces.sprinkle). Columns as in WonderCatalog. `most`: never more than this many.

const B := BeyondWorldGen.Biome
const GREEN := [B.VALE, B.DEEPWOOD, B.SHIMMER, B.HIGHLANDS, B.EVERFALL]
const SOFT := [B.VALE, B.DEEPWOOD, B.SHIMMER, B.HIGHLANDS, B.EVERFALL, B.BADLANDS, B.ASHEN, B.SHORE]

## No point of a trail is farther than this from something, where there is room for it.
const APART := 130.0
## Two of a kind are never nearer than this.
const SAME := 650.0

const ALL: Array = [
	{"script": "scarecrow", "regions": [B.VALE, B.HIGHLANDS, B.EVERFALL, B.BADLANDS, B.ASHEN, B.NIGHTFOLD, B.SALTMIRROR], "off": [11, 20], "room": 3.5, "rough": 1.8, "wake": 90.0, "most": 7, "models": ["scarecrow", "scare_head"]},
	{"script": "crows", "regions": [], "off": [10, 18], "room": 4.0, "rough": 1.5, "bare": 3.6, "wake": 100.0, "most": 7, "models": ["crow_sit", "crow_fly"]},
	{"script": "still_warm", "regions": [], "off": [9, 16], "room": 3.5, "rough": 1.0, "wake": 70.0, "bare": 1.8, "most": 7, "models": ["kettle", "seat_log"]},
	{"script": "own_grave", "regions": [], "off": [9, 14], "room": 3.0, "rough": 0.9, "bare": 1.9, "wake": 60.0, "most": 5, "models": ["grave", "spade"]},
	{"script": "dry_well", "regions": SOFT + [B.FROSTPEAKS, B.NIGHTFOLD], "off": [10, 18], "room": 3.0, "rough": 0.8, "wake": 60.0, "most": 6, "models": ["curb", "curb_shape"]},
	{"script": "chimes", "regions": [], "off": [13, 24], "room": 3.5, "rough": 1.8, "wake": 90.0, "most": 7, "models": ["chime_tree"]},
	{"script": "restack", "regions": [], "off": [8, 13], "room": 2.5, "rough": 1.2, "bare": 1.3, "wake": 60.0, "most": 7},
	{"script": "caged_bird", "regions": SOFT + [B.MIREFEN], "off": [9, 17], "room": 2.5, "rough": 1.4, "wake": 80.0, "most": 6, "models": ["cage", "crow_sit", "crook"]},
	{"script": "knocking_trunk", "regions": [], "off": [8, 14], "room": 3.0, "rough": 1.0, "wake": 80.0, "most": 6, "models": ["trunk", "trunk_shape", "trunk_lid"]},
	{"script": "kite", "regions": [B.VALE, B.HIGHLANDS, B.BADLANDS, B.SALTMIRROR, B.SHORE, B.FROSTPEAKS, B.EVERFALL], "off": [12, 22], "room": 3.0, "rough": 1.8, "wake": 170.0, "far": 260.0, "most": 5},
	{"script": "whisper_stones", "regions": [B.VALE, B.DEEPWOOD, B.HIGHLANDS, B.EVERFALL, B.NIGHTFOLD, B.ASHEN, B.FROSTPEAKS], "off": [12, 22], "room": 4.5, "rough": 1.6, "wake": 70.0, "most": 5},
	{"script": "sat_down", "regions": [], "off": [8, 14], "room": 3.0, "rough": 1.4, "wake": 60.0, "most": 8, "models": ["sitter", "sitter_pack"]},
	{"script": "seed_clocks", "regions": GREEN, "off": [12, 18], "room": 6.0, "rough": 3.0, "wake": 60.0, "most": 5},
	{"script": "watching_flowers", "regions": GREEN + [B.MIREFEN, B.NIGHTFOLD], "off": [11, 18], "room": 4.5, "rough": 2.0, "wake": 70.0, "most": 6},
	{"script": "leading_light", "regions": [], "off": [8, 14], "room": 2.0, "rough": 1.2, "wake": 90.0, "most": 7, "models": ["lantern", "crook"]},
	{"script": "music_box", "regions": SOFT + [B.MIREFEN, B.NIGHTFOLD, B.FROSTPEAKS], "off": [16, 28], "room": 2.5, "rough": 1.4, "wake": 80.0, "bare": 1.0, "most": 6, "models": ["music_box", "stump"]},
]


## "crows#2" -> the row for crows.
static func get_def(id: String) -> Dictionary:
	var kind := id.get_slice("#", 0)
	for d: Dictionary in ALL:
		if d.script == kind:
			return d
	return {}

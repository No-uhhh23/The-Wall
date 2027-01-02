extends RefCounted
## Bodies of the mounts that are built like monsters (sculpt, joints and wings
## from MobRig) but are nobody's enemy: the stable's griffin and drake. Written
## the way MobCatalog writes its own, because tools/sculpt reads both.
## The hidden mounts are real monsters and stay in MobCatalog.

const MOBS := {
	&"griffin": {
		"name": "Skyreaver Griffin", "plan": "quadruped", "biomes": [], "size": 1.55,
		"health": 1.0, "walk": 2.0, "run": 8.0, "weight": 0.0, "yields": true,
		"colors": {"skin": Color(0.62, 0.45, 0.25), "belly": Color(0.80, 0.70, 0.54),
			"detail": Color(0.16, 0.14, 0.13), "eye": Color(0.98, 0.62, 0.08)},
		"shape": {"body": Vector3(0.27, 0.31, 0.68), "leg_len": 0.66, "leg_r": 0.078,
			"neck": 0.48, "head": Vector3(0.125, 0.135, 0.165), "snout": 0.13, "tail": 1.15},
		"features": ["wings"],
	},
	&"drake": {
		"name": "Emberwing Drake", "plan": "quadruped", "biomes": [], "size": 1.6,
		"health": 1.0, "walk": 2.0, "run": 8.0, "weight": 0.0, "yields": true,
		"colors": {"skin": Color(0.40, 0.32, 0.20), "belly": Color(0.66, 0.50, 0.32), "sheen": Color(0.16, 0.06, 0.03, 0.8),
			"detail": Color(0.18, 0.15, 0.13), "eye": Color(1.0, 0.55, 0.10), "glow": Color(1.0, 0.45, 0.12)},
		"shape": {"body": Vector3(0.31, 0.34, 0.76), "leg_len": 0.60, "leg_r": 0.090,
			"neck": 0.50, "head": Vector3(0.150, 0.145, 0.20), "snout": 0.23, "tail": 1.70},
		"features": ["wings"],
	},
}


static func get_def(id: StringName) -> Dictionary:
	if not MOBS.has(id):
		return MobCatalog.get_def(id)
	var d: Dictionary = MOBS[id].duplicate(true)
	d["id"] = id
	d["attacks"] = []
	return d

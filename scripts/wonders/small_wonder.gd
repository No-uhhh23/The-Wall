class_name SmallWonder
extends Wonder
## One of the small things along the quiet stretches (scripts/wonders/small/): a minute's
## worth of something odd, sad, kind or wrong. The same kind turns up a few times in the
## land, never twice alike: `turn_of` tells one from the next (0, 1, 2 ...). No banner, no
## pin on the map. There is always something small to take (find()), back the next day.

const PINE := {"base": Color(0.40, 0.33, 0.245), "deep": Color(0.10, 0.075, 0.055), "high": Color(0.60, 0.53, 0.42), "spot": Color(0.23, 0.225, 0.14), "spots": 0.5, "grain": Vector3(13.0, 1.6, 13.0), "grain_amount": 0.8, "gloss": 0.14}
const POLE := {"base": Color(0.36, 0.30, 0.23), "deep": Color(0.09, 0.07, 0.05), "high": Color(0.56, 0.49, 0.39), "spot": Color(0.21, 0.21, 0.13), "spots": 0.5, "grain": Vector3(16.0, 2.0, 16.0), "grain_amount": 0.8, "gloss": 0.12, "baked": 0.0}
const IRON := {"base": Color(0.085, 0.080, 0.078), "deep": Color(0.018, 0.016, 0.016), "high": Color(0.22, 0.205, 0.19), "spot": Color(0.19, 0.095, 0.05), "spots": 0.45, "grain": Vector3.ONE * 26.0, "grain_amount": 0.5, "gloss": 0.42, "metal": 0.5}

## Bark of dead wood, for sculpts.
const BARK := {"base": Color(0.27, 0.225, 0.175), "deep": Color(0.055, 0.042, 0.033), "high": Color(0.47, 0.41, 0.33), "spot": Color(0.17, 0.18, 0.09), "spots": 0.55, "grain": Vector3(15.0, 2.0, 15.0), "grain_amount": 0.7, "gloss": 0.1}

var turn_of := 0


func ware(key: String, params: Dictionary) -> ShaderMaterial:
	return look("small_" + key, "wonder_ware", params)


## Something small to take, the same all day, gone once taken until the next.
func find(kind: String, at: Vector3, yaw := 0.0, hidden := false) -> void:
	if "--no-loot" in OS.get_cmdline_user_args():
		return
	set_meta("finds_made", true)
	var f := PlaceFind.new()
	f.kind = kind
	f.theme = LootTables.theme_of_region(biome)
	f.hidden = hidden
	f.name = "Find_" + kind
	f.position = at
	f.rotation.y = yaw
	add_child(f)


func today(key: String) -> bool:
	return int(memory().get(key, -1)) == WorldTime.day()


func done_today(key: String) -> void:
	memory()[key] = WorldTime.day()


## One of these, a different one at each of its places.
func mine(all: Array) -> Variant:
	return all[turn_of % all.size()]


## Where the ground is, a little above or below it.
func on(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, g(x, z) + up, z)


func far_enough(p: Vector3, x: float, z: float) -> float:
	return Vector2(p.x - x, p.z - z).length()

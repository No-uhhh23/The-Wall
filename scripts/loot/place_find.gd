class_name PlaceFind
extends LootBag
## Something small left lying in a place beyond the Wall: a purse, a jar with a
## few coins in it, boots with savings in the toe. Taken with E like any pack
## (it is a LootBag), but it is a real thing on the ground with only a glint on
## it, not a pillar of light. PlaceFinds sets them down. Like a chest it is
## there again the next game day (same list in the save as LootCache).

const Wares := preload("res://scripts/outpost/town/town_wares.gd")
const SIGHT := 55.0

## kind: [name, gold least, gold most, chance of an item, what it may be].
## Amounts sit well under a tier 1 chest (LootTables.GOLD).
const KINDS := {
	"purse": ["Lost purse", 5, 15, 0.1, {"gem": 1}],
	"jar": ["Savings jar", 4, 11, 0.35, {"herb": 3, "treasure": 1}],
	"pack": ["Traveller's pack", 1, 6, 1.0, {"elixir": 3, "material": 3, "map": 1}],
	"sack": ["Tied sack", 0, 3, 1.0, {"material": 3, "herb": 3}],
	"strongbox": ["Small strongbox", 7, 18, 0.5, {"treasure": 3, "gem": 2}],
	"book": ["Hollowed book", 0, 6, 1.0, {"map": 2, "treasure": 2, "gem": 1}],
	"bottles": ["Bottles in a basket", 0, 0, 1.0, {"elixir": 1}],
	"ore": ["Sorted ore", 0, 2, 1.0, {"ore": 1}],
	"boots": ["Old boots", 4, 10, 0.15, {"treasure": 1}],
	"skull": ["Watchful skull", 2, 6, 0.6, {"gem": 2, "curio": 0.4, "treasure": 1}],
	"bowl": ["Offering bowl", 3, 9, 0.5, {"herb": 3, "gem": 1}],
	"scrolls": ["Bundle of scrolls", 0, 0, 1.0, {"map": 3, "treasure": 1}],
	"stone": ["Loose stone", 6, 16, 0.4, {"gem": 2, "treasure": 2}],
	"quiver": ["Hunter's quiver", 0, 5, 1.0, {"material": 4, "elixir": 1}],
	"candlebox": ["Box of candle ends", 3, 10, 0.6, {"material": 2, "treasure": 1, "gem": 1}],
	"creel": ["Woven creel", 1, 7, 1.0, {"herb": 3, "material": 2, "elixir": 1}],
	"conch": ["Great shell", 3, 9, 0.6, {"gem": 3, "treasure": 1}],
	"bedroll": ["Rolled blanket", 2, 9, 0.6, {"elixir": 2, "treasure": 1}],
}
## One in this many holds something better than it has any right to.
const LUCKY := 0.035

@export var kind := "purse"
@export var theme := "vale"
## Its glint shows only from close by.
@export var hidden := false

static var _models := {}


func _ready() -> void:
	var day: int = LootCache._today()
	var seen = SaveGame.extra.get("loot_caches")
	if seen is Dictionary and int(seen.get(save_key(), -1)) == day:
		queue_free()
		return
	title = KINDS[kind][0]
	style = "find"
	set_process(false)
	add_to_group("loot_bags")
	add_to_group("place_finds")
	roll(hash([save_key(), day]))
	var mi := MeshInstance3D.new()
	mi.mesh = model(kind, absi(hash(save_key())) % 2)
	mi.visibility_range_end = SIGHT
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	tint = _tint_for_contents()
	_core_size = 0.4
	_core = _fx(_shared().quad, _shared().core_mat, Vector3(0, 0.3, 0), 6.0 if hidden else 20.0)
	_core.scale = Vector3.ONE * _core_size
	for g in _geoms:
		g.set_instance_shader_parameter("tint", tint)
	_apply_fade(1.0)
	_fade = 1.0


## What is in it: the same all day, something else the next.
func roll(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k: Array = KINDS[kind]
	items = []
	gold = rng.randi_range(k[1], k[2])
	var region: int = LootTables.THEMES.get(theme, 0)
	if rng.randf() < LUCKY:
		_put(LootTables.pick(region, ["trinket", "gem", "curio"][rng.randi() % 3], 3, rng), 1)
	elif rng.randf() < float(k[3]):
		var cat := LootTables._weighted_key(k[4], rng)
		_put(LootTables.pick(region, cat, 1, rng), rng.randi_range(1, 2) if cat in ["herb", "material", "ore"] else 1)
	if items.is_empty() and gold == 0:
		gold = 3


func _put(id: StringName, count: int) -> void:
	if id == &"":
		return
	var it := PlayerData.item(id)
	items.append({"id": id, "count": count, "name": it.name, "value": int(it.value)})


func save_key() -> String:
	return "find|%d|%d|%d" % [int(round(global_position.x * 2.0)), int(round(global_position.y)), int(round(global_position.z * 2.0))]


func take(taker: Node3D) -> bool:
	var key := save_key()
	if not super(taker):
		return false
	if not SaveGame.extra.get("loot_caches") is Dictionary:
		SaveGame.extra["loot_caches"] = {}
	SaveGame.extra["loot_caches"][key] = LootCache._today()
	return true


## The thing itself, foot at the origin. Two of each, built once and shared.
static func model(what: String, variant: int) -> Mesh:
	var key := "%s%d" % [what, variant]
	if _models.has(key):
		return _models[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var tm := TownMesh.new()
	var o := Vector3.ZERO
	match what:
		"purse":
			Wares._zoom(tm, o)
			Wares.coin_pouch(tm, o, "leather" if variant == 0 else "leather_dark")
			tm.pop()
			_spill(tm, rng, 0.16, 5)
		"jar":
			Wares.jar(tm, o, "clay", 1.5, variant == 0)
			_spill(tm, rng, 0.17, 4)
		"pack":
			Wares.backpack(tm, o, 15.0, rng)
		"sack":
			Wares.sack(tm, o, 20.0, "sackcloth", 0.7)
		"strongbox":
			Wares.strongbox(tm, o, 10.0, 0.9)
		"book":
			Wares.book_stack(tm, o, rng, 3 + variant)
			_spill(tm, rng, 0.2, 3)
		"bottles":
			Wares.basket(tm, o, "", rng, 0.9)
			for k in 3:
				var a := k * TAU / 3.0
				Wares.flask(tm, Vector3(cos(a) * 0.08, 0.06, sin(a) * 0.08), ["potion_red", "potion_green", "potion_blue"][(k + variant) % 3], 1.0)
		"ore":
			for k in 4:
				var a := k * 1.7
				Wares.rough_ore(tm, Vector3(cos(a) * 0.13, 0.0, sin(a) * 0.12), rng, ["gem_violet", "gem_blue"][variant])
		"boots":
			Wares.boots(tm, o, 25.0)
			_spill(tm, rng, 0.2, 3)
		"skull":
			Wares.skull(tm, Vector3(0, 0.0, 0), 20.0, 1.0)
			Wares.candle(tm, Vector3(0.2, 0, 0.05), 0.09, false)
			Wares.gems(tm, Vector3(0.02, 0.0, 0.2), rng, 2)
		"bowl":
			tm.lathe(o, [Vector2(0, 0), Vector2(0.08, 0), Vector2(0.17, 0.07), Vector2(0.19, 0.12), Vector2(0.175, 0.12), Vector2(0.14, 0.07), Vector2(0, 0.055)], 16, "clay" if variant == 0 else "brass")
			for k in 6:
				tm.cyl(Vector3(rng.randfn(0, 0.05), 0.065 + k * 0.004, rng.randfn(0, 0.05)), 0.024, 0.006, "gold", 8)
		"scrolls":
			for k in 4:
				Wares.scroll(tm, Vector3((k % 3 - 1) * 0.07, 0.035 + (0.06 if k == 3 else 0.0), 0), 90.0 + rng.randfn(0, 6.0), 0.36, Vector3.ZERO, ["cloth_red", "cloth_blue"][variant])
		"stone":     # lifted off a hollow someone scraped out
			TownMesh.Stones.block(tm, Vector3(0.1, 0.1, -0.12), Vector3(0.42, 0.13, 0.34), "stone_cut", Vector3(26, 20, 8), 3, 0.09)
			tm.blob(Vector3(0, 0.005, 0.1), Vector3(0.24, 0.02, 0.2), "bark", 12, 4)
			Wares.coin_pouch(tm, Vector3(-0.03, 0.015, 0.12))
			_spill(tm, rng, 0.12, 4)
		"quiver":
			tm.push(Transform3D(Basis(Vector3.RIGHT, -1.45), Vector3(0, 0.1, 0.25)))
			Wares.quiver(tm, Vector3.ZERO, 0.0, rng)
			tm.pop()
		"bedroll":
			Wares.cloth_roll(tm, Vector3(0, 0.0, 0), 12.0, ["cloth_green", "cloth_blue"][variant], 0.75)
			_spill(tm, rng, 0.24, 3)
		"candlebox":     # a wick-cutter's box, coins under the stubs
			tm.box(Vector3(0, 0.012, 0), Vector3(0.40, 0.024, 0.26), "wood_dark")
			for k: Array in [[Vector3(0, 0.075, 0.12), Vector3(0.40, 0.13, 0.02)], [Vector3(0, 0.075, -0.12), Vector3(0.40, 0.13, 0.02)], [Vector3(0.19, 0.07, 0), Vector3(0.02, 0.12, 0.22)], [Vector3(-0.19, 0.07, 0), Vector3(0.02, 0.12, 0.22)]]:
				tm.box(k[0], k[1], "wood_dark")
			for k in 9:
				Wares.candle(tm, Vector3((k % 5 - 2) * 0.07, 0.02, -0.05 if k < 5 else 0.05) + Vector3(rng.randfn(0, 0.008), 0, rng.randfn(0, 0.01)), rng.randf_range(0.10, 0.24), k == 2 + variant)
			_spill(tm, rng, 0.24, 3 + variant)
		"creel":         # an eel basket with its lid beside it
			Wares.basket(tm, o, "", rng, 1.15)
			Wares.jar(tm, Vector3(0.03, 0.04, 0), "glass_green" if variant == 0 else "clay", 1.0, false)
			tm.blob(Vector3(0.30, 0.012, 0.10), Vector3(0.14, 0.022, 0.14), "straw", 14, 4)
			_spill(tm, rng, 0.24, 3)
		"conch":         # as long as a forearm, its mouth full of what the tide left
			tm.push(Transform3D(Basis.from_euler(Vector3(0, 0.5 + variant, 1.35)), Vector3(0.12, 0.13, 0)))
			var pr := [Vector2(0, -0.17), Vector2(0.045, -0.12), Vector2(0.10, -0.03), Vector2(0.135, 0.06), Vector2(0.12, 0.095), Vector2(0.10, 0.10), Vector2(0.105, 0.135), Vector2(0.075, 0.155), Vector2(0.07, 0.19), Vector2(0.045, 0.205), Vector2(0.04, 0.24), Vector2(0.015, 0.27), Vector2(0, 0.30)]
			tm.lathe(Vector3.ZERO, pr, 18, "bone")
			for k in 9:
				var a := k * TAU / 9.0
				tm.blob(Vector3(cos(a) * 0.13, 0.07, sin(a) * 0.13), Vector3(0.024, 0.02, 0.024), "bone", 7, 4)
			tm.pop()
			Wares.gems(tm, Vector3(-0.10, 0.0, 0.12), rng, 2 + variant)
			_spill(tm, rng, 0.2, 4)
	var holder := Node3D.new()
	var mi := tm.commit(holder, "Find", false)
	var out: Mesh = mi.mesh if mi else null
	holder.free()
	_models[key] = out
	return out


static func _spill(tm: TownMesh, rng: RandomNumberGenerator, r: float, n: int) -> void:
	for k in n:
		var a := rng.randf() * TAU
		tm.push(Transform3D(Basis.from_euler(Vector3(rng.randfn(0, 0.12), 0, rng.randfn(0, 0.12))), Vector3(cos(a), 0.0, sin(a)) * r * rng.randf_range(0.8, 1.5) + Vector3(0, 0.004, 0)))
		tm.cyl(Vector3.ZERO, 0.021, 0.006, "gold", 8)
		tm.pop()

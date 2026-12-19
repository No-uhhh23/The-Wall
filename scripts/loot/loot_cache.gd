class_name LootCache
extends Node3D
## A container of loot in the world: a satchel, a chest, an ornate chest, a
## reliquary or a vault coffer (tiers 1-5). Walk up to it and the lid opens,
## a soft light spills out and a LootBag with its contents appears (press E
## to take it, like any pack). Contents come from LootTables.roll_cache.
##
## Placing caches:
##   LootCache.spawn(parent, world_pos, "frost", 3)
##   or put any Node3D in group "loot_spots" with metas loot_theme / loot_tier
##   (optional loot_yaw, loot_hidden_model) before LootCache.populate(scene) runs.
## A chest refills once per game day (WorldTime.day()); which chests were
## emptied today is saved in SaveGame.extra["loot_caches"] (key -> day).
## LootCache.attach(beyond) (one line in beyond.gd) fills castle halls,
## landmark sites and any "loot_spots" in the land beyond.

const OPEN_RANGE := 2.4
const TIER_NAMES := {1: "Lost satchel", 2: "Old chest", 3: "Ornate chest", 4: "Reliquary", 5: "Vault coffer"}

@export var theme := "vale"
@export_range(1, 5) var tier := 2
## Don't build a model (the place already has its own chest, like castle halls).
@export var hidden_model := false

var opened := false
var _lid: Node3D
var _glow: OmniLight3D
var _t := 0.0


static func spawn(parent: Node, pos: Vector3, cache_theme: String, cache_tier: int, yaw := 0.0, no_model := false) -> LootCache:
	var c := LootCache.new()
	c.theme = cache_theme
	c.tier = clampi(cache_tier, 1, 5)
	c.hidden_model = no_model
	c.name = "LootCache"
	parent.add_child(c)
	c.global_position = pos
	c.rotation.y = yaw
	return c


## Adds caches to the land beyond: castle reliquaries, landmark-site chests and
## every node in group "loot_spots". Call once the landmarks are built.
static func attach(beyond: Node) -> void:
	if beyond == null or "--no-loot" in OS.get_cmdline_user_args():
		return
	LootCatalog.watch_collections()
	var gen = beyond.get("gen")
	for root in beyond.get_tree().get_nodes_in_group("beyond_landmarks"):
		if not (root is Node3D) or not root.is_inside_tree():
			continue
		var p: Vector3 = (root as Node3D).global_position
		var region := int(gen.biome_at(p.x, p.z)) if gen else 0
		var th := LootTables.theme_of_region(region)
		if root.has_meta("chest_spot"):
			# Castle hall: the castle already built a reliquary chest there.
			spawn(beyond, root.get_meta("chest_spot"), th, 4, (root as Node3D).rotation.y, true)
		elif root.has_meta("boss_spot") and root.has_meta("site_kind"):
			var bs: Vector3 = root.get_meta("boss_spot")
			var off := (root as Node3D).global_transform.basis * Vector3(3.5, 0, -4.0)
			var at := bs + off
			if gen:
				at.y = float(gen.height_at(at.x, at.z)) if absf(at.y - float(gen.height_at(at.x, at.z))) < 3.0 else at.y
			spawn(beyond, at, th, 3, (root as Node3D).rotation.y + PI)
	populate(beyond)


static func populate(scene: Node) -> void:
	for spot in scene.get_tree().get_nodes_in_group("loot_spots"):
		if not (spot is Node3D) or spot.has_meta("loot_cache_made"):
			continue
		spot.set_meta("loot_cache_made", true)
		var p := (spot as Node3D).global_position
		var th: String = str(spot.get_meta("loot_theme", ""))
		if th == "":
			th = LootTables.theme_of_region(LootTables.region_at(spot))
		spawn(spot.get_parent() if spot.get_parent() else scene, p, th, int(spot.get_meta("loot_tier", 2)),
				float(spot.get_meta("loot_yaw", (spot as Node3D).global_rotation.y)), bool(spot.get_meta("loot_hidden_model", false)))


func _ready() -> void:
	add_to_group("loot_caches")
	if not hidden_model:
		_build()
		_settle.call_deferred()
	_restore_opened.call_deferred()
	_glow = OmniLight3D.new()
	_glow.position = Vector3(0, 0.9, 0)
	_glow.light_color = Color(1.0, 0.82, 0.5) if tier < 4 else Color(0.5, 1.0, 0.9)
	_glow.light_energy = 0.0
	_glow.omni_range = 4.0
	add_child(_glow)


## Where this chest's "emptied on day N" is kept (stable across crossings).
func save_key() -> String:
	var p := global_position
	return "%s|%d|%d|%d" % [theme, tier, int(round(p.x)), int(round(p.z))]


static func _today() -> int:
	return WorldTime.day()


func _restore_opened() -> void:
	var seen = SaveGame.extra.get("loot_caches")
	if seen is Dictionary and int(seen.get(save_key(), -1)) == _today():
		opened = true
		if _lid:
			_lid.rotation.x = -1.9 if tier > 1 else -0.6


func _mark_opened() -> void:
	if not SaveGame.extra.get("loot_caches") is Dictionary:
		SaveGame.extra["loot_caches"] = {}
	var seen: Dictionary = SaveGame.extra["loot_caches"]
	var today := _today()
	for k in seen.keys():
		if int(seen[k]) < today:
			seen.erase(k)   # older days don't matter any more
	seen[save_key()] = today


## Sits the chest on whatever floor is under it (terrain, a temple step, a castle floor).
func _settle() -> void:
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 2.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -10, 0))
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		global_position.y = (hit.position as Vector3).y


func _process(delta: float) -> void:
	_t += delta
	if opened:
		return
	if fmod(_t, 0.25) > delta:
		return
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and (p as Node3D).global_position.distance_to(global_position) < OPEN_RANGE and Combat.is_local_player(p):
			open()
			return


## Opens the lid and drops the contents as a LootBag. Returns the bag.
func open() -> LootBag:
	if opened:
		return null
	opened = true
	_mark_opened()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var entries := LootTables.roll_cache(theme, tier, rng)
	var items: Array = []
	for e in entries:
		var it := PlayerData.item(StringName(str(e.id)))
		items.append({"id": StringName(str(e.id)), "count": int(e.count), "name": it.name, "value": int(it.value)})
	var bag := LootBag.new()
	bag.items = items
	bag.gold = LootTables.cache_gold(tier, rng)
	bag.owner_name = ""
	get_parent().add_child(bag)
	bag.global_position = global_position + global_transform.basis * Vector3(0, 0, 0.9)
	bag._label.text = TIER_NAMES.get(tier, "Chest")
	Combat.events.loot_dropped.emit(bag)
	var best := ""
	var best_rank := -1
	for it in items:
		var r := LootTables.RARITIES.find(PlayerData.item(it.id).rarity)
		if r > best_rank:
			best_rank = r
			best = it.name
	if best_rank >= 2:
		Combat.events.notice.emit("%s: %s inside." % [TIER_NAMES.get(tier, "Chest"), best])
	var tw := create_tween().set_parallel()
	if _lid:
		tw.tween_property(_lid, "rotation:x", -1.9 if tier > 1 else -0.6, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_glow, "light_energy", 2.2 if tier >= 3 else 1.2, 0.5)
	tw.chain().tween_property(_glow, "light_energy", 0.5, 2.5)
	return bag


# --- models -----------------------------------------------------------------------

func _m(c: Color, finish := "matte") -> Material:
	return LootModels.mat(c, finish)


func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build() -> void:
	var wood := _m(Color("#6a4a2e"))
	var dark := _m(Color("#3a2a1c"))
	var iron := _m(Color("#4a4a52"), "metal")
	var gold := _m(Color("#c8a050"), "metal")
	var glow := _m(Color("#7affd8"), "glow")
	match tier:
		1:
			# A dropped satchel, flap open.
			var s := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.32
			sm.height = 0.5
			s.mesh = sm
			s.scale = Vector3(1.2, 0.8, 0.8)
			s.position.y = 0.2
			s.material_override = _m(Color("#7a5a3a"))
			add_child(s)
			_lid = Node3D.new()
			_lid.position = Vector3(0, 0.36, -0.15)
			add_child(_lid)
			_box(_lid, Vector3(0.6, 0.04, 0.4), Vector3(0, 0, 0.2), _m(Color("#6a4a2e")))
			_box(self, Vector3(0.05, 0.5, 0.05), Vector3(0.3, 0.3, 0), dark).rotation.z = 0.8
		_:
			var w: float = [0.0, 0.0, 1.0, 1.2, 1.1, 1.4][tier]
			var d: float = w * 0.62
			var h: float = 0.55 + 0.05 * tier
			var body_m: Material = wood if tier <= 3 else (_m(Color("#3a3448"), "gloss") if tier == 4 else _m(Color("#5a6878"), "metal"))
			var band_m: Material = iron if tier == 2 else gold
			_box(self, Vector3(w, h, d), Vector3(0, h * 0.5, 0), body_m)
			for sx in [-0.38, 0.38]:
				_box(self, Vector3(0.07, h + 0.01, d + 0.02), Vector3(sx * w, h * 0.5, 0), band_m)
			_box(self, Vector3(w + 0.02, 0.06, d + 0.02), Vector3(0, 0.04, 0), band_m)
			_lid = Node3D.new()
			_lid.position = Vector3(0, h, -d * 0.5)
			add_child(_lid)
			var lid := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = d * 0.5
			cm.bottom_radius = d * 0.5
			cm.height = w
			cm.radial_segments = 16
			lid.mesh = cm
			lid.rotation.z = PI / 2
			lid.scale = Vector3(1, 1, 1)
			lid.position = Vector3(0, 0, d * 0.5)
			lid.material_override = body_m
			_lid.add_child(lid)
			for sx in [-0.38, 0.38]:
				var band := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = d * 0.5
				tm.outer_radius = d * 0.5 + 0.04
				band.mesh = tm
				band.rotation.z = PI / 2
				band.position = Vector3(sx * w, 0, d * 0.5)
				band.material_override = band_m
				_lid.add_child(band)
			_box(self, Vector3(0.14, 0.18, 0.05), Vector3(0, h - 0.06, d * 0.5 + 0.02), band_m)
			if tier >= 4:
				# Runes and a crystal keystone: relic containers hum faintly.
				_box(self, Vector3(w * 0.5, 0.03, 0.02), Vector3(0, h * 0.45, d * 0.5 + 0.01), glow)
				var gem := MeshInstance3D.new()
				var gm := SphereMesh.new()
				gm.radius = 0.07
				gm.height = 0.14
				gem.mesh = gm
				gem.position = Vector3(0, d * 0.5 + 0.02, d * 0.5)
				gem.material_override = glow
				_lid.add_child(gem)
	ArtStyle.toonify_tree(self)

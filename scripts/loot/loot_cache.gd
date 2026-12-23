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
## Which ChestModels kind to build; "" picks one for the tier and theme
## (the same spot always gets the same chest).
@export var kind := ""

## How far above its spot to look for the floor: low where there is a roof or a
## loft overhead.
var settle_from := 2.5
## Its save key, for a chest that rides on something that moves (its place would not do).
var saved_as := ""

var opened := false
var _lid: Node3D
var _glow: OmniLight3D
var _t := 0.0
var _open_rot := -1.9
var _made := false     # the model is there (made at once behind a loading screen, else at the end of the frame)
var _slide := Vector3.ZERO
var _lid_rest := Vector3.ZERO


static func spawn(parent: Node, pos: Vector3, cache_theme: String, cache_tier: int, yaw := 0.0, no_model := false, chest_kind := "") -> LootCache:
	var c := LootCache.new()
	c.kind = chest_kind
	c.theme = cache_theme
	c.tier = clampi(cache_tier, 1, 5)
	c.hidden_model = no_model
	c.name = "LootCache"
	parent.add_child(c)
	c.global_position = pos
	c.rotation.y = yaw
	if Pace.screen and not no_model:
		c._build()      # now, so the builder's share of the frame counts it
	return c


## Adds caches to the land beyond: castle reliquaries, landmark-site chests and
## every node in group "loot_spots". Call once the landmarks are built.
static func attach(beyond: Node) -> void:
	if beyond == null or "--no-loot" in OS.get_cmdline_user_args():
		return
	LootCatalog.watch_collections()
	var gen = beyond.get("gen")
	for root in beyond.get_tree().get_nodes_in_group("beyond_landmarks"):
		if not is_instance_valid(root) or not (root is Node3D) or not root.is_inside_tree():
			continue
		var p: Vector3 = (root as Node3D).global_position
		var region := int(gen.biome_at(p.x, p.z)) if gen else 0
		var th := LootTables.theme_of_region(region)
		if root.has_meta("chest_spot"):
			# Castle hall: a reliquary or royal coffer before the throne, facing the door.
			var cs: Vector3 = root.get_meta("chest_spot")
			spawn(beyond, cs, th, 4, (root as Node3D).rotation.y + PI, false, "reliquary" if ChestModels.seed_at(cs) % 3 != 0 else "royal")
			if not await _one_at_a_time(beyond):
				return
		elif root.has_meta("boss_spot") and root.has_meta("site_kind"):
			var bs: Vector3 = root.get_meta("boss_spot")
			var off := (root as Node3D).global_transform.basis * Vector3(3.5, 0, -4.0)
			var at := bs + off
			if gen:
				at.y = float(gen.height_at(at.x, at.z)) if absf(at.y - float(gen.height_at(at.x, at.z))) < 3.0 else at.y
			spawn(beyond, at, th, 3, (root as Node3D).rotation.y + PI)
			if not await _one_at_a_time(beyond):
				return
	await populate(beyond)


## A chest makes its model at the end of the frame it arrives in (about 13 ms
## on a slow machine), so they come one a frame: thirty in one frame held
## the loading screen still for a third of a second. False once the scene is gone.
static func _one_at_a_time(scene: Node) -> bool:
	if Pace.screen:
		await Pace.rest("chest: one chest")   # spawn() made the model already
	elif Pace.active:
		await Pace.next("chest: one chest")
	else:
		await (Engine.get_main_loop() as SceneTree).process_frame
	return is_instance_valid(scene) and scene.is_inside_tree()


const Pace := preload("res://scripts/ui/loading/load_pace.gd")


static func populate(scene: Node) -> void:
	for spot in scene.get_tree().get_nodes_in_group("loot_spots"):
		if not is_instance_valid(spot) or not (spot is Node3D) or not spot.is_inside_tree() or spot.has_meta("loot_cache_made"):
			continue
		spot.set_meta("loot_cache_made", true)
		var p := (spot as Node3D).global_position
		var th: String = str(spot.get_meta("loot_theme", ""))
		if th == "":
			th = LootTables.theme_of_region(LootTables.region_at(spot))
		spawn(spot.get_parent() if spot.get_parent() else scene, p, th, int(spot.get_meta("loot_tier", 2)),
				float(spot.get_meta("loot_yaw", (spot as Node3D).global_rotation.y)), bool(spot.get_meta("loot_hidden_model", false)),
				str(spot.get_meta("loot_kind", "")))
		if not await _one_at_a_time(scene):
			return


func _ready() -> void:
	add_to_group("loot_caches")
	if not hidden_model:
		_build.call_deferred()
		_settle.call_deferred()
	_restore_opened.call_deferred()
	_glow = OmniLight3D.new()
	_glow.position = Vector3(0, 0.9, 0)
	_glow.light_color = Color(1.0, 0.82, 0.5) if tier < 4 else Color(0.5, 1.0, 0.9)
	_glow.light_energy = 0.0
	_glow.omni_range = 4.0
	_glow.visible = false   # dark until opened: an unlit light still costs the renderer (150 chests)
	add_child(_glow)
	# Looking for a player 4 times a second on a timer, not a script call every frame.
	set_process(false)
	_watch.call_deferred()


func _watch() -> void:
	if not is_inside_tree():   # called a moment late: the land beyond was already left
		return
	await get_tree().create_timer(randf() * 0.25, false).timeout   # spread the chests over the quarter second
	while is_inside_tree() and not opened:
		_check()
		await get_tree().create_timer(0.25, false).timeout


## Where this chest's "emptied on day N" is kept (stable across crossings).
func save_key() -> String:
	if saved_as != "":
		return saved_as
	var p := global_position
	return "%s|%d|%d|%d" % [theme, tier, int(round(p.x)), int(round(p.z))]


static func _today() -> int:
	return WorldTime.day()


func _restore_opened() -> void:
	if not is_inside_tree():   # called a moment late: the land beyond was already left
		return
	var seen = SaveGame.extra.get("loot_caches")
	if seen is Dictionary and int(seen.get(save_key(), -1)) == _today():
		opened = true
		if _lid:
			_lid.rotation.x = _open_rot
			_lid.position = _lid_rest + _slide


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
	if not is_inside_tree():   # called a moment late: the land beyond was already left
		return
	await get_tree().physics_frame
	if not is_inside_tree():   # the beyond scene was left before the first physics step
		return
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, settle_from, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -10, 0))
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var y: float = (hit.position as Vector3).y
	if y > global_position.y + 0.5 and _hang(space, y) != Vector3.ZERO:      # that was the top of something, and too narrow: stay under it
		q.from = global_position + Vector3(0, 0.6, 0)
		hit = space.intersect_ray(q)
		if not hit.is_empty():
			y = (hit.position as Vector3).y
	var back := _hang(space, y)      # half over an edge: draw it in
	if back != Vector3.ZERO:
		q.from = Vector3(global_position.x + back.x, y + 0.4, global_position.z + back.z)
		q.to = q.from + Vector3(0, -0.8, 0)
		hit = space.intersect_ray(q)
		if not hit.is_empty():
			y = (hit.position as Vector3).y
			global_position += back
	global_position.y = y


## Which way, and how far, the chest must move so that no corner hangs in the air.
func _hang(space: PhysicsDirectSpaceState3D, y: float) -> Vector3:
	var on := Vector3.ZERO
	var off := 0
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var d := global_basis.orthonormalized() * Vector3(s.x * 0.5, 0, s.y * 0.33)
		var c := Vector3(global_position.x + d.x, y, global_position.z + d.z)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.4, 0), c - Vector3(0, 0.45, 0))).is_empty():
			off += 1
			on -= d
	return on.limit_length(0.6) if off in [1, 2, 3] else Vector3.ZERO


func _check() -> void:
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
	bag.title = title()
	Combat.events.loot_dropped.emit(bag)
	var best := ""
	var best_rank := -1
	for it in items:
		var r := LootTables.RARITIES.find(PlayerData.item(it.id).rarity)
		if r > best_rank:
			best_rank = r
			best = it.name
	if best_rank >= 2:
		Combat.events.notice.emit("%s: %s inside." % [title(), best])
	var tw := create_tween().set_parallel()
	if _lid:
		if _slide != Vector3.ZERO:
			# a stone slab grinds aside and tips
			tw.tween_property(_lid, "position", _lid_rest + _slide, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(_lid, "rotation:x", _open_rot, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		else:
			tw.tween_property(_lid, "rotation:x", _open_rot, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_glow.visible = true
	tw.tween_property(_glow, "light_energy", 2.2 if tier >= 3 else 1.2, 0.5)
	tw.chain().tween_property(_glow, "light_energy", 0.5, 2.5)
	return bag


## What the chest is called on its loot bag and in notices.
func title() -> String:
	if kind != "":
		return ChestModels.kind_name(kind)
	return TIER_NAMES.get(tier, "Chest")


# --- model ------------------------------------------------------------------------

## Builds the chest (ChestModels: plain trunks to dragon hoards, picked by
## tier, theme and spot). Deferred so global_position is already set.
func _build() -> void:
	if not is_inside_tree() or _made:
		return
	_made = true
	var seed_value := ChestModels.seed_at(global_position)
	if kind == "":
		kind = ChestModels.pick(tier, theme, seed_value)
	var info := await ChestModels.make_beside(self, kind, seed_value)
	if info.is_empty():
		return
	_lid = info.pivot
	_lid_rest = _lid.position
	_open_rot = float(info.open)
	_slide = info.slide
	if opened:          # emptied earlier today, or opened while the chest was still being made
		_lid.rotation.x = _open_rot
		_lid.position = _lid_rest + _slide
	BeyondReach.fit(self, BeyondReach.PLACE)
	if _glow:
		_glow.light_color = info.light

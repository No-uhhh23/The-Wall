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
## Its place was made round it and knows the way out: never turn it (_face_out).
var keep_facing := false
## Its save key, for a chest that rides on something that moves (its place would not do).
var saved_as := ""

## It may turn out to have teeth (mimic_body.gd). Never the reward of a puzzle or a
## hidden place, never near the first gate.
var may_bite := false
const BITES := 13                  # one in so many, others tomorrow
const WAKES := 2.9                 # metres
const TELL := 4.0                  # s: how often it can't quite keep its lid still
const Mimic := preload("res://scripts/mobs/mimic_body.gd")
var teeth: RefCounted              # it has: what will grow out of it
var _tell_t := 1.5
var _measures := {}

var opened := false
var _lid: Node3D
var _glow: OmniLight3D
var _t := 0.0
var _open_rot := -1.9
var _made := false     # the model is there (made at once behind a loading screen, else at the end of the frame)
var _slide := Vector3.ZERO
var _lid_rest := Vector3.ZERO


## `yaw` is the way its front looks in the world (0 = +Z), however the parent is turned.
static func spawn(parent: Node, pos: Vector3, cache_theme: String, cache_tier: int, yaw := 0.0, no_model := false, chest_kind := "") -> LootCache:
	var c := LootCache.new()
	c.kind = chest_kind
	c.theme = cache_theme
	c.tier = clampi(cache_tier, 1, 5)
	c.hidden_model = no_model
	c.name = "LootCache"
	parent.add_child(c)
	c.global_position = pos
	c.global_rotation.y = yaw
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
			spawn(beyond, at, th, 3, (root as Node3D).rotation.y + PI).may_bite = true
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
				str(spot.get_meta("loot_kind", ""))).may_bite = true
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
		if may_bite and not _measures.is_empty():
			await _teethe()
			if not is_inside_tree():
				return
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
	if not keep_facing:
		_face_out(space)


## Turns the chest when its front looks into a wall, a trunk, a rock or over an
## edge: to where one can stand before it, with whatever shelters it at its back.
## It stays as it was put when there is room enough before it.
func _face_out(space: PhysicsDirectSpaceState3D) -> void:
	var skip: Array[RID] = []
	for b in find_children("*", "CollisionObject3D", true, false):
		skip.append((b as CollisionObject3D).get_rid())
	var room := []
	for k in 16:
		room.append(_room_before(space, global_rotation.y + TAU * k / 16.0, skip))
	var front := func(k: int) -> float:      # what it opens to, a little to each side too
		return minf(room[k], minf(room[(k + 1) % 16], room[(k + 15) % 16]) + 0.4)
	if front.call(0) >= 1.1:
		return
	var best := 0
	var best_score := -INF
	for k in 16:
		# what it opens to, what is behind it, and how it was put
		var score: float = front.call(k) + (FREE - float(room[(k + 8) % 16])) * 0.35 + 0.5 * cos(TAU * k / 16.0)
		if score > best_score:
			best_score = score
			best = k
	if best != 0:
		turned = wrapf(TAU * best / 16.0, -PI, PI)
		global_rotation.y += turned


## How far that was, for the test.
var turned := 0.0
const FREE := 3.0      # metres before a chest that count


## How many metres lie free before the chest in one direction, up to FREE, with
## ground to stand on.
func _room_before(space: PhysicsDirectSpaceState3D, yaw: float, skip: Array[RID]) -> float:
	var way := Vector3(sin(yaw), 0, cos(yaw))
	var free := FREE
	for up: float in [0.5, 1.2]:
		var from := global_position + Vector3(0, up, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + way * FREE, 1, skip)
		q.hit_from_inside = true
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and not (hit.collider is CharacterBody3D):
			free = minf(free, from.distance_to(hit.position))
	for far: float in [1.0, 1.6]:
		var at := global_position + way * far
		if free > far and space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.7, 0), at - Vector3(0, 0.9, 0), 1, skip)).is_empty():
			free = far - 0.4      # an edge
	return free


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
		if not p is Node3D or not Combat.is_local_player(p):
			continue
		var d := (p as Node3D).global_position.distance_to(global_position)
		if teeth:
			_tell_t -= 0.25
			if d < WAKES:
				wake(p)
			elif d < 16.0 and _tell_t <= 0.0:
				_tell_t = TELL * randf_range(0.8, 1.5)
				_stir()
			return
		if d < OPEN_RANGE:
			open()
			return


# --- one that bites ---------------------------------------------------------------

## Is this one of today's? The same answer all day.
func _has_teeth() -> bool:
	if not may_bite or opened or hidden_model or not kind in Mimic.KINDS or not tier in [2, 3]:
		return false
	return EconomyBalance.zone_t(Vector2(global_position.x, global_position.z)) > 0.1 and absi(hash([save_key(), _today()])) % BITES == 0


## Once, soon after it was put there: if it is one of them, its insides are made
## ready on a worker, so that waking it costs nothing.
func _teethe() -> void:
	var yes := _has_teeth()
	may_bite = false
	if not yes:
		return
	var inside: RefCounted = Mimic.new()
	var shape := _measures
	Pace.build_in_play()
	await Pace.on_worker(func() -> void: inside.prepare(shape), "chest: teeth")
	Pace.built_in_play()
	if is_inside_tree() and not opened:
		teeth = inside


## The lid lifts a finger's width and settles again. Look closely and you know.
func _stir() -> void:
	var tw := create_tween()
	tw.tween_property(_lid, "rotation:x", -0.075, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_lid, "rotation:x", -0.055, 0.45)
	tw.tween_property(_lid, "rotation:x", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Up it gets, box and all, with better things in it than a chest would have.
func wake(who: Node3D) -> Mob:
	if opened or teeth == null:
		return null
	opened = true
	_mark_opened()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var m := Mob.create(&"mimic", EconomyBalance.mob_level(EconomyBalance.zone_t(Vector2(global_position.x, global_position.z)), -1))
	for e in LootTables.roll_cache(theme, tier + 1, rng):
		m.holds.append({"id": String(e.id), "count": int(e.count)})
	m.holds_gold = LootTables.cache_gold(tier + 1, rng)
	m.stay_put = true
	_lid.rotation.x = 0.0
	teeth.wear(self, _lid)
	m.wears = teeth
	teeth = null
	_lid = null
	m.position = position
	m.rotation.y = rotation.y + PI       # a chest looks along +Z, a monster along -Z
	m.home = global_position
	get_parent().add_child(m)
	var creak := AudioStreamPlayer3D.new()
	creak.stream = load("res://audio/foley/coins/lid_0.ogg")
	creak.bus = preload("res://scripts/polish/foley.gd").bus()
	creak.unit_size = 5.0
	creak.max_distance = 40.0
	creak.finished.connect(creak.queue_free)
	m.add_child(creak)
	creak.play()
	m.startle_at(who, 0.85)
	return m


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
	_measures = {"hinge": info.hinge, "size": info.size}
	if opened:          # emptied earlier today, or opened while the chest was still being made
		_lid.rotation.x = _open_rot
		_lid.position = _lid_rest + _slide
	BeyondReach.fit(self, BeyondReach.PLACE)
	if _glow:
		_glow.light_color = info.light

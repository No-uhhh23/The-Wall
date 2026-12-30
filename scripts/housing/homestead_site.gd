class_name HomesteadSite
extends Node3D
## The seven manor plots in the outpost, built from Homestead's state:
##   for sale   corner stakes, a rope line, a board, and what stands there meanwhile (plot_stories.gd)
##   yours      a fence with a gate and your manor's name over it, a garden, the manor (manor_house.gd) and,
##              while the builders are at it, a scaffold where the next room goes
## Housing adds this to the outpost and calls setup(town, hosts), then refresh() every second. Only what
## changed is built again: the land, the house, the scaffold, or what one room shows.
## Everything one can do at a plot goes through on_use (Housing): "gate", "trunk", "bed", "place", "chest".

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const House := preload("res://scripts/housing/manor_house.gd")
const Rooms := preload("res://scripts/housing/manor_rooms.gd")
const Garden := preload("res://scripts/housing/manor_garden.gd")
const PlotStories := preload("res://scripts/housing/plot_stories.gd")
const Trophies := preload("res://scripts/housing/trophies.gd")
const DoorKeeper := preload("res://scripts/outpost/town/doors/door_keeper.gd")
const FENCE := Homestead.HALF - 0.4
const GATE_HALF := 1.6

var town: Node3D          # TownBuilder (for ground heights); may be null in tests
var hosts: Node           # OutpostHosts
## on_use(what: String, plot: int, slot: String, place: int), awaited.
var on_use: Callable

## Per plot: {node, gate: Vector3, key}
var plots: Array = []
var house                 # manor_house.gd of your manor once it stands, else null
var home: Node3D          # its node; its frame is the house's
var _home_key := ""
var _work: Node3D
var _work_key := ""
var _shown := {}          # room -> what it shows now
var _busy := false


func setup(p_town: Node3D, p_hosts: Node) -> void:
	town = p_town
	hosts = p_hosts
	name = "Manors"
	plots.clear()
	for i in Homestead.PLOTS.size():
		plots.append({"node": null, "gate": _on(i, 0, Homestead.HALF + 0.6), "key": ""})
	await refresh()
	if hosts and hosts.has_method("add_interaction"):
		_register()


## Builds again whatever no longer looks like Homestead's state. Await it.
func refresh() -> void:
	if not Homestead.owns():
		RenderingServer.global_shader_parameter_set(&"manor_lawn", Vector4.ZERO)
	if _busy:
		return
	_busy = true
	Pace.build_in_play()
	for i in plots.size():
		if is_inside_tree():
			await _land(i)
			await Pace.rest("manor plot")
	if is_inside_tree():
		await _house()
	if is_inside_tree():
		await _scaffolding()
	if is_inside_tree():
		await _show_rooms()
	Pace.built_in_play()
	_busy = false


## Waits until nothing is being built.
func settled() -> void:
	while _busy and is_inside_tree():
		await get_tree().process_frame


# --- Places ---------------------------------------------------------------------

func gy(x: float, z: float) -> float:
	return town.ground.height(x, z) if town and town.get("ground") else 0.0


## A spot of plot i in the world: x to the right of the gate seen from the house... z towards the road.
func _on(i: int, x: float, z: float, up := 0.0) -> Vector3:
	var p := Homestead.frame(i) * Vector3(x, 0, z)
	return Vector3(p.x, gy(p.x, p.z) + up, p.z)


## Which room of the manor a spot in the world is in, or "".
func room_at(p: Vector3) -> String:
	return house.room_at(home.to_local(p)) if home else ""


## Highest ground under the house, so no corner is buried.
func _base_y(i: int) -> float:
	var top := -INF
	for ix in 9:
		for iz in 7:
			top = maxf(top, _on(i, -11.0 + 2.75 * ix, Homestead.HOUSE_AT - 8.0 + 16.0 / 6.0 * iz).y)
	return top + 0.02


# --- The land -------------------------------------------------------------------

func _land(i: int) -> void:
	var mine := Homestead.plot() == i
	var key := "mine" if mine else ("sale" if not Homestead.owns() else "sale_taken")
	if key == plots[i].key:
		return
	plots[i].key = key
	if plots[i].node:
		remove_child(plots[i].node)
		plots[i].node.queue_free()
	var info: Dictionary = Homestead.PLOTS[i]
	var root := Node3D.new()
	root.name = "Plot_%s" % info.id
	add_child(root)
	plots[i].node = root
	var tm := TownMesh.new()
	tm.plants = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(info.id)
	if mine:
		await _garden(tm, i, rng, root)
	else:
		await _for_sale(tm, i, rng, root)
	if not is_instance_valid(root):
		return
	TownProps.grow(root, tm.plants)
	tm.plants = null
	await tm.commit_paced(root, "Mesh")


func _for_sale(tm: TownMesh, i: int, rng: RandomNumberGenerator, root: Node3D) -> void:
	var info: Dictionary = Homestead.PLOTS[i]
	var Stall := TownProps.MarketStall
	var corners := [Vector2(-FENCE, FENCE), Vector2(-FENCE, -FENCE), Vector2(FENCE, -FENCE), Vector2(FENCE, FENCE)]
	for k in 4:
		var p: Vector2 = corners[k]
		var base := _on(i, p.x, p.y)
		Stall.pole(tm, base + Vector3(0, -0.2, 0), base + Vector3(rng.randf_range(-0.06, 0.06), 0.98, rng.randf_range(-0.06, 0.06)), 0.06, 0.045, rng, "timber_old", 1.4)
		Stall.lash(tm, base + Vector3(0, 0.7, 0), Vector3.UP, 0.056, rng, 4)
		for w in 4:      # stones wedged round its foot
			var out := Vector3(cos(w * 1.6), 0, sin(w * 1.6)) * 0.15
			tm.hewn(base + out, Vector3(0.18, 0.16, 0.14), "ancient", Vector3(rng.randf_range(-15, 15), rng.randf() * 90, 0), false)
		# a hemp line to the next stake, held up by hazel sticks; the front is open in the middle
		var q: Vector2 = corners[(k + 1) % 4]
		var n := 8
		var last := base + Vector3(0, 0.7, 0)
		for s in range(1, n + 1):
			var u := p.lerp(q, float(s) / n)
			var next := _on(i, u.x, u.y, 0.7 if s == n else rng.randf_range(0.5, 0.62))
			if k != 3 or not s in [4, 5]:
				Stall.line(tm, last, next, rng.randf_range(0.08, 0.2), 0.011)
			if s < n:
				Stall.pole(tm, next - Vector3(0, 0.7, 0), next + Vector3(rng.randf_range(-0.05, 0.05), 0.12, 0), 0.022, 0.016, rng, "bark", 1.6)
			last = next
	if info.story != "":
		PlotStories.draw(tm, info.story, Homestead.frame(i), gy)
	await Pace.rest("manor: a plot nobody owns yet")
	# the board: two posts and a slab, facing the road
	tm.push(Transform3D(Homestead.frame(i).basis, _on(i, 2.6, FENCE)))
	for s: float in [-0.87, 0.87]:      # clear of the words
		Stall.pole(tm, Vector3(s, -0.3, 0), Vector3(s * 1.04, 1.95, 0), 0.075, 0.06, rng, "timber_old", 1.2)
	tm.box(Vector3(0, 1.45, 0), Vector3(1.8, 0.85, 0.08), "sign_slab", Vector3.ZERO, false)
	var board := tm.xf
	tm.pop()
	var text := "%s\n%s" % [info.name, "plot for sale" if Homestead.owns() else "FOR SALE\n%d gold" % int(info.price)]
	await _carve(root, board * Transform3D(Basis(), Vector3(0, 1.45, 0)), text, Vector2(1.5, 0.68), 0.042)


func _garden(tm: TownMesh, i: int, rng: RandomNumberGenerator, root: Node3D) -> void:
	var f := FENCE
	if town and town.get("ground"):
		var line := [Vector2(-GATE_HALF, f), Vector2(-f, f), Vector2(-f, -f), Vector2(f, -f), Vector2(f, f), Vector2(GATE_HALF, f)].map(func(p: Vector2) -> Vector2:
			var w := _on(i, p.x, p.y)
			return Vector2(w.x, w.z))
		TownProps.fence(tm, line, town.ground, rng)
	# the gate: two stout posts, a beam, and the manor's name under it
	tm.push(Transform3D(Homestead.frame(i).basis, _on(i, 0, f)))
	for s: float in [-1.0, 1.0]:
		tm.hewn(Vector3(s * GATE_HALF, 0.2, 0), Vector3(0.5, 0.7, 0.5), "stone_big")
		House.J.beam(tm, Vector3(s * GATE_HALF, 0.3, 0), Vector3(s * GATE_HALF, 3.0, 0), 0.24, 0.24, "timber", 40 + int(s))
		tm.add_shape(TownMesh.box_shape(Vector3(0.26, 2.8, 0.26)), Transform3D(Basis(), Vector3(s * GATE_HALF, 1.6, 0)), "timber")
		tm.box(Vector3(s * (GATE_HALF - 0.3), 2.72, 0), Vector3(0.7, 0.12, 0.12), "timber", Vector3(0, 0, -s * 45.0), false)
		TownFurniture.lantern(tm, Vector3(s * (GATE_HALF + 0.34), 2.75, 0), "lantern", 1.1)
	House.J.beam(tm, Vector3(-GATE_HALF - 0.45, 3.08, 0), Vector3(GATE_HALF + 0.45, 3.08, 0), 0.24, 0.2, "timber", 44)
	tm.box(Vector3(0, 2.56, 0), Vector3(2.1, 0.62, 0.07), "sign_slab", Vector3.ZERO, false)
	for s: float in [-0.8, 0.8]:
		tm.cyl(Vector3(s, 2.85, 0), 0.014, 0.14, "iron", 6)
	var board := tm.xf
	tm.pop()
	await _carve(root, board * Transform3D(Basis(), Vector3(0, 2.56, 0)), "%s\nManor" % Homestead.PLOTS[i].name, Vector2(1.9, 0.52), 0.037)
	if not is_instance_valid(root):
		return
	Garden.draw(tm, i, Homestead.frame(i), func(x: float, z: float, up: float) -> Vector3: return _on(i, x, z, up))
	RenderingServer.global_shader_parameter_set(&"manor_lawn", Vector4(Homestead.PLOTS[i].at.x, Homestead.PLOTS[i].at.y, f, 1.0))
	# two trees in the front corners, bushes along the fence and the path
	TownProps.tree(tm, _on(i, -11.3, 10.6), rng, "blossom", 0.85)
	TownProps.tree(tm, _on(i, 11.6, 11.2), rng, "gold", 0.8)
	for p: Array in [[-13.2, -13.0], [13.2, -13.0], [-13.4, 3.0], [13.4, 4.5], [-6.0, 13.2], [6.4, 13.3], [-3.2, 13.4], [3.2, 13.4], [-13.4, -4.0], [13.4, -5.0]]:
		TownProps.bush(tm, _on(i, p[0], p[1]), rng, rng.randf_range(0.6, 0.85), ["leaf_blossom", "leaf_gold", "leaf_autumn"][rng.randi() % 3])
	TownFurniture.bench(tm, _on(i, -8.2, 9.6), float(Homestead.PLOTS[i].yaw), 1.8)
	var mk := Marker3D.new()
	mk.name = "HomeCompass"
	mk.position = _on(i, 0, f)
	mk.set_meta("compass_kind", "land")
	mk.set_meta("compass_label", Homestead.manor_name(i))
	mk.add_to_group("compass_markers")
	root.add_child(mk)


## Words cut into both faces of a thin board whose middle is at `at`.
func _carve(root: Node3D, at: Transform3D, text: String, room: Vector2, half: float) -> void:
	for side in 2:
		await Carving.cut_paced(root, at * Transform3D(Basis(Vector3.UP, PI * side), Vector3(0, 0, half * (1 - 2 * side))), text, room)
		if not is_instance_valid(root):
			return


# --- The house ------------------------------------------------------------------

func _house() -> void:
	var p := Homestead.plot()
	var key := ""
	if p >= 0:
		key = "%d|%s" % [p, Homestead.has_upper()]
		for slot: String in Homestead.SLOTS:
			key += "|" + String(Homestead.room(slot).get("kind", ""))
	if key == _home_key:
		return
	_home_key = key
	var old := home
	var fresh: Node3D = null
	var plan = null
	if p >= 0:
		fresh = Node3D.new()
		fresh.name = "Manor"
		fresh.visible = old == null
		var at := Homestead.frame(p) * Transform3D(Basis(), Vector3(0, 0, Homestead.HOUSE_AT))
		at.origin.y = _base_y(p)
		fresh.transform = at
		add_child(fresh)
		plan = House.new()
		if not await plan.build(fresh):
			return
		await Rooms.chest(_node(fresh, "Trunk", plan.hall_trunk), "trunk", 5)
		if not is_instance_valid(fresh):
			return
	var before: String = room_at(_player_at()) if old else ""
	home = fresh
	house = plan
	_shown.clear()
	if old:
		remove_child(old)
		old.queue_free()
	if fresh:
		fresh.visible = true
		_step_out(before)


static func _node(on: Node3D, called: String, at: Transform3D) -> Node3D:
	var n := Node3D.new()
	n.name = called
	n.transform = at
	on.add_child(n)
	return n


func _player_at() -> Vector3:
	var pl: Node3D = hosts.get("player") if hosts else null
	return pl.global_position if is_instance_valid(pl) else Vector3(0, -999, 0)


## Whoever stood where a room or its walls went up is put before the door.
func _step_out(before: String) -> void:
	var at := home.to_local(_player_at())
	if before != "" or absf(at.x) > 11.9 or absf(at.z) > 8.9 or at.y < -2.0 or at.y > 9.0:
		return
	if have_near(at):
		var pl: Node3D = hosts.get("player")
		var out := Homestead.doorstep().origin
		pl.global_position = Vector3(out.x, gy(out.x, out.z) + 0.3, out.z)
		pl.set("velocity", Vector3.ZERO)
		pl.reset_physics_interpolation()


func have_near(at: Vector3) -> bool:
	return house.have.any(func(r: String) -> bool: return (House.CELLS[r] as Rect2).grow(0.8).has_point(Vector2(at.x, at.z)))


# --- Builders at work -----------------------------------------------------------

func _scaffolding() -> void:
	var w := Homestead.work()
	var key := "" if w.is_empty() else "%d %s %s" % [Homestead.plot(), w.what, w.slot]
	if key == _work_key:
		return
	_work_key = key
	if _work:
		remove_child(_work)
		_work.queue_free()
		_work = null
	if w.is_empty() or home == null:
		return
	_work = Node3D.new()
	_work.name = "Work"
	_work.transform = home.transform
	add_child(_work)
	var upstairs: bool = w.what == "upper" or String(w.slot) in Homestead.UPSTAIRS
	var tm := TownMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	if not upstairs:
		var c: Rect2 = House.CELLS[w.slot]
		_poles(tm, c.grow(0.45), 4.6, rng, home.transform)
		for k in 2:      # the first courses of stone
			for s: float in [-1.0, 1.0]:
				if _indoors(c.get_center() + Vector2(s * (c.size.x * 0.5 + 0.4), 0.0)):
					continue
				tm.hewn(Vector3(c.get_center().x + s * (c.size.x * 0.5), 0.25 + k * 0.48, c.get_center().y), Vector3(0.35, 0.47, c.size.y), "stone")
			for s: float in [-1.0, 1.0]:
				if _indoors(c.get_center() + Vector2(0.0, s * (c.size.y * 0.5 + 0.4))):
					continue
				tm.hewn(Vector3(c.get_center().x, 0.25 + k * 0.48, c.get_center().y + s * (c.size.y * 0.5)), Vector3(c.size.x, 0.47, 0.35), "stone")
	elif w.what == "upper":
		_poles(tm, Rect2(-11, -8, 22, 16).grow(1.0), 7.4, rng, home.transform)
	# timber and stone beside the path, where nobody walks
	for k in 6:
		tm.box(Vector3(-6.2, 0.1 + 0.16 * (k / 3), 12.2 + (k % 3) * 0.2), Vector3(3.0, 0.14, 0.16), "timber", Vector3(0, rng.randf_range(-4, 4), 0), false)
	for k in 5:
		tm.hewn(Vector3(5.4 + rng.randf_range(-0.5, 0.5), 0.2 + 0.36 * (k / 3), 12.4 + rng.randf_range(-0.4, 0.4)), Vector3(0.6, 0.36, 0.45), "stone", Vector3(0, rng.randf_range(0, 90), 0), false)
	await tm.commit_paced(_work, "Mesh")
	if _work:
		Carving.post(_work, Vector3(3.2, 0.0, 14.2), 0.0, "Builders at work\nready at dawn")


func _indoors(p: Vector2) -> bool:
	return house.have.any(func(r: String) -> bool: return (House.CELLS[r] as Rect2).has_point(p))


## Poles, ledgers and planks round a part of the house.
func _poles(tm: TownMesh, r: Rect2, h: float, rng: RandomNumberGenerator, at: Transform3D) -> void:
	var foot := func(x: float, z: float) -> Vector3:
		var p := at * Vector3(x, 0, z)
		return Vector3(x, gy(p.x, p.z) - at.origin.y if town else 0.0, z)
	var c := r.get_center()
	for side in 4:
		var along := side < 2
		var s := 1.0 if side % 2 else -1.0
		var long := r.size.x if along else r.size.y
		if _indoors(c + (Vector2(0, s * r.size.y * 0.5) if along else Vector2(s * r.size.x * 0.5, 0))):
			continue
		var n := maxi(2, int(long / 3.0))
		for k in n + 1:
			var u := (float(k) / n - 0.5) * long
			var x := c.x + (u if along else s * r.size.x * 0.5)
			var z := c.y + (s * r.size.y * 0.5 if along else u)
			if absf(x) < 1.6 and z > 8.0 or _indoors(Vector2(x, z)):
				continue      # the front door stays free
			var f: Vector3 = foot.call(x, z)
			House.J.beam(tm, f - Vector3(0, 0.2, 0), f + Vector3(rng.randf_range(-0.08, 0.08), h, rng.randf_range(-0.08, 0.08)), 0.12, 0.12, "log", side * 20 + k)
			tm.add_shape(TownMesh.box_shape(Vector3(0.14, h, 0.14)), Transform3D(Basis(), f + Vector3(0, h * 0.5, 0)), "wood")
		for y: float in [h * 0.48, h * 0.9]:
			var m := Vector3(c.x, y, c.y + s * r.size.y * 0.5) if along else Vector3(c.x + s * r.size.x * 0.5, y, c.y)
			var out := Vector3(0, 0, s) if along else Vector3(s, 0, 0)
			tm.box(m, Vector3(long + 0.4, 0.1, 0.1) if along else Vector3(0.1, 0.1, long + 0.4), "wood", Vector3.ZERO, false)
			for b in 2:
				tm.box(m + out * (0.2 + 0.32 * b) + Vector3(0, 0.08, 0), Vector3(long, 0.05, 0.29) if along else Vector3(0.29, 0.05, long), "boards", Vector3.ZERO, false)
		var brace := Vector3(long * 0.5, h * 0.88, 0)
		var a: Vector3 = Vector3(c.x - brace.x, 0.1, c.y + s * r.size.y * 0.5) if along else Vector3(c.x + s * r.size.x * 0.5, 0.1, c.y - brace.x)
		House.J.beam(tm, a, a + (Vector3(brace.x, brace.y, 0) if along else Vector3(0, brace.y, brace.x)), 0.09, 0.09, "wood", 90 + side)


# --- What the rooms show --------------------------------------------------------

func _show_rooms() -> void:
	if home == null:
		return
	for slot: String in Homestead.rooms():
		var r := Homestead.room(slot)
		var key := "%d %s" % [int(r.chests), r.shown]
		if r.kind == "trophies":
			key += str(Trophies.won(PlayerData.bosses_slain))
		if _shown.get(slot, "") == key or not house.plans.has(slot):
			continue
		_shown[slot] = key
		await Rooms.show(home, slot, house.plans[slot])
		if home == null or not is_instance_valid(home):
			return


## Lifts or shuts the lid of a chest ("" = the trunk in the hall).
func lid(slot: String, n: int, open: bool) -> void:
	if home == null:
		return
	var c := home.get_node_or_null("Trunk" if slot == "" else "Shown_%s/Chest%d" % [slot, n])
	if c and c.has_meta("lid") and is_instance_valid(c.get_meta("lid")):
		var tw := create_tween()
		tw.tween_property(c.get_meta("lid"), "rotation:x", float(c.get_meta("open")) if open else 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Interactions ---------------------------------------------------------------

const NOWHERE := Vector3(0, -999, 0)
var _near := {}      # what -> [slot, place] of the nearest one


func _register() -> void:
	for i in plots.size():
		hosts.call("add_interaction",
			func() -> Vector3: return plots[i].gate, 2.6,
			func() -> String: return gate_prompt(i),
			func() -> void: await on_use.call("gate", i, "", 0),
			_idle)
	for what: String in ["plans", "trunk", "bed", "place", "chest"]:
		hosts.call("add_interaction",
			func() -> Vector3: return nearest(what), 1.9,
			func() -> String: return prompt(what),
			func() -> void: await on_use.call("gate" if what == "plans" else what, Homestead.plot(), _near.get(what, ["", 0])[0], _near.get(what, ["", 0])[1]),
			_idle, 1)


func _idle() -> bool:
	return not hosts.get("intro_active")


## Where the nearest thing of a sort stands (remembered in _near), or NOWHERE.
func nearest(what: String) -> Vector3:
	var me := _player_at()
	if home == null or house == null or me.distance_to(home.global_position) > 20.0:
		return NOWHERE
	var at := home.to_local(me)
	var here: String = house.room_at(at)
	if what == "bed":
		if here == "hall":
			return BedSide.meets(hosts.player, home.global_transform * Transform3D(Basis(), house.hall_bed), BedSide.SINGLE)
		var bed: Variant = house.plans.get(here, {}).get("bed")
		return BedSide.meets(hosts.player, home.global_transform * (bed as Transform3D), BedSide.WIDE) if bed != null else NOWHERE
	if DoorKeeper.looked_at():
		return NOWHERE      # a door you look at comes before the things beside it
	var best := NOWHERE
	var best_d := INF
	for s: Array in spots(what, here):
		var d := (s[0] as Vector3).distance_to(at)
		if d < best_d:
			best_d = d
			best = s[0]
			_near[what] = [s[1], s[2]]
	return home.global_transform * best if best_d < INF else NOWHERE


## Everything of a sort in the room `here`: [where one stands to use it (the house's frame), room, number].
func spots(what: String, here: String) -> Array:
	var out := []
	var plan: Dictionary = house.plans.get(here, {})
	match what:
		"plans":
			if here == "hall":
				out.append([house.hall_desk + Vector3(-0.3, 0, 0), "", 0])
		"trunk":
			if here == "hall":
				out.append([house.hall_trunk * Vector3(0, 0, 0.8), "", 0])
		"bed":
			if here == "hall":
				out.append([house.hall_bed + Vector3(-0.7, 0, -0.3), "", 0])
			elif plan.has("bed"):
				out.append([(plan.bed as Transform3D).origin, here, 0])
		"place":
			if Homestead.ROOMS.get(Homestead.room(here).get("kind", ""), {}).get("shows", "") != "":
				for k in plan.places.size():
					out.append([(plan.places[k] as Transform3D) * Vector3(0, 0, 0.55), here, k])
		"chest":
			var have := int(Homestead.room(here).get("chests", -1))
			for k in mini(have + 1, plan.get("chests", []).size()):
				out.append([(plan.chests[k] as Transform3D) * Vector3(0, 0, 0.8), here, k])
	return out


func prompt(what: String) -> String:
	var n: Array = _near.get(what, ["", 0])
	match what:
		"plans": return gate_prompt(Homestead.plot())
		"trunk": return "Open your trunk"
		"bed": return "Sleep"
		"chest":
			if int(n[1]) < int(Homestead.room(n[0]).get("chests", 0)):
				return "Open chest %d" % (int(n[1]) + 1)
			return "Buy a chest (%d gold)" % Homestead.chest_cost(n[0])
		"place":
			var ids := Homestead.shown(n[0], n[1])
			match Homestead.room(n[0]).get("kind", ""):
				"armor": return "Dress the stand" if ids.is_empty() else "Look at this armor"
				"weapons": return "Hang up a weapon" if ids.is_empty() else "Look at %s" % PlayerData.item(StringName(ids[0])).name
				_: return "Put something on show" if ids.is_empty() else "Look at %s" % PlayerData.item(StringName(ids[0])).name
	return ""


func gate_prompt(i: int) -> String:
	var info: Dictionary = Homestead.PLOTS[i]
	if Homestead.plot() != i:
		return "Read the sign (%s)" % info.name if Homestead.owns() else "Look at %s (%d gold)" % [info.name, int(info.price)]
	if not Homestead.work().is_empty():
		return "Check on the builders"
	return "Look over your manor" if Homestead.finished() else "Plan building work"

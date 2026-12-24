class_name HomesteadSite
extends Node3D
## The plots of Cliffside Row in the outpost, built from Homestead's state:
##   for sale     corner stakes, a rope line and a "For sale" board
##   yours        split-rail fence with a gate and your sign, a path, and
##                stage 0 a strongbox, stage 1 a storage shed, stage 2 a
##                two-storey storehouse with your relics glowing on the counter
##   beaten bosses look down from the wall with the door (trophies.gd)
##   building     scaffolding, timber and stone where the next stage goes up
##
## Housing adds this to the outpost and calls setup(town, hosts). It registers
## its own E interactions with OutpostHosts (look at / buy a plot, plan
## building work, open your storage) and rebuilds a plot when its state
## changes. Geometry uses the town's own kit (TownMesh, TownBuilding,
## TownProps), so it looks like the rest of the outpost.


const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Carving := preload("res://scripts/polish/carving.gd")
signal plot_rebuilt(index: int)

const YARD_HALF_W := 7.0
const YARD_BACK := 6.0
const GATE_HALF := 1.3
const SHED := {"w": 6.5, "d": 6.0, "floors": 1, "h1": 3.4, "wall": "stone_warm", "roof": "shingle_moss",
	"kind": "stash", "chimney": false, "flowers": true}
const HOUSE := {"w": 9.0, "d": 7.5, "floors": 2, "h1": 3.8, "hu": 3.0, "wall": "stone", "upper": "plaster_ochre",
	"timber": true, "roof": "shingle_red", "kind": "stash", "chimney": true, "porch": true, "ivy": true, "flowers": true}
## Relic gem colours by rarity (bright enough to read as glowing).
const Trophies := preload("res://scripts/housing/trophies.gd")
const PlotStories := preload("res://scripts/housing/plot_stories.gd")
const RELIC_GLOW := {"common": Color(0.85, 0.85, 0.8), "uncommon": Color(0.45, 1.0, 0.55),
	"rare": Color(0.45, 0.7, 1.0), "epic": Color(0.85, 0.5, 1.0), "legendary": Color(1.0, 0.75, 0.3)}

var town: Node3D          # TownBuilder (for ground heights); may be null in tests
var hosts: Node           # OutpostHosts
## Called by Housing when a plot's gate / storage is used.
var on_gate: Callable
var on_storage: Callable

## Per plot: {node, gate: Vector3, storage: Vector3 or null, base_y, state}
var plots: Array = []
var _relics: Array = []    # gem MeshInstance3Ds that slowly turn


func setup(p_town: Node3D, p_hosts: Node) -> void:
	town = p_town
	hosts = p_hosts
	name = "CliffsideRow"
	plots.clear()
	for i in Homestead.PLOTS.size():
		plots.append({"node": null, "gate": Vector3.ZERO, "storage": null, "base_y": 0.0, "state": ""})
	await rebuild_all()
	if hosts and hosts.has_method("add_interaction"):
		for i in plots.size():
			_register(i)


func rebuild_all() -> void:
	for i in plots.size():
		await rebuild(i)
		await Pace.rest("homestead plot")


## Rebuilds plot i if its look changed (or always with force).
func rebuild(i: int, force := false) -> void:
	var st := _state_key(i)
	if not force and st == plots[i].state and plots[i].node != null:
		return
	if plots[i].node and is_instance_valid(plots[i].node):
		remove_child(plots[i].node)
		plots[i].node.queue_free()
	_relics = _relics.filter(func(g): return is_instance_valid(g) and g.is_inside_tree())
	var root := Node3D.new()
	root.name = "Plot_%s" % Homestead.PLOTS[i].id
	add_child(root)
	plots[i].node = root
	plots[i].state = st
	plots[i].storage = null
	await _build_plot(i, root)
	plot_rebuilt.emit(i)


## What the plot looks like, as a string: rebuild when it changes.
func _state_key(i: int) -> String:
	if Homestead.plot() != i:
		return "sale" if not Homestead.owns() else "sale_taken"
	var relic_ids := []
	if Homestead.stage() >= 2:
		for r in Stash.relics(Stash.HOME).slice(0, 5):
			relic_ids.append(r.id)
	var heads := ",".join(Trophies.won(PlayerData.bosses_slain)) if Homestead.stage() >= 1 else ""
	return "own:%d:%d:%s:%s" % [Homestead.stage(), Homestead.building(), ",".join(relic_ids), heads]


func _process(delta: float) -> void:
	for g in _relics:
		if is_instance_valid(g):
			g.rotate_y(delta * 0.8)


# --- Geometry ---------------------------------------------------------------

func gy(x: float, z: float) -> float:
	if town and town.get("ground"):
		return town.ground.height(x, z)
	return 0.0


func _build_plot(i: int, root: Node3D) -> void:
	var info: Dictionary = Homestead.PLOTS[i]
	var c: Vector2 = info.at
	var front_z: float = c.y + float(info.road) - 1.5
	var back_z: float = c.y - YARD_BACK
	var x0 := c.x - YARD_HALF_W
	var x1 := c.x + YARD_HALF_W
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(info.id)
	var tm := TownMesh.new()
	var gate := Vector3(c.x, gy(c.x, front_z), front_z)
	plots[i].gate = gate + Vector3(0, 0, 0.8)
	var mine := Homestead.plot() == i

	if not mine:
		await _for_sale(tm, info, Vector2(x0, back_z), Vector2(x1, front_z), rng, root)
		tm.commit(root, "Mesh")
		return

	# Fence with a gate in the front, following the ground.
	var ground = town.ground if town and town.get("ground") else null
	if ground:
		TownProps.fence(tm, [Vector2(c.x - GATE_HALF, front_z), Vector2(x0, front_z), Vector2(x0, back_z),
			Vector2(x1, back_z), Vector2(x1, front_z), Vector2(c.x + GATE_HALF, front_z)], ground, rng)
	for sx in [-1.0, 1.0]:
		var gp := Vector3(c.x + sx * GATE_HALF, gy(c.x + sx * GATE_HALF, front_z), front_z)
		tm.box(gp + Vector3(0, 0.85, 0), Vector3(0.22, 1.9, 0.22), "wood_dark", Vector3.ZERO, true)
		tm.cyl(gp + Vector3(0, 1.8, 0), 0.16, 0.12, "iron", 6)
	# Hanging name board over the gate.
	var top := gate + Vector3(0, 2.05, 0)
	tm.box(top, Vector3(GATE_HALF * 2 + 0.3, 0.12, 0.14), "wood_dark", Vector3.ZERO, false)
	tm.box(top + Vector3(0, -0.42, 0), Vector3(1.7, 0.55, 0.06), "wood", Vector3.ZERO, false)
	await _carve(root, top + Vector3(0, -0.42, 0), "%s\nyour land" % info.name, Vector2(1.5, 0.42), 0.032)
	TownFurniture.lantern(tm, top + Vector3(GATE_HALF + 0.05, 0.0, 0.0), "lantern", 1.2)
	# Stepping stones from the gate to the door.
	var z := front_z - 0.6
	var door_z := c.y + (6.0 if Homestead.stage() >= 2 else 3.4)
	while z > door_z:
		var sx := rng.randf_range(-0.25, 0.25)
		tm.box(Vector3(c.x + sx, gy(c.x + sx, z) + 0.03, z), Vector3(rng.randf_range(0.7, 0.95), 0.1, 0.55), "flagstone",
			Vector3(0, rng.randf_range(-12, 12), 0), false)
		z -= 0.85
	# A little garden: bushes along the fence.
	tm.plants = []
	for k in 4:
		var bx := x0 + 1.2 if k % 2 == 0 else x1 - 1.2
		var bz := lerpf(back_z + 1.5, front_z - 1.5, float(k / 2) / 1.0)
		TownProps.bush(tm, Vector3(bx, gy(bx, bz), bz), rng, 0.7, ["leaf_blossom", "leaf_gold"][k % 2])
	TownProps.grow(root, tm.plants)
	tm.plants = null

	var stage := Homestead.stage()
	var building := Homestead.building()
	var base := _base_y(c, 5.2, 4.4)
	plots[i].base_y = base
	if stage >= 1:
		var spec: Dictionary = (HOUSE if stage >= 2 else SHED).duplicate()
		spec["name"] = "Home_%s" % info.id
		spec["pos"] = Vector3(c.x, base, c.y)
		spec["yaw"] = 0.0
		spec["title"] = info.name if stage >= 2 else ""
		spec["seed"] = hash(info.id) + stage
		_foundation(tm, c, spec.w * 0.5 + 0.3, spec.d * 0.5 + 0.3, base)
		var front: float = c.y + spec.d * 0.5
		if spec.get("porch", false):
			# A stone terrace under the porch so its posts stand on something.
			_foundation(tm, Vector2(c.x, front + 1.05), 2.2, 1.05, base)
			front += 2.1
		else:
			front += 0.3   # the footing's lip
		var res: Dictionary = await TownBuilding.build(root, spec)
		var counter_spot: Vector3 = res.markers.get("Shopkeeper", res.node.to_global(Vector3(0, 0, 0)))
		# Stand in front of the counter, not behind it.
		plots[i].storage = counter_spot + Vector3(0, 0, 1.4)
		_steps(tm, Vector3(c.x, base, front), base)
		if stage >= 2:
			_relic_shelf(root, counter_spot + Vector3(0, 0, 0.8))
		await Trophies.hang(root, PlayerData.bosses_slain, Vector3(c.x, base, c.y), spec.w, spec.d, stage >= 2)
		if not is_instance_valid(root):
			return
	else:
		# Stage 0: a strongbox under a little lean-to roof.
		# Off to the side, clear of where the shed will go up.
		var sb := Vector3(c.x + 5.3, gy(c.x + 5.3, c.y + 1.5), c.y + 1.5)
		tm.box(sb + Vector3(0, 0.05, 0), Vector3(2.0, 0.1, 1.4), "flagstone", Vector3.ZERO, false)
		TownFurniture.chest(tm, sb + Vector3(0, 0.1, 0), 0.0, true)
		for px in [-0.9, 0.9]:
			tm.box(sb + Vector3(px, 1.0, -0.55), Vector3(0.12, 2.0, 0.12), "wood_dark", Vector3.ZERO, true)
			tm.box(sb + Vector3(px, 0.8, 0.55), Vector3(0.12, 1.6, 0.12), "wood_dark", Vector3.ZERO, true)
		tm.box(sb + Vector3(0, 1.85, 0), Vector3(2.3, 0.08, 1.7), "shingle_wood", Vector3(-12, 0, 0), false)
		plots[i].storage = sb + Vector3(0, 0, 1.0)
	if building >= 1:
		var spec: Dictionary = HOUSE if building >= 2 else SHED
		_scaffold(tm, root, c, spec.w * 0.5, spec.d * 0.5, base, stage >= 1, rng)
	tm.commit(root, "Mesh")
	var mk := Marker3D.new()
	mk.name = "HomeCompass"
	mk.position = gate
	mk.set_meta("compass_kind", "land")
	mk.set_meta("compass_label", info.name)
	mk.add_to_group("compass_markers")
	root.add_child(mk)


func _for_sale(tm: TownMesh, info: Dictionary, a: Vector2, b: Vector2, rng: RandomNumberGenerator, root: Node3D) -> void:
	var corners := [Vector2(a.x, b.y), Vector2(a.x, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y)]
	for k in 4:
		var p: Vector2 = corners[k]
		var base := Vector3(p.x, gy(p.x, p.y), p.y)
		TownProps.MarketStall.pole(tm, base + Vector3(0, -0.2, 0), base + Vector3(rng.randf_range(-0.06, 0.06), 0.98, rng.randf_range(-0.06, 0.06)), 0.06, 0.045, rng, "timber_old", 1.4)
		TownProps.MarketStall.lash(tm, base + Vector3(0, 0.7, 0), Vector3.UP, 0.056, rng, 4)
		for w in 4:      # stones wedged round its foot
			var out := Vector3(cos(w * 1.6), 0, sin(w * 1.6)) * 0.15
			tm.hewn(base + out, Vector3(0.18, 0.16, 0.14), "ancient", Vector3(rng.randf_range(-15, 15), rng.randf() * 90, 0), false)
		# A hemp line to the next stake, held up by hazel sticks on the way.
		var q: Vector2 = corners[(k + 1) % 4]
		var n := maxi(2, int(p.distance_to(q) / 3.6))
		var last := base + Vector3(0, 0.7, 0)
		for s in range(1, n + 1):
			var u := p.lerp(q, float(s) / n)
			var next := Vector3(u.x, gy(u.x, u.y) + (0.7 if s == n else rng.randf_range(0.5, 0.62)), u.y)
			TownProps.MarketStall.line(tm, last, next, rng.randf_range(0.08, 0.2), 0.011)
			if s < n:
				TownProps.MarketStall.pole(tm, next - Vector3(0, 0.7, 0), next + Vector3(rng.randf_range(-0.05, 0.05), 0.12, 0), 0.022, 0.016, rng, "bark", 1.6)
			last = next
	tm.plants = []
	PlotStories.draw(tm, info.id, info.at, gy)
	TownProps.grow(root, tm.plants)
	tm.plants = null
	await Pace.rest("home: a plot nobody owns yet")
	# The board: two posts and a plank, facing the Cliff Walk.
	var c := Vector3(info.at.x, gy(info.at.x, b.y), b.y)
	for sx in [-0.7, 0.7]:
		TownProps.MarketStall.pole(tm, c + Vector3(sx, -0.3, 0), c + Vector3(sx * 1.04, 1.95, 0), 0.075, 0.06, rng, "timber_old", 1.2)
	tm.box(c + Vector3(0, 1.45, 0), Vector3(1.8, 0.85, 0.08), "sign_slab", Vector3.ZERO, false)
	var taken := Homestead.owns()
	var text := "%s\n%s" % [info.name, "plot for sale" if taken else "FOR SALE\n%d gold" % int(info.price)]
	await _carve(root, c + Vector3(0, 1.45, 0), text, Vector2(1.6, 0.68), 0.042)


## Highest ground under the house footprint, so no corner is buried.
func _base_y(c: Vector2, hx: float, hz: float) -> float:
	var top := -INF
	for ix in 7:
		for iz in 7:
			var x := c.x - hx + 2.0 * hx * ix / 6.0
			var z := c.y - hz + 2.0 * hz * iz / 6.0
			top = maxf(top, gy(x, z))
	return top + 0.04


## Stone footing from below the lowest ground up to the floor.
func _foundation(tm: TownMesh, c: Vector2, hx: float, hz: float, base: float) -> void:
	var low := INF
	for ix in 5:
		for iz in 5:
			low = minf(low, gy(c.x - hx + 2.0 * hx * ix / 4.0, c.y - hz + 2.0 * hz * iz / 4.0))
	var bottom := low - 0.6
	tm.box(Vector3(c.x, (base + bottom) * 0.5, c.y), Vector3(hx * 2.0, base - bottom, hz * 2.0), "stone_dark", Vector3.ZERO, true)


## Steps up to the door when the floor sits above the path. The steps are
## for the eye; you walk up an invisible ramp laid over them (characters
## don't climb ledges).
func _steps(tm: TownMesh, door: Vector3, base: float) -> void:
	const SLOPE := 0.5
	# Walk out from the door until a ramp at SLOPE meets the ground.
	var run := 0.0
	while run < 6.0 and base - SLOPE * run > gy(door.x, door.z + run) + 0.02:
		run += 0.05
	var rise := base - gy(door.x, door.z + run)
	if rise < 0.06 or run < 0.1:
		return
	var n := clampi(int(ceil(rise / 0.17)), 1, 12)
	var tread := run / n
	for k in n:
		var top := base - rise * float(k + 1) / (n + 1)
		var z := door.z + tread * (k + 0.5)
		var bottom := gy(door.x, z) - 0.3
		tm.box(Vector3(door.x, (top + bottom) * 0.5, z), Vector3(2.2, top - bottom, tread), "stone_dark", Vector3.ZERO, false)
	var length := sqrt(run * run + rise * rise)
	var ramp := BoxShape3D.new()
	ramp.size = Vector3(2.2, 0.1, length + 0.1)
	var mid := Vector3(door.x, base - rise * 0.5 - 0.05, door.z + run * 0.5)
	tm.add_shape(ramp, Transform3D(Basis(Vector3.RIGHT, atan2(rise, run)), mid))


func _scaffold(tm: TownMesh, root: Node3D, c: Vector2, hx: float, hz: float, base: float, around_existing: bool, rng: RandomNumberGenerator) -> void:
	var h := 7.2 if hx > 4.0 else 4.4
	var ox := hx + 0.6
	var oz := hz + 0.6
	if around_existing:
		ox += 0.4
		oz += 0.4
	# Poles round the footprint, two levels of ledgers and planks.
	var xs := [-ox, -ox * 0.33, ox * 0.33, ox]
	var zs := [-oz, oz]
	for x in xs:
		for z in zs:
			var p := Vector3(c.x + x, gy(c.x + x, c.y + z), c.y + z)
			tm.box(p + Vector3(0, h * 0.5, 0), Vector3(0.12, h, 0.12), "log", Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5)), true)
	for side in [-1.0, 1.0]:
		var p := Vector3(c.x + side * ox, 0, c.y)
		for zz in [-oz, oz * 0.0, oz]:
			var q := Vector3(p.x, gy(p.x, c.y + zz), c.y + zz)
			tm.box(q + Vector3(0, h * 0.5, 0), Vector3(0.12, h, 0.12), "log", Vector3.ZERO, false)
	for lvl in [h * 0.42, h * 0.85]:
		for z in zs:
			tm.box(Vector3(c.x, base + lvl, c.y + z), Vector3(ox * 2.0 + 0.3, 0.1, 0.1), "wood", Vector3.ZERO, false)
			tm.box(Vector3(c.x, base + lvl + 0.08, c.y + z + signf(z) * 0.35), Vector3(ox * 2.0, 0.06, 0.7), "boards", Vector3.ZERO, false)
		for side in [-1.0, 1.0]:
			tm.box(Vector3(c.x + side * ox, base + lvl, c.y), Vector3(0.1, 0.1, oz * 2.0 + 0.3), "wood", Vector3.ZERO, false)
	# A diagonal brace on each long side.
	for z in zs:
		var a := Vector3(c.x - ox, base + 0.2, c.y + z)
		var b := Vector3(c.x + ox, base + h * 0.85, c.y + z)
		var d := b - a
		tm.box((a + b) * 0.5, Vector3(0.09, 0.09, d.length()), "wood",
			Vector3(-rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length())), rad_to_deg(atan2(d.x, d.z)), 0), false)
	if not around_existing:
		# Fresh footings, the first courses of stone.
		_foundation(tm, c, hx, hz, base)
		for k in 2:
			var y := base + 0.25 + k * 0.5
			for side in [-1.0, 1.0]:
				tm.box(Vector3(c.x + side * (hx - 0.18), y, c.y), Vector3(0.36, 0.5, hz * 2.0), "stone", Vector3.ZERO, true)
			tm.box(Vector3(c.x, y, c.y - hz + 0.18), Vector3(hx * 2.0, 0.5, 0.36), "stone", Vector3.ZERO, true)
	# Materials piled by the gate side of the yard.
	var pile := Vector3(c.x - hx - 1.2, 0, c.y + hz + 2.2)
	pile.y = gy(pile.x, pile.z)
	for k in 6:
		tm.box(pile + Vector3(0, 0.1 + 0.16 * (k / 3), (k % 3) * 0.2 - 0.2), Vector3(3.0, 0.14, 0.16), "timber", Vector3(0, rng.randf_range(-4, 4), 0), false)
	var stones := Vector3(c.x + hx + 1.0, 0, c.y + hz + 2.0)
	stones.y = gy(stones.x, stones.z)
	for k in 5:
		tm.box(stones + Vector3(rng.randf_range(-0.5, 0.5), 0.2 + 0.36 * (k / 3), rng.randf_range(-0.4, 0.4)), Vector3(0.6, 0.36, 0.45), "stone",
			Vector3(0, rng.randf_range(0, 90), 0), false)
	var by := Vector3(c.x + hx * 0.5, 0, c.y + hz + 3.2)
	by.y = gy(by.x, by.z)
	Carving.post(root, by, 0.0, "Builders at work\nready at dawn")


## Your relics, hovering and turning slowly above the storehouse counter.
func _relic_shelf(root: Node3D, at: Vector3) -> void:
	var relics := Stash.relics(Stash.HOME).slice(0, 5)
	var n := relics.size()
	for k in n:
		var it: Dictionary = relics[k]
		var col: Color = RELIC_GLOW.get(it.get("rarity", "rare"), RELIC_GLOW.rare)
		var gem := MeshInstance3D.new()
		gem.name = "Relic%d" % k
		var m := SphereMesh.new()
		m.radius = 0.12
		m.height = 0.3
		m.radial_segments = 6
		m.rings = 2
		gem.mesh = m
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 2.2
		gem.material_override = mat
		gem.position = at + Vector3((k - (n - 1) * 0.5) * 0.42, 1.25, 0)
		root.add_child(gem)
		_relics.append(gem)
		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = 0.35
		l.omni_range = 1.6
		l.position = gem.position
		root.add_child(l)


## Words cut into both faces of a thin board whose middle is at `c`.
func _carve(root: Node3D, c: Vector3, text: String, room: Vector2, half: float) -> void:
	for side in 2:
		var b := Basis(Vector3.UP, PI * side)
		await Carving.cut_paced(root, Transform3D(b, c + b * Vector3(0, 0, half)), text, room)
		if not is_instance_valid(root):
			return


# --- Interactions -------------------------------------------------------------

func _register(i: int) -> void:
	hosts.call("add_interaction",
		func() -> Vector3: return plots[i].gate,
		2.6,
		func() -> String: return gate_prompt(i),
		func() -> void:
			if on_gate.is_valid():
				await on_gate.call(i),
		func() -> bool: return not hosts.get("intro_active"))
	hosts.call("add_interaction",
		func() -> Vector3: return plots[i].storage if plots[i].storage is Vector3 else Vector3(0, -999, 0),
		2.4,
		func() -> String: return "Open your storage",
		func() -> void:
			if on_storage.is_valid():
				await on_storage.call(i),
		func() -> bool: return not hosts.get("intro_active") and Homestead.plot() == i and plots[i].storage is Vector3,
		1)


func gate_prompt(i: int) -> String:
	var info: Dictionary = Homestead.PLOTS[i]
	if Homestead.plot() != i:
		if Homestead.owns():
			return "Read the sign (%s)" % info.name
		return "Look at %s (%d gold)" % [info.name, int(info.price)]
	if Homestead.building() >= 0:
		return "Check on the builders"
	if not Homestead.next_stage().is_empty():
		return "Plan building work"
	return "Look over your land"

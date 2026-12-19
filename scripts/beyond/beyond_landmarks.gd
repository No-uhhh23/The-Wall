class_name BeyondLandmarks
extends Node3D
## Big, recognisable things to steer by (and get lost between):
## six themed castles (BeyondCastles), eight hand-shaped sites (BeyondSites),
## the Beacon (a colossal glowing crystal seen from everywhere), floating
## islands over the Shimmerglass Wilds (BeyondIsles), a stone arch in the
## badlands, the ribs of a fallen titan, and standing stones. Each landmark is a Node3D in group "beyond_landmarks"
## with a `landmark_name` meta, so later systems (map, quests, monster lairs)
## can find them.

## name -> [kind, approximate world XZ, region (optional)]. A site with a
## region is placed on the flattest open ground of that region near its XZ,
## well apart from the other sites and the way-in shafts; others are nudged
## to flat ground.
## Castles take their look from the region they stand in (BeyondCastles.THEMES);
## the other kinds are hand-shaped sites (BeyondSites) or the older pieces below.
const SITES := {
	"Beacon of Aster": ["beacon", Vector2(-80, -120)],
	"Ruins of Caer Vel": ["castle", Vector2(-1500, 900), BeyondWorldGen.Biome.VALE],
	"Hollowmere Keep": ["castle", Vector2(-1150, -1050), BeyondWorldGen.Biome.HIGHLANDS],
	"Duskhold": ["castle", Vector2(1000, 720), BeyondWorldGen.Biome.ASHEN],
	"Thornwatch": ["castle", Vector2(900, 1300), BeyondWorldGen.Biome.SHIMMER],
	"Frostfang Citadel": ["castle", Vector2(-1300, -300), BeyondWorldGen.Biome.FROSTPEAKS],
	"Sunscar Bastion": ["castle", Vector2(100, -850), BeyondWorldGen.Biome.BADLANDS],
	"The Elder Tree": ["elder_tree", Vector2(-760, -1000), BeyondWorldGen.Biome.DEEPWOOD],
	"The Drowned Temple": ["drowned_temple", Vector2(640, -1300), BeyondWorldGen.Biome.MIREFEN],
	"The Geode Crown": ["geode", Vector2(-300, 1350), BeyondWorldGen.Biome.SHIMMER],
	"The Ember Forge": ["forge", Vector2(1000, 380), BeyondWorldGen.Biome.ASHEN],
	"The Sunken Colossus": ["colossus", Vector2(150, 1650), BeyondWorldGen.Biome.BADLANDS],
	"The Frozen Falls": ["frozen_falls", Vector2(-700, -380), BeyondWorldGen.Biome.FROSTPEAKS],
	"The Giant's Stair": ["giants_stair", Vector2(100, -1400), BeyondWorldGen.Biome.HIGHLANDS],
	"Millbrook": ["hamlet", Vector2(-1250, 700), BeyondWorldGen.Biome.VALE],
	"The Sunscar Arch": ["arch", Vector2(380, -650)],
	"Titan's Ribs": ["ribs", Vector2(1450, -250)],
	"The Old Circle": ["circle", Vector2(-200, 1450)],
	"The Watchers": ["circle", Vector2(640, 220)],
}

## Region (BeyondWorldGen.Biome) -> castle theme.
const CASTLE_THEMES := ["vale", "highlands", "frost", "badlands", "mire", "ashen", "shimmer", "highlands"]

var gen: BeyondWorldGen
var _rng := RandomNumberGenerator.new()
var _stone: StandardMaterial3D
var _dark_stone: StandardMaterial3D
var _bone: StandardMaterial3D
var _glow: StandardMaterial3D
var _grass: StandardMaterial3D
var _earth: StandardMaterial3D


func build(world: BeyondWorldGen) -> void:
	gen = world
	_rng.seed = BeyondWorldGen.SEED + 300
	_make_materials()
	var site_seed := 0
	var placed: Array = []
	var where := {}
	for site_name in SITES:
		site_seed += 1
		var kind: String = SITES[site_name][0]
		var is_castle := kind == "castle"
		var entry: Array = SITES[site_name]
		var xz: Vector2
		if entry.size() > 2:
			xz = _find_site(entry[1], entry[2], placed)
		else:
			xz = gen.find_flat(entry[1], 160.0, 3.0)
		placed.append(xz)
		where[site_name] = xz
		var root := Node3D.new()
		root.name = (site_name as String).replace(" ", "").replace("'", "")
		root.set_meta("landmark_name", site_name)
		root.set_meta("landmark_kind", kind)
		root.add_to_group("beyond_landmarks")
		root.position = Vector3(xz.x, _footing(xz, 18.0), xz.y)
		root.rotation.y = _rng.randf() * TAU
		if is_castle or kind in BeyondSitesKinds:
			# Face the way people arrive: toward the nearest way-in.
			root.rotation.y = _facing_nearest_spawn(xz)
		if kind in BeyondSitesKinds:
			root.position.y = gen.height_at(xz.x, xz.y)
		add_child(root)
		match kind:
			"beacon": _beacon(root)
			"castle":
				root.add_to_group("beyond_castles")
				BeyondCastles.build(root, gen, CASTLE_THEMES[gen.biome_at(xz.x, xz.y)], BeyondWorldGen.SEED + site_seed * 7919)
			"arch": _arch(root)
			"ribs": _ribs(root)
			"circle": _circle(root)
			_:
				BeyondSites.build(root, gen, kind, BeyondWorldGen.SEED + site_seed * 7919)
	BeyondIsles.build(self, gen, _rng, 9)
	# Remember where each landmark really stands (placement can move it ~200 m
	# from its SITES hint), so the outpost recommends the right shaft.
	where["v"] = BeyondWorldGen.VERSION
	SaveGame.extra["landmark_xz"] = where


## Where a landmark stands: its real placement once the land beyond has been
## built on this save (same world version), else its SITES hint.
static func placed_xz(site_name: String) -> Vector2:
	var w: Dictionary = SaveGame.extra.get("landmark_xz", {})
	if int(w.get("v", -1)) == BeyondWorldGen.VERSION and w.get(site_name) is Vector2:
		return w[site_name]
	return SITES[site_name][1] if SITES.has(site_name) else Vector2.ZERO


const BeyondSitesKinds := ["elder_tree", "drowned_temple", "geode", "forge", "colossus", "frozen_falls", "giants_stair", "hamlet"]


## Flattest open spot of `region` near `hint`: inside the region (not on its
## border), dry, away from other sites and from spawns.
func _find_site(hint: Vector2, region: int, placed: Array) -> Vector2:
	var best := gen.find_flat(hint, 160.0, 3.0)
	var best_score := -INF
	var lim := BeyondWorldGen.HALF - 280.0
	for ri in 36:
		var radius := ri * 16.0
		var n := maxi(1, ri * 6)
		for k in n:
			var q := hint + Vector2.from_angle(TAU * k / n + ri * 0.37) * radius
			if absf(q.x) > lim or q.y < -lim or q.y > BeyondWorldGen.HALF - 200.0:
				continue
			if gen.biome_at(q.x, q.y) != region:
				continue
			var h := gen.height_at(q.x, q.y)
			if h < 2.5:
				continue
			var ok := true
			for p: Vector2 in placed:
				if p.distance_to(q) < 230.0:
					ok = false
					break
			if ok:
				for sp in BeyondTravel.SPAWNS:
					if (BeyondTravel.SPAWNS[sp].xz as Vector2).distance_to(q) < 140.0:
						ok = false
						break
			if not ok:
				continue
			var score := -radius * 0.025
			for a in 8:
				var o := Vector2.from_angle(a * TAU / 8.0)
				score -= absf(gen.height_at(q.x + o.x * 28.0, q.y + o.y * 28.0) - h) * 1.0
				score -= absf(gen.height_at(q.x + o.x * 14.0, q.y + o.y * 14.0) - h) * 1.5
				if gen.biome_at(q.x + o.x * 60.0, q.y + o.y * 60.0) != region:
					score -= 6.0
			if score > best_score:
				best_score = score
				best = q
	return best


## Yaw that turns local -Z toward the nearest spawn (way in from the Wall).
func _facing_nearest_spawn(xz: Vector2) -> float:
	var best := Vector2.ZERO
	var best_d := INF
	for k in BeyondTravel.SPAWNS:
		var p: Vector2 = BeyondTravel.SPAWNS[k].xz
		var d := p.distance_to(xz)
		if d < best_d:
			best_d = d
			best = p
	var dir := best - xz
	return atan2(-dir.x, -dir.y)


## Landmark root by display name (e.g. "Duskhold"), or null.
func find_landmark(display_name: String) -> Node3D:
	for c in get_children():
		if c.get_meta("landmark_name", "") == display_name:
			return c
	return null


## Lowest ground under a footprint, so buildings sit in, not above, slopes.
func _footing(xz: Vector2, radius: float) -> float:
	var h := gen.height_at(xz.x, xz.y)
	for a in 8:
		var o := Vector2.from_angle(a * TAU / 8.0) * radius
		h = minf(h, gen.height_at(xz.x + o.x, xz.y + o.y))
	return h


func _make_materials() -> void:
	_stone = _mat(Color(0.58, 0.56, 0.52))
	_dark_stone = _mat(Color(0.36, 0.35, 0.36))
	_bone = _mat(Color(0.86, 0.82, 0.7))
	_grass = _mat(Color(0.4, 0.6, 0.3))
	_earth = _mat(Color(0.42, 0.33, 0.27))
	_glow = _mat(Color(0.7, 0.85, 1.0))
	_glow.emission_enabled = true
	_glow.emission = Color(0.45, 0.75, 1.0)
	_glow.emission_energy_multiplier = 3.0
	_glow.roughness = 0.1


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m


## A solid block with collision, positioned by its centre.
func _block(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation = rot
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)


func _column(parent: Node3D, r_top: float, r_bottom: float, height: float, pos: Vector3, mat: Material, sides := 10, rot := Vector3.ZERO, collide := true) -> void:
	var node: Node3D = StaticBody3D.new() if collide else Node3D.new()
	node.position = pos
	node.rotation = rot
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r_top
	cyl.bottom_radius = r_bottom
	cyl.height = height
	cyl.radial_segments = sides
	mi.mesh = cyl
	mi.material_override = mat
	node.add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = maxf(r_top, r_bottom)
		shape.height = height
		cs.shape = shape
		node.add_child(cs)
	parent.add_child(node)


# --- Landmarks ----------------------------------------------------------

func _beacon(root: Node3D) -> void:
	# A crystal tower ~260 m tall: the one thing you can always see.
	_column(root, 2.0, 16.0, 40.0, Vector3(0, 10, 0), _dark_stone, 8)
	_column(root, 0.0, 9.0, 260.0, Vector3(0, 150, 0), _glow, 6, Vector3.ZERO, false)
	for i in 6:
		var a := i * TAU / 6.0
		var p := Vector3(cos(a), 0, sin(a)) * 16.0
		_column(root, 0.0, 3.0, 50.0, p + Vector3(0, 22, 0), _glow, 6, Vector3(sin(a) * 0.35, 0, -cos(a) * 0.35), false)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 40, 0)
	light.light_color = Color(0.6, 0.8, 1.0)
	light.light_energy = 4.0
	light.omni_range = 120.0
	root.add_child(light)


func _arch(root: Node3D) -> void:
	var red := _mat(Color(0.74, 0.4, 0.24))
	_block(root, Vector3(12, 70, 14), Vector3(-30, 30, 0), red)
	_block(root, Vector3(12, 70, 14), Vector3(30, 30, 0), red)
	for i in 9:
		var t := float(i) / 8.0
		var a := lerpf(PI, 0.0, t)
		var p := Vector3(cos(a) * 30.0, 62.0 + sin(a) * 16.0, 0)
		_block(root, Vector3(10, 10, 14), p, red, Vector3(0, 0, a - PI * 0.5))


func _ribs(root: Node3D) -> void:
	# A spine along the ground and pairs of curved ribs arching over it.
	for i in 12:
		var z := (i - 6) * 9.0
		_column(root, 2.2, 2.6, 6.0, Vector3(0, 1.0, z), _bone, 8, Vector3(PI * 0.5, 0, 0))
		var size := 1.0 - absf(i - 5.0) / 8.0
		for sgn in [-1.0, 1.0]:
			for k in 7:
				var a := k / 6.0 * PI * 0.55
				var r := 26.0 * size + 8.0
				var p := Vector3(sgn * sin(a) * r, cos(a) * r * 0.9 - r * 0.15, z)
				_column(root, 0.9, 1.2, 9.0 * size + 3.0, p, _bone, 6, Vector3(0, 0, -sgn * a), k < 2)
	var skull := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 14.0
	s.height = 22.0
	skull.mesh = s
	skull.material_override = _bone
	skull.position = Vector3(0, 6, -68)
	root.add_child(skull)


func _circle(root: Node3D) -> void:
	var count := _rng.randi_range(7, 11)
	var r := _rng.randf_range(12.0, 18.0)
	for i in count:
		var a := i * TAU / count
		var h := _rng.randf_range(5.0, 9.0)
		if _rng.randf() < 0.2:
			continue
		_block(root, Vector3(2.2, h + 3.0, 1.4), Vector3(cos(a) * r, h * 0.5 - 1.5, sin(a) * r), _dark_stone,
			Vector3(_rng.randf_range(-0.08, 0.08), -a, _rng.randf_range(-0.08, 0.08)))
	_block(root, Vector3(5, 1.2, 3), Vector3(0, 0.3, 0), _stone)

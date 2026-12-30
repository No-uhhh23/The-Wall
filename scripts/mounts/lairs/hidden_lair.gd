extends BeyondPlace
## Where one of the hidden mounts sleeps (HiddenMounts): a hollow with the
## region's own rock standing round three sides of it, open on local -Z, and what
## that animal has dragged home. The animal itself comes with MobSpawner and lies
## in the middle; the floor is kept clear, because this is where you fight it.

const Remains := preload("res://scripts/beyond/beyond_remains.gd")
const Monuments := preload("res://scripts/beyond/beyond_monuments.gd")
const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
const Masonry := preload("res://scripts/outpost/town/masonry.gd")
const FLOOR := {&"aldervane": 21.0, &"azkar": 16.5, &"hoarking": 16.5, &"umbrel": 16.0}

var _r := 16.0


func build() -> void:
	wake = 90.0
	_r = FLOOR[key]
	match key:
		&"aldervane": await _ember_hollow()
		&"azkar": await _red_den()
		&"hoarking": await _first_snow()
		&"umbrel": await _unlit_ring()
	await breathe()
	if not is_inside_tree():
		return
	var back := Vector3(rng.randf_range(-2.5, 2.5), 0, _r * 0.86)
	back.y = g(back.x, back.z)
	chest(back, 5 if key == &"aldervane" else 4, PI)
	set_meta("finds", [])
	await PlaceFinds.fill(self, [], {"main": false, "small": 3, "radius": _r, "tier": 4})
	BeyondReach.fit(self)


## A bone-strewn bed under great boulders, walled with torn-down boughs.
func _ember_hollow() -> void:
	await _wall(9, 3.2, 5.0, 2.0)
	var rock := BeyondRocks.material("boulder")
	for i in 6:                                  # split blocks of bedrock, leaning over the hollow
		var a: float = [0.55, 1.10, 1.72, 2.35, -0.35, 3.60][i]
		await _tall(BeyondRocks.outcrop(20 + i, rock), rock, a, _r + [7.0, 7.5, 6.5, 8.0, 5.5, 6.0][i], [5.2, 6.2, 4.8, 6.6, 3.8, 4.2][i])
	var bark := "black_bark"
	for i in 46:                                 # the nest: whole boughs, laid round and round
		var a := lerpf(-PI * 0.5 + 0.62, PI * 1.5 - 0.62, rng.randf())   # nothing across the way in
		var r := _r * rng.randf_range(0.60, 0.72)
		var turn := rng.randf_range(0.28, 0.62) * (1.0 if rng.randf() < 0.5 else -1.0)
		var thick := 0.12 + 0.34 * pow(rng.randf(), 1.8)
		var up := rng.randf_range(0.0, 1.3)
		var pts: Array = []
		var radii: Array = []
		for k in 7:
			var t := k / 6.0
			var b := a + turn * (t - 0.5) * 2.0
			var rr := r + sin(t * PI) * rng.randf_range(-0.3, 0.9) + rng.randf_range(-0.25, 0.25)
			var p := Vector3(cos(b) * rr, 0, sin(b) * rr)
			p.y = g(p.x, p.z) + up * sin(t * PI) + rng.randf_range(-0.05, 0.22)
			pts.append(p)
			radii.append(thick * lerpf(1.0, 0.25, t))
			if k in [2, 3, 4, 5] and rng.randf() < 0.6:       # what is left of its twigs
				var out := Vector3(cos(b) * rng.randf_range(-0.6, 1.0), rng.randf_range(0.35, 1.0), sin(b) * rng.randf_range(-0.6, 1.0))
				var tip := p + out * rng.randf_range(0.7, 1.5)
				tm.tube([p, p.lerp(tip, 0.5) + Vector3(0.08, 0.12, -0.06), tip], [thick * 0.42, thick * 0.26, 0.012], bark, 5)
		tm.tube(pts, radii, bark, 8)
		if i % 6 == 5:
			await breathe()
	put("Nest", 420.0)
	_lay("mammoth", Vector2(-_r * 0.66, _r * 0.50), 0.9)
	_lay("ox", Vector2(_r * 0.62, _r * 0.40), 2.4)
	_lay("elk", Vector2(_r * 0.74, -_r * 0.12), 4.0)
	await _green(30, "fern", Color(0.72, 0.36, 0.10), Color(0.52, 0.16, 0.06))
	lamp(Vector3(0, g(0, _r * 0.8) + 3.0, _r * 0.8), Color(1.0, 0.56, 0.24), 1.6, 15.0)


## A shelf of red stone, hoodoos for gateposts, ribs bleached by the sun.
func _red_den() -> void:
	await _wall(9, 2.6, 4.4, 1.5)
	var rock := BeyondFeatures.material("hoodoo")
	for i in 5:
		var a: float = [-2.45, -0.70, 0.18, 2.95, 1.25][i]
		await _tall(BeyondFeatures.hoodoo(61 + i, rock), rock, a, _r + [2.0, 2.2, 5.0, 5.0, 6.5][i], rng.randf_range(0.8, 1.15))
	_lay("ox", Vector2(-_r * 0.62, _r * 0.42), 1.1)
	_lay("serpent", Vector2(_r * 0.58, _r * 0.50), 0.4)
	_lay("ox", Vector2(_r * 0.70, -_r * 0.22), 3.6)


## Old standing stones that nobody set, with ice up to their knees.
func _first_snow() -> void:
	await _wall(6, 2.0, 3.8, 5.0)
	var rock := BeyondRocks.material("boulder")
	for i in 4:
		await _tall(BeyondRocks.outcrop(40 + i, rock), rock, [0.62, 1.32, 1.95, 2.7][i], _r + 7.0, [4.0, 5.4, 6.0, 4.4][i])
	var m := Masonry.new()
	m.rng.seed = 77
	var grey := Monuments.rock_material()
	for i in 9:
		var a := lerpf(-PI * 0.5 + 0.70, PI * 1.5 - 0.70, i / 8.0) + rng.randf_range(-0.07, 0.07)
		var p := Vector3(cos(a), 0, sin(a)) * (_r + rng.randf_range(0.0, 1.6))
		p.y = g(p.x, p.z) - 0.4
		var tall := rng.randf_range(5.2, 8.6)
		var b := Basis(Vector3.UP, -a + rng.randf_range(-0.4, 0.4)) * Basis(Vector3.RIGHT, rng.randf_range(-0.10, 0.10))
		var what := "stone%d" % (i % 5)
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://models/beyond/%s.res" % what)
		mi.material_override = grey
		mi.transform = Transform3D(b.scaled(Vector3(tall * 1.2, tall, tall * 1.2)), p)
		mi.visibility_range_end = 700.0
		add_child(mi)
		var box: AABB = mi.mesh.get_aabb()
		var s := BoxShape3D.new()
		s.size = Vector3(box.size.x * tall * 0.9, box.size.y * tall, box.size.z * tall * 0.9)
		body_of(s, Transform3D(b, p + b * (box.get_center() * tall)))
		for k in 2:
			var q := p + Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6))
			q.y = g(q.x, q.z)
			CrystalCluster.grow(m, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), q), rng.randf_range(1.2, 4.2) * (1.0 if k == 0 else 0.5))
		await breathe()
	var ice := MeshInstance3D.new()
	ice.name = "Ice"
	ice.mesh = CrystalCluster._mesh(m)
	ice.material_override = CrystalCluster.material("ice", 0.5)
	ice.visibility_range_end = 320.0
	add_child(ice)
	_lay("hound", Vector2(-_r * 0.70, _r * 0.30), 1.9)
	_lay("hound", Vector2(_r * 0.64, _r * 0.52), 5.0)


## Black columns in a ring, and a dark that has weight.
func _unlit_ring() -> void:
	await _wall(5, 1.4, 2.6, 3.5)
	var rock := BeyondRocks.material("basalt")
	for i in 8:
		var a := lerpf(-PI * 0.5 + 0.72, PI * 1.5 - 0.72, i / 7.0) + rng.randf_range(-0.06, 0.06)
		await _tall(BeyondRocks.basalt(300 + i, rock), rock, a, _r + 3.6 + rng.randf_range(0.0, 1.5), rng.randf_range(0.7, 1.0))
	for i in 26:
		var a := lerpf(-PI * 0.5 + 0.6, PI * 1.5 - 0.6, rng.randf())
		var p := Vector3(cos(a), 0, sin(a)) * _r * rng.randf_range(0.82, 1.02)
		p.y = g(p.x, p.z)
		TownProps.mushroom(tm, p, rng.randf_range(0.3, 0.9), rng, true)
	put("Lights", 160.0)
	_lay("mantis", Vector2(-_r * 0.62, _r * 0.44), 0.7)
	_lay("hound", Vector2(_r * 0.60, _r * 0.42), 2.9)
	for s: float in [-1.0, 1.0]:
		lamp(Vector3(s * _r * 0.8, g(s * _r * 0.8, 3.0) + 1.4, 3.0), Color(0.45, 0.62, 1.0), 2.2, 15.0)
	lamp(Vector3(2.5, g(0, 3.0) + 6.5, 4.0), Color(0.62, 0.74, 1.0), 9.0, 19.0)   # starlight falls in here: a black cat has to be seen


# --- pieces --------------------------------------------------------------------------

## Boulders round three sides, big ones at the back, smaller ones against their feet.
func _wall(n: int, small: float, big: float, out: float) -> void:
	var all: Array = []
	for i in n:
		var t := i / float(n - 1)
		var a := lerpf(-PI * 0.5 + 0.66, PI * 1.5 - 0.66, t) + rng.randf_range(-0.09, 0.09)
		var size := lerpf(small, big, sin(t * PI)) * rng.randf_range(0.85, 1.15)
		var r := _r + out + size * 0.55
		all.append([cos(a) * r, sin(a) * r, size])
		for k in 2:
			var b := a + rng.randf_range(-0.16, 0.16)
			var foot := size * rng.randf_range(0.16, 0.34)
			var rr := r - size * rng.randf_range(0.75, 0.98)
			all.append([cos(b) * rr, sin(b) * rr, foot])
	for i in range(0, all.size(), 3):
		await boulders(all.slice(i, i + 3))
		await breathe()


## Something tall and solid on the ring.
func _tall(mesh: Mesh, mat: Material, a: float, r: float, size: float) -> void:
	var p := Vector3(cos(a) * r, 0, sin(a) * r)
	p.y = g(p.x, p.z) - 0.3
	var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), p)
	var down := BeyondRocks.hang(mesh, xf, g)
	xf.origin.y -= down
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = BeyondRocks.material("basalt_bare" if mat == BeyondRocks.material("basalt") else "boulder_bare") if down > 0.3 else mat
	mi.transform = xf
	mi.visibility_range_end = 800.0
	add_child(mi)
	var box := mesh.get_aabb()
	var s := CylinderShape3D.new()
	s.radius = minf(box.size.x, box.size.z) * 0.40 * size
	s.height = box.size.y * size
	body_of(s, Transform3D(Basis(), xf * box.get_center()))
	await breathe()


func _lay(who: String, at: Vector2, yaw: float) -> void:
	var n := Node3D.new()
	n.position = Vector3(at.x, g(at.x, at.y), at.y)
	n.rotation.y = yaw
	add_child(n)
	Remains.lay(n, who, biome, func(x: float, z: float) -> float:
		var p := n.transform * Vector3(x, 0, z)
		return g(p.x, p.z) - n.position.y, 260.0)


func _green(n: int, what: String, a: Color, b: Color) -> void:
	var field: Array = []
	for i in n:
		var t := lerpf(-PI * 0.5 + 0.5, PI * 1.5 - 0.5, rng.randf())
		var p := Vector3(cos(t), 0, sin(t)) * _r * rng.randf_range(0.80, 1.10)
		p.y = g(p.x, p.z)
		field.append([what, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.4)), p), a.lerp(b, rng.randf())])
	await TownProps.grow(self, field)

extends Node3D
## The rivers that go over the rim of the world. Each is followed down as water would go: free
## of the cliff where that is steep, breaking on the rock where it stands out, on down in the
## cloud. Mist goes up wherever it breaks.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Clouds := preload("res://scripts/beyond/rim/rim_clouds.gd")
const FALL_WIDTH := 104.0
const COLUMNS := 40                  # strips across a river
const TICK := 0.1                    # seconds between two corners of a strip
const GRAVITY := 9.8
const WET_LAYER := 1 << 18           # water and mist: the dark of the wet rock is not laid on them
const FLOOR := BeyondRim.CLOUDS - 90.0

var land: BeyondRimLand
var gen: BeyondWorldGen
var rim: BeyondRim


func setup(on: BeyondRimLand) -> void:
	land = on
	gen = on.gen
	rim = on.rim
	var sheets: Array[ShaderMaterial] = []
	for layer in 2:
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/rim_fall.gdshader")
		m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
		m.set_shader_parameter("veil", float(layer))
		m.render_priority = -3 + layer      # under the cloud, which covers its feet
		sheets.append(m)
	var race := sheets[0].duplicate() as ShaderMaterial      # the quick water before the lip, over the lake's own
	race.render_priority = 1
	race.set_shader_parameter("race", 1.0)
	sheets.append(race)
	var mist := Clouds.puff_material()
	mist.set_shader_parameter("life", 15.0)
	mist.set_shader_parameter("thick", 0.72)
	mist.set_shader_parameter("bow", 0.09)
	mist.set_shader_parameter("near", Vector2(25.0, 110.0))
	var stones: Array[ArrayMesh] = []
	var stone := BeyondRocks.material("boulder").duplicate() as ShaderMaterial
	stone.set_shader_parameter("rock_tile", 7.0)
	for k in 4:
		stones.append(BeyondRocks.boulder(860 + k, BeyondRocks.Cut.WORN if k % 2 else BeyondRocks.Cut.SPLIT, stone))
	await Pace.rest("rim: falls")
	var body := StaticBody3D.new()
	body.name = "Stones"
	add_child(body)
	for f in rim.lips.size() / 4:
		var out := {}
		await Pace.on_worker(func() -> void: out.merge(_follow(f)), "rim: falls")
		if not is_inside_tree():
			return
		var root := Node3D.new()
		root.name = "Fall_%d" % f
		root.position = out.at
		add_child(root)
		for layer in 3:
			var mi := MeshInstance3D.new()
			mi.name = ["Water", "Veil", "Race"][layer]
			mi.mesh = BeyondTerrain._mesh(out.sheets[layer])
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.material_override = sheets[layer]
			mi.layers = WET_LAYER
			root.add_child(mi)
		if not out.mist.is_empty():
			var puffs := Clouds.puffs(out.mist, mist, 40.0)
			puffs.name = "Mist"
			puffs.layers = WET_LAYER
			root.add_child(puffs)
		root.add_child(_wet(Vector2(rim.lips[f * 4 + 2], rim.lips[f * 4 + 3])))
		await Pace.rest("rim: falls")
		for s: Transform3D in out.stones:
			var mi := MeshInstance3D.new()
			mi.mesh = stones[absi(hash(s.origin.snapped(Vector3.ONE))) % stones.size()]
			mi.transform = Transform3D(s.basis, s.origin - out.at)
			mi.visibility_range_end = 1500.0
			root.add_child(mi)
			var cs := CollisionShape3D.new()
			var ball := SphereShape3D.new()
			ball.radius = s.basis.x.length() * 0.85
			cs.shape = ball
			cs.position = s.origin + s.basis.y * 0.3
			body.add_child(cs)
		await Pace.rest("rim: falls")


## The cliff behind a river, dark and shining with spray.
func _wet(way: Vector2) -> Decal:
	var d := Decal.new()
	d.name = "Wet"
	d.texture_albedo = load("res://art/textures/clouds/wet.png")
	d.texture_orm = load("res://art/textures/clouds/wet_orm.png")
	d.size = Vector3(FALL_WIDTH * 2.1, 230.0, 400.0)
	var out := Vector3(way.x, 0, way.y)
	d.basis = Basis(out.cross(Vector3.DOWN), out, Vector3.DOWN)
	d.position = out * 100.0 + Vector3.DOWN * 206.0
	d.normal_fade = 0.0
	d.upper_fade = 0.05
	d.lower_fade = 0.05
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 2600.0
	d.distance_fade_length = 600.0
	return d


## River f, worked out: {at, sheets: mesh arrays of the water and of the spray before it, mist: cards}.
## Pure data, safe on a worker.
func _follow(f: int) -> Dictionary:
	var lip := Vector2(rim.lips[f * 4], rim.lips[f * 4 + 1])
	var way := Vector2(rim.lips[f * 4 + 2], rim.lips[f * 4 + 3])
	var side := Vector2(way.y, -way.x)
	var at := Vector3(lip.x, 0, lip.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + f
	var pull := FastNoiseLite.new()
	pull.seed = 90 + f
	pull.frequency = 0.045
	var sheets: Array = []
	var race: Array
	var stones: Array[Transform3D] = []
	var parts: Array[Vector2] = []       # stones that stand in the river: metres off its middle, radius
	for k in 7:
		var r: float = [4.0, 8.0, 5.5][k] * rng.randf_range(0.8, 1.2) if k < 3 else rng.randf_range(3.0, 7.0)
		var off: float = [-31.0, -14.0, 21.0][k] + rng.randf_range(-7.0, 7.0) if k < 3 else (1.0 if k % 2 else -1.0) * rng.randf_range(44.0, 58.0)
		if k < 3:
			parts.append(Vector2(off, r * 0.8))
		var q := lip + side * off - way * (rng.randf_range(2.0, 7.0) if k < 3 else rng.randf_range(0.0, 26.0))
		var y := -r * 0.45 if k < 3 else gen.height_at(q.x, q.y) - r * 0.2
		stones.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, r * rng.randf_range(0.8, 1.15), r)), Vector3(q.x, y, q.y)))
	var breaks: Array[Vector4] = []      # where water lands, and how hard
	for layer in 2:
		var strips: Array = []
		for c in COLUMNS + 1:
			var u := (float(c) / COLUMNS - 0.5) * 2.0
			strips.append(_strip(lip, way, side, u * FALL_WIDTH * 0.5, pull, layer, parts, breaks if layer == 0 else ([] as Array[Vector4])))
		sheets.append(_sheet(strips, at, parts, false))
		if layer == 0:
			race = _sheet(strips, at, parts, true)
	sheets.append(race)
	return {"at": at, "sheets": sheets, "mist": _mist(breaks, at, way, rng), "stones": stones}


## One strip of water from the lake to the cloud: [place, seconds since it left, share of the time in the air, foam, how solid] each TICK.
func _strip(lip: Vector2, way: Vector2, side: Vector2, off: float, pull: FastNoiseLite, layer: int, parts: Array[Vector2], breaks: Array[Vector4]) -> Array:
	var out: Array = []
	var from := lip - way * 46.0 + side * off
	var speed := 11.0 + 5.0 * pull.get_noise_1d(off) + 2.0 * cos(off / FALL_WIDTH * PI) + layer * 1.6
	var p := Vector3(from.x, 0.15, from.y)
	var v := Vector3(way.x, 0, way.y) * speed
	if gen.height_at(p.x, p.z) > 0.3:
		return out          # bank
	var air := 0.0
	var foam := 0.0
	var brink := 3.0 * pull.get_noise_2d(off * 1.7, 40.0)      # where it goes over, not a ruled line
	for k in 190:
		var solid := smoothstep(0.0, 14.0, float(k)) * smoothstep(FLOOR, FLOOR + 30.0, p.y)
		out.append([p + Vector3(0, layer * 0.5, 0), k * TICK, air, foam, solid])
		if p.y < FLOOR:
			break
		var n := gen.normal_at(p.x, p.z)
		if (Vector2(p.x, p.z) - lip).dot(way) < brink:
			p += v * TICK       # still lake under it
			foam = move_toward(foam, 0.35, 0.02)
			for s in parts:          # round the stones, white where it is squeezed
				var by := off - s.x
				if absf(by) < s.y * 2.2:
					var near := smoothstep(-26.0, -4.0, (Vector2(p.x, p.z) - lip).dot(way))
					var to := signf(by) * (s.y + absf(by) * (1.2 / 2.2))
					var q := lip + side * (off + (to - by) * near)
					var along := (Vector2(p.x, p.z) - lip).dot(way)
					p.x = q.x + way.x * along
					p.z = q.y + way.y * along
					foam = maxf(foam, near * (1.0 - absf(by) / (s.y * 2.2)) * 1.1)
			continue
		v.y -= GRAVITY * TICK
		v *= 0.997
		p += v * TICK
		var ground := gen.height_at(p.x, p.z) + 1.4
		if p.y < ground:
			var into := -v.dot(n)
			if into > 9.0 and layer == 0:
				breaks.append(Vector4(p.x, ground, p.z, into))
			v += n * into * 1.12
			v *= 0.985 if into < 5.0 else 0.72
			foam = maxf(foam, clampf(into / 14.0, 0.0, 1.0))
			p.y = ground
			air = move_toward(air, 0.25, 0.12)
			if v.length() < 5.0:
				break           # a hollow in the rock: it gathers there
		else:
			air = minf(air + TICK / 5.0, 1.0)
			var back := (off - (Vector2(p.x, p.z) - lip).dot(side)) * 0.5 * TICK      # it closes again behind the stones
			p += Vector3(side.x, 0, side.y) * clampf(back, -0.4, 0.4)
			foam = move_toward(foam, 0.12, 0.012)
	return out


## Neighbouring strips joined, except where the rock has parted them: what is over the lake (race), or the rest.
func _sheet(strips: Array, at: Vector3, parts: Array[Vector2], race: bool) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var first := PackedInt32Array()
	var count := strips.size()
	var parted := {}                     # strips with a stone between them and the next
	if not race:
		for s in parts:
			parted[floori((s.x / FALL_WIDTH + 0.5) * COLUMNS)] = true
	for c in count:
		first.append(verts.size())
		for k in strips[c].size():
			var s: Array = strips[c][k]
			var beside: Vector3 = s[0]
			var before: Vector3 = s[0]
			for o: int in [-1, 1]:
				var d := c + o
				if d >= 0 and d < count and strips[d].size() > k and (strips[d][k][0] as Vector3).distance_to(s[0]) < 20.0:
					if o < 0:
						before = strips[d][k][0]
					else:
						beside = strips[d][k][0]
			var down: Vector3 = (strips[c][mini(k + 1, strips[c].size() - 1)][0] as Vector3) - (strips[c][maxi(k - 1, 0)][0] as Vector3)
			var across := beside - before
			var inside := 3.0          # strips to the nearest edge, stones' gaps included
			for o: int in [-1, 1]:
				for d in 3:
					var i := c + o * d
					var j := i + o
					var gap: bool = j < 0 or j >= count or strips[j].size() <= k or strips[i].size() <= k
					if not gap:
						gap = (strips[j][k][0] as Vector3).distance_to(strips[i][k][0]) > (6.5 if parted.has(mini(i, j)) else 20.0)
					if gap:
						inside = minf(inside, d)
						break
			verts.append(s[0] - at)
			var n := across.cross(down)
			norms.append(n.normalized() * signf(n.y + 0.0001) if n.length_squared() > 0.01 else Vector3.UP)
			uvs.append(Vector2((float(c) / COLUMNS) * FALL_WIDTH, s[1]))
			var last := smoothstep(0.0, 16.0, float(strips[c].size() - 1 - k))
			cols.append(Color(s[2], s[3], inside / 3.0, s[4] * last))
	for c in count - 1:
		for k in mini(strips[c].size(), strips[c + 1].size()) - 1:
			var a := first[c] + k
			var b := first[c + 1] + k
			if ((strips[c][k][0] as Vector3).y > 0.0) != race:
				continue
			if verts[a].distance_to(verts[b]) > (6.5 if parted.has(c) else 20.0) or verts[a + 1].distance_to(verts[b + 1]) > 20.0:
				continue
			idx.append_array([a, b, a + 1, b, b + 1, a + 1])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_TEX_UV] = uvs
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = idx
	return out


## Mist: a few plumes where most water lands, and one long bank where the river goes into the cloud.
func _mist(breaks: Array[Vector4], at: Vector3, way: Vector2, rng: RandomNumberGenerator) -> Array[PackedFloat32Array]:
	var spots: Array[PackedFloat32Array] = []
	breaks.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w > b.w)
	var taken: Array[Vector3] = []
	for b in breaks:
		var p := Vector3(b.x, b.y, b.z)
		if taken.size() >= 9 or p.y < BeyondRim.CLOUDS + 10.0:
			continue
		if taken.any(func(q: Vector3) -> bool: return q.distance_to(p) < 24.0):
			continue
		taken.append(p)
		var big := lerpf(70.0, 165.0, clampf(b.w / 45.0, 0.0, 1.0))
		for k in 5:
			var o := Vector3(rng.randf_range(-9, 9) + way.x * 9.0, big * 0.12, rng.randf_range(-9, 9) + way.y * 9.0)
			spots.append(PackedFloat32Array([p.x - at.x + o.x, p.y + o.y, p.z - at.z + o.z, big, big, rng.randi() % 4, (k + rng.randf() * 0.7) / 5.0, 1.0]))
	var foot := Vector2.ZERO
	var n := 0
	for b in breaks:
		if b.y < -170.0:
			foot += Vector2(b.x - at.x, b.z - at.z)
			n += 1
	foot = foot / n if n > 0 else way * 90.0
	var side := Vector2(way.y, -way.x)
	for k in 12:
		var q := foot + way * rng.randf_range(10.0, 60.0) + side * rng.randf_range(-70.0, 70.0)
		var big := rng.randf_range(100.0, 170.0)
		spots.append(PackedFloat32Array([q.x, BeyondRim.CLOUDS + 45.0, q.y, big, big, rng.randi() % 4, k / 12.0, 0.8]))
	return spots

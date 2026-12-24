class_name BeyondPlace
extends Wonder
## A hand-placed wonder of the bigger land beyond (BeyondPlaces). A Wonder that
## BeyondPlaceKeeper raises, and that looks after its own frames.
## Memory in the save: Wonders.memory("place_<key>").

const BONES := "res://models/beyond/%s.res"      # the carcasses' own sculpts
const PLACE_SOUNDS := "res://audio/places/%s.ogg"
const ITEMS := {
	&"place_ferry_token": {"name": "Fare for the Far Side", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"health": 20, "stamina": 16}, "value": 420, "weight": 0.1,
		"description": "A lead token, wet however long you dry it. One passage. It does not say which way."},
	&"place_long_arm": {"name": "The Signaller's Glove", "kind": "relic", "slot": "ring", "rarity": "epic",
		"stats": {"stamina": 18, "armor": 6}, "value": 410, "weight": 0.2,
		"description": "One glove, scorched at the fingertips. Raise it, and somewhere a light goes on."},
	&"place_bell_tongue": {"name": "Tongue of the Drowned Bell", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"health": 26, "stamina": 14}, "value": 420, "weight": 0.8,
		"description": "Iron, wrapped in weed. When you stand near water it moves by itself."},
	&"place_last_leaf": {"name": "The Leaf That Will Not Fall", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"health": 40}, "value": 430, "weight": 0.1,
		"description": "Gold at the edges and still green in the middle. She let you have it."},
	&"place_stone_whisper": {"name": "A Word, Kept in Stone", "kind": "relic", "slot": "ring", "rarity": "epic",
		"stats": {"magic": 16, "stamina": 12}, "value": 410, "weight": 0.3,
		"description": "It says your name back to you, a little late, in a voice you have not used for years."},
	&"place_wind_reed": {"name": "Reed of the Seventh Stack", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"stamina": 26, "magic": 10}, "value": 430, "weight": 0.3,
		"description": "Hold it up on a still day. It is never quite still."},
	&"place_widow_ring": {"name": "The Widow's Ring", "kind": "relic", "slot": "ring", "rarity": "epic",
		"stats": {"armor": 8, "health": 22}, "value": 450, "weight": 0.1,
		"description": "Worn thin on one side, by a thumb, by waiting."},
	&"place_blank_mask": {"name": "The Mask With No Face", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"armor": 7, "magic": 15}, "value": 440, "weight": 0.5,
		"description": "Carved for somebody who had not decided yet. It fits."},
	&"place_mirror_salt": {"name": "Shard of the Other Side", "kind": "relic", "slot": "ring", "rarity": "epic",
		"stats": {"magic": 24}, "value": 430, "weight": 0.2,
		"description": "Look into it at noon and there are stars."},
	&"place_salt_heart": {"name": "Heart of the Leviathan", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"health": 30, "armor": 6}, "value": 460, "weight": 1.4,
		"description": "Salt all the way through. It swims a little in your hand."},
	&"place_sleep_moss": {"name": "Sleeper's Moss", "kind": "relic", "slot": "ring", "rarity": "epic",
		"stats": {"health": 18, "stamina": 18}, "value": 420, "weight": 0.1,
		"description": "Soft, and warm, and it rises and falls."},
	&"place_black_apple": {"name": "The Third Apple", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"magic": 18, "stamina": 16}, "value": 440, "weight": 0.3,
		"description": "One bite has been taken out of it. Not by you."},
	&"place_moonshell": {"name": "Splinter of Moonshell", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"magic": 22, "health": 12}, "value": 430, "weight": 0.4,
		"description": "Smooth on the inside, and warm there. It was never a stone."},
	&"place_lower_lamp": {"name": "The Lamp From Below", "kind": "relic", "slot": "amulet", "rarity": "epic",
		"stats": {"magic": 14, "health": 24}, "value": 450, "weight": 0.4,
		"description": "Somebody held it up to you through the water. It only hangs straight when you turn it upside down."},
	&"place_ash_hand": {"name": "A Place in the Line", "kind": "relic", "slot": "ring", "rarity": "epic",
		"stats": {"health": 28, "armor": 7}, "value": 450, "weight": 0.2,
		"description": "A ring of grey ash that does not come off on your fingers. Now and then it is squeezed, gently, from the outside."},
	&"place_milk_tooth": {"name": "The Throat's Milk Tooth", "kind": "relic", "slot": "ring", "rarity": "epic",
		"stats": {"armor": 9, "stamina": 18}, "value": 430, "weight": 1.1,
		"description": "It is as long as your hand. There was a new one already coming through behind it."},
}

var wake := 150.0
var key := &""


## Makes `kind` at `root` and waits until it stands.
static func raise(kind: GDScript, place: StringName, root: Node3D, world, scene: Node3D) -> BeyondPlace:
	PlayerData.register_items(ITEMS)
	var p: BeyondPlace = kind.new()
	p.name = "Place"
	p.key = place
	p.id = "place_" + String(place)
	p.gen = world
	p.beyond = scene
	p.player = scene.get("player")
	p.biome = world.biome_at(root.global_position.x, root.global_position.z)
	p.rng.seed = hash(place)
	root.add_child(p)
	await p.build()
	p.built = true
	return p


func _process(delta: float) -> void:
	if not built or not is_instance_valid(player):
		return
	var d := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
	if d < wake:
		awake = true
		tick(delta, d)
	elif awake:
		awake = false
		rest()


func hear(sound_name: String, at := Vector3.ZERO, db := 0.0, pitch := 1.0, reach := 120.0) -> void:
	var path := PLACE_SOUNDS % sound_name
	if not is_inside_tree() or not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	p.unit_size = reach * 0.16
	p.max_distance = reach
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(p)
	p.position = at
	p.play()
	p.finished.connect(p.queue_free)


## What is in tm so far, as one mesh with its collision.
func put(node_name: String, far := 700.0, parent: Node3D = null) -> MeshInstance3D:
	var mi := BeyondMats.commit(tm, parent if parent else self, node_name)
	if mi and far > 0.0:
		mi.visibility_range_end = far
		mi.visibility_range_end_margin = far * 0.06
	tm = TownMesh.new()
	return mi


## A sculpt from tools/sculpt/places.py, with its collision.
func figure(what: String, mat: Material, xf: Transform3D, solid_too := true, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = what.to_pascal_case()
	mi.mesh = load("res://models/beyond/place_%s.res" % what)
	mi.material_override = mat
	mi.transform = xf
	mi.visibility_range_end = 900.0
	(parent if parent else self).add_child(mi)
	if solid_too:
		var faces: PackedVector3Array = Transform3D(Basis.from_scale(xf.basis.get_scale()), Vector3.ZERO) * (load("res://models/beyond/place_%s_shape.res" % what) as ConcavePolygonShape3D).get_faces()
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		body_of(shape, Transform3D(xf.basis.orthonormalized() if xf.basis.determinant() > 0.0 else xf.basis * Basis.from_scale(xf.basis.get_scale().inverse()), xf.origin), parent)
	return mi


## A smooth skin over rows of points, each row closed into a ring if `wrap`.
## `shade(row, i)` -> 0 in a crease to 1 on an edge. Rows run so that the side
## you see has the rows' far end on its left when i goes away from you; `flip` turns it.
func skin(rows: Array, mat: Material, node_name: String, shade: Callable, wrap := true, flip := false, solid_too := true) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = rows[0].size()
	for r in rows.size():
		for i in n:
			st.set_color(Color(clampf(shade.call(r, i), 0.0, 1.0), 0, 0))
			st.add_vertex(rows[r][i])
	for r in rows.size() - 1:
		for i in (n if wrap else n - 1):
			var a := r * n + i
			var b := r * n + (i + 1) % n
			for q: int in ([a, b, a + n, b, b + n, a + n] if flip else [a, a + n, b, b, a + n, b + n]):
				st.add_index(q)
		if r % 8 == 7:
			await breathe()
	await breathe()
	st.generate_normals()
	await breathe()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.visibility_range_end = 700.0
	add_child(mi)
	if solid_too:
		var shape: ConcavePolygonShape3D = await shell_of(mi.mesh)
		shape.backface_collision = true
		body_of(shape, Transform3D())
	return mi


## A soft round spot, for dust and glints.
static func mote() -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.width = 32
	t.height = 32
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.gradient = Gradient.new()
	t.gradient.set_color(0, Color.WHITE)
	t.gradient.set_color(1, Color(1, 1, 1, 0))
	return t


## A squared timber along `pts`, w x h, its edges a little off true.
func beam(pts: Array, w: float, h: float, mat: String, up := Vector3.UP, taper := 1.0) -> void:
	var last: Array = []
	var run := 0.0
	for i in pts.size():
		var p: Vector3 = pts[i]
		var dir: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := dir.cross(up).normalized()
		var top := side.cross(dir).normalized()
		var k := lerpf(1.0, taper, float(i) / maxi(pts.size() - 1, 1)) * rng.randf_range(0.93, 1.07)
		if i > 0:
			run += p.distance_to(pts[i - 1])
		var ring: Array = []
		for c: Vector2 in [Vector2(-0.38, -0.5), Vector2(0.38, -0.5), Vector2(0.5, -0.38), Vector2(0.5, 0.38), Vector2(0.38, 0.5), Vector2(-0.38, 0.5), Vector2(-0.5, 0.38), Vector2(-0.5, -0.38)]:
			ring.append(p + side * c.x * w * k + top * c.y * h * k)
		ring.append(run)
		if last.is_empty():
			_cap(ring, -dir, mat)
		else:
			var girth := 0.0
			for j in 8:
				var j2 := (j + 1) % 8
				var out := ((ring[j] as Vector3) + (ring[j2] as Vector3)) * 0.5 - p
				var n := (out - dir * out.dot(dir)).normalized()
				var wide := (ring[j] as Vector3).distance_to(ring[j2])
				tm.quad(last[j], last[j2], ring[j2], ring[j], mat, [Vector2(last[8], girth), Vector2(last[8], girth + wide), Vector2(run, girth + wide), Vector2(run, girth)], [n, n, n, n])
				girth += wide
		last = ring
		if i == pts.size() - 1:
			_cap(ring, dir, mat)


func _cap(ring: Array, n: Vector3, mat: String) -> void:
	for j in range(1, 7):
		tm.tri(ring[0], ring[j], ring[j + 1], mat, [], [n, n, n])

class_name Wonder
extends Node3D
## One wonder of the land beyond (scripts/wonders/): a strange sight, a small
## mystery, something that only happens at night. The base every kind in
## kinds/ extends; Wonders places it, builds it, feeds it frames and saves it.
##
## Local -Z looks at the nearest trail. Heights: g(x, z). Override:
##   build()          make it (await breathe() between pieces: the game is running)
##   tick(delta, d)   every frame while the player is within def.wake metres
##   rest()           the player has gone out of reach (put things back)

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const SLICE_USEC := 3000         # of a frame's time for building while you play
const M := preload("res://scripts/beyond/beyond_monuments.gd")
const STONE := preload("res://art/shaders/monument.gdshader")
const DIR := "res://models/beyond/wonder_%s.res"
const SOUNDS := "res://audio/wonders/%s.ogg"

var id := ""
var def: Dictionary = {}
var gen                          # BeyondWorldGen, or a stand-in with height_at / biome_at
var beyond: Node3D
var player: Node3D
var spot_info: Dictionary = {}   # from WonderPlaces: xz, yaw, road (nearest trail point)
var biome := 0
var rng := RandomNumberGenerator.new()
var tm := TownMesh.new()
var built := false
var awake := false

static var _mirrors := {}
static var _looks := {}
static var _frame := -1
static var _since := 0


## Lets the game draw its next frame once this one's share of building is used up.
func breathe() -> void:
	var now := Time.get_ticks_usec()
	if Engine.get_process_frames() != _frame:
		_frame = Engine.get_process_frames()
		_since = now
	if now - _since > SLICE_USEC and is_inside_tree():
		await get_tree().process_frame
		_frame = Engine.get_process_frames()
		_since = Time.get_ticks_usec()


func build() -> void:
	pass


func tick(_delta: float, _d: float) -> void:
	pass


func rest() -> void:
	pass


# --- the ground, the player, the hour ---------------------------------------------------

## Height of the land at local x, z, in this wonder's own space.
func g(x: float, z: float) -> float:
	if not is_inside_tree():
		return 0.0      # left mid-build; this work is thrown away
	var w := global_transform * Vector3(x, 0, z)
	return gen.height_at(w.x, w.z) - global_position.y


## Where the player stands, in this wonder's own space.
func you() -> Vector3:
	return to_local(player.global_position) if is_instance_valid(player) else Vector3(0, 0, -999)


func night() -> float:
	return WorldTime.night_amount()


func camera() -> Camera3D:
	return get_viewport().get_camera_3d() if is_inside_tree() else null


## Could the player see any part of something this big right now? (Only the
## edges of the view count, not what stands in between.)
func in_view(at: Vector3, radius: float) -> bool:
	var c := camera()
	if c == null:
		return true
	for pl in c.get_frustum():
		if pl.distance_to(at) > radius:
			return false
	return true


func shake(amount: float, within := 40.0) -> void:
	if not is_instance_valid(player) or player.global_position.distance_to(global_position) > within:
		return
	var pci := player.get_node_or_null("PlayerCombatInput")
	if pci and "_shake" in pci:
		pci.set("_shake", maxf(float(pci.get("_shake")), amount))


# --- memory and gifts ---------------------------------------------------------------------

## What this wonder remembers in the save.
func memory() -> Dictionary:
	return Wonders.memory(id)


func say(text: String, seconds := 5.0) -> void:
	var s := get_node_or_null("/root/Secrets")
	if s:
		s.notice(text, seconds)


## A place to press E at. text() returns the prompt, "" hides it.
func use_spot(at: Vector3, radius: float, text: Callable, action: Callable) -> SecretSpot:
	var s := SecretSpot.new()
	s.radius = radius
	s.position = at
	s.text = text
	s.action = action
	add_child(s)
	return s


## A keepsake, once per save.
func keepsake(item: StringName) -> bool:
	if memory().get("kept", false):
		return false
	memory()["kept"] = true
	PlayerData.add_item(item)
	SecretSfx.play("solved", self, 0.9, -4.0)
	var it := PlayerData.item(item)
	say("%s. %s" % [it.name, it.description], 7.0)
	return true


## A chest of the region's loot at a local spot (refills like every other chest).
func chest(at: Vector3, tier: int, yaw := 0.0) -> LootCache:
	if "--no-loot" in OS.get_cmdline_user_args():
		return null
	return LootCache.spawn(self, global_transform * at, LootTables.theme_of_region(biome), tier, global_rotation.y + yaw)


## A chest that rides on something that moves or floats: no looking for a floor under it.
func carry(gift: LootCache, on: Node3D) -> void:
	if gift:
		gift.settle_from = -500.0
		gift.saved_as = gift.save_key()
		gift.reparent(on)


# --- sound ------------------------------------------------------------------------------------

func sound(sound_name: String, at: Vector3 = Vector3.ZERO, db := 0.0, pitch := 1.0, reach := 70.0) -> AudioStreamPlayer3D:
	var path := SOUNDS % sound_name
	if not is_inside_tree() or not ResourceLoader.exists(path):
		return null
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
	return p


# --- building -----------------------------------------------------------------------------------

## A sculpt from models/beyond (tools/sculpt/wonders.py).
func sculpt(what: String, mat: Material, xf := Transform3D(), parent: Node3D = null, far := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = load(DIR % what)
	mi.material_override = mat
	mi.transform = xf
	if far > 0.0:
		mi.visibility_range_end = far
		mi.visibility_range_end_margin = far * 0.08
	(parent if parent else self).add_child(mi)
	return mi


## Its collision, from the same sculpt. Nobody has to wait for it: the triangles are turned
## on a worker, and stand in parts, because the physics engine sorts each part in one go.
func solid(what: String, xf: Transform3D, parent: Node3D = null) -> void:
	var to: Node3D = parent if parent else self
	var from: ConcavePolygonShape3D = load(DIR % (what + "_shape"))
	var parts: Array = []
	await _turned(from, xf, parts)
	for shape: ConcavePolygonShape3D in parts:
		if not is_instance_valid(to):
			return
		body_of(shape, Transform3D(), to)
		if shape != parts[-1]:
			await breathe()


const SOLID_PART := 3000 * 3      # points; about 4 ms on the way into the physics engine

static func _turned(from: ConcavePolygonShape3D, xf: Transform3D, parts: Array) -> void:
	await Pace.on_worker(func() -> void:
		var faces: PackedVector3Array = xf * from.get_faces()
		for i in range(0, faces.size(), SOLID_PART):
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(faces.slice(i, i + SOLID_PART))
			parts.append(shape), "wonder: solid", true)


func body_of(shape: Shape3D, xf: Transform3D, parent: Node3D = null) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.transform = xf
	b.add_child(cs)
	(parent if parent else self).add_child(b)
	return b


## Old weathered stone. `dust` settles on whatever looks up: moss, snow, ash.
static func stone(key: String, base: Color, band: Color, dust: Color, dust_amount := 0.5, buried := 0.5) -> ShaderMaterial:
	if not _looks.has(key):
		var m := ShaderMaterial.new()
		m.shader = STONE
		m.set_shader_parameter("base", base)
		m.set_shader_parameter("band", band)
		m.set_shader_parameter("deep", base.darkened(0.78))
		m.set_shader_parameter("dust", dust)
		m.set_shader_parameter("dust_amount", dust_amount)
		m.set_shader_parameter("buried", buried)
		_looks[key] = m
	return _looks[key]


static func look(key: String, shader: String, params := {}) -> ShaderMaterial:
	if not _looks.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/%s.gdshader" % shader)
		for k: String in params:
			m.set_shader_parameter(k, params[k])
		_looks[key] = m
	return _looks[key]


## The convex shape round a mesh, worked out on a worker: some 50 ms each.
## (static, so that no thread is ever inside a wonder that is being freed)
static func hull(mesh: Mesh) -> ConvexPolygonShape3D:
	var out: Array = []
	await Pace.on_worker(func() -> void: out.append(mesh.create_convex_shape(true, true)), "wonder: hull", true)
	return out[0]


## A boulder of the region's rock, cut on a worker (some 5 to 15 ms each).
static func cut_rock(seed_value: int, cut: int, mat: Material) -> ArrayMesh:
	var out: Array = []
	await Pace.on_worker(func() -> void: out.append(BeyondRocks.boulder(seed_value, cut, mat)), "wonder: rock", true)
	return out[0]


## The same for a hollow or open shape: every triangle of the mesh.
static func shell_of(mesh: Mesh) -> ConcavePolygonShape3D:
	var out: Array = []
	await Pace.on_worker(func() -> void: out.append(mesh.create_trimesh_shape()), "wonder: shell", true)
	return out[0]


## Boulders of the region's own rock: [local x, z, size].
## Await it: each stone may have to be cut first.
func boulders(all: Array) -> void:
	var mat := BeyondRocks.material("boulder")
	var b := int(BeyondWorldGen.KIN[biome])
	var cut: int = BeyondRocks.CUTS[b][absi(hash(id)) % BeyondRocks.CUTS[b].size()]      # one kind of rock to a place
	for i in all.size():
		var r: Array = all[i]
		await breathe()
		var mi := MeshInstance3D.new()
		mi.mesh = await cut_rock(rng.randi() % 5000, cut, mat)
		mi.position = Vector3(r[0], g(r[0], r[1]) - 0.1 * float(r[2]), r[1])
		mi.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))
		mi.scale = Vector3(rng.randf_range(0.85, 1.2), rng.randf_range(0.7, 1.05), rng.randf_range(0.85, 1.2)) * float(r[2])
		mi.position.y -= minf(BeyondRocks.hang(mi.mesh, mi.transform, g), 0.5 * float(r[2]))
		mi.visibility_range_end = 380.0
		add_child(mi)
		if float(r[2]) > 0.6:
			var s := SphereShape3D.new()
			s.radius = float(r[2]) * 0.9
			body_of(s, Transform3D(Basis(), mi.position))


## A light that costs nothing from afar.
func lamp(at: Vector3, col: Color, energy: float, reach: float, parent: Node3D = null) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0 + reach
	l.distance_fade_length = 20.0
	(parent if parent else self).add_child(l)
	return l


## A soft warm shine in the air, `across` metres wide: this is worth walking up to.
static func glint(across: float, col := Color(1.0, 0.70, 0.32)) -> MeshInstance3D:
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * across
	halo.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.disable_receive_shadows = true
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.0, 0.08, 0.3, 1.0])
	g.gradient.colors = PackedColorArray([Color(col.lerp(Color(1.0, 0.97, 0.80), 0.5), 0.95), Color(col, 0.55), Color(col.darkened(0.3), 0.13), Color(0, 0, 0, 0)])
	m.albedo_texture = g
	halo.material_override = m
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return halo


## A little flame that stands still, for lanterns.
func _candle_flame(parent: Node3D, at: Vector3, size := 1.0) -> MeshInstance3D:
	var t := TownMesh.new()
	t.lathe(Vector3.ZERO, [Vector2(0.002, 0), Vector2(0.013, 0.013), Vector2(0.015, 0.026), Vector2(0.010, 0.052), Vector2(0.004, 0.076), Vector2(0, 0.092)], 10, "candle")
	var mi := SecretMats.commit(t, parent, "Flame", false)
	mi.position = at
	mi.scale = Vector3.ONE * size
	return mi


## Tufts of the land's own grass colour: seven bent blades each.
func _grass(at: Array, parent: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 9:
		var a := TAU * i / 9.0 + r.randf() * 0.5
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP) * r.randf_range(0.010, 0.017)
		var h := r.randf_range(0.26, 0.52)
		var bend := r.randf_range(0.10, 0.30)
		var last := [out * 0.03 - side, out * 0.03 + side]
		for k in 3:
			var t := (k + 1) / 3.0
			var c := out * (0.03 + bend * t * t) + Vector3(0, h * (t - 0.18 * t * t), 0)
			var w := side * (1.0 - t * 0.92)
			for q: Array in [[last[0], t - 0.33], [last[1], t - 0.33], [c + w, t], [last[0], t - 0.33], [c + w, t], [c - w, t]]:
				st.set_normal((Vector3.UP + out * 0.3).normalized())
				st.set_color(Color(q[1], q[1], q[1]))
				st.add_vertex(q[0])
			last = [c - w, c + w]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var top: Color = BeyondWorldGen.GROUND_COLORS[biome]
	mi.material_override = look("tuft%d" % biome, "wonder_tuft", {"low": top.lerp(Color(0.16, 0.20, 0.05), 0.6).darkened(0.35), "high": top.lerp(Color(0.42, 0.50, 0.14), 0.6)})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 95.0
	parent.add_child(mi)


## The other of a pair: the same sculpt mirrored left to right. (A negative scale
## would do for one node, but turns the faces of a MultiMesh inside out.)
static func mirrored(what: String) -> ArrayMesh:
	if not _mirrors.has(what):
		var from: Mesh = load(DIR % what)
		var to := ArrayMesh.new()
		for s in from.get_surface_count():
			var arr := from.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for i in v.size():
				v[i].x = -v[i].x
				n[i].x = -n[i].x
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = n
			arr[Mesh.ARRAY_TANGENT] = null
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for i in range(0, idx.size(), 3):
				var k := idx[i]
				idx[i] = idx[i + 1]
				idx[i + 1] = k
			arr[Mesh.ARRAY_INDEX] = idx
			to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_mirrors[what] = to
	return _mirrors[what]


## The colour the land itself has here.
func earth() -> Color:
	if not gen is BeyondWorldGen or not is_inside_tree():
		return BeyondWorldGen.GROUND_COLORS[biome]
	var i := BeyondWorldGen.index_at(global_position.x, global_position.z) * 3
	return Color8(gen.ground[i], gen.ground[i + 1], gen.ground[i + 2])


## Many of one sculpt in one draw.
func many(mesh: Mesh, mat: Material, at: Array, far := 120.0) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.visibility_range_end = far
	add_child(mi)
	return mm


## A small one-off mesh out of tm, in a child of its own.
func commit(node_name: String, parent: Node3D = null, far := 260.0, shadows := true) -> MeshInstance3D:
	var mi := SecretMats.commit(tm, parent if parent else self, node_name, shadows)
	if mi and far > 0.0:
		mi.visibility_range_end = far
	tm = TownMesh.new()
	return mi

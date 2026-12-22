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
	return LootCache.spawn(self, global_transform * at, LootTables.theme_of_region(mini(biome, 7)), tier, global_rotation.y + yaw)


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


## Its collision, from the same sculpt.
func solid(what: String, xf: Transform3D, parent: Node3D = null) -> void:
	var faces: PackedVector3Array = xf * (load(DIR % (what + "_shape")) as ConcavePolygonShape3D).get_faces()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	body_of(shape, Transform3D(), parent)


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


## Boulders of the region's own rock: [local x, z, size].
func boulders(all: Array) -> void:
	var mat := BeyondRocks.material("boulder")
	var b := mini(biome, 7)
	var cut: int = BeyondRocks.CUTS[b][absi(hash(id)) % BeyondRocks.CUTS[b].size()]      # one kind of rock to a place
	for i in all.size():
		var r: Array = all[i]
		var mi := MeshInstance3D.new()
		mi.mesh = BeyondRocks.boulder(rng.randi() % 5000, cut, mat)
		mi.position = Vector3(r[0], g(r[0], r[1]) - 0.1 * float(r[2]), r[1])
		mi.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))
		mi.scale = Vector3(rng.randf_range(0.85, 1.2), rng.randf_range(0.7, 1.05), rng.randf_range(0.85, 1.2)) * float(r[2])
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


## A small one-off mesh out of tm, in a child of its own.
func commit(node_name: String, parent: Node3D = null, far := 260.0, shadows := true) -> MeshInstance3D:
	var mi := SecretMats.commit(tm, parent if parent else self, node_name, shadows)
	if mi and far > 0.0:
		mi.visibility_range_end = far
	tm = TownMesh.new()
	return mi

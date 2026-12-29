class_name HiddenMounts
extends Node3D
## Four great animals asleep in the land beyond the Wall, far from any trail:
## Aldervane the Autumn Wyrm, Azkar the Red Mane, the Hoarking and Umbrel. Find
## one, wake it, beat it, and it lies down before you instead of dying. Then E
## makes it yours: the same animal with a saddle on (MountRig kind "beast"),
## waiting by the arch from then on like any mount.
##
## Who does what
##   MobCatalog       the animal as a fight ("yields": true), BossFight its stages
##   Mob              sleeps until you come close; beaten, gives in (_give_in)
##   MobSpawner       puts each in its lair here, unless it is yours already
##   HiddenMounts     builds the lair when you come near (lairs/hidden_lair.gd),
##                    lets you hear the sleeper from afar, and hands it over
##   MountCatalog     what it can do as your mount
##   TreasureMaps     the best map fragments put an X on a lair
##
## SaveGame.extra["hidden_mounts"][id] = {found: bool, beaten: bool}. Beaten but
## left behind, it is still lying there when you come back.
##
## Same names everywhere: the id is the monster's, the mount's and the lair's.

const LAIR := "res://scripts/mounts/lairs/hidden_lair.gd"
const BUILD_RANGE := 520.0
const HEAR_RANGE := 330.0
const FOUND_WITHIN := 46.0
const FOUND_XP := 400

## title, where, which way the lair opens (local -Z), room kept free of trees,
## the voice and how low it speaks.
const LAIRS := {
	&"aldervane": {"title": "The Ember Hollow", "at": Vector2(284, -3164), "yaw": 0.0, "room": 34.0, "voice": "rumble", "pitch": 0.8},
	&"azkar": {"title": "The Red Den", "at": Vector2(1792, -4022), "yaw": 1.571, "room": 28.0, "voice": "beast", "pitch": 0.75},
	&"hoarking": {"title": "The Court of First Snow", "at": Vector2(492, -2176), "yaw": 1.963, "room": 28.0, "voice": "bellow", "pitch": 0.7},
	&"umbrel": {"title": "The Unlit Ring", "at": Vector2(-678, -3710), "yaw": 2.75, "room": 28.0, "voice": "beast", "pitch": 0.9},
}
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Voices := preload("res://scripts/polish/voices.gd")

var beyond: Node3D
var _t := 1.0
var _call := 12.0
var _lairs := {}             # id -> Node3D, standing or going up
var _busy := false
var _taking := false


static func attach(scene: Node3D) -> HiddenMounts:
	var h := HiddenMounts.new()
	h.name = "HiddenMounts"
	h.beyond = scene
	scene.add_child(h)
	return h


# --- what the save knows ---------------------------------------------------------

static func memory(id: StringName) -> Dictionary:
	if not SaveGame.extra.get("hidden_mounts") is Dictionary:
		SaveGame.extra["hidden_mounts"] = {}
	var all: Dictionary = SaveGame.extra["hidden_mounts"]
	if not all.get(String(id)) is Dictionary:
		all[String(id)] = {}
	return all[String(id)]


## Nothing left to find there: it is yours, or lies waiting for you to say so.
static func is_found(id: StringName) -> bool:
	return MountCatalog.owns(String(id)) or bool(memory(id).get("beaten", false))


## Is it (still) in its lair?
static func at_home(id: StringName) -> bool:
	return not MountCatalog.owns(String(id))


## Ground kept free of trees: [xz, radius, how far short grass stays away].
static func clearings() -> Array:
	return LAIRS.values().map(func(l: Dictionary) -> Array: return [l.at, l.room, 9.0])


# --- the lairs --------------------------------------------------------------------

func _process(delta: float) -> void:
	_t -= delta
	_call -= delta
	if _t > 0.0 or not beyond.get("ready_to_play") or not is_instance_valid(beyond.player):
		return
	_t = 0.5
	var p: Vector3 = beyond.player.global_position
	for id: StringName in LAIRS:
		var l: Dictionary = LAIRS[id]
		var d := Vector2(p.x, p.z).distance_to(l.at)
		if d < BUILD_RANGE and not _lairs.has(id) and not _busy and (l.at.y > -BeyondWorldGen.HALF or beyond.north_ready):
			raise(id)
		if d < FOUND_WITHIN and not memory(id).get("found", false):
			memory(id)["found"] = true
			PlayerData.add_xp(FOUND_XP)
			Combat.events.notice.emit("You have found %s." % (l.title as String).replace("The ", "the "))
		if _call <= 0.0 and d < HEAR_RANGE and d > 60.0 and at_home(id):
			_call = randf_range(16.0, 30.0)
			_breathe_out(l, d)


## Something very big, asleep, somewhere over there.
func _breathe_out(l: Dictionary, d: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var s := Voices.get_stream(l.voice, "idle")
	if s == null:
		return
	var a := AudioStreamPlayer3D.new()
	a.stream = s
	a.pitch_scale = float(l.pitch) * 0.62
	a.unit_size = 38.0
	a.max_distance = HEAR_RANGE * 1.2
	a.volume_db = -2.0
	a.attenuation_filter_cutoff_hz = lerpf(5000.0, 900.0, clampf(d / HEAR_RANGE, 0.0, 1.0))
	a.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(a)
	a.global_position = Vector3(l.at.x, beyond.gen.height_at(l.at.x, l.at.y) + 2.0, l.at.y)
	a.play()
	a.finished.connect(a.queue_free)


## Builds one lair in thin slices (tests/place_shots.gd builds them too).
func raise(id: StringName) -> Node3D:
	if _lairs.has(id):
		return _lairs[id]
	var l: Dictionary = LAIRS[id]
	var root := Node3D.new()
	root.name = String(id).to_pascal_case() + "Lair"
	root.position = Vector3(l.at.x, beyond.gen.height_at(l.at.x, l.at.y), l.at.y)
	root.rotation.y = l.yaw
	root.set_meta("landmark_name", l.title)
	add_child(root)
	_lairs[id] = root
	_busy = true
	Pace.build_in_play()
	await BeyondPlace.raise(load(LAIR), id, root, beyond.gen, beyond)
	Pace.built_in_play()
	_busy = false
	return root


# --- beaten, and yours --------------------------------------------------------------

## MobSpawner calls this once the animal stands in its lair.
static func meet(m: Mob, scene: Node) -> void:
	var h := scene.get_node_or_null("HiddenMounts") as HiddenMounts
	if h == null:
		return
	var id := m.mob_id
	m.died.connect(func(_m: Mob) -> void: memory(id)["beaten"] = true)
	if memory(id).get("beaten", false):
		m.lie_beaten()
	var s := SecretSpot.new()
	s.radius = m.collision_size().x + 3.4
	s.position = Vector3(0, 0.9, 0)
	s.text = func() -> String:
		return "Take %s as your mount" % MountCatalog.get_mount(String(id)).name if m.is_dead() and m.poses.lie > 0.9 and not h._taking else ""
	s.action = h.take.bind(m)
	m.add_child(s)


## The hand on its brow. A short dark while you saddle it, then it gets up.
func take(m: Mob) -> Mount:
	if _taking or not is_instance_valid(m) or not m.is_dead():
		return null
	_taking = true
	var dark := CanvasLayer.new()
	dark.layer = 90
	var sheet := ColorRect.new()
	sheet.color = Color(0.015, 0.012, 0.02, 0.0)
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.add_child(sheet)
	Blackout.watch(sheet)
	add_child(dark)
	var tw := create_tween()
	tw.tween_property(sheet, "color:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	await tw.finished
	if not is_instance_valid(m):
		dark.queue_free()
		_taking = false
		return null
	var id := String(m.mob_id)
	MountCatalog.give(id)
	var at := m.global_transform
	m.queue_free()
	var mount := Mount.tamed(beyond, id, at)
	await get_tree().create_timer(0.7, false).timeout
	tw = create_tween()
	tw.tween_property(sheet, "color:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	await tw.finished
	dark.queue_free()
	_taking = false
	if is_instance_valid(mount):
		mount.get_up()
		var secrets := get_node_or_null("/root/Secrets")
		if secrets:
			secrets.banner("Yours", String(MobCatalog.MOBS[StringName(id)].name), String(mount.info.tag))
	return mount

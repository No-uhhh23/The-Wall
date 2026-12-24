extends Node3D
## The hidden weapon of a castle. Three cold wardflames stand in its far
## corners (the belvedere, the chapel, the wall-walk). Each one you light
## wakes a carved sun on a blank stretch of the terrace wall in the lower
## ward; with all three awake the slab grinds down and the crypt is open.
## On the plinth lies a weapon found nowhere else (ItemCatalog, "hidden").
##
## Kept per castle in SaveGame.extra["castle_secrets"][castle name] =
## {"lit": [0, 2], "taken": true}.

const WEAPONS := {
	"Ruins of Caer Vel": "vels_last_dawn",
	"Hollowmere Keep": "merekings_trident",
	"Duskhold": "eventide",
	"Thornwatch": "briar_vigil",
	"Frostfang Citadel": "winters_jaw",
	"Windhallow": "last_gale",
	"Sunscar Bastion": "eye_of_the_sun_king",
}
const DOOR := Vector3(3.0, 3.5, 0.5)
const PLINTH_TOP := 0.6
const DRIVEN := ["Windhallow"]      # where it does not float: driven point down into what lies there

var castle := ""
var theme := ""
var _bowls: Array = []        # the flame node over each wardflame
var _suns: Array = []         # the glowing disc on the door for each
var _door: StaticBody3D
var _weapon: Node3D
var _light: OmniLight3D


## flames: three spots local to the castle; door: foot of the doorway in the
## terrace wall; crypt: the plinth.
static func attach(castle_root: Node3D, theme_key: String, flames: Array, door: Vector3, crypt: Vector3) -> void:
	var s := (load("res://scripts/beyond/castle_secret.gd") as GDScript).new() as Node3D
	s.name = "CastleSecret"
	s.castle = String(castle_root.get_meta("landmark_name", castle_root.name))
	s.theme = theme_key
	castle_root.add_child(s)
	s._raise_door(door)
	for i in flames.size():
		s._raise_flame(i, flames[i])
	s._lay_weapon(crypt)
	s._show_state()


func _state() -> Dictionary:
	if not SaveGame.extra.get("castle_secrets") is Dictionary:
		SaveGame.extra["castle_secrets"] = {}
	var all: Dictionary = SaveGame.extra["castle_secrets"]
	if not all.has(castle):
		all[castle] = {"lit": [], "taken": false}
	return all[castle]


func is_open() -> bool:
	return (_state().lit as Array).size() >= _bowls.size()


func _tell(text: String) -> void:
	var s := get_node_or_null("/root/Secrets")
	if s:
		s.notice(text)


func _spot(at: Vector3, radius: float, text: Callable, action: Callable) -> void:
	var s := SecretSpot.new()
	s.radius = radius
	s.text = text
	s.action = action
	add_child(s)
	s.position = at


# --- The wardflames ---------------------------------------------------------------

func _raise_flame(i: int, at: Vector3) -> void:
	var tm := TownMesh.new()
	tm.lathe(Vector3.ZERO, [Vector2(0.42, 0), Vector2(0.42, 0.1), Vector2(0.3, 0.18), Vector2(0.16, 0.34), Vector2(0.13, 0.7),
			Vector2(0.2, 0.92), Vector2(0.44, 1.06), Vector2(0.5, 1.2), Vector2(0.44, 1.2), Vector2(0.3, 1.08), Vector2(0, 1.04)], 20, "metal_" + theme)
	for k in 3:
		var a := TAU * k / 3.0
		tm.tube([Vector3(cos(a) * 0.4, 0.05, sin(a) * 0.4), Vector3(cos(a) * 0.36, 0.5, sin(a) * 0.36), Vector3(cos(a) * 0.56, 0.95, sin(a) * 0.56), Vector3(cos(a) * 0.46, 1.35, sin(a) * 0.46)], [0.035, 0.035, 0.03, 0.02], "metal_" + theme)
	var holder := Node3D.new()
	holder.name = "Wardflame%d" % i
	add_child(holder)
	holder.position = at
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.45
	cyl.height = 1.2
	shape.shape = cyl
	var body := StaticBody3D.new()
	body.add_child(shape)
	shape.position.y = 0.6
	holder.add_child(body)
	var stand := BeyondMats.commit(tm, holder, "Stand")
	if stand:
		stand.visibility_range_end = 160.0
	var fm := TownMesh.new()
	fm.flame(Vector3(0, 1.08, 0), 0.6, 1.25, "flame_teal")
	var fire := Node3D.new()
	fire.name = "Fire"
	holder.add_child(fire)
	BeyondMats.commit(fm, fire, "Flame", false)
	var l := OmniLight3D.new()
	l.light_color = Color(0.45, 0.95, 0.9)
	l.light_energy = 1.6
	l.omni_range = 9.0
	l.position.y = 1.9
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 15.0
	fire.add_child(l)
	_bowls.append(fire)
	_spot(at + Vector3(0, 1.0, 0), 2.6,
			func() -> String: return "" if i in _state().lit else "Light the cold flame",
			_light_flame.bind(i))


func _light_flame(i: int) -> void:
	var st := _state()
	if i in st.lit:
		return
	(st.lit as Array).append(i)
	SecretSfx.play("flame", _bowls[i])
	_show_flame(i, true)
	var left: int = _bowls.size() - (st.lit as Array).size()
	if left > 0:
		SecretSfx.play("rune", _bowls[i])
		_tell("The wardflame catches. Somewhere below, stone answers. %s still sleep%s." % (["Two", ""] if left == 2 else ["One", "s"]))
		return
	SecretSfx.play("solved", _bowls[i])
	_tell("All three wardflames burn. A wall in the lower ward is moving.")
	_open(true)


func _show_flame(i: int, on: bool) -> void:
	(_bowls[i] as Node3D).visible = on
	(_suns[i] as Node3D).visible = on


# --- The hidden door -----------------------------------------------------------------

func _raise_door(at: Vector3) -> void:
	_door = StaticBody3D.new()
	_door.name = "CryptDoor"
	add_child(_door)
	_door.position = at + Vector3(0, 0, 0.3)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = DOOR
	shape.shape = box
	shape.position.y = DOOR.y * 0.5
	_door.add_child(shape)
	var tm := TownMesh.new()
	tm.box(Vector3(0, DOOR.y * 0.5, 0), DOOR - Vector3(0.04, 0.02, 0), "trim_" + theme, Vector3.ZERO, false)
	# a raised border and three carved suns, no more telling than the friezes around it
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * 1.3, DOOR.y * 0.5, -0.27), Vector3(0.2, 3.2, 0.1), "trim_" + theme, Vector3.ZERO, false)
	for y: float in [0.2, 3.3]:
		tm.box(Vector3(0, y, -0.27), Vector3(2.8, 0.2, 0.1), "trim_" + theme, Vector3.ZERO, false)
	for i in 3:
		var c := _sun_at(i)
		_sun(tm, c, "trim_" + theme, 0.0)
		var lit := TownMesh.new()
		_sun(lit, c, "flame_teal", 0.02)
		var n := Node3D.new()
		_door.add_child(n)
		var mi := BeyondMats.commit(lit, n, "Sun%d" % i, false)
		if mi:
			mi.material_override = _glow()
		_suns.append(n)
	BeyondMats.commit(tm, _door, "Slab")
	_spot(at + Vector3(0, 1.4, -0.6), 2.4,
			func() -> String: return "" if is_open() else "Study the carved wall",
			_study)


func _study() -> void:
	var lit: int = (_state().lit as Array).size()
	SecretSfx.play("whisper", _door)
	_tell("Three suns, %s. Cold air slips out around the edges. Something lit them from high up, from a place of prayer, and from the walls." % ["all of them dark", "one of them burning", "two of them burning"][clampi(lit, 0, 2)])


static func _sun_at(i: int) -> Vector3:
	return [Vector3(0, 2.55, -0.26), Vector3(-0.62, 1.35, -0.26), Vector3(0.62, 1.35, -0.26)][i]


## A small sun with wavy rays, facing local -Z.
static func _sun(tm: TownMesh, c: Vector3, mat: String, out: float) -> void:
	tm.blob(c + Vector3(0, 0, -out), Vector3(0.17, 0.17, 0.05 + out), mat, 14, 6)
	var w := 0.026 + out * 0.4
	for k in 10:
		var a := TAU * k / 10.0
		var d := Vector3(cos(a), sin(a), 0)
		var s := Vector3(-d.y, d.x, 0) * (0.035 if k % 2 == 0 else -0.035)
		tm.tube([c + d * 0.2, c + d * 0.28 + s, c + d * (0.42 if k % 2 == 0 else 0.35)], [w, w, w * 0.4], mat)


static func _glow() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.5, 1.0, 0.92)
	return m


func _open(slowly: bool) -> void:
	if not slowly:
		_door.position.y = -DOOR.y - 0.1
		return
	SecretSfx.play("grind", _door)
	var t := create_tween()
	t.tween_property(_door, "position:y", -DOOR.y - 0.1, 5.0).set_trans(Tween.TRANS_SINE)


# --- What lies in the crypt --------------------------------------------------------------

func _lay_weapon(at: Vector3) -> void:
	var id: String = WEAPONS.get(castle, "")
	if id == "":
		return
	_weapon = Node3D.new()
	_weapon.name = "HiddenWeapon"
	add_child(_weapon)
	_weapon.position = at + Vector3(0, PLINTH_TOP, 0)
	var model := ItemVisuals.build(id)
	if model:
		# standing upright over the plinth, turning slowly
		var bb: AABB = model.get_meta("aabb")
		var turn := Node3D.new()
		turn.name = "Turn"
		_weapon.add_child(turn)
		turn.add_child(model)
		model.position = Vector3(-bb.get_center().x, -bb.position.y, -bb.get_center().z)
		var big := 2.2 / maxf(bb.size.y, 0.9)      # every one of them fills the same air
		turn.scale = Vector3.ONE * big
		turn.position.y = 0.25
		turn.rotation.y = 1.2
		if castle in DRIVEN:
			turn.rotation = Vector3(PI - 0.13, 0.35, 0.10)
			turn.position = Vector3(0.0, 2.2 - 0.12, 0.0)
	# motes hanging in the light over it
	var motes := CPUParticles3D.new()
	motes.amount = 26
	motes.lifetime = 5.0
	motes.preprocess = 5.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 0.9
	motes.gravity = Vector3(0, 0.12, 0)
	motes.initial_velocity_max = 0.12
	motes.scale_amount_min = 0.4
	var bit := SphereMesh.new()
	bit.radius = 0.018
	bit.height = 0.036
	bit.radial_segments = 6
	bit.rings = 3
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = ItemMaterials.GLOWS.get(ItemCatalog.get_item(id).model.get("gem", "relic"), Color(1, 0.9, 0.7))
	bit.material = bm
	motes.mesh = bit
	motes.position.y = 1.2
	motes.visibility_range_end = 40.0
	_weapon.add_child(motes)
	_light = OmniLight3D.new()
	_light.light_color = ItemMaterials.GLOWS.get(ItemCatalog.get_item(id).model.get("gem", "relic"), Color(1, 0.9, 0.7))
	_light.light_energy = 2.2
	_light.omni_range = 9.0
	_light.position = Vector3(0, 2.2, -1.0)
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 35.0
	_light.distance_fade_length = 10.0
	if castle in DRIVEN:      # low and in front, so that the blade is the brightest thing in the room
		_light.light_energy = 4.5
		_light.omni_range = 4.2
		_light.light_color = _light.light_color.lerp(Color(1.0, 0.93, 0.82), 0.6)
		_light.position = Vector3(-0.5, 1.5, -1.5)
	_weapon.add_child(_light)
	_spot(at + Vector3(0, 1.4, 0), 3.0,
			func() -> String: return "" if _state().taken or not is_open() else "Take " + String(ItemCatalog.get_item(id).name),
			_take.bind(id))


func _take(id: String) -> void:
	var st := _state()
	if st.taken or not is_open():
		return
	st.taken = true
	PlayerData.add_item(StringName(id), 1)
	SecretSfx.play("discover", _weapon)
	_tell("%s. No one has held it since %s fell silent." % [ItemCatalog.get_item(id).name, castle])
	var turn := _weapon.get_node_or_null("Turn")
	if turn:
		turn.queue_free()
	if _light:
		_light.light_energy = 0.8


func _process(delta: float) -> void:
	var turn := _weapon.get_node_or_null("Turn") as Node3D if _weapon else null
	if turn == null:
		set_process(false)
		return
	if castle in DRIVEN:
		set_process(false)
		return
	turn.rotation.y += delta * 0.5


func _show_state() -> void:
	var st := _state()
	for i in _bowls.size():
		_show_flame(i, i in st.lit)
	if is_open():
		_open(false)
	if st.taken and _weapon and _weapon.has_node("Turn"):
		_weapon.get_node("Turn").free()
		_light.light_energy = 0.8

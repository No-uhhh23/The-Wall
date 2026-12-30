extends Node3D
## Last words: little cairns left by crossers who never came home, each with a
## slate scratched in pale chalk that still glows faintly. Press E to read it.
## Players of the genre love messages from those who went before (warnings,
## hints, jokes); here they come from the dead of the land beyond, and they
## point at real things: a boss's lair, a hidden place, a chest, a gate.
## One in eight marks a purse the writer buried: a satchel sits by the cairn.
## Read notes are kept in SaveGame.extra["chronicle"].read (deed at 25).
## Built a few seconds after the land is ready, one cairn per frame.

const SEE := 110.0           # cairns vanish past this distance
const READ_RADIUS := 2.6
const DIR := "res://models/beyond/%s.res"
const Monuments := preload("res://scripts/beyond/beyond_monuments.gd")

const NAMES := [
	"Ilsa Varn", "Old Tobin", "Merrit of the Gate", "Sable Hask", "Corwen Dray", "Petra Lume",
	"Agnes Thrale", "Wil the Lucky", "Brannoc", "Ysolde Fenn", "Garrick Moor", "Little Esk",
	"Rhoswen", "Tamsin Gale", "Hollis Crane", "Dov Marr", "Nell Ashby", "Fennick", "Orla Stave",
	"Jory Tull", "Maud Pellow", "Ser Aldous", "Quill", "Ketterick", "Bryony Wake", "Dunstan Hale",
]
const FATES := [
	"who crossed nine times", "who swore this was the last trip", "who carried too much",
	"who never learned to dodge", "who went back for one more chest", "who was so close",
	"who wrote this in a hurry", "who laughed at the warnings", "who was a good cook",
	"who owed Finch money", "who wanted to see the far side", "whose dog waited by the Wall",
]
const LINES := {
	"boss": [
		"Something enormous lairs just past here. Bring friends. I didn't.",
		"Watch its wind-up, not its eyes. Learned that too late.",
		"If you hear the ground breathe, turn round.",
		"It has a tell before the big swing. Roll toward it, not away.",
		"I hit it eleven times. It hit me once.",
	],
	"secret": [
		"The stone here sounds hollow when you knock. Look closer.",
		"Something is hidden near this spot. I never found the way in.",
		"Odd marks on the rocks hereabouts. They mean something.",
		"Count the stones. One of them is not a stone.",
		"There is a door here that is not a door.",
	],
	"site": [
		"Treasure ahead. Probably guarded. Definitely guarded.",
		"Good loot in these ruins. Better graves.",
		"They kept their gold deep inside. Their dead, too.",
		"Climb up, not in. The front way is a trap.",
		"Fine place to rest. Do not rest here.",
	],
	"gate": [
		"Welcome to the far side. Mind your pack.",
		"Note where you came in. The land looks different going home.",
		"First time through? Walk slowly. Live longer.",
		"The way home glows. Keep it on your compass.",
		"Loot is only yours once you are home.",
	],
	"wild": [
		"Turned my back for one moment.",
		"I was winning, right up until I wasn't.",
		"Too heavy to run. Too greedy to drop it.",
		"Beautiful out here at dusk. Also when I died.",
		"Tell my sister the debt is paid.",
		"Do not trust the quiet.",
		"I came for gold. I found a lovely view.",
		"Heal before, not after.",
	],
}
const PURSE_LINES := [
	"I buried my purse under the smallest stone. Take it. I won't need it.",
	"Left my last satchel here so the wilds wouldn't get it. You have it instead.",
	"There's coin by this cairn. Spend it on something warm.",
]

var scene: Node
var gen
var _notes: Array = []          # {pos, text, name, fate, id, purse}
var _card: CanvasLayer
var _done := false   # every cairn is built (tests wait on this)
var _gathered := false
var _later: Array = []          # notes out of sight of the arrival, built in play
var _card_body: Label
var _card_sign: Label
var _card_tw: Tween
static var _rock: Material
static var _chalk: Material


func _ready() -> void:
	name = "FallenNotes"
	_build_card()
	_run.call_deferred()


func _run() -> void:
	for i in 900:
		if not is_inside_tree() or scene == null or not is_instance_valid(scene):
			return
		if scene.get("ready_to_play") == true:
			break
		await get_tree().create_timer(0.2, false).timeout
	if not _gathered:
		build_near()
	await get_tree().create_timer(4.0, false).timeout
	if not is_inside_tree():
		return
	for n in _later:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if n.has("place"):
			continue
		if _ground(n):
			_build_cairn(n)
	_done = true
	_later = _later.filter(func(n: Dictionary) -> bool: return n.has("place"))
	while not _later.is_empty():
		await get_tree().create_timer(1.0, false).timeout
		if not is_inside_tree():
			return
		for n: Dictionary in _later.filter(func(m: Dictionary) -> bool: return m.place.is_processing()):
			_later.erase(n)
			if _ground(n):
				_build_cairn(n)


## Right after the land is ready, while the loading screen is still settling:
## the cairns in sight of the arrival go up at once, so none appears in front
## of you after the curtain lifts. The rest follow a few seconds into play.
func build_near(reach := 120.0) -> void:
	if _gathered or not is_inside_tree():
		return
	_gathered = true
	gen = scene.get("gen")
	_gather()
	var player = scene.get("player")
	var eye := Vector2.INF
	if player is Node3D and player.is_inside_tree():
		eye = Vector2(player.global_position.x, player.global_position.z)
	for n in _notes:
		if not n.has("place") and eye != Vector2.INF and Vector2(n.pos.x, n.pos.z).distance_to(eye) < reach:
			if _ground(n):
				_build_cairn(n)
		else:
			_later.append(n)


# --- Where notes go ----------------------------------------------------------------

func _gather() -> void:
	var used := {}
	for m in get_tree().get_nodes_in_group("beyond_spawns"):
		_add(m, "gate", 1.0, 10.0, used)
	for r in get_tree().get_nodes_in_group("beyond_landmarks"):
		if r is Node3D and r.has_meta("boss_spot"):
			_add(r, "boss", 0.8, 26.0, used, r.get_meta("boss_spot"))
		else:
			_add(r, "site", 0.55, 22.0, used)
	for p in get_tree().get_nodes_in_group("beyond_pois"):
		_add(p, "wild", 0.35, 8.0, used)
	var secrets := get_node_or_null("/root/Secrets")
	if secrets:
		for p in secrets.get("places"):
			var before := _notes.size()
			_add(p, "secret", 0.6, 9.0, used)
			# A hidden place goes up only when you come near, and its hill may cover the spot: look then.
			if _notes.size() > before and not p.is_processing():
				_notes[-1]["place"] = p


func _add(node: Node, kind: String, chance: float, dist: float, used: Dictionary, at = null) -> void:
	if not (node is Node3D) or not node.is_inside_tree():
		return
	var c: Vector3 = at if at is Vector3 else (node as Node3D).global_position
	var key := Vector2i(int(c.x / 6.0), int(c.z / 6.0))
	if used.has(key):
		return
	used[key] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) ^ 0x5EED
	if rng.randf() > chance:
		return
	var a := rng.randf() * TAU
	var p := c + Vector3(cos(a), 0, sin(a)) * dist * rng.randf_range(0.8, 1.2)
	if gen:
		p.y = float(gen.height_at(p.x, p.z))
		if absf(p.y - c.y) > 6.0 and kind != "gate":
			p = c + Vector3(cos(a), 0, sin(a)) * 3.0
			p.y = float(gen.height_at(p.x, p.z))
	var purse := kind in ["wild", "site"] and rng.randf() < 0.18
	var lines: Array = LINES[kind]
	_notes.append({
		"pos": p, "yaw": rng.randf() * TAU, "id": "%d_%d" % [key.x, key.y], "purse": purse,
		"text": PURSE_LINES[rng.randi() % PURSE_LINES.size()] if purse else lines[rng.randi() % lines.size()],
		"name": NAMES[rng.randi() % NAMES.size()], "fate": FATES[rng.randi() % FATES.size()],
		"seed": rng.randi(),
	})


## Sets the cairn on whatever is really under it (a paved court, a bridge),
## not the bare terrain beneath. False if it would land on a roof or wall top.
func _ground(n: Dictionary) -> bool:
	var p: Vector3 = n.pos
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 30, 0), p + Vector3(0, -6, 0))
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return true
	var y: float = hit.position.y
	# a raised floor a step up is fine; a ledge, wall top or slope is not
	if y > p.y + 0.8 or (y > p.y + 0.15 and (hit.normal as Vector3).y < 0.9):
		return false
	n.pos = Vector3(p.x, maxf(y, p.y), p.z)
	return true


# --- The cairn ------------------------------------------------------------------

static func materials() -> Array:
	if _rock == null:
		_rock = Monuments.rock_material()
		var g := StandardMaterial3D.new()
		g.albedo_color = Color(0.86, 0.9, 0.95)
		g.emission_enabled = true
		g.emission = Color(0.62, 0.78, 1.0)
		g.emission_energy_multiplier = 1.3
		g.roughness = 0.9
		_chalk = g
	return [_rock, _chalk]


func _build_cairn(n: Dictionary) -> void:
	var mats := materials()
	var root := Node3D.new()
	root.name = "Cairn"
	add_child(root)
	root.global_position = n.pos
	root.rotation.y = n.yaw
	var rng := RandomNumberGenerator.new()
	rng.seed = int(n.seed)
	# four slabs laid flat, biggest at the bottom, each a little askew on the one below
	var y := -0.1
	for i in 4:
		var s: float = [1.05, 0.88, 0.7, 0.5][i] * rng.randf_range(0.94, 1.06)
		var mi := MeshInstance3D.new()
		mi.mesh = load(DIR % ("stone%d" % rng.randi_range(0, 4)))
		mi.material_override = mats[0]
		var box := mi.mesh.get_aabb()      # a tall thin stone: its length lies across the pile, its thickness up
		var size := Vector3(0.78, 0.7, 0.3) * s
		var by := size / Vector3(box.size.x, box.size.y, box.size.z)
		var lie := Basis(Vector3.UP, (PI if rng.randf() < 0.5 else 0.0) + rng.randf_range(-0.4, 0.4)) * Basis.from_euler(Vector3(PI * 0.5 + rng.randf_range(-0.07, 0.07), rng.randf_range(-0.07, 0.07), 0))
		mi.basis = lie.scaled_local(by)
		mi.position = Vector3(rng.randf_range(-0.05, 0.05), y + size.z * 0.5, rng.randf_range(-0.05, 0.05)) - mi.basis * box.get_center()
		y += size.z * 0.8      # rough faces: each a little way into the one below
		mi.visibility_range_end = SEE
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if i == 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi)
	# the slate, leaning on the cairn, scratched with pale chalk
	var slate := MeshInstance3D.new()
	slate.mesh = load(DIR % "stone3")
	slate.material_override = mats[0]
	slate.scale = Vector3(2.1, 0.75, 0.3)      # wide enough for what is written on it
	slate.position = Vector3(0, 0.12, 0.5)
	slate.rotation = Vector3(-0.3, 0, rng.randf_range(-0.1, 0.1))
	slate.visibility_range_end = SEE
	root.add_child(slate)
	var chalk := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.48, 0.38)
	chalk.mesh = q
	chalk.material_override = _chalk_mat(int(n.seed))
	chalk.position = slate.position + slate.basis.orthonormalized() * Vector3(0, 0.36, 0.034)
	chalk.rotation = slate.rotation
	chalk.visibility_range_end = SEE
	chalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(chalk)
	# a faint cold glow, so the fallen can be found at dusk (fades out far off)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.62, 0.78, 1.0)
	glow.light_energy = 0.7
	glow.omni_range = 3.2
	glow.position = Vector3(0, 0.7, 1.1)
	glow.shadow_enabled = false
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 35.0
	glow.distance_fade_length = 10.0
	root.add_child(glow)
	# the place you stand to read it
	var spot := SecretSpot.new()
	spot.radius = READ_RADIUS
	spot.position = Vector3(0, 0.6, 1.2)
	spot.text = func(): return "Read the scratched slate"
	spot.action = _read.bind(n)
	root.add_child(spot)
	if n.purse and gen:
		var at: Vector3 = root.global_transform * Vector3(0.9, 0, -0.5)
		at.y = float(gen.height_at(at.x, at.z))
		LootCache.spawn(scene, at, LootTables.theme_of_region(int(gen.biome_at(at.x, at.z))), 1, n.yaw + 1.2)


## Chalk strokes drawn into a small texture: a few scratchy lines of "writing".
static var _chalk_tex: Array = []
func _chalk_mat(seed_: int) -> Material:
	if _chalk_tex.is_empty():
		for v in 3:
			var img := Image.create(96, 72, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			var rng := RandomNumberGenerator.new()
			rng.seed = 77 + v
			for line in 4:
				var yy := 12 + line * 15
				var x := 8 + rng.randi_range(0, 6)
				while x < 86 - rng.randi_range(0, 20 if line == 3 else 4):
					var w := rng.randi_range(4, 12)
					for k in w:
						var wob := int(round(sin((x + k) * 0.9 + line) * 1.5))
						for t in 2:
							var px := clampi(x + k, 0, 95)
							var py := clampi(yy + wob + t + (rng.randi_range(-1, 1) if k % 3 == 0 else 0), 0, 71)
							img.set_pixel(px, py, Color(1, 1, 1, 0.9))
					x += w + rng.randi_range(3, 6)
			var m := StandardMaterial3D.new()
			m.albedo_texture = ImageTexture.create_from_image(img)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(0.82, 0.9, 1.0, 0.85)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
			_chalk_tex.append(m)
	return _chalk_tex[seed_ % _chalk_tex.size()]


# --- Reading ----------------------------------------------------------------------

func _read(n: Dictionary) -> void:
	var d := Chronicle.data()
	if not d.get("read") is Array:
		d["read"] = []
	if not (d.read as Array).has(n.id):
		d.read.append(n.id)
		Chronicle.add("notes_read")
		if d.read.size() >= 25:
			Chronicle.award("last_words")
	_card_body.text = "“%s”" % n.text
	_card_sign.text = "— %s, %s" % [n.name, n.fate]
	UiSfx.play("tab", 0.7)
	if _card_tw:
		_card_tw.kill()
	var panel := _card.get_child(0).get_child(0) as Control
	_card_tw = create_tween()
	_card_tw.tween_property(panel, "modulate:a", 1.0, 0.3)
	_card_tw.tween_interval(clampf(3.0 + n.text.length() * 0.05, 5.0, 9.0))
	_card_tw.tween_property(panel, "modulate:a", 0.0, 0.8)


func _build_card() -> void:
	_card = CanvasLayer.new()
	_card.layer = 43
	_card.add_to_group(DeathCard.ASIDE)
	add_child(_card)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	_card.add_child(root)
	var p := UiTheme.panel("Card")
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = -260
	p.offset_right = 260
	p.offset_bottom = -150
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.modulate.a = 0.0
	root.add_child(p)
	var v := UiTheme.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var k := UiTheme.label("SCRATCHED ON A SLATE", "Subheading")
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(k)
	_card_body = UiTheme.label("", "Italic", true)
	_card_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_body.add_theme_font_size_override("font_size", 19)
	_card_body.add_theme_color_override("font_color", UiTheme.C.ivory)
	v.add_child(_card_body)
	_card_sign = UiTheme.label("", "Muted", true)
	_card_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_card_sign)

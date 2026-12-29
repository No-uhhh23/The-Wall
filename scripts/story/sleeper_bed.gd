extends Node3D
## Where one of those who don't wake lies (LongSleep): a low bier in the Shrine's own stone, a mattress and a pillow, a
## blanket that rises with their breath, their hands folded over it, and what somebody has put beside them
## (LongSleep.VIGIL tells of it). Built in the frame of a bed: head at -Z.
## Preload it: const SleeperBed := preload("res://scripts/story/sleeper_bed.gd")

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Masonry := preload("res://scripts/outpost/town/masonry.gd")
const Shrine := preload("res://scripts/outpost/town/shrine.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const Pieces := preload("res://scripts/outpost/town/room_pieces.gd")
const Wares := preload("res://scripts/outpost/town/town_wares.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const VrmFace := preload("res://scripts/characters/vrm_face.gd")

const LEDGE := 0.40            # the top of the stone
const BED := 0.545             # the top of the mattress
const WIDE := 1.36
const LONG := 2.56
const SEAT := Vector3(-1.34, 0, -0.42)       # where you sit down beside them
const REST := 1.5              # s between two looks after them, and how many frames one takes
const LOOK_AFTER := 3
const NEAR := 24.0             # m: from here on they breathe
## On the back, both hands folded on the blanket.
const LIE := {
	"spine": Vector3(0.0, 0, 0), "chest": Vector3(-0.04, 0, 0), "head": Vector3(-0.16, 0.0, 0.0),
	"thigh_l": Vector3(1.52, 0, -0.02), "thigh_r": Vector3(1.52, 0, 0.02), "knee_l": Vector3(-0.04, 0, 0), "knee_r": Vector3(-0.04, 0, 0),
	"shoulder_l": Vector3(0.12, -0.85, -0.2), "shoulder_r": Vector3(0.14, 0.95, 0.2), "elbow_l": Vector3(1.22, 0, 0), "elbow_r": Vector3(1.0, 0, 0),
	"hand_l": Vector3(0.12, 0, 0), "hand_r": Vector3(0.12, 0, 0),
}
## Kes: both hands in plain sight.
const LIE_OPEN := {"shoulder_l": Vector3(0.18, 0, -0.34), "shoulder_r": Vector3(0.18, 0, 0.34), "elbow_l": Vector3(0.35, 0, 0), "elbow_r": Vector3(0.35, 0, 0)}

var key := ""
var body: Adventurer
var _blanket: Node3D
var _watch: Node3D
var _look_t := 0.0
var close := false             # you sit beside them
var _deep := 0.0
var _near := true
var _moment := 90
var _awake := true             # their driver runs


## Comes back when all of it stands. `watch`: whose nearness lets them breathe.
func build(p_key: String, watch: Node3D) -> void:
	key = p_key
	_watch = watch
	set_process(false)
	_stone()
	await Pace.rest("sleeper: stone")
	_linen()
	await Pace.rest("sleeper: linen")
	_candles()
	await Pace.next("sleeper: things")
	if not is_inside_tree():
		return
	await _lay_down()
	_look_t = REST + 0.21 * get_index()
	set_process(true)


func _stone() -> void:
	var m := Masonry.new(31 + absi(key.hash()) % 40)
	m.block(Transform3D(Basis(), Vector3(0, 0.03, 0)), Vector3(WIDE + 0.16, 0.12, LONG + 0.16), 0.03, 0.01)
	for z: float in [-0.80, 0.80]:       # two carved piers, and room between them
		m.block(Transform3D(Basis(), Vector3(0, 0.19, z)), Vector3(WIDE - 0.16, 0.22, 0.56), 0.025)
		for sx: float in [-1.0, 1.0]:      # the Shrine's crystal on each, in relief
			for k in 3:
				var tall: float = [0.13, 0.09, 0.09][k]
				var at := Vector3(sx * (WIDE * 0.5 - 0.075), 0.19 - 0.012 * absi(k - 1) * (1 if k > 0 else 0), z + [0.0, -0.13, 0.13][k])
				m.block(Transform3D(Basis(Vector3.RIGHT, PI * 0.25), at), Vector3(0.035, tall, tall), 0.012, 0.002)
	for ez: float in [-1.0, 1.0]:
		m.block(Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(0, 0.19, ez * (0.80 + 0.285))), Vector3(0.14, 0.14, 0.035), 0.012, 0.002)
	m.block(Transform3D(Basis(), Vector3(0, 0.345, 0)), Vector3(WIDE, 0.11, LONG), 0.035, 0.007)
	m.commit(self, "Bier", Shrine._stone(0.03, -1.0))
	var solid := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDE, 0.8, LONG)
	shape.shape = box
	shape.position.y = 0.4
	solid.name = "Stone"       # (Bedside)
	solid.add_child(shape)
	add_child(solid)


func _linen() -> void:
	var tm := TownMesh.new()
	J.cushion(tm, Vector3(0, 0.47, 0.05), Vector3(0.94, 0.16, 2.22), "cloth_bed", 4, 0.16, 20, 8)
	tm.push(Transform3D(Basis.from_euler(Vector3(0.14, 0, 0)), Vector3(0, 0.60, -0.80)))
	J.cushion(tm, Vector3.ZERO, Vector3(0.62, 0.16, 0.40), "cloth_bed", 7, 0.42, 18, 8)
	tm.pop()
	TownFurniture.stool(tm, SEAT)
	_things(tm)
	tm.commit(self, "Linen")
	_blanket = Node3D.new()
	_blanket.name = "Blanket"
	add_child(_blanket)
	var q := TownMesh.new()
	Pieces.quilt(q, 1.26, 1.26, absi(key.hash()) % 16 * 3 + maxi(PeopleRoster.REGULARS.keys().find(key), 0) % 3, _cover)
	q.commit(_blanket, "Quilt")


## Where the quilt lies, from under their hands to the feet: over them and the mattress, and down to the stone.
func _cover(u: float, v: float) -> Vector3:
	var broad := 1.14 if key == "grenn" else 1.0
	var s := (u - 0.5) * 2.0
	var z := lerpf(-0.02, 1.26, v)
	var x := s * 0.62
	var high := (0.33 * broad - 0.10 * exp(-pow((z - 0.45) / 0.28, 2.0))) * smoothstep(1.265, 1.17, z)
	var y := BED + 0.02 + high * exp(-pow(absf(x) / (lerpf(0.36, 0.27, v) * broad), 3.0))
	y += (0.010 * sin(z * 10.0 + x * 8.0) + 0.008 * sin(x * 25.0 - z * 5.0)) * smoothstep(0.0, 0.12, minf(u, 1.0 - u))
	var over := smoothstep(0.76, 1.0, absf(s))      # over the side of the mattress
	x = signf(s) * minf(absf(x), 0.475 + 0.035 * over + 0.008 * sin(z * 21.0))
	return Vector3(x, lerpf(y, LEDGE + 0.012, over), z)


## What lies beside them, and what somebody brought.
func _things(tm: TownMesh) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = key.hash()
	var side := WIDE * 0.5 - 0.09       # the ledge beside the mattress
	match key:
		"pell":
			Wares.lute(tm, Vector3(0.90, 0.0, -0.62), 90.0, 18.0)
		"tam":
			tm.push(Transform3D(Basis.from_scale(Vector3.ONE * 0.62), Vector3(-0.42, 0.09, 0.0)))
			Wares.backpack(tm, Vector3.ZERO, -90.0, r)
			tm.pop()
		"madge":
			for c: Array in [[-0.55, 0.02], [-0.42, 0.10], [-0.30, 0.0]]:
				Wares.coins(tm, Vector3(-side + float(c[1]) * 0.4, LEDGE, c[0]), r, 1)
		"jory":
			tm.push(Transform3D(Basis.from_scale(Vector3.ONE * 0.62), Vector3(-0.98, 0.0, 0.55)))
			Wares.pelt(tm, Vector3.ZERO, 20.0, "fur", 1.0, r)
			tm.pop()
		"dorran":
			Wares.helmet(tm, Vector3(-side + 0.02, LEDGE, 0.55), 90.0)
		"ardan":
			Wares.boots(tm, Vector3(0.05, 0.0, LONG * 0.5 + 0.24), 180.0)
		"wren":                             # her last map, held the right way up
			tm.push(Transform3D(Basis.from_euler(Vector3(-PI * 0.5 + 0.16, 0, 0)), Vector3(0, BED + 0.368, 0.11)))
			Stall.chart(tm, Vector3.ZERO, Vector2(0.44, 0.32), r)
			tm.pop()
			Wares.scroll(tm, Vector3(-side, LEDGE + 0.03, -0.1), 80.0, 0.34)
		"kes":
			tm.push(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-side, LEDGE + 0.012, -0.2)))
			Wares.key_ring(tm, Vector3.ZERO, 0.0)
			tm.pop()
		"ottoline":
			Wares.vase_flowers(tm, Vector3(-side, LEDGE, -0.86), r)
		"mordecai":
			tm.push(Transform3D(Basis.from_scale(Vector3.ONE * 0.6), Vector3(-side, LEDGE, 0.35)))
			Wares.cushion_relic(tm, Vector3.ZERO, "skull", r)
			tm.pop()
		"grenn":
			Wares.axe(tm, Vector3(-side, LEDGE + 0.03, 0.45), 0.0, Vector3(-90, 0, 0), 0.9)
		"seraphine":
			Wares.sword(tm, Vector3(-side, LEDGE + 0.03, 0.45), 0.0, Vector3(-90, 0, 0), 0.95)


func _candles() -> void:
	var tm := TownMesh.new()
	for s: Array in [[-0.55, -1.32, 0.24], [0.48, -1.36, 0.17], [0.62, -1.26, 0.30], [0.60, 1.30, 0.15]]:
		Wares.candle(tm, Vector3(s[0], 0.0, s[1]), s[2], false)
	tm.commit(self, "Candles", false)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.72, 0.4)
	light.light_energy = 0.8
	light.omni_range = 3.4
	light.position = Vector3(0.1, 0.95, -1.15)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 36.0
	light.distance_fade_length = 8.0
	add_child(light)


func _lay_down() -> void:
	var i := PeopleRoster.info(key)
	body = load("res://scenes/characters/npc.tscn").instantiate()
	body.display_name = i.name
	body.class_id = i.cls
	body.sex = i.sex
	body.composed = true
	body.position = Vector3(0, BED - 0.05, 0)
	body.rotation.y = PI
	body.built_in_steps = true
	body.visible = false
	add_child(body)
	body.set_physics_process(false)       # at once: the bed would push them off itself
	var col := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.disabled = true
	await Pace.next("sleeper: made")
	if not is_instance_valid(body) or not body.is_inside_tree():
		return
	await body.look.build_in_steps()
	if not is_instance_valid(body) or not body.is_inside_tree():
		return
	body.remove_from_group("damageable")
	Wardrobe.regular(body, key)
	await Pace.next("sleeper: body")
	if not is_instance_valid(body) or not body.is_inside_tree():
		return
	var d: PoseDriver = body.look.get_driver()
	if d:
		d.lie = LIE.merged(LIE_OPEN, true) if key == "kes" else LIE
		d.begin_wake(true)
	(body.get_node("NameLabel") as Node3D).position = Vector3(0, 0.45, 0.80)       # over the pillow
	body.visible = true
	body.reset_physics_interpolation()


## They breathe while somebody is near enough to see it. A whole body worked out every frame is dear, and six of them
## lie here: so the one you sit with is worked out like anyone (`close`), and the others are looked after for a moment
## now and then, and rise and sink a little between.
func _process(delta: float) -> void:
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = REST
		_near = not is_instance_valid(_watch) or _watch.global_position.distance_to(global_position) < NEAR
		_moment = LOOK_AFTER if _near else 0
		shut_eyes(body)                    # their face is a new one each time they change clothes
	var wake := _near and (close or _moment > 0)
	_moment -= 1
	if wake != _awake:
		_awake = wake
		body.process_mode = Node.PROCESS_MODE_INHERIT if wake else Node.PROCESS_MODE_DISABLED
	if not _near:
		return
	if not close and _deep == 0.0 and (Engine.get_process_frames() + get_index()) % 8 != 0:
		return                             # a tenth of a millimetre a step: nobody sees it, and moving a body is dear
	_deep = move_toward(_deep, 1.0 if close else 0.0, delta * 0.5)
	var d: Node = body.look.get_driver()
	if d:
		d.lie_breath = 0.012 * _deep
	var breath := sin(Time.get_ticks_msec() * 0.0013)      # PoseDriver._do_bed's
	_blanket.position.y = 0.006 + breath * 0.006
	body.position.y = BED - 0.05 + breath * 0.004 * (1.0 - _deep)


static func shut_eyes(who: Adventurer) -> void:
	var f := VrmFace.of(who)
	if f and not f.shut:
		f.shut = true
		f.tick(1.0)

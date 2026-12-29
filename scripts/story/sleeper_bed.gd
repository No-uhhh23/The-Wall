extends Node3D
## Where one of those who don't wake lies (LongSleep): a low bier in the Shrine's own stone, a mattress and a pillow, a
## blanket that rises with their breath, their hands folded over it, and what somebody has put beside them
## (LongSleep.VIGIL tells of it). Built in the frame of a bed: head at -Z.
## Preload it: const SleeperBed := preload("res://scripts/story/sleeper_bed.gd")

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Masonry := preload("res://scripts/outpost/town/masonry.gd")
const Shrine := preload("res://scripts/outpost/town/shrine.gd")
const Mats := preload("res://scripts/outpost/town/town_mats.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const Pieces := preload("res://scripts/outpost/town/room_pieces.gd")
const Arms := preload("res://scripts/story/sleeper_arms.gd")
const Wares := preload("res://scripts/outpost/town/town_wares.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const VrmFace := preload("res://scripts/characters/vrm_face.gd")

const LEDGE := 0.40            # the top of the stone
const BED := 0.545             # the top of the mattress
const WIDE := 1.36
const LONG := 2.56
## Worn quilts: a border, two cloths, and the oat they were eked out with.
const STUFFS := [["cloth_deep_slate", "cloth_deep_brown", "cloth_deep_slate", "cloth_oat", "cloth_deep_brown"], ["cloth_deep_brown", "cloth_deep_moss", "cloth_oat", "cloth_deep_moss", "cloth_deep_brown"],
	["cloth_deep_moss", "cloth_deep_slate", "cloth_deep_moss", "cloth_oat", "cloth_deep_slate"], ["cloth_deep_wine", "cloth_deep_brown", "cloth_oat", "cloth_deep_wine", "cloth_deep_brown"],
	["cloth_deep_slate", "cloth_deep_rust", "cloth_oat", "cloth_deep_slate", "cloth_deep_rust"]]
const QUILT_FROM := -0.20
const LEGS := [0.735, 0.722, 0.712, 0.708, 0.704, 0.690, 0.668, 0.656, 0.694, 0.704, 0.690, 0.66]      # the quilt over legs and feet, every 10 cm from z = 0.20
const SEAT := Vector3(-1.34, 0, -0.42)       # where you sit down beside them
const REST := 1.5              # s between two looks after them, and how many frames one takes
const LOOK_AFTER := 3
## Sleeves are wide stiff tubes, and from the foot of the bed you look right into them: how wide each one's are at the
## wrist, and the lining that closes round it.
const CUFFS := {"tam": [0.037, "cloth_brown"], "madge": [0.043, "cloth_deep_wine"], "mordecai": [0.044, "cloth_purple"], "ottoline": [0.040, "cloth_deep_brown"],
	"jory": [0.036, "cloth_brown"], "wren": [0.031, "cloth_purple"], "pell": [0.036, "cloth_deep_brown"], "dorran": [0.034, "cloth_deep_slate"]}
const SLIM := {"madge": 0.84, "mordecai": 0.84, "ottoline": 0.84, "tam": 0.90, "wren": 0.62}
const LEATHER := [0.034, "cloth_deep_brown"]
const NEAR := 24.0             # m: from here on they breathe
## On the back. The arms are each one's own (SleeperArms).
const LIE := {
	"spine": Vector3(0.0, 0, 0), "chest": Vector3(-0.04, 0, 0), "head": Vector3(-0.16, 0.0, 0.0),
	"thigh_l": Vector3(1.52, 0, -0.02), "thigh_r": Vector3(1.52, 0, 0.02), "knee_l": Vector3(-0.04, 0, 0), "knee_r": Vector3(-0.04, 0, 0),
}

var key := ""
var body: Adventurer
var _blanket: Node3D
var _watch: Node3D
var _look_t := 0.0
var tops: Array = [0.86, 0.86, 0.86, 0.86, 0.84, 0.80, 0.78, 0.78, 0.76, 0.75, 0.74, 0.73, 0.74, 0.78, 0.80]      # SleeperArms
var arms := {}
var close := false             # you sit beside them
var _deep := 0.0
var _near := true
var _moment := 90
var _awake := true             # their driver runs


## Comes back when all of it stands. `watch`: whose nearness lets them breathe.
func build(p_key: String, watch: Node3D) -> void:
	key = p_key
	arms = Arms.OF.get(key, {})
	tops = arms.get("tops", tops)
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
	var n := maxi(PeopleRoster.REGULARS.keys().find(key), 0)
	Pieces.quilt(q, 1.26, 1.40, absi(key.hash()) % 16 * 3, _cover, STUFFS[n % STUFFS.size()])
	q.commit(_blanket, "Quilt")
	var on := TownMesh.new()
	var flat := Basis(Vector3.RIGHT, -PI * 0.5)
	if key == "wren":                    # her last map under her hands, the right way up for her
		Stall.chart(on, Vector3.ZERO, Vector2(0.40, 0.30), J.dice(5), false)
		_spread(on, Transform3D(Basis(Vector3.UP, PI) * flat * Basis.from_scale(Vector3(1, 1, 0.4)), Vector3(0.0, 0.014, 0.17)))
	elif key == "jory":                  # the dog's place, at his feet
		Stall.hide(on, Transform3D.IDENTITY, 0.80, "fur", J.dice(3))
		_spread(on, Transform3D(Basis(Vector3.UP, 0.5) * flat, Vector3(0.04, 0.016, 0.66)))


## Lays a flat thing on the quilt, following it.
func _spread(tm: TownMesh, at: Transform3D) -> void:
	var made := Node3D.new()
	tm.commit(made, "OnQuilt")
	for mi: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		var laid := ArrayMesh.new()
		for k in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(k)
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var lift := 0.010 if k > 0 and key == "wren" else 0.0      # the ink stays on top of the paper
			for n in points.size():
				var p := at * (mi.transform * points[n])
				points[n] = p + Vector3(0, quilt_at(p.x, p.z).y + lift, 0)
			a[Mesh.ARRAY_VERTEX] = points
			for slot: int in [Mesh.ARRAY_NORMAL]:
				var turned: PackedVector3Array = a[slot]
				for n in turned.size():
					turned[n] = at.basis * turned[n]
				a[slot] = turned
			laid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			laid.surface_set_material(k, mi.mesh.surface_get_material(k))
		var on := MeshInstance3D.new()
		on.mesh = laid
		on.material_override = mi.material_override
		_blanket.add_child(on)
	made.free()


## Where the quilt lies, from under their hands to the feet: over them and the mattress, and down to the stone.
func _cover(u: float, v: float) -> Vector3:
	var s := (u - 0.5) * 2.0
	var z := lerpf(QUILT_FROM, 1.272, v)
	var side := smoothstep(0.76, 1.0, absf(s))
	var over := maxf(side, smoothstep(1.235, 1.272, z))      # over the side of the mattress, and its foot
	var x := signf(s) * minf(absf(s * 0.62), 0.475 + 0.035 * side + 0.008 * sin(z * 21.0))
	var ruck := (0.010 * sin(z * 10.0 + x * 8.0) + 0.008 * sin(x * 25.0 - z * 5.0)) * smoothstep(0.0, 0.12, minf(u, 1.0 - u)) * (smoothstep(0.12, 0.40, z) if key != "wren" else smoothstep(0.36, 0.60, z))      # (her map lies flat)
	return Vector3(x, lerpf(quilt_at(x, z).y + ruck, LEDGE + 0.012, over), z)


## The quilt over the body itself, without its rucks. Over the belly it follows them (`tops`); below that everyone gets the
## same quiet shape of two legs and two feet, for nothing is drawn down there (`_only_what_shows`).
func quilt_at(x: float, z: float) -> Vector3:
	var k := clampf((z + 0.2) / 0.1, 0.0, 14.0)
	var i := int(k)
	var top := cubic_interpolate(_top(i), _top(i + 1), _top(i - 1), _top(i + 2), k - i) + 0.012
	var legs := smoothstep(0.10, 0.55, z)
	var wide := lerpf(0.385, 0.265, legs) * (1.08 if key == "grenn" else 1.0)
	var high := maxf(top - BED - 0.02, 0.0) * smoothstep(1.272, 1.20, z) * (1.0 - 0.17 * legs * exp(-pow(x / 0.055, 2.0)))
	return Vector3(x, BED + 0.02 + high * exp(-pow(absf(x) / wide, 3.4)), z)


func _top(i: int) -> float:
	return tops[maxi(i, 0)] if i < tops.size() else LEGS[mini(i - tops.size(), LEGS.size() - 1)]


func quilt_up(x: float, z: float) -> Vector3:
	var e := 0.03
	return (quilt_at(x, z + e) - quilt_at(x, z - e)).cross(quilt_at(x + e, z) - quilt_at(x - e, z)).normalized()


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
		"dorran":
			Wares.helmet(tm, Vector3(-side + 0.02, LEDGE, 0.55), 90.0)
		"ardan":
			Wares.boots(tm, Vector3(0.05, 0.0, LONG * 0.5 + 0.24), 180.0)
		"wren":                             # her last map, held the right way up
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
	body.position = Vector3(0, BED - 0.097, -0.048)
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
		d.lie = LIE.merged(arms, true)
		d.lie.erase("tops")
		d.begin_wake(true)
	_only_what_shows()
	_cuffs()
	(body.get_node("NameLabel") as Node3D).position = Vector3(0, 0.45, 0.80)       # over the pillow
	body.visible = true
	body.reset_physics_interpolation()


## Nobody sees them below the waist: legs, skirts and coat tails shrink away under the quilt, so nothing comes through it.
## And hands that rest lie nearly flat.
func _only_what_shows() -> void:
	var vb: Node = body.look.get_node_or_null("VrmBody")
	for model: String in ["VrmBody", "VrmHair"]:
		if body.look.has_node(model):
			body.look.get_node(model).lies = true
	for slot: String in ["thigh_l", "thigh_r"]:
		(body.look.get_slot(slot) as Node3D).scale = Vector3.ONE * 0.02
		if vb and vb.skel:
			vb.skel.set_bone_pose_scale(vb.bone_of(slot), Vector3.ONE * 0.02)
	var cloak := body.look.find_child("Cloak", true, false) as Node3D
	if cloak:
		cloak.hide()
	var clothes: Node = body.look.get_node("Rig/Skeleton")
	clothes.child_entered_tree.connect(func(_n: Node) -> void: _draw_in.call_deferred(clothes))      # (armour is put on over some frames)
	_draw_in(clothes)
	if vb == null or vb.skel == null:
		return
	for slot: String in ["hand_l", "hand_r"]:
		for f: int in vb.skel.get_bone_children(vb.bone_of(slot)):
			while not vb.skel.get_bone_name(f).contains("Thumb"):
				var rest: Quaternion = vb.skel.get_bone_rest(f).basis.get_rotation_quaternion()
				vb.skel.set_bone_pose_rotation(f, vb.skel.get_bone_pose_rotation(f).slerp(rest, 0.65))
				if vb.skel.get_bone_children(f).is_empty():
					break
				f = vb.skel.get_bone_children(f)[0]


## Coats hang stiffly from the hips: that part is drawn in to the waist, trousers and boots stay off.
## Wide sleeves lie close round the wrist.
func _draw_in(clothes: Node) -> void:
	var slim: float = SLIM.get(key, 1.0)
	for m: MeshInstance3D in clothes.find_children("*", "MeshInstance3D", true, false):
		var holder: Node = m.get_parent()
		if holder.name.contains("_legs") or holder.name.contains("_feet"):
			(holder as Node3D).hide()
		elif m.skin and not holder.name.contains("_hands") and not m.has_meta("drawn_in"):
			var skin: Skin = m.skin.duplicate()
			for i in skin.get_bind_count():
				if skin.get_bind_bone(i) == 0 or skin.get_bind_name(i) == &"hips":
					skin.set_bind_pose(i, Transform3D(Basis.from_scale(Vector3(0.75, 0.10, 0.55)), Vector3.ZERO) * skin.get_bind_pose(i))
				elif slim < 1.0 and (skin.get_bind_name(i) if skin.get_bind_bone(i) < 0 else _bone_name(m, skin.get_bind_bone(i))).begins_with("elbow_"):
					skin.set_bind_pose(i, Transform3D(Basis.from_scale(Vector3(slim, 1.0, slim)), Vector3.ZERO) * skin.get_bind_pose(i))
			m.skin = skin
			m.set_meta("drawn_in", true)
			body.look._hanging.erase(m)        # and it lies still: the swinging cloth would look for legs and a floor
			for hold: String in ["cloth_sway", "cloth_hem", "cloth_hip_l", "cloth_hip_r", "cloth_strap_a"]:
				m.set_instance_shader_parameter(hold, Vector4.ZERO)
			m.set_instance_shader_parameter("cloth_body", Vector4(0, 1, 0, -1000))


func _bone_name(m: MeshInstance3D, bone: int) -> String:
	return (m.get_node(m.skeleton) as Skeleton3D).get_bone_name(bone)


func _cuffs() -> void:
	var how: Array = CUFFS.get(key, LEATHER).duplicate()
	how[0] *= SLIM.get(key, 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [Vector2(how[0], -0.005), Vector2(how[0] * 0.9, -0.012), Vector2(0.026, -0.019), Vector2(0.014, -0.022), Vector2(0.0, -0.023)]     # inwards, round the wrist
	for j in rings.size():
		for i in 21:
			var round_ := Vector3(cos(TAU * i / 20.0), 0, sin(TAU * i / 20.0))
			var slope: Vector2 = rings[mini(j + 1, 4)] - rings[maxi(j - 1, 0)]
			st.set_normal((round_ * slope.y - Vector3.UP * slope.x).normalized())
			st.set_uv(Vector2(0.4 + 0.004 * i, 0.4 + 0.02 * j))       # the middle of the cloth: no trim
			st.add_vertex(round_ * rings[j].x + Vector3.UP * rings[j].y)
	for j in rings.size() - 1:
		for i in 20:
			var k := j * 21 + i
			for n: int in [k, k + 1, k + 21, k + 1, k + 22, k + 21]:
				st.add_index(n)
	st.set_material(Mats.get_mat(how[1]))
	var cuff := st.commit()
	for side: String in ["l", "r"]:
		var arm: Node3D = body.look.get_slot("elbow_" + side)
		var hand: Vector3 = arm.to_local((body.look.get_slot("hand_" + side) as Node3D).global_position)
		var on := MeshInstance3D.new()
		on.name = "Cuff"
		on.mesh = cuff
		on.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		on.visibility_range_end = 14.0
		arm.add_child(on)
		on.transform = Transform3D(Basis(Quaternion(Vector3.UP, hand.normalized())), hand)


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
	elif _moment > 0:
		shut_eyes(body)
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
	if f and not (f.shut and f._now.get("Fcl_EYE_Close", 0.0) == 1.0):
		f.shut = true
		f.tick(1.0)

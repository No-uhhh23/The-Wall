class_name UnfallenCrest
extends Node3D
## The way up and the top of the Unfallen, and what hangs under its curl.
## From the stone palm a current still climbs, through the wave, past what
## it carried, to a hollow in the crest where one house stands with its lamp lit
## and its table laid. From there one sees both lands. One can ride back down,
## or step off: nothing falls fast near the wave.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Foley := preload("res://scripts/polish/foley.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const RIDE_SECONDS := 17.0
const TOP := Unfallen.CREST
## Middle of the way up (tools/unfallen/inside.py shaft_path).
const WAY: Array[Vector3] = [
	Vector3(0.0, 262.0, -190.0), Vector3(0.3, 288.1, -191.0), Vector3(6.5, 337.3, -210.0), Vector3(14.2, 380.4, -205.2),
	Vector3(24.1, 423.9, -197.9), Vector3(35.9, 467.4, -186.8), Vector3(49.4, 510.9, -173.1), Vector3(64.5, 554.3, -158.2),
	Vector3(81.0, 597.8, -144.0), Vector3(98.7, 641.3, -131.5), Vector3(117.5, 684.8, -118.2), Vector3(137.2, 728.3, -105.2),
	Vector3(157.6, 771.7, -92.8), Vector3(178.4, 815.2, -83.5), Vector3(199.3, 858.7, -75.1), Vector3(219.9, 902.2, -66.9),
	Vector3(241.2, 945.7, -57.3), Vector3(264.2, 989.1, -45.5), Vector3(288.5, 1032.6, -29.6), Vector3(313.5, 1076.1, 3.9),
	Vector3(338.4, 1119.6, 41.1), Vector3(360.9, 1162.4, 67.4), Vector3(407.5, 1216.2, 73.9), Vector3(409.8, 1280.0, 74.1)]
## Where the current starts, in the palm, and where it lets go on the crest.
const FOOT := Vector3(-2.0, 209.6, -190.0)
const LANDING := Vector3(409.8, 1282.4, 81.0)
## The drops that hang over the way in: [local place, size, what is in it, theme, tier]
const DROPS := [
	[Vector3(-9.0, 1.9, 92.0), 1.5, "lantern", "vale", 1], [Vector3(14.0, 2.1, 104.0), 1.7, "book", "highlands", 2],
	[Vector3(-21.0, 2.3, 70.0), 1.9, "lute", "deepwood", 2], [Vector3(24.0, 1.8, 74.0), 1.4, "loaf", "vale", 1],
	[Vector3(-36.0, 2.0, 108.0), 1.6, "boots", "badlands", 2], [Vector3(38.0, 2.4, 118.0), 2.0, "helmet", "ashen", 3],
	[Vector3(-13.0, 2.2, 134.0), 1.8, "scale", "shimmer", 3], [Vector3(9.0, 1.7, 141.0), 1.3, "apple", "mire", 1],
	[Vector3(-52.0, 2.2, 88.0), 1.8, "strongbox", "frost", 3]]

var wave: Unfallen
var rng := RandomNumberGenerator.new()
var riding := false
var _curve := Curve3D.new()
var _light: ShaderMaterial
var _passage: Node3D


func build() -> void:
	rng.seed = 1271
	_curve.add_point(FOOT + Vector3(0, 0.6, 0))
	for p in [Vector3(-1, 232, -190)] + WAY:
		_curve.add_point(p)
	_curve.add_point(TOP + Vector3(0, 6.5, 0))
	_curve.add_point(LANDING)
	# Smooth through every point.
	for i in range(1, _curve.point_count - 1):
		var t := (_curve.get_point_position(i + 1) - _curve.get_point_position(i - 1)) / 6.0
		_curve.set_point_in(i, -t)
		_curve.set_point_out(i, t)
	_light = ShaderMaterial.new()
	_light.shader = load("res://art/shaders/unfallen_light.gdshader")
	_light.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	wave.lights.append(_light)
	await _way_up()
	(wave.hall as UnfallenHall)._out_of_the_sun(self)
	await _top()
	await _under_the_curl()


func _exit_tree() -> void:
	if wave:
		wave.lights.erase(_light)


# --- the current ----------------------------------------------------------------------

func _way_up() -> void:
	_passage = Node3D.new()        # closed on all sides: only there while somebody rides
	_passage.name = "Passage"
	_passage.visible = false
	add_child(_passage)
	var m := MeshInstance3D.new()
	m.name = "Shaft"
	m.mesh = await wave._loaded("shaft.res")
	m.material_override = wave.inside_material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_passage.add_child(m)
	_column(FOOT + Vector3(0, -0.8, 0), 64.0, 2.6, 5.5, 0.55)
	_spot("Up", FOOT + Vector3(0, 1.0, 0), 4.2, "Step into the light", func() -> void: ride(false))
	# What it still carries past you, beside the way.
	var bodies: Array = []
	for n: String in ["Bakery", "Weaver", "Inn", "Mapmaker"]:
		var house := wave.hall.get_node_or_null(n)
		if house and house.get_node_or_null("Mesh"):
			bodies.append((house.get_node("Mesh") as MeshInstance3D).mesh)
	var length := _curve.get_baked_length()
	var i := 0
	var at := 130.0
	while at < length - 190.0 and not bodies.is_empty():
		var a := rng.randf() * TAU
		var house := MeshInstance3D.new()
		house.name = "Carried%d" % i
		house.mesh = bodies[i % bodies.size()]
		house.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		house.position = _curve.sample_baked(at) + Vector3(cos(a), 0, sin(a)) * rng.randf_range(17.0, 23.0)
		house.basis = Basis(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf_range(0.3, 2.4))
		_passage.add_child(house)
		at += rng.randf_range(62.0, 96.0)
		i += 1
	var tm := TownMesh.new()
	at = 105.0
	while at < length - 120.0:
		var a := rng.randf() * TAU
		tm.push_at(_curve.sample_baked(at) + Vector3(cos(a), 0, sin(a)) * rng.randf_range(7.0, 13.0), rng.randf() * 360.0, Vector3(rng.randf() * 360.0, 0, rng.randf() * 360.0))
		match rng.randi() % 6:
			0: TownDetails.cart_wheel(tm, Vector3.ZERO, Vector3.RIGHT)
			1: TownDetails.barrels(tm, Vector3.ZERO, Vector3.RIGHT, rng)
			2: W.open_book(tm, Vector3.ZERO, 0.0, 2.2)
			3: TownProps.lamp_post(tm, Vector3.ZERO, 0.0, rng)
			4: TownProps.boulder(tm, Vector3.ZERO, Vector3(1.6, 1.2, 1.3), rng.randi(), UnfallenHall.ROCK)
			5: W.wheelbarrow(tm, Vector3.ZERO, 0.0)
		tm.pop()
		at += rng.randf_range(14.0, 26.0)
		await Pace.rest("unfallen: carried")
	tm._shapes.clear()
	await tm.commit_paced(_passage, "CarriedThings", false)
	await Pace.rest("unfallen: way up")
	for k in 7:
		var o := OmniLight3D.new()
		o.position = _curve.sample_baked(lerpf(110.0, length - 90.0, k / 6.0))
		o.light_color = Color(1.0, 0.78, 0.48)
		o.light_energy = 1.6
		o.omni_range = 78.0
		o.omni_attenuation = 0.7
		o.distance_fade_enabled = true
		o.distance_fade_begin = 260.0
		o.distance_fade_length = 60.0
		_passage.add_child(o)


## Standing light: a soft open column.
func _column(foot: Vector3, tall: float, r0: float, r1: float, strength: float) -> void:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = tall
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 36
	c.rings = 6
	var m := MeshInstance3D.new()
	m.mesh = c
	var mat := _light
	if not is_equal_approx(strength, 0.55):
		mat = _light.duplicate()
		mat.set_shader_parameter("strength", strength)
		wave.lights.append(mat)
		m.tree_exiting.connect(func() -> void: wave.lights.erase(mat))
	m.material_override = mat
	m.position = foot + Vector3(0, tall * 0.5, 0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _spot(nm: String, at: Vector3, radius: float, text: String, action: Callable) -> void:
	var s := SecretSpot.new()
	s.name = nm
	s.position = at
	s.radius = radius
	s.text = func() -> String: return "" if riding else text
	s.action = action
	add_child(s)


## Carried up (or down) the current. The camera stays the player's own.
func ride(down: bool) -> void:
	var b := wave.player as CharacterBody3D
	if riding or b == null:
		return
	riding = true
	_passage.visible = true
	b.set_physics_process(false)
	b.velocity = Vector3.ZERO
	if DisplayServer.get_name() != "headless":
		var a := AudioStreamPlayer.new()
		a.bus = Foley.bus()
		a.stream = Foley.stream("wind")
		a.pitch_scale = 0.7
		a.volume_db = -6.0
		add_child(a)
		a.play()
		get_tree().create_timer(RIDE_SECONDS, false).timeout.connect(a.queue_free)
	var length := _curve.get_baked_length()
	var t := 0.0
	var from := to_local(b.global_position)
	while t < 1.0:
		await get_tree().physics_frame
		if not is_inside_tree() or not is_instance_valid(b):
			return
		t = minf(t + get_physics_process_delta_time() / RIDE_SECONDS, 1.0)
		# Off gently, fast through the middle, set down softly.
		var k := t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
		var along := _curve.sample_baked((1.0 - k if down else k) * length, true)
		var turn := t * 9.0
		var sway := Vector3(cos(turn), 0, sin(turn)) * 1.6 * sin(PI * t)
		b.global_position = to_global(from.lerp(along + sway, smoothstep(0.0, 0.06, t)))
	b.velocity = Vector3.ZERO
	b.set_physics_process(true)
	riding = false
	_passage.visible = false
	if not down and not UnfallenFinds.told("crest"):
		UnfallenFinds.tell("crest")
		PlayerData.add_xp(320, true)
		Secrets._show_banner("Found", "The crest of the Unfallen", "One heartbeat from breaking, for three hundred years.")


# --- the top ------------------------------------------------------------------------------

## The skin of the wave under a spot of the crest.
func _on(x: float, z: float, up := 0.0) -> Vector3:
	var from := to_global(Vector3(TOP.x + x, TOP.y + 40.0, TOP.z + z))
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -80, 0), 1))
	return Vector3(TOP.x + x, (to_local(hit.position).y if not hit.is_empty() else TOP.y) + up, TOP.z + z)


func _top() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var plot := _on(-11.0, -5.0)
	var lamp_at := _on(-5.4, 2.2, -0.1)
	var barrels_at := _on(-15.5, 1.6)
	var tree_at := _on(-13.5, 4.6, -0.15)
	var made: Dictionary = await BeyondHouse.put_up(self, {"name": "HighestHouse", "pos": plot + Vector3(0, 0.12, 0), "yaw": 62.0, "w": 7.6, "d": 6.8, "floors": 1,
		"h1": 3.6, "kind": "home", "wall": "stone_warm", "roof": "thatch", "chimney": true, "porch": true, "timber": true, "flowers": true, "seed": 9012, "title": "", "stairs": false})
	if made.is_empty():
		return
	var house: Node3D = made.node
	var tm := TownMesh.new()
	# The bit of garden it came up with.
	TownProps.boulder(tm, plot + Vector3(0, -2.75, 0), Vector3(8.6, 2.6, 8.2), 5, UnfallenHall.SOIL)
	await Pace.rest("unfallen: garden")
	var lamp := TownProps.lamp_post(tm, lamp_at, 0.0, rng)
	# A table for five, laid out of doors, facing the Wall.
	var t := _on(9.0, 9.0)
	tm.push_at(t, 14.0)
	tm.box(Vector3(0, 0.76, 0), Vector3(2.5, 0.07, 1.05), "wood", Vector3.ZERO, true)
	for x: float in [-1.05, 1.05]:
		for z: float in [-0.38, 0.38]:
			tm.box(Vector3(x, 0.32, z), Vector3(0.09, 0.86, 0.09), "wood_dark", Vector3.ZERO, false)
	for i in 5:
		var x := -0.8 + (i % 3) * 0.8
		var z := 0.36 if i < 3 else -0.36
		W.plate(tm, Vector3(x, 0.80, z), ["bread", "cheese", "apple", "stew", "bread"][i], rng)
		W.goblet(tm, Vector3(x + 0.24, 0.80, z * 0.7))
	W.round_loaf(tm, Vector3(0.1, 0.80, 0.02))
	W.candle(tm, Vector3(-0.35, 0.80, 0.0), 0.2)
	for i in 5:
		if i == 1:
			continue       # one chair stands pushed back, further on
		var x := -0.8 + (i % 3) * 0.8
		_chair(tm, Vector3(x, 0, 0.95 if i < 3 else -0.95), 180.0 if i < 3 else 0.0)
	_chair(tm, Vector3(0.3, 0.05, 2.1), 24.0)
	tm.pop()
	TownDetails.barrels(tm, barrels_at, Vector3(0.4, 0, 1).normalized(), rng)
	await Pace.rest("unfallen: table")
	await tm.commit_paced(self, "Garden", true, 60.0)
	for l: Array in [[lamp, 1.8, 13.0], [t + Vector3(0, 1.6, 0), 0.9, 7.0]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = UnfallenHall.LANTERN
		o.light_energy = l[1]
		o.omni_range = l[2]
		o.distance_fade_enabled = true
		o.distance_fade_begin = 120.0
		add_child(o)
	await Pace.rest("unfallen: highest house")
	await TownProps.grow(self, [["blossom", Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3.ONE * 0.8), tree_at), Color(1.0, 0.95, 0.95)]])
	_column(TOP + Vector3(0, -0.6, 0), 9.0, 3.2, 4.6, 0.4)
	_spot("Down", TOP + Vector3(0, 0.9, 0), 3.4, "Let it carry you down", func() -> void: ride(true))
	var hall := wave.hall as UnfallenHall
	hall._loot(house, Vector3(2.6, 0.12, 2.2), "vault", 5, "royal", PI)
	hall._loot(self, _on(17.0, -9.0, 0.1), "frost", 3, "frostbound", 0.4)
	UnfallenFinds.place(self, &"unfallen_noon", t + Vector3(0.9, 0.84, 0.1), 0.3, "Take the light in the glass")


func _chair(tm: TownMesh, at: Vector3, yaw: float) -> void:
	tm.push_at(at, yaw)
	tm.box(Vector3(0, 0.45, 0), Vector3(0.46, 0.05, 0.44), "wood", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.82, -0.21), Vector3(0.44, 0.5, 0.04), "wood", Vector3(-6, 0, 0), false)
	for c: Vector3 in [Vector3(-0.19, 0.22, -0.18), Vector3(0.19, 0.22, -0.18), Vector3(-0.19, 0.22, 0.18), Vector3(0.19, 0.22, 0.18)]:
		tm.box(c, Vector3(0.05, 0.46, 0.05), "wood_dark", Vector3.ZERO, false)
	tm.pop()


# --- under the curl --------------------------------------------------------------------------

## Drops the lip threw ahead of itself, hanging at a man's height over the way
## in, each with something in it. Touch one and it lets go.
func _under_the_curl() -> void:
	var shader: Shader = load("res://art/shaders/unfallen_drop.gdshader")
	for d: Array in DROPS:
		var at: Vector3 = d[0]
		at.y += wave.ground(at.x, at.z)
		var root := Node3D.new()
		root.name = "Drop_" + String(d[2])
		root.position = at
		add_child(root)
		var tm := TownMesh.new()
		tm.push_at(Vector3.ZERO, rng.randf() * 360.0, Vector3(rng.randf_range(-25, 25), 0, rng.randf_range(-35, 35)))
		await Pace.on_worker(_held.bind(tm, String(d[2])), "unfallen: held thing")
		tm.pop()
		tm._shapes.clear()
		var thing := await tm.commit_paced(root, "Thing", false)
		var ball := SphereMesh.new()
		ball.radius = float(d[1]) * 0.5
		ball.height = float(d[1]) * 1.12
		ball.radial_segments = 28
		ball.rings = 16
		var skin := MeshInstance3D.new()
		skin.name = "Skin"
		skin.mesh = ball
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
		skin.material_override = m
		skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skin.visibility_range_end = 260.0
		root.add_child(skin)
		var cache := LootCache.spawn(root, to_global(Vector3(at.x, wave.ground(at.x, at.z) + 0.15, at.z)), d[3], d[4], 0.0, true)
		cache.set_process(false)      # opened by hand, not by walking up to it
		cache.kind = ""
		_hold(root, skin, m, thing, cache, float(d[1]))
		await Pace.rest("unfallen: drop")
	await Pace.rest("unfallen: drops")


func _held(tm: TownMesh, what: String) -> void:
	match what:
		"lantern": W.candle_stand(tm, Vector3(0, -0.6, 0), 1.1)
		"book": W.open_book(tm, Vector3.ZERO, 0.0, 2.0)
		"lute": W.lute(tm, Vector3(0, -0.4, 0), 0.0)
		"loaf": W.basket(tm, Vector3(0, -0.2, 0), "bread", rng, 1.3)
		"boots": W.boots(tm, Vector3(0, -0.2, 0), 0.0)
		"helmet": W.helmet(tm, Vector3(0, -0.15, 0), 0.0, "steel", "cloth_red")
		"scale": W.balance_scale(tm, Vector3(0, -0.3, 0), 1.7)
		"apple": W.basket(tm, Vector3(0, -0.2, 0), "apple", rng, 1.1)
		"strongbox": W.strongbox(tm, Vector3(0, -0.2, 0), 0.0, 1.2)


func _hold(root: Node3D, skin: MeshInstance3D, m: ShaderMaterial, thing: Node3D, cache: LootCache, size: float) -> void:
	var s := SecretSpot.new()
	s.name = "Touch"
	s.radius = size * 0.5 + 1.5
	root.add_child(s)
	s.text = func() -> String: return "" if cache.opened else "Touch the drop"
	s.action = func() -> void:
		if cache.opened:
			return
		cache.open()
		var tw := create_tween().set_parallel()
		tw.tween_method(func(k: float) -> void:
			m.set_shader_parameter("gone", k)
			skin.scale = Vector3.ONE * (1.0 + k * 0.7), 0.0, 1.0, 0.45)
		if is_instance_valid(thing):
			tw.tween_property(thing, "position:y", -root.position.y + wave.ground(root.position.x, root.position.z) + 0.2, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# Taken today already: only the thing on the ground is left.
	(func() -> void:
		if is_instance_valid(cache) and cache.opened:
			skin.visible = false
			if is_instance_valid(thing):
				thing.position.y = -root.position.y + wave.ground(root.position.x, root.position.z) + 0.2).call_deferred()

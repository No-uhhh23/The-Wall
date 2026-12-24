class_name TourProps
extends Node3D
## The few things in town that Odric's tour and the innkeeper talk about: Wat Tarrant's one boot on
## a market stall, the stone that fell off the Wall, the keys behind Ilsabet. OutpostHosts builds
## them every time the outpost loads; they stay for good.

const Wayside := preload("res://scripts/intro/climb_wayside.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const BRASS := {"base": Color(0.50, 0.36, 0.14), "deep": Color(0.13, 0.08, 0.03), "high": Color(0.86, 0.70, 0.38), "spot": Color(0.27, 0.19, 0.09), "spots": 0.6, "grain": Vector3.ONE * 70.0, "grain_amount": 0.4, "gloss": 0.6, "metal": 0.6}
const PLANK := {"base": Color(0.24, 0.155, 0.09), "deep": Color(0.07, 0.04, 0.022), "high": Color(0.38, 0.27, 0.165), "spot": Color(0.15, 0.09, 0.05), "spots": 0.5, "grain": Vector3(4.0, 60.0, 60.0), "grain_amount": 0.7, "gloss": 0.15}
const HOOKS := Vector2i(8, 4)

var hosts: OutpostHosts
## The boulder by the Wall gate, and where to stand to touch it (INF when there was no room).
var stone_at := Vector3.INF
var boot_at := Vector3.INF
var _yours: Node3D
var _shine: OmniLight3D


func build() -> void:
	var town := hosts.town()
	if town:
		_boot(town)
	await Pace.rest("tour: boot")
	_wall_stone()
	await Pace.rest("tour: stone")
	await get_tree().physics_frame
	_keys()
	refresh()


const CRATE := 0.62

## One boot, on a crate by the counter nearest to where Odric stops.
func _boot(town: TownBuilder) -> void:
	var here := hosts.spot("TourMarket")
	var best := {}
	var near := INF
	for st: Dictionary in town._stalls:
		var d := Vector2(here.x, here.z).distance_to(st.at)
		if d < near:
			near = d
			best = st
	if best.is_empty():
		return
	var plan: Dictionary = TownProps.MarketStall.PLANS[best.wares]
	var frame := Transform3D(Basis(Vector3.UP, deg_to_rad(best.yaw)), Vector3(best.at.x, town._gy(best.at.x, best.at.y), best.at.y))
	var side := signf((frame.affine_inverse() * here).x)
	# on a crate of its own beside the counter, where nobody can miss it
	var foot := frame * Vector3(side * (float(plan.w) * 0.5 + 0.62), 0.0, 1.45)
	foot.y = town._gy(foot.x, foot.z)
	var spot := foot + Vector3(0, CRATE + 0.012, 0)
	# a square of red cloth under it, a price on a string that has been changed more than once
	var tm := TownMesh.new()
	TownFurniture.crate(tm, foot, CRATE, best.yaw + side * 9.0)
	tm.push_at(spot, best.yaw + side * 14.0)
	tm.box(Vector3(0, -0.006, 0), Vector3(0.36, 0.012, 0.42), "cloth_red", Vector3(0, 6, 0), false)
	tm.tube([Vector3(0.05, 0.30, 0.03), Vector3(0.12, 0.24, 0.10), Vector3(0.13, 0.16, 0.13)], [0.003, 0.003, 0.003], "rope", 4)
	tm.box(Vector3(0.132, 0.125, 0.134), Vector3(0.075, 0.075, 0.004), "cloth_cream", Vector3(0, 38, 9), false)
	tm.pop()
	tm.commit(self, "BootCloth", false)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * CRATE
	cs.shape = box
	body.add_child(cs)
	body.position = foot + Vector3(0, CRATE * 0.5, 0)
	add_child(body)
	var boot := MeshInstance3D.new()
	boot.name = "TheBoot"
	boot.mesh = load("res://models/beyond/wonder_boot_tall.res")
	boot.material_override = Wonder.look("climb_hide", "wonder_ware", Wayside.HIDE)
	boot.transform = Transform3D(frame.basis * Basis(Vector3.UP, PI + side * 0.45), spot)
	boot.visibility_range_end = 60.0
	add_child(boot)
	boot_at = spot


## It came down one winter and nobody could shift it, so the road goes round. A pale patch at the
## height of a hand, where people have touched it.
func _wall_stone() -> void:
	var gate := hosts.spot("TourWallGate")
	var space := get_world_3d().direct_space_state
	for off: Vector3 in [Vector3(3.4, 0, 0.4), Vector3(-3.4, 0, 0.4), Vector3(4.6, 0, -1.0), Vector3(-4.6, 0, -1.0), Vector3(5.6, 0, 2.5), Vector3(-5.6, 0, 2.5)]:
		var p := gate + off
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 6, 0), p - Vector3(0, 6, 0)))
		if down.is_empty() or absf(down.position.y - gate.y) > 0.7:
			continue
		p.y = down.position.y
		var room := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 1.25
		room.shape = ball
		room.transform = Transform3D(Basis(), p + Vector3(0, 1.7, 0))
		if not space.intersect_shape(room, 1).is_empty():
			continue
		stone_at = p
		break
	if not stone_at.is_finite():
		return
	var shell := BeyondRocks.Shell.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = 88
	BeyondRocks._stone(shell, dice, 4, BeyondRocks.Cut.SPLIT, Transform3D())
	var mesh := shell.commit(ClimbScenery.rock_material(false))
	var mi := MeshInstance3D.new()
	mi.name = "WallStone"
	mi.mesh = mesh
	mi.material_override = _dark_rock()
	mi.transform = Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, 0.10).scaled(Vector3(1.35, 1.85, 1.2)), stone_at + Vector3(0, 0.42, 0))
	# where the palms have been
	var tri := mesh.generate_triangle_mesh()
	var into := mi.transform.affine_inverse()
	var from := into * (stone_at + ((gate - stone_at) * Vector3(1, 0, 1)).normalized() * 4.0 + Vector3(0, 1.25, 0))
	var met := tri.intersect_ray(from, (into * (stone_at + Vector3(0, 1.2, 0)) - from).normalized())
	if not met.is_empty():
		var palm: Vector3 = mi.transform * (met.position as Vector3)
		(mi.material_override as ShaderMaterial).set_shader_parameter("touched", Vector4(palm.x, palm.y, palm.z, 0.30))
	var chips := MultiMesh.new()      # what broke off it when it landed
	chips.transform_format = MultiMesh.TRANSFORM_3D
	chips.mesh = mesh
	chips.instance_count = 11
	for i in 11:
		var a := TAU * i / 11.0 + dice.randf_range(-0.25, 0.25)
		var far := dice.randf_range(1.15, 1.75)
		var size := dice.randf_range(0.10, 0.34)
		var at := stone_at + Vector3(cos(a) * far, size * 0.15, sin(a) * far)
		chips.set_instance_transform(i, Transform3D(Basis(Vector3(dice.randf(), 1, dice.randf()).normalized(), dice.randf() * TAU).scaled(Vector3(size, size * 0.7, size)), at))
	var litter := MultiMeshInstance3D.new()
	litter.name = "WallStoneChips"
	litter.multimesh = chips
	litter.material_override = mi.material_override
	litter.visibility_range_end = 60.0
	add_child(litter)
	mi.visibility_range_end = 150.0
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "WallStoneBody"
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_convex_shape(true, true)
	body.add_child(cs)
	add_child(body)
	var pts := (cs.shape as ConvexPolygonShape3D).points
	for i in pts.size():
		pts[i] = mi.transform * pts[i]
	(cs.shape as ConvexPolygonShape3D).points = pts


## The Wall's own colours, on the climb's stone: dark, a little violet, never quite dry.
static func _dark_rock() -> ShaderMaterial:
	var m := ClimbScenery.rock_material(false).duplicate() as ShaderMaterial
	m.set_shader_parameter("stone_a", Color(0.40, 0.365, 0.385))
	m.set_shader_parameter("stone_b", Color(0.31, 0.28, 0.315))
	m.set_shader_parameter("stone_c", Color(0.50, 0.455, 0.465))
	m.set_shader_parameter("stone_d", Color(0.25, 0.225, 0.26))
	m.set_shader_parameter("moss_amount", 0.35)
	m.set_shader_parameter("streaks", 0.9)
	return m


## Rows of hooks behind the bar. Most have a key on; the dusty ones have waited longest.
func _keys() -> void:
	var k := hosts.spot("InnkeeperSpot") + Vector3(0, 1.75, 0)
	var space := get_world_3d().direct_space_state
	var hit := {}
	var near := 1.6
	for i in 16:
		var d := Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0))
		var q := PhysicsRayQueryParameters3D.create(k, k + d * 1.6)
		for who: Node in [hosts.innkeeper, hosts.guide, hosts.player]:
			if who is CollisionObject3D:
				q.exclude += [(who as CollisionObject3D).get_rid()]
		var h := space.intersect_ray(q)
		if not h.is_empty() and absf((h.normal as Vector3).y) < 0.2 and k.distance_to(h.position) < near:
			near = k.distance_to(h.position)
			hit = h
	if hit.is_empty():
		return
	var out: Vector3 = Vector3(hit.normal.x, 0, hit.normal.z).normalized()
	var root := Node3D.new()
	root.name = "KeyWall"
	root.transform = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), k - out * (out.dot(k - (hit.position as Vector3))) + Vector3(0, 0.78, 0) + out * 0.03)
	root.position += root.basis.x * 1.0      # between the windows, over the bottles
	add_child(root)
	var dice := RandomNumberGenerator.new()
	dice.seed = 1204
	var tm := TownMesh.new()
	# a panel of four planks in a frame, a batten along the top to keep the smoke off
	for r in HOOKS.y:
		tm.box(Vector3(0, 0.33 - r * 0.22, 0.016), Vector3(1.60, 0.216, 0.032), "wood_dark" if r % 2 else "timber", Vector3(0, 0, dice.randf_range(-0.12, 0.12)), false)
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * 0.82, 0.0, 0.026), Vector3(0.075, 0.96, 0.052), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.485, 0.045), Vector3(1.80, 0.055, 0.09), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, -0.465, 0.030), Vector3(1.72, 0.050, 0.060), "wood_dark", Vector3.ZERO, false)
	tm.commit(root, "Board", false)
	var clean := TownMesh.new()
	var brass := SurfaceTool.new()
	brass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dusty := SurfaceTool.new()
	dusty.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in HOOKS.y:
		for c in HOOKS.x:
			var at := Vector3(-0.68 + c * 0.194, 0.385 - r * 0.22, 0.044)
			_hook(clean, at)
			if r == HOOKS.y - 1 and c == HOOKS.x - 1:
				_yours = Node3D.new()
				_yours.name = "YourKey"
				_yours.position = at
				root.add_child(_yours)
				var one := SurfaceTool.new()
				one.begin(Mesh.PRIMITIVE_TRIANGLES)
				_key(one, Transform3D(Basis(Vector3.BACK, 0.05), Vector3.ZERO), 1.3, dice)
				_put_mesh(_yours, one, "Key", Wonder.look("inn_brass", "wonder_ware", BRASS))
				continue
			if dice.randf() < 0.22:
				continue
			_key(dusty if dice.randf() < 0.38 else brass, Transform3D(Basis(Vector3.BACK, dice.randf_range(-0.09, 0.09)), at), dice.randf_range(1.12, 1.36), dice)
	clean.commit(root, "Hooks", false)
	_put_mesh(root, brass, "Keys", Wonder.look("inn_brass", "wonder_ware", BRASS))
	_put_mesh(root, dusty, "DustyKeys", Wonder.look("inn_brass_dusty", "wonder_ware", BRASS.merged({"base": Color(0.36, 0.33, 0.28), "high": Color(0.58, 0.55, 0.48), "spot": Color(0.44, 0.41, 0.36), "spots": 1.0, "gloss": 0.03, "metal": 0.0}, true)))


func _put_mesh(parent: Node3D, st: SurfaceTool, title: String, mat: Material) -> void:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 22.0
	parent.add_child(mi)


static func _hook(tm: TownMesh, at: Vector3) -> void:
	tm.tube([at + Vector3(0, 0.0, -0.012), at + Vector3(0, -0.004, 0.018), at + Vector3(0, 0.008, 0.030), at + Vector3(0, 0.022, 0.030)], [0.0045, 0.004, 0.0035, 0.002], "iron", 5)


## An old warded key hung by its bow: ring, collar, shank, and teeth that differ from key to key.
static func _key(st: SurfaceTool, xf: Transform3D, s: float, dice: RandomNumberGenerator) -> void:
	var z := 0.016
	var n := 14
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		_rod(st, xf, Vector3(sin(a0) * 0.020, -0.020 + cos(a0) * 0.022, z) * Vector3(s, s, 1), Vector3(sin(a1) * 0.020, -0.020 + cos(a1) * 0.022, z) * Vector3(s, s, 1), 0.0042 * s)
	_rod(st, xf, Vector3(0, -0.041, z) * Vector3(s, s, 1), Vector3(0, -0.052, z) * Vector3(s, s, 1), 0.0075 * s)
	_rod(st, xf, Vector3(0, -0.050, z) * Vector3(s, s, 1), Vector3(0, -0.128, z) * Vector3(s, s, 1), 0.0040 * s)
	for t in dice.randi_range(2, 3):
		var y := -0.122 + t * 0.013
		_rod(st, xf, Vector3(0, y, z) * Vector3(s, s, 1), Vector3(dice.randf_range(0.014, 0.027), y, z) * Vector3(s, s, 1), 0.0045 * s)


static func _rod(st: SurfaceTool, xf: Transform3D, a: Vector3, b: Vector3, r: float) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.BACK if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
	var v := d.cross(u)
	for i in 6:
		var o0 := (u * cos(TAU * i / 6.0) + v * sin(TAU * i / 6.0)) * r
		var o1 := (u * cos(TAU * (i + 1) / 6.0) + v * sin(TAU * (i + 1) / 6.0)) * r
		for p: Vector3 in [a + o0, b + o0, a + o1, a + o1, b + o0, b + o1]:
			st.add_vertex(xf * p)
		for p: Vector3 in [b, b + o1, b + o0]:
			st.add_vertex(xf * p)


## Your key is on its hook unless the night is paid for and you have it on you.
func refresh() -> void:
	if is_instance_valid(_yours):
		_yours.visible = Journey.nights_paid() <= 0


## The Shrine's crystal swings towards you like a compass needle, `f` of the way, and the light in it
## gathers on your side. It turns as it hangs, so the lean is worked out afresh each time.
func lean(heart: Node3D, to: Vector3, f: float) -> void:
	if not is_instance_valid(heart) or not heart.has_node("Gem"):
		return
	var gem := heart.get_node("Gem") as Node3D
	to = (to * Vector3(1, 0, 1)).normalized()
	var inv := heart.global_basis.inverse()
	gem.transform = Transform3D(Basis((inv * Vector3.UP.cross(to)).normalized(), 0.72 * f), inv * (to * 1.5 + Vector3.DOWN * 0.45) * f)
	if _shine == null:
		_shine = OmniLight3D.new()
		_shine.light_color = Color(0.72, 0.90, 1.0)
		_shine.omni_range = 11.0
		_shine.shadow_enabled = false
		add_child(_shine)
		var glow := Sprite3D.new()
		glow.texture = TitleCard.soft_round(Color(0.80, 0.94, 1.0), 0.9)
		glow.pixel_size = 0.0075
		glow.scale.y = 2.0
		glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_shine.add_child(glow)
	_shine.visible = f > 0.01
	_shine.global_position = heart.global_position + to * (1.0 + 2.6 * f) + Vector3.UP * 0.9 * f
	_shine.light_energy = 5.0 * f
	(_shine.get_child(0) as Sprite3D).modulate.a = 0.55 * f


## You step up to the stone and put your palm on it. It takes a moment.
func lay_a_hand(player: Adventurer) -> void:
	var to := stone_at - player.global_position
	to.y = 0.0
	var ctl := player.get_node_or_null("PlayerController")
	if ctl and "_yaw" in ctl:
		ctl._yaw = atan2(-to.x, -to.z)
	await get_tree().create_timer(0.8).timeout

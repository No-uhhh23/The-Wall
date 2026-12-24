class_name BeyondSatchels
extends Node3D
## Loot for the first quest ("A Bed for the Night"): three packs near wherever the player comes out
## of the shaft, dropped at a run, each with its owner's lantern still burning beside it. Walk up to
## one to take what is worth carrying (real PlayerData items, sold later at the Loot Exchange), and
## to read what else was in it.
##
## Only spawns while the quest still needs loot, so it is a gentle first
## crossing; mob drops and chests take over after that.

## [item id, count]. Ids from PlayerData / ItemCatalog, all kind "loot" or "map".
const FINDS := [
	[&"cinder_ore", 2], [&"frostpeak_pelt", 1], [&"map_fragment_deepwood", 1], [&"cinder_ore", 3],
]

const L := preload("res://scripts/intro/intro_lines.gd")
const Wayside := preload("res://scripts/intro/climb_wayside.gd")

var _satchels: Array = []
var _player: Node3D


func _ready() -> void:
	var step := Journey.current_step(Journey.QUEST)
	if step.is_empty() or not (step["id"] in ["cross", "loot"]):
		return
	_wait_for_player()


func _wait_for_player() -> void:
	var beyond := get_parent()
	while not ("ready_to_play" in beyond and beyond.ready_to_play and is_instance_valid(beyond.player)):
		await get_tree().create_timer(0.25).timeout
		if not is_inside_tree():
			return
	_player = beyond.player
	await get_tree().create_timer(1.0).timeout   # let terrain collision settle
	_spawn()


func _spawn() -> void:
	var finds := FINDS.duplicate()
	finds.shuffle()
	var origin := _player.global_position
	var space := get_world_3d().direct_space_state
	var base_yaw := randf() * TAU
	var words := range(L.PACK_WORDS.size())
	words.shuffle()
	for k in 3:
		var a := base_yaw + k * TAU / 3.0 + randf_range(-0.4, 0.4)
		var r := randf_range(16.0, 34.0)
		var p := origin + Vector3(sin(a) * r, 0, cos(a) * r)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 300, 0), p + Vector3(0, -300, 0))
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		_make_satchel(hit["position"], hit["normal"], finds[k], words[k])
	Notices.say("", L.PACKS_HINT, 4.5)


func _make_satchel(at: Vector3, up: Vector3, find: Array, words: int) -> void:
	var s := Node3D.new()
	s.name = "LostPack%d" % words
	add_child(s)
	var fall := randf() * TAU
	var side := up.cross(Vector3(cos(fall), 0, sin(fall))).normalized()
	s.global_transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), at)
	# the pack, on its side, its strap thrown out
	_thing(s, "pack", "pack_canvas", Wayside.CANVAS, Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, 1.36), Vector3(0.24, 0.24, 0)), 1.0)
	_thing(s, "bedroll", "climb_wool", Wayside.WOOL, Transform3D(Basis(Vector3.UP, 1.1), Vector3(-0.35, -0.40, -0.62)), 0.8)
	match words:
		0: _thing(s, "bowl", "climb_tin", Wayside.TIN, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(-0.42, 0.075, 0.30)), 0.10)
		1: _thing(s, "bottle", "climb_pewter", Wayside.PEWTER, Transform3D(Basis(Vector3.BACK, 1.5), Vector3(-0.40, 0.05, 0.32)), 1.0)
		2: _paper(s, Vector3(-0.42, 0.02, 0.26), Vector2(0.17, 0.23))
		3: _paper(s, Vector3(-0.44, 0.02, 0.30), Vector2(0.27, 0.20))
	# the lantern rolled where it liked, and has not gone out
	var lamp := Vector3(-0.72, 0.09, 0.72)
	_thing(s, "lantern", "small_iron", SmallWonder.IRON, Transform3D(Basis(Vector3.UP, 0.8) * Basis(Vector3.BACK, 1.45), lamp + Vector3(0.12, 0, 0)), 1.0)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.34)
	light.light_energy = 1.6
	light.omni_range = 6.0
	light.position = lamp + Vector3(0, 0.35, 0)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 40.0
	s.add_child(light)
	var wisp := TownFx.smoke(lamp + Vector3(0, 0.10, 0))      # its wick wants trimming, and that is how you find it
	wisp.scale = Vector3(0.62, 0.95, 0.62)
	s.add_child(wisp)
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 1.5
	halo.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_receive_shadows = true
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.0, 0.08, 0.3, 1.0])
	g.gradient.colors = PackedColorArray([Color(1.0, 0.86, 0.55, 0.95), Color(1.0, 0.70, 0.32, 0.55), Color(0.9, 0.45, 0.16, 0.13), Color(0, 0, 0, 0)])
	m.albedo_texture = g
	halo.material_override = m
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position = lamp + Vector3(0, 0.10, 0)
	s.add_child(halo)
	_satchels.append({"node": s, "id": find[0], "count": find[1], "words": words, "light": light, "halo": halo, "seed": randf() * 9.0})


func _thing(parent: Node3D, what: String, look: String, params: Dictionary, xf: Transform3D, s: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = what.to_pascal_case()
	mi.mesh = load("res://models/beyond/wonder_%s.res" % what)
	mi.material_override = Wonder.look(look, "wonder_ware", params)
	mi.transform = xf.scaled_local(Vector3.ONE * s)
	mi.visibility_range_end = 90.0
	parent.add_child(mi)


## A sheet that has been folded in four and carried a long way.
func _paper(parent: Node3D, at: Vector3, size: Vector2) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lift := func(u: float, v: float) -> Vector3:
		return Vector3((u - 0.5) * size.x, 0.012 + 0.016 * absf(u - 0.5) + 0.02 * absf(v - 0.5) * u, (v - 0.5) * size.y)
	for a in 4:
		for b in 4:
			for c: Vector2 in [Vector2(a, b), Vector2(a + 1, b), Vector2(a, b + 1), Vector2(a + 1, b), Vector2(a + 1, b + 1), Vector2(a, b + 1)]:
				st.add_vertex(lift.call(c.x / 4.0, c.y / 4.0))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Paper"
	mi.mesh = st.commit()
	mi.material_override = Wonder.look("lost_paper", "wonder_ware", {"base": Color(0.72, 0.65, 0.50), "deep": Color(0.40, 0.33, 0.22), "high": Color(0.86, 0.80, 0.66), "spot": Color(0.50, 0.42, 0.30), "spots": 0.5, "grain": Vector3.ONE * 40.0, "grain_amount": 0.3, "gloss": 0.0})
	mi.transform = Transform3D(Basis(Vector3.UP, 0.6), at)
	parent.add_child(mi)


const REACH := 2.2

func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var now := Time.get_ticks_msec() * 0.001
	for i in range(_satchels.size() - 1, -1, -1):
		var it: Dictionary = _satchels[i]
		var f: float = 0.88 + 0.12 * sin(now * 6.1 + it["seed"]) * sin(now * 2.3 + it["seed"])
		(it["light"] as OmniLight3D).light_energy = 1.6 * f
		(it["halo"] as MeshInstance3D).scale = Vector3.ONE * f
		if (it["node"] as Node3D).global_position.distance_to(_player.global_position) < REACH:
			_satchels.remove_at(i)
			_take(it)


## What is worth something goes in your bag. The rest stays, and the lantern goes out.
func _take(it: Dictionary) -> void:
	Journey.add_loot(it["id"], it["count"])
	LootFeed.took([it])
	var tw := create_tween()
	tw.tween_property(it["light"], "light_energy", 0.0, 0.8)
	tw.parallel().tween_property(it["halo"], "scale", Vector3.ONE * 0.01, 0.8)
	tw.tween_callback((it["light"] as Node).queue_free)
	tw.tween_callback((it["halo"] as Node).queue_free)
	for l: Array in L.PACK_WORDS[it["words"]]:
		Notices.say(l[0], l[1], 6.0)
	if _satchels.is_empty():
		for l: Array in L.PACKS_DONE:
			Notices.say(l[0], l[1], 5.0)

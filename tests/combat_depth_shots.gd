extends SceneTree
## Renders the combat-depth read-outs: monster attack telegraphs (ivory,
## gold, crimson) and the Exposed mark, saved to user://shots/depth_*.png.
## Needs a renderer (not --headless); decals need Forward+ / Mobile (Vulkan).
## Run: godot --audio-driver Dummy --path . --resolution 960x540 --script res://tests/combat_depth_shots.gd

const PLAYER := "res://scenes/characters/player.tscn"
const ADV := "res://scenes/characters/adventurer.tscn"

var world: Node3D
var cam: Camera3D


func _initialize() -> void:
	await process_frame
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("beyond_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120, 1, 120)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	ground.mesh = pm
	ground.material_override = load("res://art/materials/ground_grass.tres")
	floor_body.add_child(ground)
	world.add_child(floor_body)
	DirAccess.make_dir_recursive_absolute("user://shots")

	var you: Node3D = load(PLAYER).instantiate()
	you.set("class_id", "metal")
	world.add_child(you)
	you.global_position = Vector3(0, 0.1, 0)
	for n in ["PlayerController", "PlayerCombatInput"]:
		var c := you.get_node_or_null(n)
		if c:
			c.set_physics_process(false)
			c.set_process(false)
	await _frames(3)
	var hud := you.find_child("CombatHud", true, false)
	if hud:
		hud.visible = false
	cam = Camera3D.new()
	cam.fov = 50
	world.add_child(cam)
	cam.make_current()
	ArtStyle.add_post(cam)

	# Three monsters winding up three kinds of blow around you.
	var golem := _mob(&"slag_golem", Vector3(-5.5, 0.1, -5.0), you)
	var boar := _mob(&"thornback_boar", Vector3(4.5, 0.1, -3.5), you)
	var wyrm := _mob(&"glacier_wyrm", Vector3(1.0, 0.1, -11.0), you)
	await _frames(10)
	_attack(golem, "slam")
	_attack(boar, "melee")
	_attack(wyrm, "breath")
	# A perilous one: make the boar's gore unblockable for the shot.
	boar._attack = boar._attack.duplicate()
	boar._attack["unblockable"] = true
	await _frames(18)
	cam.look_at_from_position(Vector3(0, 13, 10), Vector3(0, 0, -5))
	await _frames(2)
	await _save("depth_telegraphs_high")
	cam.look_at_from_position(Vector3(-1, 3.2, 6), Vector3(0, 0.8, -5))
	await _frames(2)
	await _save("depth_telegraphs_eye")

	# An exposed rival.
	for m in [golem, boar, wyrm]:
		m.queue_free()
	var rival: Node3D = load(ADV).instantiate()
	rival.set("display_name", "Rival Bram")
	rival.set("class_id", "dragon")
	world.add_child(rival)
	rival.global_position = Vector3(0, 0.1, -2.2)
	var brain := rival.get_node_or_null("NpcCombatBrain")
	if brain:
		brain.set_physics_process(false)
	await _frames(5)
	Combat.combatant_of(rival).stagger(2.0, Vector3.ZERO)
	CombatDepth.expose(rival, 3.0)
	await _frames(12)
	cam.look_at_from_position(Vector3(2.4, 2.2, 2.6), Vector3(0, 1.4, -2.2))
	await _frames(2)
	await _save("depth_exposed")
	quit()


func _mob(id: StringName, at: Vector3, t: Node3D) -> Mob:
	var m := Mob.create(id, 2)
	m.position = at
	m.home = at
	world.add_child(m)
	m.ai_enabled = false
	m.target = t
	var d := t.global_position - at
	m.rotation.y = atan2(-d.x, -d.z)
	return m


func _attack(m: Mob, kind: String) -> void:
	for a in m.def.attacks:
		if String(a.kind) == kind:
			m._start_attack(a)
			return
	m._start_attack(m.def.attacks[0])


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "user://shots/%s.png" % name
	root.get_texture().get_image().save_png(path)
	print("saved ", ProjectSettings.globalize_path(path))

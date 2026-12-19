extends SceneTree
## All five classes in armour sets with weapons, drawn and sheathed.
## Needs a renderer:  godot --audio-driver Dummy --path . --script res://tests/items_lineup.gd
## Saves user://shots/items_lineup_*.png

const LOADOUTS := [
	["shadow", "male", ["voidweave_head", "voidweave_chest", "voidweave_hands", "voidweave_legs", "voidweave_feet", "edge_of_the_hollow"]],
	["life", "female", ["thornbark_head", "thornbark_chest", "thornbark_hands", "thornbark_legs", "thornbark_feet", "gnarled_oak_staff"]],
	["metal", "male", ["argent_bastion_head", "argent_bastion_chest", "argent_bastion_hands", "argent_bastion_legs", "argent_bastion_feet", "argent_oath", "aegis_of_the_argent"]],
	["water", "female", ["tidescale_head", "tidescale_chest", "tidescale_hands", "tidescale_legs", "tidescale_feet", "deepwater_trident"]],
	["dragon", "male", ["wyrmscale_head", "wyrmscale_chest", "wyrmscale_hands", "wyrmscale_legs", "wyrmscale_feet", "wyrmfang"]],
	["metal", "female", ["wallwarden_head", "wallwarden_chest", "wallwarden_hands", "wallwarden_legs", "wallwarden_feet", "flamberge"]],
	["life", "male", ["traveler_head", "traveler_chest", "traveler_hands", "traveler_legs", "traveler_feet", "hunters_shortbow"]],
	["shadow", "female", ["outrider_head", "outrider_chest", "outrider_hands", "outrider_legs", "outrider_feet", "light_crossbow"]],
	["dragon", "female", ["sunforged_head", "sunforged_chest", "sunforged_hands", "sunforged_legs", "sunforged_feet", "anvilfall"]],
]


func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	ground.material_override = load("res://art/materials/ground_grass.tres")
	world.add_child(ground)
	var bodies := []
	var i := 0
	for lo in LOADOUTS:
		var body := CharacterBody3D.new()
		body.position = Vector3((i - (LOADOUTS.size() - 1) * 0.5) * 1.5, 0, 0)
		body.rotation.y = 0.0
		world.add_child(body)
		var look := CharacterLook.new()
		look.name = "Look"
		look.class_id = lo[0]
		look.sex = lo[1]
		look.animate = false
		body.add_child(look)
		var eq := Equipment.of(body)
		bodies.append(eq)
		i += 1
	await process_frame
	await process_frame
	i = 0
	for lo in LOADOUTS:
		(bodies[i] as Equipment).equip_many(lo[2])
		i += 1
	var cam := Camera3D.new()
	cam.fov = 38
	world.add_child(cam)
	cam.current = true
	DirAccess.make_dir_recursive_absolute("user://shots")
	var shots := [
		["front", Vector3(0, 1.5, -12.0), Vector3(0, 0.95, 0)],
		["back", Vector3(0, 1.6, 12.0), Vector3(0, 0.95, 0)],
		["close_front", Vector3(-2.25, 1.3, -3.6), Vector3(-2.25, 1.0, 0)],
		["close_front2", Vector3(2.25, 1.3, -3.6), Vector3(2.25, 1.0, 0)],
	]
	for drawn in [false, true]:
		for eq in bodies:
			(eq as Equipment).set_drawn(drawn)
		for s in shots:
			cam.look_at_from_position(s[1], s[2])
			for k in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.save_png("user://shots/items_lineup_%s_%s.png" % [s[0], "drawn" if drawn else "sheathed"])
	print("items_lineup: done")
	quit()

extends RefCounted
## Plugs the polish pack into a play scene (called by Essentials).

static func attach(scene: Node, player: Node3D, beyond: bool) -> void:
	preload("res://scripts/polish/foley.gd").warm()
	preload("res://scripts/polish/voices.gd").list_soon()
	for part: Array in [["Footsteps", "footsteps"], ["LowHealth", "low_health"], ["PhotoMode", "photo_mode"], ["BeastLog", "beast_log"], ["Wildlife", "wildlife"], ["MobVoices", "mob_voices"], ["MountSounds", "mount_sounds"]]:
		var n: Node = load("res://scripts/polish/%s.gd" % part[1]).new()
		n.name = part[0]
		n.set("player", player)
		scene.add_child(n)
	if not beyond:
		var w: Node = load("res://scripts/polish/night_watch.gd").new()
		w.name = "NightWatch"
		w.set("player", player)
		scene.add_child(w)
		var well: Node = load("res://scripts/polish/well_wish.gd").new()
		well.name = "WellWish"
		well.set("player", player)
		scene.add_child(well)
		var people: Node = load("res://scripts/outpost/householders.gd").new()
		people.name = "Householders"
		people.set("player", player)
		scene.add_child(people)
		var work: Node3D = load("res://scripts/outpost/outpost_work.gd").new()
		work.name = "OutpostWork"
		work.player = player
		scene.add_child(work)
		var heard: Node3D = load("res://scripts/outpost/outpost_sound.gd").new()
		heard.name = "OutpostSound"
		heard.player = player
		heard.work = work
		scene.add_child(heard)
		var cavern := scene.find_child("Cavern", true, false) as WallCavern
		if cavern:
			var cave := CaveSound.new()
			cave.name = "CaveSound"
			cave.cavern = cavern
			scene.add_child(cave)
	if beyond:
		var atmo := scene.get_node_or_null("Atmosphere") as Node3D
		if atmo:
			load("res://scripts/polish/weather.gd").attach(atmo)
			BeyondAir.attach(atmo)
	var fire: Node3D = load("res://scripts/polish/fire_sound.gd").new()
	fire.name = "FireSound"
	scene.add_child(fire)

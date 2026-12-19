extends SceneTree
## Renders the Skills tab for each class with a level-20 build:
##   godot --audio-driver Dummy --path . --resolution 1600x900 --script res://tests/skills_shots.gd
## Writes user://shots/skills_<class>.png (needs a renderer, not --headless).

const PICKS := {
	"shadow": [&"shadow_veilstep", &"shadow_hollow_step", &"shadow_fading_form", &"shadow_smoke_hem", &"shadow_ghost_stride", &"shadow_shadowtide", &"shadow_nights_edge", &"shadow_hollow_mark"],
	"life": [&"life_sap_mend", &"life_deep_roots", &"life_thornskin", &"life_rootgrasp", &"life_wild_growth", &"life_bramble_hide"],
	"metal": [&"metal_riveted", &"metal_mirror_plate", &"metal_weight_iron", &"metal_charge", &"metal_momentum", &"metal_juggernaut", &"metal_sunder"],
	"water": [&"water_undertow", &"water_ebb", &"water_wellspring", &"water_tidal_lance", &"water_pressure", &"water_refraction", &"water_trident"],
	"dragon": [&"dragon_ember_breath", &"dragon_kindling", &"dragon_smoulder", &"dragon_dragonfire", &"dragon_fang_claw", &"dragon_war_roar"],
}


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.38, 0.46)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var holder := Node.new()
	root.add_child(holder)
	holder.add_child(bg)
	current_scene = holder
	var menu := GameMenu.new()
	holder.add_child(menu)
	await _frames(2)
	DirAccess.make_dir_recursive_absolute("user://shots")
	for cls in PICKS:
		PlayerChoice.class_id = cls
		PlayerData._start_fresh(0)
		PlayerData.add_xp(17440)
		PlayerData.skill_points = 40
		for id in PICKS[cls]:
			while PlayerData.learn(id):
				pass
		PlayerData.learn(&"wander_pack")
		PlayerData.carried_xp = 0
		menu.open("skills")
		await _frames(25)
		root.get_texture().get_image().save_png("user://shots/skills_%s.png" % cls)
		menu.close()
		await _frames(3)
		print("shot ", cls)
	# The disciplines and the mastery page.
	PlayerData._start_fresh(0)
	PlayerData.add_xp(60000)
	PlayerData.skill_points = 60
	for t in SkillTreeData.TREES:
		for n in t.nodes:
			if n.get("kind", "") != "oath" or n.id == &"oath_echo":
				PlayerData.learn(n.id)
	PlayerData.skill_points = 9
	PlayerData.mastery = {"sword": 640, "bow": 120, "staff": 2000, "dagger": 12}
	menu.open("skills")
	await _frames(10)
	var tab: Node = menu.find_children("*", "", true, false).filter(func(n): return n.get("_tree_index") != null)[0]
	for i in [1, 2, 3, 4]:
		tab.set("_tree_index", mini(i, 3))
		tab.set("_on_mastery", i == 4)
		tab.set("_family", "sword" if i == 4 else "")
		tab.set("_focus", &"oath_echo" if i == 2 else &"")
		tab.call("refresh")
		await _frames(12)
		root.get_texture().get_image().save_png("user://shots/skills_tree%d.png" % i)
	quit(0)

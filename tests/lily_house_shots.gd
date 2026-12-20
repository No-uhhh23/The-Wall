extends SceneTree
## Renders of Lily's house in the real game (shop, upstairs, outside), for detail passes.
##   xvfb-run godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/lily_house_shots.gd -- <out dir> [shot,shot]
## Writes the save slot: run it with APPDATA / XDG_DATA_HOME pointed at a scratch folder.

const UP := 3.95
const SHOTS := {
	"shop_front": [Vector3(0.0, 1.65, 3.2), Vector3(-0.5, 1.0, -3.6)],
	"shop_left": [Vector3(3.6, 1.7, 3.0), Vector3(-4.2, 0.9, -2.0)],
	"shop_right": [Vector3(-3.8, 1.7, 3.0), Vector3(3.8, 0.9, -2.5)],
	"shop_back": [Vector3(-1.0, 1.7, -3.2), Vector3(0.5, 1.0, 3.6)],
	"bench": [Vector3(-2.2, 1.6, 0.2), Vector3(-4.6, 0.9, -1.3)],
	"stair": [Vector3(1.0, 1.7, 3.3), Vector3(3.8, 2.6, -2.0)],
	"wall": [Vector3(-1.2, 1.7, 0.6), Vector3(-4.4, 1.6, -0.8)],
	"under_stair": [Vector3(0.6, 1.4, -1.6), Vector3(3.0, 1.0, -2.6)],
	"landing": [Vector3(1.4, UP + 1.6, -0.6), Vector3(4.4, UP - 0.3, -2.2)],
	"bed": [Vector3(-1.3, UP + 1.6, -3.4), Vector3(-4.6, UP + 0.4, 3.8)],
	"bed2": [Vector3(-1.3, UP + 1.6, 3.7), Vector3(-4.4, UP + 0.6, -2.0)],
	"sit": [Vector3(3.6, UP + 1.7, -3.6), Vector3(-0.5, UP + 0.4, 2.5)],
	"sit2": [Vector3(-0.4, UP + 1.6, 3.8), Vector3(2.8, UP + 0.6, -2.5)],
	"out_front": [Vector3(4.0, 2.2, 13.0), Vector3(0.0, 3.0, 0.0)],
	"out_side": [Vector3(13.0, 3.0, 4.0), Vector3(0.0, 3.0, -1.0)],
	"out_door": [Vector3(1.2, 1.7, 7.5), Vector3(0.0, 1.8, 4.0)],
	"out_back": [Vector3(1.2, 1.7, -8.0), Vector3(0.0, 1.6, -4.0)],
	"door_in": [Vector3(0.5, 1.6, 0.5), Vector3(-0.6, 1.2, 4.0)],
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/shots"
	var only: Array = Array(args[1].split(",")) if args.size() > 1 else []
	await process_frame
	load("res://scripts/ui/game_flow.gd").begin_new_game(self, "apothecary", "female")
	var main: Node = null
	for i in 6000:
		await process_frame
		if current_scene and current_scene.name == "Main" and current_scene.get("is_built"):
			main = current_scene
			break
	var house: Node3D = main.find_child("Apothecary", true, false)
	var home: Node3D = main.get_node("ApothecaryHome")
	main.player.global_position = home.to_global(Vector3(-4, 0.5, -16))
	for cl in main.find_children("*", "CanvasLayer", true, false):
		cl.visible = false
	for cl in root.find_children("*", "CanvasLayer", true, false):
		cl.visible = false
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 62
	cam.near = 0.05
	for k: String in SHOTS:
		if not only.is_empty() and not (k in only):
			continue
		var s: Array = SHOTS[k]
		cam.global_position = house.to_global(s[0])
		cam.look_at(house.to_global(s[1]))
		cam.make_current()
		for i in 14:
			await process_frame
		root.get_texture().get_image().save_jpg("%s/lily_%s.jpg" % [out, k], 0.9)
	quit()

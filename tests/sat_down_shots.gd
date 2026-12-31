extends SceneTree
## The traveller who sat down, up close, in half a minute (Vulkan):
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --audio-driver Dummy --resolution 900x900 \
##     --script res://tests/sat_down_shots.gd -- --out=<dir> [--biome=2] [--turn=0] [--views=whole,face]

const SatDown := preload("res://scripts/wonders/small/sat_down.gd")
## eye, target, field of view
const VIEWS := {
	"whole": [Vector3(-0.55, 1.45, -2.9), Vector3(-0.15, 0.42, 0), 36.0], "face": [Vector3(0.0, 0.86, -1.0), Vector3(0.045, 0.70, 0.06), 26.0],
	"left": [Vector3(-2.0, 0.9, -1.3), Vector3(0, 0.42, -0.15), 32.0], "right": [Vector3(2.0, 0.9, -1.3), Vector3(0, 0.42, -0.15), 32.0],
	"hands": [Vector3(0.15, 0.95, -1.15), Vector3(0.12, 0.27, -0.25), 32.0], "pack": [Vector3(-0.95, 1.0, -1.35), Vector3(-0.72, 0.28, 0.18), 30.0], "above": [Vector3(0.2, 2.6, -1.3), Vector3(-0.1, 0.2, -0.1), 34.0]}
var args := {"out": "/tmp/sat_down", "biome": "2", "turn": "0", "views": "whole,face"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	RenderingServer.render_loop_enabled = false
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(args.out)
	var land := int(args.biome)
	var kind: Dictionary = SatDown.Remains.LOOK[land]
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.69, 0.80)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.70, 0.85)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 215, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12.0
	sun.light_energy = 1.1
	root.add_child(sun)
	var plain := StandardMaterial3D.new()
	plain.albedo_color = (kind.cover if kind.get("cover_amount", 0.0) > 0.3 else (kind.get("soil", Color(0.11, 0.085, 0.06)) as Color).lerp(Color(0.26, 0.24, 0.15), 0.5))
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(60, 60)
	ground.material_override = plain
	root.add_child(ground)
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.36, 0.34, 0.33)
	var rock := MeshInstance3D.new()
	rock.mesh = BoxMesh.new()
	rock.mesh.size = Vector3(2.3, 1.7, 1.2)
	rock.position = Vector3(-0.25, 0.1, 0.89)
	rock.rotation.x = 0.06
	rock.material_override = grey
	root.add_child(rock)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/wonder_sitter.gdshader")
	var look: Dictionary = SatDown.weather(land)
	look["ground"] = plain.albedo_color
	look["wool"] = SatDown.WOOL[int(args.turn)]
	for k: String in look:
		mat.set_shader_parameter(k, look[k])
	for what: Array in [["sitter", Transform3D()], ["sitter_pack", Transform3D(Basis(Vector3.UP, 0.45) * Basis(Vector3.RIGHT, -0.12), Vector3(-0.72, 0, 0.18))]]:
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://models/beyond/wonder_%s.res" % what[0])
		mi.material_override = mat
		mi.transform = what[1]
		root.add_child(mi)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	await process_frame
	for v: String in (args.views as String).split(","):
		cam.fov = VIEWS[v][2]
		cam.look_at_from_position(VIEWS[v][0], VIEWS[v][1])
		cam.force_update_transform()
		for i in 3:
			RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [args.out, args.biome, v], 0.92)
	OS.kill(OS.get_process_id())

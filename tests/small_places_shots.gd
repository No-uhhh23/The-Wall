extends SceneTree
## The small places, ruins and trail pieces of the land beyond, one after the
## other on an empty flat, without building the land (about a second each):
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/small_places_shots.gd -- --out=/tmp/sp [--kinds=shrine,camp,trail:bridge] [--biome=0] [--seeds=1]

const SmallPlaces := preload("res://scripts/beyond/small_places.gd")
const Pieces := preload("res://scripts/beyond/trail_pieces.gd")
const Structures := preload("res://scripts/beyond/beyond_structures.gd")
const ALL := "watchtower,fort_ruin,shrine,camp,farmstead,lumber_camp,cairns,dig_site,stilt_hut,trail:bridge,trail:cairn,trail:milestone,trail:wheel,trail:cart,trail:pole,trail:camp,trail:signpost"

class Lawn extends BeyondWorldGen:
	var b := 0
	func _init() -> void: pass
	func height_at(x: float, z: float) -> float: return 20.0 + sin(x * 0.05) * 0.25 + cos(z * 0.043) * 0.3
	func biome_at(_x: float, _z: float) -> int: return b
	func normal_at(_x: float, _z: float) -> Vector3: return Vector3.UP


var args := {"out": "/tmp/small_places", "biome": "0", "kinds": ALL, "ground": "5f6a3e", "seeds": "1"}
var scene: Node
var cam := Camera3D.new()
var you := Node3D.new()
var ground := StandardMaterial3D.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(args.out)
	cam.fov = 50.0
	WorldTime.set_time(2, 11.0)
	WorldTime.frozen = true
	ground.albedo_color = Color(args.ground)
	ground.roughness = 0.95
	_lawn()
	scene.add_child(cam)
	scene.add_child(you)
	cam.current = true
	var b := int(args.biome)
	for kind: String in str(args.kinds).split(","):
		for n in int(args.seeds):
			var at := Node3D.new()
			scene.add_child(at)
			at.position = Vector3(0, scene.gen.height_at(0, 0), 0)
			var place: RefCounted
			if kind.begins_with("trail:"):
				var what := kind.trim_prefix("trail:")
				place = Pieces.plan(scene.gen, at.transform, b, Structures.LOOK[b], 77 + n * 13)
				place.shape({"kind": what, "from": Vector2(0, 7), "to": Vector2(0, -7), "arms": [[Vector2(1, 0.2), "Millbrook"], [Vector2(-1, 0.5), "Caer Vel"]], "xz": Vector2.ZERO, "yaw": 0.0})
			else:
				place = SmallPlaces.plan(scene.gen, at.transform, b, Structures.LOOK[b], 77 + n * 13)
				place.shape(kind)
				await place.dress(at)
			await place.finish(at)
			var box := AABB(Vector3.ZERO, Vector3.ONE)
			var tris := 0
			for mi: MeshInstance3D in at.find_children("*", "MeshInstance3D", true, false):
				if mi.mesh:
					box = box.merge(mi.transform * mi.get_aabb())
					tris += mi.mesh.get_faces().size() / 3
			var reach := maxf(maxf(box.size.x, box.size.z), box.size.y * 1.4)
			var mid := box.get_center()
			mid.y = minf(mid.y, 4.0)
			for v in 2:
				var turn := 0.6 + v * 2.4
				cam.position = at.position + mid + Vector3(sin(turn), 0, cos(turn)) * reach * 0.95
				cam.position.y = at.position.y + maxf(1.8, reach * 0.22)
				cam.look_at(at.position + mid)
				you.position = cam.position
				for i in 3:
					await process_frame
				for c in root.find_children("*", "CanvasLayer", true, false):
					(c as CanvasLayer).visible = false
				RenderingServer.force_draw(false)
				RenderingServer.force_draw(false)
				root.get_texture().get_image().save_jpg("%s/%s_%d%s.jpg" % [args.out, kind.replace(":", "_"), n, "ab"[v]], 0.9)
			print("SAVED ", kind, " ", tris / 1000, "k triangles")
			at.free()
	OS.kill(OS.get_process_id())


## Just enough of a world for a wonder to stand in.
func _lawn() -> void:
	var gen := Lawn.new()
	gen.b = int(args.biome)
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar gen\nvar player\nvar ready_to_play := true\nvar wonders\n"
	s.reload()
	scene = s.new()
	scene.gen = gen
	root.add_child(scene)
	current_scene = scene
	scene.player = you
	var we := WorldEnvironment.new()
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	scene.add_child(we)
	var sun: Node3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	scene.add_child(sun)
	DayNight.attach(scene)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 101:
		for i in 101:
			var x := (i - 50) * 8.0
			var z := (j - 50) * 8.0
			st.set_uv(Vector2(x, z) * 0.1)
			st.add_vertex(Vector3(x, gen.height_at(x, z), z))
	for j in 100:
		for i in 100:
			var a := j * 101 + i
			for q: int in [a, a + 1, a + 101, a + 1, a + 102, a + 101]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = ground
	scene.add_child(mi)

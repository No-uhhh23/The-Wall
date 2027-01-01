extends SceneTree
## Can one walk into every home at the eastern farms, and not through its walls?
##   godot --headless --path . --script res://tests/farm_homes_test.gd

const Hull := preload("res://scripts/outpost/reach/places/hull_home.gd")
const Deck := preload("res://scripts/outpost/reach/places/deck_home.gd")

var body: CharacterBody3D
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var flat := func(_x: float, _z: float) -> float: return 0.0
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	gs.shape = WorldBoundaryShape3D.new()
	ground.add_child(gs)
	root.add_child(ground)
	body = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	body.add_child(cs)
	body.floor_snap_length = 0.3
	root.add_child(body)
	for kind: String in ["hull", "deck", "afloat"]:
		var holder := Node3D.new()
		root.add_child(holder)
		var tm := TownMesh.new()
		tm.plants = []
		var room := TownMesh.new()
		room.plants = []
		if kind == "hull":
			Hull.draw(tm, room, flat, Vector2.ZERO, 0.0, 7100)
		else:
			Deck.draw(tm, room, flat, Vector2.ZERO, 0.0, 7301, {"afloat": kind == "afloat"})
		tm.commit(holder, "Home")
		room.commit(holder, "Room")
		var ways := {"in": [Vector3(-8, 0, 0), Vector3(-3.6, 0, 0), Vector3(-1.4, 0, -0.1), true], "wall": [Vector3(-2.0, 0, 6), Vector3(-2, 0, 0), Vector3(-2, 0, 0), false]}
		if kind != "hull":
			ways = {"in": [Vector3(-1.15, 0, 6), Vector3(-1.18, 0, 1.2), Vector3(-0.9, 0, 0.0), true], "wall": [Vector3(0, 0, -6), Vector3(0, 0, 0.0), Vector3(0, 0, 0), false]}
		await physics_frame
		await physics_frame
		for w: String in ways:
			var e: Array = ways[w]
			body.position = e[0] + Vector3(0, 0.05, 0)
			body.velocity = Vector3.ZERO
			for to: Vector3 in [e[1], e[2]]:
				for f in 200:
					var d := (to - body.position) * Vector3(1, 0, 1)
					if d.length() < 0.12:
						break
					var v := d.normalized() * 3.0
					body.velocity = Vector3(v.x, body.velocity.y - 9.8 / 60.0, v.z)
					body.move_and_slide()
					await physics_frame
			var there := ((e[2] as Vector3) - body.position) * Vector3(1, 0, 1)
			var ok := (there.length() < 0.3) == bool(e[3])
			bad += 0 if ok else 1
			print("HOME %s %s %s, stands at %s" % [kind, w, "ok" if ok else "FAILS", body.position.snappedf(0.01)])
		holder.free()
	print("HOMES %s" % ("all right" if bad == 0 else "%d FAIL" % bad))
	OS.kill(OS.get_process_id())

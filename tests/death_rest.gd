extends SceneTree
## How every monster lies once it is dead: does its skin touch the ground, does
## it sink in, does a limb stand up in the air? Headless, under a minute:
##   godot --headless --fixed-fps 60 --path . --script res://tests/death_rest.gd [-- id ...]
## One line per death that is off (all of them with --all); sizes in body heights.

var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var asked := OS.get_cmdline_user_args()
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000, 2, 4000)
	col.shape = box
	col.position.y = -1.0
	floor_body.add_child(col)
	root.add_child(floor_body)
	var all: Array = []
	for id: StringName in MobCatalog.MOBS:
		if not asked.is_empty() and not String(id) in asked and not "--all" in asked:
			continue
		var d := MobCatalog.get_def(id)
		if d.has("own_body") or d.get("yields", false):
			continue
		var styles: Array = [&"boss"] if d.get("boss", false) else d.get("deaths", MobDeath.STYLES.get(d.plan, []))
		for style in styles:
			var m := Mob.create(id, 1)
			m.ai_enabled = false
			m.ground_height = func(_x: float, _z: float) -> float: return 0.0
			root.add_child(m)
			m.global_position = Vector3((all.size() % 20) * 30.0, 2.0 if m.flying else 0.0, (all.size() / 20) * 30.0)
			all.append([id, StringName(style), m])
	for i in 20:
		await physics_frame
	for e: Array in all:
		var m: Mob = e[2]
		m.corpse_time = 60.0
		m.take_damage(m.max_health * 3.0, null, {})
		m.rig.die(e[1], 1.0)
	for i in 60 * 8:
		await physics_frame
	for e: Array in all:
		if is_instance_valid(e[2]):
			_look(e[0], e[1], e[2], "--all" in asked)
	print("death_rest: %d deaths, %d off" % [all.size(), bad])
	OS.kill(OS.get_process_id())


func _look(id: StringName, style: StringName, m: Mob, all: bool) -> void:
	var b := m.rig.sculpt
	if b == null or m.rig.is_gone():
		return
	b.follow(true)
	var mi: MeshInstance3D = b.get_node("Mesh")
	var mats: Array[Transform3D] = []
	for i in b.get_bone_count():
		mats.append(b.global_transform * b.get_bone_global_pose(i) * mi.skin.get_bind_pose(i))
	var mesh: ArrayMesh = mi.mesh
	var ys := PackedFloat32Array()
	var high := m.collision_size().y
	var seen := {}
	for s in mesh.get_surface_count():
		if mesh.surface_get_name(s) == "hair":
			continue
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var n := bones.size() / v.size()
		for i in range(0, v.size(), 11):
			var p := Vector3.ZERO
			for k in n:
				if w[i * n + k] > 0.0:
					p += mats[bones[i * n + k]] * v[i] * w[i * n + k]
			# one point a cell: toes and claws are cut far finer than a back, and weigh no more for it
			var cell := Vector3i((p / (high * 0.04)).floor())
			if not seen.has(cell):
				seen[cell] = true
				ys.append(p.y)
	ys.sort()
	var under := 0
	while under < ys.size() and ys[under] < -0.06 * high:
		under += 1
	var share := float(under) / ys.size()
	var low := ys[ys.size() / 50] / high           # what it lies on, a stray claw aside
	var off := share > 0.21 or low > 0.08
	if off:
		bad += 1
	if off or all:
		print("%-22s %-10s under %3d%%  lowest %+.2f  deepest %+.2f  top %.2f%s" % [id, style, share * 100.0, low, ys[0] / high, ys[-1] / high, "  <" if off else ""])

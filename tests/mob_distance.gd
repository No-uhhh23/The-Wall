extends SceneTree
## How deep monsters bite into the one they fight (runs headless):
##   godot --headless --path . --fixed-fps 60 --script res://tests/mob_distance.gd -- --secs=20 [--only=boar,wolf]
## Every monster fights a stand-in that holds its ground. During each blow
## made with the body itself, the skin is worked out and the part that reaches furthest ahead, in the stand-in's column, is compared with the
## stand-in's chest: "in" is how many metres it is past it (minus: a gap).
##
## --bake    measures instead how far ahead every monster reaches with each blow
##           made with the body, and at rest, standing still, and writes
##           scripts/mobs/mob_reach.gd. Run it after a body, a pose or a size
##           has changed, or a monster or such a blow is new.

const CHEST := 0.22        # half a body's depth
const BODY := 0.35         # and its collision
const DUMMY_SRC := """
extends CharacterBody3D
var health := 1.0e9
var in_safe_zone := false
var hits := 0
func take_damage(_amount: float, _source: Node = null, _info: Dictionary = {}) -> void:
	hits += 1
func is_dead() -> bool:
	return false
"""

var world: Node3D
var opt := {}


func _initialize() -> void:
	await process_frame
	seed(4)
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = WorldBoundaryShape3D.new()
	ground.add_child(col)
	world.add_child(ground)
	var script := GDScript.new()
	script.source_code = DUMMY_SRC
	script.reload()

	if opt.has("--bake") or opt.has("bake"):
		await _bake()
		return
	var pairs: Array[Dictionary] = []
	var only: PackedStringArray = str(opt.get("only", "")).split(",", false)
	for id: StringName in MobCatalog.ids():
		var wanted := only.is_empty()
		for o in only:
			wanted = wanted or String(id).contains(o)
		if not wanted:
			continue
		var at := Vector3(pairs.size() % 8, 0, pairs.size() / 8) * 100.0
		var d := CharacterBody3D.new()
		d.set_script(script)
		var shape := CapsuleShape3D.new()
		shape.radius = BODY
		shape.height = 1.8
		var c := CollisionShape3D.new()
		c.shape = shape
		c.position.y = 0.9
		d.add_child(c)
		d.position = at
		d.add_to_group("players")
		d.add_to_group("damageable")
		world.add_child(d)
		var m := Mob.create(id, 1)
		m.position = at + Vector3(0, 0.3, 7)
		m.home = m.position
		m.ground_height = func(_x: float, _z: float) -> float: return 0.0
		world.add_child(m)
		pairs.append({"id": id, "mob": m, "foe": d, "blows": {}, "last": -1.0, "seen": PackedVector2Array()})
	for i in 5:
		await physics_frame
	for p in pairs:
		p.mob.take_damage(1.0, p.foe, {})      # so the calm ones fight too
	for i in int(float(opt.get("secs", "20")) * 60.0):
		await physics_frame
		for p in pairs:
			_look(p)
	print("%-24s %-10s %-7s %5s %6s %6s %6s %5s" % ["monster", "blow", "anim", "blows", "apart", "in", "worst", "hits"])
	var deep := 0
	var kinds := 0
	for p in pairs:
		if p.blows.is_empty():
			print("%-24s (no blow with the body)  hits %d" % [p.id, p.foe.hits])
		for id: String in p.blows:
			var b: Dictionary = p.blows[id]
			var sum := 0.0
			var worst := -9.0
			var apart := 0.0
			for r: Vector2 in b.seen:
				sum += r.y
				worst = maxf(worst, r.y)
				apart += r.x
			var n: int = b.seen.size()
			kinds += 1
			if sum / n > 0.25:
				deep += 1
			print("%-24s %-10s %-7s %5d %6.2f %6.2f %6.2f %5d%s" % [p.id, id, b.anim, n, apart / n, sum / n, worst, b.hits, "  <- inside" if sum / n > 0.25 else ("  <- short" if sum / n < -0.45 else "")])
	print("%d of %d blows end inside the body" % [deep, kinds])
	quit(0)


func _look(p: Dictionary) -> void:
	var m: Mob = p.mob
	if not is_instance_valid(m) or m.state != Mob.State.ATTACK or m._attack.is_empty() or not m._attack.kind in ["melee"]:
		p.last = -1.0
		return
	var begins := float(m._attack.windup) + float(m._attack.strike) * 0.5
	var peak := float(m._attack.windup) + float(m._attack.strike) + 0.04
	var was: float = p.last
	p.last = m._attack_t
	if was < 0.0 or was >= peak or m._attack_t < begins:
		return
	var to: Vector3 = p.foe.global_position - m.global_position
	to.y = 0.0
	var deep := front(m, p.foe.global_position) - (to.length() - CHEST)
	if was < begins:
		p.seen = PackedVector2Array()
	p.seen.append(Vector2(to.length(), deep))
	if m._attack_t < peak:
		return
	var id := String(m._attack.id)
	var b: Dictionary = p.blows.get_or_add(id, {"anim": m._attack.anim, "seen": [], "hits": 0})
	var mean := Vector2.ZERO
	for v: Vector2 in p.seen:
		mean += v / p.seen.size()
	b.seen.append(mean)
	if m._attack_hit:
		b.hits += 1


func _bake() -> void:
	var out := "class_name MobReach\n## How far ahead of its middle each monster reaches (m, at size 1): standing\n## (\"rest\") and at the height of each blow made with the body. Measured from\n## the skins by tests/mob_distance.gd --bake; not to be edited by hand.\n\nconst AHEAD := {\n"
	for id: StringName in MobCatalog.ids():
		var m := Mob.create(id, 1)
		m.ai_enabled = false
		m.position = Vector3(0, 0.05, 0)
		m.ground_height = func(_x: float, _z: float) -> float: return 0.0
		world.add_child(m)
		m.def["hover"] = 0.8                   # as low as it comes to strike
		for i in 70:
			await physics_frame
		var ahead := Vector3(0, 0, -8)
		var row := '"rest": %.2f' % (front(m, m.global_position + ahead - Vector3(0, m.global_position.y, 0)) / m.rig.size)
		for a: Dictionary in m.def.attacks:
			if a.kind != "melee":
				continue
			var still := a.duplicate()
			still["lunge"] = 0.0
			still.erase("combo")
			still.erase("then")
			var far := 0.0
			var looks := 0
			for turn in 4:       # one hand, then the other; a neck that sways
				m.rotation = Vector3.ZERO
				m._start_attack(still)
				while m.state == Mob.State.ATTACK and m._attack_t < float(m._attack.windup) + float(m._attack.strike) + 0.06:
					await physics_frame
					if not m._attack.is_empty() and m._attack_t >= float(m._attack.windup) + float(m._attack.strike) * 0.5:
						far += front(m, m.global_position + ahead - Vector3(0, m.global_position.y, 0))
						looks += 1
				while m.state == Mob.State.ATTACK:
					await physics_frame
				for i in 20:
					await physics_frame
			row += ', "%s": %.2f' % [a.id, far / maxi(looks, 1) / m.rig.size]
		out += "\t&\"%s\": {%s},\n" % [id, row]
		m.queue_free()
		await physics_frame
	var f := FileAccess.open("res://scripts/mobs/mob_reach.gd", FileAccess.WRITE)
	f.store_string(out + "}\n")
	f.close()
	print("written")
	quit(0)


## How far ahead the body reaches where the foe stands (metres from its middle).
func front(m: Mob, foe: Vector3) -> float:
	var to := foe - m.global_position
	to.y = 0.0
	var ahead := to.normalized()
	var side := ahead.cross(Vector3.UP)
	var far := 0.0
	var body := m.rig.sculpt
	if body:
		body.follow(true)
	for mi: MeshInstance3D in m.rig.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.name == "Shade" or not mi.is_visible_in_tree():
			continue
		var bones: Array[Transform3D] = []
		if mi.skin and body and mi.get_parent() == body:
			for i in mi.skin.get_bind_count():
				bones.append(body.global_transform * body.get_bone_global_pose(mi.skin.get_bind_bone(i)) * mi.skin.get_bind_pose(i))
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var step := maxi(v.size() / 700, 1)
			var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES] if arr[Mesh.ARRAY_BONES] != null else PackedInt32Array()
			var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS] if arr[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
			var per := bi.size() / maxi(v.size(), 1)
			for i in range(0, v.size(), step):
				var q := Vector3.ZERO
				if bones.is_empty() or per == 0:
					q = mi.global_transform * v[i]
				else:
					for k in per:
						var w := bw[i * per + k]
						if w > 0.0:
							q += (bones[bi[i * per + k]] * v[i]) * w
				q -= m.global_position
				var h := q.y + m.global_position.y - foe.y
				if absf(q.dot(side)) < 0.35 and h > 0.15 and h < 1.85:
					far = maxf(far, q.dot(ahead))
	return far

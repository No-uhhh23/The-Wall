extends SceneTree
## Every weapon, out of the box: build, equip, draw, swing (or shoot, or
## cast), hit, sheathe. Fails on any engine or script error along the way.
## Also checks grips, sheath clipping, aim alignment, effects and balance.
## Headless:  godot --headless --path . --script res://tests/weapons_test.gd
##   optional: -- --only=<id,id>   --quiet (no balance table)
##   --part=2/6   every sixth weapon from the second; run all six side by side
##                for the whole test in a fraction of the time (the last part
##                also does the walls, effects, duels and balance)

const ADV := "res://scenes/characters/adventurer.tscn"
## Melee / ranged / magic power targets relative to melee (WeaponBalance).
const FAMILY_SCALE := {"bows": 0.8, "crossbows": 0.8, "staves": 0.9, "wands": 0.9}


class ErrorCounter extends Logger:
	var count := 0
	var last := ""
	var mute := false

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if mute or error_type == Logger.ERROR_TYPE_WARNING:
			return
		# Audio drivers missing in a headless container are not our problem.
		if "audio" in file.to_lower() or "alsa" in rationale.to_lower():
			return
		count += 1
		last = "%s:%d %s %s %s" % [file, line, function, code, rationale]


var world: Node3D
var _rings := {}      # sex -> torso rings, top first
var fails := 0
var checks := 0
var errors := ErrorCounter.new()
var quiet := false


func _initialize() -> void:
	OS.add_logger(errors)
	await process_frame
	var only := PackedStringArray()
	var part := PackedFloat64Array([1, 1])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
		elif a.begins_with("--part="):
			part = a.substr(7).split_floats("/")
		elif a == "--quiet":
			quiet = true
	world = Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(300, 1, 300)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)

	var ids := PackedStringArray()
	for id in ItemCatalog.ids_by_kind("weapon"):
		if only.is_empty() or id in only:
			ids.append(id)
	for i in ids.size():
		if i % int(part[1]) == int(part[0]) - 1:
			await _weapon(ids[i])
	if only.is_empty() and part[0] == part[1]:
		await _wall_blocks_swings()
		await _effects()
		await _duel_draws()
		_balance()
	print("\nweapons_test: %d checks, %s (%d failed)" % [checks, "ALL PASSED" if fails == 0 else "SOME FAILED", fails])
	quit(1 if fails else 0)


func check(name: String, ok: bool, extra := "") -> bool:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + name + ("  " + extra if extra != "" else ""))
	return ok


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func spawn(name: String, pos: Vector3, cls := "metal", sex := "male") -> Adventurer:
	var a: Adventurer = load(ADV).instantiate()
	a.display_name = name
	a.class_id = cls
	a.sex = sex
	world.add_child(a)
	a.global_position = pos
	var brain := a.get_node_or_null("NpcCombatBrain")
	if brain:
		brain.set_physics_process(false)
		brain.set_process(false)
	return a


func face(a: Node3D, b: Node3D) -> void:
	var d := b.global_position - a.global_position
	a.rotation.y = atan2(-d.x, -d.z)


func refill(n: Node) -> void:
	var h := Combat.health_of(n)
	h.revive(1.0)
	h.max_health = 100000.0
	h.health = h.max_health
	h.regen_per_second = 0.0
	h.armor = 0.0
	var c := Combat.combatant_of(n)
	c.stamina = c.max_stamina
	c.mana = c.max_mana
	c.poise = 100000.0
	c.max_poise = 100000.0


# --- one weapon, end to end -------------------------------------------------------

func _weapon(id: String) -> void:
	var it := ItemCatalog.get_item(id)
	var type: String = it.weapon_type
	var before := errors.count
	var tag := id + ": "

	# Model and markers.
	var model := WeaponBuilder.build(it)
	check(tag + "model builds with meshes", model.get_child_count() > 0)
	var tip := model.get_node_or_null("Tip")
	check(tag + "has a Tip marker", tip != null)
	if type in ["bow", "crossbow", "staff", "wand"]:
		check(tag + "has a Muzzle marker", model.get_node_or_null("Muzzle") != null)
	if it.two_handed and type != "bow":
		check(tag + "two-hander has an OffGrip marker", model.get_node_or_null("OffGrip") != null)
	model.free()
	var wd: WeaponData = ItemCatalog.weapon_data(id)
	check(tag + "WeaponData kind matches moveset", wd != null and wd.kind == it.moveset, str(wd.kind if wd else "null"))
	check(tag + "WeaponData carries weight", wd != null and wd.weight > 0.0)

	var shield := type == "shield"
	var ranged := type in ["bow", "crossbow", "staff", "wand"]
	var a := spawn("Wielder", Vector3(0, 0, 0), ["metal", "dragon", "shadow", "water", "life"][hash(id) % 5], "male" if hash(id) % 2 else "female")
	# Novas (staff heavies, some wands) burst around the caster: stand closer.
	var dist := 9.0 if type in ["bow", "crossbow"] else (3.5 if ranged else 1.25)
	var b := spawn("Target", Vector3(0, 0, -dist))
	await frames(3)
	face(a, b)
	face(b, a)
	refill(a)
	refill(b)
	var eq := Equipment.of(a)
	if shield:
		eq.equip("arming_sword")
	check(tag + "equips", eq.equip(id))
	await frames(4)
	# The hand reaches for it in _process; the first weapon loads so slowly that
	# four physics steps can pass inside one drawn frame.
	for i in 3:
		await process_frame
	var c := Combat.combatant_of(a)
	if shield:
		check(tag + "combat holds it in the off hand", c.offhand != null and c.offhand.kind == "shield")
	else:
		check(tag + "combat holds it", c.weapon != null and String(c.weapon.id) == id, str(c.weapon.id if c.weapon else ""))
	var node := eq.get_weapon_node(it.slot)
	check(tag + "model is on the body", node != null and node.is_inside_tree())
	check(tag + "drawn beyond the wall", eq.is_drawn())
	var hand := "hand_l" if type in ["bow", "shield"] else "hand_r"
	check(tag + "in the right hand bone", node != null and node.get_parent() == a.look.get_slot(hand),
			str(node.get_parent().name if node and node.get_parent() else ""))

	# Clipping while drawn and at rest (out of combat: carry angle).
	await frames(40)
	_clip_check(tag + "drawn at rest", a, node)

	# Swing / shoot / cast: light, then heavy (bows: full draw).
	if not shield:
		var hp0 := Combat.health_of(b).health
		await _attack(c, wd, false)
		var hp1 := Combat.health_of(b).health
		check(tag + "light attack lands", hp1 < hp0, "%.1f -> %.1f" % [hp0, hp1])
		if wd.is_melee() and wd.kind != "fists":
			var trail := node.get_node_or_null("WeaponTrail") if node else null
			check(tag + "blade trail follows the swing", trail != null)
		refill(a)
		refill(b)
		await frames(10)
		hp0 = Combat.health_of(b).health
		await _attack(c, wd, true)
		hp1 = Combat.health_of(b).health
		check(tag + "heavy attack lands", hp1 < hp0, "%.1f -> %.1f" % [hp0, hp1])
		if ranged:
			await _aim_check(tag, a, c, eq, type)
		if wd.kind in ["spear", "dagger"]:
			await _thrust_check(tag, a, c, eq)
	else:
		# A shield blocks most of a hit.
		var att := spawn("Hitter", Vector3(0, 0, -1.2))
		face(att, a)
		face(a, att)
		refill(att)
		await frames(3)
		c.want_block = true
		await frames(2)
		# Past the parry window (game time: the block state's own clock).
		while c._state_time * 1000.0 <= Combatant.PARRY_WINDOW_MSEC + 40:
			await physics_frame
		var hp0 := Combat.health_of(a).health
		var info := {"type": "slash", "poise": 5.0}
		Combat.deal_damage(att, a, 40.0, info)
		var took := hp0 - Combat.health_of(a).health
		check(tag + "blocks with the shield", info.get("blocked", false) and took < 40.0 * 0.5, "took %.1f" % took)
		c.want_block = false
		att.queue_free()

	# Sheathe: walk into the outpost, weapon goes on the back or hip.
	c._last_action_msec = -100000
	c.lock_target = null
	a.in_safe_zone = true
	await frames(6)
	check(tag + "sheathes in the outpost", not eq.is_drawn())
	node = eq.get_weapon_node(it.slot)
	await frames(2)
	_clip_check(tag + "sheathed", a, node)

	# Swap it out and back in: no leftover models.
	eq.unequip(it.slot)
	await frames(2)
	eq.equip(id)
	await frames(2)
	var count := 0
	for n in a.find_children("*", "Node3D", true, false):
		if n.has_meta("item_id") and n.get_meta("item_id") == id:
			count += 1
	check(tag + "one model after re-equipping", count == 1, str(count))

	check(tag + "no engine or script errors", errors.count == before, errors.last)
	a.queue_free()
	b.queue_free()
	await frames(2)


func _attack(c: Combatant, wd: WeaponData, heavy: bool) -> void:
	c.lock_target = null
	if wd.kind == "bow":
		c.hold_attack = true
		await frames(int((wd.bow_draw_time * (1.0 if heavy else 0.6)) * 60.0) + 8)
		c.hold_attack = false
		await frames(60)
		return
	if wd.kind == "crossbow":
		# Wait out any reload first.
		for i in 240:
			if c.loaded and c.state == Combatant.State.IDLE:
				break
			await physics_frame
	if heavy:
		c.want_heavy = true
	else:
		c.want_light = true
	await frames(90)


## The model must not sit inside the torso or thighs.
func _clip_check(name: String, a: Adventurer, model: Node3D) -> void:
	if model == null:
		check(name + ": model exists", false)
		return
	var look := a.look
	var dims: Dictionary = CharacterLook.DIMS[a.sex]
	var spine := look.get_slot("spine")
	var total := 0
	var inside := 0
	var below := 0
	var thighs := [look.get_slot("thigh_l"), look.get_slot("thigh_r")]
	var th: Array = dims.thigh
	var rings := _torso_rings(a.sex)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null or mi.name == "WeaponTrail":
			continue
		var xf := (mi as Node3D).global_transform
		for s in m.get_surface_count():
			var verts: PackedVector3Array = m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			var step := maxi(1, verts.size() / 400)
			for i in range(0, verts.size(), step):
				var g := xf * verts[i]
				total += 1
				if g.y < a.global_position.y - 0.02:
					below += 1
				if _in_torso(spine.global_transform.affine_inverse() * g, rings):
					inside += 1
					continue
				for t: Node3D in thighs:
					var p: Vector3 = t.global_transform.affine_inverse() * g
					if p.y < 0.0 and p.y > -float(th[0]):
						var r := lerpf(float(th[1]), float(th[2]), -p.y / float(th[0])) * 0.8
						if Vector2(p.x, p.z).length() < r:
							inside += 1
							break
	var share := float(inside) / maxf(total, 1)
	check(name + ": not inside the body", share <= 0.04, "%d%% of the model inside" % roundi(share * 100.0))
	check(name + ": not through the ground", float(below) / maxf(total, 1) <= 0.03, "%d of %d below the feet" % [below, total])


## The sculpted body's own torso, as rings around the spine pivot. Measured
## from the skin that hangs on the trunk, arms and legs left out.
func _torso_rings(sex: String) -> Array:
	if _rings.has(sex):
		return _rings[sex]
	var mesh: Mesh = load(CharacterLook.PEOPLE + "body_%s.res" % sex)
	var trunk := PackedInt32Array()
	var spine := Vector3.ZERO
	var i := 0
	for e: Array in mesh.get_meta("pivots"):
		if e[0] in ["hips", "spine", "chest"]:
			trunk.append(i)
		if e[0] == "spine":
			spine = Vector3(e[2][0], e[2][1], e[2][2])
		i += 1
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	var bands := {}      # height band -> AABB
	for v in verts.size():
		var on_trunk := 0.0
		for k in per:
			if bones[v * per + k] in trunk:
				on_trunk += weights[v * per + k]
		if on_trunk < 0.6:
			continue
		var p := verts[v] - spine
		var band := roundi(p.y / 0.04)
		if bands.has(band):
			bands[band] = (bands[band] as AABB).expand(p)
		else:
			bands[band] = AABB(p, Vector3.ZERO)
	var keys := bands.keys()
	keys.sort()
	keys.reverse()
	var out := []
	for b: int in keys:
		var box: AABB = bands[b]
		out.append(Vector4(b * 0.04, box.size.x * 0.5, box.size.z * 0.5, box.get_center().z))
	check("torso measured (%s)" % sex, out.size() >= 8, str(out))
	_rings[sex] = out
	return out


static func _in_torso(p: Vector3, rings: Array) -> bool:
	# rings: Vector4(height on the spine, half width, half depth, forward shift), top first
	var lo: Vector4 = rings[rings.size() - 1]
	var hi: Vector4 = rings[0]
	if p.y > hi.x or p.y < lo.x:
		return false
	for i in rings.size() - 1:
		var r0: Vector4 = rings[i]
		var r1: Vector4 = rings[i + 1]
		if p.y <= r0.x and p.y >= r1.x:
			var t := (p.y - r1.x) / maxf(r0.x - r1.x, 0.0001)
			var hw := lerpf(r1.y, r0.y, t) * 0.82
			var hd := lerpf(r1.z, r0.z, t) * 0.82
			var zs := lerpf(r1.w, r0.w, t)
			if hw < 0.01 or hd < 0.01:
				return false
			var q := Vector2(p.x / hw, (p.z - zs) / hd)
			return q.length() < 1.0
	return false


## While aiming, the shot leaves along the weapon.
func _aim_check(tag: String, a: Adventurer, c: Combatant, eq: Equipment, type: String) -> void:
	refill(a)
	c.want_block = true   # RMB: aim
	await frames(45)
	var node := eq.get_weapon_node("main_hand")
	var axis := (-node.global_basis.z if type in ["bow", "crossbow"] else node.global_basis.y).normalized()
	var want: Vector3 = c._aim_dir(node.global_position)
	var ang := rad_to_deg(axis.angle_to(want))
	# Staves lead with the head but stay partly upright (a caster's stance).
	var limit := 40.0 if type == "staff" else 12.0
	check(tag + "points where it shoots while aiming", ang < limit, "%.0f degrees off" % ang)
	c.want_block = false
	await frames(5)


## Thrusts drive the point at the target, whatever the arm pose does.
func _thrust_check(tag: String, a: Adventurer, c: Combatant, eq: Equipment) -> void:
	refill(a)
	await frames(30)
	c.want_light = true
	var best := -1.0
	for i in 90:
		await physics_frame
		if c.state == Combatant.State.ATTACK and CombatMoves.Swings.LINES.has(c._move.get("swing", "")) and c._phase == 2:
			var node := eq.get_weapon_node("main_hand")
			var tip := node.get_node("Tip") as Node3D
			best = maxf(best, (tip.global_position - node.global_position).normalized().dot(c.forward()))
	check(tag + "thrusts point at the target", best > 0.9, "best %.2f" % best)


# --- rules around weapons ---------------------------------------------------------

func _wall_blocks_swings() -> void:
	var a := spawn("Swinger", Vector3(40, 0, 0))
	var b := spawn("Behind", Vector3(40, 0, -1.6))
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3, 3, 0.2)
	cs.shape = bx
	wall.add_child(cs)
	world.add_child(wall)
	wall.global_position = Vector3(40, 1.5, -0.8)
	await frames(3)
	face(a, b)
	refill(a)
	refill(b)
	Equipment.of(a).equip("iron_greatsword")
	await frames(4)
	var hp0 := Combat.health_of(b).health
	Combat.combatant_of(a).want_light = true
	await frames(80)
	check("a sword does not cut through a wall", is_equal_approx(Combat.health_of(b).health, hp0))
	wall.queue_free()
	await frames(3)
	refill(a)
	Combat.combatant_of(a).want_light = true
	await frames(80)
	check("same swing lands without the wall", Combat.health_of(b).health < hp0)
	a.queue_free()
	b.queue_free()
	await frames(2)


func _effects() -> void:
	var a := spawn("Bleeder", Vector3(-40, 0, 0))
	var b := spawn("Victim", Vector3(-40, 0, -1.2))
	await frames(3)
	face(a, b)
	refill(a)
	refill(b)
	var wd := WeaponData.make("sword", {"damage": 20.0, "effects": {"bleed": 0.5, "lifesteal": 0.25}})
	Combat.combatant_of(a).equip(wd)
	Combat.health_of(a).health = 50.0
	var hp0 := Combat.health_of(b).health
	Combat.combatant_of(a).want_light = true
	await frames(30)
	var after_hit := Combat.health_of(b).health
	check("lifesteal heals the attacker", Combat.health_of(a).health > 50.0, "%.1f" % Combat.health_of(a).health)
	await frames(200)
	check("bleed keeps hurting after the hit", Combat.health_of(b).health < after_hit - 1.0,
			"%.1f -> %.1f -> %.1f" % [hp0, after_hit, Combat.health_of(b).health])
	# Chill slows.
	var wd2 := WeaponData.make("sword", {"damage": 5.0, "effects": {"chill": 2.0}})
	Combat.combatant_of(a).equip(wd2)
	refill(a)
	Combat.combatant_of(a).want_light = true
	await frames(30)
	check("chill slows the target", Combat.combatant_of(b).slow_until_msec > Combat.now_msec())
	# Armour pierce.
	var h := Combat.health_of(b)
	h.armor = 0.5
	var i1 := {"type": "slash"}
	var plain := h.take_damage(20.0, a, i1)
	var i2 := {"type": "slash", "armor_pierce": 1.0}
	var pierced := h.take_damage(20.0, a, i2)
	check("armour pierce ignores armour", pierced > plain + 5.0, "%.1f vs %.1f" % [pierced, plain])
	a.queue_free()
	b.queue_free()
	await frames(2)


func _duel_draws() -> void:
	var a := spawn("Duelist", Vector3(0, 0, 40))
	var b := spawn("Other", Vector3(0, 0, 38))
	a.in_safe_zone = true
	b.in_safe_zone = true
	Equipment.of(a).equip("arming_sword")
	await frames(6)
	check("sheathed in the outpost before a duel", not Equipment.of(a).is_drawn())
	Combat.start_duel(a, b)
	await frames(6)
	check("a duel in the outpost draws the weapon", Equipment.of(a).is_drawn())
	a.queue_free()
	b.queue_free()
	await frames(2)


# --- balance --------------------------------------------------------------------------

func _balance() -> void:
	var best := {}     # family -> [power, id]
	var by_family := {}
	for id in ItemCatalog.ids_by_kind("weapon"):
		var it := ItemCatalog.get_item(id)
		var fam := WeaponBalance.family(it)
		if fam == "shields":
			continue
		var r := WeaponBalance.rating(id)
		var p: float = float(r.power) / float(FAMILY_SCALE.get(fam, 1.0))
		if not by_family.has(fam):
			by_family[fam] = []
		by_family[fam].append([p, id, int(it.tier), it.rarity])
		if not best.has(fam) or p > best[fam][0]:
			best[fam] = [p, id]
	var tops := []
	for fam in best:
		tops.append(best[fam][0])
	tops.sort()
	var median: float = tops[tops.size() / 2]
	if not quiet:
		print("\nBalance (power, ranged/magic scaled to the melee scale):")
	for fam in by_family:
		var rows: Array = by_family[fam]
		rows.sort_custom(func(x, y): return x[0] > y[0])
		if not quiet:
			var line := "  %-27s" % fam
			for r in rows:
				line += "  %s %.0f" % [r[1], r[0]]
			print(line)
		var top: float = best[fam][0]
		check("%s has a top-tier pick (%s %.0f, median best %.0f)" % [fam, best[fam][1], top, median],
				top >= median * 0.85 and top <= median * 1.15)
		var has_t5 := false
		for r in rows:
			if r[2] >= 5:
				has_t5 = true
		check(fam + " has a tier 5 weapon", has_t5)
		# Higher tiers are stronger on average.
		var by_tier := {}
		for r in rows:
			by_tier[r[2]] = maxf(float(by_tier.get(r[2], 0.0)), r[0])
		var tiers := by_tier.keys()
		tiers.sort()
		for i in range(1, tiers.size()):
			check("%s: tier %d beats tier %d" % [fam, tiers[i], tiers[i - 1]],
					by_tier[tiers[i]] > by_tier[tiers[i - 1]] * 0.95)
	# Not everything is equal: the strongest weapon in the game clearly beats the weakest top pick.
	check("there are better and worse weapons", tops[tops.size() - 1] > tops[0] * 1.05)

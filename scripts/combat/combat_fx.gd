class_name CombatFX
extends RefCounted
## The look of combat: slash trails, sparks, damage numbers, parry glints,
## shockwaves, the duel ring, combat lighting, and placeholder weapon meshes
## (used until the armour and weapons thread's Equipment node is present).
## Colours follow art/STYLE_GUIDE.md: white-hot core, gold edge, crimson ink.

static var _duel := {}
static var _saved_env: Environment
static var _env_owner: WorldEnvironment


## Ink colour of a damage type (slash arcs, blade trails).
static func ink_color(damage_type: String) -> Color:
	match damage_type:
		"fire":
			return ArtStyle.PALETTE.ember
		"frost":
			return ArtStyle.PALETTE.ice
		"shadow", "magic":
			return ArtStyle.PALETTE.portal_violet
		"nature":
			return ArtStyle.PALETTE.moss
		"blunt":
			return ArtStyle.PALETTE.gold
	return ArtStyle.PALETTE.crimson


static func slash(parent: Node3D, xform: Transform3D, weapon: WeaponData, move: Dictionary) -> void:
	var ink: Color = ink_color(weapon.damage_type)
	if weapon.damage_type == "blunt":
		ink = ArtStyle.PALETTE.crimson
	var dur := 0.42 if move.get("heavy", false) else 0.3
	var mi := ArtStyle.spawn_slash(parent, xform, ink, dur)
	if move.get("heavy", false):
		(mi.material_override as ShaderMaterial).set_shader_parameter("energy", 2.0)


static func on_hit(target: Node3D, attacker: Node, dealt: float, info: Dictionary) -> void:
	var parent := target.get_parent() as Node3D
	if parent == null:
		return
	var at := target.global_position + Vector3(0, 1.25, 0)
	if attacker is Node3D:
		var d: Vector3 = (attacker as Node3D).global_position - target.global_position
		d.y = 0.0
		if d.length() > 0.01:
			at += d.normalized() * 0.35
	var text := ""
	var col: Color = ArtStyle.PALETTE.ivory
	if info.get("parried", false):
		text = "Parried!"
		col = ArtStyle.PALETTE.gold
		spark(parent, at, ArtStyle.PALETTE.gold, 1.6)
	elif info.get("dodged", false):
		text = "Perfect dodge" if info.get("perfect_dodge", false) else "Dodged"
		col = Color(0.7, 0.85, 1.0)
	elif info.get("refused", false):
		return
	elif dealt <= 0.0:
		text = "Blocked"
		col = Color(0.75, 0.75, 0.8)
		spark(parent, at, Color(1, 0.9, 0.7), 0.7)
	else:
		text = str(roundi(dealt))
		if info.get("crit", false):
			text += "!"
			col = ArtStyle.PALETTE.gold
		if info.get("blocked", false):
			col = Color(0.75, 0.75, 0.8)
		spark(parent, at, ArtStyle.PALETTE.crimson if not info.get("blocked", false) else Color(1, 0.9, 0.7),
				1.4 if info.get("heavy", false) or info.get("crit", false) else 0.9)
		# CombatDepth tags: what made this hit special, said in one word.
		if info.get("riposte", false):
			text = "Riposte " + text
			col = Color(1.0, 0.78, 0.3)
			spark(parent, at, ArtStyle.PALETTE.gold, 2.2)
		elif info.get("weak", false):
			text = "Weak! " + text
			col = Color(1.0, 0.62, 0.32)
		elif info.get("resisted", false):
			text = "Resisted " + text
			col = Color(0.6, 0.62, 0.7)
		elif info.get("flank", false):
			text = "Flank " + text
		if info.get("focused", false):
			col = col.lerp(Color(0.7, 0.9, 1.0), 0.4)
	if info.get("exposed", false) or info.get("exposed_attacker", false):
		var who: Node3D = target if info.get("exposed", false) else (attacker as Node3D if attacker is Node3D else null)
		if who and who.is_inside_tree():
			number(parent, who.global_position + Vector3(0, Combat.hit_span_of(who).y + 0.9, 0), "Exposed", ArtStyle.PALETTE.gold, true)
			CombatSounds.play("exposed", who.global_position + Vector3(0, 1.4, 0))
	if info.get("yielded", false):
		text = "Yields!"
		col = ArtStyle.PALETTE.gold
	number(parent, target.global_position + Vector3(randf_range(-0.3, 0.3), 2.1, randf_range(-0.3, 0.3)), text, col,
			info.get("crit", false) or info.get("parried", false) or info.get("riposte", false))


## Only figures rise off a hit, no words: a parry, a block or an opening has
## its own colour, sparks and sound.
static func number(parent: Node3D, at: Vector3, words: String, col: Color, big: bool = false) -> void:
	var text := ""
	for ch in words:
		if ch.is_valid_int() or ch == "!" and text != "":
			text += ch
	if text == "":
		return
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 64 if big else 44
	l.outline_size = 12
	l.outline_modulate = ArtStyle.PALETTE.ink
	l.modulate = col
	l.pixel_size = 0.006
	parent.add_child(l)
	l.global_position = at
	l.scale = Vector3.ONE * 0.6
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * (1.25 if big else 1.0), 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.25)
	tw.tween_property(l, "position:y", l.position.y + 0.7, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.55)
	tw.tween_callback(l.queue_free)


## A hit: blood for crimson, else sparks, with a short star of light.
static func spark(parent: Node3D, at: Vector3, col: Color, size: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if col.is_equal_approx(ArtStyle.PALETTE.crimson):
		SpellArt.puffs(parent, at, SpellArt.BLOOD, {"amount": int(9 * size) + 5, "life": 0.5, "speed": 3.6 * size, "slow": 0.8, "spread": 95.0, "gravity": Vector3(0, -9.0, 0),
			"size": 0.085 * size, "stretch": 1.7, "damping": 0.5})
		SpellArt.flash(parent, at, Color(1.0, 0.82, 0.62), 0.55 * size, false)
		return
	SpellArt.puffs(parent, at, SpellArt.LIGHT, {"amount": int(9 * size) + 5, "life": 0.36, "speed": 6.5 * size, "slow": 2.0, "gravity": Vector3(0, -7.0, 0), "damping": 4.0,
		"size": 0.045 + 0.02 * size, "stretch": 5.0, "tint": col})
	SpellArt.flash(parent, at, col, 0.75 * size, size >= 1.0)


## Gold glint on a defender: the "you timed that right" signal.
static func glint(body: Node3D, col: Color) -> void:
	var parent := body.get_parent() as Node3D
	spark(parent, body.global_position + Vector3(0, 1.4, 0), col, 1.5)
	SpellArt.skin(body, col, 0.55)
	SpellArt.ground(body, body.global_position, 1.3, col, 0.35, 0.3)


## Ring running out over the ground (hammer slams, staff nova).
static func shockwave(body: Node3D, center: Vector3, radius: float, col: Color = ArtStyle.PALETTE.gold) -> void:
	SpellArt.ground(body, center, radius, col, 0.7)
	if col.is_equal_approx(ArtStyle.PALETTE.gold):      # a hammer, not a spell: earth flies
		SpellArt.ground(body, center, radius * 0.75, Color(0.8, 0.8, 0.82), 1.1, 0.8, 0.0)
		MobFx.dust(body.get_parent() as Node3D, center + Vector3(0, 0.15, 0), Color(0.5, 0.43, 0.33), radius * 0.45, 16)


static func nova(body: Node3D, center: Vector3, radius: float, col: Color) -> void:
	var parent := body.get_parent() as Node3D
	SpellArt.ground(body, center, radius, col, 0.9)
	SpellArt.flash(parent, center + Vector3(0, 1.2, 0), col, 1.2)
	for k in 2:       # the school's stuff races outward, low over the ground
		SpellArt.splash(parent, center + Vector3(0, 0.45 + 0.5 * k, 0), col, 34, 0.5, radius * 2.6, 88.0 if k == 0 else 80.0, Vector3.UP, Vector3(0, -6.0, 0), Vector3(0.4, 0.1, 0.4), 1.1)


## The ground of a duel: a chalk-gold line on the ground and eight stakes with
## pennants round it, crimson and gold in turn. End it with duel_ring_end().
static func duel_ring(parent: Node3D, center: Vector3, radius: float) -> Node3D:
	var root := Node3D.new()
	root.name = "DuelRing"
	parent.add_child(root)
	root.global_position = center
	var line := Decal.new()
	line.name = "Line"
	line.size = Vector3(radius * 2.0, 5.0, radius * 2.0) / 0.97
	line.texture_albedo = _ring_line(false)
	line.texture_emission = _ring_line(true)
	line.emission_energy = 0.7
	line.modulate = Color(ArtStyle.PALETTE.gold, 0.0)
	line.normal_fade = 0.5
	line.upper_fade = 0.2
	line.lower_fade = 0.2
	root.add_child(line)
	line.create_tween().tween_property(line, "modulate:a", 1.0, 0.5)
	var space := parent.get_world_3d().direct_space_state
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var out := Vector3(cos(a), 0, sin(a))
		var at := center + out * radius
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 2.5, 0), at - Vector3(0, 4.0, 0), 1))
		if hit and not hit.collider is CharacterBody3D:
			at.y = hit.position.y
			# none on a stall's roof, past a wall or over the edge
			if absf(at.y - center.y) > 1.3:
				continue
			var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(center + Vector3.UP, at + Vector3.UP - out * 0.1, 1))
			if wall and not wall.collider is CharacterBody3D:
				continue
		elif hit.is_empty():
			continue
		var stake := _stake(ArtStyle.PALETTE.crimson if i % 2 else ArtStyle.PALETTE.gold)
		root.add_child(stake)
		stake.global_position = at - Vector3(0, 1.7, 0)
		stake.rotation = Vector3(0.05 * sin(i * 2.3), -a + 0.4 * sin(i * 1.7), 0.05 * cos(i * 3.1))
		var tw := stake.create_tween()
		tw.tween_interval(0.05 * i)
		tw.tween_property(stake, "global_position:y", at.y, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return root


static func duel_ring_end(root: Node3D) -> void:
	if not is_instance_valid(root) or not root.is_inside_tree():
		return
	var tw := root.create_tween().set_parallel()
	for n: Node3D in root.get_children():
		if n is Decal:
			tw.tween_property(n, "modulate:a", 0.0, 0.5)
		else:
			tw.tween_property(n, "position:y", n.position.y - 1.8, 0.5).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(root.queue_free)


## The line round a duel, drawn by the engine (no loop over pixels here).
static func _ring_line(glow: bool) -> GradientTexture2D:
	var key := "ring_glow" if glow else "ring_line"
	if not _duel.has(key):
		var g := Gradient.new()
		var off := Color(0, 0, 0, 1) if glow else Color(1, 1, 1, 0)
		var dim := Color(0.10, 0.07, 0.03, 1) if glow else Color(1, 1, 1, 0.16)
		var on := Color(1.0, 0.72, 0.3, 1) if glow else Color(1, 1, 1, 1)
		g.offsets = PackedFloat32Array([0.0, 0.86, 0.945, 0.952, 0.966, 0.973, 0.98])
		g.colors = PackedColorArray([off, off, dim, on, on, off, off])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 1024
		t.height = 1024
		_duel[key] = t
	return _duel[key]


## A wooden stake with an iron head, a cord and a pennant that hangs in folds.
static func _stake(cloth: Color) -> Node3D:
	if not _duel.has("cloth"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const N := 8
		for i in N:
			var q := []
			for k in [i, i + 1]:
				var u: float = float(k) / N
				var fold := Vector3(0, -0.16 * u * u, 0.05 * sin(u * 7.0) * u)
				var half := 0.17 * (1.0 - u) + 0.004
				q.append(Vector3(0.03 + 0.52 * u, 1.30 + half, 0) + fold)
				q.append(Vector3(0.03 + 0.52 * u, 1.30 - half, 0) + fold)
			for v: Vector3 in [q[0], q[2], q[1], q[1], q[2], q[3], q[0], q[1], q[2], q[1], q[3], q[2]]:
				st.set_smooth_group(0)
				st.add_vertex(v)
		st.generate_normals()
		_duel["cloth"] = st.commit()
	var root := Node3D.new()
	var wood := ArtStyle.toon(ArtStyle.PALETTE.wood_dark, {"outline": true})
	var iron := ArtStyle.toon(Color(0.24, 0.23, 0.25), {"outline": true})
	_cyl(root, 0.026, 0.034, 1.7, Vector3(0, 0.75, 0), wood)
	_cyl(root, 0.0, 0.042, 0.2, Vector3(0, 1.69, 0), iron)
	_cyl(root, 0.04, 0.04, 0.04, Vector3(0, 1.58, 0), iron)
	for y: float in [1.15, 1.45]:
		_cyl(root, 0.036, 0.036, 0.03, Vector3(0, y, 0), ArtStyle.toon(ArtStyle.PALETTE.gold))
	var flag := MeshInstance3D.new()
	flag.mesh = _duel["cloth"]
	flag.material_override = ArtStyle.toon(cloth.darkened(0.12))
	root.add_child(flag)
	return root


## Theatre lighting for duels (art/lighting/env_combat.tres) and back.
static func set_combat_lighting(tree: SceneTree, on: bool) -> void:
	if tree == null or tree.current_scene == null:
		return
	var we := tree.current_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we == null:
		return
	if on:
		if _saved_env == null or _env_owner != we:
			_saved_env = we.environment
			_env_owner = we
		var env := ArtStyle.environment("combat")
		if env:
			we.environment = env
	elif _saved_env and _env_owner == we and is_instance_valid(we):
		we.environment = _saved_env
		_saved_env = null


# --- placeholder weapons -------------------------------------------------------

static func _box(root: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	root.add_child(mi)
	return mi


static func _cyl(root: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = 10
	mi.mesh = c
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	root.add_child(mi)
	return mi


static func _marker(root: Node3D, name: String, pos: Vector3) -> void:
	var m := Marker3D.new()
	m.name = name
	m.position = pos
	root.add_child(m)


## Simple stand-in meshes: grip at the origin, blade along +Y.
static func placeholder_weapon(w: WeaponData) -> Node3D:
	var root := Node3D.new()
	root.name = "PlaceholderWeapon"
	var steel := ArtStyle.toon(Color(0.78, 0.8, 0.84), {"outline": true})
	var wood := ArtStyle.toon(ArtStyle.PALETTE.wood_dark)
	var gold := ArtStyle.toon(ArtStyle.PALETTE.gold)
	var leather := ArtStyle.toon(Color(0.35, 0.2, 0.14))
	match w.kind:
		"dagger":
			_box(root, Vector3(0.05, 0.3, 0.012), Vector3(0, 0.2, 0), steel)
			_box(root, Vector3(0.14, 0.025, 0.03), Vector3(0, 0.05, 0), gold)
			_cyl(root, 0.018, 0.018, 0.1, Vector3(0, 0, 0), leather)
			_marker(root, "Tip", Vector3(0, 0.36, 0))
		"sword":
			_box(root, Vector3(0.065, 0.85, 0.014), Vector3(0, 0.5, 0), steel)
			_box(root, Vector3(0.24, 0.03, 0.04), Vector3(0, 0.07, 0), gold)
			_cyl(root, 0.02, 0.02, 0.17, Vector3(0, -0.02, 0), leather)
			_cyl(root, 0.03, 0.03, 0.04, Vector3(0, -0.11, 0), gold)
			_marker(root, "Tip", Vector3(0, 0.93, 0))
		"greatsword":
			_box(root, Vector3(0.09, 1.25, 0.018), Vector3(0, 0.78, 0), steel)
			_box(root, Vector3(0.36, 0.04, 0.05), Vector3(0, 0.14, 0), gold)
			_cyl(root, 0.022, 0.022, 0.36, Vector3(0, -0.02, 0), leather)
			_marker(root, "Tip", Vector3(0, 1.4, 0))
		"axe":
			_cyl(root, 0.022, 0.026, 0.8, Vector3(0, 0.25, 0), wood)
			_box(root, Vector3(0.24, 0.2, 0.02), Vector3(0.12, 0.55, 0), steel)
			_marker(root, "Tip", Vector3(0.24, 0.55, 0))
		"hammer", "mace":
			var big := w.kind == "hammer"
			_cyl(root, 0.025, 0.03, 1.1 if big else 0.6, Vector3(0, 0.4 if big else 0.2, 0), wood)
			if big:
				_box(root, Vector3(0.36, 0.2, 0.2), Vector3(0, 0.95, 0), ArtStyle.toon(ArtStyle.PALETTE.iron, {"outline": true}))
				_box(root, Vector3(0.38, 0.04, 0.22), Vector3(0, 0.95, 0), gold)
			else:
				_cyl(root, 0.09, 0.09, 0.18, Vector3(0, 0.52, 0), ArtStyle.toon(ArtStyle.PALETTE.iron, {"outline": true}))
			_marker(root, "Tip", Vector3(0, 1.05 if big else 0.6, 0))
		"spear":
			_cyl(root, 0.022, 0.025, 2.0, Vector3(0, 0.5, 0), wood)
			_cyl(root, 0.0, 0.045, 0.28, Vector3(0, 1.62, 0), steel)
			_cyl(root, 0.035, 0.035, 0.05, Vector3(0, 1.47, 0), gold)
			_marker(root, "Tip", Vector3(0, 1.76, 0))
		"staff":
			_cyl(root, 0.025, 0.03, 1.8, Vector3(0, 0.45, 0), wood)
			var orb := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.08
			s.height = 0.16
			orb.mesh = s
			orb.position = Vector3(0, 1.42, 0)
			orb.material_override = ArtStyle.glow(w.spell_color, 3.0)
			root.add_child(orb)
			_cyl(root, 0.06, 0.03, 0.12, Vector3(0, 1.33, 0), gold)
			_marker(root, "Muzzle", Vector3(0, 1.45, 0))
			_marker(root, "Tip", Vector3(0, 1.45, 0))
		"wand":
			_cyl(root, 0.008, 0.016, 0.34, Vector3(0, 0.12, 0), wood)
			var gem := MeshInstance3D.new()
			var g := SphereMesh.new()
			g.radius = 0.025
			g.height = 0.05
			gem.mesh = g
			gem.position = Vector3(0, 0.3, 0)
			gem.material_override = ArtStyle.glow(w.spell_color, 4.0)
			root.add_child(gem)
			_marker(root, "Muzzle", Vector3(0, 0.32, 0))
		"crossbow":
			# Held like a rifle: +Y points down the line of fire.
			_box(root, Vector3(0.06, 0.7, 0.08), Vector3(0, 0.2, 0), wood)
			_box(root, Vector3(0.62, 0.04, 0.04), Vector3(0, 0.5, 0), ArtStyle.toon(ArtStyle.PALETTE.iron), Vector3(0, 0, 0))
			_box(root, Vector3(0.6, 0.006, 0.006), Vector3(0, 0.44, -0.0), ArtStyle.toon(ArtStyle.PALETTE.ivory))
			_box(root, Vector3(0.03, 0.04, 0.03), Vector3(0, 0.55, 0), gold)
			_marker(root, "Muzzle", Vector3(0, 0.58, -0.05))
		"bow":
			# Held upright in the left hand.
			for side in [-1.0, 1.0]:
				_box(root, Vector3(0.03, 0.62, 0.03), Vector3(0, 0.0 + side * 0.33, 0.06), wood, Vector3(-side * 0.3, 0, 0))
			_box(root, Vector3(0.006, 1.2, 0.006), Vector3(0, 0, 0.22), ArtStyle.toon(ArtStyle.PALETTE.ivory))
			_marker(root, "Muzzle", Vector3(0, 0, -0.1))
		"shield":
			var sh := _cyl(root, 0.36, 0.36, 0.05, Vector3(0, 0, -0.06), ArtStyle.toon(ArtStyle.PALETTE.wood, {"outline": true}), Vector3(PI * 0.5, 0, 0))
			_cyl(sh, 0.09, 0.09, 0.07, Vector3(0, -0.02, 0), gold)
			_cyl(sh, 0.37, 0.37, 0.03, Vector3.ZERO, ArtStyle.toon(ArtStyle.PALETTE.crimson))
	return root

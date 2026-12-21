class_name SecretPlace
extends Node3D
## One hidden place, alive: builds itself (SecretBuilder), then runs its
## doors, puzzle, cache and guardians, and tells the Secrets autoload when the
## player finds it. State lives in _secrets().state(id) (saved in
## SaveGame.extra["secrets"]):
##   found, solved, seal_open, opened_once, looted_day, sockets

const FOUND_RADIUS := {"grotto": 6.5, "vault": 7.5, "ring": 12.0, "spire": 4.5, "buried": 6.0,
	"shelf": 6.0, "crack": 4.5, "moonstone": 4.0}
const WHISPER_RADIUS := 70.0
const RUNE_TIME := 40.0

var def: Dictionary
var st: Dictionary            # live state dictionary (owned by Secrets)
var anchors: Dictionary
var ground: Callable
var probe: Callable
var gen: BeyondWorldGen       # beyond only (guards)
var seed_value := 1

var _chest: Node3D
var _lid: Node3D
var _chest_spot: SecretSpot
var _pieces: Array = []       # puzzle pieces: Node3D
var _piece_state: Array = []
var _flames: Array = []
var _progress := 0
var _rune_timer := 0.0
var _seal: Node3D
var _seal_glow: MeshInstance3D
var _sockets: Array = []      # MeshInstance3D per socket
var _moon_face: MeshInstance3D
var _whispered := false
var _rng := RandomNumberGenerator.new()


## The Secrets autoload (looked up at run time, so this class also compiles in
## --script test runs where autoload names aren't globals).
static func _secrets() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Secrets")


func setup() -> void:
	_rng.seed = seed_value
	set_process(false)   # nothing to find until it is whole (it may build over several frames)
	anchors = await SecretBuilder.build(self, def, ground, seed_value, probe)
	await preload("res://scripts/ui/loading/load_pace.gd").rest("secret: built")
	if not is_inside_tree():   # the player left before the paced build finished
		return
	match String(def.form):
		"grotto", "vault":
			_make_seal(String(def.get("seal", "open")))
			_make_chest(anchors.chest)
			_make_side_chests()
		"ring":
			_make_puzzle()
			_make_chest(anchors.casket, true)
		"spire", "shelf":
			_make_chest(anchors.chest)
		"buried":
			_make_dig()
		"crack":
			_make_crack()
		"moonstone":
			_make_moonstone()
	set_process(true)


func _process(delta: float) -> void:
	var p: Node3D = _secrets().player_body()
	if p == null:
		return
	var inner := global_transform * (anchors.get("inner", Vector3.ZERO) as Vector3)
	var d: float = p.global_position.distance_to(inner)
	if not st.get("found", false):
		if d < float(FOUND_RADIUS.get(def.form, 6.0)) and absf(p.global_position.y - inner.y) < 4.0:
			_secrets().discover(self)
		elif not _whispered and d < WHISPER_RADIUS * (1.0 + SkillRuntime.total("secret_sense")):
			_whispered = true
			_secrets().whisper(self)
	if _rune_timer > 0.0:
		_rune_timer -= delta
		_secrets().set_status("Runes awake: %d of %d   %d s" % [_progress, _pieces.size(), ceili(_rune_timer)])
		if _rune_timer <= 0.0:
			_fail("The runes cool and go dark.")
	if _moon_face:
		var night := WorldTime.is_night()
		_moon_face.material_override = SecretMats.get_mat("moon" if night else "moon_dim")
	if _seal_glow and def.get("seal", "") == "moon" and not st.get("seal_open", false):
		_seal_glow.material_override = SecretMats.get_mat("moon" if WorldTime.is_night() else "moon_dim")


func _spot(at: Vector3, radius: float, text: Callable, action: Callable, parent: Node3D = null) -> SecretSpot:
	var s := SecretSpot.new()
	s.radius = radius
	s.text = text
	s.action = action
	(parent if parent else self).add_child(s)
	s.position = at
	return s


func _mesh(tm: TownMesh, parent: Node3D, name_: String, shadows := true) -> MeshInstance3D:
	return SecretMats.commit(tm, parent, name_, shadows)


# --- The cache -------------------------------------------------------------

func _make_chest(xf: Transform3D, casket := false) -> void:
	_chest = Node3D.new()
	_chest.name = "Cache"
	_chest.transform = xf
	add_child(_chest)
	var th := SecretCatalog.theme(def.theme)
	if not casket:
		# A proper chest (ChestModels), finer the deeper the secret.
		var sk := ChestModels.pick(clampi(int(def.tier) + 2, 3, 5), String(def.theme), ChestModels.seed_at(xf.origin))
		if sk == "casket":
			sk = "reliquary"   # _set_lid swings lids; the casket's slab slides
		var ci := ChestModels.make(_chest, sk, ChestModels.seed_at(xf.origin))
		_lid = ci.pivot
		var cshape := CollisionShape3D.new()
		var cbs := BoxShape3D.new()
		cbs.size = ci.size
		cshape.shape = cbs
		cshape.position = Vector3(0, cbs.size.y * 0.5, 0)
		var cbody := StaticBody3D.new()
		cbody.add_child(cshape)
		_chest.add_child(cbody)
		if _is_empty():
			_set_lid(true, false)
		_chest_spot = _spot(Vector3(0, 0.6, 0.9), 2.2, _chest_text, _open_chest, _chest)
		return
	var tm := TownMesh.new()
	if casket:
		tm.box(Vector3(0, 0.45, 0), Vector3(1.9, 0.9, 1.0), String(th.stone))
		tm.box(Vector3(0, 0.08, 0), Vector3(2.1, 0.16, 1.2), String(th.stone))
		tm.box(Vector3(0, 0.5, 0.505), Vector3(1.5, 0.5, 0.02), "carved" if th.stone != "stone_black" else "carved_dark", Vector3.ZERO, false)
	else:
		tm.box(Vector3(0, 0.3, 0), Vector3(1.1, 0.6, 0.7), "wood_dark")
		for x in [-0.42, 0.0, 0.42]:
			tm.box(Vector3(x, 0.3, 0), Vector3(0.08, 0.62, 0.72), "iron", Vector3.ZERO, false)
		tm.box(Vector3(0, 0.42, 0.36), Vector3(0.16, 0.2, 0.04), "brass", Vector3.ZERO, false)
	_mesh(tm, _chest, "Body")
	var pivot := Node3D.new()
	pivot.name = "LidPivot"
	pivot.position = Vector3(0, 0.9, -0.5) if casket else Vector3(0, 0.6, -0.35)
	_chest.add_child(pivot)
	var lt := TownMesh.new()
	if casket:
		lt.box(Vector3(0, 0.14, 0.5), Vector3(2.0, 0.28, 1.1), String(th.stone), Vector3.ZERO, false)
		lt.box(Vector3(0, 0.3, 0.5), Vector3(1.4, 0.06, 0.6), String(th.glow), Vector3.ZERO, false)
	else:
		lt.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.55, 0, 0.35)))
		lt.cyl(Vector3.ZERO, 0.35, 1.1, "wood_dark", 10)
		lt.pop()
		for x in [-0.42, 0.42]:
			lt.box(Vector3(x, 0.18, 0.35), Vector3(0.08, 0.4, 0.74), "iron", Vector3.ZERO, false)
	_mesh(lt, pivot, "Lid")
	_lid = pivot
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.0, 0.9, 1.1) if casket else Vector3(1.1, 0.6, 0.7)
	shape.shape = bs
	shape.position = Vector3(0, bs.size.y * 0.5, 0)
	var body := StaticBody3D.new()
	body.add_child(shape)
	_chest.add_child(body)
	if _is_empty():
		_set_lid(true, false)
	_chest_spot = _spot(Vector3(0, 0.6, 0.9), 2.2, _chest_text, _open_chest, _chest)


## Deep caves: ordinary loot chests (LootCache, refill daily) in the side
## niches, a tier below the main cache.
func _make_side_chests() -> void:
	if not anchors.has("side_chests") or "--no-loot" in OS.get_cmdline_user_args():
		return
	var tier := clampi(int(def.tier) - 1, 2, 4)
	for xf: Transform3D in anchors.side_chests:
		var g := global_transform * xf
		LootCache.spawn(self, g.origin, String(def.theme), tier, g.basis.get_euler().y)


func _is_empty() -> bool:
	var d := int(st.get("looted_day", -999))
	return d > -999 and WorldTime.day() - d < SecretCatalog.RESTOCK_DAYS


func _locked() -> bool:
	if def.form == "ring":
		return not st.get("solved", false)
	return false


func _chest_text() -> String:
	if _locked():
		return "The casket is sealed fast"
	if _is_empty():
		return ""
	return "Open the " + ("casket" if def.form == "ring" else "cache")


func _set_lid(open: bool, animate := true) -> void:
	if _lid == null:
		return
	var target := Vector3(-1.9, 0, 0) if open else Vector3.ZERO
	if def.form == "ring":
		target = Vector3.ZERO
		var pos := Vector3(0, 0.9, -0.5) + (Vector3(0, -0.2, -1.2) if open else Vector3.ZERO)
		if animate:
			create_tween().tween_property(_lid, "position", pos, 1.4).set_trans(Tween.TRANS_SINE)
		else:
			_lid.position = pos
		return
	if animate:
		create_tween().tween_property(_lid, "rotation", target, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_lid.rotation = target


func _open_chest() -> void:
	if _locked():
		_secrets().notice("Sealed. Something here must be set right first.")
		SecretSfx.play("grind", _chest, 1.4, -8.0)
		return
	if _is_empty():
		return
	var first: bool = not st.get("opened_once", false)
	st["opened_once"] = true
	st["looted_day"] = WorldTime.day()
	_set_lid(true)
	SecretSfx.play("open", _chest)
	var loot: Dictionary = _secrets().roll_cache(def, first, _rng)
	var bag := LootBag.new()
	bag.items = loot.items
	bag.gold = loot.gold
	bag.owner_name = String(def.name)
	get_parent().add_child(bag)
	bag.global_position = _chest.global_transform * Vector3(0, 0.0, 1.0)
	bag.title = "Cache: " + String(def.name).trim_prefix("The ")
	Combat.events.loot_dropped.emit(bag)
	_secrets().notice("You open the cache. Take what you can carry (E).")
	_secrets().save_soon()
	if first and def.has("guards"):
		get_tree().create_timer(1.2).timeout.connect(_release_guards)


func _release_guards() -> void:
	if gen == null:
		return
	var parent := get_parent()
	var base := global_transform * (anchors.get("approach", Vector3(0, 0, 10)) as Vector3)
	var lvl := 1 + int(def.tier) * 2
	_secrets().notice("Something stirs. The place had keepers.")
	var ids: Array = def.guards
	for i in ids.size():
		var id := StringName(ids[i])
		if not MobCatalog.has(id):
			continue
		var a := TAU * i / ids.size()
		var xz := Vector2(base.x, base.z) + Vector2.from_angle(a) * 4.0
		var m := Mob.create(id, lvl)
		m.ground_height = gen.height_at
		var y := gen.height_at(xz.x, xz.y) + 0.3
		if MobCatalog.get_def(id).get("flying", false):
			y += float(MobCatalog.get_def(id).get("hover", 3.0))
		m.position = Vector3(xz.x, y, xz.y)
		m.home = Vector3(xz.x, y, xz.y)
		parent.add_child(m)


# --- Seals -----------------------------------------------------------------

func _make_seal(seal: String) -> void:
	var mouth: Vector3 = anchors.mouth
	var hw: float = anchors.get("hw", 1.35)
	var th := SecretCatalog.theme(def.theme)
	match seal:
		"cracked":
			if st.get("seal_open", false):
				return
			var b := SecretBarrier.new()
			b.name = "CrackedSeal"
			add_child(b)
			b.position = mouth + Vector3(0, 0, -0.3)
			var tm := TownMesh.new()
			for k in 9:
				var x := (k % 3 - 1) * hw * 0.62
				var y := 0.5 + (k / 3) * 1.0
				tm.blob(Vector3(x, y, 0), Vector3(hw * 0.4, 0.55, 0.45), String(th.rock), 7, 4)
			tm.box(Vector3(-0.1, 1.6, 0.42), Vector3(0.06, 2.4, 0.04), "void" if false else "stone_dark", Vector3(0, 0, 14), false)
			tm.box(Vector3(0.35, 1.2, 0.42), Vector3(0.05, 1.2, 0.04), "stone_dark", Vector3(0, 0, -30), false)
			_mesh(tm, b, "Rubble")
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(hw * 2.0 + 0.4, 3.4, 1.0)
			cs.shape = bs
			cs.position = Vector3(0, 1.7, 0)
			b.add_child(cs)
			b.broken.connect(func():
				st["seal_open"] = true
				_secrets().notice("The stones give way. Cold air breathes out of the dark.")
				_secrets().save_soon())
			_dust_draft(mouth + Vector3(0, 1.0, 0.6))
		"illusory":
			_motes(mouth + Vector3(0, 1.8, 1.4), Color(0.85, 1.0, 0.8) if def.theme != "ashen" else Color(1.0, 0.6, 0.3))
		"moon", "sigils":
			var door := StaticBody3D.new()
			door.name = "Door"
			add_child(door)
			door.position = mouth + Vector3(0, 0, -0.2)
			var w := hw * 2.0 + 0.2
			var h := 3.3 if seal == "moon" else 4.4
			var tm := TownMesh.new()
			tm.box(Vector3(0, h * 0.5, 0), Vector3(w, h, 0.5), "carved" if seal == "moon" else "carved_dark")
			tm.box(Vector3(0, h * 0.5, 0.26), Vector3(0.05, h * 0.9, 0.03), "stone_dark", Vector3.ZERO, false)
			_mesh(tm, door, "Slab")
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(w, h, 0.6)
			cs.shape = bs
			cs.position = Vector3(0, h * 0.5, 0)
			door.add_child(cs)
			_seal = door
			if seal == "moon":
				var gm := TownMesh.new()
				gm.cyl(Vector3.ZERO, 0.62, 0.05, "moon", 20)
				_seal_glow = _mesh(gm, door, "Moon", false)
				_seal_glow.rotation = Vector3(PI * 0.5, 0, 0)
				_seal_glow.position = Vector3(0, h * 0.62, 0.27)
				# the crescent's shadow
				var sh := TownMesh.new()
				sh.cyl(Vector3.ZERO, 0.5, 0.06, "carved", 20)
				var shadow := _mesh(sh, door, "MoonShade")
				shadow.rotation = Vector3(PI * 0.5, 0, 0)
				shadow.position = Vector3(0.22, h * 0.62 + 0.12, 0.29)
			else:
				for p in anchors.get("sockets", []):
					var sm := MeshInstance3D.new()
					var sph := SphereMesh.new()
					sph.radius = 0.2
					sph.height = 0.4
					sm.mesh = sph
					add_child(sm)
					sm.position = p
					_sockets.append(sm)
				_update_sockets()
			if st.get("seal_open", false):
				door.position.y -= h + 0.2
				door.visible = false
				for c in door.get_children():
					if c is CollisionShape3D:
						(c as CollisionShape3D).disabled = true
			else:
				_spot(mouth + Vector3(0, 1.2, 1.2), 2.8, _door_text, _use_door)


func _door_text() -> String:
	if st.get("seal_open", false):
		return ""
	if def.seal == "moon":
		return "Touch the carved moon"
	var have: int = _secrets().carried_sigils().size()
	return "Set your Warden Sigils (%d carried, %d of 7 in place)" % [have, int(st.get("sockets", 0))] if have > 0 else "Seven sockets, %d filled" % int(st.get("sockets", 0))


func _use_door() -> void:
	if def.seal == "moon":
		if not WorldTime.is_night():
			_secrets().notice("The carved moon is cold and dark. It wants the night sky.")
			SecretSfx.play("grind", _seal, 1.5, -10.0)
			return
		_open_door(3.3)
		return
	var carried: Array = _secrets().carried_sigils()
	if carried.is_empty():
		_secrets().notice("Seven sockets, shaped for the Wardens' sigils. %d are filled." % int(st.get("sockets", 0)))
		return
	for id in carried:
		PlayerData.remove_item(id, 1)
		st["sockets"] = int(st.get("sockets", 0)) + 1
	_update_sockets()
	SecretSfx.play("rune", _seal, 1.0)
	if int(st.sockets) >= SecretCatalog.SIGIL_COUNT:
		_secrets().notice("The seventh sigil catches. Deep in the hill, something heavy begins to move.")
		get_tree().create_timer(1.2).timeout.connect(_open_door.bind(4.4))
	else:
		_secrets().notice("The sigils sink into their sockets and glow. %d of 7." % int(st.sockets))
	_secrets().save_soon()


func _update_sockets() -> void:
	for i in _sockets.size():
		(_sockets[i] as MeshInstance3D).material_override = SecretMats.get_mat("sigil_gold" if i < int(st.get("sockets", 0)) else "rune_dim")


func _open_door(h: float) -> void:
	st["seal_open"] = true
	SecretSfx.play("grind", _seal, 0.6, 4.0)
	var tw := create_tween()
	tw.tween_property(_seal, "position:y", _seal.position.y - h - 0.2, 3.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		for c in _seal.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = true
		_seal.visible = false)
	_secrets().notice("The door sinks into the floor." if def.seal == "moon" else "The Vault stands open.")
	_secrets().save_soon()


func _dust_draft(at: Vector3) -> void:
	var p := _particles(at, Color(0.8, 0.75, 0.66, 0.35), 16, 3.0)
	p.direction = Vector3(0, 0.2, 1)
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.8


func _motes(at: Vector3, col: Color) -> void:
	var p := _particles(at, col, 18, 4.0)
	p.direction = Vector3(0, 0, -1)
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.6
	p.emission_box_extents = Vector3(3.0, 1.6, 2.0)
	var m := p.material_override as StandardMaterial3D
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.0


func _particles(at: Vector3, col: Color, n: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = at
	p.amount = n
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.2, 1.2, 0.3)
	p.spread = 25.0
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 4
	sm.rings = 2
	p.mesh = sm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = col
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = mm
	add_child(p)
	return p


# --- Puzzles -------------------------------------------------------------------

const BELL_WORDS := ["smallest", "small", "large", "largest"]
const BELL_PITCH := [1.5, 1.26, 1.0, 0.75]


func _make_puzzle() -> void:
	var kind := String(def.get("puzzle", ""))
	var spots: Array = anchors.get("pieces", [])
	var th := SecretCatalog.theme(def.theme)
	var solved: bool = st.get("solved", false)
	match kind:
		"braziers":
			var order := range(1, spots.size() + 1)
			_shuffle(order)
			for i in spots.size():
				var n := Node3D.new()
				n.position = spots[i]
				add_child(n)
				var tm := TownMesh.new()
				tm.cyl(Vector3.ZERO, 0.42, 0.25, String(th.stone), 10)
				tm.cyl(Vector3(0, 0.25, 0), 0.16, 1.0, "iron" if def.theme != "deepwood" else "bark", 8, 0.12)
				tm.lathe(Vector3(0, 1.2, 0), [Vector2(0.1, 0), Vector2(0.55, 0.2), Vector2(0.62, 0.42), Vector2(0.5, 0.45)], 12, "iron")
				if def.theme == "highlands":
					tm.blob(Vector3(0, 1.82, -0.48), Vector3(0.2, 0.18, 0.3), "bone", 7, 4)
					for sx in [-1.0, 1.0]:
						# a ram's curled horn
						var hp: Array = []
						var hr: Array = []
						for k in 9:
							var t := k / 8.0
							var ang := t * PI * 1.5
							hp.append(Vector3(sx * (0.22 + 0.32 * sin(ang * 0.5) + t * 0.08), 1.95 + sin(ang) * 0.3, -0.5 - cos(ang) * 0.3 + 0.3))
							hr.append(lerpf(0.09, 0.025, t))
						tm.tube(hp, hr, "parchment", 6)
				# notches cut into the foot: how many tells the order
				for k in int(order[i]):
					var a: float = PI + (k - (int(order[i]) - 1) * 0.5) * 0.32
					tm.box(Vector3(sin(a) * 0.43, 0.14, cos(a) * 0.43), Vector3(0.05, 0.18, 0.04), String(th.glow) if def.theme == "deepwood" else "stone_dark", Vector3(0, rad_to_deg(a), 0), false)
				_mesh(tm, n, "Brazier")
				var cs := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.5
				cyl.height = 1.6
				cs.shape = cyl
				cs.position = Vector3(0, 0.8, 0)
				var sb := StaticBody3D.new()
				sb.add_child(cs)
				n.add_child(sb)
				var flame := _flame(n, Vector3(0, 1.62, 0), th)
				flame.visible = solved
				_flames.append(flame)
				_pieces.append(n)
				_piece_state.append(order[i])
				var idx := i
				_spot(Vector3(0, 1.0, 0), 2.2, func(): return "" if st.get("solved", false) or flame.visible else "Light the brazier (%d notch%s at its foot)" % [order[idx], "" if order[idx] == 1 else "es"],
					func(): _light_brazier(idx), n)
		"bells":
			var seq: Array = []
			for k in 5:
				seq.append(_rng.randi_range(0, spots.size() - 1))
			if seq[0] == seq[1]:
				seq[1] = (seq[1] + 1) % spots.size()
			_piece_state = seq
			for i in spots.size():
				var n := Node3D.new()
				n.position = spots[i]
				n.rotation.y = atan2(-spots[i].x, -spots[i].z)
				add_child(n)
				var tm := TownMesh.new()
				var size := 0.32 + i * 0.12
				for sx in [-1.0, 1.0]:
					tm.box(Vector3(sx * 0.85, 1.3, 0), Vector3(0.22, 2.6, 0.22), "wood_dark" if def.theme == "mire" else String(th.stone))
				tm.box(Vector3(0, 2.6, 0), Vector3(2.1, 0.24, 0.3), "wood_dark" if def.theme == "mire" else String(th.stone))
				_mesh(tm, n, "Frame")
				var hang := Node3D.new()
				hang.position = Vector3(0, 2.48, 0)
				n.add_child(hang)
				var bt := TownMesh.new()
				var mat := "bronze" if def.theme != "shimmer" else ("prism" if i % 2 == 0 else "prism_teal")
				if def.theme == "shimmer":
					bt.push(Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, -0.1, 0)))
					bt.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(size * 0.55, size * 0.4), Vector2(size * 0.4, size * 3.2), Vector2(0, size * 4.0)], 6, mat)
					bt.pop()
				else:
					bt.lathe(Vector3(0, -size * 2.6, 0), [Vector2(size * 1.25, 0), Vector2(size * 1.1, size * 0.3), Vector2(size * 0.75, size * 1.5), Vector2(size * 0.6, size * 2.3), Vector2(0, size * 2.6)], 14, mat)
					bt.cyl(Vector3(0, -size * 2.5, 0), 0.04, size * 2.0, "iron", 5)
				_mesh(bt, hang, "Bell")
				_pieces.append(hang)
				var idx := i
				_spot(Vector3(0, 1.2, 0.6), 2.4, func(): return "" if st.get("solved", false) else "Ring the %s bell" % BELL_WORDS[idx],
					func(): _ring_bell(idx), n)
			_hint_stone(seq)
		"statues":
			for i in spots.size():
				var n := Node3D.new()
				n.position = spots[i]
				add_child(n)
				var tm := TownMesh.new()
				tm.cyl(Vector3.ZERO, 0.75, 0.45, String(th.stone), 14, -1.0, true)
				_mesh(tm, n, "Plinth")
				var fig := Node3D.new()
				fig.position = Vector3(0, 0.45, 0)
				n.add_child(fig)
				var ft := TownMesh.new()
				var mat := String(th.stone) if def.theme != "shimmer" else "rock_lilac"
				ft.lathe(Vector3.ZERO, [Vector2(0.5, 0), Vector2(0.42, 1.1), Vector2(0.34, 1.7), Vector2(0.44, 1.85), Vector2(0, 2.0)], 10, mat)
				ft.blob(Vector3(0, 2.3, 0), Vector3(0.26, 0.3, 0.28), mat, 8, 5)
				# the watcher's face and pointing arm (it looks along +Z)
				ft.box(Vector3(0, 2.32, 0.24), Vector3(0.24, 0.08, 0.06), String(th.glow), Vector3.ZERO, false)
				ft.tube([Vector3(0.3, 1.75, 0.0), Vector3(0.34, 1.7, 0.45), Vector3(0.3, 1.78, 0.9)], [0.11, 0.09, 0.07], mat, 6)
				_mesh(ft, fig, "Watcher")
				var home := atan2(-spots[i].x, -spots[i].z)
				var facing := 0 if solved else _rng.randi_range(1, 3)
				fig.rotation.y = home + facing * PI * 0.5
				_pieces.append(fig)
				_piece_state.append(facing)
				var idx := i
				_spot(Vector3(0, 1.0, 0), 2.3, func(): return "" if st.get("solved", false) else "Turn the watcher",
					func(): _turn_statue(idx), n)
		"runes":
			for i in spots.size():
				var n := Node3D.new()
				n.position = spots[i]
				n.rotation.y = atan2(-spots[i].x, -spots[i].z)
				add_child(n)
				var tm := TownMesh.new()
				tm.push(Transform3D(Basis(Vector3.FORWARD, _rng.randf_range(-0.1, 0.1)), Vector3.ZERO))
				tm.box(Vector3(0, 1.0, 0), Vector3(0.9, 2.4, 0.55), String(th.stone))
				tm.pop()
				_mesh(tm, n, "Stone")
				var face := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.36, 0.7, 0.04)
				face.mesh = bm
				face.position = Vector3(0, 1.45, 0.29)
				face.material_override = SecretMats.get_mat("ember_seam" if solved else "ember_dim")
				n.add_child(face)
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(0.9, 2.4, 0.55)
				cs.shape = bs
				cs.position = Vector3(0, 1.0, 0)
				var sb := StaticBody3D.new()
				sb.add_child(cs)
				n.add_child(sb)
				_pieces.append(face)
				_piece_state.append(false)
				var idx := i
				_spot(Vector3(0, 1.0, 0.6), 2.2, func(): return "" if st.get("solved", false) or _piece_state[idx] else "Touch the rune",
					func(): _touch_rune(idx), n)


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


func _flame(parent: Node3D, at: Vector3, th: Dictionary) -> Node3D:
	var f := Node3D.new()
	f.position = at
	parent.add_child(f)
	var tm := TownMesh.new()
	var glow := "mushroom_glow" if def.theme == "deepwood" else "fire"
	tm.lathe(Vector3.ZERO, [Vector2(0.3, 0), Vector2(0.34, 0.15), Vector2(0.16, 0.55), Vector2(0, 0.85)], 8, glow)
	_mesh(tm, f, "Fire", false)
	var l := OmniLight3D.new()
	l.light_color = th.light if def.theme == "deepwood" else Color(1.0, 0.6, 0.25)
	l.light_energy = 1.4
	l.omni_range = 7.0
	l.position = Vector3(0, 0.5, 0)
	f.add_child(l)
	var tw := f.create_tween().set_loops()
	tw.tween_property(f, "scale", Vector3(1.05, 1.15, 1.05), 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(f, "scale", Vector3(0.95, 0.9, 0.95), 0.4).set_trans(Tween.TRANS_SINE)
	return f


func _light_brazier(i: int) -> void:
	var flame := _flames[i] as Node3D
	if int(_piece_state[i]) != _progress + 1:
		_fail("The flames gutter and die. That was not the order.")
		return
	_progress += 1
	flame.visible = true
	SecretSfx.play("flame", _pieces[i])
	if _progress >= _pieces.size():
		_solve()


func _ring_bell(i: int) -> void:
	var hang := _pieces[i] as Node3D
	SecretSfx.play("bell", hang, BELL_PITCH[i])
	var tw := create_tween()
	tw.tween_property(hang, "rotation:x", 0.35, 0.18).set_trans(Tween.TRANS_SINE)
	tw.tween_property(hang, "rotation:x", -0.22, 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(hang, "rotation:x", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	var seq := _piece_state
	if int(seq[_progress]) == i:
		_progress += 1
		if _progress >= seq.size():
			get_tree().create_timer(1.0).timeout.connect(_solve)
	else:
		_progress = 1 if int(seq[0]) == i else 0


func _turn_statue(i: int) -> void:
	var fig := _pieces[i] as Node3D
	_piece_state[i] = (int(_piece_state[i]) + 1) % 4
	SecretSfx.play("grind", fig)
	create_tween().tween_property(fig, "rotation:y", fig.rotation.y + PI * 0.5, 0.8).set_trans(Tween.TRANS_SINE)
	for s in _piece_state:
		if int(s) != 0:
			return
	get_tree().create_timer(0.9).timeout.connect(_solve)


func _touch_rune(i: int) -> void:
	if _piece_state[i]:
		return
	_piece_state[i] = true
	_progress += 1
	(_pieces[i] as MeshInstance3D).material_override = SecretMats.get_mat("ember_seam")
	SecretSfx.play("rune", _pieces[i], 0.8 + _progress * 0.12)
	if _progress == 1:
		_rune_timer = RUNE_TIME
		_secrets().notice("The rune flares. The others wait, still cold... be quick.")
	if _progress >= _pieces.size():
		_rune_timer = 0.0
		_secrets().set_status("")
		_solve()


func _fail(msg: String) -> void:
	_progress = 0
	_rune_timer = 0.0
	_secrets().set_status("")
	SecretSfx.play("fail", self)
	_secrets().notice(msg)
	match String(def.get("puzzle", "")):
		"braziers":
			for f in _flames:
				(f as Node3D).visible = false
		"runes":
			for i in _pieces.size():
				_piece_state[i] = false
				(_pieces[i] as MeshInstance3D).material_override = SecretMats.get_mat("ember_dim")


func _solve() -> void:
	if st.get("solved", false):
		return
	st["solved"] = true
	SecretSfx.play("solved", self)
	_set_casket_open()
	var sigil := StringName(def.get("sigil", ""))
	if sigil != &"":
		PlayerData.add_item(sigil, 1)
		_secrets().notice("Solved. A Warden Sigil rises from the dais: %s." % PlayerData.item(sigil).name)
	else:
		_secrets().notice("Solved. Something unlatches.")
	_secrets().on_solved(self)
	_secrets().save_soon()


func _set_casket_open() -> void:
	# the casket's lid slides back; the cache itself opens with E
	if _lid and def.form == "ring":
		var tw := create_tween()
		tw.tween_property(_lid, "position", Vector3(0, 0.9, -0.5) + Vector3(0, 0.05, -0.55), 1.4).set_trans(Tween.TRANS_SINE)


## The worn stone that shows the bell hymn: bell shapes, smallest to largest.
func _hint_stone(seq: Array) -> void:
	var xf: Transform3D = anchors.hint
	var n := Node3D.new()
	n.transform = xf
	add_child(n)
	var tm := TownMesh.new()
	var th := SecretCatalog.theme(def.theme)
	for k in seq.size():
		var s := 0.07 + int(seq[k]) * 0.035
		var x := (k - (seq.size() - 1) * 0.5) * 0.38
		tm.lathe(Vector3(x, -0.1, 0.27), [Vector2(s * 1.2, 0), Vector2(s * 0.7, s * 1.6), Vector2(0, s * 2.2)], 8, String(th.glow) if def.theme == "shimmer" else "bronze")
	_mesh(tm, n, "Hymn", false)
	var words: Array = seq.map(func(i): return BELL_WORDS[i])
	_spot(Vector3(0, 0, 0.6), 2.4, func(): return "Read the worn stone", func():
		_secrets().notice("Bells are carved in a row: %s." % ", ".join(words)), n)


# --- Buried, the Crack, the Moonwell -----------------------------------------

func _make_dig() -> void:
	var dug: bool = st.get("seal_open", false)
	var xf: Transform3D = anchors.chest
	_make_chest(xf)
	if not dug:
		_chest.position.y -= 1.3
		_chest.visible = false
		_chest_spot.radius = 0.0
		_spot(anchors.dig + Vector3(0, 0.5, 0), 2.6, func(): return "" if st.get("seal_open", false) else "Dig here", func():
			st["seal_open"] = true
			SecretSfx.play("grind", self, 1.6)
			_secrets().notice("You dig. A box of old wood comes up out of the earth.")
			_chest.visible = true
			var tw := create_tween()
			tw.tween_interval(0.6)
			tw.tween_property(_chest, "position:y", xf.origin.y, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func(): _chest_spot.radius = 2.2)
			_secrets().save_soon())


func _make_crack() -> void:
	var altar: Vector3 = anchors.altar
	var sig := MeshInstance3D.new()
	var tm := TownMesh.new()
	tm.cyl(Vector3.ZERO, 0.16, 0.05, "sigil_gold", 6)
	tm.cyl(Vector3(0, 0.05, 0), 0.08, 0.03, "rune", 6)
	sig = _mesh(tm, self, "Sigil", false)
	sig.position = altar + Vector3(0, 0.02, 0)
	sig.visible = not st.get("solved", false)
	var tw := sig.create_tween().set_loops()
	tw.tween_property(sig, "rotation:y", TAU, 6.0).from(0.0)
	_spot(altar + Vector3(0, 0, 0.6), 2.2, func(): return "" if st.get("solved", false) else "Take the sigil", func():
		st["solved"] = true
		sig.visible = false
		PlayerData.add_item(&"warden_sigil_wall", 1)
		SecretSfx.play("solved", self)
		_secrets().notice("You take the Warden Sigil of the Wall. Read the tablet behind the altar.")
		_secrets().on_solved(self)
		_secrets().save_soon())
	_spot(anchors.tablet + Vector3(0, 0, 1.0), 2.4, func(): return "Read the tablet", func():
		_secrets().notice(SecretCatalog.get_place("whispering_crack").lore, 9.0))
	_dust_draft(Vector3(0, 1.2, 1.5))


func _make_moonstone() -> void:
	var xf: Transform3D = anchors.face
	var tm := TownMesh.new()
	# the chart: the Wall as a line, the land beyond as scattered marks
	tm.box(Vector3(0, -0.32, 0), Vector3(1.4, 0.04, 0.02), "moon", Vector3.ZERO, false)
	for k in 7:
		tm.box(Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.15, 0.35), 0), Vector3(0.07, 0.07, 0.02), "moon", Vector3(0, 0, 45), false)
	tm.cyl(Vector3(0.45, 0.32, 0), 0.09, 0.02, "moon", 10)
	_moon_face = _mesh(tm, self, "Chart", false)
	_moon_face.transform = xf
	_spot(xf.origin + Vector3(0, 0, 0.8), 2.2, func(): return "Read the stone", func():
		if not WorldTime.is_night():
			_secrets().notice("A weathered stone. Something is carved here, too faint to read by daylight.")
			return
		if st.get("solved", false):
			_secrets().notice("By moonlight, the chart glows. You already copied it.")
			return
		st["solved"] = true
		PlayerData.add_item(&"old_wardens_chart", 1)
		SecretSfx.play("solved", self)
		var named: Array = _secrets().reveal_some(3)
		_secrets().notice("By moonlight the carving becomes a chart. You copy it: %s." % (", ".join(named) if not named.is_empty() else "places you already know"), 8.0)
		_secrets().on_solved(self)
		_secrets().save_soon())

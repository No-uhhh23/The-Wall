class_name PlayerAssist
extends Node
## Rides on the local player (Essentials adds it as a child of the body that
## has a PlayerController). Small things the genre expects:
##   * the quick slot (5 or R / D-pad up): uses the potion in it; F / LB + D-pad right puts the next one in,
##   * toggle sprint and toggle block (accessibility options),
##   * right-stick camera for controllers,
##   * mark a spot on the compass (T / D-pad down),
##   * controller rumble on hits taken,
##   * the tips that depend on what happens to you (first fight, low health,
##     a pack nearby, death).

const QuickSlot := preload("res://scripts/ui/quick_slot.gd")
const STICK_SPEED := 2.6      # radians per second at full tilt

var body: Node3D
var controller: Node
var hud: EssentialsHud

var _sprint_on := false
var _block_on := false
var _idle_t := 0.0
var _check_t := 0.0


func _ready() -> void:
	body = get_parent() as Node3D
	controller = body.get_node_or_null("PlayerController")
	process_physics_priority = -20     # before PlayerController reads "sprint"
	Combat.events.hit_landed.connect(_on_hit)
	Combat.events.loot_dropped.connect(_on_loot_dropped)
	Sip.warm(self)
	PlayerData.notifier.changed.connect(_on_bag)
	var h := Combat.health_of(body)
	if h:
		h.died.connect(_on_died)


func _on_bag(what: String) -> void:
	if what == "items":
		Sip.warm(self)


func _exit_tree() -> void:
	if PlayerData.notifier.changed.is_connected(_on_bag):
		PlayerData.notifier.changed.disconnect(_on_bag)
	for s in [Combat.events.hit_landed, Combat.events.loot_dropped]:
		for c in s.get_connections():
			if c.callable.get_object() == self:
				s.disconnect(c.callable)
	if _sprint_on:
		Input.action_release("sprint")
	if _block_on:
		Input.action_release("block")


func _playing() -> bool:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or Combat.is_dead(body):
		return false
	if controller and controller.process_mode == Node.PROCESS_MODE_DISABLED:
		return false
	for n in get_tree().get_nodes_in_group("modal_ui"):
		if n.get("is_open"):
			return false
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not _playing():
		return
	if event.is_action_pressed("quick_heal"):
		quick_use()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("quick_next"):
		quick_next()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("mark_spot"):
		mark_spot()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("sprint") and EssentialsSettings.get_value("toggle_sprint"):
		_sprint_on = not _sprint_on
		if not _sprint_on:
			Input.action_release("sprint")
	elif event.is_action_pressed("block") and EssentialsSettings.get_value("toggle_block"):
		_block_on = not _block_on
		if not _block_on:
			Input.action_release("block")


func _physics_process(delta: float) -> void:
	var playing := _playing()
	# Toggle sprint: keep the action held; stop when you stop moving.
	if _sprint_on:
		var moving := Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.2
		_idle_t = 0.0 if moving else _idle_t + delta
		if not playing or _idle_t > 0.6 or not EssentialsSettings.get_value("toggle_sprint"):
			_sprint_on = false
			Input.action_release("sprint")
		else:
			Input.action_press("sprint")
	if _block_on:
		if not playing or not EssentialsSettings.get_value("toggle_block"):
			_block_on = false
			Input.action_release("block")
		else:
			Input.action_press("block")


func _process(delta: float) -> void:
	if not _playing():
		return
	_stick_look(delta)
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.5
		_situation_tips()


func _stick_look(delta: float) -> void:
	if controller == null or not "_yaw" in controller or not InputMap.has_action("look_left") or controller.get("look_held") == true:
		return
	var v := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if v == Vector2.ZERO:
		return
	# Gentle curve: precise near the centre, fast at full tilt.
	v = v * v.length()
	var speed: float = STICK_SPEED * float(EssentialsSettings.get_value("stick_look_speed"))
	var inv := -1.0 if EssentialsSettings.get_value("stick_invert_y") else 1.0
	controller._yaw -= v.x * speed * delta
	var lo := deg_to_rad(controller.min_pitch_deg) if "min_pitch_deg" in controller else -1.2
	var hi := deg_to_rad(controller.max_pitch_deg) if "max_pitch_deg" in controller else 0.6
	controller._pitch = clampf(controller._pitch - v.y * speed * 0.7 * delta * inv, lo, hi)


# --- The quick slot -----------------------------------------------------------

## Drinks or eats what is in the quick slot (Sip). Returns the health or mana it gives (-1 if nothing is taken).
func quick_use() -> float:
	var h := Combat.health_of(body)
	if h == null:
		return -1.0
	var sip := Sip.of(body)
	if sip.busy():
		return -1.0
	if sip.wait_left() > 0.0:
		Notices.quick("Ready again in %d s." % ceili(sip.wait_left()))
		return -1.0
	var id := QuickSlot.current(body)
	if id == &"" or PlayerData.count_of(id) == 0:
		if id != &"" and not QuickSlot.choices().is_empty():
			Notices.quick(Controls.fill("None left. {quick_next} changes the quick slot."))
			return -1.0
		Notices.quick("Nothing in your pack to drink or eat.")
		if hud and h.max_health - h.health >= 1.0:
			hud.tip("no_heal", Tips.title("no_heal"), Tips.text("no_heal"))
		return -1.0
	var no := sip.no_need(id)
	if no != "":
		Notices.quick(no)
		return -1.0
	if not sip.swallowed.is_connected(_on_swallowed):
		sip.swallowed.connect(_on_swallowed)
	if sip.take(id) != "":
		return -1.0
	if QuickSlot.mana_of(id) > 0.0:
		return minf(QuickSlot.mana_of(id), sip.combatant.max_mana - sip.combatant.mana)
	return minf(QuickSlot.heals(id), h.max_health - h.health)


## Puts the next potion or food in the quick slot.
func quick_next() -> void:
	if QuickSlot.next(body):
		UiSfx.play("tab")
	elif QuickSlot.choices().is_empty():
		Notices.quick("Nothing in your pack to drink or eat.")
	else:
		Notices.quick("You carry nothing else for the quick slot.")
	var caster := body.get_node_or_null("SkillCaster") as SkillCaster
	if caster and caster.bar:
		caster.bar.quick.tell()


func _on_swallowed(id: StringName, healed: float) -> void:
	var mana := QuickSlot.mana_of(id) > 0.0
	Notices.quick("%s  +%d %s  (%d left)" % [PlayerData.item(id).name, roundi(Sip.of(body).gave_mana if mana else healed), "mana" if mana else "health", PlayerData.count_of(id)])


# --- Marking a spot -----------------------------------------------------------

func mark_spot() -> void:
	if hud == null:
		return
	var cam := get_viewport().get_camera_3d()
	var target := body.global_position
	if cam:
		var from := cam.global_position
		var to := from - cam.global_basis.z * 800.0
		var q := PhysicsRayQueryParameters3D.create(from, to)
		if body is CollisionObject3D:
			q.exclude = [(body as CollisionObject3D).get_rid()]
		var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			target = hit.position
	if hud.pin is Vector3 and (hud.pin as Vector3).distance_to(target) < 10.0:
		hud.pin = null
		Notices.quick("Mark cleared.")
		return
	hud.pin = target
	Notices.quick("Marked a spot %d m away." % int(body.global_position.distance_to(target)))


# --- Things that happen to you ------------------------------------------------

## A blow shuts a shop, the stash, a page of settings: whatever stands between you and your hands (GameMenu shuts itself).
func _shut_counters() -> void:
	for n in get_tree().get_nodes_in_group("modal_ui"):
		if (n is ShopMenu or n is StashMenu or n is MountShop or n is SongbookMenu or n is EssentialsPanel) and n.get("is_open"):
			n.close()
			for m: GameMenu in get_tree().get_nodes_in_group("game_menu"):
				m.struck()


func _on_hit(attacker: Node, target: Node, amount: float, info: Dictionary) -> void:
	if target != body and attacker != body:
		return
	if target == body and info.get("hasty_guard", false) and hud:
		hud.tip("hasty_guard", Tips.title("hasty_guard"), Tips.text("hasty_guard"))
	if target == body and amount > 0.0 and not info.get("dot", false):
		_shut_counters()
	if target == body and amount > 0.0 and EssentialsSettings.get_value("vibration"):
		for pad in Input.get_connected_joypads():
			var k := clampf(amount / 40.0, 0.15, 1.0)
			Input.start_joy_vibration(pad, 0.35 * k, 0.8 * k, 0.12 + 0.18 * k)


func _on_loot_dropped(bag: Node) -> void:
	if hud == null or bag == null or bag.get("dropped_by_local_player") != true:
		return
	var items: Array = bag.get("items") if bag.get("items") is Array else []
	var n := 0
	for e in items:
		n += int(e.get("count", 1)) if e is Dictionary else 1
	var gold := int(bag.get("gold"))
	if n == 0 and gold == 0:
		DeathCard.cost("You carried nothing of value. Nothing is lost.")
	else:
		var what: PackedStringArray = []
		if n > 0:
			what.append("%d item%s" % [n, "" if n == 1 else "s"])
		if gold > 0:
			what.append("%d gold" % gold)
		DeathCard.cost("Left where you fell: %s." % " and ".join(what), true)


func _on_died(_killer: Node) -> void:
	if hud and not (body.get("fall") and body.fall.keeps_pack()):
		get_tree().create_timer(9.0, false).timeout.connect(func():
			if is_instance_valid(hud):
				hud.tip("died", Tips.title("died"), Tips.text("died")))


func _situation_tips() -> void:
	if hud == null or hud.card_up():
		return
	var h := Combat.health_of(body)
	if h and h.ratio() < 0.35 and not Combat.is_dead(body):
		var has_heal := false
		for e in PlayerData.bag:
			var it := PlayerData.item(e.id)
			if it.kind == "consumable" and float(it.stats.get("heal", 0)) > 0.0:
				has_heal = true
				break
		if has_heal:
			hud.tip("heal", Tips.title("heal"), Tips.text("heal"))
		else:
			hud.tip("no_heal", Tips.title("no_heal"), Tips.text("no_heal"))
		return
	if Mob.turned_from == body:
		Mob.turned_from = null
		var tip := Mob.turned_tip
		hud.tip(tip, Tips.title(tip), Tips.text(tip))
		return
	if Notices.in_fight() or hud.tip_visible():
		return
	var scene := get_tree().current_scene
	if scene and scene.scene_file_path == BeyondTravel.BEYOND_SCENE and not Tips.seen("beyond"):
		return                 # the way home first (Essentials brings that card in a moment)
	for b in get_tree().get_nodes_in_group("loot_bags"):
		if b is Node3D and (b as Node3D).global_position.distance_to(body.global_position) < 6.0:
			hud.tip("pack", Tips.title("pack"), Tips.text("pack"))
			return
	if TreasureMaps.known_land() and not Tips.seen("map") and PlayerData.bag.any(func(e: Dictionary) -> bool: return TreasureMaps.is_map(StringName(str(e.id)))):
		hud.tip("map", Tips.title("map"), Tips.text("map"))
	if PlayerData.item(StringName(str(PlayerData.equipment.get("main_hand", "")))).weapon_type in WeaponData.RANGED_KINDS:
		hud.tip("arrows", Tips.title("arrows"), Tips.text("arrows"))
	if PlayerData.weapon_sets.size() > 1:
		hud.tip("swap", Tips.title("swap"), Tips.text("swap"))
	elif SaveGame.intro_done and not Tips.seen("weapon_slots") and PlayerData.gold >= 100 \
			and PlayerData.bag.any(func(e: Dictionary) -> bool: return PlayerData.item(e.id).slot == "main_hand"):
		hud.tip("weapon_slots", Tips.title("weapon_slots"), Tips.text("weapon_slots"))
	if PlayerData.bag.size() >= PlayerData.bag_capacity:
		hud.tip("pack_full", Tips.title("pack_full"), Tips.text("pack_full"))
	if PlayerData.carried_weight() > PlayerData.carry_limit * 0.85:
		hud.tip("heavy", Tips.title("heavy"), Tips.text("heavy"))

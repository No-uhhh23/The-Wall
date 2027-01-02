extends Node
## Autoload "Essentials": the things every game in this genre has (see
## HANDOFF.md "Genre essentials"). It plugs itself into scenes as they load,
## the same way Journey does, so nobody else's scripts are edited:
##   * every scene: key bindings and controller buttons (Controls), music
##     (MusicDirector), colour-blind filter, interface size,
##   * the outpost and the land beyond: compass + tips + saving sign
##     (EssentialsHud) and PlayerAssist on the local player (quick heal,
##     toggles, stick camera, mark a spot),
##   * the outpost: storage (StashMenu; renting space at the Stash House and
##     your own land, both in Housing) and autosave,
##   * any Settings panel: a "Keys & accessibility" button (EssentialsPanel).

const MAIN_SCENE := "res://scenes/main.tscn"
const BEYOND_SCENE := "res://scenes/beyond/beyond.tscn"
const FILTER_SHADER := "res://scripts/essentials/color_filter.gdshader"

var music: MusicDirector
var panel: EssentialsPanel
var hud: EssentialsHud
var stash_menu: StashMenu
var housing: Housing
var songbook: SongbookMenu

var _filter_layer: CanvasLayer
var _filter: ColorRect
var _autosave_t := 0.0
var _scene: Node


## F11 or Alt+Enter, wherever the player is. The window hears a key before anything in the game does, so the press is
## emptied here: Enter must not also push a button or turn a page of talk.
func _on_window_input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k == null or not k.pressed or not (k.keycode == KEY_F11 or (k.alt_pressed and k.keycode in [KEY_ENTER, KEY_KP_ENTER])):
		return
	if not k.echo:
		GameSettings.toggle_full_screen.call_deferred()
	k.pressed = false
	k.keycode = KEY_NONE
	k.physical_keycode = KEY_NONE
	k.unicode = 0


func _ready() -> void:
	FirstPass.start(get_tree())      # before the first camera
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().window_input.connect(_on_window_input)
	PlayerData.notifier.changed.connect(_on_news)
	# One typeface everywhere: any label that names no font of its own
	# (HUD, prompts, dialogue, name plates) gets the game's, not the engine's.
	ThemeDB.fallback_font = UiTheme.font("body_bold")
	ThemeDB.get_default_theme().default_font = UiTheme.font("body_bold")
	CombatSounds.warm()   # load every combat take now, on loader threads, so no hit waits on disk
	SecretSfx.warm()      # synthesise the hidden-place sounds off the main thread
	UiSfx.warm()          # menu ticks / clicks / page turns, also off the main thread
	Moments.warm()        # the bells of the best moments
	music = MusicDirector.new()
	music.name = "Music"
	add_child(music)
	panel = EssentialsPanel.new()
	panel.name = "KeysAndAccessibility"
	add_child(panel)
	var notices := Notices.new()   # everything said in passing, one at a time
	notices.name = "Notices"
	add_child(notices)
	var feed := LootFeed.new()   # what you pick up, at the side
	feed.name = "LootFeed"
	add_child(feed)
	var frames := FrameLog.new()   # real frame times and stalls into the game's log
	frames.name = "FrameLog"
	add_child(frames)
	add_child(OneMenu.new())       # never two pages at once, and always a way out
	add_child(PictureSize.new())   # a smaller picture while the graphics card is too slow
	var first := FirstLook.new()   # new kinds of things stay unseen until the card can draw them
	first.name = "FirstLook"
	add_child(first)
	add_child(load("res://scripts/testing/test_menu.gd").new())      # F3: the test journey and its menu
	_build_filter()
	EssentialsSettings.changed().connect(_on_setting)
	for k in ["ui_scale", "colorblind"]:
		_on_setting(k, EssentialsSettings.get_value(k))
	get_tree().node_added.connect(_on_node_added)
	Controls.apply.call_deferred()


## Prompts show the controller's buttons or the keyboard's, whichever is in use.
func _input(event: InputEvent) -> void:
	if Controls.heard(event):
		Controls.refresh(get_tree())
	if event is InputEventJoypadButton:
		_pad_button(event)


var _held := {}       # controller button -> the action it stands for while LB is down


func _pad_button(event: InputEventJoypadButton) -> void:
	var b := event.button_index
	if not event.pressed:
		if _held.has(b):
			_send(_held[b], false)
			_held.erase(b)
			get_viewport().set_input_as_handled()
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if Controls.HELD.has(b) and Input.is_joy_button_pressed(event.device, Controls.HOLD):
			_held[b] = Controls.HELD[b]
			_send(_held[b], true)
			Controls.spend()
			get_viewport().set_input_as_handled()
	elif b in [JOY_BUTTON_A, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		_first_focus()


func _send(action: String, down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = down
	Input.parse_input_event(ev)


## A menu made for the mouse has nothing lit: the first press on a controller lights its first button.
func _first_focus() -> void:
	if get_viewport().gui_get_focus_owner():
		return
	for m in get_tree().get_nodes_in_group("modal_ui"):
		if m.get("is_open"):
			for c: Control in m.find_children("*", "Control", true, false):
				if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not (c is BaseButton and c.disabled):
					c.grab_focus()
					get_viewport().set_input_as_handled()
					return


func _exit_tree() -> void:
	SaveGame.finish()         # a save still being written gets to its end
	SecretSfx.finish_warm()   # a worker task must finish before the game frees things
	SecretSfx.clear()
	preload("res://scripts/polish/foley.gd").finish()
	UiSfx.finish_warm()
	UiSfx.clear()
	CombatSounds.clear()
	preload("res://scripts/water/water_sfx.gd").clear()


# --- Settings that apply everywhere ----------------------------------------

func _on_setting(key: String, _value: Variant) -> void:
	match key:
		"ui_scale":
			get_tree().root.content_scale_factor = clampf(float(EssentialsSettings.get_value("ui_scale")), 0.6, 2.0)
		"colorblind", "colorblind_strength":
			var mode := int(EssentialsSettings.get_value("colorblind"))
			_filter_layer.visible = mode > 0
			var mat := _filter.material as ShaderMaterial
			if mat:
				mat.set_shader_parameter("mode", mode)
				mat.set_shader_parameter("strength", float(EssentialsSettings.get_value("colorblind_strength")))
		"autosave_minutes":
			_autosave_t = 0.0


func _build_filter() -> void:
	_filter_layer = CanvasLayer.new()
	_filter_layer.layer = 120
	_filter_layer.name = "ColorFilter"
	add_child(_filter_layer)
	_filter = ColorRect.new()
	_filter.set_anchors_preset(Control.PRESET_FULL_RECT)
	_filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(FILTER_SHADER):
		var mat := ShaderMaterial.new()
		mat.shader = load(FILTER_SHADER)
		_filter.material = mat
	_filter_layer.add_child(_filter)
	_filter_layer.visible = false


# --- Scene plug-ins ---------------------------------------------------------

func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		UiSfx.wire(node)   # every button in every menu ticks on hover and clicks on press
		return
	if node is SettingsPanel:
		node.ready.connect(_extend_settings.bind(node), CONNECT_ONE_SHOT)
		return
	if node.get_parent() != get_tree().root:
		return
	match node.scene_file_path:
		MAIN_SCENE:
			preload("res://scripts/ui/loading/load_pace.gd").done_signal(node).connect(_on_play_scene_ready.bind(node, false), CONNECT_ONE_SHOT)
		BEYOND_SCENE:
			node.ready.connect(_on_play_scene_ready.bind(node, true), CONNECT_ONE_SHOT)
		_:
			node.ready.connect(func(): Controls.apply.call_deferred(), CONNECT_ONE_SHOT)


func _on_play_scene_ready(scene: Node, beyond: bool) -> void:
	_scene = scene
	_autosave_t = 0.0
	_news_t = -1.0
	_calm_t = 0.0
	# Let the scene's own scripts add their actions and the player first.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(scene):
		return
	# The land beyond builds its world (and only then its player) after a
	# threaded load: wait for it, or the HUD and quick heal get no player.
	if beyond and scene.get("ready_to_play") == false and scene.has_signal("world_ready"):
		await scene.world_ready
		if not is_instance_valid(scene):
			return
	# One frame, not Pace.rest(): in that queue the hidden places and the far
	# north came first, and you played 20 s beyond with no compass, quick heal,
	# footsteps, monster voices or weather.
	await get_tree().process_frame
	if not is_instance_valid(scene):
		return
	Controls.apply()
	var ctl := scene.find_child("PlayerController", true, false)
	var player := ctl.get_parent() as Node3D if ctl else null
	hud = EssentialsHud.new()
	hud.name = "EssentialsHud"
	hud.player = player
	hud.controller = ctl
	scene.add_child(hud)
	if player:
		var assist := PlayerAssist.new()
		assist.name = "PlayerAssist"
		assist.hud = hud
		player.add_child(assist)
		await get_tree().process_frame      # a frame for each: together they held the first picture for 45 ms
		if not is_instance_valid(scene) or not is_instance_valid(player):
			return
		preload("res://scripts/polish/polish.gd").attach(scene, player, beyond)
		await get_tree().process_frame
		if not is_instance_valid(scene) or not is_instance_valid(player):
			return
		Chronicle.attach(scene, player, beyond)   # homecoming tally, ledger, deeds
		await get_tree().process_frame
		if not is_instance_valid(scene):
			return
	if beyond:
		_beyond_tips(scene)
		_setup_songbook(scene, true)
	else:
		_setup_stash(scene)
		_setup_songbook(scene)
		_outpost_tips(scene)


func _beyond_tips(scene: Node) -> void:
	for i in 600:
		if not is_instance_valid(scene) or scene.get("ready_to_play") == true:
			break
		await get_tree().create_timer(0.1, false).timeout
	await preload("res://scripts/ui/loading/load_pace.gd").lifted()   # not a tip nobody can see
	if not is_instance_valid(scene) or hud == null:
		return
	await get_tree().create_timer(2.5, false).timeout
	if is_instance_valid(hud) and hud.is_node_ready():
		hud.tip("beyond", Tips.title("beyond"), Tips.text("beyond"))
	await get_tree().create_timer(70.0, false).timeout
	if is_instance_valid(hud) and hud.is_node_ready() and is_instance_valid(scene) and scene == get_tree().current_scene:
		hud.tip("mark", Tips.title("mark"), Tips.text("mark"))


func _outpost_tips(scene: Node) -> void:
	# Not during the intro: the guide explains the outpost himself.
	while true:
		await get_tree().create_timer(1.0, false).timeout
		if not is_instance_valid(scene) or hud == null or not is_instance_valid(hud):
			return
		if scene.get_node_or_null("IntroDirector") == null and SaveGame.intro_done or not SaveGame.loaded:
			break
	await get_tree().create_timer(3.0, false).timeout
	while is_instance_valid(scene) and Combat.accord_failing:      # "nobody can hurt you here", on the one night it is not so
		await get_tree().create_timer(5.0, false).timeout
	if is_instance_valid(hud) and is_instance_valid(scene):
		hud.tip("outpost", Tips.title("outpost"), Tips.text("outpost"))
		hud.tip("music", Tips.title("music"), Tips.text("music"))


# --- The Stash House ----------------------------------------------------------

func _setup_stash(scene: Node) -> void:
	stash_menu = StashMenu.new()
	stash_menu.name = "StashMenu"
	scene.add_child(stash_menu)
	# Renting at the Stash House and the manors (scripts/housing/).
	housing = Housing.new()
	housing.name = "Housing"
	housing.hud = hud
	scene.add_child(housing)
	housing.setup(scene, stash_menu)


# --- The town's music ----------------------------------------------------------

## The songbook (B) and the stand on the plaza where the players play. Beyond the Wall
## the same key opens the other book (BeyondSongs).
func _setup_songbook(scene: Node, beyond := false) -> void:
	songbook = SongbookMenu.new()
	songbook.wild = beyond
	songbook.music = music
	songbook.hosts = scene.get_node_or_null("OutpostHosts")
	scene.add_child(songbook)
	if beyond:
		return
	var stand := PlayersStand.new()
	stand.menu = songbook
	scene.add_child(stand)


# --- Autosave -----------------------------------------------------------------

func _process(delta: float) -> void:
	var minutes := int(EssentialsSettings.get_value("autosave_minutes"))
	if minutes <= 0 or _scene == null or not is_instance_valid(_scene):
		return
	if not SaveGame.loaded or not SaveGame.intro_done or get_tree().paused:
		return
	_autosave_t += delta
	if _scene.scene_file_path == BEYOND_SCENE:
		_save_beyond(delta, minutes * 60.0)
		return
	if _scene.scene_file_path != MAIN_SCENE:
		return
	if _autosave_t < minutes * 60.0:
		return
	if not _safe_to_save():
		return
	autosave()


const SOON := 10.0           # seconds beyond from a find, a kill or a level to its save; what comes meanwhile goes with it
const CALM := 2.0            # so long nothing may have been after you
const HOPELESS := 25.0       # a creature that hunts you this long without a blow falling is no fight
const PILE_WAIT := 20.0      # what a chest gave lies at your feet: so long the save waits for you to take it

var _news_t := -1.0          # seconds since something worth keeping happened beyond; -1 when all is saved
var _look_t := 0.0
var _calm_t := 0.0
var _hunt_t := 0.0           # seconds hunted since the last blow
var _life := 0.0


## Beyond the Wall a crash would cost everything since the crossing: saves soon after each find, but never in a fight,
## so ending the game is no way out of one. Continue puts you in town with your pack, as it does after quitting there.
func _save_beyond(delta: float, every: float) -> void:
	if SaveGame.copying():
		if _news_t >= 0.0:
			SaveGame.drop_copy()      # something came or went meanwhile: another time, with that in it
		else:
			SaveGame.copy_on(700)
			if not SaveGame.copying() and hud and is_instance_valid(hud):
				hud.show_saving()
	if _news_t >= 0.0:
		_news_t += delta
	_look_t += delta
	if _look_t < 0.5:
		return
	var player := _scene.get("player") as Node3D
	if player == null or not player.is_inside_tree():
		return
	if _threatened(player):
		_calm_t = 0.0
	else:
		_calm_t += _look_t
	_look_t = 0.0
	if (_news_t >= SOON or _autosave_t >= every) and _calm_t >= CALM and _safe_to_save() and _settled(player):
		autosave(true)


func _threatened(player: Node3D) -> bool:
	var life := Combat.health_of(player)
	var me := Combat.combatant_of(player)
	if Combat.is_dead(player) or me == null or me.in_duel():
		return true
	if life.health < _life - 0.5 or me.in_combat():      # a blow, given or taken
		_hunt_t = 0.0
		_life = life.health
		return true
	_life = life.health
	if music == null or not music._hunted(player):
		_hunt_t = 0.0
		return false
	_hunt_t += 0.5
	return _hunt_t < HOPELESS


## On your feet (or in the saddle), and nothing you were just given still on the ground.
func _settled(player: Node3D) -> bool:
	if player is CharacterBody3D and player.has_method("is_on_floor") and not player.is_on_floor() and player.velocity.y < -0.5:
		return false
	if _news_t < SOON + PILE_WAIT:
		for bag in get_tree().get_nodes_in_group("loot_bags"):
			if bag is Node3D and not bag.is_in_group("fallen_packs") and bag.global_position.distance_to(player.global_position) < 6.0:
				return false
	return true


func _on_news(what: String) -> void:
	if _news_t < 0.0 and what in ["items", "gold", "level", "skills", "equipment", "all"]:
		_news_t = 0.0


## Saves now, where nothing can be lost by it, and shows the sign. `slowly`: over a few frames, for the land beyond.
func autosave(slowly := false) -> void:
	_autosave_t = 0.0
	_news_t = -1.0
	var journey := get_node_or_null("/root/Journey")
	if journey:
		journey.save(slowly)
		if slowly:
			return
	else:
		PlayerData.save()
	if hud and is_instance_valid(hud):
		hud.show_saving()


func _safe_to_save() -> bool:
	for n in get_tree().get_nodes_in_group("modal_ui"):
		if n.get("is_open"):
			return false
	var hosts := _scene.get_node_or_null("OutpostHosts")
	if hosts and (hosts.get("_busy") or hosts.get("intro_active")):
		return false
	if not Combat.duels.is_empty() or RingDuel.busy():      # (you may hold another weapon than your own)
		return false
	return true


# --- Settings panel button ----------------------------------------------------

func _extend_settings(sp: SettingsPanel) -> void:
	var pages = sp.get("_pages")
	if not pages is Dictionary or not pages.has("Controls"):
		return
	var page: Control = pages["Controls"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = "Key bindings, controller and accessibility"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := Button.new()
	b.name = "KeysAndAccessibility"
	b.text = "Open..."
	b.custom_minimum_size = Vector2(200, 38)
	b.pressed.connect(func():
		panel.open()
		await panel.closed
		if is_instance_valid(b):
			b.grab_focus())
	row.add_child(b)
	page.add_child(row)

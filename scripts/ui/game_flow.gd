class_name GameFlow
extends RefCounted
## Where each screen goes next. One place, so the title screen, class select
## and intro don't hard-code each other's paths.
##
##   Title --New Journey--> Class select --begin_new_game()--> Intro --> Outpost
##   Title --Continue / Load Journey--> Outpost (or the prologue if the
##   first evening never began)
## A new journey takes a free save slot; it never replaces another character.
## Heavy hops go through the loading screen (LoadingScreen, autoload "Loading").

const TITLE := "res://scenes/ui/title_menu.tscn"
const CHARACTER_SELECT := "res://scenes/ui/character_select.tscn"
const INTRO := "res://scenes/intro/intro.tscn"
const GAME := "res://scenes/main.tscn"


static func intro_available() -> bool:
	return ResourceLoader.exists(INTRO)


## Called by the class select once the player has picked: starts the save and
## moves on to the intro (or straight to the outpost if there is no intro yet).
static func begin_new_game(tree: SceneTree, class_id: String, sex: String,
		char_name := "", features := {}) -> void:
	var free := SaveGame.first_free_slot()
	if free < 0:   # the title screen asks for room first, so this is a stray call
		push_warning("GameFlow: every save slot is taken")
		to_title(tree)
		return
	var last := _last_character()
	SaveGame.slot = free
	SaveGame.new_game(class_id, sex, char_name, features)
	_fresh_session(tree, last)
	if ClassCatalog.starts_in_town(class_id):
		# Already lives here: no climb, no tour, straight to her own gate.
		var journey := tree.root.get_node("Journey")
		journey.reset_for_new_game()
		journey.finish_intro()
		LoadingScreen.go(tree, GAME)
		return
	LoadingScreen.go(tree, INTRO if intro_available() else GAME)


## A fresh test journey (scripts/testing/), in its own place beside the ten saves: already in town, the first night
## slept. Replaces the last test journey and touches nothing else. continue_game(tree, SaveGame.TEST_SLOT) goes on with it.
static func begin_test_journey(tree: SceneTree, class_id: String, sex: String) -> void:
	tree.root.get_node("Together").close()      # never into anybody's world
	var last := _last_character()
	SaveGame.finish()
	SaveGame.slot = SaveGame.TEST_SLOT
	SaveGame.new_game(class_id, sex, ClassCatalog.get_info(class_id).get("names", {}).get(sex, "Tester"))
	_fresh_session(tree, last)
	var journey := tree.root.get_node("Journey")
	journey.reset_for_new_game()
	if not ClassCatalog.starts_in_town(class_id):
		journey.sleep_night()      # the free one
	journey.finish_intro()
	LoadingScreen.go(tree, GAME)


## Loads a save (the last one played by default) and drops the player where
## they left off.
static func continue_game(tree: SceneTree, slot: int = -1) -> bool:
	if slot < 0:
		slot = SaveGame.latest_slot()
	var last := _last_character()
	if slot < 0 or not SaveGame.load_game(slot):
		return false
	_fresh_session(tree, last)
	if SaveGame.in_test():
		tree.root.get_node("Together").close()
	# A first evening already begun goes on where it was left (IntroDirector); the prologue is for a fresh one.
	if not SaveGame.intro_done and intro_available() and SaveGame.intro_stage(SaveGame.extra) == "":
		LoadingScreen.go(tree, INTRO)
	else:
		LoadingScreen.go(tree, GAME)
	return true


static func _last_character() -> int:
	return SaveGame.created_unix if SaveGame.loaded else -1


## Forgets everything kept in memory about the last character, so the one just
## loaded starts from its own save and nothing leaks between them. Anything new
## that remembers the player outside SaveGame.extra must be cleared here too.
static func _fresh_session(tree: SceneTree, last_character: int) -> void:
	Combat.duels.clear()
	Combat.offers.clear()
	Combat.player_pack = {"items": [], "gold": 0}
	Combat._flags.clear()
	SkillRuntime.forget()
	Chronicle.trip = {}
	Chronicle.fresh_deeds = []
	Chronicle.pending_card = {}
	BeyondTravel.pending_spawn = &""
	BeyondTravel.last_spawn = &""
	GateLocks.just_opened = &""
	PlayerData.started = false
	PlayerData.ensure_started()
	tree.root.get_node("Journey").forget()
	tree.root.get_node("People").forget()
	tree.root.get_node("GameClock").forget()


static func to_title(tree: SceneTree) -> void:
	var here := tree.current_scene.scene_file_path if tree.current_scene else ""
	if SaveGame.loaded and here in [GAME, BeyondTravel.BEYOND_SCENE]:
		tree.root.get_node("People").save_now()
		tree.root.get_node("Journey").save()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	LoadingScreen.go(tree, TITLE)

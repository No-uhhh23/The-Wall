class_name GameFlow
extends RefCounted
## Where each screen goes next. One place, so the title screen, class select
## and intro don't hard-code each other's paths.
##
##   Title --New Journey--> Class select --begin_new_game()--> Intro --> Outpost
##   Title --Continue--> Outpost (or the intro again if it was never finished)
## Heavy hops go through the loading screen (LoadingScreen, autoload "Loading").

const TITLE := "res://scenes/ui/title_menu.tscn"
const CHARACTER_SELECT := "res://scenes/ui/character_select.tscn"
const INTRO := "res://scenes/intro/intro.tscn"
const GAME := "res://scenes/main.tscn"


static func intro_available() -> bool:
	return ResourceLoader.exists(INTRO)


## Called by the class select once the player has picked: starts the save and
## moves on to the intro (or straight to the outpost if there is no intro yet).
static func begin_new_game(tree: SceneTree, class_id: String, sex: String) -> void:
	SaveGame.new_game(class_id, sex)
	if ClassCatalog.starts_in_town(class_id):
		# Already lives here: no climb, no tour, straight to her own gate.
		var journey := tree.root.get_node("Journey")
		journey.reset_for_new_game()
		journey.finish_intro()
		LoadingScreen.go(tree, GAME)
		return
	LoadingScreen.go(tree, INTRO if intro_available() else GAME)


## Loads the save and drops the player where they left off.
static func continue_game(tree: SceneTree) -> bool:
	if not SaveGame.load_game():
		return false
	if not SaveGame.intro_done and intro_available():
		LoadingScreen.go(tree, INTRO)
	else:
		LoadingScreen.go(tree, GAME)
	return true


static func to_title(tree: SceneTree) -> void:
	tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	LoadingScreen.go(tree, TITLE)

class_name PlayerChoice
extends RefCounted
## What the player picked on the character select screen. Static, so it
## survives the change to the main scene without needing an autoload.
## Later this belongs in the save file / online profile.

static var class_id: String = "shadow"
static var sex: String = "male"
## What the player calls the character ("" = never named) and the looks they
## picked (CharacterLook.features; empty = drawn from the name, as before Dec 21).
static var char_name: String = ""
static var features: Dictionary = {}
## False until the select screen has been used. Running main.tscn directly
## keeps the defaults above.
static var chosen: bool = false


## Who a character without picked looks is drawn as (CharacterLook.variant). It
## used to come from the name of the node that held the body, so the world and
## the menu showed two different people. "Player" is what the world used.
static func variant() -> int:
	return absi("Player".hash())


## Makes this body the player's own. Everything that shows the player goes
## through here (the world, the menu's figure), so they can't differ.
static func dress(look: CharacterLook) -> void:
	look.class_id = class_id
	look.sex = sex
	look.is_lily = class_id == "apothecary"
	look.features = features
	look.variant = variant()


## The character's name, or the class's when it has none (older saves).
static func display_name() -> String:
	return char_name if char_name != "" else String(ClassCatalog.get_info(class_id).get("name", "Wanderer"))

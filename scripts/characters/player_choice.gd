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


## The character's name, or the class's when it has none (older saves).
static func display_name() -> String:
	return char_name if char_name != "" else String(ClassCatalog.get_info(class_id).get("name", "Wanderer"))

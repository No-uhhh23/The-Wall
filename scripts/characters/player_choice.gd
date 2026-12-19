class_name PlayerChoice
extends RefCounted
## What the player picked on the character select screen. Static, so it
## survives the change to the main scene without needing an autoload.
## Later this belongs in the save file / online profile.

static var class_id: String = "shadow"
static var sex: String = "male"
## False until the select screen has been used. Running main.tscn directly
## keeps the defaults above.
static var chosen: bool = false

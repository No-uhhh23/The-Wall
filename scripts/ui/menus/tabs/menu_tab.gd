class_name MenuTab
extends Control
## Base for one page of the in-game menu. GameMenu builds each tab once,
## calls refresh() when it is shown or PlayerData changes, and shows hints()
## in the bottom bar.

var menu: GameMenu


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Rebuild whatever depends on PlayerData.
func refresh() -> void:
	pass


## Called each time the tab becomes visible.
func on_shown() -> void:
	refresh()


## B on a controller: true when the page had a step of its own to go back, or the menu closes.
func step_back() -> bool:
	return false


## What that key does now, for the bottom bar.
func back_word() -> String:
	return "Close"


## [[key, meaning], ...] for the bottom bar.
func hints() -> Array:
	return []


## A framed panel round this part of the page.
func framed(what: Control, wide := 0.0) -> PanelContainer:
	var p := UiTheme.panel("Card")
	p.custom_minimum_size.x = wide
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL if wide == 0.0 else Control.SIZE_FILL
	p.add_child(what)
	return p


## Section title with a fine rule under it.
func section(text: String) -> VBoxContainer:
	var v := UiTheme.vbox(2)
	v.add_child(UiTheme.label(text.to_upper(), "Subheading"))
	v.add_child(UiTheme.divider(false))
	return v

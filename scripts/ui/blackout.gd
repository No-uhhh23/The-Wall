class_name Blackout
extends RefCounted
## The dark between two scenes: a night, a death, a gate. One sheet over everything else that lies on the
## screen, so no key hint, card or marker stands on it. While it is dark (Notices sees to that) only what
## somebody says still shows, and a hidden key hint can't be pressed.
##
##   var fade := Blackout.sheet(self)       a clear sheet over the whole screen; tween its color:a
##   Blackout.watch(rect)                   a sheet of your own, on a layer over LAYER

const LAYER := 48              # over all that is always there, under menus and the loading screen
const DARK := 0.5              # from here on nothing under it counts

static var _sheets: Array[WeakRef] = []
static var _frame := -1
static var _amount := 0.0


static func sheet(on: Node, colour := Color(0, 0, 0, 0)) -> ColorRect:
	var layer := CanvasLayer.new()
	layer.name = "Blackout"
	layer.layer = LAYER
	on.add_child(layer)
	var r := ColorRect.new()
	r.color = colour
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(r)
	watch(r)
	return r


static func watch(rect: ColorRect) -> void:
	_sheets = _sheets.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)
	_sheets.append(weakref(rect))


## How dark it is, 0 to 1.
static func amount() -> float:
	if _frame != Engine.get_process_frames():
		_frame = Engine.get_process_frames()
		_amount = 0.0
		for w in _sheets:
			var r := w.get_ref() as ColorRect
			if r and r.color.a > 0.0 and r.is_visible_in_tree():
				_amount = maxf(_amount, r.color.a * r.modulate.a)
	return _amount


static func is_dark() -> bool:
	return amount() > DARK

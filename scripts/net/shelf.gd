extends Node
## Lily's own shop, kept by whoever plays her (Together, step 3). Her game tells what stands on her shelf and what she asks
## for it; the other can buy at her counter, wherever she is. She decides what a friend pays (her Friends page). Every
## bottle leaves her shelf in her own game first, and only then is it handed over. Child of Together.
##
## What the other pays is put aside in their save (OPEN) until she has answered, and she writes down what she sold (SOLD),
## so that a line that breaks in between neither loses nor doubles anything: it is asked again when the two meet again.
##
## On the line, Kind.SHELF: ["stock", {bottle: [count, price]}, who I am] ["buy", number, bottle, price, who you were]
## ["sold", number] ["gone", number]

signal changed

const Brewing := preload("res://scripts/alchemy/brewing.gd")
const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const ASKS := [["Full price", 1.0], ["Half price", 0.5], ["A gift", 0.0]]
const Page := preload("res://scripts/net/shelf_panel.gd")
const OPEN := "bottle_open"     # SaveGame.extra, whoever buys: [{no, bottle, price, lily}]
const SOLD := "bottles_sold"    # SaveGame.extra, Lily: the last numbers sold

var net: Node
var stock := {}              # what Lily has, for whoever visits her: bottle -> [count, price]
var _told := -1
var _lily := ""              # which Lily it is


func _init(together: Node) -> void:
	net = together
	name = "Shelf"


static func asks() -> int:
	return clampi(int(Brewing.data().get("for_friends", 0)), 0, ASKS.size() - 1)


static func ask_next() -> void:
	Brewing.data()["for_friends"] = (asks() + 1) % ASKS.size()
	(Engine.get_main_loop() as SceneTree).root.get_node("Journey").save()


static func price_of(bottle: StringName) -> int:
	var id: String = Items.recipe_of(bottle)
	return roundi(Brewing.price_for(id) * float(Items.QUALITY_PAY[Items.quality_of(bottle)]) * float(ASKS[asks()][1]))


static func i_am_lily() -> bool:
	return SaveGame.loaded and SaveGame.class_id == "apothecary"


## Twice a second: her shelf, when it has changed.
func beat() -> void:
	if not i_am_lily():
		return
	var all := {}
	for b: String in Brewing.data().shelf:
		if Items.recipe_of(StringName(b)) != "" and int(Brewing.data().shelf[b]) > 0:
			all[b] = [int(Brewing.data().shelf[b]), price_of(StringName(b))]
	if all.hash() != _told:
		_told = all.hash()
		net._send(net.Kind.SHELF, ["stock", all, net.trade.who_i_am()])


func forget() -> void:
	stock = {}
	_told = -1
	changed.emit()


func busy() -> bool:
	return (SaveGame.extra.get(OPEN, []) as Array).any(func(o: Dictionary) -> bool: return o.lily == _lily)


## "" or why not. What comes of it arrives with `changed`.
func buy(bottle: StringName) -> String:
	if busy() or not stock.has(String(bottle)):
		return "Not now."
	var price: int = stock[String(bottle)][1]
	if PlayerData.gold < price:
		return "That is %d gold, and you have %d." % [price, PlayerData.gold]
	if not PlayerData.has_room(bottle):
		return "Your bag is full."
	PlayerData.gold -= price
	PlayerData.notifier.changed.emit("gold")
	SaveGame.extra[OPEN] = SaveGame.extra.get(OPEN, []) + [{"no": (randi() >> 1) + 1, "bottle": String(bottle), "price": price, "lily": _lily}]
	net.trade.save()
	met()
	return ""


## Asks for what is still open: just now, or from before the line broke.
func met() -> void:
	for o: Dictionary in SaveGame.extra.get(OPEN, []):
		net._send(net.Kind.SHELF, ["buy", o.no, o.bottle, o.price, o.lily])


func _answered(no: int, sold: bool) -> void:
	var all: Array = SaveGame.extra.get(OPEN, [])
	var which := all.find_custom(func(one: Dictionary) -> bool: return one.no == no)
	if which < 0:
		return
	var o: Dictionary = all.pop_at(which)
	if sold:
		PlayerData.add_item(StringName(o.bottle))
		UiSfx.play("coin")
	else:
		PlayerData.add_gold(int(o.price), false)
		Notices.tell("That bottle has just gone. You have your gold back.")
	net.trade.save()
	changed.emit()


func hear(m: Array) -> void:
	if m.is_empty() or not m[0] is String:
		return
	match m[0]:
		"stock":
			if m.size() == 3 and m[1] is Dictionary and m[1].size() < 200 and m[2] is String:
				_lily = m[2]
				var now := {}
				for b: Variant in m[1]:
					var e: Variant = m[1][b]
					if b is String and Items.recipe_of(StringName(b)) != "" and e is Array and e.size() == 2 and e[0] is int and e[1] is int and e[0] > 0 and e[1] >= 0:
						now[String(Items.bottle_id(Items.recipe_of(StringName(b)), Items.quality_of(StringName(b))))] = [mini(e[0], 999), mini(e[1], 1_000_000)]
				stock = now
				changed.emit()
		"buy":
			if m.size() == 5 and m[1] is int and m[2] is String and m[3] is int and m[4] is String and net._me() and m[4] == net.trade.who_i_am():
				_asked_for(m[1], StringName(m[2]), m[3])
		"sold", "gone":
			if m.size() == 2 and m[1] is int:
				_answered(m[1], m[0] == "sold")


## Somebody is at her counter.
func _asked_for(no: int, bottle: StringName, price: int) -> void:
	if not i_am_lily():
		return
	var sold: Array = SaveGame.extra.get(SOLD, [])
	if no in sold:      # they never heard it
		net._send(net.Kind.SHELF, ["sold", no])
		return
	if price != price_of(bottle) or not Brewing.take_off_shelf(bottle):
		_told = -1
		net._send(net.Kind.SHELF, ["gone", no])
		return
	SaveGame.extra[SOLD] = (sold + [no]).slice(-40)
	PlayerData.add_gold(price)
	get_node("/root/Journey").save()
	net._send(net.Kind.SHELF, ["sold", no])
	_told = -1
	var what: String = PlayerData.item(bottle).name
	Notices.tell("%s took %s off your shelf, as a gift." % [net.friend_name(), what] if price == 0 else "%s bought %s off your shelf for %d gold." % [net.friend_name(), what, price])


## At her counter: what she sells herself. True when you want the counter's own goods instead (OutpostMerchants).
func visit() -> bool:
	var p := Page.new()
	p.shelf = self
	p.net = net
	get_tree().root.add_child(p)
	return await p.gone

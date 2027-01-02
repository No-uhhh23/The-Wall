extends Node
## Lily's own shop, kept by whoever plays her (Together, step 3). Her game tells what stands on her shelf and what she asks
## for it; the other can buy at her counter, wherever she is. She decides what a friend pays (her Friends page). Every
## bottle leaves her shelf in her own game first, and only then is it handed over and paid for. Child of Together.
##
## On the line, Kind.SHELF: ["stock", {bottle: [count, price]}] ["buy", number, bottle, price] ["sold", number, bottle, price]
## ["gone", number]

signal changed

const Brewing := preload("res://scripts/alchemy/brewing.gd")
const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const ASKS := [["Full price", 1.0], ["Half price", 0.5], ["A gift", 0.0]]
const Page := preload("res://scripts/net/shelf_panel.gd")
const WAIT := 30.0           # s for her answer; long only when her game stands still

var net: Node
var stock := {}              # what Lily has, for whoever visits her: bottle -> [count, price]
var _told := -1
var _number := 0
var _buying := {}            # {no, bottle, price, until}
var _sold := {}              # her side: number -> the answer given, if it has to be said twice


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
	if not _buying.is_empty() and Time.get_ticks_msec() > int(_buying.until):
		_buying = {}
		changed.emit()
	if not i_am_lily():
		return
	var all := {}
	for b: String in Brewing.data().shelf:
		if Items.recipe_of(StringName(b)) != "" and int(Brewing.data().shelf[b]) > 0:
			all[b] = [int(Brewing.data().shelf[b]), price_of(StringName(b))]
	if all.hash() != _told:
		_told = all.hash()
		net._send(net.Kind.SHELF, ["stock", all])


func forget() -> void:
	stock = {}
	_told = -1
	_buying = {}
	changed.emit()


func busy() -> bool:
	return not _buying.is_empty()


## "" or why not. What comes of it arrives with `changed`.
func buy(bottle: StringName) -> String:
	if busy() or not stock.has(String(bottle)):
		return "Not now."
	var price: int = stock[String(bottle)][1]
	if PlayerData.gold < price:
		return "That is %d gold, and you have %d." % [price, PlayerData.gold]
	if not PlayerData.has_room(bottle):
		return "Your bag is full."
	_number = randi() >> 1
	_buying = {"no": _number, "bottle": bottle, "price": price, "until": Time.get_ticks_msec() + int(WAIT * 1000)}
	net._send(net.Kind.SHELF, ["buy", _number, String(bottle), price])
	return ""


func hear(m: Array) -> void:
	if m.is_empty() or not m[0] is String:
		return
	match m[0]:
		"stock":
			if m.size() == 2 and m[1] is Dictionary and m[1].size() < 200:
				var now := {}
				for b: Variant in m[1]:
					var e: Variant = m[1][b]
					if b is String and Items.recipe_of(StringName(b)) != "" and e is Array and e.size() == 2 and e[0] is int and e[1] is int and e[0] > 0 and e[1] >= 0:
						now[String(Items.bottle_id(Items.recipe_of(StringName(b)), Items.quality_of(StringName(b))))] = [mini(e[0], 999), mini(e[1], 1_000_000)]
				stock = now
				changed.emit()
		"buy":
			if m.size() == 4 and m[1] is int and m[2] is String and m[3] is int:
				_asked_for(m[1], StringName(m[2]), m[3])
		"sold":
			if not _buying.is_empty() and m.size() == 4 and m[1] is int and m[1] == _buying.no:
				PlayerData.gold = maxi(PlayerData.gold - int(_buying.price), 0)
				PlayerData.notifier.changed.emit("gold")
				PlayerData.add_item(_buying.bottle)
				get_node("/root/Journey").save()
				UiSfx.play("coin")
				_buying = {}
				changed.emit()
		"gone":
			if not _buying.is_empty() and m.size() == 2 and m[1] is int and m[1] == _buying.no:
				_buying = {}
				Notices.tell("That bottle has just gone.")
				changed.emit()


## Somebody is at her counter.
func _asked_for(no: int, bottle: StringName, price: int) -> void:
	if not i_am_lily() or _sold.has(no):
		return
	if price != price_of(bottle) or not Brewing.take_off_shelf(bottle):
		_told = -1
		net._send(net.Kind.SHELF, ["gone", no])
		return
	_sold[no] = true
	PlayerData.add_gold(price)
	get_node("/root/Journey").save()
	net._send(net.Kind.SHELF, ["sold", no, String(bottle), price])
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

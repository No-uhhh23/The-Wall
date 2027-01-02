extends Node
## Trading hand to hand with the other player (Together, step 3). Both lay out what they give, both see it, and nothing
## changes hands until both have agreed to the very same two piles. Child of Together.
##
## This and Lily's shelf (shelf.gd) are the only ways a thing crosses the line into the other's save. So everything that
## comes is checked (pile_of), and a line that breaks or a game that is shut at any moment neither loses nor doubles
## anything: once both agree, the guest puts its pile aside (HELD, in its save), then the host settles, writes the number
## down (DONE, in its save) and says so, then the guest settles. If the guest never hears that, it asks when they meet
## again, the same two characters, and until then the pile stays put aside.
##
## On the line, Kind.TRADE: ["ask"] ["yes"] ["stop"] ["pile", turn, {items, gold}] ["agree", my turn, your turn]
## host: ["ready", number, who I am, guest's turn, host's turn] ["done", number] ["never", number]
## guest: ["held", number] ["no", number] ["how", number, who you were]

signal changed

const Page := preload("res://scripts/net/trade_panel.gd")
const HELD := "trade_held"    # SaveGame.extra, guest: [{no, host, give, get}]
const DONE := "trades_done"   # SaveGame.extra, host: the last numbers settled
const NEAR := 12.0           # m to each other, to begin
const BESIDE := 2.6          # m: near enough to hand something over
const MOST_KINDS := 24
const MOST_OF_ONE := 999
const MOST_GOLD := 1_000_000
const ASK_FOR := 25.0        # s an offer stands

var net: Node
var open := false            # both are at it
var mine := {"items": {}, "gold": 0}
var theirs := {"items": {}, "gold": 0}
var i_agree := false
var they_agree := false
var word := ""               # how it went, for the panel

var _turn := 0               # goes up with every change of my pile
var _their_turn := -1
var _asked := 0              # msec until which my question stands
var _was_asked := 0          # and theirs
var _binding := 0            # host: the number the guest is putting its pile aside for
var _holding := 0            # guest: the number of the trade that is open now, once my pile is put aside
var _panel: CanvasLayer


func _init(together: Node) -> void:
	net = together
	name = "Trade"


# ------------------------------------------------------------------ beginning and ending

## Can you trade with them right now? "" or why not.
func why_not() -> String:
	if not net.joined or net.friend.is_empty():
		return "Nobody is here to trade with."
	var me: Adventurer = net._me()
	if me == null or not is_instance_valid(net.body) or me.global_position.distance_to(net.body.global_position) > NEAR:
		return "Get closer to %s to trade." % net.friend_name()
	if Combat.is_dead(me) or me.has_meta(Combat.DOWN) or net.body.is_dead() or not Combat.duels.is_empty() or RingDuel.busy():
		return "Not now."
	return ""


## Asks them, or says yes to what they asked. Returns what to tell you.
func ask() -> String:
	var no := why_not()
	if no != "":
		return no
	if open:
		return ""
	if Time.get_ticks_msec() < _was_asked:
		net._send(net.Kind.TRADE, ["yes"])
		_begin()
		return ""
	_asked = Time.get_ticks_msec() + int(ASK_FOR * 1000)
	net._send(net.Kind.TRADE, ["ask"])
	return "You ask %s to trade." % net.friend_name()


## They have asked, and wait for your answer.
func asked() -> bool:
	return not open and Time.get_ticks_msec() < _was_asked


func _begin() -> void:
	open = true
	_binding = 0
	_holding = 0
	_asked = 0
	_was_asked = 0
	_their_turn = -1
	_turn += 1
	mine = {"items": {}, "gold": 0}
	theirs = {"items": {}, "gold": 0}
	i_agree = false
	they_agree = false
	word = ""
	_tell()
	for m in get_tree().get_nodes_in_group("game_menu"):      # you may have looked into your bag while you waited
		if m.get("is_open"):
			m.close()


## The page, as soon as no other menu is in the way (near).
func _show() -> void:
	if not is_instance_valid(_panel):
		_panel = Page.new()
		_panel.trade = self
		_panel.net = net
		get_tree().root.add_child(_panel)


func stop(words := "") -> void:
	if open:
		net._send(net.Kind.TRADE, ["stop"])
	_end(words)


## The line went, or one of you did.
func _end(words := "") -> void:
	var was := open
	open = false
	_binding = 0
	_asked = 0
	_was_asked = 0
	if is_instance_valid(_panel):
		_panel.leave()
	_panel = null
	if was and words != "":
		Notices.tell(words)
	changed.emit()


# ------------------------------------------------------------------ the piles

## May this be given away? "" or why not.
static func keeps(id: StringName) -> String:
	var it := PlayerData.item(id)
	if it.kind == "quest":
		return "That belongs to a quest."
	if it.get("description", "") == "Unknown item.":
		return "Nobody would know what that is."
	return PlayerData.favorite_error(id) if PlayerData.is_favorite(id) else ""


## Lays out so many of a thing (0 takes it back).
func lay(id: StringName, count: int) -> void:
	count = clampi(count, 0, mini(PlayerData.count_of(id), MOST_OF_ONE))
	if keeps(id) != "" or not mine.items.has(String(id)) and mine.items.size() >= MOST_KINDS:
		return
	if count == 0:
		mine.items.erase(String(id))
	else:
		mine.items[String(id)] = count
	_tell()


func lay_gold(amount: int) -> void:
	mine.gold = clampi(amount, 0, mini(PlayerData.gold, MOST_GOLD))
	_tell()


func _tell() -> void:
	_turn += 1
	_binding = 0
	i_agree = false
	they_agree = false
	net._send(net.Kind.TRADE, ["pile", _turn, mine])
	changed.emit()


## What came over the line, as a pile one can trust: known things only, sane numbers. {} if it is no pile at all.
static func pile_of(what: Variant) -> Dictionary:
	if not what is Dictionary or not what.get("items") is Dictionary or not what.get("gold") is int or what.items.size() > MOST_KINDS:
		return {}
	var out := {"items": {}, "gold": clampi(what.gold, 0, MOST_GOLD)}
	for id: Variant in what.items:
		if not id is String or id.length() > 80 or not what.items[id] is int or what.items[id] < 1 or what.items[id] > MOST_OF_ONE:
			return {}
		var it := PlayerData.item(StringName(id))
		if it.kind == "quest" or it.get("description", "") == "Unknown item.":      # a newer game knows things this one doesn't
			return {}
		out.items[id] = what.items[id]
	return out


## Have you got what you give, and room for what you get? "" or why not.
static func can(give: Dictionary, get_: Dictionary) -> String:
	if PlayerData.gold < int(give.gold):
		return "You no longer have that much gold."
	var room := PlayerData.bag_capacity - PlayerData.bag.size()
	for id: String in give.items:
		var n := PlayerData.count_of(StringName(id))
		if n < int(give.items[id]):
			return "You no longer have all of that."
		if PlayerData.item(StringName(id)).kind in PlayerData.STACKING:
			room += int(n == int(give.items[id]))
		else:
			room += int(give.items[id])
	for id: String in get_.items:
		if PlayerData.item(StringName(id)).kind in PlayerData.STACKING:
			room -= int(PlayerData.count_of(StringName(id)) == 0)
		else:
			room -= int(get_.items[id])
	return "Your bag has no room for all of that." if room < 0 else ""


static func _take(pile: Dictionary) -> void:
	for id: String in pile.items:
		PlayerData.remove_item(StringName(id), int(pile.items[id]))
	PlayerData.gold -= int(pile.gold)
	PlayerData.notifier.changed.emit("gold")


static func _put(pile: Dictionary) -> void:
	for id: String in pile.items:
		PlayerData.add_item(StringName(id), int(pile.items[id]))
	PlayerData.add_gold(int(pile.gold), false)      # out of a friend's purse, or your own: not earned
	PlayerData.notifier.changed.emit("gold")


static func save() -> void:
	(Engine.get_main_loop() as SceneTree).root.get_node("Journey").save()


## Which character this is, so that a trade is never settled with another one.
static func who_i_am() -> String:
	return "%d %s" % [SaveGame.created_unix, SaveGame.class_id]


static func is_empty(pile: Dictionary) -> bool:
	return pile.items.is_empty() and int(pile.gold) == 0


# ------------------------------------------------------------------ agreeing

## You agree, or think again.
func agree(yes: bool) -> void:
	if not open:
		return
	if yes and is_empty(mine) and is_empty(theirs):
		word = "Lay something out first."
		changed.emit()
		return
	if yes:
		var no := can(mine, theirs)
		if no != "":
			word = no
			changed.emit()
			return
	word = ""
	i_agree = yes
	if not yes:
		_binding = 0
	net._send(net.Kind.TRADE, ["agree", _turn if yes else -1, _their_turn])
	changed.emit()
	_try()


## Host: both have agreed, so the guest is asked to put its pile aside.
func _try() -> void:
	if not (open and i_agree and they_agree) or net.role != net.Role.HOST or _binding != 0:
		return
	var no := can(mine, theirs)
	if no != "":
		word = no
		_tell()
		return
	_binding = (randi() >> 1) + 1
	net._send(net.Kind.TRADE, ["ready", _binding, who_i_am(), _their_turn, _turn])


func _done() -> void:
	UiSfx.play("coin")
	_end("You and %s have traded." % net.friend_name())


## Guest: the host has both yeses. Your pile goes out of your bag and into safe keeping, in one and the same save.
func _hold(no: int, host: String, my_turn: int, their_turn: int) -> void:
	if not open or not i_agree or my_turn != _turn or their_turn != _their_turn or can(mine, theirs) != "":
		net._send(net.Kind.TRADE, ["no", no])
		return
	_holding = no
	_take(mine)
	SaveGame.extra[HELD] = SaveGame.extra.get(HELD, []) + [{"no": no, "host": host, "give": mine.duplicate(true), "get": theirs.duplicate(true)}]
	save()
	net._send(net.Kind.TRADE, ["held", no])


## Host: it is put aside, so now it is done, unless you thought again meanwhile.
func _settle(no: int) -> void:
	if not open or _binding != no or can(mine, theirs) != "":
		net._send(net.Kind.TRADE, ["never", no])
		return
	_take(mine)
	_put(theirs)
	var done: Array = SaveGame.extra.get(DONE, [])
	SaveGame.extra[DONE] = (done + [no]).slice(-40)
	save()
	net._send(net.Kind.TRADE, ["done", no])
	_done()


## Guest: how it ended. Yours back, or theirs for it.
func _resolve(no: int, done: bool) -> void:
	var all: Array = SaveGame.extra.get(HELD, [])
	var which := all.find_custom(func(h: Dictionary) -> bool: return h.no == no)
	if which < 0:
		return
	_put(all[which]["get" if done else "give"])
	all.remove_at(which)
	save()
	if done and open and no == _holding:
		_done()
	elif done:
		UiSfx.play("coin")
		Notices.tell("Your last trade with %s is settled. You have what you were promised." % net.friend_name())
	else:
		if open:
			_tell()
		Notices.tell("The trade with %s did not come off. You have your things back." % net.friend_name())
		changed.emit()


## Is there something left to settle, from before the line broke? Asked now and then while you are in the world.
func met() -> void:
	for h: Dictionary in SaveGame.extra.get(HELD, []):
		net._send(net.Kind.TRADE, ["how", h.no, h.host])


func hear(m: Array) -> void:
	if m.is_empty() or not m[0] is String:
		return
	match m[0]:
		"ask":
			if open:
				return
			if Time.get_ticks_msec() < _asked:      # both asked at once
				net._send(net.Kind.TRADE, ["yes"])
				_begin()
				return
			_was_asked = Time.get_ticks_msec() + int(ASK_FOR * 1000)
			Notices.tell("%s would like to trade with you." % net.friend_name())
			changed.emit()
		"yes":
			if not open and Time.get_ticks_msec() < _asked:
				_begin()
			elif not open:
				net._send(net.Kind.TRADE, ["stop"])
		"pile":
			if open and m.size() == 3 and m[1] is int:
				var p := pile_of(m[2])
				if p.is_empty():
					stop("%s offered something your game doesn't know. Updating both games puts that right." % net.friend_name())
					return
				_their_turn = m[1]
				theirs = p
				i_agree = false
				they_agree = false
				changed.emit()
		"agree":
			if open and m.size() == 3 and m[1] is int and m[2] is int:
				they_agree = m[1] == _their_turn and m[2] == _turn
				changed.emit()
				_try()
		"ready":
			if net.role == net.Role.GUEST and m.size() == 5 and m[1] is int and m[2] is String and m[3] is int and m[4] is int:
				_hold(m[1], m[2], m[3], m[4])
		"held":
			if net.role == net.Role.HOST and m.size() == 2 and m[1] is int:
				_settle(m[1])
		"no":
			if open and m.size() == 2 and m[1] is int and m[1] == _binding:
				_tell()
		"done", "never":
			if m.size() == 2 and m[1] is int:
				_resolve(m[1], m[0] == "done")
		"how":
			if m.size() == 3 and m[1] is int and m[2] is String and net._me() and m[2] == who_i_am():
				net._send(net.Kind.TRADE, ["done" if m[1] in SaveGame.extra.get(DONE, []) else "never", m[1]])
		"stop":
			_end("%s has put their things away." % net.friend_name())


# ------------------------------------------------------------------ beside them

var _offers := false         # the key is ours right now


## Every frame while the two are connected (Together).
func near() -> void:
	if open:
		if why_not() != "":
			stop("You are too far apart to trade.")
		elif not is_instance_valid(_panel) and not _menu_open():
			_show()
		return
	var me: Adventurer = net._me()
	var far := INF
	if me and is_instance_valid(net.body) and net.body.visible and me.global_position.distance_to(net.body.global_position) < BESIDE and me.mount == null \
			and not net.body.is_down() and why_not() == "" and not _in_a_fight(me) and not _menu_open():
		far = AimedAt.cost(me, net.body.global_position)
	_offers = AimedAt.first(self, far)
	Notices.ask(self, "interact", ("trade with %s, who has asked" if asked() else "trade with %s") % net.friend_name() if _offers else "", 2)


static func _in_a_fight(me: Adventurer) -> bool:
	return Combat.now_msec() - me.clashed_ms < 5000


func _menu_open() -> bool:
	return DialogueBox.speaking > 0 or (get_tree().get_nodes_in_group("modal_ui") + get_tree().get_nodes_in_group("game_menu")).any(func(n: Node) -> bool: return n.get("is_open") == true)


func _unhandled_input(event: InputEvent) -> void:
	if _offers and not open and event.is_action_pressed("interact") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		get_viewport().set_input_as_handled()
		var words := ask()
		if words != "":
			Notices.tell(words)


func quiet() -> void:
	_offers = false
	AimedAt.first(self, INF)
	Notices.ask(self, "", "")

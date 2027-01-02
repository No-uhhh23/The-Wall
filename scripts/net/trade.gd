extends Node
## Trading hand to hand with the other player (Together, step 3). Both lay out what they give, both see it, and nothing
## changes hands until both have agreed to the very same two piles. Child of Together.
##
## This and Lily's shelf (shelf.gd) are the only ways a thing crosses the line into the other's save. So everything that
## comes is checked (pile_of), and the order is such that a line that breaks never costs anybody what they had: the host
## settles first and says so; until the guest hears it, the guest keeps everything. Said again once they are back.
##
## On the line, Kind.TRADE: ["ask"] ["yes"] ["no"] ["pile", turn, {items, gold}] ["agree", my turn, your turn]
## ["done", number, what the guest gives, what the guest gets] ["stop"]

signal changed

const Page := preload("res://scripts/net/trade_panel.gd")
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
var _number := 0             # of the last trade the host settled
var _unheard := []           # the host's last "done", until the guest says it has it
var _settled := {}           # guest: numbers of trades already carried out
var _agreed := []            # the two piles I last said yes to: [I give, I get]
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
		_show()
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
	_agreed = []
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
	_show()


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


## It changes hands, here. Gives what is still there, should something have gone since.
static func settle(give: Dictionary, get_: Dictionary) -> void:
	for id: String in give.items:
		PlayerData.remove_item(StringName(id), mini(int(give.items[id]), PlayerData.count_of(StringName(id))))
	for id: String in get_.items:
		PlayerData.add_item(StringName(id), int(get_.items[id]))
	PlayerData.gold = maxi(PlayerData.gold - int(give.gold), 0)
	PlayerData.add_gold(int(get_.gold), false)      # out of a friend's purse: not earned
	PlayerData.notifier.changed.emit("gold")
	(Engine.get_main_loop() as SceneTree).root.get_node("Journey").save()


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
	if yes:
		_agreed = [mine.duplicate(true), theirs.duplicate(true)]
	net._send(net.Kind.TRADE, ["agree", _turn if yes else -1, _their_turn])
	changed.emit()
	_try()


## The host settles, once both have agreed.
func _try() -> void:
	if not (open and i_agree and they_agree) or net.role != net.Role.HOST:
		return
	var no := can(mine, theirs)
	if no != "":
		word = no
		_tell()
		return
	_number = randi() >> 1
	_unheard = ["done", _number, theirs.duplicate(true), mine.duplicate(true)]
	settle(mine, theirs)
	net._send(net.Kind.TRADE, _unheard)
	_done()


func _done() -> void:
	UiSfx.play("coin")
	_end("You and %s have traded." % net.friend_name())


## They are back after the line broke: a trade they never heard the end of.
func back() -> void:
	if not _unheard.is_empty():
		net._send(net.Kind.TRADE, _unheard)


## Somebody else is at the door, or nobody any more.
func forget() -> void:
	_unheard = []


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
		"done":
			if net.role == net.Role.GUEST and m.size() == 4 and m[1] is int:
				net._send(net.Kind.TRADE, ["got", m[1]])
				var give := pile_of(m[2])
				var get_ := pile_of(m[3])
				if _settled.has(m[1]) or give.is_empty() or get_.is_empty() or not _agreed_to(give, get_):
					return
				_settled[m[1]] = true
				settle(give, get_)
				_done()
		"got":
			if not _unheard.is_empty() and m.size() == 2 and m[1] is int and m[1] == _unheard[1]:
				_unheard = []
		"stop":
			_end("%s has put their things away." % net.friend_name())


## Only what you said yes to is carried out; also when you had second thoughts while the host's word was on its way.
func _agreed_to(give: Dictionary, get_: Dictionary) -> bool:
	return _agreed.size() == 2 and give == _agreed[0] and get_ == _agreed[1]


# ------------------------------------------------------------------ beside them

var _offers := false         # the key is ours right now


## Every frame while the two are connected (Together).
func near() -> void:
	if open:
		if why_not() != "":
			stop("You are too far apart to trade.")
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

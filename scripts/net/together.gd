extends Node
## Autoload "Together": two people in one world over the same Wi-Fi. One opens their world (the host), the other
## joins it from the title screen (the guest).
##
## Step 1, "be together": each computer still runs its own whole game on its own save. What goes over the wire is
## only what the other needs to SEE: where you are, how you move, what you wear and ride, and from the host the hour
## and the weather. Nothing that arrives is ever written into a save, so a lost connection can't harm one.
## The other player's body is a Traveller (traveller.gd).
##
## Step 2, "fight together": beyond the Wall there is one set of monsters for both (shared_mobs.gd), and you help each
## other up (rescue.gd).
##
## Step 3, "share the town": trading hand to hand (trade.gd), Lily's shelf sold by whoever plays her (shelf.gd), duels
## with each other (net_duel.gd), steps of a quest you are both on (shared_quests.gd), and the people who stroll through
## the town (townsfolk.gd). Of all that comes from the other side only a trade, a bottle bought and a shared step reach a save.
## Chests, shops, and what people think of you are each player's own (HANDOFF.md, "Playing together").
##
## Messages are plain [kind, data] arrays (var_to_bytes, never objects) over ENet, not Godot RPCs: two different
## versions of the game can then still tell each other so, instead of failing without a word.
##
## Costs nothing alone: it does not run until a world is opened or joined.

signal changed               # opened, joined, somebody came or went, or a word about how it goes (`news`)

const Traveller := preload("res://scripts/net/traveller.gd")
const SharedMobs := preload("res://scripts/net/shared_mobs.gd")
const Rescue := preload("res://scripts/net/rescue.gd")
const Trade := preload("res://scripts/net/trade.gd")
const Shelf := preload("res://scripts/net/shelf.gd")
const NetDuel := preload("res://scripts/net/net_duel.gd")
const SharedQuests := preload("res://scripts/net/shared_quests.gd")
const Townsfolk := preload("res://scripts/net/townsfolk.gd")
const TravellerMark := preload("res://scripts/net/traveller_mark.gd")

## Raise it whenever a message changes so that an older game would misread it. Two games must agree on it.
const PROTOCOL := 4
const PORT := 24645          # the game itself (UDP)
const ASK_PORT := 24646      # "whose worlds are open here?" (UDP)
const APP := "the-wall"
const SEND_EVERY := 0.05     # s between two looks at where you are
const QUIET := 8.0           # s without a word (a long loading freeze): the body is put away until they are back
const KNOCK_FOR := 15.0      # s until a join gives up
const RETRY_EVERY := 5.0
const RETRY_FOR := 180.0     # s the guest looks for the way back after the connection dropped
const SKY_PACE := 150.0      # game minutes a second, when the guest's sky catches up with the host's
const PLACES := {"res://scenes/main.tscn": 1, "res://scenes/beyond/beyond.tscn": 2}
## Where both must be the same for two people to stand on the same ground. Different: they are told.
const SAME_GROUND := ["scripts/beyond/beyond_world_gen.gd", "scripts/beyond/beyond_terrain.gd", "scripts/beyond/beyond_rim_land.gd",
	"scripts/beyond/beyond_travel.gd", "scripts/outpost/town/town_builder.gd", "scripts/outpost/town/town_ground.gd",
	"scripts/outpost/outpost_builder.gd", "scripts/items/item_catalog.gd", "scripts/mounts/mount_catalog.gd", "scripts/characters/vrm_body.gd",
	"scripts/mobs/mob_catalog.gd", "scripts/bosses/boss_fight_moves.gd"]

enum Kind { HELLO, WELCOME, NO, WHO, WEAR, STATE, DEED, WORLD, MOB_IN, MOB_OUT, MOBS, MOB_ACT, BLOW, MOB_ASK, GIVE, BANDS, WIPED, HELP,
	TRADE, SHELF, DUEL, QUEST, FOLK }
## Comes with the end of the line when somebody left on purpose; a lost line has none.
const GOODBYE := 1
enum Role { ALONE, HOST, GUEST }

## The other player plays Lily: the Lily of this world steps aside (OutpostMerchants).
static var lily_is_here := false

var role: int = Role.ALONE
var joined := false          # the two are connected and have agreed on the version
var news := ""               # how it goes, in words, for the panel and the menu
var failed := false          # `news` says why it did not work
var host_name := ""          # whose world this is, for the guest
var friend := {}             # the other's {name, class_id, sex, features}, once they are in the game
var friend_place := 0        # 0 not in the world yet, 1 town, 2 beyond
var body: Adventurer         # their Traveller, while you are in the same place
var found := {}              # address -> {name, computer, busy}: open worlds heard of (look_for_worlds)

var _net: ENetConnection
var _peer: ENetPacketPeer    # the other one
var _ask: PacketPeerUDP      # the host listens on it, the guest asks with it
var _looking := false
var _ask_t := 0.0
var _address := ""
var _knock_t := 0.0
var _retry_left := 0.0
var _retry_t := 0.0
var _send_t := 0.0
var _settle_t := 0
var _slow_t := 0.0
var _heard := 0              # msec of the last word from them
var _told := {}              # Kind -> hash of what was sent last, so it goes only when it changed
var _wear := {}              # what they wear, kept for when their body is made
var _host_minutes := -1.0    # the host's hour, running on here
var _storm := []             # [on, seconds left] of the host's weather
var _print := ""
var _fighter: Combatant      # yours, whose blows are passed on
var mobs: SharedMobs
var trade: Trade
var shelf: Shelf
var duel: NetDuel
var quests: SharedQuests
var folk: Townsfolk
var _saver: Rescue           # on your own body, beyond the Wall


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # a settings page holds the world, not the line
	process_priority = 80
	set_process(false)
	mobs = SharedMobs.new(self)
	add_child(mobs)
	trade = Trade.new(self)
	add_child(trade)
	shelf = Shelf.new(self)
	add_child(shelf)
	duel = NetDuel.new(self)
	add_child(duel)
	quests = SharedQuests.new(self)
	add_child(quests)
	folk = Townsfolk.new(self)
	add_child(folk)


func _exit_tree() -> void:
	close()


# ------------------------------------------------------------------ opening, joining, leaving

## Opens your world to the others on this Wi-Fi. "" or why not.
func open_world() -> String:
	close()
	var s := get_tree().current_scene
	if SaveGame.in_test() and s and PLACES.has(s.scene_file_path):      # its gifts and blows would reach somebody's real character
		return _say("The test journey is played alone.", true)
	_net = ENetConnection.new()
	if _net.create_host_bound("*", PORT, 4, 2) != OK:
		_net = null
		return _say("Your world could not be opened: another copy of the game on this computer has one open already.", true)
	_ask = PacketPeerUDP.new()
	if _ask.bind(ASK_PORT) != OK:      # they can still type the address
		_ask = null
	if Townsfolk.seed_ == 0:      # opened beyond the Wall: this is how the town will be
		Townsfolk.seed_ = (randi() >> 1) + 1
	role = Role.HOST
	set_process(true)
	_say_open()
	return ""


## Knocks at a world. `changed` and `joined` or `failed` tell how it went.
func join(address: String) -> void:
	close()
	role = Role.GUEST
	_address = address.strip_edges()
	set_process(true)
	_say("Knocking...")
	_knock()


## Leaves, or shuts your own world. Your game goes on alone.
func close(word := "") -> void:
	_part("")
	_drop_line(GOODBYE)
	if _ask:
		_ask.close()
		_ask = null
	_looking = false
	role = Role.ALONE
	host_name = ""
	_host_minutes = -1.0
	_retry_left = 0.0
	if word != "":
		_say(word)
	else:
		news = ""
		failed = false
		changed.emit()


func _drop_line(word := 0) -> void:
	if _net:
		for p in _net.get_peers():
			p.peer_disconnect_now(word)
		_net.flush()
		_net.destroy()
	_net = null
	_peer = null


func _knock() -> void:
	_drop_line()
	_net = ENetConnection.new()
	_knock_t = KNOCK_FOR
	if _net.create_host(1, 2) == OK:
		_peer = _net.connect_to_host(_address, PORT, 2)
	if _peer == null:
		_knock_t = 0.0


func _say(words: String, bad := false) -> String:
	news = words
	failed = bad
	changed.emit()
	return words if bad else ""


func _say_open() -> void:
	var at := my_addresses()
	_say("Your world is open. Whoever is on the same Wi-Fi can join it from the title screen%s." % ("; its address is %s" % " or ".join(at.slice(0, 2)) if not at.is_empty() else ""))


## They are gone (or you are): their body, their name, their Lily.
func _part(word: String) -> void:
	var was := friend.duplicate()
	joined = false
	friend = {}
	friend_place = 0
	_wear = {}
	_told.clear()
	_storm = []
	lily_is_here = false
	quests.theirs = {}
	trade._end("The trade is off." if trade.open else "")
	trade.quiet()
	_put_away()
	shelf.forget()
	if word != "" and not was.is_empty():
		Notices.tell(word)


func _put_away() -> void:
	if is_instance_valid(body):
		duel.call_off()
		body.leave()
	body = null


# ------------------------------------------------------------------ whose worlds are open?

## The title screen's list: asks round the Wi-Fi every second until told to stop.
func look_for_worlds(on: bool) -> void:
	if role != Role.ALONE:
		return
	_looking = on
	found.clear()
	if _ask:
		_ask.close()
		_ask = null
	if on:
		_ask = PacketPeerUDP.new()
		_ask.set_broadcast_enabled(true)
		_ask_t = 0.0
	set_process(on or WorldTime.shift != 0.0 or mobs.busy())


## This computer's own addresses on the Wi-Fi, to read out to the other if the list stays empty.
static func my_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out


func _ask_round(delta: float) -> void:
	_ask_t -= delta
	if _ask_t <= 0.0:
		_ask_t = 1.0
		var to := PackedStringArray(["255.255.255.255", "127.0.0.1"])
		# Windows sends the first one through one network card only; these reach the others.
		for a in my_addresses():
			to.append(a.substr(0, a.rfind(".")) + ".255")
		for a in to:
			_ask.set_dest_address(a, ASK_PORT)
			_ask.put_packet(var_to_bytes([APP, "who"]))
		for a: String in found.keys():
			if Time.get_ticks_msec() - int(found[a].at) > 4000:
				found.erase(a)
				changed.emit()
	while _ask.get_available_packet_count() > 0:
		var m: Variant = _read(_ask.get_packet())
		var from := _ask.get_packet_ip()
		if not (m is Array and m.size() == 3 and m[0] is String and m[0] == APP and m[2] is Dictionary):
			continue
		var w := {"name": _word(m[2].get("name"), 28), "computer": _word(m[2].get("computer"), 24), "busy": m[2].get("busy") == true}
		# The same world heard twice, over the loopback and over the Wi-Fi: one is enough.
		if found.keys().any(func(a: String) -> bool: return a != from and found[a].name == w.name and found[a].computer == w.computer):
			continue
		var new: bool = not found.has(from) or found[from].busy != w.busy or found[from].name != w.name
		w.at = Time.get_ticks_msec()
		found[from] = w
		if new:
			changed.emit()


func _answer_round() -> void:
	while _ask.get_available_packet_count() > 0:
		var m: Variant = _read(_ask.get_packet())
		if m is Array and m.size() == 2 and m[0] is String and m[0] == APP:
			_ask.set_dest_address(_ask.get_packet_ip(), _ask.get_packet_port())
			_ask.put_packet(var_to_bytes([APP, "here", {"name": PlayerChoice.display_name(), "computer": OS.get_environment("COMPUTERNAME"), "busy": joined}]))


# ------------------------------------------------------------------ the line

func _process(delta: float) -> void:
	if _ask:
		if role == Role.HOST:
			_answer_round()
		elif _looking:
			_ask_round(delta)
	if _net:
		_listen()
	if role == Role.GUEST and not joined:
		_wait_or_retry(delta)
	if joined:
		if _net and Time.get_ticks_msec() - _heard > QUIET * 1000.0:
			_put_away()
			friend_place = 0
		_send_t -= delta
		if _send_t <= 0.0:
			_send_t = SEND_EVERY
			_tell_state()
			_meet()
			duel.beat()
			mobs.beat()
			folk.beat(SEND_EVERY)
		_slow_t -= delta
		if _slow_t <= 0.0:
			_slow_t = 0.5
			_tell_rest()
			shelf.beat()
			_settle_t += 1
			if _settle_t % 8 == 0 and _me():      # (not from the title: which character you are is only known here)
				trade.met()
				shelf.met()
		trade.near()
	elif mobs.busy():
		_send_t -= delta
		if _send_t <= 0.0:
			_send_t = SEND_EVERY
			mobs.beat()
	_follow_sky(delta)
	if role == Role.ALONE and not _looking and WorldTime.shift == 0.0 and not mobs.busy():
		set_process(false)


func _wait_or_retry(delta: float) -> void:
	if _knock_t > 0.0:
		_knock_t -= delta
		if _knock_t <= 0.0:
			_no_answer()
	elif _retry_left > 0.0:
		_retry_left -= delta
		_retry_t -= delta
		if _retry_left <= 0.0:
			close("The way back to %s's world was not found. You are in your own." % host_name)
			Notices.tell("The connection stayed away. You are in your own world; join again from the title screen.")
		elif _retry_t <= 0.0:
			_knock()
	else:
		_no_answer()


func _no_answer() -> void:
	_drop_line()
	_knock_t = 0.0
	if _retry_left > 0.0:
		_retry_t = RETRY_EVERY
		return
	role = Role.ALONE
	_say("Nobody answered at %s. Is the world open there, and are both computers on the same Wi-Fi? If Windows asked that computer about the network, the answer must be Allow." % _address, true)


func _listen() -> void:
	for i in 200:
		var e: Array = _net.service(0)
		var from := e[1] as ENetPacketPeer
		match e[0]:
			ENetConnection.EVENT_NONE, ENetConnection.EVENT_ERROR:
				return
			ENetConnection.EVENT_CONNECT:
				# A loading screen may hold everything for seconds: that is not yet a lost line.
				from.set_timeout(64, 20000, 45000)
				# And ENet must not begin to throw states away because the answers came late once.
				from.throttle_configure(5000, ENetPacketPeer.PACKET_THROTTLE_SCALE, 0)
				if role == Role.GUEST:
					_send(Kind.HELLO, {"app": APP, "protocol": PROTOCOL, "print": fingerprint(), "computer": OS.get_unique_id().md5_text(), "back": _retry_left > 0.0})
			ENetConnection.EVENT_DISCONNECT:
				if from == _peer and int(e[2]) == GOODBYE and joined:
					_goodbye()
				elif from == _peer:
					_lost()
			ENetConnection.EVENT_RECEIVE:
				var m: Variant = _read(from.get_packet())
				if m is Array and m.size() == 2 and m[0] is int:
					_hear(from, m[0], m[1])
		if _net == null:      # closed by what was just heard
			return


func _lost() -> void:
	var who := friend_name()
	var were := joined
	_peer = null
	if role == Role.HOST:
		_part("%s's connection was lost. The door stays open." % who)
		_say_open()
	elif were:
		_part("")
		_drop_line()
		_retry_left = RETRY_FOR
		_retry_t = 1.0
		_say("The connection was lost. Looking for the way back...")
		Notices.tell("Lost the way to %s's world. You are in your own now, and nothing is lost. Looking for the way back." % host_name)
	else:
		_no_answer()


static func _read(bytes: PackedByteArray) -> Variant:
	return bytes_to_var(bytes) if bytes.size() >= 4 and bytes.size() < 65536 else null


func _send(kind: int, what: Variant, sure := true, to: ENetPacketPeer = null) -> void:
	var p := to if to else _peer
	if p and p.get_state() == ENetPacketPeer.STATE_CONNECTED:
		p.send(0 if sure else 1, var_to_bytes([kind, what]), ENetPacketPeer.FLAG_RELIABLE if sure else 0)


func _hear(from: ENetPacketPeer, kind: int, what: Variant) -> void:
	if kind == Kind.HELLO and role == Role.HOST and what is Dictionary:
		_greet(from, what)
		return
	if from != _peer:
		return
	_heard = Time.get_ticks_msec()
	if kind == Kind.WELCOME and role == Role.GUEST and what is Dictionary:
		joined = true
		_knock_t = 0.0
		host_name = _word(what.get("name"), 28)
		Townsfolk.told(what.get("folk"), what.get("names"))
		if _retry_left > 0.0:
			Notices.tell("You are back in %s's world." % host_name)
		_retry_left = 0.0
		_say("You are at the door of %s's world.%s" % [host_name, _other_version(what)])
	elif kind == Kind.NO and role == Role.GUEST:
		var why := _word(what, 300)
		_retry_left = 0.0
		_drop_line()
		_knock_t = 0.0
		role = Role.ALONE
		_say(why, true)
	elif not joined:
		return
	elif kind == Kind.WHO and what is Dictionary:
		_met(what)
	elif kind == Kind.WEAR and what is Dictionary:
		_wear = what
		if is_instance_valid(body):
			body.wear(_wear)
	elif kind == Kind.STATE and what is Array:
		_moved(what)
	elif kind == Kind.DEED and what is Array and is_instance_valid(body):
		body.deed(what)
	elif kind == Kind.WORLD and what is Array and role == Role.GUEST and what.size() == 3:
		if (what[0] is float) and is_finite(what[0]):
			_host_minutes = fposmod(what[0], WorldTime.DAY_MINUTES)
		_storm = [what[1] == true, float(what[2])] if what[2] is float and what[1] is bool else []
	elif kind == Kind.HELP:
		if is_instance_valid(_saver) and _saver.down:
			_saver.rise(FriendDown.HELPED, true)
			Notices.tell("%s has you back on your feet." % friend_name())
	elif kind == Kind.TRADE and what is Array:
		trade.hear(what)
	elif kind == Kind.SHELF and what is Array:
		shelf.hear(what)
	elif kind == Kind.DUEL and what is Array:
		duel.hear(what)
	elif kind == Kind.QUEST and what is Array:
		quests.hear(what)
	elif kind == Kind.FOLK and what is Array:
		folk.hear(what)
	elif kind >= Kind.MOB_IN and kind <= Kind.WIPED:
		mobs.hear(kind, what)


func _goodbye() -> void:
	_peer = null
	if role == Role.HOST:
		_part("%s has gone home to their own world." % friend_name())
		_say_open()
	else:
		var whose := host_name
		close("%s's world was closed." % whose)
		Notices.tell("%s's world was closed. You are in your own now, with everything you carry." % whose)


## Somebody knocks at your world.
func _greet(from: ENetPacketPeer, hello: Dictionary) -> void:
	var theirs: int = hello.protocol if hello.get("protocol") is int else 0
	var no := ""
	if theirs != PROTOCOL:
		var old_one := "Your game" if theirs < PROTOCOL else "The game of whoever opened this world"
		no = "The two games are different versions and can't play together yet. %s is the older one: update it, then try again." % old_one
	elif joined and hello.get("computer") != _guest_id:
		no = "Somebody is visiting this world already. There is room for one guest at a time."
	if no != "":
		_send(Kind.NO, no, true, from)
		from.peer_disconnect_later()
		return
	if _peer and _peer != from:      # the same computer again, sooner than its old line was given up
		_peer.peer_disconnect_now()
		_part("")
	_peer = from
	_guest_id = hello.get("computer")
	joined = true
	_told.clear()
	_heard = Time.get_ticks_msec()
	_send(Kind.WELCOME, {"name": PlayerChoice.display_name(), "print": fingerprint(), "folk": Townsfolk.seed_, "names": Townsfolk.cast})
	_say("Somebody is on the way into your world.%s" % _other_version(hello))


var _guest_id: Variant = null


func _other_version(what: Dictionary) -> String:
	var theirs := _word(what.get("print"), 40)
	if theirs == "" or fingerprint() == "" or theirs == fingerprint():
		return ""
	return " The two games are not quite the same version, so here and there you may see each other a little off the ground. Updating both puts that right."


## Of the files that shape the ground, whichever line endings they were saved with. "" where the game was exported.
func fingerprint() -> String:
	if _print == "":
		var all := ""
		for f: String in SAME_GROUND:
			if not FileAccess.file_exists("res://" + f):
				return ""
			all += FileAccess.get_file_as_string("res://" + f).replace("\r", "").md5_text()
		_print = all.md5_text()
	return _print


static func _word(v: Variant, longest: int) -> String:
	return (v as String).strip_escapes().left(longest) if v is String else ""


func friend_name() -> String:
	return String(friend.get("name", "Your guest" if role == Role.HOST else (host_name if host_name != "" else "Your friend")))


# ------------------------------------------------------------------ telling them about you

## Your own body, once you stand in the outpost or the land beyond.
func _me() -> Adventurer:
	var s := get_tree().current_scene
	if s == null or not PLACES.has(s.scene_file_path) or s.get("is_built") == false or s.get("ready_to_play") == false:
		return null
	var p: Variant = s.get("player")
	return p as Adventurer if is_instance_valid(p) and (p as Node).is_inside_tree() else null


func _place() -> int:
	return PLACES[get_tree().current_scene.scene_file_path] if _me() else 0


func _tell_state() -> void:
	var me := _me()
	if me == null:
		_send(Kind.STATE, [Time.get_ticks_msec(), 0], false)
		return
	_send(Kind.STATE, Traveller.look_at_me(me, get_tree().current_scene, _place()), false)
	var c := Combat.combatant_of(me)
	if c != _fighter:
		_fighter = c
		if c:
			c.state_changed.connect(_on_deed)


## A blow, a spell or a roll begins: they see it too.
func _on_deed(state: int) -> void:
	if joined and is_instance_valid(_fighter) and state in [Combatant.State.ATTACK, Combatant.State.CAST, Combatant.State.DODGE]:
		_send(Kind.DEED, Traveller.deed_of(_fighter, state))


func _tell_rest() -> void:
	var me := _me()
	if me:
		_tell_once(Kind.WHO, {"name": PlayerChoice.display_name(), "class_id": PlayerChoice.class_id, "sex": PlayerChoice.sex, "features": PlayerChoice.features})
		_tell_once(Kind.WEAR, Traveller.worn_by(me))
		var at: Array = quests.standing()
		if _told.get(Kind.QUEST) != at:
			_told[Kind.QUEST] = at
			_send(Kind.QUEST, at)
	if role != Role.HOST or get_tree().paused:
		return
	var weather := _weather()
	_send(Kind.WORLD, [fposmod(WorldTime.minutes + WorldTime.shift, WorldTime.DAY_MINUTES),
		weather.call("raging") if weather else null, float(weather.get("_left")) if weather else 0.0])


func _tell_once(kind: int, what: Dictionary) -> void:
	var h := what.hash()
	if _told.get(kind) != h:
		_told[kind] = h
		_send(kind, what)


# ------------------------------------------------------------------ hearing about them

func _met(who: Dictionary) -> void:
	if not (who.get("class_id") is String) or not ClassCatalog.is_valid(who.class_id):
		return
	var new := friend.is_empty()
	var name := _word(who.get("name"), 28)
	var f := {}
	if who.get("features") is Dictionary:
		for k: Variant in who.features:
			if k is String and (who.features[k] is Color or who.features[k] is float or who.features[k] is int or who.features[k] is String or who.features[k] is bool):
				f[k] = who.features[k]
	var now := {"name": name if name != "" else "Your friend", "class_id": who.class_id, "sex": "female" if who.get("sex") == "female" else "male", "features": f}
	if now != friend:
		_put_away()
	friend = now
	lily_is_here = friend.class_id == "apothecary"
	if new:
		if role == Role.HOST:
			Notices.tell("%s has come into your world." % friend.name)
			_say("%s is in your world." % friend.name)
		else:
			host_name = friend.name
			_say("You are in %s's world." % friend.name)
			Notices.tell("%s is here too." % friend.name)


func _moved(s: Array) -> void:
	var place: int = s[1] if s.size() > 1 and s[1] is int else 0
	if place != friend_place:
		var was := friend_place
		friend_place = place
		if not friend.is_empty() and place > 0 and was >= 0 and _place() > 0:
			if place == 2 and _place() == 1:
				var gate := _word(s[Traveller.GATE], 40) if s.size() > Traveller.GATE else ""
				Notices.tell("%s is beyond the Wall%s." % [friend.name, ", at %s" % GateLocks.title(StringName(gate)) if BeyondTravel.SPAWNS.has(StringName(gate)) else ""])
			elif place == 1 and _place() == 2:
				Notices.tell("%s is in the outpost." % friend.name)
	if is_instance_valid(body) and place == _place():
		body.moved(s)


func help_up() -> void:
	_send(Kind.HELP, true)


## Their body stands wherever you both are.
func _meet() -> void:
	var here := _place()
	if here == 2 and not is_instance_valid(_saver):
		_saver = Rescue.attach(_me(), self, true)
	if here == 0 or friend.is_empty() or friend_place != here:
		_put_away()
		return
	if not is_instance_valid(body):
		body = Traveller.make(get_tree().current_scene, friend, _wear)
		if here == 2:
			Rescue.attach(body, self, false)
			var input := _me().get_node_or_null("PlayerCombatInput") as PlayerCombatInput
			if input and input.hud:
				var mark := TravellerMark.new()
				mark.who = body
				mark.below = input.hud.friends
				input.hud.other = mark
				input.hud.add_child(mark)


# ------------------------------------------------------------------ one sky

func _weather() -> Node:
	var s := get_tree().current_scene
	return s.get_node_or_null("Atmosphere/Weather") if s and PLACES.get(s.scene_file_path, 0) == 2 else null


## The guest sees the host's hour and weather. Only the hour is moved (WorldTime.shift): the guest's own calendar,
## rent and shops go by their own clock, which nothing here touches.
func _follow_sky(delta: float) -> void:
	var guest := role == Role.GUEST and joined and SaveGame.intro_done
	var goal := 0.0
	if guest and _host_minutes >= 0.0:
		goal = _host_minutes - fposmod(WorldTime.minutes, WorldTime.DAY_MINUTES)
	elif role == Role.GUEST and _retry_left > 0.0:
		return      # back in a moment, perhaps: the sky waits
	var off := wrapf(goal - WorldTime.shift, -WorldTime.DAY_MINUTES * 0.5, WorldTime.DAY_MINUTES * 0.5)
	if absf(off) > 1.5 or (off != 0.0 and not guest):
		# Behind the loading screen at once; before your eyes as a quick passing of hours.
		WorldTime.shift += off if _me() == null else clampf(off, -SKY_PACE * delta, SKY_PACE * delta)
		WorldTime.shift = wrapf(WorldTime.shift, -WorldTime.DAY_MINUTES * 0.5, WorldTime.DAY_MINUTES * 0.5)
		if not guest and absf(WorldTime.shift) < 0.01:
			WorldTime.shift = 0.0
	var weather := _weather()
	if weather:
		weather.call("follow", _storm if guest else [])
	if guest and _host_minutes >= 0.0 and not get_tree().paused and _me():
		_host_minutes = fposmod(_host_minutes + delta * WorldTime.speed_at(_host_minutes / 60.0) / 60.0, WorldTime.DAY_MINUTES)

class_name StorehouseLease
extends RefCounted
## Renting space at the Stash House. Until you own land (Homestead), this is
## the only safe place in the outpost for things you can't afford to lose,
## and it costs a small weekly fee.
##
## Rent is counted in game days (WorldTime.day()): a lease is paid through a
## day, and runs out at the end of it. When it runs out the keeper seals your
## space: nothing is ever lost or sold, but you can't take anything out or put
## anything in until you settle what you owe (at most ARREARS_CAP_DAYS of it).
##
## Saved in SaveGame.extra["storehouse"] = {tier, paid_through, free_used,
## reminded_day}. tier is an index into TIERS, -1 for no lease.
##
##     StorehouseLease.has_lease() / is_sealed() / days_left() / capacity()
##     StorehouseLease.quote(tier, weeks)   -> {cost, credit, arrears, error}
##     StorehouseLease.rent(tier, weeks)    -> "" or a reason (pays, saves)
##     StorehouseLease.start_free_week()    -> first week of a shelf, free
##     StorehouseLease.settle()             -> pays what is owed, unseals
##     StorehouseLease.end_lease()          -> only when the space is empty

const WEEK_DAYS := 7
const MAX_WEEKS := 4
## You never owe more than this many days of rent, however long you were away.
const ARREARS_CAP_DAYS := 14

## Price per week, in gold (a game week is ~3-4 hours of play). A night at
## the inn is 10 gold and an early run beyond the Wall brings home ~80-150,
## so a shelf is pocket money, a bay a small felt fee, and a strongroom a
## real choice until you own land (EconomyBalance has the targets).
const TIERS := [
	{"id": "shelf", "name": "Shelf", "a": "a shelf", "stacks": 15, "week": 8,
		"blurb": "A locked shelf in the back. Enough for a few relics and your best spare blade."},
	{"id": "bay", "name": "Storage bay", "a": "a storage bay", "stacks": 35, "week": 25,
		"blurb": "A walled bay with its own iron gate. Room for a raider's spoils."},
	{"id": "strongroom", "name": "Strongroom", "a": "a strongroom", "stacks": 70, "week": 60,
		"blurb": "A vaulted room under the floor, two locks, one key. For hoarders."},
]


static func tier() -> int:
	var t := int(_data().get("tier", -1))
	return t if t >= -1 and t < TIERS.size() else -1


static func tier_info(t: int = -2) -> Dictionary:
	if t == -2:
		t = tier()
	return TIERS[t] if t >= 0 and t < TIERS.size() else {}


static func has_lease() -> bool:
	return tier() >= 0


static func paid_through() -> int:
	return int(_data().get("paid_through", 0))


## Days the lease still covers, counting today (0 once it has run out).
static func days_left() -> int:
	if not has_lease():
		return 0
	return maxi(paid_through() - WorldTime.day() + 1, 0)


static func is_sealed() -> bool:
	return has_lease() and days_left() <= 0


static func days_overdue() -> int:
	if not has_lease():
		return 0
	return mini(maxi(WorldTime.day() - paid_through(), 0), ARREARS_CAP_DAYS)


static func daily_rate(t: int = -2) -> float:
	var info := tier_info(t)
	return float(info.get("week", 0)) / WEEK_DAYS


## What you owe right now to unseal your space.
static func arrears() -> int:
	return int(ceil(daily_rate() * days_overdue()))


## Stacks you may keep at the Stash House (0 without a lease).
static func capacity() -> int:
	return int(tier_info().get("stacks", 0))


static func free_week_used() -> bool:
	return bool(_data().get("free_used", false))


## What renting `t` for `weeks` would cost now: arrears are added, unused
## days of the current lease are credited when you switch size.
static func quote(t: int, weeks: int = 1) -> Dictionary:
	var out := {"cost": 0, "credit": 0, "arrears": 0, "error": ""}
	if t < 0 or t >= TIERS.size():
		out.error = "There's no such space."
		return out
	weeks = clampi(weeks, 1, MAX_WEEKS)
	var price := int(TIERS[t].week) * weeks
	if Stash.used(Stash.STASH) > int(TIERS[t].stacks):
		out.error = "You keep %d things here; %s holds only %d." % [Stash.used(Stash.STASH), TIERS[t].a, TIERS[t].stacks]
		return out
	if has_lease():
		if is_sealed():
			out.arrears = arrears()
		elif t == tier():
			# Extending: weeks are added after the days already paid.
			if days_left() + weeks * WEEK_DAYS > MAX_WEEKS * WEEK_DAYS + 1:
				out.error = "The keeper won't take rent more than %d weeks ahead." % MAX_WEEKS
				return out
		else:
			out.credit = int(floor(daily_rate() * days_left()))
	out.cost = maxi(price - out.credit, 0) + out.arrears
	return out


## Pays and (re)starts or extends the lease. Returns "" or a reason.
static func rent(t: int, weeks: int = 1) -> String:
	var q := quote(t, weeks)
	if q.error != "":
		return q.error
	if PlayerData.gold < int(q.cost):
		return "That's %d gold, and you have %d." % [q.cost, PlayerData.gold]
	PlayerData.spend_gold(int(q.cost))
	weeks = clampi(weeks, 1, MAX_WEEKS)
	var d := _data()
	var today := WorldTime.day()
	if has_lease() and t == tier() and not is_sealed():
		d.paid_through = paid_through() + weeks * WEEK_DAYS
	else:
		d.paid_through = today - 1 + weeks * WEEK_DAYS
	d.tier = t
	_changed()
	return ""


## The keeper's welcome: the first week of a shelf costs nothing.
static func start_free_week() -> String:
	if free_week_used():
		return "Your free week has been used."
	if has_lease():
		return "You already rent space here."
	var d := _data()
	d.tier = 0
	d.paid_through = WorldTime.day() - 1 + WEEK_DAYS
	d.free_used = true
	_changed()
	return ""


## Pays the arrears and one more week of the same space.
static func settle() -> String:
	if not is_sealed():
		return ""
	return rent(tier(), 1)


## Gives the space back. Only when nothing (and no gold) is left in it.
static func end_lease() -> String:
	if not has_lease():
		return ""
	if is_sealed():
		return "Settle what you owe first (%d gold)." % arrears()
	if Stash.used(Stash.STASH) > 0 or Stash.gold(Stash.STASH) > 0:
		return "Empty your space first."
	var d := _data()
	d.tier = -1
	d.paid_through = 0
	_changed()
	return ""


## One line for menus: "Storage bay, paid through day 9 (3 days left)".
static func status_text() -> String:
	if not has_lease():
		return "You rent no space here."
	var info := tier_info()
	if is_sealed():
		return "%s, sealed: rent ran out on day %d. You owe %d gold." % [info.name, paid_through(), arrears()]
	var left := days_left()
	return "%s, paid through day %d (%s)." % [info.name, paid_through(),
		"last day" if left == 1 else "%d days left" % left]


## Should the player hear about rent today? Returns a line once per day,
## when the lease runs out tomorrow or has run out.
static func reminder() -> String:
	if not has_lease():
		return ""
	var d := _data()
	if int(d.get("reminded_day", 0)) == WorldTime.day():
		return ""
	var text := ""
	if is_sealed():
		text = "Your space at the Stash House is sealed. Settle the rent (%d gold) to open it." % (arrears() + int(tier_info().week))
	elif days_left() == 1:
		text = "Your Stash House rent runs out tonight."
	if text != "":
		d.reminded_day = WorldTime.day()
	return text


## Saves from before rent existed: whoever already kept things in the stash
## gets the smallest space that fits them, paid for one week.
static func migrate() -> void:
	var d := _data()
	if d.has("tier"):
		return
	d.tier = -1
	d.paid_through = 0
	d.free_used = false
	var used := Stash.used(Stash.STASH)
	if used == 0 and Stash.gold(Stash.STASH) == 0:
		return
	var t := TIERS.size() - 1
	for i in TIERS.size():
		if int(TIERS[i].stacks) >= used:
			t = i
			break
	d.tier = t
	d.paid_through = WorldTime.day() - 1 + WEEK_DAYS
	d.free_used = true


static func _data() -> Dictionary:
	if not SaveGame.extra.get("storehouse") is Dictionary:
		SaveGame.extra["storehouse"] = {}
	return SaveGame.extra["storehouse"]


static func _changed() -> void:
	PlayerData.notifier.changed.emit("gold")
	PlayerData.notifier.changed.emit("items")

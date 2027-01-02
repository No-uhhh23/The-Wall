class_name WorldTime
extends RefCounted
## The game clock: what day and hour it is in the world.
##
## Static, like SaveGame, so any script can ask without a node:
##   WorldTime.day()            -> 3          (day 1 is the day you arrive)
##   WorldTime.hour()           -> 18.5       (0..24)
##   WorldTime.clock_text()     -> "18:30"
##   WorldTime.part_of_day()    -> "Evening"
##   WorldTime.is_night()       -> true from dusk to dawn
##   WorldTime.night_amount()   -> 0.0 at noon .. 1.0 deep night (smooth)
##   WorldTime.sun_direction()  -> unit vector toward the sun (world space)
##   WorldTime.market_day()     -> changes every dawn and every night slept
##
## The GameClock autoload (scripts/time/game_clock.gd) makes time pass,
## handles sleeping and saves the clock in SaveGame.extra["clock"].
## DayNight (scripts/time/day_night.gd) turns the hour into sky and light.

## Game seconds per real second. Days are slow, nights quicker:
## 05:30-20:30 at 30x (30 real minutes), the rest at 60x (9.5 real minutes),
## so a full day is about 40 real minutes.
const DAY_SPEED := 30.0
const NIGHT_SPEED := 60.0
const FAST_FROM := 20.5
const FAST_UNTIL := 5.5

const SUNRISE := 6.0
const SUNSET := 19.0
## Night for gameplay (mobs, lamps, the HUD's moon): dusk to dawn.
const NIGHT_FROM := 20.0
const NIGHT_UNTIL := 5.5
## Sleeping in a bed wakes you at this hour.
const WAKE_HOUR := 7.0
## A new journey starts in the afternoon so the intro tour ends at dusk.
const NEW_GAME_HOUR := 15.5
## Shops restock at this hour each day.
const MARKET_HOUR := 5.0

## Sun and moon rise in the east (+X), set in the west, and between the two stand over the open side of the sky: out over
## the cliff (+Z) in town, out over the land (-Z) beyond. Never behind the Wall, which would have to throw its shadow over
## everything (Noah, Jan 2: shadows came from the Wall's side, as if the sun shone through it).
const NOON_ELEVATION := 48.0
const MOON_ELEVATION := 40.0
const SUN_ASIDE := 0.60      # how far to the open side of due east and west they come up and go down
const MOON_ASIDE := 0.40
## +1 in town, -1 beyond the Wall (DayNight sets it).
static var open_side := 1.0

const DAY_MINUTES := 1440.0

## Game minutes since 00:00 on day 1.
static var minutes: float = 9.0 * 60.0
## Minutes the sky is ahead of this clock: a guest in somebody's world sees their hour (Together). Only hour() knows
## of it. The day, the rent and everything saved go by `minutes`, which are the player's own.
static var shift := 0.0
## Stops time passing (cutscenes, tests).
static var frozen := false
## Extra speed factor (tests, debug keys). 1 = normal.
static var speed_scale := 1.0
## Where the shadow of something one metre high ends, level with its foot, while
## sun or moon throw any (DayNight). CharacterLook asks who may rest.
static var shade := Vector3.ZERO


static func day() -> int:
	return int(floor(minutes / DAY_MINUTES)) + 1


static func hour() -> float:
	return fposmod(minutes + shift, DAY_MINUTES) / 60.0


static func clock_text(h: float = -1.0) -> String:
	if h < 0.0:
		h = hour()
	var m := int(floor(h * 60.0)) % 1440
	return "%02d:%02d" % [m / 60, m % 60]


static func part_of_day(h: float = -1.0) -> String:
	if h < 0.0:
		h = hour()
	if h < 4.5 or h >= 21.0:
		return "Night"
	if h < 6.5:
		return "Dawn"
	if h < 11.0:
		return "Morning"
	if h < 14.0:
		return "Midday"
	if h < 17.5:
		return "Afternoon"
	if h < 19.5:
		return "Evening"
	return "Dusk"


static func is_night(h: float = -1.0) -> bool:
	if h < 0.0:
		h = hour()
	return h >= NIGHT_FROM or h < NIGHT_UNTIL


## 0 in full daylight, 1 in deep night, smooth through dusk and dawn.
static func night_amount(h: float = -1.0) -> float:
	var e := sun_direction(h).y
	return 1.0 - smoothstep(-0.16, 0.12, e)


## Game seconds that pass per real second at hour h.
static func speed_at(h: float) -> float:
	var fast := h >= FAST_FROM or h < FAST_UNTIL
	return (NIGHT_SPEED if fast else DAY_SPEED) * speed_scale


## Moves the clock on by `real_seconds` of play.
static func advance(real_seconds: float) -> void:
	if frozen or real_seconds <= 0.0:
		return
	minutes += real_seconds * speed_at(hour()) / 60.0


## Jumps forward to the next time it is `h` o'clock (never backwards).
static func advance_to_hour(h: float) -> void:
	var now := hour()
	var delta := fposmod(h - now, 24.0)
	minutes += delta * 60.0


## Sets the time on the current day (may go backwards; tools and tests).
static func set_time(d: int, h: float) -> void:
	minutes = (maxi(d, 1) - 1) * DAY_MINUTES + clampf(h, 0.0, 23.999) * 60.0


## A night in bed: wake at WAKE_HOUR the next morning (or this morning,
## if you lie down after midnight).
static func sleep_until_morning() -> void:
	advance_to_hour(WAKE_HOUR)


## Changes once a day at MARKET_HOUR and every time the player sleeps, so
## shops restock "overnight" either way.
static func market_day() -> int:
	return int(floor((minutes - MARKET_HOUR * 60.0) / DAY_MINUTES)) + 1 + SaveGame.nights_slept


# --- Sun and moon -------------------------------------------------------------

## Where the sun is on its circle: 0 at sunrise, PI at sunset, below the
## horizon from PI to TAU.
static func sun_angle(h: float = -1.0) -> float:
	if h < 0.0:
		h = hour()
	var day_len := SUNSET - SUNRISE
	var t := fposmod(h - SUNRISE, 24.0)
	if t <= day_len:
		return PI * t / day_len
	return PI + PI * (t - day_len) / (24.0 - day_len)


static func _arc(angle: float, elevation_deg: float, aside: float) -> Vector3:
	var up := sin(deg_to_rad(elevation_deg)) * sin(angle)
	var flat := Vector2(cos(angle), (aside + 0.35 * sin(angle)) * open_side).normalized() * sqrt(1.0 - up * up)
	return Vector3(flat.x, up, flat.y)


## Unit vector pointing at the sun.
static func sun_direction(h: float = -1.0) -> Vector3:
	return _arc(sun_angle(h), NOON_ELEVATION, SUN_ASIDE)


## Unit vector pointing at the moon: rides the night half of the sky.
static func moon_direction(h: float = -1.0) -> Vector3:
	return _arc(sun_angle(h) - PI, MOON_ELEVATION, MOON_ASIDE)


# --- Save ---------------------------------------------------------------------

static func to_dict() -> Dictionary:
	return {"minutes": minutes}


static func from_dict(d: Dictionary) -> void:
	minutes = float(d.get("minutes", minutes))

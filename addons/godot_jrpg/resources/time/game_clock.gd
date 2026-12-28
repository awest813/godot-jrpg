## The time of the day in the game. [code]GameManager.clock[/code] is the one of the game being played, and
## [member Map3D.time_speed] makes it move. A game that doesn't use it stays at the same hour.
##
## A dialogue can ask too: [code]if GameManager.clock.is_night()[/code]
class_name GameClock extends RefCounted

## The time walked into another hour.
signal hour_changed
## The time went somewhere else at once, like after a night at an inn, or in a loaded game.
signal jumped

const NIGHT := 20
const DAWN := 6
## When the lamps go on and off. Each takes an hour.
const LAMPS_ON := 17.5
const LAMPS_OFF := 6.0

## From 0 to 24. Half past one is 1.5.
var time: float = 9.0
## The first day is 1.
var day: int = 1

func set_time(new_time: float, new_day: int = 1) -> void:
	time = fposmod(new_time, 24.0)
	day = new_day
	jumped.emit()

func advance(minutes: float) -> void:
	var before := get_hour()
	time += minutes / 60.0
	while time >= 24.0:
		time -= 24.0
		day += 1
	if get_hour() != before:
		hour_changed.emit()

## Jumps to the next time that it is this hour, which can be tomorrow.
func go_to(hour: float) -> void:
	set_time(hour, day if hour > time else day + 1)

func get_hour() -> int:
	return int(time)

func is_night() -> bool:
	return is_between(NIGHT, DAWN)

## From the start of an hour to the start of the other one. From 20 to 6 goes through the night, and the same
## hour twice is the whole day.
func is_between(from: int, to: int) -> bool:
	if from < to:
		return time >= from and time < to
	return time >= from or time < to

## How much the lamps shine: 0 by day and 1 at night.
func get_lamp_light() -> float:
	return clampf(time - LAMPS_ON, 0.0, 1.0) if time > 12.0 else clampf(LAMPS_OFF + 1.0 - time, 0.0, 1.0)

func get_name() -> String:
	if time < 5.0 or time >= NIGHT:
		return "Night"
	if time < 11.0:
		return "Morning"
	return "Afternoon" if time < 17.0 else "Evening"

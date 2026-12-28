## True during some hours of the day. From 20 to 6 goes through the night.
class_name ConditionTime extends Condition

const EDITOR_TEXT := "it is from {from_hour}:00 to {to_hour}:00"

@export_range(0, 23) var from_hour: int = 6
## Until this hour starts.
@export_range(0, 23) var to_hour: int = 20

func is_met() -> bool:
	return GameManager.clock.is_between(from_hour, to_hour)

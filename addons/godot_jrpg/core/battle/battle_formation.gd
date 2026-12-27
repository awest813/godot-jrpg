## Where the battlers of a side stand. The battle and the preview of the editor share it.
@tool
class_name BattleFormation extends RefCounted

## Seen from the middle of the side, which looks to -Z. [param curve] is how far back the outer ones stand.
static func get_slot(index: int, count: int, spacing: float, curve: float) -> Vector3:
	var x := index - (count - 1) / 2.0
	return Vector3(x * spacing, 0.0, x * x * curve)

## The enemies line up the other way around, so both sides start at the same side of the screen.
static func get_enemy_slot(index: int, count: int, spacing: float, curve: float) -> Vector3:
	return get_slot(count - 1 - index, count, spacing, curve)

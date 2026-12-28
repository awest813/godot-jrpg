## The battles that can start while the player walks. A [Map3D] or an [EncounterZone3D] uses it.
class_name EncounterTable extends Resource

## The walk between two battles goes from this part of the average to the rest above it.
const SHORTEST := 0.5

@export var entries: Array[EncounterEntry] = []
## How far the player walks from one battle to the next, in metres. Running does 4.6 in a second.
@export_range(5.0, 300.0) var average_distance: float = 60.0
## There are no battles while this is false. Empty is always true.
@export var condition: Condition
## Shorter than for a battle that the player sees coming, in seconds.
@export var fade_time: float = 0.7
@export var fade_pattern: Texture2D

## The battles that can happen now.
func get_possible() -> Array[EncounterEntry]:
	if condition and not condition.is_met():
		return []
	return entries.filter(func(entry: EncounterEntry):
		return entry and entry.battle and entry.weight > 0.0 and (entry.condition == null or entry.condition.is_met()))

## Null if none can happen.
func pick(rng: RandomNumberGenerator) -> BattleSettings:
	var possible := get_possible()
	if possible.is_empty():
		return null
	var weights: PackedFloat32Array = []
	for entry in possible:
		weights.append(entry.weight)
	return possible[rng.rand_weighted(weights)].battle

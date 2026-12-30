## Something that can bite in a [FishingSpot3D].
class_name FishCatch extends Resource

const EDITOR_TEXT := "{item}, weight {weight}[, if {condition}]"

## A [Fish], or anything else that is in the water, like an old boot.
@export var item: Item
## Compared with the other ones that can bite.
@export_range(0.0, 100.0, 0.1) var weight: float = 1.0
## Only then, like some hours of the day.
@export var condition: Condition

func can_bite() -> bool:
	return item != null and weight > 0.0 and (condition == null or condition.is_met())

## Null if nothing can bite now.
static func draw(catches: Array[FishCatch], rng: RandomNumberGenerator) -> FishCatch:
	var found := catches.filter(func(entry: FishCatch): return entry and entry.can_bite())
	var total: float = found.reduce(func(sum: float, entry: FishCatch): return sum + entry.weight, 0.0)
	var roll := rng.randf() * total
	for entry: FishCatch in found:
		roll -= entry.weight
		if roll <= 0.0:
			return entry
	return found.back() if found else null

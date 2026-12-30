## When to take the pan off the fire. The heat goes up faster and faster, and there is a right moment.
class_name CookTiming extends RefCounted

enum Result {
	POOR, ## Raw or burnt.
	GOOD,
	PERFECT,
}

const START_SPEED := 0.22
const ACCELERATION := 0.16
const PERFECT_WIDTH := 0.06
## On each side of the perfect moment.
const GOOD_WIDTH := 0.11

## From 0 to 1.
var heat: float = 0.0
var speed: float = START_SPEED
## Where the perfect moment starts.
var target: float

func _init(rng: RandomNumberGenerator = RandomNumberGenerator.new()) -> void:
	target = rng.randf_range(0.6, 0.78)

## Returns false when it burns.
func advance(delta: float) -> bool:
	speed += ACCELERATION * delta
	heat = minf(heat + speed * delta, 1.0)
	return heat < 1.0

func get_result() -> Result:
	if heat >= target and heat <= target + PERFECT_WIDTH:
		return Result.PERFECT
	return Result.GOOD if heat >= target - GOOD_WIDTH and heat <= target + PERFECT_WIDTH + GOOD_WIDTH else Result.POOR

## How many more battles the meal helps in, or fewer.
static func get_extra(result: Result) -> int:
	return [-2, 0, 2][result]

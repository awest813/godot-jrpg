## A fish on the line. While it is calm the player pulls it in, and when it runs they let go, or the line breaks.
##
## It has no screen: [MenuFishing] shows it, and a test can play it.
class_name FishingFight extends RefCounted

enum State {FIGHTING, CAUGHT, BROKEN, ESCAPED}

const START_DISTANCE := 10.0
const MAX_DISTANCE := 20.0
const REEL_SPEED := 3.6
## In each second: pulling a calm fish, one that runs, and letting go.
const CALM_TENSION := 0.16
const RUN_TENSION := 0.75
const REST_TENSION := -0.65

var strength: float
var power: float
var rng: RandomNumberGenerator
var state: State = State.FIGHTING
## In metres. At 0 it is caught.
var distance: float = START_DISTANCE
## From 0 to 1, where the line breaks.
var tension: float = 0.2
var is_running: bool = false
## Until it changes its mind, in seconds.
var time_left: float

func _init(_strength: int, _power: int, _rng: RandomNumberGenerator = RandomNumberGenerator.new()) -> void:
	strength = _strength
	power = _power
	rng = _rng
	time_left = rng.randf_range(0.8, 1.6)

## How strong it is for this rod.
func get_force() -> float:
	return clampf(pow(strength / power, 0.6), 0.5, 2.5)

func update(delta: float, is_pulling: bool) -> State:
	if state != State.FIGHTING:
		return state
	time_left -= delta
	if time_left <= 0.0:
		is_running = not is_running
		time_left = rng.randf_range(0.7, 1.2 + strength * 0.08) if is_running else rng.randf_range(1.2, 2.6)
	var force := get_force()
	if is_pulling:
		tension += (RUN_TENSION if is_running else CALM_TENSION) * force * delta
		distance -= REEL_SPEED * (0.25 if is_running else 1.0) / sqrt(force) * delta
	else:
		tension += REST_TENSION * delta
		# A calm one also swims away, slowly.
		distance += (1.6 if is_running else 0.35) * force * delta
	tension = maxf(tension, 0.0)
	if tension >= 1.0:
		state = State.BROKEN
	elif distance <= 0.0:
		state = State.CAUGHT
	elif distance >= MAX_DISTANCE:
		state = State.ESCAPED
	return state

## A thing on the anvil, as in Dragon Quest XI. Each of its parts has to be hit until its bar is in the green, and not
## past it. A blow costs focus, and is weaker when the metal is cold.
##
## It has no screen: [MenuForge] shows it, and a test can play it. The chances only use [member rng].
class_name ForgeWork extends RefCounted

enum Blow {TAP, STRIKE, HEAVY, WIDE, HEAT}
enum Grade {
	OUT, ## Too little or too much.
	NEAR,
	GOOD, ## In the green.
	PERFECT, ## In its middle.
}

## [code]needs[/code] is how many things the party has to make before they know it.
const BLOWS: Dictionary[Blow, Dictionary] = {
	Blow.TAP: {name = "Tap", cost = 3, power = 0.5, needs = 0, about = "Half of a blow."},
	Blow.STRIKE: {name = "Strike", cost = 5, power = 1.0, needs = 0, about = "A good, honest blow."},
	Blow.HEAVY: {name = "Heavy blow", cost = 11, power = 2.2, needs = 2, about = "More than two blows at once."},
	Blow.WIDE: {name = "Wide blow", cost = 9, power = 1.0, needs = 4, about = "Also hits the part beside it."},
	Blow.HEAT: {name = "Bellows", cost = 6, power = 0.0, needs = 0, about = "The metal gets hot again, and the blows stronger."},
}
## The columns and rows of the parts, by [method ItemEquippable.get_slot_name].
const SHAPES: Dictionary[String, Vector2i] = {
	"weapon": Vector2i(2, 2), "shield": Vector2i(2, 2), "armor": Vector2i(2, 3), "head": Vector2i(3, 1), "accessory": Vector2i(2, 1),
}
const DAMAGE := Vector2(9.0, 13.0)
const COOLING := 0.05
const MORE_HEAT := 0.5
const PERFECT_CHANCE := 0.07
## How far from the goal, for each [enum Grade].
const PERFECT_REACH := 1.5
const GOOD_REACH := 5.0
const NEAR_REACH := 10.0
const FOCUS_BY_PART := 15
const FOCUS_BY_WORK := 2
const MAX_LEARNED := 15
## What the middle of the grades has to be for "+1", "+2" and "+3".
const PLUS_NEEDS: Array[float] = [1.0, 1.9, 2.5]

## The end of the bars.
const LENGTH := 80.0

var shape: Vector2i
var goals: Array[float] = []
var bars: Array[float] = []
var focus: int
var max_focus: int
## From 0 to 1.
var heat: float = 1.0
var works: int
var rng: RandomNumberGenerator

## [param _works] is how many things the party already made. See [member Party.works].
func _init(slot_name: String, _works: int = 0, _rng: RandomNumberGenerator = RandomNumberGenerator.new()) -> void:
	shape = SHAPES.get(slot_name, Vector2i(2, 2))
	works = _works
	rng = _rng
	for i in shape.x * shape.y:
		goals.append(rng.randf_range(34.0, 62.0))
		bars.append(0.0)
	max_focus = FOCUS_BY_PART * goals.size() + FOCUS_BY_WORK * mini(works, MAX_LEARNED)
	focus = max_focus

# --- Questions ---
func is_known(blow: Blow) -> bool:
	return works >= BLOWS[blow].needs

func can_do(blow: Blow) -> bool:
	return is_known(blow) and focus >= BLOWS[blow].cost and not (blow == Blow.HEAT and heat >= 1.0)

## Nothing else can be done.
func is_over() -> bool:
	return focus < BLOWS[Blow.TAP].cost

## The least and the most that a blow does now.
func get_range(blow: Blow) -> Vector2:
	return DAMAGE * float(BLOWS[blow].power) * lerpf(0.55, 1.25, heat)

## The parts that a blow on this one hits.
func get_reached(blow: Blow, part: int) -> Array[int]:
	if blow == Blow.HEAT:
		return []
	var reached: Array[int] = [part]
	if blow == Blow.WIDE:
		reached.append(part + 1 if part % shape.x < shape.x - 1 else part - 1)
	return reached

func get_grade(part: int) -> Grade:
	var distance := absf(bars[part] - goals[part])
	if distance <= PERFECT_REACH:
		return Grade.PERFECT
	if distance <= GOOD_REACH:
		return Grade.GOOD
	return Grade.NEAR if distance <= NEAR_REACH else Grade.OUT

## From 0 to 3: "+2" is a 2.
func get_plus() -> int:
	var total := 0.0
	for i in goals.size():
		total += get_grade(i)
	var plus: int = 0
	for need in PLUS_NEEDS:
		if total / goals.size() >= need:
			plus += 1
	return plus

# --- Work ---
## Returns the parts that were hit just right, or null if it can't be done.
func hit(blow: Blow, part: int) -> Variant:
	if not can_do(blow):
		return null
	focus -= BLOWS[blow].cost
	var perfect: Array[int] = []
	if blow == Blow.HEAT:
		heat = minf(heat + MORE_HEAT, 1.0)
		return perfect
	var strength := get_range(blow)
	for reached in get_reached(blow, part):
		var damage := rng.randf_range(strength.x, strength.y)
		# It stops where it has to, if the blow could get there.
		var left := goals[reached] - bars[reached]
		if left > 0.0 and left <= strength.y * 1.5 and rng.randf() < PERFECT_CHANCE:
			damage = left
			perfect.append(reached)
		bars[reached] = minf(bars[reached] + damage, LENGTH)
	heat = maxf(heat - COOLING, 0.0)
	return perfect

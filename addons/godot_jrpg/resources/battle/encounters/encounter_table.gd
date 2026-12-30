## The battles that can start while the player walks. A [Map3D] or an [EncounterZone3D] uses it.
class_name EncounterTable extends Resource

## The walk between two battles goes from this part of the average to the rest above it.
const SHORTEST := 0.5

@export var entries: Array[EncounterEntry] = []
## The level that the party will probably have there. Only the editor uses it, to tell how hard these battles are.
@export_range(1, 99) var expected_level: int = 1
## The enemies walk around the player on the map, who can avoid them or strike first. Otherwise nobody sees them, and
## the battles start alone. See [RoamingEnemies].
@export var is_visible: bool = false
## How many groups there are around the player at the same time.
@export_range(1, 12) var visible_count: int = 5
## How far the player walks from one battle to the next, in metres. Running does 4.6 in a second.
@export_range(5.0, 300.0) var average_distance: float = 60.0
## There are no battles while this is false. Empty is always true.
@export var condition: Condition
## How often the enemies don't see the party, which acts first.
@export_range(0.0, 1.0, 0.01) var party_first_chance: float = 0.1
## How often the party is surprised.
@export_range(0.0, 1.0, 0.01) var enemies_first_chance: float = 0.06

## The battles that can happen now.
func get_possible() -> Array[EncounterEntry]:
	if condition and not condition.is_met():
		return []
	return entries.filter(func(entry: EncounterEntry):
		return entry and entry.battle and entry.weight > 0.0 and (entry.condition == null or entry.condition.is_met()))

func pick_opening(rng: RandomNumberGenerator) -> BattleEngine.Opening:
	var chance := rng.randf()
	if chance < party_first_chance:
		return BattleEngine.Opening.PARTY_FIRST
	return BattleEngine.Opening.ENEMIES_FIRST if chance < party_first_chance + enemies_first_chance else BattleEngine.Opening.NORMAL

## Null if none can happen.
func pick(rng: RandomNumberGenerator) -> BattleSettings:
	var possible := get_possible()
	if possible.is_empty():
		return null
	var weights: PackedFloat32Array = []
	for entry in possible:
		weights.append(entry.weight)
	return possible[rng.rand_weighted(weights)].battle

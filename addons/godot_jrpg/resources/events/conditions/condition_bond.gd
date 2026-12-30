## How near the hero is to someone. See [BondLog].
class_name ConditionBond extends Condition

const EDITOR_TEXT := "bond with {bond}: level {level} or more"
const EDITOR_REQUIRED: PackedStringArray = ["bond"]

@export var bond: Bond
## How many of its levels they reached. 0 only asks if they met.
@export_range(0, 20) var level: int = 1
## They have to be together.
@export var needs_romance: bool = false

func is_met() -> bool:
	var bonds: BondLog = GameManager.bonds
	return bonds.is_known(bond) and bonds.get_level(bond) >= level and (not needs_romance or bonds.is_sweetheart(bond))

func get_progress() -> Vector2i:
	return Vector2i(mini(GameManager.bonds.get_level(bond), level), level)

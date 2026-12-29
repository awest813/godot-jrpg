## This trait gives extra attacks to battler.
class_name TraitAdditionalAttack extends TraitValue

const EDITOR_TEXT := "{extra_attacks_number} more blows in an attack"

## How many times more a normal attack hits.
@export_range(0, 9) var extra_attacks_number: int = 0

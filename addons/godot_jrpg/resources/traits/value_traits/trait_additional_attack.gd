## This trait gives extra attacks to battler.
class_name TraitAdditionalAttack extends TraitValue

## How many times more a normal attack hits.
@export_range(0, 9) var extra_attacks_number: int = 0

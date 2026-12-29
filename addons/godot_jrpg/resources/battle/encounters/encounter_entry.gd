## One of the battles of an [EncounterTable].
class_name EncounterEntry extends Resource

const EDITOR_TEXT := "{battle}, weight {weight}[, if {condition}]"

@export var battle: BattleSettings
## How often it comes out, compared to the others: 20 is twice as often as 10.
@export var weight: float = 10.0
## Empty is always.
@export var condition: Condition

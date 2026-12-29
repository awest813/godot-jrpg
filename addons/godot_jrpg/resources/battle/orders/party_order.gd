## What a member of the party was told to do in the battles, like "heal first". They choose their own actions while
## they have one. See [member Player.order].
class_name PartyOrder extends Resource

const EDITOR_REQUIRED: PackedStringArray = ["brain"]

## Short, because it is next to the name during the battles.
@export var display_name: String
@export var description: String
## How they think. [BrainPlanner] is made for this, but any other one works.
@export var brain: Brain

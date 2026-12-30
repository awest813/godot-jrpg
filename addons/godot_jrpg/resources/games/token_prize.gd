## Something that a [PrizeCounter] gives for tokens.
class_name TokenPrize extends Resource

const EDITOR_TEXT := "{stuff}: {tokens} tokens"
const EDITOR_REQUIRED: PackedStringArray = ["stuff"]

@export var stuff: Stuff
@export_range(1, 1000000) var tokens: int = 10
## It isn't offered while somebody of the party has one, in the bag or on them.
@export var only_one: bool = false

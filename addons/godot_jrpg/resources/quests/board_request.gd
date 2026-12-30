## One paper on a [QuestBoard].
class_name BoardRequest extends Resource

const EDITOR_TEXT := "{quest}[, again after {days_until_back} day(s)][, if {condition}]"

@export var quest: Quest
## It isn't on the board until this is true. Empty is always.
@export var condition: Condition
## Someone who always needs the same: it can be done again this many days after it was done. 0 is only once.
@export_range(0, 30) var days_until_back: int = 0

## What a character learns by using a [PlayerClass] for long enough.
class_name ClassLevel extends Resource

const EDITOR_TEXT := "{points} points: {skills}"

## The class points that it takes, counted from the level before.
@export_range(1, 9999) var points: int = 10
@export var skills: Array[Skill] = []

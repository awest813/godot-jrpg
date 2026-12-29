class_name Loot extends Resource

const EDITOR_TEXT := "{item}, chance {chance}"

@export var item: Stuff
@export_range(0.0, 1.0, 0.01) var chance: float = 0.5

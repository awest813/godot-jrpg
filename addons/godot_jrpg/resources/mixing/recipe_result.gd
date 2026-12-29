class_name RecipeResult extends Resource

const EDITOR_TEXT := "{stuff} x{amount}[, from quality {quality}]"

@export var stuff: Stuff
@export_range(1, 99) var amount: int = 1
## The qualities of the ingredients have to add up to this. Use 0 for the first result.
@export var quality: int = 0

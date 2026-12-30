## Something that the party eats together, right after cooking it. It helps everybody for some battles, until the next
## meal. See [Recipe] and [method Party.eat].
##
## Its effects are for everybody too, when they eat it. Someone whose [Bond] has it as a gift that they like enjoys it.
class_name Dish extends Item

@export_group("Meal")
## Everybody has them while it lasts.
@export var meal_traits: TraitList
## How many battles.
@export_range(1, 50) var lasts: int = 5
## What it does, in words: "Attack goes up."
@export_multiline var meal_description: String

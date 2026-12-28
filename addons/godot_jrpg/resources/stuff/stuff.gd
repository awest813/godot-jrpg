## Abstract class for items and equipments.
@abstract class_name Stuff extends Resource

## The name of the item/equipment.
@export var display_name: String
## The description of the item/equipment.
@export_multiline var description: String
## The icon of the item/equipment.
@export var icon: CompressedTexture2D
## Is this item/equipment a key stuff?
@export var is_key: bool = false
## The price of the item/equipment.
@export var price: int
@export_group("Mixing")
## What it counts as in a [Recipe]. Empty is only for the recipes that ask for exactly this.
@export var ingredient_kinds: Array[IngredientKind] = []
## How much it makes the result better.
@export_range(0, 20) var quality: int = 1

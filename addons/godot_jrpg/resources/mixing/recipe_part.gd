## What a [Recipe] needs: one thing, or anything of a kind.
class_name RecipePart extends Resource

const EDITOR_TEXT := "{amount} x[ {stuff}][ {kind}]"

## This thing and nothing else. Empty is anything of the kind below.
@export var stuff: Stuff
@export var kind: IngredientKind
@export_range(1, 9) var amount: int = 1

func fits(other: Stuff) -> bool:
	if stuff:
		return other == stuff
	return other != null and kind != null and not other.is_key and other.ingredient_kinds.has(kind)

func get_title() -> String:
	return stuff.display_name if stuff else kind.name if kind else ""

## How to make something out of other things. The better the ingredients, the better the result.
##
## The player chooses one ingredient for each place. [CommandOpenMixing] opens the menu, and
## [CommandLearnRecipe] teaches a recipe.
class_name Recipe extends Resource

## How it is made, which decides where. See [CommandOpenMixing].
enum Work {
	MIXING, ## In a cauldron.
	FORGING, ## With a hammer. What is worn can turn out better than usual: see [ForgeWork].
	COOKING, ## Over a fire. A [Dish] is eaten at once, by everybody.
}

@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D
@export var work: Work = Work.MIXING
@export var parts: Array[RecipePart] = []
## The one with the highest quality that was reached is made.
@export var results: Array[RecipeResult] = []

## One part for each ingredient.
func get_places() -> Array[RecipePart]:
	var places: Array[RecipePart] = []
	for part in parts:
		for i in part.amount:
			places.append(part)
	return places

## What the party has for a place, from the worst to the best. What the other places use is not there.
func get_candidates(place: int, chosen: Array[Stuff], inventory: Inventory) -> Array[Stuff]:
	var part := get_places()[place]
	var found: Array[Stuff] = []
	for stuff: Stuff in inventory.items.keys() + inventory.equippables.keys():
		if part.fits(stuff):
			var used := chosen.count(stuff) - (1 if chosen[place] == stuff else 0)
			if inventory.get_amount(stuff) > used:
				found.append(stuff)
	found.sort_custom(func(a: Stuff, b: Stuff): return a.quality < b.quality if a.quality != b.quality else a.price < b.price)
	return found

## Fills the places with the worst ingredients, or with the best ones. A place without any stays null.
func pick(inventory: Inventory, best: bool = false) -> Array[Stuff]:
	var places := get_places()
	var chosen: Array[Stuff] = []
	chosen.resize(places.size())
	# A thing that only one place can use goes first.
	var order: Array = range(places.size())
	order.sort_custom(func(a: int, b: int): return places[a].stuff != null and places[b].stuff == null or (places[a].stuff != null) == (places[b].stuff != null) and a < b)
	for place: int in order:
		var candidates := get_candidates(place, chosen, inventory)
		if candidates:
			chosen[place] = candidates[-1 if best else 0]
	return chosen

func get_quality(chosen: Array[Stuff]) -> int:
	var quality: int = 0
	for stuff in chosen:
		quality += stuff.quality if stuff else 0
	return quality

## From the first one to the best one.
func get_results() -> Array[RecipeResult]:
	var sorted := results.duplicate()
	sorted.sort_custom(func(a: RecipeResult, b: RecipeResult): return a.quality < b.quality)
	return sorted

## Null when the ingredients are too poor for all of them.
func get_result(chosen: Array[Stuff]) -> RecipeResult:
	var reached: RecipeResult = null
	for result in get_results():
		if result.quality <= get_quality(chosen):
			reached = result
	return reached

func has_ingredients(chosen: Array[Stuff], inventory: Inventory) -> bool:
	var places := get_places()
	if places.is_empty() or chosen.size() != places.size():
		return false
	for i in places.size():
		if not places[i].fits(chosen[i]) or inventory.get_amount(chosen[i]) < chosen.count(chosen[i]):
			return false
	return true

func can_make(chosen: Array[Stuff], inventory: Inventory) -> bool:
	if not has_ingredients(chosen, inventory):
		return false
	var result := get_result(chosen)
	if result and result.stuff is Dish:
		return true
	return result != null and inventory.get_amount(result.stuff) - chosen.count(result.stuff) + result.amount <= Shop.MAX_AMOUNT

## Returns what was made, or null, changing nothing, if it can't be. [param plus] is how well a smith did it. A [Dish]
## isn't added to the inventory, because [method Party.eat] is for that. See [method CommandOpenMixing.pack].
func make(chosen: Array[Stuff], inventory: Inventory, plus: int = 0) -> RecipeResult:
	if not can_make(chosen, inventory):
		return null
	for stuff in chosen:
		inventory.remove_item(stuff)
	var result := get_result(chosen)
	if result.stuff is ItemEquippable:
		inventory.add_item(result.stuff.get_improved(plus), result.amount)
	elif not result.stuff is Dish:
		inventory.add_item(result.stuff, result.amount)
	return result

## Recipes: which ingredients fit, what they make, and what the party remembers.
extends TestCase

const PATH := "user://tests/recipes.tres"

var plant := make_kind("Plant")
var water := make_kind("Water")
var weed := make_stuff("Weed", [plant], 1)
var leaf := make_stuff("Leaf", [plant], 4)
var drop := make_stuff("Drop", [water], 1)
var juice := make_stuff("Juice", [], 0)
var elixir := make_stuff("Elixir", [], 0)
var inventory: Inventory
var recipe: Recipe

func before_each() -> void:
	inventory = Inventory.new()
	recipe = Recipe.new()
	recipe.parts = [make_part(plant, null, 2), make_part(water)]
	recipe.results = [make_result(elixir, 1, 9), make_result(juice, 1, 0), make_result(juice, 2, 6)]

func after_each() -> void:
	GameManager.start_new_game()
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)

func make_kind(title: String) -> IngredientKind:
	var kind := IngredientKind.new()
	kind.name = title
	return kind

func make_stuff(title: String, kinds: Array[IngredientKind], quality: int) -> Item:
	var item := Item.new()
	item.display_name = title
	item.ingredient_kinds = kinds
	item.quality = quality
	return item

func make_part(kind: IngredientKind, stuff: Stuff = null, amount: int = 1) -> RecipePart:
	var part := RecipePart.new()
	part.kind = kind
	part.stuff = stuff
	part.amount = amount
	return part

func make_result(stuff: Stuff, amount: int, quality: int) -> RecipeResult:
	var result := RecipeResult.new()
	result.stuff = stuff
	result.amount = amount
	result.quality = quality
	return result

func test_the_worst_ingredients_go_first() -> void:
	inventory.add_item(weed, 1)
	inventory.add_item(leaf, 5)
	inventory.add_item(drop, 1)
	check_eq(recipe.pick(inventory), [weed, leaf, drop] as Array[Stuff], "it saves the good ones")
	check_eq(recipe.pick(inventory, true), [leaf, leaf, drop] as Array[Stuff], "unless the best ones are asked")

func test_quality_decides_the_result() -> void:
	inventory.add_item(weed, 9)
	inventory.add_item(leaf, 9)
	inventory.add_item(drop, 9)
	for expected: Array in [[[weed, weed, drop], juice, 1], [[weed, leaf, drop], juice, 2], [[leaf, leaf, drop], elixir, 1]]:
		var chosen: Array[Stuff] = []
		chosen.assign(expected[0])
		var made := recipe.make(chosen, inventory)
		check_eq([made.stuff, made.amount], [expected[1], expected[2]], "result")
	check_eq([inventory.get_amount(weed), inventory.get_amount(leaf), inventory.get_amount(drop)], [6, 6, 6], "what was used")
	check_eq([inventory.get_amount(juice), inventory.get_amount(elixir)], [3, 1], "what was made")

func test_nothing_changes_without_the_ingredients() -> void:
	inventory.add_item(leaf, 1)
	inventory.add_item(drop, 1)
	check(recipe.make(recipe.pick(inventory), inventory) == null, "a place is empty")
	check(recipe.make([leaf, leaf, drop], inventory) == null, "the same one twice")
	check(recipe.make([leaf, drop, drop], inventory) == null, "it doesn't fit")
	check_eq([inventory.get_amount(leaf), inventory.get_amount(drop)], [1, 1], "nothing was used")
	inventory.add_item(leaf, 1)
	inventory.add_item(elixir, Shop.MAX_AMOUNT)
	check(recipe.make([leaf, leaf, drop], inventory) == null, "there is no space for more")

func test_a_part_can_ask_for_one_thing() -> void:
	recipe.parts = [make_part(plant), make_part(null, leaf)]
	inventory.add_item(leaf, 1)
	inventory.add_item(weed, 1)
	check_eq(recipe.pick(inventory, true), [weed, leaf] as Array[Stuff], "the one that needs it gets it")
	leaf.is_key = true
	check(not recipe.parts[0].fits(leaf), "key things are not mixed by accident")
	leaf.is_key = false

func test_recipes_are_saved() -> void:
	var stew: Recipe = load("res://addons/godot_jrpg/demo/recipes/camp_stew.tres")
	var party := GameManager.party
	var start := party.recipes.size()
	check(party.learn_recipe(stew) and not party.learn_recipe(stew), "it is learned once")
	check_eq(GameManager.starting_party.recipes.size(), start, "the starting party doesn't change")
	var save := SaveState.new()
	save.store_party(party)
	save.write_save(PATH)
	save = SaveState.read(PATH)
	check(save.restore_party(GameManager.starting_party).recipes.has(stew), "it comes back")
	save.party_data.erase("recipes")
	save.version = 6
	save.migrate()
	check_eq(save.restore_party(GameManager.starting_party).recipes, GameManager.starting_party.recipes, "an old save has the first ones")

## Meals: the pan, what they give and for how long.
extends TestCase

const PATH := "user://tests/cooking.tres"

var soup: Dish = load("res://addons/godot_jrpg/demo/items/fisher_soup.tres")
var pie: Dish = load("res://addons/godot_jrpg/demo/items/moonlit_pie.tres")

func after_each() -> void:
	GameManager.start_new_game()
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)

func test_the_right_moment() -> void:
	var timing := CookTiming.new()
	check_eq(timing.get_result(), CookTiming.Result.POOR, "raw")
	timing.heat = timing.target - 0.05
	check_eq(timing.get_result(), CookTiming.Result.GOOD, "almost")
	timing.heat = timing.target + 0.01
	check_eq(timing.get_result(), CookTiming.Result.PERFECT, "now")
	var time := 0.0
	while timing.advance(0.05):
		time += 0.05
	check(time < 3.0, "it burns alone")
	check_eq(timing.get_result(), CookTiming.Result.POOR, "burnt")
	check(CookTiming.get_extra(CookTiming.Result.PERFECT) > 0 and CookTiming.get_extra(CookTiming.Result.POOR) < 0, "it lasts longer or shorter")

func test_a_meal_helps_everybody_for_some_battles() -> void:
	var party := GameManager.party
	var hp: Array = party.get_members().map(func(member: Player): return member.get_max_hp())
	party.eat(soup)
	GameManager.bonds.apply_to(party)
	check_eq(party.get_members().map(func(member: Player): return member.get_max_hp()), hp.map(func(value: int): return value + 15), "also who waits")
	for i in soup.lasts - 1:
		party.digest()
	check_eq(party.meal, soup, "the last battle")
	party.digest()
	GameManager.bonds.apply_to(party)
	check(party.meal == null and party.get_members().map(func(member: Player): return member.get_max_hp()) == hp, "it is over")
	party.eat(soup, 2)
	check_eq(party.meal_battles, soup.lasts + 2, "well cooked")
	party.eat(pie)
	check_eq([party.meal, party.meal_battles], [pie, pie.lasts], "only the last meal counts")

func test_the_meal_is_saved() -> void:
	var party := GameManager.party
	party.eat(soup, -1)
	party.meal_day = 3
	GameManager.bonds.apply_to(party)
	party.players[0].current_hp = party.players[0].get_max_hp()
	var save := SaveState.new()
	save.store_party(party)
	save.write_save(PATH)
	save = SaveState.read(PATH)
	var restored := save.restore_party(GameManager.starting_party, GameManager.bonds)
	check_eq([restored.meal, restored.meal_battles, restored.meal_day], [soup, soup.lasts - 1, 3], "the same meal")
	check_eq(restored.players[0].current_hp, party.players[0].current_hp, "with the HP that it gives")
	save.party_data.erase("meal")
	save.party_data.erase("works")
	save.version = 16
	save.migrate()
	check(save.restore_party(GameManager.starting_party).meal == null, "an old save has none")

func test_a_dish_is_not_a_thing() -> void:
	var inventory := Inventory.new()
	inventory.add_item(load("res://addons/godot_jrpg/demo/items/minnow.tres"))
	var recipe: Recipe = load("res://addons/godot_jrpg/demo/recipes/grilled_fish.tres")
	check(recipe.make(recipe.pick(inventory, true), inventory) != null, "cooked")
	check(inventory.items.is_empty(), "the fish is gone, and nobody carries a grilled one")

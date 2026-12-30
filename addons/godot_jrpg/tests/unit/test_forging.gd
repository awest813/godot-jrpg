## The anvil: how the work goes, and what a good smith makes of a thing.
extends TestCase

const PATH := "user://tests/forging.tres"

var sword: Weapon = load("res://addons/godot_jrpg/demo/items/road_sword.tres")

func after_each() -> void:
	GameManager.start_new_game()
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)

func make_work(works: int = 0, slot_name: String = "weapon") -> ForgeWork:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	return ForgeWork.new(slot_name, works, rng)

func test_a_better_thing() -> void:
	var better := sword.get_improved(2)
	check_eq(better.display_name, "Road Sword +2", "name")
	check_eq(better.stats_modifiers.attack.base_value, sword.stats_modifiers.attack.base_value + 2, "a small number grows by one each time")
	check_eq(sword.get_improved(2), better, "there is only one of each, so they stack")
	check_eq(better.get_improved(3), sword.get_improved(3), "from any of them")
	check_eq(sword.get_improved(0), sword, "nothing is the same one")
	check(better.price > sword.price and better.can_improve() and not sword.get_improved(3).can_improve(), "price and end")
	check_eq(sword.plus, 0, "the file doesn't change")
	check_eq((better as Weapon).weapon_type, sword.weapon_type, "it is still a sword")
	var charm: ItemEquippable = load("res://addons/godot_jrpg/demo/items/quiet_charm.tres")
	check(not charm.can_improve(), "without stats there is nothing to hit")

func test_better_things_are_saved_also_on_the_body() -> void:
	var party := GameManager.party
	var hero := party.players[0]
	party.inventory.add_item(sword.get_improved(3), 2)
	party.inventory.add_item(sword.get_improved(1))
	check(hero.wear(sword.get_improved(1), party.inventory), "it can be worn")
	party.works = 4
	var save := SaveState.new()
	save.store_party(party)
	save.write_save(PATH)
	var restored := SaveState.read(PATH).restore_party(GameManager.starting_party)
	check_eq(restored.inventory.get_amount(sword.get_improved(3)), 2, "in the bag")
	check(restored.players[0].equip.weapon.item == sword.get_improved(1), "in the hand")
	check_eq(restored.players[0].get_attack(), hero.get_attack(), "as strong as before")
	check_eq(restored.works, 4, "what the smith learned")

func test_blows() -> void:
	var work := make_work()
	check_eq(work.goals.size(), 4, "a sword has four parts")
	check_eq(make_work(0, "armor").goals.size(), 6, "an armor six")
	var reach := work.get_range(ForgeWork.Blow.STRIKE)
	var focus := work.focus
	work.hit(ForgeWork.Blow.STRIKE, 0)
	check(work.bars[0] >= reach.x and work.bars[0] <= reach.y * 1.5, "it lands where it was shown")
	check_eq(work.focus, focus - ForgeWork.BLOWS[ForgeWork.Blow.STRIKE].cost, "it costs focus")
	check(work.heat < 1.0 and work.get_range(ForgeWork.Blow.STRIKE).y < reach.y, "cold metal takes less")
	work.hit(ForgeWork.Blow.HEAT, 0)
	check_eq(work.heat, 1.0, "the bellows")
	check(not work.can_do(ForgeWork.Blow.HEAT), "it can't be hotter")
	check(work.hit(ForgeWork.Blow.HEAVY, 1) == null and work.bars[1] == 0.0, "nobody taught it yet")
	work = make_work(4)
	work.hit(ForgeWork.Blow.WIDE, 1)
	check(work.bars[0] > 0.0 and work.bars[1] > 0.0 and work.bars[2] == 0.0, "a wide one reaches the part beside it")
	check(work.max_focus > make_work().max_focus, "a smith learns")

func test_how_good_it_is() -> void:
	var work := make_work()
	check_eq(work.get_plus(), 0, "nothing was done")
	for i in 4:
		work.bars[i] = work.goals[i]
	check_eq([work.get_grade(0), work.get_plus()], [ForgeWork.Grade.PERFECT, 3], "just right")
	for i in 4:
		work.bars[i] = work.goals[i] + ForgeWork.GOOD_REACH - 0.1
	check_eq(work.get_plus(), 2, "all in the green")
	work.bars[0] = ForgeWork.LENGTH
	work.bars[1] = ForgeWork.LENGTH
	check_eq(work.get_plus(), 1, "one blow too many")

func test_a_recipe_gives_what_was_forged() -> void:
	var inventory := Inventory.new()
	var recipe: Recipe = load("res://addons/godot_jrpg/demo/recipes/ember_sword.tres")
	inventory.add_item(sword)
	inventory.add_item(load("res://addons/godot_jrpg/demo/items/ember_shard.tres"), 3)
	recipe.make(recipe.pick(inventory, true), inventory, 2)
	check_eq(inventory.equippables.keys().map(func(item: ItemEquippable): return item.display_name), ["Ember Sword +2"], "with its number")

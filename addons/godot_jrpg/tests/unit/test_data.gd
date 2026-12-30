## Checks the game data that comes with the addon.
extends TestCase

const DIRS: PackedStringArray = ["demo", "nodes", "resources"]

func find_files(dir: String, extension: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == extension:
			result.append(dir.path_join(file))
	for child in DirAccess.get_directories_at(dir):
		result.append_array(find_files(dir.path_join(child), extension))
	return result

func load_all(extension: String) -> Array:
	var result: Array = []
	for dir in DIRS:
		for path in find_files("res://addons/godot_jrpg".path_join(dir), extension):
			var resource := load(path)
			check(resource != null, "%s loads" % path)
			result.append(resource)
	return result

func test_every_resource_and_scene_loads() -> void:
	check(load_all("tres").size() > 50, "the resources were found")
	check(load_all("tscn").size() > 20, "the scenes were found")

func test_every_item_and_skill_can_be_used_in_battle() -> void:
	var engine := BattleEngine.new(BattleSettings.new(), PARTY.create_runtime_copy(), HeadlessPresenter.new())
	var count: int = 0
	for resource in load_all("tres"):
		if resource is Item or resource is Skill:
			# Something to mix does nothing by itself.
			if resource is Item and resource.effects == null and resource.ingredient_kinds:
				continue
			count += 1
			check(not resource.effects.entries.has(null), "%s has no empty effect" % resource.resource_path)
			for i in 20:
				resource.apply_effects(make_enemy(), make_player(), engine)
				resource.apply_effects(make_player(), make_player(), engine)
	check(count > 8, "the items and skills were found")

## A new player has to be able to win, and the end has to ask for more than attacking.
func test_the_battles_of_the_demo_are_fair() -> void:
	var test_battle: Script = load("res://addons/godot_jrpg/editor/battle_test/test_battle.gd")
	var party: Party = GameManager.starting_party
	for entry: Array in [["grass_1", 1], ["road_2", 1], ["road_3", 3], ["ruins_1", 4], ["ruins_2", 5]]:
		check(await get_wins(test_battle, party, entry[0], entry[1], BrainDumb.new(), 12) >= 11, "%s is for everybody" % entry[0])
	check_eq(await get_wins(test_battle, party, "boss", 5, BrainDumb.new(), 6), 0, "the boss asks for more than attacking")
	var brain := PartyOrderList.get_for_game().orders[0].brain
	check(await get_wins(test_battle, party, "boss", 7, brain, 10) >= 8, "and can be beaten")

func get_wins(test_battle: Script, party: Party, battle: String, level: int, brain: Brain, count: int) -> int:
	var copy := party.create_runtime_copy()
	test_battle.set_level(copy, level)
	return (await test_battle.simulate(load("res://addons/godot_jrpg/demo/battle/%s.tres" % battle), copy, count, brain)).wins

func test_the_report_of_a_battle() -> void:
	var test_battle: Script = load("res://addons/godot_jrpg/editor/battle_test/test_battle.gd")
	var settings: BattleSettings = load("res://addons/godot_jrpg/demo/battle/ruins_1.tres")
	var results: Array[Dictionary] = await test_battle.compare(settings, GameManager.starting_party, 5, 8)
	check_eq(results.map(func(result: Dictionary): return result.level), [3, 3, 5, 5, 7, 7], "the levels around, in two ways")
	check(results[0].hp < results[2].hp and results[2].hp < results[4].hp, "a higher level keeps more HP")
	check(test_battle.get_report(settings, results, 5).contains("Easy at level 5"), "in words")
	for entry: Array in [[4, 8, "Fair"], [0, 5, "Hard"], [0, 1, "Too hard"]]:
		results[2].wins = entry[0]
		results[3].wins = entry[1]
		check(test_battle.get_verdict(results, 5).begins_with(entry[2]), entry[2])

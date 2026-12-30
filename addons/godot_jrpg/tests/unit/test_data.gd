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
	var gifts: Array[Stuff] = []
	for resource in load_all("tres"):
		if resource is Bond:
			gifts.append_array(resource.loved + resource.liked + resource.disliked)
	for resource in load_all("tres"):
		if resource is Item or resource is Skill:
			# Something to mix, a key, a gift, a fishing rod and a meal do nothing in a battle.
			if resource is FishingRod or resource is Fish or resource is Dish:
				continue
			if resource is Item and resource.effects == null and (resource.ingredient_kinds or resource.is_key or gifts.has(resource)):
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
	for entry: Array in [["grass_1", 1], ["road_2", 1], ["road_3", 3], ["ruins_1", 4]]:
		check(await get_wins(test_battle, party, entry[0], entry[1], BrainDumb.new(), 12) >= 11, "%s is for everybody" % entry[0])
	check_eq(await get_wins(test_battle, party, "boss", 5, BrainDumb.new(), 6), 0, "the boss asks for more than attacking")
	var brain := PartyOrderList.get_for_game().orders[0].brain
	check(await get_wins(test_battle, party, "boss", 7, brain, 10) >= 8, "and can be beaten")
	check_eq(await get_wins(test_battle, party, "ruins_2", 5, brain, 12), 12, "the guards before it lose against who plays well")

## The strongest attack against everybody leaves something to do.
func test_a_team_attack_does_not_end_a_battle_alone() -> void:
	var timberfall: TeamSkill = load("res://addons/godot_jrpg/demo/skills/team/timberfall.tres")
	var test_battle: Script = load("res://addons/godot_jrpg/editor/battle_test/test_battle.gd")
	for entry: Array in [["ruins_1", 4], ["ruins_2", 5]]:
		var ended := 0
		for i in 10:
			var party: Party = GameManager.starting_party.create_runtime_copy()
			test_battle.set_level(party, entry[1])
			party.learn_team_skill(timberfall)
			for player in party.players:
				player.charge = 100.0
			var settings: BattleSettings = load("res://addons/godot_jrpg/demo/battle/%s.tres" % entry[0])
			var engine := BattleEngine.new(settings, party, HeadlessPresenter.new(BrainDumb.new(), true), i)
			var leader: Battler = engine.players[0]
			engine.current_battler = leader
			var own: Array = engine.make_request(leader).actions.filter(func(action: BattleAction): return action is BattleActionTeam)
			var targets: Array[Battler] = []
			targets.assign(engine.enemies)
			engine.perform(own[0].with_targets(targets))
			ended += int(engine.enemies.all(func(enemy: Battler): return not enemy.is_alive()))
		check(ended <= 3, "%s isn't over after one Timberfall (%d of 10)" % [entry[0], ended])

func get_wins(test_battle: Script, party: Party, battle: String, level: int, brain: Brain, count: int) -> int:
	var copy := party.create_runtime_copy()
	test_battle.set_level(copy, level)
	return (await test_battle.simulate(load("res://addons/godot_jrpg/demo/battle/%s.tres" % battle), copy, count, brain)).wins

## How the editor finds out how hard a battle is.
extends TestCase

const TestBattle := preload("res://addons/godot_jrpg/editor/battle_test/test_battle.gd")
const RUINS := "res://addons/godot_jrpg/demo/battle/ruins_1.tres"
const PATH := "user://tests/balance.json"

func make_result(attacking: int, playing_well: int, quick: float = 0.0) -> Dictionary:
	var row := {level = 5, count = 10, turns = 8.0, hp = 0.6, worst_hp = 0.4, fallen = 0.0}
	return {level = 5, time = 0, xp = 30, needed_xp = 100, harm = {"King": 0.7, "Mage": 0.3},
			rows = [row.merged({wins = attacking}), row.merged({wins = playing_well}),
			row.merged({wins = 10, quick = quick, finisher = "Comet"})]}

func test_examining_a_battle() -> void:
	var result: Dictionary = await TestBattle.examine(load(RUINS), GameManager.starting_party, 5, 8, true)
	check_eq(result.rows.map(func(row: Dictionary): return row.level), [3, 3, 3, 5, 5, 5, 7, 7, 7], "the levels around, in three ways")
	check(result.rows[0].hp < result.rows[3].hp and result.rows[3].hp < result.rows[6].hp, "a higher level keeps more HP")
	check_eq(JRPGBalance.get_verdict(result), "easy", "for a battle on the way")
	check(result.harm.has("Grave Guard") and result.harm["Grave Guard"] > 0.5, "who does the harm: %s" % result.harm)
	check_near(result.harm.values().reduce(func(sum: float, part: float): return sum + part, 0.0), 1.0, "all of it", 0.001)
	check(result.xp > 0 and result.needed_xp > result.xp, "the XP")
	var alone: Dictionary = await TestBattle.examine(load(RUINS), GameManager.starting_party, 1, 2, true)
	check_eq(alone.rows.map(func(row: Dictionary): return row.level), [1, 1, 1, 3, 3, 3], "nobody has less than the first level")
	check_eq((await TestBattle.examine(load(RUINS), GameManager.starting_party, 5, 2, false)).rows.size(), 3, "or only that level")

func test_verdicts_and_advice() -> void:
	for entry: Array in [[10, 10, "easy"], [4, 10, "fair"], [0, 6, "hard"], [0, 1, "too_hard"]]:
		check_eq(JRPGBalance.get_verdict(make_result(entry[0], entry[1])), entry[2], str(entry))
	check_eq(JRPGBalance.get_verdict({level = 5, rows = []}), "", "not tried")
	var advice := "\n".join(JRPGBalance.get_advice(make_result(0, 1)))
	check(advice.contains("HP of King"), "who to change: " + advice)
	check(advice.contains("70%") and advice.contains("4 battles"), "the harm and the XP")
	check_eq(JRPGBalance.get_battles_for_level({xp = 0, needed_xp = 10}), 0, "nothing without XP")

	check(not advice.contains("Comet"), "nothing about the charge")
	check(not JRPGBalance.is_quick(make_result(5, 10, 0.2)) and JRPGBalance.is_quick(make_result(5, 10, 0.8)), "too quick")
	advice = "\n".join(JRPGBalance.get_advice(make_result(5, 10, 0.8)))
	check(advice.contains("80%") and advice.contains("Comet") and advice.contains("weaker"), "what ends it: " + advice)
	check("\n".join(JRPGBalance.get_advice(make_result(10, 10, 0.8))).contains("fine on the way"), "it matters less there")

## The team attack of this test is enough to end any battle.
func test_a_charged_party() -> void:
	const FILE := "res://addons/godot_jrpg/demo/skills/team/timberfall.tres"
	var party: Party = GameManager.starting_party.create_runtime_copy()
	var charged := TestBattle.make_charged(party, [FILE])
	check(charged.players.all(func(player: Player): return player.charge == Battler.MAX_CHARGE), "everybody is ready")
	check_eq(party.players[0].charge, 0, "the other one didn't change")
	check(party.team_skills.is_empty() and charged.team_skills == [load(FILE)], "and knows the team attack")
	var strong: TeamSkill = load(FILE).duplicate(true)
	strong.effects.entries[0].damage_formula.multiplier = 50.0
	charged.team_skills.clear()
	charged.learn_team_skill(strong)
	var brain := PartyOrderList.get_for_game().orders[0].brain
	var row: Dictionary = await TestBattle.simulate(load(RUINS), charged, 4, brain)
	check_near(row.quick, 1.0, "over in one turn", 0.001)
	check_eq(row.finisher, "Timberfall", "because of it")
	check_near((await TestBattle.simulate(load(RUINS), party, 4, brain)).quick, 0.0, "not without it", 0.001)

func test_results_are_kept_and_get_old() -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	check(JRPGBalance.write_json(PATH, {"a": make_result(1, 2)}), "it is written")
	var result: Dictionary = JRPGBalance.read_json(PATH)["a"]
	check_eq(JRPGBalance.get_verdict(result), "too_hard", "and read")
	DirAccess.remove_absolute(PATH)
	check_eq(JRPGBalance.read_json(PATH), {}, "nothing yet")
	result.time = Time.get_unix_time_from_system() + 10
	check(not JRPGBalance.is_old(RUINS, 5, result), "nothing changed")
	check(JRPGBalance.is_old(RUINS, 6, result), "another level")
	var older := result.duplicate(true)
	older.rows.pop_back()
	check(JRPGBalance.is_old(RUINS, 5, older), "one without all the ways to play")
	var skeleton := int(FileAccess.get_modified_time("res://addons/godot_jrpg/demo/actors/enemies/skeleton.tres"))
	check(JRPGBalance.get_change_time(RUINS) >= skeleton, "an enemy is a part of the battle")
	result.time = skeleton - 1
	check(JRPGBalance.is_old(RUINS, 5, result), "an enemy changed")

func test_random_battles() -> void:
	var battle: BattleSettings = load(RUINS)
	check_eq(JRPGBalance.get_key(battle, battle.expected_level), RUINS, "its own level")
	check_eq(JRPGBalance.make_request(battle, 9), {key = RUINS + "@9", path = RUINS, level = 9}, "the one of an area")
	var table := EncounterTable.new()
	for entry: Array in [[battle, 30.0], [null, 5.0], [BattleSettings.new(), 5.0], [battle, 0.0], [battle, 10.0]]:
		var part := EncounterEntry.new()
		part.battle = entry[0]
		part.weight = entry[1]
		table.entries.append(part)
	table.entries.append(null)
	var battles := JRPGBalance.get_area_battles(table)
	check_eq(battles.map(func(part: Dictionary): return part.share), [0.75, 0.25], "only what can be tried")
	check(JRPGBalance.get_area_battles(EncounterTable.new()).is_empty() and JRPGBalance.sum_up([], []).is_empty(), "nothing there")
	var numbers: Array[Dictionary] = [JRPGBalance.get_numbers(make_result(10, 10)), JRPGBalance.get_numbers(make_result(4, 10))]
	var sum := JRPGBalance.sum_up(battles, numbers)
	check_eq([sum.verdict, sum.hardest], ["fair", 1], "as hard as the hardest one")
	check_near(sum.attacking, 85.0, "and the average of the rest", 0.001)
	check_near(sum.turns, 8.0, "the turns", 0.001)
	numbers[0] = JRPGBalance.get_numbers({})
	check(JRPGBalance.sum_up(battles, numbers).is_empty(), "one wasn't tried")

func test_equal_enemies_are_counted() -> void:
	check_eq(JRPGCatalog.count_equal(["Mage", "King", "Mage"]), "Mage ×2, King", "in their order")
	check_eq(JRPGCatalog.count_equal([]), "", "nobody")

func test_what_cant_be_tried() -> void:
	check(JRPGBalance.get_problem(BattleSettings.new()) != "", "nobody is there")
	var settings := BattleSettings.new()
	settings.enemies = [EnemySettings.new()]
	check(JRPGBalance.get_problem(settings) != "", "an empty place")
	check_eq(JRPGBalance.get_problem(load(RUINS)), "", "a good one")

## How the editor finds out how hard a battle is.
extends TestCase

const TestBattle := preload("res://addons/godot_jrpg/editor/battle_test/test_battle.gd")
const RUINS := "res://addons/godot_jrpg/demo/battle/ruins_1.tres"
const PATH := "user://tests/balance.json"

func make_result(attacking: int, playing_well: int) -> Dictionary:
	var row := {level = 5, count = 10, turns = 8.0, hp = 0.6, worst_hp = 0.4, fallen = 0.0}
	return {level = 5, time = 0, xp = 30, needed_xp = 100, harm = {"King": 0.7, "Mage": 0.3},
			rows = [row.merged({wins = attacking}), row.merged({wins = playing_well})]}

func test_examining_a_battle() -> void:
	var result: Dictionary = await TestBattle.examine(load(RUINS), GameManager.starting_party, 5, 8, true)
	check_eq(result.rows.map(func(row: Dictionary): return row.level), [3, 3, 5, 5, 7, 7], "the levels around, in two ways")
	check(result.rows[0].hp < result.rows[2].hp and result.rows[2].hp < result.rows[4].hp, "a higher level keeps more HP")
	check_eq(JRPGBalance.get_verdict(result), "easy", "for a battle on the way")
	check(result.harm.has("Grave Guard") and result.harm["Grave Guard"] > 0.5, "who does the harm: %s" % result.harm)
	check_near(result.harm.values().reduce(func(sum: float, part: float): return sum + part, 0.0), 1.0, "all of it", 0.001)
	check(result.xp > 0 and result.needed_xp > result.xp, "the XP")
	var alone: Dictionary = await TestBattle.examine(load(RUINS), GameManager.starting_party, 1, 2, true)
	check_eq(alone.rows.map(func(row: Dictionary): return row.level), [1, 1, 3, 3], "nobody has less than the first level")
	check_eq((await TestBattle.examine(load(RUINS), GameManager.starting_party, 5, 2, false)).rows.size(), 2, "or only that level")

func test_verdicts_and_advice() -> void:
	for entry: Array in [[10, 10, "easy"], [4, 10, "fair"], [0, 6, "hard"], [0, 1, "too_hard"]]:
		check_eq(JRPGBalance.get_verdict(make_result(entry[0], entry[1])), entry[2], str(entry))
	check_eq(JRPGBalance.get_verdict({level = 5, rows = []}), "", "not tried")
	var advice := "\n".join(JRPGBalance.get_advice(make_result(0, 1)))
	check(advice.contains("HP of King"), "who to change: " + advice)
	check(advice.contains("70%") and advice.contains("4 battles"), "the harm and the XP")
	check_eq(JRPGBalance.get_battles_for_level({xp = 0, needed_xp = 10}), 0, "nothing without XP")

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
	var skeleton := int(FileAccess.get_modified_time("res://addons/godot_jrpg/demo/actors/enemies/skeleton.tres"))
	check(JRPGBalance.get_change_time(RUINS) >= skeleton, "an enemy is a part of the battle")
	result.time = skeleton - 1
	check(JRPGBalance.is_old(RUINS, 5, result), "an enemy changed")

func test_what_cant_be_tried() -> void:
	check(JRPGBalance.get_problem(BattleSettings.new()) != "", "nobody is there")
	var settings := BattleSettings.new()
	settings.enemies = [EnemySettings.new()]
	check(JRPGBalance.get_problem(settings) != "", "an empty place")
	check_eq(JRPGBalance.get_problem(load(RUINS)), "", "a good one")

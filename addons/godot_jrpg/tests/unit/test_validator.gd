extends TestCase

func find(problems: Array[Dictionary], text: String) -> Array:
	return problems.filter(func(problem: Dictionary): return problem.text.contains(text))

func test_the_demo_has_no_problems() -> void:
	var problems := JRPGValidator.new().check_project()
	check_eq(problems.map(JRPGValidator.to_text), [], "problems")

func test_finds_mistakes_in_commands() -> void:
	var validator := JRPGValidator.new()
	var list := CommandList.new()
	list.add_command(CommandStartBattle.new())
	list.commands.append(null)
	var branch := CommandIf.new()
	branch.condition = ConditionSwitch.new()
	branch.condition.switch_name = "test_typo"
	branch.then = CommandList.new().add_command(CommandChangeScene.create_from_path("res://nowhere.tscn", &"Start"))
	list.add_command(branch)
	validator.check_commands(list)
	validator.check_names()
	for text in ["\"Settings\" is empty", "empty command", "nowhere.tscn, which doesn't exist", "\"test_typo\""]:
		check_eq(find(validator.problems, text).size(), 1, text)

func test_finds_exits_to_nowhere() -> void:
	var validator := JRPGValidator.new()
	var town := "res://addons/godot_jrpg/demo/maps/town.tscn"
	validator.spawns[town] = validator.find_spawns(town)
	validator.check_way(town, "FromRoad", {})
	check_eq(validator.problems.size(), 0, "a right exit")
	validator.check_way(town, "FromMoon", {})
	check_eq(find(validator.problems, "\"FromMoon\"").size(), 1, "a wrong place")

func test_finds_empty_battles() -> void:
	var validator := JRPGValidator.new()
	validator.check_resource(BattleSettings.new())
	check_eq(find(validator.problems, "no enemies").size(), 1, "no enemies")

func test_finds_names_that_are_not_on_the_map() -> void:
	var validator := JRPGValidator.new()
	validator.map_names = {"Elder": true}
	var list := CommandList.new()
	var walk := CommandMoveCharacter.new()
	walk.points = ["Elder", "Eldre"]
	var turn := CommandTurnCharacter.new()
	turn.towards = "Elder"
	list.commands = [walk, turn, CommandMoveCharacter.new()]
	validator.check_commands(list)
	check_eq(find(validator.problems, "nobody").size(), 1, "a wrong name, but not the right ones")
	check_eq(find(validator.problems, "where to").size(), 1, "a walk to nowhere")

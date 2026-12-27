extends TestCase

class AsyncCommand extends Command:
	var log_target: Array
	func execute(_context: CommandContext) -> void:
		await (Engine.get_main_loop() as SceneTree).create_timer(0.05).timeout
		log_target.append("async")

class InstantCommand extends Command:
	var log_target: Array
	var text := "instant"
	func execute(_context: CommandContext) -> void:
		log_target.append(text)

var events: Array = []
var is_done: bool = false

func run_list(commands: Array[Command]) -> void:
	var list := CommandList.new()
	for command in commands:
		list.add_command(command)
	await EventRunner.run(list)
	is_done = true

func test_waited_command_that_ends_immediately_does_not_hang() -> void:
	var instant := InstantCommand.new()
	instant.log_target = events
	run_list([instant])
	check(await wait_until(func(): return is_done, 1.0), "the list finishes")

func test_commands_run_in_order() -> void:
	var first := AsyncCommand.new()
	first.log_target = events
	var second := InstantCommand.new()
	second.log_target = events
	run_list([first, second])
	check(await wait_until(func(): return is_done, 1.0), "the list finishes")
	check_eq(events, ["async", "instant"], "order")

func test_command_without_wait_does_not_block() -> void:
	var first := AsyncCommand.new()
	first.is_wait = false
	first.log_target = events
	var second := InstantCommand.new()
	second.log_target = events
	run_list([first, second])
	check(await wait_until(func(): return events.size() == 2, 1.0), "both commands run")
	check_eq(events, ["instant", "async"], "order")

func test_builtin_commands_finish_without_a_director() -> void:
	var sfx := CommandPlaySFX.create(Audio.sfx_bank_ui.bank["select"], 0.0, 1.0, true)
	run_list([sfx, CommandWait.create(0.05), CommandSetSwitch.new()])
	check(await wait_until(func(): return is_done, 10.0), "the list finishes")

class CancelCommand extends Command:
	func execute(context: CommandContext) -> void:
		context.cancel()

class ContextCommand extends Command:
	var log_target: Array
	func execute(context: CommandContext) -> void:
		log_target.append(context.source)

func test_canceled_list_skips_the_rest() -> void:
	var instant := InstantCommand.new()
	instant.log_target = events
	await run_list([CancelCommand.new(), instant])
	check_eq(events, [], "commands after the cancel")

func test_command_knows_the_event_that_started_it() -> void:
	var command := ContextCommand.new()
	command.log_target = events
	await EventRunner.run(CommandList.new().add_command(command), self)
	check_eq(events, [self], "source")

# --- Branches ---
func log_list(text: String) -> CommandList:
	var command := InstantCommand.new()
	command.log_target = events
	command.text = text
	return CommandList.new().add_command(command)

func test_if_runs_one_of_the_lists() -> void:
	var command := CommandIf.new()
	command.condition = ConditionVariable.new()
	command.condition.variable_name = "test_count"
	command.condition.value = 2
	command.then = log_list("then")
	command.otherwise = log_list("otherwise")
	GameManager.set_variable("test_count", 1)
	await run_list([command])
	var add := CommandSetVariable.new()
	add.variable_name = "test_count"
	add.operation = CommandSetVariable.Operation.ADD
	add.value = 1
	await run_list([add, command])
	command.otherwise = null
	GameManager.set_variable("test_count", 0)
	await run_list([command])
	check_eq(events, ["otherwise", "then"], "lists")

func test_loops_end() -> void:
	var loop := CommandLoop.new()
	loop.times = 3
	loop.commands = log_list("a")
	await run_list([loop])
	check_eq(events, ["a", "a", "a"], "a number of times")
	events.clear()
	var leave := CommandIf.new()
	leave.condition = ConditionVariable.new()
	leave.condition.variable_name = "test_loop"
	leave.condition.value = 2
	leave.then = CommandList.new().add_command(CommandBreak.new())
	var add := CommandSetVariable.new()
	add.variable_name = "test_loop"
	add.operation = CommandSetVariable.Operation.ADD
	add.value = 1
	GameManager.set_variable("test_loop", 0)
	var forever := CommandLoop.new()
	forever.commands = CommandList.new().add_command(add).add_command(leave)
	forever.commands.commands.append_array(log_list("b").commands)
	await run_list([forever, log_list("after").commands[0]])
	check_eq(events, ["b", "after"], "until it is left, and the list goes on")

func test_stop_inside_a_branch_ends_everything() -> void:
	var command := CommandIf.new()
	command.then = CommandList.new().add_command(CommandStop.new())
	await run_list([command, log_list("never").commands[0]])
	check_eq(events, [], "nothing after it")

func test_choices_run_the_list_of_the_answer() -> void:
	var command := CommandShowChoices.new()
	for text in ["Hidden", "No", "Yes"]:
		var choice := Choice.new()
		choice.text = text
		choice.commands = log_list(text)
		command.choices.append(choice)
	command.choices[0].condition = ConditionSwitch.new()
	command.choices[0].condition.switch_name = "test_never"
	run_list([command])
	var find := func(): return get_tree().root.find_children("*", "DialogueBalloon", true, false)
	check(await wait_until(func(): return find.call() and find.call()[0].responses.get_child_count() == 2, 5.0), "two answers")
	find.call()[0].responses.get_child(1).pressed.emit()
	check(await wait_until(func(): return is_done, 5.0), "the list finishes")
	check_eq(events, ["Yes"], "the list of the answer")

func test_conditions() -> void:
	var tonic: Item = load("res://addons/godot_jrpg/demo/items/tonic.tres")
	GameManager.party.inventory.items = {tonic: 2}
	GameManager.party.money = 10
	var has := ConditionHasStuff.new()
	has.stuff = tonic
	has.amount = 2
	has.money = 10
	check(has.is_met(), "enough of both")
	has.amount = 3
	check(not has.is_met(), "not enough items")
	var all := ConditionAll.new()
	check(all.is_met(), "none is true")
	all.conditions = [ConditionHasStuff.new(), has]
	check(not all.is_met(), "all of them are needed")
	GameManager.start_new_game()

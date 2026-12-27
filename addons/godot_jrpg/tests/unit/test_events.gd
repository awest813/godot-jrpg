extends TestCase

class AsyncCommand extends Command:
	var log_target: Array
	func execute(_context: CommandContext) -> void:
		await (Engine.get_main_loop() as SceneTree).create_timer(0.05).timeout
		log_target.append("async")

class InstantCommand extends Command:
	var log_target: Array
	func execute(_context: CommandContext) -> void:
		log_target.append("instant")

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
	run_list([sfx, CommandWait.create(0.05), CommandChangeFace.create(0.0)])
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

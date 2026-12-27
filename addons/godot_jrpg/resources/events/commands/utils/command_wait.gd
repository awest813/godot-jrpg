class_name CommandWait extends Command

@export var duration: float = 1.0

static func create(_duration: float) -> CommandWait:
	var cmd = CommandWait.new()
	cmd.duration = _duration
	cmd.is_wait = true
	return cmd

func execute(_context: CommandContext) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(duration).timeout

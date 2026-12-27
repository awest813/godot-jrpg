class_name CommandChangeScene extends Command

@export var target_scene: PackedScene
## The name of the [Marker2D] where the player appears. Empty means the default place of the map.
@export var spawn_point: StringName
## How long each fade takes. 0 changes the scene at once.
@export var fade_time: float = 0.0

static func create(scene: PackedScene, _spawn_point: StringName = &"", _fade_time: float = 0.0) -> CommandChangeScene:
	var cmd = CommandChangeScene.new()
	cmd.target_scene = scene
	cmd.spawn_point = _spawn_point
	cmd.fade_time = _fade_time
	cmd.is_wait = true
	return cmd

func execute(_context: CommandContext) -> void:
	await SceneFlow.change_scene(target_scene, fade_time, spawn_point)

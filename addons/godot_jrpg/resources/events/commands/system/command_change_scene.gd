## Takes the party to another map, to one of its places to arrive.
class_name CommandChangeScene extends Command

const EDITOR_MENU := "Map/Go to another map"
const EDITOR_TEXT := "Go to[ {target_path}][ {target_scene}][, at {spawn_point}]"

@export var target_scene: PackedScene
## Used when there is no [member target_scene]. Two maps that lead to each other need it, because they
## can't load each other.
@export_file("*.tscn") var target_path: String
## The name of the [Marker3D] where the player appears. Empty means the one for whoever comes
## from this map, like "FromCave", or else the default one.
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

static func create_from_path(path: String, _spawn_point: StringName = &"", _fade_time: float = 0.0) -> CommandChangeScene:
	var cmd := create(null, _spawn_point, _fade_time)
	cmd.target_path = path
	return cmd

func execute(context: CommandContext) -> void:
	var scene := target_scene if target_scene else load(target_path) as PackedScene
	if scene == null:
		push_error("[CommandChangeScene] There is no scene at \"%s\"." % target_path)
		context.cancel()
		return
	await SceneFlow.change_scene(scene, fade_time, spawn_point)

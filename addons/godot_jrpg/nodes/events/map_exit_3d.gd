## Takes the player to another map.
class_name MapExit3D extends MapEvent3D

const EDITOR_REQUIRED: PackedStringArray = ["target_map"]

## A path instead of a scene, because two maps that lead to each other can't load each other.
@export_file("*.tscn") var target_map: String
## The name of the [Marker3D] of the other map where the player appears.
@export var spawn_point: StringName
@export var fade_time: float = 0.6
## Like a door.
@export var sound: SFX

func get_commands() -> CommandList:
	var list := CommandList.new()
	list.commands.append_array(super().commands)
	if sound:
		list.add_command(CommandPlaySFX.create(sound))
	return list.add_command(CommandChangeScene.create_from_path(target_map, spawn_point, fade_time))

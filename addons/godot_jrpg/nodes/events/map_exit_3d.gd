## Takes the player to another map.
class_name MapExit3D extends MapEvent3D

const EDITOR_REQUIRED: PackedStringArray = ["target_map"]

## A path instead of a scene, because two maps that lead to each other can't load each other.
@export_file("*.tscn") var target_map: String
## The name of the [Marker3D] of the other map where the player appears. Empty means the
## one for whoever comes from this map, like "FromCave" for the map "cave", or else the default one.
@export var spawn_point: StringName
@export var fade_time: float = 0.6
## Like a door.
@export var sound: SFX

func _init() -> void:
	keeps_mount = true

## "FromCave" is where someone who comes from the map "cave" appears.
static func get_arrival_name(map_path: String) -> StringName:
	return StringName("From" + map_path.get_file().get_basename().capitalize().to_pascal_case())

func get_commands() -> CommandList:
	var list := CommandList.new()
	list.commands.append_array(super().commands)
	if sound:
		list.add_command(CommandPlaySFX.create(sound))
	return list.add_command(CommandChangeScene.create_from_path(target_map, spawn_point, fade_time))

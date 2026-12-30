## A place where the hero and someone else go together, and what happens there. Sweethearts have dates, and friends can
## have their moments too. It belongs to a [Bond], and [CommandSpendTime] offers it.
##
## In its scene, "partner" is who came along. Ask things with [CommandShowChoices], and put a [CommandDateMood] in the
## answers.
class_name Outing extends Resource

const EDITOR_TEXT := "{display_name}"

enum Success {AWKWARD, NICE, WONDERFUL}

## What the player chooses: "The pier, when the stars are out".
@export var display_name: String
@export_group("Where and when")
## Empty is the map where they are. Another one has to be known already.
@export_file("*.tscn") var map: String
## The [Marker3D] where they stand. They look where it looks, to its -Z.
@export var place: StringName
## The marker of the camera. Without one, it looks at both.
@export var view: StringName
## The time goes on until this hour. -1 leaves it as it is.
@export_range(-1, 23) var hour: int = -1
@export var condition: Condition
@export_group("Who")
## Only for sweethearts.
@export var needs_romance: bool = true
## The hearts that the bond needs.
@export_range(0, 20) var level: int = 0
@export_group("What happens")
@export var scene: CommandList
## The mood that it has to reach, all the answers together. See [CommandDateMood].
@export_range(1, 50) var nice_mood: int = 1
@export_range(1, 50) var wonderful_mood: int = 3
@export_group("After it")
@export_range(0, 100) var awkward_points: int = 1
@export_range(0, 100) var nice_points: int = 4
@export_range(0, 100) var wonderful_points: int = 8
## Something to remember it by, the first time that it is wonderful.
@export var keepsake: Stuff

## The player knows the place, and nothing else forbids it.
func is_open() -> bool:
	return (condition == null or condition.is_met()) and (map == "" or GameManager.get_switch(WorldPlace.get_visit_switch(get_map_path())))

func get_map_path() -> String:
	return ResourceUID.ensure_path(map) if map else ""

func get_success(mood: int) -> Success:
	return Success.WONDERFUL if mood >= wonderful_mood else Success.NICE if mood >= nice_mood else Success.AWKWARD

func get_points(success: Success) -> int:
	return [awkward_points, nice_points, wonderful_points][success]

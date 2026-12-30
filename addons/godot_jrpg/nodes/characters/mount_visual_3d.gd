## The body of a [Mount]: like the one of a character, with a place for the rider. It needs the animations
## [code]idle[/code], [code]walk[/code] and [code]run[/code], and can have [code]taunt[/code] for when it arrives.
class_name MountVisual3D extends CharacterVisual3D

## The rider sits where this bone is. Without it, at [member height].
@export var seat_bone: StringName = &"saddle"
## The speed that each animation was made for, in metres per second.
@export var walk_animation_speed: float = 1.7
@export var run_animation_speed: float = 7.0
## The parts of each animation when a hoof lands, for the sound.
@export var walk_landings: Array[float] = [0.0, 0.25, 0.5, 0.75]
@export var run_landings: Array[float] = [0.1, 0.45, 0.6]

var skeleton: Skeleton3D
var seat: int = -1

func _ready() -> void:
	super()
	for found: Skeleton3D in find_children("*", "Skeleton3D", true, false):
		if found.find_bone(seat_bone) >= 0:
			skeleton = found
			seat = found.find_bone(seat_bone)

## Where the rider sits now.
func get_seat() -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(seat).origin if skeleton else global_transform * (Vector3.UP * height)

## Goes at a speed.
func play_speed(speed: float) -> void:
	if speed < 0.2:
		play(IDLE)
	elif speed < (walk_animation_speed + run_animation_speed) / 2.0:
		play(WALK, speed / walk_animation_speed)
	else:
		play(RUN, speed / run_animation_speed)

func get_landings() -> Array[float]:
	var animation := animation_player.current_animation if animation_player else ""
	if animation == String(get_own_name(WALK)):
		return walk_landings
	if animation == String(get_own_name(RUN)):
		return run_landings
	var none: Array[float] = []
	return none

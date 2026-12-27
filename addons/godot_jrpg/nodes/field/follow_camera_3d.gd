## Turns a third-person [PhantomCamera3D] around the player. The right stick (or Q/E and Page Up/Down)
## turns it. While the player runs and nobody turns it, it slowly swings behind the player.
class_name FollowCamera3D extends Node

@export var camera: PhantomCamera3D
@export var player: FieldPlayer3D
## In degrees per second.
@export var turn_speed: float = 140.0
@export_range(-89.0, 0.0) var min_pitch: float = -55.0
@export_range(-89.0, 30.0) var max_pitch: float = 5.0
## How fast the camera swings behind the player. 0 turns it off.
@export var recenter_speed: float = 1.3
## How long the camera stays where the player turned it, in seconds.
@export var recenter_delay: float = 1.2

var time_since_turned: float = INF

func _process(delta: float) -> void:
	if player == null or not GameManager.can_act or SceneFlow.is_changing:
		return
	var input := Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down")
	var angles := camera.get_third_person_rotation()
	if input:
		time_since_turned = 0.0
		angles.y -= deg_to_rad(input.x * turn_speed) * delta
		angles.x -= deg_to_rad(input.y * turn_speed * 0.6) * delta
	else:
		time_since_turned += delta
		if time_since_turned > recenter_delay:
			angles.y += get_recenter_turn(angles.y) * delta
	angles.x = clampf(angles.x, deg_to_rad(min_pitch), deg_to_rad(max_pitch))
	camera.set_third_person_rotation(angles)

## Running sideways turns the camera the most. Running to or from it doesn't, so it never flips.
func get_recenter_turn(yaw: float) -> float:
	var speed := Vector2(player.velocity.x, player.velocity.z)
	var behind := atan2(-speed.x, -speed.y)
	return sin(angle_difference(yaw, behind)) * recenter_speed * speed.length() / player.run_speed if speed else 0.0

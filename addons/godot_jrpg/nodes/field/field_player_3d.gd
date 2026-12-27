## The character that the player walks with in a 3D map. It moves relative to the camera, and a stick
## that is only partly pushed walks.
class_name FieldPlayer3D extends CharacterBody3D

@export var walk_speed: float = 1.7
@export var run_speed: float = 4.6
## How far the stick must be pushed to run.
@export_range(0.0, 1.0, 0.01) var run_threshold: float = 0.75
@export var acceleration: float = 24.0
## How fast the character turns to where it walks.
@export var turn_speed: float = 12.0
## The model. It must face +Z, like glTF characters do.
@export var model: Node3D
@export_group("Animations")
@export var idle_animation: StringName = &"idle"
@export var walk_animation: StringName = &"walk"
@export var run_animation: StringName = &"run"
## The speed that each animation was made for. The feet slide when it doesn't match.
@export var walk_animation_speed: float = 1.7
@export var run_animation_speed: float = 4.6
@export var blend_time: float = 0.18

@onready var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var animation_player: AnimationPlayer

func _ready() -> void:
	add_to_group("player")
	animation_player = model.find_child("AnimationPlayer") as AnimationPlayer
	update_animation()

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if GameManager.can_act:
		input = Input.get_vector("left", "right", "up", "down")
	var target := get_camera_direction(input) * get_target_speed(input)
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, acceleration * delta)
	velocity = Vector3(flat.x, 0.0 if is_on_floor() else velocity.y - gravity * delta, flat.z)
	move_and_slide()

	if target:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(target.x, target.z), 1.0 - exp(-turn_speed * delta))
	update_animation()

func get_target_speed(input: Vector2) -> float:
	if input.is_zero_approx():
		return 0.0
	if input.length() < run_threshold or Input.is_action_pressed("walk"):
		return walk_speed
	return run_speed

## Turns the input into a direction on the ground, as seen from the current camera.
func get_camera_direction(input: Vector2) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var yaw := camera.global_rotation.y if camera else 0.0
	return Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw).normalized()

## Where the model looks at.
func get_facing() -> Vector3:
	return model.global_basis.z.normalized()

func update_animation() -> void:
	if animation_player == null:
		return
	var speed := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if speed < 0.2:
		play(idle_animation, 1.0)
	elif speed < (walk_speed + run_speed) / 2.0:
		play(walk_animation, speed / walk_animation_speed)
	else:
		play(run_animation, speed / run_animation_speed)

func play(animation: StringName, speed: float) -> void:
	if animation_player.current_animation != animation:
		animation_player.play(animation, blend_time)
	animation_player.speed_scale = speed

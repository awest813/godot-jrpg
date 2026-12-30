## Turns a third-person [PhantomCamera3D] around the player. The right stick, the keys of the camera or the
## mouse with its right button pressed turn it, and the wheel brings it closer. While the player runs and
## nobody turns it, it slowly swings behind the player. [GameSettings] has what the player prefers.
class_name FollowCamera3D extends Node

@export var camera: PhantomCamera3D
@export var player: FieldPlayer3D
## In degrees per second.
@export var turn_speed: float = 140.0
## In degrees per pixel of the mouse.
@export var mouse_speed: float = 0.35
@export_range(-89.0, 0.0) var min_pitch: float = -55.0
@export_range(-89.0, 30.0) var max_pitch: float = 5.0
## How fast the camera swings behind the player. 0 turns it off.
@export var recenter_speed: float = 1.3
## How long the camera stays where the player turned it, in seconds.
@export var recenter_delay: float = 1.2
## How long the button that puts it behind the player takes, in seconds.
@export var reset_time: float = 0.25
## How much closer or further the wheel can bring it. 1 is the length that the camera has in the map.
@export var min_zoom: float = 0.6
@export var max_zoom: float = 1.4
## On a [Mount] the camera is this much further, and this much higher in metres.
@export var riding_zoom: float = 1.3
@export var riding_height: float = 0.5

var time_since_turned: float = INF
var reset_tween: Tween
var zoom: float = 1.0
## 0 on foot and 1 on a [Mount], and between them for a moment.
var riding: float = 0.0
@onready var offset: Vector3 = camera.follow_offset if camera else Vector3.ZERO
@onready var length: float = camera.spring_length if camera else 0.0

func _process(delta: float) -> void:
	update_distance(delta)
	if not can_turn():
		return
	var input := Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down")
	if input:
		turn(input * turn_speed * Vector2(1.0, 0.6) * delta)
		return
	time_since_turned += delta
	if GameSettings.camera_auto_center and time_since_turned > recenter_delay:
		var angles := camera.get_third_person_rotation()
		angles.y += get_recenter_turn(angles.y) * delta
		camera.set_third_person_rotation(angles)

func _unhandled_input(event: InputEvent) -> void:
	if not can_turn():
		return
	if event.is_action_pressed("camera_reset"):
		go_behind()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		turn(event.relative * mouse_speed)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom = clampf(zoom + (-0.1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.1), min_zoom, max_zoom)
		update_length()

func update_distance(delta: float) -> void:
	var goal := 1.0 if player and player.riding.is_on() else 0.0
	if riding != goal:
		riding = move_toward(riding, goal, delta * 1.5)
		update_length()

func update_length() -> void:
	var weight := smoothstep(0.0, 1.0, riding)
	camera.spring_length = length * zoom * lerpf(1.0, riding_zoom, weight)
	camera.follow_offset = offset + Vector3.UP * riding_height * weight

func can_turn() -> bool:
	return player != null and GameManager.can_act and not SceneFlow.is_changing

## In degrees: to the right, and down.
func turn(amount: Vector2) -> void:
	if reset_tween:
		reset_tween.kill()
	time_since_turned = 0.0
	amount *= GameSettings.camera_speed
	if GameSettings.camera_invert_x:
		amount.x *= -1.0
	if GameSettings.camera_invert_y:
		amount.y *= -1.0
	var angles := camera.get_third_person_rotation()
	angles.y -= deg_to_rad(amount.x)
	angles.x = clampf(angles.x - deg_to_rad(amount.y), deg_to_rad(min_pitch), deg_to_rad(max_pitch))
	camera.set_third_person_rotation(angles)

## Looks where the player looks.
func go_behind() -> void:
	var facing := player.get_facing()
	var from := camera.get_third_person_rotation().y
	var to := atan2(-facing.x, -facing.z)
	if reset_tween:
		reset_tween.kill()
	reset_tween = create_tween().set_trans(Tween.TRANS_SINE)
	reset_tween.tween_method(set_yaw_between.bind(from, to), 0.0, 1.0, reset_time)

func set_yaw_between(weight: float, from: float, to: float) -> void:
	set_yaw(lerp_angle(from, to, weight))

func set_yaw(yaw: float) -> void:
	var angles := camera.get_third_person_rotation()
	angles.y = yaw
	camera.set_third_person_rotation(angles)

## Running sideways turns the camera the most. Running to or from it doesn't, so it never flips.
func get_recenter_turn(yaw: float) -> float:
	var speed := Vector2(player.velocity.x, player.velocity.z)
	var behind := atan2(-speed.x, -speed.y)
	return sin(angle_difference(yaw, behind)) * recenter_speed * speed.length() / player.run_speed if speed else 0.0

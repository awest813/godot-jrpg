## Films a battle. Each method picks a shot, and the camera glides to it. A new shot can start at any moment.
class_name BattleCamera3D extends Camera3D

## How fast it reaches a new shot. Higher is faster.
@export var glide_speed: float = 4.0
## How far it sways while nothing happens, in metres.
@export var sway: float = 0.12

## The middle of the whole battle, and the way from the party to the enemies.
var center: Vector3
var forward: Vector3 = Vector3.FORWARD
var side: Vector3 = Vector3.RIGHT

var shot_position: Vector3
var shot_target: Vector3
var current_target: Vector3
var glide_position: Vector3
## How much slower than usual it glides. The next shot is normal again.
var pace: float = 1.0
var shake_strength: float = 0.0
var time: float = 0.0
## Degrees it is closer than usual, which soon go away.
var punch_strength: float = 0.0
@onready var normal_fov: float = fov

func setup(party_center: Vector3, enemy_center: Vector3) -> void:
	center = (party_center + enemy_center) / 2.0
	forward = (enemy_center - party_center).normalized()
	side = forward.cross(Vector3.UP)
	show_all()
	cut()

func _process(delta: float) -> void:
	time += delta
	var weight := 1.0 - exp(-glide_speed * pace * delta)
	glide_position = glide_position.lerp(shot_position, weight)
	current_target = current_target.lerp(shot_target, weight)
	shake_strength = move_toward(shake_strength, 0.0, delta * 0.8)
	punch_strength = lerpf(punch_strength, 0.0, 1.0 - exp(-6.0 * delta))
	fov = normal_fov - punch_strength
	apply()

func apply() -> void:
	var drift := side * sin(time * 0.5) * sway + Vector3.UP * sin(time * 0.37) * sway * 0.5
	var shake := Vector3(sin(time * 71.0), sin(time * 83.0), 0.0) * shake_strength
	look_at_from_position(glide_position + drift, current_target + shake)

## Goes to the current shot at once.
func cut() -> void:
	glide_position = shot_position
	current_target = shot_target
	apply()

func shake(strength: float) -> void:
	shake_strength = maxf(shake_strength, strength)

## Jumps nearer for an instant.
func punch(degrees: float) -> void:
	punch_strength = maxf(punch_strength, degrees)

## Instead of flying through everybody when it has to look the other way.
func cut_across() -> void:
	var direction := (current_target - glide_position) * Vector3(1.0, 0.0, 1.0)
	if direction.dot(shot_target - shot_position) < 0.0:
		cut()

func set_shot(from: Vector3, target: Vector3) -> void:
	shot_position = from
	shot_target = target
	pace = 1.0

# --- Shots ---
## Everyone, from behind the party.
func show_all() -> void:
	set_shot(center - forward * 7.6 + side * 7.0 + Vector3.UP * 3.8, center + forward * 0.4 + side * 1.2 - Vector3.UP * 0.1)

## From near the ground beside the enemies, slowly to their front.
func play_opening(points: Array[Vector3]) -> void:
	var middle := get_middle(points)
	var width := 0.0
	for point in points:
		width = maxf(width, point.distance_to(middle))
	set_shot(middle - forward * (2.2 + width * 0.5) - side * (3.2 + width) + Vector3.UP * 0.5, middle + Vector3.UP * 1.1)
	cut()
	show_targets(points, true)
	pace = 0.35

## Over the shoulder of someone who is choosing what to do.
func show_actor(point: Vector3) -> void:
	set_shot(point - forward * 4.0 + side * 1.0 + Vector3.UP * 2.7, point + forward * 5.0 + side * 0.4 - Vector3.UP * 0.2)
	cut_across()

## The targets being chosen. [param is_enemy] tells which side to look at.
func show_targets(points: Array[Vector3], is_enemy: bool) -> void:
	var middle := get_middle(points)
	var width := 0.0
	for point in points:
		width = maxf(width, point.distance_to(middle))
	var direction := forward if is_enemy else -forward
	# Not so far that the other side gets in front of the camera.
	var distance := minf(5.0 + width * 0.6, 5.7)
	# From the outer side, so a neighbour is never between the camera and the target.
	var outer := side if (middle - center).dot(side) > -0.1 else -side
	set_shot(middle - direction * distance + outer * 1.6 + Vector3.UP * 2.2, middle + Vector3.UP * 0.9)
	cut_across()

## An action, from one side. Everyone it affects is in the picture.
func show_action(actor: Vector3, points: Array[Vector3]) -> void:
	var middle := (actor + get_middle(points)) / 2.0
	var reach := actor.distance_to(middle)
	for point in points:
		reach = maxf(reach, point.distance_to(middle))
	var distance := 4.6 + reach * 1.05
	set_shot(middle + side * distance * 0.6 - forward * distance * 0.8 + Vector3.UP * (2.3 + reach * 0.25), middle + Vector3.UP * 0.35)

## A blow, from the outer side, so the attacker doesn't hide it. [param is_enemy] is about who receives it.
func show_melee(points: Array[Vector3], is_enemy: bool) -> void:
	var direction := forward if is_enemy else -forward
	var middle := get_middle(points) - direction * 0.7
	var width := 0.0
	for point in points:
		width = maxf(width, point.distance_to(middle))
	var outer := side if (middle - center).dot(side) > -0.1 else -side
	var distance := 4.0 + width * 0.9
	set_shot(middle + outer * distance * 0.98 - direction * distance * 0.22 + Vector3.UP * (1.5 + width * 0.3), middle + Vector3.UP * 0.4)

## The face of someone who prepares a great spell.
## [param height] is of their body, in metres.
func show_caster(point: Vector3, is_enemy: bool, height: float = 1.6) -> void:
	var direction := -forward if is_enemy else forward
	var size := maxf(height / 1.6, 1.0)
	set_shot(point + (direction * 3.4 + side * 1.3 + Vector3.UP * 0.9) * size, point + Vector3.UP * 1.15 * size)

## The faces of the ones who prepare something together.
func show_team(points: Array[Vector3]) -> void:
	var middle := get_middle(points)
	var width := 0.0
	for point in points:
		width = maxf(width, point.distance_to(middle))
	set_shot(middle + forward * (2.9 + width * 1.1) - side * 0.9 + Vector3.UP * 0.8, middle + Vector3.UP * 1.0)

## The party after winning, from the front.
func show_victory(points: Array[Vector3]) -> void:
	var middle := get_middle(points)
	set_shot(middle + forward * 6.0 - side * 1.5 + Vector3.UP * 1.6, middle + Vector3.UP * 0.5)

func get_middle(points: Array[Vector3]) -> Vector3:
	if points.is_empty():
		return center
	var sum := Vector3.ZERO
	for point in points:
		sum += point
	return sum / points.size()

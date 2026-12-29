## The camera of the scenes of a map. It starts from what the player sees now, so a scene can travel from one
## place to the next, and it gives the view back to the camera of before.
class_name SceneCamera3D extends Node3D

const PRIORITY := 30

var camera: PhantomCamera3D
var is_active: bool = false
var tween: Tween

func _ready() -> void:
	camera = PhantomCamera3D.new()
	camera.priority = 0
	camera.tween_resource = PhantomCameraTween.new()
	camera.tween_duration = 0.0
	camera.camera_3d_resource = Camera3DResource.new()
	add_child(camera)

## Goes to a place, and returns when it arrived. [param fov] 0 keeps the one it has.
func show_view(view: Transform3D, time: float = 1.0, fov: float = 0.0) -> void:
	view = view.orthonormalized()
	if not is_active:
		var current := get_viewport().get_camera_3d()
		camera.global_transform = current.global_transform if current else view
		camera.fov = current.fov if current else 50.0
		is_active = true
		camera.priority = PRIORITY
	if tween:
		tween.kill()
	if fov <= 0.0:
		fov = camera.fov
	if time <= 0.0:
		move(1.0, view, view, fov, fov)
		return
	tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(move.bind(camera.global_transform, view, camera.fov, fov), 0.0, 1.0, time)
	await tween.finished

func move(weight: float, from: Transform3D, to: Transform3D, from_fov: float, to_fov: float) -> void:
	camera.global_transform = from.interpolate_with(to, weight)
	camera.fov = lerpf(from_fov, to_fov, weight)

## Goes back to the player, or to the fixed camera where the player is.
func release(time: float = 0.6) -> void:
	if not is_active:
		return
	is_active = false
	if tween:
		tween.kill()
	var map := get_parent() as Map3D
	if map:
		map.player_camera.tween_duration = time
	camera.priority = 0
	if time > 0.0:
		await get_tree().create_timer(time).timeout

# --- Where to look from ---
## Someone, seen from their front.
func get_view_of(character: Node3D, distance: float = 3.0) -> Transform3D:
	var visual := CharacterMover.get_visual(character)
	var height := visual.height * visual.scale.y if visual else 1.0
	return SceneMath.get_view_of(get_space(), character.global_position, CharacterMover.get_body(character).global_basis.z, height, distance)

## Two people who talk. See [method SceneMath.get_view_of_talk].
func get_view_of_talk(one: Node3D, other: Node3D) -> Transform3D:
	var current := get_viewport().get_camera_3d()
	return SceneMath.get_view_of_talk(get_space(), one.global_position, other.global_position, current.global_position if current else global_position)

## Looks at a point from a direction, in front of the first wall.
func get_view(point: Vector3, direction: Vector3, distance: float) -> Transform3D:
	return SceneMath.get_view(get_space(), point, direction, distance)

func get_space() -> PhysicsDirectSpaceState3D:
	return get_world_3d().direct_space_state

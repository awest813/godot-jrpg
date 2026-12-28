## Moves the characters of a map during an event: the player, a [MapEvent3D], or a [CharacterVisual3D] of
## the scenery. They go in a straight line between the points, on the ground, and nothing stops them.
##
## [code]is_acting[/code] of the player and of the events tells them to leave their own animations alone.
class_name CharacterMover extends RefCounted

const WALK_SPEED := 1.7
const RUN_SPEED := 4.6
const TURN_SPEED := 12.0
const TURN_TIME := 0.25
## How fast the feet follow a step of the ground, in metres per second.
const STEP_SPEED := 4.0

static func get_visual(character: Node3D) -> CharacterVisual3D:
	if character is FieldPlayer3D:
		return character.model as CharacterVisual3D
	if character is MapEvent3D:
		return character.visual
	return character as CharacterVisual3D

static func set_acting(character: Node3D, value: bool) -> void:
	if character is FieldPlayer3D or character is MapEvent3D:
		character.is_acting = value

static func is_walking(character: Node3D) -> bool:
	return character.has_meta(&"walk") and (character.get_meta(&"walk") as Tween).is_running()

## The animation of someone who goes at this speed.
static func play_steps(visual: CharacterVisual3D, speed: float) -> void:
	var is_running := speed > (WALK_SPEED + RUN_SPEED) / 2.0
	visual.play(CharacterVisual3D.RUN if is_running else CharacterVisual3D.WALK, speed / (RUN_SPEED if is_running else WALK_SPEED))

## Returns when the character arrived at the last point.
static func walk(character: Node3D, points: Array[Vector3], speed: float) -> void:
	# Its tween would never end.
	if not character.is_inside_tree() or not character.can_process():
		push_warning("[CharacterMover] %s is not on the map now, so it can't walk." % character.name)
		return
	if is_walking(character):
		(character.get_meta(&"walk") as Tween).kill()
	var path: Array[Vector3] = [character.global_position]
	path.append_array(points)
	var length: float = 0.0
	for i in range(1, path.size()):
		path[i].y = path[0].y
		length += path[i - 1].distance_to(path[i])
	if length < 0.01:
		return
	set_acting(character, true)
	var visual := get_visual(character)
	if visual:
		play_steps(visual, speed)
	if character is MapEvent3D:
		character.stop_turning()
	var tween := character.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	character.set_meta(&"walk", tween)
	tween.tween_method(func(distance: float): step_to(character, get_point(path, distance)), 0.0, length, length / speed)
	await tween.finished
	if visual:
		visual.play(CharacterVisual3D.IDLE)
	keep_rotation(character)
	set_acting(character, false)

## The point of the path at this distance from its start.
static func get_point(path: Array[Vector3], distance: float) -> Vector3:
	for i in range(1, path.size()):
		var length := path[i - 1].distance_to(path[i])
		if distance < length:
			return path[i - 1].lerp(path[i], distance / length)
		distance -= length
	return path.back()

static func step_to(character: Node3D, point: Vector3) -> void:
	var delta := character.get_physics_process_delta_time()
	var before := character.global_position
	var ground := get_ground(character, Vector3(point.x, before.y, point.z))
	character.global_position = Vector3(point.x, move_toward(before.y, ground.y, STEP_SPEED * delta), point.z)
	var way := point - before
	var body := get_body(character)
	if Vector2(way.x, way.z).length() > 0.001:
		body.global_rotation.y = lerp_angle(body.global_rotation.y, atan2(way.x, way.z), 1.0 - exp(-TURN_SPEED * delta))

## Turns to a point of the map.
static func turn(character: Node3D, point: Vector3) -> void:
	var body := get_body(character)
	var way := point - character.global_position
	if not body.is_inside_tree() or not body.can_process() or Vector2(way.x, way.z).length() < 0.01:
		return
	if character is MapEvent3D:
		character.stop_turning()
	var from := body.global_rotation.y
	var tween := body.create_tween()
	tween.tween_method(func(weight: float): body.global_rotation.y = lerp_angle(from, atan2(way.x, way.z), weight), 0.0, 1.0, TURN_TIME)
	await tween.finished
	keep_rotation(character)

## With [param stays], the last pose stays (or it repeats, if the animation does). Otherwise returns when it ended.
static func play(character: Node3D, animation: StringName, stays: bool = false) -> void:
	var visual := get_visual(character)
	if visual == null or not visual.has(animation) or not visual.can_process():
		push_warning("[CharacterMover] %s can't play the animation %s." % [character.name, animation])
		return
	set_acting(character, true)
	var length := visual.play_once(animation, &"" if stays else CharacterVisual3D.IDLE)
	if stays:
		return
	var tween := character.create_tween()
	tween.tween_interval(length)
	await tween.finished
	set_acting(character, false)

## What turns when the character does.
static func get_body(character: Node3D) -> Node3D:
	if character is FieldPlayer3D:
		return character.model
	return character.visual if character is MapEvent3D and character.visual else character

## An event goes back to how it looked before the player talked to it, but not before a command turned it.
static func keep_rotation(character: Node3D) -> void:
	if character is MapEvent3D and character.visual:
		character.home_rotation = character.visual.rotation.y

## The floor below a point, or the same point when there is none.
static func get_ground(node: Node3D, point: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.DOWN * 2.0, 1)
	var hit := node.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if hit else point

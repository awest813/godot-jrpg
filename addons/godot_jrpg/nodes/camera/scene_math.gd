## Where the cameras and the people of a scene go. The game and the preview of the editor use it, so both show the same.
@tool
class_name SceneMath extends RefCounted

const WALK_SPEED := 1.7
const RUN_SPEED := 4.6
const TURN_SPEED := 12.0
const TURN_TIME := 0.25
## Where a camera that looks at someone goes: in front of them, and a bit to the side.
const SIDE_ANGLE := 28.0
const MIN_DISTANCE := 1.4
## The camera stays this far from a wall.
const WALL_MARGIN := 0.25
## They stop this far from another character, in metres.
const CLOSE := 1.2
## The camera goes this fast to the two who talk, in seconds.
const TALK_CAMERA_TIME := 0.7
## How long an emote stays over a head, in seconds.
const EMOTE_TIME := 1.6

## Looks at a point from a direction, in front of the first wall. Without a [param space] there are no walls.
static func get_view(space: PhysicsDirectSpaceState3D, point: Vector3, direction: Vector3, distance: float) -> Transform3D:
	direction = direction.normalized()
	if space:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(point, point + direction * (distance + WALL_MARGIN), 1))
		if hit:
			distance = maxf(point.distance_to(hit.position) - WALL_MARGIN, MIN_DISTANCE)
	return Transform3D(Basis.IDENTITY, point + direction * distance).looking_at(point)

## Someone, seen from their front. [param front] is where they look.
static func get_view_of(space: PhysicsDirectSpaceState3D, position: Vector3, front: Vector3, height: float, distance: float) -> Transform3D:
	front.y = 0.0
	return get_view(space, position + Vector3.UP * height * 0.7, front.normalized().rotated(Vector3.UP, deg_to_rad(SIDE_ANGLE)) + Vector3.UP * 0.1, distance)

## Two people who talk, seen from the side of [param camera], or from the other one if a wall is in the way. They
## are above the middle, because the box of the dialogue is below.
static func get_view_of_talk(space: PhysicsDirectSpaceState3D, one: Vector3, other: Vector3, camera: Vector3) -> Transform3D:
	var way := other - one
	way.y = 0.0
	var point := (one + other) / 2.0 + Vector3.UP * 0.95
	var side := way.normalized().cross(Vector3.UP)
	if side.dot(camera - point) < 0.0:
		side = -side
	# Not exactly from the side, so both faces are seen.
	var back := -way.normalized() * 0.45
	var distance := 2.9 + way.length() * 0.5
	var view := get_view(space, point, side + back + Vector3.UP * 0.22, distance)
	if view.origin.distance_to(point) < distance * 0.8:
		var opposite := get_view(space, point, -side + back + Vector3.UP * 0.22, distance)
		if opposite.origin.distance_to(point) > view.origin.distance_to(point):
			return opposite
	return view

## How far a camera is on its way, from 0 to 1. It starts and ends softly.
static func ease_camera(weight: float) -> float:
	return 0.5 - 0.5 * cos(PI * clampf(weight, 0.0, 1.0))

# --- Walks ---
## Moves the last point of a path away from the one who is there.
static func stop_before(path: Array[Vector3], start: Vector3) -> void:
	var from: Vector3 = path[-2] if path.size() > 1 else start
	var way := path[-1] - from
	way.y = 0.0
	path[-1] = from + way.normalized() * maxf(way.length() - CLOSE, 0.0)

static func get_length(path: Array[Vector3]) -> float:
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length

## The point of the path at this distance from its start.
static func get_point(path: Array[Vector3], distance: float) -> Vector3:
	for i in range(1, path.size()):
		var length := path[i - 1].distance_to(path[i])
		if distance < length:
			return path[i - 1].lerp(path[i], distance / length)
		distance -= length
	return path.back()

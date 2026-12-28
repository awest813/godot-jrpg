## The maths of a grid of hexagons with a point up, for the game and the editor. See [HexPainter].
## A place has a column and a row, and the rows go to the right as they go down.
@tool
class_name HexGrid extends RefCounted

const NEIGHBOURS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]

## The centre of a place, for hexagons with this radius.
static func to_point(place: Vector2i, radius: float) -> Vector2:
	return Vector2(sqrt(3.0) * (place.x + place.y / 2.0), 1.5 * place.y) * radius

## The place where a point is.
static func to_place(point: Vector2, radius: float) -> Vector2i:
	var row := point.y / radius * 2.0 / 3.0
	var column := point.x / radius / sqrt(3.0) - row / 2.0
	var place := Vector2i(roundi(column), roundi(row))
	# Near a side, the nearest centre can be the one of a neighbour.
	var nearest := place
	for way in NEIGHBOURS:
		if to_point(place + way, radius).distance_squared_to(point) < to_point(nearest, radius).distance_squared_to(point):
			nearest = place + way
	return nearest

static func are_neighbours(a: Vector2i, b: Vector2i) -> bool:
	return NEIGHBOURS.has(b - a)

## The place that a cursor goes to from another one, or the same one if there is nothing that way.
static func find_next(places: Array[Vector2i], from: Vector2i, way: Vector2) -> Vector2i:
	var best := from
	var best_score := INF
	# Up and down have two neighbours at the same distance. By turns, the cursor goes in a straight line.
	var turn := 0.01 if posmod(from.y, 2) else -0.01
	for place in places:
		var path := to_point(place, 1.0) - to_point(from, 1.0)
		var forward := path.normalized().dot(way)
		if place == from or forward < 0.35:
			continue
		var score := path.length() * (2.0 - forward) - (signf(path.x) * turn if way.x == 0.0 else 0.0)
		if score < best_score:
			best = place
			best_score = score
	return best

static func get_corners(center: Vector2, radius: float) -> PackedVector2Array:
	var corners: PackedVector2Array = []
	for i in 6:
		corners.append(center + Vector2.UP.rotated(TAU / 6.0 * i) * radius)
	return corners

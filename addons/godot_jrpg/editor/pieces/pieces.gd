## The pieces that maps are built with, and where the next one goes. The logic of the dock "Pieces", without the editor.
##
## Every 3D scene or model inside of a folder called [code]pieces[/code] is a piece, in the demo or in the game. The
## folder where it is gives the group: [code]pieces/buildings/house.glb[/code].
@tool
class_name JRPGPieces extends RefCounted

const FOLDER := "/pieces/"
const EXTENSIONS: PackedStringArray = ["tscn", "glb", "gltf"]
## The node of the map that has them.
const CONTAINER := "Pieces"
const OTHERS := "others"
## The first groups. The ones of a game that are not here go after them.
const GROUPS: PackedStringArray = ["paths_and_floors", "on_the_water", "buildings", "walls_and_fences", "nature", "things", "ruins"]
## Pieces that nobody puts in a row: each one is turned and sized a bit differently.
const NATURAL_GROUPS: PackedStringArray = ["nature"]
## Pieces that are put on the water, and not on the ground below it.
const WATER_GROUPS: PackedStringArray = ["on_the_water"]
## In metres. 0 is free.
const GRIDS: Dictionary[String, float] = {"nature": 0.0, "things": 0.25}
const DEFAULT_GRID := 1.0
const MIN_SIZE := 0.85
const MAX_SIZE := 1.2
## Pieces that are nearer than this are in the same place.
const SAME_PLACE := 0.05
## Something taller than this is a wall, a tree or a house, and nothing goes on top of it unless it is wide, like a hill.
const TOP_LIMIT := 2.2
const HILL_SHAPE := 0.6

static func find_pieces() -> Array[Dictionary]:
	var pieces: Array[Dictionary] = []
	for path in JRPGLibrary.find_files(EXTENSIONS):
		if path.contains(FOLDER):
			pieces.append({path = path, title = path.get_file().get_basename().capitalize(), group = get_group(path)})
	pieces.sort_custom(is_before)
	return pieces

static func get_group(path: String) -> String:
	var rest := path.get_slice(FOLDER, 1)
	return rest.get_slice("/", 0) if rest.contains("/") else OTHERS

static func get_group_title(group: String) -> String:
	return group.capitalize().replace(" And ", " and ")

static func is_before(a: Dictionary, b: Dictionary) -> bool:
	if a.group != b.group:
		return get_group_order(a.group) < get_group_order(b.group)
	return JRPGLibrary.is_before(a.path, a.title, b.path, b.title)

static func get_group_order(group: String) -> String:
	var index := GROUPS.find(group)
	return "%03d%s" % [index if index >= 0 else GROUPS.size(), group]

static func get_groups(pieces: Array[Dictionary]) -> PackedStringArray:
	var groups: PackedStringArray = []
	for piece in pieces:
		if not groups.has(piece.group):
			groups.append(piece.group)
	return groups

static func is_natural(group: String) -> bool:
	return NATURAL_GROUPS.has(group)

static func is_on_water(path: String) -> bool:
	return path.contains(FOLDER) and WATER_GROUPS.has(get_group(path))

static func get_grid(group: String) -> float:
	return GRIDS.get(group, DEFAULT_GRID)

# --- Places ---
## What the meshes of a piece fill, without its own position.
static func get_box(piece: Node3D) -> AABB:
	var box := AABB()
	for part: Node in piece.find_children("*", "VisualInstance3D", true, false) + [piece]:
		if part is MeshInstance3D and part.mesh:
			var own: AABB = get_way(part, piece) * part.get_aabb()
			box = own if box.size == Vector3.ZERO else box.merge(own)
	return box

## The transform of a node inside of a piece, which may not be in the tree.
static func get_way(node: Node3D, piece: Node3D) -> Transform3D:
	var way := Transform3D.IDENTITY
	var current: Node = node
	while current != piece and current is Node3D:
		way = current.transform * way
		current = current.get_parent()
	return way

static func snap(point: Vector3, grid: float) -> Vector3:
	return Vector3(snappedf(point.x, grid), point.y, snappedf(point.z, grid)) if grid > 0.0 else point

## How far the next piece of a row goes, along the two sides of this one. The ends of a wall share a post, so it is a bit
## less than its size. With 0, the piece is thin and rows only go along it.
static func get_step(box: AABB, grid: float) -> Vector2:
	if grid <= 0.0:
		return Vector2.ONE * maxf(0.5, maxf(box.size.x, box.size.z) * 0.85)
	var step := Vector2(maxf(grid, floorf((box.size.x + 0.01) / grid) * grid), maxf(grid, floorf((box.size.z + 0.01) / grid) * grid))
	return Vector2(step.x, 0.0) if box.size.z < minf(1.0, box.size.x * 0.5) else step

## The places of a row or a floor that the mouse passed over on its way from a point to another. The first piece of all is
## in [param start], and they are turned [param turn] radians.
static func get_places(start: Vector3, from: Vector3, to: Vector3, turn: float, step: Vector2) -> Array[Vector3]:
	var places: Array[Vector3] = []
	var smallest := minf(step.x, step.y) if step.y > 0.0 else step.x
	var count := maxi(1, ceili(from.distance_to(to) / (smallest * 0.5)))
	for i in count + 1:
		var way := (from.lerp(to, float(i) / count) - start).rotated(Vector3.UP, -turn)
		var cell := Vector3(roundf(way.x / step.x) * step.x, 0.0, roundf(way.z / step.y) * step.y if step.y > 0.0 else 0.0)
		var place := start + cell.rotated(Vector3.UP, turn)
		if not places.any(func(other: Vector3): return other.distance_to(place) < SAME_PLACE):
			places.append(place)
	return places

## Whether something can be put on top of a piece, instead of behind it.
static func can_hold(box: AABB) -> bool:
	return box.size.y < TOP_LIMIT or box.size.y < minf(box.size.x, box.size.z) * HILL_SHAPE

## The same piece is already there, and looks the same.
static func is_taken(container: Node, path: String, place: Transform3D) -> bool:
	for other in container.get_children():
		if other is Node3D and other.scene_file_path == path and other.position.distance_to(place.origin) < SAME_PLACE \
				and other.transform.basis.get_rotation_quaternion().angle_to(place.basis.get_rotation_quaternion()) < 0.05:
			return true
	return false

## The piece of a map that a line from the camera touches first, or null. It looks at the meshes, because grass and paths have
## nothing to collide with.
static func find_piece(container: Node3D, from: Vector3, direction: Vector3) -> Node3D:
	var best: Node3D = null
	var nearest := INF
	for piece in container.get_children():
		if not piece is Node3D:
			continue
		for part: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			var inverse := part.global_transform.affine_inverse()
			var own_from := inverse * from
			var own_direction := (inverse.basis * direction).normalized()
			if part.mesh == null or part.mesh.get_aabb().grow(0.01).intersects_ray(own_from, own_direction) == null:
				continue
			var hit := part.mesh.generate_triangle_mesh().intersect_ray(own_from, own_direction)
			if hit:
				var distance := from.distance_to(part.global_transform * (hit.position as Vector3))
				if distance < nearest:
					nearest = distance
					best = piece
	return best

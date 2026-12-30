## What the panel "Ground" does to a [Ground3D], without the editor: the brushes work on the heights and on the picture of the
## paint, with points in the space of the ground.
@tool
class_name JRPGGround extends RefCounted

## A folder with this name has the looks of a ground, which are the materials for [member Ground3D.material].
const FOLDER := "grounds"
## And the ones of the water are in this one, for [member Ground3D.water_material].
const WATER_FOLDER := "waters"
const DEFAULT_WATER := "res://addons/godot_jrpg/demo/world/waters/lake.tres"
const DEFAULT_LOOK := "res://addons/godot_jrpg/demo/world/grounds/meadow.tres"
## The textures of a look, from the one below to the last one that is painted over it.
const TEXTURES: PackedStringArray = ["albedo_texture", "layer_1", "layer_2", "layer_3"]
const MAX_HEIGHT := 20.0
## Heights are kept in centimetres, so the scene stays small.
const PRECISION := 0.01
const DEFAULT_SIZE := Vector2i(64, 64)
## Something this much below the ground was put there on purpose, and doesn't move with it.
const BURIED := 0.5
## A new ground on a map with its own scenery is a bit below it.
const BELOW := 0.05
## The container of what a map is made of, where a new ground goes too.
const SCENERY := "Scenery"
const RAY_STEP := 0.4
const RAY_LENGTH := 400.0

## The map with a lake. The middle of each one, seen from above.
const RIVER: PackedVector2Array = [Vector2(33, 5), Vector2(14, 2), Vector2(0, 1), Vector2(-9, -1), Vector2(-13, -8), Vector2(-12, -20)]
const LAKE := Vector2(-11, -22)
const LAKE_RADIUS := 13.0
const LAKE_PATH: PackedVector2Array = [Vector2(0, 33), Vector2(0, -6), Vector2(5, -13), Vector2(13, -19), Vector2(12, -33)]
const PIER_PATH: PackedVector2Array = [Vector2(6, -14), Vector2(5, -18)]
## Where each piece of the water goes, and its turn in degrees. The height is the one of the water.
const LAKE_PIECES: Array[Array] = [["stone_bridge", Vector2(0, 1), 0.0], ["pier_steps", Vector2(3, -18), 90.0], ["pier", Vector2(0, -18), 90.0],
		["pier", Vector2(-4, -18), 90.0], ["boat", Vector2(-4.5, -16), 78.0], ["lily_pads", Vector2(-8, -10.5), 0.0], ["lily_pads", Vector2(-16, -12), 130.0]]

static func find(map: Node) -> Ground3D:
	if map == null:
		return null
	var grounds := map.find_children("*", "Ground3D", true, false)
	return grounds[0] if grounds else null

static func create(size: Vector2i = DEFAULT_SIZE, look: String = DEFAULT_LOOK) -> Ground3D:
	var ground := Ground3D.new()
	ground.name = "Ground"
	ground.collision_layer = 1
	ground.collision_mask = 0
	ground.size = size
	ground.material = load(look)
	ground.water_material = load(DEFAULT_WATER)
	return ground

# --- Looks ---
static func find_looks(folder: String = FOLDER) -> PackedStringArray:
	var looks: PackedStringArray = []
	for path in JRPGLibrary.find_files(["tres", "res"]):
		if path.get_base_dir().get_file() == folder and load(path) is ShaderMaterial:
			looks.append(path)
	var order := Array(looks)
	order.sort_custom(func(a: String, b: String): return JRPGLibrary.is_before(a, get_title(a), b, get_title(b)))
	return PackedStringArray(order)

static func get_title(path: String) -> String:
	return path.get_file().get_basename().capitalize()

## A dictionary has [code]title[/code] and [code]texture[/code].
static func get_layers(material: ShaderMaterial) -> Array[Dictionary]:
	var layers: Array[Dictionary] = []
	for name in TEXTURES:
		var texture := material.get_shader_parameter(name) as Texture2D if material else null
		layers.append({title = get_title(texture.resource_path) if texture else "", texture = texture})
	return layers

# --- Brushes ---
## From 1 in the middle of the brush to 0 at its border.
static func get_power(distance: float, radius: float) -> float:
	return 1.0 - smoothstep(0.0, radius, distance)

## One height for each corner, also when the ground was flat.
static func get_all_heights(ground: Ground3D) -> PackedFloat32Array:
	if ground.has_heights():
		return ground.heights.duplicate()
	var heights: PackedFloat32Array = []
	heights.resize(ground.get_corners().x * ground.get_corners().y)
	return heights

## The corners below a brush.
static func get_reach(size: Vector2i, point: Vector3, radius: float) -> Rect2i:
	var middle := Vector2(point.x, point.z) + size / 2.0
	var from := Vector2i((middle - Vector2.ONE * radius).floor())
	var to := Vector2i((middle + Vector2.ONE * radius).ceil())
	return Rect2i(from, to - from + Vector2i.ONE).intersection(Rect2i(Vector2i.ZERO, size + Vector2i.ONE))

## Calls [param change] with each corner of the brush, its height and the power there, and keeps the height that it returns.
## Returns the corners that could change.
static func change_heights(heights: PackedFloat32Array, size: Vector2i, point: Vector3, radius: float, change: Callable) -> Rect2i:
	var reach := get_reach(size, point, radius)
	for z in range(reach.position.y, reach.end.y):
		for x in range(reach.position.x, reach.end.x):
			var power := get_power(Vector2(x - size.x / 2.0 - point.x, z - size.y / 2.0 - point.z).length(), radius)
			if power > 0.0:
				var i := z * (size.x + 1) + x
				heights[i] = clampf(change.call(x, z, heights[i], power), -MAX_HEIGHT, MAX_HEIGHT)
	return reach

## [param amount] is in metres, in the middle of the brush. Less than 0 makes a hole.
static func raise(heights: PackedFloat32Array, size: Vector2i, point: Vector3, radius: float, amount: float) -> Rect2i:
	return change_heights(heights, size, point, radius, func(_x: int, _z: int, height: float, power: float): return height + amount * power)

## Brings the ground to a height. With a [param weight] of 1, the middle of the brush is there at once.
static func flatten(heights: PackedFloat32Array, size: Vector2i, point: Vector3, radius: float, height: float, weight: float) -> Rect2i:
	return change_heights(heights, size, point, radius,
			func(_x: int, _z: int, old: float, power: float): return lerpf(old, height, minf(power * 2.0, 1.0) * weight))

## Brings each corner nearer to the ones around it.
static func smooth(heights: PackedFloat32Array, size: Vector2i, point: Vector3, radius: float, weight: float) -> Rect2i:
	var before := heights.duplicate()
	var middle := func(x: int, z: int, height: float, power: float) -> float:
		var sum := 0.0
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			sum += before[clampi(z + way.y, 0, size.y) * (size.x + 1) + clampi(x + way.x, 0, size.x)]
		return lerpf(height, sum / 4.0, power * weight)
	return change_heights(heights, size, point, radius, middle)

static func round_heights(heights: PackedFloat32Array) -> void:
	for i in heights.size():
		heights[i] = snappedf(heights[i], PRECISION)

## Paints a texture of [constant TEXTURES] over the others. 0 cleans the paint.
static func paint(picture: Image, point: Vector3, radius: float, layer: int, strength: float = 1.0) -> void:
	var middle := Vector2(point.x, point.z) * Ground3D.DETAIL + Vector2(picture.get_size()) / 2.0
	var reach := radius * Ground3D.DETAIL
	var from := Vector2i((middle - Vector2.ONE * reach).floor()).max(Vector2i.ZERO)
	var to := Vector2i((middle + Vector2.ONE * reach).ceil()).min(picture.get_size())
	for y in range(from.y, to.y):
		for x in range(from.x, to.x):
			var distance := (Vector2(x + 0.5, y + 0.5) - middle).length()
			if distance >= reach:
				continue
			# Full almost until the border, so a path has a clear shape.
			var amount := (1.0 - smoothstep(reach * 0.55, reach, distance)) * strength
			var old := picture.get_pixel(x, y)
			var new := Color(minf(old.r, 1.0 - amount), minf(old.g, 1.0 - amount), minf(old.b, 1.0 - amount))
			if layer > 0:
				new[layer - 1] = maxf(old[layer - 1], amount)
			picture.set_pixel(x, y, new)

# --- The map ---
## Where a line from the camera touches the ground, in the space of the ground, or null.
static func find_point(ground: Ground3D, from: Vector3, direction: Vector3) -> Variant:
	var start := ground.to_local(from)
	var way := (ground.global_basis.inverse() * direction).normalized()
	var last := start
	for i in int(RAY_LENGTH / RAY_STEP):
		var point := start + way * RAY_STEP * (i + 1)
		if ground.is_inside(point) and point.y <= ground.get_height(point):
			for j in 8:
				var middle := last.lerp(point, 0.5)
				if middle.y <= ground.get_height(middle):
					point = middle
				else:
					last = middle
			return Vector3(point.x, ground.get_height(point), point.z)
		last = point
	return null

## What stands on the ground and goes up and down with it: the pieces, the events and the places. A dictionary has
## [code]node[/code], [code]point[/code] (in the space of the ground), [code]position[/code], [code]floats[/code] and
## [code]height[/code], the one of the ground now, or of the water for what floats.
static func find_standing(map: Node, ground: Ground3D) -> Array[Dictionary]:
	var standing: Array[Dictionary] = []
	for container in map.get_children():
		if container.get_class() != "Node3D" or container.scene_file_path or container.name == SCENERY or container == ground:
			continue
		for node in container.get_children():
			if not node is Node3D:
				continue
			var point := ground.to_local(node.global_position)
			var floats := JRPGPieces.is_on_water(node.scene_file_path)
			var height := get_surface(ground, point, floats)
			if ground.is_inside(point) and point.y > height - BURIED:
				standing.append({node = node, point = point, position = node.position, height = height, floats = floats})
	return standing

## The height of the ground below a point. For something that [param floats], also the water.
static func get_surface(ground: Ground3D, point: Vector3, floats: bool) -> float:
	var height := ground.get_height(point)
	return maxf(height, ground.water_level) if floats and ground.has_water else height

## Whether some water can be seen.
static func has_wet_ground(ground: Ground3D) -> bool:
	return ground.has_water and (ground.water_level > 0.0 if not ground.has_heights() else Array(ground.heights).min() < ground.water_level)

static func move_standing(standing: Array[Dictionary], ground: Ground3D) -> void:
	for entry in standing:
		entry.node.position = entry.position + Vector3.UP * (get_surface(ground, entry.point, entry.floats) - entry.height)

## The nodes of the flat ground of a new map, which a [Ground3D] takes the place of.
static func find_flat(map: Node) -> Array[Node]:
	var plane := map.get_node_or_null(SCENERY + "/Ground") as MeshInstance3D
	if plane == null or not plane.mesh is PlaneMesh:
		return []
	var nodes: Array[Node] = [plane]
	var floor_shape := map.get_node_or_null(SCENERY + "/Collision/Floor")
	if floor_shape:
		nodes.append(floor_shape)
	return nodes

## Low hills around a path that goes from the south to the north, higher at the border of the map.
static func make_valley(ground: Ground3D, start: Vector3) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.05
	var size := ground.size
	var half := size / 2.0
	var heights := get_all_heights(ground)
	for z in size.y + 1:
		for x in size.x + 1:
			var point := Vector3(x - half.x, 0, z - half.y)
			var far := absf(point.x - get_path_x(point.z, start))
			var border := smoothstep(half.x * 0.55, half.x, maxf(absf(point.x), absf(point.z) * 0.8))
			heights[z * (size.x + 1) + x] = smoothstep(2.0, 12.0, far) * ((noise.get_noise_2d(point.x, point.z) + 0.45) * 2.6 + border * 4.0)
	round_heights(heights)
	ground.heights = heights
	var picture := Image.create_empty(size.x * Ground3D.DETAIL, size.y * Ground3D.DETAIL, false, Image.FORMAT_RGB8)
	for i in size.y * 2 + 1:
		var z := i * 0.5 - half.y
		paint(picture, Vector3(get_path_x(z, start), 0, z), 1.7 + 0.3 * sin(z * 0.9), 1)
	ground.paint = Ground3D.pack_picture(picture)

static func get_path_x(z: float, start: Vector3) -> float:
	return start.x + sin((z - start.z) * 0.13) * 6.0

# --- A map with a lake ---
## A lake that goes on to the north, and a river that leaves it to the east. The map is of [constant DEFAULT_SIZE].
static func make_lake(ground: Ground3D) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.05
	var size := ground.size
	var half := size / 2.0
	var heights := get_all_heights(ground)
	for z in size.y + 1:
		for x in size.x + 1:
			var point := Vector2(x, z) - half
			var border := smoothstep(half.x * 0.6, half.x, absf(point.x))
			var height := smoothstep(2.0, 11.0, get_way_from_path(point)) * ((noise.get_noise_2dv(point) + 0.4) * 2.4 + border * 3.0)
			height = lerpf(-1.7, height, smoothstep(1.0, 4.4, get_way_from(point, RIVER)))
			var from_lake := point.distance_to(LAKE) - LAKE_RADIUS + noise.get_noise_2d(point.x * 2.0, point.y * 2.0) * 3.0
			heights[z * (size.x + 1) + x] = lerpf(-2.6, height, smoothstep(-3.0, 2.5, from_lake))
	round_heights(heights)
	ground.heights = heights
	ground.has_water = true
	var picture := Image.create_empty(size.x * Ground3D.DETAIL, size.y * Ground3D.DETAIL, false, Image.FORMAT_RGB8)
	for y in picture.get_height():
		for x in picture.get_width():
			var point := (Vector2(x, y) + Vector2.ONE * 0.5) / Ground3D.DETAIL - half
			var above := ground.get_height(Vector3(point.x, 0, point.y)) - ground.water_level
			var path := 1.0 - smoothstep(1.0, 1.8, get_way_from_path(point))
			var sand := (1.0 - smoothstep(0.15, 0.4, above)) * (1.0 - path)
			picture.set_pixel(x, y, Color(path, 0.0, sand))
	ground.paint = Ground3D.pack_picture(picture)

static func get_way_from_path(point: Vector2) -> float:
	return minf(get_way_from(point, LAKE_PATH), get_way_from(point, PIER_PATH))

static func get_way_from(point: Vector2, line: PackedVector2Array) -> float:
	var nearest := INF
	for i in line.size() - 1:
		nearest = minf(nearest, point.distance_to(Geometry2D.get_closest_point_to_segment(point, line[i], line[i + 1])))
	return nearest

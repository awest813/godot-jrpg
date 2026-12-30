## The ground of a map, with hills and painted paths. It is shaped in the editor with the panel "Ground", and it makes its
## meshes and what the characters stand on from [member heights] and [member paint].
##
## It is a [code]@tool[/code], unlike the rest of the nodes of the game, because it must be seen while it is shaped. What it
## makes has no owner, so a scene only has the numbers.
@tool
class_name Ground3D extends StaticBody3D

## The mesh is made of squares of this many metres, so only what changes is made again, and only what is seen is drawn.
const CHUNK := 16
## Pixels of the paint in a metre.
const DETAIL := 4
## The layers that are painted over the first one.
const LAYERS := 3
const GROUP := &"ground"
## Water that touches the border of the map goes on for this many metres. It is this deep there, but not at once.
const SEA := 90.0
const SEA_DEPTH := 6.0
const SEA_BEACH := 1.5
## The ways to go along the shore when the water is in front, in degrees.
const SHORE_TURNS: PackedFloat32Array = [25.0, 50.0, 70.0, 88.0]
## How much darker is a place for each metre that is below what is around it, and at most.
const SHADE := 0.5
const MAX_SHADE := 0.35
## With its type, because the editor only knows the value of a constant.
const NOTHING: PackedByteArray = []
const FLAT: PackedFloat32Array = []

## In metres. Its middle is in the position of the node.
@export var size: Vector2i = Vector2i(64, 64):
	set(value):
		size = value.max(Vector2i.ONE)
		remake()
## Its shader is [code]ps2_ground.gdshader[/code], with the textures.
@export var material: ShaderMaterial:
	set(value):
		material = value
		update_material()
## The height of each corner, one per metre: a row goes to +X, and the next one is a metre to +Z. Empty is flat.
@export var heights: PackedFloat32Array = FLAT:
	set(value):
		heights = value
		update_heights()
## A compressed picture. Empty is only the first texture. See [method pack_picture].
@export var paint: PackedByteArray = NOTHING:
	set(value):
		paint = value
		update_paint()
@export_group("Water")
## All the ground below [member water_level] is under water: a lake, a river or the sea.
@export var has_water: bool = false:
	set(value):
		has_water = value
		update_water()
## In metres, from the position of the node.
@export var water_level: float = -0.4:
	set(value):
		water_level = value
		update_water()
## Its shader is [code]ps2_water.gdshader[/code].
@export var water_material: Material:
	set(value):
		water_material = value
		update_water()
## People don't go into the water where it is deeper than this, in metres.
@export var wade_depth: float = 0.5

## By their place, in chunks.
var chunks: Dictionary[Vector2i, MeshInstance3D] = {}
## The water of each chunk.
var waters: Dictionary[Vector2i, MeshInstance3D] = {}
var sea: MeshInstance3D
var shape: CollisionShape3D
## A copy of [member material], with the paint of this ground.
var own_material: ShaderMaterial
var picture: Image
var picture_texture: ImageTexture

func _ready() -> void:
	add_to_group(GROUP)
	remake()

## Everything, from the start.
func remake() -> void:
	if not is_node_ready():
		return
	for chunk: MeshInstance3D in chunks.values():
		chunk.free()
	for water: MeshInstance3D in waters.values():
		water.free()
	chunks.clear()
	waters.clear()
	if shape == null:
		shape = CollisionShape3D.new()
		add_child(shape)
		sea = MeshInstance3D.new()
		sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sea)
	for z in ceili(float(size.y) / CHUNK):
		for x in ceili(float(size.x) / CHUNK):
			var chunk := MeshInstance3D.new()
			chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(chunk)
			chunks[Vector2i(x, z)] = chunk
			var water := MeshInstance3D.new()
			water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(water)
			waters[Vector2i(x, z)] = water
	update_material()
	update_heights()

## Nothing of it is drawn further than this from the camera, in metres. 0 draws all of it.
func set_view_distance(distance: float) -> void:
	var end := distance + CHUNK if distance > 0.0 else 0.0
	for mesh: MeshInstance3D in chunks.values() + waters.values():
		mesh.visibility_range_end = end

# --- Heights ---
func get_corners() -> Vector2i:
	return size + Vector2i.ONE

func has_heights() -> bool:
	return heights.size() == get_corners().x * get_corners().y

## The height of a corner. The ones outside are like the last ones.
func get_corner(x: int, z: int) -> float:
	return heights[clampi(z, 0, size.y) * (size.x + 1) + clampi(x, 0, size.x)] if has_heights() else 0.0

## The height below a point, both in the space of this node.
func get_height(point: Vector3) -> float:
	var x := clampf(point.x + size.x / 2.0, 0.0, size.x)
	var z := clampf(point.z + size.y / 2.0, 0.0, size.y)
	var column := mini(int(x), size.x - 1)
	var row := mini(int(z), size.y - 1)
	x -= column
	z -= row
	var right := get_corner(column + 1, row)
	var near := get_corner(column, row + 1)
	# The two triangles of [method make_mesh].
	if x + z <= 1.0:
		var corner := get_corner(column, row)
		return corner + (right - corner) * x + (near - corner) * z
	var last := get_corner(column + 1, row + 1)
	return last + (near - last) * (1.0 - x) + (right - last) * (1.0 - z)

func is_inside(point: Vector3) -> bool:
	return absf(point.x) <= size.x / 2.0 and absf(point.z) <= size.y / 2.0

func update_heights() -> void:
	if is_node_ready():
		update_meshes(Rect2i(Vector2i.ZERO, get_corners()))
		update_shape()

## Makes the meshes again where these corners changed.
func update_meshes(corners: Rect2i) -> void:
	# The light of a corner depends on the ones around it.
	var area := corners.grow(2)
	for place: Vector2i in chunks:
		if area.intersects(Rect2i(place * CHUNK, Vector2i.ONE * (CHUNK + 1))):
			chunks[place].mesh = make_mesh(place * CHUNK)
			waters[place].mesh = make_water(place * CHUNK)
	if not Rect2i(Vector2i.ONE, size - Vector2i.ONE).encloses(corners):
		sea.mesh = make_sea()

func make_mesh(from: Vector2i) -> ArrayMesh:
	var to := (from + Vector2i.ONE * CHUNK).min(size)
	var columns := to.x - from.x + 1
	var count := columns * (to.y - from.y + 1)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	vertices.resize(count)
	normals.resize(count)
	colors.resize(count)
	uvs.resize(count)
	var middle := size / 2.0
	var i := 0
	for z in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var height := get_corner(x, z)
			var west := get_corner(x - 1, z)
			var east := get_corner(x + 1, z)
			var north := get_corner(x, z - 1)
			var south := get_corner(x, z + 1)
			vertices[i] = Vector3(x - middle.x, height, z - middle.y)
			normals[i] = Vector3(west - east, 2.0, north - south).normalized()
			var depth := (west + east + north + south) / 4.0 - height
			var light := 1.0 - clampf(depth * SHADE, 0.0, MAX_SHADE)
			colors[i] = Color(light, light, light)
			uvs[i] = Vector2(float(x) / size.x, float(z) / size.y)
			i += 1
	var indices := PackedInt32Array()
	for z in to.y - from.y:
		for x in columns - 1:
			var corner := z * columns + x
			indices.append_array([corner, corner + 1, corner + columns, corner + 1, corner + columns + 1, corner + columns])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, own_material)
	return mesh

func update_shape() -> void:
	var map := HeightMapShape3D.new()
	map.map_width = size.x + 1
	map.map_depth = size.y + 1
	if has_heights():
		map.map_data = heights
	shape.shape = map

# --- Paint ---
func update_material() -> void:
	if not is_node_ready():
		return
	own_material = material.duplicate() if material else null
	for chunk: MeshInstance3D in chunks.values():
		if chunk.mesh:
			chunk.mesh.surface_set_material(0, own_material)
	update_paint()

func update_paint() -> void:
	if not is_node_ready():
		return
	picture = read_paint()
	picture_texture = ImageTexture.create_from_image(picture)
	if own_material:
		own_material.set_shader_parameter("paint_texture", picture_texture)
	update_wetness()

## The picture in [member paint].
func read_paint() -> Image:
	var pixels := size * DETAIL
	var length := pixels.x * pixels.y * LAYERS
	var data := paint.decompress(length, FileAccess.COMPRESSION_ZSTD) if paint else PackedByteArray()
	if data.size() != length:
		data.resize(length)
		data.fill(0)
	return Image.create_from_data(pixels.x, pixels.y, false, Image.FORMAT_RGB8, data)

## Shows what was painted in [member picture].
func show_picture() -> void:
	picture_texture.update(picture)

## What [member paint] has to be to keep a picture.
static func pack_picture(image: Image) -> PackedByteArray:
	return image.get_data().compress(FileAccess.COMPRESSION_ZSTD)

# --- Water ---
func update_water() -> void:
	if not is_node_ready():
		return
	for place: Vector2i in waters:
		waters[place].mesh = make_water(place * CHUNK)
	sea.mesh = make_sea()
	update_wetness()

func update_wetness() -> void:
	if own_material:
		own_material.set_shader_parameter("water_level", global_position.y + water_level if has_water and is_inside_tree() else -1000.0)

## The water over a chunk, or null when all of it is dry. The UV has the depth, for the shader.
func make_water(from: Vector2i) -> ArrayMesh:
	if not has_water or not has_heights() and water_level <= 0.0:
		return null
	var to := (from + Vector2i.ONE * CHUNK).min(size)
	if is_dry(from, to):
		return null
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	var is_empty := true
	for z in range(from.y, to.y):
		for x in range(from.x, to.x):
			var depths: Array[float] = [get_depth(x, z), get_depth(x + 1, z), get_depth(x + 1, z + 1), get_depth(x, z + 1)]
			if depths.max() <= 0.0:
				continue
			is_empty = false
			var corners: Array[Vector3] = [get_water_point(x, z), get_water_point(x + 1, z), get_water_point(x + 1, z + 1), get_water_point(x, z + 1)]
			# The same two triangles as the ground, or the shore would not be where it is seen.
			for i: int in [0, 1, 3, 1, 2, 3]:
				tool.set_uv(Vector2(depths[i], 0.0))
				tool.add_vertex(corners[i])
	if is_empty:
		return null
	tool.index()
	var mesh := tool.commit()
	mesh.surface_set_material(0, water_material)
	return mesh

func is_dry(from: Vector2i, to: Vector2i) -> bool:
	for z in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			if get_depth(x, z) > 0.0:
				return false
	return true

## The water outside of the map, on each side where the water touches the border. It opens like a fan, so nobody sees its end.
func make_sea() -> ArrayMesh:
	if not has_water:
		return null
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	var is_empty := true
	for way: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var along := Vector2i(-way.y, way.x)
		var length := size.x if way.x == 0 else size.y
		# The first corner of the side, when it goes to the right as seen from inside.
		var first := Vector2i(size.x if way.x > 0 or along.x < 0 else 0, size.y if way.y > 0 or along.y < 0 else 0)
		var corners := range(length + 1).map(func(i: int): return first + along * i)
		if corners.all(func(corner: Vector2i): return get_depth(corner.x, corner.y) <= 0.0):
			continue
		is_empty = false
		for i in length:
			var points: Array[Vector3] = []
			var depths: Array[float] = []
			for corner: Vector2i in [corners[i], corners[i + 1]]:
				var point := get_water_point(corner.x, corner.y)
				var outside := Vector3(point.x / (size.x / 2.0), 0.0, point.z / (size.y / 2.0))
				var depth := get_depth(corner.x, corner.y)
				# Deep soon, because there is no ground below it.
				points.append_array([point, point + outside * SEA_BEACH, point + outside * SEA])
				depths.append_array([depth if depth > 0.0 else SEA_DEPTH, SEA_DEPTH, SEA_DEPTH])
			for j: int in [0, 1, 3, 1, 4, 3, 1, 2, 4, 2, 5, 4]:
				tool.set_uv(Vector2(depths[j], 0.0))
				tool.add_vertex(points[j])
	if is_empty:
		return null
	tool.index()
	var mesh := tool.commit()
	mesh.surface_set_material(0, water_material)
	return mesh

## Less than 0 is above the water.
func get_depth(x: int, z: int) -> float:
	return water_level - get_corner(x, z)

func get_water_point(x: int, z: int) -> Vector3:
	return Vector3(x - size.x / 2.0, water_level, z - size.y / 2.0)

## The ground of the map that a node is in, or null.
static func find_for(node: Node) -> Ground3D:
	return node.get_tree().get_first_node_in_group(GROUP) as Ground3D

## How far below the water a global point is. 0 when it isn't.
func get_depth_of(point: Vector3) -> float:
	var place := to_local(point)
	return maxf(water_level - place.y, 0.0) if has_water and is_inside(place) else 0.0

## Whether who stands there would be in deep water. On a bridge or a rock nobody is.
func is_deep_at(point: Vector3) -> bool:
	if not has_water:
		return false
	var place := to_local(point)
	var bottom := water_level - wade_depth
	if not is_inside(place) or get_height(place) >= bottom:
		return false
	var end := to_global(Vector3(place.x, bottom, place.z))
	var query := PhysicsRayQueryParameters3D.create(Vector3(point.x, maxf(point.y, end.y) + 0.5, point.z), end, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

## Turns a movement along the shore, so nobody walks into deep water. [param reach] is how far in front the water is looked
## for, in metres.
func keep_dry(point: Vector3, movement: Vector3, reach: float) -> Vector3:
	var way := Vector3(movement.x, 0.0, movement.z)
	# Who is already in it can leave.
	if not has_water or way.is_zero_approx() or not is_deep_at(point + way.normalized() * reach) or is_deep_at(point):
		return movement
	for turn in SHORE_TURNS:
		for side: float in [1.0, -1.0]:
			var other := way.rotated(Vector3.UP, deg_to_rad(turn) * side)
			if not is_deep_at(point + other.normalized() * reach):
				other *= cos(deg_to_rad(turn))
				return Vector3(other.x, movement.y, other.z)
	return Vector3(0.0, movement.y, 0.0)

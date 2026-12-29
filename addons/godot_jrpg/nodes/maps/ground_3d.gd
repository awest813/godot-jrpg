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

## By their place, in chunks.
var chunks: Dictionary[Vector2i, MeshInstance3D] = {}
var shape: CollisionShape3D
## A copy of [member material], with the paint of this ground.
var own_material: ShaderMaterial
var picture: Image
var picture_texture: ImageTexture

func _ready() -> void:
	remake()

## Everything, from the start.
func remake() -> void:
	if not is_node_ready():
		return
	for chunk: MeshInstance3D in chunks.values():
		chunk.free()
	chunks.clear()
	if shape == null:
		shape = CollisionShape3D.new()
		add_child(shape)
	for z in ceili(float(size.y) / CHUNK):
		for x in ceili(float(size.x) / CHUNK):
			var chunk := MeshInstance3D.new()
			chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(chunk)
			chunks[Vector2i(x, z)] = chunk
	update_material()
	update_heights()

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
	var pixels := size * DETAIL
	var length := pixels.x * pixels.y * LAYERS
	var data := paint.decompress(length, FileAccess.COMPRESSION_ZSTD) if paint else PackedByteArray()
	if data.size() != length:
		data.resize(length)
		data.fill(0)
	picture = Image.create_from_data(pixels.x, pixels.y, false, Image.FORMAT_RGB8, data)
	picture_texture = ImageTexture.create_from_image(picture)
	if own_material:
		own_material.set_shader_parameter("paint_texture", picture_texture)

## Shows what was painted in [member picture].
func show_picture() -> void:
	picture_texture.update(picture)

## What [member paint] has to be to keep a picture.
static func pack_picture(image: Image) -> PackedByteArray:
	return image.get_data().compress(FileAccess.COMPRESSION_ZSTD)

## Draws the picture of a [WorldMap] from its map, and finds the places in it. The Database shows it.
@tool
class_name JRPGWorld extends RefCounted

## Pixels in a metre. A big map has fewer, up to the longest side.
const DETAIL := 2.0
const LONGEST := 768
const PAPER := Color(0.87, 0.78, 0.58)
## How much of the paper is seen through the colours.
const OLD := 0.3
const DEEP := Color(0.27, 0.42, 0.52)
const SHALLOW := Color(0.5, 0.66, 0.66)
const SHORE := Color(0.3, 0.24, 0.18)
const TREE := Color(0.2, 0.33, 0.17)
const TREE_LIGHT := Color(0.36, 0.5, 0.25)
const ROOF := Color(0.55, 0.28, 0.2)
const FLOOR := Color(0.66, 0.56, 0.42)
## Where the sun of the picture is.
const SUN := Vector3(-0.55, 0.65, -0.52)
const SIDE := 1.0
## A piece of nature that is higher than this is a tree, in metres.
const TREE_HEIGHT := 4.0
## Lower than this is only a stain on the water or on the ground.
const FLAT := 0.2

## The colours of the ground, its hills and its water, with the woods, the houses and the bridges. Null without a
## [Ground3D].
static func draw_picture(map: Node) -> Image:
	var ground := JRPGGround.find(map)
	if ground == null:
		return null
	var scale := minf(DETAIL, float(LONGEST) / maxi(ground.size.x, ground.size.y))
	var image := Image.create_empty(int(ground.size.x * scale), int(ground.size.y * scale), false, Image.FORMAT_RGB8)
	var paint := ground.read_paint()
	paint.resize(image.get_width(), image.get_height(), Image.INTERPOLATE_BILINEAR)
	var colors := get_colors(ground.material)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	for y in image.get_height():
		for x in image.get_width():
			var point := Vector3((x + 0.5) / scale - ground.size.x / 2.0, 0.0, (y + 0.5) / scale - ground.size.y / 2.0)
			var color := get_color(ground, point, paint.get_pixel(x, y), colors)
			color = color.lerp(PAPER, OLD) * (1.0 + noise.get_noise_2d(x, y) * 0.12)
			image.set_pixel(x, y, color)
	draw_pieces(image, map, ground, scale)
	return image

static func get_color(ground: Ground3D, point: Vector3, paint: Color, colors: Array[Color]) -> Color:
	var height := ground.get_height(point)
	var depth := ground.water_level - height if ground.has_water else -1.0
	if depth > 0.0:
		return SHORE.lerp(SHALLOW, smoothstep(0.0, 0.25, depth)).lerp(DEEP, smoothstep(0.4, 2.2, depth))
	var way := Vector3(ground.get_height(point + Vector3.LEFT * SIDE) - ground.get_height(point + Vector3.RIGHT * SIDE), SIDE * 2.0,
			ground.get_height(point + Vector3.FORWARD * SIDE) - ground.get_height(point + Vector3.BACK * SIDE)).normalized()
	var color := colors[0].lerp(colors[1], paint.r).lerp(colors[2], paint.g).lerp(colors[3], paint.b)
	color = color.lerp(colors[4], smoothstep(0.2, 0.35, 1.0 - way.y))
	return color * clampf(0.45 + 0.85 * way.dot(SUN), 0.4, 1.25)

## The average of each texture, and the one of the cliffs.
static func get_colors(material: ShaderMaterial) -> Array[Color]:
	var colors: Array[Color] = []
	for parameter in JRPGGround.TEXTURES + PackedStringArray(["cliff_texture"]):
		var texture := material.get_shader_parameter(parameter) as Texture2D if material else null
		var picture := texture.get_image() if texture else null
		if picture == null:
			colors.append(Color(0.5, 0.55, 0.35))
			continue
		if picture.is_compressed():
			picture.decompress()
		picture.resize(1, 1, Image.INTERPOLATE_TRILINEAR if picture.has_mipmaps() else Image.INTERPOLATE_LANCZOS)
		colors.append(picture.get_pixel(0, 0) * 1.5)
	return colors

## The ones further to the south go over the others, as they are seen from there.
static func draw_pieces(image: Image, map: Node, ground: Ground3D, scale: float) -> void:
	var container := map.get_node_or_null(JRPGPieces.CONTAINER)
	var pieces := container.get_children().filter(func(piece: Node): return piece is Node3D) if container else []
	pieces.sort_custom(func(a: Node3D, b: Node3D): return a.position.z < b.position.z)
	var boxes: Dictionary[String, AABB] = {}
	for piece: Node3D in pieces:
		if not boxes.has(piece.scene_file_path):
			boxes[piece.scene_file_path] = JRPGPieces.get_box(piece)
		var box := boxes[piece.scene_file_path]
		var at := (Vector2(piece.position.x, piece.position.z) + ground.size / 2.0) * scale
		match JRPGPieces.get_group(piece.scene_file_path):
			"nature":
				if box.end.y > TREE_HEIGHT:
					var radius := maxf(box.size.x * 0.36 * piece.scale.x * scale, 1.5)
					draw_circle(image, at + Vector2(0.6, 0.8), radius, SHORE, 0.6)
					draw_circle(image, at, radius, TREE, 1.0)
					draw_circle(image, at - Vector2.ONE * radius * 0.3, radius * 0.5, TREE_LIGHT, 0.9)
			"buildings", "walls_and_fences":
				draw_box(image, piece.transform, box, ground, scale, ROOF if box.size.z > 1.5 else SHORE)
			"on_the_water", "paths_and_floors" when box.size.y > FLAT:
				draw_box(image, piece.transform, box, ground, scale, FLOOR)

static func draw_circle(image: Image, at: Vector2, radius: float, color: Color, strength: float) -> void:
	var reach := Rect2i(Vector2i((at - Vector2.ONE * radius).floor()), Vector2i.ONE * (ceili(radius * 2.0) + 2)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	for y in range(reach.position.y, reach.end.y):
		for x in range(reach.position.x, reach.end.x):
			var weight := clampf(radius - Vector2(x + 0.5, y + 0.5).distance_to(at) + 0.5, 0.0, 1.0)
			image.set_pixel(x, y, image.get_pixel(x, y).lerp(color, weight * strength))

static func draw_box(image: Image, place: Transform3D, box: AABB, ground: Ground3D, scale: float, color: Color) -> void:
	var around := place * box
	var from := Vector2i(((Vector2(around.position.x, around.position.z) + ground.size / 2.0) * scale).floor())
	var to := Vector2i(((Vector2(around.end.x, around.end.z) + ground.size / 2.0) * scale).ceil())
	var back := place.affine_inverse()
	for y in range(maxi(from.y, 0), mini(to.y, image.get_height())):
		for x in range(maxi(from.x, 0), mini(to.x, image.get_width())):
			var point := back * Vector3((x + 0.5) / scale - ground.size.x / 2.0, place.origin.y, (y + 0.5) / scale - ground.size.y / 2.0)
			var middle := box.get_center()
			if absf(point.x - middle.x) <= box.size.x / 2.0 and absf(point.z - middle.z) <= maxf(box.size.z / 2.0, 0.5):
				image.set_pixel(x, y, color * (1.0 if point.z < middle.z else 0.8))

static func get_area(map: Node) -> Rect2:
	var ground := JRPGGround.find(map)
	return Rect2(Vector2(ground.position.x, ground.position.z) - ground.size / 2.0, ground.size) if ground else Rect2()

## The exits of the map that lead to a place which the world map doesn't have, and the regions with a name.
static func find_new_places(world: Resource, map: Node3D) -> Array[Resource]:
	var found: Array[Resource] = []
	var is_there := func(property: String, value: String) -> bool:
		return (Array(world.get("places")) + found).any(func(place: Resource): return place and (ResourceUID.ensure_path(place.get("map")) if property == "map" else place.get(property)) == value)
	for node: Node3D in map.find_children("*", "Area3D", true, false):
		var at := JRPGWorld.get_place_of(map, node)
		if JRPGLibrary.is_a(node, &"MapExit3D"):
			var target: String = ResourceUID.ensure_path(node.get("target_map"))
			if target and not is_there.call("map", target):
				found.append(make_place(get_map_name(target), at, WorldPlace.Kind.TOWN, target))
		elif JRPGLibrary.is_a(node, &"EncounterZone3D") and node.get("display_name") and not is_there.call("display_name", node.get("display_name")):
			found.append(make_place(node.get("display_name"), at, WorldPlace.Kind.REGION))
	return found

static func make_place(title: String, at: Vector2, kind: int, map_path: String = "") -> Resource:
	var place := JRPGLibrary.create(&"WorldPlace")
	place.set("display_name", title)
	place.set("position", at.round())
	place.set("kind", kind)
	place.set("map", map_path)
	return place

## Without the tree, which the map of an editor may not be in.
static func get_place_of(map: Node3D, node: Node3D) -> Vector2:
	var place := JRPGPieces.get_way(node, map)
	return Vector2(place.origin.x, place.origin.z)

static func get_map_name(path: String) -> String:
	var title := ""
	if ResourceLoader.exists(path):
		var map := (load(path) as PackedScene).instantiate()
		title = str(map.get("display_name")) if map.get("display_name") else ""
		map.free()
	return title if title else path.get_file().get_basename().capitalize()

static func to_places(places: Array) -> Array:
	return Array(places, TYPE_OBJECT, &"Resource", JRPGLibrary.get_script_of(&"WorldPlace"))

## Makes a file with the picture next to the world map. It isn't an image file, so Godot doesn't have to import it.
static func save_picture(image: Image, path: String) -> Texture2D:
	var texture := PortableCompressedTexture2D.new()
	# Without it, only the editor would save the image.
	texture.keep_compressed_buffer = true
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	ResourceSaver.save(texture, path)
	texture.take_over_path(path)
	return texture

static func get_picture_path(world_path: String) -> String:
	return world_path.get_basename() + "_picture.res"

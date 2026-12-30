## Draws the pieces that a map has many times, like trees and grass, all at once, so a wood costs almost nothing. It also
## leaves out what is too far to be seen. A [Map3D] makes it, and the pieces keep their places and their collisions.
class_name PieceBatches extends Node3D

const GROUP := &"piece_batches"
## The node of a map with the pieces of the editor.
const CONTAINER := "Pieces"
const EXTENSIONS: PackedStringArray = ["glb", "gltf"]
## In metres. What is in the same square is drawn together.
const CELL := 32.0
## Fewer of the same are left alone.
const FEWEST := 4
## Something lower than this is only seen from near, in metres.
const SMALL := 1.3
const SMALL_DISTANCE := 48.0
## The part of the fog that hides everything.
const FULL_FOG := 0.99

var map: Map3D
## How far the camera sees, or 0 if there is no end.
var view_distance: float = 0.0
var detail: float = 1.0
## The ones of the small things.
var small: Array[MultiMeshInstance3D] = []

func _init(_map: Map3D) -> void:
	map = _map
	name = "PieceBatches"

func _ready() -> void:
	add_to_group(GROUP)
	view_distance = find_view_distance()
	var quality := map.get_node_or_null("GraphicsQuality") as GraphicsQuality
	if quality and quality.preset:
		detail = quality.preset.detail_distance
	make()
	var ground := Ground3D.find_for(self)
	if ground and map.is_ancestor_of(ground):
		ground.set_view_distance(view_distance)

## Where the fog hides everything. What is behind it doesn't have to be drawn.
func find_view_distance() -> float:
	var worlds := map.find_children("*", "WorldEnvironment", true, false)
	var environment := (worlds[0] as WorldEnvironment).environment if worlds else null
	if environment and environment.fog_enabled and environment.fog_mode == Environment.FOG_MODE_DEPTH and environment.fog_density >= FULL_FOG:
		return environment.fog_depth_end
	return 0.0

func make() -> void:
	var container := map.get_node_or_null(CONTAINER)
	if container == null:
		return
	var pieces: Dictionary[String, Array] = {}
	for piece in container.get_children():
		if is_simple(piece):
			pieces.get_or_add(piece.scene_file_path, []).append(piece)
	for path in pieces:
		if pieces[path].size() >= FEWEST:
			batch(pieces[path])

## Only what is there to be seen. A piece with a script or an animation stays as it is.
func is_simple(piece: Node) -> bool:
	return piece is Node3D and piece.visible and piece.get_script() == null and EXTENSIONS.has(piece.scene_file_path.get_extension()) \
			and piece.find_children("*", "AnimationPlayer", true, false).is_empty()

func batch(pieces: Array) -> void:
	# By mesh and square, the places.
	var places: Dictionary[Array, Array] = {}
	for piece: Node3D in pieces:
		for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh == null or mesh.material_override or not mesh.visible:
				continue
			var place := global_transform.affine_inverse() * mesh.global_transform
			var cell := Vector2i((Vector2(place.origin.x, place.origin.z) / CELL).floor())
			places.get_or_add([mesh.mesh, cell], []).append(place)
			mesh.queue_free()
	for key in places:
		add_batch(key[0], key[1], places[key])

func add_batch(mesh: Mesh, cell: Vector2i, places: Array) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = places.size()
	var middle := Vector3((cell.x + 0.5) * CELL, 0.0, (cell.y + 0.5) * CELL)
	for i in places.size():
		many.set_instance_transform(i, Transform3D(places[i].basis, places[i].origin - middle))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = many
	instance.position = middle
	add_child(instance)
	if mesh.get_aabb().size.y < SMALL:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		small.append(instance)
		instance.visibility_range_end = SMALL_DISTANCE * detail + CELL / 2.0
	elif view_distance > 0.0:
		instance.visibility_range_end = view_distance + CELL * 0.7

## A [GraphicsQuality] calls it.
func set_detail(value: float) -> void:
	detail = value
	for instance in small:
		instance.visibility_range_end = SMALL_DISTANCE * detail + CELL / 2.0

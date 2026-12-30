## Takes the picture of a [Map3D] from above, once, for the [CornerMap]: what it is built of, without the people.
class_name MapCamera extends SubViewport

## Only what is in the picture is on it, and on the ones that it had. The last one of Godot.
const LAYER := 1 << 19
## Around the events and the places of a map without a [Ground3D], in metres.
const MARGIN := 16.0
const PIXELS_IN_METRE := 8.0
const LONGEST := 1024
const HEIGHT := 100.0

var area: Rect2
var camera: Camera3D

func _init(map: Map3D) -> void:
	name = "MapCamera"
	area = find_area(map)
	size = Vector2i(area.size * minf(PIXELS_IN_METRE, LONGEST / maxf(area.size.x, area.size.y))).max(Vector2i.ONE)
	transparent_bg = true
	# The same at any time of the day.
	debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	positional_shadow_atlas_size = 0
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = area.size.y
	camera.cull_mask = LAYER
	camera.environment = Environment.new()
	camera.rotation.x = -PI / 2.0
	var top := map.map_ceiling if map.map_ceiling > 0.0 else HEIGHT
	camera.position = Vector3(area.get_center().x, top, area.get_center().y)
	camera.near = 0.05
	camera.far = top + HEIGHT
	add_child(camera)
	mark_scenery(map)

## Again after a battle, which takes the map out of the tree.
func _enter_tree() -> void:
	render_target_update_mode = SubViewport.UPDATE_ONCE

## Characters and events aren't in the picture: they move, or they have their own mark.
static func mark_scenery(node: Node) -> void:
	for child in node.get_children():
		if child is MapEvent3D or child is CharacterVisual3D or child is FieldPlayer3D or child is Sprite3D or child is Label3D or child is GPUParticles3D or child is CPUParticles3D:
			continue
		if child is GeometryInstance3D:
			child.layers |= LAYER
		mark_scenery(child)

## In metres, X and Z: the ground, or else what is around the events and the places.
static func find_area(map: Map3D) -> Rect2:
	var ground := Ground3D.find_for(map)
	if ground and map.is_ancestor_of(ground):
		return Rect2(Vector2(ground.global_position.x, ground.global_position.z) - ground.size / 2.0, ground.size)
	var found: Array[Vector2] = []
	for node: Node3D in map.find_children("*", "Marker3D", true, false) + map.find_children("*", "Area3D", true, false):
		if node is MapEvent3D or node.get_parent() is not CollisionObject3D and node is Marker3D:
			found.append(Vector2(node.global_position.x, node.global_position.z))
	var around := Rect2(found[0] if found else Vector2.ZERO, Vector2.ZERO)
	for point in found:
		around = around.expand(point)
	return around.grow(MARGIN)

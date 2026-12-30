## A part of a map with its own random battles, like tall grass. Without a table, it is a safe place.
## Where two of them overlap, the one with the highest [member Area3D.priority] counts.
##
## With a name it is a region of a big map, and the name is shown when the player enters.
class_name EncounterZone3D extends Area3D

@export var display_name: String
@export var encounters: EncounterTable

func _ready() -> void:
	add_to_group("encounter_zone")
	collision_layer = 0
	collision_mask = MapEvent3D.CHARACTER_LAYER

## Whether a global point is in it. The height only counts for spheres and boxes.
func has_point(point: Vector3) -> bool:
	for node: CollisionShape3D in find_children("*", "CollisionShape3D", false, true):
		var place := node.to_local(point)
		if node.shape is BoxShape3D and AABB(-node.shape.size / 2.0, node.shape.size).has_point(place) \
				or node.shape is SphereShape3D and place.length() <= node.shape.radius \
				or node.shape is CylinderShape3D and Vector2(place.x, place.z).length() <= node.shape.radius:
			return true
	return false

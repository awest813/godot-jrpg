## Finds the place of the ground below the mouse in the 3D view.
@tool
extends RefCounted

const MAX_WALLS := 24

## Where the mouse touches the scenery, or the height 0 if there is none. Null if it points to the sky. It goes through the
## [param ignored] bodies.
static func find(camera: Camera3D, at: Vector2, ignored: Array[RID] = []) -> Variant:
	var from := camera.project_ray_origin(at)
	var direction := camera.project_ray_normal(at)
	var space := (EditorInterface.get_edited_scene_root() as Node3D).get_world_3d().direct_space_state
	var start := from
	# Goes through the walls, which can be invisible, until it finds a floor.
	for i in MAX_WALLS:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(start, from + direction * 500.0, 1, ignored))
		if hit.is_empty():
			break
		if hit.normal.y > 0.5:
			return hit.position
		start = hit.position + direction * 0.05
	return Plane(Vector3.UP).intersects_ray(from, direction)

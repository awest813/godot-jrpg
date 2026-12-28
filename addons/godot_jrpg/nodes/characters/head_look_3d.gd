## Turns the head of a character to something, on top of its animation. See [method CharacterVisual3D.look_at_node].
class_name HeadLook3D extends SkeletonModifier3D

## In radians. The head doesn't turn more than this.
const MAX_YAW := 1.1
const MAX_PITCH := 0.45
## Farther to the back than this, it doesn't try.
const GIVE_UP := 1.9
const SPEED := 6.0

var visual: CharacterVisual3D
var bone: int = -1
var target: Node3D
## Where the head looks now: to the side, and up.
var angles := Vector2.ZERO

func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or bone < 0:
		return
	var pose := skeleton.get_bone_global_pose(bone)
	angles = angles.lerp(get_goal(skeleton.global_transform * pose.origin), 1.0 - exp(-SPEED * delta))
	if target == null and angles.length() < 0.01:
		angles = Vector2.ZERO
		active = false
		return
	# The model looks to +Z, and the skeleton can be turned inside it.
	var to_skeleton := skeleton.global_basis.orthonormalized().inverse() * visual.global_basis.orthonormalized()
	var turn := Basis(Vector3.UP, angles.x) * Basis(Vector3.RIGHT, -angles.y)
	pose.basis = to_skeleton * turn * to_skeleton.inverse() * pose.basis
	skeleton.set_bone_global_pose(bone, pose)

func get_goal(head: Vector3) -> Vector2:
	if not is_instance_valid(target) or not target.is_inside_tree():
		target = null
		return Vector2.ZERO
	var other := CharacterMover.get_visual(target)
	var point := target.global_position + Vector3.UP * (other.height * 0.8 if other else 0.0)
	var way := visual.global_basis.orthonormalized().inverse() * (point - head)
	var yaw := atan2(way.x, way.z)
	if absf(yaw) > GIVE_UP:
		return Vector2.ZERO
	return Vector2(clampf(yaw, -MAX_YAW, MAX_YAW), clampf(atan2(way.y, Vector2(way.x, way.z).length()), -MAX_PITCH, MAX_PITCH))

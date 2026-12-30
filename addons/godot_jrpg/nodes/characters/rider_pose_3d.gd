## Sits a character on a [Mount], over its animation: the legs to both sides and the hands on the reins. So nobody needs
## an animation for it. See [method CharacterVisual3D.set_riding].
class_name RiderPose3D extends SkeletonModifier3D

## Where each bone points, for a model that looks to +Z: outwards, up and ahead. The names are the ones of the
## left side, without its ending.
const POSE: Dictionary[String, Vector3] = {
	"upperleg": Vector3(0.9, -0.42, 0.25),
	"lowerleg": Vector3(0.22, -1.0, -0.1),
	"foot": Vector3(0.3, -0.45, 1.0),
	"upperarm": Vector3(0.28, -0.8, 0.55),
	"lowerarm": Vector3(-0.35, -0.05, 1.0),
}
const SIDES: Dictionary[String, float] = {".l": 1.0, ".r": -1.0}

var visual: CharacterVisual3D

static func can_pose(skeleton: Skeleton3D) -> bool:
	return skeleton.find_bone("upperleg.l") >= 0 and skeleton.find_bone("upperleg.r") >= 0

func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	# The skeleton can be turned inside the model.
	var to_skeleton := skeleton.global_basis.orthonormalized().inverse() * visual.global_basis.orthonormalized()
	for side in SIDES:
		for bone_name in POSE:
			var bone := skeleton.find_bone(bone_name + side)
			if bone < 0:
				continue
			var goal: Vector3 = POSE[bone_name]
			goal.x *= SIDES[side]
			var pose := skeleton.get_bone_global_pose(bone)
			# Bones go along +Y.
			var now := pose.basis.y.normalized()
			pose.basis = Basis(Quaternion(now, (to_skeleton * goal).normalized())) * pose.basis
			skeleton.set_bone_global_pose(bone, pose)

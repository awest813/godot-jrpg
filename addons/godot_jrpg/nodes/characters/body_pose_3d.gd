## Bends the back and the head of a character, on top of its animation: someone tired, someone who sleeps on their
## feet, and the small nods of who is talking. So no model needs animations for it.
## See [method CharacterVisual3D.set_slump] and [method CharacterVisual3D.nod].
class_name BodyPose3D extends SkeletonModifier3D

## How far each bone bends with a slump of 1, in radians. The names are the ones of the rig.
const BENDS: Dictionary[StringName, float] = {&"spine": 0.26, &"chest": 0.12}
const HEAD_BEND := 0.36
## How fast it changes. Higher is faster.
const SPEED := 5.0
## Breathing of who is tired: how much of the slump it is, and radians per second.
const BREATH := 0.14
const BREATH_SPEED := 3.2
## A nod: how far, in radians, and how fast it goes away.
const NOD := 0.13
const NOD_SPEED := 9.0
## The body moves a bit to the side while they talk, in radians.
const SWAY := 0.05

var visual: CharacterVisual3D
## What it goes to, and where it is: 0 is upright, 1 is asleep.
var goal: float = 0.0
var slump: float = 0.0
var nod_goal: float = 0.0
var nod_angle: float = 0.0
var sway_goal: float = 0.0
var sway: float = 0.0
var side: float = 1.0
var time: float = 0.0

func nod() -> void:
	nod_goal = NOD
	side = -side
	sway_goal = SWAY * side
	active = true

func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	time += delta
	slump = lerpf(slump, goal, 1.0 - exp(-SPEED * delta))
	nod_goal = move_toward(nod_goal, 0.0, delta * NOD * 6.0)
	sway_goal = move_toward(sway_goal, 0.0, delta * SWAY)
	nod_angle = lerpf(nod_angle, nod_goal, 1.0 - exp(-NOD_SPEED * delta))
	sway = lerpf(sway, sway_goal, 1.0 - exp(-SPEED * delta))
	if goal == 0.0 and slump < 0.005 and nod_angle < 0.002 and absf(sway) < 0.002:
		slump = 0.0
		active = false
		return
	var amount := slump * (1.0 + BREATH * sin(time * BREATH_SPEED))
	# The skeleton can be turned inside the model, which looks to +Z.
	var to_skeleton := skeleton.global_basis.orthonormalized().inverse() * visual.global_basis.orthonormalized()
	for bone in BENDS:
		bend(skeleton, skeleton.find_bone(bone), to_skeleton, BENDS[bone] * amount, sway / BENDS.size())
	bend(skeleton, skeleton.find_bone(visual.head_bone), to_skeleton, HEAD_BEND * amount + nod_angle, sway)

func bend(skeleton: Skeleton3D, bone: int, to_skeleton: Basis, forward: float, sideways: float) -> void:
	if bone < 0:
		return
	var pose := skeleton.get_bone_global_pose(bone)
	var turn := Basis(Vector3.RIGHT, forward) * Basis(Vector3.BACK, sideways)
	pose.basis = to_skeleton * turn * to_skeleton.inverse() * pose.basis
	skeleton.set_bone_global_pose(bone, pose)

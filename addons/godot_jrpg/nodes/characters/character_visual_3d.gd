## The body of an actor in 3D: a model whose [AnimationPlayer] uses the standard animation names below.
## The field, the events and the battle use the same scene.
##
## To make one, put a glTF model below a node with this script. The model must face +Z and stand on the
## origin. Only [code]idle[/code] is needed: a missing animation is skipped, or replaced by a similar one.
## A model can have others, for a [member Skill.animation].
class_name CharacterVisual3D extends Node3D

const IDLE := &"idle"
## Replaces [constant IDLE] during a battle, if the model has it.
const BATTLE_IDLE := &"battle_idle"
const WALK := &"walk"
const RUN := &"run"
const ATTACK := &"attack"
const CAST := &"cast"
const ITEM := &"item"
const HIT := &"hit"
const DEFEND := &"defend"
const KO := &"ko"
const VICTORY := &"victory"
## Another [constant ATTACK]. They take turns.
const ATTACK_2 := &"attack_2"
## For the great spells, which are filmed from near.
const CAST_LONG := &"cast_long"
## Hit while it defends.
const BLOCK := &"block"
const DODGE := &"dodge"
## Shows its strength, when it focuses and before a strong move.
const TAUNT := &"taunt"
## After [constant KO].
const GET_UP := &"get_up"
## On the floor, like around a fire.
const SIT := &"sit"
## An enemy at the start of the battle.
const ENTRANCE := &"entrance"

## In metres. Numbers and cursors appear above it.
@export var height: float = 1.8
## In metres. An attacker stops this far from the middle of its target, plus its own radius.
@export var radius: float = 0.5
## Fights from its place instead of running to the target.
@export var is_ranged: bool = false
## For a model whose animations have other names: the standard one, and the one in the model.
@export var animation_names: Dictionary[StringName, StringName] = {}
## The blow of one who has no [Weapon], like an enemy.
@export var attack_sound: SFX
@export_group("Equipment")
## The bones that hold the weapon and the shield. An [ItemEquippable] with a [member ItemEquippable.model]
## replaces what the model has there.
@export var weapon_bone: StringName = &"handslot.r"
@export var shield_bone: StringName = &"handslot.l"
## Someone who holds nothing has empty hands. Otherwise they keep what their model has.
@export var has_empty_hands: bool = true
@export_group("Head")
## The bone that turns to what the character looks at.
@export var head_bone: StringName = &"head"
@export_group("Riding")
## The bone that is put on the saddle of a [Mount].
@export var hips_bone: StringName = &"hips"
@export_group("Moments")
## The second of each animation when it does its effect.
@export var attack_moment: float = 0.45
@export var cast_moment: float = 0.5
@export var item_moment: float = 0.7
## For the other animations. Without one, it is a bit before the half.
@export var other_moments: Dictionary[StringName, float] = {}

var animation_player: AnimationPlayer
## What it goes back to after a gesture on the map.
var rest: StringName = IDLE
var own_materials: Array[ShaderMaterial] = []
var trails: Array[WeaponTrail3D] = []
var head: HeadLook3D
var rider_pose: RiderPose3D
var body_pose: BodyPose3D

func _ready() -> void:
	animation_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	# A model from elsewhere may not say which ones repeat.
	for animation: StringName in [IDLE, BATTLE_IDLE, WALK, RUN, SIT]:
		if animation_names.has(animation) and has(animation):
			animation_player.get_animation(animation_names[animation]).loop_mode = Animation.LOOP_LINEAR
	play(IDLE)

## The name that the model gives to a standard animation.
func get_own_name(animation: StringName) -> StringName:
	return animation_names.get(animation, animation)

func has(animation: StringName) -> bool:
	return animation_player != null and animation_player.has_animation(get_own_name(animation))

func get_length(animation: StringName) -> float:
	return animation_player.get_animation(get_own_name(animation)).length if has(animation) else 0.0

## When an animation does its effect, in seconds.
func get_moment(animation: StringName) -> float:
	match animation:
		ATTACK: return attack_moment
		CAST: return cast_moment
		ITEM: return item_moment
	return other_moments.get(animation, get_length(animation) * 0.45)

## Plays an animation from the start, unless it is already playing. Returns its length.
func play(animation: StringName, speed: float = 1.0, blend_time: float = 0.18) -> float:
	if not has(animation):
		return 0.0
	if animation_player.current_animation != get_own_name(animation):
		animation_player.play(get_own_name(animation), blend_time)
	animation_player.speed_scale = speed
	return get_length(animation) / maxf(speed, 0.01)

## Like [method play], but starts over when it is already playing, and goes on with [param next].
func play_once(animation: StringName, next: StringName = IDLE, blend_time: float = 0.1, speed: float = 1.0) -> float:
	if not has(animation):
		return 0.0
	animation_player.stop(true)
	animation_player.clear_queue()
	animation_player.speed_scale = speed
	animation_player.play(get_own_name(animation), blend_time)
	if has(next):
		animation_player.queue(get_own_name(next))
	return get_length(animation) / speed

## Stops the animation where it is, until it is called again.
func set_frozen(value: bool) -> void:
	if animation_player:
		animation_player.active = not value

## Whether what it has in the hands leaves a light behind.
func set_trails(value: bool) -> void:
	if value and trails.is_empty():
		for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
			var bone := find_bone_of(mesh)
			if bone and mesh.is_visible_in_tree() and bone.bone_name.to_lower().contains("hand") and WeaponTrail3D.find_tip(mesh.get_aabb()):
				trails.append(WeaponTrail3D.new(mesh))
				add_child(trails.back())
	for trail in trails:
		trail.is_on = value

## The bone that carries a mesh, straight or below other nodes. Null if there is none.
func find_bone_of(mesh: Node) -> BoneAttachment3D:
	var parent := mesh.get_parent()
	while parent != self and not parent is BoneAttachment3D:
		parent = parent.get_parent()
	return parent as BoneAttachment3D

# --- Equipment ---
## Shows the weapon and the shield of a player.
func show_equipment(equip: EquipmentSlots) -> void:
	var weapon: Weapon = equip.weapon.item
	var shield: Shield = equip.shield.item
	hold(weapon_bone, weapon, weapon.model if weapon else null)
	if weapon and weapon.other_hand_model:
		hold(shield_bone, weapon, weapon.other_hand_model)
	else:
		hold(shield_bone, shield, shield.model if shield else null)
	for trail in trails:
		trail.queue_free()
	trails.clear()
	own_materials.clear()

## Puts a model in a hand. Without one, the hand shows what the character's own model has there, or
## nothing when [param item] is empty.
func hold(bone: StringName, item: ItemEquippable, scene: PackedScene) -> void:
	var hand := get_hand(bone)
	if hand == null:
		return
	for child in hand.get_children():
		if child.has_meta(&"equipment"):
			hand.remove_child(child)
			child.queue_free()
		elif child is Node3D:
			child.visible = scene == null and (item != null or not has_empty_hands)
	if scene:
		var held := scene.instantiate()
		held.set_meta(&"equipment", true)
		hand.add_child(held)

## What follows a bone of the hand, or null when the model doesn't have that bone.
func get_hand(bone: StringName) -> BoneAttachment3D:
	for attachment: BoneAttachment3D in find_children("*", "BoneAttachment3D", true, false):
		if attachment.bone_name == bone:
			return attachment
	for skeleton: Skeleton3D in find_children("*", "Skeleton3D", true, false):
		if skeleton.find_bone(bone) >= 0:
			var attachment := BoneAttachment3D.new()
			attachment.bone_name = bone
			skeleton.add_child(attachment)
			return attachment
	return null

## Turns towards a point, on the ground.
func face(point: Vector3) -> void:
	var direction := point - global_position
	if Vector2(direction.x, direction.z).length() > 0.01:
		global_rotation.y = atan2(direction.x, direction.z)

## Keeps the head turned to a character or a thing, as far as a neck can. Null looks ahead again.
## A model without a [member head_bone] does nothing.
func look_at_node(target: Node3D) -> void:
	if head == null:
		if target == null:
			return
		head = HeadLook3D.new()
		head.visual = self
		for skeleton: Skeleton3D in find_children("*", "Skeleton3D", true, false):
			if skeleton.find_bone(head_bone) >= 0:
				head.bone = skeleton.find_bone(head_bone)
				skeleton.add_child(head)
				break
		if head.bone < 0:
			add_child(head)
			head.active = false
	head.target = target
	if target and head.bone >= 0:
		head.active = true

# --- Body ---
## How tired it looks, over any animation: 0 is upright, 0.5 has no strength left, and 1 sleeps on its feet.
func set_slump(amount: float) -> void:
	if amount > 0.0 or body_pose:
		get_body_pose().goal = amount
	if amount > 0.0:
		body_pose.active = true

## A small movement of the head, for each word that it says.
func nod() -> void:
	get_body_pose().nod()

func get_body_pose() -> BodyPose3D:
	if body_pose == null:
		body_pose = BodyPose3D.new()
		body_pose.visual = self
		body_pose.active = false
		var skeleton := find_child("Skeleton3D", true, false)
		for other: Skeleton3D in find_children("*", "Skeleton3D", true, false):
			if other.find_bone(head_bone) >= 0:
				skeleton = other
		(skeleton if skeleton else self).add_child(body_pose)
	return body_pose

# --- Riding ---
## Sits it on a [Mount]. The hands are free for the reins. A model with other bones uses [constant SIT].
func set_riding(value: bool) -> void:
	if value and rider_pose == null:
		for skeleton: Skeleton3D in find_children("*", "Skeleton3D", true, false):
			if RiderPose3D.can_pose(skeleton):
				rider_pose = RiderPose3D.new()
				rider_pose.visual = self
				skeleton.add_child(rider_pose)
				break
	if rider_pose:
		rider_pose.active = value
	for bone: StringName in [weapon_bone, shield_bone]:
		var hand := get_hand(bone)
		if hand:
			hand.visible = not value
	play(SIT if value and rider_pose == null and has(SIT) else IDLE)

## How far its hips are above its feet, in metres.
func get_hips_height() -> float:
	for skeleton: Skeleton3D in find_children("*", "Skeleton3D", true, false):
		var bone := skeleton.find_bone(hips_bone)
		if bone >= 0:
			return (global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_rest(bone).origin).y
	return 0.0

## Covers the model with a colour. The alpha is how much of it.
func set_tint(color: Color) -> void:
	set_shader_parameter(&"tint", color)

## 1 is solid, 0 is invisible.
func set_fade(amount: float) -> void:
	set_shader_parameter(&"fade", amount)

func set_shader_parameter(parameter: StringName, value: Variant) -> void:
	if own_materials.is_empty():
		copy_materials()
	for material in own_materials:
		material.set_shader_parameter(parameter, value)

## The materials are shared by every character that uses the model, so this one needs its own to change.
func copy_materials() -> void:
	var copies: Dictionary[Material, ShaderMaterial] = {}
	for mesh in find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := (mesh as MeshInstance3D).get_active_material(surface) as ShaderMaterial
			if material == null:
				continue
			if not copies.has(material):
				copies[material] = material.duplicate()
			mesh.set_surface_override_material(surface, copies[material])
	own_materials.assign(copies.values())
